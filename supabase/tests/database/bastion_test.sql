-- Testy Bastionu (#959, ADR 0139, migracja `*_bastion.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Bastion (rodzaj 52) kosztuje i buduje się od poziomu 21 (baza [150, 120, 80, 10], 60 s), wymaga O14, stoi
-- 2×2 z grotem 0..7 w ósmym polu wpisu, a limit to 2 przy Dworze V.1 i o jeden więcej na każdy kolejny poziom Dworu.
-- Te same liczby liczy `tests/test_bastion.gd`. Właściciel zapisuje swój zamek epoki V z Bastionami, obcy gracz cudzego
-- nie zmieni, zamek epoki IV Bastionu nie postawi, a gracz nie woła funkcji serwera. Testy biegną też na projekcie
-- w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(32);

-- Epoka V jest zamknięta dla graczy (`private.open_ages`, #1084, ADR 0182), a ten test sprawdza jej treść: otwiera ją
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 5';

-- ---- koszt i czas od poziomu 21 ----
select is(private.build_cost(52, 21), '{35700, 28560, 19040, 2380}'::bigint[], 'Bastion V.1: 23800 procent kosztu bazowego');
select is(private.build_cost(52, 25), '{74100, 59280, 39520, 4940}'::bigint[], 'Bastion V.5: 49400 procent');
select is(private.build_time_ms(52, 1), 60000::bigint, 'czas poziomu bazowego: 60 s');
select is(private.build_time_ms(51, 1), 65000::bigint, 'Odlewnia dalej 65 s');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 52, 21, 0, 0, 2, 2, 4]]}}') p),
  1::bigint, 'opłacony tylko poziom 21');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 52, 0, 0, 0, 2, 2, 4]]},
    "queue": {"orders": [{"building_id": 7, "level": 21}]}}') p), 1::bigint, 'nowy Bastion w kolejce płaci poziom 21');
select is(private.queue_head_ms('{"grid": {"buildings": [[7, 52, 0, 0, 0, 2, 2, 4]]},
    "queue": {"orders": [{"building_id": 7, "level": 21}]}}'), private.build_time_ms(52, 21),
  'pierwsze zlecenie nowego Bastionu: czas samego poziomu 21');
select is(private.new_building_ms(52, 21), private.build_time_ms(52, 21), 'nowy Bastion: czas poziomu 21');

-- ---- technologia O14 ----
select ok(private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 52, 21, 0, 0, 2, 2, 4]]}, "research": {"done": ["O11", "O13"]}}'),
  'nowy Bastion bez O14 odrzucony');
select ok(not private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 52, 21, 0, 0, 2, 2, 4]]}, "research": {"done": ["O14"]}}'),
  'z O14 przechodzi');

-- ---- poziomy od 21, kształt 2×2, grot 0..7 i limit ----
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2], [7, 52, 20, 0, 0, 2, 2, 4]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'), 'bad_building', 'Bastion na poziomie 20 odrzucony');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2], [7, 52, 21, 0, 0, 2, 2, 8]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'), 'bad_building', 'grot 8 odrzucony');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2], [7, 52, 21, 0, 0, 2, 2, 2.5]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'), 'bad_building', 'grot ułamkowy odrzucony');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2], [7, 52, 21, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'), 'bad_building', 'Bastion bez grotu odrzucony');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2], [7, 52, 21, 0, 0, 3, 2, 4]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'), 'bad_building', 'Bastion 3×2 odrzucony');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2], [7, 52, 21, 0, 0, 2, 2, 4, 1]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'), 'bad_building', 'Bastion z dziewiątym polem odrzucony');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2], [2, 52, 25, 0, 0, 2, 2, 0],
    [3, 52, 21, 3, 0, 2, 2, 1], [4, 52, 21, 6, 0, 2, 2, 2], [5, 52, 21, 9, 0, 2, 2, 3], [6, 52, 21, 12, 0, 2, 2, 7],
    [7, 52, 0, 15, 0, 2, 2, 5]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'), null,
  'Dwór V.5: 6 Bastionów (z placem budowy) przechodzi');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2], [2, 52, 25, 0, 0, 2, 2, 0],
    [3, 52, 21, 3, 0, 2, 2, 1], [4, 52, 21, 6, 0, 2, 2, 2], [5, 52, 21, 9, 0, 2, 2, 3], [6, 52, 21, 12, 0, 2, 2, 7],
    [7, 52, 0, 15, 0, 2, 2, 5], [8, 52, 0, 18, 0, 2, 2, 6]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'),
  'bad_building', 'siódmy Bastion ponad limit odrzucony');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 21, 30, 30, 2, 2], [2, 52, 21, 0, 0, 2, 2, 0],
    [3, 52, 21, 3, 0, 2, 2, 1], [4, 52, 0, 6, 0, 2, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'),
  'bad_building', 'Dwór V.1: trzeci Bastion odrzucony');

-- ---- nakładanie: Bastion nie zachodzi na inny budynek ----
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2], [7, 52, 21, 0, 0, 2, 2, 4],
    [8, 1, 1, 1, 1, 1, 1]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'), 'bad_building',
  'Bastion na kratce muru odrzucony');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2], [7, 52, 21, 0, 0, 2, 2, 4],
    [8, 1, 1, 2, 0, 1, 1]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'), null,
  'mur tuż obok Bastionu przechodzi');

-- ---- zwiad: Bastion z grotem jako siódmym polem, inne budynki po staremu ----
select is(private.scout_intel('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2], [7, 52, 21, 0, 0, 2, 2, 3],
    [8, 3, 5, 3, 0, 1, 1]]}}', '{}', array[0, 0, 4, 4]) -> 'buildings',
  '[[0, 0, 2, 2, 52, 21, 3], [3, 0, 1, 1, 3, 5]]'::jsonb, 'zwiad: grot Bastionu w raporcie');
select is(private.scout_intel('{"grid": {"buildings": [[7, 52, 21, 0, 0, 2, 2]]}}', '{}', array[0, 0, 4, 4]) -> 'buildings',
  '[[0, 0, 2, 2, 52, 21]]'::jsonb, 'zwiad: Bastion bez grotu w zapisie bez siódmego pola');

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

-- Zamek z Dworem `p_manor`, Bastionem na poziomie `p_level` z grotem `p_facing` i badaniami `p_done`.
create function pg_temp.castle(p_manor integer default 25, p_level integer default 21, p_facing integer default 4,
    p_done jsonb default '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13",
      "O14", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]')
returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), jsonb_build_array(2, 52, p_level, 14, 10, 2, 2, p_facing))),
    'research', jsonb_build_object('done', p_done),
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb)
$$;
grant execute on function pg_temp.castle(integer, integer, integer, jsonb) to authenticated;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a9591'),
  ('00000000-0000-0000-0000-0000000a9592'),
  ('00000000-0000-0000-0000-0000000a9593');
-- konta sprzed 400 dni: zabudowa do Dworu V i badania z czasu gry
update public.players set created_at = now() - interval '400 days' where id in ('00000000-0000-0000-0000-0000000a9591',
  '00000000-0000-0000-0000-0000000a9593');
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a9592', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a9591", "role": "authenticated"}', true);
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a9591', 77, 8, pg_temp.castle(25, 21, 4,
    '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "G30", "G31", "G22", "G23", "G32"]'))$$,
  'PT422', null, 'zamek z Bastionem bez O14 odrzucony');
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a9591', 77, 8, pg_temp.castle(25, 21, 9))$$,
  'PT422', 'bad_building', 'Bastion z grotem 9 odrzucony');
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a9591', 77, 8, pg_temp.castle())$$,
  'właściciel zakłada zamek epoki V z Bastionem po O14');
select lives_ok($$update public.castles set data = pg_temp.castle(25, 21, 7)
  where player_id = '00000000-0000-0000-0000-0000000a9591'$$, 'właściciel obraca grot w zapisie');
select ok((select (data -> 'grid' -> 'buildings' -> 1 ->> 7)::integer = 7 from public.castles
    where player_id = '00000000-0000-0000-0000-0000000a9591'), 'grot 7 w zapisie właściciela');
select is_empty($$update public.castles set data = pg_temp.castle()
  where player_id = '00000000-0000-0000-0000-0000000a9592' returning player_id$$, 'cudzy zamek: 0 wierszy');
-- zamek epoki IV (Dwór 20) nie postawi Bastionu: to budynek epoki V
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a9593", "role": "authenticated"}', true);
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a9593', 77, 8, pg_temp.castle(20))$$,
  'PT422', null, 'zamek epoki IV z Bastionem odrzucony');
reset role;

-- ---- gracz nie woła funkcji serwera ----
set local role authenticated;
select throws_ok($$select private.castle_buildings_problem('{}')$$, '42501', null,
  'gracz nie wywoła castle_buildings_problem');
select throws_ok($$select private.build_cost(52, 21)$$, '42501', null, 'gracz nie wywoła build_cost');
reset role;

select * from finish();
rollback;
