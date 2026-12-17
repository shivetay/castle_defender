-- Język pushy (ADR 0169), pgTAP.
-- Kryteria: język zapisuje tylko serwer i tylko pl albo en; nowy token bez języka to pl, zapis starszego klienta go nie
-- zmienia; push o ataku (claim i sweep) i o wozie kupca dostaje język urządzenia; klient nie czyta i nie zmienia języka.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(20);

-- A atakuje B. Ranking w paśmie 69 100, bo testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000169a1'), ('00000000-0000-0000-0000-0000000169b1');
update public.players set attack_rating = 69100, defense_rating = 69100, age = 0
where id in ('00000000-0000-0000-0000-0000000169a1', '00000000-0000-0000-0000-0000000169b1');

-- ---- zapis ----
set local role service_role;
select public.push_token_register('00000000-0000-0000-0000-0000000169b1', 'tok169PL_aaaaaaaaaaaaaaaaaa', true, true);
select is((select lang from public.push_tokens where token = 'tok169PL_aaaaaaaaaaaaaaaaaa'), 'pl', 'bez języka: polski');
select public.push_token_register('00000000-0000-0000-0000-0000000169b1', 'tok169EN_bbbbbbbbbbbbbbbbbb', true, true, 'en');
select is((select lang from public.push_tokens where token = 'tok169EN_bbbbbbbbbbbbbbbbbb'), 'en', 'język z telefonu');
select public.push_token_register('00000000-0000-0000-0000-0000000169b1', 'tok169EN_bbbbbbbbbbbbbbbbbb', true, true);
select is((select lang from public.push_tokens where token = 'tok169EN_bbbbbbbbbbbbbbbbbb'), 'en',
  'zapis starszego klienta nie zmienia języka');
select public.push_token_register('00000000-0000-0000-0000-0000000169b1', 'tok169EN_bbbbbbbbbbbbbbbbbb', true, true, 'pl');
select is((select lang from public.push_tokens where token = 'tok169EN_bbbbbbbbbbbbbbbbbb'), 'pl', 'gracz zmienia język');
select public.push_token_register('00000000-0000-0000-0000-0000000169b1', 'tok169EN_bbbbbbbbbbbbbbbbbb', true, true, 'en');
select throws_ok($$select public.push_token_register('00000000-0000-0000-0000-0000000169b1',
  'tok169EN_bbbbbbbbbbbbbbbbbb', true, true, 'de')$$, 'P0001', 'bad_lang', 'nieznany język odrzucony');
select throws_ok($$update public.push_tokens set lang = 'xx' where token = 'tok169EN_bbbbbbbbbbbbbbbbbb'$$,
  '23514', null, 'tabela przyjmuje tylko pl i en');

-- ---- push o ataku ----
reset role;
update public.attacks set push_sent_at = now() where push_sent_at is null and outcome_applied_at is not null;
insert into public.attacks (id, attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot,
  status, result, loot, finished_at, outcome_applied_at, launched_at)
values
  ('00000000-0000-0000-0000-00000169aa01', '00000000-0000-0000-0000-0000000169a1', '00000000-0000-0000-0000-0000000169b1',
    1, 1, '{}', '{}', 'finished', '{"won": false, "percent": 35, "stars": [false, false, false]}',
    array[0, 0, 0, 0], now(), now(), now()),
  ('00000000-0000-0000-0000-00000169aa02', '00000000-0000-0000-0000-0000000169a1', '00000000-0000-0000-0000-0000000169b1',
    1, 2, '{}', '{}', 'finished', '{"won": true, "percent": 80, "stars": [true, true, true]}',
    array[0, 0, 0, 0], now(), now(), now());
set local role service_role;
select results_eq($$select token, lang from public.attack_push_claim('00000000-0000-0000-0000-0000000169a1',
  '00000000-0000-0000-0000-00000169aa01') order by token$$,
  $$values ('tok169EN_bbbbbbbbbbbbbbbbbb', 'en'), ('tok169PL_aaaaaaaaaaaaaaaaaa', 'pl')$$, 'claim: język każdego urządzenia');
select results_eq($$select token, lang, won, percent from public.attack_push_due(100)
  where attack_id = '00000000-0000-0000-0000-00000169aa02' order by token$$,
  $$values ('tok169EN_bbbbbbbbbbbbbbbbbb', 'en', true, 80), ('tok169PL_aaaaaaaaaaaaaaaaaa', 'pl', true, 80)$$,
  'sweep: język każdego urządzenia');
select is((select count(*)::integer from public.attack_push_due(100)), 0, 'sweep drugi raz: nic');
reset role;

-- ---- push o wozie kupca ----
create table public.merchant_push_got_169 (token text, lang text);
grant select, insert on public.merchant_push_got_169 to service_role;
update public.feature_flags set enabled = true, starts_at = now() - interval '10 minutes',
  ends_at = now() + interval '3 hours', metadata = '{}'::jsonb
where key = 'offer.merchant_wagon';
set local role service_role;
do $d$
declare
  n integer;
begin
  loop
    insert into public.merchant_push_got_169 select d.token, d.lang from public.merchant_push_due(1) d;
    get diagnostics n = row_count;
    exit when n = 0;
  end loop;
end;
$d$;
reset role;
select results_eq($$select token, lang from public.merchant_push_got_169 where token like 'tok169%' order by token$$,
  $$values ('tok169EN_bbbbbbbbbbbbbbbbbb', 'en'), ('tok169PL_aaaaaaaaaaaaaaaaaa', 'pl')$$,
  'wóz: język każdego urządzenia, każde raz');

-- ---- klient nie ma dostępu ----
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000169b1", "role": "authenticated"}', true);
set local role authenticated;
select throws_ok($$select lang from public.push_tokens$$, '42501', null, 'gracz nie czyta języka z tabeli');
select throws_ok($$update public.push_tokens set lang = 'pl'$$, '42501', null, 'gracz nie zmienia języka z pominięciem serwera');
select throws_ok($$select public.push_token_register('00000000-0000-0000-0000-0000000169b1',
  'tok169X_cccccccccccccccccccc', true, true, 'en')$$, '42501', null, 'gracz nie woła push_token_register');
select throws_ok($$select * from public.attack_push_claim('00000000-0000-0000-0000-0000000169a1',
  '00000000-0000-0000-0000-00000169aa01')$$, '42501', null, 'gracz nie woła attack_push_claim');
select throws_ok($$select * from public.attack_push_due(1)$$, '42501', null, 'gracz nie woła attack_push_due');
select throws_ok($$select * from public.merchant_push_due(1)$$, '42501', null, 'gracz nie woła merchant_push_due');
reset role;
set local role anon;
select throws_ok($$select public.push_token_register('00000000-0000-0000-0000-0000000169b1',
  'tok169X_cccccccccccccccccccc', true, true, 'en')$$, '42501', null, 'anon nie woła push_token_register');
select throws_ok($$select * from public.attack_push_due(1)$$, '42501', null, 'anon nie woła attack_push_due');
select throws_ok($$select * from public.merchant_push_due(1)$$, '42501', null, 'anon nie woła merchant_push_due');
reset role;

-- ---- usunięcie konta ----
select set_config('request.jwt.claims', '', true);
delete from auth.users where id = '00000000-0000-0000-0000-0000000169b1';
select is((select count(*)::integer from public.push_tokens where token like 'tok169%'), 0, 'język znika z tokenem i kontem');

select * from finish();
rollback;
