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

-- Utrzymanie na godzinę wszystkich jednostek rozwiązanych od początku zamku.
create function private.upkeep_disbanded(p_castle jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce(sum(n * private.unit_upkeep((i - 1)::integer)), 0)::bigint
  from unnest(private.army_with_disbanded(array_fill(0::bigint, array[private.unit_count()]), p_castle))
    with ordinality as a(n, i)
$$;
revoke all on function private.upkeep_disbanded(jsonb) from public, anon, authenticated;

-- Jak w `20261124180000_economy_growth.sql`, bez rozwiązanych: już nie jedzą, a `army_paid` liczy je na zawsze.
create or replace function private.upkeep_all(p_castle jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce(sum(n * private.unit_upkeep((i - 1)::integer)), 0)::bigint - private.upkeep_disbanded(p_castle)
  from unnest(private.army_paid(p_castle)) with ordinality as a(n, i)
$$;

-- Jak w `20270610100000_drummer.sql`, a rozwiązani od poprzedniego zapisu mogli do tej chwili jeść.
create or replace function private.consumption_max(p_old jsonb, p_new jsonb)
returns bigint[]
language sql
stable
set search_path = ''
as $$
  with b as (select * from private.buildings_max(p_old, p_new)),
  rec as (
    select (e ->> 0)::bigint as kind, (e ->> 1)::integer as min_level, (e ->> 2)::bigint as cph, e -> 3 as ins
    from jsonb_array_elements('[[9, 1, 3, {"0": 3, "1": 1}], [9, 1, 3, {"0": 2, "1": 1}], [9, 1, 2, {"0": 2, "1": 2}], [9, 1, 2, {"0": 5, "1": 1}], [11, 1, 2, {"0": 3}], [11, 3, 1, {"0": 4}], [12, 1, 3, {"0": 1}], [8, 1, 2, {"0": 1}], [8, 1, 2, {"0": 2}], [13, 1, 2, {"0": 1}], [14, 1, 3, {"0": 4}], [17, 1, 1, {"2": 10}], [34, 1, 2, {"0": 3}], [35, 1, 1, {"1": 2}], [36, 1, 1, {"0": 1}], [36, 1, 1, {"0": 3}], [38, 1, 1, {"0": 2}], [12, 11, 3, {"0": 1}], [12, 11, 3, {"0": 1}], [43, 1, 1, {"0": 1}], [36, 16, 1, {"0": 1}], [36, 16, 1, {"0": 4}], [12, 16, 3, {"0": 1}], [62, 1, 2, {"0": 1, "2": 2}], [36, 16, 1, {"0": 1}], [36, 21, 1, {"0": 4}], [43, 21, 1, {"0": 1}], [43, 21, 1, {"0": 1}], [57, 1, 1, {"2": 2}], [43, 26, 1, {"0": 1}], [43, 21, 1, {"0": 1}], [13, 26, 2, {"0": 2}]]'::jsonb) e
    -- dawny przepis prochu: 1 kamień na cykl
    union all
    select 44, 1, 1, '{"1": 1}'::jsonb where private.old_powder_recipe_ok()
  )
  select array(
    select coalesce((select sum(m.top) from (
          select max(rec.cph * (array[100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250, 1350, 1450, 1550, 1650, 1750, 1850, 1950, 2050, 2150, 2250, 2350, 2450, 2550, 2650, 2750])[b.level] / 100
            * private.focus_lines(rec.kind, b.level) * (rec.ins ->> r::text)::bigint) as top
          from rec join b on b.kind = rec.kind and b.level >= rec.min_level
          where rec.ins ? r::text
          group by b.id) m), 0)
      + case when r = 2 then greatest(private.upkeep_all(p_old), private.upkeep_all(p_new)
          + greatest(private.upkeep_disbanded(p_new) - private.upkeep_disbanded(p_old), 0)) else 0 end
    from generate_series(0, 3) r order by r)::bigint[]
$$;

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
