-- #662: Warsztat oblężniczy (SIEGE_WORKSHOP = 46, ADR 0088) szkoli machiny bez prochu: Taran (11), Kot (22), Balistę (23),
-- Perrierę (24), Mangonelę (25), Trebusza (26), Wieżę oblężniczą (27) i Wóz bojowy (36). Budynek 2×2 od epoki I bez
-- technologii, poziomy 1–20 jak inne budynki rekrutacji, najwyżej jeden na zamek. Liczby TYMCZASOWE. Każda funkcja niżej
-- to najnowsza wersja z `*_powder_house.sql` (koszt i czas budowy), `*_notice_board.sql` (reguły zabudowy)
-- i `*_war_wagon.sql` (jednostki) z nowymi tablicami:
-- - koszt poziomu 1 (`private.build_cost`), Warsztat jak Koszary:
--   BUILD_COST = {"0": [10, 0, 10, 0], "1": [20, 0, 5, 0], "2": [60, 20, 20, 0], "3": [120, 40, 40, 0], "4": [80, 0, 30, 0], "6": [60, 0, 20, 0], "7": [80, 20, 20, 0], "8": [100, 20, 30, 0], "9": [80, 20, 20, 0], "10": [60, 0, 20, 0], "11": [100, 0, 30, 0], "12": [80, 10, 20, 0], "13": [90, 0, 30, 0], "14": [60, 40, 10, 0], "15": [30, 0, 20, 0], "16": [70, 0, 10, 0], "17": [100, 20, 40, 0], "18": [100, 20, 40, 0], "19": [140, 30, 40, 0], "20": [120, 10, 40, 0], "21": [150, 60, 40, 0], "22": [120, 20, 40, 10], "24": [100, 40, 30, 0], "25": [100, 40, 0, 0], "26": [5, 0, 15, 0], "27": [60, 40, 40, 0], "28": [60, 0, 20, 0], "29": [40, 30, 10, 0], "30": [100, 0, 30, 0], "31": [100, 20, 30, 0], "32": [120, 60, 20, 0], "34": [80, 20, 20, 0], "35": [100, 40, 30, 0], "36": [100, 60, 30, 0], "37": [110, 70, 30, 0], "38": [100, 60, 30, 0], "39": [10, 20, 15, 0], "40": [30, 0, 10, 0], "41": [130, 60, 40, 0], "42": [60, 40, 10, 0], "43": [120, 80, 30, 0], "44": [120, 80, 30, 0], "46": [100, 20, 40, 0]}
-- - czas poziomu 1 (`private.build_time_ms`), Tablica (45) bez czasu, Warsztat 60 s; Warsztat nie jest umocnieniem,
--   FORT_KINDS = [0, 1, 26, 2, 39, 40]:
--   BASE_TIME_S = [5, 10, 30, 60, 45, 0, 40, 50, 60, 50, 40, 60, 50, 60, 45, 30, 40, 60, 60, 75, 70, 90, 70, 0, 60, 45, 5, 60, 40, 30, 50, 50, 50, 0, 45, 50, 55, 60, 55, 10, 20, 60, 40, 65, 65, 0, 60]
-- - wymaganej technologii nie ma (`private.locked_new_building` bez zmian);
-- - zabudowa (`private.castle_buildings_problem`): drugi Warsztat, także plac budowy albo ruina, to `bad_building`;
-- - budynek szkolenia machin (`private.unit_rules`, trzecie pole) to 46. `private.train_plan` liczy czas machin w Warsztacie,
--   a machina, która przybyła bez Warsztatu na zamku, to dalej `unit_no_building`. Klient z #662 przy wczytaniu porzuca
--   zlecenia machin w Koszarach i Kuźni bez zwrotu kosztu (ADR 0088), więc taki zapis od niego nie przyjdzie:
--   UNIT_RULES = [[0, "", 18], [0, "", 18], [0, "", 20], [0, "A21", 19], [0, "A3", 14], [0, "S1", 22], [0, "A7", 17], [1, "", 18], [1, "A46", 19], [1, "A47", 20], [1, "A22", 17], [1, "A6", 46], [0, "", 18], [0, "", 18], [1, "S3", 22], [0, "", 17], [2, "A8", 19], [2, "A23", 19], [2, "A8", 20], [2, "A50", 18], [0, "", 18], [1, "A5", 18], [1, "A6", 46], [0, "A35", 46], [1, "A36", 46], [2, "A9", 46], [2, "A9", 46], [2, "A10", 46], [2, "A30", 36], [3, "A24", 19], [3, "A55", 20], [3, "A52", 18], [3, "A54", 44], [3, "A13", 44], [3, "A14", 44], [3, "A13", 44], [3, "A25", 46]]
-- Starszy klient po migracji nie wyszkoli nowej machiny (nie zna Warsztatu, a jego zlecenie w Koszarach albo Kuźni
-- kończy się `unit_no_building`); po wydaniu podnosi się minimalną wersję klienta (ADR 0006). Warsztat jest w bitwie
-- zwykłym budynkiem do zburzenia, więc wydanie dostaje nowy `sim_version` (ADR 0008). Nowych danych o graczu nie ma.
-- Migrację wgrywa się PRZED wydaniem klienta z #662: nowy klient zapisuje budynek 46, którego bez migracji serwer
-- nie wyceni (koszt 0) ani nie zatrzyma drugiego.
--
-- `create or replace` zostawia uprawnienia; mimo to powtarzamy je jawnie (revoke dla wszystkich, a grant dla
-- service_role tam, gdzie był). Liczby pilnują testy gry (`tests/test_siege_workshop.gd` i testy zgodności z serwerem)
-- po znacznikach w komentarzach, a pgTAP `supabase/tests/database/siege_workshop_test.sql`.

-- Koszt poziomu `p_level` (narastająco, 1..20) budynku `p_kind` (BuildConfig.cost), z Warsztatem oblężniczym.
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
  v_base := '{"0": [10, 0, 10, 0], "1": [20, 0, 5, 0], "2": [60, 20, 20, 0], "3": [120, 40, 40, 0], "4": [80, 0, 30, 0], "6": [60, 0, 20, 0], "7": [80, 20, 20, 0], "8": [100, 20, 30, 0], "9": [80, 20, 20, 0], "10": [60, 0, 20, 0], "11": [100, 0, 30, 0], "12": [80, 10, 20, 0], "13": [90, 0, 30, 0], "14": [60, 40, 10, 0], "15": [30, 0, 20, 0], "16": [70, 0, 10, 0], "17": [100, 20, 40, 0], "18": [100, 20, 40, 0], "19": [140, 30, 40, 0], "20": [120, 10, 40, 0], "21": [150, 60, 40, 0], "22": [120, 20, 40, 10], "24": [100, 40, 30, 0], "25": [100, 40, 0, 0], "26": [5, 0, 15, 0], "27": [60, 40, 40, 0], "28": [60, 0, 20, 0], "29": [40, 30, 10, 0], "30": [100, 0, 30, 0], "31": [100, 20, 30, 0], "32": [120, 60, 20, 0], "34": [80, 20, 20, 0], "35": [100, 40, 30, 0], "36": [100, 60, 30, 0], "37": [110, 70, 30, 0], "38": [100, 60, 30, 0], "39": [10, 20, 15, 0], "40": [30, 0, 10, 0], "41": [130, 60, 40, 0], "42": [60, 40, 10, 0], "43": [120, 80, 30, 0], "44": [120, 80, 30, 0], "46": [100, 20, 40, 0]}'::jsonb
    -> p_kind::text;
  if v_base is null then
    return array[0, 0, 0, 0]::bigint[];
  end if;
  v_percent := (array[100, 150, 250, 400, 600, 850, 1150, 1500, 1950, 2500, 3200, 4000, 5000, 6200, 7600, 9300, 11300, 13700, 16500, 19800])[v_lv];
  return array(select (v_base ->> i)::bigint * v_percent / 100 from generate_series(0, 3) i order by i);
end;
$$;

-- Czas budowy poziomu `p_level` (narastająco) w ms jak BuildConfig.time_ms, z Warsztatem oblężniczym.
create or replace function private.build_time_ms(p_kind bigint, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case
    when p_level < 1 or p_level > 20 then 0::bigint
    when p_kind = 5 then (array[0, 600, 3600, 14400, 43200, 50400, 64800, 86400, 108000, 144000, 172800, 201600, 230400, 259200, 302400, 302400, 302400, 302400, 302400, 302400])[p_level]::bigint * 1000
    else coalesce((array[5, 10, 30, 60, 45, 0, 40, 50, 60, 50, 40, 60, 50, 60, 45, 30, 40, 60, 60, 75, 70, 90, 70, 0, 60, 45, 5, 60, 40, 30, 50, 50, 50, 0, 45, 50, 55, 60, 55, 10, 20, 60, 40, 65, 65, 0, 60])[p_kind + 1], 0)::bigint
      * case when p_kind in (0, 1, 26, 2, 39, 40) and p_level > 15
          then 720 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500])[p_level] - 1350) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40) and p_level > 10
          then 255 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500])[p_level] - 420) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40) and p_level > 5
          then 90 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500])[p_level] - 90) * 50 / 100
          else (array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500])[p_level] end * 1000
  end
$$;

-- Reguły poziomów i kolejki zamku, z jednym Warsztatem oblężniczym.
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
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 32 and b.level between 1 and 5) then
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
        and b.level > case when b.kind in (23, 33, 45) then 1 when b.kind = 21 then v_keep else v_manor end) then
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

-- Jednostki: [epoka, technologia ("" = bez), budynek rekrutacji (BuildingTypes.Kind)], indeks = UnitTypes.Unit;
-- machiny z Warsztatu oblężniczego (46).
create or replace function private.unit_rules()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '[[0, "", 18], [0, "", 18], [0, "", 20], [0, "A21", 19], [0, "A3", 14], [0, "S1", 22], [0, "A7", 17], [1, "", 18], [1, "A46", 19], [1, "A47", 20], [1, "A22", 17], [1, "A6", 46], [0, "", 18], [0, "", 18], [1, "S3", 22], [0, "", 17], [2, "A8", 19], [2, "A23", 19], [2, "A8", 20], [2, "A50", 18], [0, "", 18], [1, "A5", 18], [1, "A6", 46], [0, "A35", 46], [1, "A36", 46], [2, "A9", 46], [2, "A9", 46], [2, "A10", 46], [2, "A30", 36], [3, "A24", 19], [3, "A55", 20], [3, "A52", 18], [3, "A54", 44], [3, "A13", 44], [3, "A14", 44], [3, "A13", 44], [3, "A25", 46]]'::jsonb
$$;

revoke all on function private.build_cost(bigint, bigint) from public, anon, authenticated;
revoke all on function private.build_time_ms(bigint, bigint) from public, anon, authenticated;
revoke all on function private.castle_buildings_problem(jsonb) from public, anon, authenticated;
revoke all on function private.unit_rules() from public, anon, authenticated;
grant execute on function private.castle_buildings_problem(jsonb) to service_role;
grant execute on function private.unit_rules() to service_role;
