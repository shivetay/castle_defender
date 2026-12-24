-- Wojsko epoki VI (#794, ADR 0237): U11 Chirurgia polowa (wymaga U7), U12 Ordre de bataille (wymaga U9) i G17 Intendentura
-- (wymaga G14). Liczby TYMCZASOWE.
--
-- 1. Drzewko i koszt badań: trzy technologie epoki VI w `private.tech_tree` i `private.research_tech` (wzór ADR 0125, bez
--    złota). `castle_research_problem` odrzuca je w zamku niższej epoki (`research_age`) i bez wymaganego badania
--    (`research_locked`).
-- 2. U11: `private.wounded_percent` daje 50%. Liczy się najwyższy procent, bez sumowania z U2 i Szpitalem, a namiot medyka
--    dalej dodaje 15 punktów po wygranej (`attacks_army_losses` bez zmian).
-- 3. G17: `private.train_plan` liczy szkolenie w 70% czasu, razem z Wojewodą w 56%.
-- 4. U12: `private.attack_squad_limit` to limit oddziałów jednej fali: epoka i +1 po U12. Czytają go `begin_attack`
--    i `attacks_check_helpers`. Zakresy kolumn: limit do 9, a 1. fala do 13 wpisów (9 oddziałów i 4 pomocników).
--
-- Antycheat: klient nie podaje procentu rannych, limitu ani tempa. Serwer czyta badania z własnej kopii zamku atakującego,
-- a zapis zamku sprawdza koszt, czas, epokę i wymagania każdej technologii. Nowych danych o graczu nie ma.
-- Ataki już zaczęte mają limit zapisany w `attacker_squad_limit`, więc się nie zmieniają.
--
-- Każda funkcja to najnowsza wersja: drzewko z `*_powder_miner_pontoneer.sql`, ranni z `*_hospital_wounded.sql`,
-- `private.train_plan` z `*_barber_surgeon.sql`, atak z `*_squad_helpers.sql`. Liczb pilnuje `tests/test_age_six_army.gd`,
-- a reguł pgTAP `supabase/tests/database/age_six_army_test.sql`. Migrację wgrywa CI po merge'u, PRZED wydaniem klienta.
--
--   TECH_TREE = {"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A26": [4, ["A22"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A27": [4, ["A15"]], "A17": [4, ["A15"]], "A16": [4, ["A14"]], "A32": [4, ["A16"]], "A19": [5, ["A17"]], "A29": [5, ["A17"]], "A28": [5, ["A26"]], "A33": [5, ["A32"]], "A34": [5, ["A16"]], "A59": [5, ["U8"]], "A18": [5, ["A16"]], "A20": [5, ["A18"]], "A37": [5, ["A18"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "A65": [3, ["A62"]], "A66": [4, ["A65"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O31": [3, ["O28"]], "O32": [4, ["O31"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O16": [4, ["O12", "O14"]], "O17": [4, ["O14"]], "O18": [4, ["O15"]], "O19": [4, ["O16", "O17"]], "O20": [5, ["O19"]], "O21": [5, ["O17"]], "O22": [5, ["O19"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G7": [2, ["G5"]], "G8": [2, ["G5"]], "G9": [2, ["G7"]], "G10": [3, ["A12"]], "G11": [3, ["G8"]], "G12": [3, ["G4"]], "G33": [3, ["G32", "G12"]], "G13": [4, ["G10", "G23"]], "G14": [4, ["G9"]], "G15": [4, ["G33", "G13", "G7"]], "G16": [5, ["G11"]], "G17": [5, ["G14"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "G34": [3, ["G27"]], "G35": [4, ["G34"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U4": [1, ["U1"]], "U5": [2, ["U3"]], "U6": [2, ["U4"]], "U10": [2, ["U6"]], "U13": [2, ["U2", "U3"]], "U7": [2, ["U2", "U13"]], "U8": [3, ["U5"]], "U9": [4, ["U8"]], "U11": [5, ["U7"]], "U12": [5, ["U9"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "U17": [3, ["U16"]], "U18": [4, ["U17"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S4": [1, ["S2"]], "S6": [2, ["S4"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]]}

-- ---- drzewko i koszt badań ----

create or replace function private.tech_tree()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A26": [4, ["A22"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A27": [4, ["A15"]], "A17": [4, ["A15"]], "A16": [4, ["A14"]], "A32": [4, ["A16"]], "A19": [5, ["A17"]], "A29": [5, ["A17"]], "A28": [5, ["A26"]], "A33": [5, ["A32"]], "A34": [5, ["A16"]], "A59": [5, ["U8"]], "A18": [5, ["A16"]], "A20": [5, ["A18"]], "A37": [5, ["A18"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "A65": [3, ["A62"]], "A66": [4, ["A65"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O31": [3, ["O28"]], "O32": [4, ["O31"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O16": [4, ["O12", "O14"]], "O17": [4, ["O14"]], "O18": [4, ["O15"]], "O19": [4, ["O16", "O17"]], "O20": [5, ["O19"]], "O21": [5, ["O17"]], "O22": [5, ["O19"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G7": [2, ["G5"]], "G8": [2, ["G5"]], "G9": [2, ["G7"]], "G10": [3, ["A12"]], "G11": [3, ["G8"]], "G12": [3, ["G4"]], "G33": [3, ["G32", "G12"]], "G13": [4, ["G10", "G23"]], "G14": [4, ["G9"]], "G15": [4, ["G33", "G13", "G7"]], "G16": [5, ["G11"]], "G17": [5, ["G14"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "G34": [3, ["G27"]], "G35": [4, ["G34"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U4": [1, ["U1"]], "U5": [2, ["U3"]], "U6": [2, ["U4"]], "U10": [2, ["U6"]], "U13": [2, ["U2", "U3"]], "U7": [2, ["U2", "U13"]], "U8": [3, ["U5"]], "U9": [4, ["U8"]], "U11": [5, ["U7"]], "U12": [5, ["U9"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "U17": [3, ["U16"]], "U18": [4, ["U17"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S4": [1, ["S2"]], "S6": [2, ["S4"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]]}'::jsonb
$$;
revoke all on function private.tech_tree() from public, anon, authenticated;
grant execute on function private.tech_tree() to service_role;

create or replace function private.research_tech()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [100, 50, 50, 0, 60000], "A2": [100, 50, 50, 0, 60000], "A3": [160, 50, 140, 0, 126000], "A4": [125, 40, 110, 0, 93000], "A7": [310, 100, 275, 0, 252000], "A21": [195, 65, 175, 0, 159000], "A38": [160, 50, 140, 0, 126000], "A39": [90, 30, 80, 0, 60000], "A40": [125, 40, 110, 0, 93000], "A41": [160, 50, 140, 0, 126000], "A42": [125, 40, 110, 0, 93000], "A43": [160, 50, 140, 0, 126000], "A44": [195, 65, 175, 0, 159000], "A45": [195, 65, 175, 0, 159000], "A35": [125, 40, 110, 0, 93000], "A5": [605, 200, 540, 0, 3060000], "A6": [565, 185, 500, 0, 2790000], "A22": [725, 240, 645, 0, 3870000], "A46": [685, 225, 610, 0, 3600000], "A47": [565, 185, 500, 0, 2790000], "A36": [605, 200, 540, 0, 3060000], "A64": [725, 240, 645, 0, 3870000], "A48": [3725, 1240, 3310, 0, 20160000], "A49": [3885, 1295, 3455, 0, 21240000], "A50": [3885, 1295, 3455, 0, 21240000], "A51": [4695, 1565, 4175, 0, 26640000], "A8": [4050, 1350, 3600, 0, 22320000], "A23": [4210, 1400, 3740, 0, 23400000], "A11": [2915, 970, 2590, 0, 15480000], "A9": [2430, 810, 2160, 0, 12240000], "A12": [4615, 1535, 4100, 10, 24264000], "A10": [2590, 860, 2300, 0, 13320000], "A30": [2430, 810, 2160, 0, 12240000], "A24": [13605, 4535, 12095, 0, 37440000], "A52": [11660, 3885, 10365, 0, 30960000], "A53": [14900, 4965, 13245, 0, 41760000], "A54": [12960, 4320, 11520, 0, 35280000], "A55": [14255, 4750, 12670, 0, 39600000], "A13": [11015, 3670, 9790, 0, 28800000], "A14": [13605, 4535, 12095, 0, 36720000], "A25": [11015, 3670, 9790, 0, 28800000], "A56": [59615, 19870, 52990, 0, 52200000], "A57": [59615, 19870, 52990, 0, 52200000], "A26": [49245, 16415, 43775, 0, 41400000], "A15": [46655, 15550, 41470, 0, 38700000], "A58": [57020, 19005, 50685, 0, 48600000], "A27": [57020, 19005, 50685, 0, 48600000], "A17": [57020, 19005, 50685, 0, 48600000], "A16": [49245, 16415, 43775, 0, 41400000], "A32": [59615, 19870, 52990, 0, 51300000], "A19": [207360, 69120, 184320, 0, 52920000], "A29": [207360, 69120, 184320, 0, 52920000], "A28": [207360, 69120, 184320, 0, 52920000], "A33": [217725, 72575, 193535, 0, 56160000], "A34": [207360, 69120, 184320, 0, 52920000], "A59": [176255, 58750, 156670, 0, 43200000], "A18": [207360, 69120, 184320, 0, 52920000], "A20": [248830, 82940, 221180, 0, 64800000], "A37": [248830, 82940, 221180, 0, 64800000], "A60": [90, 30, 80, 0, 60000], "A61": [565, 185, 500, 0, 2790000], "A62": [2430, 810, 2160, 0, 12240000], "A63": [3725, 1240, 3310, 0, 20160000], "A65": [10365, 3455, 9215, 0, 26640000], "A66": [44060, 14685, 39165, 0, 36000000], "O1": [90, 150, 60, 0, 90000], "O2": [60, 100, 40, 0, 60000], "O3": [80, 140, 55, 0, 93000], "O25": [100, 50, 50, 0, 60000], "O23": [60, 100, 40, 0, 60000], "O24": [375, 630, 250, 0, 2790000], "O28": [1620, 2700, 1080, 0, 12240000], "O29": [2480, 4140, 1655, 0, 20160000], "O31": [6910, 11520, 4605, 0, 26640000], "O32": [29375, 48960, 19580, 0, 36000000], "O4": [405, 675, 270, 0, 3060000], "O5": [375, 630, 250, 0, 2790000], "O30": [375, 630, 250, 0, 2790000], "O6": [1725, 2880, 1150, 0, 13320000], "O7": [2160, 3600, 1440, 0, 17280000], "O8": [2160, 3600, 1440, 0, 17280000], "O9": [2375, 3960, 1580, 0, 19440000], "O10": [2375, 3960, 1580, 0, 19440000], "O26": [2160, 3600, 1440, 0, 17280000], "O27": [2590, 4320, 1725, 0, 21240000], "O11": [7340, 12240, 4895, 0, 28800000], "O12": [7775, 12960, 5180, 0, 30960000], "O13": [9070, 15120, 6045, 0, 36720000], "O14": [16200, 27000, 10800, 15, 66960000], "O15": [34560, 57600, 23040, 0, 44100000], "O16": [39740, 66240, 26495, 0, 52200000], "O17": [34560, 57600, 23040, 0, 44100000], "O18": [41470, 69120, 27645, 0, 54000000], "O19": [67390, 112320, 44925, 20, 89100000], "O20": [158975, 264960, 105980, 0, 62640000], "O21": [145150, 241920, 96765, 0, 56160000], "O22": [158975, 264960, 105980, 0, 62640000], "G1": [100, 50, 50, 0, 90000], "G2": [100, 50, 50, 0, 60000], "G18": [100, 50, 50, 0, 60000], "G19": [140, 70, 70, 0, 93000], "G20": [140, 70, 70, 0, 93000], "G21": [100, 50, 50, 0, 60000], "G24": [140, 70, 70, 0, 93000], "G4": [140, 70, 70, 0, 93000], "G28": [100, 50, 50, 0, 60000], "G30": [270, 135, 135, 0, 189000], "G5": [630, 315, 315, 0, 2790000], "G6": [1010, 505, 505, 5, 4590000], "G29": [675, 335, 335, 0, 3060000], "G31": [1350, 675, 675, 5, 6480000], "G22": [2520, 1260, 1260, 0, 11160000], "G23": [3420, 1710, 1710, 0, 16200000], "G32": [7020, 3510, 3510, 10, 35064000], "G7": [2700, 1350, 1350, 0, 12240000], "G8": [2700, 1350, 1350, 0, 12240000], "G9": [3420, 1710, 1710, 0, 16200000], "G10": [12240, 6120, 6120, 0, 28800000], "G11": [11520, 5760, 5760, 0, 26640000], "G12": [10800, 5400, 5400, 0, 24480000], "G33": [27000, 13500, 13500, 15, 67968000], "G13": [63360, 31680, 31680, 0, 49500000], "G14": [48960, 24480, 24480, 0, 36000000], "G15": [112320, 56160, 56160, 20, 89100000], "G16": [195840, 97920, 97920, 0, 43200000], "G17": [207360, 103680, 103680, 0, 46440000], "G25": [100, 50, 50, 0, 60000], "G26": [630, 315, 315, 0, 2790000], "G27": [2700, 1350, 1350, 0, 12240000], "G34": [11520, 5760, 5760, 0, 26640000], "G35": [48960, 24480, 24480, 0, 36000000], "U1": [40, 30, 130, 0, 60000], "U2": [40, 30, 130, 0, 60000], "U3": [250, 185, 815, 0, 2790000], "U4": [250, 185, 815, 0, 2790000], "U5": [1080, 810, 3510, 0, 12240000], "U6": [3240, 2430, 10530, 0, 36720000], "U10": [4100, 3075, 13335, 0, 48600000], "U13": [1150, 860, 3740, 0, 13320000], "U7": [1440, 1080, 4680, 0, 17280000], "U8": [4605, 3455, 14975, 0, 26640000], "U9": [19580, 14685, 63645, 0, 36000000], "U11": [82940, 62205, 269565, 0, 46440000], "U12": [82940, 62205, 269565, 0, 46440000], "U14": [40, 30, 130, 0, 60000], "U15": [250, 185, 815, 0, 2790000], "U16": [1080, 810, 3510, 0, 12240000], "U17": [4605, 3455, 14975, 0, 26640000], "U18": [19580, 14685, 63645, 0, 36000000], "S1": [50, 30, 120, 0, 60000], "S2": [50, 30, 120, 0, 60000], "S3": [315, 185, 755, 0, 2790000], "S4": [315, 185, 755, 0, 2790000], "S6": [1350, 810, 3240, 0, 12240000], "S5": [1350, 810, 3240, 0, 12240000], "S14": [5130, 3075, 12310, 0, 48600000]}'::jsonb
$$;
revoke all on function private.research_tech() from public, anon, authenticated;

-- ---- U11: ranni ----

create or replace function private.wounded_percent(p_castle jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select greatest(
    coalesce((
      select max(w.pct)
      from (values ('U2', 10), ('U11', 50)) as w(code, pct)
      where w.code = any (coalesce(private.research_codes(p_castle), '{}'::text[]))), 0),
    coalesce((
      select max(case when b.kind = 63 and b.level >= 16 then 30 else 0 end)
      from private.castle_buildings(p_castle) b), 0))::integer;
$$;
revoke all on function private.wounded_percent(jsonb) from public, anon, authenticated;
grant execute on function private.wounded_percent(jsonb) to service_role;

-- ---- G17: szkolenie ----

create or replace function private.train_plan(p_old jsonb, p_new jsonb)
returns table(kind bigint, need_ms numeric, head_ms numeric, missing boolean)
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_rules jsonb := private.unit_rules();
  v_old bigint[] := private.army_owned(p_old);
  v_new bigint[] := private.army_owned(p_new);
  v_n bigint;
  v_best bigint;
  v_head numeric;
  v_min bigint;
  k bigint;
  -- budynki obu zapisów (id, rodzaj, poziom) i pierwsze zlecenie szkolenia w każdym budynku nowego zapisu
  v_new_id bigint[];
  v_new_kind bigint[];
  v_new_level bigint[];
  v_old_kind bigint[];
  v_old_level bigint[];
  v_order_bid bigint[];
  v_order_unit bigint[];
  -- Wojewoda (#872): WOJEWODA_TRAIN_PERCENT = 80 czasu szkolenia jednostek (Rulers.train_ms)
  -- i Intendentura (#794): SUPPLY_TRAIN_PERCENT = 70 (RecruitmentConfig.supplied_ms); razem 56
  v_pct integer := case when private.castle_ruler(p_new) = 'wojewoda' then 80 else 100 end
    * case when private.tech_done(p_new, 'G17') then 70 else 100 end / 100;
begin
  select coalesce(array_agg(b.id), '{}'), coalesce(array_agg(b.kind), '{}'), coalesce(array_agg(b.level), '{}')
    into v_new_id, v_new_kind, v_new_level
  from private.castle_levels(p_new) b;
  select coalesce(array_agg(b.kind), '{}'), coalesce(array_agg(b.level), '{}')
    into v_old_kind, v_old_level
  from private.castle_levels(p_old) b;
  select coalesce(array_agg(f.bid), '{}'), coalesce(array_agg(f.unit), '{}') into v_order_bid, v_order_unit
  from (
    select distinct on (o.bid) o.bid, o.unit
    from (
      select private.json_int(x.e -> 'building_id', 1, 2147483647) as bid,
        private.json_int(x.e -> 'unit', 0, private.unit_count() - 1) as unit, x.ord
      from jsonb_array_elements(case when jsonb_typeof(p_new -> 'recruitment' -> 'orders') = 'array'
          then p_new -> 'recruitment' -> 'orders' else '[]' end) with ordinality as x(e, ord)
      where jsonb_typeof(x.e) = 'object'
    ) o
    where o.bid is not null
    order by o.bid, o.ord
  ) f
  where f.unit is not null;

  for k in select distinct (r ->> 2)::bigint from jsonb_array_elements(v_rules) r order by 1 loop
    -- najniższy poziom budynku, który szkoli (UnitTypes.MIN_BUILDING_LEVEL): Cyrulika szkoli Kaplica (CHAPEL = 42 od 6, #470)
    v_min := case when k = 42 then 6 else 1 end;
    select greatest(
        (select count(*) from unnest(v_new_kind, v_new_level) b(kind, level) where b.kind = k and b.level >= v_min),
        (select count(*) from unnest(v_old_kind, v_old_level) b(kind, level) where b.kind = k and b.level >= v_min)),
      coalesce((select max(b.level) from (select * from unnest(v_new_kind, v_new_level)
          union all select * from unnest(v_old_kind, v_old_level)) b(kind, level) where b.kind = k), 1)
    into v_n, v_best;
    need_ms := 0;
    missing := false;
    for i in 0 .. private.unit_count() - 1 loop
      if (v_rules -> i ->> 2)::bigint = k and v_new[i + 1] > v_old[i + 1] then
        missing := missing or v_n = 0;
        need_ms := need_ms + (v_new[i + 1] - v_old[i + 1]) * private.train_ms(i, v_best);
      end if;
    end loop;
    select coalesce(sum(private.train_ms(f.unit::integer, v_best)), 0) into v_head
    from unnest(v_order_bid, v_order_unit) f(bid, unit)
    join unnest(v_new_id, v_new_kind, v_new_level) b(id, kind, level) on b.id = f.bid and b.kind = k and b.level >= v_min
    where (v_rules -> f.unit::integer ->> 2)::bigint = k;
    if v_n > 0 then
      need_ms := need_ms * v_pct / 100 / v_n;
      head_ms := v_head * v_pct / 100 / v_n;
    else
      head_ms := 0;
    end if;
    kind := k;
    return next;
  end loop;
end;
$$;
revoke all on function private.train_plan(jsonb, jsonb) from public, anon, authenticated;

-- ---- U12: limit oddziałów fali ----

-- AttackPlan.max_squads: MAX_SQUADS_BY_AGE = [5, 6, 7, 8, 8, 8] i SQUADS_TECH_BONUS = 1 po U12 z zamku `p_castle`.
create function private.attack_squad_limit(p_age integer, p_castle jsonb)
returns smallint
language sql
immutable
set search_path = ''
as $$
  select ((array[5, 6, 7, 8, 8, 8])[least(greatest(coalesce(p_age, 0), 0), 5) + 1]
    + case when private.tech_done(p_castle, 'U12') then 1 else 0 end)::smallint
$$;
comment on function private.attack_squad_limit(integer, jsonb) is
  'Limit oddziałów jednej fali ataku (#794): epoka gracza i +1 po Ordre de bataille (U12) z kopii zamku na serwerze.';
revoke all on function private.attack_squad_limit(integer, jsonb) from public, anon, authenticated;
grant execute on function private.attack_squad_limit(integer, jsonb) to service_role;

alter table public.attacks
  drop constraint attacks_attacker_front_check,
  drop constraint attacks_attacker_squad_limit_check,
  add constraint attacks_attacker_front_check check (attacker_front between 1 and 13),
  add constraint attacks_attacker_squad_limit_check check (attacker_squad_limit between 1 and 9);

create or replace function public.begin_attack(p_attacker uuid, p_defender uuid, p_bot smallint, p_army jsonb,
  p_battle_seed bigint, p_front smallint default null, p_revenge uuid default null,
  p_waves smallint[] default null, p_tent boolean default false)
returns table (
  attack_id uuid,
  map_seed bigint,
  battle_seed bigint,
  castle jsonb,
  defense jsonb,
  front smallint,
  squad_limit smallint,
  waves smallint[]
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_age smallint;
  v_beaten smallint;
  v_bot_age smallint;
  v_own jsonb;
  d_age smallint;
  v_seed bigint;
  v_castle jsonb;
  v_defense jsonb;
  v_id uuid;
  e jsonb;
  u bigint;
  n bigint;
  want integer[];
  have integer[];
  v_units integer;
  v_upkeep integer;
  v_garrison bigint[];
  v_paid integer;
  d_paid integer;
  v_limit smallint;
  v_squads integer;
begin
  if p_attacker is null or (p_defender is null) = (p_bot is null) then
    raise exception 'bad_target' using errcode = 'P0001';
  end if;
  if p_defender = p_attacker then
    raise exception 'self_attack' using errcode = 'P0001';
  end if;
  -- #41 (ADR 0105): Odwet tylko na gracza
  if p_revenge is not null and p_defender is null then
    raise exception 'bad_target' using errcode = 'P0001';
  end if;
  if p_battle_seed is null or p_battle_seed < 0 or p_battle_seed > 2147483647 then
    raise exception 'bad_seed' using errcode = 'P0001';
  end if;

  -- blokada wierszy graczy w stałej kolejności: równoległe starty tego samego atakującego albo na
  -- tego samego obrońcę idą po kolei, a wzajemny atak dwóch graczy się nie zakleszczy
  perform 1 from public.players p
  where p.id = p_attacker or p.id = p_defender
  order by p.id
  for update;

  select p.age, p.bots_beaten into v_age, v_beaten from public.players p where p.id = p_attacker;
  if not found then
    raise exception 'attacker_not_found' using errcode = 'P0001';
  end if;
  -- #41 (ADR 0105): Odwet na napastnika z ataku p_revenge; po blokadzie wiersza atakującego, więc dwa równoległe
  -- starty Odwetu tego samego gracza nie przejdą obok limitu raz na 24 h
  if p_revenge is not null and private.revenge_target(p_attacker, p_revenge) is distinct from p_defender then
    raise exception 'bad_target' using errcode = 'P0001';
  end if;
  select c.data, c.ruler_perk_paid into v_own, v_paid from public.castles c where c.player_id = p_attacker;
  if not found then
    raise exception 'attacker_no_castle' using errcode = 'P0001';
  end if;
  -- #274: zamek z surowcami spoza limitów (zapis sprzed tej migracji) nie wchodzi do PvP. Nic nie przycinamy:
  -- gracz poprawia zamek zwykłym zapisem z gry, który przechodzi przez wyzwalacz castles_resources.
  if private.castle_resources_problem(p_attacker, v_own, v_paid) is not null then
    raise exception 'castle_invalid' using errcode = 'P0001';
  end if;

  -- limit sprawdzany przed zapisem; START_LIMIT = 10
  if (select count(*) from public.attacks a
      where a.attacker_id = p_attacker and a.started_at > now() - interval '10 minutes') >= 10 then
    raise exception 'rate_limited' using errcode = 'P0001';
  end if;

  -- armia: [[rodzaj, liczba], ...] w kolejności wejścia; limit oddziałów fali z epoki i U12 (#794), SQUAD_SIZE = 10.
  -- #691 (ADR 0070): z samym `p_front` armia ma najwyżej 2 fale, 1. fala to `p_front` pierwszych oddziałów
  -- (1..limit epoki), a 2. fala reszta (do limitu epoki). Bez `p_front` (starszy klient) cała armia w limicie epoki.
  -- #1147 (ADR 0172): przy 3 i ATTACK_WAVES = 4 falach `p_waves` to liczby oddziałów w falach: każda 1..limit epoki,
  -- pierwsza równa `p_front`, a razem cała armia.
  if p_army is null or jsonb_typeof(p_army) <> 'array' then
    raise exception 'bad_army' using errcode = 'P0001';
  end if;
  v_limit := private.attack_squad_limit(v_age, v_own);
  v_squads := jsonb_array_length(p_army);
  -- #1343 (ADR 0234): w każdej fali do limitu epoki dochodzi najwyżej 4 pomocników (MAX_WAVE_HELPERS), każdy zaraz za
  -- swoim oddziałem; dokładnie sprawdza to niżej private.army_layout_ok
  if v_squads < 1 or (p_front is null and v_squads > v_limit + 4)
      or (p_front is not null and (p_front < 1 or p_front > v_limit + 4 or p_front > v_squads
        or (p_waves is null and v_squads - p_front > v_limit + 4))) then
    raise exception 'bad_army' using errcode = 'P0001';
  end if;
  if p_waves is not null and (p_front is null or array_ndims(p_waves) is distinct from 1
      or array_length(p_waves, 1) not between 3 and 4 or p_waves[1] is distinct from p_front
      or exists (select 1 from unnest(p_waves) as w(size) where w.size is null or w.size < 1 or w.size > v_limit + 4)
      or (select sum(w.size) from unnest(p_waves) as w(size)) is distinct from v_squads::bigint) then
    raise exception 'bad_army' using errcode = 'P0001';
  end if;
  -- wersji symulacji jeszcze nie ma, więc przechodzi układ nowy albo starszej gry; właściwy sprawdza attacks_check_helpers
  if not private.army_layout_ok(p_army, private.army_wave_sizes(v_squads, p_front, p_waves), v_limit, null) then
    raise exception 'bad_army' using errcode = 'P0001';
  end if;
  want := array_fill(0, array[private.unit_count()]);
  have := array_fill(0, array[private.unit_count()]);
  for e in select x.value from jsonb_array_elements(p_army) as x loop
    if jsonb_typeof(e) <> 'array' or jsonb_array_length(e) <> 2 then
      raise exception 'bad_army' using errcode = 'P0001';
    end if;
    u := private.json_int(e -> 0, 0, private.unit_count() - 1);
    n := private.json_int(e -> 1, 1, 10);
    -- #642: namiot medyka (MEDIC_TENT = 51) nie wchodzi do armii, jedzie przez `p_tent`
    if u is null or n is null or u = 51 then
      raise exception 'bad_army' using errcode = 'P0001';
    end if;
    want[u + 1] := want[u + 1] + n;
  end loop;
  -- #81: garnizon Dworu nie idzie do ataku. Oddziały z zadaniem obrony GARRISON = 6 w zapisie zamku
  -- (`defense.orders` = [[id oddziału, zadanie, x, y, trasa], ...], DefensePlan.to_dict) nie liczą się
  -- do wojska, którym atakujący może zaatakować. Zły wpis to brak garnizonu (jak w DefensePlan.from_dict).
  select coalesce(array_agg(private.json_int(o.value -> 0, 1, 2147483647)), '{}'::bigint[]) into v_garrison
  from jsonb_array_elements(
      case when jsonb_typeof(v_own -> 'defense' -> 'orders') = 'array'
        then v_own -> 'defense' -> 'orders' else '[]'::jsonb end) as o
  -- `case`, bo `and` w SQL nie gwarantuje kolejności, a jsonb_array_length na skalarze rzuca błąd
  where case when jsonb_typeof(o.value) <> 'array' then false
      when jsonb_array_length(o.value) < 4 then false
      else private.json_int(o.value -> 1, 0, 100) = 6
        and private.json_int(o.value -> 0, 1, 2147483647) is not null end;
  -- oddziały w zapisie zamku: [id, rodzaj, liczba]; złe wpisy się nie liczą, garnizon też nie
  for e in select x.value from jsonb_array_elements(
      case when jsonb_typeof(v_own -> 'recruitment' -> 'squads') = 'array'
        then v_own -> 'recruitment' -> 'squads' else '[]'::jsonb end) as x loop
    if jsonb_typeof(e) = 'array' and jsonb_array_length(e) >= 3
        and coalesce(private.json_int(e -> 0, 1, 2147483647) <> all (v_garrison), true) then
      u := private.json_int(e -> 1, 0, private.unit_count() - 1);
      n := private.json_int(e -> 2, 0, 10);
      if u is not null and n is not null then
        have[u + 1] := have[u + 1] + n;
      end if;
    end if;
  end loop;
  for i in 1 .. private.unit_count() loop
    if want[i] > have[i] then
      raise exception 'army_not_owned' using errcode = 'P0001';
    end if;
  end loop;

  -- #249: limit miejsc i utrzymania z kopii zamku atakującego na serwerze (#691: suma wszystkich fal) (Recruitment.army_limit,
  -- Recruitment.upkeep_limit). Liczy się armia z żądania, nie cały zamek: po rozbiórce Koszar albo
  -- Rybaka zamek może chwilowo mieć więcej wojska, niż utrzyma, a do ataku idzie tylko tyle, ile się mieści.
  v_units := 0;
  v_upkeep := 0;
  for i in 1 .. private.unit_count() loop
    v_units := v_units + want[i];
    v_upkeep := v_upkeep + want[i] * private.unit_upkeep(i - 1);
  end loop;
  if v_units > private.army_limit(v_own) then
    raise exception 'army_over_limit' using errcode = 'P0001';
  end if;
  if v_upkeep > private.food_production(v_own) then
    raise exception 'army_over_upkeep' using errcode = 'P0001';
  end if;

  -- wygasłe ataki w toku zwalniają cele (ATTACK_TIMEOUT = 10 minut), a nowy start atakującego
  -- porzuca jego poprzedni atak
  update public.attacks a set status = 'abandoned'
  where a.status = 'started'
    and (a.started_at < now() - interval '10 minutes' or a.attacker_id = p_attacker);

  if p_bot is not null then
    -- #386: zamki-boty po kolei (BotRoster.is_unlocked); postęp tylko z serwera (ADR 0015)
    -- #608 (ADR 0082): i nie z epoki wyższej niż gracza (BotRoster.last_visible), także przez API
    select b.map_seed, b.age into v_seed, v_bot_age from public.bot_castles b where b.idx = p_bot;
    if p_bot > v_beaten or v_bot_age > v_age then
      raise exception 'bot_locked' using errcode = 'P0001';
    end if;
    if v_seed is null then
      raise exception 'target_not_found' using errcode = 'P0001';
    end if;
  else
    select p.age into d_age from public.players p where p.id = p_defender;
    select c.map_seed, c.data, c.ruler_perk_paid into v_seed, v_castle, d_paid from public.castles c
    where c.player_id = p_defender
      and char_length(coalesce(c.data -> 'profile' ->> 'castle_name', '')) > 0;
    if d_age is null or v_seed is null then
      raise exception 'target_not_found' using errcode = 'P0001';
    end if;
    -- #274: obrońca z nierealnym zapisem nie jest celem, a kopia zamku do bitwy ma już łup z wcześniejszych
    -- ataków, którego telefon obrońcy jeszcze nie scalił (castle_loot_pending): nie da się złupić dwa razy
    -- tych samych zapasów
    if private.castle_resources_problem(p_defender, v_castle, d_paid) is not null then
      raise exception 'target_not_found' using errcode = 'P0001';
    end if;
    v_castle := private.castle_with_pending(p_defender, v_castle);
    -- #41 (ADR 0105): Odwet omija tarczę i zasięg Elo, ale nie epokę; złota nie daje, więc kopia zamku do bitwy
    -- ma 0 złota (łup liczony z kopii w end_attack, attack_loot i na telefonie daje wtedy 0 złota)
    if p_revenge is null
        and exists (select 1 from public.shields s where s.player_id = p_defender and s.until > now()) then
      raise exception 'target_shielded' using errcode = 'P0001';
    end if;
    -- #383: tylko ta sama epoka (ADR 0010)
    -- #1185 (ADR 0181): cel nie za słaby i w zasięgu doboru (private.match_open), ta sama reguła co w match_targets
    if d_age <> v_age or (p_revenge is null and not private.match_open(p_attacker, p_defender)) then
      raise exception 'target_out_of_range' using errcode = 'P0001';
    end if;
    if p_revenge is not null and jsonb_typeof(v_castle -> 'economy' -> 'amounts') = 'array'
        and jsonb_array_length(v_castle -> 'economy' -> 'amounts') >= 4 then
      v_castle := jsonb_set(v_castle, '{economy,amounts,3}', '0'::jsonb);
    end if;
    if exists (select 1 from public.attacks a
        where a.attacker_id = p_attacker and a.defender_id = p_defender
          and a.started_at > now() - interval '24 hours') then
      raise exception 'target_recent' using errcode = 'P0001';
    end if;
    -- #284: atak w weryfikacji (enforce) blokuje cel jak atak w toku, aż wejdą jego skutki
    if exists (select 1 from public.attacks a where a.defender_id = p_defender
        and (a.status = 'started' or (a.verification = 'pending' and a.outcome_applied_at is null))) then
      raise exception 'target_busy' using errcode = 'P0001';
    end if;
    select coalesce((select d.data from public.defense_layouts d where d.player_id = p_defender),
      '{}'::jsonb) into v_defense;
    -- #421 (ADR 0020): do ataku tylko obrona taka jak w zamku i w regułach kształtu; bez cichej podmiany
    if v_defense is distinct from coalesce(v_castle -> 'defense', '{}'::jsonb)
        or private.defense_problem(v_castle) is not null then
      raise exception 'defense_invalid' using errcode = 'P0001';
    end if;
  end if;

  -- #691: fale ataku zostają przy ataku (bitwa, powtórka i worker liczą z nich rezerwy)
  insert into public.attacks (attacker_id, defender_id, bot_idx, map_seed, battle_seed, attacker_army,
    defense_snapshot, castle_snapshot, attacker_front, attacker_squad_limit, revenge_of,
    attacker_waves, attacker_tent)
  values (p_attacker, p_defender, p_bot, v_seed, p_battle_seed, p_army, v_defense, v_castle, p_front,
    case when p_front is not null then v_limit end, p_revenge, p_waves,
    -- #642: wolny namiot w zamku sprawdza i zapisuje wyzwalacz attacks_attacker_tent
    coalesce(p_tent, false))
  returning id into v_id;

  return query select v_id, v_seed, p_battle_seed, v_castle, v_defense, p_front,
    case when p_front is not null then v_limit end, p_waves;
end;
$$;
comment on function public.begin_attack(uuid, uuid, smallint, jsonb, bigint, smallint, uuid, smallint[], boolean) is
  'Start ataku (#25, #249, #81, #274, #383, #386, #691, #608, #811, #41): zamek-bot tylko odblokowany (bot_idx <= players.bots_beaten) i nie z epoki wyższej niż atakujący (ADR 0082), cel-gracz z tej samej epoki i w zasięgu doboru (private.match_open: co najmniej 10% siły atakującego, Elo ±100, a gdy takich celów jest mniej niż 3, do trzeciego o najbliższej sile, jak match_targets, ADR 0181), limit 10 startów na 10 minut, zamek atakującego i obrońcy w limitach surowców (#274), obrona celu równa obronie z zamku (#421), armia z zamku atakującego bez garnizonu Dworu w limicie miejsc i utrzymania żywności, w limicie oddziałów z private.attack_squad_limit (epoka i Ordre de bataille U12, #794) albo w dwóch falach po ten limit (p_front, #691), a z p_waves w 3 albo 4 (#1147), pomocnicy poza limitem oddziałów, najwyżej 4 na falę (w tym 2 Doboszów) i każdy zaraz za swoim oddziałem (#1091, #1343), cel bez tarczy (Odwet p_revenge: mimo tarczy i Elo, kopia zamku z 0 złota, #41), bez innego ataku w toku i bez ataku w weryfikacji (#284); zwraca seedy, kopię zamku z czekającym łupem, obronę i fale. Z p_tent z atakiem jedzie wolny namiot medyka z zamku (#642). Tylko dla service_role (Edge Function start_attack).';
revoke all on function public.begin_attack(uuid, uuid, smallint, jsonb, bigint, smallint, uuid, smallint[], boolean)
  from public, anon, authenticated;
grant execute on function public.begin_attack(uuid, uuid, smallint, jsonb, bigint, smallint, uuid, smallint[], boolean)
  to service_role;

create or replace function private.attacks_check_helpers()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_age integer;
  v_castle jsonb;
begin
  if (new.sim_version is null and tg_op = 'INSERT') or jsonb_typeof(new.attacker_army) <> 'array' or not exists (
      select 1 from jsonb_array_elements(new.attacker_army) as x
      where jsonb_typeof(x.value) = 'array' and private.json_int(x.value -> 0, 0, 1000) = any (private.helper_units())) then
    return new;
  end if;
  select p.age, c.data into v_age, v_castle from public.players p
  left join public.castles c on c.player_id = p.id where p.id = new.attacker_id;
  if not private.army_layout_ok(new.attacker_army,
      private.army_wave_sizes(jsonb_array_length(new.attacker_army), new.attacker_front, new.attacker_waves),
      coalesce(new.attacker_squad_limit, private.attack_squad_limit(v_age, v_castle)),
      coalesce(new.sim_version, 0)) then
    raise exception 'bad_army' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
revoke all on function private.attacks_check_helpers() from public, anon, authenticated, service_role;
