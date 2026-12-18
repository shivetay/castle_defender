-- Testy konnicy na machiny (#692, ADR 0087, migracja `*_cavalry_hunt.sql`), uruchamiane przez `supabase test db`
-- (pgTAP). Kryteria: `check_plan` przyjmuje manewr 12 (Na machiny), a 13 już nie; `plan_techs_problem` wymaga dla
-- niego epoki II i A64, a przy znanej armii oddziału konnicy (klasa 3); drzewko zna A64 (epoka II, po A7) i O30
-- (epoka II, po O1); `defense_order_ok` przyjmuje zadanie 10, a 11 już nie; gracz nie woła funkcji serwera. Te same
-- reguły liczy `tests/test_cavalry_hunt.gd`. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(17);

-- ---- kształt planu ----
select lives_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 12, "target": [-1, -1], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]', 1)$$,
  'check_plan przyjmuje Na machiny (12)');
select throws_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 14, "target": [-1, -1], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]', 1)$$, 'P0001', 'bad_plan',
  'manewr 14 odrzucony (13 to Bombardowanie, #1089)');
select throws_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 12, "target": [-1, -1], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "hold": [5, 5]}]', 1)$$, 'P0001', 'bad_plan',
  'hold tylko przy Ostrzale, nie przy Na machiny');

-- ---- epoka, technologia i konnica ----
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 12}]', '["A64"]', 1, '[[6, 5]]'), null::text,
  'Jeździec, epoka II, A64: przechodzi');
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 12}]', '["A64"]', 0, '[[6, 5]]'), 'bad_plan',
  'epoka I: odrzucony');
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 12}]', '["A7"]', 1, '[[6, 5]]'), 'bad_plan',
  'bez A64: odrzucony');
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 12}]', '["A64"]', 1, '[[0, 5]]'), 'bad_plan',
  'Topornik (piechota): odrzucony');
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 12}]', '["A64"]', 2, '[[25, 1]]'), 'bad_plan',
  'Mangonela (machina): odrzucony');
select is(private.plan_techs_problem('[{"squad": 2, "manoeuvre": 12}]', '["A64"]', 1, '[[6, 5]]'), 'bad_plan',
  'oddział spoza armii: odrzucony');
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 12}]', '["A64"]', 1), null::text,
  'bez znanej armii: tylko epoka i technologia');
select is(private.plan_techs_problem('[{"squad": 2, "manoeuvre": 7}]', '["A25"]', 3, '[[30, 4], [36, 1]]'), null::text,
  'Osłona Wozem bojowym bez zmian');

-- ---- drzewko ----
select is(private.tech_tree() -> 'A64', '[1, ["A7"]]'::jsonb, 'A64 Łowcy machin: epoka II, po A7');
select is(private.tech_tree() -> 'O30', '[1, ["O1"]]'::jsonb, 'O30 Wycieczki na machiny: epoka II, po O1');

-- ---- zadanie obrony ----
select ok(private.defense_order_ok('[1, 10, 30, 44]', '{1}'), 'zadanie 10 (Na machiny) przyjęte');
select ok(not private.defense_order_ok('[1, 11, 30, 44]', '{1}'), 'zadanie 11 odrzucone');

-- ---- gracz nie woła funkcji serwera ----
set local role authenticated;
select throws_ok($$select private.plan_techs_problem('[]', '[]', 1, '[]')$$, '42501', null,
  'gracz nie wywoła plan_techs_problem');
select throws_ok($$select private.defense_order_ok('[1, 10, 30, 44]', '{1}')$$, '42501', null,
  'gracz nie wywoła defense_order_ok');
reset role;

select * from finish();
rollback;
