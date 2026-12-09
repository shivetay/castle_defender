-- Testy czasu nowego budynku od późniejszej epoki (#950, migracja `*_new_building_time.sql`), uruchamiane przez
-- `supabase test db` (pgTAP). Kryteria: nowy budynek na pierwszym poziomie późniejszej epoki buduje się czas tego
-- poziomu ×200% (jak `BuildConfig.new_time_ms`, test `tests/test_build_age_choice.gd`), a nie sumę poziomów od startu;
-- na poziomie startowym rodzaju jak dotąd. Ukończenie nowego budynku (`private.build_need_ms`) wymaga najkrótszej
-- legalnej drogi, zlecenie w toku (`private.queue_head_ms`) czasu wejścia. Ulepszenie liczy jeden poziom jak dotąd.
-- Gracz i anon nie wołają funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(13);

-- ---- private.new_building_ms ----
select is(private.new_building_ms(3, 1), 60000::bigint, 'Wieża na 1: 60 s jak dotąd');
select is(private.new_building_ms(3, 16), 198000000::bigint, 'Wieża od IV.1: 2 × 27,5 h = 55 h (dawniej suma 127,6 h)');
select is(private.new_building_ms(3, 17), 318000000::bigint, 'Wieża na IV.2: wejście od IV.1 (55 h) i ulepszenie (33,3 h)');
select is(private.new_building_ms(1, 11), 6400000::bigint, 'Palisada od III.1: 2 × 3200 s (dawniej suma 13240 s)');
select is(private.new_building_ms(32, 6), 6500000::bigint, 'Młyn na 6 (start rodzaju): jak dotąd');
select is(private.new_building_ms(32, 11), 55000000::bigint, 'Młyn od III.1: 2 × 27500 s');
select is(private.new_building_ms(32, 5), 0::bigint, 'poniżej startu rodzaju: 0');

-- ---- build_need_ms i queue_head_ms ----
select is(private.build_need_ms('{}', '{"grid": {"buildings": [[7, 3, 16, 0, 0, 2, 2]]}}'), 198000000::bigint,
  'nowa Wieża IV.1 w zapisie: 55 h');
select is(private.build_need_ms('{"grid": {"buildings": [[7, 3, 0, 0, 0, 2, 2]]}}',
    '{"grid": {"buildings": [[7, 3, 16, 0, 0, 2, 2]]}}'), 198000000::bigint, 'ukończenie placu budowy: 55 h');
select is(private.build_need_ms('{"grid": {"buildings": [[7, 3, 15, 0, 0, 2, 2]]}}',
    '{"grid": {"buildings": [[7, 3, 16, 0, 0, 2, 2]]}}'), 99000000::bigint, 'ulepszenie 15 → 16: jeden poziom jak dotąd');
select is(private.queue_head_ms('{"grid": {"buildings": [[7, 3, 0, 0, 0, 2, 2]]}, "queue": {"orders": [{"building_id": 7, "level": 16}]}}'),
  198000000::bigint, 'zlecenie nowej Wieży IV.1 w toku: 55 h');
select is(private.queue_head_ms('{"grid": {"buildings": [[7, 3, 0, 0, 0, 2, 2]]}, "queue": {"orders": [{"building_id": 7, "level": 1}]}}'),
  60000::bigint, 'zlecenie nowej Wieży na 1: jak dotąd');

set local role authenticated;
select throws_ok($$select private.new_building_ms(3, 16)$$, '42501', null, 'gracz nie wywoła new_building_ms');
reset role;

select * from finish();
rollback;
