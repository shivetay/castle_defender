-- Testy wozu kupca (#268, ADR 0120, migracja `*_merchant_wagon.sql`), uruchamiane przez `supabase test db`.
-- Kryteria: grupa wozu (`merchant`) najwyżej jedna, bez ofert za reklamę, nie zmienia się w zwykłą grupę; Targ jej
-- nie pokazuje; katalog wozu tylko w czasie wizyty (flaga `offer.merchant_wagon` z oboma końcami okna); zakup tylko
-- w wizycie, raz na wizytę, z ceną w złocie zdjętą przez łup czekający i sprawdzeniem złota; cena w złocie poza
-- generałem tylko przy zwykłej ofercie; gracz nie zmienia grupy wozu.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(27);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000268a1'),  -- gracz A: 170 złota (górna granica złota startowego to 175)
  ('00000000-0000-0000-0000-0000000268a2');  -- gracz B: 40 złota

create function pg_temp.castle(p_gold integer) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 1, 30, 30, 2, 2]]}'::jsonb,
    'research', '{"done": []}'::jsonb,
    'economy', jsonb_build_object('amounts', jsonb_build_array(0, 0, 0, p_gold)), 'generals', '{"roster": []}'::jsonb)
$$;
grant execute on function pg_temp.castle(integer) to authenticated;
create temp table ids (name text primary key, id bigint);
grant select on ids to service_role, authenticated;

set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data, economy_credit) values
  ('00000000-0000-0000-0000-0000000268a1', 71, 12, pg_temp.castle(170), '{0, 0, 0, 0}'),
  ('00000000-0000-0000-0000-0000000268a2', 72, 12, pg_temp.castle(40), '{0, 0, 0, 0}');
set local session_replication_role = origin;

-- ---- grupa wozu i zwykła grupa (jako superuser, jak zapisuje panel przez RLS admina) ----
with g as (insert into public.shop_groups (name, sort_order, active, merchant) values ('Wóz kupca', 1, true, true) returning id)
  insert into ids select 'wagon', id from g;
with g as (insert into public.shop_groups (name, sort_order, active) values ('Targ', 2, true) returning id)
  insert into ids select 'market', id from g;
with x as (insert into public.shop_offers (group_id, slot, name, resource, amount, cooldown_minutes, active, price_gold)
  values ((select id from ids where name = 'wagon'), 1, 'Drewno', 0, 500, 43200, true, 50) returning id)
  insert into ids select 'wood', id from x;
with x as (insert into public.shop_offers (group_id, slot, name, kind, bundle, cooldown_minutes, active)
  values ((select id from ids where name = 'wagon'), 2, 'Okazja', 1, '{100, 100, 0, 0}', 43200, true) returning id)
  insert into ids select 'gift', id from x;
with x as (insert into public.shop_offers (group_id, slot, name, resource, amount, cooldown_minutes, active)
  values ((select id from ids where name = 'market'), 1, 'Kamień', 1, 50, 60, true) returning id)
  insert into ids select 'stone', id from x;

select throws_ok($$insert into public.shop_groups (name, sort_order, active, merchant) values ('Drugi wóz', 3, true, true)$$,
  '23505', null, 'najwyżej jedna grupa wozu');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, resource, amount, cooldown_minutes, active, ad, daily_limit)
  values ((select id from ids where name = 'wagon'), 3, 'Reklama', 0, 0, 10, 60, true, true, 3)$$,
  'P0001', 'merchant_no_ads', 'wóz nie ma ofert za reklamę');
select throws_ok($$update public.shop_offers set group_id = (select id from ids where name = 'market'), slot = 3
  where id = (select id from ids where name = 'wood')$$,
  'P0001', 'price_merchant_only', 'oferta z ceną nie przechodzi z wozu do Targu');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, resource, amount, cooldown_minutes, active, price_gold)
  values ((select id from ids where name = 'market'), 2, 'Drewno za złoto', 0, 10, 60, true, 5)$$,
  'P0001', 'price_merchant_only', 'cena w złocie poza generałem tylko w wozie');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, resource, amount, cooldown_minutes, active, price_gold)
  values ((select id from ids where name = 'wagon'), 3, 'Za darmo?', 0, 10, 43200, true, 0)$$,
  '23514', null, 'cena od 1 złota');

-- ---- gracz: grupy wozu nie zmieni (kolumna bez grantu UPDATE) ----
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000268a1", "role": "authenticated"}', true);
set local role authenticated;
select throws_ok($$update public.shop_groups set merchant = false$$, '42501', null, 'merchant bez UPDATE');
-- ---- Targ bez grupy wozu, katalog wozu pusty bez wizyty ----
select is((select count(*)::integer from public.shop_catalog() c where c.group_id = (select id from ids where name = 'wagon')),
  0, 'Targ nie pokazuje wozu');
select is((select count(*)::integer from public.shop_catalog() c where c.group_id = (select id from ids where name = 'market')),
  1, 'Targ pokazuje zwykłą grupę');
select is((select count(*)::integer from public.merchant_catalog()), 0, 'bez flagi wozu nie ma');
reset role;

-- flaga bez końca okna to nie wizyta
insert into public.feature_flags (key, kind, label, enabled, starts_at, ends_at)
  values ('offer.merchant_wagon', 'offer', 'Wóz kupca', true, now() - interval '1 hour', null)
  on conflict (key) do update set enabled = true, starts_at = excluded.starts_at, ends_at = null;
set local role authenticated;
select is((select count(*)::integer from public.merchant_catalog()), 0, 'wizyta wymaga końca okna');
reset role;
set local role service_role;
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000268a1', (select id from ids where name = 'wood'))$$,
  'P0001', 'offer_unavailable', 'bez wizyty zakup odrzucony');
reset role;

-- ---- wizyta: okno od godziny temu do jutra ----
update public.feature_flags set ends_at = now() + interval '1 day' where key = 'offer.merchant_wagon';
set local role authenticated;
select is((select count(*)::integer from public.merchant_catalog()), 2, 'w wizycie wóz ma 2 oferty');
select is((select row(price_gold, bought)::text from public.merchant_catalog() c where c.offer_id = (select id from ids where name = 'wood')),
  '(50,f)', 'cena i jeszcze nie kupione');
select ok((select visit_ends_at > now() from public.merchant_catalog() limit 1), 'katalog podaje koniec wizyty');
reset role;

set local role service_role;
select is((select row(resource, amount, price_gold)::text
    from public.claim_offer('00000000-0000-0000-0000-0000000268a1', (select id from ids where name = 'wood'))),
  '(0,500,50)', 'A kupuje drewno za 50 zł');
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000268a1', (select id from ids where name = 'wood'))$$,
  'P0001', 'bought', 'drugi zakup w tej samej wizycie odrzucony');
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000268a2', (select id from ids where name = 'wood'))$$,
  'P0001', 'no_gold', 'B: 40 zł to za mało');
select is((select kind from public.claim_offer('00000000-0000-0000-0000-0000000268a2', (select id from ids where name = 'gift'))),
  1::smallint, 'B bierze darmową okazję');
reset role;
select is((select amounts from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000268a1'),
  '{500, 0, 0, -50}'::bigint[], 'drewno i cena czekają w łupie');
select is((select amounts from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000268a2'),
  '{100, 100, 0, 0}'::bigint[], 'okazja bez ceny');

select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000268a1", "role": "authenticated"}', true);
set local role authenticated;
select is((select bought from public.merchant_catalog() c where c.offer_id = (select id from ids where name = 'wood')),
  true, 'A widzi kupione');
-- zapis zamku po zakupie (tak zapisuje gra: zapasy bez zmian), serwer scala drewno i cenę
select lives_ok($$update public.castles set data = pg_temp.castle(170)
  where player_id = '00000000-0000-0000-0000-0000000268a1'$$, 'zapis po zakupie przechodzi bilans');
reset role;
select is((select row(data -> 'economy' -> 'amounts' -> 0, data -> 'economy' -> 'amounts' -> 3, loot_applied)::text
    from public.castles where player_id = '00000000-0000-0000-0000-0000000268a1'), '(500,120,"{500,0,0,-50}")',
  'serwer dał 500 drewna, zdjął 50 zł i oddał zmianę w loot_applied');
-- górna granica złota: 175 startowego minus 50 zapłacone u kupca, więc zapis nie odda sobie wydanego złota
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000268a1', '{"roster": []}', 0), 125::bigint,
  'cena z wozu zmniejsza górną granicę złota');

-- ---- następna wizyta: ta sama oferta znowu do kupienia ----
update public.feature_flags set starts_at = now() + interval '1 hour', ends_at = now() + interval '2 days'
  where key = 'offer.merchant_wagon';
set local role authenticated;
select is((select count(*)::integer from public.merchant_catalog()), 0, 'przed startem wizyty wozu nie ma');
reset role;
-- now() stoi w transakcji: zakup z poprzedniej wizyty cofamy o 2 h, a nowa wizyta trwa od godziny
update public.shop_claims set claimed_at = now() - interval '2 hours'
  where player_id = '00000000-0000-0000-0000-0000000268a1';
update public.feature_flags set starts_at = now() - interval '1 hour' where key = 'offer.merchant_wagon';
set local role service_role;
select is((select amount from public.claim_offer('00000000-0000-0000-0000-0000000268a1', (select id from ids where name = 'wood'))),
  500, 'w nowej wizycie można kupić znowu');
reset role;

-- flaga wyłączona kończy wizytę
update public.feature_flags set enabled = false where key = 'offer.merchant_wagon';
set local role service_role;
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000268a2', (select id from ids where name = 'wood'))$$,
  'P0001', 'offer_unavailable', 'wyłączona flaga kończy wizytę');
reset role;

select * from finish();
rollback;
