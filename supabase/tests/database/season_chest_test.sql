-- Testy skrzyni na nowy sezon i skrzyni powitalnej (#815, ADR 0095, ADR 0098), uruchamiane przez `supabase test db`
-- (pgTAP). Kryteria: paczka 1 od razu, paczki 2 i 3 po dobie i dwóch (czas przesuwa `chest_from`, bo `now()` stoi
-- w transakcji), mnożnik według ligi z ostatniego rozliczonego sezonu, darmowy generał od Żelaznej i miejsce
-- w kolejce od Stalowej; bez minimum udziału, bez wyniku i w Sezonie 1 skrzynia powitalna bez nagród tempa; nowe
-- konto w sezonie; bez drugiej wypłaty; ustawienia i ich walidacja; gracz czyta tylko swój wiersz i niczego nie
-- zmieni; usunięcie konta kasuje wiersz.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(35);

-- A Cesarska, B Żelazna, C Stalowa, D Złota bez minimum udziału, E bez wyniku, F nowe konto w Sezonie 2
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000815a1'), ('00000000-0000-0000-0000-0000000815b1'),
  ('00000000-0000-0000-0000-0000000815c1'), ('00000000-0000-0000-0000-0000000815d1'),
  ('00000000-0000-0000-0000-0000000815e1');

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;
create function pg_temp.chest(p_id uuid, p_title text) returns integer[] language sql as $$
  select reward from public.mail_messages where recipient_id = p_id and title = p_title
$$;
create function pg_temp.chests(p_id uuid) returns integer language sql as $$
  select count(*)::integer from public.mail_messages where recipient_id = p_id and title like 'Skrzynia%'
$$;
-- doba mija dla wszystkich paczek sezonu
create function pg_temp.next_day(p_season integer) returns void language sql as $$
  update public.season_perks set chest_from = chest_from - interval '1 day' where season = p_season;
  select private.season_tick();
$$;

-- ---- ustawienia ----
select ok(private.season_settings_ok(private.season_default_settings()), 'domyślne ustawienia ze skrzynią');
select is(private.season_default_settings() -> 'chest_mult', '[100, 120, 140, 160, 180, 200]'::jsonb,
  'mnożniki skrzyni z ADR 0095');
select ok(not private.season_settings_ok(private.season_default_settings() || '{"chest_mult": [100, 120]}'),
  'mnożnik dla sześciu lig');
select ok(not private.season_settings_ok(private.season_default_settings() || '{"chest_mult": [100, 120, 140, 160, 180, 501]}'),
  'mnożnik mieści się w limicie poczty');
select ok(not private.season_settings_ok(private.season_default_settings() || '{"chest_res": 1001}'),
  'surowce skrzyni w limicie');
select ok(not private.season_settings_ok(private.season_default_settings() - 'slot_days'), 'brak klucza');

-- ---- Sezon 1: wszyscy dostają skrzynię powitalną ----
select pg_temp.as_server();
insert into public.seasons (starts_at, ends_at) values (now() - interval '50 days', now() - interval '1 minute');
select private.season_tick();
select is((select status from public.seasons where number = 1), 'settled', 'Sezon 1 rozliczony w tym samym ticku');
select results_eq($$select welcome, league, chest_mult, free_general, extra_slot_until from public.season_perks
    where season = 1 and player_id = '00000000-0000-0000-0000-0000000815a1'$$,
  $$values (true, 0::smallint, 100::smallint, false, null::timestamptz)$$, 'Sezon 1: skrzynia powitalna');
select is(pg_temp.chest('00000000-0000-0000-0000-0000000815a1', 'Skrzynia powitalna 1/3'), '{400, 400, 400, 30}',
  'paczka 1 od razu');

-- wyniki Sezonu 1 (rozliczenie liczy je z bitew; tu wprost)
insert into public.season_results (season, player_id, rating, attack_rating, defense_rating, league, demoted, attacks,
  eligible) values
  (1, '00000000-0000-0000-0000-0000000815a1', 1450, 1450, 1000, 5, false, 30, true),
  (1, '00000000-0000-0000-0000-0000000815b1', 1100, 1100, 1000, 2, false, 12, true),
  (1, '00000000-0000-0000-0000-0000000815c1', 1200, 1200, 1000, 3, false, 12, true),
  (1, '00000000-0000-0000-0000-0000000815d1', 1300, 1300, 1000, 4, false, 4, false);

-- ---- Sezon 2 ----
insert into public.seasons (starts_at, ends_at) values (now(), now() + interval '42 days');
select private.season_tick();
select results_eq($$select welcome, league, chest_mult, free_general, extra_slot_until from public.season_perks
    where season = 2 and player_id = '00000000-0000-0000-0000-0000000815a1'$$,
  $$select false, 5::smallint, 200::smallint, true, begun_at + interval '14 days' from public.seasons where number = 2$$,
  'Cesarska: ×2,0, generał i miejsce w kolejce na 14 dni sezonu');
select results_eq($$select free_general, extra_slot_until is null from public.season_perks
    where season = 2 and player_id = '00000000-0000-0000-0000-0000000815b1'$$,
  $$values (true, true)$$, 'Żelazna: generał bez miejsca w kolejce');
select results_eq($$select chest_mult, free_general, extra_slot_until is not null from public.season_perks
    where season = 2 and player_id = '00000000-0000-0000-0000-0000000815c1'$$,
  $$values (160::smallint, true, true)$$, 'Stalowa: ×1,6, generał i miejsce w kolejce');
select results_eq($$select welcome, league, chest_mult, free_general, extra_slot_until from public.season_perks
    where season = 2 and player_id = '00000000-0000-0000-0000-0000000815d1'$$,
  $$values (true, 0::smallint, 100::smallint, false, null::timestamptz)$$,
  'Złota bez minimum udziału: tylko skrzynia powitalna');
select is((select welcome from public.season_perks where season = 2 and player_id = '00000000-0000-0000-0000-0000000815e1'),
  true, 'bez wyniku: skrzynia powitalna');
select is(pg_temp.chest('00000000-0000-0000-0000-0000000815a1', 'Skrzynia sezonu 1/3'), '{400, 400, 400, 30}',
  'paczka 1 taka sama dla każdej ligi');
select is(pg_temp.chest('00000000-0000-0000-0000-0000000815d1', 'Skrzynia powitalna 1/3'), '{400, 400, 400, 30}',
  'paczka 1 skrzyni powitalnej');
select is((select expires_at from public.mail_messages
    where recipient_id = '00000000-0000-0000-0000-0000000815a1' and title = 'Skrzynia sezonu 1/3'),
  now() + interval '14 days', 'paczka ważna 14 dni');
select is(pg_temp.chest('00000000-0000-0000-0000-0000000815a1', 'Skrzynia sezonu 2/3'), null,
  'paczka 2 nie przychodzi pierwszego dnia');

-- ---- dzień 2 i 3 ----
select pg_temp.next_day(2);
select is(pg_temp.chest('00000000-0000-0000-0000-0000000815a1', 'Skrzynia sezonu 2/3'), '{800, 800, 800, 60}',
  'paczka 2 Cesarskiej ×2,0');
select is(pg_temp.chest('00000000-0000-0000-0000-0000000815b1', 'Skrzynia sezonu 2/3'), '{560, 560, 560, 42}',
  'paczka 2 Żelaznej ×1,4');
select is(pg_temp.chest('00000000-0000-0000-0000-0000000815a1', 'Skrzynia sezonu 3/3'), null,
  'paczka 3 dopiero trzeciego dnia');
select pg_temp.next_day(2);
select is(pg_temp.chest('00000000-0000-0000-0000-0000000815a1', 'Skrzynia sezonu 3/3'), '{800, 800, 800, 60}',
  'paczka 3 Cesarskiej');
select is(pg_temp.chest('00000000-0000-0000-0000-0000000815d1', 'Skrzynia powitalna 3/3'), '{400, 400, 400, 30}',
  'paczka 3 skrzyni powitalnej ×1,0');
select pg_temp.next_day(2);
select is(pg_temp.chests('00000000-0000-0000-0000-0000000815a1'), 4,
  'bez drugiej wypłaty (1 z rozliczonego Sezonu 1, 3 z Sezonu 2)');

-- ---- nowe konto w trakcie sezonu ----
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000815f1');
select private.season_tick();
select results_eq($$select welcome, free_general from public.season_perks
    where season = 2 and player_id = '00000000-0000-0000-0000-0000000815f1'$$,
  $$values (true, false)$$, 'nowe konto: skrzynia powitalna');
select is(pg_temp.chests('00000000-0000-0000-0000-0000000815f1'), 1, 'nowe konto: paczka 1 od razu, reszta później');

-- ---- gracz ----
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000000815a1');
select is((select count(*)::int from public.season_perks), 2, 'gracz czyta swoje wiersze z obu sezonów');
select is((select count(*)::int from public.mail_inbox() where title like 'Skrzynia sezonu%'), 3,
  'gracz widzi paczki w poczcie');
select is((select count(*)::int from public.mail_inbox() where title_en like 'Season chest %/3'
    and body_en like '%Claim it once you have room in storage.'), 3, 'paczki także po angielsku');
select throws_ok($$update public.season_perks set free_general = true, chest_mult = 500$$, '42501', null,
  'gracz nie zmieni uprawnień');
select throws_ok($$insert into public.season_perks (season, player_id, league, welcome, chest_mult, chest_from,
    free_general) values (1, '00000000-0000-0000-0000-0000000815a1', 5, false, 500, now(), true)$$, '42501', null,
  'gracz nie dopisze uprawnień');
select throws_ok($$select private.season_chest_grant(2, '00000000-0000-0000-0000-0000000815a1')$$, '42501', null,
  'gracz nie wywoła przyznania');
select pg_temp.as_player('00000000-0000-0000-0000-0000000815e1');
select is((select count(*)::int from public.season_perks where player_id = '00000000-0000-0000-0000-0000000815a1'), 0,
  'obcy gracz nie czyta cudzych uprawnień');
set local role anon;
select throws_ok($$select * from public.season_perks$$, '42501', null, 'anon nie czyta uprawnień');

-- ---- usunięcie konta ----
reset role;
select pg_temp.as_server();
delete from auth.users where id = '00000000-0000-0000-0000-0000000815a1';
select is((select count(*)::int from public.season_perks where player_id = '00000000-0000-0000-0000-0000000815a1'), 0,
  'usunięcie konta kasuje uprawnienia');

select * from finish();
rollback;
