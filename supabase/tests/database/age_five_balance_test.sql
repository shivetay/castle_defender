-- Testy szkieletu epoki V (#956, ADR 0126), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer liczy poziomy 21–25 tymi samymi liczbami co gra (koszt i czas z ciągłej krzywej, umocnienia
-- z połową przyrostu ponad poziom 20, Dwór z tabeli, nowy budynek od epoki V, Magazyn, tempo szkolenia, Młyn,
-- limit armii i pułapek, siła umocnień, badania epoki V, najwyższy poziom doktryn i fale po samouczku; te same
-- wartości liczą testy gry `tests/test_age_five.gd`), przejście IV → V wymaga Dworu 21+ i O14, donżon stoi też
-- na poziomie 21, poziom ponad 30 jest odrzucany, zapis zamku właściciela podnosi jego epokę do V i zostawia znacznik
-- Dworu 25, obcy gracz cudzej epoki nie zmieni, a gracz nie woła funkcji serwera.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa: liczą tylko swoje konta.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(57);

-- ---- koszt budowy (BuildConfig.cost) ----
select is(private.build_cost(3, 20), '{23760, 7920, 7920, 0}'::bigint[], 'Wieża IV.5 bez zmian: 19800 procent');
select is(private.build_cost(3, 21), '{28560, 9520, 9520, 0}'::bigint[], 'Wieża V.1: 23800 procent');
select is(private.build_cost(3, 25), '{59280, 19760, 19760, 0}'::bigint[], 'Wieża V.5: 49400 procent');
select is(private.build_cost(0, 21), '{2380, 0, 2380, 0}'::bigint[], 'wał V.1: koszt z krzywej');
select is(private.build_cost(5, 21), '{0, 0, 0, 0}'::bigint[], 'Dwór w środku epoki V za darmo (ADR 0123)');
select is(private.build_cost(5, 25), '{148000, 122000, 122000, 0}'::bigint[], 'przebudowa Dworu na epokę V (ADR 0126)');

-- ---- czas budowy (BuildConfig.time_ms) ----
select is(private.build_time_ms(3, 20), 210000000::bigint, 'Wieża IV.5 bez zmian: 58 h');
select is(private.build_time_ms(3, 21), 252000000::bigint, 'Wieża V.1: ×4200');
select is(private.build_time_ms(3, 25), 522000000::bigint, 'Wieża V.5: ×8700, 145 h');
select is(private.build_time_ms(0, 20), 8975000::bigint, 'wał IV.5 bez zmian: ×1795');
select is(private.build_time_ms(0, 21), 10725000::bigint, 'wał V.1: ×2145 (1795 + połowa przyrostu ponad poziom 20)');
select is(private.build_time_ms(2, 22), 77100000::bigint, 'brama V.2: ×2570');
select is(private.build_time_ms(26, 25), 21975000::bigint, 'fosa V.5: ×4395');
select is(private.build_time_ms(5, 21), 0::bigint, 'Dwór w środku epoki V bez czasu (ADR 0123)');
select is(private.build_time_ms(5, 25), 309600000::bigint, 'przebudowa Dworu na V: 86 h (ADR 0145)');
select is(private.build_time_ms(3, 31), 0::bigint, 'poziomu 31 nie ma');
select is(private.new_building_ms(3, 21), 504000000::bigint, 'nowa Wieża od epoki V: poziom 21 ×200% (#950)');

-- ---- premie poziomów 21–25 ----
select is(private.army_limit('{"grid": {"buildings": [[1, 5, 21, 0, 0, 4, 4]]}}'), 149, 'Dwór V.1: 145 + 4');
select is(private.army_limit('{"grid": {"buildings": [[1, 5, 25, 0, 0, 4, 4]]}}'), 165, 'Dwór V.5: 145 + 20');
select is(private.army_limit('{"grid": {"buildings": [[1, 5, 25, 0, 0, 4, 4], [2, 18, 25, 0, 0, 3, 3]]}}'), 265,
  'Kwatery V.5: 4 za każdy z 25 poziomów (ADR 0168)');
select is(private.castle_capacity('{"grid": {"buildings": [[1, 5, 25, 0, 0, 4, 4], [2, 25, 25, 0, 0, 3, 2]]}}'), 75000,
  'Magazyn V.5: 1000 + 74000');
select is(private.mill_food_percent(21), 64, 'Młyn V.1: +64');
select is(private.mill_food_percent(25), 80, 'Młyn V.5: +80');
select is(private.train_ms(0, 25), 1117::bigint, 'Koszary V.5: 1790 procent tempa');
select is(private.trap_limit('{"grid": {"buildings": [[1, 5, 25, 0, 0, 4, 4]]}}'), 50::bigint, 'pułapki przy Dworze V.5');
select is(private.defense_strength('{"grid": {"buildings": [[4, 3, 25, 31, 28, 2, 2]]}}', null), 245,
  'siła umocnień: Wieża V.5');

-- ---- badania, doktryny i fale epoki V ----
select is(private.research_cost(4, 0), '{25600, 19200, 12800, 0}'::bigint[], 'technologia epoki V: 25600/19200/12800');
select is(private.research_cost(4, 1), '{40960, 30720, 20480, 0}'::bigint[], 'doktryna epoki V: +60% na poziom');
select is(private.tech_tree() -> 'O14', '[3, ["O11", "O13"]]'::jsonb, 'O14 Szkoła włoska: epoka IV, wymaga O11 i O13');
select is(private.research_need_ms('{}'::text[], '{O14}'::text[]), 66960000::numeric, 'O14 ★: czas z miejsca w drzewku (ADR 0125), 18,6 h');
select is(private.research_tech_cost('O14'), '{16200, 27000, 10800, 15}'::bigint[], 'O14 ★: koszt Obrony z miejsca w drzewku (ADR 0125)');
select is(private.doctrine_max_level(4), 5, 'doktryny w epoce V do poziomu 5');
select is(private.pve_endless_wave(9999), '{3, 80}'::integer[], 'pułap fal w epoce IV, póki epoka V zamknięta (#966)');
select is(private.pve_wave_reward(9999), '{3200, 1920, 3200, 0}'::integer[], 'nagroda fali na pułapie: ×4 (epoka IV)');

-- ---- epoka zamku i przejście IV → V ----
select is(private.castle_age('{"grid": {"buildings": [[1, 5, 20, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'),
  3::smallint, 'Dwór IV.5 z O14: jeszcze epoka IV');
select is(private.castle_age('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G22", "G23", "G32"]}}'),
  3::smallint, 'Dwór 25 bez O14: epoka IV');
select is(private.castle_age('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'),
  4::smallint, 'Dwór 25 i O14: epoka V');
select is(private.castle_age('{"grid": {"buildings": [[1, 5, 99, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'),
  4::smallint, 'Dwór ponad V.5 bez O19: najwyżej epoka V');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G22", "G23", "G32"]}}'),
  'age_locked', 'Dwór 25 bez O14 odrzucony');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2], [2, 3, 25, 10, 10, 2, 2], [3, 21, 21, 20, 20, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'),
  null, 'Dwór i Wieża V.5 z O14, donżon na poziomie 21');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 20, 30, 30, 2, 2], [2, 3, 21, 10, 10, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'),
  'building_over_manor', 'Wieża V.1 przy Dworze IV.5');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 20, 30, 30, 2, 2], [3, 21, 21, 20, 20, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'),
  'building_over_manor', 'donżon 21 dopiero w epoce V');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2], [3, 21, 22, 20, 20, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'),
  'bad_building', 'donżon tylko na pierwszym poziomie epoki');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 31, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'),
  'bad_building', 'poziom 31 spoza gry');

-- ---- zapis zamku przez gracza: właściciel tak, obcy nie ----
-- Epoka V jest zamknięta dla graczy (`private.open_ages`, #1084, ADR 0178), a ten test sprawdza jej treść: otwiera ją
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 5';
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
  ('00000000-0000-0000-0000-0000000a5e01'),
  ('00000000-0000-0000-0000-0000000a5e02');
-- konto sprzed 120 dni: zabudowa do Dworu IV.5 i badania z czasu gry, a przebudowa Dworu na V jest w kolejce
update public.players set created_at = now() - interval '120 days' where id = '00000000-0000-0000-0000-0000000a5e01';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a5e02', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a5e01", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a5e01', 77, 8,
   '{"grid": {"buildings": [[1, 5, 20, 30, 30, 2, 2]]},
     "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]},
     "queue": {"orders": [{"building_id": 1, "level": 25}]}}')$$,
  'gracz zakłada zamek z Dworem IV.5 i O14');
select is((select age from public.players where id = '00000000-0000-0000-0000-0000000a5e01'), 3::smallint,
  'Dwór IV.5: epoka IV');
select throws_ok($$update public.castles set data =
  '{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "G30", "G31", "G22", "G23", "G32"]},
    "economy": {"amounts": [0, 0, 0, 0]}}'
  where player_id = '00000000-0000-0000-0000-0000000a5e01'$$, 'PT422', 'age_locked', 'Dwór V bez O14 odrzucony');
select throws_ok($$update public.castles set data =
  '{"grid": {"buildings": [[1, 5, 31, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]},
    "economy": {"amounts": [0, 0, 0, 0]}}'
  where player_id = '00000000-0000-0000-0000-0000000a5e01'$$, 'PT422', 'bad_building', 'Dwór 31 odrzucony');
select lives_ok($$update public.castles set data =
  '{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]},
    "economy": {"amounts": [0, 0, 0, 0]}}'
  where player_id = '00000000-0000-0000-0000-0000000a5e01'$$, 'gracz zapisuje zamek po przebudowie Dworu na V');
select is((select age from public.players where id = '00000000-0000-0000-0000-0000000a5e01'), 4::smallint,
  'zapis zamku podnosi epokę do V');
select is((select count(*)::integer from public.progress_marks
    where player_id = '00000000-0000-0000-0000-0000000a5e01' and kind = 'manor' and value = 25), 1,
  'znacznik Dworu 25 zapisany');
select is((select count(*)::integer from public.progress_marks
    where player_id = '00000000-0000-0000-0000-0000000a5e01' and kind = 'age' and value = 4), 1,
  'znacznik epoki V zapisany');
select is_empty($$update public.castles set data =
  '{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]},
    "economy": {"amounts": [0, 0, 0, 0]}}'
  where player_id = '00000000-0000-0000-0000-0000000a5e02' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.castle_age('{}'::jsonb)$$, '42501', null, 'gracz nie wywoła castle_age');
select throws_ok($$select private.research_cost(4, 0)$$, '42501', null, 'gracz nie wywoła research_cost');
reset role;
select is((select age from public.players where id = '00000000-0000-0000-0000-0000000a5e02'), 0::smallint,
  'cudza epoka bez zmian');
set local role anon;
select throws_ok($$select private.build_time_ms(3, 21)$$, '42501', null, 'anon nie wywoła build_time_ms');
reset role;

select * from finish();
rollback;
