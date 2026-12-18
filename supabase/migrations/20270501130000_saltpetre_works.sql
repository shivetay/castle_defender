-- Saletra i Saletrzarnia (#643, ADR 0183), krok 1: budynek i towar. Liczby TYMCZASOWE.
--
-- - Saletrzarnia (SALTPETRE_WORKS = 62): wytwórca 2×2 od epoki IV (poziom 16) po G10 Saletra, jak Prochownia. Koszt bazowy
--   100/60/30, czas bazowy 45 s, limit 4 jak inni wytwórcy, z miejscami za złoto;
-- - saletra (SALTPETRE = 46) z 2 żywności i 1 drewna, 2 cykle na godzinę na poziomie 1, bez złota (ADR 0033). Przepis stoi na
--   końcu (ułamki cykli w zapisie są indeksowane pozycją przepisu).
--
-- Proch robi się po staremu (2 węgla drzewnego i kamień). Jego nowy przepis wejdzie osobną migracją z otwarciem epoki V.
--
-- Tabele zgodne z grą:
--   BUILD_COST = {"0": [10, 0, 10, 0], "1": [20, 0, 5, 0], "2": [60, 20, 20, 0], "3": [120, 40, 40, 0], "4": [80, 0, 30, 0], "6": [60, 0, 20, 0], "7": [80, 20, 20, 0], "8": [100, 20, 30, 0], "9": [80, 20, 20, 0], "10": [60, 0, 20, 0], "11": [100, 0, 30, 0], "12": [80, 10, 20, 0], "13": [90, 0, 30, 0], "14": [60, 40, 10, 0], "15": [30, 0, 20, 0], "16": [70, 0, 10, 0], "17": [100, 20, 40, 0], "18": [100, 20, 40, 0], "19": [140, 30, 40, 0], "20": [120, 10, 40, 0], "21": [150, 60, 40, 0], "22": [120, 20, 40, 10], "24": [100, 40, 30, 0], "25": [100, 40, 0, 0], "26": [5, 0, 15, 0], "27": [60, 40, 40, 0], "28": [60, 0, 20, 0], "29": [40, 30, 10, 0], "30": [100, 0, 30, 0], "31": [100, 20, 30, 0], "32": [120, 60, 20, 0], "34": [80, 20, 20, 0], "35": [100, 40, 30, 0], "36": [100, 60, 30, 0], "37": [110, 70, 30, 0], "38": [100, 60, 30, 0], "39": [10, 20, 15, 0], "40": [30, 0, 10, 0], "41": [130, 60, 40, 0], "42": [60, 40, 10, 0], "43": [120, 80, 30, 0], "44": [120, 80, 30, 0], "46": [100, 20, 40, 0], "47": [100, 20, 40, 0], "48": [20, 0, 10, 0], "49": [80, 0, 20, 0], "51": [120, 80, 30, 0], "52": [150, 120, 80, 10], "53": [80, 60, 20, 0], "54": [90, 60, 40, 0], "55": [100, 80, 40, 0], "56": [60, 20, 20, 0], "57": [80, 40, 20, 0], "58": [10, 20, 5, 0], "59": [150, 150, 100, 12], "60": [130, 90, 60, 6], "61": [140, 110, 70, 8], "62": [100, 60, 30, 0]}
--   BASE_TIME_S = [5, 10, 30, 60, 45, 0, 40, 50, 60, 50, 40, 60, 50, 60, 45, 30, 40, 60, 60, 75, 70, 90, 70, 0, 60, 45, 5, 60, 40, 30, 50, 50, 50, 0, 45, 50, 55, 60, 55, 10, 20, 60, 40, 65, 65, 0, 60, 60, 10, 40, 0, 65, 60, 50, 55, 60, 30, 50, 10, 70, 50, 60, 45]
--   FORT_KINDS = [0, 1, 26, 2, 39, 40, 48, 58]
--   MANOR_COST = [[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [9000, 7600, 7600, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [27600, 22900, 22900, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [75500, 62200, 62200, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [148000, 122000, 122000, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [368000, 303000, 303000, 0]]
--   MANOR_TIME_S = [0, 0, 0, 0, 0, 0, 0, 0, 0, 36000, 0, 0, 0, 0, 93600, 0, 0, 0, 0, 180000, 0, 0, 0, 0, 309600, 0, 0, 0, 0, 504000]
--   REQUIRED_TECH = {"6": "G18", "7": "G19", "8": "A38", "9": "A39", "10": "A40", "11": "A41", "12": "A42", "13": "A43", "14": "G24", "15": "G20", "16": "G21", "19": "A45", "20": "A44", "22": "S1", "24": "O2", "27": "O1", "30": "G4", "31": "S2", "32": "G5", "34": "G22", "35": "G23", "36": "A48", "37": "A49", "38": "A8", "39": "O10", "41": "O8", "42": "U1", "43": "A55", "44": "G10", "47": "G28", "48": "O4", "49": "G29", "51": "G13", "52": "O14", "53": "G30", "54": "G31", "55": "G33", "56": "S6", "57": "U13", "58": "O20", "59": "O21", "60": "O22", "61": "O22", "62": "G10"}
--   PRODUCER_LIMIT = [4, 6, 8, 10, 12, 14], WAREHOUSE_LIMIT = [5, 6, 7, 8, 9, 10], CRAFT_LIMIT = [4, 4, 4, 4, 4, 4]
--   LEVEL_PERCENT = [100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250, 1350, 1450, 1550, 1650, 1750, 1850, 1950, 2050, 2150, 2250, 2350, 2450, 2550, 2650, 2750]
--   GOODS_RECIPES = [[6, 1, 6, {"0": 2, "2": 1, "3": 1, "4": 2}], [15, 1, 6, {"5": 3}], [7, 1, 4, {"1": 1}], [10, 1, 4, {"14": 1}], [10, 1, 4, {"14": 1}], [9, 1, 3, {"10": 1}], [9, 1, 3, {"11": 2}], [9, 1, 2, {"13": 1}], [9, 1, 2, {"12": 1}], [11, 1, 2, {"15": 1}], [11, 3, 1, {"16": 1}], [12, 1, 3, {"17": 10}], [8, 1, 2, {"6": 1}], [8, 1, 2, {"8": 1}], [8, 1, 1, {"7": 1}], [8, 1, 1, {"9": 1}], [13, 1, 2, {"18": 1}], [13, 1, 2, {"19": 1}], [14, 1, 3, {"20": 1}], [17, 1, 1, {"21": 1}], [34, 1, 2, {"22": 1}], [35, 1, 1, {"23": 1}], [36, 1, 1, {"24": 1}], [36, 1, 1, {"25": 1}], [37, 1, 1, {"26": 1}], [37, 1, 1, {"27": 1}], [38, 1, 1, {"28": 1}], [12, 11, 3, {"17": 10}], [12, 11, 3, {"29": 10}], [43, 1, 1, {"30": 1}], [36, 16, 1, {"31": 1}], [36, 16, 1, {"32": 1}], [37, 16, 1, {"33": 1}], [12, 16, 3, {"34": 10}], [44, 1, 1, {"35": 1}], [36, 16, 1, {"36": 1}], [49, 1, 2, {"37": 1}], [37, 21, 1, {"38": 1}], [36, 21, 1, {"39": 1}], [43, 21, 1, {"40": 1}], [43, 21, 1, {"41": 1}], [57, 1, 1, {"42": 1}], [57, 1, 1, {"43": 1}], [43, 26, 1, {"44": 1}], [44, 26, 1, {"45": 1}], [62, 1, 2, {"46": 1}]]
--   GOODS_INPUTS = [[9, 1, 3, {"0": 3, "1": 1}], [9, 1, 3, {"0": 2, "1": 1}], [9, 1, 2, {"0": 2, "1": 2}], [9, 1, 2, {"0": 5, "1": 1}], [11, 1, 2, {"0": 3}], [11, 3, 1, {"0": 4}], [12, 1, 3, {"0": 1}], [8, 1, 2, {"0": 1}], [8, 1, 2, {"0": 2}], [13, 1, 2, {"0": 1}], [14, 1, 3, {"0": 4}], [17, 1, 1, {"2": 10}], [34, 1, 2, {"0": 3}], [35, 1, 1, {"1": 2}], [36, 1, 1, {"0": 1}], [36, 1, 1, {"0": 3}], [38, 1, 1, {"0": 2}], [12, 11, 3, {"0": 1}], [12, 11, 3, {"0": 1}], [43, 1, 1, {"0": 1}], [36, 16, 1, {"0": 1}], [36, 16, 1, {"0": 4}], [12, 16, 3, {"0": 1}], [44, 1, 1, {"1": 1}], [36, 16, 1, {"0": 1}], [36, 21, 1, {"0": 4}], [43, 21, 1, {"0": 1}], [43, 21, 1, {"0": 1}], [57, 1, 1, {"2": 2}], [43, 26, 1, {"0": 1}], [62, 1, 2, {"0": 1, "2": 2}]]
--   GOODS_RECIPE_INPUTS = [{}, {}, {"0": 2}, {"3": 2}, {"5": 2}, {}, {}, {}, {}, {"14": 1}, {"1": 1, "14": 1}, {"2": 1, "4": 2}, {"1": 2}, {"1": 1}, {"1": 1, "5": 2}, {"0": 2}, {"1": 2}, {"1": 1}, {}, {}, {}, {"22": 1}, {"23": 1}, {"23": 1}, {"1": 1, "23": 2}, {"1": 1, "23": 3}, {"14": 1, "23": 1}, {"4": 2, "23": 1}, {"4": 1, "23": 1}, {"23": 2}, {"23": 1}, {"23": 1}, {"1": 1, "23": 2}, {"23": 1}, {"22": 2}, {"23": 2}, {"5": 3}, {"1": 1, "23": 3}, {"23": 2}, {"23": 3}, {"23": 4}, {}, {"5": 2}, {"23": 4}, {"23": 1, "35": 1}, {}]
--
-- Zgodność ze starszą grą: GOODS_COUNT = 47, a zapis z OLD_GOODS_COUNTS = 22, 24, 26, 28, 30, 31, 35, 36, 37, 38, 40, 41, 42, 44, 46
-- dalej przechodzi (brakujące towary to 0). Starszy klient nie zna Saletrzarni, więc jej nie zapisuje. Migrację wgrywa się
-- PO `*_age_six_defense.sql` i PRZED wydaniem klienta z #643: nowy klient zapisuje 47 towarów, a serwer bez migracji
-- odrzuci taki zapis (`bad_goods`). Nowych danych o graczu nie ma.
--
-- Antycheat: Saletrzarnia poniżej 16 to `bad_building`, bez G10 `building_locked`, piąta bez kupionego miejsca
-- `building_limit`. Saletra szybciej, niż robi ją budynek, to `goods_too_fast`, a ponad zbrojownię `goods_over_capacity`.
--
-- Każda funkcja to najnowsza wersja z `*_age_six_defense.sql`, `*_age_six_infantry.sql`, `*_age_six_balance.sql` albo
-- `*_producer_limits.sql` z Saletrzarnią. `create or replace` zostawia uprawnienia, a revoke powtarzamy jawnie, grant dla
-- service_role tylko tam, gdzie był wcześniej. Liczby pilnują `tests/test_saltpetre_works.gd`, testy zgodności tabel
-- i `supabase/tests/database/saltpetre_works_test.sql`.

-- Koszt poziomu `p_level` budynku w surowcach (BuildConfig.cost) z Saletrzarnią.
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
  v_base := '{"0": [10, 0, 10, 0], "1": [20, 0, 5, 0], "2": [60, 20, 20, 0], "3": [120, 40, 40, 0], "4": [80, 0, 30, 0], "6": [60, 0, 20, 0], "7": [80, 20, 20, 0], "8": [100, 20, 30, 0], "9": [80, 20, 20, 0], "10": [60, 0, 20, 0], "11": [100, 0, 30, 0], "12": [80, 10, 20, 0], "13": [90, 0, 30, 0], "14": [60, 40, 10, 0], "15": [30, 0, 20, 0], "16": [70, 0, 10, 0], "17": [100, 20, 40, 0], "18": [100, 20, 40, 0], "19": [140, 30, 40, 0], "20": [120, 10, 40, 0], "21": [150, 60, 40, 0], "22": [120, 20, 40, 10], "24": [100, 40, 30, 0], "25": [100, 40, 0, 0], "26": [5, 0, 15, 0], "27": [60, 40, 40, 0], "28": [60, 0, 20, 0], "29": [40, 30, 10, 0], "30": [100, 0, 30, 0], "31": [100, 20, 30, 0], "32": [120, 60, 20, 0], "34": [80, 20, 20, 0], "35": [100, 40, 30, 0], "36": [100, 60, 30, 0], "37": [110, 70, 30, 0], "38": [100, 60, 30, 0], "39": [10, 20, 15, 0], "40": [30, 0, 10, 0], "41": [130, 60, 40, 0], "42": [60, 40, 10, 0], "43": [120, 80, 30, 0], "44": [120, 80, 30, 0], "46": [100, 20, 40, 0], "47": [100, 20, 40, 0], "48": [20, 0, 10, 0], "49": [80, 0, 20, 0], "51": [120, 80, 30, 0], "52": [150, 120, 80, 10], "53": [80, 60, 20, 0], "54": [90, 60, 40, 0], "55": [100, 80, 40, 0], "56": [60, 20, 20, 0], "57": [80, 40, 20, 0], "58": [10, 20, 5, 0], "59": [150, 150, 100, 12], "60": [130, 90, 60, 6], "61": [140, 110, 70, 8], "62": [100, 60, 30, 0]}'::jsonb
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

-- Czas poziomu (BuildConfig.time_ms) z Saletrzarnią.
create or replace function private.build_time_ms(p_kind bigint, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case
    when p_level < 1 or p_level > 30 then 0::bigint
    when p_kind = 5 then (array[0, 0, 0, 0, 0, 0, 0, 0, 0, 36000, 0, 0, 0, 0, 93600, 0, 0, 0, 0, 180000, 0, 0, 0, 0, 309600, 0, 0, 0, 0, 504000])[p_level]::bigint * 1000
    else coalesce((array[5, 10, 30, 60, 45, 0, 40, 50, 60, 50, 40, 60, 50, 60, 45, 30, 40, 60, 60, 75, 70, 90, 70, 0, 60, 45, 5, 60, 40, 30, 50, 50, 50, 0, 45, 50, 55, 60, 55, 10, 20, 60, 40, 65, 65, 0, 60, 60, 10, 40, 0, 65, 60, 50, 55, 60, 30, 50, 10, 70, 50, 60, 45])[p_kind + 1], 0)::bigint
      * case when p_kind in (0, 1, 26, 2, 39, 40, 48, 58) and p_level > 25
          then 4395 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700, 9000, 10300, 11700, 13300, 15000])[p_level] - 8700) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48, 58) and p_level > 20
          then 1795 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700, 9000, 10300, 11700, 13300, 15000])[p_level] - 3500) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48, 58) and p_level > 15
          then 720 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700, 9000, 10300, 11700, 13300, 15000])[p_level] - 1350) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48, 58) and p_level > 10
          then 255 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700, 9000, 10300, 11700, 13300, 15000])[p_level] - 420) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48, 58) and p_level > 5
          then 90 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700, 9000, 10300, 11700, 13300, 15000])[p_level] - 90) * 50 / 100
          else (array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700, 9000, 10300, 11700, 13300, 15000])[p_level] end * 1000
  end
$$;
revoke all on function private.build_time_ms(bigint, bigint) from public, anon, authenticated;

-- Czas nowego budynku wejściem od epoki (BuildConfig.new_time_ms): start Saletrzarni to 16.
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
      when p_kind in (43, 44, 62) then 16 when p_kind in (51, 52) then 21 when p_kind in (58, 59, 60, 61) then 26 when p_kind = 54 then 4 when p_kind = 55 then 10 else 1 end as start) s
  cross join lateral (select s.start as lvl union select a from unnest(array[6, 11, 16, 21, 26]) a
      where a > s.start and not private.gold_building(p_kind)) e
  where e.lvl <= least(p_level, 30)
$$;
revoke all on function private.new_building_ms(bigint, bigint) from public, anon, authenticated;

-- Czas budowy potrzebny między zapisami.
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
          case when n.kind in (32, 48, 49) then 6 when n.kind in (34, 35, 36, 37, 38, 39, 41, 56, 57) then 11 when n.kind in (43, 44, 62) then 16 when n.kind in (51, 52) then 21 when n.kind in (58, 59, 60, 61) then 26 when n.kind = 54 then 4 when n.kind = 55 then 10 else 1 end),
          least(n.level, 30)) as l) end), 0)::bigint
  from private.castle_levels(p_new) n
  left join private.castle_levels(p_old) o on o.id = n.id and o.kind = n.kind
  where n.kind <> 21
$$;
revoke all on function private.build_need_ms(jsonb, jsonb) from public, anon, authenticated;

-- Opłacone poziomy zamku (zabudowa i kolejka).
create or replace function private.build_paid(p_castle jsonb)
returns table (id bigint, kind bigint, level bigint, queued boolean)
language sql
immutable
set search_path = ''
as $$
  select b.id, b.kind, l::bigint, false
  from private.castle_levels(p_castle) b
  cross join lateral generate_series(case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41, 56, 57) then 11 when b.kind in (43, 44, 62) then 16 when b.kind in (51, 52) then 21 when b.kind in (58, 59, 60, 61) then 26 when b.kind = 54 then 4 when b.kind = 55 then 10 else 1 end, least(greatest(b.level, 0), 30)) as l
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
      then least(case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41, 56, 57) then 11 when b.kind in (43, 44, 62) then 16 when b.kind in (51, 52) then 21 when b.kind in (58, 59, 60, 61) then 26 when b.kind = 54 then 4 when b.kind = 55 then 10 else 1 end, q.level)
      else q.level end, q.level) as l
  where q.level is not null
  union
  -- kratki odcinka umocnień: na placu budowy poziomy od startu rodzaju (wał, palisada i Fosa sucha 1, Fosa wodna 11,
  -- Stok 26) do poziomu zlecenia
  select x.id, s.kind, l::bigint, true
  from private.segment_orders(p_castle) s
  cross join lateral unnest(s.extra_ids) as x(id)
  join private.castle_levels(p_castle) xb on xb.id = x.id
  cross join lateral generate_series(case when xb.level <= 0
      then least(case s.kind when 39 then 11 when 58 then 26 else 1 end, s.level) else s.level end, s.level) as l
$$;
revoke all on function private.build_paid(jsonb) from public, anon, authenticated;

-- Czas pierwszego zlecenia w kolejce.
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
            when b.kind in (43, 44, 62) then 16 when b.kind in (51, 52) then 21 when b.kind in (58, 59, 60, 61) then 26 when b.kind = 54 then 4 when b.kind = 55 then 10 else 1 end then 200 else 100 end / 100
        else private.build_time_ms(b.kind, v.level) end
      * (1 + coalesce((select cardinality(s.extra_ids) from private.segment_orders(p_castle) s where s.pos = 0), 0))
    from (select p_castle -> 'queue' -> 'orders' -> 0 as o) q
    cross join lateral (select private.json_int(q.o -> 'level', 1, 30) as level) v
    join private.castle_levels(p_castle) b on b.id = private.json_int(q.o -> 'building_id', 1, 2147483647)
    where jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'), 0)
$$;
revoke all on function private.queue_head_ms(jsonb) from public, anon, authenticated;

-- Nowy budynek bez technologii (BuildConfig.REQUIRED_TECH) albo przejście epoki bez jej warunków.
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
    cross join lateral (select ('{"6": "G18", "7": "G19", "8": "A38", "9": "A39", "10": "A40", "11": "A41", "12": "A42", "13": "A43", "14": "G24", "15": "G20", "16": "G21", "19": "A45", "20": "A44", "22": "S1", "24": "O2", "27": "O1", "30": "G4", "31": "S2", "32": "G5", "34": "G22", "35": "G23", "36": "A48", "37": "A49", "38": "A8", "39": "O10", "41": "O8", "42": "U1", "43": "A55", "44": "G10", "47": "G28", "48": "O4", "49": "G29", "51": "G13", "52": "O14", "53": "G30", "54": "G31", "55": "G33", "56": "S6", "57": "U13", "58": "O20", "59": "O21", "60": "O22", "61": "O22", "62": "G10"}'::jsonb ->> n.kind::text) as tech) r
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

-- Poprawność zabudowy: Saletrzarnia od poziomu 16.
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
  -- Rusznikarnia (GUNSMITH = 43, #620), Prochownia (POWDER_HOUSE = 44, #616) i Saletrzarnia (SALTPETRE_WORKS = 62, #643)
  -- stoją od poziomu 16 (IV.1)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind in (43, 44, 62) and b.level between 1 and 15) then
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
  -- Odlewnia dział (FOUNDRY = 51, #960) i Bastion (BASTION = 52, #959) stoją od poziomu 21 (V.1), a obrona epoki VI
  -- (#1085: GLACIS = 58, CASEMATE = 59, REDOUBT = 60, LUNETTE = 61) od 26 (VI.1)
  if exists (select 1 from private.castle_levels(p_castle) b
      where (b.kind in (51, 52) and b.level between 1 and 20) or (b.kind in (58, 59, 60, 61) and b.level between 1 and 25)) then
    return 'bad_building';
  end if;
  -- Bastion (#959, ADR 0139): dokładnie 8 pól [id, rodzaj, poziom, x, y, 2, 2, grot], grot 0..7 (BuildingTypes.Facing);
  -- Stok (#1085, ADR 0180): 7 pól i 1×1, a Kazamata, Reduta i Fort zewnętrzny 7 pól i 2×2 (grot Fortu liczy klient)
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
          when 59 then not (jsonb_array_length(x.e) = 7 and private.json_int(x.e -> 5, 2, 2) is not null
            and private.json_int(x.e -> 6, 2, 2) is not null)
          when 60 then not (jsonb_array_length(x.e) = 7 and private.json_int(x.e -> 5, 2, 2) is not null
            and private.json_int(x.e -> 6, 2, 2) is not null)
          when 61 then not (jsonb_array_length(x.e) = 7 and private.json_int(x.e -> 5, 2, 2) is not null
            and private.json_int(x.e -> 6, 2, 2) is not null)
          else false end) then
    return 'bad_building';
  end if;
  -- Bastion (#959), Kazamata, Reduta i Fort zewnętrzny (#1085): ich 2×2 nie zachodzi na żaden inny wpis zabudowy (BuildGrid.place stawia tylko na wolnych kratkach,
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
      where b.kind in (52, 59, 60, 61) and b.x0 is not null and b.y0 is not null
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
  -- Limity obrony z poziomu Dworu (BuildConfig.DEFENSE_LIMITS), z placami budowy i ruinami: Bastion (#959) 2 na V.1 i o jeden
  -- więcej na każdy poziom do V.5 (w epoce VI dalej 6, ADR 0182), Kazamata (#1085) tak samo od VI.1, a Reduta i Fort
  -- zewnętrzny 1 na VI.1, 2 od VI.3 i 3 na VI.5; przed epoką rodzaju żadnego
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind in (52, 59, 60, 61)
      group by b.kind
      having count(*) > case
        when b.kind = 52 then (case when v_manor >= 21 then 2 + (least(v_manor, 25) - 21) else 0 end)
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

-- Rodzaje z miejscami ponad limit za złoto (ADR 0150): dochodzi Saletrzarnia.
create or replace function private.building_slot_kinds()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['4', '16', '25', '28', '30',
    '6', '7', '8', '9', '10', '11', '12', '13', '14', '34', '35', '36', '37', '38', '43', '44', '49', '57', '62']
$$;
revoke all on function private.building_slot_kinds() from public, anon, authenticated;

-- Limit budynków na zamku (BuildConfig.COUNT_LIMITS): Saletrzarnia jak inni wytwórcy.
create or replace function private.building_count_limit(p_kind bigint, p_manor bigint, p_slots jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case
      when p_kind in (4, 16, 28, 30) then (array[4, 6, 8, 10, 12, 14]::bigint[])[v.age + 1]
      when p_kind = 25 then (array[5, 6, 7, 8, 9, 10]::bigint[])[v.age + 1]
      when p_kind in (6, 7, 8, 9, 10, 11, 12, 13, 14, 34, 35, 36, 37, 38, 43, 44, 49, 57, 62)
        then (array[4, 4, 4, 4, 4, 4]::bigint[])[v.age + 1]
      when p_kind in (22, 31) then 1
      when p_kind = 56 then (array[0, 0, 2, 2, 2, 2]::bigint[])[v.age + 1]
    end + coalesce(private.building_slot_count(p_slots, p_kind::text), 0)
  from (select least(greatest((greatest(coalesce(p_manor, 1), 1) - 1) / 5, 0), 5)::integer as age) v
$$;
revoke all on function private.building_count_limit(bigint, bigint, jsonb) from public, anon, authenticated;

-- Przepisy wytwórców (GoodsConfig.RECIPES), z saletrą na końcu.
create or replace function private.goods_recipes()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '[[6, 1, 6, {"0": 2, "2": 1, "3": 1, "4": 2}], [15, 1, 6, {"5": 3}], [7, 1, 4, {"1": 1}], [10, 1, 4, {"14": 1}], [10, 1, 4, {"14": 1}], [9, 1, 3, {"10": 1}], [9, 1, 3, {"11": 2}], [9, 1, 2, {"13": 1}], [9, 1, 2, {"12": 1}], [11, 1, 2, {"15": 1}], [11, 3, 1, {"16": 1}], [12, 1, 3, {"17": 10}], [8, 1, 2, {"6": 1}], [8, 1, 2, {"8": 1}], [8, 1, 1, {"7": 1}], [8, 1, 1, {"9": 1}], [13, 1, 2, {"18": 1}], [13, 1, 2, {"19": 1}], [14, 1, 3, {"20": 1}], [17, 1, 1, {"21": 1}], [34, 1, 2, {"22": 1}], [35, 1, 1, {"23": 1}], [36, 1, 1, {"24": 1}], [36, 1, 1, {"25": 1}], [37, 1, 1, {"26": 1}], [37, 1, 1, {"27": 1}], [38, 1, 1, {"28": 1}], [12, 11, 3, {"17": 10}], [12, 11, 3, {"29": 10}], [43, 1, 1, {"30": 1}], [36, 16, 1, {"31": 1}], [36, 16, 1, {"32": 1}], [37, 16, 1, {"33": 1}], [12, 16, 3, {"34": 10}], [44, 1, 1, {"35": 1}], [36, 16, 1, {"36": 1}], [49, 1, 2, {"37": 1}], [37, 21, 1, {"38": 1}], [36, 21, 1, {"39": 1}], [43, 21, 1, {"40": 1}], [43, 21, 1, {"41": 1}], [57, 1, 1, {"42": 1}], [57, 1, 1, {"43": 1}], [43, 26, 1, {"44": 1}], [44, 26, 1, {"45": 1}], [62, 1, 2, {"46": 1}]]'::jsonb
$$;
revoke all on function private.goods_recipes() from public, anon, authenticated;

-- Wejścia towarów przepisów: saletra nie bierze towarów.
create or replace function private.goods_recipe_inputs()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '[{}, {}, {"0": 2}, {"3": 2}, {"5": 2}, {}, {}, {}, {}, {"14": 1}, {"1": 1, "14": 1}, {"2": 1, "4": 2}, {"1": 2}, {"1": 1}, {"1": 1, "5": 2}, {"0": 2}, {"1": 2}, {"1": 1}, {}, {}, {}, {"22": 1}, {"23": 1}, {"23": 1}, {"1": 1, "23": 2}, {"1": 1, "23": 3}, {"14": 1, "23": 1}, {"4": 2, "23": 1}, {"4": 1, "23": 1}, {"23": 2}, {"23": 1}, {"23": 1}, {"1": 1, "23": 2}, {"23": 1}, {"22": 2}, {"23": 2}, {"5": 3}, {"1": 1, "23": 3}, {"23": 2}, {"23": 3}, {"23": 4}, {}, {"5": 2}, {"23": 4}, {"23": 1, "35": 1}, {}]'::jsonb
$$;
revoke all on function private.goods_recipe_inputs() from public, anon, authenticated;

-- Zapas zbrojowni: 47 towarów (brakujące w zapisie starszego klienta to 0).
create or replace function private.goods_amounts(p_castle jsonb)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  select array_agg(coalesce(case when jsonb_typeof(p_castle -> 'goods' -> 'amounts') = 'array'
      then private.json_int(p_castle -> 'goods' -> 'amounts' -> g, 0, 10000000) end, 0) order by g)
  from generate_series(0, 46) g
$$;
revoke all on function private.goods_amounts(jsonb) from public, anon, authenticated;

-- Poprawność zapasu zbrojowni: 47 towarów albo starsza liczba ze starszego klienta.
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
  -- GOODS_COUNT = 47; OLD_GOODS_COUNTS = 22, 24, 26, 28, 30, 31, 35, 36, 37, 38, 40, 41, 42, 44, 46 (klient sprzed #462 bez węgla i żelaza,
  -- sprzed #463 bez broni, sprzed #464 bez pancerzy, sprzed #465 bez kusz i bełtów, sprzed #620 bez hakownic, sprzed #621
  -- bez toporów żelaznych, pik, napierśników i kul, sprzed #616 bez prochu, sprzed #534 bez puklerzy żelaznych,
  -- sprzed #819 bez liny, sprzed #962 bez kirysów i partyzan, sprzed #963 bez muszkietów, sprzed #964 bez gwintówek,
  -- sprzed #1087 bez karabinów i granatów, sprzed #643 bez saletry)
  if jsonb_typeof(v_amounts) <> 'array' or jsonb_array_length(v_amounts) not in (22, 24, 26, 28, 30, 31, 35, 36, 37, 38, 40, 41, 42, 44, 46, 47) then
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

-- Górna granica zużycia surowców: dochodzi drewno i żywność saletry.
create or replace function private.consumption_max(p_old jsonb, p_new jsonb)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  with b as (select * from private.buildings_max(p_old, p_new)),
  rec as (
    select (e ->> 0)::bigint as kind, (e ->> 1)::integer as min_level, (e ->> 2)::bigint as cph, e -> 3 as ins
    from jsonb_array_elements('[[9, 1, 3, {"0": 3, "1": 1}], [9, 1, 3, {"0": 2, "1": 1}], [9, 1, 2, {"0": 2, "1": 2}], [9, 1, 2, {"0": 5, "1": 1}], [11, 1, 2, {"0": 3}], [11, 3, 1, {"0": 4}], [12, 1, 3, {"0": 1}], [8, 1, 2, {"0": 1}], [8, 1, 2, {"0": 2}], [13, 1, 2, {"0": 1}], [14, 1, 3, {"0": 4}], [17, 1, 1, {"2": 10}], [34, 1, 2, {"0": 3}], [35, 1, 1, {"1": 2}], [36, 1, 1, {"0": 1}], [36, 1, 1, {"0": 3}], [38, 1, 1, {"0": 2}], [12, 11, 3, {"0": 1}], [12, 11, 3, {"0": 1}], [43, 1, 1, {"0": 1}], [36, 16, 1, {"0": 1}], [36, 16, 1, {"0": 4}], [12, 16, 3, {"0": 1}], [44, 1, 1, {"1": 1}], [36, 16, 1, {"0": 1}], [36, 21, 1, {"0": 4}], [43, 21, 1, {"0": 1}], [43, 21, 1, {"0": 1}], [57, 1, 1, {"2": 2}], [43, 26, 1, {"0": 1}], [62, 1, 2, {"0": 1, "2": 2}]]'::jsonb) e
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

-- Plan produkcji towarów: 47 towarów.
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
  from generate_series(0, 46) s(g)
  cross join a
  left join g on g.good = s.g
  order by s.g
$$;
revoke all on function private.goods_plan(jsonb, jsonb) from public, anon, authenticated;

-- Bilans towarów jak w `*_goods_recipe_share.sql`, dla 47 towarów.
create or replace function private.goods_balance(p_old jsonb, p_new jsonb, p_credit jsonb, p_elapsed numeric)
returns table (good integer, rate bigint, cap bigint, avail numeric, need_inc bigint, need_units bigint,
  need_traps bigint, need_all bigint)
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_n constant integer := 47;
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
