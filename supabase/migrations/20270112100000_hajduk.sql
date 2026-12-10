-- Hajduk (#961, ADR 0131): lekka piechota epoki V (4), klasa lekka (0), rodzaj jednostki 39.
--
-- Szkolą go Kwatery (BARRACKS = 18) po A56 Hajducy; A56 jest już w drzewku (`private.tech_tree` z `*_age_five_techs.sql`,
-- epoka V, wymaga A55), więc drzewko się nie zmienia. Koszt: 19 żywności, hakownica (30) jako rusznica, miecz (24) jako
-- szabla, 5 kul (34) i proch (35); utrzymanie 1 żywności na godzinę i udźwig 5 jak lekka piechota, szkolenie 35 s, siła
-- obrony 17 (w garnizonie 19). Liczby TYMCZASOWE. Bez tej migracji zapis zamku z Hajdukiem odpada (`unit_count`,
-- `unit_rules`). Zamek epoki niższej niż V i zamek bez A56 dostaje odmowę tych samych reguł co dotąd (epoka i technologia
-- z `private.unit_rules`). Salwę (pierwszy strzał z 4 kratek, potem szabla wręcz) liczy na serwerze ten sam kod GDScript,
-- więc wydanie dostaje nowy `sim_version`. Starszy klient nie zna Hajduka, więc jego zapisy przechodzą jak dotąd.
-- Nowych danych o graczu nie ma.
--
-- Funkcje to najnowsze wersje z `20261222100000_harcownik.sql` (liczba, udźwig, klasa, reguły),
-- `20261229100000_army_scale.sql` (utrzymanie, surowce, towary) i `20270107100000_age_five_balance.sql` (czas szkolenia
-- z poziomami do 25, siła obrony) z dopisaną jednostką 39. `private.unit_goods_cost_at`, bilans zbrojowni i plan
-- szkolenia (`private.train_plan`) biorą dane z tych funkcji, więc się nie zmieniają. `create or replace` zostawia
-- uprawnienia; mimo to powtarzamy je jawnie: revoke dla wszystkich, a grant dla service_role tylko tam, gdzie miały go
-- wcześniejsze migracje. Liczby pilnują testy gry (`tests/test_hajduk.gd` i testy zgodności tabel) po znacznikach,
-- a pgTAP `supabase/tests/database/hajduk_test.sql`. Migrację wgrywa się PO `*_foundry.sql` i PRZED wydaniem klienta
-- z #961.
--
-- Tablice jednostek (indeks = UnitTypes.Unit):
--   UNIT_COUNT = 40
--   CARRY = [5, 5, 5, 5, 5, 5, 10, 5, 5, 5, 10, 0, 5, 5, 10, 50, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0, 0, 0, 5, 5, 5, 5, 5, 0, 0, 0, 0, 10, 10, 5]
--   UPKEEP = [1, 1, 1, 1, 1, 1, 2, 1, 1, 1, 2, 5, 1, 1, 2, 2, 1, 1, 3, 1, 1, 1, 4, 3, 5, 6, 8, 10, 1, 1, 3, 1, 1, 4, 6, 8, 4, 2, 2, 1]
--   UNIT_CLASS = [0, 0, 2, 1, 4, 4, 3, 0, 1, 2, 3, -1, -1, 0, 4, 4, 1, 1, 2, 0, -1, -1, -1, -1, -1, -1, -1, -1, -1, 1, 2, 0, 4, -1, -1, -1, -1, 3, 3, 0]
--   UNIT_COST = [[0, 0, 13, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 20, 0], [60, 0, 0, 0], [0, 0, 10, 0], [0, 0, 6, 0], [0, 0, 15, 0], [40, 0, 0, 0], [0, 0, 20, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 19, 0], [0, 0, 10, 0], [15, 0, 10, 0], [50, 0, 0, 0], [40, 0, 0, 0], [60, 0, 0, 0], [80, 0, 0, 0], [120, 0, 0, 0], [150, 0, 0, 0], [0, 0, 15, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 13, 0], [0, 0, 15, 0], [60, 0, 0, 0], [80, 0, 0, 0], [150, 0, 0, 0], [120, 0, 0, 0], [0, 0, 25, 0], [0, 0, 15, 0], [0, 0, 19, 0]]
--   UNIT_GOODS_COST = [{"13": 1}, {"11": 2}, {"15": 1, "17": 30}, {"6": 1, "8": 1}, {"20": 2}, {"0": 2}, {"18": 1, "21": 1}, {"10": 1}, {"6": 1, "7": 1, "8": 1}, {"16": 1, "17": 30}, {"12": 1, "18": 1, "21": 1}, {"9": 2, "37": 1}, {}, {}, {"18": 1, "21": 1}, {"19": 1, "21": 1}, {"8": 1, "26": 1}, {"25": 1, "26": 1}, {"28": 1, "29": 15}, {"8": 1, "24": 1}, {}, {}, {"9": 2}, {"14": 1}, {"37": 2}, {"23": 10}, {"23": 20}, {"9": 2}, {}, {"32": 1, "33": 1}, {"30": 1, "34": 15, "35": 3}, {"31": 1}, {"20": 2, "35": 2}, {"23": 15, "35": 2}, {"23": 25, "35": 3}, {"23": 40, "35": 5}, {"19": 1, "21": 1, "23": 20}, {"12": 1, "18": 1, "21": 1, "24": 1, "27": 1}, {"11": 2, "18": 1, "21": 1}, {"24": 1, "30": 1, "34": 5, "35": 1}]
--   UNIT_RULES = [[0, "", 18], [0, "", 18], [0, "", 20], [0, "A21", 19], [0, "A3", 14], [0, "S1", 22], [0, "A7", 17], [1, "", 18], [1, "A46", 19], [1, "A47", 20], [1, "A22", 17], [1, "A6", 46], [0, "", 18], [0, "", 18], [1, "S3", 22], [0, "", 17], [2, "A8", 19], [2, "A23", 19], [2, "A8", 20], [2, "A50", 18], [0, "", 18], [1, "A5", 18], [1, "A6", 46], [0, "A35", 46], [1, "A36", 46], [2, "A9", 46], [2, "A9", 46], [2, "A10", 46], [2, "A30", 36], [3, "A24", 19], [3, "A55", 20], [3, "A52", 18], [3, "A54", 44], [3, "A13", 44], [3, "A14", 44], [3, "A13", 44], [3, "A25", 46], [2, "A51", 17], [0, "", 21], [4, "A56", 18]]
--   TRAIN_TIME_S = [20, 20, 25, 40, 30, 30, 45, 25, 50, 35, 60, 90, 15, 10, 40, 45, 50, 60, 45, 30, 20, 25, 75, 60, 80, 100, 120, 150, 30, 70, 75, 25, 60, 120, 120, 120, 90, 75, 45, 35]
--   UNIT_POWER = [11, 8, 7, 11, 5, 0, 15, 11, 16, 8, 25, 50, 5, 6, 4, 0, 13, 16, 12, 12, 6, 7, 0, 0, 0, 0, 0, 0, 9, 15, 16, 14, 15, 0, 0, 0, 0, 39, 14, 17]
--   GARRISON_UNIT_POWER = [12, 9, 7, 13, 6, 0, 16, 12, 18, 9, 27, 56, 5, 7, 5, 0, 15, 17, 13, 13, 6, 8, 0, 0, 0, 0, 0, 0, 10, 16, 17, 15, 16, 0, 0, 0, 0, 43, 15, 19]

-- Liczba rodzajów jednostek (UnitTypes.count()).
create or replace function private.unit_count()
returns integer
language sql
immutable
set search_path = ''
as $$ select 40 $$;

-- Capacity łupu jednej jednostki (UnitTypes.CARRY).
create or replace function private.unit_carry(unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[5, 5, 5, 5, 5, 5, 10, 5, 5, 5, 10, 0, 5, 5, 10, 50, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0, 0, 0, 5, 5, 5, 5, 5, 0, 0, 0, 0, 10, 10, 5])[unit + 1], 0)
$$;

-- Utrzymanie jednej jednostki w żywności na godzinę (UnitTypes.UPKEEP).
create or replace function private.unit_upkeep(unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[1, 1, 1, 1, 1, 1, 2, 1, 1, 1, 2, 5, 1, 1, 2, 2, 1, 1, 3, 1, 1, 1, 4, 3, 5, 6, 8, 10, 1, 1, 3, 1, 1, 4, 6, 8, 4, 2, 2, 1])[unit + 1], 0)
$$;

-- Klasa jednostki (UnitTypes.unit_class).
create or replace function private.unit_class(unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[0, 0, 2, 1, 4, 4, 3, 0, 1, 2, 3, -1, -1, 0, 4, 4, 1, 1, 2, 0, -1, -1, -1, -1, -1, -1, -1, -1, -1, 1, 2, 0, 4, -1, -1, -1, -1, 3, 3, 0])[unit + 1], -1)
$$;

-- Koszt jednostki `p_unit` w surowcach (UnitTypes.resource_cost).
create or replace function private.unit_res_cost(p_unit integer)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  select array(select (e #>> '{}')::bigint from jsonb_array_elements(coalesce(
    '[[0, 0, 13, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 20, 0], [60, 0, 0, 0], [0, 0, 10, 0], [0, 0, 6, 0], [0, 0, 15, 0], [40, 0, 0, 0], [0, 0, 20, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 19, 0], [0, 0, 10, 0], [15, 0, 10, 0], [50, 0, 0, 0], [40, 0, 0, 0], [60, 0, 0, 0], [80, 0, 0, 0], [120, 0, 0, 0], [150, 0, 0, 0], [0, 0, 15, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 13, 0], [0, 0, 15, 0], [60, 0, 0, 0], [80, 0, 0, 0], [150, 0, 0, 0], [120, 0, 0, 0], [0, 0, 25, 0], [0, 0, 15, 0], [0, 0, 19, 0]]'::jsonb
      -> p_unit, '[0, 0, 0, 0]'::jsonb)) e)
$$;

-- Towary za jedną jednostkę rodzaju `p_unit` (UnitTypes.goods_cost) jako {towar: ilość}; spoza tablicy {}. Hajduk (39):
-- hakownica (30), miecz (24), 5 kul (34) i proch (35).
create or replace function private.unit_goods_cost(p_unit integer)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select coalesce('[{"13": 1}, {"11": 2}, {"15": 1, "17": 30}, {"6": 1, "8": 1}, {"20": 2}, {"0": 2}, {"18": 1, "21": 1}, {"10": 1}, {"6": 1, "7": 1, "8": 1}, {"16": 1, "17": 30}, {"12": 1, "18": 1, "21": 1}, {"9": 2, "37": 1}, {}, {}, {"18": 1, "21": 1}, {"19": 1, "21": 1}, {"8": 1, "26": 1}, {"25": 1, "26": 1}, {"28": 1, "29": 15}, {"8": 1, "24": 1}, {}, {}, {"9": 2}, {"14": 1}, {"37": 2}, {"23": 10}, {"23": 20}, {"9": 2}, {}, {"32": 1, "33": 1}, {"30": 1, "34": 15, "35": 3}, {"31": 1}, {"20": 2, "35": 2}, {"23": 15, "35": 2}, {"23": 25, "35": 3}, {"23": 40, "35": 5}, {"19": 1, "21": 1, "23": 20}, {"12": 1, "18": 1, "21": 1, "24": 1, "27": 1}, {"11": 2, "18": 1, "21": 1}, {"24": 1, "30": 1, "34": 5, "35": 1}]'::jsonb
    -> p_unit, '{}'::jsonb)
$$;

-- Jednostki: [epoka, technologia ("" = bez), budynek rekrutacji (BuildingTypes.Kind)], indeks = UnitTypes.Unit.
create or replace function private.unit_rules()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '[[0, "", 18], [0, "", 18], [0, "", 20], [0, "A21", 19], [0, "A3", 14], [0, "S1", 22], [0, "A7", 17], [1, "", 18], [1, "A46", 19], [1, "A47", 20], [1, "A22", 17], [1, "A6", 46], [0, "", 18], [0, "", 18], [1, "S3", 22], [0, "", 17], [2, "A8", 19], [2, "A23", 19], [2, "A8", 20], [2, "A50", 18], [0, "", 18], [1, "A5", 18], [1, "A6", 46], [0, "A35", 46], [1, "A36", 46], [2, "A9", 46], [2, "A9", 46], [2, "A10", 46], [2, "A30", 36], [3, "A24", 19], [3, "A55", 20], [3, "A52", 18], [3, "A54", 44], [3, "A13", 44], [3, "A14", 44], [3, "A13", 44], [3, "A25", 46], [2, "A51", 17], [0, "", 21], [4, "A56", 18]]'::jsonb
$$;

-- Czas szkolenia jednostki `p_unit` w budynku na poziomie `p_level` w ms (RecruitmentConfig.train_ms), poziomy do 25.
create or replace function private.train_ms(p_unit integer, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[20, 20, 25, 40, 30, 30, 45, 25, 50, 35, 60, 90, 15, 10, 40, 45, 50, 60, 45, 30, 20, 25, 75, 60, 80, 100, 120, 150, 30, 70, 75, 25, 60, 120, 120, 120, 90, 75, 45, 35])[p_unit + 1], 0)::bigint
    * 1000 * 100 / (array[100, 120, 140, 170, 200, 230, 260, 300, 340, 400, 460, 520, 590, 660, 740, 820, 910, 1000, 1100, 1200, 1310, 1420, 1540, 1660, 1790])[least(greatest(p_level, 1), 25)]
$$;

-- Siła obrony zamku (Strength.defense) jak w `*_age_five_balance.sql`, z Hajdukiem (39).
create or replace function private.defense_strength(p_castle jsonb, p_layout jsonb)
returns integer
language plpgsql
immutable
set search_path = ''
as $$
declare
  unit_power constant integer[] := array[11, 8, 7, 11, 5, 0, 15, 11, 16, 8, 25, 50, 5, 6, 4, 0, 13, 16, 12, 12, 6, 7, 0, 0, 0, 0, 0, 0, 9, 15, 16, 14, 15, 0, 0, 0, 0, 39, 14, 17];
  garrison_power constant integer[] := array[12, 9, 7, 13, 6, 0, 16, 12, 18, 9, 27, 56, 5, 7, 5, 0, 15, 17, 13, 13, 6, 8, 0, 0, 0, 0, 0, 0, 10, 16, 17, 15, 16, 0, 0, 0, 0, 43, 15, 19];
  trap_power constant integer[] := array[6, 4, 4, 4, 7];
  fort_power constant integer[] := array[3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 102, 110, 118, 127, 136, 2, 3, 4, 6, 9, 11, 13, 16, 19, 22, 25, 28, 32, 36, 40, 44, 48, 53, 58, 63, 68, 73, 79, 85, 91, 4, 6, 8, 12, 18, 22, 27, 32, 38, 44, 50, 57, 64, 72, 80, 88, 97, 106, 116, 126, 136, 147, 158, 170, 182, 23, 25, 29, 34, 40, 46, 52, 58, 65, 73, 81, 89, 98, 108, 118, 128, 139, 151, 163, 175, 188, 202, 216, 230, 245, 3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 102, 110, 118, 127, 136, 24, 27, 31, 37, 45, 51, 58, 66, 75, 84, 93, 103, 114, 126, 138, 150, 163, 177, 192, 207, 222, 238, 255, 273, 291];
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
        and private.json_trunc_int(e.v -> 1) between 0 and 39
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
  -- powyżej 25 liczy się jak 25 (BattleConfig.building_hp), plac budowy (poziom 0) nie liczy się;
  -- Pomost strzelecki (PLATFORM = 40) ma w tablicy piąte miejsce (Strength.FORTS), za wieżą, a Baszta okrągła
  -- (ROUND_TOWER = 41) szóste
  total := total + coalesce((
    select sum(fort_power[(case when b.kind = 40 then 4 when b.kind = 41 then 5 else b.kind end) * 25 + least(b.lv, 25)])
    from (
      select distinct on (private.json_trunc_int(e.v -> 0)) private.json_trunc_int(e.v -> 1) as kind,
        private.json_trunc_int(e.v -> 2) as lv
      from jsonb_array_elements(case when jsonb_typeof(castle -> 'grid' -> 'buildings') = 'array'
        then castle -> 'grid' -> 'buildings' else '[]'::jsonb end) with ordinality as e(v, ord)
      where case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 7 else false end
        and private.json_trunc_int(e.v -> 0) is not null
      order by private.json_trunc_int(e.v -> 0), e.ord
    ) b
    where (b.kind between 0 and 3 or b.kind in (40, 41)) and b.lv >= 1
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
revoke all on function private.defense_strength(jsonb, jsonb) from public, anon, authenticated;
grant execute on function private.unit_count() to service_role;
grant execute on function private.unit_carry(integer) to service_role;
grant execute on function private.unit_upkeep(integer) to service_role;
grant execute on function private.unit_class(integer) to service_role;
grant execute on function private.unit_rules() to service_role;
grant execute on function private.defense_strength(jsonb, jsonb) to service_role;
