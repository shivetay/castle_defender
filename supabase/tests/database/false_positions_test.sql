-- Testy Fałszywych śladów (S4) i Fałszywych stanowisk (S6, #448, ADR 0188, migracja `*_false_positions.sql`),
-- uruchamiane przez `supabase test db` (pgTAP). Kryteria: Fałszywe stanowisko (rodzaj 56) kosztuje pół baszty III.1,
-- wymaga S6 i epoki III, stoi tylko na poziomie 11, najwyżej 2 na zamek; zapis z nim zlicza cały koszt (L22). Raport
-- zwiadu z makietą i fałszywą pułapką jest identyczny z raportem zamku, w którym stoi baszta i prawdziwa pułapka,
-- a oddział ze śladem widać tylko na kratce śladu, bez trasy patrolu. Obrona: ślad wymaga S4, żywego oddziału i kratki
-- na mapie, fałszywe pułapki mają limit 2 na gotową makietę. Obcy gracz cudzego zamku nie zmieni ani nie zobaczy.
-- Te same liczby liczy `tests/test_false_positions.gd`. Testy biegną też na projekcie w chmurze, w transakcji,
-- która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(57);

-- Zamek epoki III: Dwór 11, donżon 11, Magazyn 11, Chata łowcy (Wilczy dół) i budynki `p_more`, dwa oddziały.
create function pg_temp.castle(p_more jsonb default '[]', p_defense jsonb default '{}',
    p_amounts jsonb default '[0, 0, 0, 0]', p_queue jsonb default '[]', p_techs jsonb default '["S1", "S2", "S4", "S6"]')
returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings',
      '[[1, 5, 11, 30, 30, 4, 4], [2, 21, 11, 40, 40, 2, 2], [3, 25, 11, 10, 10, 2, 2], [4, 16, 1, 50, 30, 2, 2]]'::jsonb
        || p_more),
    'economy', jsonb_build_object('amounts', p_amounts),
    'queue', jsonb_build_object('orders', p_queue),
    'defense', p_defense,
    'research', jsonb_build_object('done',
      '["O1", "G1", "G4", "G6", "A2", "A7", "A43", "G18", "G19", "G30", "G31", "O2"]'::jsonb || p_techs),
    'recruitment', jsonb_build_object('squads', '[[1, 0, 5], [2, 0, 5]]'::jsonb, 'orders', '[]'::jsonb))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb, jsonb, jsonb, jsonb) to authenticated;
-- gotowa makieta 14,10 i jej odpowiednik: baszta na tej samej kratce
create function pg_temp.decoy() returns jsonb language sql as $$ select '[[9, 56, 11, 14, 10, 2, 2]]'::jsonb $$;
grant execute on function pg_temp.decoy() to authenticated;
create function pg_temp.problem(p_defense jsonb, p_more jsonb default pg_temp.decoy(),
    p_techs jsonb default '["S1", "S2", "S4", "S6"]') returns text language sql as $$
  select private.defense_problem(pg_temp.castle(p_more, p_defense, '[0, 0, 0, 0]', '[]', p_techs))
$$;
-- raport całej mapy
create function pg_temp.report(p_more jsonb, p_defense jsonb) returns jsonb language sql as $$
  select private.scout_intel(pg_temp.castle(p_more, p_defense), p_defense, array[0, 0, 64, 64])
$$;

-- ---- koszt, czas i technologia ----
select is(private.build_cost(56, 11), '{1920, 640, 640, 0}'::bigint[], 'makieta: 1920 Dr, 640 Ka, 640 Ży, bez złota');
select is((select array_agg(v * 2 order by n) from unnest(private.build_cost(56, 11)) with ordinality c(v, n) where n <= 3),
  (private.build_cost(3, 11))[1:3], 'pół kosztu baszty III.1');
select is(private.build_time_ms(56, 11), 16500000::bigint, 'czas poziomu 11');
select is(private.new_building_ms(56, 11), 16500000::bigint, 'nowa makieta: czas samego poziomu 11, bez poziomów 1..10');
select ok(private.locked_new_building(pg_temp.castle(), pg_temp.castle(pg_temp.decoy(), '{}', '[0, 0, 0, 0]', '[]', '["S1", "S2", "S4"]')),
  'bez S6 odrzucona');
select ok(not private.locked_new_building(pg_temp.castle(), pg_temp.castle(pg_temp.decoy())), 'z S6 przechodzi');
select is(jsonb_build_array(private.tech_tree() -> 'S4', private.tech_tree() -> 'S6'), '[[1, ["S2"]], [2, ["S4"]]]'::jsonb,
  'S4 (epoka II po S2) i S6 (epoka III po S4) w drzewku serwera');

-- ---- zabudowa: tylko poziom 0 albo 11, najwyżej 2, od epoki III ----
select is(private.castle_buildings_problem(pg_temp.castle(pg_temp.decoy())), null::text, 'makieta III.1 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[9, 56, 0, 14, 10, 2, 2]]')), null::text, 'plac budowy przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[9, 56, 10, 14, 10, 2, 2]]')), 'bad_building', 'poziom 10 odrzucony');
select is(private.castle_buildings_problem(jsonb_set(pg_temp.castle('[[9, 56, 12, 14, 10, 2, 2]]'),
  '{grid,buildings,0,2}', '13')), 'bad_building', 'makiety nie da się ulepszyć');
select ok(not private.building_limit_problem(pg_temp.castle(pg_temp.decoy()),
  pg_temp.castle('[[9, 56, 11, 14, 10, 2, 2], [8, 56, 11, 17, 10, 2, 2]]'), '{}'), 'dwie makiety przechodzą');
select ok(private.building_limit_problem(pg_temp.castle(pg_temp.decoy()), pg_temp.castle(
  '[[9, 56, 11, 14, 10, 2, 2], [8, 56, 11, 17, 10, 2, 2], [7, 56, 0, 20, 10, 2, 2]]'), '{}'), 'trzecia ponad limit');
select isnt(private.castle_buildings_problem(jsonb_set(pg_temp.castle('[[9, 56, 0, 14, 10, 2, 2]]'),
  '{grid,buildings,0,2}', '10')), null::text, 'w epoce II odrzucona');

-- ---- całe zlecenie w bilansie (L22): wydatek, ukończenie, anulowanie ----
create function pg_temp.site() returns jsonb language sql as $$ select '[[9, 56, 0, 14, 10, 2, 2]]'::jsonb $$;
create function pg_temp.ord() returns jsonb language sql as $$ select '[{"building_id": 9, "kind": 56, "level": 11}]'::jsonb $$;
grant execute on function pg_temp.site() to authenticated;
grant execute on function pg_temp.ord() to authenticated;
select is((select f.spend from private.build_flow(pg_temp.castle(), pg_temp.castle(pg_temp.site(), '{}', '[0, 0, 0, 0]', pg_temp.ord())) f),
  '{1920, 640, 640, 0}'::bigint[], 'zlecenie: jeden poziom, cały koszt');
select is((select f.spend || f.refund from private.build_flow(pg_temp.castle(pg_temp.site(), '{}', '[0, 0, 0, 0]', pg_temp.ord()),
  pg_temp.castle(pg_temp.decoy())) f), '{0, 0, 0, 0, 0, 0, 0, 0}'::bigint[], 'ukończenie niczego nie dolicza');
select is((select f.refund from private.build_flow(pg_temp.castle(pg_temp.site(), '{}', '[0, 0, 0, 0]', pg_temp.ord()), pg_temp.castle()) f),
  '{1920, 640, 640, 0}'::bigint[], 'anulowanie zwraca całość');
select is(private.build_need_ms(pg_temp.castle(), pg_temp.castle(pg_temp.decoy())), private.new_building_ms(56, 11),
  'ukończenie potrzebuje czasu poziomu 11');

-- ---- obrona: fałszywy ślad ----
select is(pg_temp.problem('{"orders": [[1, 0, 30, 35, []], [2, 0, 31, 35, []]], "trace": [1, 20, 20]}'), null::text,
  'ślad z S4 przechodzi');
select is(pg_temp.problem('{"trace": [1, 20, 20]}'), null::text, 'ślad oddziału bez zadania przechodzi');
select is(pg_temp.problem('{"trace": [1, 20, 20]}', '[]', '["S1", "S2"]'), 'bad_defense', 'bez S4 odrzucony');
select is(pg_temp.problem('{"trace": [7, 20, 20]}'), 'bad_defense', 'ślad oddziału, którego nie ma');
select is(pg_temp.problem('{"trace": [1, 64, 20]}'), 'bad_defense', 'ślad poza mapą');
select is(pg_temp.problem('{"trace": [1, -1, -1]}'), 'bad_defense', 'ślad bez miejsca');
select is(pg_temp.problem('{"trace": [1, 20]}'), 'bad_defense', 'ślad bez drugiej współrzędnej');
select is(pg_temp.problem('{"trace": {"squad": 1}}'), 'bad_defense', 'ślad, który nie jest tablicą');
select is(pg_temp.problem('{"trace": ["x", 20, 20]}'), 'bad_defense', 'ślad z tekstem zamiast oddziału');
select is(pg_temp.problem('{"orders": [[2, 0, 20, 20, []]], "trace": [1, 20, 20]}'), null::text,
  'inny oddział na kratce śladu nie odrzuca zapisu zamku');

-- ---- obrona: fałszywe pułapki ----
select is(pg_temp.problem('{"traps": [[0, 25, 25, 0]], "decoy_traps": [[0, 26, 25], [1, 27, 25]]}'), null::text,
  'dwie fałszywe pułapki przy jednej makiecie');
select is(pg_temp.problem('{"decoy_traps": [[0, 26, 25], [0, 27, 25], [0, 28, 25]]}'), 'bad_defense', 'trzecia ponad limit');
select is(pg_temp.problem('{"decoy_traps": [[0, 26, 25], [0, 27, 25], [0, 28, 25], [0, 29, 25]]}',
  '[[9, 56, 11, 14, 10, 2, 2], [8, 56, 11, 17, 10, 2, 2]]'), null::text, 'dwie makiety: cztery');
select is(pg_temp.problem('{"decoy_traps": [[0, 26, 25]]}', '[[9, 56, 0, 14, 10, 2, 2]]'), 'bad_defense',
  'plac budowy nie daje pułapek');
select is(pg_temp.problem('{"decoy_traps": [[0, 26, 25]]}', '[[9, 3, 11, 14, 10, 2, 2]]'), 'bad_defense',
  'zwykła baszta nie daje pułapek');
select is(pg_temp.problem('{"decoy_traps": [[3, 26, 25]]}'), 'bad_defense', 'rodzaj bez technologii');
select is(pg_temp.problem('{"decoy_traps": [[0, 26, 25, 1]]}'), 'bad_defense', 'czwarte pole odrzucone');
select is(pg_temp.problem('{"decoy_traps": [[0, 26, 25], [1, 26, 25]]}'), 'bad_defense', 'dwie na jednej kratce');
select is(pg_temp.problem('{"traps": [[0, 26, 25, 0]], "decoy_traps": [[1, 26, 25]]}'), 'bad_defense',
  'fałszywa na kratce prawdziwej');
select is(pg_temp.problem('{"decoy_traps": 5}'), 'bad_defense', 'lista, która nie jest tablicą');

-- ---- raport zwiadu nie odróżnia makiety i fałszywej pułapki od prawdziwych ----
select is(pg_temp.report(pg_temp.decoy(), '{}'), pg_temp.report('[[9, 3, 11, 14, 10, 2, 2]]', '{}'),
  'makieta: raport jak z basztą III.1');
select is(pg_temp.report('[[8, 3, 4, 20, 10, 2, 2], [7, 3, 13, 22, 10, 2, 2], [9, 56, 11, 14, 10, 2, 2]]', '{}'),
  pg_temp.report('[[8, 3, 4, 20, 10, 2, 2], [7, 3, 13, 22, 10, 2, 2], [9, 3, 13, 14, 10, 2, 2]]', '{}'),
  'makieta na poziomie najwyższej baszty');
select is(pg_temp.report(pg_temp.site(), '{}'), pg_temp.report('[[9, 3, 0, 14, 10, 2, 2]]', '{}'),
  'plac budowy makiety: raport jak plac budowy baszty');
select is(pg_temp.report(pg_temp.decoy(), '{"traps": [[0, 28, 25, 0]], "decoy_traps": [[1, 26, 25]]}'),
  pg_temp.report('[[9, 3, 11, 14, 10, 2, 2]]', '{"traps": [[0, 28, 25, 0], [1, 26, 25, 0]]}'),
  'fałszywa pułapka: raport jak z prawdziwą, także kolejność');
select is(pg_temp.report(pg_temp.decoy(), '{"traps": [[0, 28, 25, 0]], "decoy_traps": [[1, 26, 25]]}') -> 'traps',
  '[[1, 26, 25], [0, 28, 25]]'::jsonb, 'pułapki po kratkach');

-- ---- raport: oddział tylko na kratce śladu ----
select is(pg_temp.report('[]', '{"orders": [[1, 1, 30, 35, [[31, 36]]], [2, 0, 33, 35, []]], "trace": [1, 20, 20]}')
    - 'buildings' - 'region' - 'traps',
  pg_temp.report('[]', '{"orders": [[1, 0, 20, 20, []], [2, 0, 33, 35, []]]}') - 'buildings' - 'region' - 'traps',
  'patrol ze śladem: raport jak oddział stojący na kratce śladu, bez trasy');
select is(pg_temp.report('[]', '{"orders": [[1, 0, 30, 35, []]], "trace": [2, 20, 20]}') -> 'squads',
  pg_temp.report('[]', '{"orders": [[1, 0, 30, 35, []], [2, 0, 20, 20, []]]}') -> 'squads',
  'ślad oddziału bez zadania: w kolejności oddziałów');
select is(private.scout_intel(pg_temp.castle(), '{"orders": [[1, 0, 30, 35, []]], "trace": [1, 20, 20]}',
  array[28, 33, 5, 5]) -> 'squads', '[]'::jsonb, 'zwiad prawdziwego miejsca nic nie pokazuje');
select is(private.scout_intel(pg_temp.castle(), '{"trace": [7, 20, 20]}', array[0, 0, 64, 64]) -> 'squads', '[]'::jsonb,
  'ślad oddziału spoza zamku nic nie pokazuje');

-- ---- zapis gracza: właściciel tak, obcy nie ----
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000448a1'), ('00000000-0000-0000-0000-0000000448b2');
update public.players set attack_rating = 44810, defense_rating = 44810, age = 2
  where id in ('00000000-0000-0000-0000-0000000448a1', '00000000-0000-0000-0000-0000000448b2');
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000448a1', 4481, 12, pg_temp.castle('[]', '{}', '[3000, 1000, 1000, 50]'));
create function pg_temp.push(p_castle jsonb) returns void language sql as $$
  update public.castles set data = p_castle where player_id = '00000000-0000-0000-0000-0000000448a1'
$$;
grant execute on function pg_temp.push(jsonb) to authenticated;

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000448a1", "role": "authenticated"}', true);
select throws_ok($$select pg_temp.push(pg_temp.castle(pg_temp.site(), '{}', '[3000, 1000, 1000, 50]', pg_temp.ord()))$$,
  'PT422', 'economy_too_fast', 'makieta bez zapłaty odrzucona');
select lives_ok($$select pg_temp.push(pg_temp.castle(pg_temp.site(), '{}', '[1080, 360, 360, 50]', pg_temp.ord()))$$,
  'uczciwe zlecenie za pełny koszt przyjęte');
reset role;
-- czas budowy minął (kredyt czasu ustawia serwer; zapis bez roli gracza jest zaufany)
update public.castles set build_credit_ms = 100000000 where player_id = '00000000-0000-0000-0000-0000000448a1';
set local role authenticated;
select lives_ok($$select pg_temp.push(pg_temp.castle(pg_temp.decoy(),
  '{"orders": [[1, 0, 30, 35, []]], "trace": [1, 20, 20], "decoy_traps": [[0, 26, 25], [1, 27, 25]]}', '[1080, 360, 360, 50]'))$$,
  'ukończona makieta ze śladem i fałszywymi pułapkami przyjęta');
select throws_ok($$select pg_temp.push(pg_temp.castle(pg_temp.decoy(),
  '{"decoy_traps": [[0, 26, 25], [1, 27, 25], [0, 28, 25]]}', '[1080, 360, 360, 50]'))$$,
  'PT422', 'bad_defense', 'trzecia fałszywa pułapka odrzucona przy zapisie');
select throws_ok($$select pg_temp.push(pg_temp.castle('[[9, 56, 11, 14, 10, 2, 2], [8, 56, 0, 17, 10, 2, 2],
  [7, 56, 0, 20, 10, 2, 2]]', '{}', '[1080, 360, 360, 50]'))$$, 'PT422', null, 'trzecia makieta odrzucona przy zapisie');
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000448b2", "role": "authenticated"}', true);
select is_empty($$update public.castles set data = pg_temp.castle()
  where player_id = '00000000-0000-0000-0000-0000000448a1' returning player_id$$, 'obcy gracz nie zmieni cudzego zamku');
select is_empty($$select data from public.castles where player_id = '00000000-0000-0000-0000-0000000448a1'
  union all select data from public.defense_layouts where player_id = '00000000-0000-0000-0000-0000000448a1'$$,
  'ani nie przeczyta zamku i obrony, w których widać, co jest fałszywe');

-- ---- gracz nie woła funkcji serwera ----
select throws_ok($$select private.decoy_trap_limit('{}')$$, '42501', null, 'gracz nie wywoła decoy_trap_limit');
select throws_ok($$select private.disguise_level('{}')$$, '42501', null, 'gracz nie wywoła disguise_level');
select throws_ok($$select private.trace_squad('{}')$$, '42501', null, 'gracz nie wywoła trace_squad');
reset role;

select * from finish();
rollback;
