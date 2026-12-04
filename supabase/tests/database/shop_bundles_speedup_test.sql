-- Testy pakietów i skrócenia budowy w sklepie (#577, ADR 0053, migracja `*_shop_bundles_speedup.sql`), pgTAP.
-- Kryteria: CHECK pilnuje pól typu (pakiet: 4 ilości, co najmniej 2 > 0, bez górnych granic od ADR 0073; skrócenie:
-- od 5 minut i nie dłużej niż odnowienie); gracz widzi typ w katalogu i nie dotyka premii czasu budowy. Odbiór
-- pakietu: magazyn wszystko albo nic (storage_full bez części nagrody), złoto w private.ruler_gold_left. Odbiór
-- skrócenia: tylko przy zleceniu w kolejce (no_build), minuty czekają w private.castle_build_bonus, zapis zamku
-- gracza dolicza je do kredytu czasu budowy i kasuje, a pierwszy zapis nowego zamku tylko kasuje.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(31);

-- grupa „Reklamy” z migracji `*_ad_rewards.sql` (#33) zmieniałaby liczniki tego testu
delete from public.shop_offers;
delete from public.shop_groups;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000577f1'),  -- admin
  ('00000000-0000-0000-0000-0000000577a2'),  -- gracz A
  ('00000000-0000-0000-0000-0000000577b2');  -- gracz B

create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000577f1", "role": "authenticated",
    "app_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.as_a() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000577a2", "role": "authenticated"}', true)
$$;
create function pg_temp.as_b() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000577b2", "role": "authenticated"}', true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;

-- Zamek: Dwór 1, donżon, Chata drwala 1 (pojemność 1000), zapasy `p_amounts`, bez kolejki.
create function pg_temp.castle(p_amounts jsonb) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2], [3, 4, 1, 10, 10, 2, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', p_amounts),
    'research', jsonb_build_object('done', '[]'::jsonb))
$$;
-- Ten sam zamek z Dworem 2 w budowie (zlecenie w toku).
create function pg_temp.building(p_amounts jsonb) returns jsonb language sql as $$
  select pg_temp.castle(p_amounts) || jsonb_build_object('queue', jsonb_build_object('orders',
    '[{"building_id": 1, "kind": 5, "level": 2, "cost": [0, 0, 0, 0], "start_ms": 0, "duration_ms": 1}]'::jsonb))
$$;
grant execute on function pg_temp.castle(jsonb) to authenticated;
grant execute on function pg_temp.building(jsonb) to authenticated;
create temp table ids (name text primary key, id bigint);
grant select, insert on ids to authenticated, service_role;

-- ---- admin: oferty nowych typów i CHECK ----
select pg_temp.as_admin();
set local role authenticated;
select lives_ok($$
  with g as (insert into public.shop_groups (name, sort_order, active) values ('Wozy', 1, true) returning id)
    insert into ids select 'g', id from g;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, bundle, cooldown_minutes, active)
    values ((select id from ids where name = 'g'), 1, 'Wóz', 1, '{300, 0, 300, 50}', 60, true) returning id)
    insert into ids select 'o_wagon', id from x;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, build_minutes, cooldown_minutes, active)
    values ((select id from ids where name = 'g'), 2, 'Szybciej', 2, 30, 60, true) returning id)
    insert into ids select 'o_speed', id from x$$,
  'admin dodaje pakiet i skrócenie budowy');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, bundle, cooldown_minutes)
    values ((select id from ids where name = 'g'), 3, 'Jeden', 1, '{300, 0, 0, 0}', 60)$$, '23514', null,
  'pakiet z jednym surowcem odrzucony');
-- ADR 0073 (#33): bez górnych granic pakietu; ujemna ilość nadal odrzucona
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, bundle, cooldown_minutes)
    values ((select id from ids where name = 'g'), 3, 'Ujemny', 1, '{300, 0, 0, -1}', 60)$$, '23514', null,
  'ujemna ilość w pakiecie odrzucona');
select is((select count(*)::integer from pg_constraint where conname = 'shop_offers_reward'
    and pg_get_constraintdef(oid) ~ 'bundle\[[0-9]\] <= '), 0, 'pakiet bez górnej granicy ilości');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, bundle, cooldown_minutes)
    values ((select id from ids where name = 'g'), 3, 'Trzy', 1, '{10, 10, 10}', 60)$$, '23514', null,
  'pakiet bez 4 ilości odrzucony');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, bundle, resource, amount, cooldown_minutes)
    values ((select id from ids where name = 'g'), 3, 'Mieszany', 1, '{10, 10, 0, 0}', 0, 10, 60)$$, '23514', null,
  'pakiet z surowcem pojedynczym odrzucony');
select is((select count(*)::integer from pg_constraint where conname = 'shop_offers_reward'
    and pg_get_constraintdef(oid) like '%240%'), 0, 'skrócenie bez górnej granicy minut (ADR 0073)');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, build_minutes, cooldown_minutes)
    values ((select id from ids where name = 'g'), 3, 'Krótko', 2, 4, 60)$$, '23514', null,
  'skrócenie poniżej 5 minut odrzucone');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, build_minutes, cooldown_minutes)
    values ((select id from ids where name = 'g'), 3, 'Za hojnie', 2, 90, 60)$$, '23514', null,
  'skrócenie dłuższe niż odnowienie odrzucone');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cooldown_minutes)
    values ((select id from ids where name = 'g'), 3, 'Pusty', 0, 60)$$, '23514', null,
  'oferta surowca bez surowca odrzucona');
reset role;

-- ---- gracz: katalog i premia ----
select pg_temp.as_a();
set local role authenticated;
select is((select array_agg(kind order by slot) from public.shop_catalog()), '{1, 2}'::smallint[], 'katalog podaje typ');
select is((select bundle from public.shop_catalog() where kind = 1), '{300, 0, 300, 50}'::integer[], 'katalog podaje pakiet');
select is((select build_minutes from public.shop_catalog() where kind = 2), 30, 'katalog podaje minuty');
select throws_ok($$select * from private.castle_build_bonus$$, '42501', null, 'gracz nie czyta premii czasu budowy');
select throws_ok($$select private.add_build_bonus('00000000-0000-0000-0000-0000000577a2', 999999999)$$, '42501', null,
  'gracz nie dopisze sobie premii');
reset role;

-- zamek A zapisuje serwer (stan zaufany): żywność 900 z 1000, bez kolejki
select pg_temp.as_server();
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000000577a2', 1, 12, pg_temp.castle('[0, 0, 900, 0]'));

-- ---- odbiór pakietu ----
select pg_temp.as_server();
set local role service_role;
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000577a2', (select id from ids where name = 'o_wagon'))$$,
  'P0001', 'storage_full', 'żywność 900 + 300 ponad 1000: cały pakiet odrzucony');
select is((select count(*)::integer from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000577a2'), 0,
  'bez części nagrody');
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000577a2', (select id from ids where name = 'o_speed'))$$,
  'P0001', 'no_build', 'skrócenie bez zlecenia w kolejce odrzucone');
reset role;
update public.castles set data = pg_temp.building('[0, 0, 100, 0]') where player_id = '00000000-0000-0000-0000-0000000577a2';
set local role service_role;
select is((select bundle from public.claim_offer('00000000-0000-0000-0000-0000000577a2', (select id from ids where name = 'o_wagon'))),
  '{300, 0, 300, 50}'::integer[], 'odbiór pakietu');
select is((select amounts from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000577a2'),
  '{300, 0, 300, 50}'::bigint[], 'cały pakiet czeka na zapis zamku');
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000577a2', '{}', 0), 225::bigint, 'złoto z pakietu w budżecie złota');

-- ---- odbiór skrócenia ----
select is((select build_minutes from public.claim_offer('00000000-0000-0000-0000-0000000577a2', (select id from ids where name = 'o_speed'))),
  30, 'odbiór skrócenia przy budowie');
reset role;
select is((select ms from private.castle_build_bonus where player_id = '00000000-0000-0000-0000-0000000577a2'), 1800000::bigint,
  '30 minut czeka na zapis zamku');
select is((select kind from public.shop_claims where offer_id = (select id from ids where name = 'o_speed')), 2::smallint,
  'odbiór zapisany z typem');
select is((select amounts from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000577a2'),
  '{300, 0, 300, 50}'::bigint[], 'skrócenie nie zmienia surowców');
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000577a2', (select id from ids where name = 'o_speed'))$$,
  'P0001', 'cooldown', 'skrócenie z odnowieniem');

-- ---- zapis zamku dolicza premię ----
select pg_temp.as_a();
set local role authenticated;
select lives_ok($$update public.castles set data = data where player_id = '00000000-0000-0000-0000-0000000577a2'$$,
  'zapis zamku po odbiorze');
reset role;
select is((select build_credit_ms from public.castles where player_id = '00000000-0000-0000-0000-0000000577a2'),
  least(1800000, private.queue_head_ms(pg_temp.building('[0, 0, 100, 0]'))),
  'premia w kredycie czasu budowy (najwyżej czas zlecenia w toku)');
select is((select count(*)::integer from private.castle_build_bonus where player_id = '00000000-0000-0000-0000-0000000577a2'), 0,
  'premia zużyta');

-- ---- pierwszy zapis nowego zamku tylko kasuje premię ----
select private.add_build_bonus('00000000-0000-0000-0000-0000000577b2', 1800000);
select pg_temp.as_b();
set local role authenticated;
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-0000000577b2', 2, 12, pg_temp.castle('[0, 0, 0, 0]'))$$, 'nowy zamek gracza B');
reset role;
select is((select count(*)::integer from private.castle_build_bonus where player_id = '00000000-0000-0000-0000-0000000577b2'), 0,
  'premia skasowana przy nowym zamku');

select * from finish();
rollback;
