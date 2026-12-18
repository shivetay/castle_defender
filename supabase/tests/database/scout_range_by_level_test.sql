-- Testy zasięgu zwiadu z poziomu budynku i jednego budynku zwiadu na zamek (#392), uruchamiane przez `supabase test db`.
-- Kryteria: +1% zamku za poziom ponad pierwszy z zapisu na serwerze, razem najwyżej 80%; drugiej Stanicy zwiadu (22) ani
-- Wieży ogniowej (31) gracz nie zapisze; nadmiarowe znikają, a pełny koszt wraca w poczcie.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(29);

-- ---- limit ----
select is(private.building_count_limit(22, 1, '{}'), 1::bigint, 'Stanica zwiadu: jedna w epoce I');
select is(private.building_count_limit(31, 25, '{}'), 1::bigint, 'Wieża ogniowa: jedna w epoce V');
select is(private.building_count_limit(3, 25, '{}'), null::bigint, 'baszta dalej bez limitu');
create function pg_temp.grid(p_kind integer, p_n integer) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 2, 2]]'::jsonb
    || coalesce((select jsonb_agg(jsonb_build_array(10 + i, p_kind, 0, i * 3, 0, 2, 2)) from generate_series(1, p_n) i), '[]'::jsonb)))
$$;
select ok(not private.building_limit_problem(pg_temp.grid(22, 0), pg_temp.grid(22, 1), '{}'), 'pierwsza Stanica przechodzi');
select ok(private.building_limit_problem(pg_temp.grid(22, 1), pg_temp.grid(22, 2), '{}'), 'druga Stanica odrzucona');
select ok(private.building_limit_problem(pg_temp.grid(31, 1), pg_temp.grid(31, 2), '{}'), 'druga Wieża ogniowa odrzucona');
select ok(private.building_limit_problem(pg_temp.grid(31, 0), pg_temp.grid(31, 2), '{}'), 'dwie Wieże naraz odrzucone');
select ok(not private.building_limit_problem(pg_temp.grid(3, 1), pg_temp.grid(3, 9), '{}'), 'baszty bez limitu');

-- ---- dane: Z = 92a1 (poziom 6), M = 92a2 (poziom 25 i S3), C = 92c1 (cel), X = 92b1 (nadmiar), Y = 92b2 (duży zwrot),
-- N = 92b3 (bez nadmiaru) ----
create temp table ids (id uuid primary key) on commit drop;
insert into ids select ('00000000-0000-0000-0000-00000000' || k)::uuid
from unnest(array['92a1', '92a2', '92c1', '92b1', '92b2', '92b3']) as k;
insert into auth.users (id) select id from ids;
create function pg_temp.castle(p_buildings jsonb, p_done jsonb, p_orders jsonb, p_train jsonb) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings', p_buildings),
    'queue', jsonb_build_object('orders', p_orders),
    'research', jsonb_build_object('done', p_done),
    'recruitment', jsonb_build_object('squads', '[[1, 5, 2]]'::jsonb, 'orders', p_train),
    'economy', jsonb_build_object('amounts', '[100, 100, 100, 50]'::jsonb))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb, jsonb, jsonb) to authenticated;

-- zamki wpisane wprost (bez wyzwalaczy): stan sprzed limitu nie przeszedłby już zapisu
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, revision, updated_at, data)
select v.id::uuid, 92, 12, 7, now() - interval '3 hours', pg_temp.castle(v.b::jsonb, v.done::jsonb, v.o::jsonb, v.t::jsonb)
from (values
  ('00000000-0000-0000-0000-0000000092a1', '[[1, 5, 1, 30, 30, 2, 2], [2, 22, 6, 34, 30, 2, 2]]', '["S1"]', '[]', '[]'),
  ('00000000-0000-0000-0000-0000000092a2', '[[1, 5, 1, 30, 30, 2, 2], [2, 22, 25, 34, 30, 2, 2]]', '["S1", "S3"]', '[]', '[]'),
  ('00000000-0000-0000-0000-0000000092c1', '[[1, 5, 1, 30, 30, 2, 2], [2, 4, 1, 10, 10, 2, 2]]', '[]', '[]', '[]'),
  -- Stanice 2 (poziom 3), 3 (poziom 5, zostaje) i 4 (plac budowy), Wieże 5 (zostaje) i 6
  ('00000000-0000-0000-0000-0000000092b1', '[[1, 5, 1, 30, 30, 2, 2], [2, 22, 3, 34, 30, 2, 2], [3, 22, 5, 38, 30, 2, 2],
      [4, 22, 0, 42, 30, 2, 2], [5, 31, 1, 46, 30, 1, 1], [6, 31, 1, 48, 30, 1, 1], [7, 4, 1, 10, 10, 2, 2]]', '["S1", "S2"]',
    '[{"building_id": 4, "level": 1, "start_ms": 1}, {"building_id": 7, "level": 2, "start_ms": -1}]',
    '[{"unit": 5, "building_id": 2, "squad_id": 1, "duration_ms": 1000, "start_ms": 5},
      {"unit": 5, "building_id": 3, "squad_id": 1, "duration_ms": 1000, "start_ms": 9}]'),
  ('00000000-0000-0000-0000-0000000092b2', '[[1, 5, 6, 30, 30, 2, 2], [2, 22, 10, 34, 30, 2, 2], [3, 22, 10, 38, 30, 2, 2]]',
    '["S1"]', '[]', '[]'),
  ('00000000-0000-0000-0000-0000000092b3', '[[1, 5, 1, 30, 30, 2, 2], [2, 22, 1, 34, 30, 2, 2], [3, 31, 1, 46, 30, 1, 1]]',
    '["S1", "S2"]', '[]', '[]')) as v(id, b, done, o, t);
set local session_replication_role = origin;
update public.players set age = 0, attack_rating = 92000, defense_rating = 92000 where id in (select id from ids);

-- ---- zasięg ----
set local role service_role;
select lives_ok($$select * from public.begin_scout('00000000-0000-0000-0000-0000000092a1',
  '00000000-0000-0000-0000-0000000092c1', 0::smallint, 0)$$, 'zwiad z budynku poziomu 6');
select lives_ok($$select * from public.begin_scout('00000000-0000-0000-0000-0000000092a2',
  '00000000-0000-0000-0000-0000000092c1', 2::smallint, 0)$$, 'zwiad z budynku poziomu 25');
reset role;
-- 20 (krótki) + 5 (drugi zwiadowca) + 5 (poziom 6)
select is((select percent::integer from private.scout_missions where attacker_id = '00000000-0000-0000-0000-0000000092a1'), 30,
  'poziom 6: +5%');
-- 50 + 5 + 10 (S3) + 24 = 89
select is((select percent::integer from private.scout_missions where attacker_id = '00000000-0000-0000-0000-0000000092a2'), 80,
  'razem najwyżej 80%');

-- ---- rozbiórka nadmiarowych i zwrot ----
set local session_replication_role = replica;
select ok(private.remove_extra_scout_buildings() >= 2, 'zamki X i Y zmienione');
set local session_replication_role = origin;
create temp view x as select * from public.castles where player_id = '00000000-0000-0000-0000-0000000092b1';
select is((select jsonb_agg(b -> 0 order by (b ->> 0)::integer) from x, jsonb_array_elements(data -> 'grid' -> 'buildings') b),
  '[1, 3, 5, 7]'::jsonb, 'zostaje Stanica o najwyższym poziomie, jedna Wieża i reszta zamku');
select is((select data -> 'queue' -> 'orders' from x), '[{"building_id": 7, "level": 2, "start_ms": -1}]'::jsonb,
  'zlecenie budowy nadmiarowej zniknęło');
select is((select data -> 'recruitment' -> 'orders' from x),
  '[{"unit": 5, "building_id": 3, "squad_id": 1, "duration_ms": 1000, "start_ms": 9},
    {"unit": 5, "building_id": 3, "squad_id": 1, "duration_ms": 1000, "start_ms": -1}]'::jsonb,
  'szkolenie przeszło na koniec kolejki Stanicy, która zostaje');
select is((select revision::integer from x), 8, 'nowa rewizja: telefon pobierze zamek');
select ok((select updated_at from x) = now() - interval '3 hours', 'czas zapisu bez zmian: produkcja liczy się dalej');
-- Stanica 2: (100 + 150 + 250)% z 120/20/40/10; plac 4: 120/20/40/10; Wieża 6: 100/20/30/0
select is((select array_agg(reward) from public.mail_messages where recipient_id = '00000000-0000-0000-0000-0000000092b1'),
  array[array[820, 140, 270, 60]], 'jeden list z pełnym kosztem');
select ok((select title_en is not null and body_en is not null and expires_at > now() + interval '364 days'
  from public.mail_messages where recipient_id = '00000000-0000-0000-0000-0000000092b1'), 'list po angielsku i ważny rok');
-- poziomy 1..10 to 9450% z 120/20/40/10
select is((select count(*)::integer from public.mail_messages where recipient_id = '00000000-0000-0000-0000-0000000092b2'), 3,
  'duży zwrot w trzech listach');
select is((select array[sum(reward[1]), sum(reward[2]), sum(reward[3]), sum(reward[4])]::integer[] from public.mail_messages
  where recipient_id = '00000000-0000-0000-0000-0000000092b2'), array[11340, 1890, 3780, 945], 'suma listów to pełny koszt');
select is((select revision::integer from public.castles where player_id = '00000000-0000-0000-0000-0000000092b3'), 7,
  'zamek bez nadmiaru bez zmian');
select is((select count(*)::integer from public.mail_messages where recipient_id = '00000000-0000-0000-0000-0000000092b3'), 0,
  'i bez listu');
set local session_replication_role = replica;
select is(private.remove_extra_scout_buildings(), 0, 'drugie wołanie nic nie zmienia');
set local session_replication_role = origin;
select is((select count(*)::integer from pg_trigger t where t.tgrelid = 'public.castles'::regclass and not t.tgisinternal
  and t.tgenabled = 'D'), 0, 'migracja włączyła z powrotem wszystkie wyzwalacze zamku');

-- ---- zapis gracza ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000092b3", "role": "authenticated"}', true);
select throws_ok($$update public.castles set data = jsonb_set(data, '{grid,buildings}',
    (data -> 'grid' -> 'buildings') || '[[9, 22, 0, 10, 20, 2, 2]]'::jsonb)
  where player_id = '00000000-0000-0000-0000-0000000092b3'$$, 'PT422', 'building_limit', 'gracz nie zapisze drugiej Stanicy');
select throws_ok('select private.remove_extra_scout_buildings()', '42501', null, 'gracz nie woła rozbiórki');
select throws_ok($$select private.building_limit_problem('{}', '{}', '{}')$$, '42501', null, 'gracz nie woła sprawdzenia limitu');

select * from finish();
rollback;
