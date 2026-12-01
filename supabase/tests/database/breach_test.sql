-- Testy Wybicia wyłomu (#459, część #106, ADR 0049, migracja `*_breach.sql`), uruchamiane przez `supabase test db`
-- (pgTAP). Kryteria: `check_plan` przyjmuje manewr 9 i odrzuca numer spoza listy; manewr 9 wymaga epoki III i A9
-- (obie wersje `plan_techs_problem`); Osłona machin po A6 zostaje; serwer nie sprawdza jednostki manewru. Wyzwalacz na `attacks`
-- odrzuca Wybicie wyłomu bez A9. Gracz nie woła funkcji serwera. Te same reguły liczy `tests/test_breach.gd`.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(14);

-- ---- kształt planu ----
select lives_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 9, "target": [30, 30], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]', 1)$$, 'check_plan przyjmuje manewr 9');
select throws_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 99, "target": [30, 30], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]', 1)$$, 'P0001', 'bad_plan',
  'check_plan odrzuca manewr spoza listy');

-- ---- epoka i technologia ----
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 9}]', '["A9"]', 2, '[[25, 1]]'),
  null, 'Wybicie wyłomu w epoce III z A9');
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 9}]', '["A6"]', 2, '[[25, 1]]'),
  'bad_plan', 'Wybicie wyłomu bez A9 odrzucone');
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 9}]', '["A9"]', 1, '[[24, 1]]'),
  'bad_plan', 'Wybicie wyłomu w epoce II odrzucone');
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 9}]', '["A9"]', 2),
  null, 'wersja bez armii: epoka III i A9');
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 9}]', '[]', 2),
  'bad_plan', 'wersja bez armii: bez A9 odrzucone');
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 9}]', '["A9"]', 2, '[[0, 10]]'),
  null, 'jednostki manewru serwer nie sprawdza (bitwa prowadzi ją jak Szturm frontalny)');
select is(private.plan_techs_problem('[{"squad": 2, "manoeuvre": 7}]', '["A1", "A6"]', 1, '[[11, 1], [22, 1]]'),
  null, 'Osłona Kota po A6 zostaje');
select is(private.plan_techs_problem('[{"squad": 2, "manoeuvre": 8}]', '["A11"]', 2, '[[0, 1], [0, 1]]'),
  null, 'Fałszywy atak jak dotąd');

-- ---- wyzwalacz na planie ataku ----
insert into auth.users (id) values
  ('00000000-0000-0000-0000-00000000b4e1'), ('00000000-0000-0000-0000-00000000b4e2');
-- zamek atakującego w epoce II (Dwór 6, O1, G1, A7) z A6, bez A9
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-00000000b4e1', 31, 8, '{"grid": {"buildings": [[1, 5, 6, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "A1", "A6"]}}');
select throws_ok($$insert into public.attacks (attacker_id, defender_id, battle_seed, attacker_army, orders,
    defense_snapshot, castle_snapshot) values
  ('00000000-0000-0000-0000-00000000b4e1', '00000000-0000-0000-0000-00000000b4e2', 1, '[[26, 1]]',
   '[{"squad": 1, "manoeuvre": 9, "target": [30, 30]}]', '{}', '{}')$$, 'P0001', 'bad_plan',
  'atak: Wybicie wyłomu w epoce II bez A9 odrzucone');

-- ---- gracz nie woła funkcji serwera ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-00000000b4e1", "role": "authenticated"}', true);
select throws_ok($$select private.check_plan('[]', 1)$$, '42501', null, 'gracz nie wywoła check_plan');
select throws_ok($$select private.plan_techs_problem('[]', '[]', 0, '[]')$$, '42501', null,
  'gracz nie wywoła plan_techs_problem');
select throws_ok($$select private.plan_techs_problem('[]', '[]', 0)$$, '42501', null,
  'gracz nie wywoła plan_techs_problem bez armii');
reset role;

select * from finish();
rollback;
