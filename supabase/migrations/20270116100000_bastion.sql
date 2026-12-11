-- #959: Bastion (O14 Szkoła włoska, O17 Krzyżowy ogień, ADR 0139), pięciokątny budynek 2×2 epoki V z grotem.
--
-- Decyzje właścicielki (#959, 11.12.2026):
-- - Bastion (BASTION = 52, BuildingTypes.Kind) stawia się po O14 (`private.locked_new_building`) od razu na poziomie 21
--   (V.1, BuildConfig.FIRST_AGE = 4) i ulepsza do 25. Zapis z Bastionem na poziomie 1–20 to `bad_building`. Zamek
--   epoki IV go nie postawi: poziom budynku nie przekracza poziomu Dworu (`building_over_manor`), a Dwór 21+ wymaga O14
--   (`age_locked`);
-- - wpis Bastionu w zapisie ma dokładnie 8 pól [id, rodzaj, poziom, x, y, 2, 2, grot]: rozmiar 2×2, grot 0..7
--   (BuildingTypes.Facing, N..NW zgodnie z ruchem wskazówek zegara). Inny rozmiar, brak grotu albo grot spoza 0..7
--   to `bad_building`, tak samo Bastion, którego 2×2 zachodzi na inny wpis zabudowy;
-- - limit (BuildConfig.count_limit): BASTION_LIMIT_FIRST = 2 przy Dworze V.1 i o jeden więcej na każdy kolejny poziom
--   Dworu (6 przy V.5), z placami budowy i ruinami; więcej to `bad_building`. TYMCZASOWE;
-- - koszt i czas TYMCZASOWE: baza Baszty okrągłej ×2 z drewnem przyciętym do 150, żeby każdy poziom mieścił się
--   w zamku z jednym Magazynem (ADR 0022): [150, 120, 80, 10] i 60 s, płacona od poziomu 21, więc V.1 = 35700/28560/19040
--   i 2380 złota (złoto bez limitu pojemności, decyzja właścicielki):
--   BUILD_COST = {"0": [10, 0, 10, 0], "1": [20, 0, 5, 0], "2": [60, 20, 20, 0], "3": [120, 40, 40, 0], "4": [80, 0, 30, 0], "6": [60, 0, 20, 0], "7": [80, 20, 20, 0], "8": [100, 20, 30, 0], "9": [80, 20, 20, 0], "10": [60, 0, 20, 0], "11": [100, 0, 30, 0], "12": [80, 10, 20, 0], "13": [90, 0, 30, 0], "14": [60, 40, 10, 0], "15": [30, 0, 20, 0], "16": [70, 0, 10, 0], "17": [100, 20, 40, 0], "18": [100, 20, 40, 0], "19": [140, 30, 40, 0], "20": [120, 10, 40, 0], "21": [150, 60, 40, 0], "22": [120, 20, 40, 10], "24": [100, 40, 30, 0], "25": [100, 40, 0, 0], "26": [5, 0, 15, 0], "27": [60, 40, 40, 0], "28": [60, 0, 20, 0], "29": [40, 30, 10, 0], "30": [100, 0, 30, 0], "31": [100, 20, 30, 0], "32": [120, 60, 20, 0], "34": [80, 20, 20, 0], "35": [100, 40, 30, 0], "36": [100, 60, 30, 0], "37": [110, 70, 30, 0], "38": [100, 60, 30, 0], "39": [10, 20, 15, 0], "40": [30, 0, 10, 0], "41": [130, 60, 40, 0], "42": [60, 40, 10, 0], "43": [120, 80, 30, 0], "44": [120, 80, 30, 0], "46": [100, 20, 40, 0], "47": [100, 20, 40, 0], "48": [20, 0, 10, 0], "49": [80, 0, 20, 0], "51": [120, 80, 30, 0], "52": [150, 120, 80, 10]}
--   BASE_TIME_S = [5, 10, 30, 60, 45, 0, 40, 50, 60, 50, 40, 60, 50, 60, 45, 30, 40, 60, 60, 75, 70, 90, 70, 0, 60, 45, 5, 60, 40, 30, 50, 50, 50, 0, 45, 50, 55, 60, 55, 10, 20, 60, 40, 65, 65, 0, 60, 60, 10, 40, 0, 65, 60]
--   (Trofeum sezonu, rodzaj 50, nie ma czasu budowy), FORT_KINDS = [0, 1, 26, 2, 39, 40, 48] bez zmian,
--   MANOR_COST = [[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [9000, 7600, 7600, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [27600, 22900, 22900, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [75500, 62200, 62200, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [148000, 122000, 122000, 0]]
--   MANOR_TIME_S = [0, 0, 0, 0, 0, 0, 0, 0, 0, 28800, 0, 0, 0, 0, 86400, 0, 0, 0, 0, 172800, 0, 0, 0, 0, 302400];
-- - wymagana technologia nowego budynku:
--   REQUIRED_TECH = {"6": "G18", "7": "G19", "8": "A38", "9": "A39", "10": "A40", "11": "A41", "12": "A42", "13": "A43", "14": "G24", "15": "G20", "16": "G21", "19": "A45", "20": "A44", "22": "S1", "24": "O2", "27": "O1", "30": "G4", "31": "S2", "32": "G5", "34": "G22", "35": "G23", "36": "A48", "37": "A49", "38": "A8", "39": "O10", "41": "O8", "42": "U1", "43": "A55", "44": "G10", "47": "G28", "48": "O4", "49": "G29", "51": "G13", "52": "O14"}
-- W bitwie Bastion strzela jak baszta, z O11 ma 2 działa, a z O17 bije o 25% mocniej i najpierw wrogów pod murem
-- (Battle, BattleConfig). Wynik bitwy liczy i sprawdza serwer powtórką tej samej symulacji (weryfikator), więc
-- `sim_version` idzie jak zwykle z wydaniem.
--
-- Antycheat: klient nie postawi Bastionu bez O14, poniżej 21, ponad limit ani z grotem spoza 0..7, bo serwer sprawdza
-- `private.castle_buildings_problem`, `private.locked_new_building` i bilans kosztu budowy (`private.build_paid`, poziomy
-- od 21). Grot to tylko kierunek budynku w zapisie zamku, bez nowych danych o graczu.
--
-- Zgodność: starszy klient nie zna rodzaju 52 ani nie postawi Bastionu, więc jego zapisy przechodzą jak dotąd. Migrację
-- wgrywa się PRZED wydaniem klienta z #959: bez niej serwer nie zna kosztu, czasu ani technologii Bastionu.
--
-- Każda funkcja niżej to najnowsza wersja z `*_foundry.sql` z dopisanym Bastionem. `create or replace` zostawia
-- uprawnienia; mimo to powtarzamy je jawnie (revoke dla wszystkich, grant dla service_role tam, gdzie był). Liczby
-- pilnują testy gry (`tests/test_bastion.gd` i testy zgodności z serwerem) po znacznikach w komentarzach, a pgTAP
-- `supabase/tests/database/bastion_test.sql`.

-- Koszt poziomu `p_level` (narastająco, 1..25) budynku `p_kind` (BuildConfig.cost), z Bastionem (52).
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
  v_base := '{"0": [10, 0, 10, 0], "1": [20, 0, 5, 0], "2": [60, 20, 20, 0], "3": [120, 40, 40, 0], "4": [80, 0, 30, 0], "6": [60, 0, 20, 0], "7": [80, 20, 20, 0], "8": [100, 20, 30, 0], "9": [80, 20, 20, 0], "10": [60, 0, 20, 0], "11": [100, 0, 30, 0], "12": [80, 10, 20, 0], "13": [90, 0, 30, 0], "14": [60, 40, 10, 0], "15": [30, 0, 20, 0], "16": [70, 0, 10, 0], "17": [100, 20, 40, 0], "18": [100, 20, 40, 0], "19": [140, 30, 40, 0], "20": [120, 10, 40, 0], "21": [150, 60, 40, 0], "22": [120, 20, 40, 10], "24": [100, 40, 30, 0], "25": [100, 40, 0, 0], "26": [5, 0, 15, 0], "27": [60, 40, 40, 0], "28": [60, 0, 20, 0], "29": [40, 30, 10, 0], "30": [100, 0, 30, 0], "31": [100, 20, 30, 0], "32": [120, 60, 20, 0], "34": [80, 20, 20, 0], "35": [100, 40, 30, 0], "36": [100, 60, 30, 0], "37": [110, 70, 30, 0], "38": [100, 60, 30, 0], "39": [10, 20, 15, 0], "40": [30, 0, 10, 0], "41": [130, 60, 40, 0], "42": [60, 40, 10, 0], "43": [120, 80, 30, 0], "44": [120, 80, 30, 0], "46": [100, 20, 40, 0], "47": [100, 20, 40, 0], "48": [20, 0, 10, 0], "49": [80, 0, 20, 0], "51": [120, 80, 30, 0], "52": [150, 120, 80, 10]}'::jsonb
    -> p_kind::text;
  if v_base is null then
    return array[0, 0, 0, 0]::bigint[];
  end if;
  v_percent := (array[100, 150, 250, 400, 600, 850, 1150, 1500, 1950, 2500, 3200, 4000, 5000, 6200, 7600, 9300, 11300, 13700, 16500, 19800, 23800, 28600, 34300, 41200, 49400])[v_lv];
  return array(select (v_base ->> i)::bigint * v_percent / 100 from generate_series(0, 3) i order by i);
end;
$$;
revoke all on function private.build_cost(bigint, bigint) from public, anon, authenticated;

-- Czas poziomu (BuildConfig.time_ms): Bastion 60 s na poziomie 1, Trofeum (50) bez czasu.
create or replace function private.build_time_ms(p_kind bigint, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case
    when p_level < 1 or p_level > 25 then 0::bigint
    when p_kind = 5 then (array[0, 0, 0, 0, 0, 0, 0, 0, 0, 28800, 0, 0, 0, 0, 86400, 0, 0, 0, 0, 172800, 0, 0, 0, 0, 302400])[p_level]::bigint * 1000
    else coalesce((array[5, 10, 30, 60, 45, 0, 40, 50, 60, 50, 40, 60, 50, 60, 45, 30, 40, 60, 60, 75, 70, 90, 70, 0, 60, 45, 5, 60, 40, 30, 50, 50, 50, 0, 45, 50, 55, 60, 55, 10, 20, 60, 40, 65, 65, 0, 60, 60, 10, 40, 0, 65, 60])[p_kind + 1], 0)::bigint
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

-- Nowy budynek bez technologii z BuildConfig.REQUIRED_TECH: Bastion po O14 Szkoła włoska.
create or replace function private.locked_new_building(p_old jsonb, p_new jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select exists (
    select 1
    from private.castle_levels(p_new) n
    cross join lateral (select ('{"6": "G18", "7": "G19", "8": "A38", "9": "A39", "10": "A40", "11": "A41", "12": "A42", "13": "A43", "14": "G24", "15": "G20", "16": "G21", "19": "A45", "20": "A44", "22": "S1", "24": "O2", "27": "O1", "30": "G4", "31": "S2", "32": "G5", "34": "G22", "35": "G23", "36": "A48", "37": "A49", "38": "A8", "39": "O10", "41": "O8", "42": "U1", "43": "A55", "44": "G10", "47": "G28", "48": "O4", "49": "G29", "51": "G13", "52": "O14"}'::jsonb ->> n.kind::text) as tech) r
    where r.tech is not null
      and not exists (select 1 from private.castle_levels(p_old) o where o.id = n.id and o.kind = n.kind)
      -- coalesce: zapis bez `research` to brak technologii (null nie może przepuścić budynku)
      and not coalesce(jsonb_typeof(p_new -> 'research' -> 'done') = 'array'
        and (p_new -> 'research' -> 'done') @> jsonb_build_array(r.tech), false))
  -- Kapliczka (CHAPEL = 42) na poziomie 6+ to Kaplica: nowy poziom 6+ (w zabudowie albo w kolejce) wymaga U3
  or exists (
    select 1
    from private.build_paid(p_new) n
    where n.kind = 42 and n.level >= 6
      and not exists (select 1 from private.build_paid(p_old) o where o.id = n.id and o.kind = n.kind and o.level = n.level)
      and not coalesce(jsonb_typeof(p_new -> 'research' -> 'done') = 'array'
        and (p_new -> 'research' -> 'done') @> '["U3"]'::jsonb, false))
$$;
revoke all on function private.locked_new_building(jsonb, jsonb) from public, anon, authenticated;

-- Poprawność zabudowy: Bastion od poziomu 21, 2×2 z grotem 0..7, bez nakładania na inne budynki i najwyżej tyle,
-- ile pozwala Dwór.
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
  -- Odlewnia dział (FOUNDRY = 51, #960, ADR 0130): najwyżej jedna, z placem budowy i ruiną (druga nie podwaja żelaza)
  if (select count(*) from private.castle_levels(p_castle) b where b.kind = 51) > 1 then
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
  -- poziom Dworu, z placami budowy i ruinami; przed epoką V żadnego. Case w nawiasie, bo warunek `if` kończy się
  -- na pierwszym `then` poza nawiasami
  if (select count(*) from private.castle_levels(p_castle) b where b.kind = 52)
      > (case when v_manor >= 21 then 2 + (v_manor - 21) else 0 end) then
    return 'bad_building';
  end if;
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

-- Zlecenie w toku: Odlewnia dział i Bastion wchodzą na poziomie 21.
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
            when b.kind in (43, 44) then 16 when b.kind in (51, 52) then 21 else 1 end then 200 else 100 end / 100
        else private.build_time_ms(b.kind, v.level) end
      * (1 + coalesce((select cardinality(s.extra_ids) from private.segment_orders(p_castle) s where s.pos = 0), 0))
    from (select p_castle -> 'queue' -> 'orders' -> 0 as o) q
    cross join lateral (select private.json_int(q.o -> 'level', 1, 25) as level) v
    join private.castle_levels(p_castle) b on b.id = private.json_int(q.o -> 'building_id', 1, 2147483647)
    where jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'), 0)
$$;
revoke all on function private.queue_head_ms(jsonb) from public, anon, authenticated;

-- Czas budowy między zapisami: poziomy Odlewni i Bastionu od 21.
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
          case when n.kind in (32, 48, 49) then 6 when n.kind in (34, 35, 36, 37, 38, 39, 41) then 11 when n.kind in (43, 44) then 16 when n.kind in (51, 52) then 21 else 1 end),
          least(n.level, 25)) as l) end), 0)::bigint
  from private.castle_levels(p_new) n
  left join private.castle_levels(p_old) o on o.id = n.id and o.kind = n.kind
  where n.kind <> 21
$$;
revoke all on function private.build_need_ms(jsonb, jsonb) from public, anon, authenticated;

-- Czas nowego budynku od wybranej epoki (#950): Odlewnia i Bastion od 21.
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
      when p_kind in (43, 44) then 16 when p_kind in (51, 52) then 21 else 1 end as start) s
  cross join lateral (select s.start as lvl union select a from unnest(array[6, 11, 16, 21]) a where a > s.start) e
  where e.lvl <= least(p_level, 25)
$$;
revoke all on function private.new_building_ms(bigint, bigint) from public, anon, authenticated;

-- Opłacone poziomy: Odlewnia i Bastion od 21.
create or replace function private.build_paid(p_castle jsonb)
returns table (id bigint, kind bigint, level bigint, queued boolean)
language sql
immutable
set search_path = ''
as $$
  select b.id, b.kind, l::bigint, false
  from private.castle_levels(p_castle) b
  cross join lateral generate_series(case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41) then 11 when b.kind in (43, 44) then 16 when b.kind in (51, 52) then 21 else 1 end, least(greatest(b.level, 0), 25)) as l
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
      then least(case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41) then 11 when b.kind in (43, 44) then 16 when b.kind in (51, 52) then 21 else 1 end, q.level)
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

-- Zwiad (#959, ADR 0139): odsłonięty Bastion niesie grot, żeby zarys w planie ataku patrzył tam, gdzie prawdziwy
-- (ScoutIntel.from_server, BuildGrid.place_outline). Wpis budynku [x, y, szer., wys., rodzaj, poziom] dostaje u Bastionu
-- siódme pole: grot 0..7. Starszy klient bierze tylko wpisy z 6 polami, więc Bastion (którego i tak nie zna) pomija.
-- Reszta funkcji bez zmian względem `*_scouting.sql`.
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
      select jsonb_agg(case when b.kind = 52 and b.facing is not null
          then jsonb_build_array(b.x, b.y, b.w, b.h, b.kind, b.level, b.facing)
          else jsonb_build_array(b.x, b.y, b.w, b.h, b.kind, b.level) end order by b.ord)
      from (
        select private.json_int(e.v -> 3, 0, 63)::integer as x,
          private.json_int(e.v -> 4, 0, 63)::integer as y,
          private.json_int(e.v -> 5, 1, 64)::integer as w,
          private.json_int(e.v -> 6, 1, 64)::integer as h,
          private.json_int(e.v -> 1, 0, 255)::integer as kind,
          least(greatest(private.json_int(e.v -> 2, -1000, 1000), 0), 5)::integer as level,
          -- zagnieżdżony case: długość tylko dla tablicy (kolejność warunków w AND nie jest pewna)
          case when jsonb_typeof(e.v) = 'array' then
            case when jsonb_array_length(e.v) = 8 then private.json_int(e.v -> 7, 0, 7)::integer end end as facing,
          e.ord
        from jsonb_array_elements(
            case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
              then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end) with ordinality as e(v, ord)
        -- CASE, bo SQL nie gwarantuje kolejności warunków w AND (długość skalara rzuca błąd)
        where e.ord <= 400
          and case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 7 else false end
      ) b
      where b.x is not null and b.y is not null and b.w is not null and b.h is not null
        and b.kind is not null and b.level is not null
        and b.x < p_region[1] + p_region[3] and b.x + b.w > p_region[1]
        and b.y < p_region[2] + p_region[4] and b.y + b.h > p_region[2]), '[]'::jsonb),
    -- zadania obrony [id oddziału, zadanie, x, y, trasa]; klasa z oddziału w zamku [id, rodzaj, liczba]
    'squads', coalesce((
      select jsonb_agg(jsonb_build_array(private.unit_class(s.unit), o.x, o.y) order by o.ord)
      from (
        select private.json_int(e.v -> 0, 1, 2147483647) as id,
          private.json_int(e.v -> 2, 0, 63) as x, private.json_int(e.v -> 3, 0, 63) as y, e.ord
        from jsonb_array_elements(case when jsonb_typeof(p_defense -> 'orders') = 'array'
            then p_defense -> 'orders' else '[]'::jsonb end) with ordinality as e(v, ord)
        where e.ord <= 64
          and case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 4 else false end
      ) o
      join lateral (
        select private.json_int(q.v -> 1, 0, 15)::integer as unit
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
          and jsonb_typeof(e.v -> 4) = 'array' and jsonb_array_length(e.v -> 4) > 0
          and private.json_int(e.v -> 2, 0, 63) is not null and private.json_int(e.v -> 3, 0, 63) is not null
      ) p
      where exists (
        select 1 from jsonb_array_elements(p.points) as c(v)
        where private.in_rect(p_region, (c.v ->> 0)::bigint, (c.v ->> 1)::bigint))), '[]'::jsonb),
    'traps', coalesce((
      select jsonb_agg(jsonb_build_array(t.kind, t.x, t.y) order by t.ord)
      from (
        select private.json_int(e.v -> 0, 0, 31) as kind,
          private.json_int(e.v -> 1, 0, 63) as x, private.json_int(e.v -> 2, 0, 63) as y, e.ord
        from jsonb_array_elements(case when jsonb_typeof(p_defense -> 'traps') = 'array'
            then p_defense -> 'traps' else '[]'::jsonb end) with ordinality as e(v, ord)
        where e.ord <= 64
          and case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 3 else false end
      ) t
      where t.kind is not null and private.in_rect(p_region, t.x, t.y)), '[]'::jsonb)
  ) end
$$;
revoke all on function private.scout_intel(jsonb, jsonb, integer[]) from public, anon, authenticated;
grant execute on function private.scout_intel(jsonb, jsonb, integer[]) to service_role;
