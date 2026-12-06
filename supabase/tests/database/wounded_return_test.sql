-- Testy rannych po bitwie (#108, ADR 0058), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: procent z tabeli technologii (U2: 10, bez U2: 0, zły zapis badań: 0) trafia przy starcie ataku do
-- `attacks.attacker_wounded_pct` z kopii zamku na serwerze; przy stratach od serwera (#427) w castle_army_pending
-- czekają polegli po leczeniu, zaokrąglonym w dół osobno w każdym oddziale (shadow: z wyniku telefonu, enforce:
-- z wyniku workera); gracz nie czyta procentu z `attacks` i nie zmieni go zapisem.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(16);

-- A atakuje boty. Ranking w paśmie 64 108 (bez prawdziwych graczy), bo testy biegną też na projekcie w chmurze,
-- w transakcji, która się cofa.
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000108a1');
update public.players set attack_rating = 64108, defense_rating = 64108, age = 0 where id = '00000000-0000-0000-0000-0000000108a1';
delete from private.attack_verifications;
update private.settings set value = 'shadow' where key in ('verification_mode', 'bot_verification_mode');
update private.settings set value = '501' where key = 'army_losses_min_sim';

-- trzy oddziały toporników: 3 to garnizon Dworu (zadanie 6), więc atak idzie oddziałami 1 i 2; bez U2
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000000108a1', 1080, 8, jsonb_build_object(
  'profile', jsonb_build_object('castle_name', 'Gród'),
  'grid', jsonb_build_object('buildings', '[[1, 5, 3, 30, 30, 2, 2], [2, 18, 3, 36, 30, 2, 2], [9, 18, 2, 50, 50, 2, 2], [3, 16, 1, 40, 30, 2, 2]]'::jsonb),
  'economy', jsonb_build_object('amounts', jsonb_build_array(1000, 1000, 1000, 100)),
  'research', jsonb_build_object('done', '["A1", "A2", "G18", "G19", "A43", "A7"]'::jsonb),
  'recruitment', jsonb_build_object('squads', '[[3, 0, 10], [1, 0, 10], [2, 0, 10]]'::jsonb),
  'defense', jsonb_build_object('orders', '[[3, 6, 30, 30, []]]'::jsonb)));

create temp table plan_ok (v jsonb) on commit drop;
insert into plan_ok values ('[{"squad": 1, "manoeuvre": 0, "target": [-1, -1], "waypoints": [], "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]');
create temp table runs (n int primary key, attack_id uuid) on commit drop;
grant select, insert on runs, plan_ok to service_role;

create function pg_temp.bot(n int) returns boolean language plpgsql as $$
declare
  v uuid;
  l boolean;
begin
  select attack_id, server_losses into v, l from public.begin_bot_attack('00000000-0000-0000-0000-0000000108a1',
    0::smallint, '[[0, 10], [0, 10]]', 1080 + n, (select p.v from plan_ok p), null, 501);
  insert into runs values (n, v);
  return l;
end;
$$;
create function pg_temp.id(k int) returns uuid language sql as $$
  select attack_id from runs where n = k;
$$;
grant execute on function pg_temp.id(int) to service_role;
create function pg_temp.finish(k int, alive text) returns text language sql as $$
  select status from public.end_attack('00000000-0000-0000-0000-0000000108a1', pg_temp.id(k),
    '{"won": false, "percent": 0, "stars": [false, false, false]}', '[0, 0, 0, 0]', alive::jsonb);
$$;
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
  select nullif(pg_temp.v($q$select private.claim_verification('worker-108')$q$), '<null>')::jsonb;
$$;
create function pg_temp.submit(k int, alive jsonb) returns text language sql as $$
  select pg_temp.v(format('select private.submit_verification(%L, %L)', pg_temp.id(k),
    jsonb_build_object('won', false, 'percent', 0, 'stars', '[false, false, false]'::jsonb, 'destroyed_ids', '[]'::jsonb,
      -- 360 ticków to 3 s w tempie ×4, w zapasie reguły czasu z #260: wynik przychodzi w tej samej transakcji
      'survivors', alive, 'ticks', 360, 'checksum', 1080, 'sim_version', 501)));
$$;
create function pg_temp.pending(k int) returns jsonb language sql as $$
  select coalesce(jsonb_agg(jsonb_build_array(squad_id, fallen) order by squad_id), '[]'::jsonb)
  from private.castle_army_pending where attack_id = pg_temp.id(k);
$$;
create function pg_temp.pct(k int) returns smallint language sql as $$
  select attacker_wounded_pct from public.attacks where id = pg_temp.id(k);
$$;
-- zapis zamku atakującego z telefonu (te same dane) i jego oddziały po zapisie
create function pg_temp.save() returns jsonb language plpgsql as $$
declare
  r jsonb;
begin
  perform set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000108a1", "role": "authenticated"}', true);
  update public.castles set data = data where player_id = '00000000-0000-0000-0000-0000000108a1'
  returning army_applied into r;
  perform set_config('request.jwt.claims', '', true);
  return r;
end;
$$;
create function pg_temp.squads() returns jsonb language sql as $$
  select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000108a1';
$$;
create function pg_temp.reset_squads() returns void language sql as $$
  update public.castles set data = jsonb_set(data, '{recruitment,squads}', '[[3, 0, 10], [1, 0, 10], [2, 0, 10]]')
  where player_id = '00000000-0000-0000-0000-0000000108a1';
  update public.attacks set started_at = started_at - interval '11 minutes'
  where attacker_id = '00000000-0000-0000-0000-0000000108a1' and status <> 'started';
$$;

-- ---- tabela ----
select is(private.wounded_percent('{"research": {"done": ["U2"]}}'), 10, 'U2: 10%');
select is(private.wounded_percent('{"research": {"done": ["U1", "A1"]}}'), 0, 'bez U2: nikt nie wraca');
select is(private.wounded_percent('{"research": {"done": "U2"}}'), 0, 'zły zapis badań: 0');
select is(private.wounded_percent(null), 0, 'bez zamku: 0');

-- ---- bez U2: polegli jak dotąd ----
set local role service_role;
select is(pg_temp.bot(1), true, 'straty odejmie serwer');
select is(pg_temp.finish(1, '[6, 0]'), 'finished', 'wynik przyjęty w shadow');
reset role;
select is(pg_temp.pct(1), 0::smallint, 'bez U2 procent 0');
select is(pg_temp.pending(1), '[[1, 4], [2, 10]]'::jsonb, 'bez U2 wszyscy polegli czekają');
create temp table s1 on commit drop as select pg_temp.save() as applied;

-- ---- z U2, shadow: 4 polegli → 4, 10 → 9 ----
select pg_temp.reset_squads();
update public.castles set data = jsonb_set(data, '{research,done}', (data -> 'research' -> 'done') || '["U2"]')
where player_id = '00000000-0000-0000-0000-0000000108a1';
set local role service_role;
select is(pg_temp.bot(2), true, 'kolejna wyprawa');
select is(pg_temp.finish(2, '[6, 0]'), 'finished', 'wynik przyjęty');
reset role;
select is(pg_temp.pct(2), 10::smallint, 'U2 z kopii zamku na serwerze: 10%');
select is(pg_temp.pending(2), '[[1, 4], [2, 9]]'::jsonb, 'polegli po leczeniu, w dół, osobno w oddziale');
create temp table s2 on commit drop as select pg_temp.save() as applied;
select is(pg_temp.squads(), '[[3, 0, 10], [1, 0, 6], [2, 0, 1]]'::jsonb, 'ranny wrócił do oddziału 2');

-- ---- z U2, enforce: z wyniku workera ----
update private.settings set value = 'enforce' where key = 'bot_verification_mode';
select pg_temp.reset_squads();
set local role service_role;
select is(pg_temp.bot(3), true, 'enforce: straty odejmie serwer');
create temp table f3 on commit drop as select pg_temp.finish(3, '[10, 10]') as status;
reset role;
delete from private.attack_verifications where attack_id <> pg_temp.id(3);
create temp table c3 on commit drop as select pg_temp.claim() as job;
create temp table r3 on commit drop as select pg_temp.submit(3, '[0, 5]') as status;
select is(pg_temp.pending(3), '[[1, 9], [2, 5]]'::jsonb, 'worker: 10 polegli → 9, 5 → 5');

-- ---- gracz ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000108a1", "role": "authenticated"}', true);
select throws_ok($$select attacker_wounded_pct from public.attacks$$, '42501', null, 'gracz nie czyta procentu rannych');
reset role;

select * from finish();
rollback;
