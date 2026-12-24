-- Testy dekoracji za pieniądze (ADR 0241, migracja `*_paid_decorations.sql`), `supabase test db` (pgTAP).
-- Kryteria: bez flagi nikt nic nie widzi; sprzedaż włącza i wyłącza tylko admin; dekoracja dopiero po zapłacie ze zgodą,
-- dokładnie ta wybrana, raz na token; produkt innego rodzaju nic nie daje; posiadanej nie da się kupić drugi raz; zwrot
-- zabiera tylko kupioną; flagę wybiera się tylko z posiadanych; gracz nic nie zapisze sam.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(66);

-- A: kupuje, B: dostaje od admina, C: konto testowe, D: obcy, E: bez Google, F: admin
insert into auth.users (id, is_anonymous) values
  ('00000000-0000-0000-0000-0000000241a1', false), ('00000000-0000-0000-0000-0000000241b1', false),
  ('00000000-0000-0000-0000-0000000241c1', false), ('00000000-0000-0000-0000-0000000241d1', false),
  ('00000000-0000-0000-0000-0000000241e1', false), ('00000000-0000-0000-0000-0000000241f1', false);
insert into auth.identities (user_id, provider)
select id, 'google' from auth.users
where id::text like '00000000-0000-0000-0000-0000000241%' and id::text not like '%e1';

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;
create function pg_temp.start(p_player uuid, p_kind text, p_item integer) returns uuid language sql as $$
  select intent_id from public.purchase_start_decoration(p_player, p_kind, p_item)
$$;
create function pg_temp.apply(p_player uuid, p_product text, p_token text, p_intent uuid, p_state text) returns text
language sql as $$
  select status || ' ' || gold || ' ' || case when consume then 't' else 'f' end
  from public.purchase_apply(p_product, p_token, 'GPA.' || p_token, p_intent,
    encode(sha256(convert_to(p_player::text, 'UTF8')), 'hex'), p_state, false, now())
$$;
create function pg_temp.owned(p_player uuid) returns text[] language sql as $$
  select coalesce(array_agg(e.kind || ':' || e.item || ':' || e.source order by e.kind, e.item), '{}')
  from public.entitlements e where e.player_id = p_player
$$;
create function pg_temp.deco(p_player uuid, p_kind text) returns jsonb language sql as $$
  select d from jsonb_array_elements(public.purchase_catalog(p_player) -> 'decorations') d where d ->> 'kind' = p_kind
$$;
create temp table ids (name text primary key, id uuid);
grant select, insert, update on ids to service_role;

-- ---- katalog ----
select is((select array_agg(k.kind || ':' || k.n || ':' || k.lo || '-' || k.hi order by k.kind) from (
    select kind, count(*) as n, min(item) as lo, max(item) as hi from public.cosmetic_items where on_sale group by kind) k),
  array['castle_flag:221:0-220', 'portrait_ornament:26:7-32', 'portrait_set:26:20-45'], 'na sprzedaż: 26 chorągwi, 26 ozdób, 221 flag');
select ok((select bool_and(obtained = '{cash,admin}'::text[]) from public.cosmetic_items where on_sale), 'za pieniądze i od admina');
select is((select count(*)::int from (select kind, name_pl from public.cosmetic_items where kind = 'castle_flag'
    group by 1, 2 having count(*) > 1) x), 0, 'nazwy flag się nie powtarzają');
select throws_ok($$update public.cosmetic_items set on_sale = true where kind = 'portrait_set' and item = 5$$, '23514', null,
  'zestawu ligowego nie da się sprzedać');
select throws_ok($$update public.cosmetic_items set on_sale = true where kind = 'ruler' and item = 0$$, '23514', null,
  'władca ma własną sprzedaż');

-- ---- uprawnienia ----
select ok(not has_function_privilege(r.role, f.name, 'execute'), r.role || ' nie wykona ' || f.name)
from (values ('anon'), ('authenticated')) as r (role)
cross join (values ('public.purchase_start_decoration(uuid, text, integer)'),
  ('public.cosmetics_sale(uuid, text, integer[], boolean)'),
  ('public.showcase_pick(uuid, text, text, integer, boolean, integer, integer, integer, integer, integer)'),
  ('private.purchase_gate(uuid)')) as f (name);
insert into public.shop_groups (name, active) values ('Dekoracje 241', true);
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, resource, amount, play_product_id, weekly_limit)
    select id, 1, 'Złoto', 0, 3, 50, 'deco_flag', 6 from public.shop_groups where name = 'Dekoracje 241'$$, '23514', null,
  'złoto nie w cenie dekoracji');

-- ---- widoczność ----
insert into public.purchase_testers (player_id) values ('00000000-0000-0000-0000-0000000241c1');
select pg_temp.as_server();
set local role service_role;
select is(public.purchase_catalog('00000000-0000-0000-0000-0000000241a1'), '{"open": false, "offers": []}'::jsonb,
  'bez flagi gracz nie widzi dekoracji');
select throws_ok($$select pg_temp.start('00000000-0000-0000-0000-0000000241a1', 'castle_flag', 0)$$, 'P0001',
  'purchases_disabled', 'bez flagi nie ma zgody');
select is(jsonb_array_length(pg_temp.deco('00000000-0000-0000-0000-0000000241c1', 'castle_flag') -> 'items'), 221,
  'konto testowe widzi wszystkie flagi');
select is(pg_temp.deco('00000000-0000-0000-0000-0000000241c1', 'portrait_set') - 'items',
  '{"kind": "portrait_set", "product_id": "deco_banner", "owned": [], "pending": false}'::jsonb, 'jeden produkt na rodzaj');
reset role;
update public.feature_flags set enabled = true where key = 'purchases';

-- ---- przełącznik sprzedaży ----
set local role service_role;
select lives_ok($$select public.cosmetics_sale('00000000-0000-0000-0000-0000000241f1', 'castle_flag', array[3, 4], false)$$,
  'admin wyłącza sprzedaż dwóch flag');
select is((select array_agg(item::int order by item) from public.cosmetic_items where kind = 'castle_flag' and not on_sale),
  array[3, 4], 'wyłączone tylko te dwie');
select is((select on_sale_by from public.cosmetic_items where kind = 'castle_flag' and item = 3),
  '00000000-0000-0000-0000-0000000241f1'::uuid, 'zapisane, kto wyłączył');
select ok(not (pg_temp.deco('00000000-0000-0000-0000-0000000241a1', 'castle_flag') -> 'items' @> '[3]'), 'gracz jej nie widzi');
select throws_ok($$select pg_temp.start('00000000-0000-0000-0000-0000000241a1', 'castle_flag', 3)$$, 'P0001',
  'offer_unavailable', 'i jej nie kupi');
select throws_ok($$select public.cosmetics_sale(null, 'portrait_set', array[20, 0], true)$$, 'P0001', 'not_for_sale',
  'zestaw ligowy w liście odrzuca całość');
select throws_ok($$select public.cosmetics_sale(null, 'ruler', array[0], true)$$, 'P0001', 'not_for_sale', 'władca nie');
select throws_ok($$select public.cosmetics_sale(null, 'castle_flag', '{}', true)$$, 'P0001', 'not_for_sale', 'pusta lista nie');

-- ---- zgoda ----
select throws_ok($$select pg_temp.start('00000000-0000-0000-0000-0000000241e1', 'castle_flag', 0)$$, 'P0001',
  'google_required', 'bez konta Google nie');
select throws_ok($$select pg_temp.start('00000000-0000-0000-0000-0000000241a1', 'portrait_set', 5)$$, 'P0001',
  'offer_unavailable', 'zestaw ligowy nie na sprzedaż');
select throws_ok($$select pg_temp.start('00000000-0000-0000-0000-0000000241a1', 'ruler', 0)$$, 'P0001',
  'offer_unavailable', 'władcy tędy nie');
select throws_ok($$select pg_temp.start('00000000-0000-0000-0000-0000000241a1', 'castle_flag', null)$$, 'P0001',
  'offer_unavailable', 'bez numeru nie');
insert into ids values
  ('flag1', pg_temp.start('00000000-0000-0000-0000-0000000241a1', 'castle_flag', 1)),
  ('flag2', pg_temp.start('00000000-0000-0000-0000-0000000241a1', 'castle_flag', 2)),
  ('orn', pg_temp.start('00000000-0000-0000-0000-0000000241a1', 'portrait_ornament', 7));
select isnt((select id from ids where name = 'flag1'), (select id from ids where name = 'flag2'),
  'każda flaga ma własną zgodę');
select is(pg_temp.start('00000000-0000-0000-0000-0000000241a1', 'castle_flag', 1), (select id from ids where name = 'flag1'),
  'ponowne „Kup” oddaje tę samą zgodę');
select is(pg_temp.owned('00000000-0000-0000-0000-0000000241a1'), '{}'::text[], 'sama zgoda nic nie daje');

-- ---- zapłata ----
select is(pg_temp.apply('00000000-0000-0000-0000-0000000241a1', 'deco_ornament', 'd-1', (select id from ids where name = 'flag1'),
  'purchased'), 'no_consent 0 f', 'tańszy produkt nie da flagi');
select is(pg_temp.apply('00000000-0000-0000-0000-0000000241d1', 'deco_flag', 'd-1', (select id from ids where name = 'flag1'),
  'purchased'), 'no_consent 0 f', 'cudza zgoda nic nie daje');
select is(pg_temp.apply('00000000-0000-0000-0000-0000000241a1', 'deco_flag', 'd-1', (select id from ids where name = 'flag1'),
  'pending'), 'pending 0 f', 'płatność w toku');
select is(pg_temp.deco('00000000-0000-0000-0000-0000000241a1', 'castle_flag') -> 'pending', 'true'::jsonb, 'katalog mówi o płatności');
select throws_ok($$select pg_temp.start('00000000-0000-0000-0000-0000000241a1', 'castle_flag', 5)$$, 'P0001',
  'purchase_pending', 'druga flaga czeka na pierwszą');
select lives_ok($$select pg_temp.start('00000000-0000-0000-0000-0000000241a1', 'portrait_set', 20)$$, 'chorągiew nie czeka');
select is(pg_temp.apply('00000000-0000-0000-0000-0000000241a1', 'deco_flag', 'd-1', (select id from ids where name = 'flag1'),
  'purchased'), 'granted 0 t', 'zapłacona flaga');
select is(pg_temp.owned('00000000-0000-0000-0000-0000000241a1'), array['castle_flag:1:cash'], 'dokładnie ta wybrana');
select is(pg_temp.apply('00000000-0000-0000-0000-0000000241a1', 'deco_flag', 'd-1', (select id from ids where name = 'flag1'),
  'purchased'), 'already 0 t', 'ten sam token drugi raz');
select is(pg_temp.apply('00000000-0000-0000-0000-0000000241a1', 'deco_flag', 'd-9', (select id from ids where name = 'flag1'),
  'purchased'), 'no_consent 0 f', 'zużyta zgoda nie działa drugi raz');
select lives_ok($$select public.purchase_consumed('d-1')$$, 'zapis consume');
select is(pg_temp.deco('00000000-0000-0000-0000-0000000241a1', 'castle_flag') -> 'owned', '[1]'::jsonb, 'katalog: masz ją');
select throws_ok($$select pg_temp.start('00000000-0000-0000-0000-0000000241a1', 'castle_flag', 1)$$, 'P0001', 'already_owned',
  'drugi raz nie');
select lives_ok($$select public.cosmetics_sale(null, 'castle_flag', array[2], false)$$, 'sprzedaż wyłączona po zgodzie');
select is(pg_temp.apply('00000000-0000-0000-0000-0000000241a1', 'deco_flag', 'd-2', (select id from ids where name = 'flag2'),
  'purchased'), 'granted 0 t', 'opłacona zgoda i tak działa');
select is(pg_temp.deco('00000000-0000-0000-0000-0000000241a1', 'castle_flag') -> 'owned', '[1, 2]'::jsonb,
  'katalog: posiadana zostaje na liście po wyłączeniu sprzedaży');
select is((public.purchase_catalog('00000000-0000-0000-0000-0000000241a1') ->> 'season_used')::int, 0,
  'dekoracje nie zajmują limitu złota');

-- ---- element od admina ----
insert into ids values ('b', pg_temp.start('00000000-0000-0000-0000-0000000241b1', 'castle_flag', 1));
select lives_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000000241f1',
  '00000000-0000-0000-0000-0000000241b1', 'castle_flag', 1, 'test')$$, 'admin nadaje flagę po zgodzie');
select is(pg_temp.apply('00000000-0000-0000-0000-0000000241b1', 'deco_flag', 'd-3', (select id from ids where name = 'b'),
  'purchased'), 'no_consent 0 f', 'bez consume: Google oddaje pieniądze');

-- ---- wybór i pokaz ----
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000000241a1', 'castle_flag', p_flag => 9)$$, 'P0001',
  'reward_not_owned', 'nieposiadanej flagi nie wybierze');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000000241a1', 'ornament', p_flag => 1)$$, 'P0001',
  'bad_pick', 'flaga tylko w swoim miejscu');
select is(public.showcase_pick('00000000-0000-0000-0000-0000000241a1', 'castle_flag', p_flag => 1) -> 'showcase' -> 'castle_flag',
  '1'::jsonb, 'wybrana flaga jest w pokazie');
select is(public.showcase_state('00000000-0000-0000-0000-0000000241a1') -> 'castle_flags', '[1, 2]'::jsonb, 'kolekcja flag');
reset role;
select pg_temp.as_player('00000000-0000-0000-0000-0000000241a1');
set local role authenticated;
select is(public.my_showcase() -> 'castle_flag', '1'::jsonb, 'gracz widzi to samo');
select is((select array_agg(decoration_kind || ':' || decoration_item order by id) from public.purchases),
  array['castle_flag:1', 'castle_flag:2'], 'gracz widzi swoje zakupy');
select throws_ok($$insert into public.entitlements (player_id, kind, item, source)
    values ('00000000-0000-0000-0000-0000000241a1', 'castle_flag', 7, 'cash')$$, '42501', null, 'gracz nie dopisze sobie flagi');
select throws_ok($$update public.cosmetic_items set on_sale = false$$, '42501', null, 'gracz nie zmieni sprzedaży');
select pg_temp.as_player('00000000-0000-0000-0000-0000000241d1');
select is((select count(*)::int from public.purchases), 0, 'obcy nie widzi zakupów');
reset role;
select pg_temp.as_server();

-- ---- zwrot ----
set local role service_role;
select is(public.purchase_refund('d-1'), 'refunded', 'zwrot flagi');
select is(pg_temp.owned('00000000-0000-0000-0000-0000000241a1'), array['castle_flag:2:cash'], 'znika tylko zwrócona');
select ok(not (private.player_showcase('00000000-0000-0000-0000-0000000241a1') ? 'castle_flag'), 'i znika z pokazu');
select is(pg_temp.owned('00000000-0000-0000-0000-0000000241b1'), array['castle_flag:1:admin'], 'flaga od admina zostaje');
select ok(not (public.showcase_pick('00000000-0000-0000-0000-0000000241a1', 'castle_flag', p_hidden => true) -> 'picks' ? 'castle_flag'),
  'bez flagi');
reset role;

select * from finish();
rollback;
