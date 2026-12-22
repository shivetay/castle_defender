-- Testy Drugiego placu budowy (#1250, ADR 0216, migracja `*_second_site.sql`), pgTAP.
-- Kryteria: U6 (epoka III, po U4) jest w drzewku; dwa razy szybsze budowy i dodatkowe zlecenie przechodzą tylko z U6 w
-- zapisie, a szybsze niż dwie naraz odpadają także z nim; kredyt obejmuje obie budowy w ciągu zapisów (LEKCJE, L1);
-- reklama liczy budowę, której zostało więcej; obcy gracz nie zmienia zamku. Te same liczby: `tests/test_second_site.gd`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(26);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000001260'),  -- gracz A
  ('00000000-0000-0000-0000-00000000126b');  -- gracz B (obcy)

-- Zamek epoki III: Dwór `p_manor`, dwie Wieże (3) na poziomach `p_a` i `p_b`, technologie `p_extra` ponad przejścia.
create function pg_temp.castle(p_manor integer, p_a integer, p_b integer, p_extra jsonb) returns jsonb language sql as $$
  select jsonb_build_object(
    'grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 4, 4),
      jsonb_build_array(2, 3, p_a, 10, 10, 2, 2), jsonb_build_array(3, 3, p_b, 14, 10, 2, 2))),
    'research', jsonb_build_object('done',
      '["O1", "G1", "A2", "G18", "G19", "A43", "A7", "G4", "G6", "U1"]'::jsonb || p_extra))
$$;
-- Kolejka z `p_count` zleceniami Wież na poziom 11 (id 2 i 3 na zmianę).
create function pg_temp.orders(p_count integer) returns jsonb language sql as $$
  select jsonb_build_object('queue', jsonb_build_object('orders',
    (select jsonb_agg(jsonb_build_object('building_id', 2 + (n - 1) % 2, 'level', 11) order by n) from generate_series(1, p_count) n)))
$$;
grant execute on function pg_temp.castle(integer, integer, integer, jsonb), pg_temp.orders(integer) to authenticated;

-- ---- drzewko i koszt ----
select is(private.tech_tree() -> 'U6', '[2, ["U4"]]'::jsonb, 'U6 w epoce III, wymaga U4');
select is(private.research_tech_cost('U6'), array[3240, 2430, 10530, 0]::bigint[], 'U6 ×3, bez złota');
select is(private.research_tech_ms('U6')::bigint, 36720000::bigint, 'U6 trwa 10 h 12 min');
select is(private.castle_research_problem(pg_temp.castle(10, 10, 10, '["U4", "U6"]')), 'research_age', 'U6 w epoce II odrzucona');
select is(private.castle_research_problem(pg_temp.castle(11, 10, 10, '["U6"]')), 'research_locked', 'U6 bez U4 odrzucona');
select is(private.castle_research_problem(pg_temp.castle(11, 10, 10, '["U4", "U6"]')), null, 'U6 w epoce III przechodzi');

-- ---- place i miejsca w kolejce ----
select is(private.builders(pg_temp.castle(11, 10, 10, '["U4"]')), 1, 'bez U6 jeden plac');
select is(private.builders(pg_temp.castle(11, 10, 10, '["U4", "U6"]')), 2, 'z U6 dwa place');
select is(private.builders('{"research": {"active": {"code": "U6"}}}'), 1, 'U6 w trakcie badania: jeden plac');
select ok(not has_function_privilege('authenticated', 'private.builders(jsonb)', 'EXECUTE'), 'gracz nie woła funkcji');
select is(private.castle_buildings_problem(pg_temp.castle(11, 10, 10, '["U4"]') || pg_temp.orders(5)), 'queue_full',
  'bez U6 piąte zlecenie odrzucone');
select is(private.castle_buildings_problem(pg_temp.castle(11, 10, 10, '["U4", "U6"]') || pg_temp.orders(5)), null,
  'z U6 mieści się pięć');
select is(private.castle_buildings_problem(pg_temp.castle(11, 10, 10, '["U4", "U6"]') || pg_temp.orders(6)), 'queue_full',
  'z U6 szóste odrzucone');
select is(private.queue_running_ms(pg_temp.castle(11, 10, 10, '["U4"]') || pg_temp.orders(2)), private.build_time_ms(3, 11)::bigint,
  'bez U6 w toku jest jedno zlecenie');
select is(private.queue_running_ms(pg_temp.castle(11, 10, 10, '["U4", "U6"]') || pg_temp.orders(3)),
  2 * private.build_time_ms(3, 11)::bigint, 'z U6 w toku są dwa zlecenia');

-- ---- limit czasu w zapisie ----
-- tylko wyzwalacz budynków: reszta reguł zapisu ma własne testy; ALTER cofa rollback na końcu
alter table public.castles disable trigger user;
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-000000001260', 1, 12, pg_temp.castle(11, 10, 10, '["U4"]'));
alter table public.castles enable trigger castles_check_buildings;

-- Cofa zegar poprzedniego zapisu o `p_percent`% czasu Wieży 11 minus `p_less`. Bez `p_data` zostaje zapis i kredyt.
create function pg_temp.before(p_data jsonb, p_percent numeric, p_less interval) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = coalesce(p_data, data), build_credit_ms = case when p_data is null then build_credit_ms else 0 end,
    updated_at = now() + p_less - make_interval(secs => (private.build_time_ms(3, 11) * p_percent / 100000)::double precision)
  where player_id = '00000000-0000-0000-0000-000000001260';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;
create function pg_temp.save(p_data jsonb) returns void language sql as $$
  update public.castles set data = p_data where player_id = '00000000-0000-0000-0000-000000001260'
$$;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000000001260", "role": "authenticated"}', true);

-- BUILDER_TIME_PERCENT = 90: dwie Wieże naraz trwają 90% czasu jednej
select pg_temp.before(pg_temp.castle(11, 10, 10, '["U4", "U6"]'), 90, '0');
select lives_ok($$select pg_temp.save(pg_temp.castle(11, 11, 11, '["U4", "U6"]'))$$, 'z U6 dwie budowy w czasie jednej');
select pg_temp.before(pg_temp.castle(11, 10, 10, '["U4", "U6"]'), 90, '6 minutes');
select throws_ok($$select pg_temp.save(pg_temp.castle(11, 11, 11, '["U4", "U6"]'))$$, 'PT422', 'build_too_fast',
  'szybciej niż dwie naraz odrzucone');
select pg_temp.before(pg_temp.castle(11, 10, 10, '["U4"]'), 90, '0');
select throws_ok($$select pg_temp.save(pg_temp.castle(11, 11, 11, '["U4"]'))$$, 'PT422', 'build_too_fast',
  'bez U6 dwie budowy naraz odrzucone');
select pg_temp.before(pg_temp.castle(11, 10, 10, '["U4"]'), 90, '0');
select lives_ok($$select pg_temp.save(pg_temp.castle(11, 11, 11, '["U4", "U6"]'))$$, 'zapis, w którym U6 się skończyło, liczy oba place');

-- ---- ciąg dwóch zapisów z kredytem po pierwszym (LEKCJE, L1) ----
select pg_temp.before(pg_temp.castle(11, 10, 10, '["U4", "U6"]'), 50, '0');
select pg_temp.save(pg_temp.castle(11, 10, 10, '["U4", "U6"]') || pg_temp.orders(2));
select is((select build_credit_ms from public.castles where player_id = '00000000-0000-0000-0000-000000001260'),
  private.build_time_ms(3, 11)::bigint, 'kredyt: po 50% z obu budów');
select pg_temp.before(null, 40, '6 minutes');
select throws_ok($$select pg_temp.save(pg_temp.castle(11, 11, 11, '["U4", "U6"]'))$$, 'PT422', 'build_too_fast',
  'dwa zapisy: razem poniżej 90% odrzucone');
select pg_temp.before(null, 40, '0');
select lives_ok($$select pg_temp.save(pg_temp.castle(11, 11, 11, '["U4", "U6"]'))$$, 'dwa zapisy: 50% i 40% przechodzi');

-- ---- skrócenie za reklamę liczy budowę, której zostało więcej ----
create function pg_temp.running(p_end_a bigint, p_end_b bigint) returns jsonb language sql as $$
  select pg_temp.castle(11, 10, 10, '["U4", "U6"]') || jsonb_build_object('economy', jsonb_build_object('last_update_ms', 1000000),
    'queue', jsonb_build_object('orders', jsonb_build_array(
      jsonb_build_object('building_id', 2, 'level', 11, 'start_ms', 1000000, 'duration_ms', p_end_a),
      jsonb_build_object('building_id', 3, 'level', 11, 'start_ms', 1000000, 'duration_ms', p_end_b))))
$$;
select is(private.longest_build_left_ms(pg_temp.running(600000, 1200000)), 1200000::bigint, 'zostało 10 i 20 minut: liczy się 20');
select is(private.longest_build_left_ms(pg_temp.running(600000, 9000000000000)), private.build_time_ms(3, 11)::bigint,
  'zawyżony czas z telefonu: najwyżej czas zlecenia z tabel serwera');
select pg_temp.before(pg_temp.running(600000, 1200000), 0, '0');
select is(private.ad_build_minutes('00000000-0000-0000-0000-000000001260', 50, 1), 10, 'reklama: 50% z 20 minut');

-- ---- obcy gracz ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-00000000126b", "role": "authenticated"}', true);
select is_empty($$update public.castles set data = pg_temp.castle(11, 10, 10, '["U4", "U6"]')
    where player_id = '00000000-0000-0000-0000-000000001260' returning player_id$$, 'obcy nie zmienia zamku');

select * from finish();
rollback;
