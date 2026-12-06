-- Testy obrony zapisywanej razem z zamkiem (ADR 0020, wyzwalacz `castles_sync_defense_layout`), uruchamiane przez
-- `supabase test db` (pgTAP).
-- Kryteria: zapis zamku z API ustawia w tej samej transakcji `defense_layouts` na obronę z zamku, więc gracz, którego
-- drugie żądanie (PATCH `defense_layouts`) nie doszło, nadal jest celem ataku z nową obroną; zapis zamku bez zmiany
-- obrony nie rusza wiersza obrony; brakujący wiersz powstaje; odrzucony zapis zamku nie zmienia obrony; drugie
-- żądanie starego klienta z tą samą obroną przechodzi, a z inną nadal nie; obcy gracz nie zmienia cudzej obrony.
-- Na projekcie w chmurze uruchamiaj w transakcji, która się cofa (koniec pliku: rollback).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(14);

-- #282: bilans surowców ma własny test (`economy_growth_test.sql`). Zamki w tym teście nie mają zgodnego
-- bilansu, więc każdy zapis zamku dostaje kredyt bez limitu (przed wstawieniem i po każdym zapisie).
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

-- A = de5a (obrońca), B = de5b (obcy gracz i atakujący)
create temp table test_ids (id uuid primary key) on commit drop;
insert into test_ids values ('00000000-0000-0000-0000-00000000de5a'), ('00000000-0000-0000-0000-00000000de5b');
grant select on test_ids to authenticated, service_role;
insert into auth.users (id) select id from test_ids;
update public.players set attack_rating = 5210, defense_rating = 5210, age = 0 where id in (select id from test_ids);

-- jak w defense_sanity_test: Dwór 3, Koszary, Chata łowcy; G18 (Wilczy dół) i O2 (Kolczatka) zbadane
insert into public.castles (player_id, map_seed, save_version, data)
select t.id, 5210, 8, jsonb_build_object(
  'profile', jsonb_build_object('castle_name', 'Gród'),
  'grid', jsonb_build_object('buildings', '[[1, 5, 3, 30, 30, 2, 2], [2, 18, 3, 36, 30, 2, 2], [9, 18, 2, 50, 50, 2, 2], [3, 16, 1, 40, 30, 2, 2]]'::jsonb),
  'economy', jsonb_build_object('amounts', jsonb_build_array(1000, 1000, 1000, 100)),
  'research', jsonb_build_object('done', '["A1", "A2", "G18", "G19", "A43", "A7", "O2"]'::jsonb),
  'recruitment', jsonb_build_object('squads', '[[1, 0, 10], [2, 0, 10]]'::jsonb),
  'defense', '{"orders": [[1, 0, 31, 33, []]], "traps": [[0, 25, 25, 0]], "tower_priority": 2}'::jsonb)
from test_ids t;

-- ---- założenie zamku zakłada obronę ----
select is((select d.data from public.defense_layouts d where d.player_id = '00000000-0000-0000-0000-00000000de5a'),
  '{"orders": [[1, 0, 31, 33, []]], "traps": [[0, 25, 25, 0]], "tower_priority": 2}'::jsonb,
  'nowy zamek: wiersz obrony z obroną z zamku');
select is((select d.save_version from public.defense_layouts d where d.player_id = '00000000-0000-0000-0000-00000000de5a'),
  8, 'wiersz obrony z wersją zapisu zamku');

-- ---- gracz A zapisuje zamek z nową obroną, a drugie żądanie (PATCH defense_layouts) nie dochodzi ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-00000000de5a", "role": "authenticated"}', true);
select set_config('request.headers', '{"x-client-version": "999999"}', true);
select lives_ok(
  $$update public.castles set save_version = 9, data = jsonb_set(data, '{defense}',
      '{"orders": [[1, 0, 32, 33, []]], "traps": [[0, 25, 25, 0], [1, 26, 25, 0]], "tower_priority": 1}')
    where player_id = '00000000-0000-0000-0000-00000000de5a'$$,
  'A zapisuje zamek z nową obroną');
select is((select d.data from public.defense_layouts d where d.player_id = '00000000-0000-0000-0000-00000000de5a'),
  '{"orders": [[1, 0, 32, 33, []]], "traps": [[0, 25, 25, 0], [1, 26, 25, 0]], "tower_priority": 1}'::jsonb,
  'obrona do ataku zmienia się razem z zamkiem');
select is((select d.save_version from public.defense_layouts d where d.player_id = '00000000-0000-0000-0000-00000000de5a'),
  9, 'i wersja zapisu też');

-- zapis zamku bez zmiany obrony nie rusza wiersza obrony
create temp table rev (n bigint) on commit drop;
reset role;
insert into rev select d.revision from public.defense_layouts d where d.player_id = '00000000-0000-0000-0000-00000000de5a';
grant select on rev to authenticated;
set local role authenticated;
update public.castles set data = jsonb_set(data, '{profile,castle_name}', '"Gród nad rzeką"')
where player_id = '00000000-0000-0000-0000-00000000de5a';
select is((select d.revision from public.defense_layouts d where d.player_id = '00000000-0000-0000-0000-00000000de5a'),
  (select n from rev), 'zapis zamku bez zmiany obrony nie zmienia rewizji obrony');

-- drugie żądanie starego klienta: ta sama obrona przechodzi, inna nadal nie
select lives_ok(
  $$update public.defense_layouts set save_version = 9, data = (select c.data -> 'defense' from public.castles c
    where c.player_id = '00000000-0000-0000-0000-00000000de5a') where player_id = '00000000-0000-0000-0000-00000000de5a'$$,
  'PATCH obrony równej obronie z zamku (stare APK) przechodzi');
select throws_ok(
  $$update public.defense_layouts set data = '{"traps": []}' where player_id = '00000000-0000-0000-0000-00000000de5a'$$,
  'PT422', 'defense_mismatch', 'obrona inna niż w zamku nadal odrzucona');

-- odrzucony zapis zamku (bad_defense) nie zmienia obrony
select throws_ok(
  $$update public.castles set data = jsonb_set(data, '{defense}', '{"orders": [[9, 0, 30, 30, []]]}')
    where player_id = '00000000-0000-0000-0000-00000000de5a'$$,
  'PT422', 'bad_defense', 'zamek z zadaniem spoza armii odrzucony');
select is((select d.data -> 'orders' from public.defense_layouts d where d.player_id = '00000000-0000-0000-0000-00000000de5a'),
  '[[1, 0, 32, 33, []]]'::jsonb, 'i obrona zostaje bez zmian');

-- obcy gracz: zapis własnego zamku nie rusza obrony A
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-00000000de5b", "role": "authenticated"}', true);
update public.castles set data = jsonb_set(data, '{defense}', '{"traps": []}')
where player_id = '00000000-0000-0000-0000-00000000de5b';
reset role;
select is((select d.data -> 'orders' from public.defense_layouts d where d.player_id = '00000000-0000-0000-0000-00000000de5a'),
  '[[1, 0, 32, 33, []]]'::jsonb, 'zapis zamku B nie zmienia obrony A');

-- brakujący wiersz obrony powstaje przy najbliższym zapisie zamku
delete from public.defense_layouts where player_id = '00000000-0000-0000-0000-00000000de5a';
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-00000000de5a", "role": "authenticated"}', true);
update public.castles set save_version = 10 , data = jsonb_set(data, '{defense,tower_priority}', '3')
where player_id = '00000000-0000-0000-0000-00000000de5a';
reset role;
select is((select d.data from public.defense_layouts d where d.player_id = '00000000-0000-0000-0000-00000000de5a'),
  (select c.data -> 'defense' from public.castles c where c.player_id = '00000000-0000-0000-0000-00000000de5a'),
  'brakujący wiersz obrony powstaje z obroną z zamku');

-- ---- start ataku na A bez drugiego żądania: cel dostępny, atak dostaje nową obronę ----
select set_config('request.jwt.claims', '', true);
set local role service_role;
create temp table a1 on commit drop as
  select * from public.begin_attack('00000000-0000-0000-0000-00000000de5b', '00000000-0000-0000-0000-00000000de5a',
    null, '[[0, 10]]', 521);
reset role;
select is((select defense from a1), (select c.data -> 'defense' from public.castles c
  where c.player_id = '00000000-0000-0000-0000-00000000de5a'), 'atak dostaje obronę z ostatniego zapisu zamku');
select is((select a.defense_snapshot from public.attacks a where a.id = (select attack_id from a1)),
  (select defense from a1), 'kopia obrony w ataku');

select * from finish();
rollback;
