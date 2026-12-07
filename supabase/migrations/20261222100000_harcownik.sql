-- Harcownik (#817, ADR 0097, ADR 0113): jednostka dziedzictwa Sezonu 1, konny oszczepnik epoki I (0), klasa szybka (3),
-- rodzaj jednostki 38. Migracja wchodzi PO `20261221100000_legacy_units.sql` (odblokowanie w `public.player_rewards`,
-- rodzaj `legacy_unit`) i PRZED wydaniem klienta z Harcownikiem.
--
-- 1. Tabele jednostek. Szkoli go Donżon (KEEP = 21, Kwatera weteranów) bez badań, od epoki I. Koszt: 15 żywności, siodło
--    (18), koń (21) i 2 oszczepy (11), bez złota; utrzymanie 2 żywności na godzinę i udźwig 10 jak reszta konnicy,
--    szkolenie 45 s jak Jeździec, siła obrony 14 (w garnizonie 15). Liczby TYMCZASOWE. Funkcje to najnowsze wersje
--    z `20261208120000_knight.sql` (liczba, udźwig, utrzymanie, klasa, surowce, reguły, czas szkolenia, siła obrony)
--    i `20261210100000_ropemaker.sql` (towary jednostek) z dopisaną jednostką 38. `private.unit_goods_cost_at`, bilans
--    zbrojowni i plan szkolenia (`private.train_plan`) biorą dane z tych funkcji, więc się nie zmieniają.
-- 2. Odblokowanie. Jednostki dziedzictwa (`private.legacy_unit_kinds`, UnitTypes.LEGACY):
--      LEGACY = [38]
--      MAX_LEGACY_SQUADS = 1
--    - start ataku (wyzwalacz na `public.attacks`, wzór `*_scouts_not_in_attack.sql`): armia z jednostką dziedzictwa bez
--      wiersza `legacy_unit` atakującego albo z więcej niż MAX_LEGACY_SQUADS wpisem dziedzictwa to `bad_army`;
--      wersja symulacji poniżej HARCOWNIK_SIM_VERSION = 1200 (BattleConfig, wydanie 0.12.0: starszy pack nie zna
--      jednostki 38) to `unsupported_version`. Wersję zapisuje `launch_attack` (update), więc wyzwalacz działa też
--      przy zmianie `sim_version`;
--    - zapis zamku (wyzwalacz na `public.castles`, wzór `private.check_castle_trophies`): oddział albo zlecenie
--      szkolenia jednostki dziedzictwa bez odblokowania to `legacy_not_owned` (PT422). Serwer (service_role,
--      migracje) pisze bez tej reguły.
--    W obronie walczy tylko pierwszy oddział dziedzictwa: to reguła symulacji (Battle), którą liczy też worker
--    weryfikacji, więc tu nic jej nie pilnuje.
--
-- Starszy klient nie zna jednostki 38: przy wczytaniu pomija taki oddział (Recruitment.load_data), więc w jego bitwie
-- (i w powtórce jego packiem) Harcownik obrońcy nie staje. Dobór przeciwnika nie patrzy na wersję gry atakującego,
-- więc zamek z Harcownikiem może trafić do starszego klienta; obrońca traci wtedy tylko ten oddział w tej bitwie.
-- Nowych danych o graczu nie ma (odblokowanie dodała `*_legacy_units.sql`). `create or replace` zostawia uprawnienia;
-- mimo to powtarzamy je jawnie: revoke dla wszystkich, a grant dla service_role tylko tam, gdzie miały go wcześniejsze
-- migracje. Liczby pilnują testy gry (`tests/test_harcownik.gd` i testy zgodności tabel) po znacznikach, a pgTAP
-- `supabase/tests/database/harcownik_test.sql`.
--
-- Tablice jednostek (indeks = UnitTypes.Unit):
--   UNIT_COUNT = 39
--   CARRY = [5, 5, 5, 5, 5, 5, 10, 5, 5, 5, 10, 0, 5, 5, 10, 50, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0, 0, 0, 5, 5, 5, 5, 5, 0, 0, 0, 0, 10, 10]
--   UPKEEP = [1, 1, 1, 1, 1, 1, 2, 1, 1, 1, 2, 5, 1, 1, 2, 2, 1, 1, 2, 1, 1, 1, 4, 3, 5, 6, 8, 10, 1, 1, 2, 1, 1, 4, 6, 8, 4, 2, 2]
--   UNIT_CLASS = [0, 0, 2, 1, 4, 4, 3, 0, 1, 2, 3, -1, -1, 0, 4, 4, 1, 1, 2, 0, -1, -1, -1, -1, -1, -1, -1, -1, -1, 1, 2, 0, 4, -1, -1, -1, -1, 3, 3]
--   UNIT_COST = [[0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 10, 0], [0, 0, 15, 0], [0, 0, 10, 0], [0, 0, 20, 0], [60, 0, 0, 0], [0, 0, 10, 0], [0, 0, 5, 0], [0, 0, 15, 0], [40, 0, 0, 0], [0, 0, 20, 0], [0, 0, 20, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 10, 0], [15, 0, 10, 0], [50, 0, 0, 0], [40, 0, 0, 0], [60, 0, 0, 0], [80, 0, 0, 0], [120, 0, 0, 0], [150, 0, 0, 0], [0, 0, 15, 0], [0, 0, 20, 0], [0, 0, 15, 0], [0, 0, 10, 0], [0, 0, 15, 0], [60, 0, 0, 0], [80, 0, 0, 0], [150, 0, 0, 0], [120, 0, 0, 0], [0, 0, 25, 0], [0, 0, 15, 0]]
--   UNIT_GOODS_COST = [{"13": 1}, {"11": 2}, {"15": 1, "17": 20}, {"6": 1, "8": 1}, {"20": 2}, {"0": 2}, {"18": 1, "21": 1}, {"10": 1}, {"6": 1, "7": 1, "8": 1}, {"16": 1, "17": 20}, {"12": 1, "18": 1, "21": 1}, {"9": 2, "37": 1}, {}, {}, {"18": 1, "21": 1}, {"19": 1, "21": 1}, {"8": 1, "26": 1}, {"25": 1, "26": 1}, {"28": 1, "29": 10}, {"8": 1, "24": 1}, {}, {}, {"9": 2}, {"14": 1}, {"37": 2}, {"23": 10}, {"23": 20}, {"9": 2}, {}, {"32": 1, "33": 1}, {"30": 1, "34": 10, "35": 2}, {"31": 1}, {"20": 2, "35": 2}, {"23": 15, "35": 2}, {"23": 25, "35": 3}, {"23": 40, "35": 5}, {"19": 1, "21": 1, "23": 20}, {"12": 1, "18": 1, "21": 1, "24": 1, "27": 1}, {"11": 2, "18": 1, "21": 1}]
--   UNIT_RULES = [[0, "", 18], [0, "", 18], [0, "", 20], [0, "A21", 19], [0, "A3", 14], [0, "S1", 22], [0, "A7", 17], [1, "", 18], [1, "A46", 19], [1, "A47", 20], [1, "A22", 17], [1, "A6", 46], [0, "", 18], [0, "", 18], [1, "S3", 22], [0, "", 17], [2, "A8", 19], [2, "A23", 19], [2, "A8", 20], [2, "A50", 18], [0, "", 18], [1, "A5", 18], [1, "A6", 46], [0, "A35", 46], [1, "A36", 46], [2, "A9", 46], [2, "A9", 46], [2, "A10", 46], [2, "A30", 36], [3, "A24", 19], [3, "A55", 20], [3, "A52", 18], [3, "A54", 44], [3, "A13", 44], [3, "A14", 44], [3, "A13", 44], [3, "A25", 46], [2, "A51", 17], [0, "", 21]]
--   TRAIN_TIME_S = [20, 20, 25, 40, 30, 30, 45, 25, 50, 35, 60, 90, 15, 10, 40, 45, 50, 60, 45, 30, 20, 25, 75, 60, 80, 100, 120, 150, 30, 70, 75, 25, 60, 120, 120, 120, 90, 75, 45]
--   TRAINING_SPEED_PERCENT = [100, 120, 140, 170, 200, 230, 260, 300, 340, 400, 460, 520, 590, 660, 740, 820, 910, 1000, 1100, 1200]
--   UNIT_POWER = [11, 8, 7, 11, 5, 0, 15, 11, 16, 8, 25, 50, 5, 6, 4, 0, 13, 16, 12, 12, 6, 7, 0, 0, 0, 0, 0, 0, 9, 15, 16, 14, 15, 0, 0, 0, 0, 39, 14]
--   GARRISON_UNIT_POWER = [12, 9, 7, 13, 6, 0, 16, 12, 18, 9, 27, 56, 5, 7, 5, 0, 15, 17, 13, 13, 6, 8, 0, 0, 0, 0, 0, 0, 10, 16, 17, 15, 16, 0, 0, 0, 0, 43, 15]
--   FORT_POWER = [3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 2, 3, 4, 6, 9, 11, 13, 16, 19, 22, 25, 28, 32, 36, 40, 44, 48, 53, 58, 63, 4, 6, 8, 12, 18, 22, 27, 32, 38, 44, 50, 57, 64, 72, 80, 88, 97, 106, 116, 126, 23, 25, 29, 34, 40, 46, 52, 58, 65, 73, 81, 89, 98, 108, 118, 128, 139, 151, 163, 175, 3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 24, 27, 31, 37, 45, 51, 58, 66, 75, 84, 93, 103, 114, 126, 138, 150, 163, 177, 192, 207]

-- Liczba rodzajów jednostek (UnitTypes.count()).
create or replace function private.unit_count()
returns integer
language sql
immutable
set search_path = ''
as $$ select 39 $$;

-- Capacity łupu jednej jednostki (UnitTypes.CARRY).
create or replace function private.unit_carry(unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[5, 5, 5, 5, 5, 5, 10, 5, 5, 5, 10, 0, 5, 5, 10, 50, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0, 0, 0, 5, 5, 5, 5, 5, 0, 0, 0, 0, 10, 10])[unit + 1], 0)
$$;

-- Utrzymanie jednej jednostki w żywności na godzinę (UnitTypes.UPKEEP).
create or replace function private.unit_upkeep(unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[1, 1, 1, 1, 1, 1, 2, 1, 1, 1, 2, 5, 1, 1, 2, 2, 1, 1, 2, 1, 1, 1, 4, 3, 5, 6, 8, 10, 1, 1, 2, 1, 1, 4, 6, 8, 4, 2, 2])[unit + 1], 0)
$$;

-- Klasa jednostki (UnitTypes.unit_class).
create or replace function private.unit_class(unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[0, 0, 2, 1, 4, 4, 3, 0, 1, 2, 3, -1, -1, 0, 4, 4, 1, 1, 2, 0, -1, -1, -1, -1, -1, -1, -1, -1, -1, 1, 2, 0, 4, -1, -1, -1, -1, 3, 3])[unit + 1], -1)
$$;

-- Koszt jednostki `p_unit` w surowcach (UnitTypes.resource_cost).
create or replace function private.unit_res_cost(p_unit integer)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  select array(select (e #>> '{}')::bigint from jsonb_array_elements(coalesce(
    '[[0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 10, 0], [0, 0, 15, 0], [0, 0, 10, 0], [0, 0, 20, 0], [60, 0, 0, 0], [0, 0, 10, 0], [0, 0, 5, 0], [0, 0, 15, 0], [40, 0, 0, 0], [0, 0, 20, 0], [0, 0, 20, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 10, 0], [15, 0, 10, 0], [50, 0, 0, 0], [40, 0, 0, 0], [60, 0, 0, 0], [80, 0, 0, 0], [120, 0, 0, 0], [150, 0, 0, 0], [0, 0, 15, 0], [0, 0, 20, 0], [0, 0, 15, 0], [0, 0, 10, 0], [0, 0, 15, 0], [60, 0, 0, 0], [80, 0, 0, 0], [150, 0, 0, 0], [120, 0, 0, 0], [0, 0, 25, 0], [0, 0, 15, 0]]'::jsonb
      -> p_unit, '[0, 0, 0, 0]'::jsonb)) e)
$$;

-- Towary za jedną jednostkę rodzaju `p_unit` (UnitTypes.goods_cost) jako {towar: ilość}; spoza tablicy {}.
-- Jak w `*_ropemaker.sql` (Taran 11 z liną, Perriera 24 z 2 linami), z Harcownikiem (38): 2 oszczepy (11), siodło (18)
-- i koń (21).
create or replace function private.unit_goods_cost(p_unit integer)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select coalesce('[{"13": 1}, {"11": 2}, {"15": 1, "17": 20}, {"6": 1, "8": 1}, {"20": 2}, {"0": 2}, {"18": 1, "21": 1}, {"10": 1}, {"6": 1, "7": 1, "8": 1}, {"16": 1, "17": 20}, {"12": 1, "18": 1, "21": 1}, {"9": 2, "37": 1}, {}, {}, {"18": 1, "21": 1}, {"19": 1, "21": 1}, {"8": 1, "26": 1}, {"25": 1, "26": 1}, {"28": 1, "29": 10}, {"8": 1, "24": 1}, {}, {}, {"9": 2}, {"14": 1}, {"37": 2}, {"23": 10}, {"23": 20}, {"9": 2}, {}, {"32": 1, "33": 1}, {"30": 1, "34": 10, "35": 2}, {"31": 1}, {"20": 2, "35": 2}, {"23": 15, "35": 2}, {"23": 25, "35": 3}, {"23": 40, "35": 5}, {"19": 1, "21": 1, "23": 20}, {"12": 1, "18": 1, "21": 1, "24": 1, "27": 1}, {"11": 2, "18": 1, "21": 1}]'::jsonb
    -> p_unit, '{}'::jsonb)
$$;

-- Jednostki: [epoka, technologia ("" = bez), budynek rekrutacji (BuildingTypes.Kind)], indeks = UnitTypes.Unit.
create or replace function private.unit_rules()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '[[0, "", 18], [0, "", 18], [0, "", 20], [0, "A21", 19], [0, "A3", 14], [0, "S1", 22], [0, "A7", 17], [1, "", 18], [1, "A46", 19], [1, "A47", 20], [1, "A22", 17], [1, "A6", 46], [0, "", 18], [0, "", 18], [1, "S3", 22], [0, "", 17], [2, "A8", 19], [2, "A23", 19], [2, "A8", 20], [2, "A50", 18], [0, "", 18], [1, "A5", 18], [1, "A6", 46], [0, "A35", 46], [1, "A36", 46], [2, "A9", 46], [2, "A9", 46], [2, "A10", 46], [2, "A30", 36], [3, "A24", 19], [3, "A55", 20], [3, "A52", 18], [3, "A54", 44], [3, "A13", 44], [3, "A14", 44], [3, "A13", 44], [3, "A25", 46], [2, "A51", 17], [0, "", 21]]'::jsonb
$$;

-- Czas szkolenia jednostki `p_unit` w budynku na poziomie `p_level` w ms (RecruitmentConfig.train_ms), poziomy do 20.
create or replace function private.train_ms(p_unit integer, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[20, 20, 25, 40, 30, 30, 45, 25, 50, 35, 60, 90, 15, 10, 40, 45, 50, 60, 45, 30, 20, 25, 75, 60, 80, 100, 120, 150, 30, 70, 75, 25, 60, 120, 120, 120, 90, 75, 45])[p_unit + 1], 0)::bigint
    * 1000 * 100 / (array[100, 120, 140, 170, 200, 230, 260, 300, 340, 400, 460, 520, 590, 660, 740, 820, 910, 1000, 1100, 1200])[least(greatest(p_level, 1), 20)]
$$;

-- Siła obrony zamku (Strength.defense) jak w `*_knight.sql`, z Harcownikiem (38).
create or replace function private.defense_strength(p_castle jsonb, p_layout jsonb)
returns integer
language plpgsql
immutable
set search_path = ''
as $$
declare
  unit_power constant integer[] := array[11, 8, 7, 11, 5, 0, 15, 11, 16, 8, 25, 50, 5, 6, 4, 0, 13, 16, 12, 12, 6, 7, 0, 0, 0, 0, 0, 0, 9, 15, 16, 14, 15, 0, 0, 0, 0, 39, 14];
  garrison_power constant integer[] := array[12, 9, 7, 13, 6, 0, 16, 12, 18, 9, 27, 56, 5, 7, 5, 0, 15, 17, 13, 13, 6, 8, 0, 0, 0, 0, 0, 0, 10, 16, 17, 15, 16, 0, 0, 0, 0, 43, 15];
  trap_power constant integer[] := array[6, 4, 4, 4, 7];
  fort_power constant integer[] := array[3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 2, 3, 4, 6, 9, 11, 13, 16, 19, 22, 25, 28, 32, 36, 40, 44, 48, 53, 58, 63, 4, 6, 8, 12, 18, 22, 27, 32, 38, 44, 50, 57, 64, 72, 80, 88, 97, 106, 116, 126, 23, 25, 29, 34, 40, 46, 52, 58, 65, 73, 81, 89, 98, 108, 118, 128, 139, 151, 163, 175, 3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 24, 27, 31, 37, 45, 51, 58, 66, 75, 84, 93, 103, 114, 126, 138, 150, 163, 177, 192, 207];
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
        and private.json_trunc_int(e.v -> 1) between 0 and 38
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
  -- powyżej 20 liczy się jak 20 (BattleConfig.building_hp), plac budowy (poziom 0) nie liczy się;
  -- Pomost strzelecki (PLATFORM = 40) ma w tablicy piąte miejsce (Strength.FORTS), za wieżą, a Baszta okrągła
  -- (ROUND_TOWER = 41) szóste
  total := total + coalesce((
    select sum(fort_power[(case when b.kind = 40 then 4 when b.kind = 41 then 5 else b.kind end) * 20 + least(b.lv, 20)])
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

-- ---------------------------------------------------------------------------------------------
-- Jednostki dziedzictwa: atak i zapis zamku
-- ---------------------------------------------------------------------------------------------

-- Rodzaje jednostek dziedzictwa (UnitTypes.LEGACY).
create function private.legacy_unit_kinds()
returns integer[]
language sql
immutable
set search_path = ''
as $$ select array[38] $$;
comment on function private.legacy_unit_kinds() is
  'Jednostki dziedzictwa (#817, UnitTypes.LEGACY): Harcownik (38). Kolejne dopisuje migracja jednostki.';
revoke all on function private.legacy_unit_kinds() from public, anon, authenticated;

-- Start ataku (wpis w `public.attacks`) i zapis wersji symulacji przy zatwierdzeniu planu: jednostka dziedzictwa tylko
-- odblokowana, najwyżej jeden jej wpis w armii i tylko z wersją symulacji, która ją zna.
create function private.attacks_check_legacy()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_units bigint[];
begin
  if jsonb_typeof(new.attacker_army) <> 'array' then
    return new;
  end if;
  select coalesce(array_agg(u.unit), '{}') into v_units
  from (
    select private.json_int(x.value -> 0, 0, 1000) as unit
    from jsonb_array_elements(new.attacker_army) as x
    where jsonb_typeof(x.value) = 'array' and jsonb_array_length(x.value) >= 1
  ) u
  where u.unit = any (private.legacy_unit_kinds());
  if cardinality(v_units) = 0 then
    return new;
  end if;
  -- MAX_LEGACY_SQUADS = 1 i tylko odblokowane (wiersz `legacy_unit` atakującego)
  if cardinality(v_units) > 1 or exists (
      select 1 from unnest(v_units) as u(unit)
      where not exists (select 1 from public.player_rewards r
        where r.player_id = new.attacker_id and r.kind = 'legacy_unit' and r.unit = u.unit)) then
    raise exception 'bad_army' using errcode = 'P0001';
  end if;
  -- HARCOWNIK_SIM_VERSION: starszy pack nie zna Harcownika. Wersję ustawia launch_attack (update zawsze z kolumną
  -- sim_version), więc przy zatwierdzeniu planu brak wersji też odpada: bez niej atak nie przechodzi weryfikacji.
  -- Przy starcie (insert z begin_attack) wersji jeszcze nie ma.
  if (new.sim_version is null and tg_op = 'UPDATE') or new.sim_version < 1200 then
    raise exception 'unsupported_version' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
comment on function private.attacks_check_legacy() is
  'Atak z jednostką dziedzictwa (#817): bez odblokowania albo z więcej niż jednym jej wpisem to bad_army, z wersją symulacji poniżej 1200 unsupported_version.';
revoke all on function private.attacks_check_legacy() from public, anon, authenticated, service_role;

create trigger attacks_check_legacy
  before insert or update of attacker_army, sim_version on public.attacks
  for each row execute function private.attacks_check_legacy();

-- Zapis zamku przez gracza: oddział (`recruitment.squads`, [id, rodzaj, liczba]) albo zlecenie szkolenia
-- (`recruitment.orders`, {unit, …}) jednostki dziedzictwa tylko po odblokowaniu.
create function private.check_castle_legacy()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  v_rec jsonb := new.data -> 'recruitment';
begin
  -- serwer (service_role, migracje) pisze stan zaufany
  if v_role not in ('authenticated', 'anon') then
    return new;
  end if;
  if exists (
      select 1
      from (
        select private.json_int(s.v -> 1, 0, 1000) as unit
        from jsonb_array_elements(case when jsonb_typeof(v_rec -> 'squads') = 'array'
          then v_rec -> 'squads' else '[]'::jsonb end) as s(v)
        where jsonb_typeof(s.v) = 'array'
        union all
        select private.json_int(o.v -> 'unit', 0, 1000)
        from jsonb_array_elements(case when jsonb_typeof(v_rec -> 'orders') = 'array'
          then v_rec -> 'orders' else '[]'::jsonb end) as o(v)
        where jsonb_typeof(o.v) = 'object'
      ) u
      where u.unit = any (private.legacy_unit_kinds())
        and not exists (select 1 from public.player_rewards r
          where r.player_id = new.player_id and r.kind = 'legacy_unit' and r.unit = u.unit)) then
    raise exception 'legacy_not_owned' using errcode = 'PT422';
  end if;
  return new;
end;
$$;
comment on function private.check_castle_legacy() is
  'Jednostka dziedzictwa (#817): gracz trzyma w zamku oddziały i zlecenia szkolenia jednostki dziedzictwa tylko po odblokowaniu (player_rewards, kind legacy_unit).';
revoke all on function private.check_castle_legacy() from public, anon, authenticated;

create trigger castles_check_legacy
  before insert or update of data on public.castles
  for each row execute function private.check_castle_legacy();
