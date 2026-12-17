-- Testy aktywnych graczy w panelu admina, uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: aktywność to nowszy z czasów zapisu zamku i odświeżenia sesji; liczniki i lista obejmują tylko graczy
-- z zamkiem, konta bez zamku liczą się osobno; lista ma okno 1/7/30 dni i strony po 50; gracz i anon nie czytają nic;
-- usunięte konto znika. Testy biegną też na projekcie w chmurze w transakcji, która się cofa, więc liczniki
-- porównujemy ze stanem sprzed wstawienia.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(19);

create function pg_temp.login(p_claims jsonb) returns void language sql as $$
  select set_config('request.jwt.claims', p_claims::text, true)
$$;

-- N: zapis zamku 5 min temu; S: stary zapis, sesja odświeżona 2 h temu; W: 3 dni; M: 20 dni; O: 40 dni;
-- G: gość bez zamku z sesją sprzed godziny; F: admin bez zamku i bez sesji.
create temp table test_ids (tag text primary key, id uuid not null) on commit drop;
insert into test_ids values
  ('N', '00000000-0000-0000-0000-0000000ac0a1'), ('S', '00000000-0000-0000-0000-0000000ac0a2'),
  ('W', '00000000-0000-0000-0000-0000000ac0a3'), ('M', '00000000-0000-0000-0000-0000000ac0a4'),
  ('O', '00000000-0000-0000-0000-0000000ac0a5'), ('G', '00000000-0000-0000-0000-0000000ac0a6'),
  ('F', '00000000-0000-0000-0000-0000000ac0f1');
grant select on test_ids to authenticated;
create function pg_temp.pid(p_tag text) returns uuid language sql as $$
  select id from test_ids where tag = p_tag
$$;
create function pg_temp.admin() returns void language sql as $$
  select pg_temp.login(jsonb_build_object('sub', pg_temp.pid('F'), 'role', 'authenticated',
    'app_metadata', jsonb_build_object('role', 'admin')))
$$;

select pg_temp.admin();
create temp table before on commit drop as select * from public.admin_active_players_summary();
grant select on before to authenticated;

insert into auth.users (id) select id from test_ids;
update public.players p set nickname = 'Test' || t.tag, attack_rating = 1100, defense_rating = 900
  from test_ids t where p.id = t.id;

-- Zamki bez sprawdzeń serwera (mają własne testy): wyzwalacze wyłączone na czas wstawienia.
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, updated_at)
select pg_temp.pid(v.tag), 1, 1, now() - v.ago
from (values ('N', interval '5 minutes'), ('S', interval '10 days'), ('W', interval '3 days'),
  ('M', interval '20 days'), ('O', interval '40 days')) v(tag, ago);
set local session_replication_role = origin;
insert into auth.sessions (id, user_id, created_at, updated_at, refreshed_at) values
  (gen_random_uuid(), pg_temp.pid('S'), now() - interval '12 days', now() - interval '12 days',
    (now() - interval '2 hours') at time zone 'UTC'),
  (gen_random_uuid(), pg_temp.pid('S'), now() - interval '15 days', now() - interval '15 days', null),
  (gen_random_uuid(), pg_temp.pid('G'), now() - interval '1 hour', now() - interval '1 hour', null);

-- ---- uprawnienia ----

select pg_temp.login(jsonb_build_object('sub', pg_temp.pid('N'), 'role', 'authenticated',
  'user_metadata', jsonb_build_object('role', 'admin')));
set local role authenticated;
select throws_ok($$select * from public.admin_active_players()$$, '42501', 'forbidden',
  'gracz nie czyta listy, także z rolą admin w user_metadata');
select throws_ok($$select * from public.admin_active_players_summary()$$, '42501', 'forbidden',
  'gracz nie czyta liczników');
select throws_ok($$select * from private.player_last_active()$$, '42501', null, 'gracz nie woła funkcji w private');
reset role;

select pg_temp.login('{"role": "anon"}');
set local role anon;
select throws_ok($$select * from public.admin_active_players()$$, '42501', null, 'anon nie czyta listy');
select throws_ok($$select * from public.admin_active_players_summary()$$, '42501', null, 'anon nie czyta liczników');
reset role;

-- ---- panel admina ----

select pg_temp.admin();
set local role authenticated;
select results_eq($$select s.active_now - b.active_now, s.active_day - b.active_day, s.active_week - b.active_week,
    s.active_month - b.active_month, s.no_castle_month - b.no_castle_month
    from public.admin_active_players_summary() s, before b$$,
  $$values (1, 2, 3, 4, 1)$$, 'liczniki: teraz, 24 h, 7 dni, 30 dni i konta bez zamku osobno');
select results_eq($$select nickname from public.admin_active_players() where player_id in (select id from test_ids)$$,
  $$values ('TestN'::text), ('TestS')$$, 'domyślnie 24 h: świeży zapis i świeża sesja, bez gościa');
select results_eq($$select nickname from public.admin_active_players(7) where player_id in (select id from test_ids)$$,
  $$values ('TestN'::text), ('TestS'), ('TestW')$$, 'okno 7 dni, od ostatnio aktywnego');
select results_eq($$select nickname from public.admin_active_players(30) where player_id in (select id from test_ids)$$,
  $$values ('TestN'::text), ('TestS'), ('TestW'), ('TestM')$$, 'okno 30 dni bez gracza sprzed 40 dni');
select results_eq($$select last_active_at, attack_rating, defense_rating from public.admin_active_players()
    where player_id = '00000000-0000-0000-0000-0000000ac0a2'$$,
  $$values (now() - interval '2 hours', 1100, 900)$$, 'wygrywa nowsza z dwóch sesji i zapisu zamku');
select throws_ok($$select * from public.admin_active_players(14)$$, '22023', 'invalid_window', 'okno 14 dni odrzucone');
select throws_ok($$select * from public.admin_active_players(null)$$, '22023', 'invalid_window', 'okno null odrzucone');
select throws_ok($$select * from public.admin_active_players(1, 0)$$, '22023', 'invalid_page', 'strona 0 odrzucona');
select throws_ok($$select * from public.admin_active_players(1, null)$$, '22023', 'invalid_page', 'strona null odrzucona');
select throws_ok($$select * from public.admin_active_players(1, 10001)$$, '22023', 'invalid_page',
  'strona ponad limit odrzucona');
reset role;

-- ---- strony po 50 ----

create temp table many on commit drop as
  select ('00000000-0000-0000-0001-' || lpad(g::text, 12, '0'))::uuid as id, g from generate_series(1, 60) g;
insert into auth.users (id) select id from many;
set local session_replication_role = replica;
-- „z przyszłości”, żeby stały przed każdym prawdziwym graczem
insert into public.castles (player_id, map_seed, save_version, updated_at)
  select id, 1, 1, now() + make_interval(mins => 100 - g) from many;
set local session_replication_role = origin;
grant select on many to authenticated;
set local role authenticated;
select is((select count(*)::integer from public.admin_active_players(1, 1)), 50, 'strona ma 50 graczy');
select results_eq($$select player_id from public.admin_active_players(1, 2) limit 10$$,
  $$select id from many where g > 50 order by g$$, 'druga strona zaczyna się od 51. gracza');
reset role;

-- ---- usunięcie konta ----

delete from auth.users where id = pg_temp.pid('N');
select is_empty($$select 1 from private.player_last_active() where player_id = '00000000-0000-0000-0000-0000000ac0a1'$$,
  'usunięte konto znika');
select isnt_empty($$select 1 from private.player_last_active() where player_id = '00000000-0000-0000-0000-0000000ac0a2'$$,
  'inne konta zostają');

select * from finish();
rollback;
