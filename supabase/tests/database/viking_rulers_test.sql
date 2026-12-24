-- Testy władców wikingów na serwerze (#1211, migracja `*_viking_rulers.sql`, ADR 0192), `supabase test db` (pgTAP).
-- Kryteria: Jarla i Konunga nadaje i cofa admin (zakup: `viking_sales_test.sql`), za złoto ich nie ma. Wybór tylko posiadanego (`ruler_locked`)
-- i tylko bez zamku na serwerze (`castle_running`), także bez sezonu, do założenia zamku zmienny. Zapis zamku wikinga
-- przyjmuje tylko tego wikinga. Wybór nie zużywa wyboru na sezon i znika z zamkiem (reset, start sezonu). Cofnięcie
-- ustawia Kasztelana do końca zamku. Atak dostaje wikinga z perkiem (#1213, reszta w `viking_perks_test.sql`). Gracz
-- czyta tylko swój wybór, nic nie pisze i nie woła RPC. Dane kasują się z kontem.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(56);

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_admin(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated',
    'app_metadata', jsonb_build_object('role', 'admin'))::text, true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;
-- zamek startowy z władcą `p_ruler` (null: zapis bez władcy)
create function pg_temp.castle(p_ruler text) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_strip_nulls(jsonb_build_object('castle_name', 'Gród', 'ruler', p_ruler)),
    'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', '[500, 300, 300, 50]'::jsonb),
    'research', jsonb_build_object('done', '[]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb))
$$;
-- seed, którego serwer pilnuje po resecie i starcie sezonu (gracz nie czyta tych kolumn)
create function pg_temp.seed(p_id uuid) returns bigint language sql security definer as $$
  select coalesce(p.season_seed, p.reset_map_seed, 4242) from public.players p where p.id = p_id
$$;
create function pg_temp.push(p_id uuid, p_ruler text) returns void language sql as $$
  update public.castles set data = pg_temp.castle(p_ruler) where player_id = p_id
$$;
create function pg_temp.found_castle(p_id uuid, p_ruler text) returns void language sql as $$
  insert into public.castles (player_id, map_seed, save_version, data)
  values (p_id, pg_temp.seed(p_id), 12, pg_temp.castle(p_ruler))
$$;
grant execute on function pg_temp.castle(text), pg_temp.seed(uuid), pg_temp.push(uuid, text),
  pg_temp.found_castle(uuid, text) to authenticated, service_role;
create function pg_temp.chosen(p_id uuid) returns text language sql as $$
  select r.ruler from public.castle_rulers r where r.player_id = p_id
$$;
-- reset bez czekania 10 minut między resetami w teście
create function pg_temp.reset(p_id uuid) returns void language sql as $$
  update public.players set castle_reset_at = null where id = p_id;
  select public.reset_castle(p_id);
$$;

select pg_temp.as_server();
-- A dostaje Jarla i Konunga, B nic, F admin
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000001211a1'), ('00000000-0000-0000-0000-0000001211b1'),
  ('00000000-0000-0000-0000-0000001211f1');

-- ---- posiadanie ----
select results_eq($$select item::int, name_pl, obtained from public.cosmetic_items where kind = 'ruler' and subcategory = 'Wikingowie'
    order by item$$,
  $$values (0, 'Jarl', '{admin,cash}'::text[]), (1, 'Konung', '{admin,cash}'::text[])$$,
  'katalog: Jarl i Konung od admina albo za pieniądze');
select is(private.viking_ruler_ids(), (select array_agg(lower(name_pl) order by item) from public.cosmetic_items
  where kind = 'ruler' and subcategory = 'Wikingowie'), 'kolejność identyfikatorów zgodna z id w katalogu');
insert into public.shop_groups (name, sort_order, active) values ('Test 1211', 1, true);
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, price_gold,
    cooldown_minutes) select id, 1, 'Jarl', 8, 'ruler', 0, 100, 60 from public.shop_groups where name = 'Test 1211'$$,
  'P0001', 'cosmetic_not_for_sale', 'władcy nie da się wystawić za złoto');
set local role service_role;
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001211a1', 'jarl')$$, 'P0001',
  'ruler_locked', 'nieposiadany wiking odrzucony');
select lives_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001211f1',
    '00000000-0000-0000-0000-0000001211a1', 'ruler', 0, 'test')$$, 'admin nadaje Jarla');
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001211a1', 'konung')$$, 'P0001',
  'ruler_locked', 'Jarl nie daje Konunga');
select lives_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001211f1',
    '00000000-0000-0000-0000-0000001211a1', 'ruler', 1, 'test')$$, 'admin nadaje Konunga');
select is(public.ruler_state('00000000-0000-0000-0000-0000001211a1')
    - array['now', 'unlocked', 'generals', 'draft', 'season', 'chosen'],
  '{"vikings": ["jarl", "konung"], "castle": null, "new_castle": true}'::jsonb, 'stan: posiadani, bez zamku');
select is(public.ruler_state('00000000-0000-0000-0000-0000001211b1') -> 'vikings', '[]'::jsonb, 'stan bez wikingów');

-- ---- wybór bez sezonu ----
select is(public.ruler_choose('00000000-0000-0000-0000-0000001211a1', 'konung'),
  '{"season": null, "ruler": "konung"}'::jsonb, 'bez sezonu wiking do wyboru');
select lives_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001211a1', 'kasztelan')$$,
  'przed założeniem zamku powrót do Kasztelana');
reset role;
select is(pg_temp.chosen('00000000-0000-0000-0000-0000001211a1'), null, 'powrót kasuje wybór wikinga');
set local role service_role;
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001211a1', 'kasztelan')$$, 'P0001',
  'no_season', 'bez wikinga i sezonu jak dotąd');
select lives_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001211a1', 'konung')$$, 'znów Konung');
select lives_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001211a1', 'jarl')$$,
  'do założenia zamku wybór można zmienić');
reset role;

-- ---- założenie i zapis zamku ----
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000001211a1');
select throws_ok($$select pg_temp.found_castle('00000000-0000-0000-0000-0000001211a1', 'konung')$$, 'PT422',
  'ruler_locked', 'nowy zamek z innym wikingiem odrzucony');
select throws_ok($$select pg_temp.found_castle('00000000-0000-0000-0000-0000001211a1', 'kasztelan')$$, 'PT422',
  'ruler_locked', 'nowy zamek z Kasztelanem zamiast wikinga odrzucony');
select throws_ok($$select pg_temp.found_castle('00000000-0000-0000-0000-0000001211a1', null)$$, 'PT422',
  'ruler_locked', 'nowy zamek bez władcy odrzucony');
select lives_ok($$select pg_temp.found_castle('00000000-0000-0000-0000-0000001211a1', 'jarl')$$,
  'nowy zamek z wybranym wikingiem');
select lives_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001211a1', 'jarl')$$, 'kolejny zapis z Jarlem');
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001211a1', 'kasztelan')$$, 'PT422', 'ruler_locked',
  'zmiana na Kasztelana w trakcie zamku odrzucona');
select pg_temp.as_player('00000000-0000-0000-0000-0000001211b1');
select throws_ok($$select pg_temp.found_castle('00000000-0000-0000-0000-0000001211b1', 'jarl')$$, 'PT422',
  'ruler_locked', 'zamek z nieposiadanym wikingiem odrzucony');
select lives_ok($$select pg_temp.found_castle('00000000-0000-0000-0000-0000001211b1', 'kasztelan')$$,
  'bez wikinga Kasztelan jak dotąd');
reset role;
select pg_temp.as_server();
set local role service_role;
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001211a1', 'konung')$$, 'P0001',
  'castle_running', 'w trakcie zamku wikinga się nie zmienia');
select is(public.ruler_state('00000000-0000-0000-0000-0000001211a1') -> 'castle', '"jarl"'::jsonb, 'stan: władca zamku');
select is(public.ruler_state('00000000-0000-0000-0000-0000001211a1') -> 'new_castle', 'false'::jsonb,
  'stan: zamek już stoi');
reset role;

-- ---- RLS i uprawnienia ----
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000001211a1');
select is((select count(*)::int from public.castle_rulers), 1, 'właściciel czyta swój wybór');
select throws_ok($$update public.castle_rulers set ruler = 'konung'$$, '42501', null, 'gracz nie zmieni wyboru');
select throws_ok($$delete from public.castle_rulers$$, '42501', null, 'gracz nie skasuje wyboru');
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001211a1', 'konung')$$, '42501', null,
  'gracz nie woła ruler_choose wprost');
select pg_temp.as_player('00000000-0000-0000-0000-0000001211b1');
select is((select count(*)::int from public.castle_rulers), 0, 'obcy nie czyta cudzego wyboru');
select throws_ok($$insert into public.castle_rulers (player_id, ruler)
    values ('00000000-0000-0000-0000-0000001211b1', 'jarl')$$, '42501', null, 'gracz nie dopisze sobie wyboru');
select throws_ok($$insert into public.entitlements (player_id, kind, item, source)
    values ('00000000-0000-0000-0000-0000001211b1', 'ruler', 0, 'cash')$$, '42501', null,
  'gracz nie dopisze sobie władcy');
select pg_temp.as_admin('00000000-0000-0000-0000-0000001211f1');
select is((select count(*)::int from public.castle_rulers), 1, 'admin czyta wybory');
reset role;
set local role anon;
select throws_ok($$select * from public.castle_rulers$$, '42501', null, 'anon nie czyta wyborów');
reset role;

-- ---- start sezonu kasuje wybór razem z zamkiem ----
select pg_temp.as_server();
insert into public.seasons (starts_at, ends_at) values (now() - interval '1 day', now() + interval '30 days');
select private.season_tick();
select is((select count(*)::int from public.castles where player_id = '00000000-0000-0000-0000-0000001211a1'), 0,
  'start sezonu zeruje zamek');
select is(pg_temp.chosen('00000000-0000-0000-0000-0000001211a1'), null, 'i wybór do niego');

-- ---- wiking nie zużywa wyboru na sezon ----
insert into public.player_rulers (player_id, ruler, season, place, unlocked_at)
  values ('00000000-0000-0000-0000-0000001211a1', 'wojewoda', 1, 1, now() - interval '30 days'),
    ('00000000-0000-0000-0000-0000001211a1', 'komes', 1, 2, now() - interval '30 days');
select public.ruler_choose('00000000-0000-0000-0000-0000001211a1', 'jarl');
select is((select count(*)::int from public.season_rulers where player_id = '00000000-0000-0000-0000-0000001211a1'), 0,
  'wiking nie zużywa wyboru na sezon');
select pg_temp.found_castle('00000000-0000-0000-0000-0000001211a1', 'jarl');
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001211a1', 'wojewoda')$$, 'P0001',
  'castle_running', 'w trakcie zamku wikinga nie ma władcy z draftu');
select is(private.season_ruler_of('00000000-0000-0000-0000-0000001211a1'), 'jarl', 'atak dostaje wikinga (#1213)');
select lives_ok($$insert into public.attacks (attacker_id, bot_idx, battle_seed)
    values ('00000000-0000-0000-0000-0000001211a1', 0, 1)$$, 'atak z zamku wikinga się zapisuje');
delete from public.attacks where attacker_id = '00000000-0000-0000-0000-0000001211a1';

select pg_temp.reset('00000000-0000-0000-0000-0000001211a1');
select is(pg_temp.chosen('00000000-0000-0000-0000-0000001211a1'), null, 'reset kasuje wybór wikinga');
select lives_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001211a1', 'wojewoda')$$,
  'po resecie niezużyty wybór na sezon');
select public.ruler_choose('00000000-0000-0000-0000-0000001211a1', 'jarl');
select is(private.player_ruler('00000000-0000-0000-0000-0000001211a1', 1), 'jarl', 'wiking przed wyborem na sezon');
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001211a1', 'komes')$$, 'P0001',
  'ruler_chosen', 'wiking nie daje drugiego wyboru na sezon');
select is(pg_temp.chosen('00000000-0000-0000-0000-0000001211a1'), 'jarl', 'po odmowie wybór wikinga zostaje');
select lives_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001211a1', 'wojewoda')$$,
  'powrót do wyboru na sezon przed założeniem zamku');
select is(private.season_ruler_of('00000000-0000-0000-0000-0000001211a1'), 'wojewoda', 'znów władca z draftu z perkiem');

-- ---- cofnięcie ----
select public.ruler_choose('00000000-0000-0000-0000-0000001211a1', 'jarl');
select pg_temp.found_castle('00000000-0000-0000-0000-0000001211a1', 'jarl');
select public.cosmetics_revoke('00000000-0000-0000-0000-0000001211f1', '00000000-0000-0000-0000-0000001211a1', 'ruler',
  1, 'test');
select is(pg_temp.chosen('00000000-0000-0000-0000-0000001211a1'), 'jarl', 'cofnięcie Konunga nie rusza Jarla');
select public.cosmetics_revoke('00000000-0000-0000-0000-0000001211f1', '00000000-0000-0000-0000-0000001211a1', 'ruler',
  0, 'test');
select is(private.player_ruler('00000000-0000-0000-0000-0000001211a1', 1), 'kasztelan',
  'cofnięty w trakcie zamku: Kasztelan, a nie wybór na sezon');
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000001211a1');
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001211a1', 'jarl')$$, 'PT422', 'ruler_locked',
  'po cofnięciu zapis z Jarlem odrzucony');
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001211a1', 'wojewoda')$$, 'PT422', 'ruler_locked',
  'i z władcą z draftu też');
select lives_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001211a1', 'kasztelan')$$,
  'zamek zostaje z Kasztelanem');
reset role;
select pg_temp.as_server();
select pg_temp.reset('00000000-0000-0000-0000-0000001211a1');
select is(private.player_ruler('00000000-0000-0000-0000-0000001211a1', 1), 'wojewoda',
  'po resecie wraca wybór na sezon');

-- cofnięcie przed założeniem zamku
select public.cosmetics_grant('00000000-0000-0000-0000-0000001211f1', '00000000-0000-0000-0000-0000001211a1', 'ruler',
  0, 'test');
select public.ruler_choose('00000000-0000-0000-0000-0000001211a1', 'jarl');
select public.cosmetics_revoke('00000000-0000-0000-0000-0000001211f1', '00000000-0000-0000-0000-0000001211a1', 'ruler',
  0, 'test');
select is(pg_temp.chosen('00000000-0000-0000-0000-0000001211a1'), null, 'cofnięcie bez zamku kasuje sam wybór');

-- ---- usunięcie konta ----
select public.cosmetics_grant('00000000-0000-0000-0000-0000001211f1', '00000000-0000-0000-0000-0000001211a1', 'ruler',
  0, 'test');
select public.ruler_choose('00000000-0000-0000-0000-0000001211a1', 'jarl');
select pg_temp.found_castle('00000000-0000-0000-0000-0000001211a1', 'jarl');
delete from auth.users where id = '00000000-0000-0000-0000-0000001211a1';
select is((select count(*)::int from public.castle_rulers where player_id = '00000000-0000-0000-0000-0000001211a1')
    + (select count(*)::int from public.entitlements where player_id = '00000000-0000-0000-0000-0000001211a1'), 0,
  'wybór i odblokowanie kasują się z kontem');

select * from finish();
rollback;
