-- Testy Musztry (#1252, ADR 0219, migracja `*_drill.sql`), pgTAP.
-- Kryteria: U9 (epoka V, po U8) jest w drzewku; w epoce IV i bez U8 odpada; koszt ze wzoru bez złota; właściciel zapisuje
-- swój zamek, obcy gracz cudzego nie zmienia, a gracz nie woła funkcji serwera. Te same liczby pilnuje `tests/test_drill.gd`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(10);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000001252'),  -- gracz A
  ('00000000-0000-0000-0000-00000000125d');  -- gracz B (obcy)

-- Zamek z Dworem na poziomie `p_manor`, technologiami przejścia do epoki V i drogą do U8 oraz `p_extra`.
create function pg_temp.castle(p_manor integer, p_extra jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 4, 4))),
    'research', jsonb_build_object('done',
      '["O1", "G1", "G18", "G19", "A38", "A45", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "G30", "G31", "G22", "G23", "G32", "G12", "G33", "G2", "G5", "G7", "U1", "U3", "U5"]'::jsonb || p_extra))
$$;
grant execute on function pg_temp.castle(integer, jsonb) to authenticated;

select is(private.tech_tree() -> 'U9', '[4, ["U8"]]'::jsonb, 'U9 w epoce V, wymaga U8');
select is(private.research_tech_cost('U9'), array[19580, 14685, 63645, 0]::bigint[], 'U9 bez złota');
select is(private.research_tech_ms('U9')::bigint, 36000000::bigint, 'U9 trwa 10 godzin');
select is(private.castle_research_problem(pg_temp.castle(20, '["U8", "U9"]')), 'research_age', 'U9 w epoce IV odrzucona');
select is(private.castle_research_problem(pg_temp.castle(21, '["U9"]')), 'research_locked', 'U9 bez U8 odrzucona');
select is(private.castle_research_problem(pg_temp.castle(21, '["U8", "U9"]')), null, 'U9 w epoce V przechodzi');
select ok(not has_function_privilege('authenticated', 'private.tech_tree()', 'EXECUTE')
  and not has_function_privilege('authenticated', 'private.research_tech()', 'EXECUTE'), 'gracz nie woła funkcji');

-- ---- właściciel i obcy gracz (bez wyzwalaczy: reguły zapisu mają własne testy) ----
alter table public.castles disable trigger user;
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-000000001252', 1, 12, pg_temp.castle(21, '["U8"]'));
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-00000000125d", "role": "authenticated"}', true);
select is_empty($$update public.castles set data = pg_temp.castle(21, '["U8", "U9"]')
    where player_id = '00000000-0000-0000-0000-000000001252' returning player_id$$, 'obcy nie zmienia zamku');
select is_empty($$select 1 from public.castles where player_id = '00000000-0000-0000-0000-000000001252'$$, 'obcy nie czyta zamku');
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000000001252", "role": "authenticated"}', true);
select isnt_empty($$update public.castles set data = pg_temp.castle(21, '["U8", "U9"]')
    where player_id = '00000000-0000-0000-0000-000000001252' returning player_id$$, 'właściciel zapisuje swój zamek');

select * from finish();
rollback;
