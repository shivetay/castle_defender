-- Testy pozostałych technologii epoki IV (#609, migracja `*_mines_spy_network.sql`), uruchamiane przez
-- `supabase test db` (pgTAP). Kryteria: serwer zna G12 Kopalnie (wymaga G4) i S8 Sieć szpiegów (wymaga S5) z epoką IV
-- (te same liczby co TechTree.TECHS, test gry `tests/test_army_research_goods_sanity.gd`), nie są doktrynami, w zamku
-- epoki III są odrzucone (`research_age`), bez wymagań też (`research_locked`), a G12 podnosi limit produkcji kamienia
-- o 25% (`tests/test_economy_growth.gd`). Właściciel zamku epoki IV zapisze G12 i S8, obcy gracz cudzego zamku nie
-- zmieni, a gracz nie woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa:
-- liczą tylko swoje konta.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(16);

-- ---- drzewko ----
select is(private.tech_tree() -> 'G12', '[3, ["G4"]]'::jsonb, 'G12 Kopalnie: epoka IV, wymaga G4');
select is(private.tech_tree() -> 'S8', '[3, ["S5"]]'::jsonb, 'S8 Sieć szpiegów: epoka IV, wymaga S5');
select is(private.tech_tree() -> 'O4', '[1, ["O3"]]'::jsonb, 'O4 z poprzedniej wersji drzewka zostaje');
select ok(not exists (select 1 from unnest(array['G12', 'S8']) c
    where c = any (private.research_doctrines()) or c = any (private.research_leveled())),
  'G12 i S8 nie są doktrynami');

-- ---- limit produkcji: Kamieniołom III.5 (20 + 513 kamienia na godzinę, ADR 0145) ----
select is(private.production_max('{}',
    '{"grid": {"buildings": [[1, 5, 15, 30, 30, 4, 4], [4, 30, 15, 20, 10, 2, 2]]}, "research": {"done": ["G4"]}}'),
  '{20, 533, 20, 0}'::bigint[], 'bez G12 kamień 533');
select is(private.production_max('{}',
    '{"grid": {"buildings": [[1, 5, 15, 30, 30, 4, 4], [4, 30, 15, 20, 10, 2, 2]]}, "research": {"done": ["G4", "G12"]}}'),
  '{20, 666, 20, 0}'::bigint[], 'z G12 kamień 533 × 125% (666,25, limit zaokrągla do najbliższej), reszta bez zmian');

-- ---- epoka technologii w zapisie ----
-- Dwór (rodzaj 5) na poziomie 16 z A12 to epoka IV, na poziomie 15 epoka III.
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 15, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G12", "G30", "G31", "G22", "G23", "G32"]}}'),
  'research_age', 'G12 w epoce III odrzucona');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "S1", "S8", "G30", "G31", "G22", "G23", "G32"]}}'),
  'research_locked', 'S8 bez S5 odrzucona');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "S1", "S3", "S5",
      "G12", "S8", "G30", "G31", "G22", "G23", "G32"]}}'),
  null, 'G12 i S8 w epoce IV z wymaganiami przechodzą');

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
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a6091';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;
-- Zamek z Dworem na poziomie `p_manor` i badaniami epok I–III (z A12 i S5) oraz `p_extra`.
create function pg_temp.castle(p_manor integer, p_extra text) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2))),
    'research', jsonb_build_object('done', '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "S1", "S3", "S5", "G30", "G31", "G22", "G23", "G32"]'::jsonb
      || p_extra::jsonb), 'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb)
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a6091'),
  ('00000000-0000-0000-0000-0000000a6092');
-- konto sprzed 60 dni: zabudowa do Dworu IV.1 i badania z czasu gry
update public.players set created_at = now() - interval '60 days' where id = '00000000-0000-0000-0000-0000000a6091';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a6092', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a6091", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a6091', 77, 8,
   pg_temp.castle(15, '[]') || '{"queue": {"orders": [{"building_id": 1, "level": 16}]}}'::jsonb)$$,
  'gracz zakłada zamek z Dworem III.5, A12 i S5');
select throws_ok($$update public.castles set data = pg_temp.castle(15, '["G12"]')
  where player_id = '00000000-0000-0000-0000-0000000a6091'$$, 'PT422', 'research_age', 'G12 w zamku epoki III odrzucona');
select lives_ok($$update public.castles set data = pg_temp.castle(16, '[]')
  where player_id = '00000000-0000-0000-0000-0000000a6091'$$, 'gracz zapisuje zamek po przebudowie Dworu na IV.1');
reset role;
-- dwie technologie epoki IV u jednego badacza: G12 6,8 h i S8 7,4 h (ADR 0125)
select pg_temp.age_castle(interval '15 hours');
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(16, '["G12", "S8"]')
  where player_id = '00000000-0000-0000-0000-0000000a6091'$$, 'właściciel zamku epoki IV zapisuje G12 i S8 po 15 h (6,8 h + 7,4 h, ADR 0125)');
select is_empty($$update public.castles set data = pg_temp.castle(16, '["G12", "S8"]')
  where player_id = '00000000-0000-0000-0000-0000000a6092' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.production_max('{}', '{}')$$, '42501', null, 'gracz nie wywoła production_max');
reset role;
set local role anon;
select throws_ok($$select private.tech_tree()$$, '42501', null, 'anon nie wywoła tech_tree');
reset role;

select * from finish();
rollback;
