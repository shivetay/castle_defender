-- Testy drugiego wyglądu Mieszka I i Jana III (#1352, ADR 0238, migracja `*_portrait_variants.sql`), `supabase test db`
-- (pgTAP). Kryteria: wybiera tylko posiadacz Mieszka albo Jana, tylko 0 albo 1; drugi wygląd widać w pokazie, pierwszy
-- nie dodaje klucza; inne wybory zostają; gracz nie zapisze wyboru sam i nie czyta cudzego; wybór znika z kontem.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(25);

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.pick(p_id uuid, p_variant integer) returns jsonb language sql as $$
  select public.showcase_pick(p_id, 'variant', p_variant => p_variant)
$$;
grant execute on function pg_temp.pick(uuid, integer) to service_role;

select set_config('request.jwt.claims', '', true);
-- A Mieszko, B nic, C Jarl, D Jan
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000001352a1'), ('00000000-0000-0000-0000-0000001352b1'),
  ('00000000-0000-0000-0000-0000001352c1'), ('00000000-0000-0000-0000-0000001352d1');
select public.cosmetics_grant(null, '00000000-0000-0000-0000-0000001352a1', 'ruler', 2, 'test');
select public.cosmetics_grant(null, '00000000-0000-0000-0000-0000001352c1', 'ruler', 0, 'test');
select public.cosmetics_grant(null, '00000000-0000-0000-0000-0000001352d1', 'ruler', 3, 'test');

-- ---- wybór ----
set local role service_role;
select ok(not (private.player_showcase('00000000-0000-0000-0000-0000001352a1') ? 'portrait_variant'),
  'bez wyboru pierwszy wygląd: bez klucza');
select throws_ok($$select pg_temp.pick('00000000-0000-0000-0000-0000001352b1', 1)$$, 'P0001', 'reward_not_owned',
  'gracz bez tych władców nie wybierze');
select throws_ok($$select pg_temp.pick('00000000-0000-0000-0000-0000001352c1', 1)$$, 'P0001', 'reward_not_owned',
  'wiking nie ma drugiego wyglądu');
select throws_ok($$select pg_temp.pick('00000000-0000-0000-0000-0000001352a1', 2)$$, 'P0001', 'bad_pick',
  'trzeciego wyglądu nie ma');
select throws_ok($$select pg_temp.pick('00000000-0000-0000-0000-0000001352a1', -1)$$, 'P0001', 'bad_pick', 'ani ujemnego');
select throws_ok($$select pg_temp.pick('00000000-0000-0000-0000-0000001352a1', null)$$, 'P0001', 'bad_pick',
  'wybór musi mieć numer');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000001352a1', 'variant', p_hidden => true,
    p_variant => 1)$$, 'P0001', 'bad_pick', 'bez hidden');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000001352a1', 'portrait', p_set => 18,
    p_variant => 1)$$, 'P0001', 'bad_pick', 'wygląd tylko w miejscu variant');
select throws_ok($$select pg_temp.pick('00000000-0000-0000-0000-0000001352e1', 1)$$, 'P0001', 'player_not_found',
  'nieznany gracz');
select is(public.showcase_pick('00000000-0000-0000-0000-0000001352a1', 'portrait', p_set => 18)
    -> 'showcase' -> 'portrait_set', '18'::jsonb, 'tarcza Mieszka wybrana');
select is(pg_temp.pick('00000000-0000-0000-0000-0000001352a1', 1) -> 'showcase',
  '{"portrait_set": 18, "portrait_variant": 1}'::jsonb, 'drugi wygląd w pokazie, tarcza zostaje');
select is(public.showcase_state('00000000-0000-0000-0000-0000001352a1') -> 'picks' -> 'portrait_variant', '1'::jsonb,
  'i w stanie Skarbca');
select is(public.showcase_pick('00000000-0000-0000-0000-0000001352a1', 'ornament', p_ornament => 5) -> 'showcase',
  '{"portrait_set": 18, "portrait_ornament": 5, "portrait_variant": 1}'::jsonb, 'wybór ozdoby nie rusza wyglądu');
select is(pg_temp.pick('00000000-0000-0000-0000-0000001352d1', 1) -> 'showcase' -> 'portrait_variant', '1'::jsonb,
  'Jan też ma drugi wygląd');
select ok(not ((pg_temp.pick('00000000-0000-0000-0000-0000001352d1', 0) -> 'showcase') ? 'portrait_variant'),
  'powrót do pierwszego: bez klucza');
select ok(not ((public.showcase_state('00000000-0000-0000-0000-0000001352d1') -> 'picks') ? 'portrait_variant'),
  'także w stanie');

-- ---- uprawnienia ----
select set_config('test.expect', private.player_showcase('00000000-0000-0000-0000-0000001352a1')::text, true);
reset role;
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000001352a1');
select is(public.my_showcase(), current_setting('test.expect')::jsonb, 'my_showcase daje to samo co private.player_showcase');
select throws_ok($$update public.player_showcase_picks set portrait_variant = 0$$, '42501', null,
  'gracz nie zmieni wyboru sam');
select throws_ok($$insert into public.player_showcase_picks (player_id, portrait_variant)
    values ('00000000-0000-0000-0000-0000001352a1', 1)$$, '42501', null, 'ani go nie wstawi');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000001352a1', 'variant', p_variant => 1)$$,
  '42501', null, 'gracz nie woła showcase_pick');
select pg_temp.as_player('00000000-0000-0000-0000-0000001352b1');
select is((select count(*)::int from public.player_showcase_picks), 0, 'obcy nie czyta cudzego wyboru');
reset role;
set local role anon;
select throws_ok($$select portrait_variant from public.player_showcase_picks$$, '42501', null, 'anon nie czyta wyborów');
select throws_ok($$select public.showcase_pick('00000000-0000-0000-0000-0000001352a1', 'variant', p_variant => 1)$$,
  '42501', null, 'anon nie woła showcase_pick');
reset role;
select set_config('request.jwt.claims', '', true);
select throws_ok($$update public.player_showcase_picks set portrait_variant = 2$$, '23514', null, 'kolumna tylko 0 i 1');

-- ---- usunięcie konta ----
delete from auth.users where id = '00000000-0000-0000-0000-0000001352a1';
select is((select count(*)::int from public.player_showcase_picks
  where player_id = '00000000-0000-0000-0000-0000001352a1'), 0, 'wybór kasuje się z kontem');

select * from finish();
rollback;
