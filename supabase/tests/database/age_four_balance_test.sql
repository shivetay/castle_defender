-- Testy szkieletu epoki IV (#607, ADR 0060), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer liczy poziomy 16–20 tymi samymi liczbami co gra (koszt i czas z ciągłej krzywej, umocnienia
-- z połową przyrostu ponad poziom 15, Dwór z tabeli, Magazyn, tempo szkolenia, Młyn, limit armii i pułapek,
-- badania epoki IV i najwyższy poziom doktryn; te same wartości liczą testy gry `tests/test_age_four.gd`),
-- przejście III → IV wymaga Dworu 16 i A12, donżon stoi też na poziomie 16, zapis zamku właściciela podnosi jego
-- epokę do IV, obcy gracz cudzej epoki nie zmieni, a gracz nie woła funkcji serwera.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa: liczą tylko swoje konta.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(47);

-- ---- koszt budowy (BuildConfig.cost) ----
select is(private.build_cost(3, 15), '{9120, 3040, 3040, 0}'::bigint[], 'Wieża III.5 bez zmian: 7600 procent');
select is(private.build_cost(3, 16), '{11160, 3720, 3720, 0}'::bigint[], 'Wieża IV.1: 9300 procent');
select is(private.build_cost(3, 20), '{23760, 7920, 7920, 0}'::bigint[], 'Wieża IV.5: 19800 procent');
select is(private.build_cost(0, 16), '{930, 0, 930, 0}'::bigint[], 'wał IV.1: koszt z krzywej');
select is(private.build_cost(5, 16), '{0, 0, 0, 0}'::bigint[], 'Dwór w środku epoki IV za darmo (ADR 0123)');
select is(private.build_cost(5, 20), '{75500, 62200, 62200, 60}'::bigint[], 'przebudowa Dworu na epokę IV: suma dawnych 16–20');

-- ---- czas budowy (BuildConfig.time_ms) ----
select is(private.build_time_ms(3, 15), 81000000::bigint, 'Wieża III.5 bez zmian: 22,5 h');
select is(private.build_time_ms(3, 16), 99000000::bigint, 'Wieża IV.1: ×1650');
select is(private.build_time_ms(3, 20), 210000000::bigint, 'Wieża IV.5: ×3500, 58 h');
select is(private.build_time_ms(0, 15), 3600000::bigint, 'wał III.5 bez zmian: ×720');
select is(private.build_time_ms(0, 16), 4350000::bigint, 'wał IV.1: ×870 (720 + połowa przyrostu ponad poziom 15)');
select is(private.build_time_ms(2, 17), 31350000::bigint, 'brama IV.2: ×1045');
select is(private.build_time_ms(26, 20), 8975000::bigint, 'fosa IV.5: ×1795');
select is(private.build_time_ms(5, 16), 0::bigint, 'Dwór w środku epoki IV bez czasu (ADR 0123)');
select is(private.build_time_ms(5, 20), 180000000::bigint, 'przebudowa Dworu na IV: 50 h (#947, ADR 0145)');
select is(private.build_time_ms(3, 31), 0::bigint, 'poziomu 31 nie ma (epoka VI, #1084)');

-- ---- premie poziomów 16–20 ----
select is(private.army_limit('{"grid": {"buildings": [[1, 5, 16, 0, 0, 4, 4]]}}'), 125, 'Dwór IV.1: 120 + 5');
select is(private.army_limit('{"grid": {"buildings": [[1, 5, 20, 0, 0, 4, 4]]}}'), 145, 'Dwór IV.5: 120 + 25');
select is(private.army_limit('{"grid": {"buildings": [[1, 5, 20, 0, 0, 4, 4], [2, 18, 20, 0, 0, 3, 3]]}}'), 225,
  'Kwatery IV.5: 4 za każdy z 20 poziomów (ADR 0168)');
select is(private.castle_capacity('{"grid": {"buildings": [[1, 5, 20, 0, 0, 4, 4], [2, 25, 20, 0, 0, 3, 2]]}}'), 30500,
  'Magazyn IV.5: 1000 + 29500');
select is(private.mill_food_percent(16), 44, 'Młyn IV.1: +44');
select is(private.mill_food_percent(20), 60, 'Młyn IV.5: +60');
select is(private.train_ms(0, 20), 1666::bigint, 'Koszary IV.5: 1200 procent tempa');
select is(private.trap_limit('{"grid": {"buildings": [[1, 5, 20, 0, 0, 4, 4]]}}'), 40::bigint, 'pułapki przy Dworze IV.5');
select is(private.defense_strength('{"grid": {"buildings": [[4, 3, 20, 31, 28, 2, 2]]}}', null), 175,
  'siła umocnień: Wieża IV.5');

-- ---- badania i doktryny epoki IV ----
select is(private.research_cost(3, 0), '{6400, 4800, 3200, 0}'::bigint[], 'technologia epoki IV: 6400/4800/3200');
select is(private.tech_tree() -> 'A12', '[2, ["A9"]]'::jsonb, 'A12 Proch strzelniczy: epoka III, wymaga A9');
select is(private.doctrine_max_level(3), 5, 'doktryny w epoce IV do poziomu 5');

-- ---- epoka zamku i przejście III → IV ----
select is(private.castle_age('{"grid": {"buildings": [[1, 5, 15, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G22", "G23", "G32"]}}'),
  2::smallint, 'Dwór III.5 z A12: jeszcze epoka III');
select is(private.castle_age('{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'),
  2::smallint, 'Dwór 16 bez A12: epoka III');
select is(private.castle_age('{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G22", "G23", "G32"]}}'),
  3::smallint, 'Dwór 16 i A12: epoka IV');
select is(private.castle_age('{"grid": {"buildings": [[1, 5, 99, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G22", "G23", "G32"]}}'),
  3::smallint, 'poziom ponad 20 przycięty, najwyżej epoka IV');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'),
  'age_locked', 'Dwór 16 bez A12 odrzucony');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 20, 30, 30, 2, 2], [2, 3, 20, 10, 10, 2, 2], [3, 21, 16, 20, 20, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G22", "G23", "G32"]}}'),
  null, 'Dwór i Wieża IV.5 z A12, donżon na poziomie 16');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 15, 30, 30, 2, 2], [2, 3, 16, 10, 10, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G22", "G23", "G32"]}}'),
  'building_over_manor', 'Wieża IV.1 przy Dworze III.5');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 15, 30, 30, 2, 2], [3, 21, 16, 20, 20, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G22", "G23", "G32"]}}'),
  'building_over_manor', 'donżon 16 dopiero w epoce IV');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 20, 30, 30, 2, 2], [3, 21, 17, 20, 20, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G22", "G23", "G32"]}}'),
  'bad_building', 'donżon tylko na pierwszym poziomie epoki');

-- ---- zapis zamku przez gracza: właściciel tak, obcy nie ----
-- Bilans surowców ma własny test (`economy_growth_test.sql`); tu każdy zapis dostaje kredyt bez limitu.
create function pg_temp.economy_free() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' and tg_when = 'BEFORE' then
    new.economy_credit := '{1000000000, 1000000000, 1000000000, 1000000000}';
    return new;
  end if;
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set economy_credit = '{1000000000, 1000000000, 1000000000, 1000000000}',
    hide_credit = '{1000000000, 1000000000, 1000000000, 1000000000}' where player_id = new.player_id;
  perform set_config('session_replication_role', 'origin', true);
  return null;
end;
$$;
create trigger castles_economy_free before insert on public.castles
  for each row execute function pg_temp.economy_free();
create trigger castles_economy_free_after after insert or update of data on public.castles
  for each row execute function pg_temp.economy_free();

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a4e01'),
  ('00000000-0000-0000-0000-0000000a4e02');
-- konto sprzed 60 dni: zabudowa do Dworu III.5 i badania z czasu gry, a przebudowa Dworu na IV.1 jest w kolejce
update public.players set created_at = now() - interval '60 days' where id = '00000000-0000-0000-0000-0000000a4e01';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a4e02', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a4e01", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a4e01', 77, 8,
   '{"grid": {"buildings": [[1, 5, 15, 30, 30, 2, 2]]},
     "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G30", "G31", "G22", "G23", "G32"]},
     "queue": {"orders": [{"building_id": 1, "level": 16}]}}')$$,
  'gracz zakłada zamek z Dworem III.5 i A12');
select is((select age from public.players where id = '00000000-0000-0000-0000-0000000a4e01'), 2::smallint,
  'Dwór III.5: epoka III');
select throws_ok($$update public.castles set data =
  '{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "G30", "G31"]},
    "economy": {"amounts": [0, 0, 0, 0]}}'
  where player_id = '00000000-0000-0000-0000-0000000a4e01'$$, 'PT422', 'age_locked', 'Dwór IV.1 bez A12 odrzucony');
select lives_ok($$update public.castles set data =
  '{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G30", "G31", "G22", "G23", "G32"]},
    "economy": {"amounts": [0, 0, 0, 0]}}'
  where player_id = '00000000-0000-0000-0000-0000000a4e01'$$, 'gracz zapisuje zamek po przebudowie Dworu na IV.1');
select is((select age from public.players where id = '00000000-0000-0000-0000-0000000a4e01'), 3::smallint,
  'zapis zamku podnosi epokę do IV');
select is_empty($$update public.castles set data =
  '{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G30", "G31", "G22", "G23", "G32"]},
    "economy": {"amounts": [0, 0, 0, 0]}}'
  where player_id = '00000000-0000-0000-0000-0000000a4e02' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.castle_age('{}'::jsonb)$$, '42501', null, 'gracz nie wywoła castle_age');
select throws_ok($$select private.doctrine_max_level(3)$$, '42501', null, 'gracz nie wywoła doctrine_max_level');
reset role;
select is((select age from public.players where id = '00000000-0000-0000-0000-0000000a4e02'), 0::smallint,
  'cudza epoka bez zmian');
set local role anon;
select throws_ok($$select private.build_time_ms(3, 16)$$, '42501', null, 'anon nie wywoła build_time_ms');
reset role;

select * from finish();
rollback;
