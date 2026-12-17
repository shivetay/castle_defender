-- Rozkazy dla każdej fali ataku (ADR 0176): plan może mieć rozkaz oddziału 2., 3. i 4. fali, a nie tylko pierwszej.
--
-- - `private.attacks_check_plan_front`: rozkaz dla dowolnego oddziału armii, ale osłona (`escort`) i start po oddziale
--   (Start.AFTER_SQUAD = 2) tylko w tej samej fali; inaczej `bad_plan`. Rozkaz spoza 1. fali wymaga wersji symulacji,
--   która go zna (WAVE_ORDERS_SIM_VERSION = 2402, pierwsze wydanie po 0.24.1): starszy pack policzyłby inną bitwę, więc
--   `unsupported_version`. Plany tylko z rozkazami 1. fali (starszy klient) przechodzą jak dotąd.
-- - `private.check_plan` (z `20261206120000_cavalry_hunt.sql`) i ograniczenie `attacks_orders_size`: rozmiar planu do
--   16 384 B zamiast 8192, bo pełny plan to 32 rozkazy (4 fale po 8 oddziałów), a jeden zajmuje do ok. 370 B. Reszta
--   `check_plan` bez zmian (pilnuje tego `tests/test_attack_waves.gd`).
--
-- Epokę, technologię i jednostkę manewru sprawdza jak dotąd `private.check_attack_plan_techs` dla każdego rozkazu.
-- Nowych danych o graczu nie ma. Testy: pgTAP `attack_wave_orders_test.sql`.

alter table public.attacks drop constraint attacks_orders_size;
alter table public.attacks add constraint attacks_orders_size check (pg_column_size(orders) <= 16384);

-- Plan z klienta: tablica rozkazów, po jednym na oddział armii ze startu (oddziały 1..n bez powtórek),
-- same liczby całkowite w zakresach gry (AttackPlan w grze: START_VALUE_MAX = 600, RETREAT_MAX = 100,
-- CELL_MAX = 63, manewry 0..12, start 0..2, do 3 punktów trasy, `escort` 1..n tylko gdy jest, `hold` kratka
-- 0..63 tylko przy Ostrzale). Klucze spoza listy, złe typy, za duże
-- wartości i plan ponad 16 384 B → `bad_plan`. Zwraca plan bez zmian.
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
      or jsonb_array_length(p_plan) > p_squads or pg_column_size(p_plan) > 16384 then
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

-- Plan ataku z falami: rozkazy każdej fali, partnerzy tylko w tej samej fali, wersja symulacji.
create or replace function private.attacks_check_plan_front()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  e jsonb;
  v_army integer;
  v_squad bigint;
  v_first integer;
  v_last integer;
  v_size integer;
begin
  if new.attacker_front is null or new.orders is null then
    return new;
  end if;
  if new.sim_version is not null and new.sim_version < 1001 then
    raise exception 'unsupported_version' using errcode = 'P0001';
  end if;
  -- #1147 (ADR 0172): 3 i 4 fale zna dopiero pack po 0.21.0 (WAVE_SIZES_SIM_VERSION = 2101)
  if new.attacker_waves is not null and new.sim_version is not null and new.sim_version < 2101 then
    raise exception 'unsupported_version' using errcode = 'P0001';
  end if;
  if jsonb_typeof(new.orders) <> 'array' then
    raise exception 'bad_plan' using errcode = 'P0001';
  end if;
  v_army := jsonb_array_length(new.attacker_army);
  for e in select x.value from jsonb_array_elements(new.orders) as x loop
    v_squad := case when jsonb_typeof(e) = 'object' then private.json_int(e -> 'squad', 1, v_army) end;
    if v_squad is null then
      raise exception 'bad_plan' using errcode = 'P0001';
    end if;
    -- fala oddziału: od v_first do v_last (bez wielkości fal cała reszta za 1. falą to 2. fala)
    v_first := 1;
    v_last := new.attacker_front;
    if v_squad > v_last then
      if coalesce(new.sim_version, 0) < 2402 then
        raise exception 'unsupported_version' using errcode = 'P0001';
      end if;
      if new.attacker_waves is null then
        v_first := v_last + 1;
        v_last := v_army;
      else
        v_last := 0;
        foreach v_size in array new.attacker_waves loop
          v_first := v_last + 1;
          v_last := v_last + v_size;
          exit when v_squad <= v_last;
        end loop;
      end if;
    end if;
    if (e ? 'escort' and private.json_int(e -> 'escort', v_first, v_last) is null)
        or (private.json_int(e -> 'start', 0, 2) = 2
          and private.json_int(e -> 'start_value', v_first, v_last) is null) then
      raise exception 'bad_plan' using errcode = 'P0001';
    end if;
  end loop;
  return new;
end;
$$;
comment on function private.attacks_check_plan_front() is
  'Plan ataku z falami (#691, ADR 0070, ADR 0176): rozkaz dla oddziału każdej fali, osłona i start po oddziale tylko w tej samej fali, wersja symulacji, która zna rezerwy, wielkości fal i rozkazy rezerw.';
revoke all on function private.attacks_check_plan_front() from public, anon, authenticated, service_role;
