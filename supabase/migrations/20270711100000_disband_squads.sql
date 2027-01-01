-- Rozwiązywanie oddziałów (ADR 0253). Gracz odsyła oddział bez zwrotu kosztu, więc armia w zapisie maleje. Serwer liczy
-- koszt, czas i towary szkolenia ze wzrostu armii między zapisami: jednostki wyszkolone w miejsce rozwiązanych (w jednym
-- zapisie, np. po grze bez sieci) wyglądałyby na ukryty wydatek (`economy_hidden`, LEKCJE L5), a zmieniony klient
-- szkoliłby je bez czasu i towarów. Gra wysyła licznik rozwiązanych od początku zamku, `recruitment.disbanded`
-- {"rodzaj": liczba}, a serwer dolicza go do armii w obu zapisach, więc wzrost to dokładnie nowe jednostki.
-- Zawyżony licznik kosztuje gracza tyle, co szkolenie tych jednostek. Zaniżony nie przechodzi: licznik nie maleje.

-- Armia `p_army` (rodzaj u pod indeksem u + 1) z rozwiązanymi jednostkami zamku. Zły kształt i zły wpis liczą się jak 0.
-- Namiotu medyka (MEDIC_TENT = 51) nie da się rozwiązać, a `castle_army_problem` liczy limit namiotów z `army_paid`.
create function private.army_with_disbanded(p_army bigint[], p_castle jsonb)
returns bigint[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_out bigint[] := p_army;
  v_gone jsonb := p_castle -> 'recruitment' -> 'disbanded';
begin
  if jsonb_typeof(v_gone) is distinct from 'object' then
    return v_out;
  end if;
  for u in 0 .. private.unit_count() - 1 loop
    if u <> 51 and v_gone ? u::text then
      -- DISBANDED_MAX = 1000000000 (Recruitment)
      v_out[u + 1] := v_out[u + 1] + coalesce(private.json_int(v_gone -> u::text, 0, 1000000000), 0);
    end if;
  end loop;
  return v_out;
end;
$$;
revoke all on function private.army_with_disbanded(bigint[], jsonb) from public, anon, authenticated;
grant execute on function private.army_with_disbanded(bigint[], jsonb) to service_role;

-- Jak w `20261124180000_economy_growth.sql`, z rozwiązanymi jednostkami.
create or replace function private.army_paid(p_castle jsonb)
returns bigint[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_out bigint[] := private.army_with_disbanded(private.army_owned(p_castle), p_castle);
  u bigint;
  e jsonb;
begin
  for e in select x from jsonb_array_elements(case when jsonb_typeof(p_castle -> 'recruitment' -> 'orders') = 'array'
      then p_castle -> 'recruitment' -> 'orders' else '[]' end) x loop
    u := private.json_int(e -> 'unit', 0, private.unit_count() - 1);
    if u is not null then
      v_out[u + 1] := v_out[u + 1] + 1;
    end if;
  end loop;
  return v_out;
end;
$$;

-- Jak w `20270617100000_age_six_army.sql`, z rozwiązanymi jednostkami.
create or replace function private.train_plan(p_old jsonb, p_new jsonb)
returns table(kind bigint, need_ms numeric, head_ms numeric, missing boolean)
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_rules jsonb := private.unit_rules();
  v_old bigint[] := private.army_with_disbanded(private.army_owned(p_old), p_old);
  v_new bigint[] := private.army_with_disbanded(private.army_owned(p_new), p_new);
  v_n bigint;
  v_best bigint;
  v_head numeric;
  v_min bigint;
  k bigint;
  -- budynki obu zapisów (id, rodzaj, poziom) i pierwsze zlecenie szkolenia w każdym budynku nowego zapisu
  v_new_id bigint[];
  v_new_kind bigint[];
  v_new_level bigint[];
  v_old_kind bigint[];
  v_old_level bigint[];
  v_order_bid bigint[];
  v_order_unit bigint[];
  -- Wojewoda (#872): WOJEWODA_TRAIN_PERCENT = 80 czasu szkolenia jednostek (Rulers.train_ms)
  -- i Intendentura (#794): SUPPLY_TRAIN_PERCENT = 70 (RecruitmentConfig.supplied_ms); razem 56
  v_pct integer := case when private.castle_ruler(p_new) = 'wojewoda' then 80 else 100 end
    * case when private.tech_done(p_new, 'G17') then 70 else 100 end / 100;
begin
  select coalesce(array_agg(b.id), '{}'), coalesce(array_agg(b.kind), '{}'), coalesce(array_agg(b.level), '{}')
    into v_new_id, v_new_kind, v_new_level
  from private.castle_levels(p_new) b;
  select coalesce(array_agg(b.kind), '{}'), coalesce(array_agg(b.level), '{}')
    into v_old_kind, v_old_level
  from private.castle_levels(p_old) b;
  select coalesce(array_agg(f.bid), '{}'), coalesce(array_agg(f.unit), '{}') into v_order_bid, v_order_unit
  from (
    select distinct on (o.bid) o.bid, o.unit
    from (
      select private.json_int(x.e -> 'building_id', 1, 2147483647) as bid,
        private.json_int(x.e -> 'unit', 0, private.unit_count() - 1) as unit, x.ord
      from jsonb_array_elements(case when jsonb_typeof(p_new -> 'recruitment' -> 'orders') = 'array'
          then p_new -> 'recruitment' -> 'orders' else '[]' end) with ordinality as x(e, ord)
      where jsonb_typeof(x.e) = 'object'
    ) o
    where o.bid is not null
    order by o.bid, o.ord
  ) f
  where f.unit is not null;

  for k in select distinct (r ->> 2)::bigint from jsonb_array_elements(v_rules) r order by 1 loop
    -- najniższy poziom budynku, który szkoli (UnitTypes.MIN_BUILDING_LEVEL): Cyrulika szkoli Kaplica (CHAPEL = 42 od 6, #470)
    v_min := case when k = 42 then 6 else 1 end;
    select greatest(
        (select count(*) from unnest(v_new_kind, v_new_level) b(kind, level) where b.kind = k and b.level >= v_min),
        (select count(*) from unnest(v_old_kind, v_old_level) b(kind, level) where b.kind = k and b.level >= v_min)),
      coalesce((select max(b.level) from (select * from unnest(v_new_kind, v_new_level)
          union all select * from unnest(v_old_kind, v_old_level)) b(kind, level) where b.kind = k), 1)
    into v_n, v_best;
    need_ms := 0;
    missing := false;
    for i in 0 .. private.unit_count() - 1 loop
      if (v_rules -> i ->> 2)::bigint = k and v_new[i + 1] > v_old[i + 1] then
        missing := missing or v_n = 0;
        need_ms := need_ms + (v_new[i + 1] - v_old[i + 1]) * private.train_ms(i, v_best);
      end if;
    end loop;
    select coalesce(sum(private.train_ms(f.unit::integer, v_best)), 0) into v_head
    from unnest(v_order_bid, v_order_unit) f(bid, unit)
    join unnest(v_new_id, v_new_kind, v_new_level) b(id, kind, level) on b.id = f.bid and b.kind = k and b.level >= v_min
    where (v_rules -> f.unit::integer ->> 2)::bigint = k;
    if v_n > 0 then
      need_ms := need_ms * v_pct / 100 / v_n;
      head_ms := v_head * v_pct / 100 / v_n;
    else
      head_ms := 0;
    end if;
    kind := k;
    return next;
  end loop;
end;
$$;
revoke all on function private.train_plan(jsonb, jsonb) from public, anon, authenticated;

-- Licznik nie maleje w zapisach gracza: mniejszy, zły albo brakujący (starsza gra na drugim telefonie) wraca do wartości
-- z poprzedniego zapisu, bez odmowy. Nazwa stawia wyzwalacz przed `castles_army_losses` i `castles_check_army`.
create function private.keep_castle_disbanded()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_old jsonb := old.data -> 'recruitment' -> 'disbanded';
  v_new jsonb := new.data -> 'recruitment' -> 'disbanded';
  v_out jsonb := '{}';
  n bigint;
begin
  if coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '') not in ('authenticated', 'anon')
      or jsonb_typeof(new.data -> 'recruitment') is distinct from 'object'
      or v_new is not distinct from v_old then
    return new;
  end if;
  for u in 0 .. private.unit_count() - 1 loop
    n := greatest(coalesce(private.json_int(v_old -> u::text, 0, 1000000000), 0),
      coalesce(private.json_int(v_new -> u::text, 0, 1000000000), 0));
    if n > 0 then
      v_out := v_out || jsonb_build_object(u::text, n);
    end if;
  end loop;
  new.data := jsonb_set(new.data, '{recruitment,disbanded}', v_out);
  return new;
end;
$$;
revoke all on function private.keep_castle_disbanded() from public, anon, authenticated, service_role;

create trigger castles_a_disbanded
  before update of data on public.castles
  for each row execute function private.keep_castle_disbanded();
