-- Testy Kopalni złota (#1036, ADR 0148, migracja `*_gold_mine.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Kopalnia (rodzaj 53) wymaga G30, stoi najwyżej jedna i najwyżej 3 poziomy na epokę Dworu, każdy poziom
-- kosztuje też złoto; G30 jest w drzewku w epoce I z wymaganiem G4 i kosztuje 20 zł dopłaty; nowe przejście I → II
-- bez G30 jest zablokowane, a zamek już w epoce II nic nie traci. Skrzynia: zegar startuje z gotową Kopalnią, pełne
-- cykle po stawce poziomu (24 h / 16 h / 8 h, 2 zł, od poziomu 4 +1 zł), najwyżej 7 dób, zmiana poziomu zamyka okres.
-- Jeden odbiór (service_role) zbiera złoto Poborcy i Kopalni do castle_loot_pending i do pokrycia złota. Gracz czyta
-- tylko swoją skrzynię i jej nie zmienia, obcy nic, anon nic. Te same liczby pilnuje `tests/test_gold_mine.gd`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(45);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000001036'),  -- gracz A (Kopalnia, potem też Poborca)
  ('00000000-0000-0000-0000-0000000010b6');  -- gracz B (bez skrzyni)

create function pg_temp.as_a() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000000001036", "role": "authenticated"}', true)
$$;
create function pg_temp.as_b() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000010b6", "role": "authenticated"}', true)
$$;

-- Zamek: Dwór na poziomie `p_manor`, donżon, Kopalnie z listy `p_mines` ([id, poziom] każda), Poborca na poziomie
-- `p_collector` (null: bez Poborcy), badania `p_done`.
create function pg_temp.castle(p_mines jsonb, p_manor integer default 1, p_done jsonb default '["G4", "G30"]',
  p_collector integer default null) returns jsonb language sql as $$
  select jsonb_build_object(
    'grid', jsonb_build_object('buildings',
      jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 4, 4), jsonb_build_array(2, 21, 1, 40, 40, 2, 2))
      || coalesce((select jsonb_agg(jsonb_build_array(m -> 0, 53, m -> 1, 10 + 3 * (m ->> 0)::integer, 10, 2, 2))
          from jsonb_array_elements(p_mines) m), '[]'::jsonb)
      || case when p_collector is null then '[]'::jsonb
        else jsonb_build_array(jsonb_build_array(9, 47, p_collector, 10, 20, 2, 2)) end),
    'economy', jsonb_build_object('amounts', '[0, 0, 0, 0]'::jsonb),
    'research', jsonb_build_object('done', p_done))
$$;

create function pg_temp.mine() returns public.castle_tax language sql as $$
  select * from public.castle_tax where player_id = '00000000-0000-0000-0000-000000001036'
$$;
-- Zegar Kopalni gracza A cofnięty o `p_ago` (zapis serwera, jakby czas minął).
create function pg_temp.rewind(p_ago interval) returns void language sql as $$
  update public.castle_tax set mine_since = now() - p_ago where player_id = '00000000-0000-0000-0000-000000001036'
$$;

-- ---- budynek, technologia, przejście ----
select is(private.build_cost(53, 1), array[80, 60, 20, 10]::bigint[], 'Kopalnia poziom 1: koszt i 10 zł');
select is(private.build_cost(53, 4), array[320, 240, 80, 25]::bigint[], 'poziom 4 (II.1): 25 zł');
select is(private.build_cost(53, 15), array[6080, 4560, 1520, 1167]::bigint[], 'poziom 15 (V.3): 1167 zł');
select is(private.build_time_ms(53, 1), 50000::bigint, 'Kopalnia buduje się 50 s na poziomie 1');
select is(private.tech_tree() -> 'G30', '[0, ["G4"]]'::jsonb, 'G30 w epoce I, wymaga G4');
select is(private.research_tech_cost('G30'), array[270, 135, 135, 0]::bigint[], 'G30 bez złota (ADR 0175)');
select ok(private.locked_new_building('{}', pg_temp.castle('[[3, 1]]', 1, '["G4"]')), 'Kopalnia bez G30 odrzucona');
select ok(not private.locked_new_building('{}', pg_temp.castle('[[3, 1]]')), 'Kopalnia z G30 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[3, 3]]')), null::text, 'epoka I: poziom 3 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[3, 4]]')), 'building_over_manor',
  'epoka I: poziom 4 odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle('[[3, 6]]', 10, '["G4", "G30", "O1", "G1", "A7"]')), null::text,
  'epoka II: poziom 6 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[3, 7]]', 10, '["G4", "G30", "O1", "G1", "A7"]')),
  'building_over_manor', 'epoka II: poziom 7 odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle('[[3, 1], [4, 0]]')), 'bad_building',
  'druga Kopalnia (plac budowy) odrzucona');
select ok(private.locked_new_building(pg_temp.castle('[]', 5, '["O1", "G1", "A7"]'),
    pg_temp.castle('[]', 10, '["O1", "G1", "A7"]')), 'nowe przejście I → II bez G30 odrzucone');
select ok(not private.locked_new_building(pg_temp.castle('[]', 5, '["G4", "G30", "O1", "G1", "A7"]'),
    pg_temp.castle('[]', 10, '["G4", "G30", "O1", "G1", "A7"]')), 'przejście I → II z G30 przechodzi');
select ok(private.locked_new_building(private.start_buildings(pg_temp.castle('[]', 10, '["O1", "G1", "A7"]')),
    pg_temp.castle('[]', 10, '["O1", "G1", "A7"]')), 'pierwszy zapis zamku (INSERT) w epoce II bez G30 odrzucony');
select ok(not private.locked_new_building(private.start_buildings(pg_temp.castle('[]', 10, '["O1", "G1", "A7", "G4", "G30"]')),
    pg_temp.castle('[]', 10, '["O1", "G1", "A7", "G4", "G30"]')), 'pierwszy zapis zamku (INSERT) w epoce II z G30 przechodzi');
-- nowa Kopalnia złota bez wejścia od epoki: poziom 9 to czas wszystkich poziomów 1..9
select is(private.new_building_ms(53, 9), (select sum(private.build_time_ms(53, l)) from generate_series(1, 9) as l)::bigint,
  'nowa Kopalnia złota płaci czas wszystkich poziomów od 1');
select ok(private.new_building_ms(4, 9) < (select sum(private.build_time_ms(4, l)) from generate_series(1, 9) as l)::bigint,
  'inny nowy budynek dalej ma wejście od epoki');
select ok(not private.locked_new_building(pg_temp.castle('[]', 10, '["O1", "G1", "A7"]'),
    pg_temp.castle('[]', 10, '["O1", "G1", "A7"]') || '{"profile": {}}'), 'zamek już w epoce II bez G30 nic nie traci');
select is(private.castle_buildings_problem(pg_temp.castle('[]', 10, '["O1", "G1", "A7"]')), null::text,
  'zamek w epoce II bez G30 dalej poprawny');

-- ---- uprawnienia ----
select ok(not has_table_privilege('authenticated', 'public.castle_tax', 'UPDATE'), 'gracz nie zmienia skrzyni');
select ok(not has_table_privilege('anon', 'public.castle_tax', 'SELECT'), 'anon nie czyta skrzyni');
select ok(has_function_privilege('authenticated', 'public.tax_status()', 'EXECUTE'), 'gracz pyta o stan skrzyni');
select ok(not has_function_privilege('anon', 'public.tax_status()', 'EXECUTE'), 'anon nie pyta o skrzynię');
select ok(not has_function_privilege('authenticated', 'public.claim_tax(uuid)', 'EXECUTE'), 'gracz nie odbiera sam');
select ok(not has_function_privilege('authenticated', 'private.mine_open_cycles(timestamptz, integer, integer, timestamptz, integer)',
  'EXECUTE'), 'gracz nie woła rachunku Kopalni');

-- ---- zegar ----
-- tylko wyzwalacz skrzyni: reguły zapisu zamku mają własne testy; ALTER cofa rollback na końcu
alter table public.castles disable trigger user;
alter table public.castles enable trigger castles_tax;
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-000000001036', 1, 12, pg_temp.castle('[[3, 0]]')),
  ('00000000-0000-0000-0000-0000000010b6', 2, 12, pg_temp.castle('[]'));
select is((select count(*) from public.castle_tax), 0::bigint, 'plac budowy nie uruchamia zegara');

update public.castles set data = pg_temp.castle('[[3, 1]]') where player_id = '00000000-0000-0000-0000-000000001036';
select results_eq($$select t.mine_since, t.mine_level, t.since from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-000000001036'$$,
  $$values (now(), 1::smallint, null::timestamptz)$$, 'gotowa Kopalnia: zegar Kopalni startuje teraz, Poborcy nie');

select pg_temp.rewind('2 days 5 hours');
select pg_temp.as_a();
set local role authenticated;
select results_eq('select gold, days, mine_gold, mine_rate, mine_next_in_s from public.tax_status()',
  $$values (0, 0, 4, 2, 19 * 3600)$$, 'poziom 1: 2 cykle po 24 h, 4 zł, następny za 19 h');
select throws_ok($$update public.castle_tax set mine_banked_gold = 500$$, '42501', null, 'gracz nie dopisuje złota');
reset role;
select pg_temp.as_b();
set local role authenticated;
select is((select count(*) from public.tax_status()), 0::bigint, 'obcy gracz nie widzi cudzej skrzyni');
reset role;

-- ulepszenie na poziom 3: 2 pełne cykle po 2 zł zamknięte, zegar od nowa po 8 h
update public.castles set data = pg_temp.castle('[[3, 3]]') where player_id = '00000000-0000-0000-0000-000000001036';
select results_eq($$select t.mine_banked_s, t.mine_banked_gold, t.mine_level, t.mine_since from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-000000001036'$$,
  $$values (2 * 86400, 4, 3::smallint, now())$$, 'nowy poziom: 2 cykle zamknięte, zegar po 8 h');

-- zwykły zapis bez zmiany Kopalni: zegar biegnie dalej
select pg_temp.rewind('20 hours');
update public.castles set data = pg_temp.castle('[[3, 3]]') || '{"profile": {}}'
where player_id = '00000000-0000-0000-0000-000000001036';
select is((pg_temp.mine()).mine_since, now() - interval '20 hours', 'zwykły zapis nie rusza zegara');

-- limit: 2 doby zamknięte + 10 dób po 8 h → mieści się 15 cykli (5 dób), razem 4 + 30 zł
select pg_temp.rewind('10 days 1 hour');
select pg_temp.as_a();
set local role authenticated;
select results_eq('select mine_gold, mine_rate, mine_next_in_s from public.tax_status()',
  $$values (34, 2, null::integer)$$, 'skrzynia pełna: 7 dób, 34 zł, bez odliczania');
reset role;

-- ---- odbiór razem z Poborcą ----
update public.castles set data = pg_temp.castle('[[3, 3]]', 1, '["G4", "G30", "G28"]', 1)
where player_id = '00000000-0000-0000-0000-000000001036';
update public.castle_tax set since = now() - interval '3 days 2 hours'
where player_id = '00000000-0000-0000-0000-000000001036';
select throws_ok($$select * from public.claim_tax('00000000-0000-0000-0000-0000000010b6')$$, 'P0001', 'tax_empty',
  'bez skrzyni nic do odebrania');
select results_eq($$select gold, days from public.claim_tax('00000000-0000-0000-0000-000000001036')$$,
  $$values (37, 3)$$, 'jeden odbiór: 3 zł Poborcy i 34 zł Kopalni');
select is((select l.amounts from public.castle_loot_pending l where l.player_id = '00000000-0000-0000-0000-000000001036'),
  '{0, 0, 0, 37}'::bigint[], 'złoto czeka na zapis zamku');
select results_eq($$select t.mine_banked_s, t.mine_banked_gold, t.mine_since, t.paid from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-000000001036'$$,
  $$values (0, 0, now() - interval '1 hour', 37::bigint)$$,
  'Kopalnia pusta, zegar o 30 pełnych cykli dalej (ponad limit przepadły), reszta cyklu zostaje');
select is(private.ruler_gold_left('00000000-0000-0000-0000-000000001036', '{}', 0),
  private.ruler_gold_left('00000000-0000-0000-0000-0000000010b6', '{}', 0) + 37, 'pokrycie złota +37 zł');
select throws_ok($$select * from public.claim_tax('00000000-0000-0000-0000-000000001036')$$, 'P0001', 'tax_empty',
  'drugi odbiór przed pełnym cyklem: pusto');

-- poziom 4: cykl 8 h po 3 zł
update public.castles set data = pg_temp.castle('[[3, 4]]', 6, '["G4", "G30", "G28", "O1", "G1", "A7"]', 1)
where player_id = '00000000-0000-0000-0000-000000001036';
select pg_temp.rewind('16 hours 30 minutes');
select pg_temp.as_a();
set local role authenticated;
select results_eq('select mine_gold, mine_rate, mine_next_in_s from public.tax_status()',
  $$values (6, 3, 7 * 3600 + 30 * 60)$$, 'poziom 4: 2 cykle po 3 zł');
reset role;

-- wyburzenie: pełne cykle zostają w skrzyni, zegar stoi
update public.castles set data = pg_temp.castle('[]', 6, '["G4", "G30", "G28", "O1", "G1", "A7"]', 1)
where player_id = '00000000-0000-0000-0000-000000001036';
select results_eq($$select t.mine_banked_gold, t.mine_level, t.mine_since from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-000000001036'$$,
  $$values (6, 0::smallint, null::timestamptz)$$, 'wyburzenie: 6 zł zostaje, zegar stoi');
select pg_temp.as_a();
set local role authenticated;
select results_eq('select mine_gold, mine_rate, mine_next_in_s from public.tax_status()',
  $$values (6, 0, null::integer)$$, 'stojący zegar: 6 zł do odebrania, bez odliczania');
reset role;

-- zapis z telefonu (rola authenticated) uruchamia zegar Kopalni: wyzwalacz pisze skrzynię jako SECURITY DEFINER
select pg_temp.as_b();
set local role authenticated;
update public.castles set data = pg_temp.castle('[[3, 2]]') where player_id = '00000000-0000-0000-0000-0000000010b6';
reset role;
select results_eq($$select t.mine_since, t.mine_level from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-0000000010b6'$$,
  $$values (now(), 2::smallint)$$, 'zapis gracza z gotową Kopalnią uruchamia jego zegar');

select * from finish();
rollback;
