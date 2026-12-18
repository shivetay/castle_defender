-- Artyleria epoki VI (#1089, ADR 0184): cztery jednostki, cztery technologie i manewr Bombardowanie. Liczby TYMCZASOWE.
--
-- - Działo 12-funtowe (TWELVE_POUNDER = 47) po A14, Haubica (HOWITZER = 48) po A18, Artyleria konna (HORSE_ARTILLERY = 49)
--   po A20 i Rakiety (ROCKETS = 50) po A37: inżynieria epoki VI z Prochowni (POWDER_HOUSE = 44). Płacą drewnem, żelazem (23)
--   i prochem (35), a Artyleria konna też uprzężą (19) i koniem (21). Udźwig 0, szkolenie 120 s.
-- - Nie walczą w obronie, więc w sile obrony liczą się za 0.
-- - Złoto na dobę (SiegeUpkeep): Rakiety 1, reszta 3.
-- - A16 Szkoła saperów: epoka V (4), wymaga A14, na razie bez jednostki. A18 Haubica: epoka VI (5), wymaga A16. A20 Artyleria
--   konna i A37 Rakiety: epoka VI, wymagają A18. Koszty i czasy innych technologii się nie zmieniają.
-- - Manewr 13 „Bombardowanie”: epoka VI, A18, tylko oddział Haubicy.
--
-- Rozstawianie dział, kartacze, rozrzut Rakiet i cele liczy na serwerze ten sam kod GDScript, więc wydanie dostaje nowy
-- `sim_version`.
--
-- Zgodność ze starszą grą: starszy klient nie zna nowych jednostek, technologii ani manewru 13, więc ich nie wysyła.
-- Migrację wgrywa się PO `*_saltpetre_works.sql` i PRZED wydaniem klienta z #1089: bez niej serwer odrzuci zapis z artylerią
-- epoki VI i plan z Bombardowaniem. Epoka VI jest zamknięta (`private.open_ages`, ADR 0182). Nowych danych o graczu nie ma.
--
-- Antycheat: artyleria w zamku niższej epoki to `unit_age`, bez technologii `unit_locked`, bez towarów `unit_no_goods` albo
-- `goods_no_inputs`. Bombardowanie przed epoką VI, bez A18 albo dla innej jednostki niż Haubica to `bad_plan`.
--
-- Każda funkcja to najnowsza wersja z wcześniejszych migracji (`*_age_six_infantry.sql`, `*_age_six_defense.sql`,
-- `*_siege_upkeep.sql`, `*_attack_wave_orders.sql`, `*_cavalry_hunt.sql`) z nowymi tablicami. `create or replace` zostawia
-- uprawnienia, a revoke powtarzamy jawnie, grant dla service_role tylko tam, gdzie był wcześniej. Liczby pilnują
-- `tests/test_age_six_artillery.gd`, testy zgodności tabel i `supabase/tests/database/age_six_artillery_test.sql`.
--
-- Tablice (indeks jednostki = UnitTypes.Unit):
--   UNIT_COUNT = 51
--   CARRY = [5, 5, 5, 5, 5, 5, 10, 5, 5, 5, 10, 0, 5, 5, 10, 50, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0, 0, 0, 5, 5, 5, 5, 5, 0, 0, 0, 0, 10, 10, 5, 5, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0]
--   UPKEEP = [2, 2, 2, 2, 2, 2, 4, 2, 2, 2, 4, 10, 2, 2, 4, 4, 2, 2, 6, 2, 2, 2, 8, 6, 10, 12, 16, 20, 2, 2, 6, 2, 2, 8, 12, 16, 8, 4, 4, 2, 2, 2, 2, 2, 2, 2, 2, 8, 8, 6, 4]
--   UNIT_CLASS = [0, 0, 2, 1, 4, 4, 3, 0, 1, 2, 3, -1, -1, 0, 4, 4, 1, 1, 2, 0, -1, -1, -1, -1, -1, -1, -1, -1, -1, 1, 2, 0, 4, -1, -1, -1, -1, 3, 3, 0, 1, 2, 4, 4, 2, 0, 1, -1, -1, -1, -1]
--   UNIT_COST = [[0, 0, 13, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 20, 0], [60, 0, 0, 0], [0, 0, 10, 0], [0, 0, 6, 0], [0, 0, 15, 0], [40, 0, 0, 0], [0, 0, 20, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 19, 0], [0, 0, 10, 0], [15, 0, 10, 0], [50, 0, 0, 0], [40, 0, 0, 0], [60, 0, 0, 0], [80, 0, 0, 0], [120, 0, 0, 0], [150, 0, 0, 0], [0, 0, 15, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 13, 0], [0, 0, 15, 0], [60, 0, 0, 0], [80, 0, 0, 0], [150, 0, 0, 0], [120, 0, 0, 0], [0, 0, 25, 0], [0, 0, 15, 0], [0, 0, 19, 0], [0, 0, 20, 0], [0, 0, 24, 0], [0, 0, 20, 0], [0, 0, 15, 0], [0, 0, 24, 0], [0, 0, 19, 0], [0, 0, 20, 0], [120, 0, 0, 0], [120, 0, 0, 0], [100, 0, 0, 0], [60, 0, 0, 0]]
--   UNIT_GOODS_COST = [{"13": 1}, {"11": 2}, {"15": 1, "17": 30}, {"6": 1, "8": 1}, {"20": 2}, {"0": 2}, {"18": 1, "21": 1}, {"10": 1}, {"6": 1, "7": 1, "8": 1}, {"16": 1, "17": 30}, {"12": 1, "18": 1, "21": 1}, {"9": 2, "37": 1}, {}, {}, {"18": 1, "21": 1}, {"19": 1, "21": 1}, {"8": 1, "26": 1}, {"25": 1, "26": 1}, {"28": 1, "29": 15}, {"8": 1, "24": 1}, {}, {}, {"9": 2}, {"14": 1}, {"37": 2}, {"23": 10}, {"23": 20}, {"9": 2}, {}, {"32": 1, "33": 1}, {"30": 1, "34": 15, "35": 3}, {"31": 1}, {"20": 2, "35": 2}, {"23": 15, "35": 2}, {"23": 25, "35": 3}, {"23": 40, "35": 5}, {"19": 1, "21": 1, "23": 20}, {"12": 1, "18": 1, "21": 1, "24": 1, "27": 1}, {"11": 2, "18": 1, "21": 1}, {"24": 1, "30": 1, "34": 5, "35": 1}, {"38": 1, "39": 1}, {"34": 15, "35": 3, "40": 1}, {"34": 10, "35": 2, "41": 1}, {"42": 2, "43": 1}, {"34": 15, "35": 3, "44": 1}, {"34": 10, "35": 2, "44": 1}, {"24": 1, "45": 3}, {"23": 40, "35": 5}, {"23": 35, "35": 6}, {"19": 1, "21": 1, "23": 25, "35": 4}, {"23": 10, "35": 8}]
--   UNIT_RULES = [[0, "", 18], [0, "", 18], [0, "", 20], [0, "A21", 19], [0, "A3", 14], [0, "S1", 22], [0, "A7", 17], [1, "", 18], [1, "A46", 19], [1, "A47", 20], [1, "A22", 17], [1, "A6", 46], [0, "", 18], [0, "", 18], [1, "S3", 22], [0, "", 17], [2, "A8", 19], [2, "A23", 19], [2, "A8", 20], [2, "A50", 18], [0, "", 18], [1, "A5", 18], [1, "A6", 46], [0, "A35", 46], [1, "A36", 46], [2, "A9", 46], [2, "A9", 46], [2, "A10", 46], [2, "A30", 36], [3, "A24", 19], [3, "A55", 20], [3, "A52", 18], [3, "A54", 44], [3, "A13", 44], [3, "A14", 44], [3, "A13", 44], [3, "A25", 46], [2, "A51", 17], [0, "", 21], [4, "A56", 18], [4, "A57", 19], [4, "A15", 20], [4, "A58", 43], [2, "U13", 42], [5, "A17", 20], [5, "A29", 18], [5, "A19", 19], [5, "A14", 44], [5, "A18", 44], [5, "A20", 44], [5, "A37", 44]]
--   TRAIN_TIME_S = [20, 20, 25, 40, 30, 30, 45, 25, 50, 35, 60, 90, 15, 10, 40, 45, 50, 60, 45, 30, 20, 25, 75, 60, 80, 100, 120, 150, 30, 70, 75, 25, 60, 120, 120, 120, 90, 75, 45, 35, 80, 80, 80, 60, 100, 100, 100, 120, 120, 120, 120]
--   UNIT_POWER = [11, 8, 7, 11, 5, 0, 15, 11, 16, 8, 25, 50, 5, 6, 4, 0, 13, 16, 12, 12, 6, 7, 0, 0, 0, 0, 0, 0, 9, 15, 16, 14, 15, 0, 0, 0, 0, 39, 14, 17, 27, 20, 27, 0, 22, 18, 30, 0, 0, 0, 0]
--   GARRISON_UNIT_POWER = [12, 9, 7, 13, 6, 0, 16, 12, 18, 9, 27, 56, 5, 7, 5, 0, 15, 17, 13, 13, 6, 8, 0, 0, 0, 0, 0, 0, 10, 16, 17, 15, 16, 0, 0, 0, 0, 43, 15, 19, 30, 21, 27, 0, 24, 19, 32, 0, 0, 0, 0]
--   FORT_POWER = [3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 102, 110, 118, 127, 136, 145, 155, 165, 175, 186, 2, 3, 4, 6, 9, 11, 13, 16, 19, 22, 25, 28, 32, 36, 40, 44, 48, 53, 58, 63, 68, 73, 79, 85, 91, 97, 103, 110, 117, 124, 4, 6, 8, 12, 18, 22, 27, 32, 38, 44, 50, 57, 64, 72, 80, 88, 97, 106, 116, 126, 136, 147, 158, 170, 182, 194, 207, 220, 234, 248, 23, 25, 29, 34, 40, 46, 52, 58, 65, 73, 81, 89, 98, 108, 118, 128, 139, 151, 163, 175, 188, 202, 216, 230, 245, 261, 277, 293, 310, 328, 3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 102, 110, 118, 127, 136, 145, 155, 165, 175, 186, 24, 27, 31, 37, 45, 51, 58, 66, 75, 84, 93, 103, 114, 126, 138, 150, 163, 177, 192, 207, 222, 238, 255, 273, 291, 309, 328, 348, 369, 390, 25, 28, 33, 40, 49, 57, 65, 74, 84, 95, 106, 118, 130, 144, 158, 172, 188, 204, 221, 238, 256, 275, 295, 315, 336, 358, 380, 403, 427, 452, 26, 30, 35, 43, 54, 62, 72, 82, 94, 106, 118, 132, 146, 162, 178, 194, 212, 230, 250, 270, 290, 312, 334, 358, 382, 406, 432, 458, 486, 514, 6, 9, 13, 19, 27, 33, 40, 48, 57, 66, 75, 85, 96, 108, 120, 132, 145, 159, 174, 189, 204, 220, 237, 255, 273, 291, 310, 330, 351, 372, 25, 28, 33, 40, 49, 57, 65, 74, 84, 95, 106, 118, 130, 144, 158, 172, 188, 204, 221, 238, 256, 275, 295, 315, 336, 358, 380, 403, 427, 452]
--   TECH_TREE = {"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A17": [4, ["A15"]], "A16": [4, ["A14"]], "A19": [5, ["A17"]], "A29": [5, ["A17"]], "A18": [5, ["A16"]], "A20": [5, ["A18"]], "A37": [5, ["A18"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O16": [4, ["O12", "O14"]], "O17": [4, ["O14"]], "O19": [4, ["O16", "O17"]], "O20": [5, ["O19"]], "O21": [5, ["O17"]], "O22": [5, ["O19"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G7": [2, ["G5"]], "G8": [2, ["G5"]], "G10": [3, ["A12"]], "G12": [3, ["G4"]], "G33": [3, ["G32", "G12"]], "G13": [4, ["G10", "G23"]], "G15": [4, ["G33", "G13", "G7"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U5": [2, ["U3"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S4": [1, ["S2"]], "S6": [2, ["S4"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]], "S8": [3, ["S5"]]}
--
-- Gra (AttackPlan), HUNT_MANOEUVRE = 12, BOMBARDMENT = 13:
--   START_VALUE_MAX = 600, RETREAT_MAX = 100, CELL_MAX = 63
--   MANOEUVRE_AGE = [0, 0, 0, 0, 1, 1, 0, 1, 2, 2, 2, 2, 1, 5]
--   MANOEUVRE_TECH = ["", "", "A3", "A4", "A5", "A6", "", "A21", "A11", "A9", "A10", "A30", "A64", "A18"]
--   ORDER_KEYS = ["squad", "manoeuvre", "target", "waypoints", "start", "start_value", "retreat", "flank_left", "escort", "hold"]
--   COVER_ENGINES = [11, 22]
--   COVER_ENGINE_TECH = "A6"
--   COVER_WAGON = 36
--   COVER_WAGON_TECH = "A25"

-- ---- jednostki ----

-- Liczba rodzajów jednostek (UnitTypes.count()).
create or replace function private.unit_count()
returns integer
language sql
immutable
set search_path = ''
as $$ select 51 $$;
revoke all on function private.unit_count() from public, anon, authenticated;
grant execute on function private.unit_count() to service_role;

-- Udźwig łupu jednej jednostki (UnitTypes.CARRY).
create or replace function private.unit_carry(unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[5, 5, 5, 5, 5, 5, 10, 5, 5, 5, 10, 0, 5, 5, 10, 50, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0, 0, 0, 5, 5, 5, 5, 5, 0, 0, 0, 0, 10, 10, 5, 5, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0])[unit + 1], 0)
$$;
revoke all on function private.unit_carry(integer) from public, anon, authenticated;
grant execute on function private.unit_carry(integer) to service_role;

-- Utrzymanie jednej jednostki w żywności na godzinę (UnitTypes.UPKEEP).
create or replace function private.unit_upkeep(unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[2, 2, 2, 2, 2, 2, 4, 2, 2, 2, 4, 10, 2, 2, 4, 4, 2, 2, 6, 2, 2, 2, 8, 6, 10, 12, 16, 20, 2, 2, 6, 2, 2, 8, 12, 16, 8, 4, 4, 2, 2, 2, 2, 2, 2, 2, 2, 8, 8, 6, 4])[unit + 1], 0)
$$;
revoke all on function private.unit_upkeep(integer) from public, anon, authenticated;
grant execute on function private.unit_upkeep(integer) to service_role;

-- Klasa jednostki (UnitTypes.unit_class).
create or replace function private.unit_class(unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[0, 0, 2, 1, 4, 4, 3, 0, 1, 2, 3, -1, -1, 0, 4, 4, 1, 1, 2, 0, -1, -1, -1, -1, -1, -1, -1, -1, -1, 1, 2, 0, 4, -1, -1, -1, -1, 3, 3, 0, 1, 2, 4, 4, 2, 0, 1, -1, -1, -1, -1])[unit + 1], -1)
$$;
revoke all on function private.unit_class(integer) from public, anon, authenticated;
grant execute on function private.unit_class(integer) to service_role;

-- Koszt jednostki w surowcach (UnitTypes.resource_cost).
create or replace function private.unit_res_cost(p_unit integer)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  select array(select (e #>> '{}')::bigint from jsonb_array_elements(coalesce(
    '[[0, 0, 13, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 20, 0], [60, 0, 0, 0], [0, 0, 10, 0], [0, 0, 6, 0], [0, 0, 15, 0], [40, 0, 0, 0], [0, 0, 20, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 19, 0], [0, 0, 10, 0], [15, 0, 10, 0], [50, 0, 0, 0], [40, 0, 0, 0], [60, 0, 0, 0], [80, 0, 0, 0], [120, 0, 0, 0], [150, 0, 0, 0], [0, 0, 15, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 13, 0], [0, 0, 15, 0], [60, 0, 0, 0], [80, 0, 0, 0], [150, 0, 0, 0], [120, 0, 0, 0], [0, 0, 25, 0], [0, 0, 15, 0], [0, 0, 19, 0], [0, 0, 20, 0], [0, 0, 24, 0], [0, 0, 20, 0], [0, 0, 15, 0], [0, 0, 24, 0], [0, 0, 19, 0], [0, 0, 20, 0], [120, 0, 0, 0], [120, 0, 0, 0], [100, 0, 0, 0], [60, 0, 0, 0]]'::jsonb
      -> p_unit, '[0, 0, 0, 0]'::jsonb)) e)
$$;
revoke all on function private.unit_res_cost(integer) from public, anon, authenticated;

-- Towary za jedną jednostkę (UnitTypes.goods_cost) jako {towar: ilość}; spoza tablicy {}.
create or replace function private.unit_goods_cost(p_unit integer)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select coalesce('[{"13": 1}, {"11": 2}, {"15": 1, "17": 30}, {"6": 1, "8": 1}, {"20": 2}, {"0": 2}, {"18": 1, "21": 1}, {"10": 1}, {"6": 1, "7": 1, "8": 1}, {"16": 1, "17": 30}, {"12": 1, "18": 1, "21": 1}, {"9": 2, "37": 1}, {}, {}, {"18": 1, "21": 1}, {"19": 1, "21": 1}, {"8": 1, "26": 1}, {"25": 1, "26": 1}, {"28": 1, "29": 15}, {"8": 1, "24": 1}, {}, {}, {"9": 2}, {"14": 1}, {"37": 2}, {"23": 10}, {"23": 20}, {"9": 2}, {}, {"32": 1, "33": 1}, {"30": 1, "34": 15, "35": 3}, {"31": 1}, {"20": 2, "35": 2}, {"23": 15, "35": 2}, {"23": 25, "35": 3}, {"23": 40, "35": 5}, {"19": 1, "21": 1, "23": 20}, {"12": 1, "18": 1, "21": 1, "24": 1, "27": 1}, {"11": 2, "18": 1, "21": 1}, {"24": 1, "30": 1, "34": 5, "35": 1}, {"38": 1, "39": 1}, {"34": 15, "35": 3, "40": 1}, {"34": 10, "35": 2, "41": 1}, {"42": 2, "43": 1}, {"34": 15, "35": 3, "44": 1}, {"34": 10, "35": 2, "44": 1}, {"24": 1, "45": 3}, {"23": 40, "35": 5}, {"23": 35, "35": 6}, {"19": 1, "21": 1, "23": 25, "35": 4}, {"23": 10, "35": 8}]'::jsonb
    -> p_unit, '{}'::jsonb)
$$;
revoke all on function private.unit_goods_cost(integer) from public, anon, authenticated;

-- Jednostki: [epoka, technologia ("" = bez), budynek rekrutacji (BuildingTypes.Kind)], indeks = UnitTypes.Unit.
create or replace function private.unit_rules()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '[[0, "", 18], [0, "", 18], [0, "", 20], [0, "A21", 19], [0, "A3", 14], [0, "S1", 22], [0, "A7", 17], [1, "", 18], [1, "A46", 19], [1, "A47", 20], [1, "A22", 17], [1, "A6", 46], [0, "", 18], [0, "", 18], [1, "S3", 22], [0, "", 17], [2, "A8", 19], [2, "A23", 19], [2, "A8", 20], [2, "A50", 18], [0, "", 18], [1, "A5", 18], [1, "A6", 46], [0, "A35", 46], [1, "A36", 46], [2, "A9", 46], [2, "A9", 46], [2, "A10", 46], [2, "A30", 36], [3, "A24", 19], [3, "A55", 20], [3, "A52", 18], [3, "A54", 44], [3, "A13", 44], [3, "A14", 44], [3, "A13", 44], [3, "A25", 46], [2, "A51", 17], [0, "", 21], [4, "A56", 18], [4, "A57", 19], [4, "A15", 20], [4, "A58", 43], [2, "U13", 42], [5, "A17", 20], [5, "A29", 18], [5, "A19", 19], [5, "A14", 44], [5, "A18", 44], [5, "A20", 44], [5, "A37", 44]]'::jsonb
$$;
revoke all on function private.unit_rules() from public, anon, authenticated;
grant execute on function private.unit_rules() to service_role;

-- Czas szkolenia jednostki `p_unit` w budynku na poziomie `p_level` w ms (RecruitmentConfig.train_ms).
create or replace function private.train_ms(p_unit integer, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[20, 20, 25, 40, 30, 30, 45, 25, 50, 35, 60, 90, 15, 10, 40, 45, 50, 60, 45, 30, 20, 25, 75, 60, 80, 100, 120, 150, 30, 70, 75, 25, 60, 120, 120, 120, 90, 75, 45, 35, 80, 80, 80, 60, 100, 100, 100, 120, 120, 120, 120])[p_unit + 1], 0)::bigint
    * 1000 * 100 / (array[100, 120, 140, 170, 200, 230, 260, 300, 340, 400, 460, 520, 590, 660, 740, 820, 910, 1000, 1100, 1200, 1310, 1420, 1540, 1660, 1790, 1920, 2060, 2200, 2350, 2500])[least(greatest(p_level, 1), 30)]
$$;
revoke all on function private.train_ms(integer, bigint) from public, anon, authenticated;

-- Złoto na dobę za jedną machinę (SiegeUpkeep.rate); 0 dla jednostek, które nie płacą.
create or replace function private.siege_upkeep_rate(p_unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case when p_unit in (11, 22, 23, 24, 36, 50) then 1
    when p_unit in (25, 26, 27, 33, 34, 35, 47, 48, 49) then 3 else 0 end
$$;
revoke all on function private.siege_upkeep_rate(integer) from public, anon, authenticated;
grant execute on function private.siege_upkeep_rate(integer) to service_role;

-- Siła obrony z kopii zamku (Strength.defense): artyleria epoki VI w obronie nie walczy, więc liczy się za 0.
create or replace function private.defense_strength(p_castle jsonb, p_layout jsonb)
returns integer
language plpgsql
immutable
set search_path = ''
as $$
declare
  unit_power constant integer[] := array[11, 8, 7, 11, 5, 0, 15, 11, 16, 8, 25, 50, 5, 6, 4, 0, 13, 16, 12, 12, 6, 7, 0, 0, 0, 0, 0, 0, 9, 15, 16, 14, 15, 0, 0, 0, 0, 39, 14, 17, 27, 20, 27, 0, 22, 18, 30, 0, 0, 0, 0];
  garrison_power constant integer[] := array[12, 9, 7, 13, 6, 0, 16, 12, 18, 9, 27, 56, 5, 7, 5, 0, 15, 17, 13, 13, 6, 8, 0, 0, 0, 0, 0, 0, 10, 16, 17, 15, 16, 0, 0, 0, 0, 43, 15, 19, 30, 21, 27, 0, 24, 19, 32, 0, 0, 0, 0];
  trap_power constant integer[] := array[6, 4, 4, 4, 7];
  fort_power constant integer[] := array[3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 102, 110, 118, 127, 136, 145, 155, 165, 175, 186, 2, 3, 4, 6, 9, 11, 13, 16, 19, 22, 25, 28, 32, 36, 40, 44, 48, 53, 58, 63, 68, 73, 79, 85, 91, 97, 103, 110, 117, 124, 4, 6, 8, 12, 18, 22, 27, 32, 38, 44, 50, 57, 64, 72, 80, 88, 97, 106, 116, 126, 136, 147, 158, 170, 182, 194, 207, 220, 234, 248, 23, 25, 29, 34, 40, 46, 52, 58, 65, 73, 81, 89, 98, 108, 118, 128, 139, 151, 163, 175, 188, 202, 216, 230, 245, 261, 277, 293, 310, 328, 3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 102, 110, 118, 127, 136, 145, 155, 165, 175, 186, 24, 27, 31, 37, 45, 51, 58, 66, 75, 84, 93, 103, 114, 126, 138, 150, 163, 177, 192, 207, 222, 238, 255, 273, 291, 309, 328, 348, 369, 390, 25, 28, 33, 40, 49, 57, 65, 74, 84, 95, 106, 118, 130, 144, 158, 172, 188, 204, 221, 238, 256, 275, 295, 315, 336, 358, 380, 403, 427, 452, 26, 30, 35, 43, 54, 62, 72, 82, 94, 106, 118, 132, 146, 162, 178, 194, 212, 230, 250, 270, 290, 312, 334, 358, 382, 406, 432, 458, 486, 514, 6, 9, 13, 19, 27, 33, 40, 48, 57, 66, 75, 85, 96, 108, 120, 132, 145, 159, 174, 189, 204, 220, 237, 255, 273, 291, 310, 330, 351, 372, 25, 28, 33, 40, 49, 57, 65, 74, 84, 95, 106, 118, 130, 144, 158, 172, 188, 204, 221, 238, 256, 275, 295, 315, 336, 358, 380, 403, 427, 452];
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
        and private.json_trunc_int(e.v -> 1) between 0 and 50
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
  -- powyżej 30 liczy się jak 30 (BattleConfig.building_hp), plac budowy (poziom 0) nie liczy się;
  -- Pomost strzelecki (PLATFORM = 40) ma w tablicy piąte miejsce (Strength.FORTS), za wieżą, a Baszta okrągła
  -- (ROUND_TOWER = 41) szóste; za nimi Bastion (52), Kazamata (59), Reduta (60) i Fort zewnętrzny (61)
  total := total + coalesce((
    select sum(fort_power[(case when b.kind = 40 then 4 when b.kind = 41 then 5
      when b.kind = 52 then 6 when b.kind = 59 then 7 when b.kind = 60 then 8 when b.kind = 61 then 9 else b.kind end) * 30 + least(b.lv, 30)])
    from (
      select distinct on (private.json_trunc_int(e.v -> 0)) private.json_trunc_int(e.v -> 1) as kind,
        private.json_trunc_int(e.v -> 2) as lv
      from jsonb_array_elements(case when jsonb_typeof(castle -> 'grid' -> 'buildings') = 'array'
        then castle -> 'grid' -> 'buildings' else '[]'::jsonb end) with ordinality as e(v, ord)
      where case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 7 else false end
        and private.json_trunc_int(e.v -> 0) is not null
      order by private.json_trunc_int(e.v -> 0), e.ord
    ) b
    where (b.kind between 0 and 3 or b.kind in (40, 41, 52, 59, 60, 61)) and b.lv >= 1
  ), 0);

  return least(total, 2147483647)::integer;
end;
$$;
revoke all on function private.defense_strength(jsonb, jsonb) from public, anon, authenticated;
grant execute on function private.defense_strength(jsonb, jsonb) to service_role;

-- ---- technologie ----

-- Drzewko technologii (TechTree.TECHS): kod → [epoka, wymagane], z A16, A18, A20 i A37.
create or replace function private.tech_tree()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A17": [4, ["A15"]], "A16": [4, ["A14"]], "A19": [5, ["A17"]], "A29": [5, ["A17"]], "A18": [5, ["A16"]], "A20": [5, ["A18"]], "A37": [5, ["A18"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O16": [4, ["O12", "O14"]], "O17": [4, ["O14"]], "O19": [4, ["O16", "O17"]], "O20": [5, ["O19"]], "O21": [5, ["O17"]], "O22": [5, ["O19"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G7": [2, ["G5"]], "G8": [2, ["G5"]], "G10": [3, ["A12"]], "G12": [3, ["G4"]], "G33": [3, ["G32", "G12"]], "G13": [4, ["G10", "G23"]], "G15": [4, ["G33", "G13", "G7"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U5": [2, ["U3"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S4": [1, ["S2"]], "S6": [2, ["S4"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]], "S8": [3, ["S5"]]}'::jsonb
$$;
revoke all on function private.tech_tree() from public, anon, authenticated;
grant execute on function private.tech_tree() to service_role;

-- Koszt i czas technologii (ResearchConfig.tech_cost i tech_time_ms): [drewno, kamień, żywność, złoto, ms].
create or replace function private.research_tech()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [100, 50, 50, 0, 60000], "A2": [100, 50, 50, 0, 60000], "A3": [160, 50, 140, 0, 126000], "A4": [125, 40, 110, 0, 93000], "A7": [310, 100, 275, 0, 252000], "A21": [195, 65, 175, 0, 159000], "A38": [160, 50, 140, 0, 126000], "A39": [90, 30, 80, 0, 60000], "A40": [125, 40, 110, 0, 93000], "A41": [160, 50, 140, 0, 126000], "A42": [125, 40, 110, 0, 93000], "A43": [160, 50, 140, 0, 126000], "A44": [195, 65, 175, 0, 159000], "A45": [195, 65, 175, 0, 159000], "A35": [125, 40, 110, 0, 93000], "A5": [605, 200, 540, 0, 3060000], "A6": [565, 185, 500, 0, 2790000], "A22": [725, 240, 645, 0, 3870000], "A46": [685, 225, 610, 0, 3600000], "A47": [565, 185, 500, 0, 2790000], "A36": [605, 200, 540, 0, 3060000], "A64": [725, 240, 645, 0, 3870000], "A48": [3725, 1240, 3310, 0, 20160000], "A49": [3885, 1295, 3455, 0, 21240000], "A50": [3885, 1295, 3455, 0, 21240000], "A51": [4695, 1565, 4175, 0, 26640000], "A8": [4050, 1350, 3600, 0, 22320000], "A23": [4210, 1400, 3740, 0, 23400000], "A11": [2915, 970, 2590, 0, 15480000], "A9": [2430, 810, 2160, 0, 12240000], "A12": [4615, 1535, 4100, 10, 24264000], "A10": [2590, 860, 2300, 0, 13320000], "A30": [2430, 810, 2160, 0, 12240000], "A24": [13605, 4535, 12095, 0, 37440000], "A52": [11660, 3885, 10365, 0, 30960000], "A53": [14900, 4965, 13245, 0, 41760000], "A54": [12960, 4320, 11520, 0, 35280000], "A55": [14255, 4750, 12670, 0, 39600000], "A13": [11015, 3670, 9790, 0, 28800000], "A14": [13605, 4535, 12095, 0, 36720000], "A25": [11015, 3670, 9790, 0, 28800000], "A56": [59615, 19870, 52990, 0, 52200000], "A57": [59615, 19870, 52990, 0, 52200000], "A15": [46655, 15550, 41470, 0, 38700000], "A58": [57020, 19005, 50685, 0, 48600000], "A17": [57020, 19005, 50685, 0, 48600000], "A16": [49245, 16415, 43775, 0, 41400000], "A19": [207360, 69120, 184320, 0, 52920000], "A29": [207360, 69120, 184320, 0, 52920000], "A18": [207360, 69120, 184320, 0, 52920000], "A20": [248830, 82940, 221180, 0, 64800000], "A37": [248830, 82940, 221180, 0, 64800000], "A60": [90, 30, 80, 0, 60000], "A61": [565, 185, 500, 0, 2790000], "A62": [2430, 810, 2160, 0, 12240000], "A63": [3725, 1240, 3310, 0, 20160000], "O1": [90, 150, 60, 0, 90000], "O2": [60, 100, 40, 0, 60000], "O3": [80, 140, 55, 0, 93000], "O25": [100, 50, 50, 0, 60000], "O23": [60, 100, 40, 0, 60000], "O24": [375, 630, 250, 0, 2790000], "O28": [1620, 2700, 1080, 0, 12240000], "O29": [2480, 4140, 1655, 0, 20160000], "O4": [405, 675, 270, 0, 3060000], "O5": [375, 630, 250, 0, 2790000], "O30": [375, 630, 250, 0, 2790000], "O6": [1725, 2880, 1150, 0, 13320000], "O7": [2160, 3600, 1440, 0, 17280000], "O8": [2160, 3600, 1440, 0, 17280000], "O9": [2375, 3960, 1580, 0, 19440000], "O10": [2375, 3960, 1580, 0, 19440000], "O26": [2160, 3600, 1440, 0, 17280000], "O27": [2590, 4320, 1725, 0, 21240000], "O11": [7340, 12240, 4895, 0, 28800000], "O12": [7775, 12960, 5180, 0, 30960000], "O13": [9070, 15120, 6045, 0, 36720000], "O14": [16200, 27000, 10800, 15, 66960000], "O15": [34560, 57600, 23040, 0, 44100000], "O16": [39740, 66240, 26495, 0, 52200000], "O17": [34560, 57600, 23040, 0, 44100000], "O19": [67390, 112320, 44925, 20, 89100000], "O20": [158975, 264960, 105980, 0, 62640000], "O21": [145150, 241920, 96765, 0, 56160000], "O22": [158975, 264960, 105980, 0, 62640000], "G1": [100, 50, 50, 0, 90000], "G2": [100, 50, 50, 0, 60000], "G18": [100, 50, 50, 0, 60000], "G19": [140, 70, 70, 0, 93000], "G20": [140, 70, 70, 0, 93000], "G21": [100, 50, 50, 0, 60000], "G24": [140, 70, 70, 0, 93000], "G4": [140, 70, 70, 0, 93000], "G28": [100, 50, 50, 0, 60000], "G30": [270, 135, 135, 0, 189000], "G5": [630, 315, 315, 0, 2790000], "G6": [1010, 505, 505, 5, 4590000], "G29": [675, 335, 335, 0, 3060000], "G31": [1350, 675, 675, 5, 6480000], "G22": [2520, 1260, 1260, 0, 11160000], "G23": [3420, 1710, 1710, 0, 16200000], "G32": [7020, 3510, 3510, 10, 35064000], "G7": [2700, 1350, 1350, 0, 12240000], "G8": [2700, 1350, 1350, 0, 12240000], "G10": [12240, 6120, 6120, 0, 28800000], "G12": [10800, 5400, 5400, 0, 24480000], "G33": [27000, 13500, 13500, 15, 67968000], "G13": [63360, 31680, 31680, 0, 49500000], "G15": [112320, 56160, 56160, 20, 89100000], "G25": [100, 50, 50, 0, 60000], "G26": [630, 315, 315, 0, 2790000], "G27": [2700, 1350, 1350, 0, 12240000], "U1": [40, 30, 130, 0, 60000], "U2": [40, 30, 130, 0, 60000], "U3": [250, 185, 815, 0, 2790000], "U5": [1080, 810, 3510, 0, 12240000], "U13": [1150, 860, 3740, 0, 13320000], "U14": [40, 30, 130, 0, 60000], "U15": [250, 185, 815, 0, 2790000], "U16": [1080, 810, 3510, 0, 12240000], "S1": [50, 30, 120, 0, 60000], "S2": [50, 30, 120, 0, 60000], "S3": [315, 185, 755, 0, 2790000], "S4": [315, 185, 755, 0, 2790000], "S6": [1350, 810, 3240, 0, 12240000], "S5": [1350, 810, 3240, 0, 12240000], "S14": [5130, 3075, 12310, 0, 48600000], "S8": [5760, 3455, 13820, 0, 26640000]}'::jsonb
$$;
revoke all on function private.research_tech() from public, anon, authenticated;

-- ---- manewr Bombardowanie ----

-- Plan z klienta: tablica rozkazów, po jednym na oddział armii ze startu (oddziały 1..n bez powtórek),
-- same liczby całkowite w zakresach gry (AttackPlan w grze: START_VALUE_MAX = 600, RETREAT_MAX = 100,
-- CELL_MAX = 63, manewry 0..13, start 0..2, do 3 punktów trasy, `escort` 1..n tylko gdy jest, `hold` kratka
-- 0..63 tylko przy Ostrzale). Klucze spoza listy, złe typy, za duże
-- wartości i plan ponad 16 384 B → `bad_plan`. Zwraca plan bez zmian.
create or replace function private.check_plan(p_plan jsonb, p_squads integer)
returns jsonb
language plpgsql
immutable
set search_path = ''
as $$
declare
  e jsonb;
  w jsonb;
  k text;
  v_seen integer[] := '{}';
  v_squad integer;
begin
  if p_plan is null or jsonb_typeof(p_plan) <> 'array' or jsonb_array_length(p_plan) < 1
      or jsonb_array_length(p_plan) > p_squads or pg_column_size(p_plan) > 16384 then
    raise exception 'bad_plan' using errcode = 'P0001';
  end if;
  for e in select value from jsonb_array_elements(p_plan) loop
    if jsonb_typeof(e) <> 'object' then
      raise exception 'bad_plan' using errcode = 'P0001';
    end if;
    for k in select jsonb_object_keys(e) loop
      if k not in ('squad', 'manoeuvre', 'target', 'waypoints', 'start', 'start_value', 'retreat', 'flank_left', 'escort',
          'hold') then
        raise exception 'bad_plan' using errcode = 'P0001';
      end if;
    end loop;
    if not (private.json_int(e -> 'squad', 1, p_squads) is not null
        and private.json_int(e -> 'manoeuvre', 0, 13) is not null
        and private.json_int(e -> 'start', 0, 2) is not null
        and private.json_int(e -> 'start_value', 0, 600) is not null
        and private.json_int(e -> 'retreat', 0, 100) is not null
        and jsonb_typeof(e -> 'flank_left') = 'boolean'
        and private.plan_cell(e -> 'target', -1)
        and jsonb_typeof(e -> 'waypoints') = 'array' and jsonb_array_length(e -> 'waypoints') <= 3
        and (not (e ? 'escort') or private.json_int(e -> 'escort', 1, p_squads) is not null)
        and (not (e ? 'hold')
          or (private.plan_cell(e -> 'hold', 0) and private.json_int(e -> 'manoeuvre', 1, 1) is not null))) then
      raise exception 'bad_plan' using errcode = 'P0001';
    end if;
    for w in select value from jsonb_array_elements(e -> 'waypoints') loop
      if not private.plan_cell(w, 0) then
        raise exception 'bad_plan' using errcode = 'P0001';
      end if;
    end loop;
    v_squad := (e ->> 'squad')::integer;
    if v_squad = any (v_seen) then
      raise exception 'bad_plan' using errcode = 'P0001';
    end if;
    v_seen := v_seen || v_squad;
  end loop;
  return p_plan;
end;
$$;
revoke all on function private.check_plan(jsonb, integer) from public, anon, authenticated;
grant execute on function private.check_plan(jsonb, integer) to service_role;

-- Null, gdy każdy manewr planu `p_plan` jest dostępny w epoce `p_age` przy badaniach `p_done` (zamek atakującego na
-- serwerze) dla armii `p_army` ([rodzaj, liczba] po kolei, null: armia nieznana); inaczej `bad_plan`. Przy znanej armii
-- Na machiny (12) tylko dla oddziału konnicy, a Bombardowanie (13) tylko dla Haubicy. Kształtu nie sprawdza: robi to
-- check_plan w launch_attack i begin_bot_attack. Wpis bez poprawnego manewru pomija.
create or replace function private.plan_techs_problem(p_plan jsonb, p_done jsonb, p_age integer, p_army jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  e jsonb;
  m bigint;
  v_squad bigint;
  v_unit bigint;
  v_tech text;
begin
  if p_plan is null or jsonb_typeof(p_plan) <> 'array' then
    return null;
  end if;
  for e in select value from jsonb_array_elements(p_plan) loop
    m := private.json_int(e -> 'manoeuvre', 0, 13);
    if m is null then
      continue;  -- kształt (także manewr spoza 0..13) sprawdza check_plan; tu tylko epoka i technologia
    end if;
    if (array[0, 0, 0, 0, 1, 1, 0, 1, 2, 2, 2, 2, 1, 5])[m + 1] > coalesce(p_age, 0) then
      return 'bad_plan';
    end if;
    v_tech := (array['', '', 'A3', 'A4', 'A5', 'A6', '', 'A21', 'A11', 'A9', 'A10', 'A30', 'A64', 'A18'])[m + 1];
    if m = 7 and jsonb_typeof(p_army) = 'array' then
      v_squad := private.json_int(e -> 'squad', 1, 2147483647);
      v_unit := case when v_squad is not null and v_squad <= jsonb_array_length(p_army)
          and jsonb_typeof(p_army -> (v_squad - 1)::integer) = 'array'
        then private.json_int(p_army -> (v_squad - 1)::integer -> 0, 0, 2147483647) end;
      if v_unit in (11, 22) then
        v_tech := 'A6';
      elsif v_unit = 36 then
        v_tech := 'A25';  -- Osłona Wozem bojowym (#627, ADR 0080)
      end if;
    end if;
    if m in (12, 13) and jsonb_typeof(p_army) = 'array' then
      -- Na machiny (#692, ADR 0087): tylko oddział konnicy (klasa szybka 3); Bombardowanie (#1089, ADR 0184): tylko Haubica
      v_squad := private.json_int(e -> 'squad', 1, 2147483647);
      v_unit := case when v_squad is not null and v_squad <= jsonb_array_length(p_army)
          and jsonb_typeof(p_army -> (v_squad - 1)::integer) = 'array'
        then private.json_int(p_army -> (v_squad - 1)::integer -> 0, 0, 2147483647) end;
      if v_unit is null or (m = 12 and private.unit_class(v_unit::integer) <> 3) or (m = 13 and v_unit <> 48) then
        return 'bad_plan';
      end if;
    end if;
    if v_tech <> '' and not (jsonb_typeof(p_done) = 'array' and p_done @> jsonb_build_array(v_tech)) then
      return 'bad_plan';
    end if;
  end loop;
  return null;
end;
$$;
revoke all on function private.plan_techs_problem(jsonb, jsonb, integer, jsonb) from public, anon, authenticated;
grant execute on function private.plan_techs_problem(jsonb, jsonb, integer, jsonb) to service_role;

-- Wersja bez armii (jak dotąd): Osłona zawsze z A21.
create or replace function private.plan_techs_problem(p_plan jsonb, p_done jsonb, p_age integer)
returns text
language sql
immutable
set search_path = ''
as $$
  select private.plan_techs_problem(p_plan, p_done, p_age, null::jsonb)
$$;
revoke all on function private.plan_techs_problem(jsonb, jsonb, integer) from public, anon, authenticated;
grant execute on function private.plan_techs_problem(jsonb, jsonb, integer) to service_role;
