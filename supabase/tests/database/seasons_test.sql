-- Testy sezonów na serwerze (#639, ADR 0106), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: sezon tworzy i zmienia tylko admin, według reguł akcji (przerwa 7 dni, przesunięcie do 24 h przed końcem,
-- „zakończ teraz”, anulowanie, ustawienia do godziny przed końcem), każda zmiana w logu; przed sezonami Elo jak dotąd,
-- start pierwszego sezonu ustawia 1000, para kont zmienia Elo najwyżej 3 razy, w przerwie Elo stoi; od godziny przed
-- końcem nie zaczyna się atak na gracza; rozliczenie liczy ligi, spadek za brak aktywności, minimum udziału, top 4
-- i robi miękki reset; gracz czyta tylko swój wynik i niczego nie zmieni; usunięcie konta kasuje wyniki.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(56);

-- A = a1, B = b1, C = c1, D = d1 (gracze), F = f1 (admin)
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000639a1'), ('00000000-0000-0000-0000-0000000639b1'),
  ('00000000-0000-0000-0000-0000000639c1'), ('00000000-0000-0000-0000-0000000639d1'),
  ('00000000-0000-0000-0000-0000000639f1');

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000639f1", "role": "authenticated",
    "app_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;
-- Bitwa PvP ze skutkami (wyzwalacz Elo jak po weryfikacji); zwraca id ataku.
create function pg_temp.fight(p_att uuid, p_def uuid, p_won boolean) returns uuid language plpgsql as $$
declare
  v uuid;
begin
  insert into public.attacks (attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot)
  values (p_att, p_def, 1, 1, '{}', '{}') returning id into v;
  update public.attacks set launched_at = now() where id = v;
  update public.attacks set status = 'finished', result = jsonb_build_object('won', p_won), finished_at = now(),
    outcome_applied_at = now()
  where id = v;
  return v;
end;
$$;
-- ustawienia z ADR 0099 i skrzynia z ADR 0095/0098 (gracz i admin nie wołają funkcji z `private`)
create function pg_temp.cfg() returns jsonb language sql as $$
  select '{"league_min": [900, 1050, 1150, 1250, 1400], "min_attacks": 10, "target_cap": 3,
    "activity_attacks": 3, "activity_days": 7, "top_league": 4, "top_count": 4, "elo_pair_cap": 3,
    "flag_wins": 5, "soft_reset": 0.3, "week_wins": 5, "week_crate_res": 300, "week_crate_gold": 20,
    "week_crate_days": 7, "league_gold": [0, 20, 30, 40, 50], "chest_res": 400, "chest_gold": 30,
    "chest_mult": [100, 120, 140, 160, 180, 200], "chest_days": 14, "general_league": 2, "slot_league": 3,
    "slot_days": 14, "top_reward": "ruler"}'::jsonb
$$;
create function pg_temp.rating(p_id uuid) returns integer language sql as $$
  select attack_rating from public.players where id = p_id
$$;

-- ---- przed sezonami ----
select is(private.elo_season(), 0, 'bez sezonów Elo jak dotąd');
update public.players set attack_rating = 1200 where id = '00000000-0000-0000-0000-0000000639a1';

-- ---- tworzenie: tylko admin ----
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000000639a1');
select throws_ok($$select public.admin_season_create(now(), now() + interval '42 days')$$, '42501', null,
  'gracz nie utworzy sezonu przez RPC');
select throws_ok($$insert into public.seasons (starts_at, ends_at) values (now(), now() + interval '42 days')$$,
  '42501', null, 'gracz nie utworzy sezonu przez REST');
select pg_temp.as_admin();
select throws_ok($$select public.admin_season_create(now() - interval '1 hour', now() + interval '42 days')$$,
  'P0001', 'bad_dates', 'start w przeszłości');
select throws_ok($$select public.admin_season_create(now(), now() + interval '20 hours')$$,
  'P0001', 'bad_dates', 'sezon krótszy niż doba');
select throws_ok($$select public.admin_season_create(now(), now() + interval '42 days', '{"min_attacks": 3}')$$,
  'P0001', 'bad_settings', 'niepełne ustawienia');
select is(public.admin_season_create(now(), now() + interval '42 days'), 1, 'admin tworzy Sezon 1');
select is((select settings from public.seasons where number = 1), pg_temp.cfg(),
  'pierwszy sezon z ustawieniami z ADR 0099');
select throws_ok($$select public.admin_season_create(now() + interval '50 days', now() + interval '92 days')$$,
  'P0001', 'season_open', 'naraz jeden otwarty sezon');
select results_eq($$select action, actor from public.season_audit where season = 1$$,
  $$values ('create'::text, '00000000-0000-0000-0000-0000000639f1'::uuid)$$, 'utworzenie w logu z adminem');

-- ---- gracz czyta sezon, nie zmienia go ----
select pg_temp.as_player('00000000-0000-0000-0000-0000000639a1');
select is((select count(*)::int from public.seasons), 1, 'gracz czyta sezony');
update public.seasons set ends_at = now() + interval '90 days' where number = 1;
select is((select ends_at from public.seasons where number = 1), now() + interval '42 days', 'gracz nie przesunie końca');
select throws_ok($$update public.seasons set begun_at = now() where number = 1$$, '42501', null,
  'gracz nie zapisze startu');
select throws_ok($$select public.admin_season_cancel(1)$$, '42501', null, 'gracz nie anuluje sezonu');
select is((select count(*)::int from public.season_audit), 0, 'gracz nie czyta logu');

-- ---- akcje admina ----
select pg_temp.as_admin();
select throws_ok($$select public.admin_season_set_end(1, now() + interval '10 hours')$$, 'P0001', 'bad_dates',
  'nowy koniec za mniej niż 25 h');
select lives_ok($$select public.admin_season_set_end(1, now() + interval '30 days')$$, 'przesunięcie końca');
select throws_ok($$select public.admin_season_set_end(2, now() + interval '30 days')$$, 'P0001', 'season_not_found',
  'nieznany sezon');
select throws_ok($$select public.admin_season_set_settings(1, '{"a": 1}')$$, 'P0001', 'bad_settings',
  'złe ustawienia');
select lives_ok($$select public.admin_season_set_settings(1, pg_temp.cfg()
    || '{"min_attacks": 3, "activity_attacks": 2, "flag_wins": 2}')$$, 'zmiana ustawień');
select results_eq($$select action from public.season_audit where season = 1 order by id$$,
  $$values ('create'::text), ('set_end'), ('settings')$$, 'akcje w logu');

-- ---- start sezonu (pg_cron) ----
reset role;
select pg_temp.as_server();
select private.season_tick();
select is(pg_temp.rating('00000000-0000-0000-0000-0000000639a1'), 1000, 'start pierwszego sezonu: wszyscy 1000');
select isnt((select begun_at from public.seasons where number = 1), null, 'start zapisany');
select is(private.elo_season(), 1, 'Elo w Sezonie 1');

-- ---- limit Elo pary {A, B} ----
select pg_temp.fight('00000000-0000-0000-0000-0000000639a1', '00000000-0000-0000-0000-0000000639b1', true);
select is(pg_temp.rating('00000000-0000-0000-0000-0000000639a1'), 1016, 'pierwsza wygrana A zmienia Elo');
select pg_temp.fight('00000000-0000-0000-0000-0000000639b1', '00000000-0000-0000-0000-0000000639a1', true);
select pg_temp.fight('00000000-0000-0000-0000-0000000639a1', '00000000-0000-0000-0000-0000000639b1', true);
select is((select attack_games from public.players where id = '00000000-0000-0000-0000-0000000639a1'), 2,
  'trzy bitwy pary liczą się w Elo');
select pg_temp.fight('00000000-0000-0000-0000-0000000639a1', '00000000-0000-0000-0000-0000000639b1', true);
select is((select attack_games from public.players where id = '00000000-0000-0000-0000-0000000639a1'), 2,
  'czwarta bitwa pary bez Elo');
select results_eq($$select elo_count, low_wins, high_wins from public.season_pairs where season = 1$$,
  $$values (3::smallint, 3::smallint, 1::smallint)$$, 'para: 3 zmiany Elo, wygrane obu stron');
select pg_temp.fight('00000000-0000-0000-0000-0000000639a1', '00000000-0000-0000-0000-0000000639c1', true);
select is((select attack_games from public.players where id = '00000000-0000-0000-0000-0000000639a1'), 3,
  'inna para dalej zmienia Elo');

-- ---- oznaczone pary ----
set local role authenticated;
select pg_temp.as_admin();
select results_eq($$select winner, loser, wins from public.admin_season_flags(1)$$,
  $$values ('00000000-0000-0000-0000-0000000639a1'::uuid, '00000000-0000-0000-0000-0000000639b1'::uuid, 3::smallint)$$,
  'admin widzi parę z 2+ wygranymi');
select pg_temp.as_player('00000000-0000-0000-0000-0000000639a1');
select throws_ok($$select * from public.admin_season_flags(1)$$, '42501', null, 'gracz nie widzi oznaczeń');
select is((select count(*)::int from public.season_pairs), 0, 'gracz nie czyta par');

-- ---- bitwy do rozliczenia (wstawione przed zamykaniem) ----
reset role;
select pg_temp.as_server();
-- A: 4 ataki na B w ostatnim tygodniu (liczą się 3); C: 3 ataki na B dawno (bez aktywności);
-- D: 3 ataki z niezgodną weryfikacją, B: porzucony atak na A
insert into public.attacks (attacker_id, defender_id, battle_seed, status, result, started_at, finished_at, verification)
select v.att::uuid, v.def::uuid, 1, v.status, '{"won": true}', now() - make_interval(days => v.d),
  now() - make_interval(days => v.d), v.ver
from (values
  ('00000000-0000-0000-0000-0000000639a1', '00000000-0000-0000-0000-0000000639b1', 'finished', 1, 'verified'),
  ('00000000-0000-0000-0000-0000000639a1', '00000000-0000-0000-0000-0000000639b1', 'finished', 2, 'pending'),
  ('00000000-0000-0000-0000-0000000639a1', '00000000-0000-0000-0000-0000000639b1', 'finished', 3, null),
  ('00000000-0000-0000-0000-0000000639a1', '00000000-0000-0000-0000-0000000639b1', 'finished', 4, 'verified'),
  ('00000000-0000-0000-0000-0000000639c1', '00000000-0000-0000-0000-0000000639b1', 'finished', 20, 'verified'),
  ('00000000-0000-0000-0000-0000000639c1', '00000000-0000-0000-0000-0000000639b1', 'finished', 21, 'verified'),
  ('00000000-0000-0000-0000-0000000639c1', '00000000-0000-0000-0000-0000000639b1', 'finished', 22, 'verified'),
  ('00000000-0000-0000-0000-0000000639d1', '00000000-0000-0000-0000-0000000639b1', 'finished', 1, 'mismatch'),
  ('00000000-0000-0000-0000-0000000639d1', '00000000-0000-0000-0000-0000000639b1', 'finished', 2, 'mismatch'),
  ('00000000-0000-0000-0000-0000000639d1', '00000000-0000-0000-0000-0000000639b1', 'finished', 3, 'mismatch'),
  ('00000000-0000-0000-0000-0000000639b1', '00000000-0000-0000-0000-0000000639a1', 'abandoned', 1, null)
) as v(att, def, status, d, ver);
update public.attacks set result = null, finished_at = null where status = 'abandoned'
  and attacker_id = '00000000-0000-0000-0000-0000000639b1';

-- ---- zamykanie ----
reset role;
select pg_temp.as_server();
update public.seasons set starts_at = now() - interval '30 days', ends_at = now() + interval '30 minutes' where number = 1;
select throws_ok($$select pg_temp.fight('00000000-0000-0000-0000-0000000639c1', '00000000-0000-0000-0000-0000000639d1', true)$$,
  'P0001', 'season_closing', 'godzinę przed końcem nie zaczyna się atak na gracza');
set local role authenticated;
select pg_temp.as_admin();
select throws_ok($$select public.admin_season_end_now(1)$$, 'P0001', 'too_late', 'zakończ teraz w trakcie zamykania');
select throws_ok($$select public.admin_season_set_settings(1, pg_temp.cfg())$$, 'P0001',
  'settings_frozen', 'ustawienia zamrożone');
select throws_ok($$select public.admin_season_set_end(1, now() + interval '30 days')$$, 'P0001', 'too_late',
  'przesunięcie za późno');

-- ---- rozliczenie ----
reset role;
select pg_temp.as_server();
update public.seasons set starts_at = now() - interval '30 days', ends_at = now() - interval '1 minute' where number = 1;
update public.players set attack_rating = 1300, defense_rating = 1000 where id = '00000000-0000-0000-0000-0000000639a1';
update public.players set attack_rating = 1000, defense_rating = 1420, defense_games = 1
  where id = '00000000-0000-0000-0000-0000000639c1';
update public.players set attack_rating = 900, defense_rating = 880 where id = '00000000-0000-0000-0000-0000000639b1';
select private.season_tick();

select results_eq($$select player_id, rating, league, demoted, attacks, eligible, top_place from public.season_results
    where season = 1 order by player_id$$,
  $$values
    ('00000000-0000-0000-0000-0000000639a1'::uuid, 1300, 4::smallint, false, 3::smallint, true, 2::smallint),
    ('00000000-0000-0000-0000-0000000639b1'::uuid, 900, 0::smallint, true, 0::smallint, false, null::smallint),
    ('00000000-0000-0000-0000-0000000639c1'::uuid, 1420, 4::smallint, true, 3::smallint, true, 1::smallint)$$,
  'ligi, spadek, ataki, minimum udziału i top 4');
select is((select count(*)::int from public.season_results where player_id = '00000000-0000-0000-0000-0000000639d1'),
  0, 'bez bitew w Elo i bez zaliczonych ataków: bez wyniku');
select results_eq($$select attack_rating, defense_rating, attack_games, defense_games from public.players
    where id in ('00000000-0000-0000-0000-0000000639a1', '00000000-0000-0000-0000-0000000639c1') order by id$$,
  $$values (1090, 1000, 0, 0), (1000, 1126, 0, 0)$$, 'miękki reset 0,3 i zerowanie bitew');
select is((select status from public.seasons where number = 1), 'settled', 'sezon rozliczony');
select is((select action from public.season_audit where season = 1 order by id desc limit 1), 'settle',
  'rozliczenie w logu');
select is(private.elo_season(), null, 'przerwa: Elo stoi');
select pg_temp.fight('00000000-0000-0000-0000-0000000639a1', '00000000-0000-0000-0000-0000000639d1', true);
select is(pg_temp.rating('00000000-0000-0000-0000-0000000639a1'), 1090, 'atak w przerwie bez zmiany Elo');

-- ---- odczyt wyników ----
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000000639a1');
select results_eq($$select player_id from public.season_results$$,
  $$values ('00000000-0000-0000-0000-0000000639a1'::uuid)$$, 'gracz czyta tylko swój wynik');
select throws_ok($$update public.season_results set league = 5$$, '42501', null, 'gracz nie zmieni ligi');
select pg_temp.as_admin();
select is((select count(*)::int from public.season_results), 3, 'admin czyta wszystkie wyniki');
select throws_ok($$select public.admin_season_cancel(1)$$, 'P0001', 'season_closed', 'rozliczonego się nie anuluje');

-- ---- kolejny sezon i anulowanie ----
select throws_ok($$select public.admin_season_create(now() + interval '1 day', now() + interval '43 days')$$,
  'P0001', 'break_too_short', 'przerwa krótsza niż 7 dni');
select is(public.admin_season_create(now() + interval '8 days', now() + interval '50 days'), 2, 'Sezon 2');
select is((select (settings ->> 'min_attacks')::int from public.seasons where number = 2), 3,
  'ustawienia z poprzedniego sezonu');
select lives_ok($$select public.admin_season_cancel(2)$$, 'anulowanie');
select is((select action from public.season_audit where season = 2 order by id desc limit 1), 'cancel',
  'anulowanie w logu');

-- ---- pg_cron i usunięcie konta ----
reset role;
select is((select schedule from cron.job where jobname = 'season_tick'), '* * * * *', 'cron co minutę');
select has_index('public', 'season_audit', 'season_audit_season_idx', 'indeks klucza obcego logu');
select has_index('public', 'season_pairs', 'season_pairs_low_idx', 'indeks klucza obcego pary');
delete from auth.users where id = '00000000-0000-0000-0000-0000000639a1';
select is((select count(*)::int from public.season_results where player_id = '00000000-0000-0000-0000-0000000639a1'),
  0, 'usunięcie konta kasuje wynik sezonu');

select * from finish();
rollback;
