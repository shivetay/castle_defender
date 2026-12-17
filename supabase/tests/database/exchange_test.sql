-- Testy Kantora (#1040, ADR 0148, migracja `*_exchange.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Kantor (rodzaj 55) stoi od poziomu 10 (epoka IV), najwyżej jeden, od poziomu 13 Bank (#1041, `bank_test.sql`),
-- 3 poziomy na epokę Dworu, każdy poziom kosztuje też złoto; G33 jest w drzewku w epoce IV z wymaganiem G32 i G12
-- i kosztuje 200 zł dopłaty; nowe przejście IV → V bez G33 jest zablokowane (także pierwszy zapis zamku i przebudowa
-- Dworu w kolejce), a zamek już w epoce V nic nie traci. Gotowy Kantor powiększa skrzynię Poborcy i Kopalni z 7 do 10 dób;
-- zmiana pojemności zamyka okresy po starej pojemności, a po utracie Kantora zamknięte doby zostają. Gracz czyta tylko
-- swoją skrzynię, obcy nic, a pojemności nie ustawi nikt poza serwerem. Te same liczby pilnuje `tests/test_exchange.gd`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(47);

-- Epoka V jest zamknięta dla graczy (`private.open_ages`, #1084, ADR 0178), a ten test sprawdza jej treść: otwiera ją
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 5';

insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000001040'),  -- gracz A (Poborca, Kopalnia i Kantor)
  ('00000000-0000-0000-0000-0000000010c0');  -- gracz B (obcy, potem zapis z telefonu)

create function pg_temp.as_a() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000000001040", "role": "authenticated"}', true)
$$;
create function pg_temp.as_b() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000010c0", "role": "authenticated"}', true)
$$;

-- Badania zamku epoki V z G33 i wszystkimi wymaganiami (G33 ← G32, G12; G12 ← G4).
create function pg_temp.all_done() returns jsonb language sql as $$
  select '["O1", "G1", "A7", "G4", "G30", "G6", "G31", "G22", "G23", "A12", "G32", "O14", "G12", "G33"]'::jsonb
$$;
-- Te same badania bez G33.
create function pg_temp.no_g33() returns jsonb language sql as $$
  select '["O1", "G1", "A7", "G4", "G30", "G6", "G31", "G22", "G23", "A12", "G32", "O14", "G12"]'::jsonb
$$;

-- Zamek: Dwór na poziomie `p_manor`, donżon, Poborca (gotowy, gdy `p_collector`), Kopalnia na poziomie `p_mine` (null:
-- bez Kopalni), Kantory z listy `p_exchanges` ([id, poziom] każdy) i badania `p_done`.
create function pg_temp.castle(p_exchanges jsonb, p_manor integer default 16, p_mine integer default null,
  p_collector boolean default false, p_done jsonb default pg_temp.all_done()) returns jsonb
language sql as $$
  select jsonb_build_object(
    'grid', jsonb_build_object('buildings',
      jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 4, 4), jsonb_build_array(2, 21, 1, 40, 40, 2, 2))
      || case when p_mine is null then '[]'::jsonb
        else jsonb_build_array(jsonb_build_array(3, 53, p_mine, 10, 10, 2, 2)) end
      || case when p_collector then jsonb_build_array(jsonb_build_array(5, 47, 1, 14, 10, 2, 2)) else '[]'::jsonb end
      || coalesce((select jsonb_agg(jsonb_build_array(f -> 0, 55, f -> 1, 10 + 3 * (f ->> 0)::integer, 20, 2, 2))
          from jsonb_array_elements(p_exchanges) f), '[]'::jsonb)),
    'economy', jsonb_build_object('amounts', '[0, 0, 0, 0]'::jsonb),
    'research', jsonb_build_object('done', p_done))
$$;

create function pg_temp.chest() returns public.castle_tax language sql as $$
  select * from public.castle_tax where player_id = '00000000-0000-0000-0000-000000001040'
$$;
-- Zegary Poborcy i Kopalni gracza A cofnięte o `p_ago` (zapis serwera, jakby czas minął).
create function pg_temp.rewind(p_ago interval) returns void language sql as $$
  update public.castle_tax set since = case when since is null then null else now() - p_ago end,
    mine_since = case when mine_since is null then null else now() - p_ago end
  where player_id = '00000000-0000-0000-0000-000000001040'
$$;

-- ---- technologia, koszt i czas ----
select is(private.tech_tree() -> 'G33', '[3, ["G32", "G12"]]'::jsonb, 'G33 w epoce IV, wymaga G32 i G12');
select is(private.research_tech_cost('G33'), array[27000, 13500, 13500, 15]::bigint[], 'G33 przejścia: 15 zł (ADR 0175)');
select is(private.build_cost(55, 10), array[2500, 2000, 1000, 467]::bigint[], 'Kantor poziom 10 (IV.1): koszt i 467 zł');
select is(private.build_cost(55, 12), array[4000, 3200, 1600, 1405]::bigint[], 'poziom 12 (IV.3): 1405 zł');
select is(private.new_building_ms(55, 10), 25200000::bigint, 'nowy Kantor: czas poziomu 10');
select is(private.new_building_ms(55, 11), 58200000::bigint, 'nowy Kantor 11: poziomy 10 i 11 bez wejścia od epoki V');
select ok(private.gold_building(53) and private.gold_building(54) and private.gold_building(55)
  and not private.gold_building(51), 'budynki złota: 53, 54 i 55');

-- ---- poziomy i liczba ----
select is(private.castle_buildings_problem(pg_temp.castle('[[4, 10]]')), null::text, 'epoka IV: Kantor 10 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[4, 12]]')), null::text, 'epoka IV: Kantor 12 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[4, 0]]')), null::text, 'plac budowy przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[4, 9]]')), 'bad_building', 'Kantor poniżej poziomu 10 odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle('[[4, 13]]', 21)), null::text,
  'poziom 13 to Bank (#1041, bank_test): w epoce V przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[4, 10]]', 15)), 'building_over_manor',
  'Dwór epoki III: Kantor odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle('[[4, 10], [6, 0]]')), 'bad_building', 'drugi Kantor odrzucony');

-- ---- nowy budynek ----
select ok(private.locked_new_building(pg_temp.castle('[]', 16, null, false, pg_temp.no_g33()),
    pg_temp.castle('[[4, 0]]', 16, null, false, pg_temp.no_g33())), 'Kantor bez G33 odrzucony');
select ok(not private.locked_new_building(pg_temp.castle('[]'), pg_temp.castle('[[4, 0]]')), 'Kantor z G33 przechodzi');

-- ---- przejście IV → V ----
select ok(private.locked_new_building(pg_temp.castle('[]', 20, null, false, pg_temp.no_g33()),
    pg_temp.castle('[]', 21, null, false, pg_temp.no_g33())), 'nowe przejście IV → V bez G33 odrzucone');
select ok(not private.locked_new_building(pg_temp.castle('[]', 20), pg_temp.castle('[]', 21)),
  'przejście IV → V z G33 przechodzi');
select ok(private.locked_new_building(pg_temp.castle('[]', 20, null, false, pg_temp.no_g33()),
    pg_temp.castle('[]', 20, null, false, pg_temp.no_g33()) || '{"queue": {"orders": [{"building_id": 1, "level": 21}]}}'),
  'Dwór 20 z przebudową na V w kolejce bez G33 odrzucony');
select ok(not private.locked_new_building(pg_temp.castle('[]', 20),
    pg_temp.castle('[]', 20) || '{"queue": {"orders": [{"building_id": 1, "level": 21}]}}'),
  'Dwór 20 z przebudową na V w kolejce z G33 przechodzi');
select ok(private.locked_new_building(private.start_buildings(pg_temp.castle('[]', 21, null, false, pg_temp.no_g33())),
    pg_temp.castle('[]', 21, null, false, pg_temp.no_g33())), 'pierwszy zapis zamku (INSERT) w epoce V bez G33 odrzucony');
select ok(not private.locked_new_building(private.start_buildings(pg_temp.castle('[]', 21)), pg_temp.castle('[]', 21)),
  'pierwszy zapis zamku (INSERT) w epoce V z G33 przechodzi');
select ok(not private.locked_new_building(pg_temp.castle('[]', 21, null, false, pg_temp.no_g33()),
    pg_temp.castle('[]', 21, null, false, pg_temp.no_g33()) || '{"profile": {}}'), 'zamek już w epoce V bez G33 nic nie traci');
select is(private.castle_buildings_problem(pg_temp.castle('[]', 21, null, false, pg_temp.no_g33())), null::text,
  '`age_locked` dalej bez G33');

-- ---- pojemność ----
select is(private.chest_days(pg_temp.castle('[[4, 10]]')), 10::smallint, 'gotowy Kantor: 10 dób');
select is(private.chest_days(pg_temp.castle('[[4, 0]]')), 7::smallint, 'plac budowy: 7 dób');
select is(private.chest_days(pg_temp.castle('[]')), 7::smallint, 'bez Kantora: 7 dób');
select ok(not has_function_privilege('authenticated', 'private.chest_days(jsonb)', 'EXECUTE'), 'gracz nie woła pojemności');
select ok(not has_table_privilege('authenticated', 'public.castle_tax', 'UPDATE'), 'gracz nie zmienia skrzyni');

-- ---- skrzynia: 7 dób bez Kantora, 10 z Kantorem ----
-- tylko wyzwalacz skrzyni: reguły zapisu zamku mają własne testy; ALTER cofa rollback na końcu
alter table public.castles disable trigger user;
alter table public.castles enable trigger castles_tax;
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-000000001040', 1, 12, pg_temp.castle('[]', 16, 3, true)),
  ('00000000-0000-0000-0000-0000000010c0', 2, 12, pg_temp.castle('[]', 16, null, true));
select is((pg_temp.chest()).chest_days, 7::smallint, 'bez Kantora skrzynia na 7 dób');

-- 12 dób bez odbioru: Poborca 7 dób, Kopalnia (poziom 3, 2 zł co 8 h) 21 cykli
select pg_temp.rewind('12 days 1 hour');
select pg_temp.as_a();
set local role authenticated;
select results_eq('select days, cap_days, mine_gold from public.tax_status()', $$values (7, 7, 42)$$,
  'bez Kantora: 7 dób Poborcy i 21 cykli Kopalni');
reset role;
select results_eq($$select days from public.claim_tax('00000000-0000-0000-0000-000000001040')$$, $$values (7)$$,
  'odbiór bez Kantora: 7 dób');

-- postawienie Kantora zamyka oba okresy po starej pojemności i uruchamia zegary od nowa
update public.castles set data = pg_temp.castle('[[4, 10]]', 16, 3, true)
where player_id = '00000000-0000-0000-0000-000000001040';
select results_eq($$select t.chest_days, t.since, t.mine_since, t.banked_days from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-000000001040'$$,
  $$values (10::smallint, now(), now(), 0::smallint)$$, 'Kantor: skrzynia na 10 dób, zegary od nowa');

select pg_temp.rewind('12 days 1 hour');
select pg_temp.as_a();
set local role authenticated;
select results_eq('select days, cap_days, mine_gold from public.tax_status()', $$values (10, 10, 60)$$,
  'z Kantorem: 10 dób Poborcy i 30 cykli Kopalni');
select throws_ok($$update public.castle_tax set chest_days = 10$$, '42501', null, 'gracz nie ustawia pojemności');
reset role;
select pg_temp.as_b();
set local role authenticated;
select is((select count(*) from public.tax_status() where cap_days = 10), 0::bigint,
  'obcy gracz nie widzi cudzej skrzyni z Kantorem');
reset role;
select results_eq($$select days from public.claim_tax('00000000-0000-0000-0000-000000001040')$$, $$values (10)$$,
  'odbiór z Kantorem: 10 dób');
select is((pg_temp.chest()).paid, (select 7 * 4 + 42 + 10 * 4 + 60)::bigint, 'wypłacone złoto w sumie pokrycia');

-- utrata Kantora: 9 dób i 27 cykli zamkniętych po pojemności 10 zostaje, potem nic nie dochodzi
select pg_temp.rewind('9 days 1 hour');
update public.castles set data = pg_temp.castle('[]', 16, 3, true)
where player_id = '00000000-0000-0000-0000-000000001040';
select results_eq($$select t.chest_days, t.banked_days, t.mine_banked_s, t.mine_banked_gold from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-000000001040'$$,
  $$values (7::smallint, 9::smallint, 27 * 28800, 54)$$, 'utrata Kantora: zamknięte 9 dób i 27 cykli zostają');
select pg_temp.rewind('3 days');
select pg_temp.as_a();
set local role authenticated;
select results_eq('select days, cap_days, mine_gold, next_in_s from public.tax_status()', $$values (9, 7, 54, null::integer)$$,
  'bez Kantora ponad 7 dób nic nie dochodzi');
reset role;

-- ograniczenia kolumn
select throws_ok($$update public.castle_tax set chest_days = 8 where player_id = '00000000-0000-0000-0000-000000001040'$$,
  '23514', null, 'pojemność spoza 7 i 10 łamie ograniczenie kolumny');
select throws_ok($$update public.castle_tax set banked_days = 11 where player_id = '00000000-0000-0000-0000-000000001040'$$,
  '23514', null, 'ponad 10 dób łamie ograniczenie kolumny');
select throws_ok($$update public.castle_tax set mine_banked_s = 864001
    where player_id = '00000000-0000-0000-0000-000000001040'$$, '23514', null, 'czas Kopalni ponad 10 dób łamie ograniczenie');
select lives_ok($$update public.castle_tax set banked_days = 10, mine_banked_s = 864000
    where player_id = '00000000-0000-0000-0000-000000001040'$$, '10 dób mieści się w kolumnach');

-- zapis z telefonu (rola authenticated) z Kantorem: wyzwalacz (SECURITY DEFINER) liczy pojemność gracza
select pg_temp.as_b();
set local role authenticated;
update public.castles set data = pg_temp.castle('[[4, 10]]', 16, null, true)
where player_id = '00000000-0000-0000-0000-0000000010c0';
select results_eq('select cap_days from public.tax_status()', $$values (10)$$, 'zapis gracza z Kantorem: skrzynia na 10 dób');
reset role;
select is((pg_temp.chest()).chest_days, 7::smallint, 'zapis gracza B nie zmienia skrzyni gracza A');

-- zmiana podatku zamyka dobę w pojemności skrzyni
select is((select tax_percent from public.set_tax_percent('00000000-0000-0000-0000-0000000010c0', 5)), 5,
  'podatek z Kantorem się zmienia');

select * from finish();
rollback;
