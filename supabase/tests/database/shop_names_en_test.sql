-- Testy nazw Targu po angielsku (#451, ADR 0118, migracja `*_shop_names_en.sql`), pgTAP.
-- Kryteria: admin zapisuje nazwę EN grupy i oferty (null albo 1–24 znaki), gracz jej nie zmienia ani nie dodaje
-- grupy (RLS), a `shop_catalog()` i `ad_catalog()` podają obie nazwy; bez EN null.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(14);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000451f1'),  -- admin
  ('00000000-0000-0000-0000-0000000451a2');  -- gracz

create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000451f1", "role": "authenticated",
    "app_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.as_player() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000451a2", "role": "authenticated"}', true)
$$;
create temp table ids (name text primary key, id bigint);
grant select, insert on ids to authenticated;

-- ---- admin: nazwy EN ----
select pg_temp.as_admin();
set local role authenticated;
select lives_ok($$
  with g as (insert into public.shop_groups (name, name_en, sort_order, active) values ('Skarby', 'Treasures', 1, true)
    returning id)
    insert into ids select 'g', id from g;
  with x as (insert into public.shop_offers (group_id, slot, name, name_en, resource, amount, cooldown_minutes, active)
    values ((select id from ids where name = 'g'), 1, 'Złoto', 'Gold', 3, 10, 60, true) returning id)
    insert into ids select 'o_en', id from x;
  with x as (insert into public.shop_offers (group_id, slot, name, resource, amount, cooldown_minutes, active)
    values ((select id from ids where name = 'g'), 2, 'Drewno', 0, 100, 60, true) returning id)
    insert into ids select 'o_pl', id from x;
  with x as (insert into public.shop_offers (group_id, slot, name, name_en, kind, ad, daily_limit, boost_minutes, active)
    values ((select id from ids where name = 'g'), 3, 'Zbiory', 'Harvest', 4, true, 3, 60, true) returning id)
    insert into ids select 'o_ad', id from x$$,
  'admin dodaje grupę i oferty z nazwą EN i bez niej');
select throws_ok($$update public.shop_groups set name_en = '' where id = (select id from ids where name = 'g')$$,
  '23514', null, 'pusta nazwa EN grupy odrzucona (brak EN to null)');
select throws_ok($$update public.shop_offers set name_en = repeat('x', 25) where id = (select id from ids where name = 'o_pl')$$,
  '23514', null, 'nazwa EN oferty dłuższa niż 24 znaki odrzucona');
select lives_ok($$update public.shop_offers set name_en = repeat('x', 24) where id = (select id from ids where name = 'o_pl')$$,
  'admin zapisuje nazwę EN na 24 znaki');
select lives_ok($$update public.shop_offers set name_en = null where id = (select id from ids where name = 'o_pl')$$,
  'admin czyści nazwę EN oferty');
select is((select name_en from public.shop_groups where id = (select id from ids where name = 'g')), 'Treasures',
  'admin czyta nazwę EN grupy');

-- ---- gracz: tylko odczyt przez katalogi ----
reset role;
select pg_temp.as_player();
set local role authenticated;
update public.shop_groups set name_en = 'Hacked' where id = (select id from ids where name = 'g');
update public.shop_offers set name_en = 'Hacked' where id = (select id from ids where name = 'o_en');
select is((select array_agg(distinct group_name_en) from public.shop_catalog()), '{Treasures}'::text[],
  'katalog podaje nazwę EN grupy, gracz jej nie zmienił');
select is((select name_en from public.shop_catalog() where offer_id = (select id from ids where name = 'o_en')), 'Gold',
  'katalog podaje nazwę EN oferty, gracz jej nie zmienił');
select is((select name from public.shop_catalog() where offer_id = (select id from ids where name = 'o_en')), 'Złoto',
  'katalog dalej podaje nazwę PL');
select is((select name_en from public.shop_catalog() where offer_id = (select id from ids where name = 'o_pl')), null,
  'oferta bez EN: null');
select is((select name_en from public.ad_catalog() where offer_id = (select id from ids where name = 'o_ad')), 'Harvest',
  'katalog reklam podaje nazwę EN oferty');
select is((select group_name_en from public.ad_catalog() where offer_id = (select id from ids where name = 'o_ad')),
  'Treasures', 'katalog reklam podaje nazwę EN grupy');
select throws_ok($$insert into public.shop_groups (name, name_en) values ('Gracz', 'Player')$$, '42501', null,
  'gracz nie dodaje grupy z nazwą EN');

reset role;
select is((select name_en from public.shop_offers where id = (select id from ids where name = 'o_en')), 'Gold',
  'nazwa EN oferty bez zmian po próbie gracza');

select * from finish();
rollback;
