-- Testy Odlewni złota (#1038, ADR 0148, migracja `*_gold_foundry.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Odlewnia złota (rodzaj 54) wymaga G31, stoi najwyżej jedna, wchodzi na poziomie 4 (epoka II) i w epoce II rośnie
-- najwyżej do 6, 3 poziomy na epokę Dworu, każdy poziom kosztuje też złoto; G31 jest w drzewku w epoce II z wymaganiem
-- G30 i G6 i kosztuje 50 zł dopłaty; nowe przejście II → III bez G31 jest zablokowane (także pierwszy zapis zamku),
-- a zamek już w epoce III nic nie traci. Gotowa Odlewnia podnosi złoto Kopalni o 1 zł na cykl, a jej postawienie albo
-- rozbiórka zamyka okres Kopalni po starej stawce. Gracz czyta tylko swoją skrzynię, obcy nic, anon nic.
-- Te same liczby pilnuje `tests/test_gold_foundry.gd`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(42);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000001038'),  -- gracz A (Kopalnia i Odlewnia)
  ('00000000-0000-0000-0000-0000000010b8');  -- gracz B (bez skrzyni, potem zapis z telefonu)

create function pg_temp.as_a() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000000001038", "role": "authenticated"}', true)
$$;
create function pg_temp.as_b() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000010b8", "role": "authenticated"}', true)
$$;

-- Zamek: Dwór na poziomie `p_manor`, donżon, Kopalnia na poziomie `p_mine` (null: bez Kopalni), Odlewnie złota
-- z listy `p_foundries` ([id, poziom] każda), badania `p_done`.
create function pg_temp.castle(p_foundries jsonb, p_manor integer default 10, p_mine integer default null,
  p_done jsonb default '["O1", "G1", "A7", "G4", "G30", "G6", "G31"]') returns jsonb language sql as $$
  select jsonb_build_object(
    'grid', jsonb_build_object('buildings',
      jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 4, 4), jsonb_build_array(2, 21, 1, 40, 40, 2, 2))
      || case when p_mine is null then '[]'::jsonb
        else jsonb_build_array(jsonb_build_array(3, 53, p_mine, 10, 10, 2, 2)) end
      || coalesce((select jsonb_agg(jsonb_build_array(f -> 0, 54, f -> 1, 10 + 3 * (f ->> 0)::integer, 20, 2, 2))
          from jsonb_array_elements(p_foundries) f), '[]'::jsonb)),
    'economy', jsonb_build_object('amounts', '[0, 0, 0, 0]'::jsonb),
    'research', jsonb_build_object('done', p_done))
$$;

create function pg_temp.chest() returns public.castle_tax language sql as $$
  select * from public.castle_tax where player_id = '00000000-0000-0000-0000-000000001038'
$$;
-- Zegar Kopalni gracza A cofnięty o `p_ago` (zapis serwera, jakby czas minął).
create function pg_temp.rewind(p_ago interval) returns void language sql as $$
  update public.castle_tax set mine_since = now() - p_ago where player_id = '00000000-0000-0000-0000-000000001038'
$$;

-- ---- budynek i technologia ----
select is(private.build_cost(54, 4), array[360, 240, 160, 50]::bigint[], 'Odlewnia poziom 4 (II.1): koszt i 50 zł');
select is(private.build_cost(54, 6), array[765, 510, 340, 150]::bigint[], 'poziom 6 (II.3): 150 zł');
select is(private.build_time_ms(54, 1), 55000::bigint, 'Odlewnia buduje się 55 s na poziomie 1');
select is(private.new_building_ms(54, 4), private.build_time_ms(54, 4), 'nowa Odlewnia: czas samego poziomu 4');
select is(private.tech_tree() -> 'G31', '[1, ["G30", "G6"]]'::jsonb, 'G31 w epoce II, wymaga G30 i G6');
select is(private.research_tech_cost('G31'), array[1350, 675, 675, 10]::bigint[], 'G31 przejścia: 10 zł (ADR 0255)');
select ok(private.locked_new_building('{}', pg_temp.castle('[[4, 4]]', 10, null, '["O1", "G1", "A7", "G4", "G30", "G6"]')),
  'Odlewnia bez G31 odrzucona');
select ok(not private.locked_new_building('{}', pg_temp.castle('[[4, 4]]')), 'Odlewnia z G31 przechodzi');

-- ---- poziomy i liczba ----
select is(private.castle_buildings_problem(pg_temp.castle('[[4, 4]]')), null::text, 'epoka II: poziom 4 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[4, 6]]')), null::text, 'epoka II: poziom 6 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[4, 0]]')), null::text, 'plac budowy przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[4, 3]]')), 'bad_building', 'poziom 3 (przed epoką II) odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle('[[4, 7]]')), 'building_over_manor',
  'poziom 7 przy Dworze epoki II odrzucony (to już Mennica epoki III, #1039)');
select is(private.castle_buildings_problem(pg_temp.castle('[[4, 4]]', 5)), 'building_over_manor',
  'Dwór epoki I: poziom 4 odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle('[[4, 4], [5, 0]]')), 'bad_building',
  'druga Odlewnia (plac budowy) odrzucona');

-- ---- przejście II → III ----
select ok(private.locked_new_building(pg_temp.castle('[]', 10, null, '["O1", "G1", "A7", "G4", "G30", "G6"]'),
    pg_temp.castle('[]', 15, null, '["O1", "G1", "A7", "G4", "G30", "G6"]')), 'nowe przejście II → III bez G31 odrzucone');
select ok(not private.locked_new_building(pg_temp.castle('[]', 10), pg_temp.castle('[]', 15)),
  'przejście II → III z G31 przechodzi');
-- Dwór 10 z przebudową na epokę III w kolejce: zlecenie liczy się jak nowy Dwór 15 (`private.build_paid`)
select ok(private.locked_new_building(pg_temp.castle('[]', 10, null, '["O1", "G1", "A7", "G4", "G30", "G6"]'),
    pg_temp.castle('[]', 10, null, '["O1", "G1", "A7", "G4", "G30", "G6"]')
      || '{"queue": {"orders": [{"building_id": 1, "level": 15}]}}'),
  'Dwór 10 z przebudową na III w kolejce bez G31 odrzucony');
select ok(not private.locked_new_building(pg_temp.castle('[]', 10),
    pg_temp.castle('[]', 10) || '{"queue": {"orders": [{"building_id": 1, "level": 15}]}}'),
  'Dwór 10 z przebudową na III w kolejce z G31 przechodzi');
select ok(private.locked_new_building(
    private.start_buildings(pg_temp.castle('[]', 15, null, '["O1", "G1", "A7", "G4", "G30", "G6"]')),
    pg_temp.castle('[]', 15, null, '["O1", "G1", "A7", "G4", "G30", "G6"]')),
  'pierwszy zapis zamku (INSERT) w epoce III bez G31 odrzucony');
select ok(not private.locked_new_building(private.start_buildings(pg_temp.castle('[]', 15)), pg_temp.castle('[]', 15)),
  'pierwszy zapis zamku (INSERT) w epoce III z G31 przechodzi');
select ok(not private.locked_new_building(pg_temp.castle('[]', 15, null, '["O1", "G1", "A7", "G4", "G30", "G6"]'),
    pg_temp.castle('[]', 15, null, '["O1", "G1", "A7", "G4", "G30", "G6"]') || '{"profile": {}}'),
  'zamek już w epoce III bez G31 nic nie traci');

-- ---- premia ----
select is(private.mine_bonus(pg_temp.castle('[[4, 4]]', 10, 1)), 1::smallint, 'gotowa Odlewnia: +1 zł na cykl');
select is(private.mine_bonus(pg_temp.castle('[[4, 0]]', 10, 1)), 0::smallint, 'plac budowy Odlewni: bez premii');
select is(private.mine_bonus(pg_temp.castle('[]', 10, 1)), 0::smallint, 'bez Odlewni: bez premii');

-- ---- uprawnienia ----
select ok(not has_table_privilege('authenticated', 'public.castle_tax', 'UPDATE'), 'gracz nie zmienia skrzyni');
select ok(not has_table_privilege('anon', 'public.castle_tax', 'SELECT'), 'anon nie czyta skrzyni');
select ok(not has_function_privilege('anon', 'public.tax_status()', 'EXECUTE'), 'anon nie pyta o skrzynię');
select ok(not has_function_privilege('authenticated', 'private.mine_bonus(jsonb)', 'EXECUTE'), 'gracz nie woła premii');
select ok(not has_function_privilege('authenticated', 'public.claim_tax(uuid)', 'EXECUTE'), 'gracz nie odbiera sam');

-- ---- zegar ----
-- tylko wyzwalacz skrzyni: reguły zapisu zamku mają własne testy; ALTER cofa rollback na końcu
alter table public.castles disable trigger user;
alter table public.castles enable trigger castles_tax;
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-000000001038', 1, 12, pg_temp.castle('[]', 10, 1)),
  ('00000000-0000-0000-0000-0000000010b8', 2, 12, pg_temp.castle('[]'));
select results_eq($$select t.mine_since, t.mine_level, t.mine_bonus from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-000000001038'$$,
  $$values (now(), 1::smallint, 0::smallint)$$, 'Kopalnia bez Odlewni: zegar startuje, bez premii');

-- postawienie Odlewni: 2 pełne cykle po 2 zł zamknięte, zegar od nowa po 3 zł
select pg_temp.rewind('2 days 5 hours');
update public.castles set data = pg_temp.castle('[[4, 4]]', 10, 1) where player_id = '00000000-0000-0000-0000-000000001038';
select results_eq($$select t.mine_banked_s, t.mine_banked_gold, t.mine_level, t.mine_bonus, t.mine_since
    from public.castle_tax t where t.player_id = '00000000-0000-0000-0000-000000001038'$$,
  $$values (2 * 86400, 4, 1::smallint, 1::smallint, now())$$, 'Odlewnia zamyka okres po starej stawce, premia od teraz');

select pg_temp.rewind('1 day 1 hour');
select pg_temp.as_a();
set local role authenticated;
select results_eq('select mine_gold, mine_rate, mine_next_in_s from public.tax_status()',
  $$values (7, 3, 23 * 3600)$$, 'z Odlewnią: 4 zł zamknięte i cykl po 3 zł');
select throws_ok($$update public.castle_tax set mine_bonus = 1$$, '42501', null, 'gracz nie ustawia premii');
reset role;
select pg_temp.as_b();
set local role authenticated;
select is((select count(*) from public.tax_status()), 0::bigint, 'obcy gracz nie widzi cudzej premii');
reset role;

-- zwykły zapis bez zmiany Kopalni i Odlewni: zegar biegnie dalej
update public.castles set data = pg_temp.castle('[[4, 5]]', 10, 1) where player_id = '00000000-0000-0000-0000-000000001038';
select is((pg_temp.chest()).mine_since, now() - interval '1 day 1 hour', 'ulepszenie Odlewni nie rusza zegara Kopalni');

-- odbiór: złoto Kopalni z premią
select results_eq($$select gold from public.claim_tax('00000000-0000-0000-0000-000000001038')$$,
  $$values (7)$$, 'odbiór: 4 zł zamknięte i 3 zł cyklu z premią');
select results_eq($$select t.mine_banked_gold, t.mine_bonus, t.mine_since from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-000000001038'$$,
  $$values (0, 1::smallint, now() - interval '1 hour')$$, 'po odbiorze premia zostaje, reszta cyklu też');

-- rozbiórka Odlewni: pełny cykl po 3 zł do skrzyni, zegar od nowa po 2 zł
select pg_temp.rewind('1 day 2 hours');
update public.castles set data = pg_temp.castle('[]', 10, 1) where player_id = '00000000-0000-0000-0000-000000001038';
select results_eq($$select t.mine_banked_s, t.mine_banked_gold, t.mine_bonus, t.mine_since from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-000000001038'$$,
  $$values (86400, 3, 0::smallint, now())$$, 'rozbiórka zamyka okres po 3 zł, dalej bez premii');
select pg_temp.as_a();
set local role authenticated;
select results_eq('select mine_gold, mine_rate from public.tax_status()', $$values (3, 2)$$, 'bez Odlewni: 2 zł na cykl');
reset role;

-- zapis z telefonu (rola authenticated) z Odlewnią: wyzwalacz (SECURITY DEFINER) liczy premię gracza
select pg_temp.as_b();
set local role authenticated;
update public.castles set data = pg_temp.castle('[[4, 4]]', 10, 2) where player_id = '00000000-0000-0000-0000-0000000010b8';
reset role;
select results_eq($$select t.mine_since, t.mine_level, t.mine_bonus from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-0000000010b8'$$,
  $$values (now(), 2::smallint, 1::smallint)$$, 'zapis gracza z Kopalnią i Odlewnią: zegar z premią');
select results_eq($$select t.mine_bonus from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-000000001038'$$,
  $$values (0::smallint)$$, 'zapis gracza B nie zmienia skrzyni gracza A');

select * from finish();
rollback;
