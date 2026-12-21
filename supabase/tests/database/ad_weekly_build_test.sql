-- Testy oferty Targu za reklamę z odnowieniem (ADR 0202, migracja `*_ad_weekly_build.sql`), pgTAP.
-- Kryteria: startowa oferta −4 h raz na 7 dni; odnowienie tylko w Targu (bez pieczęci, wozu i nagród PvP); z dwóch
-- nonce wydanych przed nagrodą przechodzi jedna; po nagrodzie brak nonce do końca odnowienia, a potem znowu jest;
-- katalog podaje `cooldown_minutes` i `ready_at`; reklama liczy się do łącznego limitu doby.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(17);

-- ---- startowa oferta z migracji ----
select is((select o.kind::text || ':' || o.build_minutes || ':' || o.cooldown_minutes || ':' || o.daily_limit || ':' || o.ad
  from public.shop_offers o join public.shop_groups g on g.id = o.group_id
  where g.name = 'Raz w tygodniu' and o.name = 'Tygodniowe przyspieszenie'),
  '2:240:10080:1:true', 'startowa oferta: skrócenie o 240 min, raz na 7 dni, za reklamę');

delete from public.shop_offers;
delete from public.shop_groups;

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000202a1');
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000000202a1', 1, 12, jsonb_build_object(
  'profile', jsonb_build_object('castle_name', 'Gród'),
  'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2]]'::jsonb),
  'economy', jsonb_build_object('amounts', '[100, 100, 100, 0]'::jsonb),
  'research', jsonb_build_object('done', '[]'::jsonb),
  'queue', jsonb_build_object('orders',
    '[{"building_id": 1, "kind": 5, "level": 2, "cost": [0, 0, 0, 0], "start_ms": 0, "duration_ms": 1}]'::jsonb)));
insert into public.feature_flags (key, kind, label, enabled) values ('ads', 'feature', 'Reklamy', true)
  on conflict (key) do update set enabled = true;

create temp table ids (name text primary key, id bigint);
grant select on ids to authenticated, service_role;
create temp table nonces (name text primary key, nonce uuid);
grant select, insert on nonces to service_role;
create function pg_temp.start(p_name text, p_offer text) returns void language sql as $$
  insert into nonces select p_name, s.nonce
  from public.ad_start('00000000-0000-0000-0000-0000000202a1', (select id from ids where name = p_offer), null) s
$$;
create function pg_temp.grant_ad(p_name text, p_tx text) returns text language sql as $$
  select g.status || coalesce(':' || g.reason, '')
  from public.ad_grant('00000000-0000-0000-0000-0000000202a1', (select nonce from nonces where name = p_name), p_tx) g
$$;
grant execute on function pg_temp.start(text, text), pg_temp.grant_ad(text, text) to service_role;

with g as (insert into public.shop_groups (name, sort_order, active) values ('Raz w tygodniu', 0, true) returning id)
  insert into ids select 'market', id from g;
with g as (insert into public.shop_groups (name, sort_order, active, merchant) values ('Wóz kupca', 1, true, true) returning id)
  insert into ids select 'wagon', id from g;
with x as (insert into public.shop_offers (group_id, slot, name, kind, ad, daily_limit, cooldown_minutes, build_minutes, active)
  values ((select id from ids where name = 'market'), 1, 'Tydzień', 2, true, 1, 10080, 240, true) returning id)
  insert into ids select 'weekly', id from x;

-- ---- odnowienie tylko w Targu ----
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, ad, daily_limit, cooldown_minutes, build_minutes, active, seal)
  values ((select id from ids where name = 'market'), 2, 'Pieczęć', 2, true, 1, 10080, 60, true, true)$$,
  '23514', null, 'pieczęć bez odnowienia');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, ad, daily_limit, cooldown_minutes, active)
  values ((select id from ids where name = 'market'), 2, 'Talon', 6, true, 1, 10080, true)$$,
  '23514', null, 'talon na zwiad bez odnowienia');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, ad, daily_limit, cooldown_minutes, build_minutes, active)
  values ((select id from ids where name = 'wagon'), 1, 'Wóz', 2, true, 1, 10080, 60, true)$$,
  'P0001', 'merchant_no_cooldown', 'wóz bez odnowienia reklamy');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, ad, daily_limit, cooldown_minutes, build_minutes, active)
  values ((select id from ids where name = 'market'), 2, 'Za krótko', 2, true, 1, 30, 60, true)$$,
  '23514', null, 'odnowienie co najmniej 60 minut');

-- ---- katalog przed nagrodą ----
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000202a1", "role": "authenticated"}', true);
set local role authenticated;
select is((select c.cooldown_minutes::text || ':' || coalesce(c.ready_at::text, 'null') from public.ad_catalog() c),
  '10080:null', 'katalog: odnowienie bez ready_at przed pierwszą nagrodą');
reset role;

-- ---- dwa nonce przed nagrodą: przechodzi jedna ----
set local role service_role;
select lives_ok($$select pg_temp.start('n1', 'weekly')$$, 'nonce przed pierwszą nagrodą');
select lives_ok($$select pg_temp.start('n2', 'weekly')$$, 'drugi nonce przed nagrodą');
select is(pg_temp.grant_ad('n1', 'tx-week-1'), 'granted', 'SSV daje skrócenie');
select is(pg_temp.grant_ad('n2', 'tx-week-2'), 'rejected:cooldown', 'drugi nonce nie daje drugiego skrócenia');
select throws_ok($$select pg_temp.start('n3', 'weekly')$$, 'P0001', 'cooldown', 'po nagrodzie brak nonce przez 7 dni');
reset role;
select is((select ms from private.castle_build_bonus where player_id = '00000000-0000-0000-0000-0000000202a1'),
  240::bigint * 60 * 1000, 'kredyt budowy 4 h jeden raz');
select is(private.ads_used_today('00000000-0000-0000-0000-0000000202a1', null), 1, 'liczy się do łącznego limitu doby');

set local role authenticated;
select is((select c.ready_at from public.ad_catalog() c),
  (select r.granted_at + interval '7 days' from public.ad_rewards r where r.status = 'granted'
    and r.player_id = '00000000-0000-0000-0000-0000000202a1'), 'katalog: ready_at 7 dni po nagrodzie');
reset role;

-- ---- po 7 dniach oferta wraca ----
update public.ad_rewards set granted_at = now() - interval '7 days 1 minute', created_at = now() - interval '7 days 2 minutes'
  where player_id = '00000000-0000-0000-0000-0000000202a1';
set local role authenticated;
select is((select c.ready_at from public.ad_catalog() c), null, 'katalog: po 7 dniach do wzięcia');
reset role;
set local role service_role;
select lives_ok($$select pg_temp.start('n4', 'weekly')$$, 'po 7 dniach znowu nonce');
select is(pg_temp.grant_ad('n4', 'tx-week-4'), 'granted', 'po 7 dniach znowu skrócenie');
reset role;

select * from finish();
rollback;
