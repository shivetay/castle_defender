-- Szybsze sprawdzenia zapisu zamku, bez zmiany reguł (docs/LEKCJE.md, L13; uzupełnia ADR 0036).
--
-- Produkcja, 15.12.2026: 24 zapisy przekroczyły `statement_timeout` (8 s), gdy grało naraz kilkanaście osób. Zapis
-- dużego zamku (~520 budynków) trwał 2,5-3 s już przed pierwszymi błędami tego wieczoru, a zapisy zamku to ponad połowa czasu bazy. Każde
-- sprawdzenie czyta siatkę od nowa, a jedno czytanie wołało `private.json_int` (plpgsql) trzy razy na budynek, razem
-- ok. 350 tys. wywołań na zapis z budową.
--
-- Zmiany:
-- 1. `castle_levels`, `castle_buildings`, `castle_age`, `castle_manor_level`, `fixed_rect` i `castle_trophies` czytają
--    liczby albo rodzaj budynku prosto z jsonb. Warunki są te same co w `private.json_int`: liczba całkowita w zakresie, inaczej wpis się nie liczy.
-- 2. `castle_research_problem` liczy epokę i drzewko raz, a nie przy każdej technologii.
-- 3. `locked_new_building` i `build_flow` liczą `build_paid` raz dla każdego z dwóch zapisów.
-- 4. `other_spend` pomija `research_spend`, gdy `research` jest takie samo w obu zapisach (wynik był wtedy zerowy).
--
-- Bez zmian: reguły, kody błędów, limity, kredyty, kolumny, dane graczy i uprawnienia (`create or replace` ich nie rusza).
-- Test: `supabase/tests/database/faster_castle_checks_test.sql`.

-- Budynki z siatki: liczby prosto z jsonb, bez trzech wywołań `private.json_int` na budynek.
create or replace function private.castle_levels(p_castle jsonb)
returns table(id bigint, kind bigint, level bigint)
language sql
immutable
set search_path = ''
as $$
  select distinct on (b.id) b.id, b.kind, b.lvl
  from (
    select n.id::bigint as id, n.kind::bigint as kind, n.lvl::bigint as lvl, n.ord
    from (
      select case when jsonb_typeof(x.e -> 0) = 'number' then (x.e -> 0)::numeric end as id,
        case when jsonb_typeof(x.e -> 1) = 'number' then (x.e -> 1)::numeric end as kind,
        case when jsonb_typeof(x.e -> 2) = 'number' then (x.e -> 2)::numeric end as lvl,
        x.ord
      from jsonb_array_elements(
          case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
            then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end)
        with ordinality as x(e, ord)
      -- case, bo `and` w where nie gwarantuje kolejności, a jsonb_array_length na skalarze rzuca błąd
      where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end
      -- offset 0: liczby liczą się raz na budynek, a nie osobno w każdym warunku niżej
      offset 0
    ) n
    -- te same granice co private.json_int: liczba całkowita w zakresie
    where n.id between 1 and 2147483647 and n.id = trunc(n.id)
      and n.kind between 0 and 2147483647 and n.kind = trunc(n.kind)
      and n.lvl between -2147483648 and 2147483647 and n.lvl = trunc(n.lvl)
  ) b
  order by b.id, b.ord
$$;

-- To samo dla bilansu surowców (poziom przycięty do 0..25).
create or replace function private.castle_buildings(p_castle jsonb)
returns table(id bigint, kind bigint, level integer)
language sql
immutable
set search_path = ''
as $$
  select distinct on (b.id) b.id, b.kind, least(greatest(b.lvl, 0), 25)::integer
  from (
    select n.id::bigint as id, n.kind::bigint as kind, n.lvl::bigint as lvl, n.ord
    from (
      select case when jsonb_typeof(x.e -> 0) = 'number' then (x.e -> 0)::numeric end as id,
        case when jsonb_typeof(x.e -> 1) = 'number' then (x.e -> 1)::numeric end as kind,
        case when jsonb_typeof(x.e -> 2) = 'number' then (x.e -> 2)::numeric end as lvl,
        x.ord
      from jsonb_array_elements(
          case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
            then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end)
        with ordinality as x(e, ord)
      -- case, bo `and` w where nie gwarantuje kolejności, a jsonb_array_length na skalarze rzuca błąd
      where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end
      -- offset 0: liczby liczą się raz na budynek, a nie osobno w każdym warunku niżej
      offset 0
    ) n
    -- te same granice co private.json_int: liczba całkowita w zakresie
    where n.id between 1 and 2147483647 and n.id = trunc(n.id)
      and n.kind between 0 and 2147483647 and n.kind = trunc(n.kind)
      and n.lvl between -2147483648 and 2147483647 and n.lvl = trunc(n.lvl)
  ) b
  order by b.id, b.ord
$$;

-- Epoka zamku: rodzaj budynku porównany jako jsonb, więc pełne sprawdzenie liczb idzie tylko dla Dworu (MANOR = 5).
create or replace function private.castle_age(p_castle jsonb)
returns smallint
language sql
immutable
set search_path = ''
as $$
  with m as (
    select coalesce((
        select least(greatest(private.json_int(x.e -> 2, -2147483648, 2147483647), 0), 25)
        from jsonb_array_elements(
            case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
              then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end) as x(e)
        where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end
          and x.e -> 1 = '5'::jsonb
          and private.json_int(x.e -> 0, 1, 2147483647) is not null
          and private.json_int(x.e -> 2, -2147483648, 2147483647) is not null
        order by private.json_int(x.e -> 0, 1, 2147483647)
        limit 1), 0) as level,
      jsonb_typeof(p_castle -> 'research' -> 'done') = 'array' as has_done
  )
  select case
    when m.level >= 21 and m.has_done and (p_castle -> 'research' -> 'done') @> '["O1", "G1", "A7", "G6", "A12", "O14"]'::jsonb
      then 4::smallint
    when m.level >= 16 and m.has_done and (p_castle -> 'research' -> 'done') @> '["O1", "G1", "A7", "G6", "A12"]'::jsonb
      then 3::smallint
    when m.level >= 11 and m.has_done and (p_castle -> 'research' -> 'done') @> '["O1", "G1", "A7", "G6"]'::jsonb
      then 2::smallint
    when m.level >= 6 and m.has_done and (p_castle -> 'research' -> 'done') @> '["O1", "G1", "A7"]'::jsonb
      then 1::smallint
    else 0::smallint
  end
  from m
$$;

-- Poziom Dworu: tak samo jak w `castle_age`.
create or replace function private.castle_manor_level(p_castle jsonb)
returns smallint
language sql
immutable
set search_path = ''
as $$
  select coalesce((
      select least(greatest(private.json_int(x.e -> 2, -2147483648, 2147483647), 0), 25)
      from jsonb_array_elements(
          case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
            then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end) as x(e)
      where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end
        and x.e -> 1 = '5'::jsonb
        and private.json_int(x.e -> 0, 1, 2147483647) is not null
        and private.json_int(x.e -> 2, -2147483648, 2147483647) is not null
      order by private.json_int(x.e -> 0, 1, 2147483647)
      limit 1), 0)::smallint
$$;

-- Miejsce Targu i Tablicy: rodzaj porównany jako jsonb, bez `private.json_int` na każdy budynek.
create or replace function private.fixed_rect(p_castle jsonb, p_kind integer)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select jsonb_build_array(x.e -> 3, x.e -> 4, x.e -> 5, x.e -> 6)
  from jsonb_array_elements(
      case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
        then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end)
    with ordinality as x(e, ord)
  where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end
    and p_kind >= 0 and x.e -> 1 = to_jsonb(p_kind)
  order by x.ord
  limit 1
$$;

-- Trofea (TROPHY = 50) idą przy każdym zapisie: liczby sprawdza się tylko dla trofeów, nie dla każdego budynku.
create or replace function private.castle_trophies(p_castle jsonb)
returns table(season bigint, league bigint, place bigint, well_formed boolean)
language sql
immutable
set search_path = ''
as $$
  select private.json_int(x.e -> 7, 1, 2147483647),
    private.json_int(x.e -> 8, 0, 5),
    private.json_int(x.e -> 9, 1, 100),
    jsonb_array_length(x.e) in (9, 10) and private.json_int(x.e -> 2, 1, 1) is not null
      and private.json_int(x.e -> 5, 1, 1) is not null and private.json_int(x.e -> 6, 1, 1) is not null
      and (jsonb_array_length(x.e) = 9 or private.json_int(x.e -> 9, 1, 100) is not null)
  from jsonb_array_elements(
      case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
        then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end) as x(e)
  -- case, bo `and` w where nie gwarantuje kolejności, a jsonb_array_length na skalarze rzuca błąd
  where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end
    and x.e -> 1 = '50'::jsonb
$$;

-- Badania: epoka zamku raz (było: raz na każdą zbadaną technologię).
create or replace function private.castle_research_problem(p_castle jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_done text[] := private.research_codes(p_castle);
  v_levels jsonb := p_castle -> 'research' -> 'levels';
  -- epoka i drzewko raz na sprawdzenie, a nie przy każdej technologii
  v_age smallint := private.castle_age(p_castle);
  v_tree jsonb := private.tech_tree();
  v_max integer := private.doctrine_max_level(v_age);
  v_active text;
  v_queue text[] := private.research_queue(p_castle);
begin
  if v_done is null then
    return 'bad_research';
  end if;
  if exists (select 1 from unnest(v_done) c
      cross join lateral jsonb_array_elements_text(v_tree -> c -> 1) r
      where r <> all (v_done)) then
    return 'research_locked';
  end if;
  if exists (select 1 from unnest(v_done) c
      where (v_tree -> c ->> 0)::integer > v_age) then
    return 'research_age';
  end if;
  if v_levels is not null then
    if jsonb_typeof(v_levels) <> 'object' then
      return 'bad_research_level';
    end if;
    if exists (select 1 from jsonb_each(v_levels) l
        where l.key <> all (private.research_leveled()) or l.key <> all (v_done)
          or jsonb_typeof(l.value) <> 'number' or (l.value #>> '{}') !~ '^[0-9]+(\.0+)?$'
          or (l.value #>> '{}')::numeric < 2 or (l.value #>> '{}')::numeric > v_max) then
      return 'bad_research_level';
    end if;
  end if;
  if jsonb_typeof(p_castle -> 'research' -> 'active' -> 'code') = 'string' then
    v_active := p_castle -> 'research' -> 'active' ->> 'code';
    if v_active = any (private.research_leveled()) and private.tech_level(p_castle, v_active) >= v_max then
      return 'bad_research_level';
    end if;
  end if;
  -- kolejka badań (#527, ADR 0102): MAX_EXTRA_SLOTS = 4, FREE_WAITING = 1
  if p_castle -> 'research' ? 'extra_slots'
      and private.json_int(p_castle -> 'research' -> 'extra_slots', 0, 4) is null then
    return 'bad_research_queue';
  end if;
  if v_queue is null or (cardinality(v_queue) > 0 and v_active is null) or v_active = any (v_queue) then
    return 'bad_research_queue';
  end if;
  if cardinality(v_queue) > 1 + private.research_extra_slots(p_castle) then
    return 'research_queue_full';
  end if;
  -- perki władcy tylko od razu (RulerPerks.tech_codes: LINES i SWAP_CODES)
  if v_queue && array['A60', 'A61', 'A62', 'O23', 'O24', 'O28', 'G25', 'G26', 'G27', 'U14', 'U15', 'U16', 'A63', 'O29'] then
    return 'bad_research_queue';
  end if;
  if exists (select 1 from unnest(v_queue) c where c = any (v_done) and c <> all (private.research_leveled())) then
    return 'bad_research_queue';
  end if;
  -- wymagania już zbadane, nie w toku ani w kolejce
  if exists (select 1 from unnest(v_queue) c
      cross join lateral jsonb_array_elements_text(v_tree -> c -> 1) r
      where r <> all (v_done)) then
    return 'research_locked';
  end if;
  if exists (select 1 from unnest(v_queue) c
      where (v_tree -> c ->> 0)::integer > v_age) then
    return 'research_age';
  end if;
  if exists (select 1 from unnest(v_queue) c
      where c = any (private.research_leveled()) and private.tech_level(p_castle, c) >= v_max) then
    return 'bad_research_level';
  end if;
  return null;
end;
$$;

-- Zablokowane budynki: `build_paid` raz na zapis (było do 16 razy).
create or replace function private.locked_new_building(p_old jsonb, p_new jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  -- opłacone poziomy obu zapisów raz, a nie w każdym warunku
  with paid_new as materialized (select * from private.build_paid(p_new)),
  paid_old as materialized (select * from private.build_paid(p_old))
  select exists (
    select 1
    from private.castle_levels(p_new) n
    cross join lateral (select ('{"6": "G18", "7": "G19", "8": "A38", "9": "A39", "10": "A40", "11": "A41", "12": "A42", "13": "A43", "14": "G24", "15": "G20", "16": "G21", "19": "A45", "20": "A44", "22": "S1", "24": "O2", "27": "O1", "30": "G4", "31": "S2", "32": "G5", "34": "G22", "35": "G23", "36": "A48", "37": "A49", "38": "A8", "39": "O10", "41": "O8", "42": "U1", "43": "A55", "44": "G10", "47": "G28", "48": "O4", "49": "G29", "51": "G13", "52": "O14", "53": "G30", "54": "G31", "55": "G33"}'::jsonb ->> n.kind::text) as tech) r
    where r.tech is not null
      and not exists (select 1 from private.castle_levels(p_old) o where o.id = n.id and o.kind = n.kind)
      -- coalesce: zapis bez `research` to brak technologii (null nie może przepuścić budynku)
      and not coalesce(jsonb_typeof(p_new -> 'research' -> 'done') = 'array'
        and (p_new -> 'research' -> 'done') @> jsonb_build_array(r.tech), false))
  -- Kapliczka (CHAPEL = 42) na poziomie 6+ to Kaplica: nowy poziom 6+ (w zabudowie albo w kolejce) wymaga U3
  or exists (
    select 1
    from paid_new n
    where n.kind = 42 and n.level >= 6
      and not exists (select 1 from paid_old o where o.id = n.id and o.kind = n.kind and o.level = n.level)
      and not coalesce(jsonb_typeof(p_new -> 'research' -> 'done') = 'array'
        and (p_new -> 'research' -> 'done') @> '["U3"]'::jsonb, false))
  -- Odlewnia złota (GOLD_FOUNDRY = 54) na poziomie 7+ to Mennica (#1039, ADR 0148): nowy poziom 7+ (w zabudowie albo
  -- w kolejce) wymaga G32 (BuildConfig.MINT_LEVEL_TECHS), jak Kaplica U3
  or exists (
    select 1
    from paid_new n
    where n.kind = 54 and n.level >= 7
      and not exists (select 1 from paid_old o where o.id = n.id and o.kind = n.kind and o.level = n.level)
      and not coalesce(jsonb_typeof(p_new -> 'research' -> 'done') = 'array'
        and (p_new -> 'research' -> 'done') @> '["G32"]'::jsonb, false))
  -- Kantor (EXCHANGE = 55) na poziomie 13+ to Bank (#1041, ADR 0148): nowy poziom 13+ (w zabudowie albo w kolejce) wymaga G15
  -- (BuildConfig.BANK_LEVEL_TECHS), jak Mennica G32; także przy pierwszym zapisie (INSERT: stary zapis z `private.start_buildings`)
  or exists (
    select 1
    from paid_new n
    where n.kind = 55 and n.level >= 13
      and not exists (select 1 from paid_old o where o.id = n.id and o.kind = n.kind and o.level = n.level)
      and not coalesce(jsonb_typeof(p_new -> 'research' -> 'done') = 'array'
        and (p_new -> 'research' -> 'done') @> '["G15"]'::jsonb, false))
  -- Kopalnia złota (#1036, ADR 0148): G30 to warunek przejścia I → II (TRANSITION_TECHS I → II = ["O1", "G1", "A7", "G30"]),
  -- ale tylko przejścia, którego zamek jeszcze nie zrobił: nowy poziom Dworu 6+ (w zabudowie albo w kolejce), gdy stary
  -- zapis nie miał Dworu 6+, wymaga G30. Zamek już w epoce II lub dalej nic nie traci (`age_locked` bez G30).
  -- Także przy pierwszym zapisie (INSERT): stary zapis to `private.start_buildings` z Dworem 1
  or (exists (select 1 from paid_new n where n.kind = 5 and n.level >= 6)
    and not exists (select 1 from paid_old o where o.kind = 5 and o.level >= 6)
    and not coalesce(jsonb_typeof(p_new -> 'research' -> 'done') = 'array'
      and (p_new -> 'research' -> 'done') @> '["G30"]'::jsonb, false))
  -- Odlewnia złota (#1038, ADR 0148): G31 to warunek przejścia II → III (TRANSITION_TECHS II → III = ["G6", "G31"]),
  -- tak samo tylko przejścia, którego zamek jeszcze nie zrobił: nowy poziom Dworu 11+ (w zabudowie albo w kolejce), gdy
  -- stary zapis nie miał Dworu 11+, wymaga G31. Zamek już w epoce III lub dalej nic nie traci (`age_locked` bez G31).
  or (exists (select 1 from paid_new n where n.kind = 5 and n.level >= 11)
    and not exists (select 1 from paid_old o where o.kind = 5 and o.level >= 11)
    and not coalesce(jsonb_typeof(p_new -> 'research' -> 'done') = 'array'
      and (p_new -> 'research' -> 'done') @> '["G31"]'::jsonb, false))
  -- Mennica (#1039, ADR 0148): G32 to warunek przejścia III → IV (TRANSITION_TECHS III → IV = ["A12", "G32"]), tak samo
  -- tylko przejścia, którego zamek jeszcze nie zrobił: nowy poziom Dworu 16+ (w zabudowie albo w kolejce), gdy stary zapis
  -- nie miał Dworu 16+, wymaga G32. Zamek już w epoce IV lub dalej nic nie traci (`age_locked` bez G32).
  or (exists (select 1 from paid_new n where n.kind = 5 and n.level >= 16)
    and not exists (select 1 from paid_old o where o.kind = 5 and o.level >= 16)
    and not coalesce(jsonb_typeof(p_new -> 'research' -> 'done') = 'array'
      and (p_new -> 'research' -> 'done') @> '["G32"]'::jsonb, false))
  -- Kantor (#1040, ADR 0148): G33 to warunek przejścia IV → V (TRANSITION_TECHS IV → V = ["O14", "G33"]), tak samo tylko
  -- przejścia, którego zamek jeszcze nie zrobił: nowy poziom Dworu 21+ (w zabudowie albo w kolejce), gdy stary zapis nie
  -- miał Dworu 21+, wymaga G33. Zamek już w epoce V nic nie traci (`age_locked` bez G33).
  or (exists (select 1 from paid_new n where n.kind = 5 and n.level >= 21)
    and not exists (select 1 from paid_old o where o.kind = 5 and o.level >= 21)
    and not coalesce(jsonb_typeof(p_new -> 'research' -> 'done') = 'array'
      and (p_new -> 'research' -> 'done') @> '["G33"]'::jsonb, false))
$$;

-- Wydatek i zwrot budowy: `build_paid` raz na zapis (było 4 razy).
create or replace function private.build_flow(p_old jsonb, p_new jsonb)
returns table(spend bigint[], refund bigint[])
language sql
immutable
set search_path = ''
as $$
  -- opłacone poziomy obu zapisów raz, a nie w każdym podzapytaniu
  with paid_new as materialized (select * from private.build_paid(p_new)),
  paid_old as materialized (select * from private.build_paid(p_old)),
  n as (select distinct x.id, x.kind, x.level from paid_new x),
  o as (select distinct x.id, x.kind, x.level from paid_old x),
  oq as (select distinct x.id, x.kind, x.level from paid_old x where x.queued
    and not exists (select 1 from paid_old y
      where not y.queued and y.id = x.id and y.kind = x.kind and y.level = x.level)),
  s as (select private.build_cost(n.kind, n.level) c from n
    where not exists (select 1 from o where o.id = n.id and o.kind = n.kind and o.level = n.level)),
  r as (select private.build_cost(oq.kind, oq.level) c from oq
    where not exists (select 1 from n where n.id = oq.id and n.kind = oq.kind and n.level = oq.level)),
  ns as (select distinct x.id, x.level, x.gold from private.segment_orders(p_new) x where x.gold > 0),
  os as (select distinct x.id, x.level, x.gold from private.segment_orders(p_old) x where x.gold > 0),
  sg as (select coalesce(sum(ns.gold), 0) g from ns
    where not exists (select 1 from os where os.id = ns.id and os.level = ns.level and os.gold = ns.gold)),
  rg as (select coalesce(sum(os.gold), 0) g from os
    where not exists (select 1 from ns where ns.id = os.id and ns.level = os.level and ns.gold = os.gold)
      and not exists (select 1 from private.castle_levels(p_new) b where b.id = os.id and b.level >= os.level))
  select
    array(select (coalesce((select sum(s.c[i]) from s), 0) + case when i = 4 then (select sg.g from sg)
        -- nowe miejsca kolejki (#447): cena miejsc ponad poprzedni zapis, bez zwrotu przy spadku
        + greatest(private.queue_slots_gold(private.queue_extra_slots(p_new))
          - private.queue_slots_gold(private.queue_extra_slots(p_old)), 0)
        -- nowe miejsca ponad limit budynków (#1025): przyjęte przez `castles_check_building_slots`, bez zwrotu
        + greatest(private.building_slots_gold(private.queue_building_slots(p_new))
          - private.building_slots_gold(private.queue_building_slots(p_old)), 0) else 0 end)::bigint
      from generate_series(1, 4) i order by i),
    array(select (coalesce((select sum(r.c[i]) from r), 0) + case when i = 4 then (select rg.g from rg) else 0 end)::bigint
      from generate_series(1, 4) i order by i)
$$;

-- Pozostałe wydatki: bez liczenia badań, gdy badania się nie zmieniły (np. samo szkolenie wojska).
create or replace function private.other_spend(p_old jsonb, p_new jsonb)
returns bigint[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  -- wydatek na badania czyta tylko `research`; ta sama część w obu zapisach to zero (ADR 0036)
  v_out bigint[] := case when private.castle_parts_same(p_old, p_new, array['research']) then array[0, 0, 0, 0]::bigint[]
    else private.research_spend(p_old, p_new) end;
  v_old bigint[] := private.army_paid(p_old);
  v_new bigint[] := private.army_paid(p_new);
  v_ot bigint[] := private.trap_counts(p_old);
  v_nt bigint[] := private.trap_counts(p_new);
  v_cost bigint[];
  v_scouts bigint;
begin
  for u in 0 .. private.unit_count() - 1 loop
    if v_new[u + 1] > v_old[u + 1] then
      v_cost := private.unit_res_cost(u);
      for i in 1 .. 4 loop
        v_out[i] := v_out[i] + (v_new[u + 1] - v_old[u + 1]) * v_cost[i];
      end loop;
    end if;
  end loop;
  for k in 0 .. 4 loop
    if v_nt[k + 1] > v_ot[k + 1] then
      v_cost := array(select (e #>> '{}')::bigint from jsonb_array_elements(
        '[[30, 0, 10, 0], [20, 20, 0, 0], [50, 0, 0, 0], [20, 0, 0, 0], [40, 0, 0, 0]]'::jsonb -> k) e);
      for i in 1 .. 4 loop
        v_out[i] := v_out[i] + (v_nt[k + 1] - v_ot[k + 1]) * v_cost[i];
      end loop;
    end if;
  end loop;
  -- nowa misja zwiadu: tylko gdy poprzedni zapis był bez misji (inna misja w miejscu starej to niepewny wydatek)
  if private.scouts_out(p_old) = 0 then
    v_scouts := private.scouts_out(p_new);
    v_out[3] := v_out[3] + 10 * v_scouts;
    v_out[4] := v_out[4] + 10 * v_scouts;
  end if;
  v_out[4] := v_out[4] + (select c.gold + 50 * c.restored
    from private.generals_change(p_old -> 'generals', p_new -> 'generals') c);
  return v_out;
end;
$$;
