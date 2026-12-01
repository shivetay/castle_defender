-- Osłona machin (#105 PR (a), ADR 0046, decyzja właścicielki 1.12.2026): manewr Osłona (7) oddziału Tarana (11)
-- albo Kota (22) wymaga A6 Taran okuty zamiast A21 Ściana tarcz. Inne oddziały dalej potrzebują epoki II i A21.
--
-- `private.plan_techs_problem` dostaje armię ataku (`attacks.attacker_army`, oddziały [rodzaj, liczba] w kolejności
-- numerów oddziałów planu), żeby znać rodzaj jednostek oddziału z rozkazem. Ten sam rachunek ma klient
-- (AttackPlan.manoeuvre_tech, COVER_ENGINES, COVER_ENGINE_TECH). Wersja z 3 argumentami zostaje i liczy jak dotąd
-- (bez armii Osłona zawsze wymaga A21). Wyzwalacz `attacks_check_plan_techs` woła wersję z armią. Epoka manewrów się
-- nie zmienia. Nowych danych o graczu nie ma.
--
-- Funkcje są w `private` z `set search_path = ''`; uprawnienia jawnie jak w `20261129151927_manoeuvres_age_three.sql`
-- (revoke dla wszystkich, grant dla service_role tam, gdzie był). Testy: pgTAP
-- `supabase/tests/database/cover_engines_test.sql`, w grze `tests/test_siege_engineering.gd`.
--
--   MANOEUVRE_AGE = [0, 0, 0, 0, 1, 1, 0, 1, 2]
--   MANOEUVRE_TECH = ["", "", "A3", "A4", "A5", "A6", "", "A21", "A11"]
--   COVER_ENGINES = [11, 22]
--   COVER_ENGINE_TECH = "A6"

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
    m := private.json_int(e -> 'manoeuvre', 0, 8);
    if m is null then
      continue;  -- kształt (także manewr spoza 0..8) sprawdza check_plan; tu tylko epoka i technologia
    end if;
    if (array[0, 0, 0, 0, 1, 1, 0, 1, 2])[m + 1] > coalesce(p_age, 0) then
      return 'bad_plan';
    end if;
    v_tech := (array['', '', 'A3', 'A4', 'A5', 'A6', '', 'A21', 'A11'])[m + 1];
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

-- Wyzwalacz: plan zapisywany w ataku (launch_attack, begin_bot_attack) tylko z manewrami, na które atakujący ma epokę
-- i badania w swoim zamku na serwerze, z armią zapisaną w ataku. Ponowny zapis tego samego planu nie sprawdza niczego.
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
  if private.plan_techs_problem(new.orders, v_data -> 'research' -> 'done', v_age, new.attacker_army) is not null then
    raise exception 'bad_plan' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

revoke all on function private.plan_techs_problem(jsonb, jsonb, integer, jsonb) from public, anon, authenticated;
revoke all on function private.plan_techs_problem(jsonb, jsonb, integer) from public, anon, authenticated;
revoke all on function private.check_attack_plan_techs() from public, anon, authenticated;
grant execute on function private.plan_techs_problem(jsonb, jsonb, integer, jsonb) to service_role;
grant execute on function private.plan_techs_problem(jsonb, jsonb, integer) to service_role;
