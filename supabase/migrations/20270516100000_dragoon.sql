-- Dragon (#1255, ADR 0206): szybka jednostka epoki V (4), klasa szybka (3), rodzaj jednostki 55, po A27 Pistolet kołowy
-- (jak Rajtar, `20270515100000_reiter.sql`). Drzewko, koszty badań i towary bez zmian.
--
-- 1. Tabele jednostek. Szkoli go Stajnia (STABLE = 17) po A27. Koszt: 22 żywności, siodło (18), koń (21), 10 kul (34),
--    2 prochu (35) i muszkiet (40), bez złota; utrzymanie 4 żywności na godzinę i udźwig 10 jak konnica, szkolenie
--    100 s, siła obrony 22 (w garnizonie 24). Liczby TYMCZASOWE. Bez tej migracji zapis zamku z Dragonem odpada
--    (`unit_count`, `unit_rules`). Zamek epoki niższej niż V i zamek bez A27 dostaje odmowę tych samych reguł co dotąd
--    (`unit_age`, `unit_locked`). Funkcje to najnowsze wersje z `20270515100000_reiter.sql` z dopisaną jednostką 55.
--    `private.unit_goods_cost_at`, bilans zbrojowni i plan szkolenia (`private.train_plan`) biorą dane z tych funkcji.
-- 2. Wersja symulacji. Zsiadanie Dragona liczy na serwerze ten sam kod GDScript (weryfikator). Starszy pack nie zna
--    jednostki 55, więc atak z nią i wersją symulacji poniżej DRAGOON_SIM_VERSION = 2900 (BattleConfig, wydanie 0.29.0,
--    jak Rajtar) to `unsupported_version` (wyzwalacz na `public.attacks`, wzór `private.attacks_check_reiter`).
-- 3. Fale po samouczku. W epokach V i VI (VI jak V do czasu #1092) obok Rajtara idzie 1 Dragon, więc skład bazowy ma
--    16 wrogów zamiast 15: AGE_BASES = [[8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1, 1], [8, 3, 3, 1, 1]].
--    `private.pve_endless_wave` to wersja z `20270501100000_age_six_balance.sql` z nowymi liczbami; nagroda za falę
--    rośnie z liczbą wrogów jak dotąd. Póki epoka V jest zamknięta (`private.open_ages` = 4), fale tego nie widzą.
--
-- Antycheat: klient nie wyszkoli Dragona bez A27, w zamku epoki niższej niż V, bez Stajni ani bez muszkietu, kul
-- i prochu w zbrojowni (`unit_rules`, `unit_no_goods`).
--
-- Starszy klient nie zna jednostki 55: przy wczytaniu pomija taki oddział (Recruitment.load_data), więc w jego bitwie
-- (i w powtórce jego packiem) Dragon obrońcy nie staje; obrońca traci wtedy tylko ten oddział w tej bitwie. Nowych
-- danych o graczu nie ma. `create or replace` zostawia uprawnienia; mimo to powtarzamy je jawnie: revoke dla wszystkich,
-- a grant dla service_role tylko tam, gdzie miały go wcześniejsze migracje. Liczby pilnują testy gry
-- (`tests/test_dragoon.gd`, `tests/test_army_research_goods_sanity.gd` i testy zgodności tabel) po znacznikach, a pgTAP
-- `supabase/tests/database/dragoon_test.sql`. Migrację wgrywa CI po merge'u, PRZED wydaniem klienta z #1255.
--
-- Tablice jednostek (indeks = UnitTypes.Unit):
--   UNIT_COUNT = 56
--   CARRY = [5, 5, 5, 5, 5, 5, 10, 5, 5, 5, 10, 0, 5, 5, 10, 50, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0, 0, 0, 5, 5, 5, 5, 5, 0, 0, 0, 0, 10, 10, 5, 5, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0, 0, 10, 15, 10, 10]
--   UPKEEP = [2, 2, 2, 2, 2, 2, 4, 2, 2, 2, 4, 10, 2, 2, 4, 4, 2, 2, 6, 2, 2, 2, 8, 6, 10, 12, 16, 20, 2, 2, 6, 2, 2, 8, 12, 16, 8, 4, 4, 2, 2, 2, 2, 2, 2, 2, 2, 8, 8, 6, 4, 2, 4, 6, 4, 4]
--   UNIT_CLASS = [0, 0, 2, 1, 4, 4, 3, 0, 1, 2, 3, -1, -1, 0, 4, 4, 1, 1, 2, 0, -1, -1, -1, -1, -1, -1, -1, -1, -1, 1, 2, 0, 4, -1, -1, -1, -1, 3, 3, 0, 1, 2, 4, 4, 2, 0, 1, -1, -1, -1, -1, 4, 3, 3, 3, 3]
--   UNIT_COST = [[0, 0, 13, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 20, 0], [60, 0, 0, 0], [0, 0, 10, 0], [0, 0, 6, 0], [0, 0, 15, 0], [40, 0, 0, 0], [0, 0, 20, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 19, 0], [0, 0, 10, 0], [15, 0, 10, 0], [50, 0, 0, 0], [40, 0, 0, 0], [60, 0, 0, 0], [80, 0, 0, 0], [120, 0, 0, 0], [150, 0, 0, 0], [0, 0, 15, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 13, 0], [0, 0, 15, 0], [60, 0, 0, 0], [80, 0, 0, 0], [150, 0, 0, 0], [120, 0, 0, 0], [0, 0, 25, 0], [0, 0, 15, 0], [0, 0, 19, 0], [0, 0, 20, 0], [0, 0, 24, 0], [0, 0, 20, 0], [0, 0, 15, 0], [0, 0, 24, 0], [0, 0, 19, 0], [0, 0, 20, 0], [120, 0, 0, 0], [120, 0, 0, 0], [100, 0, 0, 0], [60, 0, 0, 0], [60, 0, 0, 25], [0, 0, 20, 0], [0, 0, 25, 0], [0, 0, 22, 0], [0, 0, 22, 0]]
--   UNIT_GOODS_COST = [{"13": 1}, {"11": 2}, {"15": 1, "17": 30}, {"6": 1, "8": 1}, {"20": 2}, {"0": 2}, {"18": 1, "21": 1}, {"10": 1}, {"6": 1, "7": 1, "8": 1}, {"16": 1, "17": 30}, {"12": 1, "18": 1, "21": 1}, {"9": 2, "37": 1}, {}, {}, {"18": 1, "21": 1}, {"19": 1, "21": 1}, {"8": 1, "26": 1}, {"25": 1, "26": 1}, {"28": 1, "29": 15}, {"8": 1, "24": 1}, {}, {}, {"9": 2}, {"14": 1}, {"37": 2}, {"23": 10}, {"23": 20}, {"9": 2}, {}, {"32": 1, "33": 1}, {"30": 1, "34": 15, "35": 3}, {"31": 1}, {"20": 2, "35": 2}, {"23": 15, "35": 2}, {"23": 25, "35": 3}, {"23": 40, "35": 5}, {"19": 1, "21": 1, "23": 20}, {"12": 1, "18": 1, "21": 1, "24": 1, "27": 1}, {"11": 2, "18": 1, "21": 1}, {"24": 1, "30": 1, "34": 5, "35": 1}, {"38": 1, "39": 1}, {"34": 15, "35": 3, "40": 1}, {"34": 10, "35": 2, "41": 1}, {"42": 2, "43": 1}, {"34": 15, "35": 3, "44": 1}, {"34": 10, "35": 2, "44": 1}, {"24": 1, "45": 3}, {"23": 40, "35": 5}, {"23": 35, "35": 6}, {"19": 1, "21": 1, "23": 25, "35": 4}, {"23": 10, "35": 8}, {"42": 4, "43": 6}, {"18": 1, "21": 1, "28": 1, "29": 10}, {"12": 1, "18": 1, "21": 1, "24": 1, "33": 1}, {"18": 1, "21": 1, "34": 10, "35": 2, "47": 2}, {"18": 1, "21": 1, "34": 10, "35": 2, "40": 1}]
--   UNIT_RULES = [[0, "", 18], [0, "", 18], [0, "", 20], [0, "A21", 19], [0, "A3", 14], [0, "S1", 22], [0, "A7", 17], [1, "", 18], [1, "A46", 19], [1, "A47", 20], [1, "A22", 17], [1, "A6", 46], [0, "", 18], [0, "", 18], [1, "S3", 22], [0, "", 17], [2, "A8", 19], [2, "A23", 19], [2, "A8", 20], [2, "A50", 18], [0, "", 18], [1, "A5", 18], [1, "A6", 46], [0, "A35", 46], [1, "A36", 46], [2, "A9", 46], [2, "A9", 46], [2, "A10", 46], [2, "A30", 36], [3, "A24", 19], [3, "A55", 20], [3, "A52", 18], [3, "A54", 44], [3, "A13", 44], [3, "A14", 44], [3, "A13", 44], [3, "A25", 46], [2, "A51", 17], [0, "", 21], [4, "A56", 18], [4, "A57", 19], [4, "A15", 20], [4, "A58", 43], [2, "U13", 42], [5, "A17", 20], [5, "A29", 18], [5, "A19", 19], [5, "A14", 44], [5, "A18", 44], [5, "A20", 44], [5, "A37", 44], [2, "U7", 63], [3, "A53", 17], [4, "A26", 17], [4, "A27", 17], [4, "A27", 17]]
--   TRAIN_TIME_S = [20, 20, 25, 40, 30, 30, 45, 25, 50, 35, 60, 90, 15, 10, 40, 45, 50, 60, 45, 30, 20, 25, 75, 60, 80, 100, 120, 150, 30, 70, 75, 25, 60, 120, 120, 120, 90, 75, 45, 35, 80, 80, 80, 60, 100, 100, 100, 120, 120, 120, 120, 600, 60, 90, 100, 100]
--   UNIT_POWER = [11, 8, 7, 11, 5, 0, 15, 11, 16, 8, 25, 50, 5, 6, 4, 0, 13, 16, 12, 12, 6, 7, 0, 0, 0, 0, 0, 0, 9, 15, 16, 14, 15, 0, 0, 0, 0, 39, 14, 17, 27, 20, 27, 0, 22, 18, 30, 0, 0, 0, 0, 0, 17, 37, 23, 22]
--   GARRISON_UNIT_POWER = [12, 9, 7, 13, 6, 0, 16, 12, 18, 9, 27, 56, 5, 7, 5, 0, 15, 17, 13, 13, 6, 8, 0, 0, 0, 0, 0, 0, 10, 16, 17, 15, 16, 0, 0, 0, 0, 43, 15, 19, 30, 21, 27, 0, 24, 19, 32, 0, 0, 0, 0, 0, 19, 41, 25, 24]
--   FORT_POWER = [3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 102, 110, 118, 127, 136, 145, 155, 165, 175, 186, 2, 3, 4, 6, 9, 11, 13, 16, 19, 22, 25, 28, 32, 36, 40, 44, 48, 53, 58, 63, 68, 73, 79, 85, 91, 97, 103, 110, 117, 124, 4, 6, 8, 12, 18, 22, 27, 32, 38, 44, 50, 57, 64, 72, 80, 88, 97, 106, 116, 126, 136, 147, 158, 170, 182, 194, 207, 220, 234, 248, 23, 25, 29, 34, 40, 46, 52, 58, 65, 73, 81, 89, 98, 108, 118, 128, 139, 151, 163, 175, 188, 202, 216, 230, 245, 261, 277, 293, 310, 328, 3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 102, 110, 118, 127, 136, 145, 155, 165, 175, 186, 24, 27, 31, 37, 45, 51, 58, 66, 75, 84, 93, 103, 114, 126, 138, 150, 163, 177, 192, 207, 222, 238, 255, 273, 291, 309, 328, 348, 369, 390, 25, 28, 33, 40, 49, 57, 65, 74, 84, 95, 106, 118, 130, 144, 158, 172, 188, 204, 221, 238, 256, 275, 295, 315, 336, 358, 380, 403, 427, 452, 26, 30, 35, 43, 54, 62, 72, 82, 94, 106, 118, 132, 146, 162, 178, 194, 212, 230, 250, 270, 290, 312, 334, 358, 382, 406, 432, 458, 486, 514, 6, 9, 13, 19, 27, 33, 40, 48, 57, 66, 75, 85, 96, 108, 120, 132, 145, 159, 174, 189, 204, 220, 237, 255, 273, 291, 310, 330, 351, 372, 25, 28, 33, 40, 49, 57, 65, 74, 84, 95, 106, 118, 130, 144, 158, 172, 188, 204, 221, 238, 256, 275, 295, 315, 336, 358, 380, 403, 427, 452]
--   TRAP_POWER = [6, 4, 4, 4, 7]
--
--   DRAGOON_SIM_VERSION = 2900

-- ---- tabele jednostek ----

-- Liczba rodzajów jednostek (UnitTypes.count()).
create or replace function private.unit_count()
returns integer
language sql
immutable
set search_path = ''
as $$ select 56 $$;
revoke all on function private.unit_count() from public, anon, authenticated;
grant execute on function private.unit_count() to service_role;

-- Udźwig łupu.
create or replace function private.unit_carry(unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[5, 5, 5, 5, 5, 5, 10, 5, 5, 5, 10, 0, 5, 5, 10, 50, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0, 0, 0, 5, 5, 5, 5, 5, 0, 0, 0, 0, 10, 10, 5, 5, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0, 0, 10, 15, 10, 10])[unit + 1], 0)
$$;
revoke all on function private.unit_carry(integer) from public, anon, authenticated;
grant execute on function private.unit_carry(integer) to service_role;

-- Utrzymanie w żywności na godzinę.
create or replace function private.unit_upkeep(unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[2, 2, 2, 2, 2, 2, 4, 2, 2, 2, 4, 10, 2, 2, 4, 4, 2, 2, 6, 2, 2, 2, 8, 6, 10, 12, 16, 20, 2, 2, 6, 2, 2, 8, 12, 16, 8, 4, 4, 2, 2, 2, 2, 2, 2, 2, 2, 8, 8, 6, 4, 2, 4, 6, 4, 4])[unit + 1], 0)
$$;
revoke all on function private.unit_upkeep(integer) from public, anon, authenticated;
grant execute on function private.unit_upkeep(integer) to service_role;

-- Klasa jednostki (-1: bez klasy).
create or replace function private.unit_class(unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[0, 0, 2, 1, 4, 4, 3, 0, 1, 2, 3, -1, -1, 0, 4, 4, 1, 1, 2, 0, -1, -1, -1, -1, -1, -1, -1, -1, -1, 1, 2, 0, 4, -1, -1, -1, -1, 3, 3, 0, 1, 2, 4, 4, 2, 0, 1, -1, -1, -1, -1, 4, 3, 3, 3, 3])[unit + 1], -1)
$$;
revoke all on function private.unit_class(integer) from public, anon, authenticated;
grant execute on function private.unit_class(integer) to service_role;

-- Koszt w surowcach [drewno, kamień, żywność, złoto].
create or replace function private.unit_res_cost(p_unit integer)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  select array(select (e #>> '{}')::bigint from jsonb_array_elements(coalesce(
    '[[0, 0, 13, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 20, 0], [60, 0, 0, 0], [0, 0, 10, 0], [0, 0, 6, 0], [0, 0, 15, 0], [40, 0, 0, 0], [0, 0, 20, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 19, 0], [0, 0, 10, 0], [15, 0, 10, 0], [50, 0, 0, 0], [40, 0, 0, 0], [60, 0, 0, 0], [80, 0, 0, 0], [120, 0, 0, 0], [150, 0, 0, 0], [0, 0, 15, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 13, 0], [0, 0, 15, 0], [60, 0, 0, 0], [80, 0, 0, 0], [150, 0, 0, 0], [120, 0, 0, 0], [0, 0, 25, 0], [0, 0, 15, 0], [0, 0, 19, 0], [0, 0, 20, 0], [0, 0, 24, 0], [0, 0, 20, 0], [0, 0, 15, 0], [0, 0, 24, 0], [0, 0, 19, 0], [0, 0, 20, 0], [120, 0, 0, 0], [120, 0, 0, 0], [100, 0, 0, 0], [60, 0, 0, 0], [60, 0, 0, 25], [0, 0, 20, 0], [0, 0, 25, 0], [0, 0, 22, 0], [0, 0, 22, 0]]'::jsonb
      -> p_unit, '[0, 0, 0, 0]'::jsonb)) e)
$$;
revoke all on function private.unit_res_cost(integer) from public, anon, authenticated;

-- Koszt w towarach.
create or replace function private.unit_goods_cost(p_unit integer)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select coalesce('[{"13": 1}, {"11": 2}, {"15": 1, "17": 30}, {"6": 1, "8": 1}, {"20": 2}, {"0": 2}, {"18": 1, "21": 1}, {"10": 1}, {"6": 1, "7": 1, "8": 1}, {"16": 1, "17": 30}, {"12": 1, "18": 1, "21": 1}, {"9": 2, "37": 1}, {}, {}, {"18": 1, "21": 1}, {"19": 1, "21": 1}, {"8": 1, "26": 1}, {"25": 1, "26": 1}, {"28": 1, "29": 15}, {"8": 1, "24": 1}, {}, {}, {"9": 2}, {"14": 1}, {"37": 2}, {"23": 10}, {"23": 20}, {"9": 2}, {}, {"32": 1, "33": 1}, {"30": 1, "34": 15, "35": 3}, {"31": 1}, {"20": 2, "35": 2}, {"23": 15, "35": 2}, {"23": 25, "35": 3}, {"23": 40, "35": 5}, {"19": 1, "21": 1, "23": 20}, {"12": 1, "18": 1, "21": 1, "24": 1, "27": 1}, {"11": 2, "18": 1, "21": 1}, {"24": 1, "30": 1, "34": 5, "35": 1}, {"38": 1, "39": 1}, {"34": 15, "35": 3, "40": 1}, {"34": 10, "35": 2, "41": 1}, {"42": 2, "43": 1}, {"34": 15, "35": 3, "44": 1}, {"34": 10, "35": 2, "44": 1}, {"24": 1, "45": 3}, {"23": 40, "35": 5}, {"23": 35, "35": 6}, {"19": 1, "21": 1, "23": 25, "35": 4}, {"23": 10, "35": 8}, {"42": 4, "43": 6}, {"18": 1, "21": 1, "28": 1, "29": 10}, {"12": 1, "18": 1, "21": 1, "24": 1, "33": 1}, {"18": 1, "21": 1, "34": 10, "35": 2, "47": 2}, {"18": 1, "21": 1, "34": 10, "35": 2, "40": 1}]'::jsonb
    -> p_unit, '{}'::jsonb)
$$;
revoke all on function private.unit_goods_cost(integer) from public, anon, authenticated;

-- [epoka, technologia, budynek].
create or replace function private.unit_rules()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '[[0, "", 18], [0, "", 18], [0, "", 20], [0, "A21", 19], [0, "A3", 14], [0, "S1", 22], [0, "A7", 17], [1, "", 18], [1, "A46", 19], [1, "A47", 20], [1, "A22", 17], [1, "A6", 46], [0, "", 18], [0, "", 18], [1, "S3", 22], [0, "", 17], [2, "A8", 19], [2, "A23", 19], [2, "A8", 20], [2, "A50", 18], [0, "", 18], [1, "A5", 18], [1, "A6", 46], [0, "A35", 46], [1, "A36", 46], [2, "A9", 46], [2, "A9", 46], [2, "A10", 46], [2, "A30", 36], [3, "A24", 19], [3, "A55", 20], [3, "A52", 18], [3, "A54", 44], [3, "A13", 44], [3, "A14", 44], [3, "A13", 44], [3, "A25", 46], [2, "A51", 17], [0, "", 21], [4, "A56", 18], [4, "A57", 19], [4, "A15", 20], [4, "A58", 43], [2, "U13", 42], [5, "A17", 20], [5, "A29", 18], [5, "A19", 19], [5, "A14", 44], [5, "A18", 44], [5, "A20", 44], [5, "A37", 44], [2, "U7", 63], [3, "A53", 17], [4, "A26", 17], [4, "A27", 17], [4, "A27", 17]]'::jsonb
$$;
revoke all on function private.unit_rules() from public, anon, authenticated;
grant execute on function private.unit_rules() to service_role;

-- Czas szkolenia.
create or replace function private.train_ms(p_unit integer, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[20, 20, 25, 40, 30, 30, 45, 25, 50, 35, 60, 90, 15, 10, 40, 45, 50, 60, 45, 30, 20, 25, 75, 60, 80, 100, 120, 150, 30, 70, 75, 25, 60, 120, 120, 120, 90, 75, 45, 35, 80, 80, 80, 60, 100, 100, 100, 120, 120, 120, 120, 600, 60, 90, 100, 100])[p_unit + 1], 0)::bigint
    * 1000 * 100 / (array[100, 120, 140, 170, 200, 230, 260, 300, 340, 400, 460, 520, 590, 660, 740, 820, 910, 1000, 1100, 1200, 1310, 1420, 1540, 1660, 1790, 1920, 2060, 2200, 2350, 2500])[least(greatest(p_level, 1), 30)]
$$;
revoke all on function private.train_ms(integer, bigint) from public, anon, authenticated;

-- Siła obrony zamku (Strength.defense) z Dragonem (55); namiot dalej liczy się za 0.
create or replace function private.defense_strength(p_castle jsonb, p_layout jsonb)
returns integer
language plpgsql
immutable
set search_path = ''
as $$
declare
  unit_power constant integer[] := array[11, 8, 7, 11, 5, 0, 15, 11, 16, 8, 25, 50, 5, 6, 4, 0, 13, 16, 12, 12, 6, 7, 0, 0, 0, 0, 0, 0, 9, 15, 16, 14, 15, 0, 0, 0, 0, 39, 14, 17, 27, 20, 27, 0, 22, 18, 30, 0, 0, 0, 0, 0, 17, 37, 23, 22];
  garrison_power constant integer[] := array[12, 9, 7, 13, 6, 0, 16, 12, 18, 9, 27, 56, 5, 7, 5, 0, 15, 17, 13, 13, 6, 8, 0, 0, 0, 0, 0, 0, 10, 16, 17, 15, 16, 0, 0, 0, 0, 43, 15, 19, 30, 21, 27, 0, 24, 19, 32, 0, 0, 0, 0, 0, 19, 41, 25, 24];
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
        and private.json_trunc_int(e.v -> 1) between 0 and 55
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

-- ---- wersja symulacji ----

-- Atak z Dragonem tylko z wersją symulacji, która go zna. Przy starcie (insert z begin_attack) wersji jeszcze nie ma;
-- przy zatwierdzeniu planu (update z launch_attack) brak wersji też odpada, bo bez niej atak nie przechodzi weryfikacji.
create function private.attacks_check_dragoon()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if jsonb_typeof(new.attacker_army) <> 'array' or not exists (
      select 1 from jsonb_array_elements(new.attacker_army) as x
      where jsonb_typeof(x.value) = 'array' and jsonb_array_length(x.value) >= 1
        and private.json_int(x.value -> 0, 0, 1000) = 55) then
    return new;
  end if;
  if (new.sim_version is null and tg_op = 'UPDATE') or new.sim_version < 2900 then
    raise exception 'unsupported_version' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
comment on function private.attacks_check_dragoon() is
  'Atak z Dragonem (#1255): z wersją symulacji poniżej 2900 unsupported_version.';
revoke all on function private.attacks_check_dragoon() from public, anon, authenticated, service_role;

create trigger attacks_check_dragoon
  before insert or update of attacker_army, sim_version on public.attacks
  for each row execute function private.attacks_check_dragoon();

-- ---- fale po samouczku ----

create or replace function private.pve_endless_wave(p_wave integer)
returns integer[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_bases jsonb := '[[8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1, 1], [8, 3, 3, 1, 1]]';
  v_ages integer := least(jsonb_array_length(v_bases), private.open_ages());
  v_left integer := p_wave - 5;
  v_first integer;
  v_last integer;
  v_steps integer;
begin
  for a in 0 .. v_ages - 1 loop
    v_first := case when a = 0 then 1 else 0 end;
    v_last := v_first;
    while private.pve_endless_total(v_bases -> a, v_last + 1) <= 80 loop
      v_last := v_last + 1;
    end loop;
    v_steps := v_last - v_first + 1;
    if v_left < v_steps or a = v_ages - 1 then
      return array[a, private.pve_endless_total(v_bases -> a, v_first + least(v_left, v_steps - 1))];
    end if;
    v_left := v_left - v_steps;
  end loop;
  return null;
end;
$$;
revoke all on function private.pve_endless_wave(integer) from public, anon, authenticated;
grant execute on function private.pve_endless_wave(integer) to service_role;
