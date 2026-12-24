-- Testy portretów Mieszka I i Jana III (#1352, ADR 0238, migracja `*_ruler_portraits.sql`), `supabase test db` (pgTAP).
-- Kryteria: portret daje władcę i dekoracje, a cofnięcie ostatniego je zabiera; wybiera się tylko posiadany portret,
-- po jednym na władcę; drugi portret widać w pokazie; gracz nic nie zapisze sam; wszystko znika z kontem.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(31);

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.pick(p_id uuid, p_portrait integer) returns jsonb language sql as $$
  select public.showcase_pick(p_id, 'ruler_portrait', p_portrait => p_portrait)
$$;
grant execute on function pg_temp.pick(uuid, integer) to service_role;
create function pg_temp.owned(p_id uuid) returns text[] language sql as $$
  select coalesce(array_agg(e.kind || ':' || e.item || ':' || e.source order by e.kind, e.item), '{}')
  from public.entitlements e where e.player_id = p_id
$$;

select set_config('request.jwt.claims', '', true);
-- A Mieszko w hełmie (później też inne), B nic, D Jan w wieńcu, E nie istnieje
insert into auth.users (id) values ('00000000-0000-0000-0000-0000001352a1'), ('00000000-0000-0000-0000-0000001352b1'), ('00000000-0000-0000-0000-0000001352d1');
select public.cosmetics_grant(null, '00000000-0000-0000-0000-0000001352a1', 'ruler_portrait', 4, 'test');
select public.cosmetics_grant(null, '00000000-0000-0000-0000-0000001352d1', 'ruler_portrait', 7, 'test');

-- ---- władca idzie za portretem ----
select is(pg_temp.owned('00000000-0000-0000-0000-0000001352a1'), array['portrait_ornament:5:ruler', 'portrait_set:18:ruler', 'ruler:2:ruler',
  'ruler_portrait:4:admin'], 'portret daje władcę i dekoracje');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001352d1'), array['portrait_ornament:6:ruler', 'portrait_set:19:ruler', 'ruler:3:ruler',
  'ruler_portrait:7:admin'], 'drugi portret Jana też');
select throws_ok($$select public.cosmetics_grant(null, '00000000-0000-0000-0000-0000001352b1', 'ruler', 2, 'test')$$, 'P0001', 'not_grantable', 'władcy bez portretu admin nie nada');
-- ---- wybór ----
set local role service_role;
select ok(not (private.player_showcase('00000000-0000-0000-0000-0000001352a1') ? 'ruler_portraits'), 'pierwszy portret: bez klucza');
select is(private.player_showcase('00000000-0000-0000-0000-0000001352d1') -> 'ruler_portraits', '[7]'::jsonb, 'jedyny drugi portret widać bez wyboru');
select throws_ok($$select pg_temp.pick('00000000-0000-0000-0000-0000001352a1', 5)$$, 'P0001', 'reward_not_owned', 'kto ma tylko pierwszy portret, drugiego nie wybierze');
select throws_ok($$select pg_temp.pick('00000000-0000-0000-0000-0000001352b1', 4)$$, 'P0001', 'reward_not_owned', 'gracz bez władców nie wybierze');
select throws_ok($$select pg_temp.pick('00000000-0000-0000-0000-0000001352a1', 3)$$, 'P0001', 'bad_pick', 'wiking nie ma portretów');
select throws_ok($$select pg_temp.pick('00000000-0000-0000-0000-0000001352a1', 8)$$, 'P0001', 'bad_pick', 'ósmego nie ma');
select throws_ok($$select pg_temp.pick('00000000-0000-0000-0000-0000001352a1', null)$$, 'P0001', 'bad_pick', 'wybór musi mieć numer');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000001352a1', 'ruler_portrait', p_hidden => true, p_portrait => 4)$$, 'P0001', 'bad_pick', 'bez hidden');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000001352a1', 'portrait', p_set => 18, p_portrait => 4)$$, 'P0001', 'bad_pick', 'portret tylko w swoim miejscu');
select throws_ok($$select pg_temp.pick('00000000-0000-0000-0000-0000001352e1', 4)$$, 'P0001', 'player_not_found', 'nieznany gracz');
reset role;
select public.cosmetics_grant(null, '00000000-0000-0000-0000-0000001352a1', 'ruler_portrait', 5, 'test');
select public.cosmetics_grant(null, '00000000-0000-0000-0000-0000001352a1', 'ruler_portrait', 7, 'test');
set local role service_role;
select is(public.showcase_state('00000000-0000-0000-0000-0000001352a1') -> 'ruler_portraits', '[4, 5, 7]'::jsonb, 'kolekcja portretów w stanie');
select is(private.player_showcase('00000000-0000-0000-0000-0000001352a1') -> 'ruler_portraits', '[7]'::jsonb, 'z oboma Mieszka bez wyboru: pierwszy');
select is(pg_temp.pick('00000000-0000-0000-0000-0000001352a1', 5) -> 'showcase' -> 'ruler_portraits', '[5, 7]'::jsonb, 'wybrany drugi Mieszko');
select is(pg_temp.pick('00000000-0000-0000-0000-0000001352a1', 7) -> 'showcase' -> 'ruler_portraits', '[5, 7]'::jsonb, 'wybór Jana nie rusza Mieszka');
select is((select ruler_portraits from public.player_showcase_picks where player_id = '00000000-0000-0000-0000-0000001352a1'), array[5, 7]::smallint[],
  'po jednym wyborze na władcę');
select is(pg_temp.pick('00000000-0000-0000-0000-0000001352a1', 4) -> 'showcase' -> 'ruler_portraits', '[7]'::jsonb, 'powrót do pierwszego zastępuje drugi');
select is(pg_temp.pick('00000000-0000-0000-0000-0000001352a1', 5) -> 'showcase' -> 'ruler_portraits', '[5, 7]'::jsonb, 'i znowu drugi');
-- ---- uprawnienia ----
select set_config('test.expect', private.player_showcase('00000000-0000-0000-0000-0000001352a1')::text, true);
reset role;
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000001352a1');
select is(public.my_showcase(), current_setting('test.expect')::jsonb, 'my_showcase daje to samo co private.player_showcase');
select throws_ok($$update public.player_showcase_picks set ruler_portraits = array[4]::smallint[]$$, '42501', null, 'gracz nie zmieni wyboru sam');
select throws_ok($$insert into public.entitlements (player_id, kind, item, source)
    values ('00000000-0000-0000-0000-0000001352a1', 'ruler_portrait', 6, 'cash')$$, '42501', null, 'ani nie dopisze sobie portretu');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000001352a1', 'ruler_portrait', p_portrait => 4)$$, '42501', null, 'gracz nie woła showcase_pick');
select pg_temp.as_player('00000000-0000-0000-0000-0000001352b1');
select is((select count(*)::int from public.player_showcase_picks), 0, 'obcy nie czyta cudzego wyboru');
reset role;
set local role anon;
select throws_ok($$select ruler_portraits from public.player_showcase_picks$$, '42501', null, 'anon nie czyta wyborów');
reset role;
select set_config('request.jwt.claims', '', true);
select throws_ok($$update public.player_showcase_picks set ruler_portraits = array[3]::smallint[]$$, '23514', null,
  'kolumna tylko z numerami portretów');
-- ---- cofnięcie ----
select public.cosmetics_revoke(null, '00000000-0000-0000-0000-0000001352a1', 'ruler_portrait', 5, 'test');
select is(private.player_showcase('00000000-0000-0000-0000-0000001352a1') -> 'ruler_portraits', '[7]'::jsonb, 'po cofnięciu drugiego widać pierwszy');
select ok(exists (select 1 from public.entitlements where player_id = '00000000-0000-0000-0000-0000001352a1' and kind = 'ruler' and item = 2),
  'władca zostaje, póki jest drugi portret');
select public.cosmetics_revoke(null, '00000000-0000-0000-0000-0000001352a1', 'ruler_portrait', 4, 'test');
select is(pg_temp.owned('00000000-0000-0000-0000-0000001352a1'), array['portrait_ornament:6:ruler', 'portrait_set:19:ruler', 'ruler:3:ruler',
  'ruler_portrait:7:admin'], 'z ostatnim portretem znika władca i jego dekoracje, Jan zostaje');
-- ---- usunięcie konta ----
delete from auth.users where id = '00000000-0000-0000-0000-0000001352a1';
select ok(not exists (select 1 from public.entitlements where player_id = '00000000-0000-0000-0000-0000001352a1')
  and not exists (select 1 from public.player_showcase_picks where player_id = '00000000-0000-0000-0000-0000001352a1'), 'portrety i wybór kasują się z kontem');

select * from finish();
rollback;
