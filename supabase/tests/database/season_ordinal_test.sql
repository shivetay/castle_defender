-- Nagrody Sezonu 1 po anulowanym sezonie próbnym (LEKCJE, L35, migracja `*_first_real_season.sql`), `supabase test db` (pgTAP).
-- Kryteria: anulowany sezon zużywa numer, ale się nie liczy: Pionier (odznaka i tytuł 101) i Harcownik są za pierwszy
-- nieanulowany sezon (numer 2), a za następny już nie; bez minimum udziału nic; gracz nie woła funkcji serwera.
-- `season_me` podaje numery anulowanych, a listy o drafcie mają numer bez nich.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(13);

create function pg_temp.first_season_loot(p_id uuid) returns text[] language sql as $$
  select coalesce(array_agg(x order by x), '{}') from (
    select kind || ':' || season as x from public.player_rewards where player_id = p_id and kind in ('pioneer', 'legacy_unit')
    union all
    select kind || ':' || item from public.entitlements where player_id = p_id and kind = 'player_title' and item = 101) t
$$;

-- A i B: Złota z minimum (A w sezonie 2, B dopiero w 3), C: Złota bez minimum
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000035a1'), ('00000000-0000-0000-0000-0000000035b1'),
  ('00000000-0000-0000-0000-0000000035c1');
-- gotowa historia sezonów; reguły zmian (`seasons_guard`) pilnują tylko nowych
set local session_replication_role = replica;
insert into public.seasons (number, starts_at, ends_at, status, settings, begun_at, settled_at)
select v.number, now() - make_interval(days => v.ago), now() - make_interval(days => v.ago - 10), v.status,
  private.season_default_settings(), now() - make_interval(days => v.ago),
  case when v.status = 'settled' then now() - make_interval(days => v.ago - 10) end
from (values (1, 90, 'cancelled'), (2, 60, 'settled'), (3, 30, 'settled')) as v (number, ago, status);
set local session_replication_role = origin;
insert into public.season_results (season, player_id, rating, attack_rating, defense_rating, league, demoted, attacks,
  eligible)
values
  (2, '00000000-0000-0000-0000-0000000035a1', 1300, 1300, 1000, 4, false, 10, true),
  (2, '00000000-0000-0000-0000-0000000035c1', 1300, 1300, 1000, 4, false, 1, false),
  (3, '00000000-0000-0000-0000-0000000035a1', 1300, 1300, 1000, 4, false, 10, true),
  (3, '00000000-0000-0000-0000-0000000035b1', 1300, 1300, 1000, 4, false, 10, true);

select is(array(select private.season_ordinal(n) from generate_series(1, 3) n), '{0,1,2}'::integer[],
  'anulowany sezon się nie liczy');
select private.grant_season_rewards(2);
select private.grant_season_rewards(3);
select lives_ok($$select private.grant_season_rewards(2)$$, 'drugie przyznanie tego samego sezonu bez błędu');
select is(pg_temp.first_season_loot('00000000-0000-0000-0000-0000000035a1'),
  '{legacy_unit:2,pioneer:2,player_title:101}'::text[], 'pierwszy nieanulowany sezon daje Pioniera i Harcownika, raz');
select is((select unit from public.player_rewards where player_id = '00000000-0000-0000-0000-0000000035a1'
    and kind = 'legacy_unit'), 38::smallint, 'jednostka dziedzictwa to Harcownik');
select is(pg_temp.first_season_loot('00000000-0000-0000-0000-0000000035b1'), '{}'::text[], 'następny sezon już nie');
select is(pg_temp.first_season_loot('00000000-0000-0000-0000-0000000035c1'), '{}'::text[], 'bez minimum udziału nic');
select ok(exists (select 1 from public.player_rewards where player_id = '00000000-0000-0000-0000-0000000035b1'
    and season = 3 and kind = 'crest'), 'zwykłe nagrody następnego sezonu zostają');

-- ---- numer dla gracza ----
select is(public.season_me('00000000-0000-0000-0000-0000000035a1') -> 'cancelled', '[1]'::jsonb,
  'season_me: numery anulowanych sezonów');
select is(public.season_me('00000000-0000-0000-0000-0000000035a1') -> 'last_settled', '3'::jsonb,
  'season_me: numer sezonu z serwera zostaje kluczem');
update public.season_results set top_place = 1
  where season = 3 and player_id = '00000000-0000-0000-0000-0000000035a1';
select private.season_draft_tick();
select ok((select body like '%Sezonu 2.%' and body_en like '%Season 2.%' from public.mail_messages
    where recipient_id = '00000000-0000-0000-0000-0000000035a1' and title = 'Draft władców'),
  'list o drafcie: Sezon 2, choć numer na serwerze to 3');
select private.season_draft_tick();
select ok((select body like '%Sezonu 2 %' and body_en like '%Season 2 %' from public.mail_messages
    where recipient_id = '00000000-0000-0000-0000-0000000035a1' and title = 'Nowy władca'),
  'list ze zdobytym władcą: Sezon 2');

set local role authenticated;
select throws_ok($$select private.season_ordinal(1)$$, '42501', null, 'gracz nie woła licznika sezonów');
select throws_ok($$select private.grant_season_rewards(2)$$, '42501', null, 'ani nagród');
reset role;

select * from finish();
rollback;
