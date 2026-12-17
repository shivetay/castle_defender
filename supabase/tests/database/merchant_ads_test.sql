-- Testy ofert wozu kupca za reklamę (ADR 0174, migracja `*_merchant_ads.sql`), pgTAP.
-- Kryteria: w wozie reklama tylko za surowiec, pakiet i skrócenie, bez pieczęci; katalog wozu podaje ją tylko
-- z `p_ads`, a katalog reklam Targu nigdy; nonce tylko w wizycie; jedna nagroda na wizytę, także z dwóch nonce
-- i po odjeździe; poza limitem doby oferty i łącznym; gracz nie woła ad_start ani ad_grant.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(24);

delete from public.shop_offers;
delete from public.shop_groups;

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000174a1');
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000000174a1', 1, 12, jsonb_build_object(
  'profile', jsonb_build_object('castle_name', 'Gród'),
  'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2]]'::jsonb),
  'economy', jsonb_build_object('amounts', '[100, 100, 100, 0]'::jsonb),
  'research', jsonb_build_object('done', '[]'::jsonb)));
insert into public.feature_flags (key, kind, label, enabled) values ('ads', 'feature', 'Reklamy', true)
  on conflict (key) do update set enabled = true;
insert into public.feature_flags (key, kind, label, enabled, starts_at, ends_at)
  values ('offer.merchant_wagon', 'offer', 'Wóz kupca', false, now() - interval '1 hour', now() + interval '1 day')
  on conflict (key) do update set enabled = false, starts_at = excluded.starts_at, ends_at = excluded.ends_at;

create temp table ids (name text primary key, id bigint);
grant select on ids to authenticated, service_role;
create temp table nonces (name text primary key, nonce uuid);
grant select, insert on nonces to service_role;
create function pg_temp.start(p_name text, p_offer text) returns void language sql as $$
  insert into nonces select p_name, s.nonce
  from public.ad_start('00000000-0000-0000-0000-0000000174a1', (select id from ids where name = p_offer), null) s
$$;
create function pg_temp.grant_ad(p_name text, p_tx text) returns text language sql as $$
  select g.status || coalesce(':' || g.reason, '')
  from public.ad_grant('00000000-0000-0000-0000-0000000174a1', (select nonce from nonces where name = p_name), p_tx) g
$$;
grant execute on function pg_temp.start(text, text), pg_temp.grant_ad(text, text) to service_role;

-- ---- oferty: reklama w wozie i w Targu ----
with g as (insert into public.shop_groups (name, sort_order, active, merchant) values ('Wóz kupca', 1, true, true) returning id)
  insert into ids select 'wagon', id from g;
with g as (insert into public.shop_groups (name, sort_order, active) values ('Reklamy', 2, true) returning id)
  insert into ids select 'market', id from g;
with x as (insert into public.shop_offers (group_id, slot, name, kind, resource, amount, active, ad, daily_limit)
  values ((select id from ids where name = 'wagon'), 1, 'Złoto kupca', 0, 3, 40, true, true, 1) returning id)
  insert into ids select 'ad', id from x;
with x as (insert into public.shop_offers (group_id, slot, name, kind, resource, amount, active, cooldown_minutes, price_gold)
  values ((select id from ids where name = 'wagon'), 2, 'Drewno', 0, 0, 50, true, 43200, 10) returning id)
  insert into ids select 'gold', id from x;
with x as (insert into public.shop_offers (group_id, slot, name, kind, resource, amount, active, ad, daily_limit)
  values ((select id from ids where name = 'market'), 1, 'Skarb', 0, 3, 10, true, true, 50) returning id)
  insert into ids select 'market_ad', id from x;

select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, boost_minutes, active, ad, daily_limit)
  values ((select id from ids where name = 'wagon'), 3, 'x2', 4, 60, true, true, 1)$$,
  'P0001', 'merchant_ad_kind', 'wóz bez ×2 za reklamę');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, active, ad, daily_limit)
  values ((select id from ids where name = 'wagon'), 3, 'Talon', 6, true, true, 1)$$,
  'P0001', 'merchant_ad_kind', 'wóz bez talonu na zwiad');
select throws_ok($$update public.shop_offers set seal = true where id = (select id from ids where name = 'ad')$$,
  'P0001', 'merchant_no_seal', 'oferta wozu nie jest pieczęcią');
select throws_ok($$update public.shop_offers set price_gold = 5 where id = (select id from ids where name = 'ad')$$,
  '23514', null, 'albo złoto, albo reklama');

-- ---- bez wizyty ----
set local role service_role;
select throws_ok($$select pg_temp.start('x', 'ad')$$, 'P0001', 'offer_unavailable', 'bez wizyty nie ma nonce');
reset role;
update public.feature_flags set enabled = true where key = 'offer.merchant_wagon';

-- ---- katalogi w czasie wizyty ----
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000174a1", "role": "authenticated"}', true);
set local role authenticated;
select is((select array_agg(c.name) from public.merchant_catalog() c), '{Drewno}'::text[], 'starsza gra nie widzi reklamy w wozie');
select is((select array_agg(c.name || ':' || c.ad || ':' || c.bought order by c.slot) from public.merchant_catalog(true) c),
  '{Złoto kupca:true:false,Drewno:false:false}'::text[], 'nowa gra dostaje obie oferty ze znacznikiem');
select is((select array_agg(c.name) from public.ad_catalog() c), '{Skarb}'::text[], 'katalog reklam Targu bez wozu');
select throws_ok($$select * from public.ad_start('00000000-0000-0000-0000-0000000174a1', 1, null)$$, '42501', null,
  'gracz nie woła ad_start');
select throws_ok($$select * from public.ad_grant('00000000-0000-0000-0000-0000000174a1', gen_random_uuid(), 'tx')$$, '42501', null,
  'gracz nie woła ad_grant');
reset role;

-- ---- nagroda raz na wizytę ----
set local role service_role;
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000174a1', (select id from ids where name = 'ad'))$$,
  'P0001', 'offer_unavailable', 'reklamy nie da się odebrać za darmo');
select lives_ok($$select pg_temp.start('n1', 'ad')$$, 'nonce w czasie wizyty');
select lives_ok($$select pg_temp.start('n2', 'ad')$$, 'drugi nonce przed nagrodą');
select is(pg_temp.grant_ad('n1', 'tx-wagon-1'), 'granted', 'SSV daje nagrodę');
reset role;
-- wyścig: ad_start wyprzedził blokadą ad_grant, który zaczął się wcześniej, więc nonce jest młodszy niż odbiór
update public.ad_rewards set created_at = now() + interval '1 second' where nonce = (select nonce from nonces where name = 'n2');
set local role service_role;
select is(pg_temp.grant_ad('n2', 'tx-wagon-2'), 'rejected:bought', 'drugi nonce nie daje drugiej nagrody');
select throws_ok($$select pg_temp.start('n3', 'ad')$$, 'P0001', 'bought', 'po nagrodzie nie ma nonce w tej wizycie');
reset role;
select is((select amounts from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000174a1'),
  '{0, 0, 0, 40}'::bigint[], 'nagroda jeden raz, bez ceny');
select is(private.ads_used_today('00000000-0000-0000-0000-0000000174a1', null), 0, 'poza łącznym limitem doby');
set local role authenticated;
select is((select c.bought from public.merchant_catalog(true) c where c.ad), true, 'katalog: odebrane w tej wizycie');
select is((select c.total_today from public.ad_catalog() c limit 1), 0, 'licznik Targu stoi');
reset role;

-- ---- następna wizyta tego samego dnia: bez limitu doby, mimo łącznego limitu Targu ----
-- now() stoi w transakcji: nagrodę z poprzedniej wizyty cofamy o 2 h, a nowa wizyta trwa od godziny
update public.shop_claims set claimed_at = now() - interval '2 hours';
insert into public.ad_rewards (player_id, offer_id, status, granted_at)
select '00000000-0000-0000-0000-0000000174a1', (select id from ids where name = 'market_ad'), 'granted', now()
from generate_series(1, 30);
set local role service_role;
select lives_ok($$select pg_temp.start('n4', 'ad')$$, 'nowa wizyta: znowu można');
select lives_ok($$select pg_temp.start('n5', 'ad')$$, 'drugi nonce w nowej wizycie');
reset role;
-- wóz odjechał w trakcie reklamy, a okno przeszło już na następną wizytę
update public.feature_flags set starts_at = now() + interval '6 days', ends_at = now() + interval '7 days'
  where key = 'offer.merchant_wagon';
set local role service_role;
select is(pg_temp.grant_ad('n4', 'tx-wagon-4'), 'granted', 'reklama z wizyty daje nagrodę po odjeździe');
select is(pg_temp.grant_ad('n5', 'tx-wagon-5'), 'rejected:bought', 'po odjeździe też tylko jedna nagroda');
reset role;

select * from finish();
rollback;
