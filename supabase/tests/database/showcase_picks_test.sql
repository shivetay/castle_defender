-- Testy Skarbca (#832, migracja `*_showcase_picks.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: bez wyboru pokaz jak dotąd (herb i odznaka z ostatniego sezonu, tytuł, najwyższy wariant proporca);
-- gracz wybiera herb, odznakę (liga, „Pionier”, top 10 PvE), ukrywa tytuł i wybiera proporzec tylko spośród
-- posiadanych nagród, a nagroda spoza kolekcji to `reward_not_owned`. Wybór zmienia pokaz w `private.player_showcase`
-- i `public.my_showcase`. Gracz czyta tylko swoje wybory, nie zapisze ich sam i nie woła `showcase_pick`; anon nic.
-- Wybory kasują się z kontem.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(36);

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;

-- ---- dwa rozliczone sezony i nagrody wpisane wprost ----
select pg_temp.as_server();
insert into public.seasons (starts_at, ends_at) values (now() - interval '60 days', now() - interval '40 days');
select private.season_tick();
insert into public.seasons (starts_at, ends_at) values (now() - interval '30 days', now() - interval '2 days');
select private.season_tick();
select is((select count(*)::int from public.seasons where status = 'settled'), 2, 'dwa sezony rozliczone');

-- A: Sezon 1 Stalowa z Pionierem, Sezon 2 Złota z tytułem i top 10 PvE epoki II; B: Sezon 2 Kamienna
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000832a1'), ('00000000-0000-0000-0000-0000000832b1');
insert into public.player_rewards (player_id, season, kind, league, age, unit)
select '00000000-0000-0000-0000-0000000832a1'::uuid, v.season, v.kind, v.league, v.age, v.unit
from (values
  (1, 'crest', 3::smallint, null::smallint, null::smallint),
  (1, 'league_badge', 3::smallint, null, null),
  (1, 'pioneer', null, null, null),
  (1, 'legacy_unit', 3::smallint, null, 38::smallint),
  (2, 'crest', 4::smallint, null, null),
  (2, 'league_badge', 4::smallint, null, null),
  (2, 'title', 4::smallint, null, null),
  (2, 'legacy_unit', 4::smallint, null, 38::smallint),
  (2, 'pve_top10', null, 1::smallint, null)
) as v(season, kind, league, age, unit);
insert into public.player_rewards (player_id, season, kind, league) values
  ('00000000-0000-0000-0000-0000000832b1', 2, 'crest', 1), ('00000000-0000-0000-0000-0000000832b1', 2, 'league_badge', 1);

-- ---- pokaz bez wyboru ----
set local role service_role;
select is(private.player_showcase('00000000-0000-0000-0000-0000000832a1'),
  '{"crest_season": 2, "crest_league": 4, "badge_league": 4, "pennant_league": 4, "title_league": 4,
    "legacy": {"38": 4}}'::jsonb, 'bez wyboru: ostatni herb i odznaka ligi, tytuł, najwyższy wariant proporca');

select is(private.player_showcase('00000000-0000-0000-0000-0000000832b1'),
  '{"crest_season": 2, "crest_league": 1, "badge_league": 1, "pennant_league": 1}'::jsonb,
  'bez wyboru „Pionier” i top 10 PvE nie zastępują odznaki ligi');

-- ---- herb ----
select is((public.showcase_pick('00000000-0000-0000-0000-0000000832a1', 'crest', null, 1) -> 'showcase') - 'legacy',
  '{"crest_season": 1, "crest_league": 3, "badge_league": 4, "pennant_league": 4, "title_league": 4}'::jsonb,
  'herb z Sezonu 1; proporzec na Dworze zostaje z ostatniego sezonu');
select throws_ok($$select (public.showcase_pick('00000000-0000-0000-0000-0000000832b1', 'crest', null, 1) -> 'showcase')$$,
  'P0001', 'reward_not_owned', 'herbu spoza kolekcji nie wybierzesz');
select throws_ok($$select (public.showcase_pick('00000000-0000-0000-0000-0000000832a1', 'crest', 'crest', 1) -> 'showcase')$$,
  'P0001', 'bad_pick', 'herb bez rodzaju');

-- ---- odznaka ----
select is((public.showcase_pick('00000000-0000-0000-0000-0000000832a1', 'badge', 'pioneer', 1) -> 'showcase')
    - 'legacy' - 'crest_season' - 'crest_league' - 'pennant_league' - 'title_league',
  '{"badge_kind": "pioneer"}'::jsonb, 'odznaka „Pionier” zamiast ligi');
select is((public.showcase_pick('00000000-0000-0000-0000-0000000832a1', 'badge', 'pve_top10', 2) -> 'showcase')
    - 'legacy' - 'crest_season' - 'crest_league' - 'pennant_league' - 'title_league',
  '{"badge_kind": "pve_top10", "badge_age": 1}'::jsonb, 'odznaka top 10 PvE z epoką');
select is((public.showcase_pick('00000000-0000-0000-0000-0000000832a1', 'badge', 'league_badge', 1) -> 'showcase')
    - 'legacy' - 'crest_season' - 'crest_league' - 'pennant_league' - 'title_league',
  '{"badge_league": 3}'::jsonb, 'odznaka ligi z Sezonu 1');
select throws_ok($$select (public.showcase_pick('00000000-0000-0000-0000-0000000832b1', 'badge', 'pioneer', 1) -> 'showcase')$$,
  'P0001', 'reward_not_owned', 'odznaki spoza kolekcji nie wybierzesz');
select throws_ok($$select (public.showcase_pick('00000000-0000-0000-0000-0000000832a1', 'badge', 'crest', 1) -> 'showcase')$$,
  'P0001', 'bad_pick', 'herb to nie odznaka');
select throws_ok($$select (public.showcase_pick('00000000-0000-0000-0000-0000000832a1', 'badge', 'pioneer') -> 'showcase')$$,
  'P0001', 'bad_pick', 'odznaka bez sezonu');

-- ---- tytuł ----
select ok(not ((public.showcase_pick('00000000-0000-0000-0000-0000000832a1', 'title', null, null, true) -> 'showcase')
  ? 'title_league'), 'ukryty tytuł znika z pokazu');
select is((public.showcase_pick('00000000-0000-0000-0000-0000000832a1', 'title', null, null, false) -> 'showcase') -> 'title_league',
  '4'::jsonb, 'pokazany tytuł wraca');
select throws_ok($$select (public.showcase_pick('00000000-0000-0000-0000-0000000832a1', 'title') -> 'showcase')$$,
  'P0001', 'bad_pick', 'tytuł bez pokaż/ukryj');

-- ---- proporzec jednostki dziedzictwa ----
select is((public.showcase_pick('00000000-0000-0000-0000-0000000832a1', 'pennant', null, 1) -> 'showcase') -> 'legacy',
  '{"38": 3}'::jsonb, 'proporzec Harcownika z Sezonu 1 (Stalowa)');
select throws_ok($$select (public.showcase_pick('00000000-0000-0000-0000-0000000832b1', 'pennant', null, 2) -> 'showcase')$$,
  'P0001', 'reward_not_owned', 'proporca bez jednostki nie wybierzesz');

-- ---- inne ----
select throws_ok($$select (public.showcase_pick('00000000-0000-0000-0000-0000000832a1', 'trophy', null, 1) -> 'showcase')$$,
  'P0001', 'bad_pick', 'nieznane miejsce');
select throws_ok($$select (public.showcase_pick('00000000-0000-0000-0000-0000000832ff', 'crest') -> 'showcase')$$,
  'P0001', 'player_not_found', 'nieznany gracz');
select is((public.showcase_pick('00000000-0000-0000-0000-0000000832b1', 'crest', null, 2) -> 'showcase') -> 'crest_season', '2'::jsonb,
  'B wybiera swój herb');
select is((public.showcase_pick('00000000-0000-0000-0000-0000000832a1', 'crest') -> 'showcase') -> 'crest_season', '2'::jsonb,
  'herb bez sezonu wraca do domyślnego');

-- ---- stan Skarbca ----
select is(public.showcase_state('00000000-0000-0000-0000-0000000832a1') -> 'crests', '[[2, 4], [1, 3]]'::jsonb,
  'stan: herby od najnowszego');
select is(public.showcase_state('00000000-0000-0000-0000-0000000832a1') -> 'badges',
  '[{"kind": "league_badge", "season": 2, "league": 4}, {"kind": "pve_top10", "season": 2, "age": 1},
    {"kind": "league_badge", "season": 1, "league": 3}, {"kind": "pioneer", "season": 1}]'::jsonb,
  'stan: odznaki ligi, Pionier i top 10 PvE');
select is(public.showcase_state('00000000-0000-0000-0000-0000000832a1') - 'crests' - 'badges' - 'showcase',
  '{"title": {"season": 2, "league": 4}, "legacy": [{"season": 2, "unit": 38, "league": 4},
    {"season": 1, "unit": 38, "league": 3}], "portrait_sets": [], "portrait_ornaments": [], "player_titles": [], "ruler_portraits": [],
    "picks": {"badge_kind": "league_badge",
    "badge_season": 1, "title_hidden": false, "portrait_hidden": false}, "legacy_picks": {"38": 1}, "castle_flags": []}'::jsonb,
  'stan: tytuł, który obowiązuje, jednostki dziedzictwa i wybory');
select is(public.showcase_state('00000000-0000-0000-0000-0000000832b1') - 'crests' - 'badges' - 'showcase',
  '{"title": null, "legacy": [], "portrait_sets": [], "portrait_ornaments": [], "player_titles": [], "ruler_portraits": [], "picks": {"crest_season": 2,
    "title_hidden": false,
    "portrait_hidden": false}, "legacy_picks": {}, "castle_flags": []}'::jsonb,
  'stan B: bez tytułu i jednostek');

-- ---- uprawnienia ----
select set_config('test.expect', private.player_showcase('00000000-0000-0000-0000-0000000832a1')::text, true);
reset role;
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000000832a1');
select is(public.my_showcase(), current_setting('test.expect')::jsonb,
  'my_showcase daje to samo co private.player_showcase');
select pg_temp.as_player('00000000-0000-0000-0000-0000000832a1');
select is((select count(*)::int from public.player_showcase_picks), 1, 'gracz czyta tylko swój wybór');
select is((select count(*)::int from public.player_legacy_picks), 1, 'gracz czyta tylko swój proporzec');
select throws_ok($$update public.player_showcase_picks set crest_season = 1$$, '42501', null,
  'gracz nie zmieni wyboru sam');
select throws_ok($$insert into public.player_legacy_picks (player_id, unit, season)
    values ('00000000-0000-0000-0000-0000000832a1', 38, 2)$$, '42501', null, 'gracz nie dopisze proporca sam');
select throws_ok($$delete from public.player_showcase_picks$$, '42501', null, 'gracz nie skasuje wyboru');
select throws_ok($$select (public.showcase_pick('00000000-0000-0000-0000-0000000832a1', 'crest', null, 1) -> 'showcase')$$,
  '42501', null, 'gracz nie woła showcase_pick');
select throws_ok($$select public.showcase_state('00000000-0000-0000-0000-0000000832b1')$$,
  '42501', null, 'gracz nie czyta cudzego stanu Skarbca');
reset role;
set local role anon;
select throws_ok($$select * from public.player_showcase_picks$$, '42501', null, 'anon nie czyta wyborów');
select throws_ok($$select * from public.player_legacy_picks$$, '42501', null, 'anon nie czyta proporców');

-- ---- usunięcie konta ----
reset role;
select pg_temp.as_server();
delete from auth.users where id = '00000000-0000-0000-0000-0000000832a1';
select is((select count(*)::int from public.player_showcase_picks p
    where p.player_id = '00000000-0000-0000-0000-0000000832a1')
  + (select count(*)::int from public.player_legacy_picks p where p.player_id = '00000000-0000-0000-0000-0000000832a1'),
  0, 'wybory kasują się z kontem');

select * from finish();
rollback;
