-- Testy samego statusu ataku i historii obron bez ataków bez skutków (#431, ADR 0018, ADR 0023), uruchamiane przez
-- `supabase test db` (pgTAP).
-- Kryteria: `attack_status` oddaje status tylko własnego ataku (obcy gracz, nieznany atak i brak gracza: brak wiersza),
-- niczego nie zmienia (także dla wygasłego ataku w toku, który end_attack by porzucił), a statusy to: verifying (w toku,
-- porzucony w kolejce workera, zakończony i czeka na weryfikację w enforce), finished z wynikiem i łupem z serwera,
-- failed (worker nie dał wyniku) i abandoned (porzucony bez weryfikacji); klient i anon jej nie wołają;
-- `defense_history` nie pokazuje ataku w weryfikacji ani po nieudanej weryfikacji, a pokazuje go po wyniku workera
-- i od razu w shadow.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(44);

-- A atakuje, B to obcy gracz, D1–D3 to cele PvP. Ranking w paśmie 64 310 (bez prawdziwych graczy), bo testy biegną
-- też na projekcie w chmurze, w transakcji, która się cofa. Kolejka i tryby też wracają po rollbacku.
create temp table test_ids (id uuid primary key) on commit drop;
insert into test_ids values
  ('00000000-0000-0000-0000-0000000431a1'), ('00000000-0000-0000-0000-0000000431b1'),
  ('00000000-0000-0000-0000-0000000431d1'), ('00000000-0000-0000-0000-0000000431d2'),
  ('00000000-0000-0000-0000-0000000431d3'), ('00000000-0000-0000-0000-0000000431d4');
insert into auth.users (id) select id from test_ids;
update public.players set attack_rating = 64310, defense_rating = 64310, age = 0 where id in (select id from test_ids);
delete from private.attack_verifications;
update private.settings set value = 'shadow' where key = 'verification_mode';
update private.settings set value = 'shadow' where key = 'bot_verification_mode';

-- zamek jak w abandoned_attack_test: dwa oddziały toporników po 10, badania A1 i A7
insert into public.castles (player_id, map_seed, save_version, data)
select t.id, 4310, 8, jsonb_build_object(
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

create function pg_temp.bot(n int) returns uuid language plpgsql as $$
declare
  v uuid;
begin
  select attack_id into v from public.begin_bot_attack('00000000-0000-0000-0000-0000000431a1', 0::smallint,
    '[[0, 10], [0, 10]]', 4310 + n, (select p.v from plan_ok p), null, 501);
  insert into runs values (n, v);
  return v;
end;
$$;
create function pg_temp.pvp(n int, d uuid, launch boolean) returns uuid language plpgsql as $$
declare
  v uuid;
begin
  select attack_id into v from public.begin_attack('00000000-0000-0000-0000-0000000431a1', d, null,
    '[[0, 10], [0, 10]]', 4310 + n);
  if launch then
    perform 1 from public.launch_attack('00000000-0000-0000-0000-0000000431a1', v, (select p.v from plan_ok p), null, 501);
  end if;
  insert into runs values (n, v);
  return v;
end;
$$;
create function pg_temp.id(k int) returns uuid language sql as $$
  select attack_id from runs where n = k;
$$;
grant execute on function pg_temp.id(int) to service_role;
-- status jak Edge Function finish_attack bez wyniku: id atakującego z tokenu
create function pg_temp.st(k int, p_attacker uuid default '00000000-0000-0000-0000-0000000431a1')
returns table (status text, result jsonb, loot integer[]) language sql as $$
  select s.status, s.result, s.loot from public.attack_status(p_attacker, pg_temp.id(k)) s;
$$;
grant execute on function pg_temp.st(int, uuid) to service_role;
create function pg_temp.err(q text) returns text language plpgsql as $$
begin
  execute q;
  return 'ok';
exception when others then
  return sqlerrm;
end;
$$;
grant execute on function pg_temp.err(text) to service_role, authenticated, anon;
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
create function pg_temp.claim() returns jsonb language sql as $$
  select nullif(pg_temp.v($q$select private.claim_verification('worker-431')$q$), '<null>')::jsonb;
$$;
create function pg_temp.submit(k int, res jsonb) returns text language sql as $$
  select pg_temp.v(format('select private.submit_verification(%L, %L)', pg_temp.id(k), res));
$$;
create function pg_temp.worker(won boolean, pct int, alive jsonb, ids jsonb) returns jsonb language sql as $$
  select jsonb_build_object('won', won, 'percent', pct, 'stars', jsonb_build_array(pct > 0, pct >= 50, won),
    -- 360 ticków to 3 s w tempie ×4, w zapasie reguły czasu z #260: wynik przychodzi w tej samej transakcji
    'destroyed_ids', ids, 'survivors', alive, 'ticks', 360, 'checksum', 4310, 'sim_version', 501);
$$;
-- cały stan ataku i kolejki do porównania przed i po odpytaniu
create function pg_temp.snap(k int) returns text language sql as $$
  select (select to_jsonb(a)::text from public.attacks a where a.id = pg_temp.id(k))
    || coalesce((select to_jsonb(q)::text from private.attack_verifications q where q.attack_id = pg_temp.id(k)), '-');
$$;
create function pg_temp.history(d uuid) returns setof uuid language sql as $$
  select h.id from public.defense_history(d) h;
$$;
create function pg_temp.age_all() returns void language sql as $$
  update public.attacks set started_at = started_at - interval '11 minutes'
  where attacker_id = '00000000-0000-0000-0000-0000000431a1' and status <> 'started';
$$;

-- ---- attack_status nie jest dla klienta ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000431a1", "role": "authenticated"}', true);
select alike(pg_temp.err($$select * from public.attack_status('00000000-0000-0000-0000-0000000431a1', gen_random_uuid())$$),
  'permission denied%', 'gracz nie wywoła attack_status');
reset role;
set local role anon;
select alike(pg_temp.err($$select * from public.attack_status('00000000-0000-0000-0000-0000000431a1', gen_random_uuid())$$),
  'permission denied%', 'anon nie wywoła attack_status');
reset role;

-- ---- atak w toku: verifying, tylko dla właściciela, bez zmian w bazie ----
set local role service_role;
select ok(pg_temp.bot(1) is not null, 'wyprawa z planem w toku');
select is((select status from pg_temp.st(1)), 'verifying', 'w toku: verifying');
select is((select result from pg_temp.st(1)), null::jsonb, 'w toku: bez wyniku');
select is((select count(*)::int from pg_temp.st(1, '00000000-0000-0000-0000-0000000431b1')), 0,
  'obcy gracz nie odpyta cudzego ataku');
select is((select count(*)::int from public.attack_status('00000000-0000-0000-0000-0000000431a1', gen_random_uuid())), 0,
  'nieznany atak: brak wiersza');
select is((select count(*)::int from public.attack_status(null, pg_temp.id(1))), 0, 'bez gracza: brak wiersza');
reset role;

-- wygasły atak w toku: end_attack by go porzucił, a sam status niczego nie zapisuje
update public.attacks set started_at = now() - interval '11 minutes' where id = pg_temp.id(1);
create temp table s1 on commit drop as select pg_temp.snap(1) as v;
set local role service_role;
select is((select status from pg_temp.st(1)), 'verifying', 'wygasły z planem w shadow: verifying (trafi do workera)');
select is((select status from pg_temp.st(1)), 'verifying', 'ponowione odpytanie: to samo');
reset role;
select is(pg_temp.snap(1), (select v from s1), 'odpytanie nie zmienia ataku ani kolejki');
select is((select status from public.attacks where id = pg_temp.id(1)), 'started', 'atak dalej w toku');

-- ---- porzucony z planem: verifying w kolejce, potem finished z wynikiem workera ----
select is((pg_temp.claim() ->> 'attack_id')::uuid, pg_temp.id(1), 'claim porzuca wygasły atak i bierze job');
create temp table s1b on commit drop as select pg_temp.snap(1) as v;
set local role service_role;
select is((select status from pg_temp.st(1)), 'verifying', 'porzucony w kolejce workera: verifying');
reset role;
select is(pg_temp.snap(1), (select v from s1b), 'odpytanie porzuconego nie zmienia ataku ani kolejki');
select is(pg_temp.submit(1, pg_temp.worker(true, 60, '[10, 5]', '[3]')), 'verified', 'wynik workera');
set local role service_role;
create temp table f1 on commit drop as select * from pg_temp.st(1);
reset role;
select is((select status from f1), 'finished', 'po wyniku workera: finished');
select is((select (result ->> 'percent')::int from f1), 60, 'wynik z serwera');
select is((select loot from f1), (select loot from public.attacks where id = pg_temp.id(1)), 'łup z serwera');
select is((select count(*)::int from f1 where result ? 'survivors' or result ? 'destroyed_ids'), 0,
  'tylko wygrana, procent i gwiazdki');

-- ---- porzucony bez weryfikacji (off): abandoned ----
update private.settings set value = 'off' where key = 'bot_verification_mode';
select pg_temp.age_all();
set local role service_role;
select ok(pg_temp.bot(2) is not null, 'wyprawa w trybie off');
reset role;
update public.attacks set started_at = now() - interval '11 minutes' where id = pg_temp.id(2);
create temp table s2 on commit drop as select pg_temp.snap(2) as v;
set local role service_role;
select is((select status from pg_temp.st(2)), 'abandoned', 'wygasły w off: abandoned bez zapisu');
reset role;
select is(pg_temp.snap(2), (select v from s2), 'odpytanie w off niczego nie porzuca');
select is(pg_temp.claim(), null::jsonb, 'claim porzuca wygasły atak w off bez jobu');
set local role service_role;
create temp table f2 on commit drop as select * from pg_temp.st(2);
reset role;
select is((select status from f2), 'abandoned', 'porzucony w off: abandoned');
select ok((select result is null and loot is null from f2), 'abandoned: bez wyniku i łupu');
update private.settings set value = 'shadow' where key = 'bot_verification_mode';

-- ---- PvP z planem porzucony, worker nie dał wyniku: failed ----
select pg_temp.age_all();
set local role service_role;
select ok(pg_temp.pvp(3, '00000000-0000-0000-0000-0000000431d1', true) is not null, 'atak PvP z planem');
reset role;
update public.attacks set started_at = now() - interval '11 minutes' where id = pg_temp.id(3);
create temp table c3 on commit drop as select pg_temp.claim() as job;
update private.attack_verifications set attempts = 3, leased_until = now() - interval '1 second'
where attack_id = pg_temp.id(3);
create temp table c3b on commit drop as select pg_temp.claim() as job;
set local role service_role;
select is((select status from pg_temp.st(3)), 'failed', 'porzucony po 3 nieudanych próbach: failed');
reset role;

-- ---- PvP w enforce: verifying, historia obron bez ataku do wyniku workera ----
update private.settings set value = 'enforce' where key = 'verification_mode';
select pg_temp.age_all();
set local role service_role;
select ok(pg_temp.pvp(4, '00000000-0000-0000-0000-0000000431d2', true) is not null, 'atak PvP w enforce');
select is((select status from public.end_attack('00000000-0000-0000-0000-0000000431a1', pg_temp.id(4),
  '{"won": false, "percent": 20, "stars": [true, false, false]}', '[0, 0, 0, 0]', '[10, 10]')), 'verifying',
  'koniec ataku w enforce czeka na worker');
select is((select status from pg_temp.st(4)), 'verifying', 'zakończony w weryfikacji: verifying');
select is((select count(*)::int from pg_temp.history('00000000-0000-0000-0000-0000000431d2')), 0,
  'obrońca nie widzi ataku w weryfikacji');
reset role;
create temp table r4 on commit drop as select 1 as v from (select private.verification_ready(pg_temp.id(4))) x;
select is((pg_temp.claim() ->> 'attack_id')::uuid, pg_temp.id(4), 'worker bierze atak PvP');
select is(pg_temp.submit(4, pg_temp.worker(false, 20, '[10, 10]', '[]')), 'verified', 'wynik workera zgodny');
set local role service_role;
select is((select status from pg_temp.st(4)), 'finished', 'po wyniku workera: finished');
select ok(pg_temp.id(4) in (select pg_temp.history('00000000-0000-0000-0000-0000000431d2')),
  'obrońca widzi atak po wyniku workera');
-- porzucony po failed (atak 3) nie ma skutków, więc go nie ma
select is((select count(*)::int from pg_temp.history('00000000-0000-0000-0000-0000000431d1')), 0,
  'obrońca nie widzi ataku bez skutków');
reset role;

-- ---- PvP w enforce, worker nie dał wyniku: failed i bez wpisu w historii ----
select pg_temp.age_all();
set local role service_role;
select ok(pg_temp.pvp(6, '00000000-0000-0000-0000-0000000431d4', true) is not null, 'kolejny atak PvP w enforce');
select is((select status from public.end_attack('00000000-0000-0000-0000-0000000431a1', pg_temp.id(6),
  '{"won": false, "percent": 20, "stars": [true, false, false]}', '[0, 0, 0, 0]', '[10, 10]')), 'verifying',
  'koniec ataku czeka na worker');
reset role;
update private.attack_verifications set attempts = 3, leased_until = now() - interval '1 second'
where attack_id = pg_temp.id(6);
create temp table c6 on commit drop as select pg_temp.claim() as job;
set local role service_role;
select is((select status from pg_temp.st(6)), 'failed', 'zakończony po 3 nieudanych próbach: failed');
select is((select count(*)::int from pg_temp.history('00000000-0000-0000-0000-0000000431d4')), 0,
  'obrońca nie widzi zakończonego ataku bez skutków');
reset role;

-- ---- PvP w shadow: od razu w historii ----
update private.settings set value = 'shadow' where key = 'verification_mode';
select pg_temp.age_all();
set local role service_role;
select ok(pg_temp.pvp(5, '00000000-0000-0000-0000-0000000431d3', true) is not null, 'atak PvP w shadow');
select is((select status from public.end_attack('00000000-0000-0000-0000-0000000431a1', pg_temp.id(5),
  '{"won": false, "percent": 20, "stars": [true, false, false]}', '[0, 0, 0, 0]', '[10, 10]')), 'finished',
  'shadow: wynik od razu');
select ok(pg_temp.id(5) in (select pg_temp.history('00000000-0000-0000-0000-0000000431d3')),
  'shadow: obrońca widzi atak od razu');
reset role;

select * from finish();
rollback;
