-- Testy listy podejrzanych kont (#432, ADR 0122), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: konto z >= 3 mismatch albo >= 20 % mismatch przy >= 5 zweryfikowanych atakach w oknie trafia na
-- listę, uczciwy gracz i obrońca nie; okno liczy się od `verified_at` (7 albo 30 dni); PvP i boty osobno;
-- porzucony atak rozstrzygnięty przez serwer (`verified`, bez wyniku z telefonu) się nie liczy; admin widzi nick
-- i liczniki według `sim_version`, gracz i anon dostają `forbidden`, a widoku w `private` nie czytają; usunięcie
-- konta zdejmuje je z listy. Testy biegną też na projekcie w chmurze w transakcji, która się cofa, więc
-- sprawdzamy konkretne konta i wersję symulacji 990432, a nie łączne liczby.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(24);

-- S1: 2 mismatch PvP i 2 na botach; S2: 1 z 5 (20 %); L: 2 z 20 (10 %, poniżej progów); H: uczciwy (6 ataków,
-- w tym porzucony); O: 3 mismatch sprzed 10 dni (tylko okno 30 dni); D: obrońca wszystkich ataków; F: admin.
create temp table test_ids (tag text primary key, id uuid not null) on commit drop;
insert into test_ids values
  ('S1', '00000000-0000-0000-0000-0000000432a1'), ('S2', '00000000-0000-0000-0000-0000000432a2'),
  ('L', '00000000-0000-0000-0000-0000000432a3'), ('H', '00000000-0000-0000-0000-0000000432a4'),
  ('O', '00000000-0000-0000-0000-0000000432a5'), ('D', '00000000-0000-0000-0000-0000000432d1'),
  ('F', '00000000-0000-0000-0000-0000000432f1');
insert into auth.users (id) select id from test_ids;
grant select on test_ids to authenticated;
update public.players p set nickname = 'Test' || t.tag from test_ids t where p.id = t.id;

create function pg_temp.pid(p_tag text) returns uuid language sql as $$
  select id from test_ids where tag = p_tag
$$;

-- Ataki bez sprawdzeń serwera (mają własne testy): wyzwalacze wyłączone na czas wstawienia.
-- (atakujący, cel PvP?, weryfikacja, ile godzin temu, wynik z telefonu?)
create temp table atk (id uuid primary key default gen_random_uuid(), tag text not null, pvp boolean not null,
  verification text not null, hours integer not null, claimed boolean not null default true) on commit drop;
insert into atk (tag, pvp, verification, hours) values
  ('S1', true, 'mismatch', 1), ('S1', true, 'mismatch', 2), ('S1', false, 'mismatch', 3), ('S1', false, 'mismatch', 4),
  ('S2', true, 'mismatch', 5), ('S2', true, 'verified', 6), ('S2', true, 'verified', 7), ('S2', false, 'verified', 8),
  ('S2', false, 'verified', 9),
  ('L', true, 'mismatch', 1), ('L', true, 'mismatch', 2),
  ('O', true, 'mismatch', 240), ('O', true, 'mismatch', 241), ('O', false, 'mismatch', 242);
insert into atk (tag, pvp, verification, hours) select 'L', true, 'verified', g from generate_series(3, 20) g;
insert into atk (tag, pvp, verification, hours) select 'H', g % 2 = 0, 'verified', g from generate_series(1, 5) g;
-- porzucony atak H, rozstrzygnięty przez serwer: verified bez wyniku z telefonu (ADR 0018)
insert into atk (tag, pvp, verification, hours, claimed) values ('H', true, 'verified', 6, false);
-- atak w kolejce i nieudana weryfikacja nie liczą się do listy
insert into atk (tag, pvp, verification, hours) values ('H', true, 'failed', 7);

set local session_replication_role = replica;
insert into public.attacks (id, attacker_id, defender_id, bot_idx, map_seed, battle_seed, status, result,
  claimed_result, started_at, finished_at, verification, verified_at, outcome_applied_at, sim_version, attacker_army)
select a.id, pg_temp.pid(a.tag),
  case when a.pvp then pg_temp.pid('D') end,
  case when a.pvp then null else (select min(b.idx) from public.bot_castles b) end,
  1, 1, case when a.claimed then 'finished' else 'abandoned' end,
  case when a.claimed then '{"won": true, "percent": 60, "stars": [true, true, true]}'::jsonb end,
  case when a.claimed then '{"won": true, "percent": 60, "stars": [true, true, true]}'::jsonb end,
  now() - make_interval(hours => a.hours) - interval '5 minutes',
  case when a.claimed then now() - make_interval(hours => a.hours) end,
  a.verification, now() - make_interval(hours => a.hours), now() - make_interval(hours => a.hours),
  -- ostatni mismatch S1 ma inną wersję niż reszta
  case when a.tag = 'S1' and a.hours = 1 then 990433 else 990432 end,
  '[[1, 10]]'::jsonb
from atk a;
set local session_replication_role = origin;

-- ---- widok w private (SQL Editor, okno 7 dni) ----

select results_eq($$select mismatch_pvp, mismatch_bot, verified, mismatch_percent, last_mismatch_sim_version
    from private.suspicious_players where player_id = pg_temp.pid('S1')$$,
  $$values (2, 2, 4, 100, 990433)$$, '4 mismatch (PvP i boty osobno) → na liście, wersja ostatniego mismatch');
select is((select recent_mismatch_ids from private.suspicious_players where player_id = pg_temp.pid('S1')),
  (select array_agg(id order by hours) from atk where tag = 'S1'), 'id ostatnich ataków z mismatch od najnowszego');
select is((select last_mismatch_at from private.suspicious_players where player_id = pg_temp.pid('S1')),
  (select verified_at from public.attacks where id = (select id from atk where tag = 'S1' and hours = 1)),
  'czas ostatniego mismatch');
select results_eq($$select mismatch_pvp, mismatch_bot, verified, mismatch_percent
    from private.suspicious_players where player_id = pg_temp.pid('S2')$$,
  $$values (1, 0, 5, 20)$$, '1 z 5 zweryfikowanych (20 %) → na liście');
select is_empty($$select 1 from private.suspicious_players where player_id = pg_temp.pid('L')$$,
  '2 mismatch na 20 ataków (10 %) → poza listą');
select is_empty($$select 1 from private.suspicious_players where player_id = pg_temp.pid('H')$$,
  'uczciwy gracz (z porzuconym atakiem i nieudaną weryfikacją) → poza listą');
select is_empty($$select 1 from private.suspicious_players where player_id = pg_temp.pid('D')$$,
  'obrońca ataków z mismatch → poza listą');
select is_empty($$select 1 from private.suspicious_players where player_id = pg_temp.pid('O')$$,
  'mismatch sprzed 10 dni → poza oknem 7 dni');
select results_eq($$select mismatch_pvp, mismatch_bot from private.suspicious_players_in(30)
    where player_id = pg_temp.pid('O')$$,
  $$values (2, 1)$$, 'mismatch sprzed 10 dni → w oknie 30 dni');

-- ---- uprawnienia ----

select set_config('request.jwt.claims', jsonb_build_object('sub', pg_temp.pid('H'), 'role', 'authenticated')::text, true);
set local role authenticated;
select throws_ok($$select * from public.admin_suspicious_players()$$, '42501', 'forbidden',
  'gracz nie czyta listy podejrzanych');
select throws_ok($$select * from public.admin_verification_by_version()$$, '42501', 'forbidden',
  'gracz nie czyta wyników według wersji');
select throws_ok($$select * from private.suspicious_players$$, '42501', null, 'gracz nie czyta widoku w private');
select throws_ok($$select * from private.suspicious_players_in(7)$$, '42501', null, 'gracz nie woła funkcji w private');
reset role;

select set_config('request.jwt.claims', '{"role": "anon"}', true);
set local role anon;
select throws_ok($$select * from public.admin_suspicious_players()$$, '42501', null, 'anon nie czyta listy podejrzanych');
select throws_ok($$select * from public.admin_verification_by_version()$$, '42501', null,
  'anon nie czyta wyników według wersji');
select throws_ok($$select * from private.suspicious_players$$, '42501', null, 'anon nie czyta widoku w private');
reset role;

-- ---- panel admina ----

select set_config('request.jwt.claims', jsonb_build_object('sub', pg_temp.pid('F'), 'role', 'authenticated',
  'app_metadata', jsonb_build_object('role', 'admin'))::text, true);
set local role authenticated;
select results_eq($$select nickname, mismatch_pvp, mismatch_bot, verified, mismatch_percent
    from public.admin_suspicious_players() where player_id in (select id from test_ids)$$,
  $$values ('TestS1'::text, 2, 2, 4, 100), ('TestS2', 1, 0, 5, 20)$$,
  'admin widzi nick i liczniki, od największej liczby mismatch');
select results_eq($$select nickname from public.admin_suspicious_players(30) where player_id in (select id from test_ids)$$,
  $$values ('TestS1'::text), ('TestO'), ('TestS2')$$, 'okno 30 dni dokłada starsze mismatch');
select throws_ok($$select * from public.admin_suspicious_players(14)$$, '22023', 'invalid_window',
  'okno tylko 7 albo 30 dni');
select throws_ok($$select * from public.admin_verification_by_version(null)$$, '22023', 'invalid_window',
  'okno wyników według wersji też 7 albo 30 dni');
select results_eq($$select verified, mismatch, failed, mismatch_players from public.admin_verification_by_version()
    where sim_version = 990432$$,
  $$values (34, 6, 1, 3)$$, 'wyniki według wersji: zweryfikowane, mismatch, failed i konta z mismatch (7 dni)');
select results_eq($$select verified, mismatch, mismatch_players from public.admin_verification_by_version(30)
    where sim_version = 990432$$,
  $$values (37, 9, 4)$$, 'wyniki według wersji w oknie 30 dni');
reset role;

-- ---- usunięcie konta ----

delete from auth.users where id = pg_temp.pid('S1');
select is_empty($$select 1 from private.suspicious_players where player_id = pg_temp.pid('S1')$$,
  'usunięte konto znika z listy');
select results_eq($$select mismatch_pvp from private.suspicious_players where player_id = pg_temp.pid('S2')$$,
  $$values (1)$$, 'inne konta zostają na liście');

select * from finish();
rollback;
