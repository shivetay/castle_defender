-- Testy doboru i startu ataku po prawdziwym Elo (#811, ADR 0095 pkt 9), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: `match_targets` i `begin_attack` porównują Elo ataku atakującego z Elo obrony celu (±100 włącznie);
-- Elo obrony atakującego i Elo ataku celu nic nie zmieniają; kolumny `players.rating` już nie ma;
-- `mail_find_players` (panel admina) zwraca Elo ligi `greatest(atak, obrona)`. Klient nie zmienia Elo
-- (`rls_test.sql`).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(9);

-- Elo w paśmie 80 000 (bez prawdziwych graczy), bo testy biegną też na projekcie w chmurze,
-- w transakcji, która się cofa.
-- A = 81a1 (atakuje: atak 80 000, obrona 90 000), B = 81a2 (atakuje: atak 80 200),
-- P = 81c1 (obrona +100, atak 95 000), Q = 81c2 (obrona +101, atak równy A), R = 81c3 (obrona −100)
create temp table test_ids (id uuid primary key) on commit drop;
insert into test_ids values
  ('00000000-0000-0000-0000-0000000081a1'), ('00000000-0000-0000-0000-0000000081a2'),
  ('00000000-0000-0000-0000-0000000081c1'), ('00000000-0000-0000-0000-0000000081c2'),
  ('00000000-0000-0000-0000-0000000081c3');
insert into auth.users (id) select id from test_ids;
update public.players set age = 0, attack_rating = 80000, defense_rating = 90000
where id = '00000000-0000-0000-0000-0000000081a1';
update public.players set age = 0, attack_rating = 80200, defense_rating = 80200, nickname = 'Elo811'
where id = '00000000-0000-0000-0000-0000000081a2';
update public.players set age = 0, attack_rating = 95000, defense_rating = 80100
where id = '00000000-0000-0000-0000-0000000081c1';
update public.players set age = 0, attack_rating = 80000, defense_rating = 80101
where id = '00000000-0000-0000-0000-0000000081c2';
update public.players set age = 0, attack_rating = 80000, defense_rating = 79900
where id = '00000000-0000-0000-0000-0000000081c3';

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

set local role service_role;

-- ---- dobór: Elo ataku A wobec Elo obrony celu ----
select results_eq(
  $$select player_id from public.match_targets('00000000-0000-0000-0000-0000000081a1')
    where player_id::text like '00000000-0000-0000-0000-0000000081%' order by player_id$$,
  $$values ('00000000-0000-0000-0000-0000000081c1'::uuid), ('00000000-0000-0000-0000-0000000081c3'::uuid)$$,
  'A dostaje cele z Elo obrony ±100 od swojego Elo ataku (P +100, R −100), bez Q (+101)');
select results_eq(
  $$select player_id from public.match_targets('00000000-0000-0000-0000-0000000081a2')
    where player_id::text like '00000000-0000-0000-0000-0000000081%' order by player_id$$,
  $$values ('00000000-0000-0000-0000-0000000081c1'::uuid), ('00000000-0000-0000-0000-0000000081c2'::uuid)$$,
  'B (atak 80 200) dostaje P i Q; A ma Elo obrony 90 000, a R obrony −300, więc odpadają');

-- ---- start ataku: ten sam warunek ----
select throws_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000081a1',
    '00000000-0000-0000-0000-0000000081c2', null, '[[0, 10]]', 1)$$,
  'P0001', 'target_out_of_range', 'Elo obrony +101 od Elo ataku: start odrzucony');
select throws_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000081a2',
    '00000000-0000-0000-0000-0000000081a1', null, '[[0, 10]]', 1)$$,
  'P0001', 'target_out_of_range', 'Elo ataku celu nie liczy się: A z obroną 90 000 poza zakresem B');
select lives_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000081a1',
    '00000000-0000-0000-0000-0000000081c1', null, '[[0, 10]]', 1)$$,
  'Elo obrony +100 (granica włącznie) przy Elo ataku celu 95 000: start przechodzi');
select lives_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000081a2',
    '00000000-0000-0000-0000-0000000081c2', null, '[[0, 10]]', 1)$$,
  'Elo obrony −99 od Elo ataku: start przechodzi');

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
