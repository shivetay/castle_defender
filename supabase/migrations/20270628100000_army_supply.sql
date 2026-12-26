-- Zaopatrzenie armii: jednostki zużywają nadwyżki towarów ze zbrojowni (#1376, ADR 0243; spis towarów: #1221).
--
-- Przy zapisie zamku z telefonu serwer raz na dobę (24 h swojego zegara, najwyżej jedna doba naraz, bez naliczeń wstecz)
-- liczy zapotrzebowanie armii z oddziałów poprzedniego zapisu, także z garnizonu: DEMAND_PERCENT = 50% kosztu
-- szkolenia w towarach (`private.unit_goods_cost_at`), zsumowane dla całej armii i zaokrąglone w dół. Bez koni
-- (towar 21) i bez machin z utrzymaniem w złocie (`private.siege_upkeep_rate`). Od epoki II (FIRST_AGE = 1).
-- Z każdego towaru schodzi tylko nadwyżka ponad RESERVE = 300. Brak nadwyżki niczego nie blokuje.
-- Gdy średnie pokrycie rodzajów towarów wynosi co najmniej połowę, armia jest zaopatrzona przez następną dobę
-- (`castles.supplied_until`): szkolenie trwa 90% czasu (`private.check_castle_army`).
-- Wszystkie liczby TYMCZASOWE; te same trzyma ArmySupply w grze, a zgodności pilnuje `tests/test_army_supply.gd`.
--
-- Zgodę daje pole `goods.supply` = true w zapisie zamku. Zapisuje je tylko gra, która umie odjąć towary z odpowiedzi
-- (`castles.supply_applied`); starsza gra nie ma tego pola, więc serwer nic jej nie zabiera (inaczej jej następny zapis
-- odpadłby jako `goods_too_fast`). Wyłączony przełącznik zapisuje false: bez zużycia i bez nowej premii.
--
-- Klient nie pisze nowych kolumn (uprawnienia UPDATE są na kolumnach). To dane zamku, nie osobowe; kasują się z kontem.
-- Migracja idzie na projekt PRZED wydaniem gry: nowa gra pyta w odpowiedzi o nowe kolumny.

alter table public.castles
  add column supply_at timestamptz,
  add column supplied_until timestamptz,
  add column supply_applied jsonb not null default '{}'::jsonb check (jsonb_typeof(supply_applied) = 'object'),
  add column supply_left_ms integer not null default 0 check (supply_left_ms >= 0);
comment on column public.castles.supply_at is
  'Chwila ostatniego naliczenia zaopatrzenia armii (#1376, ADR 0243); pisze tylko wyzwalacz castles_supply.';
comment on column public.castles.supplied_until is
  'Do kiedy armia jest zaopatrzona (#1376): szkolenie trwa 90% czasu; pisze tylko wyzwalacz castles_supply.';
comment on column public.castles.supply_applied is
  'Towary, które armia zużyła w tym zapisie, {towar: sztuki} (#1376); telefon odejmuje je od zapasu.';
comment on column public.castles.supply_left_ms is
  'Ile premii za zaopatrzenie zostało w chwili tego zapisu (#1376); czas trwania, bo zegar telefonu bywa zły.';

-- Zapotrzebowanie armii zamku na dobę: {towar: sztuki > 0} (ArmySupply.demand w grze).
create function private.supply_demand(p_castle jsonb)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select coalesce(jsonb_object_agg(d.good, d.n), '{}'::jsonb)
  from (
    select c.key as good, sum(s.n * (c.value #>> '{}')::bigint) * 50 / 100 as n
    from (
      select private.json_int(q -> 1, 0, 255)::integer as unit, sum(coalesce(private.json_int(q -> 2, 0, 10), 0)) as n
      from jsonb_array_elements(case when jsonb_typeof(p_castle -> 'recruitment' -> 'squads') = 'array'
          then p_castle -> 'recruitment' -> 'squads' else '[]'::jsonb end) q
      where jsonb_typeof(q) = 'array'
      group by 1
    ) s
    cross join lateral jsonb_each(private.unit_goods_cost_at(s.unit, private.castle_age(p_castle)::integer)) c
    where s.unit is not null and s.n > 0 and private.siege_upkeep_rate(s.unit) = 0 and c.key <> '21'
    group by c.key
  ) x
  cross join lateral (select x.good, floor(x.n)::bigint as n) d
  where d.n > 0
$$;

-- Ile towarów armia bierze z zapasów `p_amounts` i czy jest zaopatrzona (ArmySupply w grze).
create function private.supply_take(p_demand jsonb, p_amounts jsonb, out taken jsonb, out supplied boolean)
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_kinds integer := 0;
  v_share bigint := 0;
  v_need bigint;
  v_take bigint;
  d record;
begin
  taken := '{}'::jsonb;
  for d in select e.key, (e.value #>> '{}')::bigint as n from jsonb_each(coalesce(p_demand, '{}'::jsonb)) e loop
    v_need := d.n;
    v_take := least(v_need, greatest(coalesce(private.json_int(p_amounts -> d.key::integer, 0, 10000000), 0) - 300, 0));
    v_kinds := v_kinds + 1;
    v_share := v_share + v_take * 1000 / v_need;
    if v_take > 0 then
      taken := taken || jsonb_build_object(d.key, v_take);
    end if;
  end loop;
  supplied := v_kinds > 0 and v_share >= 500 * v_kinds;
end;
$$;

revoke all on function private.supply_demand(jsonb) from public, anon, authenticated;
revoke all on function private.supply_take(jsonb, jsonb) from public, anon, authenticated;
grant execute on function private.supply_demand(jsonb) to service_role;
grant execute on function private.supply_take(jsonb, jsonb) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Zapis zamku: po bilansie towarów (`castles_check_army`) i nagrodach (`castles_resources`), kolejność nazw
-- ---------------------------------------------------------------------------------------------

create function private.castle_supply()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  v_amounts jsonb := new.data -> 'goods' -> 'amounts';
  r record;
  g record;
begin
  new.supply_applied := '{}'::jsonb;
  new.supply_left_ms := 0;
  if tg_op = 'INSERT' then
    new.supply_at := now();
    new.supplied_until := null;
    return new;
  end if;
  new.supply_at := old.supply_at;
  new.supplied_until := old.supplied_until;
  if v_role not in ('authenticated', 'anon') then
    return new;
  end if;
  if new.data -> 'goods' -> 'supply' is distinct from 'true'::jsonb or jsonb_typeof(v_amounts) is distinct from 'array'
      or old.supply_at is null then
    -- wyłączone, starsza gra albo pierwszy zapis po migracji: doba liczy się od teraz, bez naliczeń wstecz
    new.supply_at := now();
  elsif old.supply_at <= now() - interval '24 hours' then
    new.supply_at := now();
    if private.castle_age(old.data) >= 1 then
      select * into r from private.supply_take(private.supply_demand(old.data), v_amounts);
      for g in select e.key, (e.value #>> '{}')::bigint as n from jsonb_each(r.taken) e loop
        v_amounts := jsonb_set(v_amounts, array[g.key],
          to_jsonb(private.json_int(v_amounts -> g.key::integer, 0, 10000000) - g.n));
      end loop;
      new.data := jsonb_set(new.data, '{goods,amounts}', v_amounts);
      new.supply_applied := r.taken;
      if r.supplied then
        new.supplied_until := now() + interval '24 hours';
      end if;
    end if;
  end if;
  new.supply_left_ms := greatest(coalesce(extract(epoch from new.supplied_until - now()) * 1000, 0), 0)::integer;
  return new;
end;
$$;
comment on function private.castle_supply() is
  'Zaopatrzenie armii (#1376, ADR 0243): raz na dobę odejmuje nadwyżki towarów przy zapisie gracza i zwraca je w supply_applied.';
revoke all on function private.castle_supply() from public, anon, authenticated;

create trigger castles_supply
  before insert or update on public.castles
  for each row execute function private.castle_supply();

-- ---------------------------------------------------------------------------------------------
-- Czas szkolenia z premią: `private.check_castle_army` jak w `*_quartermasters.sql`
-- ---------------------------------------------------------------------------------------------

create or replace function private.check_castle_army()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_problem text;
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  v_update boolean := tg_op = 'UPDATE' and v_role in ('authenticated', 'anon');
  v_same_research boolean := v_update and private.castle_parts_same(old.data, new.data, array['grid', 'research']);
  -- zamek z telefonu, przed odjęciem poległych (castles_army_losses): przyrost armii liczy się z niego (#1231)
  v_sent jsonb := private.castle_with_fallen(new.data, new.army_applied);
  v_same_army boolean := v_same_research
    and private.castle_parts_same(old.data, v_sent, array['recruitment', 'scout']);
  v_same_goods boolean := v_update and private.castle_parts_same(old.data, new.data, array['goods']);
  v_old jsonb;
  v_elapsed numeric;
  v_research_credit numeric := 0;
  v_train_credit jsonb := '{}';
  v_goods_credit jsonb := '[]';
  v_avail numeric;
  v_need numeric := 0;
  v_tol numeric;
  v_stage integer := 5;
  v_train jsonb := '{}';
  v_goods jsonb := '[]';
  -- skupienie produkcji (#981): potrzeba każdego towaru z tego samego bilansu i kredyt mocy rodzajów wytwórców
  v_focus jsonb := new.data -> 'goods' -> 'focus';
  v_focus_credit jsonb := '{}';
  v_focus_out jsonb := '{}';
  v_goods_need bigint[] := '{}';
  -- zaopatrzenie armii (#1376): SUPPLY_TRAIN_PERCENT = 90 czasu szkolenia, gdy premia trwała w chwili poprzedniego
  -- zapisu; godzina zapasu na kolejkę zleconą w czasie premii, która kończy się po niej
  v_supply integer := 100;
  r record;
begin
  v_problem := coalesce(case when not v_same_research then private.castle_research_problem(new.data) end,
    case when not v_same_army then private.castle_army_problem(new.data) end,
    case when not v_same_goods then private.castle_goods_problem(new.data) end);
  if v_problem is not null then
    raise exception '%', v_problem using errcode = 'PT422';
  end if;
  -- wagi skupienia: tablica najwyżej FOCUS_RECIPES_MAX = 64 liczb 0..FOCUS_MAX (4); serwer ich nie liczy, ale trafiają
  -- do zamku, który widzą inni gracze
  if v_focus is not null and (jsonb_typeof(v_focus) <> 'array' or jsonb_array_length(v_focus) > 64
      or exists (select 1 from jsonb_array_elements(v_focus) e where private.json_int(e, 0, 4) is null)) then
    raise exception 'bad_goods' using errcode = 'PT422';
  end if;
  -- przełącznik zaopatrzenia (#1376): brak pola (starsza gra) albo true/false
  if jsonb_typeof(new.data -> 'goods' -> 'supply') <> 'boolean' then
    raise exception 'bad_goods' using errcode = 'PT422';
  end if;
  -- serwer (service_role, migracje) pisze stan zaufany; limity przyrostu dotyczą gracza
  if v_role not in ('authenticated', 'anon') then
    return new;
  end if;
  if tg_op = 'INSERT' then
    -- nowa gra: bez badań, wojska i towarów; INSERT_GRACE = 6 godzin
    v_old := '{}'::jsonb;
    select extract(epoch from now() - coalesce(p.castle_reset_at, p.created_at)) * 1000 + 6 * 3600 * 1000 into v_elapsed
    from public.players p where p.id = new.player_id;
    v_elapsed := coalesce(v_elapsed, 6 * 3600 * 1000);
  else
    v_old := old.data;
    v_elapsed := extract(epoch from now() - old.updated_at) * 1000;
    v_research_credit := old.research_credit_ms;
    v_train_credit := old.train_credit_ms;
    v_goods_credit := old.goods_credit;
    if old.supplied_until + interval '1 hour' > old.updated_at then
      v_supply := 90;
    end if;
    v_focus_credit := case when jsonb_typeof(old.focus_credit) = 'object' then old.focus_credit else '{}'::jsonb end;
  end if;

  -- badania: jeden badacz, a z U10 dwóch (`private.researchers`, ADR 0218), także w zapisie, w którym U10 dopiero się
  -- skończyło; także kolejne poziomy doktryn; TOLERANCE = 5 minut łącznie (kredyt najwyżej -5 minut)
  v_avail := v_elapsed * private.researchers(new.data) + v_research_credit;
  if not v_same_research then
    v_need := private.research_need_ms(coalesce(private.research_codes(v_old), '{}'), private.research_codes(new.data))
      + private.research_level_need_ms(v_old, new.data);
    if v_avail - v_need < -5 * 60 * 1000 then
      raise exception 'research_too_fast' using errcode = 'PT422';
    end if;
  end if;
  new.research_credit_ms := least(v_avail - v_need, private.research_head_ms(new.data))::bigint;

  -- wojsko: limit miejsc bez poległych (gracz szkoli w ich miejsce), gdy armia urosła, i czas szkolenia w każdym rodzaju budynku
  if not v_same_army then
    if private.army_total(new.data - 'scout') > private.army_limit(new.data)
        and private.army_total(new.data) > private.army_total(v_old) then
      raise exception 'army_over_limit' using errcode = 'PT422';
    end if;
    if private.castle_age(v_old) > 0 and private.era_i_units(v_sent) > private.era_i_units(v_old) then
      raise exception 'unit_era_passed' using errcode = 'PT422';
    end if;
  end if;
  for r in select * from private.train_plan(v_old, v_sent) loop
    if r.missing then
      raise exception 'unit_no_building' using errcode = 'PT422';
    end if;
    v_avail := v_elapsed + coalesce((v_train_credit ->> r.kind::text)::numeric, 0);
    if v_avail - r.need_ms * v_supply / 100 < -5 * 60 * 1000 then
      raise exception 'train_too_fast' using errcode = 'PT422';
    end if;
    v_train := v_train || jsonb_build_object(r.kind::text, least(v_avail - r.need_ms * v_supply / 100, r.head_ms * v_supply / 100)::bigint);
  end loop;
  new.train_credit_ms := v_train;

  -- towary (#493): przyrost plus zużycie najwyżej z produkcji wytwórców; tolerancja 5 minut produkcji łącznie
  -- kod: pierwszy etap (przyrost, jednostki, pułapki, wejścia), który przekracza limit w którymkolwiek towarze
  for r in select * from private.goods_balance(v_old, v_sent, v_goods_credit, v_elapsed) loop
    v_tol := -r.rate * 5 * 60 * 1000;
    if r.avail - r.need_all * 3600000 < v_tol then
      v_stage := least(v_stage, case when r.avail - r.need_inc * 3600000 < v_tol then 1
        when r.avail - r.need_units * 3600000 < v_tol then 2
        when r.avail - r.need_traps * 3600000 < v_tol then 3 else 4 end);
    end if;
    v_goods_need := v_goods_need || r.need_all;
    v_goods := v_goods || to_jsonb(least(r.avail - r.need_all * 3600000, r.cap)::bigint);
  end loop;
  if v_stage < 5 then
    raise exception '%', (array['goods_too_fast', 'unit_no_goods', 'trap_no_goods', 'goods_no_inputs'])[v_stage]
      using errcode = 'PT422';
  end if;
  new.goods_credit := v_goods;

  -- moc wytwórców ze skupieniem (#981, ADR 0147), po limicie tempa pojedynczego towaru
  for r in select * from private.focus_need(v_old, new.data, v_goods_need) loop
    v_avail := coalesce(case when jsonb_typeof(v_focus_credit -> r.kind::text) = 'number'
      then (v_focus_credit ->> r.kind::text)::numeric end, 0) + v_elapsed * r.buildings;
    -- TOLERANCE = 5 minut pracy każdego budynku łącznie (kredyt najwyżej -5 minut na budynek)
    if v_avail - r.need_ms < -5 * 60 * 1000 * r.buildings then
      raise exception 'focus_too_fast' using errcode = 'PT422';
    end if;
    v_focus_out := v_focus_out || jsonb_build_object(r.kind::text, floor(least(v_avail - r.need_ms, r.cap_ms))::bigint);
  end loop;
  new.focus_credit := v_focus_out;
  return new;
end;
$$;
revoke all on function private.check_castle_army() from public, anon, authenticated;
