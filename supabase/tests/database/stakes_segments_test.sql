-- Testy odcinków Zasieków (ADR 0193, migracja `*_stakes_segments.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: każda kratka odcinka płaci od poziomu 6 (docs/LEKCJE.md, L22), 2 i 3 kratki to dopłata 1 i 3 zł, zlecenie
-- w toku trwa czas ×3, mieszany odcinek się nie liczy, uczciwy zapis przechodzi, a zapis z kosztem jednej kratki albo
-- bez dopłaty jest odrzucony. Te same liczby liczy `tests/test_stakes.gd`. Gracz nie woła funkcji serwera.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(13);

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000193a1');
update public.players set attack_rating = 19310, defense_rating = 19310, age = 0 where id = '00000000-0000-0000-0000-0000000193a1';

-- Zamek jak w `wall_segments_test.sql` (Dwór 1, donżon, Chata drwala 1, Koszary 1) z budynkami `p_more`,
-- zapasami `p_amounts` i kolejką `p_queue`.
create function pg_temp.castle(p_amounts jsonb, p_more jsonb default '[]', p_queue jsonb default '[]') returns jsonb
language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings',
      '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2], [3, 4, 1, 10, 10, 2, 2], [4, 18, 1, 50, 50, 3, 3]]'::jsonb
        || p_more),
    'economy', jsonb_build_object('amounts', p_amounts),
    'queue', jsonb_build_object('orders', p_queue),
    'research', jsonb_build_object('done', '[]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb, jsonb) to authenticated;

create function pg_temp.push(p_castle jsonb) returns void language sql as $$
  update public.castles set data = p_castle where player_id = '00000000-0000-0000-0000-0000000193a1'
$$;
grant execute on function pg_temp.push(jsonb) to authenticated;

create function pg_temp.as_a() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000193a1", "role": "authenticated"}', true)
$$;

-- Zamek epoki III z Magazynem, O4, zapasami `p_amounts` i odcinkiem Zasieków z `p_n` kratek w kolejce (0: bez odcinka).
create function pg_temp.stakes(p_amounts jsonb, p_n integer) returns jsonb language sql as $$
  select jsonb_set(jsonb_set(pg_temp.castle(p_amounts, '[[5, 25, 1, 20, 50, 2, 2]]'::jsonb ||
      coalesce((select jsonb_agg(jsonb_build_array(9 + i, 48, 0, 19 + i, 20, 1, 1)) from generate_series(1, p_n) i), '[]'::jsonb),
      case when p_n = 0 then '[]'::jsonb else jsonb_build_array(jsonb_build_object('building_id', 10, 'kind', 48,
        'level', 6, 'start_ms', 0,
        'extra_ids', coalesce((select jsonb_agg(9 + i) from generate_series(2, p_n) i), '[]'::jsonb))) end),
    '{grid,buildings,0,2}', '15'), '{research,done}',
    '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "G22", "G23", "A48", "A8", "O2", "O3", "O4", "O6", "O10", "G30", "G31"]')
$$;
grant execute on function pg_temp.stakes(jsonb, integer) to authenticated;

-- ---- funkcje ----
select is((select array[cardinality(s.extra_ids), s.gold] from private.segment_orders(pg_temp.stakes('[0, 0, 0, 0]', 3)) s),
  '{2, 3}'::bigint[], 'odcinek 3 kratek i 3 zł');
select is((select f.spend from private.build_flow(pg_temp.stakes('[0, 0, 0, 0]', 0), pg_temp.stakes('[0, 0, 0, 0]', 1)) f),
  '{170, 0, 85, 0}'::bigint[], 'jedna kratka: II.1 bez dopłaty');
select is((select f.spend from private.build_flow(pg_temp.stakes('[0, 0, 0, 0]', 0), pg_temp.stakes('[0, 0, 0, 0]', 3)) f),
  '{510, 0, 255, 3}'::bigint[], 'odcinek 3 kratek: II.1 ×3 i 3 zł');
select is(private.queue_head_ms(pg_temp.stakes('[0, 0, 0, 0]', 3)), 3300000::bigint, 'zlecenie w toku: 1100 s × 3 kratki');
select is((select s.extra_ids from private.segment_orders(pg_temp.castle('[0, 0, 0, 0]',
    '[[10, 48, 0, 20, 20, 1, 1], [11, 26, 0, 21, 20, 1, 1], [12, 39, 0, 22, 20, 1, 1]]'::jsonb,
    '[{"building_id": 10, "extra_ids": [11, 12], "level": 6}]'::jsonb)) s), '{}'::bigint[],
  'mieszany odcinek: fosy przy Zasiekach się nie liczą');

-- ---- zapis gracza ----
-- stan początkowy bez wyzwalaczy i z czystym kredytem
set local session_replication_role = replica;
delete from public.castles where player_id = '00000000-0000-0000-0000-0000000193a1';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000193a1', 1931, 12, pg_temp.stakes('[1400, 1400, 1400, 50]', 0));
set local session_replication_role = origin;
set local role authenticated;
select pg_temp.as_a();
select throws_ok($$select pg_temp.push(pg_temp.stakes('[1230, 1400, 1315, 47]', 3))$$, 'PT422', 'economy_too_fast',
  'odcinek 3 kratek z kosztem jednej odrzucony');
select throws_ok($$select pg_temp.push(pg_temp.stakes('[890, 1400, 1145, 50]', 3))$$, 'PT422', 'economy_too_fast',
  'odcinek bez dopłaty w złocie odrzucony');
select lives_ok($$select pg_temp.push(pg_temp.stakes('[890, 1400, 1145, 47]', 3))$$, 'uczciwy odcinek 3 kratek przechodzi');
select lives_ok($$select pg_temp.push(pg_temp.stakes('[890, 1400, 1145, 47]', 3))$$, 'kolejny zapis z odcinkiem w kolejce też');
select lives_ok($$select pg_temp.push(pg_temp.stakes('[1400, 1400, 1400, 50]', 0))$$, 'anulowanie: pełny zwrot ze złotem');
select lives_ok($$select pg_temp.push(pg_temp.stakes('[1230, 1400, 1315, 50]', 1))$$,
  'starszy klient: jedna kratka bez dopłaty przechodzi');
select throws_ok($$select * from private.segment_orders('{}')$$, '42501', null, 'gracz nie wywoła segment_orders');
select throws_ok($$select * from private.build_paid('{}')$$, '42501', null, 'gracz nie wywoła build_paid');
reset role;

select * from finish();
rollback;
