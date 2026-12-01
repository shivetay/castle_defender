-- Testy Osłony machin (#105 PR (a), ADR 0046, migracja `*_cover_engines.sql`), uruchamiane przez `supabase test db`
-- (pgTAP). Kryteria: Osłona (7) oddziału Tarana (11) albo Kota (22) przechodzi z A6 bez A21, a oddział piechoty bez A21
-- dostaje `bad_plan`; epoka II dalej obowiązuje; bez armii Osłona wymaga A21 jak dotąd. Wyzwalacz na `attacks` bierze
-- armię z `attacker_army`. Gracz nie woła funkcji serwera. Te same reguły liczy `tests/test_siege_engineering.gd`.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(13);

-- ---- reguła ----
select is(private.plan_techs_problem('[{"squad": 2, "manoeuvre": 7}]', '["A1", "A6"]', 1, '[[11, 1], [22, 1]]'),
  null, 'Kot w Osłonie z A6 bez A21');
select is(private.plan_techs_problem('[{"squad": 1, "manoeuvre": 7}]', '["A1", "A6"]', 1, '[[11, 1], [22, 1]]'),
  null, 'Taran w Osłonie z A6 bez A21');
select is(private.plan_techs_problem('[{"squad": 2, "manoeuvre": 7}]', '["A1"]', 1, '[[11, 1], [22, 1]]'),
  'bad_plan', 'Kot w Osłonie bez A6 odrzucony');
select is(private.plan_techs_problem('[{"squad": 2, "manoeuvre": 7}]', '["A1", "A6"]', 1, '[[11, 1], [0, 10]]'),
  'bad_plan', 'piechota w Osłonie bez A21 odrzucona');
select is(private.plan_techs_problem('[{"squad": 2, "manoeuvre": 7}]', '["A21"]', 1, '[[11, 1], [0, 10]]'),
  null, 'piechota w Osłonie z A21');
select is(private.plan_techs_problem('[{"squad": 2, "manoeuvre": 7}]', '["A1", "A6"]', 0, '[[11, 1], [22, 1]]'),
  'bad_plan', 'Osłona Kota w epoce I odrzucona');
select is(private.plan_techs_problem('[{"squad": 3, "manoeuvre": 7}]', '["A1", "A6"]', 1, '[[11, 1], [22, 1]]'),
  'bad_plan', 'oddział spoza armii: jak bez armii, A21');
select is(private.plan_techs_problem('[{"squad": 2, "manoeuvre": 7}]', '["A1", "A6"]', 1),
  'bad_plan', 'bez armii Osłona wymaga A21 (wersja z 3 argumentami)');
select is(private.plan_techs_problem('[{"squad": 2, "manoeuvre": 7}]', '["A1", "A6"]', 1, '"zła"'),
  'bad_plan', 'zła armia: jak bez armii');

-- ---- wyzwalacz na planie ataku ----
insert into auth.users (id) values
  ('00000000-0000-0000-0000-00000000c0e1'), ('00000000-0000-0000-0000-00000000c0e2');
-- zamek atakującego w epoce II (Dwór 6, O1, G1, A7) z A1 i A6, bez A21
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-00000000c0e1', 31, 8, '{"grid": {"buildings": [[1, 5, 6, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "A1", "A6"]}}');
select lives_ok($$insert into public.attacks (attacker_id, defender_id, battle_seed, attacker_army, orders,
    defense_snapshot, castle_snapshot) values
  ('00000000-0000-0000-0000-00000000c0e1', '00000000-0000-0000-0000-00000000c0e2', 1, '[[11, 1], [22, 1]]',
   '[{"squad": 2, "manoeuvre": 7, "escort": 1}]', '{}', '{}')$$, 'atak: Kot osłania Taran po A6');
select throws_ok($$insert into public.attacks (attacker_id, defender_id, battle_seed, attacker_army, orders,
    defense_snapshot, castle_snapshot) values
  ('00000000-0000-0000-0000-00000000c0e1', '00000000-0000-0000-0000-00000000c0e2', 2, '[[11, 1], [0, 10]]',
   '[{"squad": 2, "manoeuvre": 7, "escort": 1}]', '{}', '{}')$$, 'P0001', 'bad_plan', 'atak: piechota w Osłonie bez A21 odrzucona');

-- ---- gracz nie woła funkcji serwera ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-00000000c0e1", "role": "authenticated"}', true);
select throws_ok($$select private.plan_techs_problem('[]', '[]', 0, '[]')$$, '42501', null,
  'gracz nie wywoła plan_techs_problem');
select throws_ok($$select private.plan_techs_problem('[]', '[]', 0)$$, '42501', null,
  'gracz nie wywoła plan_techs_problem bez armii');
reset role;

select * from finish();
rollback;
