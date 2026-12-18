-- Testy manewru Podkop (#460, część #106, ADR 0049, migracja `*_mining.sql`), uruchamiane przez `supabase test db`
-- (pgTAP). Kryteria: `check_plan` przyjmuje manewr 11 i odrzuca 12; manewr 11 wymaga epoki III i A30 (obie wersje
-- `plan_techs_problem`); Wybicie wyłomu po A9, Wieża oblężnicza po A10 i Osłona machin po A6 zostają; serwer nie
-- sprawdza jednostki manewru. Wyzwalacz na `attacks` odrzuca Podkop bez A30. Gracz nie woła funkcji serwera. Te same
-- reguły liczy `tests/test_mining.gd`. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(15);

-- ---- kształt planu ----
select lives_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 11, "target": [30, 30], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]', 1)$$, 'check_plan przyjmuje manewr 11');
select throws_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 14, "target": [30, 30], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]', 1)$$, 'P0001', 'bad_plan',
  'check_plan odrzuca manewr 14 (12 to Na machiny, #692, 13 to Bombardowanie, #1089)');
select lives_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 10, "target": [-1, -1], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "escort": 2}]', 2)$$,
  'check_plan dalej przyjmuje Wieżę oblężniczą (10)');

-- ---- epoka i technologia ----
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 11}]', '["A30"]', 2, '[[28, 3]]'),
  null, 'Podkop w epoce III z A30');
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 11}]', '["A9", "A10"]', 2, '[[28, 3]]'),
  'bad_plan', 'Podkop bez A30 odrzucony');
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 11}]', '["A30"]', 1, '[[28, 3]]'),
  'bad_plan', 'Podkop w epoce II odrzucony');
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 11}]', '["A30"]', 2),
  null, 'wersja bez armii: epoka III i A30');
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 11}]', '[]', 2),
  'bad_plan', 'wersja bez armii: bez A30 odrzucony');
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 11}]', '["A30"]', 2, '[[0, 5]]'),
  null, 'jednostki manewru serwer nie sprawdza (bitwa prowadzi ją jak Szturm frontalny)');
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 9}, {"squad": 2, "manoeuvre": 10, "escort": 3}]',
    '["A9", "A10"]', 2, '[[25, 1], [0, 6], [27, 1]]'),
  null, 'Wybicie wyłomu po A9 i Wieża oblężnicza po A10 zostają');
select is(private.plan_techs_problem('[{"squad": 2, "manoeuvre": 7}]', '["A1", "A6"]', 1, '[[11, 1], [22, 1]]'),
  null, 'Osłona Kota po A6 zostaje');

-- ---- wyzwalacz na planie ataku ----
insert into auth.users (id) values
  ('00000000-0000-0000-0000-00000000c6e1'), ('00000000-0000-0000-0000-00000000c6e2');
-- zamek atakującego w epoce II (Dwór 6, O1, G1, A7, jak w siege_tower_manoeuvre_test.sql), bez A30
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-00000000c6e1', 31, 8, '{"grid": {"buildings": [[1, 5, 6, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "A1", "A6"]}}');
select throws_ok($$insert into public.attacks (attacker_id, defender_id, battle_seed, attacker_army, orders,
    defense_snapshot, castle_snapshot) values
  ('00000000-0000-0000-0000-00000000c6e1', '00000000-0000-0000-0000-00000000c6e2', 1, '[[28, 3]]',
   '[{"squad": 1, "manoeuvre": 11}]', '{}', '{}')$$, 'P0001', 'bad_plan',
  'atak: Podkop w epoce II bez A30 odrzucony');

-- ---- gracz nie woła funkcji serwera ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-00000000c6e1", "role": "authenticated"}', true);
select throws_ok($$select private.check_plan('[]', 1)$$, '42501', null, 'gracz nie wywoła check_plan');
select throws_ok($$select private.plan_techs_problem('[]', '[]', 0, '[]')$$, '42501', null,
  'gracz nie wywoła plan_techs_problem');
select throws_ok($$select private.plan_techs_problem('[]', '[]', 0)$$, '42501', null,
  'gracz nie wywoła plan_techs_problem bez armii');
reset role;

select * from finish();
rollback;
