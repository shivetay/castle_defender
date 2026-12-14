-- Testy nagród za ligę (#641, ADR 0108), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: rozliczenie sezonu daje herb i odznakę ligi każdemu z minimum udziału, tytuł od Złotej, „Pionier”
-- w Sezonie 1 i top 10 PvE epoki bez wymogu PvP; bez minimum udziału nic. Pokaz (`showcase`): herb, odznaka
-- i proporzec z ostatniego sezonu z minimum udziału, tytuł tylko do rozliczenia następnego sezonu; pole jest
-- w rankingu, karcie celu i historii obron. Gracz czyta tylko swoje nagrody, nie zapisze ich, nie woła funkcji
-- z private; anon nic. Nagrody kasują się z kontem.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(29);

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;

-- ---- Sezon 1: trwa, gracze z zamkami z tego sezonu ----
select pg_temp.as_server();
insert into public.seasons (starts_at, ends_at) values (now() - interval '20 days', now() + interval '8 days');
update public.seasons set settings = jsonb_set(settings, '{min_attacks}', '3') where number = 1;
select private.season_tick();

-- A = a1 (Złota, minimum), B = b1 (Kamienna, minimum), C = c1 (bez minimum), D = d1 (tylko PvE)
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000641a1'), ('00000000-0000-0000-0000-0000000641b1'),
  ('00000000-0000-0000-0000-0000000641c1'), ('00000000-0000-0000-0000-0000000641d1');
insert into public.castles (player_id, map_seed, save_version, data)
select t.id::uuid, 4242, 12, jsonb_build_object('profile', jsonb_build_object('castle_name', 'Gród', 'ruler', 'mieszko'))
from (values ('00000000-0000-0000-0000-0000000641a1'), ('00000000-0000-0000-0000-0000000641b1'),
  ('00000000-0000-0000-0000-0000000641c1'), ('00000000-0000-0000-0000-0000000641d1')) as t(id);

-- A: 3 ataki na B, B: 3 ataki na A (minimum i aktywność), C: 1 atak na A
insert into public.attacks (attacker_id, defender_id, battle_seed, status, result, started_at, finished_at, verification,
  outcome_applied_at)
select v.att::uuid, v.def::uuid, 1, 'finished', '{"won": true}',
  now() - make_interval(days => v.d), now() - make_interval(days => v.d), 'verified', now() - make_interval(days => v.d)
from (values
  ('00000000-0000-0000-0000-0000000641a1', '00000000-0000-0000-0000-0000000641b1', 2),
  ('00000000-0000-0000-0000-0000000641a1', '00000000-0000-0000-0000-0000000641b1', 3),
  ('00000000-0000-0000-0000-0000000641a1', '00000000-0000-0000-0000-0000000641b1', 4),
  ('00000000-0000-0000-0000-0000000641b1', '00000000-0000-0000-0000-0000000641a1', 2),
  ('00000000-0000-0000-0000-0000000641b1', '00000000-0000-0000-0000-0000000641a1', 3),
  ('00000000-0000-0000-0000-0000000641b1', '00000000-0000-0000-0000-0000000641a1', 4),
  ('00000000-0000-0000-0000-0000000641c1', '00000000-0000-0000-0000-0000000641a1', 5)
) as v(att, def, d);
update public.players set attack_rating = 1300, attack_games = 3, defense_games = 4
  where id = '00000000-0000-0000-0000-0000000641a1';
update public.players set attack_rating = 1000, attack_games = 3, defense_games = 3
  where id = '00000000-0000-0000-0000-0000000641b1';
update public.players set attack_rating = 1000, attack_games = 1
  where id = '00000000-0000-0000-0000-0000000641c1';
update public.players set pve_points = 120, pve_wins = 2 where id = '00000000-0000-0000-0000-0000000641d1';

-- ---- rozliczenie ----
update public.seasons set ends_at = now() where number = 1;
select private.season_tick();
select is((select status from public.seasons where number = 1), 'settled', 'Sezon 1 rozliczony');

select results_eq($$select kind, league from public.player_rewards
    where player_id = '00000000-0000-0000-0000-0000000641a1' order by kind$$,
  $$values ('crest'::text, 4::smallint), ('league_badge', 4::smallint), ('legacy_unit', 4::smallint), ('pioneer', null),
    ('title', 4::smallint), ('trophy', 4::smallint)$$,
  'Złota z minimum: herb, odznaka, Harcownik (#817), Pionier, tytuł i trofeum');
select results_eq($$select kind, league from public.player_rewards
    where player_id = '00000000-0000-0000-0000-0000000641b1' order by kind$$,
  $$values ('crest'::text, 1::smallint), ('league_badge', 1::smallint), ('pioneer', null), ('trophy', 1::smallint)$$,
  'Kamienna z minimum: herb, odznaka, Pionier i trofeum, bez tytułu');
select is((select count(*)::int from public.player_rewards where player_id = '00000000-0000-0000-0000-0000000641c1'), 0,
  'bez minimum udziału nic');
select results_eq($$select kind, age from public.player_rewards where player_id = '00000000-0000-0000-0000-0000000641d1'$$,
  $$values ('pve_top10'::text, 0::smallint)$$, 'top 10 PvE epoki bez wymogu PvP');
select ok(not exists (select 1 from public.player_rewards where kind = 'pve_top10'
    and player_id <> '00000000-0000-0000-0000-0000000641d1'), 'top 10 PvE tylko z punktami PvE');

-- ---- pokaz ----
-- po miękkim resecie A ma 1090 Elo ataku; jedna bitwa w przerwie, żeby był w rankingu
update public.players set attack_games = 1 where id = '00000000-0000-0000-0000-0000000641a1';
set local role service_role;
select is(private.player_showcase('00000000-0000-0000-0000-0000000641a1'),
  '{"crest_season": 1, "crest_league": 4, "badge_league": 4, "pennant_league": 4, "title_league": 4,
    "legacy": {"38": 4}, "portrait_set": 4}'::jsonb,
  'pokaz Złotej: herb, odznaka, proporzec, tytuł, Harcownik (#832) i zestaw portretu (#60)');
select is(private.player_showcase('00000000-0000-0000-0000-0000000641b1'),
  '{"crest_season": 1, "crest_league": 1, "badge_league": 1, "pennant_league": 1, "portrait_set": 1}'::jsonb,
  'pokaz Kamiennej bez tytułu');
select is(private.player_showcase('00000000-0000-0000-0000-0000000641c1'), '{}'::jsonb, 'bez nagród pusty pokaz');

select is((select showcase from public.pvp_ranking('00000000-0000-0000-0000-0000000641b1', 'attack')
    where points = 1090),
  private.player_showcase('00000000-0000-0000-0000-0000000641a1'), 'ranking PvP ma pokaz gracza');
select is((select showcase from public.pve_ranking('00000000-0000-0000-0000-0000000641d1') where is_me), '{}'::jsonb,
  'ranking PvE ma pokaz gracza');
select is((select showcase from private.target_card('00000000-0000-0000-0000-0000000641a1')),
  private.player_showcase('00000000-0000-0000-0000-0000000641a1'), 'karta celu ma pokaz (proporzec na Dworze)');
select is((select showcase from public.defense_history('00000000-0000-0000-0000-0000000641b1') limit 1),
  private.player_showcase('00000000-0000-0000-0000-0000000641a1'), 'historia obron ma pokaz napastnika');

-- ---- uprawnienia ----
reset role;
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000000641a1');
select is(public.my_showcase(), '{"crest_season": 1, "crest_league": 4, "badge_league": 4, "pennant_league": 4,
  "title_league": 4, "legacy": {"38": 4}, "portrait_set": 4}'::jsonb, 'my_showcase: własny pokaz z tokenu');
select is((select count(*)::int from public.player_rewards), 6, 'gracz czyta tylko swoje nagrody');
select throws_ok($$insert into public.player_rewards (player_id, season, kind, league)
    values ('00000000-0000-0000-0000-0000000641a1', 1, 'crest', 5)$$, '42501', null, 'gracz nie dopisze nagrody');
select throws_ok($$update public.player_rewards set league = 5 where player_id = '00000000-0000-0000-0000-0000000641a1'$$,
  '42501', null, 'gracz nie zmieni ligi nagrody');
select throws_ok($$delete from public.player_rewards where player_id = '00000000-0000-0000-0000-0000000641a1'$$,
  '42501', null, 'gracz nie skasuje nagrody');
select throws_ok($$select private.grant_season_rewards(1)$$, '42501', null, 'gracz nie przyzna sobie nagród');
select throws_ok($$select private.player_showcase('00000000-0000-0000-0000-0000000641b1')$$, '42501', null,
  'gracz nie czyta cudzego pokazu z private');
select pg_temp.as_player('00000000-0000-0000-0000-0000000641b1');
select is(public.my_showcase(), '{"crest_season": 1, "crest_league": 1, "badge_league": 1, "pennant_league": 1,
  "portrait_set": 1}'::jsonb,
  'my_showcase daje to samo co private.player_showcase');
select pg_temp.as_player('00000000-0000-0000-0000-0000000641c1');
select is(public.my_showcase(), '{}'::jsonb, 'bez nagród my_showcase pusty');
select ok(not (select prosecdef from pg_proc where oid = 'public.my_showcase()'::regprocedure),
  'my_showcase bez SECURITY DEFINER');
reset role;
set local role anon;
select throws_ok($$select * from public.player_rewards$$, '42501', null, 'anon nie czyta nagród');
select throws_ok($$select public.my_showcase()$$, '42501', null, 'anon nie woła my_showcase');

-- ---- Sezon 2 bez minimum udziału: herb zostaje z Sezonu 1, tytuł wygasa ----
reset role;
select pg_temp.as_server();
insert into public.seasons (starts_at, ends_at) values (now() - interval '1 day 1 minute', now());
select private.season_tick();
select is((select status from public.seasons where number = 2), 'settled', 'Sezon 2 rozliczony');
select is(private.player_showcase('00000000-0000-0000-0000-0000000641a1'),
  '{"crest_season": 1, "crest_league": 4, "badge_league": 4, "pennant_league": 4, "legacy": {"38": 4},
    "portrait_set": 4}'::jsonb,
  'po kolejnym rozliczeniu tytuł wygasa, herb zostaje');
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000000641a1');
select is(public.my_showcase(), '{"crest_season": 1, "crest_league": 4, "badge_league": 4, "pennant_league": 4,
  "legacy": {"38": 4}, "portrait_set": 4}'::jsonb, 'my_showcase: tytuł wygasa tak samo');
reset role;
select pg_temp.as_server();

-- ---- usunięcie konta ----
delete from auth.users where id = '00000000-0000-0000-0000-0000000641a1';
select is((select count(*)::int from public.player_rewards where player_id = '00000000-0000-0000-0000-0000000641a1'), 0,
  'nagrody kasują się z kontem');

select * from finish();
rollback;
