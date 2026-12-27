-- Technologie z poziomem na epokę (ADR 0244): O33 Sztuka pułapek (+4 do limitu pułapek na poziom) i G36 Organizacja
-- pracy (-1% czasu budowy i badań na poziom). Liczby są TYMCZASOWE i takie same jak w grze (tests/test_age_leveled_techs.gd).
--
-- 1. Drzewko i koszt poziomu 1: O33 i G36 (epoka I, bez wymagań) w `private.tech_tree` i `private.research_tech`.
--    TECH_TREE = {"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A26": [4, ["A22"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A27": [4, ["A15"]], "A17": [4, ["A15"]], "A16": [4, ["A14"]], "A32": [4, ["A16"]], "A19": [5, ["A17"]], "A29": [5, ["A17"]], "A28": [5, ["A26"]], "A33": [5, ["A32"]], "A34": [5, ["A16"]], "A59": [5, ["U8"]], "A18": [5, ["A16"]], "A20": [5, ["A18"]], "A37": [5, ["A18"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "A65": [3, ["A62"]], "A66": [4, ["A65"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O33": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O31": [3, ["O28"]], "O32": [4, ["O31"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O16": [4, ["O12", "O14"]], "O17": [4, ["O14"]], "O18": [4, ["O15"]], "O19": [4, ["O16", "O17"]], "O20": [5, ["O19"]], "O21": [5, ["O17"]], "O22": [5, ["O19"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G36": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G7": [2, ["G5"]], "G8": [2, ["G5"]], "G9": [2, ["G7"]], "G10": [3, ["A12"]], "G11": [3, ["G8"]], "G12": [3, ["G4"]], "G33": [3, ["G32", "G12"]], "G13": [4, ["G10", "G23"]], "G14": [4, ["G9"]], "G15": [4, ["G33", "G13", "G7"]], "G16": [5, ["G11"]], "G17": [5, ["G14"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "G34": [3, ["G27"]], "G35": [4, ["G34"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U4": [1, ["U1"]], "U5": [2, ["U3"]], "U6": [2, ["U4"]], "U10": [2, ["U6"]], "U13": [2, ["U2", "U3"]], "U7": [2, ["U2", "U13"]], "U8": [3, ["U5"]], "U9": [4, ["U8"]], "U11": [5, ["U7"]], "U12": [5, ["U9"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "U17": [3, ["U16"]], "U18": [4, ["U17"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S4": [1, ["S2"]], "S6": [2, ["S4"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]]}
-- 2. Poziom N od epoki N (`private.tech_max_level`), najwyżej 6; doktryny bez zmian. `private.tech_level` ucina do 6.
-- 3. Koszt i czas poziomu N to suma i czas epoki N w składzie gałęzi (`research_step_cost`, `research_step_ms`), poza
--    wspólną pulą doktryn. Zna je bilans surowców (`research_spend`, a z niego zwrot `research_refund`) i limit czasu badań.
-- 4. `private.trap_limit` i `private.build_time_cut` liczą poziom z zapisu zamku. O G36 skraca się też limit
--    czasu badań, w `research_level_need_ms`, którą woła `check_castle_army`.

-- ---- drzewko i koszt poziomu 1 ----

create or replace function private.tech_tree()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A26": [4, ["A22"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A27": [4, ["A15"]], "A17": [4, ["A15"]], "A16": [4, ["A14"]], "A32": [4, ["A16"]], "A19": [5, ["A17"]], "A29": [5, ["A17"]], "A28": [5, ["A26"]], "A33": [5, ["A32"]], "A34": [5, ["A16"]], "A59": [5, ["U8"]], "A18": [5, ["A16"]], "A20": [5, ["A18"]], "A37": [5, ["A18"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "A65": [3, ["A62"]], "A66": [4, ["A65"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O33": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O31": [3, ["O28"]], "O32": [4, ["O31"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O16": [4, ["O12", "O14"]], "O17": [4, ["O14"]], "O18": [4, ["O15"]], "O19": [4, ["O16", "O17"]], "O20": [5, ["O19"]], "O21": [5, ["O17"]], "O22": [5, ["O19"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G36": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G7": [2, ["G5"]], "G8": [2, ["G5"]], "G9": [2, ["G7"]], "G10": [3, ["A12"]], "G11": [3, ["G8"]], "G12": [3, ["G4"]], "G33": [3, ["G32", "G12"]], "G13": [4, ["G10", "G23"]], "G14": [4, ["G9"]], "G15": [4, ["G33", "G13", "G7"]], "G16": [5, ["G11"]], "G17": [5, ["G14"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "G34": [3, ["G27"]], "G35": [4, ["G34"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U4": [1, ["U1"]], "U5": [2, ["U3"]], "U6": [2, ["U4"]], "U10": [2, ["U6"]], "U13": [2, ["U2", "U3"]], "U7": [2, ["U2", "U13"]], "U8": [3, ["U5"]], "U9": [4, ["U8"]], "U11": [5, ["U7"]], "U12": [5, ["U9"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "U17": [3, ["U16"]], "U18": [4, ["U17"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S4": [1, ["S2"]], "S6": [2, ["S4"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]]}'::jsonb
$$;
revoke all on function private.tech_tree() from public, anon, authenticated;
grant execute on function private.tech_tree() to service_role;

create or replace function private.research_tech()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [100, 50, 50, 0, 60000], "A2": [100, 50, 50, 0, 60000], "A3": [160, 50, 140, 0, 126000], "A4": [125, 40, 110, 0, 93000], "A7": [310, 100, 275, 0, 252000], "A21": [195, 65, 175, 0, 159000], "A38": [160, 50, 140, 0, 126000], "A39": [90, 30, 80, 0, 60000], "A40": [125, 40, 110, 0, 93000], "A41": [160, 50, 140, 0, 126000], "A42": [125, 40, 110, 0, 93000], "A43": [160, 50, 140, 0, 126000], "A44": [195, 65, 175, 0, 159000], "A45": [195, 65, 175, 0, 159000], "A35": [125, 40, 110, 0, 93000], "A5": [605, 200, 540, 0, 3060000], "A6": [565, 185, 500, 0, 2790000], "A22": [725, 240, 645, 0, 3870000], "A46": [685, 225, 610, 0, 3600000], "A47": [565, 185, 500, 0, 2790000], "A36": [605, 200, 540, 0, 3060000], "A64": [725, 240, 645, 0, 3870000], "A48": [3725, 1240, 3310, 0, 20160000], "A49": [3885, 1295, 3455, 0, 21240000], "A50": [3885, 1295, 3455, 0, 21240000], "A51": [4695, 1565, 4175, 0, 26640000], "A8": [4050, 1350, 3600, 0, 22320000], "A23": [4210, 1400, 3740, 0, 23400000], "A11": [2915, 970, 2590, 0, 15480000], "A9": [2430, 810, 2160, 0, 12240000], "A12": [4615, 1535, 4100, 10, 24264000], "A10": [2590, 860, 2300, 0, 13320000], "A30": [2430, 810, 2160, 0, 12240000], "A24": [13605, 4535, 12095, 0, 37440000], "A52": [11660, 3885, 10365, 0, 30960000], "A53": [14900, 4965, 13245, 0, 41760000], "A54": [12960, 4320, 11520, 0, 35280000], "A55": [14255, 4750, 12670, 0, 39600000], "A13": [11015, 3670, 9790, 0, 28800000], "A14": [13605, 4535, 12095, 0, 36720000], "A25": [11015, 3670, 9790, 0, 28800000], "A56": [59615, 19870, 52990, 0, 52200000], "A57": [59615, 19870, 52990, 0, 52200000], "A26": [49245, 16415, 43775, 0, 41400000], "A15": [46655, 15550, 41470, 0, 38700000], "A58": [57020, 19005, 50685, 0, 48600000], "A27": [57020, 19005, 50685, 0, 48600000], "A17": [57020, 19005, 50685, 0, 48600000], "A16": [49245, 16415, 43775, 0, 41400000], "A32": [59615, 19870, 52990, 0, 51300000], "A19": [207360, 69120, 184320, 0, 52920000], "A29": [207360, 69120, 184320, 0, 52920000], "A28": [207360, 69120, 184320, 0, 52920000], "A33": [217725, 72575, 193535, 0, 56160000], "A34": [207360, 69120, 184320, 0, 52920000], "A59": [176255, 58750, 156670, 0, 43200000], "A18": [207360, 69120, 184320, 0, 52920000], "A20": [248830, 82940, 221180, 0, 64800000], "A37": [248830, 82940, 221180, 0, 64800000], "A60": [90, 30, 80, 0, 60000], "A61": [565, 185, 500, 0, 2790000], "A62": [2430, 810, 2160, 0, 12240000], "A63": [3725, 1240, 3310, 0, 20160000], "A65": [10365, 3455, 9215, 0, 26640000], "A66": [44060, 14685, 39165, 0, 36000000], "O1": [90, 150, 60, 0, 90000], "O2": [60, 100, 40, 0, 60000], "O3": [80, 140, 55, 0, 93000], "O25": [100, 50, 50, 0, 60000], "O33": [60, 100, 40, 0, 60000], "O23": [60, 100, 40, 0, 60000], "O24": [375, 630, 250, 0, 2790000], "O28": [1620, 2700, 1080, 0, 12240000], "O29": [2480, 4140, 1655, 0, 20160000], "O31": [6910, 11520, 4605, 0, 26640000], "O32": [29375, 48960, 19580, 0, 36000000], "O4": [405, 675, 270, 0, 3060000], "O5": [375, 630, 250, 0, 2790000], "O30": [375, 630, 250, 0, 2790000], "O6": [1725, 2880, 1150, 0, 13320000], "O7": [2160, 3600, 1440, 0, 17280000], "O8": [2160, 3600, 1440, 0, 17280000], "O9": [2375, 3960, 1580, 0, 19440000], "O10": [2375, 3960, 1580, 0, 19440000], "O26": [2160, 3600, 1440, 0, 17280000], "O27": [2590, 4320, 1725, 0, 21240000], "O11": [7340, 12240, 4895, 0, 28800000], "O12": [7775, 12960, 5180, 0, 30960000], "O13": [9070, 15120, 6045, 0, 36720000], "O14": [16200, 27000, 10800, 15, 66960000], "O15": [34560, 57600, 23040, 0, 44100000], "O16": [39740, 66240, 26495, 0, 52200000], "O17": [34560, 57600, 23040, 0, 44100000], "O18": [41470, 69120, 27645, 0, 54000000], "O19": [67390, 112320, 44925, 20, 89100000], "O20": [158975, 264960, 105980, 0, 62640000], "O21": [145150, 241920, 96765, 0, 56160000], "O22": [158975, 264960, 105980, 0, 62640000], "G1": [100, 50, 50, 0, 90000], "G2": [100, 50, 50, 0, 60000], "G18": [100, 50, 50, 0, 60000], "G19": [140, 70, 70, 0, 93000], "G20": [140, 70, 70, 0, 93000], "G21": [100, 50, 50, 0, 60000], "G24": [140, 70, 70, 0, 93000], "G4": [140, 70, 70, 0, 93000], "G28": [100, 50, 50, 0, 60000], "G36": [100, 50, 50, 0, 60000], "G30": [270, 135, 135, 0, 189000], "G5": [630, 315, 315, 0, 2790000], "G6": [1010, 505, 505, 5, 4590000], "G29": [675, 335, 335, 0, 3060000], "G31": [1350, 675, 675, 5, 6480000], "G22": [2520, 1260, 1260, 0, 11160000], "G23": [3420, 1710, 1710, 0, 16200000], "G32": [7020, 3510, 3510, 10, 35064000], "G7": [2700, 1350, 1350, 0, 12240000], "G8": [2700, 1350, 1350, 0, 12240000], "G9": [3420, 1710, 1710, 0, 16200000], "G10": [12240, 6120, 6120, 0, 28800000], "G11": [11520, 5760, 5760, 0, 26640000], "G12": [10800, 5400, 5400, 0, 24480000], "G33": [27000, 13500, 13500, 15, 67968000], "G13": [63360, 31680, 31680, 0, 49500000], "G14": [48960, 24480, 24480, 0, 36000000], "G15": [112320, 56160, 56160, 20, 89100000], "G16": [195840, 97920, 97920, 0, 43200000], "G17": [207360, 103680, 103680, 0, 46440000], "G25": [100, 50, 50, 0, 60000], "G26": [630, 315, 315, 0, 2790000], "G27": [2700, 1350, 1350, 0, 12240000], "G34": [11520, 5760, 5760, 0, 26640000], "G35": [48960, 24480, 24480, 0, 36000000], "U1": [40, 30, 130, 0, 60000], "U2": [40, 30, 130, 0, 60000], "U3": [250, 185, 815, 0, 2790000], "U4": [250, 185, 815, 0, 2790000], "U5": [1080, 810, 3510, 0, 12240000], "U6": [3240, 2430, 10530, 0, 36720000], "U10": [4100, 3075, 13335, 0, 48600000], "U13": [1150, 860, 3740, 0, 13320000], "U7": [1440, 1080, 4680, 0, 17280000], "U8": [4605, 3455, 14975, 0, 26640000], "U9": [19580, 14685, 63645, 0, 36000000], "U11": [82940, 62205, 269565, 0, 46440000], "U12": [82940, 62205, 269565, 0, 46440000], "U14": [40, 30, 130, 0, 60000], "U15": [250, 185, 815, 0, 2790000], "U16": [1080, 810, 3510, 0, 12240000], "U17": [4605, 3455, 14975, 0, 26640000], "U18": [19580, 14685, 63645, 0, 36000000], "S1": [50, 30, 120, 0, 60000], "S2": [50, 30, 120, 0, 60000], "S3": [315, 185, 755, 0, 2790000], "S4": [315, 185, 755, 0, 2790000], "S6": [1350, 810, 3240, 0, 12240000], "S5": [1350, 810, 3240, 0, 12240000], "S14": [5130, 3075, 12310, 0, 48600000]}'::jsonb
$$;
revoke all on function private.research_tech() from public, anon, authenticated;

-- ---- poziomy ----

-- TechTree.AGE_LEVELED
create function private.research_age_leveled()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['O33', 'G36']::text[]
$$;
revoke all on function private.research_age_leveled() from public, anon, authenticated;
-- woła ją castle_research_problem także jako service_role (begin_attack)
grant execute on function private.research_age_leveled() to service_role;

-- TechTree.LEVELED_DOCTRINES i AGE_LEVELED
create or replace function private.research_leveled()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['A1', 'A2', 'G1', 'G2', 'O25']::text[] || private.research_age_leveled()
$$;
revoke all on function private.research_leveled() from public, anon, authenticated;

-- Najwyższy poziom technologii z poziomami w epoce zamku (TechTree.max_level).
create function private.tech_max_level(p_code text, p_age integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case when p_code = any (private.research_age_leveled()) then least(greatest(coalesce(p_age, 0), 0), 5) + 1
    else private.doctrine_max_level(p_age) end
$$;
revoke all on function private.tech_max_level(text, integer) from public, anon, authenticated;
-- woła ją castle_research_problem także jako service_role (begin_attack)
grant execute on function private.tech_max_level(text, integer) to service_role;

create or replace function private.tech_level(p_castle jsonb, p_code text)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case
    when not p_code = any (coalesce(private.research_codes(p_castle), '{}')) then 0
    when p_code = any (private.research_leveled())
        and jsonb_typeof(p_castle -> 'research' -> 'levels' -> p_code) = 'number'
        and (p_castle -> 'research' -> 'levels' ->> p_code) ~ '^[0-9]+(\.0+)?$'
      then least(greatest((p_castle -> 'research' -> 'levels' ->> p_code)::numeric::integer, 1), 6)
    else 1 end
$$;
revoke all on function private.tech_level(jsonb, text) from public, anon, authenticated;

-- Koszt poziomu `p_level` technologii spoza puli doktryn (ResearchConfig.step_cost); zwykła technologia ma koszt z tabeli.
create function private.research_step_cost(p_code text, p_level integer)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  select case when p_code = any (private.research_age_leveled()) then
      array(select s.total * u.share / 100 / 5 * 5
        from (select (array[200, 900, 3600, 14400, 57600, 230400])[least(greatest(p_level, 1), 6)]::bigint as total) s
        cross join unnest(case p_code when 'O33' then array[30, 50, 20] when 'G36' then array[50, 25, 25] end)
          with ordinality u(share, i)
        order by u.i) || 0::bigint
    else private.research_tech_cost(p_code) end
$$;
revoke all on function private.research_step_cost(text, integer) from public, anon, authenticated;

-- Czas poziomu `p_level` w ms (ResearchConfig.step_time_ms); doktryny i zwykłe technologie mają czas z tabeli.
create function private.research_step_ms(p_code text, p_level integer)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case when p_code = any (private.research_age_leveled())
    then (array[60, 1800, 7200, 14400, 18000, 21600])[least(greatest(p_level, 1), 6)]::bigint * 1000
    else private.research_tech_ms(p_code) end
$$;
revoke all on function private.research_step_ms(text, integer) from public, anon, authenticated;

-- Skrócenie budowy i badań z G36 w procentach (ResearchConfig.work_cut).
create function private.work_cut(p_castle jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select 1 * private.tech_level(p_castle, 'G36')
$$;
revoke all on function private.work_cut(jsonb) from public, anon, authenticated;

-- ---- sprawdzenia zapisu ----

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
  v_active text;
  v_active2 text;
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
          or (l.value #>> '{}')::numeric < 2 or (l.value #>> '{}')::numeric > private.tech_max_level(l.key, v_age)) then
      return 'bad_research_level';
    end if;
  end if;
  if jsonb_typeof(p_castle -> 'research' -> 'active' -> 'code') = 'string' then
    v_active := p_castle -> 'research' -> 'active' ->> 'code';
    if not v_tree ? v_active then
      return 'bad_research_active';
    end if;
    if v_active = any (private.research_leveled()) and private.tech_level(p_castle, v_active) >= private.tech_max_level(v_active, v_age) then
      return 'bad_research_level';
    end if;
  end if;
  -- drugie badanie naraz (#1253, ADR 0218): tylko z U10 i obok pierwszego, inna technologia, najwyżej jeden perk władcy
  if p_castle -> 'research' ? 'active2' then
    v_active2 := case when jsonb_typeof(p_castle -> 'research' -> 'active2' -> 'code') = 'string'
      then p_castle -> 'research' -> 'active2' ->> 'code' end;
    if v_active2 is null or v_active is null or v_active2 = v_active or not v_tree ? v_active2
        or private.researchers(p_castle) < 2 or v_active2 = any (v_queue)
        or (v_active2 = any (v_done) and v_active2 <> all (private.research_leveled()))
        or (v_active = any (array['A60', 'A61', 'A62', 'A65', 'A66', 'O23', 'O24', 'O28', 'O31', 'O32', 'G25', 'G26', 'G27', 'G34', 'G35', 'U14', 'U15', 'U16', 'U17', 'U18', 'A63', 'O29']) and v_active2 = any (array['A60', 'A61', 'A62', 'A65', 'A66', 'O23', 'O24', 'O28', 'O31', 'O32', 'G25', 'G26', 'G27', 'G34', 'G35', 'U14', 'U15', 'U16', 'U17', 'U18', 'A63', 'O29'])) then
      return 'bad_research_active';
    end if;
    if exists (select 1 from jsonb_array_elements_text(v_tree -> v_active2 -> 1) r where r <> all (v_done)) then
      return 'research_locked';
    end if;
    if (v_tree -> v_active2 ->> 0)::integer > v_age then
      return 'research_age';
    end if;
    if v_active2 = any (private.research_leveled()) and private.tech_level(p_castle, v_active2) >= private.tech_max_level(v_active2, v_age) then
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
  if v_queue && array['A60', 'A61', 'A62', 'A65', 'A66', 'O23', 'O24', 'O28', 'O31', 'O32', 'G25', 'G26', 'G27', 'G34', 'G35', 'U14', 'U15', 'U16', 'U17', 'U18', 'A63', 'O29'] then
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
      where c = any (private.research_leveled()) and private.tech_level(p_castle, c) >= private.tech_max_level(c, v_age)) then
    return 'bad_research_level';
  end if;
  return null;
end;
$$;
revoke all on function private.castle_research_problem(jsonb) from public, anon, authenticated;

create or replace function private.research_spend(p_old jsonb, p_new jsonb)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  with q as (select coalesce(private.research_queue(p_old), '{}') as old_queue,
      coalesce(private.research_queue(p_new), '{}') as new_queue,
      p_new -> 'research' -> 'active' ->> 'code' as new_active,
      p_new -> 'research' -> 'active2' ->> 'code' as new_active2),
  t as (
    select t.key as code, (t.value ->> 0)::integer as age,
      t.key = any (private.research_doctrines()) as doctrine,
      private.research_paid_level(p_old, t.key) as was,
      private.research_paid_level(p_new, t.key) as now,
      -- anulowane: było w kolejce, nie ma go w kolejce ani w toku, a opłacony poziom spadł
      (t.key = any (q.old_queue) and t.key <> all (q.new_queue) and t.key is distinct from q.new_active
        and t.key is distinct from q.new_active2
        and private.research_paid_level(p_new, t.key) < private.research_paid_level(p_old, t.key)) as cancelled
    from jsonb_each(private.tech_tree()) t cross join q
  ), a as (
    select age,
      coalesce(sum(was) filter (where doctrine), 0)::bigint as m,
      count(*) filter (where doctrine and cancelled)::bigint as d,
      coalesce(sum(greatest(now - was, 0)) filter (where doctrine), 0)::bigint as k
    from t
    group by 1
  ), c as (
    select private.research_cost(a.age, s) as c, 1 as sign
    from a cross join lateral generate_series(a.m - a.d, a.m - a.d + a.k - 1) s
    union all
    select private.research_cost(a.age, s) as c, -1 as sign
    from a cross join lateral generate_series(a.m - a.d, a.m - 1) s
    union all
    select private.research_step_cost(t.code, t.was + s) as c, 1 as sign
    from t cross join lateral generate_series(1, greatest(t.now - t.was, 0)) s
    where not t.doctrine
    union all
    select private.research_step_cost(t.code, t.was) as c, -1 as sign
    from t
    where not t.doctrine and t.cancelled
  )
  select array(select (coalesce((select sum(c.sign * c.c[i]) from c), 0)
      -- nowe miejsca kolejki badań (#527): cena miejsc ponad poprzedni zapis, bez zwrotu przy spadku
      + case when i = 4 then greatest(private.queue_slots_gold(private.research_extra_slots(p_new))
          - private.queue_slots_gold(private.research_extra_slots(p_old)), 0) else 0 end)::bigint
    from generate_series(1, 4) i order by i)
$$;
revoke all on function private.research_spend(jsonb, jsonb) from public, anon, authenticated;

-- Dopisuje do limitu czasu badań poziomy i wszystkie zniżki. G36 Organizacja pracy (ADR 0244) skraca każde badanie, także
-- pierwsze poziomy, które `check_castle_army` liczy osobno przez `research_need_ms`, więc odejmujemy tu też ich część.
create or replace function private.research_level_need_ms(p_old jsonb, p_new jsonb)
returns numeric
language sql
stable
set search_path = ''
as $$
  with need as materialized (
    select coalesce((select sum(private.research_step_ms(c, n))
        from unnest(private.research_leveled()) c
        cross join lateral generate_series(greatest(private.tech_level(p_old, c), 1) + 1, private.tech_level(p_new, c)) n), 0)
      - private.research_legacy_discount_ms(p_old, p_new)
      - private.research_scholar_discount_ms(p_old, p_new) as ms, private.work_cut(p_new) as cut)
  select case when cut = 0 then ms else ms - (ms + private.research_need_ms(
      coalesce(private.research_codes(p_old), '{}'), private.research_codes(p_new))) * cut / 100 end
  from need
$$;
revoke all on function private.research_level_need_ms(jsonb, jsonb) from public, anon, authenticated;

create or replace function private.research_scholar_discount_ms(p_old jsonb, p_new jsonb)
returns numeric
language sql
stable
set search_path = ''
as $$
  select case when private.castle_ruler_perk(p_old) in (16, 20) or private.castle_ruler_perk(p_new) in (16, 20) then
    coalesce((select sum(private.research_tech_ms(c) - private.research_scholar_ms(private.research_tech_ms(c)))
      from unnest(coalesce(private.research_codes(p_new), '{}')) c
      where c <> all (coalesce(private.research_codes(p_old), '{}')) and c <> 'G34'), 0)
    + coalesce((select sum(private.research_step_ms(c, n) - private.research_scholar_ms(private.research_step_ms(c, n)))
      from unnest(private.research_leveled()) c
      cross join lateral generate_series(greatest(private.tech_level(p_old, c), 1) + 1, private.tech_level(p_new, c)) n), 0)
  else 0 end
$$;
revoke all on function private.research_scholar_discount_ms(jsonb, jsonb) from public, anon, authenticated;

create or replace function private.research_job_ms(p_castle jsonb, p_key text)
returns bigint
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_done text[] := coalesce(private.research_codes(p_castle), '{}');
  v_code text;
  v_ms bigint;
begin
  if jsonb_typeof(p_castle -> 'research' -> p_key -> 'code') is distinct from 'string' then
    return 0;
  end if;
  v_code := p_castle -> 'research' -> p_key ->> 'code';
  if not private.tech_tree() ? v_code
      or (v_code = any (v_done) and v_code <> all (private.research_leveled()))
      or exists (select 1 from jsonb_array_elements_text(private.tech_tree() -> v_code -> 1) r where r <> all (v_done)) then
    return 0;
  end if;
  v_ms := private.research_step_ms(v_code, private.tech_level(p_castle, v_code) + 1);
  -- Uczony (#644): badanie trwa krócej, więc i kredyt badania w toku jest krótszy (poza samym G34, który daje perk)
  if private.castle_ruler_perk(p_castle) in (16, 20) and v_code <> 'G34' then
    v_ms := private.research_scholar_ms(v_ms);
  end if;
  -- G36 Organizacja pracy (ADR 0244)
  return v_ms * (100 - private.work_cut(p_castle)) / 100;
end;
$$;
revoke all on function private.research_job_ms(jsonb, text) from public, anon, authenticated;

-- ---- premie ----

create or replace function private.build_time_cut(p_castle jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case when private.tech_done(p_castle, 'G9') then 10 else 0 end
    + case when private.tech_done(p_castle, 'G14') then 3 else 0 end
    + private.work_cut(p_castle)
$$;
revoke all on function private.build_time_cut(jsonb) from public, anon, authenticated;

create or replace function private.trap_limit(p_castle jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select 2 * least(greatest(coalesce((select b.level from private.castle_levels(p_castle) b
      where b.kind = 5 order by b.id limit 1), 1), 1), 30)
    + least(greatest(coalesce((select max(b.level) from private.castle_levels(p_castle) b
      where b.kind = 46), 0), 0), 5)
    + 4 * private.tech_level(p_castle, 'O33')
$$;
revoke all on function private.trap_limit(jsonb) from public, anon, authenticated;
