-- Testy technologii jednostek epoki IV (#619, migracja `*_age_four_unit_techs.sql`), uruchamiane przez
-- `supabase test db` (pgTAP). Kryteria: serwer zna A24, A52–A55 z epoką IV i wymaganiami (te same liczby co
-- TechTree.TECHS, test gry `tests/test_army_research_goods_sanity.gd`), nie są doktrynami, kosztują i trwają jak
-- technologia epoki IV, w zamku epoki III są odrzucone (`research_age`), A55 bez A12 jest odrzucona
-- (`research_locked`), właściciel zamku epoki IV zapisze A55, obcy gracz cudzego zamku nie zmieni, a gracz nie woła
-- funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa: liczą tylko swoje konta.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(23);

-- ---- drzewko ----
select is(private.tech_tree() -> 'A24', '[3, ["A23"]]'::jsonb, 'A24 Pika: epoka IV, wymaga A23');
select is(private.tech_tree() -> 'A52', '[3, ["A48"]]'::jsonb, 'A52 Zaciąg drabów: epoka IV, wymaga A48');
select is(private.tech_tree() -> 'A53', '[3, ["A8", "A7"]]'::jsonb, 'A53 Strzelcy konni: epoka IV, wymaga A8 i A7');
select is(private.tech_tree() -> 'A54', '[3, ["A12", "A3"]]'::jsonb, 'A54 Ogniomistrzostwo: epoka IV, wymaga A12 i A3');
select is(private.tech_tree() -> 'A55', '[3, ["A12", "A48"]]'::jsonb, 'A55 Rusznikarstwo: epoka IV, wymaga A12 i A48');
select is(private.tech_tree() -> 'A12', '[2, ["A9"]]'::jsonb, 'A12 z poprzedniej wersji drzewka zostaje');
select ok(not exists (select 1 from unnest(array['A24', 'A52', 'A53', 'A54', 'A55']) c
    where c = any (private.research_doctrines()) or c = any (private.research_leveled())),
  'nowe technologie nie są doktrynami');

-- ---- koszt i czas epoki IV ----
select is(private.research_need_ms('{}', '{A55}'), 39600000::numeric, 'A55 trwa 11 h (ADR 0125)');
select is(private.research_cost(3, 0), '{6400, 4800, 3200, 0}'::bigint[], 'koszt technologii epoki IV');

-- ---- epoka technologii w zapisie ----
-- Dwór (rodzaj 5) na poziomie 16 z A12 to epoka IV, na poziomie 15 epoka III.
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 15, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "A55", "G30", "G31", "G32"]}}'),
  'research_age', 'A55 w epoce III odrzucona');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 15, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "G22", "G23", "A48", "A52", "G30", "G31"]}}'),
  'research_age', 'A52 w epoce III odrzucona');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G22", "G23", "A48",
      "A8", "A23", "G24", "A3", "A24", "A52", "A53", "A54", "A55", "G30", "G31", "G32"]}}'),
  null, 'A24, A52–A55 w epoce IV z wymaganiami przechodzą');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "A24", "G30", "G31", "G32"]}}'),
  'research_locked', 'A24 bez A23 odrzucona');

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
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a6191';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;
create function pg_temp.castle(p_manor integer, p_done text) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2))),
    'research', jsonb_build_object('done', p_done::jsonb), 'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb)
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a6191'),
  ('00000000-0000-0000-0000-0000000a6192');
-- konto sprzed 60 dni: zabudowa do Dworu IV.1 i badania z czasu gry
update public.players set created_at = now() - interval '60 days' where id = '00000000-0000-0000-0000-0000000a6191';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a6192', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a6191", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a6191', 77, 8,
   '{"grid": {"buildings": [[1, 5, 15, 30, 30, 2, 2]]},
     "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "G30", "G31", "G32"]},
     "queue": {"orders": [{"building_id": 1, "level": 16}]}}')$$,
  'gracz zakłada zamek z Dworem III.5, A12 i A48');
select throws_ok($$update public.castles set data = pg_temp.castle(15, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "A55", "G30", "G31", "G32"]')
  where player_id = '00000000-0000-0000-0000-0000000a6191'$$, 'PT422', 'research_age', 'A55 w zamku epoki III odrzucona');
select lives_ok($$update public.castles set data = pg_temp.castle(16, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "G30", "G31", "G32"]')
  where player_id = '00000000-0000-0000-0000-0000000a6191'$$, 'gracz zapisuje zamek po przebudowie Dworu na IV.1');
select throws_ok($$update public.castles set data = pg_temp.castle(16, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "A55", "G30", "G31", "G32"]')
  where player_id = '00000000-0000-0000-0000-0000000a6191'$$, 'PT422', 'research_too_fast',
  'A55 zbadana od ręki odrzucona (A55 trwa 11 h)');
reset role;
select pg_temp.age_castle(interval '12 hours');
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(16, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "A55", "G30", "G31", "G32"]')
  where player_id = '00000000-0000-0000-0000-0000000a6191'$$, 'właściciel zamku epoki IV zapisuje A55 po 12 h');
select ok((select (data -> 'research' -> 'done') ? 'A55' from public.castles
    where player_id = '00000000-0000-0000-0000-0000000a6191'), 'A55 w zamku właściciela');
select is_empty($$update public.castles set data =
  '{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "A55", "G30", "G31", "G32"]},
    "economy": {"amounts": [0, 0, 0, 0]}}'
  where player_id = '00000000-0000-0000-0000-0000000a6192' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.tech_tree()$$, '42501', null, 'gracz nie wywoła tech_tree');
reset role;
select ok(not coalesce(((select data from public.castles where player_id = '00000000-0000-0000-0000-0000000a6192')
    -> 'research' -> 'done') ? 'A55', false), 'cudzy zamek bez A55');
set local role anon;
select throws_ok($$select private.tech_tree()$$, '42501', null, 'anon nie wywoła tech_tree');
reset role;

select * from finish();
rollback;
