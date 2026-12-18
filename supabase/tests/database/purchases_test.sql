-- Testy płatności Google Play (#893, ADR 0116, ADR 0167, migracja `*_purchases.sql`), uruchamiane przez
-- `supabase test db` (pgTAP).
-- Kryteria: ten sam token daje złoto raz; opłacony zakup ze zgodą przechodzi po wyłączeniu flagi; bez zgody, z innym
-- kontem albo produktem nic nie daje; limit tygodnia i sezonu liczy serwer, także między sezonami; płatność w toku nic
-- nie daje, dopóki Google jej nie potwierdzi; zwrot nie zabiera złota, 3 zwroty blokują do zdjęcia przez admina; konta
-- testowe kupują bez flagi; zapis zamku z kupionym złotem przechodzi; złoto kupione w nowym sezonie nie ginie przy
-- zerowaniu; gracz czyta tylko swoje zakupy, bez tokenu; po usunięciu konta zostaje wiersz bez gracza.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(84);

insert into auth.users (id, is_anonymous) values
  ('00000000-0000-0000-0000-0000000893f1', false),  -- admin
  ('00000000-0000-0000-0000-0000000893a1', false),  -- A: Google
  ('00000000-0000-0000-0000-0000000893b1', false),  -- B: Google, limity
  ('00000000-0000-0000-0000-0000000893c1', true),   -- C: konto anonimowe
  ('00000000-0000-0000-0000-0000000893d1', false),  -- D: Google, start sezonu
  ('00000000-0000-0000-0000-0000000893e1', false);  -- E: Google, konto testowe
insert into auth.identities (user_id, provider)
select id, 'google' from auth.users where id::text like '00000000-0000-0000-0000-0000000893%' and not is_anonymous;

create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000893f1", "role": "authenticated",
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
grant execute on function pg_temp.castle(integer) to authenticated;
create function pg_temp.offer(p_product text) returns bigint language sql as $$
  select id from public.shop_offers where play_product_id = p_product and archived_at is null
$$;
create function pg_temp.sha(p_id uuid) returns text language sql as $$
  select encode(sha256(convert_to(p_id::text, 'UTF8')), 'hex')
$$;
-- zakup „z Google”: zgoda, konto i stan; wynik jako tekst `status gold consume`
create function pg_temp.apply(p_player uuid, p_product text, p_token text, p_intent uuid, p_state text) returns text
language sql as $$
  select concat_ws(' ', a.status, a.gold, a.consume) from public.purchase_apply(
    p_product, p_token, 'GPA.' || p_token, p_intent, pg_temp.sha(p_player), p_state, false, now()) a
$$;
create function pg_temp.loot(p_player uuid) returns bigint language sql as $$
  select coalesce((select amounts[4] from public.castle_loot_pending where player_id = p_player), 0)
$$;
create temp table ids (name text primary key, id uuid);
grant select, insert, update on ids to service_role;

-- ---- schemat i dane startowe ----
select is((select count(*)::int from pg_class c where c.relrowsecurity and c.oid in ('public.purchases'::regclass,
    'public.purchase_settings'::regclass, 'public.purchase_blocks'::regclass, 'public.purchase_testers'::regclass,
    'private.purchase_intents'::regclass, 'private.purchase_calls'::regclass)), 6, 'RLS na wszystkich tabelach');
select is((select array_agg(season_gold_limit) from public.purchase_settings), '{1000}'::integer[],
  'limit sezonu: 1000 złota');
select is((select array_agg(format('%s:%s:%s', play_product_id, amount, weekly_limit) order by amount)
    from public.shop_offers where play_product_id is not null),
  '{gold_50:50:6,gold_150:150:6,gold_400:400:6}'::text[], 'trzy paczki, każda 6 razy w tygodniu');
select ok((select not enabled and kind = 'feature' from public.feature_flags where key = 'purchases'),
  'flaga purchases wyłączona');
select is(private.purchase_week_start('2026-12-13T22:59:59Z'), '2026-12-06T23:00:00Z'::timestamptz,
  'niedziela 23:59 w Warszawie to jeszcze stary tydzień');
select is(private.purchase_week_start('2026-12-13T23:00:00Z'), '2026-12-13T23:00:00Z'::timestamptz,
  'poniedziałek 00:00 w Warszawie zaczyna tydzień');

-- ---- oferty: ograniczenia ----
select pg_temp.as_admin();
set local role authenticated;
select lives_ok($$insert into public.shop_groups (name, active) values ('Test 893', false)$$, 'admin dodaje grupę');
select lives_ok($$insert into public.shop_groups (name, active, merchant) values ('Wóz 893', false, true)$$,
  'admin dodaje wóz');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, resource, amount, play_product_id, weekly_limit)
    values ((select id from public.shop_groups where name = 'Test 893'), 1, 'Drewno', 0, 0, 50, 'wood_50', 6)$$,
  '23514', null, 'za pieniądze tylko złoto');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, resource, amount, play_product_id)
    values ((select id from public.shop_groups where name = 'Test 893'), 1, 'Bez limitu', 0, 3, 50, 'gold_60')$$,
  '23514', null, 'za pieniądze zawsze z limitem tygodnia');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, resource, amount, play_product_id, weekly_limit)
    values ((select id from public.shop_groups where name = 'Test 893'), 1, 'Drugi raz', 0, 3, 50, 'gold_50', 6)$$,
  '23505', null, 'jeden produkt to jedna żywa oferta');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, resource, amount, play_product_id, weekly_limit)
    values ((select id from public.shop_groups where name = 'Wóz 893'), 1, 'W wozie', 0, 3, 50, 'gold_70', 6)$$,
  'P0001', 'merchant_no_purchases', 'nie w wozie kupca');
reset role;

-- ---- flaga, konto testowe, logowanie Google ----
select pg_temp.as_admin();
set local role authenticated;
select lives_ok($$insert into public.purchase_testers (player_id) values ('00000000-0000-0000-0000-0000000893e1')$$,
  'admin dodaje konto testowe');
reset role;
select pg_temp.as_server();
set local role service_role;
select throws_ok($$select * from public.purchase_start('00000000-0000-0000-0000-0000000893a1', pg_temp.offer('gold_50'))$$,
  'P0001', 'purchases_disabled', 'bez flagi nie ma zgody');
select is(public.purchase_catalog('00000000-0000-0000-0000-0000000893a1'), '{"open": false, "offers": []}'::jsonb,
  'bez flagi katalog jest pusty');
select is(jsonb_array_length(public.purchase_catalog('00000000-0000-0000-0000-0000000893e1') -> 'offers'), 3,
  'konto testowe widzi 3 oferty bez flagi');
select lives_ok($$select * from public.purchase_start('00000000-0000-0000-0000-0000000893e1', pg_temp.offer('gold_50'))$$,
  'konto testowe dostaje zgodę bez flagi');
reset role;
update public.feature_flags set enabled = true where key = 'purchases';
set local role service_role;
select throws_ok($$select * from public.purchase_start('00000000-0000-0000-0000-0000000893c1', pg_temp.offer('gold_50'))$$,
  'P0001', 'google_required', 'konto anonimowe nie kupi');
select throws_ok($$select * from public.purchase_start('00000000-0000-0000-0000-0000000893a1', 0)$$,
  'P0001', 'offer_unavailable', 'nieznana oferta');

-- ---- zgoda ----
select is((select row(product_id, account_id, gold)::text
    from public.purchase_start('00000000-0000-0000-0000-0000000893a1', pg_temp.offer('gold_50'))),
  row('gold_50'::text, pg_temp.sha('00000000-0000-0000-0000-0000000893a1'), 50)::text,
  'zgoda: produkt, skrót konta i złoto');
insert into ids select 'a1', intent_id
  from public.purchase_start('00000000-0000-0000-0000-0000000893a1', pg_temp.offer('gold_50'));
reset role;
select is((select count(*)::int from private.purchase_intents where player_id = '00000000-0000-0000-0000-0000000893a1'), 1,
  'ponowne „Kup” oddaje tę samą zgodę');

-- ---- darmowy sklep nie zna płatnych ofert ----
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000893a1', 1, 12, pg_temp.castle(170));
set local role service_role;
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000893a1', pg_temp.offer('gold_50'))$$,
  'P0001', 'offer_unavailable', 'claim_offer nie odda płatnej oferty za darmo');
reset role;
select pg_temp.as_player('00000000-0000-0000-0000-0000000893a1');
set local role authenticated;
select is((select count(*)::int from public.shop_catalog() where offer_id in (select id from public.shop_offers
    where play_product_id is not null)), 0, 'shop_catalog bez płatnych ofert');
reset role;

-- ---- przyznanie: zgoda, konto, produkt, stan ----
select pg_temp.as_server();
-- flaga wyłączona po zgodzie: opłacony zakup i tak przechodzi
update public.feature_flags set enabled = false where key = 'purchases';
set local role service_role;
select is(pg_temp.apply('00000000-0000-0000-0000-0000000893a1', 'gold_50', 'tok-1', null, 'purchased'),
  'no_consent 0 f', 'bez zgody nic');
select is(pg_temp.apply('00000000-0000-0000-0000-0000000893b1', 'gold_50', 'tok-1', (select id from ids where name = 'a1'),
    'purchased'), 'no_consent 0 f', 'zgoda z innym kontem nic nie daje');
select is(pg_temp.apply('00000000-0000-0000-0000-0000000893a1', 'gold_400', 'tok-1', (select id from ids where name = 'a1'),
    'purchased'), 'no_consent 0 f', 'zgoda na inny produkt nic nie daje');
select throws_ok($$select pg_temp.apply('00000000-0000-0000-0000-0000000893a1', 'gold_50', 'tok-1',
    (select id from ids where name = 'a1'), 'cokolwiek')$$, 'P0001', 'bad_state', 'nieznany stan odrzucony');
select is(pg_temp.apply('00000000-0000-0000-0000-0000000893a1', 'gold_50', 'tok-1', (select id from ids where name = 'a1'),
    'pending'), 'pending 0 f', 'płatność w toku nic nie daje');
select is(pg_temp.loot('00000000-0000-0000-0000-0000000893a1'), 0::bigint, 'w toku: bez złota');
select is(pg_temp.apply('00000000-0000-0000-0000-0000000893a1', 'gold_50', 'tok-2', (select id from ids where name = 'a1'),
    'purchased'), 'no_consent 0 f', 'zgoda w toku należy do swojego tokenu');
select is(pg_temp.apply('00000000-0000-0000-0000-0000000893a1', 'gold_50', 'tok-1', (select id from ids where name = 'a1'),
    'purchased'), 'granted 50 t', 'zaksięgowana płatność daje złoto mimo wyłączonej flagi');
select is(pg_temp.apply('00000000-0000-0000-0000-0000000893a1', 'gold_50', 'tok-1', (select id from ids where name = 'a1'),
    'purchased'), 'already 50 t', 'ten sam token drugi raz: bez złota, consume do ponowienia');
select is(pg_temp.loot('00000000-0000-0000-0000-0000000893a1'), 50::bigint, 'złoto przyznane raz');
select lives_ok($$select public.purchase_consumed('tok-1')$$, 'zapis consume');
select is(pg_temp.apply('00000000-0000-0000-0000-0000000893a1', 'gold_50', 'tok-1', (select id from ids where name = 'a1'),
    'purchased'), 'already 50 f', 'po consume nic do zrobienia');
select is(pg_temp.apply('00000000-0000-0000-0000-0000000893a1', 'gold_50', 'tok-3', (select id from ids where name = 'a1'),
    'purchased'), 'no_consent 0 f', 'zużyta zgoda nie działa drugi raz');
reset role;

-- ---- odwołana płatność w toku ----
update public.feature_flags set enabled = true where key = 'purchases';
set local role service_role;
insert into ids select 'a2', intent_id
  from public.purchase_start('00000000-0000-0000-0000-0000000893a1', pg_temp.offer('gold_150'));
select is(pg_temp.apply('00000000-0000-0000-0000-0000000893a1', 'gold_150', 'tok-4', (select id from ids where name = 'a2'),
    'pending'), 'pending 0 f', 'druga płatność w toku');
select is((public.purchase_catalog('00000000-0000-0000-0000-0000000893a1') ->> 'season_used')::int, 200,
  'płatność w toku zajmuje limit');
select is(pg_temp.apply('00000000-0000-0000-0000-0000000893a1', 'gold_150', 'tok-4', (select id from ids where name = 'a2'),
    'canceled'), 'canceled 0 f', 'Google odwołał płatność');
select is((public.purchase_catalog('00000000-0000-0000-0000-0000000893a1') ->> 'season_used')::int, 50,
  'odwołana płatność zwalnia limit');
reset role;

-- ---- zapis zamku z kupionym złotem (budżet złota) ----
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000893a1', '{"roster": []}', 0), 225::bigint,
  'górna granica złota: 175 + 50 z zakupu');
select pg_temp.as_player('00000000-0000-0000-0000-0000000893a1');
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(170)
    where player_id = '00000000-0000-0000-0000-0000000893a1'$$, 'zapis zamku z kupionym złotem przechodzi');
reset role;
select is((select data -> 'economy' -> 'amounts' ->> 3 from public.castles
    where player_id = '00000000-0000-0000-0000-0000000893a1'), '220', 'złoto z zakupu w zamku');

-- ---- limity ----
select pg_temp.as_server();
insert into public.purchases (player_id, product_id, gold, purchase_token, purchased_at)
select '00000000-0000-0000-0000-0000000893b1', 'gold_50', 50, 'b50-' || n, now() from generate_series(1, 6) n;
set local role service_role;
select throws_ok($$select * from public.purchase_start('00000000-0000-0000-0000-0000000893b1', pg_temp.offer('gold_50'))$$,
  'P0001', 'weekly_limit', 'siódma ta sama paczka w tygodniu nie');
select lives_ok($$select * from public.purchase_start('00000000-0000-0000-0000-0000000893b1', pg_temp.offer('gold_150'))$$,
  'inna paczka ma własny limit');
reset role;
update public.purchases set granted_at = private.purchase_week_start(now()) - interval '1 second' where purchase_token = 'b50-1';
insert into public.purchases (player_id, product_id, gold, purchase_token, purchased_at)
select '00000000-0000-0000-0000-0000000893b1', 'gold_150', 150, 'b150-' || n, now() from generate_series(1, 4) n;
delete from private.purchase_intents where player_id = '00000000-0000-0000-0000-0000000893b1';
set local role service_role;
-- w sezonie 6 × 50 + 4 × 150 = 900
select throws_ok($$select * from public.purchase_start('00000000-0000-0000-0000-0000000893b1', pg_temp.offer('gold_150'))$$,
  'P0001', 'season_limit', '900 + 150 przekracza 1000');
select lives_ok($$select * from public.purchase_start('00000000-0000-0000-0000-0000000893b1', pg_temp.offer('gold_50'))$$,
  'nowy tydzień i 950 złota: zgoda');
reset role;
select pg_temp.as_admin();
set local role authenticated;
select lives_ok($$update public.purchase_settings set season_gold_limit = 1050$$, 'admin zmienia limit sezonu');
reset role;
select pg_temp.as_server();
set local role service_role;
select throws_ok($$select * from public.purchase_start('00000000-0000-0000-0000-0000000893b1', pg_temp.offer('gold_150'))$$,
  'P0001', 'season_limit', 'świeża zgoda na inną paczkę zajmuje limit');
reset role;
update private.purchase_intents set updated_at = now() - interval '11 minutes'
where player_id = '00000000-0000-0000-0000-0000000893b1';
set local role service_role;
select lives_ok($$select * from public.purchase_start('00000000-0000-0000-0000-0000000893b1', pg_temp.offer('gold_150'))$$,
  'po 10 minutach zgoda nie zajmuje limitu');
reset role;

-- ---- sezon się zaczął, a zamek czeka na zerowanie: bez wydatków złota w Targu ----
-- D: zamek z 50 złota; odmowa działa od `starts_at`, także przed pierwszym `season_tick`
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000000893d1', 8931, 12, pg_temp.castle(50));
with g as (insert into public.shop_groups (name, sort_order, active) values ('Dwór 893', 99, true) returning id)
insert into public.shop_offers (group_id, slot, name, kind, general, price_gold, cooldown_minutes, active)
select id, 1, 'Wieszcz 893', 5, 3, 150, 60, true from g;
set local role service_role;
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000893d1',
  (select id from public.shop_offers where name = 'Wieszcz 893'))$$, 'P0001', 'no_gold', 'przed sezonem Targ działa');
reset role;

-- ---- start sezonu: złoto kupione w nowym sezonie zostaje, starsze przepada ----
insert into public.purchases (player_id, product_id, gold, purchase_token, purchased_at, granted_at) values
  ('00000000-0000-0000-0000-0000000893d1', 'gold_400', 400, 'd-old', now() - interval '1 hour', now() - interval '1 hour'),
  ('00000000-0000-0000-0000-0000000893d1', 'gold_150', 150, 'd-new', now(), now());
insert into public.castle_loot_pending (player_id, amounts)
values ('00000000-0000-0000-0000-0000000893d1', '{10, 0, 0, 550}')
on conflict (player_id) do update set amounts = excluded.amounts;
insert into public.seasons (starts_at, ends_at) values (now(), now() + interval '42 days');
set local role service_role;
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000893d1',
  (select id from public.shop_offers where name = 'Wieszcz 893'))$$, 'P0001', 'season_reset_pending',
  'zamek czeka na zerowanie: bez wydatków złota w Targu');
reset role;
select private.season_tick();
select is((select amounts from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000893d1'),
  '{0, 0, 0, 150}'::bigint[], 'nowy sezon: zostaje tylko złoto kupione od jego startu');
select ok(not private.season_reset_waiting('00000000-0000-0000-0000-0000000893d1'), 'po zerowaniu Targ znowu działa');
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data)
  select p.id, p.season_seed, 12, pg_temp.castle(50) from public.players p
  where p.id = '00000000-0000-0000-0000-0000000893d1'$$,
  'nowy zamek z kupionym złotem się zapisuje');

-- ---- limit sezonu liczy się od końca poprzedniego ----
alter table public.seasons disable trigger user;
update public.purchases set granted_at = now() - interval '2 days' where purchase_token = 'd-old';
update public.seasons set starts_at = now() - interval '40 days', ends_at = now() - interval '1 day';
select is(private.purchase_gold('00000000-0000-0000-0000-0000000893d1', private.purchase_season_start(), null), 150::bigint,
  'zakup po końcu sezonu liczy się do następnego, wcześniejszy nie');
update public.seasons set status = 'cancelled';
select is(private.purchase_gold('00000000-0000-0000-0000-0000000893d1', private.purchase_season_start(), null), 550::bigint,
  'odwołany sezon nie zeruje limitu');
alter table public.seasons enable trigger user;

-- ---- zwroty i blokada ----
-- B ma już 900 złota i świeżą zgodę: wysoki limit, żeby o odmowie decydowała tylko blokada
update public.purchase_settings set season_gold_limit = 5000;
update public.purchases set consumed_at = now() where purchase_token in ('b50-1', 'b50-2', 'b50-3', 'b50-5', 'b50-6', 'b150-1');
create temp table loot_before as select pg_temp.loot('00000000-0000-0000-0000-0000000893b1') as gold;
set local role service_role;
select is(public.purchase_refund('nieznany'), 'unknown', 'zwrot zakupu bez zgody niczego nie liczy');
select is(public.purchase_refund('b50-1'), 'refunded', 'pierwszy zwrot');
select is(public.purchase_refund('b50-1'), 'already', 'to samo powiadomienie drugi raz');
select is(public.purchase_refund('b50-2'), 'refunded', 'drugi zwrot');
select is(public.purchase_refund('b50-4'), 'refunded', 'zwrot zakupu bez consume (zwraca Google)');
select lives_ok($$select * from public.purchase_start('00000000-0000-0000-0000-0000000893b1', pg_temp.offer('gold_50'))$$,
  'po 2 liczonych zwrotach dalej można kupować');
select is(public.purchase_refund('b50-3'), 'refunded', 'trzeci zwrot');
select throws_ok($$select * from public.purchase_start('00000000-0000-0000-0000-0000000893b1', pg_temp.offer('gold_50'))$$,
  'P0001', 'purchases_blocked', 'po 3 zwrotach blokada');
select is(pg_temp.apply('00000000-0000-0000-0000-0000000893b1', 'gold_50', 'b50-3', null, 'purchased'), 'refunded 50 f',
  'zwrócony token nie daje złota');
reset role;
select is(pg_temp.loot('00000000-0000-0000-0000-0000000893b1'), (select gold from loot_before), 'zwrot nie zabiera złota');

-- ---- uprawnienia gracza ----
select pg_temp.as_player('00000000-0000-0000-0000-0000000893b1');
set local role authenticated;
select is((select count(*)::int from public.purchases where product_id = 'gold_50'
    and player_id = '00000000-0000-0000-0000-0000000893b1'), 6, 'B czyta własne zakupy');
select is((select count(*)::int from public.purchases where player_id is distinct from '00000000-0000-0000-0000-0000000893b1'), 0,
  'B nie widzi cudzych zakupów');
select throws_ok($$select purchase_token from public.purchases$$, '42501', null, 'gracz nie czyta tokenu');
select throws_ok($$insert into public.purchases (player_id, product_id, gold, purchase_token, purchased_at)
    values ('00000000-0000-0000-0000-0000000893b1', 'gold_400', 400, 'moj', now())$$, '42501', null,
  'gracz nie dopisze sobie zakupu');
select throws_ok($$select * from public.purchase_apply('gold_50', 'x', 'x', null, 'x', 'purchased', false, now())$$,
  '42501', null, 'gracz nie przyzna sobie złota');
select throws_ok($$select * from private.purchase_intents$$, '42501', null, 'gracz nie czyta zgód');
select throws_ok($$insert into public.purchase_testers (player_id) values ('00000000-0000-0000-0000-0000000893b1')$$,
  '42501', null, 'gracz nie zrobi z siebie konta testowego');
update public.purchase_blocks set lifted_at = now();
update public.purchase_settings set season_gold_limit = 100000;
select is((select count(*)::int from public.purchase_blocks) + (select count(*)::int from public.purchase_settings)
    + (select count(*)::int from public.purchase_testers), 0, 'gracz nie widzi blokad, ustawień i kont testowych');
reset role;
select ok((select lifted_at is null from public.purchase_blocks where player_id = '00000000-0000-0000-0000-0000000893b1')
  and (select season_gold_limit = 5000 from public.purchase_settings), 'gracz nie zdjął blokady ani nie zmienił limitu');
set local role anon;
select throws_ok($$select id from public.purchases$$, '42501', null, 'anon nie czyta zakupów');
reset role;

-- ---- admin zdejmuje blokadę ----
select pg_temp.as_admin();
set local role authenticated;
select lives_ok($$update public.purchase_blocks set lifted_at = '2000-01-01'
    where player_id = '00000000-0000-0000-0000-0000000893b1'$$, 'admin zdejmuje blokadę');
reset role;
select is((select row(lifted_at = now(), lifted_by)::text from public.purchase_blocks
    where player_id = '00000000-0000-0000-0000-0000000893b1'), '(t,00000000-0000-0000-0000-0000000893f1)',
  'czas i admin z serwera');
select pg_temp.as_server();
set local role service_role;
select lives_ok($$select * from public.purchase_start('00000000-0000-0000-0000-0000000893b1', pg_temp.offer('gold_50'))$$,
  'po zdjęciu blokady znowu można kupować');

-- ---- limit żądań ----
select lives_ok($$select public.purchase_call('00000000-0000-0000-0000-0000000893a1') from generate_series(1, 30)$$,
  '30 żądań na 10 minut');
select throws_ok($$select public.purchase_call('00000000-0000-0000-0000-0000000893a1')$$, 'P0001', 'rate_limited',
  '31. żądanie odrzucone');
reset role;

-- ---- usunięcie konta i retencja ----
delete from auth.users where id = '00000000-0000-0000-0000-0000000893b1';
select ok((select count(*) = 10 and bool_and(player_id is null) from public.purchases where purchase_token like 'b%')
  and not exists (select 1 from private.purchase_intents where player_id = '00000000-0000-0000-0000-0000000893b1')
  and not exists (select 1 from public.purchase_blocks), 'po usunięciu konta zostają zakupy bez gracza');
update public.purchases set purchased_at = date_trunc('year', now()) - interval '5 years 2 days' where purchase_token = 'b50-1';
update public.purchases set purchased_at = date_trunc('year', now()) - interval '4 years 360 days' where purchase_token = 'b50-2';
select private.purge_purchases();
select is((select array_agg(purchase_token order by purchase_token) from public.purchases
    where purchase_token in ('b50-1', 'b50-2')), '{b50-2}'::text[], 'dowód znika 5 lat po końcu roku zakupu');

select * from finish();
rollback;
