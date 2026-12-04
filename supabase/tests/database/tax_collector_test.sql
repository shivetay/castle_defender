-- Testy Poborcy podatkowego (#372, ADR 0090, migracja `*_tax_collector.sql`), uruchamiane przez `supabase test db`
-- (pgTAP). Kryteria: Poborca (rodzaj 47) kosztuje i buduje się jak Koszary, wymaga G28, stoi najwyżej jeden i bez
-- poziomów; G28 jest w drzewku w epoce I bez wymagań. Skrzynia: zegar startuje z gotowym Poborcą w zapisie zamku,
-- pełne doby po stawce epoki zamku (epoka + 1), najwyżej 7 dób, zmiana epoki i wyburzenie zamykają pełne doby po
-- starej stawce. Odbiór tylko przez service_role: złoto do castle_loot_pending i do pokrycia złota, zegar przesunięty
-- o pełne doby, pusta skrzynia `tax_empty`. Gracz czyta tylko swoją skrzynię i jej nie zmienia, obcy nic, anon nic.
-- Te same liczby pilnuje `tests/test_tax_collector.gd`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(43);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000372a1'),  -- gracz A (Poborca)
  ('00000000-0000-0000-0000-0000000372b1');  -- gracz B (bez Poborcy)

create function pg_temp.as_a() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000372a1", "role": "authenticated"}', true)
$$;
create function pg_temp.as_b() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000372b1", "role": "authenticated"}', true)
$$;

-- Zamek: Dwór na poziomie `p_manor`, donżon, Poborcy z listy `p_collectors` ([id, poziom] każdy), badania `p_done`.
create function pg_temp.castle(p_collectors jsonb, p_manor integer default 1,
  p_done jsonb default '["G28"]') returns jsonb language sql as $$
  select jsonb_build_object(
    'grid', jsonb_build_object('buildings',
      jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 4, 4), jsonb_build_array(2, 21, 1, 40, 40, 2, 2))
      || coalesce((select jsonb_agg(jsonb_build_array(c -> 0, 47, c -> 1, 10 + 3 * (c ->> 0)::integer, 10, 2, 2))
          from jsonb_array_elements(p_collectors) c), '[]'::jsonb)),
    'economy', jsonb_build_object('amounts', '[0, 0, 0, 0]'::jsonb),
    'research', jsonb_build_object('done', p_done))
$$;

-- Skrzynia gracza A z cofniętym zegarem: `p_ago` temu start okresu (zapis serwera, jakby czas minął).
create function pg_temp.rewind(p_ago interval) returns void language sql as $$
  update public.castle_tax set since = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000372a1'
$$;
create function pg_temp.tax() returns public.castle_tax language sql as $$
  select * from public.castle_tax where player_id = '00000000-0000-0000-0000-0000000372a1'
$$;

-- ---- budynek i technologia ----
select is(private.build_cost(47, 1), private.build_cost(18, 1), 'Poborca kosztuje jak Koszary');
select is(private.build_time_ms(47, 1), private.build_time_ms(18, 1), 'Poborca buduje się jak Koszary');
select is(private.build_time_ms(46, 1), 60000::bigint, 'Warsztat bez zmian');
select ok(private.locked_new_building('{}', pg_temp.castle('[[3, 1]]', 1, '[]')), 'Poborca bez G28 odrzucony');
select ok(not private.locked_new_building('{}', pg_temp.castle('[[3, 1]]')), 'Poborca z G28 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[3, 1]]')), null::text, 'jeden Poborca przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[3, 0]]')), null::text, 'plac budowy Poborcy przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[3, 1], [4, 0]]')), 'bad_building',
  'drugi Poborca (plac budowy) odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle('[[3, 2]]', 6, '["G28", "O1", "G1", "A7"]')),
  'building_over_manor', 'Poborca bez poziomów: poziom 2 odrzucony także przy Dworze 6');
select is(private.tech_tree() -> 'G28', '[0, []]'::jsonb, 'G28 w epoce I bez wymagań');

-- ---- uprawnienia ----
select ok((select c.relrowsecurity from pg_class c where c.oid = 'public.castle_tax'::regclass), 'RLS na skrzyni');
select ok(not has_table_privilege('authenticated', 'public.castle_tax', 'INSERT'), 'gracz nie dodaje skrzyni');
select ok(not has_table_privilege('authenticated', 'public.castle_tax', 'UPDATE'), 'gracz nie zmienia skrzyni');
select ok(not has_table_privilege('authenticated', 'public.castle_tax', 'DELETE'), 'gracz nie usuwa skrzyni');
select ok(not has_table_privilege('anon', 'public.castle_tax', 'SELECT'), 'anon nie czyta skrzyni');
select ok(not has_function_privilege('authenticated', 'public.claim_tax(uuid)', 'EXECUTE'), 'gracz nie odbiera sam');
select ok(not has_function_privilege('anon', 'public.claim_tax(uuid)', 'EXECUTE'), 'anon nie odbiera');
select ok(has_function_privilege('authenticated', 'public.tax_status()', 'EXECUTE'), 'gracz pyta o stan skrzyni');
select ok(not has_function_privilege('anon', 'public.tax_status()', 'EXECUTE'), 'anon nie pyta o skrzynię');

-- ---- zegar ----
-- tylko wyzwalacz skrzyni: reguły zapisu zamku (czas budowy i badań, zapasy) mają własne testy, a tu zmiana epoki
-- i wyburzenie przyszłyby od nich z odmową; ALTER cofa rollback na końcu
alter table public.castles disable trigger user;
alter table public.castles enable trigger castles_tax;
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000000372a1', 1, 12, pg_temp.castle('[[3, 0]]')),
  ('00000000-0000-0000-0000-0000000372b1', 2, 12, pg_temp.castle('[]'));
select is((select count(*) from public.castle_tax), 0::bigint, 'plac budowy nie uruchamia zegara');

update public.castles set data = pg_temp.castle('[[3, 1]]') where player_id = '00000000-0000-0000-0000-0000000372a1';
select is((pg_temp.tax()).since, now(), 'gotowy Poborca: zegar startuje teraz');
select is((pg_temp.tax()).age, 0::smallint, 'stawka epoki I');

select pg_temp.rewind('2 days 5 hours');
select pg_temp.as_a();
set local role authenticated;
select results_eq('select gold, days, cap_days, rate from public.tax_status()', $$values (2, 2, 7, 1)$$,
  'po 2 dobach i 5 h: 2 zł za 2 doby');
select is((select next_in_s from public.tax_status()), 19 * 3600, 'następna doba za 19 h');
select is((select count(*) from public.castle_tax), 1::bigint, 'gracz widzi tylko swoją skrzynię');
select throws_ok($$update public.castle_tax set banked_gold = 500$$, '42501', null, 'gracz nie dopisuje złota');
reset role;
select pg_temp.as_b();
set local role authenticated;
select is((select count(*) from public.tax_status()), 0::bigint, 'obcy gracz nie widzi cudzej skrzyni');
select is((select count(*) from public.castle_tax), 0::bigint, 'obcy gracz nie czyta cudzej skrzyni');
reset role;

-- zmiana zapisu bez zmiany Poborcy i epoki: zegar biegnie dalej
update public.castles set data = pg_temp.castle('[[3, 1]]') || '{"profile": {}}' where player_id = '00000000-0000-0000-0000-0000000372a1';
select is((pg_temp.tax()).since, now() - interval '2 days 5 hours', 'zwykły zapis nie rusza zegara');

-- zmiana epoki: 2 pełne doby po starej stawce do skrzyni, zegar od nowa po nowej
update public.castles set data = pg_temp.castle('[[3, 1]]', 6, '["G28", "O1", "G1", "A7"]')
where player_id = '00000000-0000-0000-0000-0000000372a1';
select results_eq($$select t.banked_days, t.banked_gold, t.age, t.since from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-0000000372a1'$$,
  $$values (2::smallint, 2, 1::smallint, now())$$, 'nowa epoka: 2 doby po 1 zł zamknięte, zegar po 2 zł');

-- limit: 10 dób w epoce II, a w skrzyni są już 2 → dochodzi 5 dób po 2 zł
select pg_temp.rewind('10 days 1 hour');
select pg_temp.as_a();
set local role authenticated;
select results_eq('select gold, days, next_in_s from public.tax_status()', $$values (12, 7, null::integer)$$,
  'skrzynia pełna: 7 dób (2 + 5), 12 zł, bez odliczania');
reset role;

-- ---- odbiór ----
select throws_ok($$select * from public.claim_tax('00000000-0000-0000-0000-0000000372b1')$$, 'P0001', 'tax_empty',
  'bez Poborcy nic do odebrania');
select results_eq($$select gold, days from public.claim_tax('00000000-0000-0000-0000-0000000372a1')$$,
  $$values (12, 7)$$, 'odbiór pełnej skrzyni: 12 zł');
select is((select l.amounts from public.castle_loot_pending l where l.player_id = '00000000-0000-0000-0000-0000000372a1'),
  '{0, 0, 0, 12}'::bigint[], 'złoto czeka na zapis zamku');
select results_eq($$select t.banked_days, t.banked_gold, t.paid, t.since from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-0000000372a1'$$,
  $$values (0::smallint, 0, 12::bigint, now() - interval '1 hour')$$,
  'skrzynia pusta, zegar o 10 pełnych dób dalej (doby ponad limit przepadły), reszta doby zostaje');
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000372a1', '{}', 0),
  private.ruler_gold_left('00000000-0000-0000-0000-0000000372b1', '{}', 0) + 12, 'pokrycie złota +12 zł');
select throws_ok($$select * from public.claim_tax('00000000-0000-0000-0000-0000000372a1')$$, 'P0001', 'tax_empty',
  'drugi odbiór w tej samej dobie: pusto');

-- wyburzenie: pełne doby zostają w skrzyni, zegar staje
select pg_temp.rewind('1 day 2 hours');
update public.castles set data = pg_temp.castle('[]', 6, '["G28", "O1", "G1", "A7"]')
where player_id = '00000000-0000-0000-0000-0000000372a1';
select results_eq($$select t.banked_days, t.banked_gold, t.since from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-0000000372a1'$$,
  $$values (1::smallint, 2, null::timestamptz)$$, 'wyburzenie: doba po 2 zł zostaje, zegar stoi');
select pg_temp.as_a();
set local role authenticated;
select results_eq('select gold, days, next_in_s from public.tax_status()', $$values (2, 1, null::integer)$$,
  'stojący zegar: 2 zł do odebrania, bez odliczania');
reset role;
select results_eq($$select gold, days from public.claim_tax('00000000-0000-0000-0000-0000000372a1')$$,
  $$values (2, 1)$$, 'odbiór po wyburzeniu: 2 zł');
select is((select t.paid from public.castle_tax t where t.player_id = '00000000-0000-0000-0000-0000000372a1'),
  14::bigint, 'suma wypłat 14 zł');

-- zapis z telefonu (rola authenticated) uruchamia zegar: wyzwalacz pisze skrzynię jako SECURITY DEFINER
select pg_temp.as_b();
set local role authenticated;
update public.castles set data = pg_temp.castle('[[3, 1]]') where player_id = '00000000-0000-0000-0000-0000000372b1';
reset role;
select is((select t.since from public.castle_tax t where t.player_id = '00000000-0000-0000-0000-0000000372b1'), now(),
  'zapis gracza z gotowym Poborcą uruchamia jego zegar');

-- reset zamku i usunięcie konta kasują skrzynię razem z zamkiem
delete from public.castles where player_id = '00000000-0000-0000-0000-0000000372a1';
select is((select count(*) from public.castle_tax t where t.player_id = '00000000-0000-0000-0000-0000000372a1'), 0::bigint,
  'bez zamku nie ma skrzyni');

select * from finish();
rollback;
