-- Spichlerz chroniony (G11, #609) i Magazyn kazamatowy (G16, #1086), ADR 0233. Liczby TYMCZASOWE.
--
-- 1. Badania: G11 (epoka IV, po G8) i G16 (epoka VI, po G11) w `private.tech_tree` i `private.research_tech` (koszt i czas
--    ze wzoru ADR 0125, bez złota).
-- 2. Magazyn kazamatowy (CASEMATE_STORE = 69): 2×2, jeden na zamek (z placem budowy i ruiną), od poziomu 26, wymaga G16.
--    Koszt bazowy 120/150/40/6 (drewno, kamień, żywność, złoto), czas bazowy 60 s. Nie zwiększa pojemności.
-- 3. Łup z PvP: `private.protected_percent` liczy ochronę zapasów z kopii zamku obrońcy z chwili startu ataku: 50, z G11 65,
--    z Magazynem kazamatowym 70–78. Z ochroną za reklamę (60) liczy się wyższa, bez sumowania. `end_attack` przycina do niej
--    łup z telefonu, a `private.attack_loot` liczy go od razu.
-- 4. Reklama ochrony (#638): zamek, który sam chroni co najmniej 60%, dostaje odmowę `protection_better`.
--
-- Zgodność ze starszą grą: starszy klient atakującego liczy łup z 50%, a `end_attack` sprawdza go dalej z 50% i przycina, a nie
-- odrzuca. Kod `protection_better` zna Edge Function `ad_reward`, którą CI wdraża razem z migracją. Migrację wgrywa CI po
-- merge'u, PRZED wydaniem klienta: bez niej serwer odrzuci zapis z G11, G16 albo Magazynem kazamatowym.
--
-- Antycheat: ochrona liczy się wyłącznie na serwerze z kopii zamku, której gracz nie zmieni po starcie ataku. Magazyn
-- kazamatowy bez G16 to `building_locked`; poniżej poziomu 26, przed epoką VI, drugi, innego kształtu albo na innym budynku
-- to `bad_building`, a koszt i czas wchodzą do bilansu zapisu (docs/LEKCJE.md, L22). Bez nowych danych gracza i tabel.
--
-- Każda funkcja to najnowsza wersja: budynki z `*_headquarters.sql`, `private.locked_new_building` z `*_covered_way.sql`,
-- drzewko z `*_drummer.sql`, łup z `*_ruler_perks_age_five.sql`, a `private.ad_offer_problem` z `*_ad_scout_and_guard.sql`.
-- Liczb pilnują `tests/test_casemate_store.gd`, testy zgodności tabel i `supabase/tests/database/casemate_store_test.sql`.
--
--   TECH_TREE = {"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A26": [4, ["A22"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A27": [4, ["A15"]], "A17": [4, ["A15"]], "A16": [4, ["A14"]], "A32": [4, ["A16"]], "A19": [5, ["A17"]], "A29": [5, ["A17"]], "A28": [5, ["A26"]], "A59": [5, ["U8"]], "A18": [5, ["A16"]], "A20": [5, ["A18"]], "A37": [5, ["A18"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "A65": [3, ["A62"]], "A66": [4, ["A65"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O31": [3, ["O28"]], "O32": [4, ["O31"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O16": [4, ["O12", "O14"]], "O17": [4, ["O14"]], "O18": [4, ["O15"]], "O19": [4, ["O16", "O17"]], "O20": [5, ["O19"]], "O21": [5, ["O17"]], "O22": [5, ["O19"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G7": [2, ["G5"]], "G8": [2, ["G5"]], "G9": [2, ["G7"]], "G10": [3, ["A12"]], "G11": [3, ["G8"]], "G12": [3, ["G4"]], "G33": [3, ["G32", "G12"]], "G13": [4, ["G10", "G23"]], "G14": [4, ["G9"]], "G15": [4, ["G33", "G13", "G7"]], "G16": [5, ["G11"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "G34": [3, ["G27"]], "G35": [4, ["G34"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U4": [1, ["U1"]], "U5": [2, ["U3"]], "U6": [2, ["U4"]], "U10": [2, ["U6"]], "U13": [2, ["U2", "U3"]], "U7": [2, ["U2", "U13"]], "U8": [3, ["U5"]], "U9": [4, ["U8"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "U17": [3, ["U16"]], "U18": [4, ["U17"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S4": [1, ["S2"]], "S6": [2, ["S4"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]]}
--   BUILD_COST = {"0": [10, 0, 10, 0], "1": [20, 0, 5, 0], "2": [60, 20, 20, 0], "3": [120, 40, 40, 0], "4": [80, 0, 30, 0], "6": [60, 0, 20, 0], "7": [80, 20, 20, 0], "8": [100, 20, 30, 0], "9": [80, 20, 20, 0], "10": [60, 0, 20, 0], "11": [100, 0, 30, 0], "12": [80, 10, 20, 0], "13": [90, 0, 30, 0], "14": [60, 40, 10, 0], "15": [30, 0, 20, 0], "16": [70, 0, 10, 0], "17": [100, 20, 40, 0], "18": [100, 20, 40, 0], "19": [140, 30, 40, 0], "20": [120, 10, 40, 0], "21": [150, 60, 40, 0], "22": [120, 20, 40, 10], "24": [100, 40, 30, 0], "25": [100, 40, 0, 0], "26": [5, 0, 15, 0], "27": [60, 40, 40, 0], "28": [60, 0, 20, 0], "29": [40, 30, 10, 0], "30": [100, 0, 30, 0], "31": [100, 20, 30, 0], "32": [120, 60, 20, 0], "34": [80, 20, 20, 0], "35": [100, 40, 30, 0], "36": [100, 60, 30, 0], "37": [110, 70, 30, 0], "38": [100, 60, 30, 0], "39": [10, 20, 15, 0], "40": [30, 0, 10, 0], "41": [130, 60, 40, 0], "42": [60, 40, 10, 0], "43": [120, 80, 30, 0], "44": [120, 80, 30, 0], "46": [100, 20, 40, 0], "47": [100, 20, 40, 0], "48": [20, 0, 10, 0], "49": [80, 0, 20, 0], "51": [120, 80, 30, 0], "52": [150, 120, 80, 10], "53": [80, 60, 20, 0], "54": [90, 60, 40, 0], "55": [100, 80, 40, 0], "56": [60, 20, 20, 0], "57": [80, 40, 20, 0], "58": [10, 20, 5, 0], "59": [150, 150, 100, 12], "60": [130, 90, 60, 6], "61": [140, 110, 70, 8], "62": [100, 60, 30, 0], "63": [100, 60, 40, 0], "64": [100, 120, 40, 0], "65": [80, 150, 40, 0], "66": [120, 100, 60, 6], "67": [15, 20, 10, 0], "68": [150, 140, 100, 12], "69": [120, 150, 40, 6]}
--   BASE_TIME_S = [5, 10, 30, 60, 45, 0, 40, 50, 60, 50, 40, 60, 50, 60, 45, 30, 40, 60, 60, 75, 70, 90, 70, 0, 60, 45, 5, 60, 40, 30, 50, 50, 50, 0, 45, 50, 55, 60, 55, 10, 20, 60, 40, 65, 65, 0, 60, 60, 10, 40, 0, 65, 60, 50, 55, 60, 30, 50, 10, 70, 50, 60, 45, 60, 60, 60, 50, 10, 70, 60]
--   REQUIRED_TECH = {"6": "G18", "7": "G19", "8": "A38", "9": "A39", "10": "A40", "11": "A41", "12": "A42", "13": "A43", "14": "G24", "15": "G20", "16": "G21", "19": "A45", "20": "A44", "22": "S1", "24": "O2", "27": "O1", "30": "G4", "31": "S2", "32": "G5", "34": "G22", "35": "G23", "36": "A48", "37": "A49", "38": "A8", "39": "O10", "41": "O8", "42": "U1", "43": "A55", "44": "G10", "47": "G28", "48": "O4", "49": "G29", "51": "G13", "52": "O14", "53": "G30", "54": "G31", "55": "G33", "56": "S6", "57": "U13", "58": "O20", "59": "O21", "60": "O22", "61": "O22", "62": "G10", "63": "U7", "64": "O10", "65": "O12", "66": "O16", "67": "O16", "69": "G16"}
--   FORT_KINDS = [0, 1, 26, 2, 39, 40, 48, 58, 67]
--   MANOR_COST = [[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [9000, 7600, 7600, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [27600, 22900, 22900, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [75500, 62200, 62200, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [148000, 122000, 122000, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [368000, 303000, 303000, 0]]
--   MANOR_TIME_S = [0, 0, 0, 0, 0, 0, 0, 0, 0, 36000, 0, 0, 0, 0, 93600, 0, 0, 0, 0, 180000, 0, 0, 0, 0, 309600, 0, 0, 0, 0, 504000]

-- Drzewko technologii.
create or replace function private.tech_tree()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A26": [4, ["A22"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A27": [4, ["A15"]], "A17": [4, ["A15"]], "A16": [4, ["A14"]], "A32": [4, ["A16"]], "A19": [5, ["A17"]], "A29": [5, ["A17"]], "A28": [5, ["A26"]], "A59": [5, ["U8"]], "A18": [5, ["A16"]], "A20": [5, ["A18"]], "A37": [5, ["A18"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "A65": [3, ["A62"]], "A66": [4, ["A65"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O31": [3, ["O28"]], "O32": [4, ["O31"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O16": [4, ["O12", "O14"]], "O17": [4, ["O14"]], "O18": [4, ["O15"]], "O19": [4, ["O16", "O17"]], "O20": [5, ["O19"]], "O21": [5, ["O17"]], "O22": [5, ["O19"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G7": [2, ["G5"]], "G8": [2, ["G5"]], "G9": [2, ["G7"]], "G10": [3, ["A12"]], "G11": [3, ["G8"]], "G12": [3, ["G4"]], "G33": [3, ["G32", "G12"]], "G13": [4, ["G10", "G23"]], "G14": [4, ["G9"]], "G15": [4, ["G33", "G13", "G7"]], "G16": [5, ["G11"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "G34": [3, ["G27"]], "G35": [4, ["G34"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U4": [1, ["U1"]], "U5": [2, ["U3"]], "U6": [2, ["U4"]], "U10": [2, ["U6"]], "U13": [2, ["U2", "U3"]], "U7": [2, ["U2", "U13"]], "U8": [3, ["U5"]], "U9": [4, ["U8"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "U17": [3, ["U16"]], "U18": [4, ["U17"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S4": [1, ["S2"]], "S6": [2, ["S4"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]]}'::jsonb
$$;
revoke all on function private.tech_tree() from public, anon, authenticated;
grant execute on function private.tech_tree() to service_role;

-- Koszt i czas badań.
create or replace function private.research_tech()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [100, 50, 50, 0, 60000], "A2": [100, 50, 50, 0, 60000], "A3": [160, 50, 140, 0, 126000], "A4": [125, 40, 110, 0, 93000], "A7": [310, 100, 275, 0, 252000], "A21": [195, 65, 175, 0, 159000], "A38": [160, 50, 140, 0, 126000], "A39": [90, 30, 80, 0, 60000], "A40": [125, 40, 110, 0, 93000], "A41": [160, 50, 140, 0, 126000], "A42": [125, 40, 110, 0, 93000], "A43": [160, 50, 140, 0, 126000], "A44": [195, 65, 175, 0, 159000], "A45": [195, 65, 175, 0, 159000], "A35": [125, 40, 110, 0, 93000], "A5": [605, 200, 540, 0, 3060000], "A6": [565, 185, 500, 0, 2790000], "A22": [725, 240, 645, 0, 3870000], "A46": [685, 225, 610, 0, 3600000], "A47": [565, 185, 500, 0, 2790000], "A36": [605, 200, 540, 0, 3060000], "A64": [725, 240, 645, 0, 3870000], "A48": [3725, 1240, 3310, 0, 20160000], "A49": [3885, 1295, 3455, 0, 21240000], "A50": [3885, 1295, 3455, 0, 21240000], "A51": [4695, 1565, 4175, 0, 26640000], "A8": [4050, 1350, 3600, 0, 22320000], "A23": [4210, 1400, 3740, 0, 23400000], "A11": [2915, 970, 2590, 0, 15480000], "A9": [2430, 810, 2160, 0, 12240000], "A12": [4615, 1535, 4100, 10, 24264000], "A10": [2590, 860, 2300, 0, 13320000], "A30": [2430, 810, 2160, 0, 12240000], "A24": [13605, 4535, 12095, 0, 37440000], "A52": [11660, 3885, 10365, 0, 30960000], "A53": [14900, 4965, 13245, 0, 41760000], "A54": [12960, 4320, 11520, 0, 35280000], "A55": [14255, 4750, 12670, 0, 39600000], "A13": [11015, 3670, 9790, 0, 28800000], "A14": [13605, 4535, 12095, 0, 36720000], "A25": [11015, 3670, 9790, 0, 28800000], "A56": [59615, 19870, 52990, 0, 52200000], "A57": [59615, 19870, 52990, 0, 52200000], "A26": [49245, 16415, 43775, 0, 41400000], "A15": [46655, 15550, 41470, 0, 38700000], "A58": [57020, 19005, 50685, 0, 48600000], "A27": [57020, 19005, 50685, 0, 48600000], "A17": [57020, 19005, 50685, 0, 48600000], "A16": [49245, 16415, 43775, 0, 41400000], "A32": [59615, 19870, 52990, 0, 51300000], "A19": [207360, 69120, 184320, 0, 52920000], "A29": [207360, 69120, 184320, 0, 52920000], "A28": [207360, 69120, 184320, 0, 52920000], "A59": [176255, 58750, 156670, 0, 43200000], "A18": [207360, 69120, 184320, 0, 52920000], "A20": [248830, 82940, 221180, 0, 64800000], "A37": [248830, 82940, 221180, 0, 64800000], "A60": [90, 30, 80, 0, 60000], "A61": [565, 185, 500, 0, 2790000], "A62": [2430, 810, 2160, 0, 12240000], "A63": [3725, 1240, 3310, 0, 20160000], "A65": [10365, 3455, 9215, 0, 26640000], "A66": [44060, 14685, 39165, 0, 36000000], "O1": [90, 150, 60, 0, 90000], "O2": [60, 100, 40, 0, 60000], "O3": [80, 140, 55, 0, 93000], "O25": [100, 50, 50, 0, 60000], "O23": [60, 100, 40, 0, 60000], "O24": [375, 630, 250, 0, 2790000], "O28": [1620, 2700, 1080, 0, 12240000], "O29": [2480, 4140, 1655, 0, 20160000], "O31": [6910, 11520, 4605, 0, 26640000], "O32": [29375, 48960, 19580, 0, 36000000], "O4": [405, 675, 270, 0, 3060000], "O5": [375, 630, 250, 0, 2790000], "O30": [375, 630, 250, 0, 2790000], "O6": [1725, 2880, 1150, 0, 13320000], "O7": [2160, 3600, 1440, 0, 17280000], "O8": [2160, 3600, 1440, 0, 17280000], "O9": [2375, 3960, 1580, 0, 19440000], "O10": [2375, 3960, 1580, 0, 19440000], "O26": [2160, 3600, 1440, 0, 17280000], "O27": [2590, 4320, 1725, 0, 21240000], "O11": [7340, 12240, 4895, 0, 28800000], "O12": [7775, 12960, 5180, 0, 30960000], "O13": [9070, 15120, 6045, 0, 36720000], "O14": [16200, 27000, 10800, 15, 66960000], "O15": [34560, 57600, 23040, 0, 44100000], "O16": [39740, 66240, 26495, 0, 52200000], "O17": [34560, 57600, 23040, 0, 44100000], "O18": [41470, 69120, 27645, 0, 54000000], "O19": [67390, 112320, 44925, 20, 89100000], "O20": [158975, 264960, 105980, 0, 62640000], "O21": [145150, 241920, 96765, 0, 56160000], "O22": [158975, 264960, 105980, 0, 62640000], "G1": [100, 50, 50, 0, 90000], "G2": [100, 50, 50, 0, 60000], "G18": [100, 50, 50, 0, 60000], "G19": [140, 70, 70, 0, 93000], "G20": [140, 70, 70, 0, 93000], "G21": [100, 50, 50, 0, 60000], "G24": [140, 70, 70, 0, 93000], "G4": [140, 70, 70, 0, 93000], "G28": [100, 50, 50, 0, 60000], "G30": [270, 135, 135, 0, 189000], "G5": [630, 315, 315, 0, 2790000], "G6": [1010, 505, 505, 5, 4590000], "G29": [675, 335, 335, 0, 3060000], "G31": [1350, 675, 675, 5, 6480000], "G22": [2520, 1260, 1260, 0, 11160000], "G23": [3420, 1710, 1710, 0, 16200000], "G32": [7020, 3510, 3510, 10, 35064000], "G7": [2700, 1350, 1350, 0, 12240000], "G8": [2700, 1350, 1350, 0, 12240000], "G9": [3420, 1710, 1710, 0, 16200000], "G10": [12240, 6120, 6120, 0, 28800000], "G11": [11520, 5760, 5760, 0, 26640000], "G12": [10800, 5400, 5400, 0, 24480000], "G33": [27000, 13500, 13500, 15, 67968000], "G13": [63360, 31680, 31680, 0, 49500000], "G14": [48960, 24480, 24480, 0, 36000000], "G15": [112320, 56160, 56160, 20, 89100000], "G16": [195840, 97920, 97920, 0, 43200000], "G25": [100, 50, 50, 0, 60000], "G26": [630, 315, 315, 0, 2790000], "G27": [2700, 1350, 1350, 0, 12240000], "G34": [11520, 5760, 5760, 0, 26640000], "G35": [48960, 24480, 24480, 0, 36000000], "U1": [40, 30, 130, 0, 60000], "U2": [40, 30, 130, 0, 60000], "U3": [250, 185, 815, 0, 2790000], "U4": [250, 185, 815, 0, 2790000], "U5": [1080, 810, 3510, 0, 12240000], "U6": [3240, 2430, 10530, 0, 36720000], "U10": [4100, 3075, 13335, 0, 48600000], "U13": [1150, 860, 3740, 0, 13320000], "U7": [1440, 1080, 4680, 0, 17280000], "U8": [4605, 3455, 14975, 0, 26640000], "U9": [19580, 14685, 63645, 0, 36000000], "U14": [40, 30, 130, 0, 60000], "U15": [250, 185, 815, 0, 2790000], "U16": [1080, 810, 3510, 0, 12240000], "U17": [4605, 3455, 14975, 0, 26640000], "U18": [19580, 14685, 63645, 0, 36000000], "S1": [50, 30, 120, 0, 60000], "S2": [50, 30, 120, 0, 60000], "S3": [315, 185, 755, 0, 2790000], "S4": [315, 185, 755, 0, 2790000], "S6": [1350, 810, 3240, 0, 12240000], "S5": [1350, 810, 3240, 0, 12240000], "S14": [5130, 3075, 12310, 0, 48600000]}'::jsonb
$$;
revoke all on function private.research_tech() from public, anon, authenticated;

-- Koszt poziomu budynku.
create or replace function private.build_cost(p_kind bigint, p_level bigint)
returns bigint[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_lv integer := least(greatest(p_level, 1), 30)::integer;
  v_base jsonb;
  v_percent bigint;
  -- złoto za poziom budynku złota (#1036, ADR 0148): GOLD_LEVEL_GOLD, poziomy 1..18 (3 na epokę)
  v_gold bigint := case when p_kind = 53 then coalesce((array[10, 20, 30, 25, 50, 75, 62, 125, 187, 155, 312, 467, 387, 780, 1167, 967, 1950, 2917])[v_lv], 0)
    when p_kind = 54 then coalesce((array[20, 40, 60, 50, 100, 150, 125, 250, 375, 312, 625, 937, 780, 1562, 2342, 1950, 3905, 5855])[v_lv], 0)
    when p_kind = 55 then coalesce((array[30, 60, 90, 75, 150, 225, 187, 375, 562, 467, 937, 1405, 1167, 2342, 3512, 2917, 5855, 8780])[v_lv], 0) else 0 end;
begin
  if p_kind = 5 then
    return array(select (e #>> '{}')::bigint from jsonb_array_elements(
      ('[[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [9000, 7600, 7600, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [27600, 22900, 22900, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [75500, 62200, 62200, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [148000, 122000, 122000, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [368000, 303000, 303000, 0]]'::jsonb
        -> (v_lv - 1))) e);
  end if;
  v_base := '{"0": [10, 0, 10, 0], "1": [20, 0, 5, 0], "2": [60, 20, 20, 0], "3": [120, 40, 40, 0], "4": [80, 0, 30, 0], "6": [60, 0, 20, 0], "7": [80, 20, 20, 0], "8": [100, 20, 30, 0], "9": [80, 20, 20, 0], "10": [60, 0, 20, 0], "11": [100, 0, 30, 0], "12": [80, 10, 20, 0], "13": [90, 0, 30, 0], "14": [60, 40, 10, 0], "15": [30, 0, 20, 0], "16": [70, 0, 10, 0], "17": [100, 20, 40, 0], "18": [100, 20, 40, 0], "19": [140, 30, 40, 0], "20": [120, 10, 40, 0], "21": [150, 60, 40, 0], "22": [120, 20, 40, 10], "24": [100, 40, 30, 0], "25": [100, 40, 0, 0], "26": [5, 0, 15, 0], "27": [60, 40, 40, 0], "28": [60, 0, 20, 0], "29": [40, 30, 10, 0], "30": [100, 0, 30, 0], "31": [100, 20, 30, 0], "32": [120, 60, 20, 0], "34": [80, 20, 20, 0], "35": [100, 40, 30, 0], "36": [100, 60, 30, 0], "37": [110, 70, 30, 0], "38": [100, 60, 30, 0], "39": [10, 20, 15, 0], "40": [30, 0, 10, 0], "41": [130, 60, 40, 0], "42": [60, 40, 10, 0], "43": [120, 80, 30, 0], "44": [120, 80, 30, 0], "46": [100, 20, 40, 0], "47": [100, 20, 40, 0], "48": [20, 0, 10, 0], "49": [80, 0, 20, 0], "51": [120, 80, 30, 0], "52": [150, 120, 80, 10], "53": [80, 60, 20, 0], "54": [90, 60, 40, 0], "55": [100, 80, 40, 0], "56": [60, 20, 20, 0], "57": [80, 40, 20, 0], "58": [10, 20, 5, 0], "59": [150, 150, 100, 12], "60": [130, 90, 60, 6], "61": [140, 110, 70, 8], "62": [100, 60, 30, 0], "63": [100, 60, 40, 0], "64": [100, 120, 40, 0], "65": [80, 150, 40, 0], "66": [120, 100, 60, 6], "67": [15, 20, 10, 0], "68": [150, 140, 100, 12], "69": [120, 150, 40, 6]}'::jsonb
    -> p_kind::text;
  if v_base is null then
    return array[0, 0, 0, 0]::bigint[];
  end if;
  v_percent := (array[100, 150, 250, 400, 600, 850, 1150, 1500, 1950, 2500, 3200, 4000, 5000, 6200, 7600, 9300, 11300, 13700, 16500, 19800, 23800, 28600, 34300, 41200, 49400, 59300, 71200, 85400, 102500, 123000])[v_lv];
  return array(select (v_base ->> i)::bigint * v_percent / 100 + case when i = 3 then v_gold else 0 end
    from generate_series(0, 3) i order by i);
end;
$$;
revoke all on function private.build_cost(bigint, bigint) from public, anon, authenticated;

-- Czas poziomu budynku.
create or replace function private.build_time_ms(p_kind bigint, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case
    when p_level < 1 or p_level > 30 then 0::bigint
    when p_kind = 5 then (array[0, 0, 0, 0, 0, 0, 0, 0, 0, 36000, 0, 0, 0, 0, 93600, 0, 0, 0, 0, 180000, 0, 0, 0, 0, 309600, 0, 0, 0, 0, 504000])[p_level]::bigint * 1000
    else coalesce((array[5, 10, 30, 60, 45, 0, 40, 50, 60, 50, 40, 60, 50, 60, 45, 30, 40, 60, 60, 75, 70, 90, 70, 0, 60, 45, 5, 60, 40, 30, 50, 50, 50, 0, 45, 50, 55, 60, 55, 10, 20, 60, 40, 65, 65, 0, 60, 60, 10, 40, 0, 65, 60, 50, 55, 60, 30, 50, 10, 70, 50, 60, 45, 60, 60, 60, 50, 10, 70, 60])[p_kind + 1], 0)::bigint
      * case when p_kind in (0, 1, 26, 2, 39, 40, 48, 58, 67) and p_level > 25
          then 4395 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700, 9000, 10300, 11700, 13300, 15000])[p_level] - 8700) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48, 58, 67) and p_level > 20
          then 1795 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700, 9000, 10300, 11700, 13300, 15000])[p_level] - 3500) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48, 58, 67) and p_level > 15
          then 720 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700, 9000, 10300, 11700, 13300, 15000])[p_level] - 1350) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48, 58, 67) and p_level > 10
          then 255 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700, 9000, 10300, 11700, 13300, 15000])[p_level] - 420) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48, 58, 67) and p_level > 5
          then 90 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700, 9000, 10300, 11700, 13300, 15000])[p_level] - 90) * 50 / 100
          else (array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700, 9000, 10300, 11700, 13300, 15000])[p_level] end * 1000
  end
$$;
revoke all on function private.build_time_ms(bigint, bigint) from public, anon, authenticated;

-- Poziomy startowe rodzajów: nowy budynek, czas budów, opłacone poziomy, zlecenie w kolejce.
create or replace function private.new_building_ms(p_kind bigint, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce(min(case when e.lvl = s.start then private.build_time_ms(p_kind, e.lvl)
        else private.build_time_ms(p_kind, e.lvl) * 200 / 100 end
      + coalesce((select sum(private.build_time_ms(p_kind, l)) from generate_series(e.lvl + 1, least(p_level, 30)) as l), 0)),
    0)::bigint
  from (select case when p_kind in (32, 48, 49) then 6 when p_kind in (34, 35, 36, 37, 38, 39, 41, 56, 57, 63) then 11
      when p_kind in (43, 44, 62, 64, 65) then 16 when p_kind in (51, 52, 66, 67) then 21 when p_kind in (58, 59, 60, 61, 68, 69) then 26 when p_kind = 54 then 4 when p_kind = 55 then 10 else 1 end as start) s
  cross join lateral (select s.start as lvl union select a from unnest(array[6, 11, 16, 21, 26]) a
      where a > s.start and not private.gold_building(p_kind)) e
  where e.lvl <= least(p_level, 30)
$$;
revoke all on function private.new_building_ms(bigint, bigint) from public, anon, authenticated;

create or replace function private.build_need_ms(p_old jsonb, p_new jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce(sum(case
      -- nowy budynek albo plac budowy: wejście od wybranej epoki (#950)
      when coalesce(o.level, 0) <= 0 then private.new_building_ms(n.kind, n.level)
      else (select coalesce(sum(private.build_time_ms(n.kind, l)), 0)
        -- donżon rośnie z epoką za darmo i od razu (ADR 0027): jego poziomy nie mają czasu budowy
        from generate_series(greatest(o.level + 1,
          case when n.kind in (32, 48, 49) then 6 when n.kind in (34, 35, 36, 37, 38, 39, 41, 56, 57, 63) then 11 when n.kind in (43, 44, 62, 64, 65) then 16 when n.kind in (51, 52, 66, 67) then 21 when n.kind in (58, 59, 60, 61, 68, 69) then 26 when n.kind = 54 then 4 when n.kind = 55 then 10 else 1 end),
          least(n.level, 30)) as l) end), 0)::bigint
  from private.castle_levels(p_new) n
  left join private.castle_levels(p_old) o on o.id = n.id and o.kind = n.kind
  where n.kind <> 21
$$;
revoke all on function private.build_need_ms(jsonb, jsonb) from public, anon, authenticated;

create or replace function private.build_paid(p_castle jsonb)
returns table (id bigint, kind bigint, level bigint, queued boolean)
language sql
immutable
set search_path = ''
as $$
  select b.id, b.kind, l::bigint, false
  from private.castle_levels(p_castle) b
  cross join lateral generate_series(case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41, 56, 57, 63) then 11 when b.kind in (43, 44, 62, 64, 65) then 16 when b.kind in (51, 52, 66, 67) then 21 when b.kind in (58, 59, 60, 61, 68, 69) then 26 when b.kind = 54 then 4 when b.kind = 55 then 10 else 1 end, least(greatest(b.level, 0), 30)) as l
  -- donżon rośnie z epoką za darmo (ADR 0027): jego poziomy nie wchodzą do bilansu kosztu budowy
  where b.kind <> 21
  union
  -- zlecenie nowego budynku (plac budowy, poziom 0) płaci wszystkie poziomy od startu rodzaju do swojego (#664),
  -- ulepszenie tylko swój poziom
  select b.id, b.kind, l::bigint, true
  from (
    select private.json_int(o -> 'building_id', 1, 2147483647) as id, private.json_int(o -> 'level', 1, 30) as level
    from jsonb_array_elements(case when jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'
        then p_castle -> 'queue' -> 'orders' else '[]'::jsonb end) o
    where jsonb_typeof(o) = 'object'
  ) q
  join private.castle_levels(p_castle) b on b.id = q.id
  cross join lateral generate_series(case when b.level <= 0
      then least(case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41, 56, 57, 63) then 11 when b.kind in (43, 44, 62, 64, 65) then 16 when b.kind in (51, 52, 66, 67) then 21 when b.kind in (58, 59, 60, 61, 68, 69) then 26 when b.kind = 54 then 4 when b.kind = 55 then 10 else 1 end, q.level)
      else q.level end, q.level) as l
  where q.level is not null
  union
  -- kratki odcinka umocnień: na placu budowy poziomy od startu rodzaju (wał, palisada i Fosa sucha 1, Fosa wodna 11,
  -- Zasieki 6, Stok 26, Droga kryta 21) do poziomu zlecenia
  select x.id, s.kind, l::bigint, true
  from private.segment_orders(p_castle) s
  cross join lateral unnest(s.extra_ids) as x(id)
  join private.castle_levels(p_castle) xb on xb.id = x.id
  cross join lateral generate_series(case when xb.level <= 0
      then least(case s.kind when 39 then 11 when 48 then 6 when 58 then 26 when 67 then 21 else 1 end, s.level) else s.level end, s.level) as l
$$;
revoke all on function private.build_paid(jsonb) from public, anon, authenticated;

create or replace function private.queue_order_ms(p_castle jsonb, p_pos integer)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce((
    select case
        -- nowy budynek (plac budowy): czas poziomu zlecenia, ×200% ponad poziom startowy rodzaju (#664, #950)
        when b.level <= 0 then private.build_time_ms(b.kind, v.level)
          * case when v.level > case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41, 56, 57, 63) then 11
            when b.kind in (43, 44, 62, 64, 65) then 16 when b.kind in (51, 52, 66, 67) then 21 when b.kind in (58, 59, 60, 61, 68, 69) then 26 when b.kind = 54 then 4 when b.kind = 55 then 10 else 1 end then 200 else 100 end / 100
        else private.build_time_ms(b.kind, v.level) end
      * (1 + coalesce((select cardinality(s.extra_ids) from private.segment_orders(p_castle) s where s.pos = p_pos), 0))
    from (select p_castle -> 'queue' -> 'orders' -> p_pos as o) q
    cross join lateral (select private.json_int(q.o -> 'level', 1, 30) as level) v
    join private.castle_levels(p_castle) b on b.id = private.json_int(q.o -> 'building_id', 1, 2147483647)
    where jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'), 0)
$$;
revoke all on function private.queue_order_ms(jsonb, integer) from public, anon, authenticated;

-- Wymagane technologie: Magazyn kazamatowy po G16.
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
    cross join lateral (select ('{"6": "G18", "7": "G19", "8": "A38", "9": "A39", "10": "A40", "11": "A41", "12": "A42", "13": "A43", "14": "G24", "15": "G20", "16": "G21", "19": "A45", "20": "A44", "22": "S1", "24": "O2", "27": "O1", "30": "G4", "31": "S2", "32": "G5", "34": "G22", "35": "G23", "36": "A48", "37": "A49", "38": "A8", "39": "O10", "41": "O8", "42": "U1", "43": "A55", "44": "G10", "47": "G28", "48": "O4", "49": "G29", "51": "G13", "52": "O14", "53": "G30", "54": "G31", "55": "G33", "56": "S6", "57": "U13", "58": "O20", "59": "O21", "60": "O22", "61": "O22", "62": "G10", "63": "U7", "64": "O10", "65": "O12", "66": "O16", "67": "O16", "69": "G16"}'::jsonb ->> n.kind::text) as tech) r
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
  -- Bank (#1084, ADR 0182): G15 to warunek przejścia V → VI (TRANSITION_TECHS V → VI = ["O19", "G15"]), tak samo tylko
  -- przejścia, którego zamek jeszcze nie zrobił: nowy poziom Dworu 26+ (w zabudowie albo w kolejce), gdy stary zapis nie
  -- miał Dworu 26+, wymaga G15. Zamek już w epoce VI nic nie traci (`age_locked` bez G15).
  or (exists (select 1 from paid_new n where n.kind = 5 and n.level >= 26)
    and not exists (select 1 from paid_old o where o.kind = 5 and o.level >= 26)
    and not coalesce(jsonb_typeof(p_new -> 'research' -> 'done') = 'array'
      and (p_new -> 'research' -> 'done') @> '["G15"]'::jsonb, false))
  -- zamknięta epoka (ADR 0182): Dwór (w zabudowie albo w kolejce) nie wchodzi do epoki ponad `private.open_ages`. Zamek,
  -- który już w niej jest, zapisuje się dalej, ale nie przejdzie do kolejnej zamkniętej epoki
  or exists (select 1 from paid_new n where n.kind = 5 and n.level > 5 * private.open_ages()
    and not exists (select 1 from paid_old o where o.kind = 5 and o.level > (n.level - 1) / 5 * 5))
$$;
revoke all on function private.locked_new_building(jsonb, jsonb) from public, anon, authenticated;

-- Zabudowa zamku: null, gdy jest w porządku.
create or replace function private.castle_buildings_problem(p_castle jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_manor_id bigint;
  v_manor bigint;
  -- najwyższy poziom donżonu: pierwszy poziom epoki zamku liczonej przez serwer (1 / 6 / 11 / 16 / 21 / 26)
  v_keep bigint := (array[1, 6, 11, 16, 21, 26])[private.castle_age(p_castle) + 1];
begin
  if exists (select 1 from private.castle_levels(p_castle) b where b.level < 0 or b.level > 30) then
    return 'bad_building';
  end if;
  -- Młyn (MILL = 32), Częstokół (STAKES = 48, #390) i Powroźnik (ROPEMAKER = 49, #819) stoją od poziomu 6
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind in (32, 48, 49) and b.level between 1 and 5) then
    return 'bad_building';
  end if;
  -- Częstokół (STAKES = 48, #390, ADR 0092) ulepsza się tylko do poziomu 10 (BuildConfig.LAST_LEVEL)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 48 and b.level > 10) then
    return 'bad_building';
  end if;
  -- Węglarz, Kopalnia rudy, Kuźnia, Płatnerz, Warsztat kuszniczy i Fosa wodna (CHARCOAL_BURNER = 34, ORE_MINE = 35,
  -- FORGE = 36, ARMORER = 37, CROSSBOW_WORKSHOP = 38, WATER_MOAT = 39) i Baszta okrągła (ROUND_TOWER = 41)
  -- oraz Szpital (HOSPITAL = 63, #642) stoją od poziomu 11
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind in (34, 35, 36, 37, 38, 39, 41, 57, 63) and b.level between 1 and 10) then
    return 'bad_building';
  end if;
  -- Fałszywe stanowisko (DECOY_TOWER = 56, #448): plac budowy albo poziom 11 (III.1), bez ulepszeń (BuildConfig.max_level)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 56 and b.level not in (0, 11)) then
    return 'bad_building';
  end if;
  -- Rusznikarnia (GUNSMITH = 43, #620), Prochownia (POWDER_HOUSE = 44, #616), Saletrzarnia (SALTPETRE_WORKS = 62, #643), Śluza (SLUICE = 64, #1273)
  -- i Barbakan (BARBICAN = 65, #615)
  -- stoją od poziomu 16 (IV.1)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind in (43, 44, 62, 64, 65) and b.level between 1 and 15) then
    return 'bad_building';
  end if;
  -- Odlewnia złota (GOLD_FOUNDRY = 54, #1038) stoi od poziomu 4 (pierwszy poziom budynku złota epoki II); od poziomu 7
  -- to Mennica (#1039), która rośnie dalej jak każdy budynek złota (granica z epoki Dworu niżej)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 54 and b.level between 1 and 3) then
    return 'bad_building';
  end if;
  -- Kantor (EXCHANGE = 55, #1040) stoi od poziomu 10 (pierwszy poziom budynku złota epoki IV); od poziomu 13 to Bank
  -- (#1041), który rośnie dalej jak każdy budynek złota (granica z epoki Dworu niżej)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 55 and b.level between 1 and 9) then
    return 'bad_building';
  end if;
  -- Odlewnia dział (FOUNDRY = 51, #960), Bastion (BASTION = 52, #959), Rawelin (RAVELIN = 66, #1256) i Droga kryta (COVERED_WAY = 67, #1257) stoją od poziomu 21 (V.1), a obrona epoki VI
  -- (#1085: GLACIS = 58, CASEMATE = 59, REDOUBT = 60, LUNETTE = 61) oraz Sztab i Magazyn kazamatowy (HEADQUARTERS = 68, CASEMATE_STORE = 69, #1086) od 26 (VI.1)
  if exists (select 1 from private.castle_levels(p_castle) b
      where (b.kind in (51, 52, 66, 67) and b.level between 1 and 20) or (b.kind in (58, 59, 60, 61, 68, 69) and b.level between 1 and 25)) then
    return 'bad_building';
  end if;
  -- Bastion (#959, ADR 0139): dokładnie 8 pól [id, rodzaj, poziom, x, y, 2, 2, grot], grot 0..7 (BuildingTypes.Facing);
  -- Stok (#1085, ADR 0180) i Droga kryta (#1257, ADR 0210): 7 pól i 1×1, a Kazamata, Reduta, Fort zewnętrzny, Rawelin (#1256), Sztab i Magazyn kazamatowy (#1086) 7 pól i 2×2 (grot Fortu
  -- i Rawelinu liczy klient)
  if exists (select 1 from jsonb_array_elements(
        case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
          then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end) as x(e)
      -- case, bo `and` w where nie gwarantuje kolejności, a jsonb_array_length na skalarze rzuca błąd
      where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end
        and case private.json_int(x.e -> 1, 0, 2147483647)
          when 52 then not (jsonb_array_length(x.e) = 8 and private.json_int(x.e -> 5, 2, 2) is not null
            and private.json_int(x.e -> 6, 2, 2) is not null and private.json_int(x.e -> 7, 0, 7) is not null)
          when 58 then not (jsonb_array_length(x.e) = 7 and private.json_int(x.e -> 5, 1, 1) is not null
            and private.json_int(x.e -> 6, 1, 1) is not null)
          when 67 then not (jsonb_array_length(x.e) = 7 and private.json_int(x.e -> 5, 1, 1) is not null
            and private.json_int(x.e -> 6, 1, 1) is not null)
          when 59 then not (jsonb_array_length(x.e) = 7 and private.json_int(x.e -> 5, 2, 2) is not null
            and private.json_int(x.e -> 6, 2, 2) is not null)
          when 60 then not (jsonb_array_length(x.e) = 7 and private.json_int(x.e -> 5, 2, 2) is not null
            and private.json_int(x.e -> 6, 2, 2) is not null)
          when 61 then not (jsonb_array_length(x.e) = 7 and private.json_int(x.e -> 5, 2, 2) is not null
            and private.json_int(x.e -> 6, 2, 2) is not null)
          when 66 then not (jsonb_array_length(x.e) = 7 and private.json_int(x.e -> 5, 2, 2) is not null
            and private.json_int(x.e -> 6, 2, 2) is not null)
          when 68 then not (jsonb_array_length(x.e) = 7 and private.json_int(x.e -> 5, 2, 2) is not null
            and private.json_int(x.e -> 6, 2, 2) is not null)
          when 69 then not (jsonb_array_length(x.e) = 7 and private.json_int(x.e -> 5, 2, 2) is not null
            and private.json_int(x.e -> 6, 2, 2) is not null)
          else false end) then
    return 'bad_building';
  end if;
  -- Bastion (#959), Kazamata, Reduta, Fort zewnętrzny (#1085), Rawelin (#1256), Sztab i Magazyn kazamatowy (#1086): ich 2×2 nie zachodzi na żaden inny wpis zabudowy (BuildGrid.place stawia tylko na wolnych kratkach,
  -- a mury pod spodem zastępuje, więc ich wpisów już nie ma)
  if exists (
      with r as (
        select x.ord,
          private.json_int(x.e -> 1, 0, 2147483647) as kind,
          private.json_int(x.e -> 3, 0, 63) as x0, private.json_int(x.e -> 4, 0, 63) as y0,
          private.json_int(x.e -> 5, 1, 64) as w, private.json_int(x.e -> 6, 1, 64) as h
        from jsonb_array_elements(case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
            then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end) with ordinality as x(e, ord)
        -- case, bo `and` w where nie gwarantuje kolejności, a jsonb_array_length na skalarze rzuca błąd
        where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end)
      select 1 from r b join r o on o.ord <> b.ord
      where b.kind in (52, 59, 60, 61, 66, 68, 69) and b.x0 is not null and b.y0 is not null
        and o.x0 is not null and o.y0 is not null and o.w is not null and o.h is not null
        and o.x0 < b.x0 + 2 and o.x0 + o.w > b.x0 and o.y0 < b.y0 + 2 and o.y0 + o.h > b.y0) then
    return 'bad_building';
  end if;
  -- donżon (KEEP = 21) stoi tylko na pierwszym poziomie epoki: 1, 6, 11, 16, 21 albo 26 (ADR 0027)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 21 and b.level not in (1, 6, 11, 16, 21, 26)) then
    return 'bad_building';
  end if;
  -- Targ: jeden, poziom 1 (bez placu budowy, bez poziomów)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 33 and b.level <> 1)
      or (select count(*) from private.castle_levels(p_castle) b where b.kind = 33) > 1 then
    return 'bad_building';
  end if;
  -- Warsztat oblężniczy (SIEGE_WORKSHOP = 46, #662, ADR 0088): najwyżej jeden, z placem budowy i ruiną
  if (select count(*) from private.castle_levels(p_castle) b where b.kind = 46) > 1 then
    return 'bad_building';
  end if;
  -- Poborca podatkowy (TAX_COLLECTOR = 47, #372, ADR 0090): najwyżej jeden, z placem budowy i ruiną; bez poziomów
  -- (poziom 0 albo 1, wyżej `building_over_manor` niżej)
  if (select count(*) from private.castle_levels(p_castle) b where b.kind = 47) > 1 then
    return 'bad_building';
  end if;
  -- Odlewnia dział (FOUNDRY = 51, #960, ADR 0130): najwyżej jedna, z placem budowy i ruiną (druga nie podwaja żelaza)
  if (select count(*) from private.castle_levels(p_castle) b where b.kind = 51) > 1 then
    return 'bad_building';
  end if;
  -- Kopalnia złota (GOLD_MINE = 53, #1036, ADR 0148): najwyżej jedna, z placem budowy i ruiną
  if (select count(*) from private.castle_levels(p_castle) b where b.kind = 53) > 1 then
    return 'bad_building';
  end if;
  -- Odlewnia złota (GOLD_FOUNDRY = 54, #1038): najwyżej jedna, z placem budowy i ruiną
  if (select count(*) from private.castle_levels(p_castle) b where b.kind = 54) > 1 then
    return 'bad_building';
  end if;
  -- Szpital (HOSPITAL = 63, #642, ADR 0194): najwyżej jeden, z placem budowy i ruiną
  if (select count(*) from private.castle_levels(p_castle) b where b.kind = 63) > 1 then
    return 'bad_building';
  end if;
  -- Śluza (SLUICE = 64, #1273, ADR 0196): najwyżej jedna, z placem budowy i ruiną
  if (select count(*) from private.castle_levels(p_castle) b where b.kind = 64) > 1 then
    return 'bad_building';
  end if;
  -- Barbakan (BARBICAN = 65, #615, ADR 0200): najwyżej jeden, z placem budowy i ruiną
  if (select count(*) from private.castle_levels(p_castle) b where b.kind = 65) > 1 then
    return 'bad_building';
  end if;
  -- Kantor (EXCHANGE = 55, #1040): najwyżej jeden, z placem budowy i ruiną
  if (select count(*) from private.castle_levels(p_castle) b where b.kind = 55) > 1 then
    return 'bad_building';
  end if;
  -- Tablica (NOTICE_BOARD = 45, #707): jedna, poziom 1 (bez placu budowy, bez poziomów)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 45 and b.level <> 1)
      or (select count(*) from private.castle_levels(p_castle) b where b.kind = 45) > 1 then
    return 'bad_building';
  end if;
  select b.id, greatest(b.level, 1) into v_manor_id, v_manor
  from private.castle_levels(p_castle) b where b.kind = 5 order by b.id limit 1;
  v_manor := coalesce(v_manor, 1);
  -- Limity obrony z poziomu Dworu (BuildConfig.DEFENSE_LIMITS), z placami budowy i ruinami: Bastion (#959) 2 na V.1 i o jeden
  -- więcej na każdy poziom do V.5 (w epoce VI dalej 6, ADR 0182), Kazamata (#1085) tak samo od VI.1, a Reduta i Fort
  -- zewnętrzny 1 na VI.1, 2 od VI.3 i 3 na VI.5, a Rawelin (#1256) tak samo w epoce V (1 na V.1, 2 od V.3, 3 od V.5,
  -- w epoce VI dalej 3). Droga kryta (#1257) ma limit w kratkach, a każda kratka to osobny wpis: 6 na V.1 i o 2 więcej na
  -- każdy poziom do V.5 (w epoce VI dalej 14). Sztab i Magazyn kazamatowy (#1086): po jednym, z placem budowy i ruiną; przed epoką rodzaju żadnego
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind in (52, 59, 60, 61, 66, 67, 68, 69)
      group by b.kind
      having count(*) > case
        when b.kind = 52 then (case when v_manor >= 21 then 2 + (least(v_manor, 25) - 21) else 0 end)
        when b.kind = 66 then (case when v_manor >= 21 then 1 + (least(v_manor, 25) - 21) / 2 else 0 end)
        when b.kind = 67 then (case when v_manor >= 21 then 6 + 2 * (least(v_manor, 25) - 21) else 0 end)
        when v_manor < 26 then 0
        when b.kind in (68, 69) then 1
        when b.kind = 59 then 2 + (least(v_manor, 30) - 26)
        else 1 + (least(v_manor, 30) - 26) / 2 end) then
    return 'bad_building';
  end if;
  if exists (select 1 from private.castle_levels(p_castle) b
      where b.id is distinct from v_manor_id
        -- budynki złota (`private.gold_building`: GOLD_MINE = 53, GOLD_FOUNDRY = 54, EXCHANGE = 55): GOLD_LEVELS_PER_AGE = 3
        -- poziomy na epokę Dworu (3, 6, 9, 12, 15, 18)
        and b.level > case when b.kind in (23, 33, 45, 47) then 1 when b.kind = 21 then v_keep
          when private.gold_building(b.kind) then 3 * ((v_manor - 1) / 5 + 1) else v_manor end) then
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
  -- przejście III → IV: tu tylko A12 (ADR 0060); G32 (#1039) sprawdza `locked_new_building` tylko dla nowego przejścia
  if v_manor >= 16 and not (jsonb_typeof(p_castle -> 'research' -> 'done') = 'array'
      and (p_castle -> 'research' -> 'done') @> '["A12"]'::jsonb) then
    return 'age_locked';
  end if;
  -- przejście IV → V: tu tylko O14 (ADR 0126); G33 (#1040) sprawdza `locked_new_building` tylko dla nowego przejścia
  if v_manor >= 21 and not (jsonb_typeof(p_castle -> 'research' -> 'done') = 'array'
      and (p_castle -> 'research' -> 'done') @> '["O14"]'::jsonb) then
    return 'age_locked';
  end if;
  -- przejście V → VI: tu tylko O19 (ADR 0182); G15 sprawdza `locked_new_building` tylko dla nowego przejścia
  if v_manor >= 26 and not (jsonb_typeof(p_castle -> 'research' -> 'done') = 'array'
      and (p_castle -> 'research' -> 'done') @> '["O19"]'::jsonb) then
    return 'age_locked';
  end if;
  -- miejsca kolejki za złoto (#447, ADR 0042): 0..MAX_EXTRA_SLOTS, a zleceń najwyżej
  -- place budowy (`private.builders`) + MAX_WAITING + miejsca
  if p_castle -> 'queue' ? 'extra_slots'
      and private.json_int(p_castle -> 'queue' -> 'extra_slots', 0, 4) is null then
    return 'bad_queue';
  end if;
  if jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'
      and jsonb_array_length(p_castle -> 'queue' -> 'orders') > private.builders(p_castle) + 3 + private.queue_extra_slots(p_castle) then
    return 'queue_full';
  end if;
  return null;
end;
$$;
revoke all on function private.castle_buildings_problem(jsonb) from public, anon, authenticated;

-- Ochrona zapasów zamku przed łupem PvP w % (BattleResult.protected_percent): PROTECTED_PERCENT = 50, z G11
-- GRANARY_PROTECTED_PERCENT = 65, z gotowym Magazynem kazamatowym (CASEMATE_STORE = 69) CASEMATE_PROTECTED_PERCENT = 70
-- na poziomie 26 i CASEMATE_PROTECTED_STEP = 2 na każdy następny. Liczy się najwyższa. Ruina też chroni, jak Bank.
create function private.protected_percent(p_castle jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select greatest(50,
    case when jsonb_typeof(p_castle -> 'research' -> 'done') = 'array'
      and (p_castle -> 'research' -> 'done') @> '["G11"]'::jsonb then 65 else 50 end,
    coalesce((select max(70 + 2 * (least(b.level, 30) - 26)) from private.castle_levels(p_castle) b
      where b.kind = 69 and b.level >= 26), 50))::integer
$$;
revoke all on function private.protected_percent(jsonb) from public, anon, authenticated;
grant execute on function private.protected_percent(jsonb) to service_role;

-- Ochrona zapasów obrońcy w ataku: z kopii jego zamku z chwili startu albo za reklamę (#638, attacks.defender_guarded,
-- GUARD_PROTECTED_PERCENT = 60), wyższa z nich. Zamek-bot: zawsze 50.
create function private.attack_protected_percent(a public.attacks)
returns integer
language sql
stable
set search_path = ''
as $$
  select case when a.defender_id is null then 50
    else greatest(case when a.defender_guarded then 60 else 50 end,
      case when jsonb_typeof(a.castle_snapshot) = 'object' then private.protected_percent(a.castle_snapshot) else 50 end) end
$$;
revoke all on function private.attack_protected_percent(public.attacks) from public, anon, authenticated;
grant execute on function private.attack_protected_percent(public.attacks) to service_role;

-- Odmowa oferty za reklamę.
create or replace function private.ad_offer_problem(p_player uuid, o public.shop_offers, p_castle jsonb)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_room bigint[];
begin
  if o.kind in (2, 3) then
    if not private.castle_building_now(p_castle) then
      return 'no_build';
    end if;
  elsif o.kind in (0, 1) then
    v_room := private.castle_room(p_player, p_castle);
    if o.kind = 0 and v_room[o.resource + 1] <= 0 then
      return 'storage_full';
    end if;
    if o.kind = 1 and not exists (select 1 from generate_series(1, 4) i where o.bundle[i] > 0 and v_room[i] > 0) then
      return 'storage_full';
    end if;
  elsif o.kind = 6 then
    -- najwyżej jeden niezużyty talon naraz
    if private.ad_voucher_waiting(p_player) then
      return 'voucher_waiting';
    end if;
  elsif o.kind = 7 then
    if private.ad_guard_until(p_player) is not null then
      return 'protection_active';
    end if;
    -- zamek, który sam chroni co najmniej GUARD_PROTECTED_PERCENT = 60 (G11, Magazyn kazamatowy, ADR 0233), nic by nie zyskał
    if private.protected_percent(p_castle) >= 60 then
      return 'protection_better';
    end if;
  end if;
  return null;
end;
$$;
revoke all on function private.ad_offer_problem(uuid, public.shop_offers, jsonb) from public, anon, authenticated;

-- Wynik ataku z telefonu.
create or replace function public.end_attack(p_attacker uuid, p_attack uuid, p_result jsonb, p_loot jsonb,
  p_survivors jsonb)
returns table (
  status text,
  result jsonb,
  loot integer[],
  shield_until timestamptz
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  a public.attacks%rowtype;
  v_won boolean;
  v_percent bigint;
  v_stars jsonb;
  v_loot_pct bigint;
  v_loot integer[] := array[0, 0, 0, 0];
  v_capacity bigint := 0;
  v_sum bigint := 0;
  v_field_cap bigint;
  v_stash bigint;
  v_cap bigint;
  v_protected integer;
  -- Bank obrońcy (#1041): z kopii zamku przy starcie ataku
  v_bank boolean := false;
  -- ochrona zapasów obrońcy w % (#609, #1086, ADR 0233)
  v_guard integer := 50;
  v_squad jsonb;
  v_alive bigint;
  v_count bigint;
  v_shield timestamptz;
  v_mode text := 'off';
  x bigint;
begin
  select * into a from public.attacks t
  where t.id = p_attack and t.attacker_id = p_attacker
  for update;
  if not found then
    raise exception 'attack_not_found' using errcode = 'P0001';
  end if;

  if a.status = 'finished' then
    -- #284: atak w weryfikacji (enforce) nie ma jeszcze skutków ani łupu
    -- #417 (ADR 0022): job po 3 nieudanych próbach (verification = 'failed') bez skutków już nic nie da
    return query select case
        when a.outcome_applied_at is null and a.verification = 'failed' then 'failed'::text
        when a.outcome_applied_at is null then 'verifying'::text
        else a.status end,
      a.result, case when a.outcome_applied_at is null then null::integer[] else a.loot end,
      (select s.until from public.shields s where s.player_id = a.defender_id);
    return;
  end if;
  -- wygasły atak: zapis porzucenia bez wyjątku, żeby się nie cofnął
  if a.status = 'started' and a.started_at < now() - interval '10 minutes' then
    update public.attacks t set status = 'abandoned' where t.id = a.id;
    a.status := 'abandoned';
  end if;
  if a.status <> 'started' then
    return query select a.status, null::jsonb, null::integer[], null::timestamptz;
    return;
  end if;

  -- wynik: dokładnie {won, percent, stars}; STAR_PERCENT = 50
  if p_result is null or jsonb_typeof(p_result) <> 'object'
      or (select count(*) from jsonb_object_keys(p_result)) <> 3
      or jsonb_typeof(p_result -> 'won') is distinct from 'boolean'
      or jsonb_typeof(p_result -> 'stars') is distinct from 'array' then
    raise exception 'bad_result' using errcode = 'P0001';
  end if;
  v_won := (p_result ->> 'won')::boolean;
  v_percent := private.json_int(p_result -> 'percent', 0, 100);
  v_stars := p_result -> 'stars';
  if v_percent is null or jsonb_array_length(v_stars) <> 3
      or jsonb_typeof(v_stars -> 0) <> 'boolean' or jsonb_typeof(v_stars -> 1) <> 'boolean'
      or jsonb_typeof(v_stars -> 2) <> 'boolean'
      or (v_stars ->> 1)::boolean <> (v_percent >= 50)
      or (v_stars ->> 2)::boolean <> v_won then
    raise exception 'bad_result' using errcode = 'P0001';
  end if;

  -- ocaleli: liczba na każdy oddział z armii zapisanej przy starcie
  if p_survivors is null or jsonb_typeof(p_survivors) <> 'array'
      or jsonb_array_length(p_survivors) <> jsonb_array_length(a.attacker_army) then
    raise exception 'bad_survivors' using errcode = 'P0001';
  end if;
  for i in 0 .. jsonb_array_length(a.attacker_army) - 1 loop
    v_squad := a.attacker_army -> i;
    v_count := private.json_int(v_squad -> 1, 0, 10);
    v_alive := private.json_int(p_survivors -> i, 0, coalesce(v_count, 0));
    if v_alive is null then
      raise exception 'bad_survivors' using errcode = 'P0001';
    end if;
    v_capacity := v_capacity + v_alive * private.unit_carry(private.json_int(v_squad -> 0, 0, 1000)::integer);
  end loop;

  -- łup: 4 liczby w kolejności EconomyConfig.Res (drewno, kamień, żywność, złoto)
  if p_loot is null or jsonb_typeof(p_loot) <> 'array' or jsonb_array_length(p_loot) <> 4 then
    raise exception 'bad_loot' using errcode = 'P0001';
  end if;
  -- WIN_LOOT_PERCENT = 50: wygrana liczy łup co najmniej jak przy połowie zniszczeń
  v_loot_pct := case when v_won then greatest(v_percent, 50) else 0 end;
  -- Bank obrońcy (#1041, ADR 0148): gotowy Kantor na poziomie 13+ w kopii zamku z chwili startu (`private.bank_percent`)
  v_bank := a.defender_id is not null and jsonb_typeof(a.castle_snapshot) = 'object'
    and private.bank_percent(a.castle_snapshot) > 0;
  v_guard := private.attack_protected_percent(a);
  for i in 0 .. 3 loop
    x := private.json_int(p_loot -> i, 0, 10000000);
    if x is null then
      raise exception 'bad_loot' using errcode = 'P0001';
    end if;
    if a.defender_id is not null then
      v_stash := coalesce(private.json_int(a.castle_snapshot -> 'economy' -> 'amounts' -> i, 0, 10000000), 0);
    elsif i = 3 then
      -- skarbiec zamku-bota (BotRoster): GOLD_BASE = 20, GOLD_STEP = 10
      v_stash := 20 + 10 * a.bot_idx;
    else
      -- STASH_BASE = 1000, STASH_STEP = 500
      v_stash := 1000 + 500 * a.bot_idx;
    end if;
    -- przebieg 1: limit z PROTECTED_PERCENT = 50 bez Banku sprawdza łup z telefonu (starszy klient nie zna ochrony z G11
    -- i Magazynu kazamatowego ani Banku, a ochrony za reklamę atakujący nie widzi); przebieg 2: ochrona zapasów obrońcy
    -- (`private.attack_protected_percent`) i Bank obrońcy (#1041, złoto BANK_GOLD_LOOT_PERCENT = 90) liczą go jeszcze raz
    -- i przycinają
    for v_pass in 1 .. (case when v_guard > 50 or (i = 3 and v_bank) then 2 else 1 end) loop
      v_protected := case when v_pass = 2 then v_guard else 50 end;
      -- PROTECTED_PERCENT = 50, LOOT_PERCENT = 20; dzielenie całkowite jak BattleResult.compute_loot
      v_cap := v_stash * (100 - v_protected) / 100 * 20 / 100 * v_loot_pct / 100;
      -- Bank obrońcy (#1041): złoto ×90% przed perkami i doktryną atakującego; dzielenie całkowite jak
      -- BattleResult.compute_player_loot
      if v_pass = 2 and i = 3 and v_bank then
        v_cap := v_cap * 90 / 100;
      end if;
      -- Łupieżca (#32): LOOTER_LOOT_PERCENT = 115 tylko przy ataku na gracza, z perkiem zapisanym przy
      -- zatwierdzeniu planu (attacks.attacker_ruler_perk); dzielenie całkowite jak RulerPerks.pvp_loot
      if a.defender_id is not null and a.attacker_ruler_perk in (1, 8, 14, 18) then
        v_cap := v_cap * 115 / 100;
      end if;
      -- Wódz (#872): WODZ_LOOT_PERCENT = 90 tylko przy ataku na gracza (po Łupieżcy, przed Kupiecką), z władcą zapisanym
      -- przy starcie (attacks.attacker_ruler); dzielenie całkowite jak Rulers.pvp_loot
      if a.defender_id is not null and a.attacker_ruler = 'wodz' then
        v_cap := v_cap * 90 / 100;
      end if;
      -- Kupiec (#39): MERCHANT = 10, MERCHANT_GOLD_PERCENT = 110 złota z zamku-bota (przed Kupiecką); jak RulerPerks.reward_gold
      if a.defender_id is null and i = 3 and a.attacker_ruler_perk in (10, 16, 20) then
        v_cap := v_cap * 110 / 100;
      end if;
      -- Kupiecka (#107): MERCHANT_LOOT_PERCENT z ataku na gracza (po Łupieżcy) i MERCHANT_GOLD_PERCENT złota z zamku-bota,
      -- z doktryną zapisaną przy zatwierdzeniu planu (attacks.attacker_doctrine); dzielenie całkowite jak CastleDoctrine
      if a.attacker_doctrine = 2 and a.defender_id is not null then
        v_cap := v_cap * 115 / 100;
      elsif a.attacker_doctrine = 2 and i = 3 then
        v_cap := v_cap * 110 / 100;
      end if;
      if v_pass = 1 and x > v_cap then
        raise exception 'loot_too_high' using errcode = 'P0001';
      elsif v_pass = 2 then
        -- atakujący nie widzi ochrony, a starszy klient nie zna Banku, więc łup z telefonu serwer przycina, a nie odrzuca
        x := least(x, v_cap);
      end if;
    end loop;
    v_loot[i + 1] := x::integer;
    v_sum := v_sum + x;
  end loop;
  if v_sum > v_capacity then
    raise exception 'loot_too_high' using errcode = 'P0001';
  end if;

  -- #284, #413: atak na gracza i na zamek-bota idzie do weryfikacji na serwerze (worker z tym samym GDScript). Wynik telefonu zostaje
  -- w claimed_result tylko do porównania.
  if a.defender_id is not null then
    v_mode := private.verification_mode();
  else
    -- #413 (ADR 0016): atak na zamek-bota ma własny przełącznik
    v_mode := private.bot_verification_mode();
  end if;
  if v_mode = 'enforce' and a.defender_id is null and a.sim_version is null then
    -- bez planu zatwierdzonego na serwerze (stary klient) worker nie policzy bitwy: wynik bez łupu, punktów
    -- PvE i postępu kampanii (wyzwalacze pomijają verification = 'failed')
    update public.attacks t set status = 'finished', result = p_result, loot = array[0, 0, 0, 0],
      finished_at = now(), outcome_applied_at = now(), verification = 'failed', verified_at = now(),
      claimed_result = jsonb_build_object('won', v_won, 'percent', v_percent, 'stars', v_stars,
        'loot', to_jsonb(v_loot), 'survivors', p_survivors)
    where t.id = a.id;
    return query select 'finished'::text, p_result, array[0, 0, 0, 0]::integer[], null::timestamptz;
    return;
  end if;
  if v_mode = 'enforce' then
    -- bez łupu, rankingu, tarczy i ruin: wszystko policzy apply_attack_outcome z wyniku workera. Cel zostaje
    -- zablokowany (begin_attack, match_targets), więc nikt nie złupi tych samych zapasów drugi raz.
    update public.attacks t set status = 'finished', result = p_result, loot = null, finished_at = now(),
      claimed_result = jsonb_build_object('won', v_won, 'percent', v_percent, 'stars', v_stars,
        'loot', to_jsonb(v_loot), 'survivors', p_survivors),
      verification = 'pending'
    where t.id = a.id;
    perform private.enqueue_verification(a.id);
    if a.defender_id is null then
      perform private.verification_ready(a.id);  -- zamek-bot nie ma ruin, job od razu (#413)
    end if;
    return query select 'verifying'::text, p_result, null::integer[],
      (select s.until from public.shields s where s.player_id = a.defender_id);
    return;
  end if;

  -- #691 (ADR 0070): survivors od klienta mają pełny stan rezerw, które nie weszły, więc sama suma pozwoliłaby
  -- zmienionemu klientowi unieść łup rezerwami spoza pola. Naraz na polu jest najwyżej limit epoki oddziałów, a uczciwy
  -- oddział 1. fali, który zginął, ma 0, więc capacity liczy limit oddziałów o największym udźwigu
  -- (`private.attack_field_capacity`), czyli najwyżej tyle, ile atak bez rezerw. Łup ponad to serwer przycina
  -- (jak `private.attack_loot`), a nie odrzuca: oddział wycofany z pola żyje i jego miejsce zajmuje rezerwa, więc
  -- uczciwy klient rzadko może policzyć więcej. Atak bez fal (attacker_front is null) bez zmian.
  if a.attacker_front is not null then
    v_field_cap := private.attack_field_capacity(a, p_survivors);
    if v_sum > v_field_cap then
      for i in 1 .. 4 loop
        v_loot[i] := (v_loot[i]::bigint * v_field_cap / v_sum)::integer;
      end loop;
      v_sum := v_loot[1]::bigint + v_loot[2] + v_loot[3] + v_loot[4];
    end if;
  end if;

  update public.attacks t set status = 'finished', result = p_result, loot = v_loot, finished_at = now(),
    outcome_applied_at = now(),
    claimed_result = case when v_mode = 'shadow' then jsonb_build_object('won', v_won, 'percent', v_percent,
      'stars', v_stars, 'loot', to_jsonb(v_loot), 'survivors', p_survivors) end,
    verification = case when v_mode = 'shadow' and a.sim_version is not null then 'pending' end
  where t.id = a.id;
  -- tryb shadow: skutki już weszły z wyniku telefonu, worker tylko porówna (attacks.verification)
  if v_mode = 'shadow' and a.sim_version is not null then
    perform private.enqueue_verification(a.id);
    if a.defender_id is null then
      perform private.verification_ready(a.id);
    end if;
  end if;

  -- #274: łup przenosi serwer w tej samej transakcji: atakujący zyskuje, a obrońca-gracz traci. Od #282 także
  -- łup z zamku-bota (bez obrońcy). Zmiana czeka w castle_loot_pending i wchodzi do `castles.data` przy
  -- najbliższym zapisie zamku każdego z nich (wyzwalacz castles_resources, po bilansie surowców). Ponowienie
  -- wraca wyżej (status 'finished'), więc łup liczy się raz.
  if v_sum > 0 then
    perform private.add_loot_pending(a.attacker_id,
      array[v_loot[1], v_loot[2], v_loot[3], v_loot[4]]::bigint[]);
  end if;
  if a.defender_id is not null and v_sum > 0 then
    perform private.add_loot_pending(a.defender_id,
      array[-v_loot[1], -v_loot[2], -v_loot[3], -v_loot[4]]::bigint[]);
  end if;

  -- SHIELD_PERCENT = 30, SHIELD_HOURS = 8, z Niezłomnym obrońcy 12 h (`private.defense_shield_hours`)
  if a.defender_id is not null and v_percent >= 30 then
    insert into public.shields as s (player_id, until)
    values (a.defender_id, now() + make_interval(hours => private.defense_shield_hours(a.defender_id)))
    on conflict (player_id) do update set until = greatest(s.until, excluded.until);
  end if;
  if a.defender_id is not null then
    select s.until into v_shield from public.shields s where s.player_id = a.defender_id;
  end if;

  return query select 'finished'::text, p_result, v_loot, v_shield;
end;
$$;
revoke all on function public.end_attack(uuid, uuid, jsonb, jsonb, jsonb) from public, anon, authenticated;
grant execute on function public.end_attack(uuid, uuid, jsonb, jsonb, jsonb) to service_role;

-- Łup z wyniku workera.
create or replace function private.attack_loot(a public.attacks, p_won boolean, p_percent bigint, p_survivors jsonb)
returns integer[]
language plpgsql
stable
set search_path = ''
as $$
declare
  v_loot bigint[] := array[0, 0, 0, 0];
  v_pct bigint := case when p_won then greatest(p_percent, 50) else 0 end;
  v_capacity bigint := 0;
  v_total bigint := 0;
  -- ochrona zapasów obrońcy w % (#609, #1086, ADR 0233), jak w end_attack
  v_guard integer := private.attack_protected_percent(a);
  v_stash bigint;
  v_squad jsonb;
  v_alive bigint;
  -- REPEAT_PERCENT = 50: zamek-bot zdobyty już wcześniej (BattleResult.compute_loot, BotRoster.is_beaten)
  v_repeat boolean := a.defender_id is null
    and coalesce((select p.bots_beaten from public.players p where p.id = a.attacker_id), 0) > a.bot_idx;
  -- Bank obrońcy (#1041, ADR 0148): gotowy Kantor na poziomie 13+ w kopii zamku z chwili startu, jak w end_attack
  v_bank boolean := a.defender_id is not null and jsonb_typeof(a.castle_snapshot) = 'object'
    and private.bank_percent(a.castle_snapshot) > 0;
begin
  for i in 0 .. 3 loop
    if a.defender_id is not null then
      v_stash := coalesce(private.json_int(a.castle_snapshot -> 'economy' -> 'amounts' -> i, 0, 10000000), 0);
    elsif i = 3 then
      -- skarbiec zamku-bota (BattleResult.stash): GOLD_BASE = 20, GOLD_STEP = 10
      v_stash := 20 + 10 * a.bot_idx;
    else
      -- STASH_BASE = 1000, STASH_STEP = 500
      v_stash := 1000 + 500 * a.bot_idx;
    end if;
    -- PROTECTED_PERCENT = 50 albo większa ochrona zapasów obrońcy (`private.attack_protected_percent`)
    v_loot[i + 1] := v_stash * (100 - v_guard) / 100 * 20 / 100 * v_pct / 100;
    if v_repeat then
      v_loot[i + 1] := v_loot[i + 1] * 50 / 100;
    end if;
    -- Bank obrońcy (#1041): BANK_GOLD_LOOT_PERCENT = 90 złota, przed perkami i doktryną atakującego (jak w end_attack)
    if i = 3 and v_bank then
      v_loot[i + 1] := v_loot[i + 1] * 90 / 100;
    end if;
    -- Łupieżca (#32) tylko przy ataku na gracza
    if a.defender_id is not null and a.attacker_ruler_perk in (1, 8, 14, 18) then
      v_loot[i + 1] := v_loot[i + 1] * 115 / 100;
    end if;
    -- Wódz (#872): jak w end_attack
    if a.defender_id is not null and a.attacker_ruler = 'wodz' then
      v_loot[i + 1] := v_loot[i + 1] * 90 / 100;
    end if;
    -- Kupiec (#39): jak w end_attack
    if a.defender_id is null and i = 3 and a.attacker_ruler_perk in (10, 16, 20) then
      v_loot[i + 1] := v_loot[i + 1] * 110 / 100;
    end if;
    -- Kupiecka (#107): jak w end_attack
    if a.attacker_doctrine = 2 and a.defender_id is not null then
      v_loot[i + 1] := v_loot[i + 1] * 115 / 100;
    elsif a.attacker_doctrine = 2 and i = 3 then
      v_loot[i + 1] := v_loot[i + 1] * 110 / 100;
    end if;
    v_total := v_total + v_loot[i + 1];
  end loop;
  -- #691 (ADR 0070): łup unoszą tylko oddziały, które weszły do bitwy (`fielded` z wyniku workera); rezerwa, która
  -- nie weszła, ma pełny stan w survivors (bez strat), ale nie dokłada capacity. Atak z falami bez `fielded` (wynik
  -- starszego packa) liczy najwyżej limit epoki oddziałów jak end_attack, a nie całą armię (review PR #722).
  if a.attacker_front is not null and private.json_int(a.verified_result -> 'fielded', 0, 2147483647) is null then
    v_capacity := private.attack_field_capacity(a, p_survivors);
  else
    for i in 0 .. least(jsonb_array_length(a.attacker_army),
        coalesce(private.json_int(a.verified_result -> 'fielded', 0, 2147483647),
          jsonb_array_length(a.attacker_army))) - 1 loop
      v_squad := a.attacker_army -> i;
      v_alive := least(greatest(coalesce(private.json_int(p_survivors -> i, 0, 2147483647), 0), 0),
        coalesce(private.json_int(v_squad -> 1, 0, 10), 0));
      v_capacity := v_capacity + v_alive * private.unit_carry(private.json_int(v_squad -> 0, 0, 1000)::integer);
    end loop;
  end if;
  if v_total > v_capacity then
    for i in 1 .. 4 loop
      v_loot[i] := v_loot[i] * v_capacity / v_total;
    end loop;
  end if;
  return v_loot::integer[];
end;
$$;
revoke all on function private.attack_loot(public.attacks, boolean, bigint, jsonb) from public, anon, authenticated;
