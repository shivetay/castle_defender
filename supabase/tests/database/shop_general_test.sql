-- Testy generała ze sklepu (#599, ADR 0055, migracja `*_shop_general.sql`), uruchamiane przez `supabase test db`.
-- Kryteria: oferta kind 5 ma rodzaj i cenę (CHECK); katalog oddaje rodzaj i cenę; odbiór tylko przez serwer:
-- właściciel kupuje raz (already_owned), bez złota nie (no_gold), przy 3 generałach nie (roster_full), zwykłego
-- generała w ofercie nie (offer_unavailable); cena wchodzi do private.ruler_gold_left bez opłaty rekrutacji 50;
-- zapis zamku przepuszcza Wieszcza tylko z odbiorem; obcy gracz nie widzi cudzych odbiorów ani nie woła odbioru.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(20);

delete from public.shop_offers;
delete from public.shop_groups;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000599f1'),  -- admin
  ('00000000-0000-0000-0000-0000000599a1'),  -- gracz A: 170 złota
  ('00000000-0000-0000-0000-0000000599b1'),  -- gracz B: 100 złota
  ('00000000-0000-0000-0000-0000000599c1');  -- gracz C: 3 generałów, 20 złota
update public.players set attack_rating = 63400, defense_rating = 63400, age = 0
where id::text like '00000000-0000-0000-0000-0000000599%';

create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000599f1", "role": "authenticated",
    "app_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.as_b() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000599b1", "role": "authenticated"}', true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;
create function pg_temp.castle(p_gold integer, p_generals jsonb) returns jsonb language sql as $$
  select jsonb_build_object(
    'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', jsonb_build_array(0, 0, 0, p_gold)),
    'research', jsonb_build_object('done', '[]'::jsonb),
    'generals', p_generals)
$$;
create temp table ids (name text primary key, id bigint);
grant select, insert on ids to authenticated, service_role;

-- ---- admin: oferta generała i CHECK ----
select pg_temp.as_admin();
set local role authenticated;
select lives_ok($$
  with g as (insert into public.shop_groups (name, sort_order, active) values ('Dwór', 1, true) returning id)
    insert into ids select 'g', id from g;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, general, price_gold, cooldown_minutes, active)
    values ((select id from ids where name = 'g'), 1, 'Wieszcz', 5, 3, 150, 60, true) returning id)
    insert into ids select 'seer', id from x;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, general, price_gold, cooldown_minutes, active)
    values ((select id from ids where name = 'g'), 2, 'Wódz', 5, 0, 10, 60, true) returning id)
    insert into ids select 'chief', id from x$$, 'admin dodaje ofertę generała');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, general, cooldown_minutes)
    values ((select id from ids where name = 'g'), 3, 'Bez ceny', 5, 3, 60)$$, '23514', null, 'generał bez ceny odrzucony');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, resource, amount, general, cooldown_minutes)
    values ((select id from ids where name = 'g'), 3, 'Mieszana', 0, 0, 10, 3, 60)$$, '23514', null,
  'surowiec z generałem odrzucony');
reset role;

-- ---- katalog ----
select pg_temp.as_b();
set local role authenticated;
select is((select row(general, price_gold)::text from public.shop_catalog() where offer_id = (select id from ids where name = 'seer')),
  '(3,150)', 'katalog oddaje rodzaj i cenę');
reset role;

-- ---- zamki (stan zaufany z serwera) ----
select pg_temp.as_server();
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000599a1', 1, 12, pg_temp.castle(170, '{"roster": []}')),
  ('00000000-0000-0000-0000-0000000599b1', 2, 12, pg_temp.castle(100, '{"roster": []}')),
  ('00000000-0000-0000-0000-0000000599c1', 3, 12, pg_temp.castle(20,
    '{"roster": [{"kind": 0, "level": 1}, {"kind": 1, "level": 1}, {"kind": 2, "level": 1}]}'));

-- ---- odbiór ----
set local role service_role;
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000599a1', (select id from ids where name = 'chief'))$$,
  'P0001', 'offer_unavailable', 'zwykły generał nie jest do kupienia');
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000599b1', (select id from ids where name = 'seer'))$$,
  'P0001', 'no_gold', 'bez złota nie');
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000599c1', (select id from ids where name = 'seer'))$$,
  'P0001', 'roster_full', 'przy 3 generałach nie');
select is((select row(kind, general, price_gold, next_available_at)::text from public.claim_offer(
    '00000000-0000-0000-0000-0000000599a1', (select id from ids where name = 'seer'))), '(5,3,150,)',
  'właściciel kupuje Wieszcza, bez odnowienia');
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000599a1', (select id from ids where name = 'seer'))$$,
  'P0001', 'already_owned', 'drugi zakup odrzucony');
select is((select amounts from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000599a1'),
  '{0, 0, 0, -150}'::bigint[], 'cenę zdejmuje serwer przez łup czekający');
reset role;

-- ---- złoto i zapis zamku ----
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000599a1', '{"roster": [{"kind": 3, "level": 1}]}', 0),
  25::bigint, '175 - 150 za Wieszcza, bez opłaty 50');
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000599b1', '{"roster": [{"kind": 0, "level": 1}]}', 0),
  125::bigint, 'zwykły generał: 175 - 50');
select is(private.checked_generals('00000000-0000-0000-0000-0000000599a1',
    '{"roster": [{"kind": 3, "level": 1}], "attack": 3}', 0),
  '{"roster": [{"kind": 3, "level": 1, "xp": 0, "perk": -1}], "attack": 3, "pvp_gold": 0}'::jsonb,
  'kupiony Wieszcz zostaje w zapisie');
select is(private.checked_generals('00000000-0000-0000-0000-0000000599b1',
    '{"roster": [{"kind": 3, "level": 1}, {"kind": 0, "level": 1}], "attack": 3}', 0),
  '{"roster": [{"kind": 0, "level": 1, "xp": 0, "perk": -1}], "attack": -1, "pvp_gold": 0}'::jsonb,
  'Wieszcz bez zakupu odpada');
select is(private.castle_general(pg_temp.castle(0, '{"roster": [{"kind": 3, "level": 2}]}'), 3),
  '{"kind": 3, "level": 2, "perk": -1}'::jsonb, 'Wieszcz dowodzi atakiem');
select is(private.general_is_shop(3), true, 'Wieszcz ze sklepu');
select is(private.general_is_shop(0), false, 'Wódz nie');

-- ---- obcy gracz i uprawnienia ----
select pg_temp.as_b();
set local role authenticated;
select is((select count(*)::integer from public.shop_claims where player_id = '00000000-0000-0000-0000-0000000599a1'), 0,
  'B nie widzi odbioru A');
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000599b1', (select id from ids where name = 'seer'))$$,
  '42501', null, 'gracz nie woła claim_offer sam');
select throws_ok($$select private.general_is_shop(3)$$, '42501', null, 'gracz nie woła funkcji katalogu');
reset role;

select * from finish();
rollback;
