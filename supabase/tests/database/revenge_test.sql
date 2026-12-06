-- Testy Odwetu (#41, ADR 0105), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: obrońca raz na 24 h zaczyna atak na napastnika z ataku zakończonego w ostatnich 24 h, mimo jego tarczy
-- i Elo; tylko ten napastnik, tylko w tej samej epoce, każdy atak raz, Odwetu nie da się pomścić; kopia zamku do
-- bitwy ma 0 złota; historia obron mówi, za ile można pomścić atak i czy atak był Odwetem; gracz nie woła
-- funkcji sam.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(21);

-- Elo w paśmie 41 000 (bez prawdziwych graczy), bo testy biegną też na projekcie w chmurze, w transakcji,
-- która się cofa. D = 41d1 (obrońca), N = 41a1 (napastnik z tarczą, Elo obrony daleko od Elo ataku D),
-- O = 41a2 (napastnik sprzed 30 h, potem drugi raz przed godziną), E = 41a3 (napastnik z epoki II)
create temp table test_ids (id uuid primary key) on commit drop;
insert into test_ids values
  ('00000000-0000-0000-0000-0000000041d1'), ('00000000-0000-0000-0000-0000000041a1'),
  ('00000000-0000-0000-0000-0000000041a2'), ('00000000-0000-0000-0000-0000000041a3');
insert into auth.users (id) select id from test_ids;
update public.players set age = 0, attack_rating = 41000, defense_rating = 41000 where id in (select id from test_ids);
update public.players set defense_rating = 41500, nickname = 'Mszczuj' where id = '00000000-0000-0000-0000-0000000041a1';
update public.players set age = 1 where id = '00000000-0000-0000-0000-0000000041a3';

-- zamek jak w elo_matching_test.sql (w limitach #249, #274), 100 złota w zapasach
insert into public.castles (player_id, map_seed, save_version, data)
select t.id, 4141, 8, jsonb_build_object(
  'profile', jsonb_build_object('castle_name', 'Gród'),
  'grid', jsonb_build_object('buildings', '[[1, 5, 3, 30, 30, 4, 4], [2, 18, 3, 36, 30, 3, 3], [3, 16, 1, 40, 30, 2, 2],
    [4, 25, 3, 10, 10, 2, 2], [5, 25, 3, 13, 10, 2, 2], [6, 25, 3, 16, 10, 2, 2], [7, 25, 3, 19, 10, 2, 2],
    [8, 25, 3, 22, 10, 2, 2], [9, 18, 2, 50, 50, 3, 3], [10, 25, 3, 10, 13, 2, 2], [11, 25, 3, 13, 13, 2, 2],
    [12, 25, 3, 16, 13, 2, 2], [13, 25, 3, 19, 13, 2, 2], [14, 25, 3, 22, 13, 2, 2]]'::jsonb),
  'economy', jsonb_build_object('amounts', jsonb_build_array(10000, 4000, 2000, 100)),
  'research', jsonb_build_object('done', '["G18", "G19", "A2", "A43", "A7"]'::jsonb),
  'recruitment', jsonb_build_object('squads',
    '[[1, 0, 10], [2, 0, 10], [3, 0, 10], [4, 6, 10]]'::jsonb))
from test_ids t;
insert into public.shields (player_id, until) values ('00000000-0000-0000-0000-0000000041a1', now() + interval '8 hours');

-- ataki na D: N przed godziną (41b1), O przed 30 h (41b2), E przed godziną (41b3), O przed 2 h (41b4)
insert into public.attacks (id, attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot,
  attacker_army, status, result, loot, started_at, finished_at)
select v.id::uuid, v.attacker::uuid, '00000000-0000-0000-0000-0000000041d1', 1, 1, '{}', '{}', '[[0, 10]]',
  'finished', '{"won": true, "percent": 60, "stars": [true, true, false]}', array[0, 0, 0, 0],
  now() - make_interval(hours => v.h), now() - make_interval(hours => v.h)
from (values
  ('00000000-0000-0000-0000-0000000041b1', '00000000-0000-0000-0000-0000000041a1', 1),
  ('00000000-0000-0000-0000-0000000041b2', '00000000-0000-0000-0000-0000000041a2', 30),
  ('00000000-0000-0000-0000-0000000041b3', '00000000-0000-0000-0000-0000000041a3', 1),
  ('00000000-0000-0000-0000-0000000041b4', '00000000-0000-0000-0000-0000000041a2', 2)) as v(id, attacker, h);

set local role service_role;

-- ---- historia i karta przed Odwetem ----
select is((select revenge_s from public.defense_history('00000000-0000-0000-0000-0000000041d1')
    where id = '00000000-0000-0000-0000-0000000041b1'), 0, 'atak sprzed godziny można pomścić od razu');
select is((select revenge_s from public.defense_history('00000000-0000-0000-0000-0000000041d1')
    where id = '00000000-0000-0000-0000-0000000041b2'), null, 'atak sprzed 30 h: bez Odwetu');
select is((select revenge_s from public.defense_history('00000000-0000-0000-0000-0000000041d1')
    where id = '00000000-0000-0000-0000-0000000041b3'), null, 'napastnik z innej epoki: bez Odwetu (ADR 0010)');
select results_eq(
  $$select player_id, nickname, loot from public.revenge_card('00000000-0000-0000-0000-0000000041d1',
    '00000000-0000-0000-0000-0000000041b1')$$,
  $$values ('00000000-0000-0000-0000-0000000041a1'::uuid, 'Mszczuj'::text, array[500, 200, 100, 0])$$,
  'karta Odwetu: napastnik, szacowany łup bez złota');
select throws_ok($$select * from public.revenge_card('00000000-0000-0000-0000-0000000041a2',
    '00000000-0000-0000-0000-0000000041b1')$$, 'P0001', 'revenge_not_found', 'cudzej obrony nie da się pomścić');
select throws_ok($$select * from public.revenge_card('00000000-0000-0000-0000-0000000041d1',
    '00000000-0000-0000-0000-0000000041b2')$$, 'P0001', 'revenge_not_found', 'za stary atak');

-- ---- start Odwetu ----
select throws_ok($$select * from public.begin_attack('00000000-0000-0000-0000-0000000041d1',
    '00000000-0000-0000-0000-0000000041a1', null, '[[0, 10]]', 1)$$,
  'P0001', 'target_shielded', 'bez Odwetu tarcza napastnika chroni');
select throws_ok($$select * from public.begin_attack('00000000-0000-0000-0000-0000000041d1',
    '00000000-0000-0000-0000-0000000041a2', null, '[[0, 10]]', 1, null, '00000000-0000-0000-0000-0000000041b1')$$,
  'P0001', 'bad_target', 'Odwet tylko na napastnika z tego ataku');
select throws_ok($$select * from public.begin_attack('00000000-0000-0000-0000-0000000041d1',
    '00000000-0000-0000-0000-0000000041a2', null, '[[0, 10]]', 1, null, '00000000-0000-0000-0000-0000000041b2')$$,
  'P0001', 'revenge_not_found', 'Odwet za za stary atak odrzucony');
select lives_ok($$select * from public.begin_attack('00000000-0000-0000-0000-0000000041d1',
    '00000000-0000-0000-0000-0000000041a1', null, '[[0, 10]]', 1, null, '00000000-0000-0000-0000-0000000041b1')$$,
  'Odwet przechodzi mimo tarczy i Elo obrony +500');
select is((select a.castle_snapshot -> 'economy' -> 'amounts' from public.attacks a
    where a.revenge_of = '00000000-0000-0000-0000-0000000041b1'), '[10000, 4000, 2000, 0]'::jsonb,
  'kopia zamku do Odwetu ma 0 złota (Odwet złota nie daje)');

-- ---- po Odwecie ----
select throws_ok($$select * from public.revenge_card('00000000-0000-0000-0000-0000000041d1',
    '00000000-0000-0000-0000-0000000041b1')$$, 'P0001', 'revenge_taken', 'każdy atak raz');
select throws_ok($$select * from public.revenge_card('00000000-0000-0000-0000-0000000041d1',
    '00000000-0000-0000-0000-0000000041b4')$$, 'P0001', 'revenge_cooldown', 'drugi Odwet w 24 h odrzucony');
select is((select count(*)::int from public.defense_history('00000000-0000-0000-0000-0000000041d1')
    where revenge_s is not null), 0, 'po Odwecie historia nie proponuje kolejnego (limit dłuższy niż okno)');
-- Odwet sprzed 20 h: następny za ok. 4 h, a atak O sprzed 2 h można jeszcze pomścić przez 22 h
update public.attacks set started_at = now() - interval '20 hours'
where revenge_of = '00000000-0000-0000-0000-0000000041b1';
select ok((select revenge_s between 14300 and 14400 from public.defense_history('00000000-0000-0000-0000-0000000041d1')
    where id = '00000000-0000-0000-0000-0000000041b4'), 'historia: Odwet za ok. 4 h');

-- ---- historia napastnika: Odwet oznaczony i nie do pomszczenia ----
update public.attacks set status = 'finished', launched_at = now(), finished_at = now(), loot = array[0, 0, 0, 0],
  result = '{"won": false, "percent": 10, "stars": [false, false, false]}'
where revenge_of = '00000000-0000-0000-0000-0000000041b1';
select is((select was_revenge from public.defense_history('00000000-0000-0000-0000-0000000041a1')), true,
  'napastnik widzi w historii, że to był Odwet');
select is((select revenge_s from public.defense_history('00000000-0000-0000-0000-0000000041a1')), null,
  'Odwetu nie da się pomścić');
select is((select was_revenge from public.defense_history('00000000-0000-0000-0000-0000000041d1')
    where id = '00000000-0000-0000-0000-0000000041b1'), false, 'zwykły atak nie jest Odwetem');

-- ---- gracz nie woła funkcji sam ----
reset role;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000041d1", "role": "authenticated"}', true);
set local role authenticated;
select throws_ok($$select * from public.revenge_card('00000000-0000-0000-0000-0000000041d1',
    '00000000-0000-0000-0000-0000000041b4')$$, '42501', null, 'gracz nie wywoła revenge_card');
select throws_ok($$select private.revenge_target('00000000-0000-0000-0000-0000000041d1',
    '00000000-0000-0000-0000-0000000041b4')$$, '42501', null, 'gracz nie wywoła private.revenge_target');
select throws_ok($$select revenge_of from public.attacks limit 1$$, '42501', null,
  'gracz nie czyta attacks.revenge_of przez REST');

select * from finish();
rollback;
