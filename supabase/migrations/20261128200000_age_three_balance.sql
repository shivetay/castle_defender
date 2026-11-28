-- #104: szkielet epoki III (ADR 0022). Serwer powtarza liczby gry dla poziomów 11–15 (epoka III, III.1–III.5)
-- i przejście II → III.
--
-- Do tej pory poziomy kończyły się na 10 (`*_age_two_balance.sql`): funkcje przycinały poziom do 10, a zapis
-- z poziomem ponad 10 był odrzucany (`bad_building`). Teraz (decyzje właścicielki, #104, ADR 0022):
-- - epoka zamku (`private.castle_age`): 2 (epoka III) przy Dworze 11+ i zbadanych O1, G1, A7 oraz G6 Zaprawa
--   wapienna; 1 przy Dworze 6+ i O1, G1, A7, inaczej 0. Zapis z Dworem 11+ bez tych technologii jest odrzucany
--   (`private.castle_buildings_problem`, kod `age_locked`), a poziom ponad MAX_TOTAL_LEVEL = 15 to `bad_building`.
--   Technologie i jednostki z epoki wyższej niż epoka zamku dalej są odrzucane tymi samymi funkcjami co dotąd
--   (porównują epokę technologii z `private.castle_age`), więc epoka II zostaje dostępna w III;
-- - koszt i czas budowy to ta sama ciągła krzywa przez 15 poziomów narastająco (BuildConfig):
--   COST_PERCENT = [100, 150, 250, 400, 600, 850, 1150, 1500, 1950, 2500, 3200, 4000, 5000, 6200, 7600] procent kosztu poziomu 1
--   (dzielenie całkowite), TIME_MULT = [1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350] razy czas poziomu 1;
-- - umocnienia FORT_KINDS = [0, 1, 26, 2] (wał, palisada, fosa, brama) od epoki II biorą mnożnik ostatniego poziomu
--   poprzedniej epoki plus FORT_TIME_PERCENT = 50 procent przyrostu krzywej ponad ten poziom: w epoce II
--   90 + (TIME_MULT − 90) * 50 / 100, w epoce III 255 + (TIME_MULT − 420) * 50 / 100 (×320, 395, 485, 595, 720);
-- - Dwór: MANOR_COST = [[0, 0, 0, 0], [300, 200, 200, 0], [500, 350, 350, 0], [750, 550, 550, 0], [1000, 800, 800, 0], [1000, 1000, 1000, 0], [1300, 1100, 1100, 0], [1700, 1400, 1400, 0], [2200, 1800, 1800, 0], [2800, 2300, 2300, 0], [3500, 2900, 2900, 0], [4300, 3600, 3600, 0], [5300, 4400, 4400, 0], [6500, 5400, 5400, 0], [8000, 6600, 6600, 0]]
--   i MANOR_TIME_S = [0, 600, 3600, 14400, 43200, 50400, 64800, 86400, 108000, 144000, 172800, 201600, 230400, 259200, 302400];
-- - premie liczą się z poziomu do MAX_TOTAL_LEVEL = 15 (Ages.bonus_level): `private.castle_buildings`
--   przycina poziom do 0..15, a tablice per poziom mają 15 wartości:
--   PRODUCTION = {"4": [0, [60, 90, 120, 160, 200, 240, 280, 330, 380, 440, 500, 570, 640, 720, 800]], "16": [2, [40, 60, 80, 110, 140, 170, 200, 230, 270, 310, 350, 400, 450, 510, 570]], "28": [2, [60, 90, 120, 160, 200, 240, 280, 330, 380, 440, 500, 570, 640, 720, 800]], "30": [1, [40, 60, 80, 110, 140, 170, 200, 230, 270, 310, 350, 400, 450, 510, 570]]},
--   limit utrzymania z żywności FOOD_BASE = 20 plus FISHER_FOOD = [40, 60, 80, 110, 140, 170, 200, 230, 270, 310, 350, 400, 450, 510, 570]
--   i FARM_FOOD = [60, 90, 120, 160, 200, 240, 280, 330, 380, 440, 500, 570, 640, 720, 800],
--   wytwórcy LEVEL_PERCENT = [100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250] (także żywność Chaty
--   myśliwego, zużycie wejść i górna granica produkcji towarów),
--   Magazyn WAREHOUSE_CAPACITY = [500, 750, 1000, 1500, 2000, 2500, 3000, 3500, 4500, 6000, 7500, 9000, 11000, 13000, 15000],
--   Młyn MILL_FOOD_PERCENT = [4, 8, 12, 16, 20, 24, 28, 32, 36, 40] (poziomy 6–15),
--   tempo szkolenia TRAINING_SPEED_PERCENT = [100, 120, 140, 170, 200, 230, 260, 300, 340, 400, 460, 520, 590, 660, 740]
--   (czasy poziomu 1 bez zmian: TRAIN_TIME_S = [20, 20, 25, 40, 30, 30, 45, 25, 50, 35, 60, 90, 15, 10, 40, 45] sekund),
--   siła umocnień z wytrzymałości LEVEL_HP_PERCENT = [100, 150, 220, 320, 450, 560, 680, 810, 950, 1100, 1260, 1430, 1610, 1800, 2000]:
--   FORT_POWER = [3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 2, 3, 4, 6, 9, 11, 13, 16, 19, 22, 25, 28, 32, 36, 40, 4, 6, 8, 12, 18, 22, 27, 32, 38, 44, 50, 57, 64, 72, 80, 23, 25, 29, 34, 40, 46, 52, 58, 65, 73, 81, 89, 98, 108, 118]
--   (RAMPART = 0, PALISADE = 1, GATE = 2, TOWER = 3, po 15 poziomów każdy);
-- - limit armii (Recruitment.army_limit): Dwór ARMY_PER_MANOR_LEVEL_BY_AGE = [10, 8, 6] za każdy poziom epoki I, II
--   i III (najwyżej 120), Koszary ARMY_PER_BARRACKS_LEVEL = 2 za każdy poziom 1–15;
-- - limit pułapek LIMIT_PER_MANOR_LEVEL = 2 na poziom Dworu 1..15 (`private.trap_limit`);
-- - poziom zlecenia w kolejce 1..15 (`private.build_paid`, `private.segment_orders`, `private.queue_head_ms`)
--   i budowane poziomy do 15 (`private.build_need_ms`).
-- Garnizonu Dworu serwer nie liczy (jak dotąd), strefa obrony (ADR 0007) i najwyższy poziom doktryn
-- (`private.doctrine_max_level`: epoka III jak II) się nie zmieniają, a dobór PvP dalej idzie w tej samej epoce
-- (ADR 0010, `players.age` z `private.castle_age` przez `private.sync_player_age`).
--
-- Zgodność ze starszym klientem: starszy klient nie zbuduje poziomu 11 (jego gra kończy się na 10), więc jego
-- zapisy przechodzą jak dotąd. Wyższe premie są dla niego tylko hojniejsze. Migrację wgrywa się razem z wydaniem
-- klienta z #104 i podniesieniem `min_code` (ADR 0022, docs/PO-WYDANIU.md). Nowych danych o graczu nie ma.
--
-- Każda funkcja to najnowsza wersja z wcześniejszych migracji z nowymi tablicami i górną granicą 15.
-- `create or replace` zostawia uprawnienia; mimo to powtarzamy je jawnie: revoke dla wszystkich, a grant dla
-- service_role tylko tam, gdzie miały go wcześniejsze migracje. Liczby pilnują testy gry (`tests/test_age_three.gd`,
-- `tests/test_economy_growth.gd`, `tests/test_building_sanity.gd`, `tests/test_attack_limits.gd`, `tests/test_strength.gd`,
-- `tests/test_army_research_goods_sanity.gd`, `tests/test_mill.gd`, `tests/test_defense_sanity.gd`) po znacznikach
-- w komentarzach, a pgTAP `supabase/tests/database/age_three_balance_test.sql`.

-- Epoka zamku z zapisu: 2 przy Dworze (rodzaj 5, najniższe id jak BuildGrid.manor_id) na poziomie 11..15 i zbadanych
-- O1, G1, A7, G6; 1 przy Dworze 6+ i O1, G1, A7; inaczej 0 (jak w `*_castle_age.sql`, z epoką III).
create or replace function private.castle_age(p_castle jsonb)
returns smallint
language sql
immutable
set search_path = ''
as $$
  with m as (
    select coalesce((
        select least(greatest(private.json_int(x.e -> 2, -2147483648, 2147483647), 0), 15)
        from jsonb_array_elements(
            case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
              then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end) as x(e)
        where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end
          and private.json_int(x.e -> 1, 0, 2147483647) = 5
          and private.json_int(x.e -> 0, 1, 2147483647) is not null
          and private.json_int(x.e -> 2, -2147483648, 2147483647) is not null
        order by private.json_int(x.e -> 0, 1, 2147483647)
        limit 1), 0) as level,
      jsonb_typeof(p_castle -> 'research' -> 'done') = 'array' as has_done
  )
  select case
    when m.level >= 11 and m.has_done and (p_castle -> 'research' -> 'done') @> '["O1", "G1", "A7", "G6"]'::jsonb
      then 2::smallint
    when m.level >= 6 and m.has_done and (p_castle -> 'research' -> 'done') @> '["O1", "G1", "A7"]'::jsonb
      then 1::smallint
    else 0::smallint
  end
  from m
$$;

-- Kod problemu z poziomami budynków w zapisie albo null (jak w `*_market.sql`), z poziomami do 15 i przejściem II → III.
create or replace function private.castle_buildings_problem(p_castle jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_manor_id bigint;
  v_manor bigint;
begin
  if exists (select 1 from private.castle_levels(p_castle) b where b.level < 0 or b.level > 15) then
    return 'bad_building';
  end if;
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 32 and b.level between 1 and 5) then
    return 'bad_building';
  end if;
  -- Targ: jeden, poziom 1 (bez placu budowy, bez poziomów)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 33 and b.level <> 1)
      or (select count(*) from private.castle_levels(p_castle) b where b.kind = 33) > 1 then
    return 'bad_building';
  end if;
  select b.id, greatest(b.level, 1) into v_manor_id, v_manor
  from private.castle_levels(p_castle) b where b.kind = 5 order by b.id limit 1;
  v_manor := coalesce(v_manor, 1);
  if exists (select 1 from private.castle_levels(p_castle) b
      where b.id is distinct from v_manor_id
        and b.level > case when b.kind in (21, 23, 33) then 1 else v_manor end) then
    return 'building_over_manor';
  end if;
  if v_manor >= 6 and not (jsonb_typeof(p_castle -> 'research' -> 'done') = 'array'
      and (p_castle -> 'research' -> 'done') @> '["O1", "G1", "A7"]'::jsonb) then
    return 'age_locked';
  end if;
  -- TRANSITION_TECHS II → III = ["G6"]
  if v_manor >= 11 and not (jsonb_typeof(p_castle -> 'research' -> 'done') = 'array'
      and (p_castle -> 'research' -> 'done') @> '["G6"]'::jsonb) then
    return 'age_locked';
  end if;
  return null;
end;
$$;

-- Budynki z zapisu zamku jak po BuildGrid.load_data: pierwszy wpis danego id, poziom 0..15.
create or replace function private.castle_buildings(p_castle jsonb)
returns table (id bigint, kind bigint, level integer)
language sql
immutable
set search_path = ''
as $$
  select distinct on (b.id) b.id, b.kind, least(greatest(b.lvl, 0), 15)::integer
  from (
    select private.json_int(x.e -> 0, 1, 2147483647) as id,
      private.json_int(x.e -> 1, 0, 2147483647) as kind,
      private.json_int(x.e -> 2, -2147483648, 2147483647) as lvl,
      x.ord
    from jsonb_array_elements(
        case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
          then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end)
      with ordinality as x(e, ord)
    -- case, bo `and` w where nie gwarantuje kolejności, a jsonb_array_length na skalarze rzuca błąd
    where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end
  ) b
  where b.id is not null and b.kind is not null and b.lvl is not null
  order by b.id, b.ord
$$;

-- Limit miejsc w armii (Recruitment.army_limit): Dwór o najniższym id co najmniej poziom 1 (10 za poziomy 1–5,
-- 8 za poziomy 6–10, 6 za poziomy 11–15), plus poziomy wszystkich Koszar razy 2.
create or replace function private.army_limit(p_castle jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((select 10 * least(greatest(b.level, 1), 5) + 8 * least(greatest(b.level - 5, 0), 5)
        + 6 * least(greatest(b.level - 10, 0), 5)
      from private.castle_buildings(p_castle) b where b.kind = 5 order by b.id limit 1), 10)
    + 2 * coalesce((select sum(b.level) from private.castle_buildings(p_castle) b where b.kind = 18), 0)::integer
$$;

-- Premia Młyna do żywności w punktach procentowych z poziomu najwyższego Młyna (0 poniżej poziomu 6), poziomy 6–15.
create or replace function private.mill_food_percent(p_level integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((select (array[4, 8, 12, 16, 20, 24, 28, 32, 36, 40])[least(m.level - 5, 10)]
    from (select p_level as level) m where m.level >= 6), 0)
$$;

-- Limit utrzymania (żywność na godzinę) jak w `*_mill.sql`, ze stawkami Rybaka i Pola do poziomu 15.
create or replace function private.food_production(p_castle jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select ((20 + coalesce((select sum(case b.kind
          when 16 then (array[40, 60, 80, 110, 140, 170, 200, 230, 270, 310, 350, 400, 450, 510, 570])[b.level]
          when 28 then (array[60, 90, 120, 160, 200, 240, 280, 330, 380, 440, 500, 570, 640, 720, 800])[b.level]
          else 0 end)
        from private.castle_buildings(p_castle) b where b.kind in (16, 28) and b.level >= 1), 0))
      * (100 + case when private.tech_level(p_castle, 'G2') >= 1
          then 15 + 5 * (private.tech_level(p_castle, 'G2') - 1) else 0 end
        + case when private.castle_ruler_perk(p_castle) in (3, 4) then 10 else 0 end
        + private.mill_food_percent((select max(b.level) from private.castle_buildings(p_castle) b where b.kind = 32)))
      / 100)::integer
$$;

-- Górna granica produkcji jak w `*_mill.sql`, ze stawkami i tempem wytwórców do poziomu 15.
create or replace function private.production_max(p_old jsonb, p_new jsonb)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  with b as (select * from private.buildings_max(p_old, p_new)),
  raw as (
    select r, (array[20, 20, 20, 0])[r + 1] + coalesce((select sum((p.v -> 1 ->> (b.level - 1))::bigint)
        from b join jsonb_each('{"4": [0, [60, 90, 120, 160, 200, 240, 280, 330, 380, 440, 500, 570, 640, 720, 800]], "16": [2, [40, 60, 80, 110, 140, 170, 200, 230, 270, 310, 350, 400, 450, 510, 570]], "28": [2, [60, 90, 120, 160, 200, 240, 280, 330, 380, 440, 500, 570, 640, 720, 800]], "30": [1, [40, 60, 80, 110, 140, 170, 200, 230, 270, 310, 350, 400, 450, 510, 570]]}'::jsonb) p(k, v)
          on p.k = b.kind::text and (p.v ->> 0)::integer = r), 0) as amount
    from generate_series(0, 3) r
  ), bonus as (
    select r, coalesce((select sum((t.v ->> 1)::integer
          + 5 * (greatest(private.tech_level(p_old, t.k), private.tech_level(p_new, t.k)) - 1))
        from jsonb_each('{"G1": [0, 20], "G2": [2, 15]}'::jsonb) t(k, v)
        where (t.v ->> 0)::integer = r
          and greatest(private.tech_level(p_old, t.k), private.tech_level(p_new, t.k)) >= 1), 0)
      + case when private.castle_ruler_perk(p_old) in (3, 4) or private.castle_ruler_perk(p_new) in (3, 4)
          then 10 else 0 end
      + case when r = 2 then private.mill_food_percent((select max(b.level) from b where b.kind = 32)) else 0 end as percent
    from generate_series(0, 3) r
  )
  select array(
    select raw.amount * (100 + bonus.percent) / 100
      -- HUNTER_FOOD = 2 na cykl, 6 cykli na godzinę na poziomie 1 razy LEVEL_PERCENT
      + case when raw.r = 2 then coalesce((select sum(2 * (6 * (array[100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250])[b.level] / 100))
          from b where b.kind = 6), 0) else 0 end
    from raw join bonus on bonus.r = raw.r
    order by raw.r)::bigint[]
$$;

-- Górna granica zużycia jak w `*_age_two_balance.sql`, z tempem wytwórców do poziomu 15.
create or replace function private.consumption_max(p_old jsonb, p_new jsonb)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  with b as (select * from private.buildings_max(p_old, p_new)),
  rec as (
    select (e ->> 0)::bigint as kind, (e ->> 1)::integer as min_level, (e ->> 2)::bigint as cph, e -> 3 as ins
    from jsonb_array_elements('[[9, 1, 3, {"0": 3, "1": 1}], [9, 1, 3, {"0": 2, "1": 1}], [9, 1, 2, {"0": 2, "1": 2}], [9, 1, 2, {"0": 5, "1": 1}], [11, 1, 2, {"0": 3}], [11, 3, 1, {"0": 4}], [12, 1, 3, {"0": 1}], [8, 1, 2, {"0": 1}], [8, 1, 2, {"0": 2}], [13, 1, 2, {"0": 1}], [14, 1, 3, {"0": 4}], [17, 1, 1, {"2": 10}]]'::jsonb) e
  )
  select array(
    select coalesce((select sum(rec.cph * (array[100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250])[b.level] / 100 * (rec.ins ->> r::text)::bigint)
        from rec join b on b.kind = rec.kind and b.level >= rec.min_level
        where rec.ins ? r::text), 0)
      + case when r = 2 then greatest(private.upkeep_all(p_old), private.upkeep_all(p_new)) else 0 end
    from generate_series(0, 3) r order by r)::bigint[]
$$;

-- Pojemność drewna, kamienia i żywności z zapisu zamku (Economy.capacities_for), Magazyn do poziomu 15.
create or replace function private.castle_capacity(p_castle jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select (1000 + coalesce((select sum((array[500, 750, 1000, 1500, 2000, 2500, 3000, 3500, 4500, 6000, 7500, 9000, 11000, 13000, 15000])[b.level])
      from private.castle_buildings(p_castle) b where b.kind = 25 and b.level >= 1), 0))::integer
$$;

-- Koszt poziomu `p_level` (narastająco, 1..15) budynku `p_kind` (BuildConfig.cost) jak w `*_mill.sql`, z krzywą do 15.
create or replace function private.build_cost(p_kind bigint, p_level bigint)
returns bigint[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_lv integer := least(greatest(p_level, 1), 15)::integer;
  v_base jsonb;
  v_percent bigint;
begin
  if p_kind = 5 then
    return array(select (e #>> '{}')::bigint from jsonb_array_elements(
      ('[[0, 0, 0, 0], [300, 200, 200, 0], [500, 350, 350, 0], [750, 550, 550, 0], [1000, 800, 800, 0], [1000, 1000, 1000, 0], [1300, 1100, 1100, 0], [1700, 1400, 1400, 0], [2200, 1800, 1800, 0], [2800, 2300, 2300, 0], [3500, 2900, 2900, 0], [4300, 3600, 3600, 0], [5300, 4400, 4400, 0], [6500, 5400, 5400, 0], [8000, 6600, 6600, 0]]'::jsonb
        -> (v_lv - 1))) e);
  end if;
  v_base := '{"0": [10, 0, 10, 0], "1": [20, 0, 5, 0], "2": [60, 20, 20, 0], "3": [120, 40, 40, 0], "4": [80, 0, 30, 0], "6": [60, 0, 20, 0], "7": [80, 20, 20, 0], "8": [100, 20, 30, 0], "9": [80, 20, 20, 0], "10": [60, 0, 20, 0], "11": [100, 0, 30, 0], "12": [80, 10, 20, 0], "13": [90, 0, 30, 0], "14": [60, 40, 10, 0], "15": [30, 0, 20, 0], "16": [70, 0, 10, 0], "17": [100, 20, 40, 0], "18": [100, 20, 40, 0], "19": [140, 30, 40, 0], "20": [120, 10, 40, 0], "21": [150, 60, 40, 0], "22": [120, 20, 40, 10], "24": [100, 40, 30, 0], "25": [100, 40, 0, 0], "26": [5, 0, 15, 0], "27": [60, 40, 40, 0], "28": [60, 0, 20, 0], "29": [40, 30, 10, 0], "30": [100, 0, 30, 0], "31": [100, 20, 30, 0], "32": [120, 60, 20, 0]}'::jsonb
    -> p_kind::text;
  if v_base is null then
    return array[0, 0, 0, 0]::bigint[];
  end if;
  v_percent := (array[100, 150, 250, 400, 600, 850, 1150, 1500, 1950, 2500, 3200, 4000, 5000, 6200, 7600])[v_lv];
  return array(select (v_base ->> i)::bigint * v_percent / 100 from generate_series(0, 3) i order by i);
end;
$$;

-- Czas budowy poziomu `p_level` (narastająco, 1..15) w ms jak BuildConfig.time_ms; umocnienia od epoki II z połową
-- przyrostu krzywej ponad ostatni poziom poprzedniej epoki (255 to mnożnik umocnienia na poziomie 10).
create or replace function private.build_time_ms(p_kind bigint, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case
    when p_level < 1 or p_level > 15 then 0::bigint
    when p_kind = 5 then (array[0, 600, 3600, 14400, 43200, 50400, 64800, 86400, 108000, 144000, 172800, 201600, 230400, 259200, 302400])[p_level]::bigint * 1000
    else coalesce((array[5, 10, 30, 60, 45, 0, 40, 50, 60, 50, 40, 60, 50, 60, 45, 30, 40, 60, 60, 75, 70, 90, 70, 0, 60, 45, 5, 60, 40, 30, 50, 50, 50])[p_kind + 1], 0)::bigint
      * case when p_kind in (0, 1, 26, 2) and p_level > 10
          then 255 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350])[p_level] - 420) * 50 / 100
        when p_kind in (0, 1, 26, 2) and p_level > 5
          then 90 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350])[p_level] - 90) * 50 / 100
          else (array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350])[p_level] end * 1000
  end
$$;

-- Czas budowy (ms) poziomów, które przybyły w `p_new` względem `p_old` (jak w `*_mill.sql`), poziomy do 15.
create or replace function private.build_need_ms(p_old jsonb, p_new jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce(sum(private.build_time_ms(n.kind, l)), 0)::bigint
  from private.castle_levels(p_new) n
  left join private.castle_levels(p_old) o on o.id = n.id and o.kind = n.kind
  cross join lateral generate_series(greatest(greatest(coalesce(o.level, 0), 0) + 1,
    case when n.kind = 32 then 6 else 1 end), least(n.level, 15)) as l
$$;

-- Zlecenia odcinków w kolejce (jak w `*_wall_segment_upgrades.sql`), z poziomem zlecenia 1..15.
create or replace function private.segment_orders(p_castle jsonb)
returns table (pos bigint, id bigint, kind bigint, level bigint, extra_ids bigint[], gold bigint)
language sql
immutable
set search_path = ''
as $$
  with q as (
    select o.ord - 1 as pos, o.e, private.json_int(o.e -> 'building_id', 1, 2147483647) as id,
      private.json_int(o.e -> 'level', 1, 15) as level
    from jsonb_array_elements(case when jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'
        then p_castle -> 'queue' -> 'orders' else '[]'::jsonb end) with ordinality as o(e, ord)
    where jsonb_typeof(o.e) = 'object'
  ),
  s as (
    select q.pos, b.id, b.kind, q.level,
      coalesce((
        select array_agg(x.id order by x.first)
        from (
          select xb.id, min(x.ord) as first
          from jsonb_array_elements(case when jsonb_typeof(q.e -> 'extra_ids') = 'array'
              then q.e -> 'extra_ids' else '[]'::jsonb end) with ordinality as x(v, ord)
          join private.castle_levels(p_castle) xb on xb.id = private.json_int(x.v, 1, 2147483647)
          where xb.kind = b.kind and xb.id <> b.id
          group by xb.id
          order by min(x.ord)
          limit 2
        ) x), '{}'::bigint[]) as extra_ids
    from q
    join private.castle_levels(p_castle) b on b.id = q.id
    where q.level is not null and b.kind in (0, 1)
  )
  select s.pos, s.id, s.kind, s.level, s.extra_ids,
    -- SEGMENT_GOLD = [0, 2, 5], tylko przy postawieniu
    case when s.level = 1 then (array[0, 2, 5])[cardinality(s.extra_ids) + 1] else 0 end::bigint
  from s
$$;

-- Poziomy opłacone w zapisie (jak w `*_wall_segments.sql`), poziomy i zlecenia do 15.
create or replace function private.build_paid(p_castle jsonb)
returns table (id bigint, kind bigint, level bigint, queued boolean)
language sql
immutable
set search_path = ''
as $$
  select b.id, b.kind, l::bigint, false
  from private.castle_levels(p_castle) b
  cross join lateral generate_series(case when b.kind = 32 then 6 else 1 end, least(greatest(b.level, 0), 15)) as l
  union
  select b.id, b.kind, q.level, true
  from (
    select private.json_int(o -> 'building_id', 1, 2147483647) as id, private.json_int(o -> 'level', 1, 15) as level
    from jsonb_array_elements(case when jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'
        then p_castle -> 'queue' -> 'orders' else '[]'::jsonb end) o
    where jsonb_typeof(o) = 'object'
  ) q
  join private.castle_levels(p_castle) b on b.id = q.id
  where q.level is not null
  union
  select x.id, s.kind, s.level, true
  from private.segment_orders(p_castle) s
  cross join lateral unnest(s.extra_ids) as x(id)
$$;

-- Pełny czas zlecenia w toku (jak w `*_wall_segments.sql`), poziom zlecenia do 15.
create or replace function private.queue_head_ms(p_castle jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce((
    select private.build_time_ms(b.kind, private.json_int(q.o -> 'level', 1, 15))
      * (1 + coalesce((select cardinality(s.extra_ids) from private.segment_orders(p_castle) s where s.pos = 0), 0))
    from (select p_castle -> 'queue' -> 'orders' -> 0 as o) q
    join private.castle_levels(p_castle) b on b.id = private.json_int(q.o -> 'building_id', 1, 2147483647)
    where jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'), 0)
$$;

-- Plan produkcji towarów jak w `*_age_two_balance.sql`, z tempem wytwórców do poziomu 15.
create or replace function private.goods_plan(p_old jsonb, p_new jsonb)
returns table (good integer, inc bigint, rate bigint, cap bigint)
language sql
immutable
set search_path = ''
as $$
  with b as (
    select x.id, x.kind, max(x.level) as lvl
    from (select * from private.castle_levels(p_old) union all select * from private.castle_levels(p_new)) x
    where x.level >= 1
    group by x.id, x.kind
  ), r as (
    select e.ord, (e.v ->> 0)::bigint as kind, (e.v ->> 1)::bigint as min_level, (e.v ->> 2)::bigint as cph, e.v -> 3 as outs
    from jsonb_array_elements(private.goods_recipes()) with ordinality as e(v, ord)
  ), p as (
    select r.ord, r.outs, sum(r.cph * (array[100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250])[least(b.lvl, 15)] / 100) as per_hour
    from r join b on b.kind = r.kind and b.lvl >= r.min_level
    group by r.ord, r.outs
  ), g as (
    select o.key::integer as good, sum(p.per_hour * (o.value #>> '{}')::bigint) as rate,
      sum((o.value #>> '{}')::bigint) * 3600000 as cap
    from p cross join lateral jsonb_each(p.outs) o
    where p.per_hour > 0
    group by 1
  )
  select s.g, (private.goods_amounts(p_new))[s.g + 1] - (private.goods_amounts(p_old))[s.g + 1],
    coalesce(g.rate, 0)::bigint, coalesce(g.cap, 0)::bigint
  from generate_series(0, 21) s(g)
  left join g on g.good = s.g
  order by s.g
$$;

-- Czas szkolenia jednostki `p_unit` w budynku na poziomie `p_level` w ms (RecruitmentConfig.train_ms), poziomy do 15.
create or replace function private.train_ms(p_unit integer, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[20, 20, 25, 40, 30, 30, 45, 25, 50, 35, 60, 90, 15, 10, 40, 45])[p_unit + 1], 0)::bigint
    * 1000 * 100 / (array[100, 120, 140, 170, 200, 230, 260, 300, 340, 400, 460, 520, 590, 660, 740])[least(greatest(p_level, 1), 15)]
$$;

-- Najwięcej pułapek w zamku: LIMIT_PER_MANOR_LEVEL = 2 na poziom Dworu (rodzaj 5, najniższe id, 1..15; bez Dworu 1).
create or replace function private.trap_limit(p_castle jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select 2 * least(greatest(coalesce((select b.level from private.castle_levels(p_castle) b
      where b.kind = 5 order by b.id limit 1), 1), 1), 15)
$$;

-- Siła obrony celu jak w `*_age_two_balance.sql`, z umocnieniami do poziomu 15.
create or replace function private.defense_strength(p_castle jsonb, p_layout jsonb)
returns integer
language plpgsql
immutable
set search_path = ''
as $$
declare
  unit_power constant integer[] := array[11, 8, 7, 11, 5, 0, 15, 11, 16, 8, 25, 50, 5, 6, 4, 0];
  garrison_power constant integer[] := array[12, 9, 7, 13, 6, 0, 16, 12, 18, 9, 27, 56, 5, 7, 5, 0];
  trap_power constant integer[] := array[6, 4, 4, 4, 7];
  fort_power constant integer[] := array[3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 2, 3, 4, 6, 9, 11, 13, 16, 19, 22, 25, 28, 32, 36, 40, 4, 6, 8, 12, 18, 22, 27, 32, 38, 44, 50, 57, 64, 72, 80, 23, 25, 29, 34, 40, 46, 52, 58, 65, 73, 81, 89, 98, 108, 118];
  castle jsonb := case when jsonb_typeof(p_castle) = 'object' then p_castle else '{}'::jsonb end;
  layout jsonb;
  garrison bigint[];
  total bigint := 0;
begin
  -- układ obrony z defense_layouts, a bez wiersza obrona z zapisu zamku (jak w grze)
  layout := case
    when jsonb_typeof(p_layout) = 'object' then p_layout
    when jsonb_typeof(castle -> 'defense') = 'object' then castle -> 'defense'
    else '{}'::jsonb end;

  -- garnizon: ostatni poprawny rozkaz oddziału [id, zadanie, x, y, …] decyduje (DefensePlan.from_dict)
  select coalesce(array_agg(o.id), '{}') into garrison
  from (
    select distinct on (private.json_trunc_int(e.v -> 0)) private.json_trunc_int(e.v -> 0) as id, private.json_trunc_int(e.v -> 1) as task
    from jsonb_array_elements(case when jsonb_typeof(layout -> 'orders') = 'array'
      then layout -> 'orders' else '[]'::jsonb end) with ordinality as e(v, ord)
    where case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 4 else false end
      and private.json_trunc_int(e.v -> 0) > 0
      and private.json_trunc_int(e.v -> 1) between 0 and 6
    order by private.json_trunc_int(e.v -> 0), e.ord desc
  ) o
  where o.task = 6;

  -- załoga: oddziały [id, rodzaj, liczba], pierwszy wpis danego id, liczba 0..SQUAD_SIZE (Recruitment.load_data)
  total := total + coalesce((
    select sum(least(greatest(s.n, 0), 10)
      * case when s.id = any (garrison) then garrison_power[s.unit + 1] else unit_power[s.unit + 1] end)
    from (
      select distinct on (private.json_trunc_int(e.v -> 0)) private.json_trunc_int(e.v -> 0) as id,
        private.json_trunc_int(e.v -> 1) as unit, private.json_trunc_int(e.v -> 2) as n
      from jsonb_array_elements(case when jsonb_typeof(castle -> 'recruitment' -> 'squads') = 'array'
        then castle -> 'recruitment' -> 'squads' else '[]'::jsonb end) with ordinality as e(v, ord)
      where case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 3 else false end
        and private.json_trunc_int(e.v -> 0) > 0
        and private.json_trunc_int(e.v -> 1) between 0 and 15
        and private.json_trunc_int(e.v -> 2) is not null
      order by private.json_trunc_int(e.v -> 0), e.ord
    ) s
  ), 0);

  -- pułapki [rodzaj, x, y, …]: pierwsza na danej kratce (DefensePlan.from_dict)
  total := total + coalesce((
    select sum(trap_power[t.kind + 1])
    from (
      select distinct on (private.json_trunc_int(e.v -> 1), private.json_trunc_int(e.v -> 2)) private.json_trunc_int(e.v -> 0) as kind
      from jsonb_array_elements(case when jsonb_typeof(layout -> 'traps') = 'array'
        then layout -> 'traps' else '[]'::jsonb end) with ordinality as e(v, ord)
      where case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 3 else false end
        and private.json_trunc_int(e.v -> 0) between 0 and 4
        and private.json_trunc_int(e.v -> 1) is not null
        and private.json_trunc_int(e.v -> 2) is not null
      order by private.json_trunc_int(e.v -> 1), private.json_trunc_int(e.v -> 2), e.ord
    ) t
  ), 0);

  -- umocnienia: budynki [id, rodzaj, poziom, x, y, szer., wys.], pierwszy wpis danego id; poziom
  -- powyżej 15 liczy się jak 15 (BattleConfig.building_hp), plac budowy (poziom 0) nie liczy się
  total := total + coalesce((
    select sum(fort_power[b.kind * 15 + least(b.lv, 15)])
    from (
      select distinct on (private.json_trunc_int(e.v -> 0)) private.json_trunc_int(e.v -> 1) as kind,
        private.json_trunc_int(e.v -> 2) as lv
      from jsonb_array_elements(case when jsonb_typeof(castle -> 'grid' -> 'buildings') = 'array'
        then castle -> 'grid' -> 'buildings' else '[]'::jsonb end) with ordinality as e(v, ord)
      where case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 7 else false end
        and private.json_trunc_int(e.v -> 0) is not null
      order by private.json_trunc_int(e.v -> 0), e.ord
    ) b
    where b.kind between 0 and 3 and b.lv >= 1
  ), 0);

  return least(total, 2147483647)::integer;
end;
$$;

-- Uprawnienia jak przed tą migracją: revoke dla wszystkich funkcji, a jawny grant dla service_role tylko tam,
-- gdzie miały go wcześniejsze migracje (create or replace zachowuje dotychczasowe ACL pozostałych).
revoke all on function private.castle_age(jsonb) from public, anon, authenticated;
revoke all on function private.castle_buildings_problem(jsonb) from public, anon, authenticated;
revoke all on function private.castle_buildings(jsonb) from public, anon, authenticated;
revoke all on function private.army_limit(jsonb) from public, anon, authenticated;
revoke all on function private.mill_food_percent(integer) from public, anon, authenticated;
revoke all on function private.food_production(jsonb) from public, anon, authenticated;
revoke all on function private.production_max(jsonb, jsonb) from public, anon, authenticated;
revoke all on function private.consumption_max(jsonb, jsonb) from public, anon, authenticated;
revoke all on function private.castle_capacity(jsonb) from public, anon, authenticated;
revoke all on function private.build_cost(bigint, bigint) from public, anon, authenticated;
revoke all on function private.build_time_ms(bigint, bigint) from public, anon, authenticated;
revoke all on function private.build_need_ms(jsonb, jsonb) from public, anon, authenticated;
revoke all on function private.segment_orders(jsonb) from public, anon, authenticated;
revoke all on function private.build_paid(jsonb) from public, anon, authenticated;
revoke all on function private.queue_head_ms(jsonb) from public, anon, authenticated;
revoke all on function private.goods_plan(jsonb, jsonb) from public, anon, authenticated;
revoke all on function private.train_ms(integer, bigint) from public, anon, authenticated;
revoke all on function private.trap_limit(jsonb) from public, anon, authenticated;
revoke all on function private.defense_strength(jsonb, jsonb) from public, anon, authenticated;
grant execute on function private.castle_age(jsonb) to service_role;
grant execute on function private.castle_buildings_problem(jsonb) to service_role;
grant execute on function private.castle_buildings(jsonb) to service_role;
grant execute on function private.army_limit(jsonb) to service_role;
grant execute on function private.mill_food_percent(integer) to service_role;
grant execute on function private.food_production(jsonb) to service_role;
grant execute on function private.castle_capacity(jsonb) to service_role;
grant execute on function private.defense_strength(jsonb, jsonb) to service_role;
