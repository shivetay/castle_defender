-- Testy resetu zamku (#560, ADR 0050), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: świeży zamek zwykłym zapisem na rozbudowany dalej dostaje `economy_hidden` (dlatego reset), a po
-- resecie INSERT startowego zamku przechodzi strażników; reset usuwa zamek, obronę, łup czekający i zwiad gracza,
-- zeruje epokę i kampanię botów, a ranking zostawia (Elo z liczbą gier, ranking PvE z limitem 24 h na bota i ligę
-- w `season_me`, #999); nowy zamek ma ten sam seed; czas pierwszego zapisu i pokrycie
-- złota liczą się od resetu; reset odmawia przy ataku w toku i w weryfikacji, częściej niż raz na 10 minut
-- i bez gracza; woła go tylko service_role, a gracz nie zmieni kolumn resetu ani nie przeczyta cudzych.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(39);

create temp table test_ids (id uuid primary key) on commit drop;
insert into test_ids values
  ('00000000-0000-0000-0000-0000000560a1'), ('00000000-0000-0000-0000-0000000560b1'),
  ('00000000-0000-0000-0000-0000000560c1'), ('00000000-0000-0000-0000-0000000560d1');
grant select on test_ids to authenticated;
-- trwający sezon bez season_tick (ten zerowałby Elo i zamki): `season_me` liczy wtedy ligę gracza (#999); konta
-- powstają po nim, więc ich zamki należą do sezonu (`players_castle_season`) i ataki nie czekają na zerowanie
insert into public.seasons (starts_at, ends_at) values (now() - interval '1 day', now() + interval '8 days');
update public.seasons set begun_at = now() - interval '1 day' where status = 'open';
insert into auth.users (id) select id from test_ids;
-- konto A założone miesiąc temu: bez resetu czas pierwszego zapisu liczyłby się od tej chwili
update public.players set attack_rating = 1200, defense_rating = 1200, attack_games = 7, defense_games = 4,
  pve_points = 85, pve_wins = 6, age = 1, bots_beaten = 5, created_at = now() - interval '30 days'
where id = '00000000-0000-0000-0000-0000000560a1';
-- limit 24 h na punkty PvE za bota 0 (#242)
insert into private.pve_awards (player_id, bot_idx, awarded_at)
  values ('00000000-0000-0000-0000-0000000560a1', 0, now() - interval '1 hour');

-- Zamek: Dwór 1, donżon i Kamieniołom 1 (kamień 56 na godzinę, ADR 0145), zapasy `p_amounts`.
create function pg_temp.castle(p_amounts jsonb) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings',
      '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2], [3, 30, 1, 10, 10, 3, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', p_amounts),
    'research', jsonb_build_object('done', '["G1", "G4"]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb))
$$;
grant execute on function pg_temp.castle(jsonb) to authenticated;

-- Zamek startowy gry: Dwór 1 i donżon, bez badań, zapasy `p_amounts`.
create function pg_temp.start_castle(p_amounts jsonb) returns jsonb language sql as $$
  select jsonb_set(jsonb_set(pg_temp.castle(p_amounts), '{grid,buildings}',
    '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2]]'::jsonb), '{research,done}', '[]'::jsonb)
$$;
grant execute on function pg_temp.start_castle(jsonb) to authenticated;

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;

-- zamek A na serwerze (zapis serwera, bez bilansu), obrona, łup czekający, zwiad na B i wygrany atak na bota
-- z 200 złota łupu
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000560a1', 4242, 12, pg_temp.castle('[849, 1000, 18, 18]')),
    ('00000000-0000-0000-0000-0000000560b1', 4343, 12, pg_temp.castle('[500, 300, 300, 50]'));
insert into public.defense_layouts (player_id, save_version, data)
  values ('00000000-0000-0000-0000-0000000560a1', 12, '{}'), ('00000000-0000-0000-0000-0000000560b1', 12, '{}')
  -- wiersz zakłada już wyzwalacz castles_sync_defense_layout; test ustawia własny układ
  on conflict (player_id) do update set save_version = excluded.save_version, data = excluded.data;
insert into public.castle_loot_pending (player_id, amounts) values ('00000000-0000-0000-0000-0000000560a1', '{10, 0, 0, 0}');
insert into private.scout_missions (attacker_id, defender_id, duration, trackers, scouts, ends_at, outcome, percent,
    returned)
  values ('00000000-0000-0000-0000-0000000560a1', '00000000-0000-0000-0000-0000000560b1', 0, 1, 0, now() + interval '5 minutes', 0, 0, 0);
insert into public.attacks (attacker_id, bot_idx, battle_seed, status, result, loot, finished_at)
  values ('00000000-0000-0000-0000-0000000560a1', 0, 1, 'finished',
    '{"won": true, "percent": 60, "stars": [false, true, true]}', array[0, 0, 0, 200], now() - interval '1 hour');

-- fale Oblężenia sprzed resetu (ADR 0152): pięć wygranych samouczka, jedna w toku i licznik fal po samouczku
insert into public.pve_wave_runs (player_id, wave, status, reward, started_at, finished_at)
  values ('00000000-0000-0000-0000-0000000560a1', 4, 'won', '{0, 0, 0, 0}', now() - interval '2 hours',
      now() - interval '2 hours'),
    ('00000000-0000-0000-0000-0000000560a1', 5, 'started', null, now() - interval '1 minute', null);
insert into private.pve_endless_progress (player_id, rewarded) values ('00000000-0000-0000-0000-0000000560a1', 3);
select is(private.pve_progress('00000000-0000-0000-0000-0000000560a1'), 5, 'przed resetem serwer pamięta fale');

-- przyczyna #560: świeży zamek zwykłym zapisem na rozbudowany to spadek zapasów bez wydatków
select pg_temp.as_player('00000000-0000-0000-0000-0000000560a1');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[500, 300, 300, 50]')
    where player_id = '00000000-0000-0000-0000-0000000560a1'$$, 'PT422', 'economy_hidden',
  'nadpisanie rozbudowanego zamku startowym dalej odrzucone (dlatego reset)');

-- gracz i anon nie wołają resetu sami
select throws_ok($$select public.reset_castle('00000000-0000-0000-0000-0000000560b1')$$, '42501', null,
  'gracz nie woła public.reset_castle');
select throws_ok($$select private.reset_castle_rows('00000000-0000-0000-0000-0000000560a1')$$, '42501', null,
  'gracz nie woła private.reset_castle_rows');
-- kolumny resetu pisze tylko serwer
select throws_ok($$update public.players set castle_reset_at = null, reset_map_seed = 1
    where id = '00000000-0000-0000-0000-0000000560a1'$$, '42501', null, 'gracz nie zmieni kolumn resetu');
reset role;
set local role anon;
select throws_ok($$select public.reset_castle('00000000-0000-0000-0000-0000000560a1')$$, '42501', null,
  'anon nie woła public.reset_castle');
reset role;

select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000560a1', '{}', 0), 375::bigint,
  'przed resetem pokrycie złota ze startu, fal i łupu (50 + 125 + 200)');

-- liga i Elo w sezonie przed resetem (`season_me` -> 'me', jak w Strażnicy i panelu władcy)
create temp table me_before on commit drop as
  select public.season_me('00000000-0000-0000-0000-0000000560a1') -> 'me' as me;
select is((select me ->> 'rating' from me_before), '1200', 'przed resetem liga liczy się z Elo 1200');

-- reset przez service_role (Edge Function castle_reset)
set local role service_role;
select lives_ok($$select public.reset_castle('00000000-0000-0000-0000-0000000560a1')$$, 'service_role resetuje zamek');
reset role;

select is((select count(*)::int from public.castles where player_id = '00000000-0000-0000-0000-0000000560a1'), 0,
  'zamek usunięty');
select is((select count(*)::int from public.defense_layouts where player_id = '00000000-0000-0000-0000-0000000560a1'),
  0, 'obrona usunięta');
select is((select count(*)::int from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000560a1'),
  0, 'łup czekający usunięty');
select is((select count(*)::int from private.scout_missions where attacker_id = '00000000-0000-0000-0000-0000000560a1'),
  0, 'zwiad gracza usunięty');
select is((select count(*)::int from public.attacks where attacker_id = '00000000-0000-0000-0000-0000000560a1'), 1,
  'historia ataków zostaje');
select is(private.pve_progress('00000000-0000-0000-0000-0000000560a1'), 0, 'po resecie Oblężenie od pierwszej fali');
select is((select count(*)::int from private.pve_endless_progress where player_id = '00000000-0000-0000-0000-0000000560a1'),
  0, 'licznik fal po samouczku od zera');
select is((select array_agg(status order by wave) from public.pve_wave_runs
    where player_id = '00000000-0000-0000-0000-0000000560a1'), array['won', 'abandoned'],
  'przebiegi zostają dla limitów, a fala w toku przepada');
select is((select array[age, bots_beaten, attack_rating, defense_rating] from public.players where id = '00000000-0000-0000-0000-0000000560a1'),
  array[0, 0, 1200, 1200], 'epoka i kampania botów od zera, Elo ataku i obrony zostaje');
select is((select array[attack_games, defense_games] from public.players where id = '00000000-0000-0000-0000-0000000560a1'),
  array[7, 4], 'liczba gier PvP zostaje (#999)');
select is((select array[pve_points, pve_wins] from public.players where id = '00000000-0000-0000-0000-0000000560a1'),
  array[85, 6], 'ranking PvE zostaje (#999)');
select is((select count(*)::int from private.pve_awards where player_id = '00000000-0000-0000-0000-0000000560a1'), 1,
  'limit 24 h na punkty PvE zostaje, więc reset nie nabija rankingu PvE (#999)');
select is(public.season_me('00000000-0000-0000-0000-0000000560a1') -> 'me', (select me from me_before),
  'liga i Elo w sezonie takie same jak przed resetem (#999)');
select is((select reset_map_seed from public.players where id = '00000000-0000-0000-0000-0000000560a1'), 4242::bigint,
  'seed terenu zapamiętany');
select is((select castle_reset_at from public.players where id = '00000000-0000-0000-0000-0000000560a1'), now(),
  'czas resetu zapisany');
select is((select count(*)::int from public.castles where player_id = '00000000-0000-0000-0000-0000000560b1'), 1,
  'cudzy zamek nietknięty');
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000560a1', '{}', 0), 175::bigint,
  'po resecie łup sprzed resetu nie pokrywa złota');
select is(private.checked_generals('00000000-0000-0000-0000-0000000560a1',
    '{"roster": [{"kind": 0, "level": 2, "xp": 0, "perk": -1}]}', 0) -> 'roster' -> 0 -> 'level',
  '2'::jsonb, 'po resecie generał poziomu 2 z samego startu i fal');

-- nowy zamek: ten sam seed, czas od resetu
select pg_temp.as_player('00000000-0000-0000-0000-0000000560a1');
set local role authenticated;
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-0000000560a1', 999, 12, pg_temp.start_castle('[500, 300, 300, 50]'))$$,
  'PT422', 'map_seed_changed', 'nowy zamek z innym seedem odrzucony');
-- 600 kamienia ponad start: z czasem od założenia konta (30 dni) by przeszło, z 6 h od resetu nie
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-0000000560a1', 4242, 12, pg_temp.start_castle('[500, 900, 300, 50]'))$$,
  'PT422', 'economy_too_fast', 'pierwszy zapis po resecie liczy produkcję od resetu');
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-0000000560a1', 4242, 12, pg_temp.start_castle('[500, 300, 300, 50]'))$$,
  'startowy zamek po resecie przechodzi strażników');
-- „Zacznij od nowa” kończy się dopiero zapisem nowego zamku: ranking zostaje też po nim (#999)
reset role;
select is((select array[attack_rating, defense_rating, attack_games, defense_games, pve_points, pve_wins]
    from public.players where id = '00000000-0000-0000-0000-0000000560a1'),
  array[1200, 1200, 7, 4, 85, 6], 'po zapisie nowego zamku Elo, gry PvP i ranking PvE zostają (#999)');
select is(public.season_me('00000000-0000-0000-0000-0000000560a1') -> 'me', (select me from me_before),
  'po zapisie nowego zamku liga i Elo w sezonie bez zmian (#999)');
select pg_temp.as_player('00000000-0000-0000-0000-0000000560a1');
set local role authenticated;
-- wiersz obrony zakłada zapis zamku (castles_sync_defense_layout); klient najpierw robi PATCH i trafia w niego
select isnt_empty($$update public.defense_layouts set save_version = 12, data = '{}'
    where player_id = '00000000-0000-0000-0000-0000000560a1' returning player_id$$,
  'obrona po resecie zakłada się od nowa');
-- obcy gracz nie widzi kolumn resetu innego konta
select pg_temp.as_player('00000000-0000-0000-0000-0000000560b1');
select is((select count(*)::int from public.players where id = '00000000-0000-0000-0000-0000000560a1'), 0,
  'obcy gracz nie czyta wiersza z resetem');
reset role;

-- drugi reset w ciągu 10 minut
select throws_ok($$select public.reset_castle('00000000-0000-0000-0000-0000000560a1')$$, 'P0001',
  'reset_rate_limited', 'reset najwyżej raz na 10 minut');

-- atak w toku: C atakuje B (obaj zablokowani), D czeka na wynik weryfikacji
insert into public.attacks (attacker_id, defender_id, battle_seed, status, castle_snapshot, defense_snapshot)
  values ('00000000-0000-0000-0000-0000000560c1', '00000000-0000-0000-0000-0000000560b1', 2, 'started', '{}', '{}');
insert into public.attacks (attacker_id, bot_idx, battle_seed, status, result, finished_at, verification)
  values ('00000000-0000-0000-0000-0000000560d1', 0, 3, 'finished',
    '{"won": true, "percent": 60, "stars": [false, true, true]}', now(), 'pending');
select throws_ok($$select public.reset_castle('00000000-0000-0000-0000-0000000560c1')$$, 'P0001',
  'attack_in_progress', 'atakujący w trakcie ataku nie resetuje');
select throws_ok($$select public.reset_castle('00000000-0000-0000-0000-0000000560b1')$$, 'P0001',
  'attack_in_progress', 'obrońca atakowany teraz nie resetuje');
select throws_ok($$select public.reset_castle('00000000-0000-0000-0000-0000000560d1')$$, 'P0001',
  'attack_in_progress', 'atak w weryfikacji blokuje reset');
select throws_ok($$select public.reset_castle('00000000-0000-0000-0000-000000056099')$$, 'P0001',
  'player_not_found', 'bez gracza nie ma resetu');

select * from finish();
rollback;
