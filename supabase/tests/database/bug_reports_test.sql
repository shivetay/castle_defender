-- Testy zgłoszeń błędów od graczy (#452, ADR 0056, migracja `*_bug_reports.sql`), uruchamiane przez `supabase test db`.
-- Kryteria: gracz zapisuje zgłoszenie tylko jako on sam (gracz, nick, epoka, status i czas z serwera), złe pola
-- odpadają, JWT i e-maile są wycięte; limit 3 na godzinę i 10 na dobę; gracz, anon i fałszywy admin (user_metadata)
-- nie czytają i nie zmieniają statusu; admin czyta listę z filtrami i zmienia sam status (kto i kiedy z serwera);
-- retencja 90 dni dla zamkniętych i kaskada przy usunięciu konta.
-- Testy biegną też na projekcie w chmurze w transakcji, która się cofa, więc liczymy tylko wiersze graczy testu.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(42);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000452a1'),  -- gracz A
  ('00000000-0000-0000-0000-0000000452b1'),  -- gracz B (limit dobowy)
  ('00000000-0000-0000-0000-0000000452f1'),  -- admin
  ('00000000-0000-0000-0000-0000000452c1');  -- gracz z user_metadata.role = admin
update public.players set age = 2, nickname = 'Mieszko' where id = '00000000-0000-0000-0000-0000000452a1';

create function pg_temp.as_player(p uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000452f1", "role": "authenticated",
    "app_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.as_fake_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000452c1", "role": "authenticated",
    "user_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.rows_of(p uuid) returns integer language sql as $$
  select count(*)::integer from public.bug_reports where player_id = p
$$;
create function pg_temp.submit(p_description text) returns boolean language sql as $$
  select public.submit_bug_report(p_description, 'battle', '0.9.1', 'Android', 'pl', 'battle')
$$;

-- ---- schemat ----
select ok((select c.relrowsecurity from pg_class c where c.oid = 'public.bug_reports'::regclass), 'RLS na bug_reports');
select is((select count(*)::int from pg_policies where tablename = 'bug_reports' and cmd = 'DELETE'), 0,
  'bez polityki DELETE');
select is((select count(*)::int from cron.job where jobname = 'purge_closed_bug_reports' and schedule = '29 4 * * *'), 1,
  'retencja raz na dobę w pg_cron');
select ok(not has_function_privilege('anon', 'public.submit_bug_report(text, text, text, text, text, text)', 'execute'),
  'anon nie woła zapisu');

-- ---- gracz zapisuje zgłoszenie ----
select pg_temp.as_player('00000000-0000-0000-0000-0000000452a1');
set local role authenticated;
select ok(public.submit_bug_report('  Zamek znika po bitwie z botem  ', 'battle', '0.9.1', 'Android', 'pl', 'battle'),
  'zgłoszenie zapisane');
reset role;
select is(pg_temp.rows_of('00000000-0000-0000-0000-0000000452a1'), 1, 'jeden wiersz gracza A');
select is((select nickname || '/' || age || '/' || status || '/' || description from public.bug_reports
    where player_id = '00000000-0000-0000-0000-0000000452a1'),
  'Mieszko/2/new/Zamek znika po bitwie z botem', 'nick, epoka i status z serwera, opis bez spacji na brzegach');
select is((select category || ' ' || game_version || ' ' || platform || ' ' || language || ' ' || mode
    from public.bug_reports where player_id = '00000000-0000-0000-0000-0000000452a1'),
  'battle 0.9.1 Android pl battle', 'kategoria i kontekst');

select pg_temp.as_player('00000000-0000-0000-0000-0000000452a1');
set local role authenticated;
select ok(pg_temp.submit('mail jan.kowalski@example.com i token eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjMifQ.abcdEFGH'),
  'zgłoszenie z e-mailem przechodzi');
reset role;
select is((select description from public.bug_reports where description like 'mail%'),
  'mail […] i token […]', 'JWT i e-mail wycięte');

-- ---- złe pola ----
select pg_temp.as_player('00000000-0000-0000-0000-0000000452a1');
set local role authenticated;
select throws_ok($$select pg_temp.submit('krótki')$$, 'P0001', 'bad_description', 'opis krótszy niż 10 znaków');
select throws_ok($$select pg_temp.submit(repeat('x', 501))$$, 'P0001', 'bad_description', 'opis dłuższy niż 500');
select throws_ok($$select pg_temp.submit(null)$$, 'P0001', 'bad_description', 'brak opisu');
select throws_ok($$select public.submit_bug_report('Opis błędu w grze', 'cheat', '0.9.1', 'Android', 'pl', 'menu')$$,
  'P0001', 'bad_category', 'zła kategoria');
select throws_ok($$select public.submit_bug_report('Opis błędu w grze', 'ui', '0.9.1; drop', 'Android', 'pl', 'menu')$$,
  'P0001', 'bad_context', 'zła wersja');
select throws_ok($$select public.submit_bug_report('Opis błędu w grze', 'ui', '0.9.1', 'Android', 'de', 'menu')$$,
  'P0001', 'bad_context', 'zły język');
select throws_ok($$select public.submit_bug_report('Opis błędu w grze', 'ui', '0.9.1', 'Android', 'pl', 'admin')$$,
  'P0001', 'bad_context', 'zły tryb');

-- ---- bezpośredni zapis nie podszywa się pod innego gracza ani status ----
insert into public.bug_reports (category, description, game_version, platform, language, mode)
  values ('ui', 'Wpis prosto do tabeli', '0.9.1', 'Android', 'pl', 'menu');
select throws_ok($$insert into public.bug_reports (player_id, description, game_version, platform, language, mode)
  values ('00000000-0000-0000-0000-0000000452b1', 'Cudzy wpis w grze', '1', 'X', 'pl', 'menu')$$,
  '42501', null, 'gracz nie ustawia player_id');
select throws_ok($$insert into public.bug_reports (description, game_version, platform, language, mode)
  values ('krótko', '1', 'X', 'pl', 'menu')$$, 'P0001', 'bad_description', 'zapis prosto do tabeli też wymaga 10 znaków');
select throws_ok($$insert into public.bug_reports (status, description, game_version, platform, language, mode)
  values ('resolved', 'Od razu rozwiązane', '1', 'X', 'pl', 'menu')$$, '42501', null, 'gracz nie ustawia statusu');
reset role;
select is((select player_id::text || '/' || status from public.bug_reports where description = 'Wpis prosto do tabeli'),
  '00000000-0000-0000-0000-0000000452a1/new', 'zapis prosto do tabeli też idzie jako gracz z tokenu');

-- ---- limit 3 na godzinę i 10 na dobę ----
select pg_temp.as_player('00000000-0000-0000-0000-0000000452a1');
set local role authenticated;
select throws_ok($$select pg_temp.submit('Czwarte zgłoszenie w godzinę')$$, 'P0001', 'rate_limited',
  'czwarte w godzinę odrzucone');
reset role;
select is(pg_temp.rows_of('00000000-0000-0000-0000-0000000452a1'), 3, 'gracz A ma 3 zgłoszenia');

select pg_temp.as_player('00000000-0000-0000-0000-0000000452b1');
set local role authenticated;
select pg_temp.submit('Zgłoszenie numer ' || i) from generate_series(1, 3) i;
reset role;
update public.bug_reports set created_at = now() - interval '2 hours'
  where player_id = '00000000-0000-0000-0000-0000000452b1';
select pg_temp.as_player('00000000-0000-0000-0000-0000000452b1');
set local role authenticated;
select pg_temp.submit('Zgłoszenie po godzinie ' || i) from generate_series(1, 3) i;
reset role;
update public.bug_reports set created_at = now() - interval '3 hours'
  where player_id = '00000000-0000-0000-0000-0000000452b1' and created_at > now() - interval '1 hour';
select pg_temp.as_player('00000000-0000-0000-0000-0000000452b1');
set local role authenticated;
select pg_temp.submit('Zgłoszenie trzecie okno ' || i) from generate_series(1, 3) i;
reset role;
update public.bug_reports set created_at = now() - interval '4 hours'
  where player_id = '00000000-0000-0000-0000-0000000452b1' and created_at > now() - interval '1 hour';
select pg_temp.as_player('00000000-0000-0000-0000-0000000452b1');
set local role authenticated;
select ok(pg_temp.submit('Dziesiąte zgłoszenie w dobę'), 'dziesiąte w dobę przechodzi');
reset role;
update public.bug_reports set created_at = now() - interval '5 hours'
  where player_id = '00000000-0000-0000-0000-0000000452b1' and created_at > now() - interval '1 hour';
select pg_temp.as_player('00000000-0000-0000-0000-0000000452b1');
set local role authenticated;
select throws_ok($$select pg_temp.submit('Jedenaste zgłoszenie w dobę')$$, 'P0001', 'rate_limited',
  'jedenaste w dobę odrzucone');
reset role;
select is(pg_temp.rows_of('00000000-0000-0000-0000-0000000452b1'), 10, 'gracz B ma 10 zgłoszeń');

-- ---- gracz, fałszywy admin i anon nie czytają i nie zmieniają ----
select pg_temp.as_player('00000000-0000-0000-0000-0000000452a1');
set local role authenticated;
select is((select count(*)::int from public.bug_reports), 0, 'gracz nie widzi zgłoszeń, nawet swoich');
select throws_ok($$select * from public.admin_bug_reports()$$, '42501', null, 'gracz nie czyta listy');
select throws_ok($$select public.admin_set_bug_report_status(1, 'resolved')$$, '42501', null, 'gracz nie zmienia statusu');
update public.bug_reports set status = 'resolved';
reset role;
select is((select count(*)::int from public.bug_reports
    where player_id = '00000000-0000-0000-0000-0000000452a1' and status = 'new'), 3, 'UPDATE gracza nic nie zmienia');

select pg_temp.as_fake_admin();
set local role authenticated;
select is((select count(*)::int from public.bug_reports), 0, 'user_metadata nie daje admina');
reset role;

select set_config('request.jwt.claims', '{"role": "anon"}', true);
set local role anon;
select throws_ok($$select id from public.bug_reports$$, '42501', null, 'anon nie czyta');
reset role;

-- ---- admin czyta i zmienia status ----
select pg_temp.as_admin();
set local role authenticated;
select is((select count(*)::int from public.admin_bug_reports()
    where player_id = '00000000-0000-0000-0000-0000000452a1'), 3, 'admin czyta zgłoszenia gracza');
select is((select count(*)::int from public.admin_bug_reports(null, 'ui')
    where player_id = '00000000-0000-0000-0000-0000000452a1'), 1, 'filtr po kategorii');
select ok(public.admin_set_bug_report_status(
    (select id from public.bug_reports where description = 'Wpis prosto do tabeli'), 'resolved'), 'status zmieniony');
select ok(not public.admin_set_bug_report_status(-1, 'resolved'), 'brak zgłoszenia: false');
select throws_ok($$select public.admin_set_bug_report_status(1, 'deleted')$$, 'P0001', 'bad_status', 'zły status');
select throws_ok($$update public.bug_reports set description = 'zmienione'$$, '42501', null, 'admin nie zmienia opisu');
select is((select count(*)::int from public.admin_bug_reports('resolved')
    where player_id = '00000000-0000-0000-0000-0000000452a1'), 1, 'filtr po statusie');
reset role;
select is((select status_by::text || '/' || (status_changed_at is not null)::text from public.bug_reports
    where description = 'Wpis prosto do tabeli'), '00000000-0000-0000-0000-0000000452f1/true', 'kto i kiedy z serwera');

-- ---- retencja i kaskada ----
update public.bug_reports set status_changed_at = now() - interval '91 days'
  where description = 'Wpis prosto do tabeli';
update public.bug_reports set status = 'accepted', status_changed_at = now() - interval '200 days'
  where player_id = '00000000-0000-0000-0000-0000000452a1' and description like 'mail%';
select private.purge_closed_bug_reports();
select is(pg_temp.rows_of('00000000-0000-0000-0000-0000000452a1'), 2,
  'zamknięte po 90 dniach znika, otwarte i przyjęte zostają');
-- usunięcie konta robi serwer, nie gracz: bez tokenu (inaczej na projekcie łapie je wymuszenie wersji klienta)
select set_config('request.jwt.claims', '', true);
delete from auth.users where id = '00000000-0000-0000-0000-0000000452a1';
select is(pg_temp.rows_of('00000000-0000-0000-0000-0000000452a1'), 0, 'usunięcie konta kasuje zgłoszenia');

select * from finish();
rollback;
