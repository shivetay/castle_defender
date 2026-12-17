-- Testy technologii epoki V (#957, migracja `*_age_five_techs.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer zna O15, O17, G13, A56 i A57 z epoką V i wymaganiami (te same liczby co TechTree.TECHS, test gry
-- `tests/test_army_research_goods_sanity.gd`), koszt i czas z tabeli gry (`tests/test_research_tree_cost.gd`),
-- nie są doktrynami, w zamku epoki IV są odrzucone (`research_age`), bez wymagań też (`research_locked`), właściciel
-- zamku epoki V zapisze O15 po czasie badania, obcy gracz cudzego zamku nie zmieni, a gracz nie woła funkcji serwera.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa: liczą tylko swoje konta.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(25);

-- Epoka V jest zamknięta dla graczy (`private.open_ages`, #1084, ADR 0178), a ten test sprawdza jej treść: otwiera ją
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 5';

-- ---- drzewko ----
select is(private.tech_tree() -> 'O15', '[4, ["O14"]]'::jsonb, 'O15 Okładziny ziemne: epoka V, wymaga O14');
select is(private.tech_tree() -> 'O17', '[4, ["O14"]]'::jsonb, 'O17 Krzyżowy ogień: epoka V, wymaga O14');
select is(private.tech_tree() -> 'G13', '[4, ["G10", "G23"]]'::jsonb, 'G13 Wielki piec: epoka V, wymaga G10 i G23');
select is(private.tech_tree() -> 'A56', '[4, ["A55"]]'::jsonb, 'A56 Hajducy: epoka V, wymaga A55');
select is(private.tech_tree() -> 'A57', '[4, ["A49", "A24"]]'::jsonb, 'A57 Gwardia: epoka V, wymaga A49 i A24');
select is(private.tech_tree() -> 'O14', '[3, ["O11", "O13"]]'::jsonb, 'technologie z poprzedniej wersji drzewka zostają');
select ok(not exists (select 1 from unnest(array['O15', 'O17', 'G13', 'A56', 'A57']) c
    where c = any (private.research_doctrines()) or c = any (private.research_leveled())),
  'nowe technologie nie są doktrynami');

-- ---- koszt i czas z tabeli gry (ADR 0125) ----
select is(private.research_need_ms('{}', '{O15}'), 44100000::numeric, 'O15 trwa 12,25 h');
select is(private.research_tech_cost('O15'), '{34560, 57600, 23040, 0}'::bigint[], 'O15: koszt Obrony z drzewka');
select is(private.research_tech_cost('G13'), '{63360, 31680, 31680, 0}'::bigint[], 'G13: koszt Gospodarki z drzewka');
select is(private.research_tech_cost('A57'), '{59615, 19870, 52990, 0}'::bigint[], 'A57: koszt Ataku z drzewka');

-- ---- epoka technologii w zapisie ----
-- Dwór (rodzaj 5) na poziomie 20 z O14 to epoka IV, na poziomie 25 epoka V.
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 20, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "O15", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'),
  'research_age', 'O15 w epoce IV odrzucona');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 20, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "G22", "G23", "G10", "G13", "G30", "G31", "G32", "G12", "G33"]}}'),
  'research_age', 'G13 w epoce IV odrzucona');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "O15", "O17", "G22", "G23", "G10", "G13", "A48", "A55", "A56", "G30", "G31", "G32", "G12", "G33"]}}'),
  null, 'O15, O17, G13 i A56 w epoce V z wymaganiami przechodzą');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "G22", "G23", "A48", "A49", "A57", "G30", "G31", "G32", "G12", "G33"]}}'),
  'research_locked', 'A57 bez A24 odrzucona');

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

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a5f01';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;
create function pg_temp.castle(p_manor integer, p_done text) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2))),
    'research', jsonb_build_object('done', p_done::jsonb), 'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb)
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a5f01'),
  ('00000000-0000-0000-0000-0000000a5f02');
-- konto sprzed 120 dni: zabudowa do Dworu V i badania z czasu gry
update public.players set created_at = now() - interval '120 days' where id = '00000000-0000-0000-0000-0000000a5f01';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a5f02', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a5f01", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a5f01', 77, 8,
   '{"grid": {"buildings": [[1, 5, 20, 30, 30, 2, 2]]},
     "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]},
     "queue": {"orders": [{"building_id": 1, "level": 25}]}}')$$,
  'gracz zakłada zamek z Dworem IV.5 i O14');
select throws_ok($$update public.castles set data = pg_temp.castle(20, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "O15", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]')
  where player_id = '00000000-0000-0000-0000-0000000a5f01'$$, 'PT422', 'research_age', 'O15 w zamku epoki IV odrzucona');
select lives_ok($$update public.castles set data = pg_temp.castle(25, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]')
  where player_id = '00000000-0000-0000-0000-0000000a5f01'$$, 'gracz zapisuje zamek po przebudowie Dworu na V');
select throws_ok($$update public.castles set data = pg_temp.castle(25, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "O15", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]')
  where player_id = '00000000-0000-0000-0000-0000000a5f01'$$, 'PT422', 'research_too_fast',
  'O15 zbadana od ręki odrzucona (O15 trwa 12,25 h)');
reset role;
select pg_temp.age_castle(interval '13 hours');
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(25, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "O15", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]')
  where player_id = '00000000-0000-0000-0000-0000000a5f01'$$, 'właściciel zamku epoki V zapisuje O15 po 13 h');
select ok((select (data -> 'research' -> 'done') ? 'O15' from public.castles
    where player_id = '00000000-0000-0000-0000-0000000a5f01'), 'O15 w zamku właściciela');
select is_empty($$update public.castles set data =
  '{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "O15", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]},
    "economy": {"amounts": [0, 0, 0, 0]}}'
  where player_id = '00000000-0000-0000-0000-0000000a5f02' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.tech_tree()$$, '42501', null, 'gracz nie wywoła tech_tree');
reset role;
select ok(not coalesce(((select data from public.castles where player_id = '00000000-0000-0000-0000-0000000a5f02')
    -> 'research' -> 'done') ? 'O15', false), 'cudzy zamek bez O15');
set local role anon;
select throws_ok($$select private.research_tech()$$, '42501', null, 'anon nie wywoła research_tech');
reset role;

select * from finish();
rollback;
