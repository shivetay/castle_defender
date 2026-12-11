-- Testy wizyty wozu kupca z panelu admina, powtarzania i pusha (#1013, ADR 0139,
-- migracja `*_merchant_visit_repeat_push.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: wizytę zapisuje tylko admin przez `set_merchant_visit` (gracz i anon nie), z regułami okna, powtarzania
-- i długości; seria co tydzień/co miesiąc liczy się od pierwszego przyjazdu w czasie polskim (31. → ostatni dzień
-- krótszego miesiąca, bez przesuwania; 12:00 polskie przez zmianę czasu), a po odjeździe przesuwa się sama; bez
-- powtarzania okno zostaje. Push: tylko service_role, urządzenia z włączonym przełącznikiem Wóz kupca (niezależnym
-- od Ataków; zapis starszego klienta bez przełącznika go nie zmienia), raz przy przyjeździe i raz godzinę przed
-- odjazdem; tick bez czekającego pusha nic nie woła; cron co minutę.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(31);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-00000001013f'),  -- admin
  ('00000000-0000-0000-0000-00000001013a'),  -- gracz z wyłączonym Wozem kupca
  ('00000000-0000-0000-0000-00000001013b');  -- gracz z Wozem kupca, bez Ataków

create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-00000001013f", "role": "authenticated",
    "app_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.as_player() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-00000001013a", "role": "authenticated"}', true)
$$;

-- ---- kolejna wizyta serii ----
select is(private.merchant_next('2026-01-31 12:00 Europe/Warsaw', interval '1 day', 'month', '2026-02-15 00:00Z'),
  '2026-02-28 12:00 Europe/Warsaw'::timestamptz, 'co miesiąc: 31. stycznia → ostatni dzień lutego');
select is(private.merchant_next('2026-01-31 12:00 Europe/Warsaw', interval '1 day', 'month', '2026-03-15 00:00Z'),
  '2026-03-31 12:00 Europe/Warsaw'::timestamptz, 'co miesiąc: seria wraca na 31., bez przesuwania');
select is(private.merchant_next('2026-03-21 12:00 Europe/Warsaw', interval '1 day', 'week', '2026-03-30 00:00Z'),
  '2026-04-04 12:00 Europe/Warsaw'::timestamptz, 'co tydzień: 12:00 polskie także po zmianie czasu');
select is(private.merchant_next('2026-03-21 12:00 Europe/Warsaw', interval '1 day', 'week', '2026-03-22 06:00Z'),
  '2026-03-21 12:00 Europe/Warsaw'::timestamptz, 'trwająca wizyta zostaje');
select is(private.merchant_next('2026-03-21 12:00 Europe/Warsaw', interval '1 day', 'week', '2026-01-01 00:00Z'),
  '2026-03-21 12:00 Europe/Warsaw'::timestamptz, 'przed serią: pierwsza wizyta');

-- ---- uprawnienia ----
select pg_temp.as_player();
set local role authenticated;
select throws_ok($$select public.set_merchant_visit(now(), now() + interval '1 day', true, 'none')$$,
  '42501', 'forbidden', 'gracz nie ustawia wizyty');
select throws_ok($$select * from public.merchant_push_due(10)$$, '42501', null, 'gracz nie woła merchant_push_due');
select throws_ok($$select * from private.merchant_pushes$$, '42501', null, 'gracz nie czyta wysyłek pushy');
select throws_ok($$select private.merchant_tick()$$, '42501', null, 'gracz nie woła ticka');
reset role;
set local role anon;
select throws_ok($$select public.set_merchant_visit(now(), now() + interval '1 day', true, 'none')$$,
  '42501', null, 'anon nie ustawia wizyty');
reset role;

-- ---- admin zapisuje wizytę ----
select pg_temp.as_admin();
set local role authenticated;
select lives_ok($$select public.set_merchant_visit(now() - interval '1 hour', now() + interval '1 day', true, 'week')$$,
  'admin zapisuje wizytę');
select throws_ok($$select public.set_merchant_visit(now(), now(), true, 'none')$$,
  'P0001', 'bad_window', 'odjazd po przyjeździe');
select throws_ok($$select public.set_merchant_visit(now(), now() + interval '1 day', true, 'daily')$$,
  'P0001', 'bad_repeat', 'powtarzanie tylko none, week, month');
select throws_ok($$select public.set_merchant_visit(now(), now() + interval '7 days', true, 'week')$$,
  'P0001', 'visit_too_long', 'wizyta co tydzień krótsza niż tydzień');
select throws_ok($$select public.set_merchant_visit(now(), now() + interval '28 days', true, 'month')$$,
  'P0001', 'visit_too_long', 'wizyta co miesiąc krótsza niż 28 dni');
reset role;
select is((select f.metadata ->> 'repeat' from public.feature_flags f where f.key = 'offer.merchant_wagon'), 'week',
  'powtarzanie w metadata flagi');

-- ---- seria przesuwa się sama ----
select pg_temp.as_admin();
set local role authenticated;
select public.set_merchant_visit(now() - interval '21 days', now() - interval '21 days' + interval '2 hours', true, 'week');
reset role;
select private.merchant_tick();
select ok((select f.ends_at >= now() and f.starts_at > now() - interval '7 days' from public.feature_flags f
  where f.key = 'offer.merchant_wagon'), 'seria z przeszłym oknem wskazuje najbliższą wizytę');
select is((select f.ends_at - f.starts_at from public.feature_flags f where f.key = 'offer.merchant_wagon'),
  interval '2 hours', 'długość wizyty bez zmian');

select pg_temp.as_admin();
set local role authenticated;
select public.set_merchant_visit(now() - interval '2 days', now() - interval '1 day', true, 'none');
reset role;
select is((select f.starts_at from public.feature_flags f where f.key = 'offer.merchant_wagon'),
  now() - interval '2 days', 'bez powtarzania okno zostaje');
select is((select f.metadata ->> 'repeat' from public.feature_flags f where f.key = 'offer.merchant_wagon'), null,
  'bez powtarzania metadata bez repeat');

-- cron po odjeździe przesuwa okno o tydzień w czasie polskim
update public.feature_flags set starts_at = now() - interval '3 hours', ends_at = now() - interval '1 minute',
  metadata = jsonb_build_object('repeat', 'week', 'anchor', now() - interval '3 hours')
where key = 'offer.merchant_wagon';
select private.merchant_tick();
select is((select f.starts_at from public.feature_flags f where f.key = 'offer.merchant_wagon'),
  ((now() - interval '3 hours') at time zone 'Europe/Warsaw' + interval '7 days') at time zone 'Europe/Warsaw',
  'tick po odjeździe przesuwa wizytę o tydzień');

-- ---- push ----
set local role service_role;
select public.push_token_register('00000000-0000-0000-0000-00000001013a', 'tokM1013A_aaaaaaaaaaaaaaaaaa', true, false);
select public.push_token_register('00000000-0000-0000-0000-00000001013b', 'tokM1013B_bbbbbbbbbbbbbbbbbb', false, true);
-- nowy token starszego klienta (bez przełącznika wozu): włączony; potem wyłączony i zapis starszego klienta go zostawia
select public.push_token_register('00000000-0000-0000-0000-00000001013a', 'tokM1013C_cccccccccccccccccc', true);
reset role;
select is((select merchant from public.push_tokens where token = 'tokM1013C_cccccccccccccccccc'), true,
  'nowy token bez przełącznika wozu: włączony');
set local role service_role;
select public.push_token_register('00000000-0000-0000-0000-00000001013a', 'tokM1013C_cccccccccccccccccc', true, false);
select public.push_token_register('00000000-0000-0000-0000-00000001013a', 'tokM1013C_cccccccccccccccccc', true);
reset role;
select is((select merchant from public.push_tokens where token = 'tokM1013C_cccccccccccccccccc'), false,
  'zapis starszego klienta nie zmienia przełącznika wozu');

-- odbiorcy ze wszystkich partii (na projekcie w chmurze są też prawdziwe tokeny)
create table public.merchant_push_got_1013 (kind text, token text);
grant select, insert on public.merchant_push_got_1013 to service_role;

-- wizyta trwa od 10 min i potrwa jeszcze 3 h: push przy przyjeździe
update public.feature_flags set enabled = true, starts_at = now() - interval '10 minutes',
  ends_at = now() + interval '3 hours', metadata = '{}'::jsonb
where key = 'offer.merchant_wagon';
set local role service_role;
do $d$
declare
  n integer;
begin
  loop
    insert into public.merchant_push_got_1013 select d.kind, d.token from public.merchant_push_due(500) d;
    get diagnostics n = row_count;
    exit when n = 0;
  end loop;
end;
$d$;
reset role;
select is((select count(*)::integer from public.merchant_push_got_1013
  where kind = 'arrive' and token = 'tokM1013B_bbbbbbbbbbbbbbbbbb'), 1,
  'push przy przyjeździe do urządzenia z Wozem kupca, także bez Ataków');
select is((select count(*)::integer from public.merchant_push_got_1013
  where token in ('tokM1013A_aaaaaaaaaaaaaaaaaa', 'tokM1013C_cccccccccccccccccc')), 0,
  'bez pusha przy wyłączonym Wozie kupca, także z Atakami');
delete from public.merchant_push_got_1013;
set local role service_role;
do $d$
declare
  n integer;
begin
  loop
    insert into public.merchant_push_got_1013 select d.kind, d.token from public.merchant_push_due(500) d;
    get diagnostics n = row_count;
    exit when n = 0;
  end loop;
end;
$d$;
reset role;
select is((select count(*)::integer from public.merchant_push_got_1013 where token like 'tokM1013%'), 0,
  'push przy przyjeździe raz na wizytę');
select is((select p.last_token from private.merchant_pushes p
  where p.kind = 'arrive' and p.visit_start = now() - interval '10 minutes'), null,
  'po wysyłce kursor (token urządzenia) nie zostaje w bazie');

-- przyjazd 2 h temu (za późno na push przy przyjeździe), odjazd za 30 min: push przed odjazdem
update public.feature_flags set starts_at = now() - interval '2 hours', ends_at = now() + interval '30 minutes'
where key = 'offer.merchant_wagon';
set local role service_role;
do $d$
declare
  n integer;
begin
  loop
    insert into public.merchant_push_got_1013 select d.kind, d.token from public.merchant_push_due(500) d;
    get diagnostics n = row_count;
    exit when n = 0;
  end loop;
end;
$d$;
reset role;
select is((select string_agg(kind, ',') from public.merchant_push_got_1013 where token = 'tokM1013B_bbbbbbbbbbbbbbbbbb'),
  'leave', 'push godzinę przed odjazdem, bez spóźnionego pusha przy przyjeździe');

-- wszystko wysłane: tick nic nie woła
select is(private.merchant_tick(), 'idle', 'tick bez czekającego pusha nic nie woła');
select ok((select p.prosecdef = false from pg_proc p where p.oid = 'public.set_merchant_visit(timestamptz, timestamptz, boolean, text)'::regprocedure)
  and (select p.prosecdef = false from pg_proc p where p.oid = 'public.merchant_push_due(integer)'::regprocedure),
  'RPC w public są security invoker');
select is((select count(*)::integer from cron.job where jobname = 'merchant_wagon' and schedule = '* * * * *'), 1,
  'cron co minutę');

select * from finish();
rollback;
