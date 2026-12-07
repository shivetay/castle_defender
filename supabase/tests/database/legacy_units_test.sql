-- Testy jednostek dziedzictwa (#817, migracja `*_legacy_units.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: rozliczenie Sezonu 1 daje Harcownika (38) z ligą wariantu graczom z minimum udziału od Stalowej (3);
-- Kamienna i gracz bez minimum nic nie dostają; sezon bez jednostki dziedzictwa nic nie przyznaje. Gracz czyta tylko
-- swoje odblokowania, nie dopisze ani nie zmieni ich sobie, nie woła funkcji serwera. Odblokowania kasują się z kontem.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(16);

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;

-- ---- reguła sezonu ----
select results_eq($$select unit, min_league from private.season_legacy_unit(1)$$,
  $$values (38::smallint, 3::smallint)$$, 'Sezon 1: Harcownik od Stalowej');
select is((select count(*)::int from private.season_legacy_unit(2)), 0, 'Sezon 2 bez jednostki dziedzictwa (na razie)');

-- ---- Sezon 1: S (Stalowa), Z (Złota), K (Kamienna) z minimum, N (Złota bez minimum) ----
select pg_temp.as_server();
insert into public.seasons (starts_at, ends_at) values (now() - interval '20 days', now() + interval '8 days');
update public.seasons set settings = jsonb_set(settings, '{min_attacks}', '3') where number = 1;
select private.season_tick();

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000817a1'), ('00000000-0000-0000-0000-0000000817b1'),
  ('00000000-0000-0000-0000-0000000817c1'), ('00000000-0000-0000-0000-0000000817d1');
insert into public.castles (player_id, map_seed, save_version, data)
select t.id::uuid, 4242, 12, jsonb_build_object('profile', jsonb_build_object('castle_name', 'Gród', 'ruler', 'mieszko'))
from (values ('00000000-0000-0000-0000-0000000817a1'), ('00000000-0000-0000-0000-0000000817b1'),
  ('00000000-0000-0000-0000-0000000817c1'), ('00000000-0000-0000-0000-0000000817d1')) as t(id);

insert into public.attacks (attacker_id, defender_id, battle_seed, status, result, started_at, finished_at, verification,
  outcome_applied_at)
select v.att::uuid, v.def::uuid, 1, 'finished', '{"won": true}',
  now() - make_interval(days => v.d), now() - make_interval(days => v.d), 'verified', now() - make_interval(days => v.d)
from (values
  ('00000000-0000-0000-0000-0000000817a1', '00000000-0000-0000-0000-0000000817c1', 2),
  ('00000000-0000-0000-0000-0000000817a1', '00000000-0000-0000-0000-0000000817c1', 3),
  ('00000000-0000-0000-0000-0000000817a1', '00000000-0000-0000-0000-0000000817c1', 4),
  ('00000000-0000-0000-0000-0000000817b1', '00000000-0000-0000-0000-0000000817c1', 2),
  ('00000000-0000-0000-0000-0000000817b1', '00000000-0000-0000-0000-0000000817c1', 3),
  ('00000000-0000-0000-0000-0000000817b1', '00000000-0000-0000-0000-0000000817c1', 4),
  ('00000000-0000-0000-0000-0000000817c1', '00000000-0000-0000-0000-0000000817a1', 2),
  ('00000000-0000-0000-0000-0000000817c1', '00000000-0000-0000-0000-0000000817a1', 3),
  ('00000000-0000-0000-0000-0000000817c1', '00000000-0000-0000-0000-0000000817a1', 4),
  ('00000000-0000-0000-0000-0000000817d1', '00000000-0000-0000-0000-0000000817a1', 5)
) as v(att, def, d);
-- league_min [900, 1050, 1150, 1250, 1400]: 1200 Stalowa (3), 1300 Złota (4), 1000 Kamienna (1)
update public.players set attack_rating = 1200, attack_games = 3, defense_games = 3
  where id = '00000000-0000-0000-0000-0000000817a1';
update public.players set attack_rating = 1300, attack_games = 3
  where id = '00000000-0000-0000-0000-0000000817b1';
update public.players set attack_rating = 1000, attack_games = 3, defense_games = 6
  where id = '00000000-0000-0000-0000-0000000817c1';
update public.players set attack_rating = 1300, attack_games = 1
  where id = '00000000-0000-0000-0000-0000000817d1';

update public.seasons set ends_at = now() where number = 1;
select private.season_tick();

-- ---- przyznanie ----
select results_eq($$select season, unit, league from public.player_rewards
    where player_id = '00000000-0000-0000-0000-0000000817a1' and kind = 'legacy_unit'$$,
  $$values (1, 38::smallint, 3::smallint)$$, 'Stalowa z minimum: Harcownik w wariancie Stalowej');
select results_eq($$select season, unit, league from public.player_rewards
    where player_id = '00000000-0000-0000-0000-0000000817b1' and kind = 'legacy_unit'$$,
  $$values (1, 38::smallint, 4::smallint)$$, 'Złota z minimum: Harcownik w wariancie Złotej');
select is((select count(*)::int from public.player_rewards
    where player_id = '00000000-0000-0000-0000-0000000817c1' and kind = 'legacy_unit'), 0,
  'Kamienna bez Harcownika');
select is((select count(*)::int from public.player_rewards
    where player_id = '00000000-0000-0000-0000-0000000817d1' and kind = 'legacy_unit'), 0,
  'bez minimum udziału bez Harcownika');
select is((select count(*)::int from public.player_rewards
    where player_id = '00000000-0000-0000-0000-0000000817c1' and kind = 'crest'), 1,
  'Kamienna z minimum dostaje resztę nagród jak dotąd');

-- ---- zasady tabeli ----
select throws_ok($$insert into public.player_rewards (player_id, season, kind, league)
    values ('00000000-0000-0000-0000-0000000817c1', 1, 'legacy_unit', 3)$$, '23514', null,
  'odblokowanie bez jednostki odrzucone');
select throws_ok($$insert into public.player_rewards (player_id, season, kind, league, unit)
    values ('00000000-0000-0000-0000-0000000817c1', 1, 'title', 4, 38)$$, '23514', null,
  'jednostka tylko przy legacy_unit');

-- ---- gracz ----
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000000817a1');
select is((select count(*)::int from public.player_rewards where kind = 'legacy_unit'), 1,
  'gracz widzi tylko swoje odblokowanie');
select throws_ok($$insert into public.player_rewards (player_id, season, kind, league, unit)
    values ('00000000-0000-0000-0000-0000000817a1', 1, 'legacy_unit', 5, 38)$$, '42501', null,
  'gracz nie dopisze sobie jednostki dziedzictwa');
select throws_ok($$update public.player_rewards set league = 5
    where player_id = '00000000-0000-0000-0000-0000000817a1' and kind = 'legacy_unit'$$, '42501', null,
  'gracz nie podniesie sobie wariantu');
select throws_ok($$select * from private.season_legacy_unit(1)$$, '42501', null,
  'gracz nie woła private.season_legacy_unit');
reset role;
set local role anon;
select throws_ok($$select count(*) from public.player_rewards$$, '42501', null, 'anon nie czyta odblokowań');
reset role;
select ok(not has_function_privilege('authenticated', 'private.grant_season_rewards(integer)', 'execute')
    and not has_function_privilege('anon', 'private.grant_season_rewards(integer)', 'execute'),
  'gracz i anon bez EXECUTE na private.grant_season_rewards');

-- ---- usunięcie konta ----
select pg_temp.as_server();
delete from auth.users where id = '00000000-0000-0000-0000-0000000817a1';
select is((select count(*)::int from public.player_rewards where player_id = '00000000-0000-0000-0000-0000000817a1'), 0,
  'odblokowania kasują się z kontem');

select * from finish();
rollback;
