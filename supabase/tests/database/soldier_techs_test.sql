-- Testy A67 Ostrzenie broni i A68 Wzmocnione pancerze (ADR 0244, migracja `*_soldier_techs.sql`), pgTAP.
-- Kryteria: poziom na epokę z własnym kosztem, `launch_attack` bierze poziomy atakującego z jego zamku na serwerze,
-- a kolumna `attacker_techs` przyjmuje tylko znane wpisy. Obrażenia i HP sprawdza `tests/test_soldier_techs.gd`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(12);

create function pg_temp.r(p_research jsonb) returns jsonb language sql as $$
  select jsonb_build_object('research', p_research)
$$;

-- ---- poziomy i koszt ----
select is(private.research_age_leveled(), array['A67', 'A68', 'O33', 'G36'], 'technologie z poziomem na epokę');
select is(private.castle_research_problem(pg_temp.r('{"done": ["A67", "A68"]}')), null, 'poziom 1 w epoce I');
select is(private.castle_research_problem(pg_temp.r('{"done": ["A67"], "levels": {"A67": 2}}')), 'bad_research_level',
  'poziom 2 w epoce I odrzucony');
select is(private.research_spend(pg_temp.r('{"done": []}'), pg_temp.r('{"done": ["A67"]}')), '{90, 30, 80, 0}'::bigint[],
  'A67 poziom 1');
select is(private.research_spend(pg_temp.r('{"done": ["A68"]}'), pg_temp.r('{"done": ["A68"], "levels": {"A68": 2}}')),
  '{405, 135, 360, 0}'::bigint[], 'A68 poziom 2');
select is(private.research_step_cost('O33', 2), '{270, 450, 180, 0}'::bigint[], 'O33 bez zmian');

-- ---- launch_attack: poziomy z zamku na serwerze ----
insert into auth.users (id) values ('00000000-0000-0000-0000-0000002443a1'), ('00000000-0000-0000-0000-0000002443b1');
update public.players set attack_rating = 62440, defense_rating = 62440, age = 0 where id in ('00000000-0000-0000-0000-0000002443a1', '00000000-0000-0000-0000-0000002443b1');
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data)
select t.id, 2443, 8, jsonb_build_object(
  'profile', jsonb_build_object('castle_name', 'Gród'),
  'grid', jsonb_build_object('buildings', '[[1, 5, 3, 30, 30, 2, 2], [2, 18, 3, 36, 30, 2, 2], [9, 18, 2, 50, 50, 2, 2], [3, 16, 1, 40, 30, 2, 2]]'::jsonb),
  'economy', jsonb_build_object('amounts', jsonb_build_array(1000, 1000, 1000, 100)),
  'research', '{"done": ["A1", "A67", "A68", "O33"]}'::jsonb,
  'recruitment', jsonb_build_object('squads', '[[1, 0, 10], [2, 0, 10]]'::jsonb),
  'scout', jsonb_build_object('reports', '[]'::jsonb))
from (values ('00000000-0000-0000-0000-0000002443a1'::uuid), ('00000000-0000-0000-0000-0000002443b1'::uuid)) t(id);
set local session_replication_role = origin;

set local role service_role;
create temp table started on commit drop as
  select * from public.begin_attack('00000000-0000-0000-0000-0000002443a1', '00000000-0000-0000-0000-0000002443b1', null, '[[0, 10], [0, 10]]', 31);
reset role;
-- poziom 2 potrzebuje epoki II, a begin_attack sprawdza zamek, więc dopisujemy go po starcie i bez wyzwalaczy: test sprawdza
-- tylko, co launch_attack przekazuje do bitwy
set local session_replication_role = replica;
update public.castles set data = jsonb_set(data, '{research,levels}', '{"A67": 2}')
  where player_id = '00000000-0000-0000-0000-0000002443a1';
set local session_replication_role = origin;
set local role service_role;
create temp table launched on commit drop as
  select * from public.launch_attack('00000000-0000-0000-0000-0000002443a1', (select attack_id from started),
    '[{"squad": 1, "manoeuvre": 0, "target": [-1, -1], "waypoints": [], "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]',
    null::integer, null::integer);
select is((select techs from launched), array['A1', 'A67', 'A68', 'A67:2'], 'kody i poziomy z zamku, bez O33');
select is((select attacker_techs from public.attacks where id = (select attack_id from started)),
  array['A1', 'A67', 'A68', 'A67:2'], 'zapisane w ataku do powtórki i weryfikacji');
reset role;

select throws_ok(format($$update public.attacks set attacker_techs = array['A67', 'A67:7'] where id = %L$$,
    (select attack_id from started)), '23514', null, 'poziom 7 odrzucony');
select lives_ok(format($$update public.attacks set attacker_techs = array['A1', 'A2', 'A7', 'A67', 'A68', 'A1:5', 'A2:5',
    'A67:6', 'A68:6'] where id = %L$$, (select attack_id from started)), 'pełny zestaw: 5 kodów i 4 poziomy');

-- ---- uprawnienia ----
select ok(not (has_function_privilege('authenticated', f, 'EXECUTE') or has_function_privilege('anon', f, 'EXECUTE')),
  'gracz nie woła ' || f)
from unnest(array['private.research_age_leveled()',
  'public.launch_attack(uuid, uuid, jsonb, integer, integer, smallint, smallint)']) f;

select * from finish();
rollback;
