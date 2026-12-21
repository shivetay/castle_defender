-- Testy Barbakanu (#615, ADR 0200, migracja `*_barbican.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Barbakan (rodzaj 65) wymaga O12, kosztuje i buduje się od poziomu 16 z krzywej gry, jest jeden i nie stoi
-- w zamku epoki III. Właściciel stawia go za pełną cenę; za darmo, bez O12 i w cudzym zamku się nie da, a gracz nie woła
-- funkcji serwera. Te same liczby liczy `tests/test_barbican.gd`. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(26);

-- ---- koszt i czas od poziomu 16 ----
select is(private.build_cost(65, 16), '{7440, 13950, 3720, 0}'::bigint[], 'Barbakan IV.1: 9300 procent kosztu bazowego');
select is(private.build_cost(63, 11), '{3200, 1920, 1280, 0}'::bigint[], 'Szpital bez zmian');
select is(private.build_cost(64, 16), '{9300, 11160, 3720, 0}'::bigint[], 'Śluza bez zmian');
select is(private.build_time_ms(65, 16), 99000000::bigint, 'Barbakan IV.1: 60 s × 1650');
select is(private.new_building_ms(65, 16), 99000000::bigint, 'nowy Barbakan: czas samego poziomu 16');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 65, 16, 0, 0, 3, 2]]}}') p),
  1::bigint, 'opłacony tylko poziom 16, bez poziomów 1–15');
select is(private.build_need_ms('{}', '{"grid": {"buildings": [[7, 65, 16, 0, 0, 3, 2]]}}'), 99000000::bigint,
  'zapis z nowym Barbakanem potrzebuje czasu poziomu 16');
select is(private.queue_head_ms('{"grid": {"buildings": [[7, 65, 0, 0, 0, 3, 2]]},
    "queue": {"orders": [{"building_id": 7, "level": 16}]}}'), 99000000::bigint, 'plac budowy w kolejce: czas od 16');

-- ---- zamek ----
-- p_codes i wszystkie ich wymagania z drzewka
create function pg_temp.done(p_codes text[]) returns jsonb language sql security definer set search_path = '' as $$
  with recursive need(code) as (
    select unnest(p_codes)
    union
    select r.v from need n, jsonb_array_elements_text(private.tech_tree() -> n.code -> 1) r(v))
  select jsonb_agg(code order by code collate "C") from need
$$;
create function pg_temp.all_done() returns jsonb language sql as
  $$select pg_temp.done('{O1, G1, A7, G30, G6, G31, A12, G32, O12}')$$;
-- zamek z Dworem `p_manor`, Magazynem, Barbakanem na poziomie `p_level` (0: plac budowy w kolejce, null: bez niej) i zapasami
create function pg_temp.castle(p_level integer, p_amounts jsonb default '[0, 0, 0, 0]', p_done jsonb default pg_temp.all_done(),
    p_manor integer default 16) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2),
      jsonb_build_array(2, 25, least(p_manor, 16), 40, 40, 3, 2)) || case when p_level is null then '[]'::jsonb
        else jsonb_build_array(jsonb_build_array(10, 65, p_level, 20, 20, 3, 2)) end),
    'research', jsonb_build_object('done', p_done), 'economy', jsonb_build_object('amounts', p_amounts),
    'queue', jsonb_build_object('orders', case when p_level = 0
      then '[{"building_id": 10, "kind": 65, "level": 16, "start_ms": 0}]'::jsonb else '[]'::jsonb end),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts', to_jsonb(array_fill(0, array[47]))))
$$;

-- ---- technologia, poziomy i limit ----
select ok(private.locked_new_building(pg_temp.castle(null), pg_temp.castle(16, p_done => pg_temp.all_done() - 'O12')),
  'nowy Barbakan bez O12 odrzucony');
select ok(not private.locked_new_building(pg_temp.castle(null), pg_temp.castle(16)), 'z O12 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle(16)), null::text, 'Barbakan IV.1 przy Dworze IV.1 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle(0)), null::text, 'plac budowy przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle(15)), 'bad_building', 'Barbakan na poziomie 15 odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle(16, p_manor => 15)), 'building_over_manor', 'Barbakan przy Dworze III.5 odrzucony');
select is(private.castle_buildings_problem(jsonb_insert(pg_temp.castle(16), '{grid,buildings,-1}', '[11, 65, 0, 24, 20, 3, 2]', true)),
  'bad_building', 'drugi Barbakan odrzucony, także plac budowy');

-- ---- całe zlecenie w bilansie (L22) ----
select is((select f.spend from private.build_flow(pg_temp.castle(null), pg_temp.castle(0)) f), '{7440, 13950, 3720, 0}'::bigint[],
  'zlecenie: jeden poziom, cały koszt');
select is((select f.spend || f.refund from private.build_flow(pg_temp.castle(0), pg_temp.castle(16)) f),
  '{0, 0, 0, 0, 0, 0, 0, 0}'::bigint[], 'ukończenie niczego nie dolicza');

-- ---- zapis zamku przez gracza: właściciel tak, obcy nie ----
-- stan początkowy wpisany wprost (bez wyzwalaczy), z czystym kredytem
create function pg_temp.start(p_castle jsonb) returns void language plpgsql as $$
begin
  set local session_replication_role = replica;
  delete from public.castles where player_id = '00000000-0000-0000-0000-0000000615a1';
  insert into public.castles (player_id, map_seed, save_version, data, updated_at)
    values ('00000000-0000-0000-0000-0000000615a1', 615, 12, p_castle, now());
  set local session_replication_role = origin;
end;
$$;
create function pg_temp.push(p_castle jsonb) returns void language sql as $$
  update public.castles set data = p_castle where player_id = '00000000-0000-0000-0000-0000000615a1'
$$;
grant execute on function pg_temp.done(text[]), pg_temp.all_done(), pg_temp.castle(integer, jsonb, jsonb, integer),
  pg_temp.push(jsonb) to authenticated;

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000615a1'), ('00000000-0000-0000-0000-0000000615a2');
update public.players set created_at = now() - interval '600 days' where id = '00000000-0000-0000-0000-0000000615a1';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000615a2', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000615a1", "role": "authenticated"}', true);

select pg_temp.start(pg_temp.castle(null, '[18000, 18000, 18000, 0]'));
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.castle(0, '[18000, 18000, 18000, 0]'))$$, 'PT422', 'economy_too_fast',
  'Barbakan bez zapłaty odrzucony');
select lives_ok($$select pg_temp.push(pg_temp.castle(0, '[10560, 4050, 14280, 0]'))$$, 'opłacony Barbakan przechodzi');
select is((select data -> 'grid' -> 'buildings' -> 2 from public.castles where player_id = '00000000-0000-0000-0000-0000000615a1'),
  '[10, 65, 0, 20, 20, 3, 2]'::jsonb, 'plac budowy Barbakanu w zamku właściciela');
select is_empty($$update public.castles set data = pg_temp.castle(0)
  where player_id = '00000000-0000-0000-0000-0000000615a2' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.build_cost(65, 16)$$, '42501', null, 'gracz nie wywoła build_cost');
select throws_ok($$select private.castle_buildings_problem('{}')$$, '42501', null, 'gracz nie wywoła castle_buildings_problem');
reset role;

select pg_temp.start(pg_temp.castle(null, '[18000, 18000, 18000, 0]', pg_temp.all_done() - 'O12'));
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.castle(0, '[10560, 4050, 14280, 0]', pg_temp.all_done() - 'O12'))$$,
  'PT422', 'building_locked', 'opłacony Barbakan bez O12 odrzucony');
reset role;
set local role anon;
select throws_ok($$select private.build_cost(65, 16)$$, '42501', null, 'anon nie wywoła build_cost');
reset role;
select is((select data -> 'grid' -> 'buildings' from public.castles where player_id = '00000000-0000-0000-0000-0000000615a2'),
  '[[1, 5, 1, 30, 30, 2, 2]]'::jsonb, 'cudzy zamek bez Barbakanu');

select * from finish();
rollback;
