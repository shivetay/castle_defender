-- Testy pusha po wyniku workera (#457, ADR 0029), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: klient (anon, authenticated) nie woła attack_push_due ani attack_push_tick; serwer (service_role)
-- dostaje tokeny obrońców z włączonymi Atakami raz na atak, tylko dla zakończonych ataków na gracza ze skutkami
-- z ostatnich 6 h, najstarsze pierwsze, najwyżej p_limit ataków (1–100); porzucony atak rozstrzygnięty przez
-- worker też dostaje push; po sweepie attack_push_claim z finish_attack nic już nie oddaje; cron woła tick co minutę.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(20);

-- A atakuje B i C. Ranking w paśmie 64 570, bo testy biegną też na projekcie w chmurze,
-- w transakcji, która się cofa.
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000457a1'), ('00000000-0000-0000-0000-0000000457b1'),
  ('00000000-0000-0000-0000-0000000457c1');
update public.players set attack_rating = 64570, defense_rating = 64570, age = 0
where id in ('00000000-0000-0000-0000-0000000457a1', '00000000-0000-0000-0000-0000000457b1',
  '00000000-0000-0000-0000-0000000457c1');

set local role service_role;
select public.push_token_register('00000000-0000-0000-0000-0000000457b1', 'tok457B1_aaaaaaaaaaaaaaaaaa', true);
select public.push_token_register('00000000-0000-0000-0000-0000000457b1', 'tok457B2_bbbbbbbbbbbbbbbbbb', false);
select public.push_token_register('00000000-0000-0000-0000-0000000457c1', 'tok457C1_cccccccccccccccccc', true);
reset role;

-- Poprzednie, prawdziwe zaległe ataki (projekt w chmurze) nie mogą mieszać w wynikach.
update public.attacks set push_sent_at = now() where push_sent_at is null and outcome_applied_at is not null;

insert into public.attacks (id, attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot,
  status, result, loot, finished_at, outcome_applied_at, launched_at, verification, claimed_result)
values
  -- zwykły atak w enforce po wyniku workera, starszy
  ('00000000-0000-0000-0000-0000045700a1', '00000000-0000-0000-0000-0000000457a1', '00000000-0000-0000-0000-0000000457b1',
    1, 1, '{}', '{}', 'finished', '{"won": false, "percent": 35, "stars": [false, false, false]}',
    array[0, 0, 0, 0], now() - interval '20 minutes', now() - interval '10 minutes', now(), 'verified',
    '{"won": false, "percent": 35, "stars": [false, false, false]}'),
  -- porzucony atak rozstrzygnięty przez worker (ADR 0018): bez wyniku z telefonu, nowszy
  ('00000000-0000-0000-0000-0000045700a2', '00000000-0000-0000-0000-0000000457a1', '00000000-0000-0000-0000-0000000457c1',
    1, 2, '{}', '{}', 'finished', '{"won": true, "percent": 180, "stars": [true, true, true]}',
    array[0, 0, 0, 0], now() - interval '5 minutes', now() - interval '1 minute', now(), 'verified', null),
  -- w weryfikacji, bez skutków: bez pusha
  ('00000000-0000-0000-0000-0000045700a3', '00000000-0000-0000-0000-0000000457a1', '00000000-0000-0000-0000-0000000457b1',
    1, 3, '{}', '{}', 'finished', '{"won": true, "percent": 80, "stars": [true, true, true]}',
    null, now(), null, now(), 'pending', '{"won": true, "percent": 80, "stars": [true, true, true]}'),
  -- skutki starsze niż 6 h: za późno na push
  ('00000000-0000-0000-0000-0000045700a4', '00000000-0000-0000-0000-0000000457a1', '00000000-0000-0000-0000-0000000457b1',
    1, 4, '{}', '{}', 'finished', '{"won": true, "percent": 60, "stars": [true, true, false]}',
    array[0, 0, 0, 0], now() - interval '7 hours', now() - interval '6 hours 1 minute', now(), 'verified', null),
  -- już powiadomiony przez finish_attack
  ('00000000-0000-0000-0000-0000045700a5', '00000000-0000-0000-0000-0000000457a1', '00000000-0000-0000-0000-0000000457b1',
    1, 5, '{}', '{}', 'finished', '{"won": true, "percent": 60, "stars": [true, true, false]}',
    array[0, 0, 0, 0], now(), now(), now(), 'verified', null);
update public.attacks set push_sent_at = now() where id = '00000000-0000-0000-0000-0000045700a5';
-- atak na zamek-bota: nie ma obrońcy-gracza
insert into public.attacks (id, attacker_id, defender_id, bot_idx, map_seed, battle_seed, defense_snapshot,
  castle_snapshot, status, result, loot, finished_at, outcome_applied_at, launched_at, verification)
values ('00000000-0000-0000-0000-0000045700a6', '00000000-0000-0000-0000-0000000457a1', null, 0, 1, 6, '{}', '{}',
  'finished', '{"won": true, "percent": 100, "stars": [true, true, true]}', array[0, 0, 0, 0], now(), now(), now(),
  'verified');

-- ---- klient nie ma dostępu ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000457a1", "role": "authenticated"}', true);
select throws_ok($$select * from public.attack_push_due(100)$$, '42501', null, 'gracz nie woła attack_push_due');
select throws_ok($$select private.attack_push_tick()$$, '42501', null, 'gracz nie woła attack_push_tick');
reset role;
set local role anon;
select throws_ok($$select * from public.attack_push_due(100)$$, '42501', null, 'anon nie woła attack_push_due');
reset role;
set local role service_role;
select throws_ok($$select private.attack_push_tick()$$, '42501', null, 'tick woła tylko cron (postgres)');

-- ---- sweep ----
create temp table p1 on commit drop as select * from public.attack_push_due(1);
select is((select array_agg(attack_id) from p1), array['00000000-0000-0000-0000-0000045700a1'::uuid],
  'limit 1: najstarszy atak pierwszy');
select is((select array_agg(token) from p1), array['tok457B1_aaaaaaaaaaaaaaaaaa'],
  'tylko urządzenie obrońcy z włączonymi Atakami');
select is((select row(won, percent)::text from p1), row(false, 35)::text, 'wynik z perspektywy atakującego i procent');

create temp table p2 on commit drop as select * from public.attack_push_due(100);
select is((select array_agg(attack_id) from p2), array['00000000-0000-0000-0000-0000045700a2'::uuid],
  'porzucony atak rozstrzygnięty przez worker dostaje push; reszta odpada');
select is((select array_agg(token) from p2), array['tok457C1_cccccccccccccccccc'], 'push do obrońcy porzuconego ataku');
select is((select percent from p2), 100, 'procent przycięty do 100');

select is((select count(*)::int from public.attack_push_due(100)), 0, 'drugi sweep nic nie oddaje');
select is((select count(*)::int from public.attack_push_claim('00000000-0000-0000-0000-0000000457a1',
  '00000000-0000-0000-0000-0000045700a1')), 0, 'po sweepie finish_attack nie wyśle drugiego pusha');
reset role;

select isnt((select push_sent_at from public.attacks where id = '00000000-0000-0000-0000-0000045700a1'), null,
  'sweep oznacza atak jako powiadomiony');
select is((select push_sent_at from public.attacks where id = '00000000-0000-0000-0000-0000045700a3'), null,
  'atak w weryfikacji czeka na wynik workera');
select is((select push_sent_at from public.attacks where id = '00000000-0000-0000-0000-0000045700a4'), null,
  'atak starszy niż 6 h nie dostaje pusha');
select is((select push_sent_at from public.attacks where id = '00000000-0000-0000-0000-0000045700a6'), null,
  'atak na zamek-bota nie dostaje pusha');

-- wynik workera po weryfikacji (wcześniej pending) wchodzi do kolejnego sweepu; obrońca bez włączonych Ataków
-- nie dostaje tokenu, ale atak i tak jest oznaczony
update public.push_tokens set attacks = false where player_id = '00000000-0000-0000-0000-0000000457b1';
update public.attacks set outcome_applied_at = now(), loot = array[0, 0, 0, 0], verification = 'verified'
where id = '00000000-0000-0000-0000-0000045700a3';
set local role service_role;
select is((select count(*)::int from public.attack_push_due(0)), 0, 'Ataki wyłączone: brak tokenów');
reset role;
select isnt((select push_sent_at from public.attacks where id = '00000000-0000-0000-0000-0000045700a3'), null,
  'atak bez tokenów też jest oznaczony (p_limit 0 liczy się jak 1)');

-- ---- harmonogram ----
select is((select schedule from cron.job where jobname = 'attack_push'), '* * * * *', 'cron co minutę');
select is((select command from cron.job where jobname = 'attack_push'), 'select private.attack_push_tick()',
  'cron woła tick');

select * from finish();
rollback;
