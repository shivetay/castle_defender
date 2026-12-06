-- Testy retencji danych ataków (#484, ADR 0039), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: po 30 dniach atak traci kopie zamku i obrony oraz plan, a wynik, łup i armia zostają;
-- świeży atak, atak w trakcie i atak w weryfikacji zostają nietknięte; `mismatch` i `failed` tracą
-- kopie dopiero po 90 dniach; wiersz ataku znika po 365 dniach, chyba że czeka w weryfikacji albo
-- ma nierozliczone straty armii; zwiad znika 7 dni po powrocie, zakończone fale PvE po 30 dniach;
-- historia obron nie proponuje wygasłej powtórki, a ponowna weryfikacja nie przyjmie ataku bez kopii; klient nie wywoła czyszczenia; zadanie pg_cron
-- jest zaplanowane co godzinę. Testy biegną też na projekcie w chmurze w transakcji, która się
-- cofa, więc sprawdzamy konkretne wiersze, a nie łączne liczby.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(29);

-- A atakuje B. Ranking w paśmie 61 484 (bez prawdziwych graczy).
create temp table test_ids (tag text primary key, id uuid not null) on commit drop;
insert into test_ids values
  ('A', '00000000-0000-0000-0000-0000000484a1'), ('B', '00000000-0000-0000-0000-0000000484b1');
insert into auth.users (id) select id from test_ids;
update public.players set attack_rating = 61484, defense_rating = 61484, age = 0 where id in (select id from test_ids);

-- Ataki bez sprawdzeń serwera (te mają własne testy): wyzwalacze wyłączone na czas wstawienia.
-- tag: krótki opis, kiedy atak się skończył (dni temu), status i weryfikacja.
create temp table atk (tag text primary key, id uuid not null default gen_random_uuid()) on commit drop;
insert into atk (tag) values
  ('old'), ('fresh'), ('pending'), ('mismatch40'), ('mismatch100'), ('failed100'), ('abandoned'),
  ('stuck'), ('year'), ('year_pending'), ('year_losses');

set local session_replication_role = replica;
insert into public.attacks (id, attacker_id, defender_id, map_seed, battle_seed, status, result, loot,
  started_at, finished_at, verification, outcome_applied_at, castle_snapshot, defense_snapshot,
  attacker_army, orders)
select t.id, (select id from test_ids where tag = 'A'), (select id from test_ids where tag = 'B'), 1, 1,
  case t.tag when 'abandoned' then 'abandoned' when 'stuck' then 'started' else 'finished' end,
  case when t.tag in ('abandoned', 'stuck') then null else '{"won": true, "percent": 60, "stars": [true, true, true]}'::jsonb end,
  case when t.tag in ('abandoned', 'stuck') then null else array[10, 20, 30, 4] end,
  now() - make_interval(days => d.days) - interval '5 minutes',
  case when t.tag in ('abandoned', 'stuck') then null else now() - make_interval(days => d.days) end,
  case t.tag when 'pending' then 'pending' when 'year_pending' then 'pending'
    when 'mismatch40' then 'mismatch' when 'mismatch100' then 'mismatch' when 'failed100' then 'failed' end,
  case when t.tag in ('pending', 'year_pending', 'abandoned', 'stuck') then null
    else now() - make_interval(days => d.days) end,
  '{"economy": {"amounts": [1000, 1000, 1000, 100]}}'::jsonb, '{"traps": []}'::jsonb,
  '[[1, 10]]'::jsonb, '[{"squad": 1}]'::jsonb
from atk t
join (values ('old', 40), ('fresh', 5), ('pending', 40), ('mismatch40', 40), ('mismatch100', 100),
  ('failed100', 100), ('abandoned', 40), ('stuck', 40), ('year', 400), ('year_pending', 400),
  ('year_losses', 400)) as d (tag, days) on d.tag = t.tag;
insert into private.castle_army_pending (attack_id, player_id, squad_id, fallen)
  select id, (select id from test_ids where tag = 'A'), 1, 3 from atk where tag = 'year_losses';

-- Zwiad: jeden wrócił 8 dni temu, drugi 2 dni temu (osobne pary, bo nowy zwiad zastępuje stary).
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000484c1');
update public.players set attack_rating = 61484, defense_rating = 61484, age = 0 where id = '00000000-0000-0000-0000-0000000484c1';
create temp table scout (tag text primary key, id uuid not null default gen_random_uuid()) on commit drop;
insert into scout (tag) values ('old'), ('fresh');
insert into private.scout_missions (id, attacker_id, defender_id, duration, trackers, scouts, started_at,
  ends_at, outcome, percent, returned)
select s.id, (select id from test_ids where tag = 'A'),
  case s.tag when 'old' then (select id from test_ids where tag = 'B') else '00000000-0000-0000-0000-0000000484c1'::uuid end,
  0, 1, 0, now() - make_interval(days => d.days) - interval '1 hour', now() - make_interval(days => d.days), 1, 50, 1
from scout s join (values ('old', 8), ('fresh', 2)) as d (tag, days) on d.tag = s.tag;

-- Fale PvE: zakończona 40 i 5 dni temu oraz porzucona bez zakończenia sprzed 40 dni.
create temp table wave (tag text primary key, id uuid not null default gen_random_uuid()) on commit drop;
insert into wave (tag) values ('old'), ('fresh'), ('started');
insert into public.pve_wave_runs (id, player_id, wave, status, reward, started_at, finished_at)
select w.id, (select id from test_ids where tag = 'A'), 0,
  case w.tag when 'started' then 'started' else 'won' end,
  case w.tag when 'started' then null else array[1, 1, 1, 0] end,
  now() - make_interval(days => d.days) - interval '1 minute',
  case w.tag when 'started' then null else now() - make_interval(days => d.days) end
from wave w join (values ('old', 40), ('fresh', 5), ('started', 40)) as d (tag, days) on d.tag = w.tag;
set local session_replication_role = origin;

-- ---- uprawnienia ----
set local role authenticated;
select throws_ok($$ select private.purge_old_attack_data() $$, '42501', null, 'gracz nie wywoła czyszczenia');
reset role;
set local role service_role;
select throws_ok($$ select private.purge_old_attack_data() $$, '42501', null, 'service_role nie wywoła czyszczenia');
reset role;
select throws_ok($$ select private.purge_old_attack_data(0) $$, 'P0001', null, 'paczka musi mieć co najmniej 1 wiersz');

-- ---- czyszczenie ----
select ok((private.purge_old_attack_data(100000) ->> 'snapshots')::int >= 3, 'czyszczenie zwraca liczbę wyczyszczonych kopii');

create temp view atk_now as
  select t.tag, a.castle_snapshot, a.defense_snapshot, a.orders, a.result, a.loot, a.attacker_army
  from atk t left join public.attacks a on a.id = t.id;

select ok((select castle_snapshot is null and defense_snapshot is null and orders = '[]'::jsonb
  from atk_now where tag = 'old'), 'atak sprzed 30 dni traci kopie i plan');
select is((select loot from atk_now where tag = 'old'), array[10, 20, 30, 4], 'łup starego ataku zostaje');
select is((select result ->> 'percent' from atk_now where tag = 'old'), '60', 'wynik starego ataku zostaje');
select is((select attacker_army from atk_now where tag = 'old'), '[[1, 10]]'::jsonb, 'armia starego ataku zostaje');
select ok((select castle_snapshot is not null and defense_snapshot is not null and orders <> '[]'::jsonb
  from atk_now where tag = 'fresh'), 'świeży atak zostaje z kopiami');
select ok((select castle_snapshot is not null from atk_now where tag = 'pending'), 'atak w weryfikacji zostaje z kopiami');
select ok((select castle_snapshot is not null from atk_now where tag = 'stuck'), 'atak w trakcie zostaje z kopiami');
select ok((select castle_snapshot is not null and orders <> '[]'::jsonb from atk_now where tag = 'mismatch40'),
  'niezgodny atak sprzed 40 dni zostaje z kopiami');
select ok((select castle_snapshot is null and orders = '[]'::jsonb from atk_now where tag = 'mismatch100'),
  'niezgodny atak sprzed 100 dni traci kopie');
select ok((select castle_snapshot is null from atk_now where tag = 'failed100'), 'nieudana weryfikacja sprzed 100 dni traci kopie');
select ok((select castle_snapshot is null and defense_snapshot is null from atk_now where tag = 'abandoned'),
  'porzucony atak sprzed 30 dni traci kopie');

select is((select count(*)::int from public.attacks where id = (select id from atk where tag = 'year')), 0,
  'atak sprzed roku usunięty');
select is((select count(*)::int from public.attacks where id = (select id from atk where tag = 'year_pending')), 1,
  'atak sprzed roku w weryfikacji zostaje');
select is((select count(*)::int from public.attacks where id = (select id from atk where tag = 'year_losses')), 1,
  'atak sprzed roku z nierozliczonymi stratami zostaje');
select is((select count(*)::int from private.castle_army_pending where attack_id = (select id from atk where tag = 'year_losses')), 1,
  'nierozliczone straty zostają');

select is((select count(*)::int from private.scout_missions where id = (select id from scout where tag = 'old')), 0,
  'zwiad sprzed 7 dni usunięty');
select is((select count(*)::int from private.scout_missions where id = (select id from scout where tag = 'fresh')), 1,
  'świeży zwiad zostaje');
select is((select count(*)::int from public.pve_wave_runs where id = (select id from wave where tag = 'old')), 0,
  'fala PvE sprzed 30 dni usunięta');
select is((select count(*)::int from public.pve_wave_runs where id = (select id from wave where tag = 'fresh')), 1,
  'świeża fala PvE zostaje');
select is((select count(*)::int from public.pve_wave_runs where id = (select id from wave where tag = 'started')), 1,
  'niezakończona fala PvE zostaje (rozstrzyga ją pve_wave)');

-- ---- historia obron ----
select is((select has_replay from public.defense_history((select id from test_ids where tag = 'B'))
  where id = (select id from atk where tag = 'old')), false, 'historia obron: wygasła powtórka niedostępna');
select is((select has_replay from public.defense_history((select id from test_ids where tag = 'B'))
  where id = (select id from atk where tag = 'fresh')), true, 'historia obron: świeża powtórka dostępna');
select throws_ok(format('select * from public.attack_replay(%L, %L)', (select id from test_ids where tag = 'B'),
  (select id from atk where tag = 'old')), 'P0001', 'replay_missing', 'powtórka wygasłego ataku: replay_missing');

select throws_ok(format('select private.requeue_verification(%L)', (select id from atk where tag = 'failed100')),
  'P0001', 'attack_not_found', 'ponowna weryfikacja ataku bez kopii odrzucona');

-- ---- harmonogram ----
select is((select count(*)::int from cron.job where jobname = 'purge_old_attack_data'
  and schedule = '41 * * * *'), 1, 'zadanie pg_cron co godzinę');

select * from finish();
rollback;
