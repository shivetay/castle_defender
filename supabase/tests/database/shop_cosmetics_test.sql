-- Testy sklepu z kosmetyką za złoto (#1069, ADR 0159, migracja `*_shop_cosmetics.sql`), uruchamiane przez
-- `supabase test db` (pgTAP).
-- Kryteria: katalog ma 10 zestawów ze sklepu (6..15, „Sklepowe”, `shop` i `admin`), ozdoby 0..2 są na sprzedaż;
-- oferta kind 8 ma element i cenę od 1, bez reklamy, tylko element z `shop` i nie w wozie kupca; katalog Targu oddaje
-- element, cenę i `owned`; odbiór tylko przez serwer: bez złota nie (no_gold), już posiadany z dowolnego źródła nie
-- (already_owned), nieaktywna oferta i element zdjęty ze sprzedaży nie (offer_unavailable); zakup zapisuje
-- odblokowanie ze źródłem `gold` i odbiór, cenę zdejmuje łup czekający i `ruler_gold_left`; generał ze sklepu dalej
-- działa; gracz nie dopisze sobie odblokowania ani odbioru; zakup zostaje po „Zacznij od nowa” i nowym sezonie,
-- znika z kontem.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(42);

delete from public.shop_offers;
delete from public.shop_groups;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000001069f1'),  -- admin
  ('00000000-0000-0000-0000-0000001069a1'),  -- gracz A: 170 złota
  ('00000000-0000-0000-0000-0000001069b1'),  -- gracz B: 30 złota
  ('00000000-0000-0000-0000-0000001069c1');  -- gracz C: 170 złota, zestaw 6 od admina
update public.players set attack_rating = 63400, defense_rating = 63400, age = 0
where id::text like '00000000-0000-0000-0000-0000001069%';

create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001069f1", "role": "authenticated",
    "app_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;
create function pg_temp.castle(p_gold integer) returns jsonb language sql as $$
  select jsonb_build_object(
    'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', jsonb_build_array(0, 0, 0, p_gold)),
    'research', jsonb_build_object('done', '[]'::jsonb),
    'generals', '{"roster": []}'::jsonb)
$$;
create function pg_temp.owned(p_id uuid) returns text[] language sql as $$
  select coalesce(array_agg(e.kind || ':' || e.item || ':' || e.source order by e.kind, e.item), '{}')
  from public.entitlements e where e.player_id = p_id
$$;
create temp table ids (name text primary key, id bigint);
grant select, insert on ids to authenticated, service_role;

-- ---- katalog kosmetyki ----
select is((select array_agg(item::integer order by item) from public.cosmetic_items
    where kind = 'portrait_set' and subcategory = 'Sklepowe'),
  '{6,7,8,9,10,11,12,13,14,15}'::integer[], 'katalog: zestawy ze sklepu 6..15');
select ok((select bool_and(category = 'Zestawy portretu' and obtained = '{shop,admin}'::text[])
    from public.cosmetic_items where kind = 'portrait_set' and item between 6 and 15),
  'zestawy ze sklepu: kategoria Zestawy portretu, ze sklepu i od admina');
select is((select array_agg(name_pl || ' / ' || name_en order by item) from public.cosmetic_items
    where kind = 'portrait_set' and item between 6 and 15),
  array['Jaskółczy ogon, czerwień / Swallowtail, red', 'Trzy szpice, błękit / Three spikes, blue',
    'Drobne zęby, zieleń / Fine teeth, green', 'Rozdarta płachta, czerń / Torn cloth, black',
    'Trzy języki, piaskowa / Three tongues, sand',
    'Jaskółczy ogon, czerwień i biel / Swallowtail, red and white', 'Trzy szpice, błękit i biel / Three spikes, blue and white',
    'Drobne zęby, zieleń i biel / Fine teeth, green and white', 'Rozdarta płachta, czerń i biel / Torn cloth, black and white',
    'Trzy języki, piaskowa i biel / Three tongues, sand and white'], 'nazwy zestawów PL/EN: wariant A, potem B');
select ok((select bool_and(obtained = '{shop,admin}'::text[]) from public.cosmetic_items where kind = 'portrait_ornament' and item <= 2)
    and (select count(*) from public.cosmetic_items where kind = 'portrait_ornament' and item <= 2) = 3,
  'ozdoby 0..2 są na sprzedaż');

-- ---- admin: oferty kosmetyki i ograniczenia ----
select pg_temp.as_admin();
set local role authenticated;
select lives_ok($$
  with g as (insert into public.shop_groups (name, sort_order, active) values ('Kosmetyka', 1, true) returning id)
    insert into ids select 'g', id from g;
  with g as (insert into public.shop_groups (name, sort_order, active) values ('Kosmetyka 2', 2, true) returning id)
    insert into ids select 'g2', id from g;
  with g as (insert into public.shop_groups (name, sort_order, active) values ('Puste', 3, true) returning id)
    insert into ids select 'g3', id from g;
  with g as (insert into public.shop_groups (name, sort_order, active, merchant) values ('Wóz', 4, true, true)
    returning id) insert into ids select 'wagon', id from g;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, price_gold,
      cooldown_minutes, active)
    values ((select id from ids where name = 'g'), 1, 'Jaskółczy ogon', 8, 'portrait_set', 6, 50, 60, true) returning id)
    insert into ids select 's6', id from x;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, price_gold,
      cooldown_minutes, active)
    values ((select id from ids where name = 'g'), 2, 'Rogi', 8, 'portrait_ornament', 0, 50, 60, true) returning id)
    insert into ids select 'o0', id from x;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, price_gold,
      cooldown_minutes, active)
    values ((select id from ids where name = 'g'), 3, 'Trzy szpice', 8, 'portrait_set', 7, 50, 60, true) returning id)
    insert into ids select 's7', id from x;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, price_gold,
      cooldown_minutes, active)
    values ((select id from ids where name = 'g2'), 1, 'Ogon i biel', 8, 'portrait_set', 11, 100, 60, false) returning id)
    insert into ids select 's11', id from x;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, general, price_gold, cooldown_minutes, active)
    values ((select id from ids where name = 'g2'), 2, 'Wieszcz', 5, 3, 10, 60, true) returning id)
    insert into ids select 'seer', id from x$$, 'admin dodaje oferty kosmetyki i generała');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, price_gold, cooldown_minutes)
    values ((select id from ids where name = 'g3'), 1, 'Bez id', 8, 'portrait_set', 100, 60)$$, '23514', null,
  'kosmetyka bez id elementu odrzucona');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item,
      cooldown_minutes)
    values ((select id from ids where name = 'g3'), 1, 'Bez ceny', 8, 'portrait_set', 8, 60)$$, '23514', null,
  'kosmetyka bez ceny odrzucona');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, price_gold,
      cooldown_minutes)
    values ((select id from ids where name = 'g3'), 1, 'Za darmo', 8, 'portrait_set', 8, 0, 60)$$, '23514', null,
  'kosmetyka za 0 złota odrzucona');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, price_gold,
      ad, daily_limit)
    values ((select id from ids where name = 'g3'), 1, 'Za reklamę', 8, 'portrait_set', 8, 100, true, 1)$$, '23514', null,
  'kosmetyka za reklamę odrzucona');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, price_gold,
      cooldown_minutes)
    values ((select id from ids where name = 'g3'), 1, 'Ligowy', 8, 'portrait_set', 0, 100, 60)$$, 'P0001',
  'cosmetic_not_for_sale', 'zestaw ligowy nie jest na sprzedaż');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, price_gold,
      cooldown_minutes)
    values ((select id from ids where name = 'g3'), 1, 'Nieznany', 8, 'portrait_set', 99, 100, 60)$$, 'P0001',
  'cosmetic_not_for_sale', 'element spoza katalogu odrzucony');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, resource, amount, cosmetic_kind,
      cosmetic_item, cooldown_minutes)
    values ((select id from ids where name = 'g3'), 1, 'Mieszana', 0, 0, 10, 'portrait_set', 8, 60)$$, '23514', null,
  'surowiec z elementem kosmetyki odrzucony');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, price_gold,
      cooldown_minutes)
    values ((select id from ids where name = 'wagon'), 1, 'W wozie', 8, 'portrait_set', 8, 100, 60)$$, 'P0001',
  'cosmetic_not_merchant', 'kosmetyka nie w wozie kupca');
reset role;

-- ---- katalog Targu ----
select pg_temp.as_player('00000000-0000-0000-0000-0000001069a1');
set local role authenticated;
select is((select row(kind, cosmetic_kind, cosmetic_item, price_gold, owned, next_available_at)::text
    from public.shop_catalog() where offer_id = (select id from ids where name = 's6')),
  '(8,portrait_set,6,50,f,)', 'katalog oddaje element, cenę i owned');
select ok((select owned is null and cosmetic_kind is null from public.shop_catalog()
    where offer_id = (select id from ids where name = 'seer')), 'inne rodzaje bez elementu i bez owned');
reset role;

-- ---- zamki (stan zaufany z serwera) i zestaw od admina ----
select pg_temp.as_server();
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000001069a1', 1, 12, pg_temp.castle(170)),
  ('00000000-0000-0000-0000-0000001069b1', 2, 12, pg_temp.castle(30)),
  ('00000000-0000-0000-0000-0000001069c1', 3, 12, pg_temp.castle(170));
insert into public.entitlements (player_id, kind, item, source)
values ('00000000-0000-0000-0000-0000001069c1', 'portrait_set', 6, 'admin');

-- ---- odbiór ----
set local role service_role;
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000001069b1', (select id from ids where name = 's6'))$$,
  'P0001', 'no_gold', 'bez złota nie');
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000001069c1', (select id from ids where name = 's6'))$$,
  'P0001', 'already_owned', 'zestaw od admina: drugi raz nie kupisz');
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000001069a1', (select id from ids where name = 's11'))$$,
  'P0001', 'offer_unavailable', 'nieaktywna oferta niedostępna');
select is((select row(kind, price_gold, next_available_at)::text from public.claim_offer(
    '00000000-0000-0000-0000-0000001069a1', (select id from ids where name = 's6'))), '(8,50,)',
  'A kupuje zestaw, bez odnowienia');
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000001069a1', (select id from ids where name = 's6'))$$,
  'P0001', 'already_owned', 'drugi zakup odrzucony');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001069a1'), '{portrait_set:6:gold}'::text[],
  'odblokowanie ze źródłem gold');
select is((select row(kind, cosmetic_kind, cosmetic_item, price_gold)::text from public.shop_claims
    where player_id = '00000000-0000-0000-0000-0000001069a1'), '(8,portrait_set,6,50)', 'odbiór zapisany z elementem i ceną');
select is((select amounts from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000001069a1'),
  '{0, 0, 0, -50}'::bigint[], 'cenę zdejmuje serwer przez łup czekający');
reset role;
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000001069a1', '{"roster": []}', 0), 125::bigint,
  'górna granica złota: 175 - 50 za zestaw');
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000001069b1', '{"roster": []}', 0), 175::bigint,
  'nieudany zakup nie zmienia złota');
set local role service_role;
select is((select row(kind, price_gold)::text from public.claim_offer(
    '00000000-0000-0000-0000-0000001069a1', (select id from ids where name = 'o0'))), '(8,50)', 'A kupuje rogi');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001069a1'),
  '{portrait_ornament:0:gold,portrait_set:6:gold}'::text[], 'ozdoba też ze źródłem gold');
select is((select amounts from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000001069a1'),
  '{0, 0, 0, -100}'::bigint[], 'druga cena w łupie czekającym');
-- element zdjęty ze sprzedaży po utworzeniu oferty (tylko migracja zmienia katalog)
reset role;
update public.cosmetic_items set obtained = '{admin}' where kind = 'portrait_set' and item = 7;
set local role service_role;
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000001069a1', (select id from ids where name = 's7'))$$,
  'P0001', 'offer_unavailable', 'element bez shop w katalogu nie do kupienia');
select is((select row(kind, general, price_gold, next_available_at)::text from public.claim_offer(
    '00000000-0000-0000-0000-0000001069a1', (select id from ids where name = 'seer'))), '(5,3,10,)',
  'generał ze sklepu dalej do kupienia');
reset role;
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000001069a1', '{"roster": [{"kind": 3, "level": 1}]}', 0),
  65::bigint, 'górna granica złota: 175 - 50 - 50 - 10 za Wieszcza');

-- ---- katalog po zakupie ----
select pg_temp.as_player('00000000-0000-0000-0000-0000001069a1');
set local role authenticated;
select is((select row(owned, next_available_at)::text from public.shop_catalog()
    where offer_id = (select id from ids where name = 's6')), '(t,)', 'A: owned po zakupie, bez odnowienia');
select pg_temp.as_player('00000000-0000-0000-0000-0000001069b1');
select is((select owned from public.shop_catalog() where offer_id = (select id from ids where name = 's6')), false,
  'B: owned tylko własny');

-- ---- uprawnienia ----
select is((select count(*)::int from public.shop_claims where player_id = '00000000-0000-0000-0000-0000001069a1'), 0,
  'B nie widzi odbiorów A');
select throws_ok($$insert into public.entitlements (player_id, kind, item, source)
    values ('00000000-0000-0000-0000-0000001069b1', 'portrait_set', 8, 'gold')$$, '42501', null,
  'gracz nie dopisze sobie zestawu');
select throws_ok($$insert into public.shop_claims (player_id, offer_id, kind, cosmetic_kind, cosmetic_item, price_gold)
    values ('00000000-0000-0000-0000-0000001069b1', (select id from ids where name = 's6'), 8, 'portrait_set', 6, 1)$$,
  '42501', null, 'gracz nie dopisze sobie odbioru');
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000001069b1', (select id from ids where name = 's6'))$$,
  '42501', null, 'gracz nie woła claim_offer sam');
reset role;

-- ---- „Zacznij od nowa” i nowy sezon ----
select pg_temp.as_server();
select lives_ok($$select private.reset_castle_rows('00000000-0000-0000-0000-0000001069a1')$$, '„Zacznij od nowa” A');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001069a1'),
  '{portrait_ornament:0:gold,portrait_set:6:gold}'::text[], '„Zacznij od nowa” nie zabiera zakupów');
insert into public.seasons (starts_at, ends_at) values (now() - interval '30 days', now() - interval '2 days');
select private.season_tick();
select is((select status from public.seasons where number = 1), 'settled', 'Sezon 1 rozliczony');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001069a1'),
  '{portrait_ornament:0:gold,portrait_set:6:gold}'::text[], 'nowy sezon nie zabiera zakupów');

-- ---- usunięcie konta ----
delete from auth.users where id = '00000000-0000-0000-0000-0000001069a1';
select ok(not exists (select 1 from public.entitlements where player_id = '00000000-0000-0000-0000-0000001069a1')
  and not exists (select 1 from public.shop_claims where player_id = '00000000-0000-0000-0000-0000001069a1'),
  'zakupy i odbiory kasują się z kontem');

select * from finish();
rollback;
