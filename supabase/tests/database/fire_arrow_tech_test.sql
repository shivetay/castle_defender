-- Testy O34 Strzały zapalające (ADR 0246, migracja `*_fire_arrow_tech.sql`), pgTAP: epoka II, wymaganie A42, koszt i czas.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(7);

create function pg_temp.c(p_manor integer, p_done jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 4, 4))),
    'research', jsonb_build_object('done', '["O1", "G1", "A2", "G18", "G19", "A43", "A7", "G4"]'::jsonb || p_done))
$$;

select is(private.castle_research_problem(pg_temp.c(6, '["A42", "O34"]')), null, 'epoka II z A42');
select is(private.castle_research_problem(pg_temp.c(6, '["O34"]')), 'research_locked', 'bez A42 odrzucona');
select is(private.castle_research_problem(pg_temp.c(5, '["A42", "O34"]')), 'research_age', 'epoka I odrzucona');
select is(private.castle_research_problem(jsonb_set(pg_temp.c(6, '["A42", "O34"]'), '{research,levels}', '{"O34": 2}')),
  'bad_research_level', 'bez poziomów');
select is(private.research_spend(pg_temp.c(6, '["A42"]'), pg_temp.c(6, '["A42", "O34"]')), '{405, 675, 270, 0}'::bigint[], 'koszt');
select is(private.research_need_ms(array['A42'], array['A42', 'O34']), 3060000::numeric, 'czas 51 minut');
select ok(not has_function_privilege('authenticated', 'private.research_tech()', 'EXECUTE'), 'gracz nie woła tabeli kosztów');

select * from finish();
rollback;
