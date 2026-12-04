-- Konnica na machiny (#692, ADR 0087): nowy manewr ataku 12 „Na machiny” (tylko konnica, epoka II, A64 Łowcy machin)
-- i zadanie obrony 10 o tej samej nazwie (konnica, epoka II, O30 Wycieczki na machiny). A64 (wymaga A7) i O30 (wymaga
-- O1) są w drzewku (`private.tech_tree`) w epoce II; bez tej migracji zapis zamku z nimi odpada jako nieznana
-- technologia, a plan z manewrem 12 jako `bad_plan`.
--
-- `private.check_plan` (z `20261204160000_fire_hold.sql`) przyjmuje manewry 0..12. `private.plan_techs_problem`
-- (z `20261205100000_war_wagon.sql`) zna epokę i technologię manewru 12, a przy znanej armii przyjmuje go tylko dla
-- oddziału konnicy (`private.unit_class` = 3): oszust nie wyśle polowania piechotą ani machiną.
-- `private.defense_order_ok` (z `20261129151927_manoeuvres_age_three.sql`) przyjmuje zadania 0..10 (TASKS = 11). Epokę,
-- technologię O30 i klasę oddziału zadania sprawdza jak dotąd symulacja (DefensePlan.order_allowed z badaniami obrońcy
-- z kopii zamku, ta sama u atakującego i w weryfikatorze): zadanie bez O30 albo spoza konnicy przepada. Polowanie liczy ten sam kod GDScript na serwerze, więc wydanie dostaje nowy `sim_version`.
-- Starszy klient nie zna manewru 12 ani A64/O30, więc jego plany i zapisy przechodzą jak dotąd. Nowych danych o graczu
-- nie ma. Na projekt w chmurze wgrywa ją właścicielka PRZED wydaniem klienta z #692.
--
-- Gra (AttackPlan, TechTree), HUNT_MANOEUVRE = 12:
--   START_VALUE_MAX = 600, RETREAT_MAX = 100, CELL_MAX = 63
--   MANOEUVRE_AGE = [0, 0, 0, 0, 1, 1, 0, 1, 2, 2, 2, 2, 1]
--   MANOEUVRE_TECH = ["", "", "A3", "A4", "A5", "A6", "", "A21", "A11", "A9", "A10", "A30", "A64"]
--   ORDER_KEYS = ["squad", "manoeuvre", "target", "waypoints", "start", "start_value", "retreat", "flank_left", "escort", "hold"]
--   COVER_ENGINES = [11, 22]
--   COVER_ENGINE_TECH = "A6"
--   COVER_WAGON = 36
--   COVER_WAGON_TECH = "A25"
--   TECH_TREE = {"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G10": [3, ["A12"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]]}
--
-- `create or replace` zostawia uprawnienia; mimo to powtarzamy je jawnie: revoke dla wszystkich, grant tylko dla
-- service_role. Liczby pilnują testy gry (`tests/test_cavalry_hunt.gd`, testy manewrów i zgodności drzewka) po
-- znacznikach, a pgTAP `supabase/tests/database/cavalry_hunt_test.sql`.

-- Plan z klienta: tablica rozkazów, po jednym na oddział armii ze startu (oddziały 1..n bez powtórek),
-- same liczby całkowite w zakresach gry (AttackPlan w grze: START_VALUE_MAX = 600, RETREAT_MAX = 100,
-- CELL_MAX = 63, manewry 0..12, start 0..2, do 3 punktów trasy, `escort` 1..n tylko gdy jest, `hold` kratka
-- 0..63 tylko przy Ostrzale). Klucze spoza listy, złe typy i za duże wartości → `bad_plan`. Zwraca plan bez zmian.
create or replace function private.check_plan(p_plan jsonb, p_squads integer)
returns jsonb
language plpgsql
immutable
set search_path = ''
as $$
declare
  e jsonb;
  w jsonb;
  k text;
  v_seen integer[] := '{}';
  v_squad integer;
begin
  if p_plan is null or jsonb_typeof(p_plan) <> 'array' or jsonb_array_length(p_plan) < 1
      or jsonb_array_length(p_plan) > p_squads or pg_column_size(p_plan) > 8192 then
    raise exception 'bad_plan' using errcode = 'P0001';
  end if;
  for e in select value from jsonb_array_elements(p_plan) loop
    if jsonb_typeof(e) <> 'object' then
      raise exception 'bad_plan' using errcode = 'P0001';
    end if;
    for k in select jsonb_object_keys(e) loop
      if k not in ('squad', 'manoeuvre', 'target', 'waypoints', 'start', 'start_value', 'retreat', 'flank_left', 'escort',
          'hold') then
        raise exception 'bad_plan' using errcode = 'P0001';
      end if;
    end loop;
    if not (private.json_int(e -> 'squad', 1, p_squads) is not null
        and private.json_int(e -> 'manoeuvre', 0, 12) is not null
        and private.json_int(e -> 'start', 0, 2) is not null
        and private.json_int(e -> 'start_value', 0, 600) is not null
        and private.json_int(e -> 'retreat', 0, 100) is not null
        and jsonb_typeof(e -> 'flank_left') = 'boolean'
        and private.plan_cell(e -> 'target', -1)
        and jsonb_typeof(e -> 'waypoints') = 'array' and jsonb_array_length(e -> 'waypoints') <= 3
        and (not (e ? 'escort') or private.json_int(e -> 'escort', 1, p_squads) is not null)
        and (not (e ? 'hold')
          or (private.plan_cell(e -> 'hold', 0) and private.json_int(e -> 'manoeuvre', 1, 1) is not null))) then
      raise exception 'bad_plan' using errcode = 'P0001';
    end if;
    for w in select value from jsonb_array_elements(e -> 'waypoints') loop
      if not private.plan_cell(w, 0) then
        raise exception 'bad_plan' using errcode = 'P0001';
      end if;
    end loop;
    v_squad := (e ->> 'squad')::integer;
    if v_squad = any (v_seen) then
      raise exception 'bad_plan' using errcode = 'P0001';
    end if;
    v_seen := v_seen || v_squad;
  end loop;
  return p_plan;
end;
$$;

revoke all on function private.check_plan(jsonb, integer) from public, anon, authenticated;
grant execute on function private.check_plan(jsonb, integer) to service_role;

-- Drzewko technologii (TechTree.TECHS): z A64 Łowcy machin (epoka II, wymaga A7) za A36 i O30 Wycieczki na machiny
-- (epoka II, wymaga O1) za O5.
create or replace function private.tech_tree()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A64": [1, ["A7"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A12": [2, ["A9"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A24": [3, ["A23"]], "A52": [3, ["A48"]], "A53": [3, ["A8", "A7"]], "A54": [3, ["A12", "A3"]], "A55": [3, ["A12", "A48"]], "A13": [3, ["A12"]], "A14": [3, ["A13"]], "A25": [3, ["A12"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O5": [1, ["O1"]], "O30": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "O11": [3, ["A12"]], "O12": [3, ["O7"]], "O13": [3, ["O11"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G10": [3, ["A12"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]]}'::jsonb
$$;

revoke all on function private.tech_tree() from public, anon, authenticated;
grant execute on function private.tech_tree() to service_role;

-- Null, gdy każdy manewr planu `p_plan` jest dostępny w epoce `p_age` przy badaniach `p_done` (zamek atakującego na
-- serwerze) dla armii `p_army` ([rodzaj, liczba] po kolei, null: armia nieznana); inaczej `bad_plan`. Na machiny (12)
-- przy znanej armii tylko dla oddziału konnicy. Kształtu nie
-- sprawdza: robi to check_plan w launch_attack i begin_bot_attack. Wpis bez poprawnego manewru pomija.
create or replace function private.plan_techs_problem(p_plan jsonb, p_done jsonb, p_age integer, p_army jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  e jsonb;
  m bigint;
  v_squad bigint;
  v_unit bigint;
  v_tech text;
begin
  if p_plan is null or jsonb_typeof(p_plan) <> 'array' then
    return null;
  end if;
  for e in select value from jsonb_array_elements(p_plan) loop
    m := private.json_int(e -> 'manoeuvre', 0, 12);
    if m is null then
      continue;  -- kształt (także manewr spoza 0..12) sprawdza check_plan; tu tylko epoka i technologia
    end if;
    if (array[0, 0, 0, 0, 1, 1, 0, 1, 2, 2, 2, 2, 1])[m + 1] > coalesce(p_age, 0) then
      return 'bad_plan';
    end if;
    v_tech := (array['', '', 'A3', 'A4', 'A5', 'A6', '', 'A21', 'A11', 'A9', 'A10', 'A30', 'A64'])[m + 1];
    if m = 7 and jsonb_typeof(p_army) = 'array' then
      v_squad := private.json_int(e -> 'squad', 1, 2147483647);
      v_unit := case when v_squad is not null and v_squad <= jsonb_array_length(p_army)
          and jsonb_typeof(p_army -> (v_squad - 1)::integer) = 'array'
        then private.json_int(p_army -> (v_squad - 1)::integer -> 0, 0, 2147483647) end;
      if v_unit in (11, 22) then
        v_tech := 'A6';
      elsif v_unit = 36 then
        v_tech := 'A25';  -- Osłona Wozem bojowym (#627, ADR 0080)
      end if;
    end if;
    if m = 12 and jsonb_typeof(p_army) = 'array' then
      -- Na machiny (#692, ADR 0087): tylko oddział konnicy (klasa szybka 3)
      v_squad := private.json_int(e -> 'squad', 1, 2147483647);
      v_unit := case when v_squad is not null and v_squad <= jsonb_array_length(p_army)
          and jsonb_typeof(p_army -> (v_squad - 1)::integer) = 'array'
        then private.json_int(p_army -> (v_squad - 1)::integer -> 0, 0, 2147483647) end;
      if v_unit is null or private.unit_class(v_unit::integer) <> 3 then
        return 'bad_plan';
      end if;
    end if;
    if v_tech <> '' and not (jsonb_typeof(p_done) = 'array' and p_done @> jsonb_build_array(v_tech)) then
      return 'bad_plan';
    end if;
  end loop;
  return null;
end;
$$;

-- Wersja bez armii (jak dotąd): Osłona zawsze z A21.
create or replace function private.plan_techs_problem(p_plan jsonb, p_done jsonb, p_age integer)
returns text
language sql
immutable
set search_path = ''
as $$
  select private.plan_techs_problem(p_plan, p_done, p_age, null::jsonb)
$$;

revoke all on function private.plan_techs_problem(jsonb, jsonb, integer, jsonb) from public, anon, authenticated;
revoke all on function private.plan_techs_problem(jsonb, jsonb, integer) from public, anon, authenticated;
grant execute on function private.plan_techs_problem(jsonb, jsonb, integer, jsonb) to service_role;
grant execute on function private.plan_techs_problem(jsonb, jsonb, integer) to service_role;

-- Czy wpis zadania [id, zadanie, x, y, trasa?] ma dobry kształt i należy do oddziału z `p_squads` (zadania 0..10, Na machiny = 10 od #692).
create or replace function private.defense_order_ok(e jsonb, p_squads bigint[])
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_id bigint;
  w jsonb;
begin
  if jsonb_typeof(e) <> 'array' or jsonb_array_length(e) not in (4, 5) then
    return false;
  end if;
  v_id := private.json_int(e -> 0, 1, 2147483647);
  -- TASKS = 11
  if v_id is null or private.json_int(e -> 1, 0, 10) is null or not (v_id = any (p_squads)) then
    return false;
  end if;
  if not private.defense_cell_ok(jsonb_build_array(e -> 2, e -> 3), true) then
    return false;
  end if;
  if jsonb_array_length(e) = 5 then
    -- MAX_ROUTE = 2
    if jsonb_typeof(e -> 4) <> 'array' or jsonb_array_length(e -> 4) > 2 then
      return false;
    end if;
    for w in select x from jsonb_array_elements(e -> 4) x loop
      if jsonb_typeof(w) <> 'array' or jsonb_array_length(w) <> 2 or not private.defense_cell_ok(w, false) then
        return false;
      end if;
    end loop;
  end if;
  return true;
end;
$$;

revoke all on function private.defense_order_ok(jsonb, bigint[]) from public, anon, authenticated;
grant execute on function private.defense_order_ok(jsonb, bigint[]) to service_role;
