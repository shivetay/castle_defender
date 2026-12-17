-- Testy Mennicy (#1039, ADR 0148, migracja `*_mint.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Mennica to Odlewnia złota (rodzaj 54) od poziomu 7 (epoka III); przebudowa na poziom 7 (także w kolejce)
-- wymaga G32, a budynek rośnie dalej jak każdy budynek złota (3 poziomy na epokę Dworu), każdy poziom kosztuje też złoto;
-- G32 jest w drzewku w epoce III z wymaganiem G31 i G23 i kosztuje 100 zł dopłaty; nowe przejście III → IV bez G32 jest
-- zablokowane (także pierwszy zapis zamku i przebudowa Dworu w kolejce), a zamek już w epoce IV nic nie traci. Gotowa
-- Mennica podnosi złoto Kopalni o 2 zł na cykl (kolumna przyjmuje premię 0..2), a przebudowa Odlewni na Mennicę zamyka
-- okres Kopalni po starej stawce. Gracz czyta tylko swoją skrzynię, obcy nic.
-- Te same liczby pilnuje `tests/test_mint.gd`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(38);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000001039'),  -- gracz A (Kopalnia i Mennica)
  ('00000000-0000-0000-0000-0000000010b9');  -- gracz B (obcy, potem zapis z telefonu)

create function pg_temp.as_a() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000000001039", "role": "authenticated"}', true)
$$;
create function pg_temp.as_b() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000010b9", "role": "authenticated"}', true)
$$;

-- Zamek: Dwór na poziomie `p_manor`, donżon, Kopalnia na poziomie `p_mine` (null: bez Kopalni), Odlewnie złota
-- z listy `p_foundries` ([id, poziom] każda), badania `p_done` (domyślnie z G32).
create function pg_temp.castle(p_foundries jsonb, p_manor integer default 15, p_mine integer default null,
  p_done jsonb default '["O1", "G1", "A7", "G4", "G30", "G6", "G31", "G22", "G23", "A12", "G32"]') returns jsonb
language sql as $$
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
-- Badania bez G32.
create function pg_temp.no_g32() returns jsonb language sql as $$
  select '["O1", "G1", "A7", "G4", "G30", "G6", "G31", "G22", "G23", "A12"]'::jsonb
$$;

create function pg_temp.chest() returns public.castle_tax language sql as $$
  select * from public.castle_tax where player_id = '00000000-0000-0000-0000-000000001039'
$$;
-- Zegar Kopalni gracza A cofnięty o `p_ago` (zapis serwera, jakby czas minął).
create function pg_temp.rewind(p_ago interval) returns void language sql as $$
  update public.castle_tax set mine_since = now() - p_ago where player_id = '00000000-0000-0000-0000-000000001039'
$$;

-- ---- technologia i koszt ----
select is(private.tech_tree() -> 'G32', '[2, ["G31", "G23"]]'::jsonb, 'G32 w epoce III, wymaga G31 i G23');
select is(private.research_tech_cost('G32'), array[7020, 3510, 3510, 10]::bigint[], 'G32 przejścia: 10 zł (ADR 0175)');
select is(private.build_cost(54, 7), array[1035, 690, 460, 125]::bigint[], 'Mennica poziom 7 (III.1): koszt i 125 zł');
select is(private.build_cost(54, 9), array[1755, 1170, 780, 375]::bigint[], 'poziom 9 (III.3): 375 zł');
select is(private.build_cost(54, 10), array[2250, 1500, 1000, 312]::bigint[], 'poziom 10 (IV.1): 312 zł (×2,5 na epokę)');

-- ---- poziomy ----
select is(private.castle_buildings_problem(pg_temp.castle('[[4, 7]]')), null::text, 'epoka III: Mennica 7 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[4, 9]]')), null::text, 'epoka III: Mennica 9 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[4, 10]]')), 'building_over_manor',
  'Dwór epoki III: poziom 10 odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle('[[4, 12]]', 16)), null::text,
  'epoka IV: Mennica rośnie dalej do 12');
select is(private.castle_buildings_problem(pg_temp.castle('[[4, 7]]', 10)), 'building_over_manor',
  'Dwór epoki II: Mennica odrzucona');

-- ---- przebudowa Odlewni na Mennicę ----
select ok(private.locked_new_building(pg_temp.castle('[[4, 6]]', 15, null, pg_temp.no_g32()),
    pg_temp.castle('[[4, 7]]', 15, null, pg_temp.no_g32())), 'Odlewnia 6 → 7 bez G32 odrzucona');
select ok(not private.locked_new_building(pg_temp.castle('[[4, 6]]'), pg_temp.castle('[[4, 7]]')),
  'Odlewnia 6 → 7 z G32 przechodzi');
select ok(private.locked_new_building(pg_temp.castle('[[4, 6]]', 15, null, pg_temp.no_g32()),
    pg_temp.castle('[[4, 6]]', 15, null, pg_temp.no_g32()) || '{"queue": {"orders": [{"building_id": 4, "level": 7}]}}'),
  'przebudowa na Mennicę w kolejce bez G32 odrzucona');
select ok(not private.locked_new_building(pg_temp.castle('[[4, 6]]'),
    pg_temp.castle('[[4, 6]]') || '{"queue": {"orders": [{"building_id": 4, "level": 7}]}}'),
  'przebudowa na Mennicę w kolejce z G32 przechodzi');
select ok(not private.locked_new_building(pg_temp.castle('[[4, 5]]', 15, null, pg_temp.no_g32()),
    pg_temp.castle('[[4, 6]]', 15, null, pg_temp.no_g32())), 'Odlewnia 5 → 6 nie wymaga G32');

-- ---- przejście III → IV ----
select ok(private.locked_new_building(pg_temp.castle('[]', 15, null, pg_temp.no_g32()),
    pg_temp.castle('[]', 16, null, pg_temp.no_g32())), 'nowe przejście III → IV bez G32 odrzucone');
select ok(not private.locked_new_building(pg_temp.castle('[]', 15), pg_temp.castle('[]', 16)),
  'przejście III → IV z G32 przechodzi');
select ok(private.locked_new_building(pg_temp.castle('[]', 15, null, pg_temp.no_g32()),
    pg_temp.castle('[]', 15, null, pg_temp.no_g32()) || '{"queue": {"orders": [{"building_id": 1, "level": 16}]}}'),
  'Dwór 15 z przebudową na IV w kolejce bez G32 odrzucony');
select ok(not private.locked_new_building(pg_temp.castle('[]', 15),
    pg_temp.castle('[]', 15) || '{"queue": {"orders": [{"building_id": 1, "level": 16}]}}'),
  'Dwór 15 z przebudową na IV w kolejce z G32 przechodzi');
select ok(private.locked_new_building(private.start_buildings(pg_temp.castle('[]', 16, null, pg_temp.no_g32())),
    pg_temp.castle('[]', 16, null, pg_temp.no_g32())), 'pierwszy zapis zamku (INSERT) w epoce IV bez G32 odrzucony');
select ok(not private.locked_new_building(private.start_buildings(pg_temp.castle('[]', 16)), pg_temp.castle('[]', 16)),
  'pierwszy zapis zamku (INSERT) w epoce IV z G32 przechodzi');
select ok(not private.locked_new_building(pg_temp.castle('[]', 16, null, pg_temp.no_g32()),
    pg_temp.castle('[]', 16, null, pg_temp.no_g32()) || '{"profile": {}}'), 'zamek już w epoce IV bez G32 nic nie traci');
select is(private.castle_buildings_problem(pg_temp.castle('[]', 16, null, pg_temp.no_g32())), null::text,
  '`age_locked` dalej bez G32');

-- ---- premia ----
select is(private.mine_bonus(pg_temp.castle('[[4, 7]]', 15, 1)), 2::smallint, 'gotowa Mennica: +2 zł na cykl');
select is(private.mine_bonus(pg_temp.castle('[[4, 6]]', 15, 1)), 1::smallint, 'Odlewnia 6: +1 zł na cykl');
select is(private.mine_bonus(pg_temp.castle('[[4, 0]]', 15, 1)), 0::smallint, 'plac budowy: bez premii');

-- ---- uprawnienia i ograniczenie kolumny ----
select ok(not has_function_privilege('authenticated', 'private.mine_bonus(jsonb)', 'EXECUTE'), 'gracz nie woła premii');
select ok(not has_table_privilege('authenticated', 'public.castle_tax', 'UPDATE'), 'gracz nie zmienia skrzyni');

-- ---- zegar ----
-- tylko wyzwalacz skrzyni: reguły zapisu zamku mają własne testy; ALTER cofa rollback na końcu
alter table public.castles disable trigger user;
alter table public.castles enable trigger castles_tax;
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-000000001039', 1, 12, pg_temp.castle('[[4, 6]]', 15, 1)),
  ('00000000-0000-0000-0000-0000000010b9', 2, 12, pg_temp.castle('[]'));
select is((pg_temp.chest()).mine_bonus, 1::smallint, 'Kopalnia z Odlewnią 6: premia 1');
select throws_ok($$update public.castle_tax set mine_bonus = 3 where player_id = '00000000-0000-0000-0000-000000001039'$$,
  '23514', null, 'premia ponad 2 łamie ograniczenie kolumny');

-- przebudowa na Mennicę: 2 pełne cykle po 3 zł zamknięte, zegar od nowa po 4 zł
select pg_temp.rewind('2 days 5 hours');
update public.castles set data = pg_temp.castle('[[4, 7]]', 15, 1) where player_id = '00000000-0000-0000-0000-000000001039';
select results_eq($$select t.mine_banked_s, t.mine_banked_gold, t.mine_level, t.mine_bonus, t.mine_since
    from public.castle_tax t where t.player_id = '00000000-0000-0000-0000-000000001039'$$,
  $$values (2 * 86400, 6, 1::smallint, 2::smallint, now())$$, 'Mennica zamyka okres po starej stawce, premia 2 od teraz');

select pg_temp.rewind('1 day 1 hour');
select pg_temp.as_a();
set local role authenticated;
select results_eq('select mine_gold, mine_rate, mine_next_in_s from public.tax_status()',
  $$values (10, 4, 23 * 3600)$$, 'z Mennicą: 6 zł zamknięte i cykl po 4 zł');
select throws_ok($$update public.castle_tax set mine_bonus = 2$$, '42501', null, 'gracz nie ustawia premii');
reset role;
select pg_temp.as_b();
set local role authenticated;
select is((select count(*) from public.tax_status()), 0::bigint, 'obcy gracz nie widzi cudzej Mennicy');
reset role;

-- odbiór: złoto Kopalni z premią Mennicy
select results_eq($$select gold from public.claim_tax('00000000-0000-0000-0000-000000001039')$$,
  $$values (10)$$, 'odbiór: 6 zł zamknięte i 4 zł cyklu z Mennicą');
select is((pg_temp.chest()).mine_bonus, 2::smallint, 'po odbiorze premia Mennicy zostaje');

-- zapis z telefonu (rola authenticated) z Mennicą: wyzwalacz (SECURITY DEFINER) liczy premię gracza
select pg_temp.as_b();
set local role authenticated;
update public.castles set data = pg_temp.castle('[[4, 8]]', 15, 2) where player_id = '00000000-0000-0000-0000-0000000010b9';
reset role;
select results_eq($$select t.mine_since, t.mine_level, t.mine_bonus from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-0000000010b9'$$,
  $$values (now(), 2::smallint, 2::smallint)$$, 'zapis gracza z Kopalnią i Mennicą: zegar z premią 2');
select is((pg_temp.chest()).mine_bonus, 2::smallint, 'zapis gracza B nie zmienia skrzyni gracza A');

select * from finish();
rollback;
