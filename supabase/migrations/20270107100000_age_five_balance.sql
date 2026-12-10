-- #956: szkielet epoki V (ADR 0126). Serwer powtarza liczby gry dla poziomów 21–25 (epoka V, V.1–V.5)
-- i przejście IV → V.
--
-- Do tej pory poziomy kończyły się na 20 (`*_age_four_balance.sql` i późniejsze wersje funkcji): funkcje przycinały
-- poziom do 20, a zapis z poziomem ponad 20 był odrzucany (`bad_building`). Teraz (decyzje właścicielki, #46, #956,
-- ADR 0126):
-- - epoka zamku (`private.castle_age`): 4 (epoka V) przy Dworze 21+ i zbadanych O1, G1, A7, G6, A12 oraz
--   TRANSITION_TECHS IV → V = ["O14"] (O14 Szkoła włoska, technologia epoki IV z gałęzi Obrona wymagająca O11 i O13);
--   zapis z Dworem 21+ bez O14 jest odrzucany (`private.castle_buildings_problem`, kod `age_locked`), a poziom ponad
--   MAX_TOTAL_LEVEL = 25 to `bad_building`. Donżon stoi na pierwszym poziomie epoki zamku: 1, 6, 11, 16 albo 21
--   (ADR 0027). Dwór ma jeden poziom na epokę (ADR 0123), więc przebudowa IV → V to zlecenie 20 → 25. Technologie
--   i jednostki z epoki wyższej niż epoka zamku dalej są odrzucane tymi samymi funkcjami co dotąd;
-- - drzewko (`private.tech_tree`) z O14:
--   TECH_TREE = {"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G10": [3, ["A12"]], "G12": [3, ["G4"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]], "S8": [3, ["S5"]]}
-- - koszt i czas budowy to ta sama ciągła krzywa przez 25 poziomów narastająco (BuildConfig):
--   COST_PERCENT = [100, 150, 250, 400, 600, 850, 1150, 1500, 1950, 2500, 3200, 4000, 5000, 6200, 7600, 9300, 11300, 13700, 16500, 19800, 23800, 28600, 34300, 41200, 49400]
--   procent kosztu poziomu 1 (dzielenie całkowite),
--   TIME_MULT = [1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700] razy czas poziomu 1;
-- - umocnienia od epoki II biorą mnożnik ostatniego poziomu poprzedniej epoki plus FORT_TIME_PERCENT = 50 procent
--   przyrostu krzywej ponad ten poziom; w epoce V 1795 + (TIME_MULT − 3500) * 50 / 100 (×2145, 2570, 3070, 3670, 4395);
-- - Dwór (ADR 0123): MANOR_COST = [[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [9000, 7600, 7600, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [27600, 22900, 22900, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [75500, 62200, 62200, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [148000, 122000, 122000, 0]]
--   i MANOR_TIME_S = [0, 0, 0, 0, 0, 0, 0, 0, 0, 28800, 0, 0, 0, 0, 86400, 0, 0, 0, 0, 172800, 0, 0, 0, 0, 302400]
--   (przebudowa na epokę V: 148000/122000/122000 i 84 h; koszt mieści się w grodzie z 5 Magazynami IV.5);
-- - nowy budynek od epoki V wchodzi na poziomie 21 jak od II–IV na 6, 11 i 16 (`private.new_building_ms`, #950);
-- - premie liczą się z poziomu do MAX_TOTAL_LEVEL = 25 (Ages.bonus_level): `private.castle_buildings`
--   przycina poziom do 0..25, a tablice per poziom mają 25 wartości:
--   PRODUCTION = {"4": [0, [60, 90, 120, 160, 200, 240, 280, 330, 380, 440, 500, 570, 640, 720, 800, 890, 980, 1080, 1180, 1290, 1400, 1520, 1640, 1770, 1900]], "16": [2, [40, 60, 80, 110, 140, 170, 200, 230, 270, 310, 350, 400, 450, 510, 570, 630, 700, 770, 850, 930, 1010, 1100, 1190, 1290, 1390]], "28": [2, [60, 90, 120, 160, 200, 240, 280, 330, 380, 440, 500, 570, 640, 720, 800, 890, 980, 1080, 1180, 1290, 1400, 1520, 1640, 1770, 1900]], "30": [1, [40, 60, 80, 110, 140, 170, 200, 230, 270, 310, 350, 400, 450, 510, 570, 630, 700, 770, 850, 930, 1010, 1100, 1190, 1290, 1390]]},
--   limit utrzymania z żywności FOOD_BASE = 20 plus FISHER_FOOD = [40, 60, 80, 110, 140, 170, 200, 230, 270, 310, 350, 400, 450, 510, 570, 630, 700, 770, 850, 930, 1010, 1100, 1190, 1290, 1390]
--   i FARM_FOOD = [60, 90, 120, 160, 200, 240, 280, 330, 380, 440, 500, 570, 640, 720, 800, 890, 980, 1080, 1180, 1290, 1400, 1520, 1640, 1770, 1900],
--   wytwórcy LEVEL_PERCENT = [100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250, 1350, 1450, 1550, 1650, 1750, 1850, 1950, 2050, 2150, 2250]
--   (także żywność Chaty myśliwego, zużycie wejść i górna granica produkcji towarów),
--   Magazyn WAREHOUSE_CAPACITY = [500, 750, 1000, 1500, 2000, 2500, 3000, 3500, 4500, 6000, 7500, 9000, 11000, 13000, 15000, 17500, 20000, 23000, 26000, 29500, 35000, 42500, 51000, 61500, 74000],
--   Młyn MILL_FOOD_PERCENT = [4, 8, 12, 16, 20, 24, 28, 32, 36, 40, 44, 48, 52, 56, 60, 64, 68, 72, 76, 80] (poziomy 6–25),
--   tempo szkolenia TRAINING_SPEED_PERCENT = [100, 120, 140, 170, 200, 230, 260, 300, 340, 400, 460, 520, 590, 660, 740, 820, 910, 1000, 1100, 1200, 1310, 1420, 1540, 1660, 1790],
--   siła umocnień z wytrzymałości LEVEL_HP_PERCENT = [100, 150, 220, 320, 450, 560, 680, 810, 950, 1100, 1260, 1430, 1610, 1800, 2000, 2210, 2430, 2660, 2900, 3150, 3410, 3680, 3960, 4250, 4550]:
--   FORT_POWER = [3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 102, 110, 118, 127, 136, 2, 3, 4, 6, 9, 11, 13, 16, 19, 22, 25, 28, 32, 36, 40, 44, 48, 53, 58, 63, 68, 73, 79, 85, 91, 4, 6, 8, 12, 18, 22, 27, 32, 38, 44, 50, 57, 64, 72, 80, 88, 97, 106, 116, 126, 136, 147, 158, 170, 182, 23, 25, 29, 34, 40, 46, 52, 58, 65, 73, 81, 89, 98, 108, 118, 128, 139, 151, 163, 175, 188, 202, 216, 230, 245, 3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 102, 110, 118, 127, 136, 24, 27, 31, 37, 45, 51, 58, 66, 75, 84, 93, 103, 114, 126, 138, 150, 163, 177, 192, 207, 222, 238, 255, 273, 291]
--   (RAMPART = 0, PALISADE = 1, GATE = 2, TOWER = 3, PLATFORM = 40, ROUND_TOWER = 41, po 25 poziomów każdy);
-- - limit armii (Recruitment.army_limit): Dwór ARMY_PER_MANOR_LEVEL_BY_AGE = [10, 8, 6, 5, 4] za każdy poziom epok I–V
--   (najwyżej 165), Koszary ARMY_PER_BARRACKS_LEVEL = 2 za każdy poziom 1–25;
-- - limit pułapek LIMIT_PER_MANOR_LEVEL = 2 na poziom Dworu 1..25 (`private.trap_limit`);
-- - poziom zlecenia w kolejce 1..25 (`private.build_paid`, `private.segment_orders`, `private.queue_head_ms`)
--   i budowane poziomy do 25 (`private.build_need_ms`);
-- - badania epoki V: RESEARCH_BASE_COST = [[100, 50, 50, 0], [400, 300, 200, 0], [1600, 1200, 800, 0], [6400, 4800, 3200, 0], [25600, 19200, 12800, 0]]
--   z tym samym wzrostem doktryn COST_STEP_PERCENT = 160 i czas BASE_TIME_S = [60, 1800, 7200, 14400, 18000] sekund
--   (`private.research_cost` dla doktryn epoki V); koszt i czas technologii biorą się z tabeli `private.research_tech`
--   (`20270106100000_research_tree_cost.sql`, ADR 0125), do której dochodzi wiersz O14 z gry, więc
--   `private.research_need_ms`, `private.research_level_need_ms` i `private.research_head_ms` zostają bez zmian;
-- - najwyższy poziom doktryny DOCTRINE_MAX_LEVEL = [3, 5, 5, 5, 5] (w epoce V jak w II–IV);
-- - fale po samouczku (PveWaves, ADR 0103): pułap wzrostu przechodzi na epokę V, która do czasu jednostek epoki V
--   (#966) ma skład i towary epoki IV: AGE_BASES = [[8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1]],
--   ENDLESS_GOODS = [[0, 2, 3, 4, 5], [0, 2, 3, 4, 5], [5, 0, 22, 23], [5, 0, 22, 23], [5, 0, 22, 23]]; nagroda za falę epoki V to ×5 (`private.pve_wave_reward` bez zmian);
-- - znaczniki progresji (`public.progress_marks`, #812): poziom Dworu 2..25 i epoka do V.
-- Garnizonu Dworu serwer nie liczy (jak dotąd), a dobór PvP dalej idzie w tej samej epoce
-- (ADR 0010, `players.age` z `private.castle_age`; kolumna przyjmuje 0..9). Botów epoki V jeszcze nie ma (#966).
--
-- Zgodność ze starszym klientem: starszy klient nie zbuduje poziomu 21 (jego gra kończy się na 20), więc jego
-- zapisy przechodzą jak dotąd. Wyższe premie są dla niego tylko hojniejsze. Migrację wgrywa się razem z wydaniem
-- klienta z #956 i podniesieniem `min_code` (ADR 0126, docs/PO-WYDANIU.md). Nowych danych o graczu nie ma.
--
-- Każda funkcja to najnowsza wersja z wcześniejszych migracji z nowymi tablicami i górną granicą 25.
-- `create or replace` zostawia uprawnienia; mimo to powtarzamy je jawnie: revoke dla wszystkich, a grant dla
-- service_role tylko tam, gdzie miały go wcześniejsze migracje. Liczby pilnują testy gry (`tests/test_age_five.gd`
-- i testy zgodności z serwerem) po znacznikach w komentarzach, a pgTAP `supabase/tests/database/age_five_balance_test.sql`.

-- Znaczniki progresji: poziom Dworu do 25 (ograniczenie tabeli z `*_progress_marks.sql`, nazwane od teraz).
do $$
declare
  v_name text;
begin
  select c.conname into v_name
  from pg_constraint c
  where c.conrelid = 'public.progress_marks'::regclass and c.contype = 'c'
    and pg_get_constraintdef(c.oid) like '%manor%';
  if v_name is not null then
    execute format('alter table public.progress_marks drop constraint %I', v_name);
  end if;
end;
$$;
alter table public.progress_marks add constraint progress_marks_value_check
  check ((kind = 'age' and value between 1 and 9) or (kind = 'manor' and value between 2 and 25));

create or replace function private.castle_age(p_castle jsonb)
returns smallint
language sql
immutable
set search_path = ''
as $$
  with m as (
    select coalesce((
        select least(greatest(private.json_int(x.e -> 2, -2147483648, 2147483647), 0), 25)
        from jsonb_array_elements(
            case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
              then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end) as x(e)
        where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end
          and private.json_int(x.e -> 1, 0, 2147483647) = 5
          and private.json_int(x.e -> 0, 1, 2147483647) is not null
          and private.json_int(x.e -> 2, -2147483648, 2147483647) is not null
        order by private.json_int(x.e -> 0, 1, 2147483647)
        limit 1), 0) as level,
      jsonb_typeof(p_castle -> 'research' -> 'done') = 'array' as has_done
  )
  select case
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
grant execute on function private.castle_age(jsonb) to service_role;

create or replace function private.castle_manor_level(p_castle jsonb)
returns smallint
language sql
immutable
set search_path = ''
as $$
  select coalesce((
      select least(greatest(private.json_int(x.e -> 2, -2147483648, 2147483647), 0), 25)
      from jsonb_array_elements(
          case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
            then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end) as x(e)
      where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end
        and private.json_int(x.e -> 1, 0, 2147483647) = 5
        and private.json_int(x.e -> 0, 1, 2147483647) is not null
        and private.json_int(x.e -> 2, -2147483648, 2147483647) is not null
      order by private.json_int(x.e -> 0, 1, 2147483647)
      limit 1), 0)::smallint
$$;
revoke all on function private.castle_manor_level(jsonb) from public, anon, authenticated;

create or replace function private.castle_buildings(p_castle jsonb)
returns table (id bigint, kind bigint, level integer)
language sql
immutable
set search_path = ''
as $$
  select distinct on (b.id) b.id, b.kind, least(greatest(b.lvl, 0), 25)::integer
  from (
    select private.json_int(x.e -> 0, 1, 2147483647) as id,
      private.json_int(x.e -> 1, 0, 2147483647) as kind,
      private.json_int(x.e -> 2, -2147483648, 2147483647) as lvl,
      x.ord
    from jsonb_array_elements(
        case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
          then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end)
      with ordinality as x(e, ord)
    -- case, bo `and` w where nie gwarantuje kolejności, a jsonb_array_length na skalarze rzuca błąd
    where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end
  ) b
  where b.id is not null and b.kind is not null and b.lvl is not null
  order by b.id, b.ord
$$;
revoke all on function private.castle_buildings(jsonb) from public, anon, authenticated;
grant execute on function private.castle_buildings(jsonb) to service_role;

create or replace function private.castle_buildings_problem(p_castle jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_manor_id bigint;
  v_manor bigint;
  -- najwyższy poziom donżonu: pierwszy poziom epoki zamku liczonej przez serwer (1 / 6 / 11 / 16 / 21)
  v_keep bigint := (array[1, 6, 11, 16, 21])[private.castle_age(p_castle) + 1];
begin
  if exists (select 1 from private.castle_levels(p_castle) b where b.level < 0 or b.level > 25) then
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
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind in (34, 35, 36, 37, 38, 39, 41) and b.level between 1 and 10) then
    return 'bad_building';
  end if;
  -- Rusznikarnia (GUNSMITH = 43, #620) i Prochownia (POWDER_HOUSE = 44, #616) stoją od poziomu 16 (IV.1)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind in (43, 44) and b.level between 1 and 15) then
    return 'bad_building';
  end if;
  -- donżon (KEEP = 21) stoi tylko na pierwszym poziomie epoki: 1, 6, 11, 16 albo 21 (ADR 0027)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 21 and b.level not in (1, 6, 11, 16, 21)) then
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
  -- Tablica (NOTICE_BOARD = 45, #707): jedna, poziom 1 (bez placu budowy, bez poziomów)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 45 and b.level <> 1)
      or (select count(*) from private.castle_levels(p_castle) b where b.kind = 45) > 1 then
    return 'bad_building';
  end if;
  select b.id, greatest(b.level, 1) into v_manor_id, v_manor
  from private.castle_levels(p_castle) b where b.kind = 5 order by b.id limit 1;
  v_manor := coalesce(v_manor, 1);
  if exists (select 1 from private.castle_levels(p_castle) b
      where b.id is distinct from v_manor_id
        and b.level > case when b.kind in (23, 33, 45, 47) then 1 when b.kind = 21 then v_keep else v_manor end) then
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
  -- TRANSITION_TECHS III → IV = ["A12"] (ADR 0060)
  if v_manor >= 16 and not (jsonb_typeof(p_castle -> 'research' -> 'done') = 'array'
      and (p_castle -> 'research' -> 'done') @> '["A12"]'::jsonb) then
    return 'age_locked';
  end if;
  -- TRANSITION_TECHS IV → V = ["O14"] (ADR 0126)
  if v_manor >= 21 and not (jsonb_typeof(p_castle -> 'research' -> 'done') = 'array'
      and (p_castle -> 'research' -> 'done') @> '["O14"]'::jsonb) then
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
grant execute on function private.castle_buildings_problem(jsonb) to service_role;

create or replace function private.army_limit(p_castle jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((select 10 * least(greatest(b.level, 1), 5) + 8 * least(greatest(b.level - 5, 0), 5)
        + 6 * least(greatest(b.level - 10, 0), 5)
        + 5 * least(greatest(b.level - 15, 0), 5)
        + 4 * least(greatest(b.level - 20, 0), 5)
      from private.castle_buildings(p_castle) b where b.kind = 5 order by b.id limit 1), 10)
    + 2 * coalesce((select sum(b.level) from private.castle_buildings(p_castle) b where b.kind = 18), 0)::integer
$$;
revoke all on function private.army_limit(jsonb) from public, anon, authenticated;
grant execute on function private.army_limit(jsonb) to service_role;

create or replace function private.castle_capacity(p_castle jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select (1000 + coalesce((select sum((array[500, 750, 1000, 1500, 2000, 2500, 3000, 3500, 4500, 6000, 7500, 9000, 11000, 13000, 15000, 17500, 20000, 23000, 26000, 29500, 35000, 42500, 51000, 61500, 74000])[b.level])
      from private.castle_buildings(p_castle) b where b.kind = 25 and b.level >= 1), 0))::integer
$$;
revoke all on function private.castle_capacity(jsonb) from public, anon, authenticated;
grant execute on function private.castle_capacity(jsonb) to service_role;

create or replace function private.mill_food_percent(p_level integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((select (array[4, 8, 12, 16, 20, 24, 28, 32, 36, 40, 44, 48, 52, 56, 60, 64, 68, 72, 76, 80])[least(m.level - 5, 20)]
    from (select p_level as level) m where m.level >= 6), 0)
$$;
revoke all on function private.mill_food_percent(integer) from public, anon, authenticated;
grant execute on function private.mill_food_percent(integer) to service_role;

create or replace function private.food_production(p_castle jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select ((20 + coalesce((select sum(case b.kind
          when 16 then (array[40, 60, 80, 110, 140, 170, 200, 230, 270, 310, 350, 400, 450, 510, 570, 630, 700, 770, 850, 930, 1010, 1100, 1190, 1290, 1390])[b.level]
          when 28 then (array[60, 90, 120, 160, 200, 240, 280, 330, 380, 440, 500, 570, 640, 720, 800, 890, 980, 1080, 1180, 1290, 1400, 1520, 1640, 1770, 1900])[b.level]
          else 0 end)
        from private.castle_buildings(p_castle) b where b.kind in (16, 28) and b.level >= 1), 0))
      * (100 + case when private.tech_level(p_castle, 'G2') >= 1
          then 15 + 5 * (private.tech_level(p_castle, 'G2') - 1) else 0 end
        + case when private.castle_ruler_perk(p_castle) in (3, 4, 10) then 10 else 0 end
        + private.mill_food_percent((select max(b.level) from private.castle_buildings(p_castle) b where b.kind = 32)))
      / 100)::integer
$$;
revoke all on function private.food_production(jsonb) from public, anon, authenticated;
grant execute on function private.food_production(jsonb) to service_role;

create or replace function private.production_max(p_old jsonb, p_new jsonb)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  with b as (select * from private.buildings_max(p_old, p_new)),
  raw as (
    select r, (array[20, 20, 20, 0])[r + 1] + coalesce((select sum((p.v -> 1 ->> (b.level - 1))::bigint)
        from b join jsonb_each('{"4": [0, [60, 90, 120, 160, 200, 240, 280, 330, 380, 440, 500, 570, 640, 720, 800, 890, 980, 1080, 1180, 1290, 1400, 1520, 1640, 1770, 1900]], "16": [2, [40, 60, 80, 110, 140, 170, 200, 230, 270, 310, 350, 400, 450, 510, 570, 630, 700, 770, 850, 930, 1010, 1100, 1190, 1290, 1390]], "28": [2, [60, 90, 120, 160, 200, 240, 280, 330, 380, 440, 500, 570, 640, 720, 800, 890, 980, 1080, 1180, 1290, 1400, 1520, 1640, 1770, 1900]], "30": [1, [40, 60, 80, 110, 140, 170, 200, 230, 270, 310, 350, 400, 450, 510, 570, 630, 700, 770, 850, 930, 1010, 1100, 1190, 1290, 1390]]}'::jsonb) p(k, v)
          on p.k = b.kind::text and (p.v ->> 0)::integer = r), 0) as amount
    from generate_series(0, 3) r
  ), bonus as (
    select r, coalesce((select sum((t.v ->> 1)::integer
          + 5 * (greatest(private.tech_level(p_old, t.k), private.tech_level(p_new, t.k)) - 1))
        from jsonb_each('{"G1": [0, 20], "G12": [1, 25], "G2": [2, 15]}'::jsonb) t(k, v)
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
      + case when raw.r = 2 then coalesce((select sum(2 * (6 * (array[100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250, 1350, 1450, 1550, 1650, 1750, 1850, 1950, 2050, 2150, 2250])[b.level] / 100))
          from b where b.kind = 6), 0) else 0 end
    from raw join bonus on bonus.r = raw.r
    order by raw.r)::bigint[]
$$;
revoke all on function private.production_max(jsonb, jsonb) from public, anon, authenticated;

create or replace function private.consumption_max(p_old jsonb, p_new jsonb)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  with b as (select * from private.buildings_max(p_old, p_new)),
  rec as (
    select (e ->> 0)::bigint as kind, (e ->> 1)::integer as min_level, (e ->> 2)::bigint as cph, e -> 3 as ins
    from jsonb_array_elements('[[9, 1, 3, {"0": 3, "1": 1}], [9, 1, 3, {"0": 2, "1": 1}], [9, 1, 2, {"0": 2, "1": 2}], [9, 1, 2, {"0": 5, "1": 1}], [11, 1, 2, {"0": 3}], [11, 3, 1, {"0": 4}], [12, 1, 3, {"0": 1}], [8, 1, 2, {"0": 1}], [8, 1, 2, {"0": 2}], [13, 1, 2, {"0": 1}], [14, 1, 3, {"0": 4}], [17, 1, 1, {"2": 10}], [34, 1, 2, {"0": 3}], [35, 1, 1, {"1": 2}], [36, 1, 1, {"0": 1}], [36, 1, 1, {"0": 3}], [38, 1, 1, {"0": 2}], [12, 11, 3, {"0": 1}], [12, 11, 3, {"0": 1}], [43, 1, 1, {"0": 1}], [36, 16, 1, {"0": 1}], [36, 16, 1, {"0": 4}], [12, 16, 3, {"0": 1}], [44, 1, 1, {"1": 1}], [36, 16, 1, {"0": 1}]]'::jsonb) e
  )
  select array(
    select coalesce((select sum(rec.cph * (array[100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250, 1350, 1450, 1550, 1650, 1750, 1850, 1950, 2050, 2150, 2250])[b.level] / 100 * (rec.ins ->> r::text)::bigint)
        from rec join b on b.kind = rec.kind and b.level >= rec.min_level
        where rec.ins ? r::text), 0)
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
    from jsonb_array_elements(private.goods_recipes()) with ordinality as e(v, ord)
  ), p as (
    select r.ord, r.outs, sum(r.cph * (array[100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250, 1350, 1450, 1550, 1650, 1750, 1850, 1950, 2050, 2150, 2250])[least(b.lvl, 25)] / 100) as per_hour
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
  from generate_series(0, 37) s(g)
  cross join a
  left join g on g.good = s.g
  order by s.g
$$;
revoke all on function private.goods_plan(jsonb, jsonb) from public, anon, authenticated;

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
          * case when v.level > case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41) then 11
            when b.kind in (43, 44) then 16 else 1 end then 200 else 100 end / 100
        else private.build_time_ms(b.kind, v.level) end
      * (1 + coalesce((select cardinality(s.extra_ids) from private.segment_orders(p_castle) s where s.pos = 0), 0))
    from (select p_castle -> 'queue' -> 'orders' -> 0 as o) q
    cross join lateral (select private.json_int(q.o -> 'level', 1, 25) as level) v
    join private.castle_levels(p_castle) b on b.id = private.json_int(q.o -> 'building_id', 1, 2147483647)
    where jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'), 0)
$$;
revoke all on function private.queue_head_ms(jsonb) from public, anon, authenticated;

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
          case when n.kind in (32, 48, 49) then 6 when n.kind in (34, 35, 36, 37, 38, 39, 41) then 11 when n.kind in (43, 44) then 16 else 1 end),
          least(n.level, 25)) as l) end), 0)::bigint
  from private.castle_levels(p_new) n
  left join private.castle_levels(p_old) o on o.id = n.id and o.kind = n.kind
  where n.kind <> 21
$$;
revoke all on function private.build_need_ms(jsonb, jsonb) from public, anon, authenticated;

create or replace function private.new_building_ms(p_kind bigint, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce(min(case when e.lvl = s.start then private.build_time_ms(p_kind, e.lvl)
        else private.build_time_ms(p_kind, e.lvl) * 200 / 100 end
      + coalesce((select sum(private.build_time_ms(p_kind, l)) from generate_series(e.lvl + 1, least(p_level, 25)) as l), 0)),
    0)::bigint
  from (select case when p_kind in (32, 48, 49) then 6 when p_kind in (34, 35, 36, 37, 38, 39, 41) then 11
      when p_kind in (43, 44) then 16 else 1 end as start) s
  cross join lateral (select s.start as lvl union select a from unnest(array[6, 11, 16, 21]) a where a > s.start) e
  where e.lvl <= least(p_level, 25)
$$;
revoke all on function private.new_building_ms(bigint, bigint) from public, anon, authenticated;

create or replace function private.segment_orders(p_castle jsonb)
returns table (pos bigint, id bigint, kind bigint, level bigint, extra_ids bigint[], gold bigint)
language sql
immutable
set search_path = ''
as $$
  with q as (
    select o.ord - 1 as pos, o.e, private.json_int(o.e -> 'building_id', 1, 2147483647) as id,
      private.json_int(o.e -> 'level', 1, 25) as level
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

create or replace function private.build_paid(p_castle jsonb)
returns table (id bigint, kind bigint, level bigint, queued boolean)
language sql
immutable
set search_path = ''
as $$
  select b.id, b.kind, l::bigint, false
  from private.castle_levels(p_castle) b
  cross join lateral generate_series(case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41) then 11 when b.kind in (43, 44) then 16 else 1 end, least(greatest(b.level, 0), 25)) as l
  -- donżon rośnie z epoką za darmo (ADR 0027): jego poziomy nie wchodzą do bilansu kosztu budowy
  where b.kind <> 21
  union
  -- zlecenie nowego budynku (plac budowy, poziom 0) płaci wszystkie poziomy od startu rodzaju do swojego (#664),
  -- ulepszenie tylko swój poziom
  select b.id, b.kind, l::bigint, true
  from (
    select private.json_int(o -> 'building_id', 1, 2147483647) as id, private.json_int(o -> 'level', 1, 25) as level
    from jsonb_array_elements(case when jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'
        then p_castle -> 'queue' -> 'orders' else '[]'::jsonb end) o
    where jsonb_typeof(o) = 'object'
  ) q
  join private.castle_levels(p_castle) b on b.id = q.id
  cross join lateral generate_series(case when b.level <= 0
      then least(case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41) then 11 when b.kind in (43, 44) then 16 else 1 end, q.level)
      else q.level end, q.level) as l
  where q.level is not null
  union
  -- kratki odcinka wału i palisady (start rodzaju 1): na placu budowy poziomy 1..poziom zlecenia
  select x.id, s.kind, l::bigint, true
  from private.segment_orders(p_castle) s
  cross join lateral unnest(s.extra_ids) as x(id)
  join private.castle_levels(p_castle) xb on xb.id = x.id
  cross join lateral generate_series(case when xb.level <= 0 then 1 else s.level end, s.level) as l
$$;
revoke all on function private.build_paid(jsonb) from public, anon, authenticated;

create or replace function private.trap_limit(p_castle jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select 2 * least(greatest(coalesce((select b.level from private.castle_levels(p_castle) b
      where b.kind = 5 order by b.id limit 1), 1), 1), 25)
$$;
revoke all on function private.trap_limit(jsonb) from public, anon, authenticated;
grant execute on function private.trap_limit(jsonb) to service_role;

create or replace function private.build_cost(p_kind bigint, p_level bigint)
returns bigint[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_lv integer := least(greatest(p_level, 1), 25)::integer;
  v_base jsonb;
  v_percent bigint;
begin
  if p_kind = 5 then
    return array(select (e #>> '{}')::bigint from jsonb_array_elements(
      ('[[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [9000, 7600, 7600, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [27600, 22900, 22900, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [75500, 62200, 62200, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [148000, 122000, 122000, 0]]'::jsonb
        -> (v_lv - 1))) e);
  end if;
  v_base := '{"0": [10, 0, 10, 0], "1": [20, 0, 5, 0], "2": [60, 20, 20, 0], "3": [120, 40, 40, 0], "4": [80, 0, 30, 0], "6": [60, 0, 20, 0], "7": [80, 20, 20, 0], "8": [100, 20, 30, 0], "9": [80, 20, 20, 0], "10": [60, 0, 20, 0], "11": [100, 0, 30, 0], "12": [80, 10, 20, 0], "13": [90, 0, 30, 0], "14": [60, 40, 10, 0], "15": [30, 0, 20, 0], "16": [70, 0, 10, 0], "17": [100, 20, 40, 0], "18": [100, 20, 40, 0], "19": [140, 30, 40, 0], "20": [120, 10, 40, 0], "21": [150, 60, 40, 0], "22": [120, 20, 40, 10], "24": [100, 40, 30, 0], "25": [100, 40, 0, 0], "26": [5, 0, 15, 0], "27": [60, 40, 40, 0], "28": [60, 0, 20, 0], "29": [40, 30, 10, 0], "30": [100, 0, 30, 0], "31": [100, 20, 30, 0], "32": [120, 60, 20, 0], "34": [80, 20, 20, 0], "35": [100, 40, 30, 0], "36": [100, 60, 30, 0], "37": [110, 70, 30, 0], "38": [100, 60, 30, 0], "39": [10, 20, 15, 0], "40": [30, 0, 10, 0], "41": [130, 60, 40, 0], "42": [60, 40, 10, 0], "43": [120, 80, 30, 0], "44": [120, 80, 30, 0], "46": [100, 20, 40, 0], "47": [100, 20, 40, 0], "48": [20, 0, 10, 0], "49": [80, 0, 20, 0]}'::jsonb
    -> p_kind::text;
  if v_base is null then
    return array[0, 0, 0, 0]::bigint[];
  end if;
  v_percent := (array[100, 150, 250, 400, 600, 850, 1150, 1500, 1950, 2500, 3200, 4000, 5000, 6200, 7600, 9300, 11300, 13700, 16500, 19800, 23800, 28600, 34300, 41200, 49400])[v_lv];
  return array(select (v_base ->> i)::bigint * v_percent / 100 from generate_series(0, 3) i order by i);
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
    when p_level < 1 or p_level > 25 then 0::bigint
    when p_kind = 5 then (array[0, 0, 0, 0, 0, 0, 0, 0, 0, 28800, 0, 0, 0, 0, 86400, 0, 0, 0, 0, 172800, 0, 0, 0, 0, 302400])[p_level]::bigint * 1000
    else coalesce((array[5, 10, 30, 60, 45, 0, 40, 50, 60, 50, 40, 60, 50, 60, 45, 30, 40, 60, 60, 75, 70, 90, 70, 0, 60, 45, 5, 60, 40, 30, 50, 50, 50, 0, 45, 50, 55, 60, 55, 10, 20, 60, 40, 65, 65, 0, 60, 60, 10, 40])[p_kind + 1], 0)::bigint
      * case when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 20
          then 1795 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700])[p_level] - 3500) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 15
          then 720 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700])[p_level] - 1350) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 10
          then 255 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700])[p_level] - 420) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 5
          then 90 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700])[p_level] - 90) * 50 / 100
          else (array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700])[p_level] end * 1000
  end
$$;
revoke all on function private.build_time_ms(bigint, bigint) from public, anon, authenticated;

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
  fort_power constant integer[] := array[3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 102, 110, 118, 127, 136, 2, 3, 4, 6, 9, 11, 13, 16, 19, 22, 25, 28, 32, 36, 40, 44, 48, 53, 58, 63, 68, 73, 79, 85, 91, 4, 6, 8, 12, 18, 22, 27, 32, 38, 44, 50, 57, 64, 72, 80, 88, 97, 106, 116, 126, 136, 147, 158, 170, 182, 23, 25, 29, 34, 40, 46, 52, 58, 65, 73, 81, 89, 98, 108, 118, 128, 139, 151, 163, 175, 188, 202, 216, 230, 245, 3, 4, 6, 9, 13, 16, 20, 24, 28, 33, 37, 42, 48, 54, 60, 66, 72, 79, 87, 94, 102, 110, 118, 127, 136, 24, 27, 31, 37, 45, 51, 58, 66, 75, 84, 93, 103, 114, 126, 138, 150, 163, 177, 192, 207, 222, 238, 255, 273, 291];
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
  -- powyżej 25 liczy się jak 25 (BattleConfig.building_hp), plac budowy (poziom 0) nie liczy się;
  -- Pomost strzelecki (PLATFORM = 40) ma w tablicy piąte miejsce (Strength.FORTS), za wieżą, a Baszta okrągła
  -- (ROUND_TOWER = 41) szóste
  total := total + coalesce((
    select sum(fort_power[(case when b.kind = 40 then 4 when b.kind = 41 then 5 else b.kind end) * 25 + least(b.lv, 25)])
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
grant execute on function private.defense_strength(jsonb, jsonb) to service_role;

create or replace function private.train_ms(p_unit integer, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[20, 20, 25, 40, 30, 30, 45, 25, 50, 35, 60, 90, 15, 10, 40, 45, 50, 60, 45, 30, 20, 25, 75, 60, 80, 100, 120, 150, 30, 70, 75, 25, 60, 120, 120, 120, 90, 75, 45])[p_unit + 1], 0)::bigint
    * 1000 * 100 / (array[100, 120, 140, 170, 200, 230, 260, 300, 340, 400, 460, 520, 590, 660, 740, 820, 910, 1000, 1100, 1200, 1310, 1420, 1540, 1660, 1790])[least(greatest(p_level, 1), 25)]
$$;
revoke all on function private.train_ms(integer, bigint) from public, anon, authenticated;

create or replace function private.research_cost(p_age integer, p_step bigint)
returns bigint[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_out bigint[] := case when p_age >= 4 then array[25600, 19200, 12800, 0] when p_age >= 3 then array[6400, 4800, 3200, 0] when p_age >= 2 then array[1600, 1200, 800, 0] when p_age >= 1 then array[400, 300, 200, 0] else array[100, 50, 50, 0] end;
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

-- Tabela badań z gry (`20270106100000_research_tree_cost.sql`, ADR 0125) z wierszem O14 Szkoła włoska.
create or replace function private.research_tech()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [100, 50, 50, 0, 60000], "A2": [100, 50, 50, 0, 60000], "A3": [160, 50, 140, 0, 126000], "A4": [125, 40, 110, 0, 93000], "A7": [310, 100, 275, 0, 252000], "A21": [195, 65, 175, 0, 159000], "A38": [160, 50, 140, 0, 126000], "A39": [90, 30, 80, 0, 60000], "A40": [125, 40, 110, 0, 93000], "A41": [160, 50, 140, 0, 126000], "A42": [125, 40, 110, 0, 93000], "A43": [160, 50, 140, 0, 126000], "A44": [195, 65, 175, 0, 159000], "A45": [195, 65, 175, 0, 159000], "A35": [125, 40, 110, 0, 93000], "A5": [605, 200, 405, 135, 3060000], "A6": [565, 185, 375, 125, 2790000], "A22": [725, 240, 485, 160, 3870000], "A46": [685, 225, 455, 150, 3600000], "A47": [565, 185, 375, 125, 2790000], "A36": [605, 200, 405, 135, 3060000], "A64": [725, 240, 485, 160, 3870000], "A48": [3725, 1240, 2480, 825, 20160000], "A49": [3885, 1295, 2590, 860, 21240000], "A50": [3885, 1295, 2590, 860, 21240000], "A51": [4695, 1565, 3130, 1040, 26640000], "A8": [4050, 1350, 2700, 900, 22320000], "A23": [4210, 1400, 2805, 935, 23400000], "A11": [2915, 970, 1940, 645, 15480000], "A9": [2430, 810, 1620, 540, 12240000], "A12": [4615, 1535, 3075, 1025, 24264000], "A10": [2590, 860, 1725, 575, 13320000], "A30": [2430, 810, 1620, 540, 12240000], "A24": [13605, 4535, 9070, 3020, 37440000], "A52": [11660, 3885, 7775, 2590, 30960000], "A53": [14900, 4965, 9935, 3310, 41760000], "A54": [12960, 4320, 8640, 2880, 35280000], "A55": [14255, 4750, 9500, 3165, 39600000], "A13": [11015, 3670, 7340, 2445, 28800000], "A14": [13605, 4535, 9070, 3020, 36720000], "A25": [11015, 3670, 7340, 2445, 28800000], "A60": [90, 30, 80, 0, 60000], "A61": [565, 185, 375, 125, 2790000], "A62": [2430, 810, 1620, 540, 12240000], "A63": [3725, 1240, 2480, 825, 20160000], "O1": [90, 150, 60, 0, 90000], "O2": [60, 100, 40, 0, 60000], "O3": [80, 140, 55, 0, 93000], "O25": [100, 50, 50, 0, 60000], "O23": [60, 100, 40, 0, 60000], "O24": [375, 630, 185, 60, 2790000], "O28": [1620, 2700, 810, 270, 12240000], "O29": [2480, 4140, 1240, 410, 20160000], "O4": [405, 675, 200, 65, 3060000], "O5": [375, 630, 185, 60, 2790000], "O30": [375, 630, 185, 60, 2790000], "O6": [1725, 2880, 860, 285, 13320000], "O7": [2160, 3600, 1080, 360, 17280000], "O8": [2160, 3600, 1080, 360, 17280000], "O9": [2375, 3960, 1185, 395, 19440000], "O10": [2375, 3960, 1185, 395, 19440000], "O26": [2160, 3600, 1080, 360, 17280000], "O27": [2590, 4320, 1295, 430, 21240000], "O11": [7340, 12240, 3670, 1220, 28800000], "O12": [7775, 12960, 3885, 1295, 30960000], "O13": [9070, 15120, 4535, 1510, 36720000], "G1": [100, 50, 50, 0, 90000], "G2": [100, 50, 50, 0, 60000], "G18": [100, 50, 50, 0, 60000], "G19": [140, 70, 70, 0, 93000], "G20": [140, 70, 70, 0, 93000], "G21": [100, 50, 50, 0, 60000], "G24": [140, 70, 70, 0, 93000], "G4": [140, 70, 70, 0, 93000], "G28": [100, 50, 50, 0, 60000], "G5": [630, 315, 315, 0, 2790000], "G6": [1010, 505, 505, 0, 4590000], "G29": [675, 335, 335, 0, 3060000], "G22": [2520, 1260, 1260, 0, 11160000], "G23": [3420, 1710, 1710, 0, 16200000], "G10": [12240, 6120, 6120, 0, 28800000], "G12": [10800, 5400, 5400, 0, 24480000], "G25": [100, 50, 50, 0, 60000], "G26": [630, 315, 315, 0, 2790000], "G27": [2700, 1350, 1350, 0, 12240000], "U1": [40, 30, 130, 0, 60000], "U2": [40, 30, 130, 0, 60000], "U3": [250, 185, 630, 185, 2790000], "U13": [1150, 860, 2880, 860, 13320000], "U14": [40, 30, 130, 0, 60000], "U15": [250, 185, 630, 185, 2790000], "U16": [1080, 810, 2700, 810, 12240000], "S1": [50, 30, 120, 0, 60000], "S2": [50, 30, 120, 0, 60000], "S3": [315, 185, 375, 375, 2790000], "S5": [1350, 810, 1620, 1620, 12240000], "S14": [5130, 3075, 6155, 6155, 48600000], "S8": [5760, 3455, 6910, 6910, 26640000], "O14": [16200, 27000, 8100, 2700, 66960000]}'::jsonb
$$;
revoke all on function private.research_tech() from public, anon, authenticated;

create or replace function private.tech_tree()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "O14": [3, ["O11", "O13"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G10": [3, ["A12"]], "G12": [3, ["G4"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]], "S8": [3, ["S5"]]}'::jsonb
$$;
revoke all on function private.tech_tree() from public, anon, authenticated;
grant execute on function private.tech_tree() to service_role;

create or replace function private.doctrine_max_level(p_age integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select (array[3, 5, 5, 5, 5])[least(greatest(coalesce(p_age, 0), 0), 4) + 1]
$$;
revoke all on function private.doctrine_max_level(integer) from public, anon, authenticated;
grant execute on function private.doctrine_max_level(integer) to service_role;

create or replace function private.pve_endless_wave(p_wave integer)
returns integer[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_bases jsonb := '[[8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1]]';
  v_ages integer := jsonb_array_length(v_bases);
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

create or replace function private.pve_wave_goods(p_wave integer)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select case when p_wave < 5 then '{}'::jsonb
    else (select coalesce(jsonb_object_agg(g.value::text, w[2] / 5), '{}'::jsonb)
      from (select private.pve_endless_wave(p_wave) as w) x,
        jsonb_array_elements('[[0, 2, 3, 4, 5], [0, 2, 3, 4, 5], [5, 0, 22, 23], [5, 0, 22, 23], [5, 0, 22, 23]]'::jsonb -> w[1]) g) end
$$;
revoke all on function private.pve_wave_goods(integer) from public, anon, authenticated;
grant execute on function private.pve_wave_goods(integer) to service_role;

