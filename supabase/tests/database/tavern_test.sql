-- Testy Karczmy (#525, ADR 0242, migracja `*_tavern.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Karczma (rodzaj 70) stoi od poziomu 1 bez technologii, jedna na zamek (z placem budowy), 2×2 bez nakładania,
-- kosztuje i buduje się z krzywej gry (także całe zlecenie od poziomu 1, L22). Właściciel stawia ją za pełną cenę; za darmo
-- i w cudzym zamku się nie da, a gracz nie woła funkcji serwera. Te same liczby liczy `tests/test_tavern.gd`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(23);

-- ---- koszt i czas ----
select is(private.build_cost(70, 1), '{80, 20, 40, 0}'::bigint[], 'poziom 1: 80 Dr, 20 Ka, 40 Ży');
select is(private.build_cost(70, 6), '{680, 170, 340, 0}'::bigint[], 'II.1: ×8,5');
select is(private.build_cost(69, 26), '{71160, 88950, 23720, 3558}'::bigint[], 'Magazyn kazamatowy bez zmian');
select is(private.build_time_ms(70, 1), 45000::bigint, 'poziom 1: 45 s');
select is(private.build_time_ms(70, 6), 5850000::bigint, 'II.1: 45 s × 130');
select is(private.build_time_ms(69, 26), 540000000::bigint, 'Magazyn kazamatowy: czas bez zmian');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 70, 3, 0, 0, 2, 2]]}}') p), 3::bigint,
  'Karczma 3: opłacone poziomy 1–3');
select is(private.queue_head_ms('{"grid": {"buildings": [[7, 70, 0, 0, 0, 2, 2]]},
    "queue": {"orders": [{"building_id": 7, "level": 1}]}}'), 45000::bigint, 'plac budowy w kolejce: 45 s');

-- zamek z Dworem `p_manor`, Magazynem, budynkami `p_more`, zapasami i kolejką
create function pg_temp.castle(p_more jsonb, p_manor integer default 1, p_amounts jsonb default '[0, 0, 0, 0]',
    p_queue jsonb default '[]') returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2),
      jsonb_build_array(2, 25, p_manor, 40, 40, 3, 2)) || p_more),
    'research', jsonb_build_object('done', '[]'::jsonb),
    'economy', jsonb_build_object('amounts', p_amounts),
    'queue', jsonb_build_object('orders', p_queue),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb))
$$;
grant execute on function pg_temp.castle(jsonb, integer, jsonb, jsonb) to authenticated;

-- ---- zabudowa ----
select ok(not private.locked_new_building(pg_temp.castle('[]'), pg_temp.castle('[[7, 70, 1, 2, 2, 2, 2]]')), 'bez technologii');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 70, 1, 2, 2, 2, 2]]')), null, 'Karczma 1 przy Dworze 1 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 70, 1, 2, 2, 2, 2], [8, 70, 0, 6, 2, 2, 2]]')), 'bad_building',
  'druga Karczma odrzucona, także jako plac budowy');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 70, 1, 2, 2, 1, 1]]')), 'bad_building', 'Karczma 1×1 odrzucona');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 70, 1, 2, 2, 2, 2, 4]]')), 'bad_building', 'ósme pole odrzucone');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 70, 1, 2, 2, 2, 2], [8, 1, 1, 3, 3, 1, 1]]')), 'bad_building',
  'na kratce muru odrzucona');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 70, 2, 2, 2, 2, 2]]')), 'building_over_manor',
  'Karczma 2 przy Dworze 1 odrzucona');

-- ---- zapis zamku przez gracza: właściciel tak, obcy nie ----
insert into auth.users (id) values ('00000000-0000-0000-0000-000000052501'), ('00000000-0000-0000-0000-000000052502');
update public.players set created_at = now() - interval '600 days' where id = '00000000-0000-0000-0000-000000052501';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-000000052502', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

-- Stan początkowy wpisany wprost (bez wyzwalaczy), z czystym kredytem.
create function pg_temp.start(p_castle jsonb) returns void language plpgsql as $$
begin
  set local session_replication_role = replica;
  delete from public.castles where player_id = '00000000-0000-0000-0000-000000052501';
  insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-000000052501', 1256, 12, p_castle);
  set local session_replication_role = origin;
end;
$$;
create function pg_temp.push(p_castle jsonb) returns void language sql as $$
  update public.castles set data = p_castle where player_id = '00000000-0000-0000-0000-000000052501'
$$;
-- nowa Karczma od razu na poziomie IV.1 (ADR 0064): suma poziomów 1–16 to 44750% kosztu bazowego
create function pg_temp.site(p_amounts jsonb) returns jsonb language sql as $$
  select pg_temp.castle('[[10, 70, 0, 20, 20, 2, 2]]', 16, p_amounts,
    '[{"building_id": 10, "kind": 70, "level": 16, "start_ms": 0}]')
$$;
grant execute on function pg_temp.push(jsonb) to authenticated;

select is((select f.spend from private.build_flow(pg_temp.castle('[]', 16), pg_temp.site('[0, 0, 0, 0]')) f),
  '{35800, 8950, 17900, 0}'::bigint[], 'zlecenie od razu na IV.1: suma poziomów 1–16');
select is((select f.spend || f.refund from private.build_flow(pg_temp.site('[0, 0, 0, 0]'),
    pg_temp.castle('[[10, 70, 16, 20, 20, 2, 2]]', 16)) f), '{0, 0, 0, 0, 0, 0, 0, 0}'::bigint[], 'ukończenie niczego nie dolicza');

-- plac budowy Karczmy 1 w zamku z Dworem 1
create function pg_temp.first(p_amounts jsonb) returns jsonb language sql as $$
  select pg_temp.castle('[[10, 70, 0, 20, 20, 2, 2]]', 1, p_amounts,
    '[{"building_id": 10, "kind": 70, "level": 1, "start_ms": 0}]')
$$;
grant execute on function pg_temp.first(jsonb) to authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000000052501", "role": "authenticated"}', true);
select pg_temp.start(pg_temp.castle('[]', 1, '[500, 500, 500, 0]'));
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.first('[500, 500, 500, 0]'))$$, 'PT422', 'economy_too_fast',
  'Karczma bez zapłaty odrzucona');
select lives_ok($$select pg_temp.push(pg_temp.first('[420, 480, 460, 0]'))$$, 'opłacona Karczma przechodzi');
select is((select data -> 'grid' -> 'buildings' -> 2 from public.castles where player_id = '00000000-0000-0000-0000-000000052501'),
  '[10, 70, 0, 20, 20, 2, 2]'::jsonb, 'plac budowy Karczmy w zamku właściciela');
select is_empty($$update public.castles set data = pg_temp.first('[0, 0, 0, 0]')
  where player_id = '00000000-0000-0000-0000-000000052502' returning player_id$$, 'cudzy zamek: 0 wierszy');

-- ---- gracz nie woła funkcji serwera ----
select throws_ok($$select private.build_cost(70, 1)$$, '42501', null, 'gracz nie wywoła build_cost');
reset role;
select is((select data -> 'grid' -> 'buildings' from public.castles where player_id = '00000000-0000-0000-0000-000000052502'),
  '[[1, 5, 1, 30, 30, 2, 2]]'::jsonb, 'cudzy zamek bez Karczmy');

select * from finish();
rollback;
