-- Testy Kontrmin (#1263, ADR 0220, migracja `*_countermines.sql`), pgTAP.
-- Kryteria: O18 (epoka V, po O15) jest w drzewku; w epoce IV i bez O15 odpada; koszt ze wzoru bez złota; zadanie obrony 11
-- przechodzi tylko z O18, a 12 nigdy; obcy gracz nie zmienia cudzego zamku ani nie woła funkcji serwera. Te same liczby
-- pilnuje `tests/test_countermines.gd`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(13);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000001263'),  -- gracz A
  ('00000000-0000-0000-0000-00000000126b');  -- gracz B (obcy)

-- Zamek z Dworem na poziomie `p_manor`, wszystkimi technologiami drzewka do epoki IV i z `p_extra`.
create function pg_temp.castle(p_manor integer, p_extra jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 4, 4))),
    'research', jsonb_build_object('done', (select jsonb_agg(k) from jsonb_each(private.tech_tree()) t(k, v)
      where (v -> 0)::integer < 4) || p_extra))
$$;

-- Obrona: oddział 1 z zadaniem `p_task`, w zamku z technologiami `p_done`.
create function pg_temp.defense(p_task integer, p_done jsonb) returns jsonb language sql as $$
  select jsonb_build_object('recruitment', '{"squads": [[1, 58, 2]]}'::jsonb, 'research', jsonb_build_object('done', p_done),
    'defense', jsonb_build_object('orders', jsonb_build_array(jsonb_build_array(1, p_task, 30, 31, '[]'::jsonb))))
$$;

select is(private.tech_tree() -> 'O18', '[4, ["O15"]]'::jsonb, 'O18 w epoce V, wymaga O15');
select is(private.research_tech_cost('O18'), array[41470, 69120, 27645, 0]::bigint[], 'O18 bez złota');
select is(private.research_tech_ms('O18')::bigint, 54000000::bigint, 'O18 trwa 15 h');
select is(private.castle_research_problem(pg_temp.castle(20, '["O15", "O18"]')), 'research_age', 'O18 w epoce IV odrzucona');
select is(private.castle_research_problem(pg_temp.castle(21, '["O18"]')), 'research_locked', 'O18 bez O15 odrzucona');

select ok(private.defense_order_ok('[1, 11, 30, 44]', '{1}'), 'zadanie 11 (Kontrminy) przyjęte');
select ok(not private.defense_order_ok('[1, 12, 30, 44]', '{1}'), 'zadanie 12 odrzucone');
select is(private.defense_problem(pg_temp.defense(11, '["O15", "O18"]')), null, 'Kontrminy z O18 przechodzą');
select is(private.defense_problem(pg_temp.defense(11, '["O15"]')), 'bad_defense', 'Kontrminy bez O18 odrzucone');
select is(private.defense_problem(pg_temp.defense(0, '[]')), null, 'Obrona odcinka bez technologii przechodzi');

-- ---- obcy gracz i funkcje serwera ----
alter table public.castles disable trigger user;
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-000000001263', 1, 12, pg_temp.defense(0, '["O15", "O18"]'));
alter table public.castles enable trigger user;
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-00000000126b", "role": "authenticated"}', true);
select is_empty($$update public.castles set data = '{}'::jsonb
    where player_id = '00000000-0000-0000-0000-000000001263' returning player_id$$, 'obcy nie zmienia zamku');
select throws_ok($$select private.defense_problem('{}')$$, '42501', null, 'gracz nie wywoła defense_problem');
select throws_ok($$select private.defense_order_ok('[1, 11, 30, 44]', '{1}')$$, '42501', null,
  'gracz nie wywoła defense_order_ok');
reset role;

select * from finish();
rollback;
