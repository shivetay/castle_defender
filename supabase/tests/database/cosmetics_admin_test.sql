-- Testy kosmetyki w panelu admina (#1068, migracja `*_cosmetics_admin.sql`), uruchamiane przez `supabase test db`
-- (pgTAP).
-- Kryteria: funkcje `cosmetics_*` woła tylko service_role (Edge Function admin_cosmetics), gracz, admin z JWT i anon
-- nie. Katalog z liczbą graczy. Przyznanie tylko elementu z `admin` w sposobie zdobycia (`not_grantable`), jeszcze
-- nieposiadanego z żadnego źródła (`already_owned`), źródło `admin`, wpis w logu z przyciętym powodem. Cofnięcie tylko
-- odblokowania od admina (`not_revocable`, brak: `not_owned`), wpis w logu. Powód 1..120 znaków bez znaków
-- sterujących (`bad_reason`), brak gracza `player_not_found`; nieudana akcja nie pisze logu. Log: od najnowszego,
-- najwyżej 50 wpisów; czyta tylko admin, gracz nie widzi wierszy, anon nic, pisze tylko serwer (bez zmian i kasowania).
-- Wpisy logu kasują się z kontem gracza.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(48);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000001068f1'),  -- admin
  ('00000000-0000-0000-0000-0000001068a1'),  -- gracz A
  ('00000000-0000-0000-0000-0000001068b1');  -- gracz B
update public.players set nickname = 'Bolko' where id = '00000000-0000-0000-0000-0000001068a1';
update public.players set nickname = 'Mieszko' where id = '00000000-0000-0000-0000-0000001068b1';

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001068f1", "role": "authenticated",
    "app_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;
-- odblokowania gracza jako 'rodzaj:id:źródło'
create function pg_temp.owned(p_id uuid) returns text[] language sql as $$
  select coalesce(array_agg(e.kind || ':' || e.item || ':' || e.source order by e.kind, e.item), '{}')
  from public.entitlements e where e.player_id = p_id
$$;

-- ---- uprawnienia do funkcji ----
select ok(not has_function_privilege('authenticated', 'public.cosmetics_catalog()', 'execute')
  and not has_function_privilege('authenticated', 'public.cosmetics_player(uuid)', 'execute')
  and not has_function_privilege('authenticated', 'public.cosmetics_grant(uuid, uuid, text, integer, text)', 'execute')
  and not has_function_privilege('authenticated', 'public.cosmetics_revoke(uuid, uuid, text, integer, text)', 'execute')
  and not has_function_privilege('authenticated', 'public.cosmetics_audit()', 'execute'),
  'authenticated (gracz i admin z JWT) nie wykona cosmetics_*');
select ok(not has_function_privilege('anon', 'public.cosmetics_catalog()', 'execute')
  and not has_function_privilege('anon', 'public.cosmetics_player(uuid)', 'execute')
  and not has_function_privilege('anon', 'public.cosmetics_grant(uuid, uuid, text, integer, text)', 'execute')
  and not has_function_privilege('anon', 'public.cosmetics_revoke(uuid, uuid, text, integer, text)', 'execute')
  and not has_function_privilege('anon', 'public.cosmetics_audit()', 'execute'),
  'anon nie wykona cosmetics_*');
select ok(has_function_privilege('service_role', 'public.cosmetics_catalog()', 'execute')
  and has_function_privilege('service_role', 'public.cosmetics_player(uuid)', 'execute')
  and has_function_privilege('service_role', 'public.cosmetics_grant(uuid, uuid, text, integer, text)', 'execute')
  and has_function_privilege('service_role', 'public.cosmetics_revoke(uuid, uuid, text, integer, text)', 'execute')
  and has_function_privilege('service_role', 'public.cosmetics_audit()', 'execute'),
  'service_role wykona cosmetics_*');
set local role authenticated;
select pg_temp.as_admin();
select throws_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001068f1',
    '00000000-0000-0000-0000-0000001068a1', 'portrait_ornament', 0, 'x')$$, '42501', null,
  'admin z JWT nie przyzna wprost przez RPC (tylko przez Edge Function)');
reset role;

-- ---- katalog przed przyznaniem ----
select pg_temp.as_server();
set local role service_role;
select is(jsonb_array_length(public.cosmetics_catalog()), (select count(*)::integer from public.cosmetic_items),
  'katalog: wszystkie elementy (bez stałej liczby: sklep #1069 dopisuje zestawy)');
select is(public.cosmetics_catalog() -> 0 ->> 'name_pl', 'Afganistan',
  'katalog po kategorii i podkategorii: najpierw Flagi zamku, Państwa');
select ok(public.cosmetics_catalog() @> '[{"kind": "portrait_ornament", "item": 0, "category": "Ozdoby pod portretem",
    "subcategory": "Rogi", "name_pl": "Skrzyżowane rogi", "name_en": "Crossed horns", "obtained": ["shop", "admin"],
    "on_sale": false, "owners": 0}]'::jsonb, 'element katalogu: kategoria, podkategoria, nazwy, sposób zdobycia, liczba graczy');
select ok((select bool_and((e ->> 'owners')::integer = 0) from jsonb_array_elements(public.cosmetics_catalog()) e),
  'nikt jeszcze nic nie ma');

-- ---- karta gracza ----
select is(public.cosmetics_player('00000000-0000-0000-0000-0000001068a1'),
  '{"id": "00000000-0000-0000-0000-0000001068a1", "nickname": "Bolko", "entitlements": []}'::jsonb,
  'karta gracza bez odblokowań');
select throws_ok($$select public.cosmetics_player('00000000-0000-0000-0000-0000001068e9')$$, 'P0001',
  'player_not_found', 'karta: brak gracza');

-- ---- przyznanie ----
select is(public.cosmetics_grant('00000000-0000-0000-0000-0000001068f1', '00000000-0000-0000-0000-0000001068a1',
    'portrait_ornament', 0, '  Nagroda za konkurs  ') -> 'entitlements' -> 0 ->> 'source', 'admin',
  'przyznane rogi, źródło admin, zwraca kartę gracza');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001068a1'), '{portrait_ornament:0:admin}'::text[],
  'odblokowanie zapisane');
select is((select actor::text || ':' || player_id::text || ':' || kind || ':' || item || ':' || action || ':' || reason
    from public.entitlement_audit),
  '00000000-0000-0000-0000-0000001068f1:00000000-0000-0000-0000-0000001068a1:portrait_ornament:0:grant:Nagroda za konkurs',
  'log: admin, gracz, element, grant, powód przycięty');
select throws_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001068f1',
    '00000000-0000-0000-0000-0000001068a1', 'portrait_ornament', 0, 'Drugi raz')$$, 'P0001', 'already_owned',
  'drugie przyznanie tego samego');

-- element tylko ze sklepu (tymczasowy wiersz katalogu)
reset role;
insert into public.cosmetic_items (kind, item, category, subcategory, name_pl, name_en, obtained)
values ('portrait_ornament', 200, 'Ozdoby pod portretem', 'Rogi', 'Test', 'Test', '{shop}');
set local role service_role;
select throws_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001068f1',
    '00000000-0000-0000-0000-0000001068a1', 'portrait_ornament', 200, 'Sklep')$$, 'P0001', 'not_grantable',
  'element bez admin w sposobie zdobycia');
select throws_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001068f1',
    '00000000-0000-0000-0000-0000001068a1', 'portrait_set', 200, 'Brak')$$, 'P0001', 'not_grantable',
  'element spoza katalogu');
select throws_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001068f1',
    '00000000-0000-0000-0000-0000001068a1', 'banner', 0, 'Brak')$$, 'P0001', 'not_grantable',
  'nieznany rodzaj');
select throws_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001068f1',
    '00000000-0000-0000-0000-0000001068a1', 'portrait_set', 70000, 'Brak')$$, 'P0001', 'not_grantable',
  'id poza zakresem smallint');
select throws_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001068f1',
    '00000000-0000-0000-0000-0000001068e9', 'portrait_set', 1, 'Brak')$$, 'P0001', 'player_not_found',
  'przyznanie: brak gracza');

-- ---- powód ----
select throws_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001068f1',
    '00000000-0000-0000-0000-0000001068a1', 'portrait_set', 1, '   ')$$, 'P0001', 'bad_reason', 'pusty powód');
select throws_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001068f1',
    '00000000-0000-0000-0000-0000001068a1', 'portrait_set', 1, null)$$, 'P0001', 'bad_reason', 'brak powodu');
select throws_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001068f1',
    '00000000-0000-0000-0000-0000001068a1', 'portrait_set', 1, repeat('x', 121))$$, 'P0001', 'bad_reason',
  'powód 121 znaków');
select throws_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001068f1',
    '00000000-0000-0000-0000-0000001068a1', 'portrait_set', 1, E'Zestaw\tza konkurs')$$, 'P0001', 'bad_reason',
  'powód ze znakiem sterującym');
select throws_ok($$select public.cosmetics_revoke('00000000-0000-0000-0000-0000001068f1',
    '00000000-0000-0000-0000-0000001068a1', 'portrait_ornament', 0, '')$$, 'P0001', 'bad_reason',
  'cofnięcie: pusty powód');
select lives_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001068f1',
    '00000000-0000-0000-0000-0000001068a1', 'portrait_set', 1, repeat('ż', 120))$$, 'powód 120 znaków przechodzi');

-- ---- zestaw z ligi ----
reset role;
insert into public.entitlements (player_id, kind, item, source)
values ('00000000-0000-0000-0000-0000001068a1', 'portrait_set', 5, 'league');
set local role service_role;
select throws_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001068f1',
    '00000000-0000-0000-0000-0000001068a1', 'portrait_set', 5, 'Liga')$$, 'P0001', 'already_owned',
  'zestaw z ligi: przyznanie to already_owned');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001068a1') @> '{portrait_set:5:league}'::text[], true,
  'zestaw z ligi zostaje ze źródłem league');

-- ---- cofnięcie ----
select throws_ok($$select public.cosmetics_revoke('00000000-0000-0000-0000-0000001068f1',
    '00000000-0000-0000-0000-0000001068a1', 'portrait_set', 5, 'Pomyłka')$$, 'P0001', 'not_revocable',
  'odblokowania z ligi admin nie cofnie');
select throws_ok($$select public.cosmetics_revoke('00000000-0000-0000-0000-0000001068f1',
    '00000000-0000-0000-0000-0000001068a1', 'portrait_ornament', 1, 'Pomyłka')$$, 'P0001', 'not_owned',
  'cofnięcie nieposiadanego');
select throws_ok($$select public.cosmetics_revoke('00000000-0000-0000-0000-0000001068f1',
    '00000000-0000-0000-0000-0000001068e9', 'portrait_ornament', 0, 'Pomyłka')$$, 'P0001', 'player_not_found',
  'cofnięcie: brak gracza');
select is(public.cosmetics_revoke('00000000-0000-0000-0000-0000001068f1', '00000000-0000-0000-0000-0000001068a1',
    'portrait_ornament', 0, 'Pomyłka') -> 'entitlements' @> '[{"kind": "portrait_ornament"}]'::jsonb, false,
  'cofnięte rogi znikają z karty');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001068a1'),
  '{portrait_set:1:admin,portrait_set:5:league}'::text[], 'zostały zestaw od admina i zestaw z ligi');
select is((select action || ':' || kind || ':' || item || ':' || reason from public.entitlement_audit
    where action = 'revoke'), 'revoke:portrait_ornament:0:Pomyłka', 'log: cofnięcie z powodem');

-- ---- katalog z liczbą graczy ----
select ok(public.cosmetics_grant('00000000-0000-0000-0000-0000001068f1', '00000000-0000-0000-0000-0000001068b1',
    'portrait_set', 1, 'Konkurs') -> 'nickname' = '"Mieszko"'::jsonb, 'przyznanie graczowi B zwraca jego kartę');
select is((select array_agg((e ->> 'kind') || ':' || (e ->> 'item') || ':' || (e ->> 'owners')
      order by e ->> 'kind', (e ->> 'item')::integer)
    from jsonb_array_elements(public.cosmetics_catalog()) e where (e ->> 'owners')::integer > 0),
  '{portrait_set:1:2,portrait_set:5:1}'::text[], 'liczba graczy: zestaw Kamiennej 2, Cesarskiej 1, cofnięte rogi 0');

-- ---- log w panelu ----
select is((select count(*)::int from public.entitlement_audit), 4, 'nieudane akcje nie piszą logu');
select is((select array_agg((e ->> 'action') || ':' || (e ->> 'nickname') || ':' || (e ->> 'kind') || ':'
      || (e ->> 'item') order by o)
    from jsonb_array_elements(public.cosmetics_audit()) with ordinality as a(e, o)),
  '{grant:Mieszko:portrait_set:1,revoke:Bolko:portrait_ornament:0,grant:Bolko:portrait_set:1,grant:Bolko:portrait_ornament:0}'::text[],
  'log od najnowszego, z nickiem gracza');
select is(public.cosmetics_audit() -> 0 ->> 'actor', '00000000-0000-0000-0000-0000001068f1', 'log: id admina');

-- ---- RLS logu ----
select throws_ok($$update public.entitlement_audit set reason = 'X'$$, '42501', null, 'serwer nie zmieni logu');
select throws_ok($$delete from public.entitlement_audit$$, '42501', null, 'serwer nie skasuje logu');
reset role;
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000001068a1');
select is((select count(*)::int from public.entitlement_audit), 0, 'gracz nie widzi logu (także o sobie)');
select throws_ok($$insert into public.entitlement_audit (player_id, kind, item, action, reason)
    values ('00000000-0000-0000-0000-0000001068a1', 'portrait_set', 2, 'grant', 'Sam')$$, '42501', null,
  'gracz nie dopisze wpisu');
select pg_temp.as_admin();
select is((select count(*)::int from public.entitlement_audit), 4, 'admin czyta cały log');
select throws_ok($$insert into public.entitlement_audit (player_id, kind, item, action, reason)
    values ('00000000-0000-0000-0000-0000001068a1', 'portrait_set', 2, 'grant', 'Sam')$$, '42501', null,
  'admin nie dopisze wpisu wprost');
select throws_ok($$delete from public.entitlement_audit$$, '42501', null, 'admin nie skasuje logu');
reset role;
set local role anon;
select throws_ok($$select * from public.entitlement_audit$$, '42501', null, 'anon nie czyta logu');

-- ---- limit 50 ----
reset role;
insert into public.entitlement_audit (actor, player_id, kind, item, action, reason)
select null, '00000000-0000-0000-0000-0000001068b1', 'portrait_set', 2, 'grant', 'Wpis ' || g
from generate_series(1, 55) g;
set local role service_role;
select is(jsonb_array_length(public.cosmetics_audit()), 50, 'log w panelu: 50 najnowszych');

-- ---- usunięcie konta ----
reset role;
delete from auth.users where id = '00000000-0000-0000-0000-0000001068a1';
select ok(not exists (select 1 from public.entitlement_audit where player_id = '00000000-0000-0000-0000-0000001068a1')
  and exists (select 1 from public.entitlement_audit where player_id = '00000000-0000-0000-0000-0000001068b1'),
  'wpisy logu kasują się z kontem gracza, cudze zostają');

select * from finish();
rollback;
