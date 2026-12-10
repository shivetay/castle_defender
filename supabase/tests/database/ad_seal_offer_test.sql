-- Testy własnej oferty pieczęci reklamy (#33, ADR 0128, migracja `*_ad_seal_offer.sql`), pgTAP.
-- Kryteria: `seal` tylko przy ofercie za reklamę; gracz nie zmienia `seal` (RLS admina); katalog podaje `seal`;
-- reklama z pieczęci nie zużywa limitu oferty Targu ani łącznego limitu doby (15), a łączny limit Targu nie blokuje
-- pieczęci (nonce i nagroda); pieczęć ma własny limit doby.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(14);

delete from public.shop_offers;
delete from public.shop_groups;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000128f1'),  -- admin
  ('00000000-0000-0000-0000-0000000128a1');  -- gracz

create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000128f1", "role": "authenticated",
    "app_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.as_player() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000128a1", "role": "authenticated"}', true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;
create temp table ids (name text primary key, id bigint);
grant select, insert on ids to authenticated, service_role;
create temp table nonces (name text primary key, nonce uuid);
grant select, insert on nonces to authenticated, service_role;

create function pg_temp.start(p_name text, p_offer text) returns void language sql as $$
  insert into nonces select p_name, s.nonce
  from public.ad_start('00000000-0000-0000-0000-0000000128a1', (select id from ids where name = p_offer), null) s
$$;
create function pg_temp.grant_ad(p_name text, p_tx text) returns text language sql as $$
  select g.status || coalesce(':' || g.reason, '')
  from public.ad_grant('00000000-0000-0000-0000-0000000128a1', (select nonce from nonces where name = p_name), p_tx) g
$$;
grant execute on function pg_temp.start(text, text) to service_role;
grant execute on function pg_temp.grant_ad(text, text) to service_role;

-- ---- admin: oferta Targu i oferta pieczęci ----
select pg_temp.as_admin();
set local role authenticated;
select lives_ok($$
  with g as (insert into public.shop_groups (name, sort_order, active) values ('Reklamy', 0, true) returning id)
    insert into ids select 'g', id from g;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, ad, daily_limit, resource, amount, active)
    values ((select id from ids where name = 'g'), 1, 'Skarb', 0, true, 20, 3, 50, true) returning id)
    insert into ids select 'o_market', id from x;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, ad, seal, daily_limit, resource, amount, active)
    values ((select id from ids where name = 'g'), 2, 'Wsparcie', 0, true, true, 2, 3, 10, true) returning id)
    insert into ids select 'o_seal', id from x$$,
  'admin dodaje ofertę Targu i ofertę pieczęci');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, seal, resource, amount, cooldown_minutes)
    values ((select id from ids where name = 'g'), 3, 'X', 0, true, 0, 10, 60)$$, '23514', null,
  'pieczęć tylko przy ofercie za reklamę');
reset role;

-- ---- gracz: katalog z `seal`, bez zmiany `seal` ----
select pg_temp.as_player();
set local role authenticated;
select is((select array_agg(name || ':' || seal order by slot) from public.ad_catalog()),
  '{Skarb:false,Wsparcie:true}'::text[], 'katalog podaje znacznik pieczęci');
update public.shop_offers set seal = false where id = (select id from ids where name = 'o_seal');
reset role;
select is((select seal from public.shop_offers where id = (select id from ids where name = 'o_seal')), true,
  'gracz nie zdejmuje znacznika pieczęci');

-- zamek gracza i włączona flaga reklam
select pg_temp.as_server();
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000000128a1', 1, 12, jsonb_build_object(
  'profile', jsonb_build_object('castle_name', 'Gród'),
  'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2]]'::jsonb),
  'economy', jsonb_build_object('amounts', '[100, 100, 100, 0]'::jsonb),
  'research', jsonb_build_object('done', '[]'::jsonb)));
insert into public.feature_flags (key, kind, label, enabled) values ('ads', 'feature', 'Reklamy', true)
on conflict (key) do update set enabled = true;

-- ---- reklama z pieczęci nie zużywa Targu ----
set local role service_role;
select lives_ok($$select pg_temp.start('seal1', 'o_seal')$$, 'nonce dla pieczęci');
select is(pg_temp.grant_ad('seal1', 'tx-seal-1'), 'granted', 'SSV przyznaje nagrodę pieczęci');
reset role;
select is(private.ads_used_today('00000000-0000-0000-0000-0000000128a1', null), 0,
  'reklama z pieczęci poza łącznym limitem');
select is(private.ads_used_today('00000000-0000-0000-0000-0000000128a1', (select id from ids where name = 'o_market')), 0,
  'oferta Targu nietknięta');
select pg_temp.as_player();
set local role authenticated;
select is((select array_agg(used_today || '/' || total_today order by slot) from public.ad_catalog()),
  '{0/0,1/0}'::text[], 'katalog: licznik pieczęci rośnie, Targ i łączny stoją');
reset role;

-- ---- łączny limit Targu (15) nie blokuje pieczęci ----
insert into public.ad_rewards (player_id, offer_id, status, granted_at)
select '00000000-0000-0000-0000-0000000128a1', (select id from ids where name = 'o_market'), 'granted', now()
from generate_series(1, 15);
set local role service_role;
select throws_ok($$select pg_temp.start('x', 'o_market')$$, 'P0001', 'total_limit', 'Targ po 15 reklamach stoi');
select lives_ok($$select pg_temp.start('seal2', 'o_seal')$$, 'pieczęć mimo łącznego limitu Targu');
select is(pg_temp.grant_ad('seal2', 'tx-seal-2'), 'granted', 'nagroda pieczęci mimo łącznego limitu Targu');

-- ---- własny limit doby pieczęci (2) ----
select throws_ok($$select pg_temp.start('seal3', 'o_seal')$$, 'P0001', 'daily_limit', 'pieczęć po własnym limicie stoi');
reset role;
select is((select count(*)::integer from public.ad_rewards where player_id = '00000000-0000-0000-0000-0000000128a1'
    and status = 'granted' and offer_id = (select id from ids where name = 'o_market')), 15,
  'reklamy z pieczęci nie dopisały się do oferty Targu');

select * from finish();
rollback;
