-- #561: start ataku na gracza jako `service_role` (Edge Function `start_attack` → `public.begin_attack`).
-- `begin_attack` sprawdza obronę obrońcy przez `private.defense_problem`, a ta woła funkcje pomocnicze:
-- `service_role` musi mieć do nich execute, a `anon` i `authenticated` nie mogą mieć go do żadnej.
--
-- Pierwsze wywołanie `defense_problem` w tej transakcji musi zrobić `service_role`: PL/pgSQL trzyma stan prostych
-- wyrażeń (z już sprawdzonymi uprawnieniami do funkcji) do końca transakcji, więc wcześniejsze wywołanie przez
-- właściciela (wyzwalacz zamku security definer) ukryłoby brak uprawnień. Dlatego zamki zapisujemy bez wyzwalaczy
-- (`session_replication_role = replica`), a kształt obrony sprawdza osobno `defense_sanity_test.sql`.
-- Na projekcie w chmurze uruchamiaj w transakcji, która się cofa (koniec pliku: rollback).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(15);

-- A = 561a (obrońca), B = 561b (atakujący)
create temp table test_ids (id uuid primary key) on commit drop;
insert into test_ids values ('00000000-0000-0000-0000-00000000561a'), ('00000000-0000-0000-0000-00000000561b');
insert into auth.users (id) select id from test_ids;
update public.players set attack_rating = 5610, defense_rating = 5610, age = 0 where id in (select id from test_ids);

-- zamki jak w defense_sanity_test.sql: obrona z zadaniami oddziałów, patrolem i pułapkami w limicie Dworu 3
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data)
select t.id, 5610, 8, jsonb_build_object(
  'profile', jsonb_build_object('castle_name', 'Gród'),
  'grid', jsonb_build_object('buildings', '[[1, 5, 3, 30, 30, 2, 2], [2, 18, 3, 36, 30, 2, 2], [9, 18, 2, 50, 50, 2, 2], [3, 16, 1, 40, 30, 2, 2]]'::jsonb),
  'economy', jsonb_build_object('amounts', jsonb_build_array(1000, 1000, 1000, 100)),
  'research', jsonb_build_object('done', '["A1", "A2", "G18", "G19", "A43", "A7", "O2"]'::jsonb),
  'recruitment', jsonb_build_object('squads', '[[1, 0, 10], [2, 0, 10], [3, 0, 0]]'::jsonb),
  'defense', '{"orders": [[1, 0, 31, 33, []], [2, 1, 28, 28, [[34, 34], [28, 34]]], [3, 3, -1, -1, []]],
    "traps": [[0, 25, 25, 0], [1, 26, 25, 1]], "tower_priority": 2, "commander": 1}'::jsonb)
from test_ids t;
insert into public.defense_layouts (player_id, save_version, data)
select c.player_id, 8, c.data -> 'defense' from public.castles c where c.player_id in (select id from test_ids)
  -- wiersz zakłada już wyzwalacz castles_sync_defense_layout; test ustawia własny układ
  on conflict (player_id) do update set save_version = excluded.save_version, data = excluded.data;
set local session_replication_role = origin;

-- ---- service_role: sprawdzenie obrony i start ataku na gracza ----
set local role service_role;
select lives_ok(
  $$select private.defense_problem((select data from public.castles
    where player_id = '00000000-0000-0000-0000-00000000561a'))$$,
  'service_role sprawdza obronę z zadaniami i pułapkami (pierwsze wywołanie w transakcji)');
select is(private.defense_problem((select data from public.castles
    where player_id = '00000000-0000-0000-0000-00000000561a')),
  null, 'obrona obrońcy jest poprawna');
create temp table a1 on commit drop as
  select * from public.begin_attack('00000000-0000-0000-0000-00000000561b', '00000000-0000-0000-0000-00000000561a',
    null, '[[0, 10]]', 561);
reset role;
select is((select count(*) from a1), 1::bigint, 'service_role zaczyna atak na gracza z obroną i oddziałami');
select is((select defense from a1), (select data -> 'defense' from public.castles
  where player_id = '00000000-0000-0000-0000-00000000561a'), 'atak dostaje obronę z zamku');

-- ---- uprawnienia: service_role tak, gracze nie ----
create temp table helper_fns (sig text primary key) on commit drop;
insert into helper_fns values
  ('private.defense_problem(jsonb)'), ('private.squad_ids(jsonb)'), ('private.defense_cell_ok(jsonb, boolean)'),
  ('private.defense_order_ok(jsonb, bigint[])'), ('private.defense_trap_ok(jsonb, jsonb)'),
  ('private.trap_limit(jsonb)');
select ok(has_function_privilege('service_role', sig, 'execute'), 'service_role wywoła ' || sig)
from helper_fns order by sig;
select is((select count(*) from helper_fns
    where has_function_privilege('anon', sig, 'execute') or has_function_privilege('authenticated', sig, 'execute')),
  0::bigint, 'anon i authenticated nie wywołają żadnej funkcji sprawdzania obrony');

-- gracz wprost (rola z API, własny JWT) dostaje odmowę, a nie wynik
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-00000000561a", "role": "authenticated"}', true);
select throws_ok($$select private.squad_ids('{}'::jsonb)$$, '42501', null, 'authenticated nie wywoła squad_ids');
select throws_ok($$select private.trap_limit('{}'::jsonb)$$, '42501', null, 'authenticated nie wywoła trap_limit');
select throws_ok($$select private.defense_problem('{}'::jsonb)$$, '42501', null,
  'authenticated nie wywoła defense_problem');
reset role;
set local role anon;
select set_config('request.jwt.claims', '', true);
select throws_ok($$select private.squad_ids('{}'::jsonb)$$, '42501', null, 'anon nie wywoła squad_ids');
reset role;

select * from finish();
rollback;
