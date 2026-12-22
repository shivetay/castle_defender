-- Testy użycia jednostek w panelu admina, uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: posiadacze i stan z zamków w oknie, ataki, wysłane i wygrane na rodzaj; zły wiersz zapisu nie przerywa
-- raportu; gracz i anon nie czytają nic. Testy biegną też na projekcie w chmurze w transakcji, która się cofa,
-- więc liczby porównujemy ze stanem sprzed wstawienia.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(12);

create function pg_temp.login(p_claims jsonb) returns void language sql as $$
  select set_config('request.jwt.claims', p_claims::text, true)
$$;

-- A i B: zamki z teraz; O: zamek sprzed 40 dni; Z: zamek bez armii; F: admin bez zamku.
create temp table test_ids (tag text primary key, id uuid not null) on commit drop;
insert into test_ids values
  ('A', '00000000-0000-0000-0000-0000000ad1a1'), ('B', '00000000-0000-0000-0000-0000000ad1a2'),
  ('O', '00000000-0000-0000-0000-0000000ad1a3'), ('Z', '00000000-0000-0000-0000-0000000ad1a4'),
  ('F', '00000000-0000-0000-0000-0000000ad1f1');
create function pg_temp.pid(p_tag text) returns uuid language sql as $$
  select id from test_ids where tag = p_tag
$$;
grant select on test_ids to authenticated;
create function pg_temp.admin() returns void language sql as $$
  select pg_temp.login(jsonb_build_object('sub', pg_temp.pid('F'), 'role', 'authenticated',
    'app_metadata', jsonb_build_object('role', 'admin')))
$$;

select pg_temp.admin();
create temp table before on commit drop as
  select d.days, r.* from (values (30), (90)) d(days) cross join lateral public.admin_unit_usage(d.days) r;

insert into auth.users (id) select id from test_ids;
-- Zamki i ataki bez sprawdzeń serwera (mają własne testy): wyzwalacze wyłączone na czas wstawienia.
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data, updated_at) values
  -- dwa oddziały Kmieci, Topornik i złe wiersze: nie tablica, za krótki, ujemny, tekst, nieznany rodzaj
  (pg_temp.pid('A'), 1, 1, '{"recruitment": {"squads": [[1, 13, 10], [2, 13, 4], [3, 0, 5], 7, [4, 13], [5, 13, -3],
    [6, 13, "9"], [7, 9999, 5]]}}', now()),
  (pg_temp.pid('B'), 1, 1, '{"recruitment": {"squads": [[1, 13, 2]]}}', now()),
  (pg_temp.pid('O'), 1, 1, '{"recruitment": {"squads": [[1, 13, 10]]}}', now() - interval '40 days'),
  (pg_temp.pid('Z'), 1, 1, '{"recruitment": {"squads": {}}}', now());
insert into public.attacks (attacker_id, defender_id, bot_idx, map_seed, battle_seed, status, result, started_at,
  finished_at, attacker_army)
select pg_temp.pid(a.tag), case when a.pvp then pg_temp.pid('Z') end,
  case when a.pvp then null else (select min(b.idx) from public.bot_castles b) end, 1, 1,
  case when a.won is null then 'abandoned' else 'finished' end,
  case when a.won is not null then jsonb_build_object('won', a.won, 'percent', 60,
    'stars', '[true, true, true]'::jsonb) end,
  now() - a.ago, case when a.won is not null then now() - a.ago end, a.army
from (values
  ('A', false, true, interval '1 hour', '[[13, 4], [13, 3], [0, 5]]'::jsonb),
  ('A', false, false, interval '2 hours', '[[13, 6]]'),
  ('B', true, null, interval '3 hours', '[[13, 1]]'),
  ('B', false, true, interval '40 days', '[[13, 9]]')
) a(tag, pvp, won, ago, army);
set local session_replication_role = origin;

-- Przyrost względem stanu sprzed wstawienia.
create function pg_temp.added(p_days integer, p_unit integer) returns integer[] language sql as $$
  select array[r.owners - b.owners, r.owned - b.owned, r.attacks - b.attacks, r.attackers - b.attackers,
    r.sent - b.sent, r.finished - b.finished, r.wins - b.wins]
  from public.admin_unit_usage(p_days) r join before b on b.days = p_days and b.unit = r.unit
  where r.unit = p_unit
$$;
grant select on before to authenticated;

-- ---- uprawnienia ----

select pg_temp.login(jsonb_build_object('sub', pg_temp.pid('A'), 'role', 'authenticated',
  'user_metadata', jsonb_build_object('role', 'admin')));
set local role authenticated;
select throws_ok($$select * from public.admin_unit_usage()$$, '42501', 'forbidden',
  'gracz nie czyta raportu, także z rolą admin w user_metadata');
reset role;

select pg_temp.login('{"role": "anon"}');
set local role anon;
select throws_ok($$select * from public.admin_unit_usage()$$, '42501', null, 'anon nie czyta raportu');
reset role;

-- ---- panel admina ----

select pg_temp.admin();
set local role authenticated;
select is(pg_temp.added(30, 13), array[2, 16, 3, 2, 14, 2, 1],
  'Kmieć: 2 posiadaczy, 16 sztuk, 3 ataki 2 graczy, 14 wysłanych, 2 zakończone, 1 wygrany');
select is(pg_temp.added(30, 0), array[1, 5, 1, 1, 5, 1, 1], 'Topornik: jeden posiadacz i jeden wygrany atak');
select is(pg_temp.added(30, 1), array[0, 0, 0, 0, 0, 0, 0], 'nieużyta jednostka się nie zmienia');
select is(pg_temp.added(90, 13), array[3, 26, 4, 2, 23, 3, 2], 'okno 90 dni obejmuje zamek i atak sprzed 40 dni');
select is((select distinct r.castles from public.admin_unit_usage(30) r),
  (select distinct b.castles + 3 from before b where b.days = 30), 'zamki w oknie, także bez armii');
select is((select distinct r.total_attacks from public.admin_unit_usage(30) r),
  (select distinct b.total_attacks + 3 from before b where b.days = 30), 'wszystkie ataki w oknie');
select throws_ok($$select * from public.admin_unit_usage(1)$$, '22023', 'invalid_days', 'inne okno odrzucone');
select throws_ok($$select * from public.admin_unit_usage(null)$$, '22023', 'invalid_days', 'okno null odrzucone');
reset role;

select results_eq($$select unit from public.admin_unit_usage(7)$$,
  $$select generate_series(0, private.unit_count() - 1)$$, 'wiersz na każdy rodzaj, po kolei');

-- ---- usunięcie konta ----

delete from auth.users where id = pg_temp.pid('B');
select is(pg_temp.added(30, 13), array[1, 14, 2, 1, 13, 2, 1], 'usunięte konto znika z sum');

select * from finish();
rollback;
