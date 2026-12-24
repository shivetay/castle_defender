-- Testy ozdób pod portretem i katalogu kosmetyki (#60, ADR 0158, migracja `*_portrait_ornaments.sql`), uruchamiane
-- przez `supabase test db` (pgTAP).
-- Kryteria: katalog `public.cosmetic_items` ma zestawy ligowe 0..5 i trzy ozdoby z kategoriami, podkategoriami,
-- nazwami i sposobem zdobycia; czyta go tylko admin (i serwer), gracz nie widzi wierszy, anon nic; nikt poza
-- migracją go nie zapisze. Odblokowanie spoza katalogu się nie zapisze (klucz obcy). Rozliczenie sezonu ozdób nie
-- daje. Ozdoba nie ma domyślnej: bez wyboru brak klucza w pokazie; wybór tylko z posiadanych (`reward_not_owned`),
-- `hidden` zdejmuje ozdobę, odebrana ozdoba znika z pokazu; ozdoba łączy się z zestawem portretu. Gracz nie dopisze
-- sobie ozdoby ani wyboru. Ozdoby i wybór kasują się z kontem.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(50);

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000061f1", "role": "authenticated",
    "app_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;
create function pg_temp.ornaments(p_id uuid) returns integer[] language sql as $$
  select coalesce(array_agg(e.item::integer order by e.item), '{}') from public.entitlements e
  where e.player_id = p_id and e.kind = 'portrait_ornament'
$$;

-- ---- katalog ----
-- 6 ligowych i 10 ze sklepu (#1069, `*_shop_cosmetics.sql`, test w `shop_cosmetics_test.sql`; wikingowie w `viking_looks_test.sql`)
select is((select count(*)::int from public.cosmetic_items where kind = 'portrait_set' and item <= 15), 16, 'katalog: 16 zestawów');
select is((select array_agg(item::integer order by item) from public.cosmetic_items
    where kind = 'portrait_set' and subcategory = 'Ligowe'),
  '{0,1,2,3,4,5}'::integer[], 'katalog: zestawy ligowe 0..5');
select ok((select bool_and(category = 'Zestawy portretu' and subcategory = 'Ligowe'
    and obtained = '{league,admin}'::text[]) from public.cosmetic_items where kind = 'portrait_set' and item <= 5),
  'zestawy: kategoria Zestawy portretu, podkategoria Ligowe, z ligi i od admina');
select is((select name_pl || ' / ' || name_en from public.cosmetic_items where kind = 'portrait_set' and item = 0),
  'Zestaw ligi Drewnianej / Wooden League set', 'nazwa zestawu Drewnianej PL/EN');
select is((select name_pl || ' / ' || name_en from public.cosmetic_items where kind = 'portrait_set' and item = 5),
  'Zestaw ligi Cesarskiej / Imperial League set', 'nazwa zestawu Cesarskiej PL/EN');
select is((select array_agg(subcategory || ':' || name_pl || ':' || name_en order by item) from public.cosmetic_items
    where kind = 'portrait_ornament' and item <= 2),
  array['Rogi:Skrzyżowane rogi:Crossed horns', 'Flagi:Skrzyżowane flagi:Crossed flags',
    'Trąby:Skrzyżowane trąby:Crossed trumpets'], 'ozdoby: rogi 0, flagi 1, trąby 2');
select ok((select bool_and(category = 'Ozdoby pod portretem' and obtained = '{shop,admin}'::text[])
    from public.cosmetic_items where kind = 'portrait_ornament' and item <= 2),
  'ozdoby: kategoria Ozdoby pod portretem, tylko sklep i admin');
select throws_ok($$insert into public.cosmetic_items (kind, item, category, subcategory, name_pl, name_en, obtained)
    values ('portrait_ornament', 200, 'Ozdoby pod portretem', 'Rogi', 'X', 'X', '{season}')$$, '23514', null,
  'sposób zdobycia tylko league, shop, admin');

-- ---- Sezon 1 rozliczony: ozdoby za ligę nie ma ----
select pg_temp.as_server();
insert into public.seasons (starts_at, ends_at) values (now() - interval '60 days', now() - interval '40 days');
select private.season_tick();

-- A = a1 (Cesarska z minimum), B = b1 (bez nagród)
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000061a1'), ('00000000-0000-0000-0000-0000000061b1');
insert into public.season_results (season, player_id, rating, attack_rating, defense_rating, league, demoted, attacks,
  eligible)
values (1, '00000000-0000-0000-0000-0000000061a1', 1600, 1600, 1000, 5, false, 3, true);
select private.grant_season_rewards(1);

select is(pg_temp.ornaments('00000000-0000-0000-0000-0000000061a1'), '{}'::integer[],
  'Cesarska z minimum: rozliczenie nie daje ozdób');
select is((select count(*)::int from public.entitlements where player_id = '00000000-0000-0000-0000-0000000061a1'
  and kind = 'portrait_set'), 6, 'zestawy ligowe przyznane mimo klucza obcego do katalogu');

-- ---- klucz obcy do katalogu ----
select throws_ok($$insert into public.entitlements (player_id, kind, item, source)
    values ('00000000-0000-0000-0000-0000000061a1', 'portrait_ornament', 200, 'admin')$$, '23503', null,
  'ozdoby spoza katalogu nie zapiszesz');
select throws_ok($$insert into public.entitlements (player_id, kind, item, source)
    values ('00000000-0000-0000-0000-0000000061a1', 'portrait_set', 99, 'gold')$$, '23503', null,
  'zestawu bez wiersza w katalogu nie zapiszesz');
select throws_ok($$insert into public.entitlements (player_id, kind, item, source)
    values ('00000000-0000-0000-0000-0000000061a1', 'banner', 0, 'admin')$$, '23514', null,
  'nieznany rodzaj odblokowania odrzucony');

-- ---- pokaz bez ozdoby: brak domyślnej ----
set local role service_role;
select ok(not (private.player_showcase('00000000-0000-0000-0000-0000000061a1') ? 'portrait_ornament'),
  'bez ozdób: bez klucza portrait_ornament');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000000061a1', 'ornament', null, null, null,
    null, 0)$$, 'P0001', 'reward_not_owned', 'ozdoby spoza kolekcji nie wybierzesz');

-- admin nadaje rogi i trąby (później #1068; tu wprost jako serwer)
reset role;
insert into public.entitlements (player_id, kind, item, source) values
  ('00000000-0000-0000-0000-0000000061a1', 'portrait_ornament', 0, 'admin'),
  ('00000000-0000-0000-0000-0000000061a1', 'portrait_ornament', 2, 'gold');
set local role service_role;
select ok(not (private.player_showcase('00000000-0000-0000-0000-0000000061a1') ? 'portrait_ornament'),
  'posiadana ozdoba bez wyboru się nie pokazuje');
select is(public.showcase_state('00000000-0000-0000-0000-0000000061a1') -> 'portrait_ornaments', '[0, 2]'::jsonb,
  'stan: posiadane ozdoby rosnąco');

-- ---- wybór ----
select is(public.showcase_pick('00000000-0000-0000-0000-0000000061a1', 'ornament', null, null, null, null, 2)
    -> 'showcase' -> 'portrait_ornament', '2'::jsonb, 'wybrane trąby');
select is(public.showcase_state('00000000-0000-0000-0000-0000000061a1') -> 'picks',
  '{"portrait_ornament": 2, "portrait_hidden": false, "title_hidden": false}'::jsonb, 'stan: wybór ozdoby');
select is(private.player_showcase('00000000-0000-0000-0000-0000000061a1') -> 'portrait_set', '5'::jsonb,
  'ozdoba nie zmienia domyślnego zestawu');
select is(public.showcase_pick('00000000-0000-0000-0000-0000000061a1', 'portrait', null, null, null, 1)
    -> 'showcase' -> 'portrait_ornament', '2'::jsonb, 'wybór zestawu nie zdejmuje ozdoby');
select ok((public.showcase_pick('00000000-0000-0000-0000-0000000061a1', 'ornament', null, null, null, null, 0)
    -> 'showcase') @> '{"portrait_set": 1, "portrait_ornament": 0}'::jsonb, 'rogi z zestawem Kamiennej');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000000061a1', 'ornament', null, null, null,
    null, 1)$$, 'P0001', 'reward_not_owned', 'flag spoza kolekcji nie wybierzesz');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000000061a1', 'ornament', null, null, null,
    null, 200)$$, 'P0001', 'reward_not_owned', 'nieznanej ozdoby nie wybierzesz');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000000061a1', 'ornament', null, null, true,
    null, 0)$$, 'P0001', 'bad_pick', 'ozdoba i bez ozdoby naraz');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000000061a1', 'ornament')$$,
  'P0001', 'bad_pick', 'miejsce ornament bez ozdoby i bez hidden');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000000061a1', 'ornament', null, null, false)$$,
  'P0001', 'bad_pick', 'hidden false w miejscu ornament');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000000061a1', 'ornament', null, null, null,
    0)$$, 'P0001', 'bad_pick', 'zestaw w miejscu ornament');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000000061a1', 'ornament', null, 1, null,
    null, 0)$$, 'P0001', 'bad_pick', 'ozdoba nie ma sezonu');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000000061a1', 'portrait', null, null, null,
    null, 0)$$, 'P0001', 'bad_pick', 'ozdoba tylko w miejscu ornament');

-- ---- zdjęcie ozdoby ----
select ok(not ((public.showcase_pick('00000000-0000-0000-0000-0000000061a1', 'ornament', null, null, true)
    -> 'showcase') ? 'portrait_ornament'), 'hidden: ozdoba znika z pokazu');
select ok(not ((public.showcase_state('00000000-0000-0000-0000-0000000061a1') -> 'picks') ? 'portrait_ornament'),
  'stan: bez wyboru ozdoby');

-- ---- odebrana ozdoba (zwrot) ----
select is(public.showcase_pick('00000000-0000-0000-0000-0000000061a1', 'ornament', null, null, null, null, 2)
    -> 'showcase' -> 'portrait_ornament', '2'::jsonb, 'znów trąby');
reset role;
delete from public.entitlements where player_id = '00000000-0000-0000-0000-0000000061a1'
  and kind = 'portrait_ornament' and item = 2;
set local role service_role;
select ok(not (private.player_showcase('00000000-0000-0000-0000-0000000061a1') ? 'portrait_ornament'),
  'odebrana ozdoba: pokaz bez ozdoby');
select is(public.showcase_state('00000000-0000-0000-0000-0000000061a1') -> 'portrait_ornaments', '[0]'::jsonb,
  'stan: zostały rogi');
select ok(not ((public.showcase_state('00000000-0000-0000-0000-0000000061a1') -> 'picks') ? 'portrait_ornament'),
  'odebrana ozdoba: stan bez wyboru ozdoby');
select is(public.showcase_pick('00000000-0000-0000-0000-0000000061a1', 'ornament', null, null, null, null, 0)
    -> 'showcase' -> 'portrait_ornament', '0'::jsonb, 'wybrane rogi');

-- ---- uprawnienia ----
select set_config('test.expect', private.player_showcase('00000000-0000-0000-0000-0000000061a1')::text, true);
reset role;
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000000061a1');
select is(public.my_showcase(), current_setting('test.expect')::jsonb,
  'my_showcase daje to samo co private.player_showcase (z ozdobą)');
select is((select count(*)::int from public.cosmetic_items), 0, 'gracz nie widzi katalogu');
select is((select count(*)::int from public.entitlements where kind = 'portrait_ornament'), 1,
  'właściciel czyta swoje ozdoby');
select pg_temp.as_player('00000000-0000-0000-0000-0000000061b1');
select is((select count(*)::int from public.entitlements where player_id = '00000000-0000-0000-0000-0000000061a1'), 0,
  'obcy gracz nie czyta cudzych ozdób');
select throws_ok($$insert into public.entitlements (player_id, kind, item, source)
    values ('00000000-0000-0000-0000-0000000061b1', 'portrait_ornament', 1, 'gold')$$, '42501', null,
  'gracz nie dopisze sobie ozdoby');
select throws_ok($$update public.player_showcase_picks set portrait_ornament = 1$$, '42501', null,
  'gracz nie zmieni wyboru ozdoby sam');
select throws_ok($$insert into public.cosmetic_items (kind, item, category, subcategory, name_pl, name_en, obtained)
    values ('portrait_ornament', 3, 'Ozdoby pod portretem', 'Rogi', 'X', 'X', '{shop}')$$, '42501', null,
  'gracz nie dopisze elementu katalogu');
select pg_temp.as_admin();
select is((select count(*)::int from public.cosmetic_items), 317, 'admin czyta cały katalog');
select throws_ok($$update public.cosmetic_items set name_pl = 'X'$$, '42501', null, 'admin nie zmieni katalogu');
select throws_ok($$delete from public.cosmetic_items$$, '42501', null, 'admin nie skasuje katalogu');
reset role;
set local role service_role;
select throws_ok($$insert into public.cosmetic_items (kind, item, category, subcategory, name_pl, name_en, obtained)
    values ('portrait_ornament', 3, 'Ozdoby pod portretem', 'Rogi', 'X', 'X', '{shop}')$$, '42501', null,
  'serwer też nie zapisze katalogu (tylko migracja)');
reset role;
set local role anon;
select throws_ok($$select * from public.cosmetic_items$$, '42501', null, 'anon nie czyta katalogu');

-- ---- usunięcie konta ----
reset role;
delete from auth.users where id = '00000000-0000-0000-0000-0000000061a1';
select ok(not exists (select 1 from public.entitlements where player_id = '00000000-0000-0000-0000-0000000061a1')
  and not exists (select 1 from public.player_showcase_picks where player_id = '00000000-0000-0000-0000-0000000061a1'),
  'ozdoby i wybór kasują się z kontem');

select * from finish();
rollback;
