-- Podkop (#460, część #106, ADR 0048): manewr ataku 11 Podkop (epoka III, A30 Sztuka minierska).
--
-- Gra dostaje (AttackPlan): MANOEUVRES = 12, więc `private.check_plan` przyjmuje manewry 0..11 (reszta reguł planu bez
-- zmian), a `private.plan_techs_problem` (obie wersje: z armią ataku i bez niej) zna epokę i technologię nowego manewru.
-- Osłona Kota i Tarana po A6 (`*_cover_engines.sql`) zostaje. Tabele gry:
--   MANOEUVRE_AGE = [0, 0, 0, 0, 1, 1, 0, 1, 2, 2, 2, 2]
--   MANOEUVRE_TECH = ["", "", "A3", "A4", "A5", "A6", "", "A21", "A11", "A9", "A10", "A30"]
--   COVER_ENGINES = [11, 22]
--   COVER_ENGINE_TECH = "A6"
-- Serwer nie sprawdza, czy manewr wykonuje Górnik: symulacja (klient, worker weryfikacji) prowadzi inną jednostkę
-- z tym manewrem jak w Szturmie frontalnym, więc taki plan niczego nie daje. Rodzaju budynku na kratce celu też nie
-- sprawdza (cel bez odcinka wału, palisady ani Pomostu, także brama: Szturm frontalny). Bitwę liczy worker packiem
-- `sim_version` wydania z tą zmianą (ADR 0008). Starszy klient nie zna manewru 11, więc jego plany przechodzą jak
-- dotąd. Nowych danych o graczu nie ma. Na projekt w chmurze wgrywa ją właścicielka, przed wydaniem klienta z nowym
-- manewrem, po `20261202000000_breach.sql` i `20261202001000_siege_tower_manoeuvre.sql`.
--
-- Funkcje to najnowsze wersje (z `20261202001000_siege_tower_manoeuvre.sql`) z nowym zakresem i tabelami. Wyzwalacz
-- `attacks_check_plan_techs` się nie zmienia (woła wersję z armią). Uprawnienia powtarzamy jawnie: revoke dla
-- wszystkich, grant tylko dla service_role. Liczby pilnują testy gry (`tests/test_mining.gd`,
-- `tests/test_siege_tower_manoeuvre.gd`, `tests/test_breach.gd`, `tests/test_manoeuvres_age_three.gd`,
-- `tests/test_replay.gd`, `tests/test_siege_engineering.gd`) po znacznikach, a pgTAP
-- `supabase/tests/database/mining_test.sql`.

-- Plan z klienta: tablica rozkazów, po jednym na oddział armii ze startu (oddziały 1..n bez powtórek),
-- same liczby całkowite w zakresach gry (AttackPlan w grze: START_VALUE_MAX = 600, RETREAT_MAX = 100,
-- CELL_MAX = 63, manewry 0..11, start 0..2, do 3 punktów trasy, `escort` 1..n tylko gdy jest). Klucze spoza listy,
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
        and private.json_int(e -> 'manoeuvre', 0, 11) is not null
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

revoke all on function private.check_plan(jsonb, integer) from public, anon, authenticated;
grant execute on function private.check_plan(jsonb, integer) to service_role;

-- Null, gdy każdy manewr planu `p_plan` jest dostępny w epoce `p_age` przy badaniach `p_done` (zamek atakującego na
-- serwerze) dla armii `p_army` ([rodzaj, liczba] po kolei, null: armia nieznana); inaczej `bad_plan`. Kształtu nie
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
    m := private.json_int(e -> 'manoeuvre', 0, 11);
    if m is null then
      continue;  -- kształt (także manewr spoza 0..11) sprawdza check_plan; tu tylko epoka i technologia
    end if;
    if (array[0, 0, 0, 0, 1, 1, 0, 1, 2, 2, 2, 2])[m + 1] > coalesce(p_age, 0) then
      return 'bad_plan';
    end if;
    v_tech := (array['', '', 'A3', 'A4', 'A5', 'A6', '', 'A21', 'A11', 'A9', 'A10', 'A30'])[m + 1];
    if m = 7 and jsonb_typeof(p_army) = 'array' then
      v_squad := private.json_int(e -> 'squad', 1, 2147483647);
      v_unit := case when v_squad is not null and v_squad <= jsonb_array_length(p_army)
          and jsonb_typeof(p_army -> (v_squad - 1)::integer) = 'array'
        then private.json_int(p_army -> (v_squad - 1)::integer -> 0, 0, 2147483647) end;
      if v_unit in (11, 22) then
        v_tech := 'A6';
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
