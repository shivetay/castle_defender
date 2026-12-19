-- Testy perków wikingów i zamku bez ostrokołu (#1213, migracja `*_viking_perks.sql`, ADR 0192), `supabase test db` (pgTAP).
-- Kryteria: zapis zamku wikinga z ostrokołem na poziomie 1–10 albo zleceniem na taki poziom to `viking_palisade`, a mur
-- od poziomu 11, wał i plac budowy przechodzą; władcę bierze wybór z serwera, więc podany w zapisie nic nie da. Inni
-- władcy i wiking po cofnięciu stawiają ostrokół. Atak zapisuje wikinga po obu stronach, także bez sezonu.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(34);

select set_config('request.jwt.claims', '', true);
-- A Jarl, B Konung, C Kasztelan, D wiking cofnięty w trakcie zamku
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000001213a1'), ('00000000-0000-0000-0000-0000001213b1'),
  ('00000000-0000-0000-0000-0000001213c1'), ('00000000-0000-0000-0000-0000001213d1');
update public.players set attack_rating = 63300, defense_rating = 63300, age = 0
where id::text like '00000000-0000-0000-0000-0000001213%';
insert into public.castle_rulers (player_id, ruler) values
  ('00000000-0000-0000-0000-0000001213a1', 'jarl'), ('00000000-0000-0000-0000-0000001213b1', 'konung'),
  ('00000000-0000-0000-0000-0000001213d1', 'kasztelan');

-- Dwór, dwoje Koszar i Rybak oraz budynki `p_extra`; zlecenia `p_orders`
create function pg_temp.castle(p_ruler text, p_extra jsonb default '[]', p_orders jsonb default '[]') returns jsonb
language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród', 'ruler', p_ruler),
    'grid', jsonb_build_object('buildings',
      '[[1, 5, 3, 30, 30, 2, 2], [2, 18, 3, 36, 30, 2, 2], [9, 18, 2, 50, 50, 2, 2], [3, 16, 1, 40, 30, 2, 2]]'::jsonb
        || p_extra),
    'queue', jsonb_build_object('orders', p_orders),
    'economy', jsonb_build_object('amounts', jsonb_build_array(1000, 1000, 1000, 0)),
    'research', jsonb_build_object('done', '["G21"]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[[1, 0, 10], [2, 0, 10]]'::jsonb))
$$;
create function pg_temp.wall(p_kind integer, p_level integer) returns jsonb language sql as $$
  select jsonb_build_array(jsonb_build_array(20, p_kind, p_level, 44, 30, 1, 1))
$$;
create function pg_temp.order_to(p_building integer, p_level integer) returns jsonb language sql as $$
  select jsonb_build_array(jsonb_build_object('building_id', p_building, 'extra_ids', '[]'::jsonb, 'level', p_level))
$$;
create function pg_temp.push(p_id uuid, p_data jsonb) returns void language sql as $$
  update public.castles set data = p_data where player_id = p_id
$$;
grant execute on function pg_temp.castle(text, jsonb, jsonb), pg_temp.wall(integer, integer),
  pg_temp.order_to(integer, integer), pg_temp.push(uuid, jsonb) to authenticated;

set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000001213a1', 12131, 12, pg_temp.castle('jarl')),
  ('00000000-0000-0000-0000-0000001213b1', 12132, 12, pg_temp.castle('konung')),
  ('00000000-0000-0000-0000-0000001213c1', 12133, 12, pg_temp.castle('kasztelan')),
  ('00000000-0000-0000-0000-0000001213d1', 12134, 12, pg_temp.castle('kasztelan'));
set local session_replication_role = origin;

-- ---- ostrokół w zapisie: sama funkcja ----
select is(private.has_palisade(pg_temp.castle('jarl', pg_temp.wall(1, l))), l between 1 and 10,
  format('ostrokół na poziomie %s', l)) from unnest(array[0, 1, 5, 6, 10, 11, 16, 30]) l;
select is(private.has_palisade(pg_temp.castle('jarl', pg_temp.wall(0, 1))), false, 'wał to nie ostrokół');
select is(private.has_palisade(pg_temp.castle('jarl', pg_temp.wall(1, 0), pg_temp.order_to(20, l))), l <= 10,
  format('plac budowy ze zleceniem na poziom %s', l)) from unnest(array[1, 10, 11]) l;
select is(private.has_palisade(pg_temp.castle('jarl', pg_temp.wall(0, 0), pg_temp.order_to(20, 1))), false,
  'zlecenie na wał');
select is(private.has_palisade(pg_temp.castle('jarl', pg_temp.wall(1, 11), pg_temp.order_to(20, 12))), false,
  'ulepszenie muru z epoki III');
select is(private.has_palisade('{}'), false, 'zapis bez siatki');
select is(private.has_palisade('{"grid": {"buildings": 5}, "queue": {"orders": "x"}}'), false, 'zły kształt zapisu');
select is(private.has_palisade(pg_temp.castle('jarl', pg_temp.wall(1, 0), '[5, {"building_id": "20", "level": null}]')),
  false, 'zły kształt zleceń');

-- ---- zapis gracza: tylko sprawdzenie władcy, bo inne limity (koszty, poziomy) mają własne testy ----
alter table public.castles disable trigger user;
alter table public.castles enable trigger castles_check_ruler;
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001213a1", "role": "authenticated"}', true);
select throws_ok(format($$select pg_temp.push('00000000-0000-0000-0000-0000001213a1',
    pg_temp.castle('jarl', pg_temp.wall(1, %s)))$$, l), 'PT422', 'viking_palisade',
  format('Jarl: ostrokół na poziomie %s odrzucony', l)) from unnest(array[1, 10]) l;
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001213a1',
    pg_temp.castle('jarl', pg_temp.wall(1, 0), pg_temp.order_to(20, 1)))$$, 'PT422', 'viking_palisade',
  'Jarl: zlecenie na ostrokół odrzucone');
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001213a1',
    pg_temp.castle('kasztelan', pg_temp.wall(1, 1)))$$, 'PT422', 'ruler_locked',
  'inny władca w zapisie nie omija zakazu');
select lives_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001213a1',
    pg_temp.castle('jarl', pg_temp.wall(1, 11)))$$, 'Jarl: mur od poziomu 11');
select lives_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001213a1',
    pg_temp.castle('jarl', pg_temp.wall(0, 1)))$$, 'Jarl: wał od poziomu 1');
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001213b1", "role": "authenticated"}', true);
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001213b1',
    pg_temp.castle('konung', pg_temp.wall(1, 6)))$$, 'PT422', 'viking_palisade', 'Konung: ostrokół odrzucony');
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001213c1", "role": "authenticated"}', true);
select lives_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001213c1',
    pg_temp.castle('kasztelan', pg_temp.wall(1, 1)))$$, 'Kasztelan stawia ostrokół');
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001213d1", "role": "authenticated"}', true);
select lives_ok($$select pg_temp.push('00000000-0000-0000-0000-0000001213d1',
    pg_temp.castle('kasztelan', pg_temp.wall(1, 1)))$$, 'po cofnięciu wikinga ostrokół wolny');
select throws_ok($$select private.has_palisade('{}')$$, '42501', null, 'gracz nie woła funkcji wprost');
reset role;
select set_config('request.jwt.claims', '', true);

-- ---- władca w ataku, bez sezonu ----
select is((select castle_season from public.players where id = '00000000-0000-0000-0000-0000001213a1'), null,
  'zamek bez sezonu');
select is(private.season_ruler_of('00000000-0000-0000-0000-0000001213a1'), 'jarl', 'wiking także bez sezonu');
select is(private.season_ruler_of('00000000-0000-0000-0000-0000001213c1'), null, 'Kasztelan bez perka');
select is(private.season_ruler_of('00000000-0000-0000-0000-0000001213d1'), null, 'cofnięty wiking bez perka');
alter table public.castles enable trigger user;
set local session_replication_role = replica;
update public.castles set data = pg_temp.castle(data -> 'profile' ->> 'ruler')
where player_id::text like '00000000-0000-0000-0000-0000001213%';
set local session_replication_role = origin;
set local role service_role;
create temp table started on commit drop as
  select * from public.begin_attack('00000000-0000-0000-0000-0000001213a1',
    '00000000-0000-0000-0000-0000001213b1', null, '[[0, 10], [0, 10]]', 1213);
select is((select a.attacker_ruler from public.attacks a where a.id = (select attack_id from started)), 'jarl',
  'atak zapisuje wikinga atakującego');
select is((select a.defender_ruler from public.attacks a where a.id = (select attack_id from started)), 'konung',
  'atak zapisuje wikinga obrońcy');
reset role;
select throws_ok(format($$update public.attacks set attacker_ruler = 'krol' where id = %L$$,
  (select attack_id from started)), '23514', null, 'nieznany władca w ataku odrzucony');

select * from finish();
rollback;
