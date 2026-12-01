-- Testy raportów błędów z gry (#500, ADR 0048, migracja `*_client_errors.sql`), uruchamiane przez `supabase test db`.
-- Kryteria: gracz (authenticated) i anon nie czytają, nie zapisują i nie wołają zapisu; serwer zapisuje paczkę
-- tylko dla gracza z tokenu, z epoką z `players`, przycina pola, wycina JWT i e-maile, pomija złe wpisy
-- i odrzuca złą paczkę; limit 100 wierszy na gracza na godzinę ucina nadmiar bez błędu; admin czyta wiersze
-- i grupy, gracz i fałszywy admin (user_metadata) nie; retencja 30 dni i kaskada przy usunięciu konta.
-- Testy biegną też na projekcie w chmurze w transakcji, która się cofa, więc liczymy tylko wiersze graczy testu.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(32);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000500a1'),  -- gracz A
  ('00000000-0000-0000-0000-0000000500b1'),  -- gracz B (limit godzinowy)
  ('00000000-0000-0000-0000-0000000500f1'),  -- admin
  ('00000000-0000-0000-0000-0000000500c1');  -- gracz z user_metadata.role = admin
update public.players set age = 2 where id = '00000000-0000-0000-0000-0000000500a1';

create function pg_temp.as_player() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000500a1", "role": "authenticated"}', true)
$$;
create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000500f1", "role": "authenticated",
    "app_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.as_fake_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000500c1", "role": "authenticated",
    "user_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.rows_of(p uuid) returns integer language sql as $$
  select count(*)::integer from public.client_errors where player_id = p
$$;

-- ---- schemat ----
select ok((select c.relrowsecurity from pg_class c where c.oid = 'public.client_errors'::regclass), 'RLS na client_errors');
select is((select count(*)::int from pg_policies where tablename = 'client_errors' and cmd <> 'SELECT'), 0,
  'tylko polityka SELECT');
select is((select count(*)::int from cron.job where jobname = 'purge_old_client_errors' and schedule = '17 * * * *'), 1,
  'retencja co godzinę w pg_cron');

-- ---- serwer zapisuje paczkę ----
set local role service_role;
select is(public.report_client_errors('00000000-0000-0000-0000-0000000500a1', '0.9.1', 'Android', $$[
  {"kind": "script", "message": "Invalid call. Nonexistent function 'foo'", "stack": "res://scripts/main.gd:10 @ _ready", "count": 3},
  {"kind": "error", "message": "token eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjMifQ.abcdEFGH i mail jan.kowalski@example.com", "stack": ""},
  {"kind": "warning", "message": "ostrzeżeń nie zbieramy"},
  {"kind": "shader", "message": "   "},
  {"kind": "error", "message": "długi", "stack": "x", "count": 99999},
  "nie obiekt"
]$$::jsonb), 3, 'zapisane 3 poprawne wpisy, złe pominięte');
reset role;
select is(pg_temp.rows_of('00000000-0000-0000-0000-0000000500a1'), 3, 'trzy wiersze gracza A');
select is((select age from public.client_errors where player_id = '00000000-0000-0000-0000-0000000500a1' limit 1), 2::smallint,
  'epoka z players, nie z klienta');
select is((select count from public.client_errors where message like 'Invalid call%'), 3, 'licznik z paczki');
select is((select count from public.client_errors where message = 'długi'), 10000, 'licznik obcięty do 10 000');
select is((select message from public.client_errors where kind = 'error' and message like 'token%'),
  'token […] i mail […]', 'JWT i e-mail wycięte');
select is((select platform || ' ' || game_version from public.client_errors
    where player_id = '00000000-0000-0000-0000-0000000500a1' limit 1), 'Android 0.9.1', 'platforma i wersja');

set local role service_role;
select lives_ok($$select public.report_client_errors('00000000-0000-0000-0000-0000000500a1', '0.9.1', 'Android',
  jsonb_build_array(jsonb_build_object('kind', 'error', 'message', repeat('m', 400), 'stack', repeat('s', 2000))))$$,
  'za długie pola przechodzą');
reset role;
select is((select char_length(message) || '/' || char_length(stack) from public.client_errors
    where message like 'mmm%'), '300/1500', 'pola przycięte do 300 i 1500 znaków');

set local role service_role;
select throws_ok($$select public.report_client_errors('00000000-0000-0000-0000-0000000500a1', '0.9.1', 'Android', '[]')$$,
  'P0001', 'bad_errors', 'pusta paczka odrzucona');
select throws_ok($$select public.report_client_errors('00000000-0000-0000-0000-0000000500a1', '0.9.1', 'Android',
  (select jsonb_agg(jsonb_build_object('kind', 'error', 'message', 'x')) from generate_series(1, 21)))$$,
  'P0001', 'bad_errors', 'paczka ponad 20 wpisów odrzucona');
select throws_ok($$select public.report_client_errors('00000000-0000-0000-0000-0000000500a1', '0.9.1', 'Android',
  '{"kind": "error"}')$$, 'P0001', 'bad_errors', 'paczka nie jest listą');
select throws_ok($$select public.report_client_errors('00000000-0000-0000-0000-0000000500a1', '0.9.1; drop', 'Android',
  '[{"kind": "error", "message": "x"}]')$$, 'P0001', 'bad_version', 'zła wersja odrzucona');
select throws_ok($$select public.report_client_errors('00000000-0000-0000-0000-0000000500a1', '0.9.1', '<script>',
  '[{"kind": "error", "message": "x"}]')$$, 'P0001', 'bad_platform', 'zła platforma odrzucona');
select throws_ok($$select public.report_client_errors('00000000-0000-0000-0000-0000000500ee', '0.9.1', 'Android',
  '[{"kind": "error", "message": "x"}]')$$, 'P0001', 'player_not_found', 'gracz bez konta odrzucony');

-- ---- limit 100 wierszy na godzinę ----
select is((select sum(public.report_client_errors('00000000-0000-0000-0000-0000000500b1', '0.9.1', 'Android',
  (select jsonb_agg(jsonb_build_object('kind', 'error', 'message', 'b' || i)) from generate_series(1, 20) i)))::int
  from generate_series(1, 6)), 100, 'sześć paczek po 20: zapisane tylko 100');
reset role;
select is(pg_temp.rows_of('00000000-0000-0000-0000-0000000500b1'), 100, 'gracz B ma 100 wierszy');
update public.client_errors set created_at = now() - interval '61 minutes'
  where player_id = '00000000-0000-0000-0000-0000000500b1';
set local role service_role;
select is(public.report_client_errors('00000000-0000-0000-0000-0000000500b1', '0.9.1', 'Android',
  '[{"kind": "error", "message": "po godzinie"}]'), 1, 'po godzinie limit wraca');
reset role;

-- ---- gracz i anon nic ----
select pg_temp.as_player();
set local role authenticated;
select is((select count(*)::int from public.client_errors), 0, 'gracz nie widzi wierszy, nawet swoich');
select throws_ok($$insert into public.client_errors (player_id, kind, message, game_version, age, platform)
  values ('00000000-0000-0000-0000-0000000500a1', 'error', 'x', '1', 0, 'X')$$, '42501', null, 'gracz nie wstawia');
select throws_ok($$select public.report_client_errors('00000000-0000-0000-0000-0000000500a1', '1', 'X',
  '[{"kind": "error", "message": "x"}]')$$, '42501', null, 'gracz nie woła zapisu');
select throws_ok($$select * from public.admin_client_error_groups(now() - interval '1 day', now())$$,
  '42501', null, 'gracz nie czyta grup');
reset role;

select pg_temp.as_fake_admin();
set local role authenticated;
select is((select count(*)::int from public.client_errors), 0, 'user_metadata nie daje admina');
reset role;

select set_config('request.jwt.claims', '{"role": "anon"}', true);
set local role anon;
select throws_ok($$select id from public.client_errors$$, '42501', null, 'anon nie czyta');
reset role;

-- ---- admin czyta wiersze i grupy ----
select pg_temp.as_admin();
set local role authenticated;
select is((select count(*)::int from public.client_errors where player_id = '00000000-0000-0000-0000-0000000500a1'), 4,
  'admin czyta wiersze gracza');
select is((select events::int || '/' || players::int || '/' || array_to_string(versions, ',')
    from public.admin_client_error_groups(now() - interval '1 day', now() + interval '1 minute', '0.9.1')
    where message like 'Invalid call%'), '3/1/0.9.1', 'grupa: zdarzenia, gracze, wersje');
select throws_ok($$select * from public.admin_client_error_groups(now(), now() - interval '1 day')$$,
  'P0001', 'bad_range', 'odwrócony zakres odrzucony');
reset role;

-- ---- retencja i kaskada ----
update public.client_errors set created_at = now() - interval '31 days'
  where player_id = '00000000-0000-0000-0000-0000000500a1' and message like 'Invalid call%';
select private.purge_old_client_errors();
select is(pg_temp.rows_of('00000000-0000-0000-0000-0000000500a1'), 3, 'po 30 dniach wiersz znika, świeże zostają');
delete from auth.users where id = '00000000-0000-0000-0000-0000000500a1';
select is(pg_temp.rows_of('00000000-0000-0000-0000-0000000500a1'), 0, 'usunięcie konta kasuje raporty');

select * from finish();
rollback;
