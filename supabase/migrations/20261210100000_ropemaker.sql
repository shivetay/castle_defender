-- #819: Powroźnik, pierwszy wytwórca epoki II: lina z lnu dla Taranu i Perriery (ADR 0101).
--
-- Powroźnik (ROPEMAKER = 49, G29 Powroźnictwo) robi z 3 lnu (FLAX = 5) jedną linę (ROPE = 37, GoodsConfig.Good), 8–15 na
-- godzinę na II.1–II.5, bez surowców i bez złota (ADR 0033). Stawia się od razu na poziomie 6 („poziom 1/5, epoka II”,
-- ADR 0011) i ulepsza dalej jak inni wytwórcy. Linę zużywa przy rekrutacji Taran (1, obok 2 mokrych skór) i Perriera (2).
-- Bitwa się nie zmienia (Powroźnik to zwykły drewniany wytwórca), więc `sim_version` ustawia jak zwykle wydanie.
-- Liczby TYMCZASOWE. Każda funkcja niżej to najnowsza wersja z `*_stakes.sql` (koszt, czas, technologia i poziomy budowy),
-- `*_mines_spy_network.sql` (drzewko), `*_iron_buckler.sql` (towary) i `*_knight.sql` (towary jednostek) z nowymi
-- tablicami:
-- - koszt poziomu 1 (`private.build_cost`), jak Cięciwiarz, czyli II.1 = ×8,5 = 680/0/170:
--   BUILD_COST = {"0": [10, 0, 10, 0], "1": [20, 0, 5, 0], "2": [60, 20, 20, 0], "3": [120, 40, 40, 0], "4": [80, 0, 30, 0], "6": [60, 0, 20, 0], "7": [80, 20, 20, 0], "8": [100, 20, 30, 0], "9": [80, 20, 20, 0], "10": [60, 0, 20, 0], "11": [100, 0, 30, 0], "12": [80, 10, 20, 0], "13": [90, 0, 30, 0], "14": [60, 40, 10, 0], "15": [30, 0, 20, 0], "16": [70, 0, 10, 0], "17": [100, 20, 40, 0], "18": [100, 20, 40, 0], "19": [140, 30, 40, 0], "20": [120, 10, 40, 0], "21": [150, 60, 40, 0], "22": [120, 20, 40, 10], "24": [100, 40, 30, 0], "25": [100, 40, 0, 0], "26": [5, 0, 15, 0], "27": [60, 40, 40, 0], "28": [60, 0, 20, 0], "29": [40, 30, 10, 0], "30": [100, 0, 30, 0], "31": [100, 20, 30, 0], "32": [120, 60, 20, 0], "34": [80, 20, 20, 0], "35": [100, 40, 30, 0], "36": [100, 60, 30, 0], "37": [110, 70, 30, 0], "38": [100, 60, 30, 0], "39": [10, 20, 15, 0], "40": [30, 0, 10, 0], "41": [130, 60, 40, 0], "42": [60, 40, 10, 0], "43": [120, 80, 30, 0], "44": [120, 80, 30, 0], "46": [100, 20, 40, 0], "47": [100, 20, 40, 0], "48": [20, 0, 10, 0], "49": [80, 0, 20, 0]}
-- - czas poziomu 1 (`private.build_time_ms`), 40 s jak Cięciwiarz (Powroźnik nie jest umocnieniem,
--   FORT_KINDS = [0, 1, 26, 2, 39, 40, 48]):
--   BASE_TIME_S = [5, 10, 30, 60, 45, 0, 40, 50, 60, 50, 40, 60, 50, 60, 45, 30, 40, 60, 60, 75, 70, 90, 70, 0, 60, 45, 5, 60, 40, 30, 50, 50, 50, 0, 45, 50, 55, 60, 55, 10, 20, 60, 40, 65, 65, 0, 60, 60, 10, 40]
-- - wymagana technologia nowego budynku (`private.locked_new_building`), Powroźnik po G29:
--   REQUIRED_TECH = {"6": "G18", "7": "G19", "8": "A38", "9": "A39", "10": "A40", "11": "A41", "12": "A42", "13": "A43", "14": "G24", "15": "G20", "16": "G21", "19": "A45", "20": "A44", "22": "S1", "24": "O2", "27": "O1", "30": "G4", "31": "S2", "32": "G5", "34": "G22", "35": "G23", "36": "A48", "37": "A49", "38": "A8", "39": "O10", "41": "O8", "42": "U1", "43": "A55", "44": "G10", "47": "G28", "48": "O4", "49": "G29"}
-- - drzewko (`private.tech_tree`): G29 Powroźnictwo, gospodarka, epoka II (1), wymaga G20. Zapis z G29 w zamku epoki I
--   odrzuca dalej `private.castle_research_problem` (`research_age`), a bez G20 (`research_locked`):
--   TECH_TREE = {"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G10": [3, ["A12"]], "G12": [3, ["G4"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]], "S8": [3, ["S5"]]}
-- - poziomy opłacone i budowane (`private.build_paid`, `private.build_need_ms`, `private.queue_head_ms`) zaczynają się
--   dla Powroźnika od 6 jak dla Młyna i Częstokołu, a zapis z Powroźnikiem na poziomie 1–5 jest odrzucany
--   (`private.castle_buildings_problem`, `bad_building`). Zamek epoki I go nie postawi: poziom budynku nie przekracza
--   poziomu Dworu (`building_over_manor`), a Dwór 6+ wymaga przejścia epoki (`age_locked`);
-- - przepisy wytwórców (`private.goods_recipes`, kolejność GoodsConfig.RECIPES, nowy na końcu, bo ułamki cykli
--   w zapisie są indeksowane pozycją przepisu):
--   GOODS_RECIPES = [[6, 1, 6, {"0": 2, "2": 1, "3": 1, "4": 2}], [15, 1, 6, {"5": 3}], [7, 1, 4, {"1": 1}], [10, 1, 4, {"14": 1}], [10, 1, 4, {"14": 1}], [9, 1, 3, {"10": 1}], [9, 1, 3, {"11": 2}], [9, 1, 2, {"13": 1}], [9, 1, 2, {"12": 1}], [11, 1, 2, {"15": 1}], [11, 3, 1, {"16": 1}], [12, 1, 3, {"17": 10}], [8, 1, 2, {"6": 1}], [8, 1, 2, {"8": 1}], [8, 1, 1, {"7": 1}], [8, 1, 1, {"9": 1}], [13, 1, 2, {"18": 1}], [13, 1, 2, {"19": 1}], [14, 1, 3, {"20": 1}], [17, 1, 1, {"21": 1}], [34, 1, 2, {"22": 1}], [35, 1, 1, {"23": 1}], [36, 1, 1, {"24": 1}], [36, 1, 1, {"25": 1}], [37, 1, 1, {"26": 1}], [37, 1, 1, {"27": 1}], [38, 1, 1, {"28": 1}], [12, 11, 3, {"17": 10}], [12, 11, 3, {"29": 10}], [43, 1, 1, {"30": 1}], [36, 16, 1, {"31": 1}], [36, 16, 1, {"32": 1}], [37, 16, 1, {"33": 1}], [12, 16, 3, {"34": 10}], [44, 1, 1, {"35": 1}], [36, 16, 1, {"36": 1}], [49, 1, 2, {"37": 1}]]
--   Pojemność zbrojowni bez zmian: ARMORY_CAPACITY = 1000 na każdy towar;
-- - liczba towarów (`private.castle_goods_problem`, `private.goods_amounts`, `private.goods_plan`,
--   `private.goods_balance`): GOODS_COUNT = 38, a zapis starszego klienta z OLD_GOODS_COUNTS = 22, 24, 26, 28, 30, 31, 35, 36, 37
--   dalej przechodzi (brakujące towary to 0), żeby gracz bez aktualizacji nie dostał `bad_goods`. Starszy klient nie
--   zna rodzaju 49 ani G29, więc ich nie zapisuje;
-- - górna granica zużycia surowców (`private.consumption_max`) bez zmian: lina nie zużywa surowców;
-- - bilans zużycia towarów (`private.goods_recipe_inputs`, `private.goods_balance`): lina bez lnu dostaje
--   `goods_no_inputs`:
--   GOODS_RECIPE_INPUTS = [{}, {}, {"0": 2}, {"3": 2}, {"5": 2}, {}, {}, {}, {}, {"14": 1}, {"1": 1, "14": 1}, {"2": 1, "4": 2}, {"1": 2}, {"1": 1}, {"1": 1, "5": 2}, {"0": 2}, {"1": 2}, {"1": 1}, {}, {}, {}, {"22": 1}, {"23": 1}, {"23": 1}, {"1": 1, "23": 2}, {"1": 1, "23": 3}, {"14": 1, "23": 1}, {"4": 2, "23": 1}, {"4": 1, "23": 1}, {"23": 2}, {"23": 1}, {"23": 1}, {"1": 1, "23": 2}, {"23": 1}, {"22": 2}, {"23": 2}, {"5": 3}]
-- - towary jednostek (`private.unit_goods_cost`): Taran (11) płaci 2 mokre skóry i linę, Perriera (24) 2 liny.
--   Koszty zależne od epoki (`private.unit_goods_cost_at`, AGE_GOODS_COST) bez zmian:
--   UNIT_GOODS_COST = [{"13": 1}, {"11": 2}, {"15": 1, "17": 20}, {"6": 1, "8": 1}, {"20": 2}, {"0": 2}, {"18": 1, "21": 1}, {"10": 1}, {"6": 1, "7": 1, "8": 1}, {"16": 1, "17": 20}, {"12": 1, "18": 1, "21": 1}, {"9": 2, "37": 1}, {}, {}, {"18": 1, "21": 1}, {"19": 1, "21": 1}, {"8": 1, "26": 1}, {"25": 1, "26": 1}, {"28": 1, "29": 10}, {"8": 1, "24": 1}, {}, {}, {"9": 2}, {"14": 1}, {"37": 2}, {"23": 10}, {"23": 20}, {"9": 2}, {}, {"32": 1, "33": 1}, {"30": 1, "34": 10, "35": 2}, {"31": 1}, {"20": 2, "35": 2}, {"23": 15, "35": 2}, {"23": 25, "35": 3}, {"23": 40, "35": 5}, {"19": 1, "21": 1, "23": 20}, {"12": 1, "18": 1, "21": 1, "24": 1, "27": 1}]
--   Starszy klient nie zdejmuje liny, więc po tej migracji jego nowy Taran albo nowa Perriera dostaje `unit_no_goods`
--   (jak Hakownik po `*_powder_house.sql`); szkoli się je z klientem z #819.
-- Produkcja surowców (`private.production_max`) się nie zmienia. Nowych danych o graczu nie ma. Migrację wgrywa się
-- PRZED wydaniem klienta z #819: nowy klient zapisuje 38 towarów i budynek 49, a serwer bez migracji odrzuci taki
-- zapis (`bad_goods`); starszy klient po migracji działa dalej (poza nowym Taranem i Perrierą, patrz wyżej).
--
-- `create or replace` zostawia uprawnienia; mimo to powtarzamy je jawnie (revoke dla wszystkich, a grant dla
-- service_role tam, gdzie był). Liczby pilnują testy gry (`tests/test_ropemaker.gd` i testy zgodności z serwerem)
-- po znacznikach w komentarzach, a pgTAP `supabase/tests/database/ropemaker_test.sql`.

-- Koszt poziomu `p_level` (narastająco, 1..20) budynku `p_kind` (BuildConfig.cost), z Powroźnikiem.
create or replace function private.build_cost(p_kind bigint, p_level bigint)
returns bigint[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_lv integer := least(greatest(p_level, 1), 20)::integer;
  v_base jsonb;
  v_percent bigint;
begin
  if p_kind = 5 then
    return array(select (e #>> '{}')::bigint from jsonb_array_elements(
      ('[[0, 0, 0, 0], [300, 200, 200, 0], [500, 350, 350, 0], [750, 550, 550, 0], [1000, 800, 800, 0], [1000, 1000, 1000, 0], [1300, 1100, 1100, 0], [1700, 1400, 1400, 0], [2200, 1800, 1800, 0], [2800, 2300, 2300, 0], [3500, 2900, 2900, 0], [4300, 3600, 3600, 0], [5300, 4400, 4400, 0], [6500, 5400, 5400, 0], [8000, 6600, 6600, 0], [9800, 8100, 8100, 0], [12000, 9900, 9900, 0], [14600, 12000, 12000, 0], [17700, 14600, 14600, 0], [21400, 17600, 17600, 0]]'::jsonb
        -> (v_lv - 1))) e);
  end if;
  v_base := '{"0": [10, 0, 10, 0], "1": [20, 0, 5, 0], "2": [60, 20, 20, 0], "3": [120, 40, 40, 0], "4": [80, 0, 30, 0], "6": [60, 0, 20, 0], "7": [80, 20, 20, 0], "8": [100, 20, 30, 0], "9": [80, 20, 20, 0], "10": [60, 0, 20, 0], "11": [100, 0, 30, 0], "12": [80, 10, 20, 0], "13": [90, 0, 30, 0], "14": [60, 40, 10, 0], "15": [30, 0, 20, 0], "16": [70, 0, 10, 0], "17": [100, 20, 40, 0], "18": [100, 20, 40, 0], "19": [140, 30, 40, 0], "20": [120, 10, 40, 0], "21": [150, 60, 40, 0], "22": [120, 20, 40, 10], "24": [100, 40, 30, 0], "25": [100, 40, 0, 0], "26": [5, 0, 15, 0], "27": [60, 40, 40, 0], "28": [60, 0, 20, 0], "29": [40, 30, 10, 0], "30": [100, 0, 30, 0], "31": [100, 20, 30, 0], "32": [120, 60, 20, 0], "34": [80, 20, 20, 0], "35": [100, 40, 30, 0], "36": [100, 60, 30, 0], "37": [110, 70, 30, 0], "38": [100, 60, 30, 0], "39": [10, 20, 15, 0], "40": [30, 0, 10, 0], "41": [130, 60, 40, 0], "42": [60, 40, 10, 0], "43": [120, 80, 30, 0], "44": [120, 80, 30, 0], "46": [100, 20, 40, 0], "47": [100, 20, 40, 0], "48": [20, 0, 10, 0], "49": [80, 0, 20, 0]}'::jsonb
    -> p_kind::text;
  if v_base is null then
    return array[0, 0, 0, 0]::bigint[];
  end if;
  v_percent := (array[100, 150, 250, 400, 600, 850, 1150, 1500, 1950, 2500, 3200, 4000, 5000, 6200, 7600, 9300, 11300, 13700, 16500, 19800])[v_lv];
  return array(select (v_base ->> i)::bigint * v_percent / 100 from generate_series(0, 3) i order by i);
end;
$$;

-- Czas budowy poziomu `p_level` (narastająco) w ms jak BuildConfig.time_ms, z Powroźnikiem (40 s jak Cięciwiarz).
create or replace function private.build_time_ms(p_kind bigint, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case
    when p_level < 1 or p_level > 20 then 0::bigint
    when p_kind = 5 then (array[0, 600, 3600, 14400, 43200, 50400, 64800, 86400, 108000, 144000, 172800, 201600, 230400, 259200, 302400, 302400, 302400, 302400, 302400, 302400])[p_level]::bigint * 1000
    else coalesce((array[5, 10, 30, 60, 45, 0, 40, 50, 60, 50, 40, 60, 50, 60, 45, 30, 40, 60, 60, 75, 70, 90, 70, 0, 60, 45, 5, 60, 40, 30, 50, 50, 50, 0, 45, 50, 55, 60, 55, 10, 20, 60, 40, 65, 65, 0, 60, 60, 10, 40])[p_kind + 1], 0)::bigint
      * case when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 15
          then 720 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500])[p_level] - 1350) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 10
          then 255 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500])[p_level] - 420) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 5
          then 90 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500])[p_level] - 90) * 50 / 100
          else (array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500])[p_level] end * 1000
  end
$$;

-- Czy nowy budynek nie ma swojej technologii (BuildConfig.REQUIRED_TECH, z G29 dla Powroźnika) albo czy Kapliczka
-- rośnie do Kaplicy (nowy poziom 6+) bez U3 (BuildConfig.level_techs).
create or replace function private.locked_new_building(p_old jsonb, p_new jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select exists (
    select 1
    from private.castle_levels(p_new) n
    cross join lateral (select ('{"6": "G18", "7": "G19", "8": "A38", "9": "A39", "10": "A40", "11": "A41", "12": "A42", "13": "A43", "14": "G24", "15": "G20", "16": "G21", "19": "A45", "20": "A44", "22": "S1", "24": "O2", "27": "O1", "30": "G4", "31": "S2", "32": "G5", "34": "G22", "35": "G23", "36": "A48", "37": "A49", "38": "A8", "39": "O10", "41": "O8", "42": "U1", "43": "A55", "44": "G10", "47": "G28", "48": "O4", "49": "G29"}'::jsonb ->> n.kind::text) as tech) r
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

-- Opłacone poziomy budynków i zleceń; Młyn, Częstokół i Powroźnik od poziomu 6.
create or replace function private.build_paid(p_castle jsonb)
returns table (id bigint, kind bigint, level bigint, queued boolean)
language sql
immutable
set search_path = ''
as $$
  select b.id, b.kind, l::bigint, false
  from private.castle_levels(p_castle) b
  cross join lateral generate_series(case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41) then 11 when b.kind in (43, 44) then 16 else 1 end, least(greatest(b.level, 0), 20)) as l
  -- donżon rośnie z epoką za darmo (ADR 0027): jego poziomy nie wchodzą do bilansu kosztu budowy
  where b.kind <> 21
  union
  -- zlecenie nowego budynku (plac budowy, poziom 0) płaci wszystkie poziomy od startu rodzaju do swojego (#664),
  -- ulepszenie tylko swój poziom
  select b.id, b.kind, l::bigint, true
  from (
    select private.json_int(o -> 'building_id', 1, 2147483647) as id, private.json_int(o -> 'level', 1, 20) as level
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

-- Czas budowy nowych poziomów od startu rodzaju (Młyn, Częstokół i Powroźnik od 6), donżon za darmo.
create or replace function private.build_need_ms(p_old jsonb, p_new jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce(sum(private.build_time_ms(n.kind, l)), 0)::bigint
  from private.castle_levels(p_new) n
  left join private.castle_levels(p_old) o on o.id = n.id and o.kind = n.kind
  -- donżon rośnie z epoką za darmo i od razu (ADR 0027): jego poziomy nie mają czasu budowy
  cross join lateral generate_series(greatest(greatest(coalesce(o.level, 0), 0) + 1,
    case when n.kind in (32, 48, 49) then 6 when n.kind in (34, 35, 36, 37, 38, 39, 41) then 11 when n.kind in (43, 44) then 16 else 1 end), least(n.level, 20)) as l
  where n.kind <> 21
$$;

-- Czas pierwszego zlecenia w kolejce; nowy budynek od startu rodzaju (Młyn, Częstokół i Powroźnik od 6, #664).
create or replace function private.queue_head_ms(p_castle jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce((
    select case
        -- nowy budynek (plac budowy): suma czasów od startu rodzaju do poziomu zlecenia (#664)
        when b.level <= 0 then (select sum(private.build_time_ms(b.kind, l))
          from generate_series(least(case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41) then 11 when b.kind in (43, 44) then 16 else 1 end,
            v.level), v.level) as l)
        else private.build_time_ms(b.kind, v.level) end
      * (1 + coalesce((select cardinality(s.extra_ids) from private.segment_orders(p_castle) s where s.pos = 0), 0))
    from (select p_castle -> 'queue' -> 'orders' -> 0 as o) q
    cross join lateral (select private.json_int(q.o -> 'level', 1, 20) as level) v
    join private.castle_levels(p_castle) b on b.id = private.json_int(q.o -> 'building_id', 1, 2147483647)
    where jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'), 0)
$$;

-- Reguły poziomów i kolejki zamku, z Powroźnikiem od poziomu 6.
create or replace function private.castle_buildings_problem(p_castle jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_manor_id bigint;
  v_manor bigint;
  -- najwyższy poziom donżonu: pierwszy poziom epoki zamku liczonej przez serwer (1 / 6 / 11 / 16)
  v_keep bigint := (array[1, 6, 11, 16])[private.castle_age(p_castle) + 1];
begin
  if exists (select 1 from private.castle_levels(p_castle) b where b.level < 0 or b.level > 20) then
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
  -- donżon (KEEP = 21) stoi tylko na pierwszym poziomie epoki: 1, 6, 11 albo 16 (ADR 0027)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 21 and b.level not in (1, 6, 11, 16)) then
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

-- Drzewko technologii (TechTree.TECHS) z G29 Powroźnictwo (epoka II, wymaga G20) za G6.
create or replace function private.tech_tree()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O4": [1, ["O3"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G28": [0, []], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G29": [1, ["G20"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G10": [3, ["A12"]], "G12": [3, ["G4"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]], "S8": [3, ["S5"]]}'::jsonb
$$;

-- Przepisy wytwórców (GoodsConfig.RECIPES), z liną Powroźnika (od 6) na końcu.
create or replace function private.goods_recipes()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '[[6, 1, 6, {"0": 2, "2": 1, "3": 1, "4": 2}], [15, 1, 6, {"5": 3}], [7, 1, 4, {"1": 1}], [10, 1, 4, {"14": 1}], [10, 1, 4, {"14": 1}], [9, 1, 3, {"10": 1}], [9, 1, 3, {"11": 2}], [9, 1, 2, {"13": 1}], [9, 1, 2, {"12": 1}], [11, 1, 2, {"15": 1}], [11, 3, 1, {"16": 1}], [12, 1, 3, {"17": 10}], [8, 1, 2, {"6": 1}], [8, 1, 2, {"8": 1}], [8, 1, 1, {"7": 1}], [8, 1, 1, {"9": 1}], [13, 1, 2, {"18": 1}], [13, 1, 2, {"19": 1}], [14, 1, 3, {"20": 1}], [17, 1, 1, {"21": 1}], [34, 1, 2, {"22": 1}], [35, 1, 1, {"23": 1}], [36, 1, 1, {"24": 1}], [36, 1, 1, {"25": 1}], [37, 1, 1, {"26": 1}], [37, 1, 1, {"27": 1}], [38, 1, 1, {"28": 1}], [12, 11, 3, {"17": 10}], [12, 11, 3, {"29": 10}], [43, 1, 1, {"30": 1}], [36, 16, 1, {"31": 1}], [36, 16, 1, {"32": 1}], [37, 16, 1, {"33": 1}], [12, 16, 3, {"34": 10}], [44, 1, 1, {"35": 1}], [36, 16, 1, {"36": 1}], [49, 1, 2, {"37": 1}]]'::jsonb
$$;

-- Wejścia towarów przepisów, z 3 lnu na linę.
create or replace function private.goods_recipe_inputs()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '[{}, {}, {"0": 2}, {"3": 2}, {"5": 2}, {}, {}, {}, {}, {"14": 1}, {"1": 1, "14": 1}, {"2": 1, "4": 2}, {"1": 2}, {"1": 1}, {"1": 1, "5": 2}, {"0": 2}, {"1": 2}, {"1": 1}, {}, {}, {}, {"22": 1}, {"23": 1}, {"23": 1}, {"1": 1, "23": 2}, {"1": 1, "23": 3}, {"14": 1, "23": 1}, {"4": 2, "23": 1}, {"4": 1, "23": 1}, {"23": 2}, {"23": 1}, {"23": 1}, {"1": 1, "23": 2}, {"23": 1}, {"22": 2}, {"23": 2}, {"5": 3}]'::jsonb
$$;

-- Zapas zbrojowni: 38 towarów (brakujące w zapisie starszego klienta to 0).
create or replace function private.goods_amounts(p_castle jsonb)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  select array_agg(coalesce(case when jsonb_typeof(p_castle -> 'goods' -> 'amounts') = 'array'
      then private.json_int(p_castle -> 'goods' -> 'amounts' -> g, 0, 10000000) end, 0) order by g)
  from generate_series(0, 37) g
$$;

-- Górna granica przyrostu każdego z 38 towarów.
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
    select r.ord, r.outs, sum(r.cph * (array[100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250, 1350, 1450, 1550, 1650, 1750])[least(b.lvl, 20)] / 100) as per_hour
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

-- Poprawność zapasu zbrojowni: 38 towarów albo starsza liczba ze starszego klienta.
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
  -- GOODS_COUNT = 38; OLD_GOODS_COUNTS = 22, 24, 26, 28, 30, 31, 35, 36, 37 (klient sprzed #462 bez węgla i żelaza, sprzed
  -- #463 bez broni, sprzed #464 bez pancerzy, sprzed #465 bez kusz i bełtów, sprzed #620 bez hakownic, sprzed #621 bez
  -- toporów żelaznych, pik, napierśników i kul, sprzed #616 bez prochu, sprzed #534 bez puklerzy żelaznych,
  -- sprzed #819 bez liny)
  if jsonb_typeof(v_amounts) <> 'array' or jsonb_array_length(v_amounts) not in (22, 24, 26, 28, 30, 31, 35, 36, 37, 38) then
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

-- Bilans towarów (#493, ADR 0035) dla 38 towarów. Towary jednostki zależą od epoki zamku (#534, ADR 0079): zapis, w którym
-- zamek zmienił epokę, liczy za każdą nową jednostkę tylko towary wspólne obu kosztów (mniejsza ilość), bo serwer
-- nie wie, czy zwerbowano ją przed przejściem, czy po nim.
create or replace function private.goods_balance(p_old jsonb, p_new jsonb, p_credit jsonb, p_elapsed numeric)
returns table (good integer, rate bigint, cap bigint, avail numeric, need_inc bigint, need_units bigint,
  need_traps bigint, need_all bigint)
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_n constant integer := 38;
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
  v_recipes jsonb := private.goods_recipes();
  v_inputs jsonb := private.goods_recipe_inputs();
  v_out record;
  v_rec record;
  v_left bigint;
  v_cycles bigint;
  v_free bigint;
  i record;
  r record;
  d bigint;
begin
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
      v_left := v_left - v_cycles * v_rec.q;
    end loop;
  end loop;

  return query
  select g - 1, v_rate[g], v_cap[g], v_avail[g], greatest(v_inc[g], 0), greatest(v_inc[g] + v_units[g], 0),
    greatest(v_inc[g] + v_units[g] + v_traps[g], 0), greatest(v_need[g], 0)
  from generate_series(1, v_n) g
  order by g;
end;
$$;

-- Towary za jedną jednostkę rodzaju `p_unit` (UnitTypes.goods_cost) jako {towar: ilość}; spoza tablicy {}.
-- Od #819 Taran (11) płaci 2 mokre skóry (9) i linę (37), a Perriera (24) 2 liny.
create or replace function private.unit_goods_cost(p_unit integer)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select coalesce('[{"13": 1}, {"11": 2}, {"15": 1, "17": 20}, {"6": 1, "8": 1}, {"20": 2}, {"0": 2}, {"18": 1, "21": 1}, {"10": 1}, {"6": 1, "7": 1, "8": 1}, {"16": 1, "17": 20}, {"12": 1, "18": 1, "21": 1}, {"9": 2, "37": 1}, {}, {}, {"18": 1, "21": 1}, {"19": 1, "21": 1}, {"8": 1, "26": 1}, {"25": 1, "26": 1}, {"28": 1, "29": 10}, {"8": 1, "24": 1}, {}, {}, {"9": 2}, {"14": 1}, {"37": 2}, {"23": 10}, {"23": 20}, {"9": 2}, {}, {"32": 1, "33": 1}, {"30": 1, "34": 10, "35": 2}, {"31": 1}, {"20": 2, "35": 2}, {"23": 15, "35": 2}, {"23": 25, "35": 3}, {"23": 40, "35": 5}, {"19": 1, "21": 1, "23": 20}, {"12": 1, "18": 1, "21": 1, "24": 1, "27": 1}]'::jsonb
    -> p_unit, '{}'::jsonb)
$$;

revoke all on function private.build_cost(bigint, bigint) from public, anon, authenticated;
revoke all on function private.build_time_ms(bigint, bigint) from public, anon, authenticated;
revoke all on function private.locked_new_building(jsonb, jsonb) from public, anon, authenticated;
revoke all on function private.build_paid(jsonb) from public, anon, authenticated;
revoke all on function private.build_need_ms(jsonb, jsonb) from public, anon, authenticated;
revoke all on function private.queue_head_ms(jsonb) from public, anon, authenticated;
revoke all on function private.castle_buildings_problem(jsonb) from public, anon, authenticated;
revoke all on function private.tech_tree() from public, anon, authenticated;
revoke all on function private.goods_recipes() from public, anon, authenticated;
revoke all on function private.goods_recipe_inputs() from public, anon, authenticated;
revoke all on function private.goods_amounts(jsonb) from public, anon, authenticated;
revoke all on function private.goods_plan(jsonb, jsonb) from public, anon, authenticated;
revoke all on function private.castle_goods_problem(jsonb) from public, anon, authenticated;
revoke all on function private.goods_balance(jsonb, jsonb, jsonb, numeric) from public, anon, authenticated;
revoke all on function private.unit_goods_cost(integer) from public, anon, authenticated;
grant execute on function private.castle_buildings_problem(jsonb) to service_role;
grant execute on function private.tech_tree() to service_role;
grant execute on function private.castle_goods_problem(jsonb) to service_role;
