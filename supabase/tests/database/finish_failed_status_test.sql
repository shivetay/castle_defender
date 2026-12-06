-- Testy statusu `failed` w end_attack (#417, ADR 0023), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: w enforce koniec ataku i każde ponowienie zwracają `verifying` bez łupu; gdy worker 3 razy nie da
-- wyniku (job `failed`, skutki nie weszły), ponowienie zwraca `failed` bez łupu; po wyniku workera ponowienie
-- zwraca `finished` z wynikiem i łupem z serwera; stary klient bez planu w enforce dalej dostaje `finished`;
-- cudzego ataku nie da się zakończyć ani odpytać, a klient i anon nie wołają end_attack.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(18);

-- A = 417a1 atakuje zamki-boty, B = 417b1 to obcy gracz. Ranking w paśmie 64 000 (bez prawdziwych graczy), bo testy
-- biegną też na projekcie w chmurze, w transakcji, która się cofa. Kolejka i tryby też wracają po rollbacku.
create temp table test_ids (id uuid primary key) on commit drop;
insert into test_ids values
  ('00000000-0000-0000-0000-0000000417a1'), ('00000000-0000-0000-0000-0000000417b1');
insert into auth.users (id) select id from test_ids;
update public.players set attack_rating = 64000, defense_rating = 64000, age = 0 where id in (select id from test_ids);
delete from private.attack_verifications;
update private.settings set value = 'enforce' where key = 'bot_verification_mode';

-- zamek jak w bot_verification_test: dwa oddziały toporników po 10 (unoszą 5 na jednostkę), badania A1 i A7
insert into public.castles (player_id, map_seed, save_version, data)
select t.id, 4170, 8, jsonb_build_object(
  'profile', jsonb_build_object('castle_name', 'Gród'),
  'grid', jsonb_build_object('buildings', '[[1, 5, 3, 30, 30, 2, 2], [2, 18, 3, 36, 30, 2, 2], [9, 18, 2, 50, 50, 2, 2], [3, 16, 1, 40, 30, 2, 2]]'::jsonb),
  'economy', jsonb_build_object('amounts', jsonb_build_array(1000, 1000, 1000, 100)),
  'research', jsonb_build_object('done', '["A1", "A2", "G18", "G19", "A43", "A7"]'::jsonb),
  'recruitment', jsonb_build_object('squads', '[[1, 0, 10], [2, 0, 10]]'::jsonb))
from test_ids t;

create temp table plan_ok (v jsonb) on commit drop;
insert into plan_ok values ('[{"squad": 1, "manoeuvre": 0, "target": [-1, -1], "waypoints": [], "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]');
create temp table runs (n int primary key, attack_id uuid) on commit drop;
grant select, insert on runs, plan_ok to service_role;

-- start ataku na bota 0 z planem jak Edge Function start_attack (#413); poprzednie ataki odsunięte o godzinę
create function pg_temp.bot(n int) returns uuid language plpgsql as $$
declare
  v uuid;
begin
  update public.attacks set started_at = now() - interval '1 hour'
  where attacker_id = '00000000-0000-0000-0000-0000000417a1';
  select attack_id into v from public.begin_bot_attack('00000000-0000-0000-0000-0000000417a1', 0::smallint,
    '[[0, 10], [0, 10]]', 4170 + n, (select p.v from plan_ok p), null, 501);
  insert into runs values (n, v);
  return v;
end;
$$;
-- koniec ataku (i każde ponowienie) z wynikiem z telefonu: wygrana 100 %, wszyscy ocaleli, łup 10 drewna
create function pg_temp.finish(n int, p_attacker uuid default '00000000-0000-0000-0000-0000000417a1')
returns table (status text, result jsonb, loot integer[]) language sql as $$
  select e.status, e.result, e.loot from public.end_attack(p_attacker, (select attack_id from runs where runs.n = finish.n),
    '{"won": true, "percent": 100, "stars": [true, true, true]}', '[10, 0, 0, 0]', '[10, 10]') e;
$$;
create function pg_temp.err(q text) returns text language plpgsql as $$
begin
  execute q;
  return 'ok';
exception when others then
  return sqlerrm;
end;
$$;
grant execute on function pg_temp.err(text) to service_role, authenticated, anon;
-- zapytanie jako rola verifier: wynik jako tekst albo komunikat błędu
create function pg_temp.v(q text) returns text language plpgsql as $$
declare
  r text;
begin
  set local role verifier;
  execute q into r;
  reset role;
  return coalesce(r, '<null>');
exception when others then
  return sqlerrm;
end;
$$;
create function pg_temp.claim() returns text language sql as $$
  select pg_temp.v($q$select private.claim_verification('worker-417')$q$);
$$;
create function pg_temp.submit(k int, res jsonb) returns text language sql as $$
  select pg_temp.v(format('select private.submit_verification(%L, %L)', (select attack_id from runs where n = k), res));
$$;
-- wynik workera jak VerifyJob.verify: wygrana 60 %, wszyscy ocaleli
create function pg_temp.worker() returns jsonb language sql as $$
  select jsonb_build_object('won', true, 'percent', 60, 'stars', jsonb_build_array(true, true, true),
    -- 360 ticków to 3 s w tempie ×4, w zapasie reguły czasu z #260: wynik przychodzi w tej samej transakcji
    'destroyed_ids', '[3, 7, 12]'::jsonb, 'survivors', '[10, 10]'::jsonb, 'ticks', 360, 'checksum', 4170, 'sim_version', 501);
$$;

-- ---- end_attack nie jest dla klienta ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000417a1", "role": "authenticated"}', true);
select alike(pg_temp.err($$select * from public.end_attack('00000000-0000-0000-0000-0000000417a1', gen_random_uuid(),
  '{}', '[]', '[]')$$), 'permission denied%', 'gracz nie wywoła end_attack');
reset role;
set local role anon;
select alike(pg_temp.err($$select * from public.end_attack('00000000-0000-0000-0000-0000000417a1', gen_random_uuid(),
  '{}', '[]', '[]')$$), 'permission denied%', 'anon nie wywoła end_attack');
reset role;

-- ---- enforce: verifying przy końcu i przy ponowieniu ----
set local role service_role;
create temp table b1 on commit drop as select pg_temp.bot(1);
create temp table f1 on commit drop as select * from pg_temp.finish(1);
select is((select status from f1), 'verifying', 'enforce: koniec ataku czeka na worker');
select is((select loot from f1), null::integer[], 'verifying: bez łupu');
select is((select status from pg_temp.finish(1)), 'verifying', 'ponowienie przed wynikiem workera: dalej verifying');
-- obcy gracz nie zakończy ani nie odpyta cudzego ataku
select alike(pg_temp.err($$select * from pg_temp.finish(1, '00000000-0000-0000-0000-0000000417b1')$$),
  '%attack_not_found%', 'obcy gracz nie odpyta cudzego ataku');
reset role;

-- ---- job failed: 3 nieudane próby, skutki nie weszły ----
update private.attack_verifications set attempts = 3, leased_until = now() - interval '1 second'
where attack_id = (select attack_id from runs where n = 1);
select is(pg_temp.claim(), '<null>', 'claim odkłada job po 3 próbach');
select is((select verification from public.attacks where id = (select attack_id from runs where n = 1)), 'failed',
  'atak po 3 próbach: verification failed');
set local role service_role;
create temp table f1b on commit drop as select * from pg_temp.finish(1);
select is((select status from f1b), 'failed', 'ponowienie po failed: status failed zamiast wiecznego verifying');
select is((select loot from f1b), null::integer[], 'failed: bez łupu');
select is((select status from pg_temp.finish(1)), 'failed', 'kolejne ponowienie: dalej failed');
reset role;

-- ---- wynik workera: finished z wynikiem i łupem z serwera ----
set local role service_role;
create temp table b2 on commit drop as select pg_temp.bot(2), (select status from pg_temp.finish(2)) as s;
reset role;
select is(pg_temp.claim()::jsonb ->> 'attack_id', (select attack_id::text from runs where n = 2), 'worker bierze atak 2');
select is(pg_temp.submit(2, pg_temp.worker()), 'mismatch', 'inny procent niż na telefonie: mismatch');
set local role service_role;
create temp table f2 on commit drop as select * from pg_temp.finish(2);
reset role;
select is((select status from f2), 'finished', 'po wyniku workera: finished');
select is((select (result ->> 'percent')::int from f2), 60, 'finished: wynik z serwera, nie z telefonu');
select is((select loot from f2), (select loot from public.attacks where id = (select attack_id from runs where n = 2)),
  'finished: łup z serwera');

-- ---- stary klient bez planu w enforce: od razu finished bez łupu, także przy ponowieniu ----
update public.attacks set started_at = now() - interval '1 hour' where attacker_id = '00000000-0000-0000-0000-0000000417a1';
set local role service_role;
insert into runs select 3, attack_id from public.begin_attack('00000000-0000-0000-0000-0000000417a1', null, 0::smallint,
  '[[0, 10], [0, 10]]', 4173);
select is((select status from pg_temp.finish(3)), 'finished', 'bez planu: wynik przyjęty bez weryfikacji');
select is((select status from pg_temp.finish(3)), 'finished', 'bez planu: ponowienie dalej finished, nie failed');
reset role;

select * from finish();
rollback;
