-- Testy inżynierów epoki VI (#1090, ADR 0235, migracja `*_powder_miner_pontoneer.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer zna 65 rodzajów jednostek, A33 Miny prochowe (epoka VI, wymaga A32) i A34 Mosty pontonowe (epoka VI, wymaga
-- A16). Minier (63) i Pontonier (64) to inżynierowie (klasa -1) ze Sztabu (68), utrzymanie 2, szkolenie 100 s, siła obrony 0.
-- Minier: 20 żywności, 5 żelaza (23) i 10 prochu (35), udźwig 0. Pontonier: 20 żywności, 40 drewna i 2 liny (37), udźwig 5,
-- pomocnik każdego oddziału poza Wozem. A33 i A34 w epoce V to `research_age`, bez wymaganego badania `research_locked`. Bez
-- towarów zapis odpada (`unit_no_goods`), zamek epoki V dostaje `unit_age`, a bez badania `unit_locked`,
-- a bez Sztabu `unit_no_building`. Pontonier nie ma rozkazu (`bad_plan`). Atak z nimi i wersją
-- symulacji poniżej 3000 to `unsupported_version`. Te same liczby liczy `tests/test_age_six_engineers.gd`. Właściciel zapisuje
-- swój zamek, obcy gracz cudzego nie zmieni, a gracz nie woła funkcji serwera. Testy biegną też na projekcie w chmurze,
-- w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(66);

-- Epoki V i VI są zamknięte dla graczy (`private.open_ages`, #1084, ADR 0182), a ten test sprawdza ich treść: otwiera je
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 6';

-- ---- drzewko i koszt badań ----
select is(private.tech_tree() -> 'A33', '[5, ["A32"]]'::jsonb, 'A33 Miny prochowe: epoka VI, wymaga A32');
select is(private.tech_tree() -> 'A34', '[5, ["A16"]]'::jsonb, 'A34 Mosty pontonowe: epoka VI, wymaga A16');
select ok(private.tech_tree() ? 'G16', 'badania z poprzedniej wersji drzewka zostają');
select ok(not (private.tech_tree() ? 'S8'), 'usunięta S8 nie wraca');
select is(private.research_tech_cost('A33'), '{217725, 72575, 193535, 0}'::bigint[], 'koszt A33, bez złota');
select is(private.research_tech_cost('A34'), '{207360, 69120, 184320, 0}'::bigint[], 'koszt A34, bez złota');
select is(private.research_need_ms('{}', '{A33}'), 56160000::numeric, 'A33 trwa 15 h 36 min');
select is(private.research_need_ms('{}', '{A34}'), 52920000::numeric, 'A34 trwa 14 h 42 min');
select ok(not (array['A33', 'A34'] && private.research_doctrines() or array['A33', 'A34'] && private.research_leveled()),
  'A33 i A34 nie są doktrynami');

-- p_codes i wszystkie ich wymagania z drzewka
create function pg_temp.done(p_codes text[]) returns jsonb language sql security definer set search_path = '' as $$
  with recursive need(code) as (
    select unnest(p_codes)
    union
    select r.v from need n, jsonb_array_elements_text(private.tech_tree() -> n.code -> 1) r(v))
  select jsonb_agg(code order by code collate "C") from need
$$;
-- wszystko, czego potrzebuje zamek epoki VI ze Sztabem i inżynierami
create function pg_temp.all_done() returns jsonb language sql as
  $$select pg_temp.done('{O1, G1, A7, G30, G6, G31, A12, G32, O14, G33, O19, G15, A33, A34}')$$;
grant execute on function pg_temp.done(text[]), pg_temp.all_done() to authenticated;
-- wiersz z Dworem na poziomie `p_manor` i technologiami `p_done`
create function pg_temp.study(p_manor integer, p_done jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2))),
    'research', jsonb_build_object('done', p_done))
$$;
select is(private.castle_research_problem(pg_temp.study(26, pg_temp.all_done())), null, 'A33 i A34 w epoce VI z wymaganiami przechodzą');
select is(private.castle_research_problem(pg_temp.study(25, pg_temp.all_done() - 'A34')), 'research_age', 'A33 w epoce V odrzucona');
select is(private.castle_research_problem(pg_temp.study(25, pg_temp.all_done() - 'A33')), 'research_age', 'A34 w epoce V odrzucona');
select is(private.castle_research_problem(pg_temp.study(26, pg_temp.all_done() - 'A32')), 'research_locked', 'A33 bez A32 odrzucona');
select is(private.castle_research_problem(pg_temp.study(26, pg_temp.all_done() - 'A32' - 'A33' - 'A16')), 'research_locked', 'A34 bez A16 odrzucona');

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (Minier 63 i Pontonier 64)');
select is((select array_agg(private.unit_class(u) order by u) from generate_series(63, 64) u), '{-1, -1}'::integer[], 'inżynierowie bez klasy');
select is((select array_agg(private.unit_carry(u) order by u) from generate_series(63, 64) u), '{0, 5}'::integer[], 'udźwig 0 i 5');
select is((select array_agg(private.unit_upkeep(u) order by u) from generate_series(63, 64) u), '{2, 2}'::integer[],
  'utrzymanie 2 żywności na godzinę');
select is((select array_agg(private.train_ms(u, 1) order by u) from generate_series(63, 64) u), '{100000, 100000}'::bigint[],
  'szkolenie 100 s na poziomie 1');
select is(private.unit_res_cost(63), '{0, 0, 20, 0}'::bigint[], 'Minier: 20 żywności');
select is(private.unit_res_cost(64), '{40, 0, 20, 0}'::bigint[], 'Pontonier: 20 żywności i 40 drewna');
select is(private.unit_goods_cost(63), '{"23": 5, "35": 10}'::jsonb, 'Minier: żelazo i proch');
select is(private.unit_goods_cost(64), '{"37": 2}'::jsonb, 'Pontonier: 2 liny');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_goods_cost(62), '{"48": 1}'::jsonb, 'Dobosz bez zmian');
select is(private.unit_rules() -> 63, '[5, "A33", 68]'::jsonb, 'Minier: epoka VI, A33, Sztab');
select is(private.unit_rules() -> 64, '[5, "A34", 68]'::jsonb, 'Pontonier: epoka VI, A34, Sztab');
select is(private.unit_rules() -> 62, '[5, "A59", 68]'::jsonb, 'Dobosz dalej ze Sztabu');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 63, 10], [2, 64, 10]]}}', null), 0, 'inżynierowie epoki VI nie bronią');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 65, 10]]}}', null), 0, 'rodzaj spoza tablicy: 0');

-- ---- pomocnik ----
select ok(private.helper_fits(64, 0) and private.helper_fits(64, 2) and private.helper_fits(64, 63), 'Pontonier przy ludziach');
select ok(private.helper_fits(64, 11) and private.helper_fits(64, 27) and private.helper_fits(64, 47), 'Pontonier przy taranie, wieży i dziale');
select ok(not private.helper_fits(64, 15), 'Pontonier nie przy Wozie');
select ok(not private.helper_fits(64, 20) and not private.helper_fits(20, 64) and not private.helper_fits(64, 64), 'pomocnik nie ma pomocnika');
select ok(not private.helper_fits(63, 0), 'Minier nie jest pomocnikiem');
select ok(private.helper_fits(22, 63) and not private.helper_fits(20, 11), 'Kot przy Minierze, a Cieśla dalej nie przy taranie');
select ok(private.army_waves_ok('[[11, 1], [64, 1], [63, 2]]', '{3}', 2), 'Pontonier poza limitem oddziałów');
select ok(not private.army_waves_ok('[[11, 1], [64, 2]]', '{2}', 2), 'najwyżej 1 Pontonier na oddział');
select ok(not private.army_waves_ok('[[64, 1], [11, 1]]', '{2}', 2), 'Pontonier nie stoi na początku fali');

-- ---- reguły armii w zapisie ----
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), jsonb_build_array(2, 68, p_manor, 10, 10, 2, 2))),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(26, pg_temp.all_done(), '[[1, 63, 1], [2, 64, 1]]')), null::text,
  'inżynierowie w epoce VI przechodzą');
select is(private.castle_army_problem(pg_temp.army(26, pg_temp.all_done() - 'A33', '[[1, 63, 1]]')), 'unit_locked', 'Minier bez A33 odrzucony');
select is(private.castle_army_problem(pg_temp.army(26, pg_temp.all_done() - 'A34', '[[1, 64, 1]]')), 'unit_locked', 'Pontonier bez A34 odrzucony');
select is(private.castle_army_problem(pg_temp.army(25, pg_temp.all_done(), '[[1, 63, 1]]')), 'unit_age', 'Minier w epoce V odrzucony');
select is(private.castle_army_problem(pg_temp.army(25, pg_temp.all_done(), '[[1, 64, 1]]')), 'unit_age', 'Pontonier w epoce V odrzucony');

-- ---- atak: wersja symulacji ----
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a9001'),
  ('00000000-0000-0000-0000-0000000a9002');
select throws_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000a9001', 0, 1, 1, 'abandoned', '[[63, 1], [0, 5]]', 2900)$$,
  'P0001', 'unsupported_version', 'Minier ze starszą wersją symulacji: unsupported_version');
select throws_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000a9001', 0, 1, 1, 'abandoned', '[[0, 5], [64, 1]]', 2900)$$,
  'P0001', 'unsupported_version', 'Pontonier ze starszą wersją symulacji: unsupported_version');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000a9001', 0, 1, 1, 'abandoned', '[[63, 1], [64, 1]]', 3000)$$,
  'inżynierowie z wersją 3000 przechodzi');
select throws_ok(
  $$update public.attacks set sim_version = null
    where attacker_id = '00000000-0000-0000-0000-0000000a9001' and sim_version = 3000$$,
  'P0001', 'unsupported_version', 'zatwierdzenie planu bez wersji symulacji: unsupported_version');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000a9002', 0, 1, 1, 'abandoned', '[[53, 1], [0, 5]]', 2900)$$,
  'armia bez inżynierów epoki VI ze starszą wersją przechodzi');

-- ---- rozkazy: Minier ma, Pontonier (pomocnik) nie ----
create function pg_temp.order_for(p_squad integer) returns text language plpgsql as $$
begin
  insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version, orders)
  values ('00000000-0000-0000-0000-0000000a9001', 0, 1, 1, 'abandoned', '[[63, 1], [64, 1]]', 3000, jsonb_build_array(jsonb_build_object(
    'squad', p_squad, 'manoeuvre', 0, 'target', '[-1, -1]'::jsonb, 'waypoints', '[]'::jsonb, 'start', 0, 'start_value', 0, 'retreat', 0,
    'flank_left', true)));
  return 'ok';
exception when others then
  return sqlerrm;
end;
$$;
select is(pg_temp.order_for(1), 'ok', 'rozkaz Miniera przechodzi');
select is(pg_temp.order_for(2), 'bad_plan', 'rozkaz Pontoniera odrzucony');

-- ---- zapis zamku przez gracza: właściciel tak, obcy nie ----
-- Bilans surowców ma własny test (`economy_growth_test.sql`); tu każdy zapis dostaje kredyt bez limitu.
create function pg_temp.economy_free() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' and tg_when = 'BEFORE' then
    new.economy_credit := '{1000000000, 1000000000, 1000000000, 1000000000}';
    return new;
  end if;
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set economy_credit = '{1000000000, 1000000000, 1000000000, 1000000000}',
    hide_credit = '{1000000000, 1000000000, 1000000000, 1000000000}' where player_id = new.player_id;
  perform set_config('session_replication_role', 'origin', true);
  return null;
end;
$$;
create trigger castles_economy_free before insert on public.castles
  for each row execute function pg_temp.economy_free();
create trigger castles_economy_free_after after insert or update of data on public.castles
  for each row execute function pg_temp.economy_free();

-- Zamek epoki VI: Dwór i Sztab VI.1, badania do A33 i A34, oddziały `p_squads` i zapas 49 towarów z {towar: ilość}.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 26, 30, 30, 2, 2], [2, 68, 26, 10, 10, 2, 2]]}'::jsonb,
    'research', jsonb_build_object('done', pg_temp.all_done()),
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts',
      to_jsonb(array(select coalesce((p_goods ->> g::text)::integer, 0) from generate_series(0, 48) g order by g))))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb) to authenticated;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (stan zaufany).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.castle('[]', p_goods) where player_id = '00000000-0000-0000-0000-0000000a9001';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;
create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a9001';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

-- konto sprzed 600 dni: zabudowa do Dworu VI i badania z czasu gry
update public.players set created_at = now() - interval '600 days' where id = '00000000-0000-0000-0000-0000000a9001';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a9002', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a9001", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a9001', 77, 8, pg_temp.castle('[]', '{}'))$$,
  'gracz zakłada zamek epoki VI ze Sztabem, A33 i A34');
reset role;
-- w zbrojowni proch i żelazo na 1 Miniera i liny na 1 Pontoniera
select pg_temp.server_goods('{"23": 5, "35": 10, "37": 2}');
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 63, 2]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a9001'$$, 'PT422', 'unit_no_goods', '2 Minierów z prochem na jednego odrzuconych');
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 64, 2]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a9001'$$, 'PT422', 'unit_no_goods', '2 Pontonierów z linami na jednego odrzuconych');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 63, 1], [2, 64, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a9001'$$, 'Minier i Pontonier z kompletem towarów w zbrojowni przechodzą');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000a9001'),
  '[[1, 63, 1], [2, 64, 1]]'::jsonb, 'oddziały zapisane');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 64, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a9002' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.tech_tree()$$, '42501', null, 'gracz nie wywoła tech_tree');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.attacks_check_age_six_engineers()$$, '42501', null, 'gracz nie wywoła funkcji wyzwalacza');
reset role;
-- żywy zapis bez A33: serwer trzyma zamek bez tej technologii, z towarami na 1 Miniera
create function pg_temp.without_a33(p_squads jsonb, p_goods jsonb) returns jsonb language sql as
  $$select jsonb_set(pg_temp.castle(p_squads, p_goods), '{research,done}', pg_temp.all_done() - 'A33')$$;
grant execute on function pg_temp.without_a33(jsonb, jsonb) to authenticated;
select set_config('session_replication_role', 'replica', true);
update public.castles set data = pg_temp.without_a33('[]', '{"23": 5, "35": 10}')
  where player_id = '00000000-0000-0000-0000-0000000a9001';
select set_config('session_replication_role', 'origin', true);
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.without_a33('[[1, 63, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a9001'$$, 'PT422', 'unit_locked', 'zapis z Minierem bez A33 odrzucony');
reset role;
-- ten sam zamek z Kwaterami zamiast Sztabu: towary i badania są, ale nie ma kto szkolić
create function pg_temp.barracks_castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as
  $$select jsonb_set(pg_temp.castle(p_squads, p_goods), '{grid, buildings, 1}', '[2, 18, 26, 10, 10, 2, 2]')$$;
grant execute on function pg_temp.barracks_castle(jsonb, jsonb) to authenticated;
select set_config('session_replication_role', 'replica', true);
update public.castles set data = pg_temp.barracks_castle('[]', '{"23": 5, "35": 10, "37": 2}')
  where player_id = '00000000-0000-0000-0000-0000000a9001';
select set_config('session_replication_role', 'origin', true);
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.barracks_castle('[[1, 63, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a9001'$$, 'PT422', 'unit_no_building', 'Minier bez Sztabu odrzucony');
select throws_ok($$update public.castles set data = pg_temp.barracks_castle('[[1, 64, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a9001'$$, 'PT422', 'unit_no_building', 'Pontonier bez Sztabu odrzucony');
reset role;
-- bez logowania też nic
set local role anon;
select throws_ok($$select private.tech_tree()$$, '42501', null, 'anon nie wywoła tech_tree');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'anon nie wywoła unit_rules');
select throws_ok($$select private.attacks_check_age_six_engineers()$$, '42501', null, 'anon nie wywoła funkcji wyzwalacza');
reset role;

select * from finish();
rollback;
