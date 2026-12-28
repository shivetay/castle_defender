-- Testy stanu sezonu gracza i ligi w rankingu (#640), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: `season_me` i `pvp_ranking` woła tylko service_role (gracz i anon dostają 42501); bez sezonów i przed
-- startem nie ma ligi ani liczników; w trwającym sezonie liga z `max(atak, obrona)` bez spadku, zaliczone ataki
-- i ataki z ostatnich dni są te same co w tabeli sezonu, wygrane w tygodniu liczą różne cele z wynikiem serwera;
-- ranking ma ligę tylko w trwającym sezonie; po rozliczeniu gracz widzi swój wynik, a w nowym sezonie swoje
-- uprawnienia (cudzych nie).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(22);

-- A = a1 (atakuje), B = b1 i C = c1 (cele), D = d1 (bez bitew); gracze w epoce 9 (bez prawdziwych graczy)
create temp table test_ids (id uuid primary key) on commit drop;
insert into test_ids values
  ('00000000-0000-0000-0000-0000000640a1'), ('00000000-0000-0000-0000-0000000640b1'),
  ('00000000-0000-0000-0000-0000000640c1'), ('00000000-0000-0000-0000-0000000640d1');
insert into auth.users (id) select id from test_ids;
update public.players set age = 9 where id in (select id from test_ids);

create function pg_temp.me(p_id text) returns jsonb language sql as $$
  select public.season_me(p_id::uuid)
$$;

-- ---- bez sezonów ----
select is((select pg_temp.me('00000000-0000-0000-0000-0000000640a1') - 'now'),
  '{"last_settled": 0, "season": null, "me": null, "prev": null, "perks": null, "cancelled": []}'::jsonb,
  'bez sezonów: pusto');
select ok(abs((pg_temp.me('00000000-0000-0000-0000-0000000640a1') ->> 'now')::bigint
  - floor(extract(epoch from now()))::bigint) <= 1, 'zegar serwera w sekundach Unix');

-- ---- zaplanowany sezon ----
insert into public.seasons (starts_at, ends_at) values (now() + interval '1 day', now() + interval '29 days');
select is((select pg_temp.me('00000000-0000-0000-0000-0000000640a1') -> 'season' -> 'running'), 'false'::jsonb,
  'zaplanowany sezon nie trwa');
select is((select (pg_temp.me('00000000-0000-0000-0000-0000000640a1') -> 'season' ->> 'starts_at')::bigint),
  (select floor(extract(epoch from starts_at))::bigint from public.seasons where number = 1),
  'start sezonu w sekundach Unix');
select is((select pg_temp.me('00000000-0000-0000-0000-0000000640a1') -> 'me'), 'null'::jsonb,
  'przed startem bez ligi i liczników');
select is((select count(*)::int from public.pvp_ranking('00000000-0000-0000-0000-0000000640a1', 'attack')
  where league is not null), 0, 'ranking przed startem bez ligi');

-- ---- trwający sezon ----
update public.seasons set starts_at = now() - interval '10 days', ends_at = now() + interval '18 days' where number = 1;
select private.season_tick();
-- zamki po starcie sezonu (start zeruje zamki i epokę, #813); seed sezonu nie jest tu sprawdzany
update public.players set age = 9, season_seed = null, reset_map_seed = null where id in (select id from test_ids);
insert into public.castles (player_id, map_seed, save_version, data)
select t.id, 4242, 8, jsonb_build_object('profile', jsonb_build_object('castle_name', 'Gród ' || right(t.id::text, 2)))
from test_ids t;
-- A na B: 4 ataki w tym tygodniu sezonu (dni 8-14) i w ostatnich 7 dniach (liczą się 3, limit na cel); na C:
-- 1 dawny atak (dzień 1); wygrane w tym tygodniu: B dwa razy, C wcale -> 1 różny cel; atak w weryfikacji
-- (verification 'pending') liczy się do minimum, ale nie do wygranych tygodnia
insert into public.attacks (attacker_id, defender_id, battle_seed, status, result, started_at, finished_at,
  verification, outcome_applied_at)
select '00000000-0000-0000-0000-0000000640a1'::uuid, v.def::uuid, 1, 'finished', jsonb_build_object('won', v.won),
  now() - make_interval(hours => v.h), now() - make_interval(hours => v.h), v.ver, now() - make_interval(hours => v.h)
from (values
  ('00000000-0000-0000-0000-0000000640b1', 1, true, 'verified'),
  ('00000000-0000-0000-0000-0000000640b1', 2, true, 'verified'),
  ('00000000-0000-0000-0000-0000000640b1', 3, false, 'verified'),
  ('00000000-0000-0000-0000-0000000640b1', 4, true, 'pending'),
  ('00000000-0000-0000-0000-0000000640c1', 230, true, 'verified')
) as v(def, h, won, ver);
update public.players set attack_rating = 1180, defense_rating = 1020, attack_games = 5, defense_games = 1
  where id = '00000000-0000-0000-0000-0000000640a1';
update public.players set attack_rating = 900, defense_rating = 1260, defense_games = 5
  where id = '00000000-0000-0000-0000-0000000640b1';
update public.players set defense_rating = 880, defense_games = 1 where id = '00000000-0000-0000-0000-0000000640c1';

select is((select pg_temp.me('00000000-0000-0000-0000-0000000640a1') -> 'me'),
  '{"rating": 1180, "league": 3, "attacks": 4, "late_attacks": 3, "week": 2, "week_wins": 1}'::jsonb,
  'A: liga z max(atak, obrona), ataki z limitem na cel, ostatnie dni, wygrane tygodnia');
select is((select pg_temp.me('00000000-0000-0000-0000-0000000640a1') -> 'season' -> 'running'), 'true'::jsonb,
  'sezon trwa');
select is((select (pg_temp.me('00000000-0000-0000-0000-0000000640a1') -> 'season')
    - array['number', 'starts_at', 'ends_at', 'running']),
  '{"league_min": [900, 1050, 1150, 1250, 1400], "min_attacks": 10, "activity_attacks": 3, "activity_days": 7,
    "week_wins": 5, "chest_mult": [100, 120, 140, 160, 180, 200], "general_league": 2, "slot_league": 3,
    "slot_days": 14}'::jsonb,
  'ustawienia sezonu, które gra pokazuje (bez reszty ustawień)');
select is((select pg_temp.me('00000000-0000-0000-0000-0000000640d1') -> 'me'),
  '{"rating": 1000, "league": 1, "attacks": 0, "late_attacks": 0, "week": 2, "week_wins": 0}'::jsonb,
  'D bez bitew: Kamienna i zera');
-- te same reguły co tabela sezonu (liga tam po spadku za aktywność)
select results_eq(
  $$select (public.season_me(r.player_id) -> 'me' ->> 'attacks')::smallint,
      (public.season_me(r.player_id) -> 'me' ->> 'league')::smallint
    from private.season_standing_rows(1, now()) r
    where r.player_id in (select id from test_ids) order by r.player_id$$,
  $$select r.attacks, (r.league + case when r.demoted then 1 else 0 end)::smallint
    from private.season_standing_rows(1, now()) r
    where r.player_id in (select id from test_ids) order by r.player_id$$,
  'zaliczone ataki i liga jak w tabeli sezonu');
select is((select week_wins from private.season_player_week(1, '00000000-0000-0000-0000-0000000640a1', now())
    as w(week, week_wins)),
  1, 'wygrane tygodnia jak w skrzynce tygodnia');

select results_eq(
  $$select nickname is not null, points, league from public.pvp_ranking('00000000-0000-0000-0000-0000000640a1', 'defense')
    where is_me or points = 1260 order by place$$,
  $$values (true, 1260, 4::smallint), (true, 1020, 3::smallint)$$,
  'ranking: liga z max(atak, obrona), także w tabeli obrony');

-- ---- uprawnienia ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000640a1", "role": "authenticated"}', true);
select throws_ok($$select public.season_me('00000000-0000-0000-0000-0000000640a1')$$, '42501', null,
  'gracz nie woła season_me bezpośrednio (tylko przez Edge Function)');
select throws_ok($$select * from private.season_player_attacks(1, '00000000-0000-0000-0000-0000000640a1', now())$$,
  '42501', null, 'gracz nie woła liczników z private');
reset role;
set local role anon;
select throws_ok($$select public.season_me('00000000-0000-0000-0000-0000000640a1')$$, '42501', null,
  'anon nie woła season_me');
reset role;
select set_config('request.jwt.claims', '', true);
select throws_ok($$select public.season_me(null)$$, 'P0001', 'bad_player', 'bez gracza błąd');

-- ---- po rozliczeniu ----
update public.seasons set ends_at = now() where number = 1;
select private.season_tick();
select is((select pg_temp.me('00000000-0000-0000-0000-0000000640a1') - 'now'),
  jsonb_build_object('last_settled', 1, 'season', null, 'me', null, 'perks', null, 'cancelled', '[]'::jsonb,
    'prev', jsonb_build_object('season', 1, 'league', 3, 'eligible', false, 'attacks', 4, 'demoted', false,
      'top_place', null)),
  'przerwa: wynik z rozliczonego sezonu, bez ligi bieżącej');
select is((select count(*)::int from public.pvp_ranking('00000000-0000-0000-0000-0000000640a1', 'attack')
  where league is not null), 0, 'ranking w przerwie bez ligi');

-- ---- nowy sezon: uprawnienia ----
insert into public.seasons (starts_at, ends_at) values (now() - interval '1 minute', now() + interval '28 days');
select private.season_tick();
insert into public.season_perks (season, player_id, league, welcome, chest_mult, chest_from, free_general,
  extra_slot_until)
values (2, '00000000-0000-0000-0000-0000000640a1', 3, false, 160, now(), true, '2030-01-01 00:00:00+00'),
  (2, '00000000-0000-0000-0000-0000000640b1', 0, true, 100, now(), false, null)
on conflict (season, player_id) do update set league = excluded.league, welcome = excluded.welcome,
  chest_mult = excluded.chest_mult, free_general = excluded.free_general, extra_slot_until = excluded.extra_slot_until;
select is((select pg_temp.me('00000000-0000-0000-0000-0000000640a1') -> 'perks'),
  '{"welcome": false, "league": 3, "chest_mult": 160, "free_general": true, "extra_slot_until": 1893456000}'::jsonb,
  'nowy sezon: własne uprawnienia');
select is((select pg_temp.me('00000000-0000-0000-0000-0000000640b1') -> 'perks' -> 'welcome'), 'true'::jsonb,
  'B: skrzynia powitalna, nie uprawnienia A');
select is((select pg_temp.me('00000000-0000-0000-0000-0000000640d1') -> 'perks'),
  '{"welcome": true, "league": 0, "chest_mult": 100, "free_general": false, "extra_slot_until": null}'::jsonb,
  'D: uprawnienia z ticku sezonu (bez wyniku: skrzynia powitalna)');

select * from finish();
rollback;
