-- Ręczny postój Ostrzału z dystansu (#730, ADR 0072): rozkaz ataku może mieć klucz `hold`, czyli kratkę [x, y]
-- (0..63, jak punkty trasy), z której strzelcy strzelają. Klucz przyjmuje tylko rozkaz z manewrem 1 (Ostrzał
-- z dystansu). Bez `hold` postój liczy symulacja jak dotąd (#314), więc plany starszych klientów przechodzą bez zmian.
--
-- Gra (AttackPlan), HOLD_MANOEUVRE = 1 i klucze rozkazu:
-- ORDER_KEYS = ["squad", "manoeuvre", "target", "waypoints", "start", "start_value", "retreat", "flank_left", "escort", "hold"]
-- Reszta reguł planu z `20261202112000_mining.sql` bez zmian.
-- Serwer nie sprawdza, czy na kratce da się stanąć: symulacja (klient, worker weryfikacji) przesuwa postój na
-- najbliższą wolną kratkę (Battle.manual_hold_cell), a postój nie zmienia zasięgu ani obrażeń, więc nic to nie daje.
-- Bitwę liczy worker packiem `sim_version` wydania z tą zmianą (ADR 0008); starszy pack odrzuci plan z `hold`
-- (AttackPlan.from_server), więc oszust, który wyśle `hold` ze starą wersją, dostaje błąd weryfikacji, a nie przewagę.
-- Nowych danych o graczu nie ma. Na projekt w chmurze wgrywa ją właścicielka PRZED wydaniem klienta z ręcznym
-- postojem: serwer bez migracji odrzuci taki plan (`bad_plan`).
--
-- Funkcja to najnowsza wersja (z `20261202112000_mining.sql`) z nowym kluczem. Wyzwalacz `attacks_check_plan_techs`
-- się nie zmienia. Uprawnienia powtarzamy jawnie: revoke dla wszystkich, grant tylko dla service_role. Klucze pilnuje
-- test gry `tests/test_fire_hold.gd`, a pgTAP `supabase/tests/database/fire_hold_test.sql`.

-- Plan z klienta: tablica rozkazów, po jednym na oddział armii ze startu (oddziały 1..n bez powtórek),
-- same liczby całkowite w zakresach gry (AttackPlan w grze: START_VALUE_MAX = 600, RETREAT_MAX = 100,
-- CELL_MAX = 63, manewry 0..11, start 0..2, do 3 punktów trasy, `escort` 1..n tylko gdy jest, `hold` kratka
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
        and private.json_int(e -> 'manoeuvre', 0, 11) is not null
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
