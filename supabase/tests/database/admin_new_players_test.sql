-- Testy nowych graczy w panelu admina, uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: lista ma tylko konta założone w ostatnich 24 h, od najnowszego, także bez zamku; strony po 50 i liczba
-- wszystkich; gracz i anon nie czytają nic; usunięte konto znika. Testy biegną też na projekcie w chmurze w transakcji,
-- która się cofa, więc liczbę porównujemy ze stanem sprzed wstawienia.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(14);

create function pg_temp.login(p_claims jsonb) returns void language sql as $$
  select set_config('request.jwt.claims', p_claims::text, true)
$$;

-- N: konto sprzed godziny z zamkiem; G: gość bez zamku i sesji sprzed 23 h; O: konto sprzed 25 h, aktywne teraz;
-- F: admin, konto sprzed 10 dni.
create temp table test_ids (tag text primary key, id uuid not null, ago interval not null) on commit drop;
insert into test_ids values
  ('N', '00000000-0000-0000-0000-0000000ad0a1', '1 hour'), ('G', '00000000-0000-0000-0000-0000000ad0a2', '23 hours'),
  ('O', '00000000-0000-0000-0000-0000000ad0a3', '25 hours'), ('F', '00000000-0000-0000-0000-0000000ad0f1', '10 days');
grant select on test_ids to authenticated;
create function pg_temp.pid(p_tag text) returns uuid language sql as $$
  select id from test_ids where tag = p_tag
$$;
create function pg_temp.admin() returns void language sql as $$
  select pg_temp.login(jsonb_build_object('sub', pg_temp.pid('F'), 'role', 'authenticated',
    'app_metadata', jsonb_build_object('role', 'admin')))
$$;

create temp table before on commit drop as
  select count(*)::integer as n from public.players where created_at > now() - interval '24 hours';
grant select on before to authenticated;

insert into auth.users (id) select id from test_ids;
-- Zamki bez sprawdzeń serwera (mają własne testy): wyzwalacze wyłączone na czas wstawienia.
set local session_replication_role = replica;
update public.players p set nickname = 'Test' || t.tag, attack_rating = 1100, defense_rating = 900,
  created_at = now() - t.ago from test_ids t where p.id = t.id;
insert into public.castles (player_id, map_seed, save_version, updated_at) values
  (pg_temp.pid('N'), 1, 1, now() - interval '5 minutes'), (pg_temp.pid('O'), 1, 1, now());
set local session_replication_role = origin;

-- ---- uprawnienia ----

select pg_temp.login(jsonb_build_object('sub', pg_temp.pid('N'), 'role', 'authenticated',
  'user_metadata', jsonb_build_object('role', 'admin')));
set local role authenticated;
select throws_ok($$select * from public.admin_new_players()$$, '42501', 'forbidden',
  'gracz nie czyta listy, także z rolą admin w user_metadata');
reset role;

select pg_temp.login('{"role": "anon"}');
set local role anon;
select throws_ok($$select * from public.admin_new_players()$$, '42501', null, 'anon nie czyta listy');
reset role;

-- ---- panel admina ----

select pg_temp.admin();
set local role authenticated;
select results_eq($$select nickname from public.admin_new_players() where player_id in (select id from test_ids)$$,
  $$values ('TestN'::text), ('TestG')$$, 'tylko konta z 24 h, od najnowszego, także bez zamku');
select results_eq($$select has_castle, last_active_at, created_at, attack_rating, defense_rating
    from public.admin_new_players() where player_id = '00000000-0000-0000-0000-0000000ad0a1'$$,
  $$values (true, now() - interval '5 minutes', now() - interval '1 hour', 1100, 900)$$, 'gracz z zamkiem');
select results_eq($$select has_castle, last_active_at from public.admin_new_players()
    where player_id = '00000000-0000-0000-0000-0000000ad0a2'$$,
  $$values (false, null::timestamptz)$$, 'gość bez zamku i sesji ma pustą aktywność');
select is((select distinct p.total from public.admin_new_players() p), (select n + 2 from before),
  'liczba wszystkich nowych kont');
select throws_ok($$select * from public.admin_new_players(0)$$, '22023', 'invalid_page', 'strona 0 odrzucona');
select throws_ok($$select * from public.admin_new_players(null)$$, '22023', 'invalid_page', 'strona null odrzucona');
select throws_ok($$select * from public.admin_new_players(10001)$$, '22023', 'invalid_page',
  'strona ponad limit odrzucona');
reset role;

-- ---- strony po 50 ----

create temp table many on commit drop as
  select ('00000000-0000-0000-0002-' || lpad(g::text, 12, '0'))::uuid as id, g from generate_series(1, 60) g;
insert into auth.users (id) select id from many;
-- „z przyszłości”, żeby stały przed każdym prawdziwym graczem
update public.players p set created_at = now() + make_interval(mins => 100 - m.g) from many m where p.id = m.id;
grant select on many to authenticated;
set local role authenticated;
select is((select count(*)::integer from public.admin_new_players(1)), 50, 'strona ma 50 graczy');
select results_eq($$select player_id from public.admin_new_players(2) limit 10$$,
  $$select id from many where g > 50 order by g$$, 'druga strona zaczyna się od 51. gracza');
select is((select distinct p.total from public.admin_new_players(2) p), (select n + 62 from before),
  'liczba na drugiej stronie obejmuje wszystkie konta');
reset role;

-- ---- usunięcie konta ----

delete from auth.users where id = pg_temp.pid('N');
set local role authenticated;
select is_empty($$select 1 from public.admin_new_players(2) where player_id = '00000000-0000-0000-0000-0000000ad0a1'$$,
  'usunięte konto znika');
select is((select distinct p.total from public.admin_new_players(1) p), (select n + 61 from before),
  'inne konta zostają');
reset role;

select * from finish();
rollback;
