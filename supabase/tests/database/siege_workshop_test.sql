-- Testy Warsztatu oblężniczego (#662, ADR 0089, migracja `*_siege_workshop.sql`), uruchamiane przez `supabase test db`
-- (pgTAP). Kryteria: Warsztat (rodzaj 46) kosztuje i buduje się jak Koszary, nie wymaga technologii i stoi najwyżej
-- jeden (także plac budowy albo ruina); machiny bez prochu szkolą się w Warsztacie, a działa i ludzie-inżynierowie
-- tam, gdzie dotąd; Taran, który przybył bez Warsztatu na zamku, to brak budynku (`unit_no_building`), z Warsztatem
-- przechodzi. Te same liczby pilnuje `tests/test_siege_workshop.gd`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(16);

-- Zamek: Dwór 6, Koszary 1 i Warsztaty z listy `p_workshops` ([id, poziom] każdy), armia `p_squads`.
create function pg_temp.castle(p_workshops jsonb, p_squads jsonb default '[]')
returns jsonb language sql as $$
  select jsonb_build_object(
    'grid', jsonb_build_object('buildings',
      '[[1, 5, 6, 30, 30, 4, 4], [2, 18, 1, 50, 50, 3, 3]]'::jsonb
      || coalesce((select jsonb_agg(jsonb_build_array(w -> 0, 46, w -> 1, 10 + 3 * (w ->> 0)::integer, 10, 2, 2))
          from jsonb_array_elements(p_workshops) w), '[]'::jsonb)),
    'research', jsonb_build_object('done', '["O1", "G1", "A7", "A1", "A6", "G4", "G30"]'::jsonb),
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;

-- ---- budynek ----
select is(private.build_cost(46, 1), private.build_cost(18, 1), 'Warsztat kosztuje jak Koszary');
select is(private.build_cost(46, 1), '{100, 20, 40, 0}'::bigint[], 'koszt poziomu 1: 100 Dr, 20 Ka, 40 Ży');
select is(private.build_time_ms(46, 1), private.build_time_ms(18, 1), 'Warsztat buduje się jak Koszary');
select is(private.build_time_ms(46, 1), 60000::bigint, 'poziom 1: 60 s');
select is(private.build_time_ms(45, 1), 0::bigint, 'Tablica dalej stoi od razu');
select ok(not private.locked_new_building('{}', pg_temp.castle('[[3, 1]]')), 'Warsztat bez technologii');
select is(private.castle_buildings_problem(pg_temp.castle('[[3, 1]]')), null::text, 'jeden Warsztat przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[3, 6]]')), null::text, 'Warsztat ulepszony do poziomu Dworu');
select is(private.castle_buildings_problem(pg_temp.castle('[[3, 1], [4, 1]]')), 'bad_building', 'drugi Warsztat odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle('[[3, 1], [4, 0]]')), 'bad_building',
  'plac budowy drugiego Warsztatu odrzucony');

-- ---- jednostki ----
select is((select array_agg((private.unit_rules() -> u ->> 2)::integer order by u)
    from unnest(array[11, 22, 23, 24, 25, 26, 27, 36]) u),
  array[46, 46, 46, 46, 46, 46, 46, 46], 'machiny bez prochu z Warsztatu');
select is((select array_agg((private.unit_rules() -> u ->> 2)::integer order by u)
    from unnest(array[33, 34, 35]) u),
  array[44, 44, 44], 'działa zostają w Prochowni');
select is((select array_agg((private.unit_rules() -> u ->> 2)::integer order by u)
    from unnest(array[12, 20, 21, 28]) u),
  array[18, 18, 18, 36], 'Kopacz, Cieśla i Drabiniarz w Koszarach, Górnik w Kuźni');

-- ---- szkolenie ----
select ok((select t.missing from private.train_plan(pg_temp.castle('[]'), pg_temp.castle('[]', '[[1, 11, 1]]')) t
    where t.kind = 46), 'Taran bez Warsztatu: brak budynku');
select ok(not (select t.missing from private.train_plan(pg_temp.castle('[[3, 1]]'),
    pg_temp.castle('[[3, 1]]', '[[1, 11, 1]]')) t where t.kind = 46), 'Taran z Warsztatem przechodzi');
select ok(not exists (select 1 from private.train_plan(pg_temp.castle('[]'), pg_temp.castle('[]', '[[1, 11, 1]]')) t
    where t.kind = 18 and t.missing), 'Koszary nie liczą Tarana');

select * from finish();
rollback;
