-- Testy technologii Obrony O5–O10 i trzeciej epoki badań (#442, migracja `*_defense_techs_age_three.sql`),
-- uruchamiane przez `supabase test db` (pgTAP). Kryteria: serwer zna O5–O10 z epoką i wymaganiami (te same
-- liczby co TechTree.TECHS, test gry `tests/test_army_research_goods_sanity.gd`), koszt epoki III to 1600/1200/800/0,
-- czas 2 h (bez tego badanie epoki III przechodziło od ręki), zapis z O6 w epoce III przechodzi, w epoce II jest
-- odrzucony, za szybkie badanie epoki III jest odrzucone, obcy gracz cudzego zamku nie zmieni, a gracz nie woła
-- funkcji serwera.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa: liczą tylko swoje konta.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(30);

-- ---- drzewko ----
select is(private.tech_tree() -> 'O5', '[1, ["O1"]]'::jsonb, 'O5 Hurdycje: epoka II, wymaga O1');
select is(private.tech_tree() -> 'O6', '[2, ["G6"]]'::jsonb, 'O6 Blanki i krenelaż: epoka III, wymaga G6');
select is(private.tech_tree() -> 'O7', '[2, ["O6"]]'::jsonb, 'O7 Brona: epoka III, wymaga O6');
select is(private.tech_tree() -> 'O8', '[2, ["O6"]]'::jsonb, 'O8 Baszta okrągła: epoka III, wymaga O6');
select is(private.tech_tree() -> 'O9', '[2, ["O5", "O6"]]'::jsonb, 'O9 Machikuły: epoka III, wymaga O5 i O6');
select is(private.tech_tree() -> 'O10', '[2, ["O3", "O6"]]'::jsonb, 'O10 Fosa wodna: epoka III, wymaga O3 i O6');
select is(private.tech_tree() -> 'G5', '[1, ["G2"]]'::jsonb, 'G5 z poprzedniej wersji drzewka zostaje');
select ok(not ('O5' = any (private.research_doctrines()) or 'O6' = any (private.research_doctrines())
    or 'O5' = any (private.research_leveled()) or 'O6' = any (private.research_leveled())),
  'O5 i O6 nie są doktrynami');

-- ---- koszt i czas ----
select is(private.research_cost(0, 0), '{100, 50, 50, 0}'::bigint[], 'epoka I bez zmian');
select is(private.research_cost(1, 0), '{400, 300, 200, 0}'::bigint[], 'epoka II bez zmian');
select is(private.research_cost(2, 0), '{1600, 1200, 800, 0}'::bigint[], 'epoka III: 1600/1200/800/0');
select is(private.research_spend(
    '{"research": {"done": ["O1", "G1", "A7", "G4", "G6", "G30", "G31"]}}',
    '{"research": {"done": ["O1", "G1", "A7", "G4", "G6", "O6", "G30", "G31"], "active": {"code": "O8"}}}'),
  '{3885, 6480, 1940, 645}'::bigint[], 'O6 zbadana i O8 w toku: koszty z drzewka (ADR 0125)');
select is(private.research_need_ms('{}', '{O6}'), 13320000::numeric, 'O6 trwa 3,7 h');
select is(private.research_need_ms('{}', '{O5, O6, O7}'), (2790000 + 13320000 + 17280000)::numeric, 'O5 46,5 min, O6 3,7 h, O7 4,8 h');
select is(private.research_need_ms('{}', '{A1}'), 60000::numeric, 'epoka I bez zmian');
select is(private.research_head_ms('{"research": {"done": ["O1", "G1", "A7", "G4", "G6", "G30", "G31"], "active": {"code": "O6"}}}'),
  13320000::bigint, 'O6 w toku: kredyt najwyżej 3,7 h');
select is(private.research_head_ms('{"research": {"done": ["O1"], "active": {"code": "O5"}}}'),
  2790000::bigint, 'O5 w toku: 46,5 min');

-- ---- epoka technologii w zapisie ----
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 10, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "O5", "G30", "G31"]}}'), null, 'O5 w epoce II');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 10, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "O6", "G30", "G31"]}}'), 'research_age', 'O6 w epoce II odrzucona');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 11, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "O6", "G30", "G31"]}}'), null, 'O6 w epoce III');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 11, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "O6", "O9", "G30", "G31"]}}'), 'research_locked', 'O9 bez O5 odrzucona');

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

-- Zapis zamku z Dworem na poziomie `p_manor` i technologiami `p_done`.
create function pg_temp.castle(p_manor integer, p_done jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2))),
    'research', jsonb_build_object('done', p_done), 'economy', jsonb_build_object('amounts', '[0, 0, 0, 0]'::jsonb))
$$;
grant execute on function pg_temp.castle(integer, jsonb) to authenticated;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a4201';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a4201'),
  ('00000000-0000-0000-0000-0000000a4202');
-- konto sprzed 20 dni: zabudowa do Dworu II.5 i badania z czasu gry, a przebudowa Dworu na III.1 jest w kolejce
update public.players set created_at = now() - interval '20 days' where id = '00000000-0000-0000-0000-0000000a4201';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a4202', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a4201", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a4201', 77, 8,
   '{"grid": {"buildings": [[1, 5, 10, 30, 30, 2, 2]]},
     "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "G30", "G31"]},
     "queue": {"orders": [{"building_id": 1, "level": 11}]}}')$$,
  'gracz zakłada zamek z Dworem II.5 i G6');
select throws_ok($$update public.castles set data =
  pg_temp.castle(10, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "O6", "G30", "G31"]')
  where player_id = '00000000-0000-0000-0000-0000000a4201'$$, 'PT422', 'research_age', 'O6 w epoce II odrzucona');
select lives_ok($$update public.castles set data =
  pg_temp.castle(11, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "G30", "G31"]')
  where player_id = '00000000-0000-0000-0000-0000000a4201'$$, 'gracz zapisuje zamek po przebudowie Dworu na III.1');
select throws_ok($$update public.castles set data =
  pg_temp.castle(11, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "O6", "G30", "G31"]')
  where player_id = '00000000-0000-0000-0000-0000000a4201'$$, 'PT422', 'research_too_fast',
  'O6 zbadana od ręki odrzucona (O6 trwa 3,7 h)');
reset role;
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data =
  pg_temp.castle(11, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "O6", "G30", "G31"]')
  where player_id = '00000000-0000-0000-0000-0000000a4201'$$, 'PT422', 'research_too_fast',
  'O6 po godzinie odrzucona');
reset role;
select pg_temp.age_castle(interval '4 hours');
set local role authenticated;
select lives_ok($$update public.castles set data =
  pg_temp.castle(11, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "O6", "G30", "G31"]')
  where player_id = '00000000-0000-0000-0000-0000000a4201'$$, 'O6 po 4 h w epoce III przechodzi');
select is_empty($$update public.castles set data =
  pg_temp.castle(11, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "O6", "G30", "G31"]')
  where player_id = '00000000-0000-0000-0000-0000000a4202' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.research_need_ms('{}', '{O6}')$$, '42501', null, 'gracz nie wywoła research_need_ms');
reset role;
set local role anon;
select throws_ok($$select private.research_cost(2, 0)$$, '42501', null, 'anon nie wywoła research_cost');
reset role;

select * from finish();
rollback;
