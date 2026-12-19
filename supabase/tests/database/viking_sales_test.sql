-- Testy sprzedaży wikingów za pieniądze (#1217, migracja `*_viking_sales.sql`, ADR 0192, ADR 0167), `supabase test db`
-- (pgTAP).
-- Kryteria: bez oferty i bez flagi nikt nie widzi władców; oferta tylko z produktem swojego władcy i bez ceny w złocie;
-- władca dopiero po zapłacie ze zgodą, raz na token; posiadanego nie da się kupić drugi raz; władca nie zajmuje limitów
-- złota; zwrot zabiera władcę z dekoracjami i zostawia Kasztelana, ale nie rusza władcy od admina.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(53);

-- A: kupuje, B: władca od admina, C: konto testowe, D: obcy, F: admin
insert into auth.users (id, is_anonymous) values
  ('00000000-0000-0000-0000-0000001217a1', false), ('00000000-0000-0000-0000-0000001217b1', false),
  ('00000000-0000-0000-0000-0000001217c1', false), ('00000000-0000-0000-0000-0000001217d1', false),
  ('00000000-0000-0000-0000-0000001217f1', false);
insert into auth.identities (user_id, provider)
select id, 'google' from auth.users where id::text like '00000000-0000-0000-0000-0000001217%';

create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001217f1", "role": "authenticated",
    "app_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;
create function pg_temp.offer(p_product text) returns bigint language sql as $$
  select id from public.shop_offers where play_product_id = p_product and archived_at is null
$$;
create function pg_temp.apply(p_player uuid, p_product text, p_token text, p_intent uuid, p_state text) returns text
language sql as $$
  select concat_ws(' ', a.status, a.gold, a.consume) from public.purchase_apply(p_product, p_token, 'GPA.' || p_token,
    p_intent, encode(sha256(convert_to(p_player::text, 'UTF8')), 'hex'), p_state, false, now()) a
$$;
create function pg_temp.owned(p_id uuid) returns text[] language sql security definer as $$
  select coalesce(array_agg(e.kind || ':' || e.item || ':' || e.source order by e.kind, e.item), '{}')
  from public.entitlements e where e.player_id = p_id
$$;
-- oferta władcy w katalogu gracza
create function pg_temp.row_of(p_player uuid, p_ruler text) returns jsonb language sql as $$
  select o from jsonb_array_elements(public.purchase_catalog(p_player) -> 'offers') o where o ->> 'ruler' = p_ruler
$$;
create temp table ids (name text primary key, id uuid);
grant select, insert, update on ids to service_role;

-- ---- nic nie widać bez oferty ----
select is((select count(*)::int from public.shop_offers where cosmetic_kind = 'ruler' or play_product_id like 'ruler%'), 0,
  'migracja nie wystawia władców');
select ok((select not enabled from public.feature_flags where key = 'purchases'), 'flaga purchases zostaje wyłączona');

-- ---- oferta z panelu admina ----
select pg_temp.as_admin();
set local role authenticated;
select lives_ok($$insert into public.shop_groups (name, active) values ('Władcy 1217', true)$$, 'admin dodaje grupę');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, price_gold,
    cooldown_minutes) select id, 1, 'Jarl', 8, 'ruler', 0, 100, 60 from public.shop_groups where name = 'Władcy 1217'$$,
  'P0001', 'cosmetic_not_for_sale', 'nie za złoto');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, play_product_id)
    select id, 1, 'Jarl', 8, 'ruler', 0, 'ruler_konung' from public.shop_groups where name = 'Władcy 1217'$$,
  'P0001', 'ruler_product', 'nie z produktem drugiego władcy');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, play_product_id,
    price_gold) select id, 1, 'Jarl', 8, 'ruler', 0, 'ruler_jarl', 100 from public.shop_groups where name = 'Władcy 1217'$$,
  '23514', null, 'nie z dwiema cenami');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, play_product_id,
    weekly_limit) select id, 1, 'Jarl', 8, 'ruler', 0, 'ruler_jarl', 6 from public.shop_groups where name = 'Władcy 1217'$$,
  '23514', null, 'bez limitu tygodnia');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, play_product_id)
    select id, 1, 'Tarcza', 8, 'portrait_set', 16, 'set_jarl' from public.shop_groups where name = 'Władcy 1217'$$,
  'P0001', 'cosmetic_not_for_sale', 'dekoracji osobno nie');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, resource, amount, play_product_id, weekly_limit)
    select id, 1, 'Złoto', 0, 3, 50, 'ruler_jarl', 6 from public.shop_groups where name = 'Władcy 1217'$$,
  '23514', null, 'złoto nie z produktem władcy');
select lives_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, play_product_id,
    active) select id, 1, 'Jarl', 8, 'ruler', 0, 'ruler_jarl', true from public.shop_groups where name = 'Władcy 1217'$$,
  'admin wystawia Jarla');
select lives_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, play_product_id,
    active) select id, 2, 'Konung', 8, 'ruler', 1, 'ruler_konung', true from public.shop_groups where name = 'Władcy 1217'$$,
  'admin wystawia Konunga');
select throws_ok($$update public.shop_offers set play_product_id = 'ruler_jarl' where play_product_id = 'ruler_konung'$$,
  'P0001', 'ruler_product', 'produktu nie da się podmienić');
select lives_ok($$insert into public.purchase_testers (player_id) values ('00000000-0000-0000-0000-0000001217c1')$$,
  'admin dodaje konto testowe');
reset role;

-- ---- widoczność ----
select pg_temp.as_player('00000000-0000-0000-0000-0000001217a1');
set local role authenticated;
select is((select count(*)::int from public.shop_catalog() where cosmetic_kind = 'ruler'), 0,
  'zwykły katalog Targu nie zna płatnych władców');
reset role;
select pg_temp.as_server();
set local role service_role;
select is(public.purchase_catalog('00000000-0000-0000-0000-0000001217a1'), '{"open": false, "offers": []}'::jsonb,
  'oferta bez flagi: gracz nic nie widzi');
select throws_ok($$select * from public.purchase_start('00000000-0000-0000-0000-0000001217a1', pg_temp.offer('ruler_jarl'))$$,
  'P0001', 'purchases_disabled', 'oferta bez flagi: bez zgody');
select is(pg_temp.row_of('00000000-0000-0000-0000-0000001217c1', 'jarl')
    - array['offer_id', 'group_id', 'group_name', 'group_name_en', 'group_icon', 'slot', 'name', 'name_en', 'icon'],
  '{"product_id": "ruler_jarl", "gold": null, "weekly_limit": null, "weekly_used": 0, "ruler": "jarl", "owned": false,
    "pending": false}'::jsonb, 'konto testowe widzi Jarla bez flagi');
select is((select count(*)::int from jsonb_array_elements(public.purchase_catalog('00000000-0000-0000-0000-0000001217c1')
    -> 'offers') o where o ? 'ruler'), 2, 'paczki złota nie mają pola ruler');
reset role;
update public.feature_flags set enabled = true where key = 'purchases';

-- ---- zgoda i zapłata ----
set local role service_role;
insert into ids select 'a-jarl', intent_id
  from public.purchase_start('00000000-0000-0000-0000-0000001217a1', pg_temp.offer('ruler_jarl'));
select is((select product_id || ' ' || gold
    from public.purchase_start('00000000-0000-0000-0000-0000001217a1', pg_temp.offer('ruler_jarl'))), 'ruler_jarl 0',
  'zgoda na Jarla, bez złota');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001217a1'), '{}'::text[], 'sama zgoda nic nie daje');
select is(pg_temp.apply('00000000-0000-0000-0000-0000001217a1', 'ruler_jarl', 'r-1', null, 'purchased'), 'no_consent 0 f',
  'bez zgody nic');
select is(pg_temp.apply('00000000-0000-0000-0000-0000001217d1', 'ruler_jarl', 'r-1',
    (select id from ids where name = 'a-jarl'), 'purchased'), 'no_consent 0 f', 'cudza zgoda nic nie daje');
select is(pg_temp.apply('00000000-0000-0000-0000-0000001217a1', 'ruler_konung', 'r-1',
    (select id from ids where name = 'a-jarl'), 'purchased'), 'no_consent 0 f', 'zgoda na Jarla nie daje Konunga');
select is(pg_temp.apply('00000000-0000-0000-0000-0000001217a1', 'ruler_jarl', 'r-1',
    (select id from ids where name = 'a-jarl'), 'pending'), 'pending 0 f', 'płatność w toku');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001217a1'), '{}'::text[], 'w toku: bez władcy');
select is(pg_temp.row_of('00000000-0000-0000-0000-0000001217a1', 'jarl') -> 'pending', 'true'::jsonb,
  'katalog mówi o płatności w toku');
select throws_ok($$select * from public.purchase_start('00000000-0000-0000-0000-0000001217a1', pg_temp.offer('ruler_jarl'))$$,
  'P0001', 'purchase_pending', 'druga zgoda przy płatności w toku nie');
select is(pg_temp.apply('00000000-0000-0000-0000-0000001217a1', 'ruler_jarl', 'r-1',
    (select id from ids where name = 'a-jarl'), 'purchased'), 'granted 0 t', 'zapłacony zakup daje władcę');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001217a1'),
  array['portrait_ornament:3:ruler', 'portrait_set:16:ruler', 'ruler:0:cash'], 'Jarl z dekoracjami, źródło cash');
select is(pg_temp.apply('00000000-0000-0000-0000-0000001217a1', 'ruler_jarl', 'r-1',
    (select id from ids where name = 'a-jarl'), 'purchased'), 'already 0 t', 'ten sam token drugi raz');
select lives_ok($$select public.purchase_consumed('r-1')$$, 'zapis consume');
select is(pg_temp.row_of('00000000-0000-0000-0000-0000001217a1', 'jarl') -> 'owned', 'true'::jsonb, 'katalog: masz Jarla');
select throws_ok($$select * from public.purchase_start('00000000-0000-0000-0000-0000001217a1', pg_temp.offer('ruler_jarl'))$$,
  'P0001', 'already_owned', 'drugi zakup tego samego władcy niemożliwy');
select is((public.purchase_catalog('00000000-0000-0000-0000-0000001217a1') ->> 'season_used')::int, 0,
  'władca nie zajmuje limitu złota');
reset role;
select is((select coalesce(sum(amounts[4]), 0)::int from public.castle_loot_pending
    where player_id = '00000000-0000-0000-0000-0000001217a1'), 0, 'władca nie daje złota');
update public.purchase_settings set season_gold_limit = 1;
set local role service_role;
select lives_ok($$select * from public.purchase_start('00000000-0000-0000-0000-0000001217a1', pg_temp.offer('ruler_konung'))$$,
  'limit złota nie blokuje władcy');
reset role;

-- ---- władca od admina ----
set local role service_role;
insert into ids select 'b-jarl', intent_id
  from public.purchase_start('00000000-0000-0000-0000-0000001217b1', pg_temp.offer('ruler_jarl'));
select lives_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001217f1',
    '00000000-0000-0000-0000-0000001217b1', 'ruler', 0, 'test')$$, 'admin nadaje Jarla po zgodzie');
select is(pg_temp.apply('00000000-0000-0000-0000-0000001217b1', 'ruler_jarl', 'r-2',
    (select id from ids where name = 'b-jarl'), 'purchased'), 'no_consent 0 f', 'bez consume: Google oddaje pieniądze');
select throws_ok($$select * from public.purchase_start('00000000-0000-0000-0000-0000001217b1', pg_temp.offer('ruler_jarl'))$$,
  'P0001', 'already_owned', 'władcy od admina nie da się dokupić');
select is(public.purchase_refund('r-2'), 'unknown', 'zwrot od Google nie dotyczy żadnego zakupu');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001217b1'),
  array['portrait_ornament:3:ruler', 'portrait_set:16:ruler', 'ruler:0:admin'], 'Jarl od admina zostaje');

-- ---- zwrot ----
reset role;
insert into public.castles (player_id, map_seed, save_version, data) values ('00000000-0000-0000-0000-0000001217a1', 1, 12,
  '{"profile": {"ruler": "jarl"}, "grid": {"buildings": [[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2]]},
    "economy": {"amounts": [0, 0, 0, 0]}, "research": {"done": []}, "generals": {"roster": []}}');
insert into public.castle_rulers (player_id, ruler) values ('00000000-0000-0000-0000-0000001217a1', 'jarl');
set local role service_role;
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000001217a1', pg_temp.offer('ruler_jarl'))$$,
  'P0001', 'offer_unavailable', 'claim_offer nie odda władcy za darmo');
select throws_ok($$select public.cosmetics_revoke('00000000-0000-0000-0000-0000001217f1',
    '00000000-0000-0000-0000-0000001217a1', 'ruler', 0, 'test')$$, 'P0001', 'not_revocable', 'kupionego admin nie cofnie');
select is(public.purchase_refund('r-1'), 'refunded', 'zwrot zakupu');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001217a1'), '{}'::text[], 'zwrot zabiera władcę i dekoracje');
select is((select ruler from public.castle_rulers where player_id = '00000000-0000-0000-0000-0000001217a1'), 'kasztelan',
  'zamek zostaje z Kasztelanem');
select is((select count(*)::int from public.castles where player_id = '00000000-0000-0000-0000-0000001217a1'), 1,
  'zamek zostaje');
select is(pg_temp.apply('00000000-0000-0000-0000-0000001217a1', 'ruler_jarl', 'r-1',
    (select id from ids where name = 'a-jarl'), 'purchased'), 'refunded 0 f', 'zwrócony token nie daje władcy');
select is(public.purchase_refund('r-1'), 'already', 'powtórzone powiadomienie');

-- ---- ponowny zakup po zwrocie ----
insert into ids select 'a-jarl-2', intent_id
  from public.purchase_start('00000000-0000-0000-0000-0000001217a1', pg_temp.offer('ruler_jarl'));
select is(pg_temp.apply('00000000-0000-0000-0000-0000001217a1', 'ruler_jarl', 'r-3',
    (select id from ids where name = 'a-jarl-2'), 'purchased'), 'granted 0 t', 'po zwrocie można kupić jeszcze raz');
reset role;

-- ---- prywatność i konto ----
select pg_temp.as_player('00000000-0000-0000-0000-0000001217d1');
set local role authenticated;
select is((select count(*)::int from public.purchases), 0, 'obcy nie widzi zakupów');
select pg_temp.as_player('00000000-0000-0000-0000-0000001217a1');
select is((select array_agg(ruler || ':' || status order by id) from public.purchases), array['0:refunded', '0:granted'],
  'gracz widzi swoje zakupy władców');
select throws_ok($$insert into public.entitlements (player_id, kind, item, source)
    values ('00000000-0000-0000-0000-0000001217a1', 'ruler', 1, 'cash')$$, '42501', null, 'gracz nie dopisze sobie władcy');
reset role;

select * from finish();
rollback;
