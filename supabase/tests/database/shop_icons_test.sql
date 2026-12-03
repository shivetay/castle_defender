-- Testy ikon sklepu (#673, ADR 0066, migracja `*_shop_icons.sql`), pgTAP.
-- Kryteria: admin ustawia ikonę grupy i oferty z listy kluczy, CHECK odrzuca inny tekst, gracz nie zmienia
-- ikony (RLS), katalog podaje ikonę grupy i oferty, a bez ikony null.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(11);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000673f1'),  -- admin
  ('00000000-0000-0000-0000-0000000673a2');  -- gracz

create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000673f1", "role": "authenticated",
    "app_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.as_player() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000673a2", "role": "authenticated"}', true)
$$;
create temp table ids (name text primary key, id bigint);
grant select, insert on ids to authenticated;

-- ---- admin: ikony z listy ----
select pg_temp.as_admin();
set local role authenticated;
select lives_ok($$
  with g as (insert into public.shop_groups (name, sort_order, active, icon) values ('Skarby', 1, true, 'treasure_chest')
    returning id)
    insert into ids select 'g', id from g;
  with x as (insert into public.shop_offers (group_id, slot, name, resource, amount, cooldown_minutes, active, icon)
    values ((select id from ids where name = 'g'), 1, 'Złoto', 3, 10, 60, true, 'coins') returning id)
    insert into ids select 'o_icon', id from x;
  with x as (insert into public.shop_offers (group_id, slot, name, resource, amount, cooldown_minutes, active)
    values ((select id from ids where name = 'g'), 2, 'Drewno', 0, 100, 60, true) returning id)
    insert into ids select 'o_plain', id from x$$,
  'admin dodaje grupę i ofertę z ikoną');
select throws_ok($$insert into public.shop_groups (name, icon) values ('Zła', 'sword')$$, '23514', null,
  'nieznany klucz ikony grupy odrzucony');
select throws_ok($$update public.shop_offers set icon = 'Coins' where id = (select id from ids where name = 'o_plain')$$,
  '23514', null, 'klucz ikony oferty z wielkiej litery odrzucony');
select lives_ok($$update public.shop_offers set icon = 'flask' where id = (select id from ids where name = 'o_plain')$$,
  'admin zmienia ikonę oferty');
select lives_ok($$update public.shop_offers set icon = null where id = (select id from ids where name = 'o_plain')$$,
  'admin czyści ikonę oferty');
select is((select icon from public.shop_groups where id = (select id from ids where name = 'g')), 'treasure_chest',
  'admin czyta ikonę grupy');

-- ---- gracz: tylko odczyt przez katalog ----
reset role;
select pg_temp.as_player();
set local role authenticated;
update public.shop_groups set icon = 'jug' where id = (select id from ids where name = 'g');
update public.shop_offers set icon = 'jug' where id = (select id from ids where name = 'o_icon');
select is((select array_agg(distinct group_icon) from public.shop_catalog()), '{treasure_chest}'::text[],
  'katalog podaje ikonę grupy, gracz jej nie zmienił');
select is((select icon from public.shop_catalog() where offer_id = (select id from ids where name = 'o_icon')), 'coins',
  'katalog podaje ikonę oferty, gracz jej nie zmienił');
select is((select icon from public.shop_catalog() where offer_id = (select id from ids where name = 'o_plain')), null,
  'oferta bez ikony: null');
select throws_ok($$insert into public.shop_groups (name, icon) values ('Gracz', 'coins')$$, '42501', null,
  'gracz nie dodaje grupy z ikoną');

reset role;
select is((select icon from public.shop_offers where id = (select id from ids where name = 'o_icon')), 'coins',
  'ikona oferty bez zmian po próbie gracza');

select * from finish();
rollback;
