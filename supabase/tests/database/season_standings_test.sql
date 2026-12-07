-- Testy tabeli sezonu dla panelu admina (#440), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: `admin_season_standings` woła tylko service_role (Edge Function `admin_seasons` sprawdza rolę admina),
-- gracz, admin z JWT i anon dostają 42501; zaplanowany sezon jest pusty, trwający liczy się na bieżąco tymi samymi
-- regułami co rozliczenie (liga po spadku, ataki, minimum udziału, top 4), a po rozliczeniu tabela czyta
-- `season_results` i pokazuje to samo; zły limit i nieznany sezon to błąd.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(13);

-- A = a1, B = b1, C = c1 (gracze), F = f1 (admin)
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000440a1'), ('00000000-0000-0000-0000-0000000440b1'),
  ('00000000-0000-0000-0000-0000000440c1'), ('00000000-0000-0000-0000-0000000440f1');
update public.players set nickname = 'Ala' where id = '00000000-0000-0000-0000-0000000440a1';
update public.players set nickname = 'Bolek' where id = '00000000-0000-0000-0000-0000000440b1';
update public.players set nickname = 'Cyryl' where id = '00000000-0000-0000-0000-0000000440c1';

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000440f1", "role": "authenticated",
    "app_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;

-- ---- zaplanowany sezon: pusto ----
select pg_temp.as_server();
insert into public.seasons (starts_at, ends_at) values (now() + interval '1 day', now() + interval '29 days');
set local role service_role;
select is((select count(*)::int from public.admin_season_standings(1)), 0, 'zaplanowany sezon: pusta tabela');
select throws_ok($$select * from public.admin_season_standings(1, 0)$$, 'P0001', 'bad_args', 'limit 0 odrzucony');
select throws_ok($$select * from public.admin_season_standings(1, 501)$$, 'P0001', 'bad_args', 'limit 501 odrzucony');
select throws_ok($$select * from public.admin_season_standings(9)$$, 'P0001', 'season_not_found', 'nieznany sezon');

-- ---- trwający sezon ----
reset role;
select pg_temp.as_server();
update public.seasons set starts_at = now() - interval '20 days', ends_at = now() + interval '8 days' where number = 1;
select private.season_tick();
-- A: 4 ataki na B w ostatnim tygodniu (liczą się 3, limit na cel); C: 3 ataki na B dawno (bez aktywności)
insert into public.attacks (attacker_id, defender_id, battle_seed, status, result, started_at, finished_at, verification)
select v.att::uuid, '00000000-0000-0000-0000-0000000440b1'::uuid, 1, 'finished', '{"won": true}',
  now() - make_interval(days => v.d), now() - make_interval(days => v.d), 'verified'
from (values
  ('00000000-0000-0000-0000-0000000440a1', 1), ('00000000-0000-0000-0000-0000000440a1', 2),
  ('00000000-0000-0000-0000-0000000440a1', 3), ('00000000-0000-0000-0000-0000000440a1', 4),
  ('00000000-0000-0000-0000-0000000440c1', 12), ('00000000-0000-0000-0000-0000000440c1', 13),
  ('00000000-0000-0000-0000-0000000440c1', 14)
) as v(att, d);
-- minimum udziału 3, żeby obaj atakujący weszli do top 4
update public.seasons set settings = jsonb_set(settings, '{min_attacks}', '3') where number = 1;
update public.players set attack_rating = 1300, defense_rating = 1000, attack_games = 4
  where id = '00000000-0000-0000-0000-0000000440a1';
update public.players set attack_rating = 900, defense_rating = 880, defense_games = 7
  where id = '00000000-0000-0000-0000-0000000440b1';
update public.players set attack_rating = 1000, defense_rating = 1420, attack_games = 3
  where id = '00000000-0000-0000-0000-0000000440c1';

set local role service_role;
create temp table live as
  select place, player_id, nickname, rating, attack_rating, defense_rating, league, demoted, attacks, eligible, top_place
  from public.admin_season_standings(1);
select results_eq($$select place, nickname, rating, league, demoted, attacks, eligible, top_place from live order by place$$,
  $$values
    (1, 'Cyryl'::text, 1420, 4::smallint, true, 3::smallint, true, 1::smallint),
    (2, 'Ala'::text, 1300, 4::smallint, false, 3::smallint, true, 2::smallint),
    (3, 'Bolek'::text, 900, 0::smallint, true, 0::smallint, false, null::smallint)$$,
  'trwający sezon: liga po spadku, ataki z limitem na cel, minimum udziału i top 4');
select results_eq($$select place, nickname from public.admin_season_standings(1, 2) order by place$$,
  $$values (1, 'Cyryl'::text), (2, 'Ala'::text)$$, 'limit obcina tabelę');

-- ---- uprawnienia ----
reset role;
set local role authenticated;
select pg_temp.as_admin();
select throws_ok($$select * from public.admin_season_standings(1)$$, '42501', null,
  'admin z JWT nie woła funkcji bezpośrednio (tylko przez Edge Function)');
select pg_temp.as_player('00000000-0000-0000-0000-0000000440a1');
select throws_ok($$select * from public.admin_season_standings(1)$$, '42501', null, 'gracz nie czyta tabeli sezonu');
select throws_ok($$select * from private.season_standing_rows(1, now())$$, '42501', null,
  'gracz nie woła funkcji z private');
reset role;
set local role anon;
select throws_ok($$select * from public.admin_season_standings(1)$$, '42501', null, 'anon nie czyta tabeli sezonu');

-- ---- po rozliczeniu ----
reset role;
select pg_temp.as_server();
-- koniec teraz: bitwy i okno aktywności te same co w podglądzie
update public.seasons set ends_at = now() where number = 1;
select private.season_tick();
select is((select status from public.seasons where number = 1), 'settled', 'sezon rozliczony');
select results_eq($$select player_id, rating, league, demoted, attacks, eligible, top_place from public.season_results
    where season = 1 order by player_id$$,
  $$select player_id, rating, league, demoted, attacks, eligible, top_place from live order by player_id$$,
  'rozliczenie daje to samo co podgląd trwającego sezonu');
set local role service_role;
select results_eq($$select place, player_id, nickname, rating, attack_rating, defense_rating, league, demoted, attacks,
    eligible, top_place from public.admin_season_standings(1) order by place$$,
  $$select place, player_id, nickname, rating, attack_rating, defense_rating, league, demoted, attacks, eligible,
    top_place from live order by place$$,
  'rozliczony sezon: tabela z wyników, Elo sprzed miękkiego resetu');

select * from finish();
rollback;
