-- Testy Nobunagi i Ieyasu na serwerze (#1451, migracja `*_japan_rulers.sql`, ADR 0254), `supabase test db` (pgTAP).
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
-- A dostanie obu, B nic, D usunie konto z Nobunagą, F admin
insert into auth.users (id) values ('00000000-0000-0000-0000-0000001451a1'), ('00000000-0000-0000-0000-0000001451b1'), ('00000000-0000-0000-0000-0000001451d1'), ('00000000-0000-0000-0000-0000001451f1');

-- ---- katalog ----
select results_eq($$select kind, item::int, name_pl, name_en, obtained from public.cosmetic_items
    where subcategory = 'Władcy Japonii' order by kind, item$$,
  $$values ('portrait_ornament', 40, 'Skrzyżowane wachlarze', 'Crossed fans', '{ruler}'::text[]),
    ('portrait_ornament', 41, 'Skrzyżowane katany', 'Crossed katanas', '{ruler}'),
    ('portrait_set', 53, 'Tarcza Nobunagi', 'Nobunaga''s shield', '{ruler}'),
    ('portrait_set', 54, 'Tarcza Ieyasu', 'Ieyasu''s shield', '{ruler}'),
    ('ruler', 11, 'Nobunaga', 'Nobunaga', '{admin}'), ('ruler', 12, 'Ieyasu', 'Ieyasu', '{admin}')$$,
  'katalog: władcy od admina, dekoracje z władcą');
select is((private.castle_ruler_ids())[12:13], array['nobunaga', 'ieyasu'], 'identyfikatory w kolejności katalogu');
select is((private.castle_ruler_ids())[1:11], array['jarl', 'konung', 'mieszko', 'jan', 'straznik', 'zegarmistrz', 'alchemik',
  'saladyn', 'mansur', 'molay', 'jungingen'],
  'pozostali zachowują swoje id');
insert into public.shop_groups (name, sort_order, active) values ('Test 1451', 1, true);
select throws_ok(format($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, price_gold,
    cooldown_minutes) select id, 1, 'Władca Japonii', 8, 'ruler', %s, 100, 60 from public.shop_groups where name = 'Test 1451'$$, i),
  'P0001', 'cosmetic_not_for_sale', 'władcy ' || i || ' nie ma za złoto')
from generate_series(11, 12) i;
select throws_ok(format($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, play_product_id)
    select id, 1, 'Władca Japonii', 8, 'ruler', %s, %L from public.shop_groups where name = 'Test 1451'$$, i, p),
  'P0001', 'cosmetic_not_for_sale', p || ': sprzedaży za pieniądze jeszcze nie ma')
from (values (11, 'ruler_nobunaga'), (12, 'ruler_ieyasu')) as x (i, p);

-- ---- posiadanie i wybór ----
set local role service_role;
select throws_ok(format($$select public.ruler_choose('00000000-0000-0000-0000-0000001451a1', %L)$$, r), 'P0001', 'ruler_locked',
  'nieposiadany odrzucony: ' || r)
from unnest(array['nobunaga', 'ieyasu']) r;
select throws_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001451f1', '00000000-0000-0000-0000-0000001451a1', 'portrait_set', 53, 'test')$$, 'P0001', 'not_grantable',
  'samej tarczy admin nie nada');
select throws_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001451f1', '00000000-0000-0000-0000-0000001451a1', 'portrait_ornament', 41, 'test')$$, 'P0001',
  'not_grantable', 'samych katan też nie');
select lives_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001451f1', '00000000-0000-0000-0000-0000001451a1', 'ruler', 11, 'test')$$, 'admin nadaje Nobunagę');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001451a1'), array['portrait_ornament:40:ruler', 'portrait_set:53:ruler', 'ruler:11:admin'],
  'z Nobunagą tarcza i wachlarze');
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001451a1', 'ieyasu')$$, 'P0001', 'ruler_locked', 'Nobunaga nie daje Ieyasu');
select lives_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001451f1', '00000000-0000-0000-0000-0000001451a1', 'ruler', 12, 'test')$$, 'admin nadaje Ieyasu');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001451a1'), array['portrait_ornament:40:ruler', 'portrait_ornament:41:ruler', 'portrait_set:53:ruler',
    'portrait_set:54:ruler', 'ruler:11:admin', 'ruler:12:admin'], 'z Ieyasu tarcza i katany');
select is(public.ruler_state('00000000-0000-0000-0000-0000001451a1') -> 'vikings', '["nobunaga", "ieyasu"]'::jsonb, 'stan: obaj do wyboru');
select is(public.ruler_state('00000000-0000-0000-0000-0000001451b1') -> 'vikings', '[]'::jsonb, 'obcy nic nie ma');
select is(public.ruler_choose('00000000-0000-0000-0000-0000001451a1', 'ieyasu'), '{"season": null, "ruler": "ieyasu"}'::jsonb, 'wybór Ieyasu bez sezonu');
select lives_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001451a1', 'nobunaga')$$, 'do założenia zamku wybór można zmienić');
reset role;

-- ---- zapis zamku ----
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000001451a1');
select throws_ok($$select pg_temp.found_castle('00000000-0000-0000-0000-0000001451a1', 'ieyasu')$$, 'PT422', 'ruler_locked',
  'nowy zamek z innym władcą odrzucony');
select lives_ok($$select pg_temp.found_castle('00000000-0000-0000-0000-0000001451a1', 'nobunaga')$$, 'nowy zamek z Nobunagą');
select lives_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001451a1', 'nobunaga')$$, 'kolejny zapis');
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001451a1', 'ieyasu')$$, 'PT422', 'ruler_locked', 'zmiana w trakcie zamku odrzucona');
select lives_ok($$insert into ruler_probe values ('00000000-0000-0000-0000-0000001451a1', pg_temp.castle('nobunaga', true))$$, 'Nobunaga stawia ostrokół');
select pg_temp.as_player('00000000-0000-0000-0000-0000001451b1');
select throws_ok(format($$select pg_temp.found_castle('00000000-0000-0000-0000-0000001451b1', %L)$$, r), 'PT422', 'ruler_locked',
  'zamek z nieposiadanym odrzucony: ' || r)
from unnest(array['nobunaga', 'ieyasu']) r;
select throws_ok($$insert into public.entitlements (player_id, kind, item, source) values ('00000000-0000-0000-0000-0000001451b1', 'ruler', 11, 'admin')$$,
  '42501', null, 'gracz nie dopisze sobie władcy');
select throws_ok($$insert into public.castle_rulers (player_id, ruler) values ('00000000-0000-0000-0000-0000001451b1', 'nobunaga')$$, '42501', null, 'ani wyboru');
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001451b1', 'nobunaga')$$, '42501', null, 'ani nie woła wyboru z pominięciem Edge Function');
select is((select count(*)::int from public.castle_rulers), 0, 'obcy nie czyta cudzego wyboru');
reset role;
select pg_temp.as_server();
insert into public.castle_rulers (player_id, ruler) values ('00000000-0000-0000-0000-0000001451b1', 'ieyasu');
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000001451b1');
select lives_ok($$insert into ruler_probe values ('00000000-0000-0000-0000-0000001451b1', pg_temp.castle('ieyasu', true))$$, 'Ieyasu stawia ostrokół');
reset role;
select pg_temp.as_server();

-- ---- atak i perki ----
select is(private.castle_ruler(pg_temp.castle(r, false)), null, 'serwer nie liczy perku w zamku: ' || r)
from unnest(array['nobunaga', 'ieyasu']) r;
-- koniec ochrony nowego gracza (ADR 0166), inaczej atak na A odpada
update public.newcomer_protection set until = now() where player_id = '00000000-0000-0000-0000-0000001451a1';
insert into public.attacks (attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot)
  values ('00000000-0000-0000-0000-0000001451b1', '00000000-0000-0000-0000-0000001451a1', 1, 1, '{}', '{}');
select results_eq($$select attacker_ruler, defender_ruler from public.attacks where attacker_id = '00000000-0000-0000-0000-0000001451b1'$$,
  $$values ('ieyasu', 'nobunaga')$$, 'atak zapisuje obu władców');
delete from public.attacks where attacker_id = '00000000-0000-0000-0000-0000001451b1';

-- ---- cofnięcie ----
set local role service_role;
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001451a1', 'ieyasu')$$, 'P0001', 'castle_running',
  'w trakcie zamku władcy się nie zmienia');
reset role;
select public.cosmetics_revoke('00000000-0000-0000-0000-0000001451f1', '00000000-0000-0000-0000-0000001451a1', 'ruler', 12, 'test');
select is(pg_temp.chosen('00000000-0000-0000-0000-0000001451a1'), 'nobunaga', 'cofnięcie Ieyasu nie rusza Nobunagi');
select public.cosmetics_revoke('00000000-0000-0000-0000-0000001451f1', '00000000-0000-0000-0000-0000001451a1', 'ruler', 11, 'test');
select is(pg_temp.chosen('00000000-0000-0000-0000-0000001451a1'), 'kasztelan', 'cofnięty w trakcie zamku: Kasztelan');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001451a1'), '{}'::text[], 'dekoracje znikają z władcą');
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000001451a1');
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001451a1', 'nobunaga')$$, 'PT422', 'ruler_locked', 'po cofnięciu zapis z Nobunagą odrzucony');
select lives_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001451a1', 'kasztelan')$$, 'zamek zostaje z Kasztelanem');
reset role;
select pg_temp.as_server();

-- ---- usunięcie konta ----
select public.cosmetics_grant('00000000-0000-0000-0000-0000001451f1', '00000000-0000-0000-0000-0000001451d1', 'ruler', 11, 'test');
select public.ruler_choose('00000000-0000-0000-0000-0000001451d1', 'nobunaga');
select pg_temp.found_castle('00000000-0000-0000-0000-0000001451d1', 'nobunaga');
select is(pg_temp.chosen('00000000-0000-0000-0000-0000001451d1'), 'nobunaga', 'D rządzi Nobunagą');
delete from auth.users where id = '00000000-0000-0000-0000-0000001451d1';
select is((select count(*)::int from public.castle_rulers where player_id = '00000000-0000-0000-0000-0000001451d1')
  + (select count(*)::int from public.entitlements where player_id = '00000000-0000-0000-0000-0000001451d1'), 0, 'wybór i odblokowania kasują się z kontem');

select * from finish();
rollback;
