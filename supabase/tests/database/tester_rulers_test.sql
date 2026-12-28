-- Testy władców testerów (#1390, migracja `*_tester_rulers.sql`, ADR 0247), `supabase test db` (pgTAP).
-- Kryteria: start Sezonu 1 daje wszystkich trzech, dekoracje i tytuł kontu z zamkiem, a nowemu kontu, kontu bez zamku
-- i w kolejnym sezonie nic; gracz sam ich sobie nie nada; wybór tylko posiadanego i tylko do nowego zamku; nie da się
-- ich sprzedać; limity budowy, badań i żywności znają perki, także w ciągu dwóch zapisów; cofnięcie zostawia Kasztelana.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(45);

-- Ulga przejścia z #954 skraca trwające badanie w świeżej bazie; test sprawdza zwykłe zasady.
create or replace function private.research_legacy_until() returns timestamptz language sql immutable set search_path = ''
as $$ select '2026-01-01'::timestamptz $$;

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;
create function pg_temp.castle(p_ruler text) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród', 'ruler', p_ruler),
    'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', '[500, 300, 300, 50]'::jsonb),
    'research', jsonb_build_object('done', '[]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb))
$$;
grant execute on function pg_temp.castle(text) to authenticated, service_role;
create function pg_temp.owned(p_id uuid) returns text[] language sql security definer as $$
  select coalesce(array_agg(e.kind || ':' || e.item || ':' || e.source order by e.kind, e.item), '{}')
  from public.entitlements e where e.player_id = p_id
$$;
create function pg_temp.tester_loot() returns text[] language sql as $$
  select array['player_title:100:admin', 'portrait_ornament:33:ruler', 'portrait_ornament:34:ruler',
    'portrait_ornament:35:ruler', 'portrait_set:46:ruler', 'portrait_set:47:ruler', 'portrait_set:48:ruler',
    'ruler:4:admin', 'ruler:5:admin', 'ruler:6:admin']
$$;

-- Sama reguła władcy dla zapisu gracza, bez reszty kontroli zamku (jak w `polish_rulers_test.sql`).
create temp table ruler_probe (player_id uuid, data jsonb);
create trigger probe before insert on ruler_probe for each row execute function private.check_castle_ruler();
grant insert on ruler_probe to authenticated;

-- A zamek, B konto bez zamku, C zamek z atakiem w toku, D obrońca C, E ma już Strażnika od admina, F admin
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000001390a1'), ('00000000-0000-0000-0000-0000001390b1'),
  ('00000000-0000-0000-0000-0000001390c1'), ('00000000-0000-0000-0000-0000001390d1'),
  ('00000000-0000-0000-0000-0000001390e1'), ('00000000-0000-0000-0000-0000001390f1');
insert into public.castles (player_id, map_seed, save_version, data)
select ('00000000-0000-0000-0000-0000001390' || p)::uuid, 4242, 12, pg_temp.castle('kasztelan')
from unnest(array['a1', 'c1', 'd1', 'e1']) p;

-- ---- katalog ----
select results_eq($$select kind, item::int, name_pl, name_en, obtained from public.cosmetic_items
    where subcategory = 'Testerzy' order by kind, item$$,
  $$values ('portrait_ornament', 33, 'Iskrzące ostrza', 'Arc blades', '{ruler}'::text[]),
    ('portrait_ornament', 34, 'Piorunochrony', 'Lightning rods', '{ruler}'),
    ('portrait_ornament', 35, 'Skrzyżowane fiolki', 'Crossed vials', '{ruler}'),
    ('portrait_set', 46, 'Tarcza Strażnika', 'Warden''s shield', '{ruler}'),
    ('portrait_set', 47, 'Tarcza Zegarmistrza', 'Clockmaster''s shield', '{ruler}'),
    ('portrait_set', 48, 'Tarcza Alchemika', 'Alchemist''s shield', '{ruler}'),
    ('ruler', 4, 'Żelazny Strażnik', 'Iron Warden', '{admin}'), ('ruler', 5, 'Zegarmistrz', 'Clockmaster', '{admin}'),
    ('ruler', 6, 'Alchemik', 'Alchemist', '{admin}')$$, 'katalog: władcy tylko od admina, dekoracje z władcą');
select is((private.castle_ruler_ids())[5:7], array['straznik', 'zegarmistrz', 'alchemik'], 'identyfikatory w kolejności katalogu');
insert into public.shop_groups (name, sort_order, active) values ('Test 1390', 1, true);
select throws_ok(format($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, price_gold,
    cooldown_minutes) select id, 1, 'Tester', 8, 'ruler', %s, 100, 60 from public.shop_groups where name = 'Test 1390'$$, i),
  'P0001', 'cosmetic_not_for_sale', 'władcy ' || i || ' nie ma za złoto')
from generate_series(4, 6) i;
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, play_product_id)
    select id, 1, 'Tester', 8, 'ruler', 4, 'ruler_straznik' from public.shop_groups where name = 'Test 1390'$$,
  'P0001', 'cosmetic_not_for_sale', 'ani za pieniądze');

-- ---- nadanie na start Sezonu 1 ----
select public.cosmetics_grant('00000000-0000-0000-0000-0000001390f1', '00000000-0000-0000-0000-0000001390e1', 'ruler', 4, 'test');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001390e1'),
  array['portrait_ornament:33:ruler', 'portrait_set:46:ruler', 'ruler:4:admin'], 'admin daje jednego władcę z dekoracjami');
insert into public.attacks (attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot)
  values ('00000000-0000-0000-0000-0000001390c1', '00000000-0000-0000-0000-0000001390d1', 1, 1, '{}', '{}');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001390a1'), '{}'::text[], 'przed sezonem nikt nic nie ma');
insert into public.seasons (starts_at, ends_at) values (now(), now() + interval '42 days');
select private.season_tick();
select is(pg_temp.owned('00000000-0000-0000-0000-0000001390a1'), pg_temp.tester_loot(), 'konto z zamkiem dostaje komplet');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001390e1'), pg_temp.tester_loot(), 'posiadany władca nie przeszkadza');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001390b1'), '{}'::text[], 'konto bez zamku nic nie dostaje');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001390c1'), '{}'::text[], 'gracz z atakiem w toku czeka');
update public.attacks set status = 'abandoned', finished_at = now() where attacker_id = '00000000-0000-0000-0000-0000001390c1';
select private.season_tick();
select is(pg_temp.owned('00000000-0000-0000-0000-0000001390c1'), pg_temp.tester_loot(), 'i dostaje komplet z zerowaniem zamku');
insert into auth.users (id) values ('00000000-0000-0000-0000-000000139001');
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-000000139001', 777, 12, pg_temp.castle('kasztelan'));
select private.season_tick();
select is(pg_temp.owned('00000000-0000-0000-0000-000000139001'), '{}'::text[], 'nowe konto w Sezonie 1 nic nie dostaje');
-- zerowanie w kolejnym sezonie: zamek znika, a prezentu nie ma. Bez wyzwalaczy i kluczy obcych, bo reguły sezonów
-- (`seasons_guard`) nie pozwalają ruszyć zamkniętego sezonu
create function pg_temp.next_season(p_first text) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.players set castle_season = null where id = '00000000-0000-0000-0000-000000139001';
  update public.seasons set status = p_first, settled_at = case when p_first = 'settled' then now() end where number = 1;
  insert into public.seasons (number, starts_at, ends_at, settings, begun_at)
    select 2, now(), now() + interval '42 days', settings, now() from public.seasons where number = 1
    on conflict do nothing;
  perform set_config('session_replication_role', 'origin', true);
end;
$$;
select pg_temp.next_season('settled');
select private.season_reset_castles(2);
select ok(not exists (select 1 from public.castles where player_id = '00000000-0000-0000-0000-000000139001'), 'Sezon 2 zeruje zamek');
select is(pg_temp.owned('00000000-0000-0000-0000-000000139001'), '{}'::text[], 'ale nic nie daje');
-- anulowany próbny sezon zużył numer 1 (tak jest na produkcji): prezent daje pierwszy nieanulowany, z numerem 2
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data)
  select id, season_seed, 12, pg_temp.castle('kasztelan') from public.players where id = '00000000-0000-0000-0000-000000139001';
set local session_replication_role = origin;
select pg_temp.next_season('cancelled');
select private.season_reset_castles(2);
select is(pg_temp.owned('00000000-0000-0000-0000-000000139001'), pg_temp.tester_loot(), 'po anulowanym sezonie 1 prezent daje sezon 2');

-- ---- wybór ----
set local role service_role;
select is(public.ruler_state('00000000-0000-0000-0000-0000001390a1') -> 'vikings', '["straznik", "zegarmistrz", "alchemik"]'::jsonb,
  'stan: wszyscy trzej do wyboru');
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001390b1', 'straznik')$$, 'P0001', 'ruler_locked',
  'nieposiadany odrzucony');
select lives_ok(format($$select public.ruler_choose('00000000-0000-0000-0000-0000001390a1', %L)$$, r), 'wybór: ' || r)
from unnest(array['straznik', 'alchemik', 'zegarmistrz']) r;
reset role;
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000001390b1');
select throws_ok($$insert into public.entitlements (player_id, kind, item, source)
    values ('00000000-0000-0000-0000-0000001390b1', 'ruler', 4, 'admin')$$, '42501', null, 'gracz nie dopisze sobie władcy');
select throws_ok($$insert into public.castle_rulers (player_id, ruler)
    values ('00000000-0000-0000-0000-0000001390b1', 'straznik')$$, '42501', null, 'ani wyboru');
select throws_ok($$insert into ruler_probe values ('00000000-0000-0000-0000-0000001390b1', pg_temp.castle('straznik'))$$,
  'PT422', 'ruler_locked', 'zapis z nieposiadanym władcą odrzucony');
select throws_ok($$select private.research_cut('{}')$$, '42501', null, 'gracz nie woła funkcji serwera');
reset role;
select pg_temp.as_server();

-- ---- perki w limitach serwera ----
select is(private.castle_ruler(jsonb_build_object('profile', jsonb_build_object('ruler', r))), r, 'perk liczy serwer: ' || r)
from unnest(array['straznik', 'zegarmistrz', 'alchemik']) r;
create function pg_temp.ruled(p_ruler text, p_research jsonb default '{"done": []}') returns jsonb language sql as $$
  select jsonb_build_object('profile', jsonb_build_object('ruler', p_ruler), 'research', p_research)
$$;
select is(private.build_time_cut(pg_temp.ruled('straznik')), 5, 'Strażnik: budowa -5%');
select is(private.build_time_cut(pg_temp.ruled('straznik', '{"done": ["G9", "G14"]}')), 18,
  'z G9 i G14: 87% razy 95% to 82,65%, limit w dół 82%');
select is(private.build_time_cut(pg_temp.ruled('zegarmistrz')), 0, 'inny władca budowy nie skraca');
select is(private.research_cut(pg_temp.ruled('zegarmistrz')), 5.0, 'Zegarmistrz: badania -5%');
select is(private.research_cut(pg_temp.ruled('zegarmistrz', '{"done": ["G36"], "levels": {"G36": 2}}')), 6.9,
  'z G36 poziom 2: 98% razy 95%');
select is(private.research_cut(pg_temp.ruled('straznik')), 0.0, 'inny władca badań nie skraca');
select is(private.production_max('{}', pg_temp.ruled('alchemik')), array[20, 20, 21, 0]::bigint[], 'Alchemik: +5% żywności');
select is(private.food_production(pg_temp.ruled('alchemik') || '{"grid": {"buildings": [[1, 28, 9, 0, 0, 2, 2]]}}'), 380,
  'Alchemik: (20 + 342) × 105%, w dół, także przy starcie ataku');

-- Czas badań w ciągu zapisów (LEKCJE, L1). Tylko wyzwalacz badań; ALTER cofa rollback na końcu.
create function pg_temp.scholar(p_done jsonb, p_research jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('ruler', 'zegarmistrz'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 11, 30, 30, 4, 4]]'::jsonb),
    'research', jsonb_build_object('done',
      '["O1", "G1", "A2", "G18", "G19", "A43", "A7", "G4", "G6", "G2", "G5"]'::jsonb || p_done) || p_research)
$$;
alter table public.castles disable trigger user;
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000001390a1', 1, 12, pg_temp.scholar('[]'));
alter table public.castles enable trigger castles_check_army;
create function pg_temp.before(p_data jsonb, p_percent numeric, p_less interval) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = coalesce(p_data, data),
    research_credit_ms = case when p_data is null then research_credit_ms else 0 end,
    updated_at = now() + p_less - make_interval(secs => (private.research_tech_ms('G8') * p_percent / 100000)::double precision)
  where player_id = '00000000-0000-0000-0000-0000001390a1';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;
create function pg_temp.push(p_done jsonb, p_research jsonb default '{}') returns void language sql as $$
  update public.castles set data = pg_temp.scholar(p_done, p_research) where player_id = '00000000-0000-0000-0000-0000001390a1'
$$;
select pg_temp.as_player('00000000-0000-0000-0000-0000001390a1');
select pg_temp.before(pg_temp.scholar('[]'), 95, '0');
select lives_ok($$select pg_temp.push('["G8"]')$$, 'Zegarmistrz: 95% czasu badania przechodzi');
select pg_temp.before(pg_temp.scholar('[]'), 95, '6 minutes');
select throws_ok($$select pg_temp.push('["G8"]')$$, 'PT422', 'research_too_fast', 'szybciej niż 95% odrzucone');
select pg_temp.before(pg_temp.scholar('[]'), 50, '0');
select lives_ok($$select pg_temp.push('[]', '{"active": {"code": "G8"}}')$$, 'pierwszy zapis: G8 trwa');
select pg_temp.before(null, 45, '0');
select lives_ok($$select pg_temp.push('["G8"]')$$, 'dwa zapisy: 50% i 45% przechodzi');
select pg_temp.as_server();
alter table public.castles enable trigger user;

-- ---- atak i cofnięcie ----
select is(private.season_ruler_of('00000000-0000-0000-0000-0000001390a1'), 'zegarmistrz', 'atak zna władcę zamku');
select lives_ok($$update public.attacks set attacker_ruler = 'straznik', defender_ruler = 'alchemik'
    where attacker_id = '00000000-0000-0000-0000-0000001390c1'$$, 'atak przyjmuje ich po obu stronach');
select public.cosmetics_revoke('00000000-0000-0000-0000-0000001390f1', '00000000-0000-0000-0000-0000001390a1', 'ruler', 5, 'test');
select is((select r.ruler from public.castle_rulers r where r.player_id = '00000000-0000-0000-0000-0000001390a1'), 'kasztelan',
  'cofnięty w trakcie zamku: Kasztelan');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001390a1'), array_remove(array_remove(array_remove(pg_temp.tester_loot(),
  'ruler:5:admin'), 'portrait_set:47:ruler'), 'portrait_ornament:34:ruler'), 'znikają tylko jego dekoracje');

select * from finish();
rollback;
