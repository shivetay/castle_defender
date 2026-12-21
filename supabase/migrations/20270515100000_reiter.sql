-- Rajtar (#965, ADR 0205): szybka jednostka epoki V (4), klasa szybka (3), rodzaj jednostki 54, technologia A27
-- Pistolet kołowy (Atak, epoka V, wymaga A15) i nowy towar Pistolet (PISTOL = 47).
--
-- 1. Drzewko i koszt badań. A27 dochodzi do `private.tech_tree` i `private.research_tech` (koszt i czas ze wzoru
--    ADR 0125, bez złota, jeden poziom, bez doktryny). Obie funkcje to najnowsze wersje z `20270514100000_hussar.sql`
--    z dopisanym A27; reszta drzewka i kosztów bez zmian. `castle_research_problem` odrzuca A27 w zamku epoki niższej
--    niż V (`research_age`) i bez A15 (`research_locked`).
-- 2. Tabele jednostek. Szkoli go Stajnia (STABLE = 17) po A27. Koszt: 22 żywności, siodło (18), koń (21), 10 kul (34),
--    2 prochu (35) i 2 pistolety (47), bez złota; utrzymanie 4 żywności na godzinę i udźwig 10 jak konnica, szkolenie
--    100 s, siła obrony 23 (w garnizonie 25). Liczby TYMCZASOWE. Bez tej migracji zapis zamku z Rajtarem odpada
--    (`unit_count`, `unit_rules`). Zamek epoki niższej niż V i zamek bez A27 dostaje odmowę tych samych reguł co dotąd
--    (`unit_age`, `unit_locked`). Funkcje to najnowsze wersje z `20270514100000_hussar.sql` z dopisaną jednostką 54.
--    `private.unit_goods_cost_at`, bilans zbrojowni i plan szkolenia (`private.train_plan`) biorą dane z tych funkcji.
-- 3. Towar. Puszkarz (GUNSMITH = 43) od poziomu 21 (V.1) robi pistolet z 2 żelaza (23) i 1 drewna, 18–22 na godzinę
--    na V.1–V.5 jak muszkiet. Bez złota (ADR 0033). Przepis stoi na końcu, bo ułamki cykli w zapisie są indeksowane
--    pozycją przepisu (dawny przepis prochu z ulgi wchodzi dalej za pozycję 44). Zmienia się:
--    - przepisy (`private.goods_recipes`), wejścia towarów (`private.goods_recipe_inputs`) i górna granica zużycia
--      surowców (`private.consumption_max`, drewno pistoletu); skupienie produkcji (`private.focus_lines`) liczy nową
--      linię Puszkarza samo z `goods_recipes`;
--    - liczba towarów (`private.goods_amounts`, `private.castle_goods_problem`, `private.goods_plan`,
--      `private.goods_balance`): GOODS_COUNT = 48, a zapis starszego klienta z 47 towarami (i starsze) dalej przechodzi
--      (brakujący pistolet to 0), żeby gracz bez aktualizacji nie dostał `bad_goods`. Pojemność zbrojowni bez zmian.
--    `castle_goods_problem` i `goods_amounts` to wersje z `20270501130000_saltpetre_works.sql`, a `goods_recipes`,
--    `goods_recipe_inputs`, `consumption_max` i `goods_balance` z `20270501150000_powder_from_saltpetre.sql`; `goods_plan`
--    z `20270501130000_saltpetre_works.sql`. Każda tylko z nowym towarem albo przepisem.
-- 4. Wersja symulacji. Karakol Rajtara liczy na serwerze ten sam kod GDScript (weryfikator), więc wydanie dostaje nowy
--    `sim_version`. Starszy pack nie zna jednostki 54, więc atak z nią i wersją symulacji poniżej REITER_SIM_VERSION
--    = 2900 (BattleConfig, wydanie 0.29.0, jak Husarz) to `unsupported_version` (wyzwalacz na `public.attacks`, wzór
--    `private.attacks_check_hussar`).
--
-- Antycheat: klient nie wyszkoli Rajtara bez A27, w zamku epoki niższej niż V, bez Stajni ani bez pistoletów, kul
-- i prochu w zbrojowni (`unit_rules`, `unit_no_goods`), nie zbada A27 bez A15 ani w epoce IV, a pistoletów nie
-- wyprodukuje szybciej niż Puszkarz na poziomie 21+ (`goods_too_fast`) ani bez żelaza (`goods_no_inputs`).
--
-- Starszy klient nie zna jednostki 54: przy wczytaniu pomija taki oddział (Recruitment.load_data), więc w jego bitwie
-- (i w powtórce jego packiem) Rajtar obrońcy nie staje; obrońca traci wtedy tylko ten oddział w tej bitwie. Nowych
-- danych o graczu nie ma. `create or replace` zostawia uprawnienia; mimo to powtarzamy je jawnie: revoke dla wszystkich,
-- a grant dla service_role tylko tam, gdzie miały go wcześniejsze migracje. Liczby pilnują testy gry
-- (`tests/test_reiter.gd`, `tests/test_research_tree_cost.gd`, `tests/test_army_research_goods_sanity.gd` i testy
-- zgodności tabel) po znacznikach, a pgTAP `supabase/tests/database/reiter_test.sql`. Migrację wgrywa CI po merge'u,
-- PRZED wydaniem klienta z #965.
--
--   TECH_TREE = {"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A26": [4, ["A22"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A27": [4, ["A15"]], "A17": [4, ["A15"]], "A16": [4, ["A14"]], "A19": [5, ["A17"]], "A29": [5, ["A17"]], "A18": [5, ["A16"]], "A20": [5, ["A18"]], "A37": [5, ["A18"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "A65": [3, ["A62"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O31": [3, ["O28"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O16": [4, ["O12", "O14"]], "O17": [4, ["O14"]], "O19": [4, ["O16", "O17"]], "O20": [5, ["O19"]], "O21": [5, ["O17"]], "O22": [5, ["O19"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G7": [2, ["G5"]], "G8": [2, ["G5"]], "G10": [3, ["A12"]], "G12": [3, ["G4"]], "G33": [3, ["G32", "G12"]], "G13": [4, ["G10", "G23"]], "G15": [4, ["G33", "G13", "G7"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "G34": [3, ["G27"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U5": [2, ["U3"]], "U13": [2, ["U2", "U3"]], "U7": [2, ["U2", "U13"]], "U8": [3, ["U5"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "U17": [3, ["U16"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S4": [1, ["S2"]], "S6": [2, ["S4"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]], "S8": [3, ["S5"]]}
--
-- Tablice jednostek (indeks = UnitTypes.Unit):
--   UNIT_COUNT = 55
--   CARRY = [5, 5, 5, 5, 5, 5, 10, 5, 5, 5, 10, 0, 5, 5, 10, 50, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0, 0, 0, 5, 5, 5, 5, 5, 0, 0, 0, 0, 10, 10, 5, 5, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0, 0, 10, 15, 10]
--   UPKEEP = [2, 2, 2, 2, 2, 2, 4, 2, 2, 2, 4, 10, 2, 2, 4, 4, 2, 2, 6, 2, 2, 2, 8, 6, 10, 12, 16, 20, 2, 2, 6, 2, 2, 8, 12, 16, 8, 4, 4, 2, 2, 2, 2, 2, 2, 2, 2, 8, 8, 6, 4, 2, 4, 6, 4]
--   UNIT_CLASS = [0, 0, 2, 1, 4, 4, 3, 0, 1, 2, 3, -1, -1, 0, 4, 4, 1, 1, 2, 0, -1, -1, -1, -1, -1, -1, -1, -1, -1, 1, 2, 0, 4, -1, -1, -1, -1, 3, 3, 0, 1, 2, 4, 4, 2, 0, 1, -1, -1, -1, -1, 4, 3, 3, 3]
--   UNIT_COST = [[0, 0, 13, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 20, 0], [60, 0, 0, 0], [0, 0, 10, 0], [0, 0, 6, 0], [0, 0, 15, 0], [40, 0, 0, 0], [0, 0, 20, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 19, 0], [0, 0, 10, 0], [15, 0, 10, 0], [50, 0, 0, 0], [40, 0, 0, 0], [60, 0, 0, 0], [80, 0, 0, 0], [120, 0, 0, 0], [150, 0, 0, 0], [0, 0, 15, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 13, 0], [0, 0, 15, 0], [60, 0, 0, 0], [80, 0, 0, 0], [150, 0, 0, 0], [120, 0, 0, 0], [0, 0, 25, 0], [0, 0, 15, 0], [0, 0, 19, 0], [0, 0, 20, 0], [0, 0, 24, 0], [0, 0, 20, 0], [0, 0, 15, 0], [0, 0, 24, 0], [0, 0, 19, 0], [0, 0, 20, 0], [120, 0, 0, 0], [120, 0, 0, 0], [100, 0, 0, 0], [60, 0, 0, 0], [60, 0, 0, 25], [0, 0, 20, 0], [0, 0, 25, 0], [0, 0, 22, 0]]
--   UNIT_GOODS_COST = [{"13": 1}, {"11": 2}, {"15": 1, "17": 30}, {"6": 1, "8": 1}, {"20": 2}, {"0": 2}, {"18": 1, "21": 1}, {"10": 1}, {"6": 1, "7": 1, "8": 1}, {"16": 1, "17": 30}, {"12": 1, "18": 1, "21": 1}, {"9": 2, "37": 1}, {}, {}, {"18": 1, "21": 1}, {"19": 1, "21": 1}, {"8": 1, "26": 1}, {"25": 1, "26": 1}, {"28": 1, "29": 15}, {"8": 1, "24": 1}, {}, {}, {"9": 2}, {"14": 1}, {"37": 2}, {"23": 10}, {"23": 20}, {"9": 2}, {}, {"32": 1, "33": 1}, {"30": 1, "34": 15, "35": 3}, {"31": 1}, {"20": 2, "35": 2}, {"23": 15, "35": 2}, {"23": 25, "35": 3}, {"23": 40, "35": 5}, {"19": 1, "21": 1, "23": 20}, {"12": 1, "18": 1, "21": 1, "24": 1, "27": 1}, {"11": 2, "18": 1, "21": 1}, {"24": 1, "30": 1, "34": 5, "35": 1}, {"38": 1, "39": 1}, {"34": 15, "35": 3, "40": 1}, {"34": 10, "35": 2, "41": 1}, {"42": 2, "43": 1}, {"34": 15, "35": 3, "44": 1}, {"34": 10, "35": 2, "44": 1}, {"24": 1, "45": 3}, {"23": 40, "35": 5}, {"23": 35, "35": 6}, {"19": 1, "21": 1, "23": 25, "35": 4}, {"23": 10, "35": 8}, {"42": 4, "43": 6}, {"18": 1, "21": 1, "28": 1, "29": 10}, {"12": 1, "18": 1, "21": 1, "24": 1, "33": 1}, {"18": 1, "21": 1, "34": 10, "35": 2, "47": 2}]
--   UNIT_RULES = [[0, "", 18], [0, "", 18], [0, "", 20], [0, "A21", 19], [0, "A3", 14], [0, "S1", 22], [0, "A7", 17], [1, "", 18], [1, "A46", 19], [1, "A47", 20], [1, "A22", 17], [1, "A6", 46], [0, "", 18], [0, "", 18], [1, "S3", 22], [0, "", 17], [2, "A8", 19], [2, "A23", 19], [2, "A8", 20], [2, "A50", 18], [0, "", 18], [1, "A5", 18], [1, "A6", 46], [0, "A35", 46], [1, "A36", 46], [2, "A9", 46], [2, "A9", 46], [2, "A10", 46], [2, "A30", 36], [3, "A24", 19], [3, "A55", 20], [3, "A52", 18], [3, "A54", 44], [3, "A13", 44], [3, "A14", 44], [3, "A13", 44], [3, "A25", 46], [2, "A51", 17], [0, "", 21], [4, "A56", 18], [4, "A57", 19], [4, "A15", 20], [4, "A58", 43], [2, "U13", 42], [5, "A17", 20], [5, "A29", 18], [5, "A19", 19], [5, "A14", 44], [5, "A18", 44], [5, "A20", 44], [5, "A37", 44], [2, "U7", 63], [3, "A53", 17], [4, "A26", 17], [4, "A27", 17]]
--   TRAIN_TIME_S = [20, 20, 25, 40, 30, 30, 45, 25, 50, 35, 60, 90, 15, 10, 40, 45, 50, 60, 45, 30, 20, 25, 75, 60, 80, 100, 120, 150, 30, 70, 75, 25, 60, 120, 120, 120, 90, 75, 45, 35, 80, 80, 80, 60, 100, 100, 100, 120, 120, 120, 120, 600, 60, 90, 100]
--   UNIT_POWER = [11, 8, 7, 11, 5, 0, 15, 11, 16, 8, 25, 50, 5, 6, 4, 0, 13, 16, 12, 12, 6, 7, 0, 0, 0, 0, 0, 0, 9, 15, 16, 14, 15, 0, 0, 0, 0, 39, 14, 17, 27, 20, 27, 0, 22, 18, 30, 0, 0, 0, 0, 0, 17, 37, 23]
--   GARRISON_UNIT_POWER = [12, 9, 7, 13, 6, 0, 16, 12, 18, 9, 27, 56, 5, 7, 5, 0, 15, 17, 13, 13, 6, 8, 0, 0, 0, 0, 0, 0, 10, 16, 17, 15, 16, 0, 0, 0, 0, 43, 15, 19, 30, 21, 27, 0, 24, 19, 32, 0, 0, 0, 0, 0, 19, 41, 25]
--   FORT_POWER = [3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 102, 110, 118, 127, 136, 145, 155, 165, 175, 186, 2, 3, 4, 6, 9, 11, 13, 16, 19, 22, 25, 28, 32, 36, 40, 44, 48, 53, 58, 63, 68, 73, 79, 85, 91, 97, 103, 110, 117, 124, 4, 6, 8, 12, 18, 22, 27, 32, 38, 44, 50, 57, 64, 72, 80, 88, 97, 106, 116, 126, 136, 147, 158, 170, 182, 194, 207, 220, 234, 248, 23, 25, 29, 34, 40, 46, 52, 58, 65, 73, 81, 89, 98, 108, 118, 128, 139, 151, 163, 175, 188, 202, 216, 230, 245, 261, 277, 293, 310, 328, 3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 102, 110, 118, 127, 136, 145, 155, 165, 175, 186, 24, 27, 31, 37, 45, 51, 58, 66, 75, 84, 93, 103, 114, 126, 138, 150, 163, 177, 192, 207, 222, 238, 255, 273, 291, 309, 328, 348, 369, 390, 25, 28, 33, 40, 49, 57, 65, 74, 84, 95, 106, 118, 130, 144, 158, 172, 188, 204, 221, 238, 256, 275, 295, 315, 336, 358, 380, 403, 427, 452, 26, 30, 35, 43, 54, 62, 72, 82, 94, 106, 118, 132, 146, 162, 178, 194, 212, 230, 250, 270, 290, 312, 334, 358, 382, 406, 432, 458, 486, 514, 6, 9, 13, 19, 27, 33, 40, 48, 57, 66, 75, 85, 96, 108, 120, 132, 145, 159, 174, 189, 204, 220, 237, 255, 273, 291, 310, 330, 351, 372, 25, 28, 33, 40, 49, 57, 65, 74, 84, 95, 106, 118, 130, 144, 158, 172, 188, 204, 221, 238, 256, 275, 295, 315, 336, 358, 380, 403, 427, 452]
--   TRAP_POWER = [6, 4, 4, 4, 7]
--
-- Towary (indeks = GoodsConfig.Good), przepisy w kolejności GoodsConfig.RECIPES:
--   GOODS_COUNT = 48; OLD_GOODS_COUNTS = 22, 24, 26, 28, 30, 31, 35, 36, 37, 38, 40, 41, 42, 44, 46, 47; ARMORY_CAPACITY = 1000
--   GOODS_RECIPES = [[6, 1, 6, {"0": 2, "2": 1, "3": 1, "4": 2}], [15, 1, 6, {"5": 3}], [7, 1, 4, {"1": 1}], [10, 1, 4, {"14": 1}], [10, 1, 4, {"14": 1}], [9, 1, 3, {"10": 1}], [9, 1, 3, {"11": 2}], [9, 1, 2, {"13": 1}], [9, 1, 2, {"12": 1}], [11, 1, 2, {"15": 1}], [11, 3, 1, {"16": 1}], [12, 1, 3, {"17": 10}], [8, 1, 2, {"6": 1}], [8, 1, 2, {"8": 1}], [8, 1, 1, {"7": 1}], [8, 1, 1, {"9": 1}], [13, 1, 2, {"18": 1}], [13, 1, 2, {"19": 1}], [14, 1, 3, {"20": 1}], [17, 1, 1, {"21": 1}], [34, 1, 2, {"22": 1}], [35, 1, 1, {"23": 1}], [36, 1, 1, {"24": 1}], [36, 1, 1, {"25": 1}], [37, 1, 1, {"26": 1}], [37, 1, 1, {"27": 1}], [38, 1, 1, {"28": 1}], [12, 11, 3, {"17": 10}], [12, 11, 3, {"29": 10}], [43, 1, 1, {"30": 1}], [36, 16, 1, {"31": 1}], [36, 16, 1, {"32": 1}], [37, 16, 1, {"33": 1}], [12, 16, 3, {"34": 10}], [62, 1, 2, {"46": 1}], [36, 16, 1, {"36": 1}], [49, 1, 2, {"37": 1}], [37, 21, 1, {"38": 1}], [36, 21, 1, {"39": 1}], [43, 21, 1, {"40": 1}], [43, 21, 1, {"41": 1}], [57, 1, 1, {"42": 1}], [57, 1, 1, {"43": 1}], [43, 26, 1, {"44": 1}], [44, 1, 1, {"35": 1}], [44, 26, 1, {"45": 1}], [43, 21, 1, {"47": 1}]]
--   GOODS_INPUTS = [[9, 1, 3, {"0": 3, "1": 1}], [9, 1, 3, {"0": 2, "1": 1}], [9, 1, 2, {"0": 2, "1": 2}], [9, 1, 2, {"0": 5, "1": 1}], [11, 1, 2, {"0": 3}], [11, 3, 1, {"0": 4}], [12, 1, 3, {"0": 1}], [8, 1, 2, {"0": 1}], [8, 1, 2, {"0": 2}], [13, 1, 2, {"0": 1}], [14, 1, 3, {"0": 4}], [17, 1, 1, {"2": 10}], [34, 1, 2, {"0": 3}], [35, 1, 1, {"1": 2}], [36, 1, 1, {"0": 1}], [36, 1, 1, {"0": 3}], [38, 1, 1, {"0": 2}], [12, 11, 3, {"0": 1}], [12, 11, 3, {"0": 1}], [43, 1, 1, {"0": 1}], [36, 16, 1, {"0": 1}], [36, 16, 1, {"0": 4}], [12, 16, 3, {"0": 1}], [62, 1, 2, {"0": 1, "2": 2}], [36, 16, 1, {"0": 1}], [36, 21, 1, {"0": 4}], [43, 21, 1, {"0": 1}], [43, 21, 1, {"0": 1}], [57, 1, 1, {"2": 2}], [43, 26, 1, {"0": 1}], [43, 21, 1, {"0": 1}]]
--   GOODS_RECIPE_INPUTS = [{}, {}, {"0": 2}, {"3": 2}, {"5": 2}, {}, {}, {}, {}, {"14": 1}, {"1": 1, "14": 1}, {"2": 1, "4": 2}, {"1": 2}, {"1": 1}, {"1": 1, "5": 2}, {"0": 2}, {"1": 2}, {"1": 1}, {}, {}, {}, {"22": 1}, {"23": 1}, {"23": 1}, {"1": 1, "23": 2}, {"1": 1, "23": 3}, {"14": 1, "23": 1}, {"4": 2, "23": 1}, {"4": 1, "23": 1}, {"23": 2}, {"23": 1}, {"23": 1}, {"1": 1, "23": 2}, {"23": 1}, {}, {"23": 2}, {"5": 3}, {"1": 1, "23": 3}, {"23": 2}, {"23": 3}, {"23": 4}, {}, {"5": 2}, {"23": 4}, {"22": 1, "46": 2}, {"23": 1, "35": 1}, {"23": 2}]
--
--   REITER_SIM_VERSION = 2900

-- ---- drzewko i koszt badań ----

-- Drzewko technologii (TechTree.TECHS) z A27.
create or replace function private.tech_tree()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A26": [4, ["A22"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A27": [4, ["A15"]], "A17": [4, ["A15"]], "A16": [4, ["A14"]], "A19": [5, ["A17"]], "A29": [5, ["A17"]], "A18": [5, ["A16"]], "A20": [5, ["A18"]], "A37": [5, ["A18"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "A65": [3, ["A62"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O31": [3, ["O28"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O16": [4, ["O12", "O14"]], "O17": [4, ["O14"]], "O19": [4, ["O16", "O17"]], "O20": [5, ["O19"]], "O21": [5, ["O17"]], "O22": [5, ["O19"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G7": [2, ["G5"]], "G8": [2, ["G5"]], "G10": [3, ["A12"]], "G12": [3, ["G4"]], "G33": [3, ["G32", "G12"]], "G13": [4, ["G10", "G23"]], "G15": [4, ["G33", "G13", "G7"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "G34": [3, ["G27"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U5": [2, ["U3"]], "U13": [2, ["U2", "U3"]], "U7": [2, ["U2", "U13"]], "U8": [3, ["U5"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "U17": [3, ["U16"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S4": [1, ["S2"]], "S6": [2, ["S4"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]], "S8": [3, ["S5"]]}'::jsonb
$$;
revoke all on function private.tech_tree() from public, anon, authenticated;
grant execute on function private.tech_tree() to service_role;

-- Koszt i czas technologii (ResearchConfig) z A27.
create or replace function private.research_tech()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [100, 50, 50, 0, 60000], "A2": [100, 50, 50, 0, 60000], "A3": [160, 50, 140, 0, 126000], "A4": [125, 40, 110, 0, 93000], "A7": [310, 100, 275, 0, 252000], "A21": [195, 65, 175, 0, 159000], "A38": [160, 50, 140, 0, 126000], "A39": [90, 30, 80, 0, 60000], "A40": [125, 40, 110, 0, 93000], "A41": [160, 50, 140, 0, 126000], "A42": [125, 40, 110, 0, 93000], "A43": [160, 50, 140, 0, 126000], "A44": [195, 65, 175, 0, 159000], "A45": [195, 65, 175, 0, 159000], "A35": [125, 40, 110, 0, 93000], "A5": [605, 200, 540, 0, 3060000], "A6": [565, 185, 500, 0, 2790000], "A22": [725, 240, 645, 0, 3870000], "A46": [685, 225, 610, 0, 3600000], "A47": [565, 185, 500, 0, 2790000], "A36": [605, 200, 540, 0, 3060000], "A64": [725, 240, 645, 0, 3870000], "A48": [3725, 1240, 3310, 0, 20160000], "A49": [3885, 1295, 3455, 0, 21240000], "A50": [3885, 1295, 3455, 0, 21240000], "A51": [4695, 1565, 4175, 0, 26640000], "A8": [4050, 1350, 3600, 0, 22320000], "A23": [4210, 1400, 3740, 0, 23400000], "A11": [2915, 970, 2590, 0, 15480000], "A9": [2430, 810, 2160, 0, 12240000], "A12": [4615, 1535, 4100, 10, 24264000], "A10": [2590, 860, 2300, 0, 13320000], "A30": [2430, 810, 2160, 0, 12240000], "A24": [13605, 4535, 12095, 0, 37440000], "A52": [11660, 3885, 10365, 0, 30960000], "A53": [14900, 4965, 13245, 0, 41760000], "A54": [12960, 4320, 11520, 0, 35280000], "A55": [14255, 4750, 12670, 0, 39600000], "A13": [11015, 3670, 9790, 0, 28800000], "A14": [13605, 4535, 12095, 0, 36720000], "A25": [11015, 3670, 9790, 0, 28800000], "A56": [59615, 19870, 52990, 0, 52200000], "A57": [59615, 19870, 52990, 0, 52200000], "A26": [49245, 16415, 43775, 0, 41400000], "A15": [46655, 15550, 41470, 0, 38700000], "A58": [57020, 19005, 50685, 0, 48600000], "A27": [57020, 19005, 50685, 0, 48600000], "A17": [57020, 19005, 50685, 0, 48600000], "A16": [49245, 16415, 43775, 0, 41400000], "A19": [207360, 69120, 184320, 0, 52920000], "A29": [207360, 69120, 184320, 0, 52920000], "A18": [207360, 69120, 184320, 0, 52920000], "A20": [248830, 82940, 221180, 0, 64800000], "A37": [248830, 82940, 221180, 0, 64800000], "A60": [90, 30, 80, 0, 60000], "A61": [565, 185, 500, 0, 2790000], "A62": [2430, 810, 2160, 0, 12240000], "A63": [3725, 1240, 3310, 0, 20160000], "A65": [10365, 3455, 9215, 0, 26640000], "O1": [90, 150, 60, 0, 90000], "O2": [60, 100, 40, 0, 60000], "O3": [80, 140, 55, 0, 93000], "O25": [100, 50, 50, 0, 60000], "O23": [60, 100, 40, 0, 60000], "O24": [375, 630, 250, 0, 2790000], "O28": [1620, 2700, 1080, 0, 12240000], "O29": [2480, 4140, 1655, 0, 20160000], "O31": [6910, 11520, 4605, 0, 26640000], "O4": [405, 675, 270, 0, 3060000], "O5": [375, 630, 250, 0, 2790000], "O30": [375, 630, 250, 0, 2790000], "O6": [1725, 2880, 1150, 0, 13320000], "O7": [2160, 3600, 1440, 0, 17280000], "O8": [2160, 3600, 1440, 0, 17280000], "O9": [2375, 3960, 1580, 0, 19440000], "O10": [2375, 3960, 1580, 0, 19440000], "O26": [2160, 3600, 1440, 0, 17280000], "O27": [2590, 4320, 1725, 0, 21240000], "O11": [7340, 12240, 4895, 0, 28800000], "O12": [7775, 12960, 5180, 0, 30960000], "O13": [9070, 15120, 6045, 0, 36720000], "O14": [16200, 27000, 10800, 15, 66960000], "O15": [34560, 57600, 23040, 0, 44100000], "O16": [39740, 66240, 26495, 0, 52200000], "O17": [34560, 57600, 23040, 0, 44100000], "O19": [67390, 112320, 44925, 20, 89100000], "O20": [158975, 264960, 105980, 0, 62640000], "O21": [145150, 241920, 96765, 0, 56160000], "O22": [158975, 264960, 105980, 0, 62640000], "G1": [100, 50, 50, 0, 90000], "G2": [100, 50, 50, 0, 60000], "G18": [100, 50, 50, 0, 60000], "G19": [140, 70, 70, 0, 93000], "G20": [140, 70, 70, 0, 93000], "G21": [100, 50, 50, 0, 60000], "G24": [140, 70, 70, 0, 93000], "G4": [140, 70, 70, 0, 93000], "G28": [100, 50, 50, 0, 60000], "G30": [270, 135, 135, 0, 189000], "G5": [630, 315, 315, 0, 2790000], "G6": [1010, 505, 505, 5, 4590000], "G29": [675, 335, 335, 0, 3060000], "G31": [1350, 675, 675, 5, 6480000], "G22": [2520, 1260, 1260, 0, 11160000], "G23": [3420, 1710, 1710, 0, 16200000], "G32": [7020, 3510, 3510, 10, 35064000], "G7": [2700, 1350, 1350, 0, 12240000], "G8": [2700, 1350, 1350, 0, 12240000], "G10": [12240, 6120, 6120, 0, 28800000], "G12": [10800, 5400, 5400, 0, 24480000], "G33": [27000, 13500, 13500, 15, 67968000], "G13": [63360, 31680, 31680, 0, 49500000], "G15": [112320, 56160, 56160, 20, 89100000], "G25": [100, 50, 50, 0, 60000], "G26": [630, 315, 315, 0, 2790000], "G27": [2700, 1350, 1350, 0, 12240000], "G34": [11520, 5760, 5760, 0, 26640000], "U1": [40, 30, 130, 0, 60000], "U2": [40, 30, 130, 0, 60000], "U3": [250, 185, 815, 0, 2790000], "U5": [1080, 810, 3510, 0, 12240000], "U13": [1150, 860, 3740, 0, 13320000], "U7": [1440, 1080, 4680, 0, 17280000], "U8": [4605, 3455, 14975, 0, 26640000], "U14": [40, 30, 130, 0, 60000], "U15": [250, 185, 815, 0, 2790000], "U16": [1080, 810, 3510, 0, 12240000], "U17": [4605, 3455, 14975, 0, 26640000], "S1": [50, 30, 120, 0, 60000], "S2": [50, 30, 120, 0, 60000], "S3": [315, 185, 755, 0, 2790000], "S4": [315, 185, 755, 0, 2790000], "S6": [1350, 810, 3240, 0, 12240000], "S5": [1350, 810, 3240, 0, 12240000], "S14": [5130, 3075, 12310, 0, 48600000], "S8": [5760, 3455, 13820, 0, 26640000]}'::jsonb
$$;
revoke all on function private.research_tech() from public, anon, authenticated;

-- ---- tabele jednostek ----

-- Liczba rodzajów jednostek (UnitTypes.count()).
create or replace function private.unit_count()
returns integer
language sql
immutable
set search_path = ''
as $$ select 55 $$;
revoke all on function private.unit_count() from public, anon, authenticated;
grant execute on function private.unit_count() to service_role;

-- Udźwig łupu.
create or replace function private.unit_carry(unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[5, 5, 5, 5, 5, 5, 10, 5, 5, 5, 10, 0, 5, 5, 10, 50, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0, 0, 0, 5, 5, 5, 5, 5, 0, 0, 0, 0, 10, 10, 5, 5, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0, 0, 10, 15, 10])[unit + 1], 0)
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
  select coalesce((array[2, 2, 2, 2, 2, 2, 4, 2, 2, 2, 4, 10, 2, 2, 4, 4, 2, 2, 6, 2, 2, 2, 8, 6, 10, 12, 16, 20, 2, 2, 6, 2, 2, 8, 12, 16, 8, 4, 4, 2, 2, 2, 2, 2, 2, 2, 2, 8, 8, 6, 4, 2, 4, 6, 4])[unit + 1], 0)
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
  select coalesce((array[0, 0, 2, 1, 4, 4, 3, 0, 1, 2, 3, -1, -1, 0, 4, 4, 1, 1, 2, 0, -1, -1, -1, -1, -1, -1, -1, -1, -1, 1, 2, 0, 4, -1, -1, -1, -1, 3, 3, 0, 1, 2, 4, 4, 2, 0, 1, -1, -1, -1, -1, 4, 3, 3, 3])[unit + 1], -1)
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
    '[[0, 0, 13, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 10, 0], [0, 0, 10, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 13, 0], [0, 0, 15, 0], [0, 0, 15, 0], [0, 0, 20, 0], [60, 0, 0, 0], [0, 0, 10, 0], [0, 0, 6, 0], [0, 0, 15, 0], [40, 0, 0, 0], [0, 0, 20, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 19, 0], [0, 0, 10, 0], [15, 0, 10, 0], [50, 0, 0, 0], [40, 0, 0, 0], [60, 0, 0, 0], [80, 0, 0, 0], [120, 0, 0, 0], [150, 0, 0, 0], [0, 0, 15, 0], [0, 0, 20, 0], [0, 0, 23, 0], [0, 0, 13, 0], [0, 0, 15, 0], [60, 0, 0, 0], [80, 0, 0, 0], [150, 0, 0, 0], [120, 0, 0, 0], [0, 0, 25, 0], [0, 0, 15, 0], [0, 0, 19, 0], [0, 0, 20, 0], [0, 0, 24, 0], [0, 0, 20, 0], [0, 0, 15, 0], [0, 0, 24, 0], [0, 0, 19, 0], [0, 0, 20, 0], [120, 0, 0, 0], [120, 0, 0, 0], [100, 0, 0, 0], [60, 0, 0, 0], [60, 0, 0, 25], [0, 0, 20, 0], [0, 0, 25, 0], [0, 0, 22, 0]]'::jsonb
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
  select coalesce('[{"13": 1}, {"11": 2}, {"15": 1, "17": 30}, {"6": 1, "8": 1}, {"20": 2}, {"0": 2}, {"18": 1, "21": 1}, {"10": 1}, {"6": 1, "7": 1, "8": 1}, {"16": 1, "17": 30}, {"12": 1, "18": 1, "21": 1}, {"9": 2, "37": 1}, {}, {}, {"18": 1, "21": 1}, {"19": 1, "21": 1}, {"8": 1, "26": 1}, {"25": 1, "26": 1}, {"28": 1, "29": 15}, {"8": 1, "24": 1}, {}, {}, {"9": 2}, {"14": 1}, {"37": 2}, {"23": 10}, {"23": 20}, {"9": 2}, {}, {"32": 1, "33": 1}, {"30": 1, "34": 15, "35": 3}, {"31": 1}, {"20": 2, "35": 2}, {"23": 15, "35": 2}, {"23": 25, "35": 3}, {"23": 40, "35": 5}, {"19": 1, "21": 1, "23": 20}, {"12": 1, "18": 1, "21": 1, "24": 1, "27": 1}, {"11": 2, "18": 1, "21": 1}, {"24": 1, "30": 1, "34": 5, "35": 1}, {"38": 1, "39": 1}, {"34": 15, "35": 3, "40": 1}, {"34": 10, "35": 2, "41": 1}, {"42": 2, "43": 1}, {"34": 15, "35": 3, "44": 1}, {"34": 10, "35": 2, "44": 1}, {"24": 1, "45": 3}, {"23": 40, "35": 5}, {"23": 35, "35": 6}, {"19": 1, "21": 1, "23": 25, "35": 4}, {"23": 10, "35": 8}, {"42": 4, "43": 6}, {"18": 1, "21": 1, "28": 1, "29": 10}, {"12": 1, "18": 1, "21": 1, "24": 1, "33": 1}, {"18": 1, "21": 1, "34": 10, "35": 2, "47": 2}]'::jsonb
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
  select '[[0, "", 18], [0, "", 18], [0, "", 20], [0, "A21", 19], [0, "A3", 14], [0, "S1", 22], [0, "A7", 17], [1, "", 18], [1, "A46", 19], [1, "A47", 20], [1, "A22", 17], [1, "A6", 46], [0, "", 18], [0, "", 18], [1, "S3", 22], [0, "", 17], [2, "A8", 19], [2, "A23", 19], [2, "A8", 20], [2, "A50", 18], [0, "", 18], [1, "A5", 18], [1, "A6", 46], [0, "A35", 46], [1, "A36", 46], [2, "A9", 46], [2, "A9", 46], [2, "A10", 46], [2, "A30", 36], [3, "A24", 19], [3, "A55", 20], [3, "A52", 18], [3, "A54", 44], [3, "A13", 44], [3, "A14", 44], [3, "A13", 44], [3, "A25", 46], [2, "A51", 17], [0, "", 21], [4, "A56", 18], [4, "A57", 19], [4, "A15", 20], [4, "A58", 43], [2, "U13", 42], [5, "A17", 20], [5, "A29", 18], [5, "A19", 19], [5, "A14", 44], [5, "A18", 44], [5, "A20", 44], [5, "A37", 44], [2, "U7", 63], [3, "A53", 17], [4, "A26", 17], [4, "A27", 17]]'::jsonb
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
  select coalesce((array[20, 20, 25, 40, 30, 30, 45, 25, 50, 35, 60, 90, 15, 10, 40, 45, 50, 60, 45, 30, 20, 25, 75, 60, 80, 100, 120, 150, 30, 70, 75, 25, 60, 120, 120, 120, 90, 75, 45, 35, 80, 80, 80, 60, 100, 100, 100, 120, 120, 120, 120, 600, 60, 90, 100])[p_unit + 1], 0)::bigint
    * 1000 * 100 / (array[100, 120, 140, 170, 200, 230, 260, 300, 340, 400, 460, 520, 590, 660, 740, 820, 910, 1000, 1100, 1200, 1310, 1420, 1540, 1660, 1790, 1920, 2060, 2200, 2350, 2500])[least(greatest(p_level, 1), 30)]
$$;
revoke all on function private.train_ms(integer, bigint) from public, anon, authenticated;

-- Siła obrony zamku (Strength.defense) z Rajtarem (54); namiot dalej liczy się za 0.
create or replace function private.defense_strength(p_castle jsonb, p_layout jsonb)
returns integer
language plpgsql
immutable
set search_path = ''
as $$
declare
  unit_power constant integer[] := array[11, 8, 7, 11, 5, 0, 15, 11, 16, 8, 25, 50, 5, 6, 4, 0, 13, 16, 12, 12, 6, 7, 0, 0, 0, 0, 0, 0, 9, 15, 16, 14, 15, 0, 0, 0, 0, 39, 14, 17, 27, 20, 27, 0, 22, 18, 30, 0, 0, 0, 0, 0, 17, 37, 23];
  garrison_power constant integer[] := array[12, 9, 7, 13, 6, 0, 16, 12, 18, 9, 27, 56, 5, 7, 5, 0, 15, 17, 13, 13, 6, 8, 0, 0, 0, 0, 0, 0, 10, 16, 17, 15, 16, 0, 0, 0, 0, 43, 15, 19, 30, 21, 27, 0, 24, 19, 32, 0, 0, 0, 0, 0, 19, 41, 25];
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
        and private.json_trunc_int(e.v -> 1) between 0 and 54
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

-- ---- towary ----

-- Przepisy wytwórców (GoodsConfig.RECIPES), z pistoletem Puszkarza (od 21) na końcu.
create or replace function private.goods_recipes()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '[[6, 1, 6, {"0": 2, "2": 1, "3": 1, "4": 2}], [15, 1, 6, {"5": 3}], [7, 1, 4, {"1": 1}], [10, 1, 4, {"14": 1}], [10, 1, 4, {"14": 1}], [9, 1, 3, {"10": 1}], [9, 1, 3, {"11": 2}], [9, 1, 2, {"13": 1}], [9, 1, 2, {"12": 1}], [11, 1, 2, {"15": 1}], [11, 3, 1, {"16": 1}], [12, 1, 3, {"17": 10}], [8, 1, 2, {"6": 1}], [8, 1, 2, {"8": 1}], [8, 1, 1, {"7": 1}], [8, 1, 1, {"9": 1}], [13, 1, 2, {"18": 1}], [13, 1, 2, {"19": 1}], [14, 1, 3, {"20": 1}], [17, 1, 1, {"21": 1}], [34, 1, 2, {"22": 1}], [35, 1, 1, {"23": 1}], [36, 1, 1, {"24": 1}], [36, 1, 1, {"25": 1}], [37, 1, 1, {"26": 1}], [37, 1, 1, {"27": 1}], [38, 1, 1, {"28": 1}], [12, 11, 3, {"17": 10}], [12, 11, 3, {"29": 10}], [43, 1, 1, {"30": 1}], [36, 16, 1, {"31": 1}], [36, 16, 1, {"32": 1}], [37, 16, 1, {"33": 1}], [12, 16, 3, {"34": 10}], [62, 1, 2, {"46": 1}], [36, 16, 1, {"36": 1}], [49, 1, 2, {"37": 1}], [37, 21, 1, {"38": 1}], [36, 21, 1, {"39": 1}], [43, 21, 1, {"40": 1}], [43, 21, 1, {"41": 1}], [57, 1, 1, {"42": 1}], [57, 1, 1, {"43": 1}], [43, 26, 1, {"44": 1}], [44, 1, 1, {"35": 1}], [44, 26, 1, {"45": 1}], [43, 21, 1, {"47": 1}]]'::jsonb
$$;
revoke all on function private.goods_recipes() from public, anon, authenticated;

-- Wejścia towarów przepisów: pistolet z 2 żelaza (23).
create or replace function private.goods_recipe_inputs()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '[{}, {}, {"0": 2}, {"3": 2}, {"5": 2}, {}, {}, {}, {}, {"14": 1}, {"1": 1, "14": 1}, {"2": 1, "4": 2}, {"1": 2}, {"1": 1}, {"1": 1, "5": 2}, {"0": 2}, {"1": 2}, {"1": 1}, {}, {}, {}, {"22": 1}, {"23": 1}, {"23": 1}, {"1": 1, "23": 2}, {"1": 1, "23": 3}, {"14": 1, "23": 1}, {"4": 2, "23": 1}, {"4": 1, "23": 1}, {"23": 2}, {"23": 1}, {"23": 1}, {"1": 1, "23": 2}, {"23": 1}, {}, {"23": 2}, {"5": 3}, {"1": 1, "23": 3}, {"23": 2}, {"23": 3}, {"23": 4}, {}, {"5": 2}, {"23": 4}, {"22": 1, "46": 2}, {"23": 1, "35": 1}, {"23": 2}]'::jsonb
$$;
revoke all on function private.goods_recipe_inputs() from public, anon, authenticated;

-- Zapas zbrojowni: 48 towarów (brakujące w zapisie starszego klienta to 0).
create or replace function private.goods_amounts(p_castle jsonb)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  select array_agg(coalesce(case when jsonb_typeof(p_castle -> 'goods' -> 'amounts') = 'array'
      then private.json_int(p_castle -> 'goods' -> 'amounts' -> g, 0, 10000000) end, 0) order by g)
  from generate_series(0, 47) g
$$;
revoke all on function private.goods_amounts(jsonb) from public, anon, authenticated;

-- Poprawność zapasu zbrojowni: 48 towarów albo starsza liczba ze starszego klienta.
create or replace function private.castle_goods_problem(p_castle jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_amounts jsonb := p_castle -> 'goods' -> 'amounts';
  x bigint;
begin
  if p_castle -> 'goods' is null then
    return null;
  end if;
  if jsonb_typeof(p_castle -> 'goods') <> 'object' then
    return 'bad_goods';
  end if;
  if v_amounts is null then
    return null;
  end if;
  -- GOODS_COUNT = 48; OLD_GOODS_COUNTS = 22, 24, 26, 28, 30, 31, 35, 36, 37, 38, 40, 41, 42, 44, 46, 47 (klient sprzed #462 bez węgla i żelaza,
  -- sprzed #463 bez broni, sprzed #464 bez pancerzy, sprzed #465 bez kusz i bełtów, sprzed #620 bez hakownic, sprzed #621
  -- bez toporów żelaznych, pik, napierśników i kul, sprzed #616 bez prochu, sprzed #534 bez puklerzy żelaznych,
  -- sprzed #819 bez liny, sprzed #962 bez kirysów i partyzan, sprzed #963 bez muszkietów, sprzed #964 bez gwintówek,
  -- sprzed #1087 bez karabinów i granatów, sprzed #643 bez saletry, sprzed #965 bez pistoletów)
  if jsonb_typeof(v_amounts) <> 'array' or jsonb_array_length(v_amounts) not in (22, 24, 26, 28, 30, 31, 35, 36, 37, 38, 40, 41, 42, 44, 46, 47, 48) then
    return 'bad_goods';
  end if;
  for i in 0 .. jsonb_array_length(v_amounts) - 1 loop
    x := private.json_int(v_amounts -> i, 0, 10000000);
    if x is null then
      return 'bad_goods';
    end if;
    -- ARMORY_CAPACITY = 1000
    if x > 1000 then
      return 'goods_over_capacity';
    end if;
  end loop;
  return null;
end;
$$;
revoke all on function private.castle_goods_problem(jsonb) from public, anon, authenticated;
grant execute on function private.castle_goods_problem(jsonb) to service_role;

-- Górna granica zużycia surowców: dochodzi drewno pistoletu (dawny przepis prochu dalej tylko w czasie ulgi).
create or replace function private.consumption_max(p_old jsonb, p_new jsonb)
returns bigint[]
language sql
stable
set search_path = ''
as $$
  with b as (select * from private.buildings_max(p_old, p_new)),
  rec as (
    select (e ->> 0)::bigint as kind, (e ->> 1)::integer as min_level, (e ->> 2)::bigint as cph, e -> 3 as ins
    from jsonb_array_elements('[[9, 1, 3, {"0": 3, "1": 1}], [9, 1, 3, {"0": 2, "1": 1}], [9, 1, 2, {"0": 2, "1": 2}], [9, 1, 2, {"0": 5, "1": 1}], [11, 1, 2, {"0": 3}], [11, 3, 1, {"0": 4}], [12, 1, 3, {"0": 1}], [8, 1, 2, {"0": 1}], [8, 1, 2, {"0": 2}], [13, 1, 2, {"0": 1}], [14, 1, 3, {"0": 4}], [17, 1, 1, {"2": 10}], [34, 1, 2, {"0": 3}], [35, 1, 1, {"1": 2}], [36, 1, 1, {"0": 1}], [36, 1, 1, {"0": 3}], [38, 1, 1, {"0": 2}], [12, 11, 3, {"0": 1}], [12, 11, 3, {"0": 1}], [43, 1, 1, {"0": 1}], [36, 16, 1, {"0": 1}], [36, 16, 1, {"0": 4}], [12, 16, 3, {"0": 1}], [62, 1, 2, {"0": 1, "2": 2}], [36, 16, 1, {"0": 1}], [36, 21, 1, {"0": 4}], [43, 21, 1, {"0": 1}], [43, 21, 1, {"0": 1}], [57, 1, 1, {"2": 2}], [43, 26, 1, {"0": 1}], [43, 21, 1, {"0": 1}]]'::jsonb) e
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
      + case when r = 2 then greatest(private.upkeep_all(p_old), private.upkeep_all(p_new)) else 0 end
    from generate_series(0, 3) r order by r)::bigint[]
$$;
revoke all on function private.consumption_max(jsonb, jsonb) from public, anon, authenticated;

-- Plan produkcji towarów: 48 towarów.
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
    from jsonb_array_elements(private.goods_recipes_for(p_old, p_new)) with ordinality as e(v, ord)
  ), p as (
    select r.ord, r.outs, sum(r.cph * (array[100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250, 1350, 1450, 1550, 1650, 1750, 1850, 1950, 2050, 2150, 2250, 2350, 2450, 2550, 2650, 2750])[least(b.lvl, 30)] / 100
      * private.focus_lines(r.kind, b.lvl)) as per_hour
    from r join b on b.kind = r.kind and b.lvl >= r.min_level
    group by r.ord, r.outs
  ), g as (
    select o.key::integer as good, sum(p.per_hour * (o.value #>> '{}')::bigint) as rate,
      sum((o.value #>> '{}')::bigint) * 3600000 as cap
    from p cross join lateral jsonb_each(p.outs) o
    where p.per_hour > 0
    group by 1
  ), a as materialized (
    select private.goods_amounts(p_new) as n, private.goods_amounts(p_old) as o
  )
  select s.g, a.n[s.g + 1] - a.o[s.g + 1], coalesce(g.rate, 0)::bigint, coalesce(g.cap, 0)::bigint
  from generate_series(0, 47) s(g)
  cross join a
  left join g on g.good = s.g
  order by s.g
$$;
revoke all on function private.goods_plan(jsonb, jsonb) from public, anon, authenticated;

-- Bilans towarów jak w `*_powder_from_saltpetre.sql`, dla 48 towarów.
create or replace function private.goods_balance(p_old jsonb, p_new jsonb, p_credit jsonb, p_elapsed numeric)
returns table (good integer, rate bigint, cap bigint, avail numeric, need_inc bigint, need_units bigint,
  need_traps bigint, need_all bigint)
language plpgsql
stable
set search_path = ''
as $$
declare
  v_n constant integer := 48;
  v_inc bigint[] := array_fill(0::bigint, array[v_n]);
  v_rate bigint[] := array_fill(0::bigint, array[v_n]);
  v_cap bigint[] := array_fill(0::bigint, array[v_n]);
  v_avail numeric[] := array_fill(0::numeric, array[v_n]);
  v_units bigint[] := array_fill(0::bigint, array[v_n]);
  v_traps bigint[] := array_fill(0::bigint, array[v_n]);
  v_need bigint[];
  v_old_army bigint[] := private.army_paid(p_old);
  v_new_army bigint[] := private.army_paid(p_new);
  v_old_age integer := private.castle_age(p_old);
  v_new_age integer := private.castle_age(p_new);
  v_old_traps bigint[] := private.trap_counts(p_old);
  v_new_traps bigint[] := private.trap_counts(p_new);
  v_recipes jsonb := private.goods_recipes_for(p_old, p_new);
  v_inputs jsonb := private.goods_recipe_inputs();
  v_out record;
  v_rec record;
  v_left bigint;
  v_cycles bigint;
  v_free bigint;
  -- cykle przypisane każdemu przepisowi (indeks = pozycja przepisu) i próbny bilans po przeniesieniu cyklu
  v_cyc bigint[];
  v_try bigint[];
  v_pair record;
  v_made record;
  -- najgłębszy dług wejść pierwszego przepisu jako czas produkcji w ms (tolerancja to 5 minut)
  v_debt numeric;
  i record;
  r record;
  d bigint;
begin
  -- dawny przepis prochu (2 węgla drzewnego) tuż za nowym (pozycja 44) i przed granatem, jako drugi przepis tego samego
  -- wyjścia. Tempo liczy `goods_plan` z jednego przepisu, więc dwa warianty nie dają więcej prochu.
  if private.old_powder_recipe_ok() then
    v_recipes := jsonb_insert(v_recipes, '{44}', '[44, 1, 1, {"35": 1}]', true);
    v_inputs := jsonb_insert(v_inputs, '{44}', '{"22": 2}', true);
  end if;
  v_cyc := array_fill(0::bigint, array[jsonb_array_length(v_inputs)]);
  for r in select * from private.goods_plan(p_old, p_new) loop
    v_inc[r.good + 1] := r.inc;
    v_rate[r.good + 1] := r.rate;
    v_cap[r.good + 1] := r.cap;
    v_avail[r.good + 1] := coalesce(case when jsonb_typeof(p_credit -> r.good) = 'number'
      then (p_credit ->> r.good)::numeric end, 0) + r.rate * p_elapsed;
  end loop;

  -- rekrutacja: jednostki ponad poprzedni zapis, w koszcie epoki zamku (w zapisie ze zmianą epoki część wspólna)
  for u in 0 .. private.unit_count() - 1 loop
    d := v_new_army[u + 1] - v_old_army[u + 1];
    if d > 0 then
      for i in select a.key::integer as g, least((a.value #>> '{}')::bigint, (b.value #>> '{}')::bigint) as q
          from jsonb_each(private.unit_goods_cost_at(u, v_old_age)) a
          join jsonb_each(private.unit_goods_cost_at(u, v_new_age)) b on b.key = a.key loop
        v_units[i.g + 1] := v_units[i.g + 1] + d * i.q;
      end loop;
    end if;
  end loop;
  -- pułapki: ponad poprzedni zapis każdego rodzaju
  for k in 0 .. 4 loop
    d := v_new_traps[k + 1] - v_old_traps[k + 1];
    if d > 0 then
      for i in select e.key::integer as g, (e.value #>> '{}')::bigint as q from jsonb_each(private.trap_goods_cost(k)) e loop
        v_traps[i.g + 1] := v_traps[i.g + 1] + d * i.q;
      end loop;
    end if;
  end loop;

  v_need := array(select v_inc[g] + v_units[g] + v_traps[g] from generate_series(1, v_n) g order by g);

  -- wejścia wytwórców: wyjścia przepisów z wejściami towarów, od końca łańcucha (najpóźniejszy przepis wyjścia)
  for v_out in
    select o.key::integer as g, max(e.ord) as last_ord
    from jsonb_array_elements(v_inputs) with ordinality as e(v, ord)
    cross join lateral jsonb_object_keys(v_recipes -> (e.ord::integer - 1) -> 3) as o(key)
    where e.v <> '{}'::jsonb
    group by o.key
    order by 2 desc
  loop
    v_left := greatest(v_need[v_out.g + 1], 0);
    -- przepisy tego wyjścia od pierwszego: każdy poza ostatnim bierze cykle do wolnego zapasu swoich wejść
    for v_rec in
      select e.ord, e.v as ins, ((v_recipes -> (e.ord::integer - 1) -> 3) ->> v_out.g::text)::bigint as q
      from jsonb_array_elements(v_inputs) with ordinality as e(v, ord)
      where e.v <> '{}'::jsonb and (v_recipes -> (e.ord::integer - 1) -> 3) ? v_out.g::text
      order by e.ord
    loop
      exit when v_left <= 0;
      v_cycles := (v_left + v_rec.q - 1) / v_rec.q;
      if v_rec.ord < v_out.last_ord then
        for i in select e.key::integer as g, (e.value #>> '{}')::bigint as q from jsonb_each(v_rec.ins) e loop
          -- wolny zapas wejścia: dostępna produkcja z tolerancją 5 minut minus jego dotychczasowa potrzeba
          v_free := greatest(floor((v_avail[i.g + 1] + v_rate[i.g + 1] * 5 * 60 * 1000) / 3600000)::bigint
            - v_need[i.g + 1], 0);
          v_cycles := least(v_cycles, v_free / i.q);
        end loop;
      end if;
      for i in select e.key::integer as g, (e.value #>> '{}')::bigint as q from jsonb_each(v_rec.ins) e loop
        v_need[i.g + 1] := v_need[i.g + 1] + v_cycles * i.q;
      end loop;
      v_cyc[v_rec.ord::integer] := v_cycles;
      v_left := v_left - v_cycles * v_rec.q;
    end loop;
  end loop;

  -- towar z dwóch przepisów (cięciwy, strzały): wcześniejszy przepis bierze wyżej także tolerancję swoich wejść, więc
  -- oddaje po cyklu późniejszemu, gdy ten ma zapas albo płytszy dług (ADR 0156). Dopiero tutaj, gdy znane są potrzeby
  -- wszystkich towarów, żeby przeniesienie nie zabrało wejść nikomu innemu. Dla tego samego kredytu przyjmowane są te
  -- same zapisy.
  for v_pair in
    select a.ord::integer as src, b.ord::integer as dst, a.v as src_in, b.v as dst_in
    from jsonb_array_elements(v_inputs) with ordinality as a(v, ord)
    join jsonb_array_elements(v_inputs) with ordinality as b(v, ord) on b.ord > a.ord
    where a.v <> '{}'::jsonb and b.v <> '{}'::jsonb
      and v_recipes -> (a.ord::integer - 1) -> 3 = v_recipes -> (b.ord::integer - 1) -> 3
      -- drugi przepis tylko wtedy, gdy zamek może go używać (np. grot żelazny od Strzałmistrza 11)
      and exists (
        select 1 from (select * from private.castle_levels(p_old)
          union all select * from private.castle_levels(p_new)) x
        where x.kind = (v_recipes -> (b.ord::integer - 1) ->> 0)::bigint
          and x.level >= (v_recipes -> (b.ord::integer - 1) ->> 1)::bigint)
    order by a.ord, b.ord
  loop
    while v_cyc[v_pair.src] > 0 loop
      v_try := v_need;
      for i in select e.key::integer as g, (e.value #>> '{}')::bigint as q from jsonb_each(v_pair.src_in) e loop
        v_try[i.g + 1] := v_try[i.g + 1] - i.q;
      end loop;
      for i in select e.key::integer as g, (e.value #>> '{}')::bigint as q from jsonb_each(v_pair.dst_in) e loop
        v_try[i.g + 1] := v_try[i.g + 1] + i.q;
      end loop;
      -- wejście samo robione z towarów (żelazo z węgla): dodatkowe cykle jego wytwórcy
      for v_made in
        select e.v as ins, o.key::integer as g, (o.value #>> '{}')::bigint as q
        from jsonb_array_elements(v_inputs) with ordinality as e(v, ord)
        cross join lateral jsonb_each(v_recipes -> (e.ord::integer - 1) -> 3) as o
        where e.v <> '{}'::jsonb and v_pair.dst_in ? o.key
      loop
        d := (greatest(v_try[v_made.g + 1], 0) + v_made.q - 1) / v_made.q
          - (greatest(v_need[v_made.g + 1], 0) + v_made.q - 1) / v_made.q;
        if d > 0 then
          for i in select e.key::integer as g, (e.value #>> '{}')::bigint as q from jsonb_each(v_made.ins) e loop
            v_try[i.g + 1] := v_try[i.g + 1] + d * i.q;
          end loop;
        end if;
      end loop;
      -- przenosimy tylko, gdy wcześniejszy przepis sięgnął w tolerancję, a żaden towar, któremu potrzeba rośnie, nie
      -- wyjdzie poza swoją tolerancję ani nie będzie miał długu równie głębokiego
      select max((v_need[g] * 3600000 - v_avail[g]) / v_rate[g]) into v_debt
      from generate_series(1, v_n) g
      where v_try[g] < v_need[g] and v_rate[g] > 0 and v_need[g] * 3600000 > v_avail[g];
      exit when v_debt is null or exists (select 1 from generate_series(1, v_n) g
        where v_try[g] > v_need[g] and v_try[g] * 3600000 > v_avail[g]
          and case when v_rate[g] = 0 then true
            else (v_try[g] * 3600000 - v_avail[g]) / v_rate[g] >= least(v_debt, 5 * 60 * 1000 + 1) end);
      v_need := v_try;
      v_cyc[v_pair.src] := v_cyc[v_pair.src] - 1;
      v_cyc[v_pair.dst] := v_cyc[v_pair.dst] + 1;
    end loop;
  end loop;

  return query
  select g - 1, v_rate[g], v_cap[g], v_avail[g], greatest(v_inc[g], 0), greatest(v_inc[g] + v_units[g], 0),
    greatest(v_inc[g] + v_units[g] + v_traps[g], 0), greatest(v_need[g], 0)
  from generate_series(1, v_n) g
  order by g;
end;
$$;
revoke all on function private.goods_balance(jsonb, jsonb, jsonb, numeric) from public, anon, authenticated;

-- ---- wersja symulacji ----

-- Atak z Rajtarem tylko z wersją symulacji, która go zna. Przy starcie (insert z begin_attack) wersji jeszcze nie ma;
-- przy zatwierdzeniu planu (update z launch_attack) brak wersji też odpada, bo bez niej atak nie przechodzi weryfikacji.
create function private.attacks_check_reiter()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if jsonb_typeof(new.attacker_army) <> 'array' or not exists (
      select 1 from jsonb_array_elements(new.attacker_army) as x
      where jsonb_typeof(x.value) = 'array' and jsonb_array_length(x.value) >= 1
        and private.json_int(x.value -> 0, 0, 1000) = 54) then
    return new;
  end if;
  if (new.sim_version is null and tg_op = 'UPDATE') or new.sim_version < 2900 then
    raise exception 'unsupported_version' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
comment on function private.attacks_check_reiter() is
  'Atak z Rajtarem (#965): z wersją symulacji poniżej 2900 unsupported_version.';
revoke all on function private.attacks_check_reiter() from public, anon, authenticated, service_role;

create trigger attacks_check_reiter
  before insert or update of attacker_army, sim_version on public.attacks
  for each row execute function private.attacks_check_reiter();
