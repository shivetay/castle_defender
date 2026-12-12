-- Testy Baszty okrągłej (#444, migracja `*_round_tower.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: baszta okrągła (rodzaj 41, O8) kosztuje i buduje się od poziomu 11 z krzywej gry, czas liczy jak Baszta
-- czworoboczna (nie jak umocnienia), poziomów 1–10 nie ma, wymaga O8 i liczy się do siły umocnień jak strzelająca wieża.
-- Te same liczby liczy `tests/test_round_tower.gd`. Właściciel zapisuje swój zamek z basztą okrągłą, obcy gracz cudzego
-- nie zmieni, a gracz nie woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(22);

-- ---- koszt i czas od poziomu 11 ----
select is(private.build_cost(41, 11), '{4160, 1920, 1280, 0}'::bigint[], 'baszta okrągła III.1: 3200 procent kosztu bazowego');
select is(private.build_cost(41, 15), '{9880, 4560, 3040, 0}'::bigint[], 'baszta okrągła III.5: 7600 procent');
select is(private.build_cost(3, 11), '{3840, 1280, 1280, 0}'::bigint[], 'Baszta czworoboczna bez zmian');
select is(private.build_time_ms(41, 11), 33000000::bigint, 'baszta okrągła III.1: 60 s × 550 (jak Baszta)');
select is(private.build_time_ms(41, 15), 81000000::bigint, 'baszta okrągła III.5: 60 s × 1350');
select is(private.build_time_ms(40, 11), 6400000::bigint, 'Pomost strzelecki bez zmian: 20 s × 320');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 41, 11, 0, 0, 2, 2]]}}') p),
  1::bigint, 'opłacony tylko poziom 11, bez poziomów 1–10');
select is(private.build_need_ms('{}', '{"grid": {"buildings": [[7, 41, 11, 0, 0, 2, 2]]}}'), 33000000::bigint,
  'nowa baszta okrągła: czas samego poziomu 11');

-- ---- technologia ----
select ok(private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 41, 11, 0, 0, 2, 2]]}, "research": {"done": ["G6", "O6"]}}'),
  'nowa baszta okrągła bez O8 odrzucona');
select ok(not private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 41, 11, 0, 0, 2, 2]]}, "research": {"done": ["G6", "O6", "O8"]}}'),
  'z O8 przechodzi');

-- ---- poziomy 1–10 nie istnieją ----
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 11, 0, 0, 4, 4], [7, 41, 5, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'), 'bad_building', 'baszta okrągła na poziomie 5 odrzucona');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 11, 0, 0, 4, 4], [7, 41, 11, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'), null::text, 'baszta okrągła III.1 przy Dworze III.1 przechodzi');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 10, 0, 0, 4, 4], [7, 41, 11, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G4", "G30"]}}'), 'building_over_manor', 'baszta okrągła III.1 przy Dworze II.5 odrzucona');

-- ---- siła umocnień (Strength.fort_power) ----
select is(private.defense_strength('{"grid": {"buildings": [[7, 41, 11, 0, 0, 2, 2]]}}', null), 93,
  'baszta okrągła III.1 w sile umocnień');
select is(private.defense_strength('{"grid": {"buildings": [[7, 3, 11, 0, 0, 2, 2]]}}', null), 81,
  'Baszta czworoboczna III.1 bez zmian');
select is(private.defense_strength('{"grid": {"buildings": [[7, 41, 0, 0, 0, 2, 2]]}}', null), 0,
  'plac budowy baszty się nie liczy');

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

-- Zamek epoki III z Basztą okrągłą (na poziomie `p_level`) i badaniami `p_done`.
create function pg_temp.castle(p_level integer, p_done jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings',
      jsonb_build_array('[1, 5, 11, 30, 30, 2, 2]'::jsonb, jsonb_build_array(2, 41, p_level, 10, 10, 2, 2))),
    'research', jsonb_build_object('done', p_done), 'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb)
$$;
grant execute on function pg_temp.castle(integer, jsonb) to authenticated;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a4441'),
  ('00000000-0000-0000-0000-0000000a4442');
-- konto sprzed 20 dni: zabudowa do Dworu III.1 i badania z czasu gry
update public.players set created_at = now() - interval '20 days' where id = '00000000-0000-0000-0000-0000000a4441';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a4442', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a4441", "role": "authenticated"}', true);
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a4441', 77, 8,
    pg_temp.castle(11, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "G22", "G23", "A48", "A8", "O2", "O3", "O6", "G30", "G31"]'))$$, 'PT422', 'building_locked',
  'zamek z basztą okrągłą bez O8 odrzucony');
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a4441', 77, 8,
    pg_temp.castle(11, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "G22", "G23", "A48", "A8", "O2", "O3", "O6", "O8", "G30", "G31"]'))$$,
  'gracz zakłada zamek epoki III z Basztą okrągłą po O8');
select throws_ok($$update public.castles set data = pg_temp.castle(3, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "G22", "G23", "A48", "A8", "O2", "O3", "O6", "O8", "G30", "G31"]')
  where player_id = '00000000-0000-0000-0000-0000000a4441'$$, 'PT422', 'bad_building', 'baszta okrągła na poziomie 3 odrzucona');
select is_empty($$update public.castles set data = pg_temp.castle(11, '["O8"]')
  where player_id = '00000000-0000-0000-0000-0000000a4442' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.build_cost(41, 11)$$, '42501', null, 'gracz nie wywoła build_cost');
select throws_ok($$select private.castle_buildings_problem('{}')$$, '42501', null, 'gracz nie wywoła castle_buildings_problem');
reset role;

select * from finish();
rollback;
