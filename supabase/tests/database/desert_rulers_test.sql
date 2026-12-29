-- Testy Saladyna i Al-Mansura na serwerze (#1405, migracja `*_desert_rulers.sql`, ADR 0250), `supabase test db` (pgTAP).
-- Kryteria: nadaje i cofa ich admin, a gracz sobie nie; wybór tylko posiadanego (`ruler_locked`) i tylko bez zamku
-- (`castle_running`); zapis zamku przyjmuje tylko wybranego władcę i może mieć ostrokół; dekoracje przychodzą i znikają
-- z władcą; cofnięcie w trakcie zamku zostawia Kasztelana; dane kasują się z kontem.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(43);

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;
-- zamek startowy z władcą `p_ruler`; `p_palisade` dokłada odcinek ostrokołu poziomu 1
create function pg_temp.castle(p_ruler text, p_palisade boolean) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród', 'ruler', p_ruler),
    'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2]]'::jsonb
      || case when p_palisade then '[[3, 1, 1, 20, 20, 1, 1]]'::jsonb else '[]'::jsonb end),
    'economy', jsonb_build_object('amounts', '[500, 300, 300, 50]'::jsonb),
    'research', jsonb_build_object('done', '[]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb))
$$;
create function pg_temp.push(p_id uuid, p_ruler text) returns void language sql as $$
  update public.castles set data = pg_temp.castle(p_ruler, false) where player_id = p_id
$$;
create function pg_temp.found_castle(p_id uuid, p_ruler text) returns void language sql as $$
  insert into public.castles (player_id, map_seed, save_version, data)
  values (p_id, 4242, 12, pg_temp.castle(p_ruler, false))
$$;
grant execute on function pg_temp.castle(text, boolean), pg_temp.push(uuid, text), pg_temp.found_castle(uuid, text)
  to authenticated, service_role;
create function pg_temp.chosen(p_id uuid) returns text language sql as $$
  select r.ruler from public.castle_rulers r where r.player_id = p_id
$$;
create function pg_temp.owned(p_id uuid) returns text[] language sql security definer as $$
  select coalesce(array_agg(e.kind || ':' || e.item || ':' || e.source order by e.kind, e.item), '{}')
  from public.entitlements e where e.player_id = p_id
$$;
-- Wynik samej reguły władcy dla zapisu gracza: tabela robocza z tym samym wyzwalaczem, bez reszty kontroli zamku
-- (koszt budowy i limity mają własne testy).
create temp table ruler_probe (player_id uuid, data jsonb);
create trigger probe before insert on ruler_probe for each row execute function private.check_castle_ruler();
grant insert on ruler_probe to authenticated;

select pg_temp.as_server();
-- A dostanie obu, B nic, D usunie konto z Saladynem, F admin
insert into auth.users (id) values ('00000000-0000-0000-0000-0000001405a1'), ('00000000-0000-0000-0000-0000001405b1'), ('00000000-0000-0000-0000-0000001405d1'), ('00000000-0000-0000-0000-0000001405f1');

-- ---- katalog ----
select results_eq($$select kind, item::int, name_pl, name_en, obtained from public.cosmetic_items
    where subcategory = 'Władcy pustyni' order by kind, item$$,
  $$values ('portrait_ornament', 36, 'Łuk i kołczan', 'Bow and quiver', '{ruler}'::text[]),
    ('portrait_ornament', 37, 'Skrzyżowane muszkiety', 'Crossed muskets', '{ruler}'),
    ('portrait_set', 49, 'Tarcza Saladyna', 'Saladin''s shield', '{ruler}'),
    ('portrait_set', 50, 'Tarcza Al-Mansura', 'Al-Mansur''s shield', '{ruler}'),
    ('ruler', 7, 'Saladyn', 'Saladin', '{admin}'), ('ruler', 8, 'Al-Mansur', 'Al-Mansur', '{admin}')$$,
  'katalog: władcy od admina, dekoracje z władcą');
select is((private.castle_ruler_ids())[8:9], array['saladyn', 'mansur'], 'identyfikatory w kolejności katalogu');
select is((private.castle_ruler_ids())[1:7], array['jarl', 'konung', 'mieszko', 'jan', 'straznik', 'zegarmistrz', 'alchemik'],
  'pozostali zachowują swoje id');
insert into public.shop_groups (name, sort_order, active) values ('Test 1405', 1, true);
select throws_ok(format($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, price_gold,
    cooldown_minutes) select id, 1, 'Pustynia', 8, 'ruler', %s, 100, 60 from public.shop_groups where name = 'Test 1405'$$, i),
  'P0001', 'cosmetic_not_for_sale', 'władcy ' || i || ' nie ma za złoto')
from generate_series(7, 8) i;
select throws_ok(format($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, play_product_id)
    select id, 1, 'Pustynia', 8, 'ruler', %s, %L from public.shop_groups where name = 'Test 1405'$$, i, p),
  'P0001', 'cosmetic_not_for_sale', p || ': sprzedaży za pieniądze jeszcze nie ma')
from (values (7, 'ruler_saladyn'), (8, 'ruler_mansur')) as x (i, p);

-- ---- posiadanie i wybór ----
set local role service_role;
select throws_ok(format($$select public.ruler_choose('00000000-0000-0000-0000-0000001405a1', %L)$$, r), 'P0001', 'ruler_locked',
  'nieposiadany odrzucony: ' || r)
from unnest(array['saladyn', 'mansur']) r;
select throws_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001405f1', '00000000-0000-0000-0000-0000001405a1', 'portrait_set', 49, 'test')$$, 'P0001', 'not_grantable',
  'samej tarczy admin nie nada');
select throws_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001405f1', '00000000-0000-0000-0000-0000001405a1', 'portrait_ornament', 37, 'test')$$, 'P0001',
  'not_grantable', 'samych muszkietów też nie');
select lives_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001405f1', '00000000-0000-0000-0000-0000001405a1', 'ruler', 7, 'test')$$, 'admin nadaje Saladyna');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001405a1'), array['portrait_ornament:36:ruler', 'portrait_set:49:ruler', 'ruler:7:admin'],
  'z Saladynem tarcza, łuk i kołczan');
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001405a1', 'mansur')$$, 'P0001', 'ruler_locked', 'Saladyn nie daje Al-Mansura');
select lives_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001405f1', '00000000-0000-0000-0000-0000001405a1', 'ruler', 8, 'test')$$, 'admin nadaje Al-Mansura');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001405a1'), array['portrait_ornament:36:ruler', 'portrait_ornament:37:ruler', 'portrait_set:49:ruler',
    'portrait_set:50:ruler', 'ruler:7:admin', 'ruler:8:admin'], 'z Al-Mansurem tarcza i muszkiety');
select is(public.ruler_state('00000000-0000-0000-0000-0000001405a1') -> 'vikings', '["saladyn", "mansur"]'::jsonb, 'stan: obaj do wyboru');
select is(public.ruler_state('00000000-0000-0000-0000-0000001405b1') -> 'vikings', '[]'::jsonb, 'obcy nic nie ma');
select is(public.ruler_choose('00000000-0000-0000-0000-0000001405a1', 'mansur'), '{"season": null, "ruler": "mansur"}'::jsonb, 'wybór Al-Mansura bez sezonu');
select lives_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001405a1', 'saladyn')$$, 'do założenia zamku wybór można zmienić');
reset role;

-- ---- zapis zamku ----
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000001405a1');
select throws_ok($$select pg_temp.found_castle('00000000-0000-0000-0000-0000001405a1', 'mansur')$$, 'PT422', 'ruler_locked',
  'nowy zamek z innym władcą odrzucony');
select lives_ok($$select pg_temp.found_castle('00000000-0000-0000-0000-0000001405a1', 'saladyn')$$, 'nowy zamek z Saladynem');
select lives_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001405a1', 'saladyn')$$, 'kolejny zapis');
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001405a1', 'mansur')$$, 'PT422', 'ruler_locked', 'zmiana w trakcie zamku odrzucona');
select lives_ok($$insert into ruler_probe values ('00000000-0000-0000-0000-0000001405a1', pg_temp.castle('saladyn', true))$$, 'Saladyn stawia ostrokół');
select pg_temp.as_player('00000000-0000-0000-0000-0000001405b1');
select throws_ok(format($$select pg_temp.found_castle('00000000-0000-0000-0000-0000001405b1', %L)$$, r), 'PT422', 'ruler_locked',
  'zamek z nieposiadanym odrzucony: ' || r)
from unnest(array['saladyn', 'mansur']) r;
select throws_ok($$insert into public.entitlements (player_id, kind, item, source) values ('00000000-0000-0000-0000-0000001405b1', 'ruler', 7, 'admin')$$,
  '42501', null, 'gracz nie dopisze sobie władcy');
select throws_ok($$insert into public.castle_rulers (player_id, ruler) values ('00000000-0000-0000-0000-0000001405b1', 'saladyn')$$, '42501', null, 'ani wyboru');
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001405b1', 'saladyn')$$, '42501', null, 'ani nie woła wyboru z pominięciem Edge Function');
select is((select count(*)::int from public.castle_rulers), 0, 'obcy nie czyta cudzego wyboru');
reset role;
select pg_temp.as_server();
insert into public.castle_rulers (player_id, ruler) values ('00000000-0000-0000-0000-0000001405b1', 'mansur');
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000001405b1');
select lives_ok($$insert into ruler_probe values ('00000000-0000-0000-0000-0000001405b1', pg_temp.castle('mansur', true))$$, 'Al-Mansur stawia ostrokół');
reset role;
select pg_temp.as_server();

-- ---- atak i perki ----
select is(private.castle_ruler(pg_temp.castle(r, false)), null, 'serwer nie liczy perku w zamku: ' || r)
from unnest(array['saladyn', 'mansur']) r;
-- koniec ochrony nowego gracza (ADR 0166), inaczej atak na A odpada
update public.newcomer_protection set until = now() where player_id = '00000000-0000-0000-0000-0000001405a1';
insert into public.attacks (attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot)
  values ('00000000-0000-0000-0000-0000001405b1', '00000000-0000-0000-0000-0000001405a1', 1, 1, '{}', '{}');
select results_eq($$select attacker_ruler, defender_ruler from public.attacks where attacker_id = '00000000-0000-0000-0000-0000001405b1'$$,
  $$values ('mansur', 'saladyn')$$, 'atak zapisuje obu władców');
delete from public.attacks where attacker_id = '00000000-0000-0000-0000-0000001405b1';

-- ---- cofnięcie ----
set local role service_role;
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001405a1', 'mansur')$$, 'P0001', 'castle_running',
  'w trakcie zamku władcy się nie zmienia');
reset role;
select public.cosmetics_revoke('00000000-0000-0000-0000-0000001405f1', '00000000-0000-0000-0000-0000001405a1', 'ruler', 8, 'test');
select is(pg_temp.chosen('00000000-0000-0000-0000-0000001405a1'), 'saladyn', 'cofnięcie Al-Mansura nie rusza Saladyna');
select public.cosmetics_revoke('00000000-0000-0000-0000-0000001405f1', '00000000-0000-0000-0000-0000001405a1', 'ruler', 7, 'test');
select is(pg_temp.chosen('00000000-0000-0000-0000-0000001405a1'), 'kasztelan', 'cofnięty w trakcie zamku: Kasztelan');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001405a1'), '{}'::text[], 'dekoracje znikają z władcą');
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000001405a1');
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001405a1', 'saladyn')$$, 'PT422', 'ruler_locked', 'po cofnięciu zapis z Saladynem odrzucony');
select lives_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001405a1', 'kasztelan')$$, 'zamek zostaje z Kasztelanem');
reset role;
select pg_temp.as_server();

-- ---- usunięcie konta ----
select public.cosmetics_grant('00000000-0000-0000-0000-0000001405f1', '00000000-0000-0000-0000-0000001405d1', 'ruler', 7, 'test');
select public.ruler_choose('00000000-0000-0000-0000-0000001405d1', 'saladyn');
select pg_temp.found_castle('00000000-0000-0000-0000-0000001405d1', 'saladyn');
select is(pg_temp.chosen('00000000-0000-0000-0000-0000001405d1'), 'saladyn', 'D rządzi Saladynem');
delete from auth.users where id = '00000000-0000-0000-0000-0000001405d1';
select is((select count(*)::int from public.castle_rulers where player_id = '00000000-0000-0000-0000-0000001405d1')
  + (select count(*)::int from public.entitlements where player_id = '00000000-0000-0000-0000-0000001405d1'), 0, 'wybór i odblokowania kasują się z kontem');

select * from finish();
rollback;
