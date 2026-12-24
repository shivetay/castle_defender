-- Testy Mieszka I i Jana III na serwerze (#1351, migracja `*_polish_rulers.sql`, ADR 0238), `supabase test db` (pgTAP).
-- Kryteria: nadaje i cofa ich admin, a gracz sobie nie; wybór tylko posiadanego (`ruler_locked`) i tylko bez zamku
-- (`castle_running`); zapis zamku przyjmuje tylko wybranego władcę, a ostrokół może w nim stać (u wikinga dalej nie);
-- dekoracje przychodzą i znikają z władcą; cofnięcie w trakcie zamku zostawia Kasztelana; do ataku bez perku (#1353);
-- sprzedaży jeszcze nie ma (#1357). Wspólne reguły władców ze stylem: `viking_rulers_test.sql`.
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
-- A Mieszko i Jan, B nic, C Jarl, F admin
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000001351a1'), ('00000000-0000-0000-0000-0000001351b1'),
  ('00000000-0000-0000-0000-0000001351c1'), ('00000000-0000-0000-0000-0000001351f1');

-- ---- katalog ----
select results_eq($$select kind, item::int, name_pl, obtained from public.cosmetic_items
    where subcategory = 'Słowianie' and kind <> 'ruler_portrait' order by kind, item$$,
  $$values ('portrait_ornament', 5, 'Skrzyżowane miecze', '{ruler}'::text[]),
    ('portrait_ornament', 6, 'Skrzydła husarskie', '{ruler}'), ('portrait_set', 18, 'Tarcza Mieszka', '{ruler}'),
    ('portrait_set', 19, 'Kartusz Jana', '{ruler}'), ('ruler', 2, 'Mieszko I', '{ruler}'),
    ('ruler', 3, 'Jan III', '{ruler}')$$, 'katalog: władcy przychodzą z portretem, dekoracje z władcą');
select is(private.castle_ruler_ids(), private.viking_ruler_ids() || array['mieszko', 'jan'],
  'kolejność: wikingowie zachowują swoje id');
select is(cardinality(private.castle_ruler_ids()), (select count(*)::int from public.cosmetic_items where kind = 'ruler'),
  'każdy władca z katalogu ma identyfikator');
insert into public.shop_groups (name, sort_order, active) values ('Test 1351', 1, true);
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, price_gold,
    cooldown_minutes) select id, 1, 'Mieszko', 8, 'ruler', 2, 100, 60 from public.shop_groups where name = 'Test 1351'$$,
  'P0001', 'cosmetic_not_for_sale', 'za złoto go nie ma');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item,
    play_product_id) select id, 1, 'Mieszko', 8, 'ruler', 2, 'ruler_mieszko' from public.shop_groups
    where name = 'Test 1351'$$, 'P0001', 'cosmetic_not_for_sale', 'za pieniądze jeszcze też nie');

-- ---- posiadanie i wybór ----
set local role service_role;
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001351a1', 'mieszko')$$, 'P0001',
  'ruler_locked', 'nieposiadany Mieszko odrzucony');
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001351a1', 'chrobry')$$, 'P0001',
  'bad_ruler', 'nieznany władca odrzucony');
select throws_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001351f1',
    '00000000-0000-0000-0000-0000001351a1', 'portrait_ornament', 5, 'test')$$, 'P0001', 'not_grantable',
  'samej ozdoby Mieszka admin nie nada');
select throws_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001351f1',
    '00000000-0000-0000-0000-0000001351a1', 'portrait_set', 19, 'test')$$, 'P0001', 'not_grantable',
  'samego kartusza Jana też nie');
select lives_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001351f1',
    '00000000-0000-0000-0000-0000001351a1', 'ruler_portrait', 4, 'test')$$, 'admin nadaje Mieszka');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001351a1'),
  array['portrait_ornament:5:ruler', 'portrait_set:18:ruler', 'ruler:2:ruler', 'ruler_portrait:4:admin'], 'z Mieszkiem tarcza i miecze');
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001351a1', 'jan')$$, 'P0001',
  'ruler_locked', 'Mieszko nie daje Jana');
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001351a1', 'jarl')$$, 'P0001',
  'ruler_locked', 'ani wikinga');
select lives_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001351f1',
    '00000000-0000-0000-0000-0000001351a1', 'ruler_portrait', 6, 'test')$$, 'admin nadaje Jana');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001351a1'),
  array['portrait_ornament:5:ruler', 'portrait_ornament:6:ruler', 'portrait_set:18:ruler', 'portrait_set:19:ruler',
    'ruler:2:ruler', 'ruler:3:ruler', 'ruler_portrait:4:admin', 'ruler_portrait:6:admin'], 'z Janem kartusz i skrzydła');
select is(public.ruler_state('00000000-0000-0000-0000-0000001351a1') -> 'vikings', '["mieszko", "jan"]'::jsonb,
  'stan: posiadani władcy ze stylem');
select is(public.ruler_state('00000000-0000-0000-0000-0000001351b1') -> 'vikings', '[]'::jsonb, 'obcy nic nie ma');
select is(public.ruler_choose('00000000-0000-0000-0000-0000001351a1', 'jan'),
  '{"season": null, "ruler": "jan"}'::jsonb, 'wybór Jana bez sezonu');
select lives_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001351a1', 'mieszko')$$,
  'do założenia zamku wybór można zmienić');
reset role;

-- ---- zapis zamku ----
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000001351a1');
select throws_ok($$select pg_temp.found_castle('00000000-0000-0000-0000-0000001351a1', 'jan')$$, 'PT422',
  'ruler_locked', 'nowy zamek z innym władcą odrzucony');
select throws_ok($$select pg_temp.found_castle('00000000-0000-0000-0000-0000001351a1', 'kasztelan')$$, 'PT422',
  'ruler_locked', 'z Kasztelanem zamiast wybranego też');
select lives_ok($$select pg_temp.found_castle('00000000-0000-0000-0000-0000001351a1', 'mieszko')$$,
  'nowy zamek z Mieszkiem');
select lives_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001351a1', 'mieszko')$$, 'kolejny zapis');
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001351a1', 'jarl')$$, 'PT422', 'ruler_locked',
  'zmiana na wikinga w trakcie zamku odrzucona');
select pg_temp.as_player('00000000-0000-0000-0000-0000001351b1');
select throws_ok($$select pg_temp.found_castle('00000000-0000-0000-0000-0000001351b1', 'mieszko')$$, 'PT422',
  'ruler_locked', 'zamek z nieposiadanym Mieszkiem odrzucony');
select throws_ok($$select pg_temp.found_castle('00000000-0000-0000-0000-0000001351b1', 'jan')$$, 'PT422',
  'ruler_locked', 'i z Janem');
select throws_ok($$insert into public.entitlements (player_id, kind, item, source)
    values ('00000000-0000-0000-0000-0000001351b1', 'ruler', 2, 'cash')$$, '42501', null, 'gracz nie dopisze sobie władcy');
select throws_ok($$insert into public.castle_rulers (player_id, ruler)
    values ('00000000-0000-0000-0000-0000001351b1', 'jan')$$, '42501', null, 'ani wyboru');
select is((select count(*)::int from public.castle_rulers), 0, 'obcy nie czyta cudzego wyboru');
select throws_ok($$select private.castle_ruler_ids()$$, '42501', null, 'gracz nie woła funkcji serwera');
reset role;

-- ---- ostrokół ----
select pg_temp.as_server();
insert into public.castle_rulers (player_id, ruler) values ('00000000-0000-0000-0000-0000001351c1', 'jarl');
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000001351a1');
select lives_ok($$insert into ruler_probe values ('00000000-0000-0000-0000-0000001351a1', pg_temp.castle('mieszko', true))$$,
  'Mieszko stawia ostrokół');
select pg_temp.as_player('00000000-0000-0000-0000-0000001351c1');
select throws_ok($$insert into ruler_probe values ('00000000-0000-0000-0000-0000001351c1', pg_temp.castle('jarl', true))$$,
  'PT422', 'viking_palisade', 'wiking dalej nie');
reset role;
select pg_temp.as_server();
update public.castle_rulers set ruler = 'jan' where player_id = '00000000-0000-0000-0000-0000001351c1';
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000001351c1');
select lives_ok($$insert into ruler_probe values ('00000000-0000-0000-0000-0000001351c1', pg_temp.castle('jan', true))$$,
  'Jan stawia ostrokół');
reset role;
select pg_temp.as_server();

-- ---- atak ----
select is(private.season_ruler_of('00000000-0000-0000-0000-0000001351a1'), null, 'do ataku bez perku, jak Kasztelan');
select lives_ok($$insert into public.attacks (attacker_id, bot_idx, battle_seed)
    values ('00000000-0000-0000-0000-0000001351a1', 0, 1)$$, 'atak z zamku Mieszka się zapisuje');
delete from public.attacks where attacker_id = '00000000-0000-0000-0000-0000001351a1';

-- ---- cofnięcie ----
set local role service_role;
select throws_ok($$select public.ruler_choose('00000000-0000-0000-0000-0000001351a1', 'jan')$$, 'P0001',
  'castle_running', 'w trakcie zamku władcy się nie zmienia');
reset role;
select public.cosmetics_revoke('00000000-0000-0000-0000-0000001351f1', '00000000-0000-0000-0000-0000001351a1',
  'ruler_portrait', 6, 'test');
select is(pg_temp.chosen('00000000-0000-0000-0000-0000001351a1'), 'mieszko', 'cofnięcie Jana nie rusza Mieszka');
select public.cosmetics_revoke('00000000-0000-0000-0000-0000001351f1', '00000000-0000-0000-0000-0000001351a1',
  'ruler_portrait', 4, 'test');
select is(pg_temp.chosen('00000000-0000-0000-0000-0000001351a1'), 'kasztelan', 'cofnięty w trakcie zamku: Kasztelan');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001351a1'), '{}'::text[], 'dekoracje znikają z władcą');
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000001351a1');
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001351a1', 'mieszko')$$, 'PT422', 'ruler_locked',
  'po cofnięciu zapis z Mieszkiem odrzucony');
select lives_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001351a1', 'kasztelan')$$, 'zamek zostaje z Kasztelanem');
reset role;
select pg_temp.as_server();

-- ---- usunięcie konta ----
select lives_ok($$delete from auth.users where id = '00000000-0000-0000-0000-0000001351a1'$$, 'konto się kasuje');
select is((select count(*)::int from public.castle_rulers where player_id = '00000000-0000-0000-0000-0000001351a1'), 0,
  'wybór kasuje się z kontem');

select * from finish();
rollback;
