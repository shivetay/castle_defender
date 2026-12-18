-- #1084: szkielet epoki VI (ADR 0182). Serwer powtarza liczby gry dla poziomów 26–30 (epoka VI, VI.1–VI.5) i przejście
-- V → VI, a Dworu nie wpuszcza do epoki, która nie jest jeszcze otwarta.
--
-- - `private.open_ages` = OPEN_COUNT = 4: nowy poziom Dworu ponad 20 (w zabudowie albo w kolejce) odrzuca
--   `private.locked_new_building` (kod `building_locked`), tak samo przejście V → VI. Dotąd zamkniętej epoki pilnowała tylko
--   gra. Ta sama liczba ogranicza fale po samouczku (`private.pve_endless_wave`);
-- - epoka zamku (`private.castle_age`): 5 (epoka VI) przy Dworze 26+ i zbadanych O1, G1, A7, G6, A12, O14 i O19.
--   TRANSITION_TECHS V → VI = ["O19", "G15"]: zapis z Dworem 26+ bez O19 to `age_locked`, a G15 wymaga tylko nowe przejście.
--   Poziom ponad MAX_TOTAL_LEVEL = 30 to `bad_building`. Donżon stoi na pierwszym poziomie epoki: 1, 6, 11, 16, 21 albo 26;
-- - drzewko z O16 Rawelin i O19 System fortów zewnętrznych:
--   TECH_TREE = {"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O16": [4, ["O12", "O14"]], "O17": [4, ["O14"]], "O19": [4, ["O16", "O17"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G7": [2, ["G5"]], "G8": [2, ["G5"]], "G10": [3, ["A12"]], "G12": [3, ["G4"]], "G33": [3, ["G32", "G12"]], "G13": [4, ["G10", "G23"]], "G15": [4, ["G33", "G13", "G7"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U5": [2, ["U3"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S4": [1, ["S2"]], "S6": [2, ["S4"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]], "S8": [3, ["S5"]]}
-- - G15 jest technologią kluczową, więc kosztuje ×1,5 i 20 zł (ADR 0125, ADR 0175). Stara cena G15 wypada z ulgi
--   `private.research_old_price`, bo epoka V jest zamknięta i nikt jej jeszcze nie zbadał;
-- - koszt i czas budowy (BuildConfig):
--   BUILD_COST = {"0": [10, 0, 10, 0], "1": [20, 0, 5, 0], "2": [60, 20, 20, 0], "3": [120, 40, 40, 0], "4": [80, 0, 30, 0], "6": [60, 0, 20, 0], "7": [80, 20, 20, 0], "8": [100, 20, 30, 0], "9": [80, 20, 20, 0], "10": [60, 0, 20, 0], "11": [100, 0, 30, 0], "12": [80, 10, 20, 0], "13": [90, 0, 30, 0], "14": [60, 40, 10, 0], "15": [30, 0, 20, 0], "16": [70, 0, 10, 0], "17": [100, 20, 40, 0], "18": [100, 20, 40, 0], "19": [140, 30, 40, 0], "20": [120, 10, 40, 0], "21": [150, 60, 40, 0], "22": [120, 20, 40, 10], "24": [100, 40, 30, 0], "25": [100, 40, 0, 0], "26": [5, 0, 15, 0], "27": [60, 40, 40, 0], "28": [60, 0, 20, 0], "29": [40, 30, 10, 0], "30": [100, 0, 30, 0], "31": [100, 20, 30, 0], "32": [120, 60, 20, 0], "34": [80, 20, 20, 0], "35": [100, 40, 30, 0], "36": [100, 60, 30, 0], "37": [110, 70, 30, 0], "38": [100, 60, 30, 0], "39": [10, 20, 15, 0], "40": [30, 0, 10, 0], "41": [130, 60, 40, 0], "42": [60, 40, 10, 0], "43": [120, 80, 30, 0], "44": [120, 80, 30, 0], "46": [100, 20, 40, 0], "47": [100, 20, 40, 0], "48": [20, 0, 10, 0], "49": [80, 0, 20, 0], "51": [120, 80, 30, 0], "52": [150, 120, 80, 10], "53": [80, 60, 20, 0], "54": [90, 60, 40, 0], "55": [100, 80, 40, 0], "56": [60, 20, 20, 0], "57": [80, 40, 20, 0]}
--   COST_PERCENT = [100, 150, 250, 400, 600, 850, 1150, 1500, 1950, 2500, 3200, 4000, 5000, 6200, 7600, 9300, 11300, 13700, 16500, 19800, 23800, 28600, 34300, 41200, 49400, 59300, 71200, 85400, 102500, 123000]
--   TIME_MULT = [1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700, 9000, 10300, 11700, 13300, 15000]
--   umocnienia w epoce VI (FORT_TIME_PERCENT = 50): 4395 + (TIME_MULT − 8700) * 50 / 100 (×4545, 5195, 5895, 6695, 7545)
--   MANOR_COST = [[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [9000, 7600, 7600, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [27600, 22900, 22900, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [75500, 62200, 62200, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [148000, 122000, 122000, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [368000, 303000, 303000, 0]]
--   MANOR_TIME_S = [0, 0, 0, 0, 0, 0, 0, 0, 0, 36000, 0, 0, 0, 0, 93600, 0, 0, 0, 0, 180000, 0, 0, 0, 0, 309600, 0, 0, 0, 0, 504000]
-- - limity budynków (COUNT_LIMITS): PRODUCER_LIMIT = [4, 6, 8, 10, 12, 14], WAREHOUSE_LIMIT = [5, 6, 7, 8, 9, 10],
--   CRAFT_LIMIT = [4, 4, 4, 4, 4, 4], Bastiony dalej 6;
-- - budynki złota mają 18 poziomów (3 na epokę), Kopalnia złota także w `castle_tax.mine_level`;
-- - premie poziomów do MAX_TOTAL_LEVEL = 30 (`private.castle_buildings` przycina poziom do 0..30):
--   PRODUCTION = {"4": [0, [54, 81, 108, 144, 180, 216, 252, 297, 342, 396, 450, 513, 576, 648, 720, 801, 882, 972, 1062, 1161, 1260, 1368, 1476, 1593, 1710, 1836, 1962, 2097, 2232, 2376]], "16": [2, [36, 54, 72, 99, 126, 153, 180, 207, 243, 279, 315, 360, 405, 459, 513, 567, 630, 693, 765, 837, 909, 990, 1071, 1161, 1251, 1350, 1449, 1557, 1665, 1782]], "28": [2, [54, 81, 108, 144, 180, 216, 252, 297, 342, 396, 450, 513, 576, 648, 720, 801, 882, 972, 1062, 1161, 1260, 1368, 1476, 1593, 1710, 1836, 1962, 2097, 2232, 2376]], "30": [1, [36, 54, 72, 99, 126, 153, 180, 207, 243, 279, 315, 360, 405, 459, 513, 567, 630, 693, 765, 837, 909, 990, 1071, 1161, 1251, 1350, 1449, 1557, 1665, 1782]]}
--   PRODUCTION_BONUS = {"G1": [0, 20], "G12": [1, 25], "G2": [2, 15], "G8": [2, 25]} bez zmian
--   FOOD_BASE = 20, FISHER_FOOD = [36, 54, 72, 99, 126, 153, 180, 207, 243, 279, 315, 360, 405, 459, 513, 567, 630, 693, 765, 837, 909, 990, 1071, 1161, 1251, 1350, 1449, 1557, 1665, 1782]
--   FARM_FOOD = [54, 81, 108, 144, 180, 216, 252, 297, 342, 396, 450, 513, 576, 648, 720, 801, 882, 972, 1062, 1161, 1260, 1368, 1476, 1593, 1710, 1836, 1962, 2097, 2232, 2376]
--   LEVEL_PERCENT = [100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250, 1350, 1450, 1550, 1650, 1750, 1850, 1950, 2050, 2150, 2250, 2350, 2450, 2550, 2650, 2750]
--   WAREHOUSE_CAPACITY = [500, 750, 1000, 1500, 2000, 2500, 3000, 3500, 4500, 6000, 7500, 9000, 11000, 13000, 15000, 17500, 20000, 23000, 26000, 29500, 35000, 42500, 51000, 61500, 74000, 88500, 106500, 127500, 153500, 184500]
--   MILL_FOOD_PERCENT = [4, 8, 12, 16, 20, 24, 28, 32, 36, 40, 44, 48, 52, 56, 60, 64, 68, 72, 76, 80, 84, 88, 92, 96, 100] (poziomy 6–30)
--   TRAINING_SPEED_PERCENT = [100, 120, 140, 170, 200, 230, 260, 300, 340, 400, 460, 520, 590, 660, 740, 820, 910, 1000, 1100, 1200, 1310, 1420, 1540, 1660, 1790, 1920, 2060, 2200, 2350, 2500]
--   FORT_POWER = [3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 102, 110, 118, 127, 136, 145, 155, 165, 175, 186, 2, 3, 4, 6, 9, 11, 13, 16, 19, 22, 25, 28, 32, 36, 40, 44, 48, 53, 58, 63, 68, 73, 79, 85, 91, 97, 103, 110, 117, 124, 4, 6, 8, 12, 18, 22, 27, 32, 38, 44, 50, 57, 64, 72, 80, 88, 97, 106, 116, 126, 136, 147, 158, 170, 182, 194, 207, 220, 234, 248, 23, 25, 29, 34, 40, 46, 52, 58, 65, 73, 81, 89, 98, 108, 118, 128, 139, 151, 163, 175, 188, 202, 216, 230, 245, 261, 277, 293, 310, 328, 3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 102, 110, 118, 127, 136, 145, 155, 165, 175, 186, 24, 27, 31, 37, 45, 51, 58, 66, 75, 84, 93, 103, 114, 126, 138, 150, 163, 177, 192, 207, 222, 238, 255, 273, 291, 309, 328, 348, 369, 390]
--   (RAMPART = 0, PALISADE = 1, GATE = 2, TOWER = 3, PLATFORM = 40, ROUND_TOWER = 41, po 30 poziomów każdy);
-- - limit armii ARMY_PER_MANOR_LEVEL_BY_AGE = [10, 8, 6, 5, 4, 3] (najwyżej 180), limit pułapek 2 na poziom Dworu 1..30;
-- - badania: RESEARCH_BASE_COST = [[100, 50, 50, 0], [400, 300, 200, 0], [1600, 1200, 800, 0], [6400, 4800, 3200, 0], [25600, 19200, 12800, 0], [102400, 76800, 51200, 0]],
--   COST_STEP_PERCENT = 160, BASE_TIME_S = [60, 1800, 7200, 14400, 18000, 21600],
--   DOCTRINE_MAX_LEVEL = [3, 5, 5, 5, 5, 5];
-- - fale po samouczku: AGE_BASES = [[8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1]]; wiersz epoki VI jak V do czasu #1092,
--   ENDLESS_GOODS = [[0, 2, 3, 4, 5], [0, 2, 3, 4, 5], [5, 0, 22, 23], [5, 0, 22, 23], [5, 0, 22, 23, 35], [5, 0, 22, 23, 35]];
-- - znaczniki progresji (`public.progress_marks`): poziom Dworu 2..30.
--
-- Zgodność ze starszą grą: starsza gra nie wyjdzie ponad epokę IV, więc jej zapisy przechodzą jak dotąd. Nowych danych
-- o graczu nie ma. Każda funkcja to najnowsza wersja z wcześniejszych migracji z nowymi tablicami i granicami; `create or
-- replace` zostawia uprawnienia, a revoke powtarzamy jawnie. Liczby pilnują `tests/test_age_six.gd`
-- i `supabase/tests/database/age_six_balance_test.sql`.

alter table public.progress_marks drop constraint progress_marks_value_check;
alter table public.progress_marks add constraint progress_marks_value_check
  check ((kind = 'age' and value between 1 and 9) or (kind = 'manor' and value between 2 and 30));

alter table public.castle_tax drop constraint castle_tax_mine_level_check;
alter table public.castle_tax add constraint castle_tax_mine_level_check check (mine_level between 0 and 18);

create or replace function private.castle_age(p_castle jsonb)
returns smallint
language sql
immutable
set search_path = ''
as $$
  with m as (
    select coalesce((
        select least(greatest(private.json_int(x.e -> 2, -2147483648, 2147483647), 0), 30)
        from jsonb_array_elements(
            case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
              then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end) as x(e)
        where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end
          and x.e -> 1 = '5'::jsonb
          and private.json_int(x.e -> 0, 1, 2147483647) is not null
          and private.json_int(x.e -> 2, -2147483648, 2147483647) is not null
        order by private.json_int(x.e -> 0, 1, 2147483647)
        limit 1), 0) as level,
      jsonb_typeof(p_castle -> 'research' -> 'done') = 'array' as has_done
  )
  select case
    when m.level >= 26 and m.has_done and (p_castle -> 'research' -> 'done') @> '["O1", "G1", "A7", "G6", "A12", "O14", "O19"]'::jsonb
      then 5::smallint
    when m.level >= 21 and m.has_done and (p_castle -> 'research' -> 'done') @> '["O1", "G1", "A7", "G6", "A12", "O14"]'::jsonb
      then 4::smallint
    when m.level >= 16 and m.has_done and (p_castle -> 'research' -> 'done') @> '["O1", "G1", "A7", "G6", "A12"]'::jsonb
      then 3::smallint
    when m.level >= 11 and m.has_done and (p_castle -> 'research' -> 'done') @> '["O1", "G1", "A7", "G6"]'::jsonb
      then 2::smallint
    when m.level >= 6 and m.has_done and (p_castle -> 'research' -> 'done') @> '["O1", "G1", "A7"]'::jsonb
      then 1::smallint
    else 0::smallint
  end
  from m
$$;
revoke all on function private.castle_age(jsonb) from public, anon, authenticated;

create or replace function private.castle_manor_level(p_castle jsonb)
returns smallint
language sql
immutable
set search_path = ''
as $$
  select coalesce((
      select least(greatest(private.json_int(x.e -> 2, -2147483648, 2147483647), 0), 30)
      from jsonb_array_elements(
          case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
            then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end) as x(e)
      where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end
        and x.e -> 1 = '5'::jsonb
        and private.json_int(x.e -> 0, 1, 2147483647) is not null
        and private.json_int(x.e -> 2, -2147483648, 2147483647) is not null
      order by private.json_int(x.e -> 0, 1, 2147483647)
      limit 1), 0)::smallint
$$;
revoke all on function private.castle_manor_level(jsonb) from public, anon, authenticated;

create or replace function private.castle_buildings(p_castle jsonb)
returns table(id bigint, kind bigint, level integer)
language sql
immutable
set search_path = ''
as $$
  select distinct on (b.id) b.id, b.kind, least(greatest(b.lvl, 0), 30)::integer
  from (
    select n.id::bigint as id, n.kind::bigint as kind, n.lvl::bigint as lvl, n.ord
    from (
      select case when jsonb_typeof(x.e -> 0) = 'number' then (x.e -> 0)::numeric end as id,
        case when jsonb_typeof(x.e -> 1) = 'number' then (x.e -> 1)::numeric end as kind,
        case when jsonb_typeof(x.e -> 2) = 'number' then (x.e -> 2)::numeric end as lvl,
        x.ord
      from jsonb_array_elements(
          case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
            then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end)
        with ordinality as x(e, ord)
      -- case, bo `and` w where nie gwarantuje kolejności, a jsonb_array_length na skalarze rzuca błąd
      where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end
      -- offset 0: liczby liczą się raz na budynek, a nie osobno w każdym warunku niżej
      offset 0
    ) n
    -- te same granice co private.json_int: liczba całkowita w zakresie
    where n.id between 1 and 2147483647 and n.id = trunc(n.id)
      and n.kind between 0 and 2147483647 and n.kind = trunc(n.kind)
      and n.lvl between -2147483648 and 2147483647 and n.lvl = trunc(n.lvl)
  ) b
  order by b.id, b.ord
$$;
revoke all on function private.castle_buildings(jsonb) from public, anon, authenticated;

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
  -- stoją od poziomu 11
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind in (34, 35, 36, 37, 38, 39, 41, 57) and b.level between 1 and 10) then
    return 'bad_building';
  end if;
  -- Fałszywe stanowisko (DECOY_TOWER = 56, #448): plac budowy albo poziom 11 (III.1), bez ulepszeń (BuildConfig.max_level)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 56 and b.level not in (0, 11)) then
    return 'bad_building';
  end if;
  -- Rusznikarnia (GUNSMITH = 43, #620) i Prochownia (POWDER_HOUSE = 44, #616) stoją od poziomu 16 (IV.1)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind in (43, 44) and b.level between 1 and 15) then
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
  -- Odlewnia dział (FOUNDRY = 51, #960) i Bastion (BASTION = 52, #959) stoją od poziomu 21 (V.1)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind in (51, 52) and b.level between 1 and 20) then
    return 'bad_building';
  end if;
  -- Bastion (#959, ADR 0139): dokładnie 8 pól [id, rodzaj, poziom, x, y, 2, 2, grot], grot 0..7 (BuildingTypes.Facing)
  if exists (select 1 from jsonb_array_elements(
        case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
          then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end) as x(e)
      -- case, bo `and` w where nie gwarantuje kolejności, a jsonb_array_length na skalarze rzuca błąd
      where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end
        and private.json_int(x.e -> 1, 0, 2147483647) = 52
        and not (jsonb_array_length(x.e) = 8 and private.json_int(x.e -> 5, 2, 2) is not null
          and private.json_int(x.e -> 6, 2, 2) is not null and private.json_int(x.e -> 7, 0, 7) is not null)) then
    return 'bad_building';
  end if;
  -- Bastion (#959): jego 2×2 nie zachodzi na żaden inny wpis zabudowy (BuildGrid.place stawia tylko na wolnych kratkach,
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
      where b.kind = 52 and b.x0 is not null and b.y0 is not null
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
  -- Bastion (#959, BuildConfig.count_limit): BASTION_LIMIT_FIRST = 2 przy Dworze V.1 i o jeden więcej na każdy kolejny
  -- poziom Dworu do V.5 (w epoce VI dalej 6, ADR 0182), z placami budowy i ruinami; przed epoką V żadnego. Case
  -- w nawiasie, bo warunek `if` kończy się na pierwszym `then` poza nawiasami
  if (select count(*) from private.castle_levels(p_castle) b where b.kind = 52)
      > (case when v_manor >= 21 then 2 + (least(v_manor, 25) - 21) else 0 end) then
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
  -- miejsca kolejki za złoto (#447, ADR 0042): 0..MAX_EXTRA_SLOTS, a zleceń najwyżej BUILDERS + MAX_WAITING + miejsca
  if p_castle -> 'queue' ? 'extra_slots'
      and private.json_int(p_castle -> 'queue' -> 'extra_slots', 0, 4) is null then
    return 'bad_queue';
  end if;
  if jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'
      and jsonb_array_length(p_castle -> 'queue' -> 'orders') > 4 + private.queue_extra_slots(p_castle) then
    return 'queue_full';
  end if;
  return null;
end;
$$;
revoke all on function private.castle_buildings_problem(jsonb) from public, anon, authenticated;

-- Liczba epok otwartych dla gracza (Ages.OPEN_COUNT w grze): I–IV. Otwarcie epoki to nowa migracja, która podnosi tę liczbę
-- razem z OPEN_COUNT w wydaniu gry.
create function private.open_ages()
returns integer
language sql
immutable
set search_path = ''
as $$
  select 4
$$;
revoke all on function private.open_ages() from public, anon, authenticated;
grant execute on function private.open_ages() to service_role;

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
    cross join lateral (select ('{"6": "G18", "7": "G19", "8": "A38", "9": "A39", "10": "A40", "11": "A41", "12": "A42", "13": "A43", "14": "G24", "15": "G20", "16": "G21", "19": "A45", "20": "A44", "22": "S1", "24": "O2", "27": "O1", "30": "G4", "31": "S2", "32": "G5", "34": "G22", "35": "G23", "36": "A48", "37": "A49", "38": "A8", "39": "O10", "41": "O8", "42": "U1", "43": "A55", "44": "G10", "47": "G28", "48": "O4", "49": "G29", "51": "G13", "52": "O14", "53": "G30", "54": "G31", "55": "G33", "56": "S6", "57": "U13"}'::jsonb ->> n.kind::text) as tech) r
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
  v_base := '{"0": [10, 0, 10, 0], "1": [20, 0, 5, 0], "2": [60, 20, 20, 0], "3": [120, 40, 40, 0], "4": [80, 0, 30, 0], "6": [60, 0, 20, 0], "7": [80, 20, 20, 0], "8": [100, 20, 30, 0], "9": [80, 20, 20, 0], "10": [60, 0, 20, 0], "11": [100, 0, 30, 0], "12": [80, 10, 20, 0], "13": [90, 0, 30, 0], "14": [60, 40, 10, 0], "15": [30, 0, 20, 0], "16": [70, 0, 10, 0], "17": [100, 20, 40, 0], "18": [100, 20, 40, 0], "19": [140, 30, 40, 0], "20": [120, 10, 40, 0], "21": [150, 60, 40, 0], "22": [120, 20, 40, 10], "24": [100, 40, 30, 0], "25": [100, 40, 0, 0], "26": [5, 0, 15, 0], "27": [60, 40, 40, 0], "28": [60, 0, 20, 0], "29": [40, 30, 10, 0], "30": [100, 0, 30, 0], "31": [100, 20, 30, 0], "32": [120, 60, 20, 0], "34": [80, 20, 20, 0], "35": [100, 40, 30, 0], "36": [100, 60, 30, 0], "37": [110, 70, 30, 0], "38": [100, 60, 30, 0], "39": [10, 20, 15, 0], "40": [30, 0, 10, 0], "41": [130, 60, 40, 0], "42": [60, 40, 10, 0], "43": [120, 80, 30, 0], "44": [120, 80, 30, 0], "46": [100, 20, 40, 0], "47": [100, 20, 40, 0], "48": [20, 0, 10, 0], "49": [80, 0, 20, 0], "51": [120, 80, 30, 0], "52": [150, 120, 80, 10], "53": [80, 60, 20, 0], "54": [90, 60, 40, 0], "55": [100, 80, 40, 0], "56": [60, 20, 20, 0], "57": [80, 40, 20, 0]}'::jsonb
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

create or replace function private.build_time_ms(p_kind bigint, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case
    when p_level < 1 or p_level > 30 then 0::bigint
    when p_kind = 5 then (array[0, 0, 0, 0, 0, 0, 0, 0, 0, 36000, 0, 0, 0, 0, 93600, 0, 0, 0, 0, 180000, 0, 0, 0, 0, 309600, 0, 0, 0, 0, 504000])[p_level]::bigint * 1000
    else coalesce((array[5, 10, 30, 60, 45, 0, 40, 50, 60, 50, 40, 60, 50, 60, 45, 30, 40, 60, 60, 75, 70, 90, 70, 0, 60, 45, 5, 60, 40, 30, 50, 50, 50, 0, 45, 50, 55, 60, 55, 10, 20, 60, 40, 65, 65, 0, 60, 60, 10, 40, 0, 65, 60, 50, 55, 60, 30, 50])[p_kind + 1], 0)::bigint
      * case when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 25
          then 4395 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700, 9000, 10300, 11700, 13300, 15000])[p_level] - 8700) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 20
          then 1795 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700, 9000, 10300, 11700, 13300, 15000])[p_level] - 3500) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 15
          then 720 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700, 9000, 10300, 11700, 13300, 15000])[p_level] - 1350) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 10
          then 255 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700, 9000, 10300, 11700, 13300, 15000])[p_level] - 420) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 5
          then 90 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700, 9000, 10300, 11700, 13300, 15000])[p_level] - 90) * 50 / 100
          else (array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700, 9000, 10300, 11700, 13300, 15000])[p_level] end * 1000
  end
$$;
revoke all on function private.build_time_ms(bigint, bigint) from public, anon, authenticated;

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
  from (select case when p_kind in (32, 48, 49) then 6 when p_kind in (34, 35, 36, 37, 38, 39, 41, 56, 57) then 11
      when p_kind in (43, 44) then 16 when p_kind in (51, 52) then 21 when p_kind = 54 then 4 when p_kind = 55 then 10 else 1 end as start) s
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
          case when n.kind in (32, 48, 49) then 6 when n.kind in (34, 35, 36, 37, 38, 39, 41, 56, 57) then 11 when n.kind in (43, 44) then 16 when n.kind in (51, 52) then 21 when n.kind = 54 then 4 when n.kind = 55 then 10 else 1 end),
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
  cross join lateral generate_series(case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41, 56, 57) then 11 when b.kind in (43, 44) then 16 when b.kind in (51, 52) then 21 when b.kind = 54 then 4 when b.kind = 55 then 10 else 1 end, least(greatest(b.level, 0), 30)) as l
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
      then least(case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41, 56, 57) then 11 when b.kind in (43, 44) then 16 when b.kind in (51, 52) then 21 when b.kind = 54 then 4 when b.kind = 55 then 10 else 1 end, q.level)
      else q.level end, q.level) as l
  where q.level is not null
  union
  -- dodatkowe kratki odcinka: na placu budowy poziomy od startu rodzaju (wał, palisada i Fosa sucha 1, Fosa wodna 11, L22)
  -- do poziomu zlecenia
  select x.id, s.kind, l::bigint, true
  from private.segment_orders(p_castle) s
  cross join lateral unnest(s.extra_ids) as x(id)
  join private.castle_levels(p_castle) xb on xb.id = x.id
  cross join lateral generate_series(case when xb.level <= 0
      then least(case s.kind when 39 then 11 else 1 end, s.level) else s.level end, s.level) as l
$$;
revoke all on function private.build_paid(jsonb) from public, anon, authenticated;

create or replace function private.segment_orders(p_castle jsonb)
returns table (pos bigint, id bigint, kind bigint, level bigint, extra_ids bigint[], gold bigint)
language sql
immutable
set search_path = ''
as $$
  with q as (
    select o.ord - 1 as pos, o.e, private.json_int(o.e -> 'building_id', 1, 2147483647) as id,
      private.json_int(o.e -> 'level', 1, 30) as level
    from jsonb_array_elements(case when jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'
        then p_castle -> 'queue' -> 'orders' else '[]'::jsonb end) with ordinality as o(e, ord)
    where jsonb_typeof(o.e) = 'object'
  ),
  s as (
    select q.pos, b.id, b.kind, q.level, b.level as built,
      coalesce((
        select array_agg(x.id order by x.first)
        from (
          select xb.id, min(x.ord) as first
          from jsonb_array_elements(case when jsonb_typeof(q.e -> 'extra_ids') = 'array'
              then q.e -> 'extra_ids' else '[]'::jsonb end) with ordinality as x(v, ord)
          join private.castle_levels(p_castle) xb on xb.id = private.json_int(x.v, 1, 2147483647)
          where xb.kind = b.kind and xb.id <> b.id
          group by xb.id
          order by min(x.ord)
          limit 2
        ) x), '{}'::bigint[]) as extra_ids
    from q
    join private.castle_levels(p_castle) b on b.id = q.id
    where q.level is not null and b.kind in (0, 1, 26, 39)
  )
  select s.pos, s.id, s.kind, s.level, s.extra_ids,
    -- SEGMENT_GOLD = [0, 1, 3], tylko przy postawieniu (plac budowy, także od wyższej epoki, #664)
    case when s.built <= 0 then (array[0, 1, 3])[cardinality(s.extra_ids) + 1] else 0 end::bigint
  from s
$$;
revoke all on function private.segment_orders(jsonb) from public, anon, authenticated;

create or replace function private.queue_head_ms(p_castle jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce((
    select case
        -- nowy budynek (plac budowy): czas poziomu zlecenia, ×200% ponad poziom startowy rodzaju (#664, #950)
        when b.level <= 0 then private.build_time_ms(b.kind, v.level)
          * case when v.level > case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41, 56, 57) then 11
            when b.kind in (43, 44) then 16 when b.kind in (51, 52) then 21 when b.kind = 54 then 4 when b.kind = 55 then 10 else 1 end then 200 else 100 end / 100
        else private.build_time_ms(b.kind, v.level) end
      * (1 + coalesce((select cardinality(s.extra_ids) from private.segment_orders(p_castle) s where s.pos = 0), 0))
    from (select p_castle -> 'queue' -> 'orders' -> 0 as o) q
    cross join lateral (select private.json_int(q.o -> 'level', 1, 30) as level) v
    join private.castle_levels(p_castle) b on b.id = private.json_int(q.o -> 'building_id', 1, 2147483647)
    where jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'), 0)
$$;
revoke all on function private.queue_head_ms(jsonb) from public, anon, authenticated;

create or replace function private.building_count_limit(p_kind bigint, p_manor bigint, p_slots jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case
      when p_kind in (4, 16, 28, 30) then (array[4, 6, 8, 10, 12, 14]::bigint[])[v.age + 1]
      when p_kind = 25 then (array[5, 6, 7, 8, 9, 10]::bigint[])[v.age + 1]
      when p_kind in (6, 7, 8, 9, 10, 11, 12, 13, 14, 34, 35, 36, 37, 38, 43, 44, 49, 57)
        then (array[4, 4, 4, 4, 4, 4]::bigint[])[v.age + 1]
      when p_kind in (22, 31) then 1
      when p_kind = 56 then (array[0, 0, 2, 2, 2, 2]::bigint[])[v.age + 1]
    end + coalesce(private.building_slot_count(p_slots, p_kind::text), 0)
  from (select least(greatest((greatest(coalesce(p_manor, 1), 1) - 1) / 5, 0), 5)::integer as age) v
$$;
revoke all on function private.building_count_limit(bigint, bigint, jsonb) from public, anon, authenticated;

create or replace function private.castle_capacity(p_castle jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select (1000 + coalesce((select sum((array[500, 750, 1000, 1500, 2000, 2500, 3000, 3500, 4500, 6000, 7500, 9000, 11000, 13000, 15000, 17500, 20000, 23000, 26000, 29500, 35000, 42500, 51000, 61500, 74000, 88500, 106500, 127500, 153500, 184500])[b.level])
      from private.castle_buildings(p_castle) b where b.kind = 25 and b.level >= 1), 0))::integer
$$;
revoke all on function private.castle_capacity(jsonb) from public, anon, authenticated;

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
      + case when private.castle_ruler_perk(p_old) in (3, 4, 10) or private.castle_ruler_perk(p_new) in (3, 4, 10)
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
        + case when private.castle_ruler_perk(p_castle) in (3, 4, 10) then 10 else 0 end
        + private.mill_food_percent((select max(b.level) from private.castle_buildings(p_castle) b where b.kind = 32)))
      / 100)::integer
$$;
revoke all on function private.food_production(jsonb) from public, anon, authenticated;

create or replace function private.mill_food_percent(p_level integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((select (array[4, 8, 12, 16, 20, 24, 28, 32, 36, 40, 44, 48, 52, 56, 60, 64, 68, 72, 76, 80, 84, 88, 92, 96, 100])[least(m.level - 5, 25)]
    from (select p_level as level) m where m.level >= 6), 0)
$$;
revoke all on function private.mill_food_percent(integer) from public, anon, authenticated;

create or replace function private.consumption_max(p_old jsonb, p_new jsonb)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  with b as (select * from private.buildings_max(p_old, p_new)),
  rec as (
    select (e ->> 0)::bigint as kind, (e ->> 1)::integer as min_level, (e ->> 2)::bigint as cph, e -> 3 as ins
    from jsonb_array_elements('[[9, 1, 3, {"0": 3, "1": 1}], [9, 1, 3, {"0": 2, "1": 1}], [9, 1, 2, {"0": 2, "1": 2}], [9, 1, 2, {"0": 5, "1": 1}], [11, 1, 2, {"0": 3}], [11, 3, 1, {"0": 4}], [12, 1, 3, {"0": 1}], [8, 1, 2, {"0": 1}], [8, 1, 2, {"0": 2}], [13, 1, 2, {"0": 1}], [14, 1, 3, {"0": 4}], [17, 1, 1, {"2": 10}], [34, 1, 2, {"0": 3}], [35, 1, 1, {"1": 2}], [36, 1, 1, {"0": 1}], [36, 1, 1, {"0": 3}], [38, 1, 1, {"0": 2}], [12, 11, 3, {"0": 1}], [12, 11, 3, {"0": 1}], [43, 1, 1, {"0": 1}], [36, 16, 1, {"0": 1}], [36, 16, 1, {"0": 4}], [12, 16, 3, {"0": 1}], [44, 1, 1, {"1": 1}], [36, 16, 1, {"0": 1}], [36, 21, 1, {"0": 4}], [43, 21, 1, {"0": 1}], [43, 21, 1, {"0": 1}], [57, 1, 1, {"2": 2}]]'::jsonb) e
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
  from generate_series(0, 43) s(g)
  cross join a
  left join g on g.good = s.g
  order by s.g
$$;
revoke all on function private.goods_plan(jsonb, jsonb) from public, anon, authenticated;

create or replace function private.focus_need(p_old jsonb, p_new jsonb, p_need bigint[])
returns table (kind bigint, buildings bigint, need_ms numeric, cap_ms numeric)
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
  ), multi as (
    select r.kind from r group by r.kind having count(*) >= 2
  ), best as (
    -- najwyższe tempo pełnego skupienia przepisu w budynkach zamku (cykle na godzinę)
    select r.ord, r.kind, r.outs, max(r.cph * (array[100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250, 1350, 1450, 1550, 1650, 1750, 1850, 1950, 2050, 2150, 2250, 2350, 2450, 2550, 2650, 2750])[least(b.lvl, 30)] / 100
      * private.focus_lines(r.kind, b.lvl)) as per_hour
    from r join b on b.kind = r.kind and b.lvl >= r.min_level
    where r.kind in (select multi.kind from multi)
    group by r.ord, r.kind, r.outs
  ), per_good as (
    -- towar: najtańszy przepis rodzaju (najwyższe tempo na sztukę), cykle w górę do pełnych
    select distinct on (best.kind, o.key) best.kind, o.key::integer as good, (o.value #>> '{}')::bigint as q, best.per_hour
    from best cross join lateral jsonb_each(best.outs) o
    where best.per_hour > 0
    order by best.kind, o.key, best.per_hour * (o.value #>> '{}')::bigint desc
  ), need as (
    select pg.kind, sum(ceil(greatest(coalesce(p_need[pg.good + 1], 0), 0)::numeric / pg.q) * 3600000 / pg.per_hour) as ms
    from per_good pg
    group by pg.kind
  ), cap as (
    select best.kind, sum(3600000::numeric / best.per_hour) as ms
    from best where best.per_hour > 0
    group by best.kind
  )
  select cap.kind, (select count(*) from b where b.kind = cap.kind), coalesce(need.ms, 0), cap.ms
  from cap left join need on need.kind = cap.kind
  order by cap.kind
$$;
revoke all on function private.focus_need(jsonb, jsonb, bigint[]) from public, anon, authenticated;

create or replace function private.train_ms(p_unit integer, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[20, 20, 25, 40, 30, 30, 45, 25, 50, 35, 60, 90, 15, 10, 40, 45, 50, 60, 45, 30, 20, 25, 75, 60, 80, 100, 120, 150, 30, 70, 75, 25, 60, 120, 120, 120, 90, 75, 45, 35, 80, 80, 80, 60])[p_unit + 1], 0)::bigint
    * 1000 * 100 / (array[100, 120, 140, 170, 200, 230, 260, 300, 340, 400, 460, 520, 590, 660, 740, 820, 910, 1000, 1100, 1200, 1310, 1420, 1540, 1660, 1790, 1920, 2060, 2200, 2350, 2500])[least(greatest(p_level, 1), 30)]
$$;
revoke all on function private.train_ms(integer, bigint) from public, anon, authenticated;

create or replace function private.army_limit(p_castle jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  with b as materialized (select * from private.castle_buildings(p_castle))
  select coalesce((select 10 * least(greatest(b.level, 1), 5) + 8 * least(greatest(b.level - 5, 0), 5)
        + 6 * least(greatest(b.level - 10, 0), 5)
        + 5 * least(greatest(b.level - 15, 0), 5)
        + 4 * least(greatest(b.level - 20, 0), 5)
        + 3 * least(greatest(b.level - 25, 0), 5)
      from b where b.kind = 5 order by b.id limit 1), 10)
    + coalesce((select sum(b.level * case b.kind
        when 18 then 4
        when 19 then 2
        when 20 then 2
        when 17 then 2
        else 0 end) from b), 0)::integer
$$;
revoke all on function private.army_limit(jsonb) from public, anon, authenticated;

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
$$;
revoke all on function private.trap_limit(jsonb) from public, anon, authenticated;

create or replace function private.defense_strength(p_castle jsonb, p_layout jsonb)
returns integer
language plpgsql
immutable
set search_path = ''
as $$
declare
  unit_power constant integer[] := array[11, 8, 7, 11, 5, 0, 15, 11, 16, 8, 25, 50, 5, 6, 4, 0, 13, 16, 12, 12, 6, 7, 0, 0, 0, 0, 0, 0, 9, 15, 16, 14, 15, 0, 0, 0, 0, 39, 14, 17, 27, 20, 27, 0];
  garrison_power constant integer[] := array[12, 9, 7, 13, 6, 0, 16, 12, 18, 9, 27, 56, 5, 7, 5, 0, 15, 17, 13, 13, 6, 8, 0, 0, 0, 0, 0, 0, 10, 16, 17, 15, 16, 0, 0, 0, 0, 43, 15, 19, 30, 21, 27, 0];
  trap_power constant integer[] := array[6, 4, 4, 4, 7];
  fort_power constant integer[] := array[3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 102, 110, 118, 127, 136, 145, 155, 165, 175, 186, 2, 3, 4, 6, 9, 11, 13, 16, 19, 22, 25, 28, 32, 36, 40, 44, 48, 53, 58, 63, 68, 73, 79, 85, 91, 97, 103, 110, 117, 124, 4, 6, 8, 12, 18, 22, 27, 32, 38, 44, 50, 57, 64, 72, 80, 88, 97, 106, 116, 126, 136, 147, 158, 170, 182, 194, 207, 220, 234, 248, 23, 25, 29, 34, 40, 46, 52, 58, 65, 73, 81, 89, 98, 108, 118, 128, 139, 151, 163, 175, 188, 202, 216, 230, 245, 261, 277, 293, 310, 328, 3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 102, 110, 118, 127, 136, 145, 155, 165, 175, 186, 24, 27, 31, 37, 45, 51, 58, 66, 75, 84, 93, 103, 114, 126, 138, 150, 163, 177, 192, 207, 222, 238, 255, 273, 291, 309, 328, 348, 369, 390];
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
        and private.json_trunc_int(e.v -> 1) between 0 and 43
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
  -- (ROUND_TOWER = 41) szóste
  total := total + coalesce((
    select sum(fort_power[(case when b.kind = 40 then 4 when b.kind = 41 then 5 else b.kind end) * 30 + least(b.lv, 30)])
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
revoke all on function private.defense_strength(jsonb, jsonb) from public, anon, authenticated;

create or replace function private.tech_tree()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A56": [4, ["A55"]], "A57": [4, ["A49", "A24"]], "A15": [4, ["A13"]], "A58": [4, ["A15"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "O15": [4, ["O14"]], "O16": [4, ["O12", "O14"]], "O17": [4, ["O14"]], "O19": [4, ["O16", "O17"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G30": [0, ["G4"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G31": [1, ["G30", "G6"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G32": [2, ["G31", "G23"]], "G7": [2, ["G5"]], "G8": [2, ["G5"]], "G10": [3, ["A12"]], "G12": [3, ["G4"]], "G33": [3, ["G32", "G12"]], "G13": [4, ["G10", "G23"]], "G15": [4, ["G33", "G13", "G7"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U5": [2, ["U3"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S4": [1, ["S2"]], "S6": [2, ["S4"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]], "S8": [3, ["S5"]]}'::jsonb
$$;
revoke all on function private.tech_tree() from public, anon, authenticated;

create or replace function private.research_tech()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [100, 50, 50, 0, 60000], "A2": [100, 50, 50, 0, 60000], "A3": [160, 50, 140, 0, 126000], "A4": [125, 40, 110, 0, 93000], "A7": [310, 100, 275, 0, 252000], "A21": [195, 65, 175, 0, 159000], "A38": [160, 50, 140, 0, 126000], "A39": [90, 30, 80, 0, 60000], "A40": [125, 40, 110, 0, 93000], "A41": [160, 50, 140, 0, 126000], "A42": [125, 40, 110, 0, 93000], "A43": [160, 50, 140, 0, 126000], "A44": [195, 65, 175, 0, 159000], "A45": [195, 65, 175, 0, 159000], "A35": [125, 40, 110, 0, 93000], "A5": [605, 200, 540, 0, 3060000], "A6": [565, 185, 500, 0, 2790000], "A22": [725, 240, 645, 0, 3870000], "A46": [685, 225, 610, 0, 3600000], "A47": [565, 185, 500, 0, 2790000], "A36": [605, 200, 540, 0, 3060000], "A64": [725, 240, 645, 0, 3870000], "A48": [3725, 1240, 3310, 0, 20160000], "A49": [3885, 1295, 3455, 0, 21240000], "A50": [3885, 1295, 3455, 0, 21240000], "A51": [4695, 1565, 4175, 0, 26640000], "A8": [4050, 1350, 3600, 0, 22320000], "A23": [4210, 1400, 3740, 0, 23400000], "A11": [2915, 970, 2590, 0, 15480000], "A9": [2430, 810, 2160, 0, 12240000], "A12": [4615, 1535, 4100, 10, 24264000], "A10": [2590, 860, 2300, 0, 13320000], "A30": [2430, 810, 2160, 0, 12240000], "A24": [13605, 4535, 12095, 0, 37440000], "A52": [11660, 3885, 10365, 0, 30960000], "A53": [14900, 4965, 13245, 0, 41760000], "A54": [12960, 4320, 11520, 0, 35280000], "A55": [14255, 4750, 12670, 0, 39600000], "A13": [11015, 3670, 9790, 0, 28800000], "A14": [13605, 4535, 12095, 0, 36720000], "A25": [11015, 3670, 9790, 0, 28800000], "A56": [59615, 19870, 52990, 0, 52200000], "A57": [59615, 19870, 52990, 0, 52200000], "A15": [46655, 15550, 41470, 0, 38700000], "A58": [57020, 19005, 50685, 0, 48600000], "A60": [90, 30, 80, 0, 60000], "A61": [565, 185, 500, 0, 2790000], "A62": [2430, 810, 2160, 0, 12240000], "A63": [3725, 1240, 3310, 0, 20160000], "O1": [90, 150, 60, 0, 90000], "O2": [60, 100, 40, 0, 60000], "O3": [80, 140, 55, 0, 93000], "O25": [100, 50, 50, 0, 60000], "O23": [60, 100, 40, 0, 60000], "O24": [375, 630, 250, 0, 2790000], "O28": [1620, 2700, 1080, 0, 12240000], "O29": [2480, 4140, 1655, 0, 20160000], "O4": [405, 675, 270, 0, 3060000], "O5": [375, 630, 250, 0, 2790000], "O30": [375, 630, 250, 0, 2790000], "O6": [1725, 2880, 1150, 0, 13320000], "O7": [2160, 3600, 1440, 0, 17280000], "O8": [2160, 3600, 1440, 0, 17280000], "O9": [2375, 3960, 1580, 0, 19440000], "O10": [2375, 3960, 1580, 0, 19440000], "O26": [2160, 3600, 1440, 0, 17280000], "O27": [2590, 4320, 1725, 0, 21240000], "O11": [7340, 12240, 4895, 0, 28800000], "O12": [7775, 12960, 5180, 0, 30960000], "O13": [9070, 15120, 6045, 0, 36720000], "O14": [16200, 27000, 10800, 15, 66960000], "O15": [34560, 57600, 23040, 0, 44100000], "O16": [39740, 66240, 26495, 0, 52200000], "O17": [34560, 57600, 23040, 0, 44100000], "O19": [67390, 112320, 44925, 20, 89100000], "G1": [100, 50, 50, 0, 90000], "G2": [100, 50, 50, 0, 60000], "G18": [100, 50, 50, 0, 60000], "G19": [140, 70, 70, 0, 93000], "G20": [140, 70, 70, 0, 93000], "G21": [100, 50, 50, 0, 60000], "G24": [140, 70, 70, 0, 93000], "G4": [140, 70, 70, 0, 93000], "G28": [100, 50, 50, 0, 60000], "G30": [270, 135, 135, 0, 189000], "G5": [630, 315, 315, 0, 2790000], "G6": [1010, 505, 505, 5, 4590000], "G29": [675, 335, 335, 0, 3060000], "G31": [1350, 675, 675, 5, 6480000], "G22": [2520, 1260, 1260, 0, 11160000], "G23": [3420, 1710, 1710, 0, 16200000], "G32": [7020, 3510, 3510, 10, 35064000], "G7": [2700, 1350, 1350, 0, 12240000], "G8": [2700, 1350, 1350, 0, 12240000], "G10": [12240, 6120, 6120, 0, 28800000], "G12": [10800, 5400, 5400, 0, 24480000], "G33": [27000, 13500, 13500, 15, 67968000], "G13": [63360, 31680, 31680, 0, 49500000], "G15": [112320, 56160, 56160, 20, 89100000], "G25": [100, 50, 50, 0, 60000], "G26": [630, 315, 315, 0, 2790000], "G27": [2700, 1350, 1350, 0, 12240000], "U1": [40, 30, 130, 0, 60000], "U2": [40, 30, 130, 0, 60000], "U3": [250, 185, 815, 0, 2790000], "U5": [1080, 810, 3510, 0, 12240000], "U13": [1150, 860, 3740, 0, 13320000], "U14": [40, 30, 130, 0, 60000], "U15": [250, 185, 815, 0, 2790000], "U16": [1080, 810, 3510, 0, 12240000], "S1": [50, 30, 120, 0, 60000], "S2": [50, 30, 120, 0, 60000], "S3": [315, 185, 755, 0, 2790000], "S4": [315, 185, 755, 0, 2790000], "S6": [1350, 810, 3240, 0, 12240000], "S5": [1350, 810, 3240, 0, 12240000], "S14": [5130, 3075, 12310, 0, 48600000], "S8": [5760, 3455, 13820, 0, 26640000]}'::jsonb
$$;
revoke all on function private.research_tech() from public, anon, authenticated;

-- Bez G15: epoka V jest zamknięta, więc żaden zamek nie zapłacił za nią starej ceny (a ★ zmienia cały jej koszt).
create or replace function private.research_old_price()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A5": [-135, 135], "A6": [-125, 125], "A22": [-160, 160], "A46": [-155, 150], "A47": [-125, 125], "A36": [-135, 135], "A64": [-160, 160], "A48": [-830, 825], "A49": [-865, 860], "A50": [-865, 860], "A51": [-1045, 1040], "A8": [-900, 900], "A23": [-935, 935], "A11": [-650, 645], "A9": [-540, 540], "A12": [-1025, 1015], "A10": [-575, 575], "A30": [-540, 540], "A24": [-3025, 3020], "A52": [-2590, 2590], "A53": [-3310, 3310], "A54": [-2880, 2880], "A55": [-3170, 3165], "A13": [-2450, 2445], "A14": [-3025, 3020], "A25": [-2450, 2445], "A56": [-13250, 13245], "A57": [-13250, 13245], "A15": [-10370, 10365], "A58": [-12670, 12670], "A61": [-125, 125], "A62": [-540, 540], "A63": [-830, 825], "O24": [-65, 60], "O28": [-270, 270], "O29": [-415, 410], "O4": [-70, 65], "O5": [-65, 60], "O30": [-65, 60], "O6": [-290, 285], "O7": [-360, 360], "O8": [-360, 360], "O9": [-395, 395], "O10": [-395, 395], "O26": [-360, 360], "O27": [-430, 430], "O11": [-1225, 1220], "O12": [-1295, 1295], "O13": [-1510, 1510], "O14": [-2700, 2685], "O15": [-5760, 5760], "O17": [-5760, 5760], "G30": [0, 20], "G6": [0, -5], "G31": [0, 45], "G32": [0, 90], "G33": [0, 185], "U3": [-185, 185], "U13": [-860, 860], "U15": [-185, 185], "U16": [-810, 810], "S3": [-380, 375], "S5": [-1620, 1620], "S14": [-6155, 6155], "S8": [-6910, 6910]}'::jsonb
$$;
revoke all on function private.research_old_price() from public, anon, authenticated;

create or replace function private.research_cost(p_age integer, p_step bigint)
returns bigint[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_out bigint[] := case when p_age >= 5 then array[102400, 76800, 51200, 0] when p_age >= 4 then array[25600, 19200, 12800, 0] when p_age >= 3 then array[6400, 4800, 3200, 0] when p_age >= 2 then array[1600, 1200, 800, 0] when p_age >= 1 then array[400, 300, 200, 0] else array[100, 50, 50, 0] end;
begin
  for s in 1 .. greatest(p_step, 0) loop
    for i in 1 .. 4 loop
      v_out[i] := v_out[i] * 160 / 100;
    end loop;
  end loop;
  return v_out;
end;
$$;
revoke all on function private.research_cost(integer, bigint) from public, anon, authenticated;

create or replace function private.doctrine_max_level(p_age integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select (array[3, 5, 5, 5, 5, 5])[least(greatest(coalesce(p_age, 0), 0), 5) + 1]
$$;
revoke all on function private.doctrine_max_level(integer) from public, anon, authenticated;

create or replace function private.pve_endless_wave(p_wave integer)
returns integer[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_bases jsonb := '[[8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1]]';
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

create or replace function private.pve_wave_goods(p_wave integer)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select case when p_wave < 5 then '{}'::jsonb
    else (select coalesce(jsonb_object_agg(g.value::text, w[2] / 5), '{}'::jsonb)
      from (select private.pve_endless_wave(p_wave) as w) x,
        jsonb_array_elements('[[0, 2, 3, 4, 5], [0, 2, 3, 4, 5], [5, 0, 22, 23], [5, 0, 22, 23], [5, 0, 22, 23, 35], [5, 0, 22, 23, 35]]'::jsonb -> w[1]) g) end
$$;
revoke all on function private.pve_wave_goods(integer) from public, anon, authenticated;

create or replace function private.track_castle_tax()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_has boolean := exists (select 1 from private.castle_levels(new.data) b where b.kind = 47 and b.level >= 1);
  v_age smallint := private.castle_age(new.data);
  v_mine smallint := least(coalesce((select max(b.level) from private.castle_levels(new.data) b
    where b.kind = 53 and b.level >= 1), 0), 18);
  v_bonus smallint := private.mine_bonus(new.data);
  v_chest smallint := private.chest_days(new.data);
  v_market smallint := private.market_percent(new.data);
  v_bank smallint := private.bank_percent(new.data) + v_market;
  t public.castle_tax%rowtype;
  v_open integer;
  v_cents integer;
  v_cycle integer;
begin
  select * into t from public.castle_tax c where c.player_id = new.player_id for update;
  if not found then
    if v_has or v_mine >= 1 then
      insert into public.castle_tax (player_id, since, age, mine_since, mine_level, mine_bonus, chest_days, bank_percent)
      values (new.player_id, case when v_has then now() end, v_age, case when v_mine >= 1 then now() end, v_mine, v_bonus,
        v_chest, v_bank);
    end if;
    return null;
  end if;
  -- Prawo targowe (#449): pełne doby i cykle do skrzyni po starej premii, a zegary idą o nie do przodu (jak w claim_tax),
  -- więc rozpoczęta doba i cykl nie przepadają. Część Prawa targowego w `bank_percent` to reszta z dzielenia przez 20
  if v_market <> t.bank_percent % 20 then
    if t.since is not null then
      v_open := private.tax_open_days(t.since, t.banked_days, now(), t.chest_days);
      v_cents := t.tax_cents + private.tax_gold_cents(v_open, t.age, t.tax_percent + t.bank_percent);
      t.banked_days := t.banked_days + v_open;
      t.banked_gold := t.banked_gold + v_cents / 100;
      t.tax_cents := v_cents % 100;
      t.since := t.since + make_interval(days => greatest(floor(extract(epoch from (now() - t.since)) / 86400)::integer, 0));
    end if;
    if t.mine_since is not null then
      v_cycle := private.mine_cycle_s(t.mine_level);
      v_open := private.mine_open_cycles(t.mine_since, t.mine_level, t.mine_banked_s, now(), t.chest_days * 86400);
      v_cents := t.mine_cents + private.mine_gold_cents(v_open, private.mine_gold(t.mine_level) + t.mine_bonus, t.bank_percent);
      t.mine_banked_s := t.mine_banked_s + v_open * v_cycle;
      t.mine_banked_gold := t.mine_banked_gold + v_cents / 100;
      t.mine_cents := v_cents % 100;
      t.mine_since := t.mine_since
        + make_interval(secs => greatest(floor(extract(epoch from (now() - t.mine_since)) / v_cycle)::integer, 0) * v_cycle);
    end if;
    t.bank_percent := t.bank_percent - t.bank_percent % 20 + v_market;
  end if;
  -- Kantor (#1040) i Bank (#1041): zmiana pojemności albo premii zamyka oba okresy po starych liczbach
  if v_chest <> t.chest_days or v_bank <> t.bank_percent then
    if t.since is not null then
      v_open := private.tax_open_days(t.since, t.banked_days, now(), t.chest_days);
      v_cents := t.tax_cents + private.tax_gold_cents(v_open, t.age, t.tax_percent + t.bank_percent);
      t.banked_days := t.banked_days + v_open;
      t.banked_gold := t.banked_gold + v_cents / 100;
      t.tax_cents := v_cents % 100;
      t.since := null;
    end if;
    if t.mine_since is not null then
      v_open := private.mine_open_cycles(t.mine_since, t.mine_level, t.mine_banked_s, now(), t.chest_days * 86400);
      v_cents := t.mine_cents + private.mine_gold_cents(v_open, private.mine_gold(t.mine_level) + t.mine_bonus, t.bank_percent);
      t.mine_banked_s := t.mine_banked_s + v_open * private.mine_cycle_s(t.mine_level);
      t.mine_banked_gold := t.mine_banked_gold + v_cents / 100;
      t.mine_cents := v_cents % 100;
      t.mine_since := null;
    end if;
    t.chest_days := v_chest;
    t.bank_percent := v_bank;
  end if;
  if t.since is not null and (not v_has or v_age <> t.age) then
    v_open := private.tax_open_days(t.since, t.banked_days, now(), t.chest_days);
    v_cents := t.tax_cents + private.tax_gold_cents(v_open, t.age, t.tax_percent + t.bank_percent);
    t.banked_days := t.banked_days + v_open;
    t.banked_gold := t.banked_gold + v_cents / 100;
    t.tax_cents := v_cents % 100;
    t.since := null;
  end if;
  if v_has and t.since is null then
    t.since := now();
    t.age := v_age;
  end if;
  -- zmiana poziomu Kopalni albo premii Odlewni złota (#1038) zamyka okres po starej stawce
  if t.mine_since is not null and (v_mine <> t.mine_level or v_bonus <> t.mine_bonus) then
    v_open := private.mine_open_cycles(t.mine_since, t.mine_level, t.mine_banked_s, now(), t.chest_days * 86400);
    v_cents := t.mine_cents + private.mine_gold_cents(v_open, private.mine_gold(t.mine_level) + t.mine_bonus, t.bank_percent);
    t.mine_banked_s := t.mine_banked_s + v_open * private.mine_cycle_s(t.mine_level);
    t.mine_banked_gold := t.mine_banked_gold + v_cents / 100;
    t.mine_cents := v_cents % 100;
    t.mine_since := null;
  end if;
  if t.mine_since is null then
    t.mine_level := v_mine;
    t.mine_bonus := v_bonus;
    if v_mine >= 1 then
      t.mine_since := now();
    end if;
  end if;
  update public.castle_tax c set since = t.since, age = t.age, banked_days = t.banked_days,
    banked_gold = t.banked_gold, tax_cents = t.tax_cents, mine_since = t.mine_since, mine_level = t.mine_level,
    mine_bonus = t.mine_bonus, mine_banked_s = t.mine_banked_s, mine_banked_gold = t.mine_banked_gold,
    mine_cents = t.mine_cents, chest_days = t.chest_days, bank_percent = t.bank_percent, updated_at = now()
  where c.player_id = new.player_id
    and (c.since, c.age, c.banked_days, c.banked_gold, c.tax_cents, c.mine_since, c.mine_level, c.mine_bonus,
        c.mine_banked_s, c.mine_banked_gold, c.mine_cents, c.chest_days, c.bank_percent)
      is distinct from (t.since, t.age, t.banked_days, t.banked_gold, t.tax_cents, t.mine_since, t.mine_level,
        t.mine_bonus, t.mine_banked_s, t.mine_banked_gold, t.mine_cents, t.chest_days, t.bank_percent);
  return null;
end;
$$;
revoke all on function private.track_castle_tax() from public, anon, authenticated;

-- Raport zwiadu (#448) z poziomami 26–30: poziom budynku i makiety udającej basztę.
create or replace function private.disguise_level(p_castle jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce(max(least(b.level, 30)) filter (where b.level >= 1), 11)::integer
  from private.castle_levels(p_castle) b where b.kind = 3
$$;
revoke all on function private.disguise_level(jsonb) from public, anon, authenticated;
grant execute on function private.disguise_level(jsonb) to service_role;

create or replace function private.scout_intel(p_castle jsonb, p_defense jsonb, p_region integer[])
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select case when p_region is null then '{}'::jsonb else jsonb_build_object(
    'region', to_jsonb(p_region),
    -- Bastion (#959, ADR 0139) z grotem 0..7 z ósmego pola wpisu jako siódme pole; reszta bez zmian (castle_rects)
    'buildings', coalesce((
      select jsonb_agg(case
          when b.kind = 52 and b.facing is not null
            then jsonb_build_array(b.x, b.y, b.w, b.h, b.kind, b.level, b.facing)
          -- Fałszywe stanowisko (56, #448) idzie do raportu jako baszta (3), gotowe na poziomie `private.disguise_level`
          when b.kind = 56 then jsonb_build_array(b.x, b.y, b.w, b.h, 3,
            case when b.level >= 1 then private.disguise_level(p_castle) else b.level end)
          else jsonb_build_array(b.x, b.y, b.w, b.h, b.kind, b.level) end order by b.ord)
      from (
        select private.json_int(e.v -> 3, 0, 63)::integer as x,
          private.json_int(e.v -> 4, 0, 63)::integer as y,
          private.json_int(e.v -> 5, 1, 64)::integer as w,
          private.json_int(e.v -> 6, 1, 64)::integer as h,
          private.json_int(e.v -> 1, 0, 255)::integer as kind,
          least(greatest(private.json_int(e.v -> 2, -1000, 1000), 0), 30)::integer as level,
          -- zagnieżdżony case: długość tylko dla tablicy (kolejność warunków w AND nie jest pewna)
          case when jsonb_typeof(e.v) = 'array' then
            case when jsonb_array_length(e.v) = 8 then private.json_int(e.v -> 7, 0, 7)::integer end end as facing,
          e.ord
        from jsonb_array_elements(
            case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
              then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end) with ordinality as e(v, ord)
        -- CASE, bo SQL nie gwarantuje kolejności warunków w AND (długość skalara rzuca błąd)
        where e.ord <= 4096
          and case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 7 else false end
      ) b
      where b.x is not null and b.y is not null and b.w is not null and b.h is not null
        and b.kind is not null and b.level is not null
        and b.x < p_region[1] + p_region[3] and b.x + b.w > p_region[1]
        and b.y < p_region[2] + p_region[4] and b.y + b.h > p_region[2]), '[]'::jsonb),
    -- zadania obrony [id oddziału, zadanie, x, y, trasa]; klasa z oddziału w zamku [id, rodzaj, liczba].
    -- Oddział z fałszywym śladem (`trace` = [id, x, y], #448) stoi w raporcie tylko na kratce śladu, w kolejności id
    -- jak zadania w zapisie (DefensePlan.to_dict)
    'squads', coalesce((
      select jsonb_agg(jsonb_build_array(private.unit_class(s.unit), o.x, o.y) order by o.ord)
      from (
        select private.json_int(e.v -> 0, 1, 2147483647) as id,
          private.json_int(e.v -> 2, 0, 63) as x, private.json_int(e.v -> 3, 0, 63) as y, e.ord
        from jsonb_array_elements(case when jsonb_typeof(p_defense -> 'orders') = 'array'
            then p_defense -> 'orders' else '[]'::jsonb end) with ordinality as e(v, ord)
        where e.ord <= 64
          and case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 4 else false end
          and private.json_int(e.v -> 0, 1, 2147483647) is distinct from private.trace_squad(p_defense)
        union all
        select private.trace_squad(p_defense), private.json_int(p_defense -> 'trace' -> 1, 0, 63),
          private.json_int(p_defense -> 'trace' -> 2, 0, 63),
          0.5 + (select count(*) from jsonb_array_elements(case when jsonb_typeof(p_defense -> 'orders') = 'array'
              then p_defense -> 'orders' else '[]'::jsonb end) as f(v)
            where private.json_int(f.v -> 0, 1, 2147483647) < private.trace_squad(p_defense))
        where private.trace_squad(p_defense) is not null
      ) o
      join lateral (
        -- każdy rodzaj jednostki, jak `kind` budynków; klasę nieznanego daje `private.unit_class` (-1)
        select private.json_int(q.v -> 1, 0, 255)::integer as unit
        from jsonb_array_elements(case when jsonb_typeof(p_castle -> 'recruitment' -> 'squads') = 'array'
            then p_castle -> 'recruitment' -> 'squads' else '[]'::jsonb end) as q(v)
        where case when jsonb_typeof(q.v) = 'array' then jsonb_array_length(q.v) >= 3 else false end
          and private.json_int(q.v -> 0, 1, 2147483647) = o.id
          and coalesce(private.json_int(q.v -> 2, 1, 10), 0) > 0
        limit 1
      ) s on s.unit is not null
      where private.in_rect(p_region, o.x, o.y)), '[]'::jsonb),
    -- patrol (zadanie 1) z trasą (DefensePlan.MAX_ROUTE = 2 punkty): miejsce startu i trasa, gdy choć jeden punkt jest w obszarze
    'patrols', coalesce((
      select jsonb_agg(p.points order by p.ord)
      from (
        select e.ord,
          jsonb_build_array(jsonb_build_array(e.v -> 2, e.v -> 3)) || coalesce((
            select jsonb_agg(jsonb_build_array(w.v -> 0, w.v -> 1) order by w.ord)
            from jsonb_array_elements(e.v -> 4) with ordinality as w(v, ord)
            where w.ord <= 2
              and case when jsonb_typeof(w.v) = 'array' then jsonb_array_length(w.v) >= 2 else false end
              and private.json_int(w.v -> 0, 0, 63) is not null and private.json_int(w.v -> 1, 0, 63) is not null
          ), '[]'::jsonb) as points
        from jsonb_array_elements(case when jsonb_typeof(p_defense -> 'orders') = 'array'
            then p_defense -> 'orders' else '[]'::jsonb end) with ordinality as e(v, ord)
        where e.ord <= 64
          and case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 5 else false end
          and private.json_int(e.v -> 1, 0, 10) = 1
          -- trasa oddziału z fałszywym śladem zdradziłaby jego prawdziwe miejsce (#448)
          and private.json_int(e.v -> 0, 1, 2147483647) is distinct from private.trace_squad(p_defense)
          and jsonb_typeof(e.v -> 4) = 'array' and jsonb_array_length(e.v -> 4) > 0
          and private.json_int(e.v -> 2, 0, 63) is not null and private.json_int(e.v -> 3, 0, 63) is not null
      ) p
      where exists (
        select 1 from jsonb_array_elements(p.points) as c(v)
        where private.in_rect(p_region, (c.v ->> 0)::bigint, (c.v ->> 1)::bigint))), '[]'::jsonb),
    -- prawdziwe i fałszywe pułapki (`decoy_traps`, #448) razem, po kratkach, żeby kolejność ich nie rozróżniała
    'traps', coalesce((
      select jsonb_agg(jsonb_build_array(t.kind, t.x, t.y) order by t.y, t.x)
      from (
        select private.json_int(e.v -> 0, 0, 31) as kind,
          private.json_int(e.v -> 1, 0, 63) as x, private.json_int(e.v -> 2, 0, 63) as y
        from (
          select a.v, a.ord from jsonb_array_elements(case when jsonb_typeof(p_defense -> 'traps') = 'array'
              then p_defense -> 'traps' else '[]'::jsonb end) with ordinality as a(v, ord)
          union all
          select a.v, a.ord from jsonb_array_elements(case when jsonb_typeof(p_defense -> 'decoy_traps') = 'array'
              then p_defense -> 'decoy_traps' else '[]'::jsonb end) with ordinality as a(v, ord)
        ) as e
        where e.ord <= 64
          and case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 3 else false end
      ) t
      where t.kind is not null and private.in_rect(p_region, t.x, t.y)), '[]'::jsonb)
  ) end
$$;
revoke all on function private.scout_intel(jsonb, jsonb, integer[]) from public, anon, authenticated;
