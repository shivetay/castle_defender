-- Testy manewru Wieża oblężnicza (#458, część #106, ADR 0048, migracja `*_siege_tower_manoeuvre.sql`), uruchamiane
-- przez `supabase test db` (pgTAP). Kryteria: `check_plan` przyjmuje manewr 10 z `escort` (oddział z Wieżą) i odrzuca
-- nieznany manewr (99; 11 to od #460 Podkop) oraz `escort` spoza armii; manewr 10 wymaga epoki III i A10 (obie
-- wersje `plan_techs_problem`); Wybicie wyłomu po A9 i Osłona machin po A6 zostają; serwer nie sprawdza jednostki manewru ani oddziału Wieży. Wyzwalacz na `attacks`
-- odrzuca Wieżę oblężniczą bez A10. Gracz nie woła funkcji serwera. Te same reguły liczy
-- `tests/test_siege_tower_manoeuvre.gd`. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(15);

-- ---- kształt planu ----
select lives_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 0, "target": [-1, -1], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}, {"squad": 2, "manoeuvre": 10,
    "target": [-1, -1], "waypoints": [], "start": 0, "start_value": 0, "retreat": 0, "flank_left": true,
    "escort": 1}]', 2)$$, 'check_plan przyjmuje manewr 10 z oddziałem Wieży');
select throws_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 99, "target": [30, 30], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]', 1)$$, 'P0001', 'bad_plan',
  'check_plan odrzuca nieznany manewr 99');
select throws_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 10, "target": [-1, -1], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "escort": 3}]', 2)$$, 'P0001', 'bad_plan',
  'check_plan odrzuca oddział Wieży spoza armii');

-- ---- epoka i technologia ----
select is(private.plan_techs_problem('[{"squad": 2, "manoeuvre": 10, "escort": 1}]', '["A10"]', 2, '[[27, 1], [0, 8]]'),
  null, 'Wieża oblężnicza w epoce III z A10');
select is(private.plan_techs_problem('[{"squad": 2, "manoeuvre": 10, "escort": 1}]', '["A9"]', 2, '[[27, 1], [0, 8]]'),
  'bad_plan', 'Wieża oblężnicza bez A10 odrzucona');
select is(private.plan_techs_problem('[{"squad": 2, "manoeuvre": 10, "escort": 1}]', '["A10"]', 1, '[[27, 1], [0, 8]]'),
  'bad_plan', 'Wieża oblężnicza w epoce II odrzucona');
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 10}]', '["A10"]', 2),
  null, 'wersja bez armii: epoka III i A10');
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 10}]', '[]', 2),
  'bad_plan', 'wersja bez armii: bez A10 odrzucona');
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 10, "escort": 2}]', '["A10"]', 2, '[[1, 5], [0, 5]]'),
  null, 'jednostki manewru ani oddziału Wieży serwer nie sprawdza (bitwa prowadzi je jak Szturm)');
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 9}]', '["A9"]', 2, '[[25, 1]]'),
  null, 'Wybicie wyłomu po A9 zostaje');
select is(private.plan_techs_problem('[{"squad": 2, "manoeuvre": 7}]', '["A1", "A6"]', 1, '[[11, 1], [22, 1]]'),
  null, 'Osłona Kota po A6 zostaje');

-- ---- wyzwalacz na planie ataku ----
insert into auth.users (id) values
  ('00000000-0000-0000-0000-00000000b5e1'), ('00000000-0000-0000-0000-00000000b5e2');
-- zamek atakującego w epoce II (Dwór 6, O1, G1, A7) z A6, bez A10
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-00000000b5e1', 31, 8, '{"grid": {"buildings": [[1, 5, 6, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "A1", "A6"]}}');
select throws_ok($$insert into public.attacks (attacker_id, defender_id, battle_seed, attacker_army, orders,
    defense_snapshot, castle_snapshot) values
  ('00000000-0000-0000-0000-00000000b5e1', '00000000-0000-0000-0000-00000000b5e2', 1, '[[27, 1], [0, 6]]',
   '[{"squad": 2, "manoeuvre": 10, "escort": 1}]', '{}', '{}')$$, 'P0001', 'bad_plan',
  'atak: Wieża oblężnicza w epoce II bez A10 odrzucona');

-- ---- gracz nie woła funkcji serwera ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-00000000b5e1", "role": "authenticated"}', true);
select throws_ok($$select private.check_plan('[]', 1)$$, '42501', null, 'gracz nie wywoła check_plan');
select throws_ok($$select private.plan_techs_problem('[]', '[]', 0, '[]')$$, '42501', null,
  'gracz nie wywoła plan_techs_problem');
select throws_ok($$select private.plan_techs_problem('[]', '[]', 0)$$, '42501', null,
  'gracz nie wywoła plan_techs_problem bez armii');
reset role;

select * from finish();
rollback;
