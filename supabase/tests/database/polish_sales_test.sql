-- Testy sprzedaży Mieszka I i Jana III (#1357, migracja `*_polish_sales.sql`, ADR 0238, ADR 0167), `supabase test db`
-- (pgTAP).
-- Kryteria: bez oferty nikt nie widzi władców; pierwszy portret z władcą kosztuje pełną cenę, a drugi tańszą, i wybiera to
-- serwer; każdy portret raz na konto; zwrot zabiera portret, a władcę dopiero z ostatnim; zakup nie zmienia zamku.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(63);

-- A: kupuje, B: portret od admina, bez zakupów, C: płatności w toku, D: dwie zgody naraz, F: admin
insert into auth.users (id, is_anonymous) values
  ('00000000-0000-0000-0000-0000001357a1', false), ('00000000-0000-0000-0000-0000001357b1', false),
  ('00000000-0000-0000-0000-0000001357c1', false), ('00000000-0000-0000-0000-0000001357d1', false),
  ('00000000-0000-0000-0000-0000001357f1', false);
insert into auth.identities (user_id, provider)
select id, 'google' from auth.users where id::text like '00000000-0000-0000-0000-0000001357%';

create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001357f1", "role": "authenticated",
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
create temp table ids (name text primary key, id uuid);
grant select, insert, update on ids to service_role;
-- zgoda na ofertę pełnego produktu `p_full`; oddaje produkt, za który gracz ma zapłacić
create function pg_temp.consent(p_name text, p_player uuid, p_full text) returns text language sql as $$
  with s as (select * from public.purchase_start(p_player, pg_temp.offer(p_full))),
    i as (insert into ids select p_name, intent_id from s returning id)
  select product_id || ' ' || gold from s, i
$$;
create function pg_temp.pay(p_name text, p_player uuid, p_product text, p_token text, p_state text default 'purchased')
returns text language sql as $$
  select concat_ws(' ', a.status, a.gold, a.consume) from public.purchase_apply(p_product, p_token, 'GPA.' || p_token,
    (select id from ids where name = p_name), encode(sha256(convert_to(p_player::text, 'UTF8')), 'hex'), p_state, false,
    now()) a
$$;
create function pg_temp.owned(p_id uuid) returns text[] language sql security definer as $$
  select coalesce(array_agg(e.kind || ':' || e.item || ':' || e.source order by e.kind, e.item), '{}')
  from public.entitlements e where e.player_id = p_id
$$;
-- oferta portretu w katalogu gracza: produkt, owned, pending
create function pg_temp.row_of(p_player uuid, p_ruler text, p_portrait integer) returns text language sql as $$
  select concat_ws(' ', o ->> 'product_id', o ->> 'owned', o ->> 'pending')
  from jsonb_array_elements(public.purchase_catalog(p_player) -> 'offers') o
  where o ->> 'ruler' = p_ruler and (o ->> 'portrait')::integer = p_portrait
$$;

-- ---- nic nie widać bez oferty ----
select is((select count(*)::int from public.shop_offers where cosmetic_kind = 'ruler_portrait'), 0,
  'migracja nie wystawia portretów');
select is((select array_agg(private.portrait_product(i, s) order by s, i) from generate_series(4, 7) i,
    (values (false), (true)) v (s)), array['ruler_mieszko_a', 'ruler_mieszko_b', 'ruler_jan_a', 'ruler_jan_b',
    'portrait_mieszko_a', 'portrait_mieszko_b', 'portrait_jan_a', 'portrait_jan_b'], 'osiem produktów Google Play');

-- ---- oferta z panelu admina ----
select pg_temp.as_admin();
set local role authenticated;
select lives_ok($$insert into public.shop_groups (name, active) values ('Władcy 1357', true)$$, 'admin dodaje grupę');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, play_product_id)
    select id, 1, 'X', 8, 'ruler_portrait', 4, 'ruler_mieszko_b' from public.shop_groups where name = 'Władcy 1357'$$,
  'P0001', 'ruler_product', 'nie z produktem drugiego portretu');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, play_product_id)
    select id, 1, 'X', 8, 'ruler_portrait', 4, 'portrait_mieszko_a' from public.shop_groups where name = 'Władcy 1357'$$,
  'P0001', 'ruler_product', 'nie z tańszym produktem: wybiera go serwer');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, price_gold, cooldown_minutes)
    select id, 1, 'X', 8, 'ruler_portrait', 4, 100, 60 from public.shop_groups where name = 'Władcy 1357'$$,
  'P0001', 'cosmetic_not_for_sale', 'nie za złoto');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, play_product_id)
    select id, 1, 'X', 8, 'ruler', 2, 'ruler_mieszko' from public.shop_groups where name = 'Władcy 1357'$$,
  'P0001', 'cosmetic_not_for_sale', 'samego władcy bez portretu nie');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, play_product_id, weekly_limit)
    select id, 1, 'X', 8, 'ruler_portrait', 4, 'ruler_mieszko_a', 6 from public.shop_groups where name = 'Władcy 1357'$$,
  '23514', null, 'bez limitu tygodnia');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, resource, amount, play_product_id, weekly_limit)
    select id, 1, 'X', 0, 3, 50, 'portrait_jan_a', 6 from public.shop_groups where name = 'Władcy 1357'$$,
  '23514', null, 'złoto nie z produktem portretu');
select lives_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, play_product_id,
    active) select g.id, v.slot, v.product, 8, 'ruler_portrait', v.item, v.product, true from public.shop_groups g,
    (values (1, 4, 'ruler_mieszko_a'), (2, 5, 'ruler_mieszko_b'), (3, 6, 'ruler_jan_a')) v (slot, item, product)
  where g.name = 'Władcy 1357'$$, 'admin wystawia trzy portrety');
reset role;
select pg_temp.as_server();
set local role service_role;
select is(public.purchase_catalog('00000000-0000-0000-0000-0000001357a1'), '{"open": false, "offers": []}'::jsonb,
  'oferta bez flagi: gracz nic nie widzi');
reset role;
update public.feature_flags set enabled = true where key = 'purchases';

-- ---- pierwszy portret: pełna cena ----
insert into public.castles (player_id, map_seed, save_version, data) values ('00000000-0000-0000-0000-0000001357a1', 1, 12,
  '{"profile": {"ruler": "kasztelan"}, "grid": {"buildings": [[1, 5, 1, 30, 30, 4, 4]]},
    "economy": {"amounts": [0, 0, 0, 0]}, "research": {"done": []}, "generals": {"roster": []}}');
set local role service_role;
select is((select o - array['offer_id', 'group_id', 'group_name', 'group_name_en', 'group_icon', 'slot', 'name', 'name_en', 'icon']
    from jsonb_array_elements(public.purchase_catalog('00000000-0000-0000-0000-0000001357a1') -> 'offers') o
    where o ->> 'product_id' = 'ruler_mieszko_b'),
  '{"product_id": "ruler_mieszko_b", "gold": null, "weekly_limit": null, "weekly_used": 0, "ruler": "mieszko", "portrait": 1,
    "owned": false, "pending": false}'::jsonb, 'kontrakt oferty portretu');
select is(pg_temp.consent('a-ma', '00000000-0000-0000-0000-0000001357a1', 'ruler_mieszko_a'), 'ruler_mieszko_a 0', 'bez władcy pełny produkt');
select is(pg_temp.pay('a-ma', '00000000-0000-0000-0000-0000001357d1', 'ruler_mieszko_a', 'p-1'), 'no_consent 0 f', 'cudza zgoda nic nie daje');
select is(pg_temp.pay('a-ma', '00000000-0000-0000-0000-0000001357a1', 'portrait_mieszko_a', 'p-1'), 'no_consent 0 f',
  'zapłata za tańszy produkt przy zgodzie na pełny nic nie daje');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001357a1'), '{}'::text[], 'sama zgoda nic nie daje');
select is(pg_temp.pay('a-ma', '00000000-0000-0000-0000-0000001357a1', 'ruler_mieszko_a', 'p-1'), 'granted 0 t', 'zapłacony zakup');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001357a1'),
  array['portrait_ornament:5:ruler', 'portrait_set:18:ruler', 'ruler:2:ruler', 'ruler_portrait:4:cash'],
  'portret, władca i dekoracje');
select is(pg_temp.pay('a-ma', '00000000-0000-0000-0000-0000001357a1', 'ruler_mieszko_a', 'p-1'), 'already 0 t', 'ten sam token drugi raz');
select lives_ok($$select public.purchase_consumed('p-1')$$, 'zapis consume');
select throws_ok($$select * from public.purchase_start('00000000-0000-0000-0000-0000001357a1', pg_temp.offer('ruler_mieszko_a'))$$,
  'P0001', 'already_owned', 'drugi zakup tego samego portretu niemożliwy');
reset role;
select is((select data -> 'profile' ->> 'ruler' from public.castles where player_id = '00000000-0000-0000-0000-0000001357a1'),
  'kasztelan', 'zakup nie zmienia obecnego zamku');
select is((select count(*)::int from public.castle_rulers where player_id = '00000000-0000-0000-0000-0000001357a1' and ruler = 'mieszko'),
  0, 'ani władcy zamku na serwerze');
select is((select coalesce(sum(amounts[4]), 0)::int from public.castle_loot_pending
    where player_id = '00000000-0000-0000-0000-0000001357a1'), 0, 'portret nie daje złota');

-- ---- drugi portret: tańszy ----
set local role service_role;
select is(pg_temp.row_of('00000000-0000-0000-0000-0000001357a1', 'mieszko', 1), 'portrait_mieszko_b false false', 'drugi portret z tańszym produktem');
select is(pg_temp.row_of('00000000-0000-0000-0000-0000001357a1', 'jan', 0), 'ruler_jan_a false false', 'Jan dalej w pełnej cenie');
select is(pg_temp.consent('a-mb', '00000000-0000-0000-0000-0000001357a1', 'ruler_mieszko_b'), 'portrait_mieszko_b 0', 'zgoda na tańszy produkt');
select is(pg_temp.pay('a-mb', '00000000-0000-0000-0000-0000001357a1', 'portrait_mieszko_b', 'p-2'), 'granted 0 t', 'dokupiony drugi portret');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001357a1'),
  array['portrait_ornament:5:ruler', 'portrait_set:18:ruler', 'ruler:2:ruler', 'ruler_portrait:4:cash', 'ruler_portrait:5:cash'],
  'oba portrety, jeden władca');

-- ---- zwrot jednego i obu ----
reset role;
insert into public.castle_rulers (player_id, ruler) values ('00000000-0000-0000-0000-0000001357a1', 'mieszko')
on conflict (player_id) do update set ruler = excluded.ruler;
set local role service_role;
select throws_ok($$select public.cosmetics_revoke('00000000-0000-0000-0000-0000001357f1',
    '00000000-0000-0000-0000-0000001357a1', 'ruler_portrait', 4, 'test')$$, 'P0001', 'not_revocable', 'kupionego admin nie cofnie');
select is(public.purchase_refund('p-1'), 'refunded', 'zwrot pierwszego portretu');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001357a1'),
  array['portrait_ornament:5:ruler', 'portrait_set:18:ruler', 'ruler:2:ruler', 'ruler_portrait:5:cash'],
  'znika tylko zwrócony portret, władca zostaje');
select is((select ruler from public.castle_rulers where player_id = '00000000-0000-0000-0000-0000001357a1'), 'mieszko',
  'zamek zostaje z Mieszkiem');
select is(public.purchase_refund('p-1'), 'already', 'powtórzone powiadomienie');
select is(public.purchase_refund('p-2'), 'refunded', 'zwrot drugiego portretu');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001357a1'), '{}'::text[], 'z ostatnim portretem znika władca i dekoracje');
select is((select ruler from public.castle_rulers where player_id = '00000000-0000-0000-0000-0000001357a1'), 'kasztelan',
  'zamek dostaje Kasztelana');
select is(pg_temp.pay('a-mb', '00000000-0000-0000-0000-0000001357a1', 'portrait_mieszko_b', 'p-2'), 'refunded 0 f',
  'zwrócony token nic nie daje');

-- ---- tańszy produkt po utracie władcy ----
select is(pg_temp.consent('a-ma-2', '00000000-0000-0000-0000-0000001357a1', 'ruler_mieszko_a'), 'ruler_mieszko_a 0', 'po zwrotach znowu pełna cena');
select is(pg_temp.pay('a-ma-2', '00000000-0000-0000-0000-0000001357a1', 'ruler_mieszko_a', 'p-3'), 'granted 0 t', 'i można kupić jeszcze raz');
select is(pg_temp.consent('a-mb-2', '00000000-0000-0000-0000-0000001357a1', 'ruler_mieszko_b'), 'portrait_mieszko_b 0', 'zgoda na tańszy, gdy jest władca');
select is(public.purchase_refund('p-3'), 'refunded', 'zwrot między zgodą a zapłatą');
select is(pg_temp.pay('a-mb-2', '00000000-0000-0000-0000-0000001357a1', 'portrait_mieszko_b', 'p-4'), 'no_consent 0 f',
  'bez władcy tańszy produkt nic nie daje, a Google oddaje pieniądze');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001357a1'), '{}'::text[], 'władcy za niższą cenę nie ma');

-- ---- portret od admina ----
select lives_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001357f1',
    '00000000-0000-0000-0000-0000001357b1', 'ruler_portrait', 6, 'test')$$, 'admin nadaje Jana');
select throws_ok($$select * from public.purchase_start('00000000-0000-0000-0000-0000001357b1', pg_temp.offer('ruler_jan_a'))$$,
  'P0001', 'already_owned', 'portretu od admina nie da się dokupić');

-- ---- płatność w toku ----
select is(pg_temp.consent('c-ma', '00000000-0000-0000-0000-0000001357c1', 'ruler_mieszko_a'), 'ruler_mieszko_a 0', 'zgoda C');
select is(pg_temp.pay('c-ma', '00000000-0000-0000-0000-0000001357c1', 'ruler_mieszko_a', 'p-5', 'pending'), 'pending 0 f', 'płatność w toku');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001357c1'), '{}'::text[], 'w toku: bez władcy');
select is(pg_temp.row_of('00000000-0000-0000-0000-0000001357c1', 'mieszko', 1), 'ruler_mieszko_b false true',
  'drugi portret tego władcy czeka na płatność');
select is(pg_temp.row_of('00000000-0000-0000-0000-0000001357c1', 'jan', 0), 'ruler_jan_a false false', 'Jan nie czeka');
select throws_ok($$select * from public.purchase_start('00000000-0000-0000-0000-0000001357c1', pg_temp.offer('ruler_mieszko_b'))$$,
  'P0001', 'purchase_pending', 'nie zapłaci dwa razy pełnej ceny');
select is(pg_temp.pay('c-ma', '00000000-0000-0000-0000-0000001357c1', 'ruler_mieszko_a', 'p-5'), 'granted 0 t', 'po zapłacie jest portret');
-- ---- dwie zgody naraz: pełną cenę płaci się raz ----
select is(pg_temp.consent('d-ma', '00000000-0000-0000-0000-0000001357d1', 'ruler_mieszko_a'), 'ruler_mieszko_a 0', 'pierwsza zgoda');
select is(pg_temp.consent('d-mb', '00000000-0000-0000-0000-0000001357d1', 'ruler_mieszko_b'), 'ruler_mieszko_b 0', 'druga zgoda przed zapłatą');
select is(pg_temp.pay('d-ma', '00000000-0000-0000-0000-0000001357d1', 'ruler_mieszko_a', 'p-6'), 'granted 0 t', 'pierwsza zapłata daje władcę');
select is(pg_temp.pay('d-mb', '00000000-0000-0000-0000-0000001357d1', 'ruler_mieszko_b', 'p-7'), 'no_consent 0 f',
  'druga pełna cena odrzucona, pieniądze oddaje Google');
select is(pg_temp.pay('d-ma', '00000000-0000-0000-0000-0000001357d1', 'ruler_mieszko_a', 'p-6'), 'already 0 t', 'ponowione potwierdzenie pierwszej dalej działa');
select is(pg_temp.consent('d-mb-2', '00000000-0000-0000-0000-0000001357d1', 'ruler_mieszko_b'), 'portrait_mieszko_b 0', 'drugi portret można kupić taniej');
reset role;

-- ---- prywatność i konto ----
select pg_temp.as_player('00000000-0000-0000-0000-0000001357b1');
set local role authenticated;
select is((select count(*)::int from public.purchases), 0, 'obcy nie widzi zakupów');
select pg_temp.as_player('00000000-0000-0000-0000-0000001357a1');
select is((select array_agg(ruler_portrait || ':' || status order by id) from public.purchases),
  array['4:refunded', '5:refunded', '4:refunded'], 'gracz widzi swoje zakupy portretów');
select throws_ok($$insert into public.entitlements (player_id, kind, item, source)
    values ('00000000-0000-0000-0000-0000001357a1', 'ruler_portrait', 6, 'cash')$$, '42501', null, 'gracz nie dopisze sobie portretu');
select throws_ok($$select private.portrait_pending('00000000-0000-0000-0000-0000001357c1', 2)$$, '42501', null,
  'gracz nie zapyta o cudze płatności');
reset role;

select * from finish();
rollback;
