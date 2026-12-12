-- Testy Kapliczki i Kaplicy (#391, migracja `*_chapel.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Kapliczka (rodzaj 42) kosztuje i buduje się od poziomu 1 z krzywej gry, wymaga U1, a nowy poziom 6+
-- (Kaplica, w zabudowie albo w kolejce) wymaga U3. Te same liczby liczy `tests/test_chapel.gd`. Właściciel zapisuje
-- swój zamek z Kaplicą po U3, obcy gracz cudzego nie zmieni, a gracz nie woła funkcji serwera. Testy biegną też
-- na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(18);

-- ---- koszt i czas od poziomu 1 ----
select is(private.build_cost(42, 1), '{60, 40, 10, 0}'::bigint[], 'Kapliczka I.1: koszt bazowy');
select is(private.build_cost(42, 6), '{510, 340, 85, 0}'::bigint[], 'Kaplica II.1: 850 procent kosztu bazowego');
select is(private.build_time_ms(42, 1), 40000::bigint, 'Kapliczka I.1: 40 s');
select is(private.build_time_ms(42, 6), 5200000::bigint, 'Kaplica II.1: 40 s × 130 (nie jak umocnienia)');
select is(private.build_time_ms(41, 11), 33000000::bigint, 'Baszta okrągła bez zmian: 60 s × 550');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 42, 6, 0, 0, 1, 1]]}}') p),
  6::bigint, 'opłacone poziomy 1–6');

-- ---- technologie: U1 dla Kapliczki, U3 dla Kaplicy ----
select ok(private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 42, 1, 0, 0, 1, 1]]}, "research": {"done": ["G1"]}}'),
  'nowa Kapliczka bez U1 odrzucona');
select ok(not private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 42, 1, 0, 0, 1, 1]]}, "research": {"done": ["U1"]}}'),
  'z U1 przechodzi');
select ok(private.locked_new_building('{"grid": {"buildings": [[7, 42, 5, 0, 0, 1, 1]]}, "research": {"done": ["U1"]}}',
    '{"grid": {"buildings": [[7, 42, 6, 0, 0, 1, 1]]}, "research": {"done": ["U1"]}}'),
  'Kapliczka → Kaplica bez U3 odrzucona');
select ok(private.locked_new_building('{"grid": {"buildings": [[7, 42, 5, 0, 0, 1, 1]]}, "research": {"done": ["U1"]}}',
    '{"grid": {"buildings": [[7, 42, 5, 0, 0, 1, 1]]}, "research": {"done": ["U1"]},
      "queue": {"orders": [{"building_id": 7, "level": 6}]}}'),
  'Kaplica zlecona w kolejce bez U3 odrzucona');
select ok(not private.locked_new_building('{"grid": {"buildings": [[7, 42, 5, 0, 0, 1, 1]]}, "research": {"done": ["U1"]}}',
    '{"grid": {"buildings": [[7, 42, 6, 0, 0, 1, 1]]}, "research": {"done": ["U1", "U3"]}}'),
  'z U3 przechodzi');
select ok(not private.locked_new_building('{"grid": {"buildings": [[7, 42, 5, 0, 0, 1, 1]]}, "research": {"done": ["U1"]}}',
    '{"grid": {"buildings": [[7, 42, 5, 0, 0, 1, 1]]}, "research": {"done": ["U1"]}}'),
  'Kapliczka epoki I bez U3 zostaje');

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

-- Zamek epoki II (Dwór II.1) z Kapliczką na poziomie `p_level` i badaniami `p_done`.
create function pg_temp.castle(p_level integer, p_done jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings',
      jsonb_build_array('[1, 5, 6, 30, 30, 2, 2]'::jsonb, jsonb_build_array(2, 42, p_level, 10, 10, 1, 1))),
    'research', jsonb_build_object('done', p_done), 'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb)
$$;
grant execute on function pg_temp.castle(integer, jsonb) to authenticated;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a3911'),
  ('00000000-0000-0000-0000-0000000a3912');
-- konto sprzed 20 dni: zabudowa do Dworu II.1 i badania z czasu gry
update public.players set created_at = now() - interval '20 days' where id = '00000000-0000-0000-0000-0000000a3911';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a3912', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a3911", "role": "authenticated"}', true);
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a3911', 77, 8, pg_temp.castle(6, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "U1", "G4", "G30"]'))$$,
  'PT422', 'building_locked', 'zamek z Kaplicą bez U3 odrzucony');
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a3911', 77, 8, pg_temp.castle(6, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "U1", "U3", "G4", "G30"]'))$$,
  'gracz zakłada zamek epoki II z Kaplicą po U3');
-- nowe badanie (U2) uruchamia kontrolę zabudowy; Kaplica już stała, więc zapis przechodzi
select lives_ok($$update public.castles set data = pg_temp.castle(6, '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "U1", "U3", "U2", "G4", "G30"]')
  where player_id = '00000000-0000-0000-0000-0000000a3911'$$, 'właściciel zapisuje zamek z Kaplicą, która już stała');
select is_empty($$update public.castles set data = pg_temp.castle(6, '["U1", "U3"]')
  where player_id = '00000000-0000-0000-0000-0000000a3912' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.build_cost(42, 1)$$, '42501', null, 'gracz nie wywoła build_cost');
select throws_ok($$select private.locked_new_building('{}', '{}')$$, '42501', null,
  'gracz nie wywoła locked_new_building');
reset role;

select * from finish();
rollback;
