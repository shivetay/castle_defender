-- Testy limitu armii i utrzymania przy starcie ataku (#249), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: `begin_attack` odrzuca armię ponad limit miejsc (Dwór i budynki klas, ADR 0168) i ponad produkcję żywności
-- (Rybacy, premia G2), liczonych z kopii zamku na serwerze, a odrzucony start niczego nie zapisuje.
-- Klient nie woła funkcji pomocniczych.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(28);

-- S = a1 (20 toporników, bez budynków), K = a2 (20 jeźdźców, Dwór 2), R = a3 (20 jeźdźców, Dwór 3
-- i Rybak 3), T = a4 (50 taranów i 10 toporników, Dwór 6: epoka II, bo taran wymaga A6, #281; od #105 taran je 5 Ży/h,
-- od ADR 0145 10 Ży/h). Ranking w paśmie 80 000 (bez
-- prawdziwych graczy), bo testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
create temp table limit_ids (id uuid primary key) on commit drop;
insert into limit_ids values
  ('00000000-0000-0000-0000-0000000000a1'), ('00000000-0000-0000-0000-0000000000a2'),
  ('00000000-0000-0000-0000-0000000000a3'), ('00000000-0000-0000-0000-0000000000a4');
insert into auth.users (id) select id from limit_ids;
update public.players set attack_rating = 80000, defense_rating = 80000, age = 0 where id in (select id from limit_ids);
-- T w epoce gracza 3: do ataku idzie 6 oddziałów, więc 60 jednostek przekracza limit Dworu 6 (50)
update public.players set age = 3 where id = '00000000-0000-0000-0000-0000000000a4';

-- budynki [id, rodzaj, poziom, x, y, szer., wys.]: Dwór = 5, Rybak = 16, Koszary = 18;
-- oddziały [id, rodzaj, liczba]: topornik 0 (je 2), jeździec 6 (je 4), taran 11 (je 10, ADR 0046, ×2 z ADR 0145)
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000000a1', 21, 8, jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Szczupły'),
    'recruitment', jsonb_build_object('squads', '[[1, 0, 10], [2, 0, 10]]'::jsonb))),
  ('00000000-0000-0000-0000-0000000000a2', 22, 8, jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Głodny'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 2, 30, 30, 4, 4]]'::jsonb),
    'research', jsonb_build_object('done', '["G18", "G19", "A2", "A43", "A7"]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[[1, 6, 10], [2, 6, 10]]'::jsonb))),
  ('00000000-0000-0000-0000-0000000000a3', 23, 8, jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Syty'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 3, 30, 30, 4, 4], [2, 16, 3, 40, 30, 2, 2]]'::jsonb),
    'research', jsonb_build_object('done', '["G18", "G19", "A2", "A43", "A7"]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[[1, 6, 10], [2, 6, 10]]'::jsonb))),
  ('00000000-0000-0000-0000-0000000000a4', 24, 8, jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Oblężniczy'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 6, 30, 30, 4, 4]]'::jsonb),
    'research', jsonb_build_object('done', '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "A1", "A6"]'::jsonb),
    'recruitment', jsonb_build_object('squads',
      '[[1, 11, 10], [2, 11, 10], [3, 11, 10], [4, 11, 10], [5, 11, 10], [6, 0, 10]]'::jsonb)));

-- ---- klient nie woła funkcji pomocniczych ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000000a1", "role": "authenticated"}', true);
select throws_ok($$select private.army_limit('{}'::jsonb)$$, '42501', null, 'gracz nie woła army_limit');
select throws_ok($$select private.food_production('{}'::jsonb)$$, '42501', null, 'gracz nie woła food_production');
reset role;

set local role service_role;

-- ---- limit miejsc (Recruitment.army_limit) ----
select is(private.army_limit('{}'::jsonb), 10, 'bez Dworu w zapisie: poziom 1, 10 miejsc');
select is(private.army_limit('{"grid": {"buildings": [[1, 5, 3, 0, 0, 4, 4], [2, 18, 2, 0, 0, 3, 3], [3, 18, 3, 0, 0, 3, 3]]}}'),
  50, 'Dwór 3 i Kwatery 2 + 3: 30 + 4 × 5');
select is(private.army_limit('{"grid": {"buildings": [[1, 5, 5, 0, 0, 4, 4], [2, 18, 5, 0, 0, 3, 3], [3, 19, 5, 0, 0, 3, 3], [4, 20, 5, 0, 0, 3, 3], [5, 17, 5, 0, 0, 3, 3]]}}'),
  100, 'ADR 0168: Dwór 50, Kwatery 20, Dwór drużyny, Plac łuczniczy i Masztalnia po 10');
select is(private.army_limit('{"grid": {"buildings": [[1, 5, 5, 0, 0, 4, 4], [2, 17, 5, 0, 0, 3, 3], [3, 17, 3, 0, 0, 3, 3]]}}'),
  66, 'każda Masztalnia liczy się osobno');
select is(private.army_limit('{"grid": {"buildings": [[1, 5, 5, 0, 0, 4, 4], [2, 18, 0, 0, 0, 3, 3], [3, 19, 0, 0, 0, 3, 3]]}}'),
  50, 'place budowy bez miejsc');
select is(private.army_limit('{"grid": {"buildings": [[1, 5, 5, 0, 0, 4, 4], [2, 46, 5, 0, 0, 2, 2], [3, 16, 5, 0, 0, 2, 2]]}}'),
  50, 'Warsztat machin i Rybak bez miejsc');
select is(private.army_limit('{"grid": {"buildings": [[1, 5, 0, 0, 0, 4, 4]]}}'), 10, 'Dwór na poziomie 0 liczy się jak 1');
select is(private.army_limit('{"grid": {"buildings": [[1, 5, 9, 0, 0, 4, 4], [2, 18, 99, 0, 0, 3, 3]]}}'),
  202, 'Dwór 9: 50 + 4 × 8, Kwatery przycięte do 30 (#1084): 120');
select is(private.army_limit('{"grid": {"buildings": [[1, 18, 5, 0, 0, 3, 3], [1, 18, 5, 0, 0, 3, 3], [0, 18, 5, 0, 0, 3, 3], [-4, 18, 5, 0, 0, 3, 3]]}}'),
  30, 'powtórzone id i id <= 0 się nie liczą');
select is(private.army_limit('{"grid": {"buildings": [[2, 5, 5, 0, 0, 4, 4], [1, 5, 1, 0, 0, 4, 4]]}}'),
  10, 'liczy się Dwór o najniższym id');
select is(private.army_limit('{"grid": {"buildings": [[1, 18, 5], "zły", [2, 18, 2.5, 0, 0, 3, 3]]}}'),
  10, 'krótkie i złe wpisy się nie liczą');
select is(private.army_limit('{"grid": {"buildings": "nie lista"}}'), 10, 'zły typ listy budynków');

-- ---- produkcja żywności (Recruitment.upkeep_limit) ----
select is(private.food_production('{}'::jsonb), 20, 'sam gród: 20 Ży/h');
select is(private.food_production('{"grid": {"buildings": [[1, 16, 1, 0, 0, 2, 2], [2, 16, 3, 0, 0, 2, 2], [3, 16, 0, 0, 0, 2, 2]]}}'),
  128, 'Rybacy 1 i 3: 20 + 36 + 72 (ADR 0145), plac budowy nic nie daje');
select is(private.food_production('{"grid": {"buildings": [[1, 16, 1, 0, 0, 2, 2], [2, 16, 3, 0, 0, 2, 2]]}, "research": {"done": ["G1", "G2"]}}'),
  147, 'G2: +15 procent, w dół');
select is(private.food_production('{"grid": {"buildings": [[1, 16, 7, 0, 0, 2, 2]]}}'), 200, 'Rybak 7 (epoka II, #262): 20 + 180');
select is(private.food_production('{"research": {"done": "G2"}}'), 20, 'zły typ listy badań');

-- ---- utrzymanie jednostek (UnitTypes.UPKEEP) ----
select is(array[private.unit_upkeep(0), private.unit_upkeep(6), private.unit_upkeep(11), private.unit_upkeep(15)],
  array[2, 4, 10, 4], 'piechota 2, konnica 4, taran 10, Wóz 4 (ADR 0046, ×2 z ADR 0145)');

-- ---- start ataku: limit miejsc ----
select throws_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000000a1', null, 0::smallint, '[[0, 10], [0, 10]]', 1)$$,
  'P0001', 'army_over_limit', '20 toporników przy 10 miejscach odrzucone');
select is((select count(*)::int from public.attacks where attacker_id = '00000000-0000-0000-0000-0000000000a1'),
  0, 'odrzucony start niczego nie zapisuje');
select lives_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000000a1', null, 0::smallint, '[[0, 10]]', 1)$$,
  '10 toporników mieści się w limicie');

-- ---- start ataku: utrzymanie ----
select throws_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000000a2', null, 0::smallint, '[[6, 10], [6, 10]]', 1)$$,
  'P0001', 'army_over_upkeep', '20 jeźdźców je 80 przy produkcji 20');
select lives_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000000a2', null, 0::smallint, '[[6, 5]]', 1)$$,
  '5 jeźdźców je 20 i się mieści');
select lives_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000000a3', null, 0::smallint, '[[6, 10], [6, 10]]', 1)$$,
  'z Rybakiem 3 (92 Ży/h) 20 jeźdźców (80 Ży/h) przechodzi');
select throws_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000000a4', null, 0::smallint, '[[11, 10], [11, 10], [11, 10], [11, 10], [11, 10], [0, 10]]', 1)$$,
  'P0001', 'army_over_limit', '60 jednostek ponad 50 miejsc: najpierw limit miejsc');
select throws_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000000a4', null, 0::smallint, '[[11, 10], [11, 10], [11, 10], [11, 10], [11, 10]]', 1)$$,
  'P0001', 'army_over_upkeep', '50 taranów mieści się w miejscach, ale je 500 Ży/h przy 20 (ADR 0046, ADR 0145)');

reset role;
select * from finish();
rollback;
