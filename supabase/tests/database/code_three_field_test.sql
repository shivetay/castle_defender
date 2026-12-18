-- Testy U5 Kodeks rycerski i G8 Trójpolówka (#606, ADR 0189, migracja `*_code_three_field.sql`), uruchamiane przez
-- `supabase test db` (pgTAP). Kryteria: serwer zna obie technologie z epoką III, odrzuca je w zamku epoki II
-- (`research_age`) i bez wymagań (`research_locked`), a G8 podnosi o 25% limit produkcji żywności i limit utrzymania
-- armii. Właściciel zapisze obie, obcy gracz cudzego zamku nie zmieni, gracz nie woła funkcji serwera. Te same liczby
-- pilnuje `tests/test_code_three_field.gd`. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(19);

-- ---- drzewko i koszt ----
select is(private.tech_tree() -> 'U5', '[2, ["U3"]]'::jsonb, 'U5 w epoce III, wymaga U3');
select is(private.tech_tree() -> 'G8', '[2, ["G5"]]'::jsonb, 'G8 w epoce III, wymaga G5');
select is(private.research_tech_cost('U5'), array[1080, 810, 3510, 0]::bigint[], 'koszt U5, bez złota');
select is(private.research_tech_cost('G8'), array[2700, 1350, 1350, 0]::bigint[], 'koszt G8, bez złota');
select ok(not exists (select 1 from unnest(array['U5', 'G8']) c
    where c = any (private.research_doctrines()) or c = any (private.research_leveled())), 'U5 i G8 nie są doktrynami');

-- ---- żywność: Pole 15 daje 720, gród 20 (ADR 0145) ----
create function pg_temp.farm(p_done text) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 15, 30, 30, 4, 4], [2, 28, 15, 20, 10, 2, 2]]}'::jsonb,
    'research', jsonb_build_object('done', p_done::jsonb))
$$;
select is(private.production_max('{}', pg_temp.farm('[]')), '{20, 20, 740, 0}'::bigint[], 'bez G8 żywność 740');
select is(private.production_max('{}', pg_temp.farm('["G8"]')), '{20, 20, 925, 0}'::bigint[], 'G8: 740 × 125%, reszta bez zmian');
select is(private.production_max('{}', pg_temp.farm('["G2", "G8"]')), '{20, 20, 1036, 0}'::bigint[], 'G2 i G8 się dodają: × 140%');
select is(private.food_production(pg_temp.farm('[]')), 740, 'limit utrzymania bez G8');
select is(private.food_production(pg_temp.farm('["G8"]')), 925, 'limit utrzymania z G8 jak produkcja');
select is(private.food_production(pg_temp.farm('["G2", "G8"]')), 1036, 'limit utrzymania z G2 i G8');

-- ---- epoka i wymagania ----
-- Dwór na poziomie `p_manor`, technologie przejść do epoki III z wymaganiami i `p_extra`.
create function pg_temp.castle(p_manor integer, p_extra text) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2))),
    'research', jsonb_build_object('done',
      '["O1", "G1", "A2", "G18", "G19", "A43", "A7", "G4", "G6", "G30", "G31"]'::jsonb || p_extra::jsonb),
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb)
$$;
select is(private.castle_research_problem(pg_temp.castle(10, '["U1", "U3", "U5"]')), 'research_age', 'U5 w epoce II odrzucona');
select is(private.castle_research_problem(pg_temp.castle(10, '["G2", "G5", "G8"]')), 'research_age', 'G8 w epoce II odrzucona');
select is(private.castle_research_problem(pg_temp.castle(11, '["U1", "U5"]')), 'research_locked', 'U5 bez U3 odrzucona');
select is(private.castle_research_problem(pg_temp.castle(11, '["G2", "G8"]')), 'research_locked', 'G8 bez G5 odrzucona');

-- ---- zapis zamku: właściciel tak, obcy nie ----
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
  ('00000000-0000-0000-0000-0000000a6061'),
  ('00000000-0000-0000-0000-0000000a6062');
-- konto sprzed 60 dni: zabudowa do Dworu III.1 i badania z czasu gry
update public.players set created_at = now() - interval '60 days' where id = '00000000-0000-0000-0000-0000000a6061';

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a6061", "role": "authenticated"}', true);
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a6061', 77, 8, pg_temp.castle(11, '["U1", "U3", "G2", "G5"]'));
reset role;
-- dwie technologie u jednego badacza: 3,4 h i 3,4 h (ADR 0125)
alter table public.castles disable trigger castles_bump_revision;
update public.castles set updated_at = now() - interval '8 hours' where player_id = '00000000-0000-0000-0000-0000000a6061';
alter table public.castles enable trigger castles_bump_revision;
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(11, '["U1", "U3", "G2", "G5", "U5", "G8"]')
  where player_id = '00000000-0000-0000-0000-0000000a6061'$$, 'właściciel zapisuje U5 i G8 po 8 h');
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a6062", "role": "authenticated"}', true);
select is_empty($$update public.castles set data = pg_temp.castle(11, '[]')
  where player_id = '00000000-0000-0000-0000-0000000a6061' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.food_production('{}'::jsonb)$$, '42501', null, 'gracz nie woła food_production');
reset role;
set local role anon;
select throws_ok($$select private.tech_tree()$$, '42501', null, 'anon nie woła tech_tree');
reset role;

select * from finish();
rollback;
