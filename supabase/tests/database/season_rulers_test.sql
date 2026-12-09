-- Testy władców na serwerze (#870, #816, migracja `*_season_rulers.sql`, ADR 0112), `supabase test db` (pgTAP).
-- Kryteria: draft top 4 od Złotej na preferencjach po 48 h (kolejność miejsc, gracz z kompletem odpada, wariant
-- przechodzi dalej, Stalowa nic nie dostaje), listy w poczcie, preferencje tylko dla top 4 i tylko przez 48 h.
-- Wybór władcy raz na sezon, tylko odblokowany przed startem sezonu. Zapis zamku z władcą spoza wyboru to
-- `ruler_locked`. Gracz czyta tylko swoje, nie pisze nic i nie woła RPC; admin widzi rozkład bez graczy.
-- Odblokowania kasują się z kontem.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(43);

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

create function pg_temp.castle(p_ruler text) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród', 'ruler', p_ruler),
    'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', '[480, 300, 280, 50]'::jsonb),
    'research', jsonb_build_object('done', '[]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb))
$$;
grant execute on function pg_temp.castle(text) to authenticated, service_role;

create function pg_temp.push(p_id uuid, p_ruler text) returns void language sql as $$
  update public.castles set data = pg_temp.castle(p_ruler) where player_id = p_id
$$;
grant execute on function pg_temp.push(uuid, text) to authenticated, service_role;

-- ---- Sezon 1 rozliczony godzinę temu, Sezon 2 trwa od doby ----
select pg_temp.as_server();
insert into public.seasons (starts_at, ends_at) values (now() - interval '50 days', now() - interval '2 hours');
update public.seasons set status = 'settled', settled_at = now() - interval '1 hour' where number = 1;
insert into public.seasons (starts_at, ends_at) values (now() - interval '1 day', now() + interval '30 days');
select private.season_tick();

-- A..F; konta po starcie Sezonu 2, więc ich zamki należą do Sezonu 2
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000816a1'), ('00000000-0000-0000-0000-0000000816b1'),
  ('00000000-0000-0000-0000-0000000816c1'), ('00000000-0000-0000-0000-0000000816d1'),
  ('00000000-0000-0000-0000-0000000816e1'), ('00000000-0000-0000-0000-0000000816f1');
insert into public.castles (player_id, map_seed, save_version, data)
select t.id::uuid, 4242, 12, pg_temp.castle('kasztelan')
from (values ('00000000-0000-0000-0000-0000000816a1'), ('00000000-0000-0000-0000-0000000816d1')) as t(id);

-- top 4: A (Złota), B (Cesarska), C, D; E z minimum w Złotej poza top 4; F w Stalowej
insert into public.season_results (season, player_id, rating, attack_rating, defense_rating, league, demoted, attacks,
  eligible, top_place)
values
  (1, '00000000-0000-0000-0000-0000000816a1', 1500, 1500, 1000, 4, false, 20, true, 1),
  (1, '00000000-0000-0000-0000-0000000816b1', 1450, 1450, 1000, 5, false, 20, true, 2),
  (1, '00000000-0000-0000-0000-0000000816c1', 1400, 1400, 1000, 4, false, 20, true, 3),
  (1, '00000000-0000-0000-0000-0000000816d1', 1350, 1350, 1000, 4, false, 20, true, 4),
  (1, '00000000-0000-0000-0000-0000000816e1', 1300, 1300, 1000, 4, false, 20, true, null),
  (1, '00000000-0000-0000-0000-0000000816f1', 1200, 1200, 1000, 3, false, 20, true, null);

-- C ma już Starostę, D ma Starostę i Komesa (z dawna, przed startem Sezonu 2)
insert into public.player_rulers (player_id, ruler, season, place, unlocked_at) values
  ('00000000-0000-0000-0000-0000000816c1', 'starosta', 1, 1, now() - interval '30 days'),
  ('00000000-0000-0000-0000-0000000816d1', 'starosta', 1, 1, now() - interval '30 days'),
  ('00000000-0000-0000-0000-0000000816d1', 'komes', 1, 2, now() - interval '30 days');

-- ---- ogłoszenie draftu ----
select private.season_draft_tick();
select is((select count(*)::int from public.mail_messages where title = 'Draft władców'), 4, 'list o drafcie do top 4');
select is((select count(*)::int from public.mail_messages where title = 'Draft władców'
    and recipient_id = '00000000-0000-0000-0000-0000000816e1'), 0, 'gracz spoza top 4 bez listu o drafcie');

-- ---- preferencje ----
select is(public.ruler_draft_prefs('00000000-0000-0000-0000-0000000816a1', array['wodz', 'komes']) -> 'prefs',
  '["wodz", "komes"]'::jsonb, 'top 4 ustawia kolejność');
select lives_ok($$select public.ruler_draft_prefs('00000000-0000-0000-0000-0000000816a1', array['komes', 'wodz'])$$,
  'kolejność można zmienić przed rozliczeniem');
select lives_ok($$select public.ruler_draft_prefs('00000000-0000-0000-0000-0000000816a1', array['wodz', 'komes'])$$,
  'i wrócić do poprzedniej');
select lives_ok($$select public.ruler_draft_prefs('00000000-0000-0000-0000-0000000816c1', array['starosta', 'komes'])$$,
  'gracz może wpisać posiadanego władcę');
select throws_ok($$select public.ruler_draft_prefs('00000000-0000-0000-0000-0000000816e1', array['wodz'])$$,
  'P0001', 'not_in_draft', 'gracz spoza top 4 nie ustawia kolejności');
select throws_ok($$select public.ruler_draft_prefs('00000000-0000-0000-0000-0000000816b1', array['wodz', 'wodz'])$$,
  'P0001', 'bad_prefs', 'powtórzony władca odrzucony');
select throws_ok($$select public.ruler_draft_prefs('00000000-0000-0000-0000-0000000816b1', array['cesarz'])$$,
  'P0001', 'bad_prefs', 'nieznany władca odrzucony');
select throws_ok($$select public.ruler_draft_prefs('00000000-0000-0000-0000-0000000816b1', array[]::text[])$$,
  'P0001', 'bad_prefs', 'pusta lista odrzucona');
select throws_ok($$select public.ruler_draft_prefs('00000000-0000-0000-0000-0000000816b1',
    array['wodz', 'komes', 'starosta', 'wojewoda', 'kasztelan'])$$,
  'P0001', 'bad_prefs', 'Kasztelana nie ma w drafcie');

-- przed upływem 48 h draft czeka
select private.season_draft_tick();
select is((select count(*)::int from public.player_rulers where season = 1 and unlocked_at > now() - interval '1 day'),
  0, 'przed 48 h nikt nie dostaje władcy');
select is((select resolved from (select (public.ruler_state('00000000-0000-0000-0000-0000000816a1') -> 'draft'
    ->> 'resolved')::boolean as resolved) x), false, 'stan: draft trwa');

-- ---- rozliczenie po 48 h ----
update public.seasons set settled_at = now() - interval '49 hours' where number = 1;
select throws_ok($$select public.ruler_draft_prefs('00000000-0000-0000-0000-0000000816b1', array['wodz'])$$,
  'P0001', 'draft_closed', 'po 48 h kolejności nie da się zmienić');
select private.season_draft_tick();
select results_eq($$select player_id::text, ruler, place::int from public.player_rulers
    where unlocked_at > now() - interval '1 day' order by place$$,
  $$values ('00000000-0000-0000-0000-0000000816a1', 'wodz', 1), ('00000000-0000-0000-0000-0000000816b1', 'wojewoda', 2),
    ('00000000-0000-0000-0000-0000000816c1', 'komes', 3), ('00000000-0000-0000-0000-0000000816e1', 'starosta', 5)$$,
  'A z listy, B pierwszy wolny, C bez posiadanego, D z kompletem odpada, wariant przechodzi na E');
select is((select count(*)::int from public.player_rulers where player_id = '00000000-0000-0000-0000-0000000816f1'),
  0, 'Stalowa bez władcy');
select is((select count(*)::int from public.mail_messages where title = 'Nowy władca'), 4, 'list do każdego zwycięzcy');
select ok((select body from public.mail_messages where title = 'Nowy władca'
    and recipient_id = '00000000-0000-0000-0000-0000000816a1') like '%władcę: Wódz.%', 'list z nazwą władcy');
select ok((select title_en = 'New ruler' and body_en like '%a ruler: Warlord.%' from public.mail_messages
    where title = 'Nowy władca' and recipient_id = '00000000-0000-0000-0000-0000000816a1'), 'list o władcy po angielsku');
select private.season_draft_tick();
select is((select count(*)::int from public.mail_messages where title in ('Nowy władca', 'Draft władców')), 8,
  'kolejne przebiegi niczego nie powtarzają');

-- ---- wybór na sezon ----
select is(public.ruler_state('00000000-0000-0000-0000-0000000816a1') -> 'unlocked',
  '[{"ruler": "wodz", "season": 1, "usable": false}]'::jsonb, 'władca z draftu działa od kolejnego sezonu');
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000000816a1', 'wodz')$$,
  'P0001', 'ruler_locked', 'władca odblokowany po starcie sezonu niedostępny');
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000000816b1', 'komes')$$,
  'P0001', 'ruler_locked', 'nieodblokowany władca odrzucony');
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000000816b1', 'cesarz')$$,
  'P0001', 'bad_ruler', 'nieznany władca odrzucony');
select is(public.ruler_choose('00000000-0000-0000-0000-0000000816d1', 'starosta'),
  '{"season": 2, "ruler": "starosta"}'::jsonb, 'odblokowany przed startem sezonu do wyboru');
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000000816d1', 'komes')$$,
  'P0001', 'ruler_chosen', 'wybór raz na sezon');
select lives_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000000816a1', 'kasztelan')$$,
  'Kasztelan zawsze dostępny');
select is(private.player_ruler('00000000-0000-0000-0000-0000000816d1', 2), 'starosta', 'perk z wyboru na serwerze');
select is(private.player_ruler('00000000-0000-0000-0000-0000000816b1', 2), 'kasztelan', 'bez wyboru Kasztelan');

-- ---- zapis zamku ----
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000000816d1');
select lives_ok($$select pg_temp.push('00000000-0000-0000-0000-0000000816d1', 'starosta')$$, 'zapis z wybranym władcą');
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000000816d1', 'komes')$$, 'PT422', 'ruler_locked',
  'zapis z odblokowanym, ale niewybranym władcą odrzucony');
select pg_temp.as_player('00000000-0000-0000-0000-0000000816a1');
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000000816a1', 'wodz')$$, 'PT422', 'ruler_locked',
  'zapis z władcą spoza wyboru odrzucony');
select lives_ok($$select pg_temp.push('00000000-0000-0000-0000-0000000816a1', 'mieszko')$$,
  'starszy, nieznany identyfikator przechodzi jak dotąd');

-- ---- RLS i uprawnienia ----
select results_eq($$select ruler from public.player_rulers order by ruler$$, $$values ('wodz')$$,
  'gracz widzi tylko swoje odblokowania');
select is((select count(*)::int from public.season_draft_prefs), 1, 'gracz widzi tylko swoją kolejność');
select throws_ok($$insert into public.player_rulers (player_id, ruler, season, place)
    values ('00000000-0000-0000-0000-0000000816a1', 'komes', 1, 1)$$, '42501', null,
  'gracz nie dopisze sobie władcy');
select throws_ok($$update public.season_rulers set ruler = 'wodz'$$, '42501', null, 'gracz nie zmieni wyboru');
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000000816a1', 'wodz')$$, '42501', null,
  'gracz nie woła ruler_choose wprost');
select throws_ok($$select public.ruler_draft_prefs('00000000-0000-0000-0000-0000000816a1', array['wodz'])$$, '42501',
  null, 'gracz nie woła ruler_draft_prefs wprost');
select throws_ok($$select * from public.admin_ruler_choices(2)$$, '42501', 'forbidden', 'gracz nie widzi rozkładu');
select pg_temp.as_admin('00000000-0000-0000-0000-0000000816f1');
select results_eq($$select ruler, players::int from public.admin_ruler_choices(2) order by ruler$$,
  $$values ('kasztelan', 1), ('starosta', 1)$$, 'admin widzi rozkład wyborów bez graczy');
reset role;
set local role anon;
select throws_ok($$select * from public.player_rulers$$, '42501', null, 'anon nie czyta odblokowań');
reset role;

-- ---- usunięcie konta ----
select pg_temp.as_server();
delete from auth.users where id = '00000000-0000-0000-0000-0000000816d1';
select is((select count(*)::int from public.player_rulers where player_id = '00000000-0000-0000-0000-0000000816d1')
    + (select count(*)::int from public.season_rulers where player_id = '00000000-0000-0000-0000-0000000816d1'), 0,
  'odblokowania i wybór kasują się z kontem');

select * from finish();
rollback;
