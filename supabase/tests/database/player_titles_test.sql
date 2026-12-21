-- Testy tytułów gracza (#1292, #1293, ADR 0208, migracja `*_player_titles.sql`), uruchamiane przez
-- `supabase test db` (pgTAP).
-- Kryteria: katalog ma tytuły ligowe 0..5 i trzy specjalne (100 Wielki Tester, 101 Pionier, 102 Kronikarz) z nazwami
-- PL/EN i sposobem zdobycia. Rozliczenie sezonu daje graczowi z minimum udziału tytuł ligi i wszystkich niższych,
-- a w Sezonie 1 także Pioniera; bez minimum nic; drugie przyznanie niczego nie dubluje. Tytuł nie ma domyślnego:
-- bez wyboru brak klucza w pokazie. Wybór tylko z posiadanych (`reward_not_owned`), `p_title` tylko w miejscu
-- `player_title`, `hidden` zdejmuje tytuł, odebrany tytuł znika z pokazu i stanu. Stary tytuł ligi (`title_league`)
-- działa obok bez zmian. Gracz nie dopisze sobie tytułu ani wyboru i nie czyta cudzych tytułów. Nowy sezon i zerowanie
-- zamku tytułów nie zabierają, a usunięcie konta je kasuje.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(37);

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;
create function pg_temp.titles(p_id uuid) returns integer[] language sql as $$
  select coalesce(array_agg(e.item::integer order by e.item), '{}') from public.entitlements e
  where e.player_id = p_id and e.kind = 'player_title'
$$;

-- ---- katalog ----
select is((select array_agg(item::integer order by item) from public.cosmetic_items where kind = 'player_title'),
  '{0,1,2,3,4,5,100,101,102}'::integer[], 'katalog: tytuły ligowe 0..5 i specjalne 100..102');
select is((select name_pl || ' / ' || name_en from public.cosmetic_items where kind = 'player_title' and item = 0),
  'Pan Palisady / Lord of the Palisade', 'nazwa tytułu Drewnianej PL/EN');
select is((select name_pl || ' / ' || name_en from public.cosmetic_items where kind = 'player_title' and item = 5),
  'Władca Twierdz / Master of Fortresses', 'nazwa tytułu Cesarskiej PL/EN');
select is((select name_pl || ' / ' || name_en from public.cosmetic_items where kind = 'player_title' and item = 100),
  'Wielki Tester / Grand Tester', 'nazwa Wielkiego Testera PL/EN');
select ok((select bool_and(category = 'Tytuły' and subcategory = 'Ligowe' and obtained = '{league,admin}'::text[])
    from public.cosmetic_items where kind = 'player_title' and item <= 5),
  'tytuły ligowe: kategoria Tytuły, podkategoria Ligowe, z ligi i od admina');
select ok((select bool_and(subcategory = 'Specjalne' and obtained = '{admin}'::text[])
    from public.cosmetic_items where kind = 'player_title' and item in (100, 102)),
  'Wielki Tester i Kronikarz: tylko od admina');
select is((select subcategory || ' ' || obtained::text from public.cosmetic_items where kind = 'player_title' and item = 101),
  'Specjalne {league,admin}', 'Pionier: specjalny, z ligi (Sezon 1) i od admina');

-- ---- Sezon 1 rozliczony ----
select pg_temp.as_server();
insert into public.seasons (starts_at, ends_at) values (now() - interval '60 days', now() - interval '40 days');
select private.season_tick();

-- A = a1 (Złota z minimum), B = b1 (Kamienna z minimum), C = c1 (Żelazna bez minimum)
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000001292a1'), ('00000000-0000-0000-0000-0000001292b1'),
  ('00000000-0000-0000-0000-0000001292c1');
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000001292a1', 4242, 12,
  jsonb_build_object('profile', jsonb_build_object('castle_name', 'Gród')));
insert into public.season_results (season, player_id, rating, attack_rating, defense_rating, league, demoted, attacks,
  eligible)
values
  (1, '00000000-0000-0000-0000-0000001292a1', 1300, 1300, 1000, 4, false, 3, true),
  (1, '00000000-0000-0000-0000-0000001292b1', 1000, 1000, 1000, 1, false, 3, true),
  (1, '00000000-0000-0000-0000-0000001292c1', 1100, 1100, 1000, 2, false, 1, false);
select private.grant_season_rewards(1);

select is(pg_temp.titles('00000000-0000-0000-0000-0000001292a1'), '{0,1,2,3,4,101}'::integer[],
  'Złota w Sezonie 1: tytuły Złotej i niższych lig oraz Pionier');
select is(pg_temp.titles('00000000-0000-0000-0000-0000001292b1'), '{0,1,101}'::integer[],
  'Kamienna w Sezonie 1: Drewniana, Kamienna i Pionier');
select is(pg_temp.titles('00000000-0000-0000-0000-0000001292c1'), '{}'::integer[], 'bez minimum udziału nic');
select ok(not exists (select 1 from public.entitlements where kind = 'player_title' and source <> 'league'),
  'źródło tytułów z rozliczenia: liga');
select lives_ok($$select private.grant_season_rewards(1)$$, 'drugie przyznanie bez błędu');
select is((select count(*)::int from public.entitlements where kind = 'player_title'), 9,
  'drugie przyznanie niczego nie dubluje');

-- ---- klucz obcy do katalogu ----
select throws_ok($$insert into public.entitlements (player_id, kind, item, source)
    values ('00000000-0000-0000-0000-0000001292a1', 'player_title', 50, 'admin')$$, '23503', null,
  'tytułu spoza katalogu nie zapiszesz');

-- ---- pokaz bez wyboru: brak domyślnego ----
set local role service_role;
select ok(not (private.player_showcase('00000000-0000-0000-0000-0000001292a1') ? 'player_title'),
  'posiadany tytuł bez wyboru się nie pokazuje');
select is(private.player_showcase('00000000-0000-0000-0000-0000001292a1') -> 'title_league', '4'::jsonb,
  'stary tytuł ligi (Złoty) działa obok bez zmian');

-- ---- wybór ----
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000001292a1', 'player_title', null, null,
    null, null, null, 5)$$, 'P0001', 'reward_not_owned', 'tytułu spoza kolekcji nie wybierzesz');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000001292a1', 'ornament', null, null,
    null, null, null, 4)$$, 'P0001', 'bad_pick', 'tytuł tylko w miejscu player_title');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000001292a1', 'player_title', null, null,
    true, null, null, 4)$$, 'P0001', 'bad_pick', 'tytuł i hidden naraz to bad_pick');
select is(public.showcase_pick('00000000-0000-0000-0000-0000001292a1', 'player_title', null, null, null, null, null, 4)
    -> 'showcase' -> 'player_title', '4'::jsonb, 'wybrany tytuł w pokazie');
select is(public.showcase_state('00000000-0000-0000-0000-0000001292a1') -> 'player_titles', '[0, 1, 2, 3, 4, 101]'::jsonb,
  'stan: posiadane tytuły rosnąco');
select is(public.showcase_state('00000000-0000-0000-0000-0000001292a1') -> 'picks' -> 'player_title', '4'::jsonb,
  'stan: wybór tytułu');
select ok(not ((public.showcase_pick('00000000-0000-0000-0000-0000001292a1', 'player_title', null, null, true)
    -> 'showcase') ? 'player_title'), 'hidden zdejmuje tytuł');

-- admin nadaje Wielkiego Testera ścieżką panelu admina (cosmetics_grant), gracz go wybiera, admin odbiera
select is(public.cosmetics_grant(null, '00000000-0000-0000-0000-0000001292a1', 'player_title', 100, 'Testy zamkniete')
    -> 'entitlements' @> '[{"kind": "player_title", "item": 100, "source": "admin"}]'::jsonb, true,
  'cosmetics_grant nadaje tytuł od admina');
select throws_ok($$select public.cosmetics_grant(null, '00000000-0000-0000-0000-0000001292a1', 'player_title', 6,
    'Brak w katalogu')$$, 'P0001', 'not_grantable', 'cosmetics_grant: tytułu spoza katalogu nie nada');
select is(public.showcase_pick('00000000-0000-0000-0000-0000001292a1', 'player_title', null, null, null, null, null,
    100) -> 'showcase' -> 'player_title', '100'::jsonb, 'tytuł od admina można wybrać');
reset role;
delete from public.entitlements
where player_id = '00000000-0000-0000-0000-0000001292a1' and kind = 'player_title' and item = 100;
set local role service_role;
select ok(not (private.player_showcase('00000000-0000-0000-0000-0000001292a1') ? 'player_title'),
  'odebrany tytuł znika z pokazu');
select ok(not ((public.showcase_state('00000000-0000-0000-0000-0000001292a1') -> 'picks') ? 'player_title'),
  'odebrany tytuł znika z wyboru w stanie');
select is(public.showcase_pick('00000000-0000-0000-0000-0000001292a1', 'player_title', null, null, null, null, null, 3)
    -> 'showcase' -> 'player_title', '3'::jsonb, 'wybór innego posiadanego tytułu');

-- ---- uprawnienia ----
select set_config('test.expect', private.player_showcase('00000000-0000-0000-0000-0000001292a1')::text, true);
reset role;
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000001292a1');
select is(public.my_showcase(), current_setting('test.expect')::jsonb,
  'my_showcase daje to samo co private.player_showcase (z tytułem)');
select pg_temp.as_player('00000000-0000-0000-0000-0000001292b1');
select is((select count(*)::int from public.entitlements where player_id = '00000000-0000-0000-0000-0000001292a1'), 0,
  'obcy gracz nie czyta cudzych tytułów');
select throws_ok($$insert into public.entitlements (player_id, kind, item, source)
    values ('00000000-0000-0000-0000-0000001292b1', 'player_title', 5, 'league')$$, '42501', null,
  'gracz nie dopisze sobie tytułu');
reset role;
set local role anon;
select throws_ok($$select count(*) from public.entitlements where kind = 'player_title'$$, '42501', null,
  'anon nie czyta tytułów');
reset role;
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000001292b1');
select throws_ok($$update public.player_showcase_picks set player_title = 5$$, '42501', null,
  'gracz nie zmieni wyboru tytułu sam');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000001292b1', 'player_title', null, null,
    null, null, null, 1)$$, '42501', null, 'gracz nie woła showcase_pick');

-- ---- kolejny sezon i zerowanie zamku ----
reset role;
select pg_temp.as_server();
insert into public.seasons (starts_at, ends_at) values (now() - interval '30 days', now() - interval '2 days');
select private.season_tick();
select is(pg_temp.titles('00000000-0000-0000-0000-0000001292a1'), '{0,1,2,3,4,101}'::integer[],
  'nowy sezon i zerowanie zamku nie zabierają tytułów');

-- ---- usunięcie konta ----
delete from auth.users where id = '00000000-0000-0000-0000-0000001292a1';
select ok(not exists (select 1 from public.entitlements where player_id = '00000000-0000-0000-0000-0000001292a1')
  and not exists (select 1 from public.player_showcase_picks where player_id = '00000000-0000-0000-0000-0000001292a1'),
  'tytuły i wybór kasują się z kontem');

select * from finish();
rollback;
