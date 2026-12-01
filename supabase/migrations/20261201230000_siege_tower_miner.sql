-- Wieża oblężnicza i Górnik (#105 PR (c), ADR 0046): jednostki 27 i 28 oraz technologie A10 Wieże oblężnicze (III, wymaga A5)
-- i A30 Sztuka minierska (III, wymaga A6).
--
-- Wieża oblężnicza: epoka III, A10, Kuźnia (36), 150 drewna i 2 mokre skóry (9), bez ataku, utrzymanie 10, udźwig 0,
-- siła obrony 0. Górnik: epoka III, A30, Kuźnia, 15 żywności, utrzymanie 1, udźwig 5, siła obrony ze wzoru (walczy jak
-- lekka piechota). Liczby TYMCZASOWE (ADR 0046). Bez tej migracji zapis zamku z nowymi jednostkami albo z badaniem A10
-- lub A30 odpada (`unit_count`, `unit_rules`, `tech_tree`). Zachowanie w bitwie liczy na serwerze ten sam kod GDScript.
-- Manewry Wieża oblężnicza (#458) i Podkop (#460) jeszcze nie istnieją, więc `private.plan_techs_problem` się nie zmienia.
-- Starszy klient nie zna nowych jednostek ani technologii, więc jego zapisy przechodzą jak dotąd. Nowych danych o graczu nie ma.
--
-- Każda funkcja to najnowsza wersja z `20261201220000_artillery.sql` z dopisanymi jednostkami i technologiami.
-- `create or replace` zostawia uprawnienia; mimo to powtarzamy je jawnie: revoke dla wszystkich, a grant dla
-- service_role tylko tam, gdzie miały go wcześniejsze migracje. Liczby pilnują testy gry (`tests/test_siege_tower_miner.gd`
-- i testy zgodności tabel) po znacznikach, a pgTAP `supabase/tests/database/siege_tower_miner_test.sql`. Migrację wgrywa
-- się PRZED wydaniem klienta z #105 (c).
--
--   UNIT_COUNT = 29
--   CARRY = [5, 5, 5, 5, 5, 5, 10, 5, 5, 5, 10, 0, 5, 5, 10, 50, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0, 0, 0, 5]
--   UPKEEP = [1, 1, 1, 1, 1, 1, 2, 1, 1, 1, 2, 5, 1, 1, 2, 2, 1, 1, 2, 1, 1, 1, 4, 3, 5, 6, 8, 10, 1]
--   UNIT_CLASS = [0, 0, 2, 1, 4, 4, 3, 0, 1, 2, 3, -1, -1, 0, 4, 4, 1, 1, 2, 0, -1, -1, -1, -1, -1, -1, -1, -1, -1]
--   UNIT_COST = [[0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 10, 0], [0, 0, 15, 0], [0, 0, 10, 0], [0, 0, 20, 0], [60, 0, 0, 0], [0, 0, 10, 0], [0, 0, 5, 0], [0, 0, 15, 0], [40, 0, 0, 0], [0, 0, 20, 0], [0, 0, 20, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 10, 0], [15, 0, 10, 0], [50, 0, 0, 0], [40, 0, 0, 0], [60, 0, 0, 0], [80, 0, 0, 0], [120, 0, 0, 0], [150, 0, 0, 0], [0, 0, 15, 0]]
--   UNIT_GOODS_COST = [{"13": 1}, {"11": 2}, {"15": 1, "17": 20}, {"6": 1, "8": 1}, {"20": 2}, {"0": 2}, {"18": 1, "21": 1}, {"10": 1}, {"6": 1, "7": 1, "8": 1}, {"16": 1, "17": 20}, {"12": 1, "18": 1, "21": 1}, {"9": 2}, {}, {}, {"18": 1, "21": 1}, {"19": 1, "21": 1}, {"8": 1, "26": 1}, {"25": 1, "26": 1}, {"28": 1, "29": 10}, {"8": 1, "24": 1}, {}, {}, {"9": 2}, {"14": 1}, {}, {"23": 10}, {"23": 20}, {"9": 2}, {}]
--   UNIT_RULES = [[0, "", 18], [0, "", 18], [0, "", 20], [0, "A21", 19], [0, "A3", 14], [0, "S1", 22], [0, "A7", 17], [1, "", 18], [1, "A46", 19], [1, "A47", 20], [1, "A22", 17], [1, "A6", 18], [0, "", 18], [0, "", 18], [1, "S3", 22], [0, "", 17], [2, "A8", 19], [2, "A23", 19], [2, "A8", 20], [2, "A50", 18], [0, "", 18], [1, "A5", 18], [1, "A6", 18], [0, "A35", 18], [1, "A36", 18], [2, "A9", 36], [2, "A9", 36], [2, "A10", 36], [2, "A30", 36]]
--   TRAIN_TIME_S = [20, 20, 25, 40, 30, 30, 45, 25, 50, 35, 60, 90, 15, 10, 40, 45, 50, 60, 45, 30, 20, 25, 75, 60, 80, 100, 120, 150, 30]
--   TRAINING_SPEED_PERCENT = [100, 120, 140, 170, 200, 230, 260, 300, 340, 400, 460, 520, 590, 660, 740]
--   UNIT_POWER = [11, 8, 7, 11, 5, 0, 15, 11, 16, 8, 25, 50, 5, 6, 4, 0, 13, 16, 12, 12, 6, 7, 0, 0, 0, 0, 0, 0, 9]
--   GARRISON_UNIT_POWER = [12, 9, 7, 13, 6, 0, 16, 12, 18, 9, 27, 56, 5, 7, 5, 0, 15, 17, 13, 13, 6, 8, 0, 0, 0, 0, 0, 0, 10]
--   FORT_POWER = [3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 2, 3, 4, 6, 9, 11, 13, 16, 19, 22, 25, 28, 32, 36, 40, 4, 6, 8, 12, 18, 22, 27, 32, 38, 44, 50, 57, 64, 72, 80, 23, 25, 29, 34, 40, 46, 52, 58, 65, 73, 81, 89, 98, 108, 118, 3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60]
--   TECH_TREE = {"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A60": [0, []], "A61": [1, ["A60"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O5": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G25": [0, []], "G26": [1, ["G25"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]]}

-- Liczba rodzajów jednostek (UnitTypes.count()).
create or replace function private.unit_count()
returns integer
language sql
immutable
set search_path = ''
as $$ select 29 $$;

-- Capacity łupu jednej jednostki (UnitTypes.CARRY).
create or replace function private.unit_carry(unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[5, 5, 5, 5, 5, 5, 10, 5, 5, 5, 10, 0, 5, 5, 10, 50, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0, 0, 0, 5])[unit + 1], 0)
$$;

-- Utrzymanie jednej jednostki w żywności na godzinę (UnitTypes.UPKEEP).
create or replace function private.unit_upkeep(unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[1, 1, 1, 1, 1, 1, 2, 1, 1, 1, 2, 5, 1, 1, 2, 2, 1, 1, 2, 1, 1, 1, 4, 3, 5, 6, 8, 10, 1])[unit + 1], 0)
$$;

-- Klasa jednostki (UnitTypes.unit_class).
create or replace function private.unit_class(unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[0, 0, 2, 1, 4, 4, 3, 0, 1, 2, 3, -1, -1, 0, 4, 4, 1, 1, 2, 0, -1, -1, -1, -1, -1, -1, -1, -1, -1])[unit + 1], -1)
$$;

-- Koszt jednostki `p_unit` w surowcach (UnitTypes.resource_cost).
create or replace function private.unit_res_cost(p_unit integer)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  select array(select (e #>> '{}')::bigint from jsonb_array_elements(coalesce(
    '[[0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 10, 0], [0, 0, 15, 0], [0, 0, 10, 0], [0, 0, 20, 0], [60, 0, 0, 0], [0, 0, 10, 0], [0, 0, 5, 0], [0, 0, 15, 0], [40, 0, 0, 0], [0, 0, 20, 0], [0, 0, 20, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 10, 0], [15, 0, 10, 0], [50, 0, 0, 0], [40, 0, 0, 0], [60, 0, 0, 0], [80, 0, 0, 0], [120, 0, 0, 0], [150, 0, 0, 0], [0, 0, 15, 0]]'::jsonb
      -> p_unit, '[0, 0, 0, 0]'::jsonb)) e)
$$;

-- Towary za jedną jednostkę rodzaju `p_unit` (UnitTypes.goods_cost) jako {towar: ilość}; spoza tablicy {}.
create or replace function private.unit_goods_cost(p_unit integer)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select coalesce('[{"13": 1}, {"11": 2}, {"15": 1, "17": 20}, {"6": 1, "8": 1}, {"20": 2}, {"0": 2}, {"18": 1, "21": 1}, {"10": 1}, {"6": 1, "7": 1, "8": 1}, {"16": 1, "17": 20}, {"12": 1, "18": 1, "21": 1}, {"9": 2}, {}, {}, {"18": 1, "21": 1}, {"19": 1, "21": 1}, {"8": 1, "26": 1}, {"25": 1, "26": 1}, {"28": 1, "29": 10}, {"8": 1, "24": 1}, {}, {}, {"9": 2}, {"14": 1}, {}, {"23": 10}, {"23": 20}, {"9": 2}, {}]'::jsonb
    -> p_unit, '{}'::jsonb)
$$;

-- Jednostki: [epoka, technologia ("" = bez), budynek rekrutacji (BuildingTypes.Kind)], indeks = UnitTypes.Unit.
create or replace function private.unit_rules()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '[[0, "", 18], [0, "", 18], [0, "", 20], [0, "A21", 19], [0, "A3", 14], [0, "S1", 22], [0, "A7", 17], [1, "", 18], [1, "A46", 19], [1, "A47", 20], [1, "A22", 17], [1, "A6", 18], [0, "", 18], [0, "", 18], [1, "S3", 22], [0, "", 17], [2, "A8", 19], [2, "A23", 19], [2, "A8", 20], [2, "A50", 18], [0, "", 18], [1, "A5", 18], [1, "A6", 18], [0, "A35", 18], [1, "A36", 18], [2, "A9", 36], [2, "A9", 36], [2, "A10", 36], [2, "A30", 36]]'::jsonb
$$;

-- Czas szkolenia jednostki `p_unit` w budynku na poziomie `p_level` w ms (RecruitmentConfig.train_ms), poziomy do 15.
create or replace function private.train_ms(p_unit integer, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[20, 20, 25, 40, 30, 30, 45, 25, 50, 35, 60, 90, 15, 10, 40, 45, 50, 60, 45, 30, 20, 25, 75, 60, 80, 100, 120, 150, 30])[p_unit + 1], 0)::bigint
    * 1000 * 100 / (array[100, 120, 140, 170, 200, 230, 260, 300, 340, 400, 460, 520, 590, 660, 740])[least(greatest(p_level, 1), 15)]
$$;

-- Drzewko technologii: {kod: [epoka, [wymagane]]} (TechTree.TECHS), z A10 Wieże oblężnicze i A30 Sztuka minierska (#105 PR (c)).
create or replace function private.tech_tree()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A60": [0, []], "A61": [1, ["A60"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O5": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G25": [0, []], "G26": [1, ["G25"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]]}'::jsonb
$$;

-- Siła obrony zamku (Strength.defense) jak w `*_artillery.sql`; Wieża oblężnicza ma siłę 0, Górnik ze wzoru.
create or replace function private.defense_strength(p_castle jsonb, p_layout jsonb)
returns integer
language plpgsql
immutable
set search_path = ''
as $$
declare
  unit_power constant integer[] := array[11, 8, 7, 11, 5, 0, 15, 11, 16, 8, 25, 50, 5, 6, 4, 0, 13, 16, 12, 12, 6, 7, 0, 0, 0, 0, 0, 0, 9];
  garrison_power constant integer[] := array[12, 9, 7, 13, 6, 0, 16, 12, 18, 9, 27, 56, 5, 7, 5, 0, 15, 17, 13, 13, 6, 8, 0, 0, 0, 0, 0, 0, 10];
  trap_power constant integer[] := array[6, 4, 4, 4, 7];
  fort_power constant integer[] := array[3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 2, 3, 4, 6, 9, 11, 13, 16, 19, 22, 25, 28, 32, 36, 40, 4, 6, 8, 12, 18, 22, 27, 32, 38, 44, 50, 57, 64, 72, 80, 23, 25, 29, 34, 40, 46, 52, 58, 65, 73, 81, 89, 98, 108, 118, 3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60];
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
        and private.json_trunc_int(e.v -> 1) between 0 and 28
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
  -- powyżej 15 liczy się jak 15 (BattleConfig.building_hp), plac budowy (poziom 0) nie liczy się;
  -- Pomost strzelecki (PLATFORM = 40) ma w tablicy piąte miejsce (Strength.FORTS), za wieżą
  total := total + coalesce((
    select sum(fort_power[(case when b.kind = 40 then 4 else b.kind end) * 15 + least(b.lv, 15)])
    from (
      select distinct on (private.json_trunc_int(e.v -> 0)) private.json_trunc_int(e.v -> 1) as kind,
        private.json_trunc_int(e.v -> 2) as lv
      from jsonb_array_elements(case when jsonb_typeof(castle -> 'grid' -> 'buildings') = 'array'
        then castle -> 'grid' -> 'buildings' else '[]'::jsonb end) with ordinality as e(v, ord)
      where case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 7 else false end
        and private.json_trunc_int(e.v -> 0) is not null
      order by private.json_trunc_int(e.v -> 0), e.ord
    ) b
    where (b.kind between 0 and 3 or b.kind = 40) and b.lv >= 1
  ), 0);

  return least(total, 2147483647)::integer;
end;
$$;

revoke all on function private.unit_count() from public, anon, authenticated;
revoke all on function private.unit_carry(integer) from public, anon, authenticated;
revoke all on function private.unit_upkeep(integer) from public, anon, authenticated;
revoke all on function private.unit_class(integer) from public, anon, authenticated;
revoke all on function private.unit_res_cost(integer) from public, anon, authenticated;
revoke all on function private.unit_goods_cost(integer) from public, anon, authenticated;
revoke all on function private.unit_rules() from public, anon, authenticated;
revoke all on function private.train_ms(integer, bigint) from public, anon, authenticated;
revoke all on function private.tech_tree() from public, anon, authenticated;
revoke all on function private.defense_strength(jsonb, jsonb) from public, anon, authenticated;
grant execute on function private.unit_count() to service_role;
grant execute on function private.unit_carry(integer) to service_role;
grant execute on function private.unit_upkeep(integer) to service_role;
grant execute on function private.unit_class(integer) to service_role;
grant execute on function private.unit_rules() to service_role;
grant execute on function private.tech_tree() to service_role;
grant execute on function private.defense_strength(jsonb, jsonb) to service_role;
