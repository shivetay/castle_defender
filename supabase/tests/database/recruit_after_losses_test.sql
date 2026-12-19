-- Szkolenie zaraz po bitwie ze stratami w bilansie zapisu zamku (docs/LEKCJE.md, L26), uruchamiane przez
-- `supabase test db` (pgTAP). Kryteria: koszt szkolenia liczy się z armii wysłanej przez telefon, przed odjęciem
-- poległych; spadek żywności bez szkolenia dalej daje `economy_hidden`, a szkolenie bez zapłaty `economy_too_fast`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(10);

insert into auth.users (id) values ('00000000-0000-0000-0000-0000001228a1');
update public.players set attack_rating = 122810, defense_rating = 122810, age = 0 where id = '00000000-0000-0000-0000-0000001228a1';

-- Zamek: Dwór 1, donżon, Chata drwala 1 i Koszary 1, oddziały `p_squads` i `p_orders` zleceń jednostki 13 (6 żywności,
-- bez towarów) do oddziałów od id `p_first`, po 10 na oddział.
create function pg_temp.castle(p_food integer, p_squads jsonb, p_orders integer default 0, p_first integer default 4)
returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings',
      '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2], [3, 4, 1, 10, 10, 2, 2], [4, 18, 1, 50, 50, 3, 3]]'::jsonb),
    'economy', jsonb_build_object('amounts', jsonb_build_array(300, 300, p_food, 50)),
    'research', jsonb_build_object('done', '["A1"]'::jsonb),
    'recruitment', jsonb_build_object('squads', p_squads, 'next_squad', 20, 'orders', coalesce((
      select jsonb_agg(jsonb_build_object('unit', 13, 'building_id', 4, 'squad_id', p_first + (n - 1) / 10))
      from generate_series(1, p_orders) n), '[]'::jsonb)))
$$;
-- Zapis jak z telefonu (PATCH).
create function pg_temp.push(p_food integer, p_squads jsonb, p_orders integer default 0) returns void language sql as $$
  update public.castles set data = pg_temp.castle(p_food, p_squads, p_orders)
  where player_id = '00000000-0000-0000-0000-0000001228a1'
$$;
grant execute on function pg_temp.castle(integer, jsonb, integer, integer), pg_temp.push(integer, jsonb, integer) to authenticated;

insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000001228a1', 12281, 12, pg_temp.castle(900, '[[1, 13, 10], [2, 13, 10], [3, 13, 10]]'));

-- Wyprawa, w której poległy wszystkie trzy oddziały; serwer odejmie ich przy najbliższym zapisie z telefonu.
insert into public.attacks (id, attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, attacker_squads)
values ('00000000-0000-0000-0000-00000122aaaa', '00000000-0000-0000-0000-0000001228a1', 0, 1, 1, 'abandoned',
  '[[13, 10], [13, 10], [13, 10]]', array[1, 2, 3]);
delete from private.castle_army_pending where player_id = '00000000-0000-0000-0000-0000001228a1';
insert into private.castle_army_pending (attack_id, player_id, squad_id, fallen)
select '00000000-0000-0000-0000-00000122aaaa', '00000000-0000-0000-0000-0000001228a1', s, 10 from generate_series(1, 3) s;

select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001228a1", "role": "authenticated"}', true);
set local role authenticated;

select throws_ok($$select pg_temp.push(720, '[[1, 13, 10], [2, 13, 10], [3, 13, 10]]')$$,
  'PT422', 'economy_hidden', 'straty bez szkolenia nie tłumaczą spadku o 180 żywności');
select throws_ok($$select pg_temp.push(900, '[[1, 13, 10], [2, 13, 10], [3, 13, 10], [4, 13, 0], [5, 13, 0], [6, 13, 0]]', 30)$$,
  'PT422', 'economy_too_fast', 'szkolenie w miejsce poległych bez zapłaty odrzucone');
select lives_ok($$select pg_temp.push(720, '[[1, 13, 10], [2, 13, 10], [3, 13, 10], [4, 13, 0], [5, 13, 0], [6, 13, 0]]', 30)$$,
  'szkolenie 30 jednostek za 180 żywności zaraz po stratach przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000001228a1'),
  '[[1, 13, 0], [2, 13, 0], [3, 13, 0], [4, 13, 0], [5, 13, 0], [6, 13, 0]]'::jsonb, 'polegli odjęci raz, bez powrotu do armii');
select lives_ok($$select pg_temp.push(720, '[[1, 13, 0], [2, 13, 0], [3, 13, 0], [4, 13, 0], [5, 13, 0], [6, 13, 0]]', 30)$$,
  'następny zapis przechodzi');
select throws_ok($$select pg_temp.push(540, '[[1, 13, 0], [2, 13, 0], [3, 13, 0], [4, 13, 0], [5, 13, 0], [6, 13, 0]]', 30)$$,
  'PT422', 'economy_hidden', 'to samo szkolenie nie tłumaczy spadku drugi raz');
reset role;
select is((select hide_credit from public.castles where player_id = '00000000-0000-0000-0000-0000001228a1'),
  '{0, 0, 0, 0}'::bigint[], 'szkolenie po stratach nie zużywa zapasu na niewidoczne wydatki');

select ok(not has_function_privilege('authenticated', 'private.castle_with_fallen(jsonb, jsonb)', 'execute'),
  'gracz nie wywoła castle_with_fallen');

-- Druga bitwa zaraz po pierwszej: straty i szkolenie w kolejnym zapisie też się bilansują.
select set_config('request.jwt.claims', '', true);
update public.castles set data = pg_temp.castle(720, '[[1, 13, 10], [2, 13, 10], [3, 13, 10]]')
where player_id = '00000000-0000-0000-0000-0000001228a1';
insert into private.castle_army_pending (attack_id, player_id, squad_id, fallen)
select '00000000-0000-0000-0000-00000122aaaa', '00000000-0000-0000-0000-0000001228a1', s, 10 from generate_series(1, 3) s;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001228a1", "role": "authenticated"}', true);
set local role authenticated;
select lives_ok($$select pg_temp.push(540, '[[1, 13, 10], [2, 13, 10], [3, 13, 10], [4, 13, 0], [5, 13, 0], [6, 13, 0]]', 30)$$,
  'szkolenie po drugiej bitwie przechodzi');
reset role;
select is((select hide_credit from public.castles where player_id = '00000000-0000-0000-0000-0000001228a1'),
  '{0, 0, 0, 0}'::bigint[], 'kolejne bitwy nie zbierają długu');

select * from finish();
rollback;
