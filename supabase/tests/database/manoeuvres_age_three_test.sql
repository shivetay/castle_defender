-- Testy manewrów i zadań obrony epok II–III (#106, ADR 0030, migracja `*_manoeuvres_age_three.sql`), uruchamiane
-- przez `supabase test db` (pgTAP). Kryteria: plan przyjmuje Osłonę (7) i Fałszywy atak (8), klucz `escort` tylko
-- w zakresie armii, rozkaz bez `escort` jak dotąd; układ obrony przyjmuje Rezerwę (8) i Odwrót (9), ale nie 10;
-- drzewko zna A11, O26 i O27; właściciel zapisuje obronę z nowym zadaniem, obcy gracz cudzego zamku nie zmieni,
-- a gracz i anon nie wołają funkcji serwera.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa: liczą tylko swoje konta.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(29);

-- ---- drzewko ----
select is(private.tech_tree() -> 'A11', '[2, ["A7"]]'::jsonb, 'A11 Pozorowany odwrót: epoka III, wymaga A7');
select is(private.tech_tree() -> 'O26', '[2, ["O6"]]'::jsonb, 'O26 Odwody: epoka III, wymaga O6');
select is(private.tech_tree() -> 'O27', '[2, ["O26"]]'::jsonb, 'O27 Ostatnia linia: epoka III, wymaga O26');
select is(private.tech_tree() -> 'O10', '[2, ["O3", "O6"]]'::jsonb, 'O10 z poprzedniej wersji drzewka zostaje');

-- ---- plan ataku ----
select lives_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 0, "target": [-1, -1], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]', 2)$$, 'rozkaz bez escort jak dotąd');
select lives_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 8, "target": [10, 12], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true},
    {"squad": 2, "manoeuvre": 7, "target": [-1, -1], "waypoints": [], "start": 0, "start_value": 0, "retreat": 0,
    "flank_left": true, "escort": 1}]', 2)$$, 'Fałszywy atak i Osłona z escort');
-- manewr spoza zakresu (od #459 górną granicę pilnuje `breach_test.sql` i kolejne migracje manewrów)
select throws_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 99, "target": [-1, -1], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]', 2)$$, 'P0001', 'bad_plan', 'manewr 99 odrzucony');
select throws_ok($$select private.check_plan('[{"squad": 2, "manoeuvre": 7, "target": [-1, -1], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "escort": 3}]', 2)$$, 'P0001', 'bad_plan',
  'escort spoza armii odrzucony');
select throws_ok($$select private.check_plan('[{"squad": 2, "manoeuvre": 7, "target": [-1, -1], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "escort": 0}]', 2)$$, 'P0001', 'bad_plan',
  'escort 0 odrzucony (klient go wtedy nie wysyła)');
select throws_ok($$select private.check_plan('[{"squad": 2, "manoeuvre": 7, "target": [-1, -1], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "escort": "1"}]', 2)$$, 'P0001', 'bad_plan',
  'escort nie liczba odrzucony');

-- ---- technologie i epoka manewrów (review bezpieczeństwa #106) ----
select is(private.plan_techs_problem('[{"manoeuvre": 0}, {"manoeuvre": 1}, {"manoeuvre": 6}]', '[]', 0), null,
  'manewry bez technologii w epoce I');
select is(private.plan_techs_problem('[{"manoeuvre": 3}]', '[]', 0), 'bad_plan', 'Oskrzydlenie bez A4 odrzucone');
select is(private.plan_techs_problem('[{"manoeuvre": 3}]', '["A1", "A4"]', 0), null, 'Oskrzydlenie z A4');
select is(private.plan_techs_problem('[{"manoeuvre": 7}]', '["A21"]', 0), 'bad_plan', 'Osłona w epoce I odrzucona');
select is(private.plan_techs_problem('[{"manoeuvre": 7}]', '["A21"]', 1), null, 'Osłona w epoce II z A21');
select is(private.plan_techs_problem('[{"manoeuvre": 8}]', '["A7"]', 2), 'bad_plan', 'Fałszywy atak bez A11 odrzucony');
select is(private.plan_techs_problem('[{"manoeuvre": 8}]', '["A7", "A11"]', 2), null, 'Fałszywy atak w epoce III z A11');
select is(private.plan_techs_problem('[{"squad": 1}]', '[]', 0), null,
  'wpis bez manewru: kształt sprawdza check_plan, nie wyzwalacz');
select has_trigger('public', 'attacks', 'attacks_check_plan_techs', 'wyzwalacz na planie ataku');

-- ---- układ obrony ----
select ok(private.defense_order_ok('[5, 8, -1, -1]', '{5}'), 'Rezerwa bez miejsca');
select ok(private.defense_order_ok('[5, 9, 30, 31]', '{5}'), 'Odwrót do donżonu z posterunkiem');
select ok(not private.defense_order_ok('[5, 11, 30, 31]', '{5}'), 'zadanie 11 odrzucone (10 to Na machiny, #692)');
select ok(not private.defense_order_ok('[6, 8, -1, -1]', '{5}'), 'zadanie oddziału spoza armii odrzucone');

-- ---- zapis zamku przez gracza: właściciel tak, obcy nie ----
-- Bilans surowców ma własny test (`economy_growth_test.sql`); tu każdy zapis dostaje kredyt bez limitu.
create function pg_temp.economy_free() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' and tg_when = 'BEFORE' then
    new.economy_credit := '{1000000000, 1000000000, 1000000000, 1000000000}';
    return new;
  end if;
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set economy_credit = '{1000000000, 1000000000, 1000000000, 1000000000}',
    hide_credit = '{1000000000, 1000000000, 1000000000, 1000000000}' where player_id = new.player_id;
  perform set_config('session_replication_role', 'origin', true);
  return null;
end;
$$;
create trigger castles_economy_free before insert on public.castles
  for each row execute function pg_temp.economy_free();
create trigger castles_economy_free_after after insert or update of data on public.castles
  for each row execute function pg_temp.economy_free();

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a1061'),
  ('00000000-0000-0000-0000-0000000a1062');
-- jak w `defense_sanity_test.sql`: Dwór 3, Koszary, oddział 1 z armii
insert into public.castles (player_id, map_seed, save_version, data)
select u.id, 1061, 8, jsonb_build_object(
  'grid', jsonb_build_object('buildings', '[[1, 5, 3, 30, 30, 2, 2], [2, 18, 3, 36, 30, 2, 2]]'::jsonb),
  'economy', jsonb_build_object('amounts', jsonb_build_array(1000, 1000, 1000, 100)),
  'recruitment', jsonb_build_object('squads', '[[1, 0, 10]]'::jsonb),
  'defense', '{"orders": [[1, 0, 31, 33, []]]}'::jsonb)
from (values ('00000000-0000-0000-0000-0000000a1061'::uuid), ('00000000-0000-0000-0000-0000000a1062'::uuid)) u(id);

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a1061", "role": "authenticated"}', true);
select lives_ok($$update public.castles set data = jsonb_set(data, '{defense}', '{"orders": [[1, 8, -1, -1, []]]}')
  where player_id = '00000000-0000-0000-0000-0000000a1061'$$, 'właściciel zapisuje obronę z Rezerwą');
select throws_ok($$update public.castles set data = jsonb_set(data, '{defense}', '{"orders": [[1, 11, -1, -1, []]]}')
  where player_id = '00000000-0000-0000-0000-0000000a1061'$$, 'PT422', 'bad_defense', 'zadanie 11 w zapisie odrzucone');
select is_empty($$update public.castles set data = jsonb_set(data, '{defense}', '{"orders": [[1, 9, 30, 31, []]]}')
  where player_id = '00000000-0000-0000-0000-0000000a1062' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.check_plan('[]', 1)$$, '42501', null, 'gracz nie wywoła check_plan');
select throws_ok($$select private.tech_tree()$$, '42501', null, 'gracz nie wywoła tech_tree');
reset role;
set local role anon;
select throws_ok($$select private.defense_order_ok('[5, 8, -1, -1]', '{5}')$$, '42501', null,
  'anon nie wywoła defense_order_ok');
reset role;

select * from finish();
rollback;
