-- Rozwiązywanie oddziałów (ADR 0253), uruchamiane przez `supabase test db` (pgTAP). Kryteria: szkolenie w miejsce
-- rozwiązanych przechodzi w jednym zapisie, bez licznika dalej daje `economy_hidden`, licznik nie omija czasu szkolenia
-- i nie maleje, a zły kształt nie psuje zapisu.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(18);

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000253a1');
update public.players set attack_rating = 25310, defense_rating = 25310, age = 0 where id = '00000000-0000-0000-0000-0000000253a1';

-- Zamek: Dwór 3 i Koszary 1, `p_orders` zleceń topornika (13 żywności i towar 13, 20 s), `p_good` sztuk towaru 13.
create function pg_temp.castle(p_food integer, p_squads jsonb, p_orders integer, p_good integer, p_gone jsonb default null)
returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 3, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2], [4, 18, 1, 50, 50, 3, 3]]'::jsonb),
    'economy', jsonb_build_object('amounts', jsonb_build_array(300, 300, p_food, 50)),
    'research', jsonb_build_object('done', '["A1"]'::jsonb),
    'goods', jsonb_build_object('amounts', to_jsonb(array_fill(0, array[13]) || p_good || array_fill(0, array[8]))),
    'recruitment', jsonb_build_object('squads', p_squads, 'next_squad', 20, 'orders', coalesce((
      select jsonb_agg(jsonb_build_object('unit', 0, 'building_id', 4, 'squad_id', 4 + (n - 1) / 10))
      from generate_series(1, p_orders) n), '[]'::jsonb))
      || case when p_gone is null then '{}'::jsonb else jsonb_build_object('disbanded', p_gone) end)
$$;
-- Zapis jak z telefonu (PATCH).
create function pg_temp.push(p_food integer, p_squads jsonb, p_orders integer, p_good integer, p_gone jsonb default null)
returns void language sql as $$
  update public.castles set data = pg_temp.castle(p_food, p_squads, p_orders, p_good, p_gone)
  where player_id = '00000000-0000-0000-0000-0000000253a1'
$$;
grant execute on function pg_temp.castle(integer, jsonb, integer, integer, jsonb),
  pg_temp.push(integer, jsonb, integer, integer, jsonb) to authenticated;
create function pg_temp.gone() returns jsonb language sql as $$
  select data -> 'recruitment' -> 'disbanded' from public.castles where player_id = '00000000-0000-0000-0000-0000000253a1'
$$;

-- ---- private.army_with_disbanded ----
select is((private.army_with_disbanded(private.army_owned('{}'), '{"recruitment": {"disbanded": {"0": 7}}}'))[1], 7::bigint,
  'rozwiązane jednostki dochodzą do swojego rodzaju');
select is(private.army_with_disbanded(private.army_owned('{}'),
    '{"recruitment": {"disbanded": {"0": -1, "1": "9", "2": 1.5, "51": 4, "9999": 3, "x": 1}}}'),
  private.army_owned('{}'), 'złe wpisy i namiot medyka to zero');
select is(private.army_with_disbanded(private.army_owned('{}'), '{"recruitment": {"disbanded": [1, 2]}}'),
  private.army_owned('{}'), 'zły kształt to zero');
select ok(not has_function_privilege('authenticated', 'private.army_with_disbanded(bigint[], jsonb)', 'execute'),
  'gracz nie wywoła army_with_disbanded');

-- ---- utrzymanie: rozwiązani jedzą najwyżej do zapisu, w którym odeszli ----
select is(private.upkeep_all(pg_temp.castle(0, '[[1, 0, 10]]', 0, 0, '{"0": 500}')),
  private.upkeep_all(pg_temp.castle(0, '[[1, 0, 10]]', 0, 0)), 'utrzymanie armii nie liczy rozwiązanych');
select is(private.consumption_max(pg_temp.castle(0, '[]', 0, 0, '{"0": 500}'), pg_temp.castle(0, '[]', 0, 0, '{"0": 500}')),
  private.consumption_max(pg_temp.castle(0, '[]', 0, 0), pg_temp.castle(0, '[]', 0, 0)),
  'dawno rozwiązani nie podnoszą zużycia żywności');
select is(private.consumption_max(pg_temp.castle(0, '[]', 0, 0), pg_temp.castle(0, '[]', 0, 0, '{"0": 10}')),
  private.consumption_max(pg_temp.castle(0, '[]', 0, 0), pg_temp.castle(0, '[[1, 0, 10]]', 0, 0)),
  'wyszkoleni i rozwiązani między zapisami mogli jeść');

-- ---- zapis zamku: 20 toporników rozwiązanych i 20 nowych zleconych (260 żywności, 20 sztuk towaru) ----
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000000253a1', 2531, 12, pg_temp.castle(900, '[[1, 0, 10], [2, 0, 10]]', 0, 20));
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000253a1", "role": "authenticated"}', true);
set local role authenticated;
select throws_ok($$select pg_temp.push(640, '[[4, 0, 0], [5, 0, 0]]', 20, 0)$$,
  'PT422', 'economy_hidden', 'bez licznika koszt szkolenia wygląda na ukryty spadek');
select throws_ok($$select pg_temp.push(640, '[[4, 0, 10], [5, 0, 10]]', 0, 0, '{"0": 20}')$$,
  'PT422', 'train_too_fast', 'nowi w miejsce rozwiązanych bez czasu szkolenia odrzuceni');
select throws_ok($$select pg_temp.push(900, '[[4, 0, 0], [5, 0, 0]]', 20, 0, '{"0": 20}')$$,
  'PT422', 'economy_too_fast', 'nowi w miejsce rozwiązanych bez zapłaty odrzuceni');
select throws_ok($$select pg_temp.push(640, '[[4, 0, 0], [5, 0, 0]]', 20, 20, '{"0": 20}')$$,
  'PT422', 'unit_no_goods', 'nowi w miejsce rozwiązanych bez towarów odrzuceni');
select throws_ok($$select pg_temp.push(900, '[[1, 0, 10], [2, 0, 10]]', 0, 20, '{"0": 20}')$$,
  'PT422', 'train_too_fast', 'sam zawyżony licznik liczy się jak szkolenie');
select lives_ok($$select pg_temp.push(640, '[[4, 0, 0], [5, 0, 0]]', 20, 0, '{"0": 20}')$$,
  'rozwiązanie i nowe zlecenia w jednym zapisie przechodzą');

-- ---- licznik nie maleje ----
select throws_ok($$select pg_temp.push(640, '[[4, 0, 10], [5, 0, 10]]', 0, 0, '{"0": 0}')$$,
  'PT422', 'train_too_fast', 'cofnięty licznik nie ukrywa nowych jednostek');
select lives_ok($$select pg_temp.push(640, '[[4, 0, 0], [5, 0, 0]]', 20, 0)$$, 'zapis starszej gry, bez licznika, przechodzi');
select is(pg_temp.gone(), '{"0": 20}'::jsonb, 'licznik zostaje z poprzedniego zapisu');
select lives_ok($$select pg_temp.push(640, '[[4, 0, 0], [5, 0, 0]]', 20, 0, '"x"')$$, 'zły kształt licznika nie psuje zapisu');
select is(pg_temp.gone(), '{"0": 20}'::jsonb, 'zły licznik zastąpiony poprzednim');
reset role;

select * from finish();
rollback;
