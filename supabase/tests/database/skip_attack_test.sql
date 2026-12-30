-- Testy Pomiń z wynikiem z serwera (ADR 0251), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: `skip_attack` działa tylko dla service_role i tylko na własnym ataku; w `enforce` atak z planem idzie od razu
-- do kolejki jako szybka bitwa (5 złota raz), a poza `enforce`, bez planu i po 10 minutach nic się nie zmienia; wynik
-- workera daje skutki bez reguły czasu, a `attack_status` podaje ocalałych; późny wynik z telefonu niczego nie zmienia;
-- pominięta bitwa, której worker nie policzył, nie zabija armii i nie zmienia rankingu.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(30);

-- A atakuje, D1–D3 to cele PvP. Ranking w paśmie 64 251 (bez prawdziwych graczy), bo testy biegną też na projekcie
-- w chmurze, w transakcji, która się cofa. Kolejka i tryby też wracają po rollbacku.
create temp table test_ids (id uuid primary key) on commit drop;
insert into test_ids values
  ('00000000-0000-0000-0000-0000000251a1'), ('00000000-0000-0000-0000-0000000251d1'),
  ('00000000-0000-0000-0000-0000000251d2'), ('00000000-0000-0000-0000-0000000251d3');
insert into auth.users (id) select id from test_ids;
update public.players set attack_rating = 62510, defense_rating = 62510, age = 0 where id in (select id from test_ids);
delete from private.attack_verifications;
update private.settings set value = 'enforce' where key = 'verification_mode';
update private.settings set value = 'enforce' where key = 'bot_verification_mode';

-- zamek jak w bot_verification_test: dwa oddziały toporników po 10 (unoszą 5 na jednostkę), badania A1 i A7
insert into public.castles (player_id, map_seed, save_version, data)
select t.id, 2510, 8, jsonb_build_object(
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

-- start ataku na bota z planem jak Edge Function start_attack (#413)
create function pg_temp.bot(n int, p_bot smallint) returns uuid language plpgsql as $$
declare
  v uuid;
begin
  select attack_id into v from public.begin_bot_attack('00000000-0000-0000-0000-0000000251a1', p_bot,
    '[[0, 10], [0, 10]]', 2510 + n, (select p.v from plan_ok p), null, 501);
  insert into runs values (n, v);
  return v;
end;
$$;
-- start ataku na gracza; z planem (launch) albo bez
create function pg_temp.pvp(n int, d uuid, launch boolean) returns uuid language plpgsql as $$
declare
  v uuid;
begin
  select attack_id into v from public.begin_attack('00000000-0000-0000-0000-0000000251a1', d, null,
    '[[0, 10], [0, 10]]', 2510 + n);
  if launch then
    perform 1 from public.launch_attack('00000000-0000-0000-0000-0000000251a1', v, (select p.v from plan_ok p), null, 501);
  end if;
  insert into runs values (n, v);
  return v;
end;
$$;
create function pg_temp.id(k int) returns uuid language sql as $$
  select attack_id from runs where n = k;
$$;
grant execute on function pg_temp.id(int) to service_role;
create function pg_temp.err(q text) returns text language plpgsql as $$
begin
  execute q;
  return 'ok';
exception when others then
  return sqlerrm;
end;
$$;
grant execute on function pg_temp.err(text) to service_role;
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
create function pg_temp.claim() returns jsonb language sql as $$
  select nullif(pg_temp.v($q$select private.claim_verification('worker-251')$q$), '<null>')::jsonb;
$$;
create function pg_temp.submit(k int, res jsonb) returns text language sql as $$
  select pg_temp.v(format('select private.submit_verification(%L, %L)', pg_temp.id(k), res));
$$;
-- wynik workera jak VerifyJob.verify; przy graczu zniszczone budynki muszą być z kopii zamku (id 3)
create function pg_temp.worker(won boolean, pct int, alive jsonb, ids jsonb) returns jsonb language sql as $$
  select jsonb_build_object('won', won, 'percent', pct, 'stars', jsonb_build_array(pct > 0, pct >= 50, won),
    'destroyed_ids', ids, 'survivors', alive, 'ticks', 1800, 'checksum', 2510, 'sim_version', 501);
$$;
create function pg_temp.beaten() returns smallint language sql as $$
  select bots_beaten from public.players where id = '00000000-0000-0000-0000-0000000251a1';
$$;
create function pg_temp.pve() returns integer language sql as $$
  select pve_points from public.players where id = '00000000-0000-0000-0000-0000000251a1';
$$;
create function pg_temp.rating() returns integer language sql as $$
  select attack_rating from public.players where id = '00000000-0000-0000-0000-0000000251a1';
$$;
create function pg_temp.games() returns integer language sql as $$
  select attack_games from public.players where id = '00000000-0000-0000-0000-0000000251a1';
$$;
create function pg_temp.queued(k int) returns boolean language sql as $$
  select exists (select 1 from private.attack_verifications v where v.attack_id = pg_temp.id(k) and v.not_before <= now());
$$;
-- starty z przeszłości: limit 10 startów na 10 minut nie blokuje kolejnych kroków testu
create function pg_temp.age_all() returns void language sql as $$
  update public.attacks set started_at = started_at - interval '11 minutes'
  where attacker_id = '00000000-0000-0000-0000-0000000251a1' and status <> 'started';
$$;

create function pg_temp.skip(k int) returns boolean language sql as $$
  select public.skip_attack('00000000-0000-0000-0000-0000000251a1', pg_temp.id(k));
$$;
grant execute on function pg_temp.skip(int) to service_role;
create function pg_temp.state(k int) returns text language sql as $$
  select status || ':' || coalesce(verification, '-') || ':' || quick from public.attacks where id = pg_temp.id(k);
$$;
create function pg_temp.fallen(k int) returns jsonb language sql as $$
  select coalesce(jsonb_agg(jsonb_build_array(squad_id, fallen) order by squad_id), '[]'::jsonb)
  from private.castle_army_pending where attack_id = pg_temp.id(k);
$$;
-- worker nie policzył: trzy lease'y wygasły
create function pg_temp.kill(k int) returns void language plpgsql as $$
begin
  delete from private.attack_verifications where attack_id <> pg_temp.id(k);
  update private.attack_verifications set attempts = 3, leased_until = now() - interval '1 second'
  where attack_id = pg_temp.id(k);
  perform pg_temp.claim();
end;
$$;
update private.settings set value = '501' where key = 'army_losses_min_sim';

-- ---- uprawnienia ----
select ok(not has_function_privilege('anon', 'public.skip_attack(uuid, uuid)', 'execute'), 'anon nie woła skip_attack');
select ok(not has_function_privilege('authenticated', 'public.skip_attack(uuid, uuid)', 'execute'),
  'gracz nie woła skip_attack');
select ok(has_function_privilege('service_role', 'public.skip_attack(uuid, uuid)', 'execute'), 'service_role woła');

-- ---- wyprawa na bota ----
create temp table g0 on commit drop as
  select private.ruler_gold_left('00000000-0000-0000-0000-0000000251a1', '{}', 0) as v;
set local role service_role;
select ok(pg_temp.bot(1, 0::smallint) is not null, 'start wyprawy z planem');
select throws_ok(format($$select public.skip_attack('00000000-0000-0000-0000-0000000251d1', %L)$$, pg_temp.id(1)),
  'P0001', 'attack_not_found', 'cudzego ataku nie da się pominąć');
reset role;
select is(pg_temp.state(1), 'started:-:false', 'odmowa nic nie zmienia');
set local role service_role;
select is(pg_temp.skip(1), true, 'własny atak przyjęty');
select is(pg_temp.skip(1), true, 'ponowienie też');
reset role;
select is(pg_temp.state(1), 'abandoned:pending:true', 'atak czeka na worker jako szybka bitwa');
select ok(pg_temp.queued(1), 'w kolejce od razu');
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000251a1', '{}', 0), (select v - 5 from g0), 'opłata 5 złota raz');
set local role service_role;
select is((select status || ':' || (result is null) from public.attack_status('00000000-0000-0000-0000-0000000251a1',
  pg_temp.id(1))), 'verifying:true', 'status: verifying bez wyniku');
select is((select status from public.end_attack('00000000-0000-0000-0000-0000000251a1', pg_temp.id(1),
  '{"won": true, "percent": 100, "stars": [true, true, true]}', '[0, 0, 0, 0]', '[10, 10]')), 'abandoned',
  'późny wynik z telefonu odrzucony');
reset role;
select is(pg_temp.claim() ->> 'attack_id', pg_temp.id(1)::text, 'worker bierze pominięty atak');
select is(pg_temp.submit(1, pg_temp.worker(true, 100, '[7, 0]', '[]')), 'verified', 'wynik od razu, bez reguły czasu');
select is(pg_temp.beaten(), 1::smallint, 'wygrana według workera odblokowuje kampanię');
select is(pg_temp.fallen(1), '[[1, 3], [2, 10]]'::jsonb, 'polegli z wyniku workera');
set local role service_role;
select is((select status || ':' || (result -> 'survivors')::text from public.attack_status(
  '00000000-0000-0000-0000-0000000251a1', pg_temp.id(1))), 'finished:[7, 0]', 'status podaje ocalałych');
select is((select count(*)::int from public.attack_status('00000000-0000-0000-0000-0000000251d1', pg_temp.id(1))), 0,
  'obcy gracz nie widzi wyniku ani ocalałych');
reset role;
delete from private.castle_army_pending;

-- ---- serwer nie policzy: liczy telefon ----
select pg_temp.age_all();
set local role service_role;
select ok(pg_temp.bot(2, 0::smallint) is not null, 'druga wyprawa');
reset role;
update private.settings set value = 'shadow' where key = 'bot_verification_mode';
set local role service_role;
select is(pg_temp.skip(2), false, 'poza enforce liczy telefon');
reset role;
update private.settings set value = 'enforce' where key = 'bot_verification_mode';
update public.attacks set started_at = now() - interval '11 minutes' where id = pg_temp.id(2);
set local role service_role;
select is(pg_temp.skip(2), false, 'po 10 minutach liczy telefon');
reset role;
select is(pg_temp.state(2), 'started:-:false', 'atak bez zmian');
set local role service_role;
select ok(pg_temp.pvp(3, '00000000-0000-0000-0000-0000000251d1', false) is not null, 'atak na gracza bez planu');
select is(pg_temp.skip(3), false, 'bez planu nie ma czego liczyć');
reset role;

-- ---- PvP: worker nie policzył ----
select pg_temp.age_all();
create temp table r0 on commit drop as select pg_temp.rating() as r, pg_temp.games() as g;
set local role service_role;
select ok(pg_temp.pvp(4, '00000000-0000-0000-0000-0000000251d2', true) is not null, 'atak na gracza z planem');
reset role;
-- namiot medyka (oddział 7) i dwa wozy (oddział 8) jadą z armią
update public.attacks set attacker_tent = true, attacker_tent_squad = 7, attacker_wagons = 2, attacker_wagon_squads = '[[8, 2]]'
where id = pg_temp.id(4);
update r0 set r = pg_temp.rating(), g = pg_temp.games();  -- start 4 porzucił atak 3 (przegrana bez planu)
set local role service_role;
select is(pg_temp.skip(4), true, 'atak na gracza pominięty');
reset role;
select pg_temp.kill(4);
select is(pg_temp.state(4), 'abandoned:failed:true', 'worker się poddał');
select ok(pg_temp.rating() = (select r from r0) and pg_temp.games() = (select g from r0), 'ranking bez zmian');
select is(pg_temp.fallen(4), '[[1, 0], [2, 0], [7, 0], [8, 0]]'::jsonb, 'nikt nie poległ, namiot i wozy wracają');

select * from finish();
rollback;
