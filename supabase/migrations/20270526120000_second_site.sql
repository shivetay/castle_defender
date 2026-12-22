-- Drugi plac budowy (U6, #1250), ADR 0216: dwie budowy naraz.
--
-- 1. Drzewko i koszt badań: U6 (epoka III, wymaga U4) w `private.tech_tree` i `private.research_tech`; koszt i czas ×3
--    (`TechTree.COST_FACTOR`), bez złota. Obie funkcje to najnowsze wersje z `20270526110000_battle_horns.sql`.
--    TECH_TREE = {"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A26": [4, ["A22"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A27": [4, ["A15"]], "A17": [4, ["A15"]], "A16": [4, ["A14"]], "A32": [4, ["A16"]], "A19": [5, ["A17"]], "A29": [5, ["A17"]], "A18": [5, ["A16"]], "A20": [5, ["A18"]], "A37": [5, ["A18"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "A65": [3, ["A62"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O31": [3, ["O28"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O16": [4, ["O12", "O14"]], "O17": [4, ["O14"]], "O19": [4, ["O16", "O17"]], "O20": [5, ["O19"]], "O21": [5, ["O17"]], "O22": [5, ["O19"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G7": [2, ["G5"]], "G8": [2, ["G5"]], "G9": [2, ["G7"]], "G10": [3, ["A12"]], "G12": [3, ["G4"]], "G33": [3, ["G32", "G12"]], "G13": [4, ["G10", "G23"]], "G14": [4, ["G9"]], "G15": [4, ["G33", "G13", "G7"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "G34": [3, ["G27"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U4": [1, ["U1"]], "U5": [2, ["U3"]], "U6": [2, ["U4"]], "U13": [2, ["U2", "U3"]], "U7": [2, ["U2", "U13"]], "U8": [3, ["U5"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "U17": [3, ["U16"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S4": [1, ["S2"]], "S6": [2, ["S4"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]], "S8": [3, ["S5"]]}
-- 2. `private.builders`: 2 place z U6 w zapisie, bez U6 jeden (BUILDERS = 1, MAX_BUILDERS = 2).
-- 3. `private.castle_buildings_problem` (z `20270521100000_covered_way.sql`): zleceń najwyżej place + 3 + kupione miejsca.
-- 4. `private.check_castle_buildings` (z `20270520100000_guilds_manufactories.sql`): czas od poprzedniego zapisu × place,
--    a kredyt do czasu wszystkich zleceń w toku (`private.queue_running_ms`), nie tylko pierwszego.
-- 5. `private.ad_build_minutes`: procent liczy się od budowy, której zostało więcej, bo tę skraca gra.
--
-- Serwer zna tylko łączny czas budów, więc z U6 nie odróżni jednej budowy dwa razy szybszej od dwóch naraz. Suma pracy
-- jest taka sama jak u uczciwego gracza z dwiema budowami.

create or replace function private.tech_tree()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A26": [4, ["A22"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A27": [4, ["A15"]], "A17": [4, ["A15"]], "A16": [4, ["A14"]], "A32": [4, ["A16"]], "A19": [5, ["A17"]], "A29": [5, ["A17"]], "A18": [5, ["A16"]], "A20": [5, ["A18"]], "A37": [5, ["A18"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "A65": [3, ["A62"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O31": [3, ["O28"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O16": [4, ["O12", "O14"]], "O17": [4, ["O14"]], "O19": [4, ["O16", "O17"]], "O20": [5, ["O19"]], "O21": [5, ["O17"]], "O22": [5, ["O19"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G7": [2, ["G5"]], "G8": [2, ["G5"]], "G9": [2, ["G7"]], "G10": [3, ["A12"]], "G12": [3, ["G4"]], "G33": [3, ["G32", "G12"]], "G13": [4, ["G10", "G23"]], "G14": [4, ["G9"]], "G15": [4, ["G33", "G13", "G7"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "G34": [3, ["G27"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U4": [1, ["U1"]], "U5": [2, ["U3"]], "U6": [2, ["U4"]], "U13": [2, ["U2", "U3"]], "U7": [2, ["U2", "U13"]], "U8": [3, ["U5"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "U17": [3, ["U16"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S4": [1, ["S2"]], "S6": [2, ["S4"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]], "S8": [3, ["S5"]]}'::jsonb
$$;
revoke all on function private.tech_tree() from public, anon, authenticated;
grant execute on function private.tech_tree() to service_role;

create or replace function private.research_tech()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [100, 50, 50, 0, 60000], "A2": [100, 50, 50, 0, 60000], "A3": [160, 50, 140, 0, 126000], "A4": [125, 40, 110, 0, 93000], "A7": [310, 100, 275, 0, 252000], "A21": [195, 65, 175, 0, 159000], "A38": [160, 50, 140, 0, 126000], "A39": [90, 30, 80, 0, 60000], "A40": [125, 40, 110, 0, 93000], "A41": [160, 50, 140, 0, 126000], "A42": [125, 40, 110, 0, 93000], "A43": [160, 50, 140, 0, 126000], "A44": [195, 65, 175, 0, 159000], "A45": [195, 65, 175, 0, 159000], "A35": [125, 40, 110, 0, 93000], "A5": [605, 200, 540, 0, 3060000], "A6": [565, 185, 500, 0, 2790000], "A22": [725, 240, 645, 0, 3870000], "A46": [685, 225, 610, 0, 3600000], "A47": [565, 185, 500, 0, 2790000], "A36": [605, 200, 540, 0, 3060000], "A64": [725, 240, 645, 0, 3870000], "A48": [3725, 1240, 3310, 0, 20160000], "A49": [3885, 1295, 3455, 0, 21240000], "A50": [3885, 1295, 3455, 0, 21240000], "A51": [4695, 1565, 4175, 0, 26640000], "A8": [4050, 1350, 3600, 0, 22320000], "A23": [4210, 1400, 3740, 0, 23400000], "A11": [2915, 970, 2590, 0, 15480000], "A9": [2430, 810, 2160, 0, 12240000], "A12": [4615, 1535, 4100, 10, 24264000], "A10": [2590, 860, 2300, 0, 13320000], "A30": [2430, 810, 2160, 0, 12240000], "A24": [13605, 4535, 12095, 0, 37440000], "A52": [11660, 3885, 10365, 0, 30960000], "A53": [14900, 4965, 13245, 0, 41760000], "A54": [12960, 4320, 11520, 0, 35280000], "A55": [14255, 4750, 12670, 0, 39600000], "A13": [11015, 3670, 9790, 0, 28800000], "A14": [13605, 4535, 12095, 0, 36720000], "A25": [11015, 3670, 9790, 0, 28800000], "A56": [59615, 19870, 52990, 0, 52200000], "A57": [59615, 19870, 52990, 0, 52200000], "A26": [49245, 16415, 43775, 0, 41400000], "A15": [46655, 15550, 41470, 0, 38700000], "A58": [57020, 19005, 50685, 0, 48600000], "A27": [57020, 19005, 50685, 0, 48600000], "A17": [57020, 19005, 50685, 0, 48600000], "A16": [49245, 16415, 43775, 0, 41400000], "A32": [59615, 19870, 52990, 0, 51300000], "A19": [207360, 69120, 184320, 0, 52920000], "A29": [207360, 69120, 184320, 0, 52920000], "A18": [207360, 69120, 184320, 0, 52920000], "A20": [248830, 82940, 221180, 0, 64800000], "A37": [248830, 82940, 221180, 0, 64800000], "A60": [90, 30, 80, 0, 60000], "A61": [565, 185, 500, 0, 2790000], "A62": [2430, 810, 2160, 0, 12240000], "A63": [3725, 1240, 3310, 0, 20160000], "A65": [10365, 3455, 9215, 0, 26640000], "O1": [90, 150, 60, 0, 90000], "O2": [60, 100, 40, 0, 60000], "O3": [80, 140, 55, 0, 93000], "O25": [100, 50, 50, 0, 60000], "O23": [60, 100, 40, 0, 60000], "O24": [375, 630, 250, 0, 2790000], "O28": [1620, 2700, 1080, 0, 12240000], "O29": [2480, 4140, 1655, 0, 20160000], "O31": [6910, 11520, 4605, 0, 26640000], "O4": [405, 675, 270, 0, 3060000], "O5": [375, 630, 250, 0, 2790000], "O30": [375, 630, 250, 0, 2790000], "O6": [1725, 2880, 1150, 0, 13320000], "O7": [2160, 3600, 1440, 0, 17280000], "O8": [2160, 3600, 1440, 0, 17280000], "O9": [2375, 3960, 1580, 0, 19440000], "O10": [2375, 3960, 1580, 0, 19440000], "O26": [2160, 3600, 1440, 0, 17280000], "O27": [2590, 4320, 1725, 0, 21240000], "O11": [7340, 12240, 4895, 0, 28800000], "O12": [7775, 12960, 5180, 0, 30960000], "O13": [9070, 15120, 6045, 0, 36720000], "O14": [16200, 27000, 10800, 15, 66960000], "O15": [34560, 57600, 23040, 0, 44100000], "O16": [39740, 66240, 26495, 0, 52200000], "O17": [34560, 57600, 23040, 0, 44100000], "O19": [67390, 112320, 44925, 20, 89100000], "O20": [158975, 264960, 105980, 0, 62640000], "O21": [145150, 241920, 96765, 0, 56160000], "O22": [158975, 264960, 105980, 0, 62640000], "G1": [100, 50, 50, 0, 90000], "G2": [100, 50, 50, 0, 60000], "G18": [100, 50, 50, 0, 60000], "G19": [140, 70, 70, 0, 93000], "G20": [140, 70, 70, 0, 93000], "G21": [100, 50, 50, 0, 60000], "G24": [140, 70, 70, 0, 93000], "G4": [140, 70, 70, 0, 93000], "G28": [100, 50, 50, 0, 60000], "G30": [270, 135, 135, 0, 189000], "G5": [630, 315, 315, 0, 2790000], "G6": [1010, 505, 505, 5, 4590000], "G29": [675, 335, 335, 0, 3060000], "G31": [1350, 675, 675, 5, 6480000], "G22": [2520, 1260, 1260, 0, 11160000], "G23": [3420, 1710, 1710, 0, 16200000], "G32": [7020, 3510, 3510, 10, 35064000], "G7": [2700, 1350, 1350, 0, 12240000], "G8": [2700, 1350, 1350, 0, 12240000], "G9": [3420, 1710, 1710, 0, 16200000], "G10": [12240, 6120, 6120, 0, 28800000], "G12": [10800, 5400, 5400, 0, 24480000], "G33": [27000, 13500, 13500, 15, 67968000], "G13": [63360, 31680, 31680, 0, 49500000], "G14": [48960, 24480, 24480, 0, 36000000], "G15": [112320, 56160, 56160, 20, 89100000], "G25": [100, 50, 50, 0, 60000], "G26": [630, 315, 315, 0, 2790000], "G27": [2700, 1350, 1350, 0, 12240000], "G34": [11520, 5760, 5760, 0, 26640000], "U1": [40, 30, 130, 0, 60000], "U2": [40, 30, 130, 0, 60000], "U3": [250, 185, 815, 0, 2790000], "U4": [250, 185, 815, 0, 2790000], "U5": [1080, 810, 3510, 0, 12240000], "U6": [3240, 2430, 10530, 0, 36720000], "U13": [1150, 860, 3740, 0, 13320000], "U7": [1440, 1080, 4680, 0, 17280000], "U8": [4605, 3455, 14975, 0, 26640000], "U14": [40, 30, 130, 0, 60000], "U15": [250, 185, 815, 0, 2790000], "U16": [1080, 810, 3510, 0, 12240000], "U17": [4605, 3455, 14975, 0, 26640000], "S1": [50, 30, 120, 0, 60000], "S2": [50, 30, 120, 0, 60000], "S3": [315, 185, 755, 0, 2790000], "S4": [315, 185, 755, 0, 2790000], "S6": [1350, 810, 3240, 0, 12240000], "S5": [1350, 810, 3240, 0, 12240000], "S14": [5130, 3075, 12310, 0, 48600000], "S8": [5760, 3455, 13820, 0, 26640000]}'::jsonb
$$;
revoke all on function private.research_tech() from public, anon, authenticated;

-- Ile budów trwa naraz (BuildConfig.builders).
create function private.builders(p_castle jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case when private.tech_done(p_castle, 'U6') then 2 else 1 end
$$;
revoke all on function private.builders(jsonb) from public, anon, authenticated;
-- `castle_buildings_problem` sprawdza zamek także przy starcie ataku jako service_role
grant execute on function private.builders(jsonb) to service_role;

-- Czas zlecenia na miejscu `p_pos` kolejki (od 0); 0, gdy go nie ma. Nowy rodzaj budynku dopisujesz tutaj.
create function private.queue_order_ms(p_castle jsonb, p_pos integer)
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
            when b.kind in (43, 44, 62, 64, 65) then 16 when b.kind in (51, 52, 66, 67) then 21 when b.kind in (58, 59, 60, 61) then 26 when b.kind = 54 then 4 when b.kind = 55 then 10 else 1 end then 200 else 100 end / 100
        else private.build_time_ms(b.kind, v.level) end
      * (1 + coalesce((select cardinality(s.extra_ids) from private.segment_orders(p_castle) s where s.pos = p_pos), 0))
    from (select p_castle -> 'queue' -> 'orders' -> p_pos as o) q
    cross join lateral (select private.json_int(q.o -> 'level', 1, 30) as level) v
    join private.castle_levels(p_castle) b on b.id = private.json_int(q.o -> 'building_id', 1, 2147483647)
    where jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'), 0)
$$;
revoke all on function private.queue_order_ms(jsonb, integer) from public, anon, authenticated;

-- Czas pierwszego zlecenia w kolejce.
create or replace function private.queue_head_ms(p_castle jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select private.queue_order_ms(p_castle, 0)
$$;
revoke all on function private.queue_head_ms(jsonb) from public, anon, authenticated;

-- Łączny czas zleceń w toku: pierwsze, a z U6 dwa pierwsze.
create function private.queue_running_ms(p_castle jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select sum(private.queue_order_ms(p_castle, p.pos))::bigint
  from generate_series(0, private.builders(p_castle) - 1) as p(pos)
$$;
revoke all on function private.queue_running_ms(jsonb) from public, anon, authenticated;

-- Ile w chwili zapisu zostało tej z budów w toku, której zostało najwięcej (ms). Początek i czas trwania podaje telefon,
-- razem z chwilą zapisu na tym samym zegarze (`economy.last_update_ms`), więc zegar telefonu nie ma znaczenia. Wynik nie
-- przekracza czasu zlecenia z tabel serwera; brak pól to cały czas zlecenia.
create function private.longest_build_left_ms(p_castle jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce(max(least(private.queue_order_ms(p_castle, p.pos), greatest(0, coalesce(
      private.json_int(q.o -> 'start_ms', 0, 9007199254740991) + private.json_int(q.o -> 'duration_ms', 0, 9007199254740991)
        - private.json_int(p_castle -> 'economy' -> 'last_update_ms', 0, 9007199254740991),
      9007199254740991)))), 0)::bigint
  from generate_series(0, private.builders(p_castle) - 1) as p(pos)
  cross join lateral (select p_castle -> 'queue' -> 'orders' -> p.pos as o) q
$$;
revoke all on function private.longest_build_left_ms(jsonb) from public, anon, authenticated;

-- Minuty skrócenia o `p_percent` procent pozostałego czasu budowy, najmniej `p_min`. Z jednym placem jak dotąd (czas
-- zlecenia minus kredyt). Z dwoma kredyt jest wspólny dla obu budów, więc liczy się ta, której zostało więcej.
create or replace function private.ad_build_minutes(p_player uuid, p_percent integer, p_min integer)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select greatest(p_min, ceil(greatest(
      case when private.builders(c.data) > 1 then private.longest_build_left_ms(c.data)
        else private.queue_head_ms(c.data) - c.build_credit_ms end
      - extract(epoch from now() - c.updated_at) * 1000, 0) * p_percent / 100.0 / 60000)::integer)
  from public.castles c where c.player_id = p_player
$$;
revoke all on function private.ad_build_minutes(uuid, integer, integer) from public, anon, authenticated;
grant execute on function private.ad_build_minutes(uuid, integer, integer) to service_role;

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
  -- (#1085: GLACIS = 58, CASEMATE = 59, REDOUBT = 60, LUNETTE = 61) od 26 (VI.1)
  if exists (select 1 from private.castle_levels(p_castle) b
      where (b.kind in (51, 52, 66, 67) and b.level between 1 and 20) or (b.kind in (58, 59, 60, 61) and b.level between 1 and 25)) then
    return 'bad_building';
  end if;
  -- Bastion (#959, ADR 0139): dokładnie 8 pól [id, rodzaj, poziom, x, y, 2, 2, grot], grot 0..7 (BuildingTypes.Facing);
  -- Stok (#1085, ADR 0180) i Droga kryta (#1257, ADR 0210): 7 pól i 1×1, a Kazamata, Reduta, Fort zewnętrzny i Rawelin (#1256) 7 pól i 2×2 (grot Fortu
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
          else false end) then
    return 'bad_building';
  end if;
  -- Bastion (#959), Kazamata, Reduta, Fort zewnętrzny (#1085) i Rawelin (#1256): ich 2×2 nie zachodzi na żaden inny wpis zabudowy (BuildGrid.place stawia tylko na wolnych kratkach,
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
      where b.kind in (52, 59, 60, 61, 66) and b.x0 is not null and b.y0 is not null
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
  -- każdy poziom do V.5 (w epoce VI dalej 14); przed epoką rodzaju żadnego
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind in (52, 59, 60, 61, 66, 67)
      group by b.kind
      having count(*) > case
        when b.kind = 52 then (case when v_manor >= 21 then 2 + (least(v_manor, 25) - 21) else 0 end)
        when b.kind = 66 then (case when v_manor >= 21 then 1 + (least(v_manor, 25) - 21) / 2 else 0 end)
        when b.kind = 67 then (case when v_manor >= 21 then 6 + 2 * (least(v_manor, 25) - 21) else 0 end)
        when v_manor < 26 then 0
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

create or replace function private.check_castle_buildings()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_problem text;
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  v_player boolean := v_role in ('authenticated', 'anon');
  v_same boolean := tg_op = 'UPDATE' and v_role in ('authenticated', 'anon')
    and private.castle_parts_same(old.data, new.data, array['grid', 'queue', 'research']);
  v_old jsonb;
  v_avail numeric;
  v_need bigint := 0;
  v_bonus bigint;
  v_elapsed numeric;
  v_credit bigint;
begin
  if not v_same then
    v_problem := private.castle_buildings_problem(new.data);
    if v_problem is not null then
      raise exception '%', v_problem using errcode = 'PT422';
    end if;
  end if;
  -- serwer (service_role, migracje) pisze stan zaufany; limit czasu dotyczy gracza
  if not v_player then
    return new;
  end if;
  -- skrócenie budowy ze sklepu (#577); błąd zapisu cofa też skasowanie
  delete from private.castle_build_bonus b where b.player_id = new.player_id returning b.ms into v_bonus;
  -- tylko do logu w check_castle_resources (ten sam zapis, ta sama transakcja)
  perform set_config('castle.shop_bonus_ms', coalesce(v_bonus, 0)::text, true);
  if tg_op = 'INSERT' then
    v_old := private.start_buildings(new.data);
    -- INSERT_GRACE = 6 godzin
    select extract(epoch from now() - coalesce(p.castle_reset_at, p.created_at)) * 1000 * private.builders(new.data) + 6 * 3600 * 1000 into v_avail
    from public.players p where p.id = new.player_id;
    v_avail := coalesce(v_avail, 6 * 3600 * 1000);
  else
    v_old := old.data;
    v_elapsed := extract(epoch from now() - old.updated_at) * 1000;
    v_credit := old.build_credit_ms;
    -- dwa place budowy (U6, ADR 0216): czas od poprzedniego zapisu liczy się na każdym z nich, także w zapisie,
    -- w którym U6 dopiero się skończyło (jak skrócenie w ADR 0209)
    v_avail := v_elapsed * private.builders(new.data) + v_credit + coalesce(v_bonus, 0);
  end if;
  if not v_same then
    if private.locked_new_building(v_old, new.data) then
      raise exception 'building_locked' using errcode = 'PT422';
    end if;
    -- limit budynków produkcji i Magazynu (#1025): nowy budynek rodzaju ponad limit epoki Dworu z kupionymi miejscami
    if private.building_limit_problem(v_old, new.data, new.building_slots) then
      raise exception 'building_limit' using errcode = 'PT422';
    end if;
    -- BUILDER_TIME_PERCENT = 90; TOLERANCE = 5 minut łącznie (kredyt najwyżej -5 minut)
    -- technologie z zapisu: Cechy rzemieślnicze i Manufaktury (`private.build_time_cut`, ADR 0209)
    v_need := private.build_need_ms(v_old, new.data) * 90 * (100 - private.build_time_cut(new.data)) / 10000;
    if v_avail - v_need < -5 * 60 * 1000 then
      -- szczegóły tylko do logu serwera (LOG nie idzie do klienta, a log zostaje mimo wycofania zapisu)
      raise log 'build_too_fast need_ms=% avail_ms=% elapsed_ms=% credit_ms=% shop_bonus_ms=% tolerance_ms=% op=%',
        v_need, round(v_avail), coalesce(round(v_elapsed)::text, '-'), coalesce(v_credit::text, '-'),
        coalesce(v_bonus, 0), 5 * 60 * 1000, lower(tg_op);
      raise exception 'build_too_fast' using errcode = 'PT422';
    end if;
  end if;
  new.build_credit_ms := least(v_avail - v_need, private.queue_running_ms(new.data))::bigint;
  return new;
end;
$$;
revoke all on function private.check_castle_buildings() from public, anon, authenticated;
