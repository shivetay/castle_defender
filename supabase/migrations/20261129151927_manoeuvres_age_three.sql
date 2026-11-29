-- #106 (ADR 0030): manewry Osłona i Fałszywy atak, zadania obrony Rezerwa i Odwrót do donżonu.
--
-- Gra dostaje (AttackPlan, DefensePlan, TechTree):
-- - manewry ataku 7 Osłona (epoka II, A21 Ściana tarcz) i 8 Fałszywy atak (epoka III, A11 Pozorowany odwrót), więc
--   `private.check_plan` przyjmuje manewry 0..8 (AttackPlan: MANOEUVRES = 9). Osłona ma nowy klucz rozkazu `escort`:
--   numer osłanianego oddziału 1..liczba oddziałów armii. Klient wysyła go tylko dla Osłony, więc rozkaz bez
--   `escort` przechodzi jak dotąd (stary klient, inne manewry). Reszta reguł planu bez zmian;
-- - zadania obrony 8 Rezerwa i 9 Odwrót do donżonu (epoka III, O26 Odwody i O27 Ostatnia linia), więc
--   `private.defense_order_ok` przyjmuje zadania 0..TASKS - 1, TASKS = 10. Epokę i technologię zadania sprawdza
--   jak dotąd symulacja (DefensePlan.order_allowed z badaniami obrońcy z kopii zamku, ta sama u atakującego i na
--   workerze weryfikacji), a nie kształt zapisu;
-- - technologie A11 (epoka III, wymaga A7), O26 (epoka III, wymaga O6) i O27 (epoka III, wymaga O26) w drzewku
--   `private.tech_tree` (najnowsza wersja z `*_iron_techs_age_three.sql`):
--   TECH_TREE = {"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A11": [2, ["A7"]], "A60": [0, []], "A61": [1, ["A60"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O5": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G25": [0, []], "G26": [1, ["G25"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]]}
--   Nie są doktrynami (stały koszt epoki III, jeden poziom), więc listy doktryn się nie zmieniają.
-- - manewr planu ataku tylko z epoką i technologią z zamku atakującego na serwerze (review bezpieczeństwa #106, ADR 0030):
--   dotąd sprawdzał to tylko klient (AttackPlan.problem), więc zmieniony klient mógł użyć Podpalenia, Oskrzydlenia,
--   Drabin i Taranu (A3–A6), a teraz Osłony (A21) i Fałszywego ataku (A11) bez badania. Wyzwalacz `attacks_check_plan_techs`
--   na zapisie `attacks.orders` (launch_attack i begin_bot_attack) odrzuca taki plan kodem `bad_plan` (P0001, HTTP 400).
--   Epoka atakującego jak przy perku władcy w `launch_attack`: wyższa z `players.age` i `private.castle_age`. Tabele gry:
--   MANOEUVRE_AGE = [0, 0, 0, 0, 1, 1, 0, 1, 2]
--   MANOEUVRE_TECH = ["", "", "A3", "A4", "A5", "A6", "", "A21", "A11"]
--   Badania i epoka nie cofają się w grze, więc uczciwy plan z gry zawsze przechodzi;
-- Bitwę liczy worker weryfikacji packiem nowego `sim_version` (ADR 0008), więc tu nie ma nic z bitwy. Starszy klient
-- nie zna nowych manewrów, zadań ani technologii, więc jego zapisy i plany przechodzą jak dotąd. Nowych danych
-- o graczu nie ma. Wgrana na projekt `castle_defender` 29.11.2026 za zgodą właścicielki (wersja z historii projektu).
--
-- Każda funkcja to najnowsza wersja z wcześniejszych migracji z nowymi zakresami albo drzewkiem. `create or replace`
-- zostawia uprawnienia; mimo to powtarzamy je jawnie: revoke dla wszystkich, a grant dla service_role tylko tam,
-- gdzie miały go wcześniejsze migracje. Liczby pilnują testy gry (`tests/test_manoeuvres_age_three.gd`,
-- `tests/test_replay.gd`, `tests/test_defense_sanity.gd`, `tests/test_army_research_goods_sanity.gd`) po znacznikach,
-- a pgTAP `supabase/tests/database/manoeuvres_age_three_test.sql`.

-- Drzewko technologii: {kod: [epoka, [wymagane]]} (TechTree.TECHS), z A11, O26 i O27.
create or replace function private.tech_tree()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A11": [2, ["A7"]], "A60": [0, []], "A61": [1, ["A60"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O5": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G25": [0, []], "G26": [1, ["G25"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]]}'::jsonb
$$;

-- Plan z klienta: tablica rozkazów, po jednym na oddział armii ze startu (oddziały 1..n bez powtórek),
-- same liczby całkowite w zakresach gry (AttackPlan w grze: START_VALUE_MAX = 600, RETREAT_MAX = 100,
-- CELL_MAX = 63, manewry 0..8, start 0..2, do 3 punktów trasy, `escort` 1..n tylko gdy jest). Klucze spoza listy,
-- złe typy i za duże wartości → `bad_plan`. Zwraca plan bez zmian (tylko sprawdza).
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
      if k not in ('squad', 'manoeuvre', 'target', 'waypoints', 'start', 'start_value', 'retreat', 'flank_left', 'escort') then
        raise exception 'bad_plan' using errcode = 'P0001';
      end if;
    end loop;
    if not (private.json_int(e -> 'squad', 1, p_squads) is not null
        and private.json_int(e -> 'manoeuvre', 0, 8) is not null
        and private.json_int(e -> 'start', 0, 2) is not null
        and private.json_int(e -> 'start_value', 0, 600) is not null
        and private.json_int(e -> 'retreat', 0, 100) is not null
        and jsonb_typeof(e -> 'flank_left') = 'boolean'
        and private.plan_cell(e -> 'target', -1)
        and jsonb_typeof(e -> 'waypoints') = 'array' and jsonb_array_length(e -> 'waypoints') <= 3
        and (not (e ? 'escort') or private.json_int(e -> 'escort', 1, p_squads) is not null)) then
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

-- Czy wpis zadania [id, zadanie, x, y, trasa?] ma dobry kształt i należy do oddziału z `p_squads` (zadania 0..9).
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
  -- TASKS = 10
  if v_id is null or private.json_int(e -> 1, 0, 9) is null or not (v_id = any (p_squads)) then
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

revoke all on function private.tech_tree() from public, anon, authenticated;
revoke all on function private.check_plan(jsonb, integer) from public, anon, authenticated;
revoke all on function private.defense_order_ok(jsonb, bigint[]) from public, anon, authenticated;
grant execute on function private.tech_tree() to service_role;
grant execute on function private.check_plan(jsonb, integer) to service_role;

-- Null, gdy każdy manewr planu `p_plan` jest dostępny w epoce `p_age` przy badaniach `p_done` (zamek atakującego na
-- serwerze); inaczej `bad_plan` (AttackPlan.MANOEUVRE_AGE, MANOEUVRE_TECH). Kształtu nie sprawdza: robi to check_plan
-- w launch_attack i begin_bot_attack, a gracz nie pisze do `attacks` sam (RLS). Wpis bez poprawnego manewru pomija.
create or replace function private.plan_techs_problem(p_plan jsonb, p_done jsonb, p_age integer)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  e jsonb;
  m bigint;
  v_tech text;
begin
  if p_plan is null or jsonb_typeof(p_plan) <> 'array' then
    return null;
  end if;
  for e in select value from jsonb_array_elements(p_plan) loop
    m := private.json_int(e -> 'manoeuvre', 0, 8);
    if m is null then
      continue;  -- kształt (także manewr spoza 0..8) sprawdza check_plan; tu tylko epoka i technologia
    end if;
    if (array[0, 0, 0, 0, 1, 1, 0, 1, 2])[m + 1] > coalesce(p_age, 0) then
      return 'bad_plan';
    end if;
    v_tech := (array['', '', 'A3', 'A4', 'A5', 'A6', '', 'A21', 'A11'])[m + 1];
    if v_tech <> '' and not (jsonb_typeof(p_done) = 'array' and p_done @> jsonb_build_array(v_tech)) then
      return 'bad_plan';
    end if;
  end loop;
  return null;
end;
$$;

-- Wyzwalacz: plan zapisywany w ataku (launch_attack, begin_bot_attack) tylko z manewrami, na które atakujący ma epokę
-- i badania w swoim zamku na serwerze. Ponowny zapis tego samego planu nie sprawdza niczego od nowa.
create or replace function private.check_attack_plan_techs()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_data jsonb;
  v_age integer;
begin
  if new.orders is null or (tg_op = 'UPDATE' and new.orders is not distinct from old.orders) then
    return new;
  end if;
  select c.data into v_data from public.castles c where c.player_id = new.attacker_id;
  v_age := greatest(coalesce((select p.age from public.players p where p.id = new.attacker_id), 0),
    coalesce(private.castle_age(v_data), 0));
  if private.plan_techs_problem(new.orders, v_data -> 'research' -> 'done', v_age) is not null then
    raise exception 'bad_plan' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

drop trigger if exists attacks_check_plan_techs on public.attacks;
create trigger attacks_check_plan_techs before insert or update of orders on public.attacks
  for each row execute function private.check_attack_plan_techs();

revoke all on function private.plan_techs_problem(jsonb, jsonb, integer) from public, anon, authenticated;
revoke all on function private.check_attack_plan_techs() from public, anon, authenticated;
grant execute on function private.plan_techs_problem(jsonb, jsonb, integer) to service_role;
