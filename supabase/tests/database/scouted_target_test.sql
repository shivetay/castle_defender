-- Testy celu zwiadu w Wyprawie (ADR 0162), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: zwiad idzie tylko na gracza, którego start ataku teraz przyjmie (bez tarczy, bez mojego ataku w 24 h, bez
-- ataku w weryfikacji, w zasięgu Elo) albo na napastnika z otwartym Odwetem; odmowa nie zostawia misji. Ostatnio
-- zwiadowany gracz ma pierwszą kartę w match_targets do następnego zwiadu, ale tylko gdy i tak jest dostępny.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(22);

-- Elo w paśmie 97 000 (bez prawdziwych graczy), bo testy biegną też na projekcie w chmurze, w transakcji, która się
-- cofa. S = 62a1 (zwiadowca), O = 62a2 (inny atakujący); cele C1–C5 = 62c1..62c5 wolne, T = 62d1 (tarcza),
-- A = 62d2 (atak S przed 2 h), V = 62d3 (atak w weryfikacji), F = 62d4 (Elo +500, poza zasięgiem),
-- R = 62d5 (napastnik S sprzed godziny: tarcza i Elo +500, ale otwarty Odwet).
create temp table test_ids (id uuid primary key) on commit drop;
insert into test_ids select ('00000000-0000-0000-0000-00000000' || k)::uuid
from unnest(array['62a1', '62a2', '62c1', '62c2', '62c3', '62c4', '62c5', '62d1', '62d2', '62d3', '62d4', '62d5']) as k;
insert into auth.users (id) select id from test_ids;

-- zamki wpisane wprost (bez wyzwalaczy bilansu): każdy ma Stanicę zwiadu (22), S1 i 2 Tropicieli (5)
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data)
select t.id, 6262, 12, jsonb_build_object(
  'profile', jsonb_build_object('castle_name', 'Gród'),
  'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 2, 2], [2, 22, 1, 34, 30, 2, 2]]'::jsonb),
  'research', jsonb_build_object('done', '["S1"]'::jsonb),
  'recruitment', jsonb_build_object('squads', '[[1, 5, 2]]'::jsonb),
  'economy', jsonb_build_object('amounts', '[100, 100, 100, 100]'::jsonb))
from test_ids t;
set local session_replication_role = origin;
update public.players set age = 0, attack_rating = 97000, defense_rating = 97000 where id in (select id from test_ids);
update public.players set defense_rating = 97500
where id in ('00000000-0000-0000-0000-0000000062d4', '00000000-0000-0000-0000-0000000062d5');
insert into public.shields (player_id, until) values
  ('00000000-0000-0000-0000-0000000062d1', now() + interval '8 hours'),
  ('00000000-0000-0000-0000-0000000062d5', now() + interval '8 hours');
insert into public.attacks (id, attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot,
  attacker_army, status, result, loot, started_at, finished_at, verification)
select v.id::uuid, v.attacker::uuid, v.defender::uuid, 1, 1, '{}', '{}', '[[0, 10]]',
  'finished', '{"won": true, "percent": 60, "stars": [true, true, false]}', array[0, 0, 0, 0],
  now() - make_interval(hours => v.h), now() - make_interval(hours => v.h), v.verification
from (values
  ('00000000-0000-0000-0000-0000000062e1', '00000000-0000-0000-0000-0000000062a1',
    '00000000-0000-0000-0000-0000000062d2', 2, null),
  ('00000000-0000-0000-0000-0000000062e2', '00000000-0000-0000-0000-0000000062a2',
    '00000000-0000-0000-0000-0000000062d3', 2, 'pending'),
  ('00000000-0000-0000-0000-0000000062e3', '00000000-0000-0000-0000-0000000062d5',
    '00000000-0000-0000-0000-0000000062a1', 1, null)) as v(id, attacker, defender, h, verification);

-- ile z n szukań daje cel na pierwszej karcie (przy 5 dostępnych celach losowy traf 8/8 to 1 na 390 000)
create function pg_temp.first_hits(p_player uuid, p_target uuid, p_n integer) returns integer
language plpgsql as $$
declare
  v_first uuid;
  v_hits integer := 0;
begin
  for i in 1..p_n loop
    select m.player_id into v_first from public.match_targets(p_player) m limit 1;
    v_hits := v_hits + (v_first is not distinct from p_target)::integer;
  end loop;
  return v_hits;
end;
$$;
grant execute on function pg_temp.first_hits(uuid, uuid, integer) to service_role;

-- ---- klient nie woła funkcji ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000062a1", "role": "authenticated"}', true);
select throws_ok($$select private.scout_target_open('00000000-0000-0000-0000-0000000062a1',
  '00000000-0000-0000-0000-0000000062c1')$$, '42501', null, 'gracz nie wywoła private.scout_target_open');
reset role;
set local role anon;
select throws_ok($$select private.scout_target_open('00000000-0000-0000-0000-0000000062a1',
  '00000000-0000-0000-0000-0000000062c1')$$, '42501', null, 'anon nie wywoła private.scout_target_open');
reset role;

-- ---- zwiad tylko na gracza, którego można zaatakować ----
set local role service_role;
select throws_ok($$select * from public.begin_scout('00000000-0000-0000-0000-0000000062a1',
  '00000000-0000-0000-0000-0000000062d1', 0::smallint, 0)$$, 'P0001', 'target_out_of_range', 'tarcza: zwiad odrzucony');
select throws_ok($$select * from public.begin_scout('00000000-0000-0000-0000-0000000062a1',
  '00000000-0000-0000-0000-0000000062d2', 0::smallint, 0)$$, 'P0001', 'target_out_of_range',
  'mój atak w ostatnich 24 h: zwiad odrzucony');
select throws_ok($$select * from public.begin_scout('00000000-0000-0000-0000-0000000062a1',
  '00000000-0000-0000-0000-0000000062d3', 0::smallint, 0)$$, 'P0001', 'target_out_of_range',
  'atak w weryfikacji: zwiad odrzucony');
select throws_ok($$select * from public.begin_scout('00000000-0000-0000-0000-0000000062a1',
  '00000000-0000-0000-0000-0000000062d4', 0::smallint, 0)$$, 'P0001', 'target_out_of_range',
  'poza zasięgiem Elo: zwiad odrzucony');
select is(private.scout_target_open('00000000-0000-0000-0000-0000000062a2', '00000000-0000-0000-0000-0000000062d2'),
  true, 'atak innego gracza nie blokuje zwiadu');
reset role;
select is((select count(*)::integer from private.scout_missions
  where attacker_id = '00000000-0000-0000-0000-0000000062a1'), 0, 'odmowa nie zostawia misji');

-- ---- Odwet: napastnika można zwiadować mimo tarczy i Elo, ale nie wchodzi przez to do doboru ----
set local role service_role;
select lives_ok($$select * from public.begin_scout('00000000-0000-0000-0000-0000000062a1',
  '00000000-0000-0000-0000-0000000062d5', 0::smallint, 0)$$, 'otwarty Odwet: zwiad przechodzi');
select is(pg_temp.first_hits('00000000-0000-0000-0000-0000000062a1', '00000000-0000-0000-0000-0000000062d5', 2), 0,
  'zwiad nie wprowadza do doboru gracza z tarczą i spoza zasięgu Elo');
reset role;
update private.scout_missions set started_at = now() - interval '3 days', ends_at = now() - interval '2 days'
where attacker_id = '00000000-0000-0000-0000-0000000062a1';
insert into public.attacks (attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot,
  attacker_army, status, result, loot, started_at, finished_at, revenge_of)
values ('00000000-0000-0000-0000-0000000062a1', '00000000-0000-0000-0000-0000000062d5', 1, 1, '{}', '{}', '[[0, 10]]',
  'finished', '{"won": false, "percent": 0, "stars": [false, false, false]}', array[0, 0, 0, 0],
  now() - interval '30 minutes', now() - interval '20 minutes', '00000000-0000-0000-0000-0000000062e3');
set local role service_role;
select throws_ok($$select * from public.begin_scout('00000000-0000-0000-0000-0000000062a1',
  '00000000-0000-0000-0000-0000000062d5', 0::smallint, 0)$$, 'P0001', 'target_out_of_range',
  'po Odwecie zwiad na napastnika odrzucony');

-- ---- pierwsza karta: ostatnio zwiadowany ----
select lives_ok($$select * from public.begin_scout('00000000-0000-0000-0000-0000000062a1',
  '00000000-0000-0000-0000-0000000062c1', 0::smallint, 0)$$, 'zwiad na dostępnego gracza');
select is(pg_temp.first_hits('00000000-0000-0000-0000-0000000062a1', '00000000-0000-0000-0000-0000000062c1', 8), 8,
  'zwiad w drodze: zwiadowany zawsze pierwszy');
select is((select count(distinct player_id)::integer from public.match_targets('00000000-0000-0000-0000-0000000062a1')), 3,
  'dalej 3 różne cele');
select ok(pg_temp.first_hits('00000000-0000-0000-0000-0000000062a2', '00000000-0000-0000-0000-0000000062c1', 8) < 8,
  'cudzy zwiad nie zmienia doboru');
reset role;
delete from private.target_searches where player_id = '00000000-0000-0000-0000-0000000062a1';
update private.scout_missions set started_at = now() - interval '30 hours', ends_at = now() - interval '29 hours'
where attacker_id = '00000000-0000-0000-0000-0000000062a1' and defender_id = '00000000-0000-0000-0000-0000000062c1';
set local role service_role;
select is(pg_temp.first_hits('00000000-0000-0000-0000-0000000062a1', '00000000-0000-0000-0000-0000000062c1', 8), 8,
  'po 30 h dalej pierwszy');

-- ---- następny zwiad zastępuje poprzedni ----
select lives_ok($$select * from public.begin_scout('00000000-0000-0000-0000-0000000062a1',
  '00000000-0000-0000-0000-0000000062c2', 0::smallint, 0)$$, 'zwiad na drugiego gracza');
select is(pg_temp.first_hits('00000000-0000-0000-0000-0000000062a1', '00000000-0000-0000-0000-0000000062c2', 8), 8,
  'pierwszy jest tylko ostatnio zwiadowany');

-- ---- tarcza po zwiadzie: karta znika i wraca ----
reset role;
delete from private.target_searches where player_id = '00000000-0000-0000-0000-0000000062a1';
insert into public.shields (player_id, until) values ('00000000-0000-0000-0000-0000000062c2', now() + interval '8 hours');
set local role service_role;
select is((select count(*)::integer from public.match_targets('00000000-0000-0000-0000-0000000062a1')
  where player_id = '00000000-0000-0000-0000-0000000062c2'), 0, 'zwiadowany z tarczą: bez karty');
select is(private.scout_target_open('00000000-0000-0000-0000-0000000062a1', '00000000-0000-0000-0000-0000000062c2'),
  false, 'zwiadowany z tarczą: kolejny zwiad odrzucony');
reset role;
update public.shields set until = now() - interval '1 minute' where player_id = '00000000-0000-0000-0000-0000000062c2';
set local role service_role;
select is(pg_temp.first_hits('00000000-0000-0000-0000-0000000062a1', '00000000-0000-0000-0000-0000000062c2', 8), 8,
  'po tarczy wraca na pierwszą kartę');
reset role;
select is((select count(*)::integer from private.scout_missions
  where attacker_id = '00000000-0000-0000-0000-0000000062a1'), 3, 'stare raporty zostają');

select * from finish();
rollback;
