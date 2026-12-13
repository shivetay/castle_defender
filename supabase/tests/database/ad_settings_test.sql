-- Testy łącznego limitu reklam z panelu admina (ADR 0151, migracja `*_ad_settings.sql`), pgTAP.
-- Kryteria: jeden wiersz z limitem 1–100, start 30; gracz go czyta, ale nie zmieni; admin zmienia tylko liczbę,
-- nie doda i nie usunie wiersza; anon nic. Katalog, ad_start i ad_grant liczą z tej liczby.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(20);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000151f1'),  -- admin
  ('00000000-0000-0000-0000-0000000151a1'),  -- gracz
  ('00000000-0000-0000-0000-0000000151b1');  -- gracz z user_metadata.role = admin

create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000151f1", "role": "authenticated",
    "app_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.as_player() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000151a1", "role": "authenticated"}', true)
$$;
create function pg_temp.as_fake_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000151b1", "role": "authenticated",
    "user_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;

-- ---- schemat ----
select ok((select c.relrowsecurity from pg_class c where c.oid = 'public.ad_settings'::regclass), 'RLS na ad_settings');
select is((select array_agg(daily_total_limit) from public.ad_settings), '{30}'::integer[], 'jeden wiersz, start 30');
select is((select count(*)::int from pg_policies where tablename = 'ad_settings' and cmd in ('INSERT', 'DELETE')), 0,
  'bez polityk INSERT i DELETE');

-- oferta i flaga do sprawdzenia funkcji
delete from public.shop_offers;
delete from public.shop_groups;
update public.feature_flags set enabled = true, starts_at = null, ends_at = null where key = 'ads';
with g as (insert into public.shop_groups (name, sort_order, active) values ('Reklamy', 0, true) returning id)
insert into public.shop_offers (group_id, slot, name, kind, ad, daily_limit, resource, amount, active)
select g.id, 1, 'Skarb', 0, true, 20, 3, 100, true from g;
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000000151a1', 1, 12, jsonb_build_object(
  'profile', jsonb_build_object('castle_name', 'Gród'),
  'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 4, 4]]'::jsonb),
  'economy', jsonb_build_object('amounts', '[0, 0, 0, 0]'::jsonb),
  'research', jsonb_build_object('done', '[]'::jsonb)));

-- ---- gracz czyta, nie zmienia ----
select pg_temp.as_player();
set local role authenticated;
select is((select daily_total_limit from public.ad_settings), 30, 'gracz czyta limit');
update public.ad_settings set daily_total_limit = 100;
select is((select daily_total_limit from public.ad_settings), 30, 'gracz nie zmieni limitu');
select throws_ok($$select updated_by from public.ad_settings$$, '42501', null, 'uuid admina ukryty');
select throws_ok($$insert into public.ad_settings (daily_total_limit) values (99)$$, '42501', null, 'bez INSERT');
select throws_ok($$delete from public.ad_settings$$, '42501', null, 'bez DELETE');
reset role;

select pg_temp.as_fake_admin();
set local role authenticated;
update public.ad_settings set daily_total_limit = 100;
select is((select daily_total_limit from public.ad_settings), 30, 'user_metadata nie daje roli admina');
reset role;

set local role anon;
select throws_ok($$select daily_total_limit from public.ad_settings$$, '42501', null, 'anon nie czyta');
reset role;

-- ---- admin zmienia tylko liczbę ----
select pg_temp.as_admin();
set local role authenticated;
select lives_ok($$update public.ad_settings set daily_total_limit = 1 where id$$, 'admin zmienia limit');
select throws_ok($$update public.ad_settings set daily_total_limit = 0$$, '23514', null, '0 odrzucone');
select throws_ok($$update public.ad_settings set daily_total_limit = 101$$, '23514', null, '101 odrzucone');
select throws_ok($$update public.ad_settings set updated_by = null$$, '42501', null, 'admin nie pisze updated_by');
reset role;
select is((select updated_by from public.ad_settings), '00000000-0000-0000-0000-0000000151f1'::uuid,
  'wyzwalacz zapisuje, kto zmienił');

-- ---- funkcje liczą z tabeli (limit 1) ----
select pg_temp.as_player();
set local role authenticated;
select is((select total_limit from public.ad_catalog()), 1, 'katalog podaje limit z panelu');
reset role;

select pg_temp.as_server();
create temp table started (n int, nonce uuid, total_limit int);
grant select, insert on started to service_role;
set local role service_role;
insert into started
select 1, s.nonce, s.total_limit from public.ad_start('00000000-0000-0000-0000-0000000151a1',
  (select id from public.shop_offers where name = 'Skarb'), null) s;
insert into started
select 2, s.nonce, s.total_limit from public.ad_start('00000000-0000-0000-0000-0000000151a1',
  (select id from public.shop_offers where name = 'Skarb'), null) s;
select is((select total_limit from started where n = 1), 1, 'ad_start podaje limit z panelu');
select is((select status from public.ad_grant('00000000-0000-0000-0000-0000000151a1',
  (select nonce from started where n = 1), 'tx-151-1')), 'granted', 'pierwsza reklama przyznana');
select is((select status || ':' || reason from public.ad_grant('00000000-0000-0000-0000-0000000151a1',
  (select nonce from started where n = 2), 'tx-151-2')), 'rejected:total_limit', 'druga ponad limit odrzucona');
select throws_ok($$select * from public.ad_start('00000000-0000-0000-0000-0000000151a1',
  (select id from public.shop_offers where name = 'Skarb'), null)$$, 'P0001', 'total_limit', 'ad_start stoi na limicie');
reset role;

select * from finish();
rollback;
