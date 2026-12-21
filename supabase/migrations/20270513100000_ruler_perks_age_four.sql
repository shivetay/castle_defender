-- #644 (ADR 0203): perki władcy epoki IV, poziom 4 każdej linii.
--
-- Gra (RulerPerks, TechTree) dostaje poziom 4 każdej linii perków w epoce IV, wymagający poziomu 3 (liczby tymczasowe,
-- do balansu):
-- - A65 Pogromca murów: Oblegający (Łupieżca, machiny +15% HP) i oddziały atakującego +15% obrażeń w budynki,
--   BREAKER = 14, BREAKER_BUILDING_PERCENT = 115;
-- - O31 Niezłomny: budynki +20% wytrzymałości i tarcza po przegranej obronie (zniszczenia od 30%) 12 h zamiast 8 h,
--   STALWART = 15, STALWART_SHIELD_HOURS = 12;
-- - G34 Uczony: Kupiec (Budowniczy i +10% złota z zamku-bota i fal PvE) i badania -15% czasu, w dół do pełnych sekund,
--   SCHOLAR = 16, SCHOLAR_RESEARCH_PERCENT = 85;
-- - U17 Charyzma: +20 morale załogi i +10 morale oddziałów w ataku, CHARISMA = 17.
--   LINES = [["A60", "A61", "A62", "A65"], ["O23", "O24", "O28", "O31"], ["G25", "G26", "G27", "G34"], ["U14", "U15", "U16", "U17"]]
--   LINE_PERKS = [[0, 1, 8, 14], [2, 6, 9, 15], [3, 4, 10, 16], [5, 7, 11, 17]]
-- Perki zamiany (A63, O29) bez zmian: zastępują linię także na poziomie 4.
--
-- Serwer liczy perk z badań (`private.castle_ruler_perk`) jak RulerPerks.from_done: poziom 4 od epoki IV zamku. Efekty,
-- które liczy serwer:
-- - Pogromca murów w łupie z PvP jak Łupieżca (`end_attack`, `attack_loot`, stany 1, 8 i 14);
-- - Uczony jak Kupiec: złoto z zamku-bota i fal PvE (`end_attack`, `attack_loot`, `end_wave`, stany 10 i 16) i Gospodarny
--   w produkcji i limicie żywności (stany 3, 4, 10 i 16). Czas badań: `private.research_scholar_ms` (czas × 85 / 100,
--   w dół do pełnych sekund, jak RulerPerks.research_time_ms). Wyzwalacz badań odejmuje różnicę od potrzebnego czasu, gdy
--   perk Uczonego ma poprzedni albo nowy zapis (`private.research_scholar_discount_ms`, poza samym G34, który perk daje),
--   a kredyt badania w toku jest czasem Uczonego (`private.research_head_ms`);
-- - Niezłomny: tarcza obrońcy 12 h zamiast 8 h (`end_attack` i `private.apply_attack_outcome`, perk obrońcy z jego
--   zamku w chwili końca ataku, `private.defense_shield_hours`).
-- Pogromca murów, Niezłomny (budynki), Charyzma i Oblegający działają w bitwie, którą liczy worker weryfikacji packiem
-- nowego `sim_version` (ADR 0008); serwer tylko podaje perk atakującego (`attacks.attacker_ruler_perk`, zakres rośnie
-- do 17), a perk obrońcy bitwa bierze z kopii jego zamku.
--
-- Funkcje to najnowsze wersje z wcześniejszych migracji z dopisanymi perkami: `private.tech_tree`
-- i `private.research_tech` z `*_banners.sql`, `private.castle_ruler_perk` z `*_ruler_perks_age_three.sql`,
-- `public.end_attack` i `private.attack_loot` z `*_bank.sql`, `private.apply_attack_outcome`
-- z `*_abandoned_attack_verification.sql`, `public.end_wave` z `*_pve_endless_rewards.sql`, `private.production_max`
-- i `private.food_production` z `*_age_six_balance.sql`, `private.research_level_need_ms`
-- i `private.research_head_ms` z `*_research_tree_cost.sql`, `private.castle_research_problem`
-- z `*_faster_castle_checks.sql` (perków władcy nie stawia się w kolejce). Migrację wgrywa CI przed wydaniem gry z #644. Nowych danych
-- o graczu nie ma. Zgodność: starsza gra nie zna technologii poziomu 4, więc jej zapisy przechodzą jak dotąd.
-- Liczby pilnuje test gry `tests/test_ruler_perks_age_four.gd` (po znacznikach), drzewko
-- `tests/test_army_research_goods_sanity.gd`, koszt i czas `tests/test_research_tree_cost.gd`, a pgTAP
-- `supabase/tests/database/ruler_perks_age_four_test.sql`.
--
--   TECH_TREE = {"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A17": [4, ["A15"]], "A16": [4, ["A14"]], "A19": [5, ["A17"]], "A29": [5, ["A17"]], "A18": [5, ["A16"]], "A20": [5, ["A18"]], "A37": [5, ["A18"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "A65": [3, ["A62"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O31": [3, ["O28"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O16": [4, ["O12", "O14"]], "O17": [4, ["O14"]], "O19": [4, ["O16", "O17"]], "O20": [5, ["O19"]], "O21": [5, ["O17"]], "O22": [5, ["O19"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G7": [2, ["G5"]], "G8": [2, ["G5"]], "G10": [3, ["A12"]], "G12": [3, ["G4"]], "G33": [3, ["G32", "G12"]], "G13": [4, ["G10", "G23"]], "G15": [4, ["G33", "G13", "G7"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "G34": [3, ["G27"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U5": [2, ["U3"]], "U13": [2, ["U2", "U3"]], "U7": [2, ["U2", "U13"]], "U8": [3, ["U5"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "U17": [3, ["U16"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S4": [1, ["S2"]], "S6": [2, ["S4"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]], "S8": [3, ["S5"]]}

alter table public.attacks drop constraint attacks_attacker_ruler_perk_check;
alter table public.attacks add constraint attacks_attacker_ruler_perk_check
  check (attacker_ruler_perk between -1 and 17);

-- ---------------------------------------------------------------------------------------------
-- Drzewko, koszt i czas badań
-- ---------------------------------------------------------------------------------------------

-- Drzewko technologii (TechTree.TECHS) z poziomem 4 linii perków.
create or replace function private.tech_tree()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A17": [4, ["A15"]], "A16": [4, ["A14"]], "A19": [5, ["A17"]], "A29": [5, ["A17"]], "A18": [5, ["A16"]], "A20": [5, ["A18"]], "A37": [5, ["A18"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "A65": [3, ["A62"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O31": [3, ["O28"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O16": [4, ["O12", "O14"]], "O17": [4, ["O14"]], "O19": [4, ["O16", "O17"]], "O20": [5, ["O19"]], "O21": [5, ["O17"]], "O22": [5, ["O19"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G7": [2, ["G5"]], "G8": [2, ["G5"]], "G10": [3, ["A12"]], "G12": [3, ["G4"]], "G33": [3, ["G32", "G12"]], "G13": [4, ["G10", "G23"]], "G15": [4, ["G33", "G13", "G7"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "G34": [3, ["G27"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U5": [2, ["U3"]], "U13": [2, ["U2", "U3"]], "U7": [2, ["U2", "U13"]], "U8": [3, ["U5"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "U17": [3, ["U16"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S4": [1, ["S2"]], "S6": [2, ["S4"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]], "S8": [3, ["S5"]]}'::jsonb
$$;
revoke all on function private.tech_tree() from public, anon, authenticated;
grant execute on function private.tech_tree() to service_role;

-- Koszt i czas technologii (ResearchConfig) z poziomem 4 linii perków.
create or replace function private.research_tech()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [100, 50, 50, 0, 60000], "A2": [100, 50, 50, 0, 60000], "A3": [160, 50, 140, 0, 126000], "A4": [125, 40, 110, 0, 93000], "A7": [310, 100, 275, 0, 252000], "A21": [195, 65, 175, 0, 159000], "A38": [160, 50, 140, 0, 126000], "A39": [90, 30, 80, 0, 60000], "A40": [125, 40, 110, 0, 93000], "A41": [160, 50, 140, 0, 126000], "A42": [125, 40, 110, 0, 93000], "A43": [160, 50, 140, 0, 126000], "A44": [195, 65, 175, 0, 159000], "A45": [195, 65, 175, 0, 159000], "A35": [125, 40, 110, 0, 93000], "A5": [605, 200, 540, 0, 3060000], "A6": [565, 185, 500, 0, 2790000], "A22": [725, 240, 645, 0, 3870000], "A46": [685, 225, 610, 0, 3600000], "A47": [565, 185, 500, 0, 2790000], "A36": [605, 200, 540, 0, 3060000], "A64": [725, 240, 645, 0, 3870000], "A48": [3725, 1240, 3310, 0, 20160000], "A49": [3885, 1295, 3455, 0, 21240000], "A50": [3885, 1295, 3455, 0, 21240000], "A51": [4695, 1565, 4175, 0, 26640000], "A8": [4050, 1350, 3600, 0, 22320000], "A23": [4210, 1400, 3740, 0, 23400000], "A11": [2915, 970, 2590, 0, 15480000], "A9": [2430, 810, 2160, 0, 12240000], "A12": [4615, 1535, 4100, 10, 24264000], "A10": [2590, 860, 2300, 0, 13320000], "A30": [2430, 810, 2160, 0, 12240000], "A24": [13605, 4535, 12095, 0, 37440000], "A52": [11660, 3885, 10365, 0, 30960000], "A53": [14900, 4965, 13245, 0, 41760000], "A54": [12960, 4320, 11520, 0, 35280000], "A55": [14255, 4750, 12670, 0, 39600000], "A13": [11015, 3670, 9790, 0, 28800000], "A14": [13605, 4535, 12095, 0, 36720000], "A25": [11015, 3670, 9790, 0, 28800000], "A56": [59615, 19870, 52990, 0, 52200000], "A57": [59615, 19870, 52990, 0, 52200000], "A15": [46655, 15550, 41470, 0, 38700000], "A58": [57020, 19005, 50685, 0, 48600000], "A17": [57020, 19005, 50685, 0, 48600000], "A16": [49245, 16415, 43775, 0, 41400000], "A19": [207360, 69120, 184320, 0, 52920000], "A29": [207360, 69120, 184320, 0, 52920000], "A18": [207360, 69120, 184320, 0, 52920000], "A20": [248830, 82940, 221180, 0, 64800000], "A37": [248830, 82940, 221180, 0, 64800000], "A60": [90, 30, 80, 0, 60000], "A61": [565, 185, 500, 0, 2790000], "A62": [2430, 810, 2160, 0, 12240000], "A63": [3725, 1240, 3310, 0, 20160000], "A65": [10365, 3455, 9215, 0, 26640000], "O1": [90, 150, 60, 0, 90000], "O2": [60, 100, 40, 0, 60000], "O3": [80, 140, 55, 0, 93000], "O25": [100, 50, 50, 0, 60000], "O23": [60, 100, 40, 0, 60000], "O24": [375, 630, 250, 0, 2790000], "O28": [1620, 2700, 1080, 0, 12240000], "O29": [2480, 4140, 1655, 0, 20160000], "O31": [6910, 11520, 4605, 0, 26640000], "O4": [405, 675, 270, 0, 3060000], "O5": [375, 630, 250, 0, 2790000], "O30": [375, 630, 250, 0, 2790000], "O6": [1725, 2880, 1150, 0, 13320000], "O7": [2160, 3600, 1440, 0, 17280000], "O8": [2160, 3600, 1440, 0, 17280000], "O9": [2375, 3960, 1580, 0, 19440000], "O10": [2375, 3960, 1580, 0, 19440000], "O26": [2160, 3600, 1440, 0, 17280000], "O27": [2590, 4320, 1725, 0, 21240000], "O11": [7340, 12240, 4895, 0, 28800000], "O12": [7775, 12960, 5180, 0, 30960000], "O13": [9070, 15120, 6045, 0, 36720000], "O14": [16200, 27000, 10800, 15, 66960000], "O15": [34560, 57600, 23040, 0, 44100000], "O16": [39740, 66240, 26495, 0, 52200000], "O17": [34560, 57600, 23040, 0, 44100000], "O19": [67390, 112320, 44925, 20, 89100000], "O20": [158975, 264960, 105980, 0, 62640000], "O21": [145150, 241920, 96765, 0, 56160000], "O22": [158975, 264960, 105980, 0, 62640000], "G1": [100, 50, 50, 0, 90000], "G2": [100, 50, 50, 0, 60000], "G18": [100, 50, 50, 0, 60000], "G19": [140, 70, 70, 0, 93000], "G20": [140, 70, 70, 0, 93000], "G21": [100, 50, 50, 0, 60000], "G24": [140, 70, 70, 0, 93000], "G4": [140, 70, 70, 0, 93000], "G28": [100, 50, 50, 0, 60000], "G30": [270, 135, 135, 0, 189000], "G5": [630, 315, 315, 0, 2790000], "G6": [1010, 505, 505, 5, 4590000], "G29": [675, 335, 335, 0, 3060000], "G31": [1350, 675, 675, 5, 6480000], "G22": [2520, 1260, 1260, 0, 11160000], "G23": [3420, 1710, 1710, 0, 16200000], "G32": [7020, 3510, 3510, 10, 35064000], "G7": [2700, 1350, 1350, 0, 12240000], "G8": [2700, 1350, 1350, 0, 12240000], "G10": [12240, 6120, 6120, 0, 28800000], "G12": [10800, 5400, 5400, 0, 24480000], "G33": [27000, 13500, 13500, 15, 67968000], "G13": [63360, 31680, 31680, 0, 49500000], "G15": [112320, 56160, 56160, 20, 89100000], "G25": [100, 50, 50, 0, 60000], "G26": [630, 315, 315, 0, 2790000], "G27": [2700, 1350, 1350, 0, 12240000], "G34": [11520, 5760, 5760, 0, 26640000], "U1": [40, 30, 130, 0, 60000], "U2": [40, 30, 130, 0, 60000], "U3": [250, 185, 815, 0, 2790000], "U5": [1080, 810, 3510, 0, 12240000], "U13": [1150, 860, 3740, 0, 13320000], "U7": [1440, 1080, 4680, 0, 17280000], "U8": [4605, 3455, 14975, 0, 26640000], "U14": [40, 30, 130, 0, 60000], "U15": [250, 185, 815, 0, 2790000], "U16": [1080, 810, 3510, 0, 12240000], "U17": [4605, 3455, 14975, 0, 26640000], "S1": [50, 30, 120, 0, 60000], "S2": [50, 30, 120, 0, 60000], "S3": [315, 185, 755, 0, 2790000], "S4": [315, 185, 755, 0, 2790000], "S6": [1350, 810, 3240, 0, 12240000], "S5": [1350, 810, 3240, 0, 12240000], "S14": [5130, 3075, 12310, 0, 48600000], "S8": [5760, 3455, 13820, 0, 26640000]}'::jsonb
$$;
revoke all on function private.research_tech() from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Perk z badań
-- ---------------------------------------------------------------------------------------------

-- Perk władcy z badań zamku (RulerPerks.from_done): poziom 4 linii od epoki IV.
create or replace function private.castle_ruler_perk(p_data jsonb)
returns smallint
language sql
immutable
set search_path = ''
as $$
  with d as (
    select case when jsonb_typeof(p_data -> 'research' -> 'done') = 'array'
      then p_data -> 'research' -> 'done' else '[]'::jsonb end as done
  ),
  l as (
    select v.perk1, v.perk2, v.perk3, v.perk4,
      d.done @> jsonb_build_array(v.code1) as has1,
      d.done @> jsonb_build_array(v.code2) as has2,
      d.done @> jsonb_build_array(v.code3) as has3,
      d.done @> jsonb_build_array(v.code4) as has4
    from d, (values ('A60', 'A61', 'A62', 'A65', 0, 1, 8, 14), ('O23', 'O24', 'O28', 'O31', 2, 6, 9, 15), ('G25', 'G26', 'G27', 'G34', 3, 4, 10, 16), ('U14', 'U15', 'U16', 'U17', 5, 7, 11, 17))
      as v(code1, code2, code3, code4, perk1, perk2, perk3, perk4)
  ),
  s as (
    select v.perk from d, (values ('A63', 12), ('O29', 13)) as v(code, perk)
    where d.done @> jsonb_build_array(v.code)
  )
  select case
    -- perk zamiany zastępuje linię; dwa perki zamiany to brak perka
    when (select count(*) from s) > 1 then -1
    when (select count(*) from s) = 1 then
      case when private.castle_age(p_data) >= 2 then (select s.perk from s) else -1 end
    when (select count(*) from l where l.has1 or l.has2 or l.has3 or l.has4) <> 1 then -1
    else (select case
        when l.has1 and l.has2 and l.has3 and l.has4 and private.castle_age(p_data) >= 3 then l.perk4
        when l.has1 and l.has2 and l.has3 and private.castle_age(p_data) >= 2 then l.perk3
        when l.has1 and l.has2 and private.castle_age(p_data) >= 1 then l.perk2
        when l.has1 then l.perk1
        else -1 end
      from l where l.has1 or l.has2 or l.has3 or l.has4)
  end::smallint
$$;
revoke all on function private.castle_ruler_perk(jsonb) from public, anon, authenticated;
grant execute on function private.castle_ruler_perk(jsonb) to service_role;

-- Sprawdzenie badań z `*_faster_castle_checks.sql`: technologii perków władcy poziomu 4 też nie wolno stawiać
-- w kolejce, jak w grze (Research: RulerPerks.tech_codes).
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
  v_max integer := private.doctrine_max_level(v_age);
  v_active text;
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
          or (l.value #>> '{}')::numeric < 2 or (l.value #>> '{}')::numeric > v_max) then
      return 'bad_research_level';
    end if;
  end if;
  if jsonb_typeof(p_castle -> 'research' -> 'active' -> 'code') = 'string' then
    v_active := p_castle -> 'research' -> 'active' ->> 'code';
    if v_active = any (private.research_leveled()) and private.tech_level(p_castle, v_active) >= v_max then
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
  if v_queue && array['A60', 'A61', 'A62', 'A65', 'O23', 'O24', 'O28', 'O31', 'G25', 'G26', 'G27', 'G34', 'U14', 'U15', 'U16', 'U17', 'A63', 'O29'] then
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
      where c = any (private.research_leveled()) and private.tech_level(p_castle, c) >= v_max) then
    return 'bad_research_level';
  end if;
  return null;
end;
$$;
revoke all on function private.castle_research_problem(jsonb) from public, anon, authenticated;
grant execute on function private.castle_research_problem(jsonb) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Uczony: czas badań
-- ---------------------------------------------------------------------------------------------

-- Czas badania z Uczonym (RulerPerks.research_time_ms): × SCHOLAR_RESEARCH_PERCENT / 100, w dół do pełnych sekund.
create function private.research_scholar_ms(p_ms bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select p_ms * 85 / 100 / 1000 * 1000
$$;
revoke all on function private.research_scholar_ms(bigint) from public, anon, authenticated;

-- Ulga Uczonego w czasie badań między zapisami: różnica pełnego czasu i czasu Uczonego dla każdej nowej technologii
-- i każdego nowego poziomu doktryny, gdy perk Uczonego ma poprzedni albo nowy zapis. Gra liczy czas badania przy jego
-- starcie z perkiem z chwili startu (Research.time_of), więc badanie po G34 jest krótsze już w tym samym zapisie,
-- w którym G34 się skończyło. Samo G34 trwa pełny czas (perk daje dopiero jego koniec).
create function private.research_scholar_discount_ms(p_old jsonb, p_new jsonb)
returns numeric
language sql
stable
set search_path = ''
as $$
  select case when private.castle_ruler_perk(p_old) = 16 or private.castle_ruler_perk(p_new) = 16 then
    coalesce((select sum(private.research_tech_ms(c) - private.research_scholar_ms(private.research_tech_ms(c)))
      from unnest(coalesce(private.research_codes(p_new), '{}')) c
      where c <> all (coalesce(private.research_codes(p_old), '{}')) and c <> 'G34'), 0)
    + coalesce((select sum((private.research_tech_ms(c) - private.research_scholar_ms(private.research_tech_ms(c)))
        * greatest(private.tech_level(p_new, c) - greatest(private.tech_level(p_old, c), 1), 0))
      from unnest(private.research_leveled()) c), 0)
  else 0 end
$$;
revoke all on function private.research_scholar_discount_ms(jsonb, jsonb) from public, anon, authenticated;

-- Czas kolejnych poziomów doktryn z tabeli, minus ulga przejścia dla badania trwającego w poprzednim zapisie i ulga
-- Uczonego (#644). Funkcję woła wyzwalacz badań razem z `private.research_need_ms`, więc obie ulgi trafiają do sumy czasu.
create or replace function private.research_level_need_ms(p_old jsonb, p_new jsonb)
returns numeric
language sql
stable
set search_path = ''
as $$
  select coalesce(sum(private.research_tech_ms(c)
      * greatest(private.tech_level(p_new, c) - greatest(private.tech_level(p_old, c), 1), 0)), 0)
    - private.research_legacy_discount_ms(p_old, p_new)
    - private.research_scholar_discount_ms(p_old, p_new)
  from unnest(private.research_leveled()) c
$$;
revoke all on function private.research_level_need_ms(jsonb, jsonb) from public, anon, authenticated;

-- Kredyt badania w toku: pełny czas trwającej technologii z tabeli, z Uczonym czas Uczonego (#644).
create or replace function private.research_head_ms(p_castle jsonb)
returns bigint
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_done text[] := coalesce(private.research_codes(p_castle), '{}');
  v_code text;
begin
  if jsonb_typeof(p_castle -> 'research' -> 'active' -> 'code') is distinct from 'string' then
    return 0;
  end if;
  v_code := p_castle -> 'research' -> 'active' ->> 'code';
  if not private.tech_tree() ? v_code
      or (v_code = any (v_done) and v_code <> all (private.research_leveled()))
      or exists (select 1 from jsonb_array_elements_text(private.tech_tree() -> v_code -> 1) r where r <> all (v_done)) then
    return 0;
  end if;
  -- Uczony (#644): badanie trwa krócej, więc i kredyt badania w toku jest krótszy (poza samym G34, który daje perk)
  if private.castle_ruler_perk(p_castle) = 16 and v_code <> 'G34' then
    return private.research_scholar_ms(private.research_tech_ms(v_code));
  end if;
  return private.research_tech_ms(v_code);
end;
$$;
revoke all on function private.research_head_ms(jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Niezłomny: tarcza po przegranej obronie
-- ---------------------------------------------------------------------------------------------

-- Godziny tarczy obrońcy po obronie ze zniszczeniami od SHIELD_PERCENT: SHIELD_HOURS = 8, z Niezłomnym
-- STALWART_SHIELD_HOURS = 12 (perk z obecnego zamku obrońcy, jak RulerPerks z jego badań).
create function private.defense_shield_hours(p_defender uuid)
returns integer
language sql
stable
set search_path = ''
as $$
  select case when private.castle_ruler_perk((select c.data from public.castles c where c.player_id = p_defender)) = 15
    then 12 else 8 end
$$;
revoke all on function private.defense_shield_hours(uuid) from public, anon, authenticated;
-- `public.end_attack` działa z uprawnieniami wołającego (service_role)
grant execute on function private.defense_shield_hours(uuid) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Koniec ataku, łup, fale PvE i produkcja
-- ---------------------------------------------------------------------------------------------

-- Koniec ataku z `*_bank.sql`: Pogromca murów w łupie z PvP (14), Uczony w złocie z zamku-bota (16), tarcza Niezłomnego.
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
    -- przebieg 1: limit z PROTECTED_PERCENT = 50 bez Banku sprawdza łup z telefonu (starszy klient nie zna Banku); przebieg 2:
    -- ochrona magazynu obrońcy (#638, ADR 0144, attacks.defender_guarded, GUARD_PROTECTED_PERCENT = 60) i Bank obrońcy
    -- (#1041, złoto BANK_GOLD_LOOT_PERCENT = 90) liczą go jeszcze raz i przycinają
    for v_pass in 1 .. (case when a.defender_guarded or (i = 3 and v_bank) then 2 else 1 end) loop
      v_protected := case when v_pass = 2 and a.defender_guarded then 60 else 50 end;
      -- PROTECTED_PERCENT = 50, LOOT_PERCENT = 20; dzielenie całkowite jak BattleResult.compute_loot
      v_cap := v_stash * (100 - v_protected) / 100 * 20 / 100 * v_loot_pct / 100;
      -- Bank obrońcy (#1041): złoto ×90% przed perkami i doktryną atakującego; dzielenie całkowite jak
      -- BattleResult.compute_player_loot
      if v_pass = 2 and i = 3 and v_bank then
        v_cap := v_cap * 90 / 100;
      end if;
      -- Łupieżca (#32): LOOTER_LOOT_PERCENT = 115 tylko przy ataku na gracza, z perkiem zapisanym przy
      -- zatwierdzeniu planu (attacks.attacker_ruler_perk); dzielenie całkowite jak RulerPerks.pvp_loot
      if a.defender_id is not null and a.attacker_ruler_perk in (1, 8, 14) then
        v_cap := v_cap * 115 / 100;
      end if;
      -- Wódz (#872): WODZ_LOOT_PERCENT = 90 tylko przy ataku na gracza (po Łupieżcy, przed Kupiecką), z władcą zapisanym
      -- przy starcie (attacks.attacker_ruler); dzielenie całkowite jak Rulers.pvp_loot
      if a.defender_id is not null and a.attacker_ruler = 'wodz' then
        v_cap := v_cap * 90 / 100;
      end if;
      -- Kupiec (#39): MERCHANT = 10, MERCHANT_GOLD_PERCENT = 110 złota z zamku-bota (przed Kupiecką); jak RulerPerks.reward_gold
      if a.defender_id is null and i = 3 and a.attacker_ruler_perk in (10, 16) then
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

-- Łup z wyniku workera z `*_bank.sql`: Pogromca murów (14) i Uczony (16) jak w `end_attack`.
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
    -- PROTECTED_PERCENT = 50, a z ochroną magazynu obrońcy (#638, ADR 0144) GUARD_PROTECTED_PERCENT = 60
    v_loot[i + 1] := v_stash * (100 - case when a.defender_guarded then 60 else 50 end) / 100 * 20 / 100 * v_pct / 100;
    if v_repeat then
      v_loot[i + 1] := v_loot[i + 1] * 50 / 100;
    end if;
    -- Bank obrońcy (#1041): BANK_GOLD_LOOT_PERCENT = 90 złota, przed perkami i doktryną atakującego (jak w end_attack)
    if i = 3 and v_bank then
      v_loot[i + 1] := v_loot[i + 1] * 90 / 100;
    end if;
    -- Łupieżca (#32) tylko przy ataku na gracza
    if a.defender_id is not null and a.attacker_ruler_perk in (1, 8, 14) then
      v_loot[i + 1] := v_loot[i + 1] * 115 / 100;
    end if;
    -- Wódz (#872): jak w end_attack
    if a.defender_id is not null and a.attacker_ruler = 'wodz' then
      v_loot[i + 1] := v_loot[i + 1] * 90 / 100;
    end if;
    -- Kupiec (#39): jak w end_attack
    if a.defender_id is null and i = 3 and a.attacker_ruler_perk in (10, 16) then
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

-- Skutki ataku z wyniku workera (tryb enforce) z `*_abandoned_attack_verification.sql`: tarcza Niezłomnego.
create or replace function private.apply_attack_outcome(p_attack uuid)
returns boolean
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  a public.attacks%rowtype;
  v jsonb;
  v_loot integer[];
  v_percent bigint;
begin
  select * into a from public.attacks t where t.id = p_attack for update;
  if not found or a.outcome_applied_at is not null or a.verified_result is null
      or a.verification not in ('verified', 'mismatch') or a.status not in ('finished', 'abandoned') then
    return false;
  end if;
  v := a.verified_result;
  v_percent := (v ->> 'percent')::bigint;
  -- łup przed zmianą ataku: wyzwalacz kampanii (#413) podbija bots_beaten dopiero po niej, a powtórka
  -- zdobytego zamku-bota daje mniej łupu
  v_loot := private.attack_loot(a, (v ->> 'won')::boolean, v_percent, v -> 'survivors');

  update public.attacks t set
    -- #425: porzucony atak kończy się wynikiem workera, jakby gracz dokończył bitwę
    status = 'finished',
    finished_at = coalesce(t.finished_at, now()),
    result = jsonb_build_object('won', v -> 'won', 'percent', v -> 'percent', 'stars', v -> 'stars'),
    loot = v_loot,
    -- ruiny ma tylko obrońca-gracz; zamek-bot powstaje z seeda (#99)
    destroyed = case when a.defender_id is null then t.destroyed
      else array(select (x.value #>> '{}')::integer from jsonb_array_elements(v -> 'destroyed_ids') as x) end,
    outcome_applied_at = now()
  where t.id = a.id;

  if v_loot[1] + v_loot[2] + v_loot[3] + v_loot[4] > 0 then
    perform private.add_loot_pending(a.attacker_id,
      array[v_loot[1], v_loot[2], v_loot[3], v_loot[4]]::bigint[]);
    if a.defender_id is not null then
      perform private.add_loot_pending(a.defender_id,
        array[-v_loot[1], -v_loot[2], -v_loot[3], -v_loot[4]]::bigint[]);
    end if;
  end if;
  if a.defender_id is not null and v_percent >= 30 then
    insert into public.shields as s (player_id, until)
    values (a.defender_id, now() + make_interval(hours => private.defense_shield_hours(a.defender_id)))
    on conflict (player_id) do update set until = greatest(s.until, excluded.until);
  end if;
  return true;
end;
$$;
revoke all on function private.apply_attack_outcome(uuid) from public, anon, authenticated, service_role;

-- Koniec fali PvE z `*_pve_endless_rewards.sql`: Uczony daje +10% złota jak Kupiec (16).
create or replace function public.end_wave(p_player uuid, p_run uuid, p_won boolean)
returns table (
  status text,
  wave smallint,
  reward integer[],
  goods jsonb,
  reward_wave smallint
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  r public.pve_wave_runs%rowtype;
  v_reward integer[] := array[0, 0, 0, 0];
  v_goods jsonb := '{}';
  v_reward_wave integer;
  v_min interval;
begin
  -- blokada gracza przed falą: ta sama kolejność co w begin_wave
  perform 1 from public.players p where p.id = p_player for update;
  select * into r from public.pve_wave_runs t
  where t.id = p_run and t.player_id = p_player
  for update;
  if not found then
    raise exception 'wave_not_found' using errcode = 'P0001';
  end if;
  -- ponowienie po błędzie sieci: zapisany wynik
  if r.status <> 'started' then
    return query select r.status, r.wave, r.reward, r.goods, r.reward_wave;
    return;
  end if;
  -- WAVE_DEADLINE_S = 600
  if now() - r.started_at > interval '600 seconds' then
    update public.pve_wave_runs t set status = 'abandoned', finished_at = now() where t.id = r.id;
    return query select 'abandoned'::text, r.wave, null::integer[], '{}'::jsonb, null::smallint;
    return;
  end if;
  if p_won is null then
    raise exception 'bad_result' using errcode = 'P0001';
  end if;
  if p_won then
    -- WAVE_MIN_S = 5; ENDLESS_MIN_S = 30 po samouczku
    v_min := case when r.wave >= 5 then interval '30 seconds' else interval '5 seconds' end;
    if now() - r.started_at < v_min then
      raise exception 'wave_too_fast' using errcode = 'P0001';
    end if;
    -- fala poniżej postępu (nagrodzona w międzyczasie) wygrywa bez nagrody
    if r.wave >= private.pve_progress(p_player) then
      if r.wave < 5 then
        v_reward := private.pve_wave_reward(r.wave);
        -- Kupiec (#39): MERCHANT_GOLD_PERCENT złota z nagrody (przed Kupiecką), z perkiem z zamku na serwerze
        if private.castle_ruler_perk((select c.data from public.castles c where c.player_id = p_player)) in (10, 16) then
          v_reward[4] := v_reward[4] * 110 / 100;
        end if;
        -- Kupiecka (#107): MERCHANT_GOLD_PERCENT złota z nagrody, z doktryną z zamku na serwerze w chwili końca fali
        if private.castle_doctrine((select c.data from public.castles c where c.player_id = p_player)) = 2 then
          v_reward[4] := v_reward[4] * 110 / 100;
        end if;
        perform private.add_loot_pending(p_player, v_reward::bigint[]);
      elsif (select count(*) from public.pve_wave_runs t
          where t.player_id = p_player and t.reward_wave is not null
            and t.finished_at > now() - interval '24 hours') < 5 then
        -- licznik serwera (ADR 0104): kolejna nagradzana fala, nie wyżej niż fala z telefonu
        v_reward_wave := least(r.wave, 5 + coalesce((select e.rewarded from private.pve_endless_progress e
          where e.player_id = p_player), 0));
        v_reward := private.pve_wave_reward(v_reward_wave);
        v_goods := private.pve_wave_goods(v_reward_wave);
        perform private.add_loot_pending(p_player, v_reward::bigint[]);
        perform private.add_goods_pending(p_player, v_goods);
        insert into private.pve_endless_progress as e (player_id, rewarded) values (p_player, 1)
        on conflict (player_id) do update set rewarded = least(e.rewarded + 1, 9994), updated_at = now();
      end if;
    end if;
  end if;
  update public.pve_wave_runs t
  set status = case when p_won then 'won' else 'lost' end, reward = v_reward, goods = v_goods,
    reward_wave = v_reward_wave::smallint, finished_at = now()
  where t.id = r.id;
  return query select case when p_won then 'won' else 'lost' end::text, r.wave, v_reward, v_goods,
    v_reward_wave::smallint;
end;
$$;
revoke all on function public.end_wave(uuid, uuid, boolean) from public, anon, authenticated;
grant execute on function public.end_wave(uuid, uuid, boolean) to service_role;

-- Górny limit produkcji z `*_age_six_balance.sql`: Uczony jak Gospodarny (16).
create or replace function private.production_max(p_old jsonb, p_new jsonb)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  with b as (select * from private.buildings_max(p_old, p_new)),
  raw as (
    select r, (array[20, 20, 20, 0])[r + 1] + coalesce((select sum((p.v -> 1 ->> (b.level - 1))::bigint)
        from b join jsonb_each('{"4": [0, [54, 81, 108, 144, 180, 216, 252, 297, 342, 396, 450, 513, 576, 648, 720, 801, 882, 972, 1062, 1161, 1260, 1368, 1476, 1593, 1710, 1836, 1962, 2097, 2232, 2376]], "16": [2, [36, 54, 72, 99, 126, 153, 180, 207, 243, 279, 315, 360, 405, 459, 513, 567, 630, 693, 765, 837, 909, 990, 1071, 1161, 1251, 1350, 1449, 1557, 1665, 1782]], "28": [2, [54, 81, 108, 144, 180, 216, 252, 297, 342, 396, 450, 513, 576, 648, 720, 801, 882, 972, 1062, 1161, 1260, 1368, 1476, 1593, 1710, 1836, 1962, 2097, 2232, 2376]], "30": [1, [36, 54, 72, 99, 126, 153, 180, 207, 243, 279, 315, 360, 405, 459, 513, 567, 630, 693, 765, 837, 909, 990, 1071, 1161, 1251, 1350, 1449, 1557, 1665, 1782]]}'::jsonb) p(k, v)
          on p.k = b.kind::text and (p.v ->> 0)::integer = r), 0) as amount
    from generate_series(0, 3) r
  ), bonus as (
    select r, coalesce((select sum((t.v ->> 1)::integer
          + 5 * (greatest(private.tech_level(p_old, t.k), private.tech_level(p_new, t.k)) - 1))
        from jsonb_each('{"G1": [0, 20], "G12": [1, 25], "G2": [2, 15], "G8": [2, 25]}'::jsonb) t(k, v)
        where (t.v ->> 0)::integer = r
          and greatest(private.tech_level(p_old, t.k), private.tech_level(p_new, t.k)) >= 1), 0)
      + case when private.castle_ruler_perk(p_old) in (3, 4, 10, 16) or private.castle_ruler_perk(p_new) in (3, 4, 10, 16)
          then 10 else 0 end
      -- Starosta (#872): STAROSTA_PRODUCTION_BONUS = 15 do drewna i kamienia, z władcy w nowym zapisie (ruler_locked
      -- odrzuca zapis z władcą innym niż wybór na sezon)
      + case when r in (0, 1) and private.castle_ruler(p_new) = 'starosta' then 15 else 0 end
      + case when r = 2 then private.mill_food_percent((select max(b.level) from b where b.kind = 32)) else 0 end as percent
    from generate_series(0, 3) r
  )
  select array(
    select raw.amount * (100 + bonus.percent) / 100
      -- HUNTER_FOOD = 2 na cykl, 6 cykli na godzinę na poziomie 1 razy LEVEL_PERCENT
      + case when raw.r = 2 then coalesce((select sum(2 * (6 * (array[100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250, 1350, 1450, 1550, 1650, 1750, 1850, 1950, 2050, 2150, 2250, 2350, 2450, 2550, 2650, 2750])[b.level] / 100))
          from b where b.kind = 6), 0) else 0 end
    from raw join bonus on bonus.r = raw.r
    order by raw.r)::bigint[]
$$;
revoke all on function private.production_max(jsonb, jsonb) from public, anon, authenticated;

-- Produkcja żywności z `*_age_six_balance.sql`: Uczony jak Gospodarny (16).
create or replace function private.food_production(p_castle jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select ((20 + coalesce((select sum(case b.kind
          when 16 then (array[36, 54, 72, 99, 126, 153, 180, 207, 243, 279, 315, 360, 405, 459, 513, 567, 630, 693, 765, 837, 909, 990, 1071, 1161, 1251, 1350, 1449, 1557, 1665, 1782])[b.level]
          when 28 then (array[54, 81, 108, 144, 180, 216, 252, 297, 342, 396, 450, 513, 576, 648, 720, 801, 882, 972, 1062, 1161, 1260, 1368, 1476, 1593, 1710, 1836, 1962, 2097, 2232, 2376])[b.level]
          else 0 end)
        from private.castle_buildings(p_castle) b where b.kind in (16, 28) and b.level >= 1), 0))
      * (100 + case when private.tech_level(p_castle, 'G2') >= 1
          then 15 + 5 * (private.tech_level(p_castle, 'G2') - 1) else 0 end
        + case when private.tech_level(p_castle, 'G8') >= 1 then 25 else 0 end
        + case when private.castle_ruler_perk(p_castle) in (3, 4, 10, 16) then 10 else 0 end
        + private.mill_food_percent((select max(b.level) from private.castle_buildings(p_castle) b where b.kind = 32)))
      / 100)::integer
$$;
revoke all on function private.food_production(jsonb) from public, anon, authenticated;
