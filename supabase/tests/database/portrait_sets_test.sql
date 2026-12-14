-- Testy zestawów portretu (#60, ADR 0157, migracja `*_portrait_sets.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: rozliczenie sezonu daje graczowi z minimum udziału zestaw ligi po spadku i wszystkich niższych lig
-- (`public.entitlements`, źródło `league`), bez minimum nic; drugie przyznanie niczego nie dubluje; kolejny sezon,
-- zerowanie zamku i „Zacznij od nowa” zestawów nie zabierają; anulowany sezon nic nie daje. Pokaz bez wyboru: zestaw
-- najwyższej ligi; wybór tylko z posiadanych (`reward_not_owned`), także zestaw spoza lig; świadomy wygląd bez zestawu
-- usuwa klucz z pokazu. Gracz czyta tylko swoje odblokowania, admin wszystkie; klient nic nie zapisze, anon nic.
-- Odblokowania kasują się z kontem.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(43);

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000060f1", "role": "authenticated",
    "app_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;
create function pg_temp.sets(p_id uuid) returns integer[] language sql as $$
  select coalesce(array_agg(e.item::integer order by e.item), '{}') from public.entitlements e
  where e.player_id = p_id and e.kind = 'portrait_set'
$$;

-- ---- Sezon 1 rozliczony, wyniki wpisane wprost, przyznanie jak przy rozliczeniu ----
select pg_temp.as_server();
insert into public.seasons (starts_at, ends_at) values (now() - interval '60 days', now() - interval '40 days');
select private.season_tick();

-- A = a1 (Złota z minimum), B = b1 (Kamienna z minimum), C = c1 (Srebrna bez minimum)
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000060a1'), ('00000000-0000-0000-0000-0000000060b1'),
  ('00000000-0000-0000-0000-0000000060c1');
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000000060a1', 4242, 12,
  jsonb_build_object('profile', jsonb_build_object('castle_name', 'Gród')));
insert into public.season_results (season, player_id, rating, attack_rating, defense_rating, league, demoted, attacks,
  eligible)
values
  (1, '00000000-0000-0000-0000-0000000060a1', 1300, 1300, 1000, 4, false, 3, true),
  (1, '00000000-0000-0000-0000-0000000060b1', 1000, 1000, 1000, 1, false, 3, true),
  (1, '00000000-0000-0000-0000-0000000060c1', 1100, 1100, 1000, 2, false, 1, false);
select private.grant_season_rewards(1);

-- ---- przyznanie ----
select is(pg_temp.sets('00000000-0000-0000-0000-0000000060a1'), '{0,1,2,3,4}'::integer[],
  'Złota: zestawy Złotej i wszystkich niższych lig');
select is(pg_temp.sets('00000000-0000-0000-0000-0000000060b1'), '{0,1}'::integer[], 'Kamienna: Drewniana i Kamienna');
select is(pg_temp.sets('00000000-0000-0000-0000-0000000060c1'), '{}'::integer[], 'bez minimum udziału nic');
select ok(not exists (select 1 from public.entitlements where source <> 'league'), 'źródło: liga');
select lives_ok($$select private.grant_season_rewards(1)$$, 'drugie przyznanie bez błędu');
select is((select count(*)::int from public.entitlements), 7, 'drugie przyznanie niczego nie dubluje');

-- ---- pokaz bez wyboru ----
set local role service_role;
select is(private.player_showcase('00000000-0000-0000-0000-0000000060a1') -> 'portrait_set', '4'::jsonb,
  'bez wyboru: zestaw najwyższej ligi');
select is(private.player_showcase('00000000-0000-0000-0000-0000000060b1') -> 'portrait_set', '1'::jsonb,
  'bez wyboru B: Kamienna');
select is(private.player_showcase('00000000-0000-0000-0000-0000000060c1'), '{}'::jsonb, 'bez zestawów bez klucza');

-- ---- wybór ----
select is(public.showcase_pick('00000000-0000-0000-0000-0000000060a1', 'portrait', null, null, null, 2)
    -> 'showcase' -> 'portrait_set', '2'::jsonb, 'wybrany zestaw Srebrnej');
select is(public.showcase_state('00000000-0000-0000-0000-0000000060a1') -> 'picks',
  '{"portrait_set": 2, "portrait_hidden": false, "title_hidden": false}'::jsonb, 'stan: wybór zestawu');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000000060b1', 'portrait', null, null, null, 3)$$,
  'P0001', 'reward_not_owned', 'zestawu spoza kolekcji nie wybierzesz');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000000060a1', 'portrait', null, null, null, 6)$$,
  'P0001', 'reward_not_owned', 'zestawu sklepu bez zakupu nie wybierzesz');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000000060a1', 'portrait', null, null, true, 2)$$,
  'P0001', 'bad_pick', 'zestaw i wygląd bez zestawu naraz');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000000060a1', 'portrait', null, 1)$$,
  'P0001', 'bad_pick', 'zestaw nie ma sezonu');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000000060a1', 'crest', null, 1, null, 2)$$,
  'P0001', 'bad_pick', 'zestaw tylko w miejscu portrait');

-- ---- świadomie bez zestawu i powrót do domyślnego ----
select ok(not ((public.showcase_pick('00000000-0000-0000-0000-0000000060a1', 'portrait', null, null, true) -> 'showcase')
  ? 'portrait_set'), 'wygląd bez zestawu: klucz znika z pokazu');
select is(public.showcase_state('00000000-0000-0000-0000-0000000060a1') -> 'picks',
  '{"portrait_hidden": true, "title_hidden": false}'::jsonb, 'stan: wygląd bez zestawu');
select is(public.showcase_pick('00000000-0000-0000-0000-0000000060a1', 'portrait') -> 'showcase' -> 'portrait_set',
  '4'::jsonb, 'bez zestawu i bez ukrycia: znów najwyższa liga');
select is(public.showcase_pick('00000000-0000-0000-0000-0000000060a1', 'portrait', null, null, false) -> 'showcase'
    -> 'portrait_set', '4'::jsonb, 'hidden false to też domyślny');
select is(public.showcase_state('00000000-0000-0000-0000-0000000060a1') -> 'portrait_sets', '[0, 1, 2, 3, 4]'::jsonb,
  'stan: posiadane zestawy rosnąco');

-- ---- zestaw spoza lig (przyszły sklep) i jego utrata ----
reset role;
-- zestaw sklepu musi najpierw być w katalogu (#60, ADR 0158: klucz obcy do public.cosmetic_items)
insert into public.cosmetic_items (kind, item, category, subcategory, name_pl, name_en, obtained)
values ('portrait_set', 7, 'Zestawy portretu', 'Sklepowe', 'Zestaw testowy', 'Test set', '{shop}');
insert into public.entitlements (player_id, kind, item, source)
values ('00000000-0000-0000-0000-0000000060a1', 'portrait_set', 7, 'gold');
set local role service_role;
select is(private.player_showcase('00000000-0000-0000-0000-0000000060a1') -> 'portrait_set', '4'::jsonb,
  'domyślnie zestaw ligi, nie sklepu');
select is(public.showcase_pick('00000000-0000-0000-0000-0000000060a1', 'portrait', null, null, null, 7)
    -> 'showcase' -> 'portrait_set', '7'::jsonb, 'wybrany zestaw spoza lig');
reset role;
delete from public.entitlements where player_id = '00000000-0000-0000-0000-0000000060a1' and item = 7;
set local role service_role;
select is(private.player_showcase('00000000-0000-0000-0000-0000000060a1') -> 'portrait_set', '4'::jsonb,
  'odebrany zestaw (zwrot): pokaz wraca do najwyższej ligi');
select ok(not ((public.showcase_state('00000000-0000-0000-0000-0000000060a1') -> 'picks') ? 'portrait_set'),
  'odebrany zestaw: stan bez wyboru zestawu');

-- ---- uprawnienia ----
select set_config('test.expect', private.player_showcase('00000000-0000-0000-0000-0000000060a1')::text, true);
reset role;
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000000060a1');
select is(public.my_showcase(), current_setting('test.expect')::jsonb,
  'my_showcase daje to samo co private.player_showcase');
select is((select count(*)::int from public.entitlements), 5, 'właściciel czyta swoje odblokowania');
select pg_temp.as_player('00000000-0000-0000-0000-0000000060b1');
select is((select count(*)::int from public.entitlements where player_id = '00000000-0000-0000-0000-0000000060a1'), 0,
  'obcy gracz nie czyta cudzych odblokowań');
select throws_ok($$insert into public.entitlements (player_id, kind, item, source)
    values ('00000000-0000-0000-0000-0000000060b1', 'portrait_set', 5, 'league')$$, '42501', null,
  'gracz nie dopisze sobie zestawu');
select throws_ok($$update public.entitlements set item = 5 where player_id = '00000000-0000-0000-0000-0000000060b1'$$,
  '42501', null, 'gracz nie zmieni zestawu');
select throws_ok($$delete from public.entitlements where player_id = '00000000-0000-0000-0000-0000000060b1'$$,
  '42501', null, 'gracz nie skasuje zestawu');
select throws_ok($$update public.player_showcase_picks set portrait_set = 5$$, '42501', null,
  'gracz nie zmieni wyboru zestawu sam');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000000060b1', 'portrait', null, null, null, 1)$$,
  '42501', null, 'gracz nie woła showcase_pick');
select pg_temp.as_admin();
select is((select count(*)::int from public.entitlements), 7, 'admin czyta wszystkie odblokowania');
reset role;
set local role anon;
select throws_ok($$select * from public.entitlements$$, '42501', null, 'anon nie czyta odblokowań');

-- ---- kolejny sezon bez minimum, zerowanie zamku i „Zacznij od nowa” ----
reset role;
select pg_temp.as_server();
insert into public.seasons (starts_at, ends_at) values (now() - interval '30 days', now() - interval '2 days');
select private.season_tick();
select is((select status from public.seasons where number = 2), 'settled', 'Sezon 2 rozliczony');
select ok((select castle_season from public.players where id = '00000000-0000-0000-0000-0000000060a1') = 2
  and not exists (select 1 from public.castles where player_id = '00000000-0000-0000-0000-0000000060a1'),
  'zamek A wyzerowany na start Sezonu 2');
select is(pg_temp.sets('00000000-0000-0000-0000-0000000060a1'), '{0,1,2,3,4}'::integer[],
  'nowy sezon i zerowanie zamku nie zabierają zestawów');
-- limit „Zacznij od nowa” (10 minut) liczy się od zerowania na start sezonu, tu go pomijamy
update public.players set castle_reset_at = null where id = '00000000-0000-0000-0000-0000000060b1';
select lives_ok($$select private.reset_castle_rows('00000000-0000-0000-0000-0000000060b1')$$, '„Zacznij od nowa” B');
select is(pg_temp.sets('00000000-0000-0000-0000-0000000060b1'), '{0,1}'::integer[], '„Zacznij od nowa” nie zabiera zestawów');

-- ---- anulowany sezon ----
insert into public.seasons (starts_at, ends_at) values (now() - interval '2 days', now() - interval '1 minute');
update public.seasons set status = 'cancelled' where number = 3;
select private.season_tick();
select private.grant_season_rewards(3);
select is((select count(*)::int from public.entitlements), 7, 'anulowany sezon nic nie daje');

-- ---- usunięcie konta ----
delete from auth.users where id = '00000000-0000-0000-0000-0000000060a1';
select is(pg_temp.sets('00000000-0000-0000-0000-0000000060a1'), '{}'::integer[], 'zestawy kasują się z kontem');
select is((select count(*)::int from public.entitlements), 2, 'zestawy innych graczy zostają');

select * from finish();
rollback;
