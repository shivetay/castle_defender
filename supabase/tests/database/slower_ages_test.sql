-- Testy wolniejszych epok, część liczbowa (#1025, ADR 0145, migracja `*_slower_ages_numbers.sql`), uruchamiane przez
-- `supabase test db` (pgTAP). Kryteria: przebudowa Dworu trwa 10 h, 26 h, 50 h i 86 h, produkcja Chaty drwala, Pola
-- i spichlerza, Rybaka i Kamieniołomu jest o 10% mniejsza (gród dalej 20/h), utrzymanie każdej jednostki jest ×2,
-- a gracz nie woła tych funkcji. Te same liczby liczy `tests/test_slower_ages.gd`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(13);

-- ---- czasy Dworu ----
select is(private.build_time_ms(5, 10), 36000000::bigint, 'przebudowa Dworu na II: 10 h');
select is(private.build_time_ms(5, 15), 93600000::bigint, 'przebudowa Dworu na III: 26 h');
select is(private.build_time_ms(5, 20), 180000000::bigint, 'przebudowa Dworu na IV: 50 h');
select is(private.build_time_ms(5, 25), 309600000::bigint, 'przebudowa Dworu na V: 86 h');
select is(private.build_time_ms(5, 9), 0::bigint, 'Dwór w środku epoki dalej bez czasu');

-- ---- produkcja −10% ----
select is(private.food_production('{"grid": {"buildings": [[1, 16, 1, 0, 0, 2, 2], [2, 28, 1, 4, 0, 2, 2]]}}'), 110,
  'gród 20 + Rybak 1 (36) + Pole 1 (54)');
select is(private.production_max('{}', '{"grid": {"buildings": [[1, 4, 25, 0, 0, 2, 2], [2, 30, 25, 4, 0, 2, 2]]}}'),
  '{1730, 1271, 20, 0}'::bigint[], 'Chata drwala V.5 (1710) i Kamieniołom V.5 (1251) plus gród 20');

-- ---- utrzymanie ×2 ----
select is(array[private.unit_upkeep(0), private.unit_upkeep(6), private.unit_upkeep(11), private.unit_upkeep(27)],
  array[2, 4, 10, 20], 'Topornik 2, Jeździec 4, Taran 10, Wieża oblężnicza 20');
select ok((select bool_and(private.unit_upkeep(u) >= 2 and private.unit_upkeep(u) % 2 = 0) from generate_series(0, 42) u),
  'każda jednostka je parzystą liczbę żywności, co najmniej 2');

-- ---- uprawnienia ----
set local role authenticated;
select throws_ok($$select private.build_time_ms(5, 10)$$, '42501', null, 'gracz nie wywoła build_time_ms');
select throws_ok($$select private.food_production('{}'::jsonb)$$, '42501', null, 'gracz nie wywoła food_production');
select throws_ok($$select private.production_max('{}', '{}')$$, '42501', null, 'gracz nie wywoła production_max');
select throws_ok($$select private.unit_upkeep(0)$$, '42501', null, 'gracz nie wywoła unit_upkeep');
reset role;

select * from finish();
rollback;
