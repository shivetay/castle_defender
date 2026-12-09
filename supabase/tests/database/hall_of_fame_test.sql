-- Testy Sali chwały i nagrody top 4 na serwerze (#876, #825, migracja `*_hall_of_fame.sql`, ADR 0100, ADR 0114),
-- `supabase test db` (pgTAP).
-- Kryteria: top 4 od Złotej w Sali chwały dopiero po 48 h, razem z draftem i trofeum zwycięzcy z miejscem.
-- Admin w ciągu 48 h wyklucza gracza z top 4 (i cofa wykluczenie): miejsca się przesuwają, kolejny gracz od Złotej
-- wchodzi i dostaje list o drafcie, wykluczony nie bierze udziału w drafcie, oba kroki w `season_audit`.
-- Gracz nie wyklucza i nie pisze Sali chwały. Usunięcie konta anonimizuje wpis. Trofeum z miejscem na zamku tylko
-- z kolekcji. Rodzaj nagrody głównej z ustawień sezonu (`top_reward`).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(51);

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_admin(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated',
    'app_metadata', jsonb_build_object('role', 'admin'))::text, true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;

-- zamek z trofeami (wpisy budynku rodzaju 50)
create function pg_temp.castle(p_trophies jsonb) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród', 'ruler', 'kasztelan'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2]]'::jsonb || p_trophies),
    'economy', jsonb_build_object('amounts', '[480, 300, 280, 50]'::jsonb),
    'research', jsonb_build_object('done', '[]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb))
$$;
grant execute on function pg_temp.castle(jsonb) to authenticated, service_role;

create function pg_temp.push(p_id uuid, p_trophies jsonb) returns void language sql as $$
  update public.castles set data = pg_temp.castle(p_trophies) where player_id = p_id
$$;
grant execute on function pg_temp.push(uuid, jsonb) to authenticated, service_role;

create function pg_temp.top() returns text language sql as $$
  select string_agg(right(r.player_id::text, 2), ',' order by r.top_place)
  from public.season_results r where r.season = 1 and r.top_place is not null
$$;
grant execute on function pg_temp.top() to authenticated, service_role;

-- ---- ustawienia: rodzaj nagrody głównej ----
select is(private.season_default_settings() ->> 'top_reward', 'ruler', 'domyślna nagroda główna: władcy');
select ok(private.season_settings_ok(private.season_default_settings() - 'top_reward'),
  'ustawienia bez top_reward przechodzą (starszy panel)');
select ok(not private.season_settings_ok(private.season_default_settings() || '{"top_reward": "skin"}'),
  'nieznany rodzaj nagrody odrzucony');
select ok(not private.season_settings_ok(private.season_default_settings() || '{"top_reward": 1}'),
  'rodzaj nagrody nie tekstem odrzucony');
select ok(not private.season_settings_ok(private.season_default_settings() || '{"x": 1}'),
  'obcy klucz nadal odrzucony');

-- ---- Sezon 1 rozliczony godzinę temu, Sezon 2 trwa od doby ----
select pg_temp.as_server();
insert into public.seasons (starts_at, ends_at) values (now() - interval '50 days', now() - interval '2 hours');
update public.seasons set status = 'settled', settled_at = now() - interval '1 hour' where number = 1;
insert into public.seasons (starts_at, ends_at) values (now() - interval '1 day', now() + interval '30 days');
select private.season_tick();
select is(private.season_top_reward(1), 'ruler', 'nagroda główna z ustawień sezonu');
update public.seasons set settings = settings - 'top_reward' where number = 1;
select is(private.season_top_reward(1), 'ruler', 'bez klucza: władcy');

-- A..F: top 4 A (Złota), B (Cesarska), C, D; E w Złotej poza top 4; F w Stalowej
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000825a1'), ('00000000-0000-0000-0000-0000000825b1'),
  ('00000000-0000-0000-0000-0000000825c1'), ('00000000-0000-0000-0000-0000000825d1'),
  ('00000000-0000-0000-0000-0000000825e1'), ('00000000-0000-0000-0000-0000000825f1');
update public.players set nickname = 'Gracz ' || upper(left(right(id::text, 2), 1))
where id::text like '00000000-0000-0000-0000-0000000825%';
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000000825c1', 4242, 12, pg_temp.castle('[]'));

insert into public.season_results (season, player_id, rating, attack_rating, defense_rating, league, demoted, attacks,
  eligible, top_place)
values
  (1, '00000000-0000-0000-0000-0000000825a1', 1500, 1500, 1000, 4, false, 20, true, 1),
  (1, '00000000-0000-0000-0000-0000000825b1', 1450, 1450, 1000, 5, false, 20, true, 2),
  (1, '00000000-0000-0000-0000-0000000825c1', 1400, 1400, 1000, 4, false, 20, true, 3),
  (1, '00000000-0000-0000-0000-0000000825d1', 1350, 1350, 1000, 4, false, 20, true, 4),
  (1, '00000000-0000-0000-0000-0000000825e1', 1300, 1300, 1000, 4, false, 20, true, null),
  (1, '00000000-0000-0000-0000-0000000825f1', 1200, 1200, 1000, 3, false, 20, true, null);

-- ---- ogłoszenie draftu ----
select private.season_draft_tick();
select is((select count(*)::int from public.mail_messages where title = 'Draft władców'), 4, 'list o drafcie do top 4');
select is((select count(*)::int from public.mail_messages where title = 'Draft władców' and title_en = 'Ruler draft'
    and body_en like 'You are in the top 4 of Season %' and body like '%Kancelaria przydzieli%'), 4,
  'list o drafcie także po angielsku');

-- ---- gracz nie wyklucza ----
select pg_temp.as_player('00000000-0000-0000-0000-0000000825e1');
set local role authenticated;
select throws_ok($$ select public.admin_season_top4_exclude(1, '00000000-0000-0000-0000-0000000825a1', true) $$,
  '42501', 'forbidden', 'gracz nie wyklucza z top 4');
update public.season_results set top_excluded = true where season = 1;
select is((select count(*)::int from public.season_results where top_excluded), 0, 'gracz nie wyklucza wprost');
select throws_ok($$ update public.season_results set top_place = 1
    where player_id = '00000000-0000-0000-0000-0000000825e1' $$,
  '42501', null, 'gracz nie ustawia sobie miejsca');
reset role;

-- ---- admin wyklucza B ----
select pg_temp.as_admin('00000000-0000-0000-0000-0000000825f1');
set local role authenticated;
select throws_ok($$ update public.season_results set top_place = 1
    where season = 1 and player_id = '00000000-0000-0000-0000-0000000825e1' $$,
  '42501', null, 'admin nie ustawia miejsca wprost');
select lives_ok($$ select public.admin_season_top4_exclude(1, '00000000-0000-0000-0000-0000000825b1', true) $$,
  'admin wyklucza gracza z top 4');
reset role;
select is(pg_temp.top(), 'a1,c1,d1,e1', 'miejsca przesuwają się w górę, E wchodzi na 4.');
select is((select top_excluded from public.season_results where season = 1
    and player_id = '00000000-0000-0000-0000-0000000825b1'), true, 'B oznaczony jako wykluczony');
select is((select count(*)::int from public.mail_messages where title = 'Draft władców'
    and recipient_id = '00000000-0000-0000-0000-0000000825e1'), 1, 'E dostaje list o drafcie');
select is((select count(*)::int from public.season_audit where season = 1 and action = 'top4_exclude'
    and actor = '00000000-0000-0000-0000-0000000825f1'
    and after = jsonb_build_object('player', '00000000-0000-0000-0000-0000000825b1', 'excluded', true)), 1,
  'wykluczenie w logu audytu z adminem');
select is(public.ruler_state('00000000-0000-0000-0000-0000000825b1') ->> 'draft', null, 'wykluczony nie widzi draftu');
select throws_ok($$ select public.ruler_draft_prefs('00000000-0000-0000-0000-0000000825b1', array['wodz']) $$,
  'P0001', 'not_in_draft', 'wykluczony nie ustawia kolejności');
select is(public.ruler_draft_prefs('00000000-0000-0000-0000-0000000825e1', array['wodz']) -> 'prefs',
  '["wodz"]'::jsonb, 'nowy w top 4 ustawia kolejność');

select pg_temp.as_admin('00000000-0000-0000-0000-0000000825f1');
set local role authenticated;
select throws_ok($$ select public.admin_season_top4_exclude(1, '00000000-0000-0000-0000-0000000825f1', true) $$,
  'P0001', 'not_top_candidate', 'gracza spoza progu nie wyklucza się');
select throws_ok($$ select public.admin_season_top4_exclude(1, '00000000-0000-0000-0000-000000000000', true) $$,
  'P0001', 'player_not_found', 'nieznany gracz');
select throws_ok($$ select public.admin_season_top4_exclude(2, '00000000-0000-0000-0000-0000000825a1', true) $$,
  'P0001', 'player_not_found', 'trwający sezon nie ma wyników');

-- ---- cofnięcie i ponowne wykluczenie ----
select lives_ok($$ select public.admin_season_top4_exclude(1, '00000000-0000-0000-0000-0000000825b1', false) $$,
  'admin cofa wykluczenie');
reset role;
select is(pg_temp.top(), 'a1,b1,c1,d1', 'B wraca na 2., E wypada');
select is((select count(*)::int from public.season_audit where season = 1 and action = 'top4_restore'), 1,
  'cofnięcie w logu audytu');
select pg_temp.as_admin('00000000-0000-0000-0000-0000000825f1');
set local role authenticated;
select lives_ok($$ select public.admin_season_top4_exclude(1, '00000000-0000-0000-0000-0000000825b1', true) $$,
  'ponowne wykluczenie');
reset role;
select is((select count(*)::int from public.mail_messages where title = 'Draft władców'
    and recipient_id = '00000000-0000-0000-0000-0000000825e1'), 1, 'bez drugiego listu o drafcie');

-- ---- Sala chwały pusta przed rozliczeniem ----
select is((select count(*)::int from public.hall_of_fame), 0, 'przed upływem 48 h Sali chwały nie ma');

-- ---- po 48 h: koniec przeglądu, draft, Sala chwały, trofeum zwycięzcy ----
select pg_temp.as_server();
update public.seasons set settled_at = now() - interval '49 hours' where number = 1;
select pg_temp.as_admin('00000000-0000-0000-0000-0000000825f1');
set local role authenticated;
select throws_ok($$ select public.admin_season_top4_exclude(1, '00000000-0000-0000-0000-0000000825a1', true) $$,
  'P0001', 'review_closed', 'po 48 h wykluczenie zamknięte');
reset role;
select pg_temp.as_server();
select private.season_draft_tick();

select is((select string_agg(right(h.player_id::text, 2) || ':' || h.place || ':' || h.league, ',' order by h.place)
    from public.hall_of_fame h where h.season = 1), 'a1:1:4,c1:2:4,d1:3:4,e1:4:4',
  'Sala chwały: top 4 po wykluczeniu, z ligą');
select is((select count(*)::int from public.player_rulers where player_id = '00000000-0000-0000-0000-0000000825b1'),
  0, 'wykluczony bez władcy');
select is((select ruler from public.player_rulers where player_id = '00000000-0000-0000-0000-0000000825e1'), 'wodz',
  'nowy w top 4 dostaje władcę ze swojej listy');
select is((select string_agg(right(r.player_id::text, 2) || ':' || r.place || ':' || r.league, ',' order by r.place)
    from public.player_rewards r where r.season = 1 and r.kind = 'top_trophy'), 'a1:1:4,c1:2:4,d1:3:4,e1:4:4',
  'trofeum zwycięzcy z miejscem dla top 4');
select is((select count(*)::int from public.player_rewards where kind = 'top_trophy'
    and player_id = '00000000-0000-0000-0000-0000000825b1'), 0, 'wykluczony bez trofeum zwycięzcy');
select private.season_draft_tick();
select is((select count(*)::int from public.hall_of_fame), 4, 'kolejny przebieg nie dubluje wpisów');

-- ---- odczyt: RLS i RPC dla Edge Function ----
select pg_temp.as_player('00000000-0000-0000-0000-0000000825c1');
set local role authenticated;
select is((select count(*)::int from public.hall_of_fame), 1, 'gracz czyta tylko swój wpis w tabeli');
select throws_ok($$ insert into public.hall_of_fame (season, place, player_id, league)
    values (1, 1, '00000000-0000-0000-0000-0000000825c1', 5) $$,
  '42501', null, 'gracz nie dopisuje się do Sali chwały');
select throws_ok($$ select public.hall_of_fame_list('00000000-0000-0000-0000-0000000825c1') $$,
  '42501', null, 'gracz nie woła RPC Sali chwały');
reset role;

set local role service_role;
select is((public.hall_of_fame_list('00000000-0000-0000-0000-0000000825c1') -> 'rows') -> 1,
  jsonb_build_object('season', 1, 'place', 2, 'nickname', 'Gracz C', 'league', 4, 'deleted', false, 'is_me', true),
  'RPC: nick, liga i własny wpis, bez id');
select is(public.hall_of_fame_list('00000000-0000-0000-0000-0000000825c1') ->> 'top_reward', 'ruler',
  'RPC: o co gramy w trwającym sezonie');
reset role;

-- ---- trofeum zwycięzcy na zamku ----
select pg_temp.as_player('00000000-0000-0000-0000-0000000825c1');
set local role authenticated;
select lives_ok($$ select pg_temp.push('00000000-0000-0000-0000-0000000825c1', '[[3, 50, 1, 10, 10, 1, 1, 1, 4, 2]]') $$,
  'trofeum zwycięzcy ze swoim miejscem');
select throws_ok($$ select pg_temp.push('00000000-0000-0000-0000-0000000825c1', '[[3, 50, 1, 10, 10, 1, 1, 1, 4, 1]]') $$,
  'PT422', 'trophy_not_owned', 'cudze miejsce odrzucone');
select throws_ok($$ select pg_temp.push('00000000-0000-0000-0000-0000000825c1', '[[3, 50, 1, 10, 10, 1, 1, 1, 4, 0]]') $$,
  'PT422', 'bad_trophy', 'miejsce poza zakresem odrzucone');
select throws_ok($$ select pg_temp.push('00000000-0000-0000-0000-0000000825c1',
    '[[3, 50, 1, 10, 10, 1, 1, 1, 4, 2], [4, 50, 1, 12, 10, 1, 1, 1, 4]]') $$,
  'PT422', 'bad_trophy', 'trofeum ligowe i zwycięzcy tego samego sezonu naraz odrzucone');
reset role;

-- ---- usunięcie konta anonimizuje wpis ----
select pg_temp.as_server();
delete from auth.users where id = '00000000-0000-0000-0000-0000000825a1';
select is((select player_id from public.hall_of_fame where season = 1 and place = 1), null,
  'wpis zostaje bez gracza');
set local role service_role;
select is((public.hall_of_fame_list('00000000-0000-0000-0000-0000000825c1') -> 'rows') -> 0,
  jsonb_build_object('season', 1, 'place', 1, 'nickname', null, 'league', null, 'deleted', true, 'is_me', false),
  'RPC: „Gracz usunięty” bez nicku i herbu');
reset role;

-- ---- puste miejsca: Sezon 3 z jednym graczem od Złotej ----
select pg_temp.as_server();
update public.seasons set status = 'settled', settled_at = now() - interval '1 hour', ends_at = now() where number = 2;
insert into public.season_results (season, player_id, rating, attack_rating, defense_rating, league, demoted, attacks,
  eligible, top_place)
values (2, '00000000-0000-0000-0000-0000000825d1', 1300, 1300, 1000, 4, false, 20, true, 1);
select private.season_draft_tick();
update public.seasons set settled_at = now() - interval '49 hours' where number = 2;
select private.season_draft_tick();
select is((select count(*)::int from public.hall_of_fame where season = 2), 1, 'puste miejsca bez wpisu');

-- ---- uprawnienia ----
select ok(not has_function_privilege('authenticated', 'public.hall_of_fame_list(uuid)', 'execute'),
  'authenticated bez execute na hall_of_fame_list');
select ok(not has_table_privilege('authenticated', 'public.hall_of_fame', 'insert'),
  'authenticated bez insert na hall_of_fame');

select * from finish();
rollback;
