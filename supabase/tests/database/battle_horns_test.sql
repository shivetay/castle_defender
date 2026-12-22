-- Testy Rogów bojowych (#1250, ADR 0215, migracja `*_battle_horns.sql`), pgTAP.
-- Kryteria: U4 (epoka II, po U1) jest w drzewku; w epoce I i bez U1 odpada; koszt ze wzoru bez złota; obcy gracz nie
-- zmienia cudzego zamku. Te same liczby pilnuje `tests/test_battle_horns.gd`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(7);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000001250'),  -- gracz A
  ('00000000-0000-0000-0000-00000000125c');  -- gracz B (obcy)

-- Zamek z Dworem na poziomie `p_manor` i technologiami przejścia do epoki II oraz `p_extra`.
create function pg_temp.castle(p_manor integer, p_extra jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 4, 4))),
    'research', jsonb_build_object('done', '["O1", "G1", "A2", "G18", "G19", "A43", "A7"]'::jsonb || p_extra))
$$;
grant execute on function pg_temp.castle(integer, jsonb) to authenticated;

select is(private.tech_tree() -> 'U4', '[1, ["U1"]]'::jsonb, 'U4 w epoce II, wymaga U1');
select is(private.research_tech_cost('U4'), array[250, 185, 815, 0]::bigint[], 'U4 bez złota');
select is(private.research_tech_ms('U4')::bigint, 2790000::bigint, 'U4 trwa 46,5 minuty');
select is(private.castle_research_problem(pg_temp.castle(5, '["U1", "U4"]')), 'research_age', 'U4 w epoce I odrzucona');
select is(private.castle_research_problem(pg_temp.castle(6, '["U4"]')), 'research_locked', 'U4 bez U1 odrzucona');
select is(private.castle_research_problem(pg_temp.castle(6, '["U1", "U4"]')), null, 'U4 w epoce II przechodzi');

-- ---- obcy gracz ----
alter table public.castles disable trigger user;
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-000000001250', 1, 12, pg_temp.castle(6, '["U1"]'));
alter table public.castles enable trigger user;
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-00000000125c", "role": "authenticated"}', true);
select is_empty($$update public.castles set data = pg_temp.castle(6, '["U1", "U4"]')
    where player_id = '00000000-0000-0000-0000-000000001250' returning player_id$$, 'obcy nie zmienia zamku');

select * from finish();
rollback;
