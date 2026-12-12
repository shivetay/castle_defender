-- Testy technologii Obrony epoki IV (#611, migracja `*_defense_techs_age_four.sql`), uruchamiane przez
-- `supabase test db` (pgTAP). Kryteria: serwer zna O11–O13 z epoką IV i wymaganiami (te same liczby co
-- TechTree.TECHS, test gry `tests/test_army_research_goods_sanity.gd`), nie są doktrynami, trwają jak technologia
-- epoki IV, w zamku epoki III są odrzucone (`research_age`), bez wymagań też (`research_locked`), właściciel zamku
-- epoki IV zapisze O11 po 4 h badania, obcy gracz cudzego zamku nie zmieni, a gracz nie woła funkcji serwera.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa: liczą tylko swoje konta.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(22);

-- ---- drzewko ----
select is(private.tech_tree() -> 'O11', '[3, ["A12"]]'::jsonb, 'O11 Otwory strzelnicze: epoka IV, wymaga A12');
select is(private.tech_tree() -> 'O12', '[3, ["O7"]]'::jsonb, 'O12 Barbakan: epoka IV, wymaga O7');
select is(private.tech_tree() -> 'O13', '[3, ["O11"]]'::jsonb, 'O13 Mury obniżone i pogrubione: epoka IV, wymaga O11');
select is(private.tech_tree() -> 'A55', '[3, ["A12", "A48"]]'::jsonb, 'technologie z poprzedniej wersji drzewka zostają');
select is(private.tech_tree() -> 'O14', '[3, ["O11", "O13"]]'::jsonb, 'O14 Szkoła włoska: epoka IV, wymaga O11 i O13 (#956)');
select ok(not exists (select 1 from unnest(array['O11', 'O12', 'O13']) c
    where c = any (private.research_doctrines()) or c = any (private.research_leveled())),
  'nowe technologie nie są doktrynami');

-- ---- czas epoki IV ----
select is(private.research_need_ms('{}', '{O11}'), 28800000::numeric, 'O11 trwa 8 h (ADR 0125)');

-- ---- epoka technologii w zapisie ----
-- Dwór (rodzaj 5) na poziomie 16 z A12 to epoka IV, na poziomie 15 epoka III.
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 15, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "G30", "G31", "G22", "G23", "G32"]}}'),
  'research_age', 'O11 w epoce III odrzucona');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 15, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O6", "O7", "O12", "G30", "G31", "G22", "G23", "G32"]}}'),
  'research_age', 'O12 w epoce III odrzucona');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O6", "O7", "O11", "O12", "O13", "G30", "G31", "G22", "G23", "G32"]}}'),
  null, 'O11–O13 w epoce IV z wymaganiami przechodzą');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O6", "O12", "G30", "G31", "G22", "G23", "G32"]}}'),
  'research_locked', 'O12 bez O7 odrzucona');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O13", "G30", "G31", "G22", "G23", "G32"]}}'),
  'research_locked', 'O13 bez O11 odrzucona');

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
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a6111';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;
create function pg_temp.castle(p_manor integer, p_done text) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2))),
    'research', jsonb_build_object('done', p_done::jsonb), 'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb)
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a6111'),
  ('00000000-0000-0000-0000-0000000a6112');
-- konto sprzed 60 dni: zabudowa do Dworu IV.1 i badania z czasu gry
update public.players set created_at = now() - interval '60 days' where id = '00000000-0000-0000-0000-0000000a6111';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a6112', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a6111", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a6111', 77, 8,
   '{"grid": {"buildings": [[1, 5, 15, 30, 30, 2, 2]]},
     "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G30", "G31", "G22", "G23", "G32"]},
     "queue": {"orders": [{"building_id": 1, "level": 16}]}}')$$,
  'gracz zakłada zamek z Dworem III.5 i A12');
select throws_ok($$update public.castles set data = pg_temp.castle(15, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "G30", "G31", "G22", "G23", "G32"]')
  where player_id = '00000000-0000-0000-0000-0000000a6111'$$, 'PT422', 'research_age', 'O11 w zamku epoki III odrzucona');
select lives_ok($$update public.castles set data = pg_temp.castle(16, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G30", "G31", "G22", "G23", "G32"]')
  where player_id = '00000000-0000-0000-0000-0000000a6111'$$, 'gracz zapisuje zamek po przebudowie Dworu na IV.1');
select throws_ok($$update public.castles set data = pg_temp.castle(16, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "G30", "G31", "G22", "G23", "G32"]')
  where player_id = '00000000-0000-0000-0000-0000000a6111'$$, 'PT422', 'research_too_fast',
  'O11 zbadana od ręki odrzucona (O11 trwa 8 h)');
reset role;
select pg_temp.age_castle(interval '9 hours');
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(16, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "G30", "G31", "G22", "G23", "G32"]')
  where player_id = '00000000-0000-0000-0000-0000000a6111'$$, 'właściciel zamku epoki IV zapisuje O11 po 9 h');
select ok((select (data -> 'research' -> 'done') ? 'O11' from public.castles
    where player_id = '00000000-0000-0000-0000-0000000a6111'), 'O11 w zamku właściciela');
select is_empty($$update public.castles set data =
  '{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "G30", "G31", "G22", "G23", "G32"]},
    "economy": {"amounts": [0, 0, 0, 0]}}'
  where player_id = '00000000-0000-0000-0000-0000000a6112' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.tech_tree()$$, '42501', null, 'gracz nie wywoła tech_tree');
reset role;
select ok(not coalesce(((select data from public.castles where player_id = '00000000-0000-0000-0000-0000000a6112')
    -> 'research' -> 'done') ? 'O11', false), 'cudzy zamek bez O11');
set local role anon;
select throws_ok($$select private.tech_tree()$$, '42501', null, 'anon nie wywoła tech_tree');
reset role;

select * from finish();
rollback;
