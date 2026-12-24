-- Testy trofeum sezonu (#822, migracja `*_season_trophies.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: rozliczenie sezonu daje trofeum (z ligą) każdemu z minimum udziału, bez minimum nic. Trofeum na zamku
-- (TROPHY = 50, `[id, 50, 1, x, y, 1, 1, sezon, liga]`) nic nie kosztuje, buduje się od razu i nie wymaga technologii.
-- Gracz stawia tylko trofeum ze swojej kolekcji (ten sam sezon i liga), najwyżej jedno na sezon; zły wpis odrzucony.
-- Gracz nie dopisze sobie trofeum do kolekcji; serwer pisze zamek bez tej reguły. Trofea kasują się z kontem.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(22);

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;

-- Zamek: Dwór 1 i donżon, plus wpisy trofeów `p_trophies` (tablica wpisów budynków).
create function pg_temp.castle(p_trophies jsonb default '[]') returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród', 'ruler', 'kasztelan'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2]]'::jsonb || p_trophies),
    'economy', jsonb_build_object('amounts', '[480, 300, 280, 50]'::jsonb),
    'research', jsonb_build_object('done', '[]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb))
$$;
grant execute on function pg_temp.castle(jsonb) to authenticated, service_role;

create function pg_temp.push(p_id uuid, p_data jsonb) returns void language sql as $$
  update public.castles set data = p_data where player_id = p_id
$$;
grant execute on function pg_temp.push(uuid, jsonb) to authenticated, service_role;

-- ---- Sezon 1: A (Złota, minimum) i B (minimum) atakują się nawzajem, C bez minimum ----
select pg_temp.as_server();
insert into public.seasons (starts_at, ends_at) values (now() - interval '20 days', now() + interval '8 days');
update public.seasons set settings = jsonb_set(settings, '{min_attacks}', '3') where number = 1;
select private.season_tick();

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000822a1'), ('00000000-0000-0000-0000-0000000822b1'),
  ('00000000-0000-0000-0000-0000000822c1');
insert into public.castles (player_id, map_seed, save_version, data)
select t.id::uuid, 4242, 12, pg_temp.castle()
from (values ('00000000-0000-0000-0000-0000000822a1'), ('00000000-0000-0000-0000-0000000822b1'),
  ('00000000-0000-0000-0000-0000000822c1')) as t(id);

insert into public.attacks (attacker_id, defender_id, battle_seed, status, result, started_at, finished_at, verification,
  outcome_applied_at)
select v.att::uuid, v.def::uuid, 1, 'finished', '{"won": true}',
  now() - make_interval(days => v.d), now() - make_interval(days => v.d), 'verified', now() - make_interval(days => v.d)
from (values
  ('00000000-0000-0000-0000-0000000822a1', '00000000-0000-0000-0000-0000000822b1', 2),
  ('00000000-0000-0000-0000-0000000822a1', '00000000-0000-0000-0000-0000000822b1', 3),
  ('00000000-0000-0000-0000-0000000822a1', '00000000-0000-0000-0000-0000000822b1', 4),
  ('00000000-0000-0000-0000-0000000822b1', '00000000-0000-0000-0000-0000000822a1', 2),
  ('00000000-0000-0000-0000-0000000822b1', '00000000-0000-0000-0000-0000000822a1', 3),
  ('00000000-0000-0000-0000-0000000822b1', '00000000-0000-0000-0000-0000000822a1', 4),
  ('00000000-0000-0000-0000-0000000822c1', '00000000-0000-0000-0000-0000000822a1', 5)
) as v(att, def, d);
update public.players set attack_rating = 1300, attack_games = 3, defense_games = 4
  where id = '00000000-0000-0000-0000-0000000822a1';
update public.players set attack_rating = 1000, attack_games = 3, defense_games = 3
  where id = '00000000-0000-0000-0000-0000000822b1';
update public.players set attack_rating = 1000, attack_games = 1
  where id = '00000000-0000-0000-0000-0000000822c1';

update public.seasons set ends_at = now() where number = 1;
select private.season_tick();

-- ---- przyznanie ----
select results_eq($$select season, league from public.player_rewards
    where player_id = '00000000-0000-0000-0000-0000000822a1' and kind = 'trophy'$$,
  $$values (1, 4::smallint)$$, 'Złota z minimum: trofeum Sezonu 1 w wariancie Złotej');
select results_eq($$select season, league from public.player_rewards
    where player_id = '00000000-0000-0000-0000-0000000822b1' and kind = 'trophy'$$,
  $$values (1, 1::smallint)$$, 'Kamienna z minimum: trofeum w wariancie Kamiennej');
select is((select count(*)::int from public.player_rewards
    where player_id = '00000000-0000-0000-0000-0000000822c1' and kind = 'trophy'), 0, 'bez minimum udziału bez trofeum');

-- ---- trofeum jako budynek ----
select is(private.castle_buildings_problem(pg_temp.castle('[[9, 50, 1, 20, 20, 1, 1, 1, 4]]')), null::text,
  'trofeum na poziomie 1 przechodzi reguły budynków');
select is(private.build_cost(50, 1), '{0, 0, 0, 0}'::bigint[], 'trofeum nic nie kosztuje');
select is(private.build_time_ms(50, 1), 0::bigint, 'trofeum stoi od razu');
select ok(not private.locked_new_building(pg_temp.castle(), pg_temp.castle('[[9, 50, 1, 20, 20, 1, 1, 1, 4]]')),
  'trofeum nie wymaga technologii');

-- trofeum bez poziomów: poziom 0 (plac budowy) i 2 to zły wpis (poziom 2 odrzuca wcześniej też building_over_manor)
select is((select array_agg(t.well_formed order by t.season) from private.castle_trophies(pg_temp.castle(
    '[[9, 50, 0, 20, 20, 1, 1, 1, 4], [10, 50, 2, 22, 20, 1, 1, 2, 4], [11, 50, 1, 24, 20, 1, 1, 3, 4]]')) t),
  array[false, false, true], 'trofeum tylko na poziomie 1');

-- ---- gracz stawia tylko trofea z kolekcji ----
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000000822a1');
select lives_ok($$select pg_temp.push('00000000-0000-0000-0000-0000000822a1',
    pg_temp.castle('[[9, 50, 1, 20, 20, 1, 1, 1, 4]]'))$$, 'trofeum z kolekcji przechodzi');
select is((select data -> 'grid' -> 'buildings' -> 2 from public.castles
    where player_id = '00000000-0000-0000-0000-0000000822a1'), '[9, 50, 1, 20, 20, 1, 1, 1, 4]'::jsonb,
  'trofeum w zapisie z sezonem i ligą');
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000000822a1',
    pg_temp.castle('[[9, 50, 1, 20, 20, 1, 1, 1, 5]]'))$$, 'PT422', 'trophy_not_owned',
  'trofeum wyższej ligi niż w kolekcji odrzucone');
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000000822a1',
    pg_temp.castle('[[9, 50, 1, 20, 20, 1, 1, 2, 4]]'))$$, 'PT422', 'trophy_not_owned',
  'trofeum nieprzyznanego sezonu odrzucone');
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000000822a1',
    pg_temp.castle('[[9, 50, 1, 20, 20, 1, 1, 1, 4], [10, 50, 1, 22, 20, 1, 1, 1, 4]]'))$$, 'PT422', 'bad_trophy',
  'dwa trofea tego samego sezonu odrzucone');
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000000822a1',
    pg_temp.castle('[[9, 50, 1, 20, 20, 2, 2, 1, 4]]'))$$, 'PT422', 'bad_trophy', 'trofeum 2×2 odrzucone');
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000000822a1',
    pg_temp.castle('[[9, 50, 1, 20, 20, 1, 1]]'))$$, 'PT422', 'bad_trophy', 'trofeum bez sezonu i ligi odrzucone');
select pg_temp.as_player('00000000-0000-0000-0000-0000000822c1');
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000000822c1',
    pg_temp.castle('[[9, 50, 1, 20, 20, 1, 1, 1, 0]]'))$$, 'PT422', 'trophy_not_owned',
  'gracz bez trofeum w kolekcji go nie postawi');
select throws_ok($$insert into public.player_rewards (player_id, season, kind, league)
    values ('00000000-0000-0000-0000-0000000822c1', 1, 'trophy', 0)$$, '42501', null,
  'gracz nie dopisze sobie trofeum do kolekcji');
select throws_ok($$select * from private.castle_trophies('{}'::jsonb)$$, '42501', null,
  'gracz nie woła private.castle_trophies');
reset role;
set local role anon;
select throws_ok($$select * from private.castle_trophies('{}'::jsonb)$$, '42501', null,
  'anon nie woła private.castle_trophies');
reset role;
-- check_castle_trophies to funkcja wyzwalacza: bez EXECUTE dla graczy
select ok(not has_function_privilege('authenticated', 'private.check_castle_trophies()', 'execute')
    and not has_function_privilege('anon', 'private.check_castle_trophies()', 'execute'),
  'gracz i anon bez EXECUTE na private.check_castle_trophies');

-- ---- serwer pisze stan zaufany ----
select pg_temp.as_server();
select lives_ok($$select pg_temp.push('00000000-0000-0000-0000-0000000822c1',
    pg_temp.castle('[[9, 50, 1, 20, 20, 1, 1, 1, 0]]'))$$, 'zapis serwera bez reguły trofeów');

-- ---- usunięcie konta ----
delete from auth.users where id = '00000000-0000-0000-0000-0000000822a1';
select is((select count(*)::int from public.player_rewards where player_id = '00000000-0000-0000-0000-0000000822a1'), 0,
  'trofea kasują się z kontem');

select * from finish();
rollback;
