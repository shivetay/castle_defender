-- Łączenie oddziałów w bilansie zapisu zamku (#1080, docs/LEKCJE.md, L5), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: spadek o 250 żywności za każdy ubyły oddział rodzaju przechodzi, większy i ten bez łączenia dalej daje
-- `economy_hidden`, przenumerowanie oddziałów i samo `next_squad` nic nie dają, a zwiad nie dostaje wydatku.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(20);

insert into auth.users (id) values ('00000000-0000-0000-0000-0000001080a1');
update public.players set attack_rating = 108010, defense_rating = 108010, age = 0 where id = '00000000-0000-0000-0000-0000001080a1';

-- Zamek: Dwór 1, donżon, Chata drwala 1 i Koszary 1 (20 żywności na godzinę), zapas żywności `p_food`.
create function pg_temp.castle(p_food integer, p_squads jsonb, p_next integer default 10, p_orders jsonb default '[]',
    p_extra jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings',
      '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2], [3, 4, 1, 10, 10, 2, 2], [4, 18, 1, 50, 50, 3, 3]]'::jsonb),
    'economy', jsonb_build_object('amounts', jsonb_build_array(300, 300, p_food, 50)),
    'research', jsonb_build_object('done', '["A1"]'::jsonb),
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', p_orders, 'next_squad', p_next)) || p_extra
$$;
grant execute on function pg_temp.castle(integer, jsonb, integer, jsonb, jsonb) to authenticated;

-- Zapis jak z telefonu (PATCH).
create function pg_temp.push(p_food integer, p_squads jsonb, p_next integer default 10) returns void language sql as $$
  update public.castles set data = pg_temp.castle(p_food, p_squads, p_next)
  where player_id = '00000000-0000-0000-0000-0000001080a1'
$$;
grant execute on function pg_temp.push(integer, jsonb, integer) to authenticated;

-- ---- private.merge_food_max ----
select is(private.merge_food_max(pg_temp.castle(0, '[[1, 13, 3], [2, 13, 3], [3, 13, 4]]'), pg_temp.castle(0, '[[1, 13, 10]]')),
  500::bigint, 'trzy oddziały w jeden: dwa wchłonięte');
select is(private.merge_food_max(pg_temp.castle(0, '[[1, 13, 2], [2, 0, 2], [3, 13, 2], [4, 0, 2]]'),
    pg_temp.castle(0, '[[1, 13, 4], [2, 0, 4]]')),
  500::bigint, 'dwa rodzaje połączone w jednym zapisie');
select is(private.merge_food_max(pg_temp.castle(0, '[[1, 13, 3], [2, 13, 3]]'), pg_temp.castle(0, '[[1, 13, 3], [2, 13, 3]]')),
  0::bigint, 'bez zmian: zero');
select is(private.merge_food_max(pg_temp.castle(0, '[[1, 13, 3], [2, 13, 3]]'), pg_temp.castle(0, '[[10, 13, 3], [11, 13, 3]]', 12)),
  0::bigint, 'przenumerowane oddziały: zero');
select is(private.merge_food_max(pg_temp.castle(0, '[[1, 13, 3]]'), pg_temp.castle(0, '[[1, 13, 3]]', 1000000)),
  0::bigint, 'samo next_squad bez opłaconych jednostek: zero');
select is(private.merge_food_max(pg_temp.castle(0, '[[1, 13, 3]]'),
    pg_temp.castle(0, '[[1, 13, 3]]', 11, '[{"unit": 13, "building_id": 4, "squad_id": 1}]')),
  250::bigint, 'oddział założony i połączony między zapisami (gra bez sieci)');
select is(private.merge_food_max(pg_temp.castle(0, '[[1, 13, 3]]'),
    pg_temp.castle(0, '[[1, 13, 3]]', 10, '[{"unit": 13, "building_id": 4, "squad_id": 1}]')),
  0::bigint, 'szkolenie do istniejącego oddziału: zero');
select is(private.merge_food_max(
    pg_temp.castle(0, '[[1, 13, 3]]', 10, '[]', '{"scout": {"mission": {"units": [[13, 2]]}}}'),
    pg_temp.castle(0, '[[1, 13, 5]]', 11)),
  250::bigint, 'oddział założony po powrocie zwiadu i połączony między zapisami');
select is(private.merge_food_max(
    pg_temp.castle(0, '[[1, 13, 3]]', 10, '[]', '{"scout": {"mission": {"units": [[0, 2]]}}}'),
    pg_temp.castle(0, '[[1, 13, 3]]', 11)),
  0::bigint, 'zwiad innego rodzaju nic nie daje');
select is(private.merge_food_max('{}', '{"recruitment": {"squads": "x", "next_squad": "y"}}'), 0::bigint,
  'zły kształt: zero bez błędu');
select is((private.other_spend(pg_temp.castle(0, '[[1, 13, 3], [2, 13, 3]]'), pg_temp.castle(0, '[[1, 13, 6]]')))[3],
  0::bigint, 'łączenie nie jest wydatkiem wymaganym przy przyroście (zwiad też zmniejsza liczbę oddziałów)');
select ok(not has_function_privilege('authenticated', 'private.merge_food_max(jsonb, jsonb)', 'execute'),
  'gracz nie wywoła merge_food_max');

-- ---- zapis zamku ----
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000001080a1', 10801, 12, pg_temp.castle(950, '[[1, 13, 3], [2, 13, 3], [3, 13, 4]]'));
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001080a1", "role": "authenticated"}', true);
set local role authenticated;
select throws_ok($$select pg_temp.push(700, '[[1, 13, 3], [2, 13, 3], [3, 13, 4]]')$$,
  'PT422', 'economy_hidden', 'spadek o 250 żywności bez łączenia odrzucony');
select throws_ok($$select pg_temp.push(250, '[[1, 13, 10]]')$$,
  'PT422', 'economy_hidden', 'spadek większy niż koszt łączenia i tolerancja odrzucony');
select lives_ok($$select pg_temp.push(450, '[[1, 13, 10]]')$$, 'łączenie trzech oddziałów za 500 żywności przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000001080a1'),
  '[[1, 13, 10]]'::jsonb, 'połączony oddział jest w zamku na serwerze');
select lives_ok($$select pg_temp.push(450, '[[1, 13, 10]]')$$, 'następny zapis przechodzi');
select throws_ok($$select pg_temp.push(200, '[[1, 13, 10]]')$$,
  'PT422', 'economy_hidden', 'to samo łączenie nie tłumaczy spadku drugi raz');
select throws_ok($$select pg_temp.push(200, '[[10, 13, 10]]', 11)$$,
  'PT422', 'economy_hidden', 'przenumerowany oddział nie tłumaczy spadku');
reset role;
select is((select hide_credit from public.castles where player_id = '00000000-0000-0000-0000-0000001080a1'),
  '{0, 0, 0, 0}'::bigint[], 'łączenie nie zużywa zapasu na niewidoczne wydatki');

select * from finish();
rollback;
