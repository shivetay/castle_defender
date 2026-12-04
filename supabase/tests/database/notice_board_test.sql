-- Testy Tablicy (#707, ADR 0085, migracja `*_notice_board.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Tablica (rodzaj 45) jest najwyżej jedna, tylko na poziomie 1, nic nie kosztuje i stoi od razu;
-- gracz nie przeniesie ani nie usunie Tablicy z zapisu (notice_board_moved), chyba że zaczyna od nowa (same budynki
-- startu, z Targiem i Tablicą); Targ dalej daje market_moved; stary zamek bez Tablicy może ją dostać;
-- serwer pisze bez tej reguły. Te same rodzaje pilnuje `tests/test_notice_board.gd`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(17);

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000707a1');

-- Zamek: Dwór 1, donżon, Chata drwala 1, Koszary 1, Targ w [20, 20] i Tablica w prostokącie `p_board`
-- ([x, y] albo null: bez Tablicy); `p_market`: Targ w innym miejscu; `p_start`: same budynki startu (nowa gra).
create function pg_temp.castle(p_board jsonb, p_start boolean default false, p_market jsonb default '[20, 20]')
returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings',
      '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2]]'::jsonb
      || case when p_start then '[]'::jsonb else '[[3, 4, 1, 10, 10, 2, 2], [4, 18, 1, 50, 50, 3, 3]]'::jsonb end
      || jsonb_build_array(jsonb_build_array(5, 33, 1, p_market -> 0, p_market -> 1, 4, 4))
      || case when p_board is null then '[]'::jsonb
        else jsonb_build_array(jsonb_build_array(6, 45, 1, p_board -> 0, p_board -> 1, 2, 2)) end),
    'economy', jsonb_build_object('amounts', '[480, 300, 280, 50]'::jsonb),
    'research', jsonb_build_object('done', '[]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[[1, 13, 4]]'::jsonb, 'orders', '[]'::jsonb))
$$;
grant execute on function pg_temp.castle(jsonb, boolean, jsonb) to authenticated, service_role;

create function pg_temp.push(p_data jsonb) returns void language sql as $$
  update public.castles set data = p_data where player_id = '00000000-0000-0000-0000-0000000707a1'
$$;
grant execute on function pg_temp.push(jsonb) to authenticated, service_role;

create function pg_temp.as_a() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000707a1", "role": "authenticated"}', true)
$$;

-- ---- reguły zapisu ----
select is(private.castle_buildings_problem(pg_temp.castle('[26, 20]')), null::text, 'jedna Tablica na poziomie 1 przechodzi');
select is(private.castle_buildings_problem(jsonb_set(pg_temp.castle('[26, 20]'), '{grid,buildings,5,2}', '2')),
  'bad_building', 'Tablica na poziomie 2 odrzucona (bez poziomów)');
select is(private.castle_buildings_problem(jsonb_set(pg_temp.castle('[26, 20]'), '{grid,buildings,5,2}', '0')),
  'bad_building', 'plac budowy Tablicy odrzucony (Tablica stoi od startu)');
select is(private.castle_buildings_problem(jsonb_set(pg_temp.castle('[26, 20]'), '{grid,buildings}',
    (pg_temp.castle('[26, 20]') -> 'grid' -> 'buildings') || '[[7, 45, 1, 0, 0, 2, 2]]'::jsonb)),
  'bad_building', 'druga Tablica odrzucona');
select is(private.build_time_ms(45, 1), 0::bigint, 'Tablica stoi od razu');
select is(private.build_cost(45, 1), '{0, 0, 0, 0}'::bigint[], 'Tablica nic nie kosztuje');
select ok(not private.locked_new_building('{}', pg_temp.castle('[26, 20]')), 'Tablica nie wymaga technologii');

-- ---- gracz nie przenosi Tablicy ----
select pg_temp.as_a();
set local role authenticated;
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000000707a1', 1, 12, pg_temp.castle(null));
select lives_ok($$select pg_temp.push(pg_temp.castle('[26, 20]'))$$,
  'stary zamek bez Tablicy dostaje ją przy wczytaniu');
select lives_ok($$select pg_temp.push(pg_temp.castle('[26, 20]'))$$, 'Tablica w tym samym miejscu przechodzi');
select throws_ok($$select pg_temp.push(pg_temp.castle('[28, 20]'))$$, 'PT422', 'notice_board_moved',
  'przeniesiona Tablica odrzucona');
select throws_ok($$select pg_temp.push(pg_temp.castle(null))$$, 'PT422', 'notice_board_moved',
  'zapis bez Tablicy odrzucony (Tablicy nie da się rozebrać)');
select throws_ok($$select pg_temp.push(pg_temp.castle('[26, 20]', false, '[24, 24]'))$$, 'PT422', 'market_moved',
  'przeniesiony Targ dalej odrzucony');
select lives_ok($$select pg_temp.push(pg_temp.castle('[2, 2]', true, '[24, 24]'))$$,
  'nowa gra (same budynki startu z Targiem i Tablicą) stawia je od nowa');
select is((select data -> 'grid' -> 'buildings' -> 3 from public.castles
    where player_id = '00000000-0000-0000-0000-0000000707a1'), '[6, 45, 1, 2, 2, 2, 2]'::jsonb,
  'Tablica nowej gry w zapisie');
select throws_ok($$select pg_temp.push(pg_temp.castle('[4, 2]', false, '[24, 24]'))$$, 'PT422', 'notice_board_moved',
  'po nowej grze Tablica znów się nie przenosi');
reset role;

-- ---- serwer pisze stan zaufany ----
select set_config('request.jwt.claims', '', true);
select lives_ok($$select pg_temp.push(pg_temp.castle('[0, 0]'))$$, 'zapis serwera bez reguły Tablicy');
select is((select data -> 'grid' -> 'buildings' -> 5 from public.castles
    where player_id = '00000000-0000-0000-0000-0000000707a1'), '[6, 45, 1, 0, 0, 2, 2]'::jsonb,
  'Tablica z zapisu serwera');

select * from finish();
rollback;
