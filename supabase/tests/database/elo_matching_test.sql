-- Testy doboru i startu ataku po Elo i sile zamku (#811, ADR 0095 pkt 9, ADR 0154, ADR 0181), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: `match_targets` i `begin_attack` porównują Elo ataku atakującego z Elo obrony celu; Elo obrony atakującego
-- i Elo ataku celu nic nie zmieniają. Gdy w ±100 (włącznie) jest mniej niż 3 dostępnych celów, dobór dokłada zamki
-- o najbliższej sile (ADR 0181), a start ataku przyjmuje cel spoza ±100 tylko wtedy, gdy bliższych celów jest mniej niż 3
-- (`private.match_reach`, ta sama lista co dobór); cel dalszy i cel spoza ±100 przy 3 celach w ±100 dalej odrzucony.
-- Kolumny `players.rating` już nie ma; `mail_find_players` (panel admina) zwraca Elo ligi `greatest(atak, obrona)`.
-- Klient nie zmienia Elo (`rls_test.sql`) i nie woła wspólnych funkcji doboru w `private`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(19);

-- Elo w paśmie 80 000 (bez prawdziwych graczy), bo testy biegną też na projekcie w chmurze,
-- w transakcji, która się cofa.
-- Epoka I: A = 81a1 (atak 80 000, obrona 90 000), B = 81a2 (atak i obrona 80 200), C = 81a3 (atak 80 100,
-- obrona 85 000), P = 81c1 (obrona 80 100, atak 95 000), Q = 81c2 (obrona 80 101), R = 81c3 (obrona 79 900).
-- Dla A: P +100 i R −100 w przedziale, Q +101, B +200. Dla B: Q −99 i P −100 w przedziale, R −300, A +9800.
-- Dla C: B +100, P 0 i Q +1 w przedziale (3 cele), R −200.
-- Epoka II (jak po resecie zamków w 0.16.0): Z = 81a4 (atak 81 110), T1, T2 = 81d1, 81d2 (obrona 81 000),
-- T3 = 81d3 (obrona 80 984), T4 = 81d4 (obrona 80 900): nikogo w ±100.
-- Siła: A, Z, P 1000, C 2000, Q 950, B 700, R 600; T1 990, T2 1010, T3 800, T4 400 (najbliższe Elo T nie ma znaczenia).
create temp table test_ids (id uuid primary key) on commit drop;
insert into test_ids values
  ('00000000-0000-0000-0000-0000000081a1'), ('00000000-0000-0000-0000-0000000081a2'),
  ('00000000-0000-0000-0000-0000000081a3'), ('00000000-0000-0000-0000-0000000081a4'),
  ('00000000-0000-0000-0000-0000000081c1'), ('00000000-0000-0000-0000-0000000081c2'),
  ('00000000-0000-0000-0000-0000000081c3'), ('00000000-0000-0000-0000-0000000081d1'),
  ('00000000-0000-0000-0000-0000000081d2'), ('00000000-0000-0000-0000-0000000081d3'),
  ('00000000-0000-0000-0000-0000000081d4');
insert into auth.users (id) select id from test_ids;
update public.players set age = 0, attack_rating = 80000, defense_rating = 90000
where id = '00000000-0000-0000-0000-0000000081a1';
update public.players set age = 0, attack_rating = 80200, defense_rating = 80200, nickname = 'Elo811'
where id = '00000000-0000-0000-0000-0000000081a2';
update public.players set age = 0, attack_rating = 80100, defense_rating = 85000
where id = '00000000-0000-0000-0000-0000000081a3';
update public.players set age = 0, attack_rating = 81110, defense_rating = 81110
where id = '00000000-0000-0000-0000-0000000081a4';
update public.players set age = 0, attack_rating = 95000, defense_rating = 80100
where id = '00000000-0000-0000-0000-0000000081c1';
update public.players set age = 0, attack_rating = 80000, defense_rating = 80101
where id = '00000000-0000-0000-0000-0000000081c2';
update public.players set age = 0, attack_rating = 80000, defense_rating = 79900
where id = '00000000-0000-0000-0000-0000000081c3';
update public.players set age = 0, attack_rating = 81000, defense_rating = 81000
where id in ('00000000-0000-0000-0000-0000000081d1', '00000000-0000-0000-0000-0000000081d2');
update public.players set age = 0, attack_rating = 81000, defense_rating = 80984
where id = '00000000-0000-0000-0000-0000000081d3';
update public.players set age = 0, attack_rating = 81000, defense_rating = 80900
where id = '00000000-0000-0000-0000-0000000081d4';

-- zamek jak w same_age_matching_test.sql (w limitach #249, #274)
insert into public.castles (player_id, map_seed, save_version, data)
select t.id, 8181, 8, jsonb_build_object(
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
-- epoka gracza tylko rośnie z zapisem zamku (sync_player_age), więc epokę II ustawiamy wprost
update public.players set age = 1
where id in ('00000000-0000-0000-0000-0000000081a4', '00000000-0000-0000-0000-0000000081d1',
  '00000000-0000-0000-0000-0000000081d2', '00000000-0000-0000-0000-0000000081d3',
  '00000000-0000-0000-0000-0000000081d4');

update private.castle_strength s set strength = v.strength
from (values ('a1', 1000), ('a2', 700), ('a3', 2000), ('a4', 1000), ('c1', 1000), ('c2', 950), ('c3', 600),
  ('d1', 990), ('d2', 1010), ('d3', 800), ('d4', 400)) as v(k, strength)
where s.player_id = ('00000000-0000-0000-0000-0000000081' || v.k)::uuid;

-- ---- klient nie woła wspólnych funkcji doboru ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000081a1", "role": "authenticated"}', true);
select throws_ok(
  $$select private.match_reach('00000000-0000-0000-0000-0000000081a1')$$,
  '42501', null, 'gracz nie wywoła private.match_reach');
select throws_ok(
  $$select * from private.match_candidates('00000000-0000-0000-0000-0000000081a1')$$,
  '42501', null, 'gracz nie wywoła private.match_candidates');
reset role;

set local role service_role;

-- ---- dobór: Elo ataku wobec Elo obrony celu, braki z najbliższej siły ----
select results_eq(
  $$select player_id from public.match_targets('00000000-0000-0000-0000-0000000081a1')
    where player_id::text like '00000000-0000-0000-0000-0000000081%' order by player_id$$,
  $$values ('00000000-0000-0000-0000-0000000081c1'::uuid), ('00000000-0000-0000-0000-0000000081c2'::uuid),
    ('00000000-0000-0000-0000-0000000081c3'::uuid)$$,
  'A: P (+100) i R (−100) z przedziału, trzecie miejsce dla Q (siła −50), nie B (siła −300)');
select is(
  (select player_id from public.match_targets('00000000-0000-0000-0000-0000000081a1') offset 2 limit 1),
  '00000000-0000-0000-0000-0000000081c2'::uuid,
  'cele z ±100 idą pierwsze, dobrany Q na końcu');
select results_eq(
  $$select player_id from public.match_targets('00000000-0000-0000-0000-0000000081a2')
    where player_id::text like '00000000-0000-0000-0000-0000000081%' order by player_id$$,
  $$values ('00000000-0000-0000-0000-0000000081c1'::uuid), ('00000000-0000-0000-0000-0000000081c2'::uuid),
    ('00000000-0000-0000-0000-0000000081c3'::uuid)$$,
  'B: P i Q z przedziału, potem R (siła −100); A (siła +300) dalej, choć ma Elo ataku jak cele');
select results_eq(
  $$select player_id from public.match_targets('00000000-0000-0000-0000-0000000081a3')
    where player_id::text like '00000000-0000-0000-0000-0000000081%' order by player_id$$,
  $$values ('00000000-0000-0000-0000-0000000081a2'::uuid), ('00000000-0000-0000-0000-0000000081c1'::uuid),
    ('00000000-0000-0000-0000-0000000081c2'::uuid)$$,
  'C: 3 cele w ±100, więc bez R (−200)');
select results_eq(
  $$select player_id from public.match_targets('00000000-0000-0000-0000-0000000081a4')
    where player_id::text like '00000000-0000-0000-0000-0000000081%' order by player_id$$,
  $$values ('00000000-0000-0000-0000-0000000081d1'::uuid), ('00000000-0000-0000-0000-0000000081d2'::uuid),
    ('00000000-0000-0000-0000-0000000081d3'::uuid)$$,
  'Z, nikogo w ±100: 3 o najbliższej sile (−10, +10, −200), bez T4 (−600)');
select is(
  array[private.match_reach('00000000-0000-0000-0000-0000000081a1'),
    private.match_reach('00000000-0000-0000-0000-0000000081a2'),
    private.match_reach('00000000-0000-0000-0000-0000000081a3'),
    private.match_reach('00000000-0000-0000-0000-0000000081a4')],
  array[151, 201, 100, 301],
  'zasięg: trzecia najmniejsza odległość (101 i różnica siły), nie mniej niż 100');

-- ---- start ataku: dokładnie to, co dobór może pokazać ----
select throws_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000081a1',
    '00000000-0000-0000-0000-0000000081a2', null, '[[0, 10]]', 1)$$,
  'P0001', 'target_out_of_range', 'A na B (siła −300): 3 cele bliżej, start odrzucony');
select throws_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000081a2',
    '00000000-0000-0000-0000-0000000081a1', null, '[[0, 10]]', 1)$$,
  'P0001', 'target_out_of_range', 'Elo ataku celu nie liczy się: A z obroną 90 000 poza zasięgiem B');
select throws_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000081a3',
    '00000000-0000-0000-0000-0000000081c3', null, '[[0, 10]]', 1)$$,
  'P0001', 'target_out_of_range', 'C z 3 celami w ±100 nie zaatakuje R (−200)');
select throws_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000081a4',
    '00000000-0000-0000-0000-0000000081d4', null, '[[0, 10]]', 1)$$,
  'P0001', 'target_out_of_range', 'Z nie zaatakuje czwartego najbliższego T4');
select lives_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000081a1',
    '00000000-0000-0000-0000-0000000081c2', null, '[[0, 10]]', 1)$$,
  'A na dobranego Q (siła −50): start przechodzi');
select lives_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000081a1',
    '00000000-0000-0000-0000-0000000081c1', null, '[[0, 10]]', 1)$$,
  'Elo obrony +100 (granica włącznie) przy Elo ataku celu 95 000: start przechodzi');
select lives_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000081a2',
    '00000000-0000-0000-0000-0000000081c2', null, '[[0, 10]]', 1)$$,
  'Elo obrony −99 od Elo ataku: start przechodzi');
select lives_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000081a4',
    '00000000-0000-0000-0000-0000000081d3', null, '[[0, 10]]', 1)$$,
  'Z na T3 (siła −200, trzeci najbliższy): start przechodzi');

-- ---- martwa kolumna i panel admina ----
select hasnt_column('public', 'players', 'rating', 'kolumny players.rating już nie ma');
select is(
  (select rating from public.mail_find_players('Elo811')
   where id = '00000000-0000-0000-0000-0000000081a2'),
  80200, 'poczta admina: Elo ligi gracza');
reset role;
update public.players set attack_rating = 80300 where id = '00000000-0000-0000-0000-0000000081a2';
set local role service_role;
select is(
  (select rating from public.mail_find_players('00000000-0000-0000-0000-0000000081a2')),
  80300, 'poczta admina: Elo ligi to większe z Elo ataku i obrony');

select * from finish();
rollback;
