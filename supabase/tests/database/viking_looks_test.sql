-- Testy dekoracji wikingów (#1212, migracja `*_viking_looks.sql`, ADR 0192), `supabase test db` (pgTAP).
-- Kryteria: zestaw i ozdoba przychodzą razem z władcą i znikają razem z nim; osobno nie da się ich nadać, cofnąć
-- ani wystawić; inne dekoracje gracza zostają; obcy ich nie czyta, gracz ich sobie nie dopisze; kasują się z kontem.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(26);

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.owned(p_id uuid) returns text[] language sql security definer as $$
  select coalesce(array_agg(e.kind || ':' || e.item || ':' || e.source order by e.kind, e.item), '{}')
  from public.entitlements e where e.player_id = p_id
$$;

select set_config('request.jwt.claims', '', true);
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000001212a1'), ('00000000-0000-0000-0000-0000001212b1'),
  ('00000000-0000-0000-0000-0000001212f1');

-- ---- katalog ----
select results_eq($$select kind, item::int, name_pl, name_en, obtained from public.cosmetic_items
    where subcategory = 'Wikingowie' and kind <> 'ruler' and not on_sale order by kind, item$$,
  $$values ('portrait_ornament', 3, 'Skrzyżowane topory', 'Crossed axes', '{ruler}'::text[]),
    ('portrait_ornament', 4, 'Skrzyżowane włócznie', 'Crossed spears', '{ruler}'),
    ('portrait_set', 16, 'Okrągła tarcza Jarla', 'Jarl''s round shield', '{ruler}'),
    ('portrait_set', 17, 'Okrągła tarcza Konunga', 'Konung''s round shield', '{ruler}')$$,
  'katalog: dekoracje władców nie są na sprzedaż (sprzedawane: paid_decorations_test)');
insert into public.shop_groups (name, sort_order, active) values ('Test 1212', 1, true);
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, price_gold,
    cooldown_minutes) select id, 1, 'Tarcza', 8, 'portrait_set', 16, 100, 60 from public.shop_groups where name = 'Test 1212'$$,
  'P0001', 'cosmetic_not_for_sale', 'zestawu wikinga nie da się wystawić za złoto');
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, cosmetic_kind, cosmetic_item, price_gold,
    cooldown_minutes) select id, 1, 'Topory', 8, 'portrait_ornament', 3, 100, 60 from public.shop_groups where name = 'Test 1212'$$,
  'P0001', 'cosmetic_not_for_sale', 'ozdoby wikinga też nie');

-- ---- nadanie ----
set local role service_role;
select throws_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001212f1',
    '00000000-0000-0000-0000-0000001212a1', 'portrait_set', 16, 'test')$$, 'P0001', 'not_grantable',
  'samego zestawu admin nie nada');
select throws_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001212f1',
    '00000000-0000-0000-0000-0000001212a1', 'portrait_ornament', 4, 'test')$$, 'P0001', 'not_grantable',
  'samej ozdoby też nie');
select lives_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001212f1',
    '00000000-0000-0000-0000-0000001212a1', 'portrait_ornament', 0, 'test')$$, 'zwykła ozdoba jak dotąd');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001212a1'), array['portrait_ornament:0:admin'],
  'zwykła ozdoba nie daje dekoracji wikinga');
select lives_ok($$select public.cosmetics_grant('00000000-0000-0000-0000-0000001212f1',
    '00000000-0000-0000-0000-0000001212a1', 'ruler', 0, 'test')$$, 'admin nadaje Jarla');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001212a1'),
  array['portrait_ornament:0:admin', 'portrait_ornament:3:ruler', 'portrait_set:16:ruler', 'ruler:0:admin'],
  'Jarl daje tarczę i topory');
select lives_ok($$insert into public.entitlements (player_id, kind, item, source)
    values ('00000000-0000-0000-0000-0000001212a1', 'ruler', 1, 'cash')$$, 'Konung z innego źródła');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001212a1'),
  array['portrait_ornament:0:admin', 'portrait_ornament:3:ruler', 'portrait_ornament:4:ruler', 'portrait_set:16:ruler',
    'portrait_set:17:ruler', 'ruler:0:admin', 'ruler:1:cash'], 'Konung daje tarczę i włócznie');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001212b1'), '{}'::text[], 'inny gracz nic nie dostaje');
select is(public.showcase_state('00000000-0000-0000-0000-0000001212a1') -> 'portrait_sets', '[16, 17]'::jsonb,
  'Skarbiec: zestawy wikingów');
select is(public.showcase_state('00000000-0000-0000-0000-0000001212a1') -> 'portrait_ornaments', '[0, 3, 4]'::jsonb,
  'Skarbiec: ozdoby wikingów');
select is((select count(*)::int from public.entitlement_audit where player_id = '00000000-0000-0000-0000-0000001212a1'), 2,
  'w logu admina tylko to, co nadał admin');

-- ---- cofnięcie ----
select throws_ok($$select public.cosmetics_revoke('00000000-0000-0000-0000-0000001212f1',
    '00000000-0000-0000-0000-0000001212a1', 'portrait_set', 16, 'test')$$, 'P0001', 'not_revocable',
  'samego zestawu nie da się cofnąć');
select public.showcase_pick('00000000-0000-0000-0000-0000001212a1', 'portrait', p_set => 16);
select is(private.player_showcase('00000000-0000-0000-0000-0000001212a1') -> 'portrait_set', '16'::jsonb,
  'założony zestaw widzą inni');
select lives_ok($$select public.cosmetics_revoke('00000000-0000-0000-0000-0000001212f1',
    '00000000-0000-0000-0000-0000001212a1', 'ruler', 0, 'test')$$, 'admin cofa Jarla');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001212a1'),
  array['portrait_ornament:0:admin', 'portrait_ornament:4:ruler', 'portrait_set:17:ruler', 'ruler:1:cash'],
  'z Jarlem znikają jego dekoracje, reszta zostaje');
select isnt(private.player_showcase('00000000-0000-0000-0000-0000001212a1') -> 'portrait_set', '16'::jsonb,
  'cofnięty zestaw znika z wystawy');
reset role;

-- ---- RLS ----
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000001212a1');
select is((select count(*)::int from public.entitlements), 4, 'właściciel czyta swoje');
select pg_temp.as_player('00000000-0000-0000-0000-0000001212b1');
select is((select count(*)::int from public.entitlements), 0, 'obcy nie czyta cudzych');
select throws_ok($$insert into public.entitlements (player_id, kind, item, source)
    values ('00000000-0000-0000-0000-0000001212b1', 'portrait_set', 16, 'ruler')$$, '42501', null,
  'gracz nie dopisze sobie dekoracji');
select throws_ok($$select * from private.ruler_looks(0)$$, '42501', null, 'gracz nie woła funkcji serwera');
reset role;
select set_config('request.jwt.claims', '', true);

-- ---- usunięcie konta ----
select lives_ok($$delete from auth.users where id = '00000000-0000-0000-0000-0000001212a1'$$, 'konto się kasuje');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001212a1'), '{}'::text[], 'dekoracje kasują się z kontem');

select * from finish();
rollback;
