-- Testy Cechów rzemieślniczych i Manufaktur (#1249, #1251, ADR 0209, migracja `*_guilds_manufactories.sql`), pgTAP.
-- Kryteria: G9 (epoka III, po G7) i G14 (epoka V, po G9) są w drzewku; z niższej epoki i bez wymagań odpadają. Serwer
-- skraca limit czasu budowy o 10% i 13% razem z perkiem Budowniczy (90%), tylko zamkowi, który ma te technologie;
-- obcy gracz nie zmienia cudzego zamku i nie woła funkcji. Te same liczby pilnuje `tests/test_build_time_techs.gd`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(23);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000001251'),  -- gracz A
  ('00000000-0000-0000-0000-00000000125b');  -- gracz B (obcy)

-- Zamek: Dwór `p_manor`, Wieża (3) na poziomie `p_tower` i technologie `p_extra` ponad przejścia do epoki V i G7.
create function pg_temp.castle(p_manor integer, p_tower integer, p_extra jsonb) returns jsonb language sql as $$
  select jsonb_build_object(
    'grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 4, 4), jsonb_build_array(2, 3, p_tower, 10, 10, 2, 2))),
    'research', jsonb_build_object('done',
      '["O1", "G1", "G18", "G19", "A38", "A45", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "G30", "G31", "G22", "G23", "G32", "G12", "G33", "G2", "G5", "G7"]'::jsonb || p_extra))
$$;
-- Epoka III: tylko technologie do epoki III i G7.
create function pg_temp.age_three(p_manor integer, p_extra jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 4, 4))),
    'research', jsonb_build_object('done',
      '["O1", "G1", "A2", "G18", "G19", "A43", "A7", "G4", "G6", "G2", "G5"]'::jsonb || p_extra))
$$;
grant execute on function pg_temp.castle(integer, integer, jsonb) to authenticated;

-- ---- drzewko i koszt ----
select is(private.tech_tree() -> 'G9', '[2, ["G7"]]'::jsonb, 'G9 w epoce III, wymaga G7');
select is(private.tech_tree() -> 'G14', '[4, ["G9"]]'::jsonb, 'G14 w epoce V, wymaga G9');
select is(private.research_tech_cost('G9'), array[3420, 1710, 1710, 0]::bigint[], 'G9 bez złota');
select is(private.research_tech_cost('G14'), array[48960, 24480, 24480, 0]::bigint[], 'G14 bez złota');
select is(private.castle_research_problem(pg_temp.age_three(10, '["G7", "G9"]')), 'research_age', 'G9 w epoce II odrzucona');
select is(private.castle_research_problem(pg_temp.age_three(11, '["G9"]')), 'research_locked', 'G9 bez G7 odrzucona');
select is(private.castle_research_problem(pg_temp.age_three(11, '["G7", "G9"]')), null, 'G9 w epoce III przechodzi');
select is(private.castle_research_problem(pg_temp.castle(20, 20, '["G9", "G14"]')), 'research_age', 'G14 w epoce IV odrzucona');
select is(private.castle_research_problem(pg_temp.castle(21, 20, '["G14"]')), 'research_locked', 'G14 bez G9 odrzucona');
select is(private.castle_research_problem(pg_temp.castle(21, 20, '["G9", "G14"]')), null, 'G14 w epoce V przechodzi');

-- ---- skrócenie ----
select is(private.build_time_cut(pg_temp.castle(21, 20, '[]')), 0, 'bez technologii 0');
select is(private.build_time_cut(pg_temp.castle(21, 20, '["G9"]')), 10, 'G9: 10%');
select is(private.build_time_cut(pg_temp.castle(21, 20, '["G9", "G14"]')), 13, 'G9 i G14: 13%');
select is(private.build_time_cut('{"research": {"active": {"code": "G9"}}}'), 0, 'G9 w trakcie badania: 0');
select ok(not has_function_privilege('authenticated', 'private.build_time_cut(jsonb)', 'EXECUTE'), 'gracz nie woła funkcji');

-- ---- limit czasu w zapisie ----
-- tylko wyzwalacz budynków: reszta reguł zapisu ma własne testy; ALTER cofa rollback na końcu
alter table public.castles disable trigger user;
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-000000001251', 1, 12, pg_temp.castle(21, 20, '["G9"]'));
alter table public.castles enable trigger castles_check_buildings;

-- Poprzedni zapis: Wieża 20 i technologie `p_done`, sprzed `p_percent`% czasu Wieży 21 minus `p_less`, bez kredytu.
create function pg_temp.before(p_done jsonb, p_percent numeric, p_less interval) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.castle(21, 20, p_done), build_credit_ms = 0,
    updated_at = now() + p_less - make_interval(secs => (private.build_time_ms(3, 21) * p_percent / 100000)::double precision)
  where player_id = '00000000-0000-0000-0000-000000001251';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000000001251", "role": "authenticated"}', true);

select pg_temp.before('["G9", "G14"]', 78.3, '0');
select lives_ok($$update public.castles set data = pg_temp.castle(21, 21, '["G9", "G14"]')
    where player_id = '00000000-0000-0000-0000-000000001251'$$, 'Budowniczy, Cechy i Manufaktury: 78,3% czasu przechodzi');
-- TOLERANCE = 5 minut
select pg_temp.before('["G9", "G14"]', 78.3, '6 minutes');
select throws_ok($$update public.castles set data = pg_temp.castle(21, 21, '["G9", "G14"]')
    where player_id = '00000000-0000-0000-0000-000000001251'$$, 'PT422', 'build_too_fast', 'szybciej niż 78,3% odrzucone');
select pg_temp.before('["G9"]', 81, '0');
select lives_ok($$update public.castles set data = pg_temp.castle(21, 21, '["G9"]')
    where player_id = '00000000-0000-0000-0000-000000001251'$$, 'Budowniczy i Cechy: 81% czasu przechodzi');
select pg_temp.before('["G9"]', 78.3, '0');
select throws_ok($$update public.castles set data = pg_temp.castle(21, 21, '["G9"]')
    where player_id = '00000000-0000-0000-0000-000000001251'$$, 'PT422', 'build_too_fast', 'z samą G9 limit to 81%');
select pg_temp.before('[]', 81, '0');
select throws_ok($$update public.castles set data = pg_temp.castle(21, 21, '[]')
    where player_id = '00000000-0000-0000-0000-000000001251'$$, 'PT422', 'build_too_fast', 'bez technologii limit dalej 90%');

-- ---- ciąg dwóch zapisów z kredytem po pierwszym (LEKCJE, L1) ----
-- Cofa tylko zegar poprzedniego zapisu; kredyt zostaje taki, jaki policzył serwer.
create function pg_temp.rewind(p_percent numeric, p_less interval) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set
    updated_at = now() + p_less - make_interval(secs => (private.build_time_ms(3, 21) * p_percent / 100000)::double precision)
  where player_id = '00000000-0000-0000-0000-000000001251';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;
select pg_temp.before('["G9", "G14"]', 40, '0');
-- pierwszy zapis: Wieża 21 dalej w budowie, 40% czasu przechodzi na kredyt
update public.castles set data = pg_temp.castle(21, 20, '["G9", "G14"]') || '{"queue": {"orders": [{"building_id": 2, "level": 21}]}}'
where player_id = '00000000-0000-0000-0000-000000001251';
select pg_temp.rewind(38.3, '6 minutes');
select throws_ok($$update public.castles set data = pg_temp.castle(21, 21, '["G9", "G14"]')
    where player_id = '00000000-0000-0000-0000-000000001251'$$, 'PT422', 'build_too_fast', 'dwa zapisy: razem poniżej 78,3% odrzucone');
select pg_temp.rewind(38.3, '0');
select lives_ok($$update public.castles set data = pg_temp.castle(21, 21, '["G9", "G14"]')
    where player_id = '00000000-0000-0000-0000-000000001251'$$, 'dwa zapisy: 40% i 38,3% czasu przechodzi');

-- ---- obcy gracz ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-00000000125b", "role": "authenticated"}', true);
select is_empty($$update public.castles set data = pg_temp.castle(21, 20, '["G9", "G14"]')
    where player_id = '00000000-0000-0000-0000-000000001251' returning player_id$$, 'obcy nie zmienia zamku');

select * from finish();
rollback;
