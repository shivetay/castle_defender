-- Testy Harcownika (#817, migracja `*_harcownik.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer zna jednostkę 38 (tabele jednostek, Donżon bez badań, siła obrony). Atak z Harcownikiem przechodzi
-- tylko z odblokowaniem (`player_rewards`, kind legacy_unit), z jednym wpisem dziedzictwa w armii i z wersją symulacji
-- co najmniej 1200; inaczej `bad_army` albo `unsupported_version`. Gracz zapisuje zamek z oddziałem albo zleceniem
-- Harcownika tylko po odblokowaniu (`legacy_not_owned`), a serwer pisze bez tej reguły. Gracz nie dopisze sobie
-- odblokowania i nie woła funkcji serwera.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(28);

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;

-- Zamek: Dwór 1 i donżon (KEEP = 21), oddziały `p_squads` i zlecenia szkolenia `p_orders`.
create function pg_temp.castle(p_squads jsonb, p_orders jsonb default '[]') returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród', 'ruler', 'kasztelan'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', '[480, 300, 280, 50]'::jsonb),
    'research', jsonb_build_object('done', '[]'::jsonb),
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', p_orders))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb) to authenticated, service_role;

create function pg_temp.push(p_id uuid, p_data jsonb) returns void language sql as $$
  update public.castles set data = p_data where player_id = p_id
$$;
grant execute on function pg_temp.push(uuid, jsonb) to authenticated, service_role;

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (Harcownik 38, od #961 Hajduk 39, od #962 Gwardzista 40, od #963 Muszkieter 41, od #964 Strzelec wyborowy 42, od #470 Cyrulik 43, od #1087 piechota epoki VI 44–46, od #624 Strzelec konny 52, od #1254 Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(array[private.unit_carry(38), private.unit_upkeep(38), private.unit_class(38)], array[10, 4, 3],
  'udźwig 10, utrzymanie 4 (ADR 0145), klasa szybka');
select is(private.unit_res_cost(38), '{0, 0, 15, 0}'::bigint[], '15 żywności, bez złota');
select is(private.unit_goods_cost(38), '{"11": 2, "18": 1, "21": 1}'::jsonb, '2 oszczepy, siodło i koń');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_rules() -> 38, '[0, "", 21]'::jsonb, 'epoka I, bez badań, Donżon');
select is(private.train_ms(38, 1), 45000::bigint, 'szkolenie 45 s jak Jeździec');
select is(private.defense_strength(pg_temp.castle('[[1, 38, 3]]'), null), 42, 'siła obrony 14 za Harcownika');
select is(private.legacy_unit_kinds(), array[38], 'Harcownik to jednostka dziedzictwa');

-- ---- gracze: A z odblokowaniem, B bez ----
select pg_temp.as_server();
insert into public.seasons (starts_at, ends_at) values (now() - interval '20 days', now() + interval '8 days');
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000838a1'), ('00000000-0000-0000-0000-0000000838b1');
update public.players set attack_rating = 80000, defense_rating = 80000, age = 0
  where id in ('00000000-0000-0000-0000-0000000838a1', '00000000-0000-0000-0000-0000000838b1');
insert into public.player_rewards (player_id, season, kind, league, unit)
  values ('00000000-0000-0000-0000-0000000838a1', 1, 'legacy_unit', 3, 38);
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000838a1', 838, 12, pg_temp.castle('[[1, 38, 2], [2, 0, 5]]')),
  ('00000000-0000-0000-0000-0000000838b1', 838, 12, pg_temp.castle('[[1, 38, 2], [2, 0, 5]]'));
select is((select count(*)::int from public.castles where player_id in ('00000000-0000-0000-0000-0000000838a1',
    '00000000-0000-0000-0000-0000000838b1')), 2, 'serwer zapisuje zamek z Harcownikiem bez reguły odblokowania');

-- ---- atak ----
set local role service_role;
select throws_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000838b1', null, 0::smallint, '[[38, 2], [0, 5]]', 1)$$,
  'P0001', 'bad_army', 'Harcownik bez odblokowania: bad_army');
select is((select count(*)::int from public.attacks where attacker_id = '00000000-0000-0000-0000-0000000838b1'),
  0, 'odrzucony start niczego nie zapisuje');
select lives_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000838a1', null, 0::smallint, '[[38, 2], [0, 5]]', 1)$$,
  'Harcownik z odblokowaniem przechodzi');
select lives_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000838b1', null, 0::smallint, '[[0, 5]]', 1)$$,
  'armia bez Harcownika przechodzi także bez odblokowania');
reset role;

-- wpis ataku z pominięciem begin_attack (właściciel tabeli): ta sama reguła
select throws_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army)
    values ('00000000-0000-0000-0000-0000000838a1', 0, 1, 1, 'abandoned', '[[38, 1], [38, 1]]')$$,
  'P0001', 'bad_army', 'dwa wpisy dziedzictwa w armii: bad_army');
select throws_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000838a1', 0, 1, 1, 'abandoned', '[[38, 1]]', 1101)$$,
  'P0001', 'unsupported_version', 'Harcownik ze starszą wersją symulacji: unsupported_version');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000838a1', 0, 1, 1, 'abandoned', '[[38, 1]]', 1200)$$,
  'Harcownik z wersją 1200 przechodzi');
select throws_ok(
  $$update public.attacks set sim_version = 1101
    where attacker_id = '00000000-0000-0000-0000-0000000838a1' and sim_version = 1200$$,
  'P0001', 'unsupported_version', 'starsza wersja zapisana przy zatwierdzeniu planu: unsupported_version');
select throws_ok(
  $$update public.attacks set sim_version = null
    where attacker_id = '00000000-0000-0000-0000-0000000838a1' and sim_version = 1200$$,
  'P0001', 'unsupported_version', 'zatwierdzenie planu z Harcownikiem bez wersji symulacji: unsupported_version');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000838b1', 0, 1, 1, 'abandoned', '[[0, 1]]', 1101)$$,
  'armia bez Harcownika ze starszą wersją przechodzi');

-- ---- zapis zamku przez gracza ----
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000000838a1');
select lives_ok($$select pg_temp.push('00000000-0000-0000-0000-0000000838a1', pg_temp.castle('[[1, 38, 2], [2, 0, 5]]'))$$,
  'gracz z odblokowaniem zapisuje zamek z Harcownikiem');
select pg_temp.as_player('00000000-0000-0000-0000-0000000838b1');
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000000838b1', pg_temp.castle('[[1, 38, 2], [2, 0, 5]]'))$$,
  'PT422', 'legacy_not_owned', 'oddział Harcownika bez odblokowania odrzucony');
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000000838b1', pg_temp.castle('[[2, 0, 5]]',
    '[{"unit": 38, "building_id": 2, "squad_id": 3, "duration_ms": 45000, "start_ms": 0}]'))$$,
  'PT422', 'legacy_not_owned', 'zlecenie szkolenia Harcownika bez odblokowania odrzucone');
select throws_ok($$insert into public.player_rewards (player_id, season, kind, league, unit)
    values ('00000000-0000-0000-0000-0000000838b1', 1, 'legacy_unit', 5, 38)$$, '42501', null,
  'gracz nie dopisze sobie odblokowania');
select throws_ok($$select private.legacy_unit_kinds()$$, '42501', null, 'gracz nie woła private.legacy_unit_kinds');
reset role;
set local role anon;
select throws_ok($$select private.legacy_unit_kinds()$$, '42501', null, 'anon nie woła private.legacy_unit_kinds');
reset role;
-- funkcje wyzwalaczy: bez EXECUTE dla graczy
select ok(not has_function_privilege('authenticated', 'private.attacks_check_legacy()', 'execute')
    and not has_function_privilege('anon', 'private.attacks_check_legacy()', 'execute')
    and not has_function_privilege('authenticated', 'private.check_castle_legacy()', 'execute')
    and not has_function_privilege('anon', 'private.check_castle_legacy()', 'execute'),
  'gracz i anon bez EXECUTE na funkcjach wyzwalaczy');

-- ---- serwer pisze stan zaufany ----
select pg_temp.as_server();
select lives_ok($$select pg_temp.push('00000000-0000-0000-0000-0000000838b1', pg_temp.castle('[[1, 38, 2], [2, 0, 5]]'))$$,
  'zapis serwera bez reguły odblokowania');

select * from finish();
rollback;
