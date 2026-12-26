-- Testy wozów taborowych dołączanych do wyprawy (#1377, ADR 0245, migracja `*_expedition_wagons.sql`), uruchamiane przez
-- `supabase test db` (pgTAP). Kryteria: najwyżej 5 wozów w epoce I i 10 w VI (`bad_wagons`), tylko wozy, które serwer widzi
-- wolne w zamku; dołączone wozy podnoszą limit łupu, po wygranej wracają wszystkie, a po przegranej wszystkie przepadają,
-- także gdy telefon zgłosił wygraną, a worker policzył przegraną. Wozów nie da się wysłać naraz jako oddział i dołączonych.
-- Gracz nie czyta ani nie zmienia wozów w `attacks`. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(41);

-- Zamek epoki III: Dwór III.1, Targ i Rybak z żywnością, oddziały `p_squads`.
create function pg_temp.castle(p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Tabor'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 11, 30, 30, 2, 2], [3, 18, 5, 14, 10, 2, 2], [4, 16, 5, 18, 10, 2, 2]]'::jsonb),
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'queue', jsonb_build_object('orders', '[]'::jsonb),
    'research', jsonb_build_object('done', '["O1", "G1", "G4", "G6", "A2", "A7", "A43", "G18", "G19", "G30", "G31", "U1", "U2", "U3", "U13", "U7", "G2", "G20"]'::jsonb),
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts', to_jsonb(array(select 0 from generate_series(0, 43)))))
$$;
create function pg_temp.economy_free() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' and tg_when = 'BEFORE' then
    new.economy_credit := '{1000000000, 1000000000, 1000000000, 1000000000}';
    return new;
  end if;
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set economy_credit = '{1000000000, 1000000000, 1000000000, 1000000000}',
    hide_credit = '{1000000000, 1000000000, 1000000000, 1000000000}' where player_id = new.player_id;
  perform set_config('session_replication_role', 'origin', true);
  return null;
end;
$$;
create trigger castles_economy_free before insert on public.castles
  for each row execute function pg_temp.economy_free();
create trigger castles_economy_free_after after insert or update of data on public.castles
  for each row execute function pg_temp.economy_free();
-- Serwer ustawia zamek bez wyzwalaczy (stan zaufany), a poprzedni zapis cofa o `p_ago`.
create function pg_temp.server_castle(p_player uuid, p_data jsonb, p_ago interval default '1 hour') returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = p_data, goods_credit = '[]', focus_credit = '{}', train_credit_ms = '{}', updated_at = now() - p_ago
    where player_id = p_player;
  perform set_config('session_replication_role', 'origin', true);
end;
$$;
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000137a1');
update public.players set created_at = now() - interval '200 days', age = 2, attack_rating = 61377, defense_rating = 61377
  where id = '00000000-0000-0000-0000-0000000137a1';
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000137a1', 81, 8, pg_temp.castle('[[1, 0, 10], [2, 0, 10], [7, 15, 4], [8, 15, 5]]'));
update public.players set age = 2 where id = '00000000-0000-0000-0000-0000000137a1';

delete from private.attack_verifications;
update private.settings set value = 'shadow' where key in ('verification_mode', 'bot_verification_mode');
update private.settings set value = '501' where key = 'army_losses_min_sim';
-- fale wymagają wersji co najmniej 1001, a wóz jako oddział odpada od 3000
insert into private.sim_versions (version, supported) values (1001, true), (3000, true)
  on conflict (version) do update set supported = true;
create temp table runs (n int primary key, attack_id uuid) on commit drop;
grant select, insert on runs to service_role;
create function pg_temp.bot(n int, p_wagons integer, p_front smallint default null, p_army jsonb default '[[0, 10], [0, 10]]', p_sim integer default 501) returns text language plpgsql as $$
declare
  v uuid;
begin
  select attack_id into v from public.begin_bot_attack('00000000-0000-0000-0000-0000000137a1', 0::smallint, p_army,
    13770 + n, '[{"squad": 1, "manoeuvre": 0, "target": [-1, -1], "waypoints": [], "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]',
    null, p_sim, p_front, p_wagons => p_wagons::smallint);
  insert into runs values (n, v);
  return 'ok';
exception when others then
  return sqlerrm;
end;
$$;
create function pg_temp.id(k int) returns uuid language sql as $$ select attack_id from runs where n = k $$;
grant execute on function pg_temp.id(int) to service_role;
create function pg_temp.finish(k int, p_won boolean, alive jsonb, p_loot jsonb default '[0, 0, 0, 0]') returns text language sql as $$
  select status from public.end_attack('00000000-0000-0000-0000-0000000137a1', pg_temp.id(k),
    jsonb_build_object('won', p_won, 'percent', case when p_won then 100 else 0 end, 'stars', jsonb_build_array(p_won, p_won, p_won)),
    p_loot, alive);
$$;
create function pg_temp.pending(k int) returns jsonb language sql as $$
  select coalesce(jsonb_agg(jsonb_build_array(squad_id, fallen) order by squad_id), '[]'::jsonb)
  from private.castle_army_pending where attack_id = pg_temp.id(k);
$$;
-- zapis zamku B z telefonu z oddziałami `p_squads`
create function pg_temp.save(p_squads jsonb) returns jsonb language plpgsql as $$
declare
  r jsonb;
begin
  perform set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000137a1", "role": "authenticated"}', true);
  update public.castles set data = jsonb_set(data, '{recruitment,squads}', p_squads)
    where player_id = '00000000-0000-0000-0000-0000000137a1' returning data -> 'recruitment' -> 'squads' into r;
  perform set_config('request.jwt.claims', '', true);
  return r;
end;
$$;
create function pg_temp.army(p_squads jsonb) returns void language sql as $$
  select pg_temp.server_castle('00000000-0000-0000-0000-0000000137a1', (select jsonb_set(data, '{recruitment,squads}', p_squads)
    from public.castles where player_id = '00000000-0000-0000-0000-0000000137a1'))
$$;

-- ---- limit epoki i własność ----
set local role service_role;
select is(pg_temp.bot(1, 8), 'bad_wagons', 'epoka III: 8 wozów to za dużo');
select is(pg_temp.bot(1, 11), 'bad_wagons', '11 wozów w żadnej epoce');
select is(pg_temp.bot(1, -1), 'bad_wagons', 'liczba ujemna odrzucona');
select is(pg_temp.bot(1, 2, null, '[[0, 10], [15, 1]]'), 'bad_army', 'wozy naraz w oddziale i dołączone odrzucone');
select is(pg_temp.bot(1, 0, null, '[[0, 10], [15, 1]]', 3000), 'bad_army', 'od wersji 3000 wóz nie jest oddziałem');
reset role;
update public.players set age = 0 where id = '00000000-0000-0000-0000-0000000137a1';
set local role service_role;
select throws_ok($$select * from public.begin_attack('00000000-0000-0000-0000-0000000137a1', null, 0::smallint, '[[0, 10]]', 1, p_wagons => 6::smallint)$$,
  'P0001', 'bad_wagons', 'epoka I: najwyżej 5 wozów');
reset role;
update public.players set age = 2 where id = '00000000-0000-0000-0000-0000000137a1';
select pg_temp.army('[[1, 0, 10], [2, 0, 10], [7, 15, 2]]');
set local role service_role;
select is(pg_temp.bot(1, 3), 'army_not_owned', 'więcej wozów, niż stoi w zamku, odrzucone');
select is((select count(*) from public.attacks where attacker_id = '00000000-0000-0000-0000-0000000137a1' and status = 'started'), 0::bigint,
  'odrzucony start niczego nie zapisał');
reset role;

-- ---- wygrana: udźwig w łupie, wozy wracają ----
select pg_temp.army('[[1, 0, 10], [2, 0, 10], [7, 15, 4], [8, 15, 5]]');
set local role service_role;
select is(pg_temp.bot(1, 6), 'ok', '6 wozów z dwóch oddziałów jedzie');
reset role;
select is((select attacker_wagon_squads from public.attacks where id = pg_temp.id(1)), '[[7, 4], [8, 2]]'::jsonb,
  'oddziały po kolei jak w zamku');
set local role service_role;
select is(pg_temp.finish(1, true, '[10, 0]'), 'finished', 'wygrana przyjęta');
reset role;
select is(pg_temp.pending(1), '[[1, 0], [2, 9], [7, 0], [8, 0]]'::jsonb, 'wygrana: wozy całe, polegli po leczeniu 10%');
select is(pg_temp.save('[[1, 0, 10], [2, 0, 10], [7, 15, 4], [8, 15, 5]]'), '[[1, 0, 10], [2, 0, 1], [7, 15, 4], [8, 15, 5]]'::jsonb, 'po zapisie wszystkie wozy');

select pg_temp.army('[[1, 0, 10], [2, 0, 10], [7, 15, 4], [8, 15, 5]]');
set local role service_role;
select is(pg_temp.bot(2, 2, 1::smallint, p_sim => 1001), 'ok', '2 wozy przy ataku z rezerwą');
select throws_ok($$select pg_temp.finish(2, true, '[2, 0]', '[50, 50, 11, 0]')$$, 'P0001', 'loot_too_high',
  'ponad 2 × 5 + 2 × 50 odrzucone');
reset role;
select is(private.attack_field_capacity((select a from public.attacks a where a.id = pg_temp.id(2)), '[2, 0]'), 110::bigint,
  'udźwig na polu z wozami');
set local role service_role;
select is(pg_temp.finish(2, true, '[2, 0]', '[50, 50, 10, 0]'), 'finished', 'łup do 110 przechodzi');
reset role;
select is((select loot from public.attacks where id = pg_temp.id(2)), array[50, 50, 10, 0], 'i serwer go nie przycina');

-- ---- przegrana: przepadają wszystkie ----
delete from private.castle_army_pending where player_id = '00000000-0000-0000-0000-0000000137a1';
select pg_temp.army('[[1, 0, 10], [2, 0, 10], [7, 15, 4], [8, 15, 5]]');
set local role service_role;
select is(pg_temp.bot(3, 6), 'ok', 'trzeci wyjazd');
select is(pg_temp.finish(3, false, '[10, 10]'), 'finished', 'przegrana bez poległych');
select is(pg_temp.bot(4, 4), 'wagons_not_owned', 'stracone wozy przed zapisem zamku nie jadą drugi raz');
select is(pg_temp.bot(4, 3), 'ok', 'wolne wozy jadą');
reset role;
select is(pg_temp.pending(3), '[[1, 0], [2, 0], [7, 4], [8, 2]]'::jsonb, 'przegrana: wszystkie 6 stracone, bez leczenia');
select is((select attacker_wagon_squads from public.attacks where id = pg_temp.id(4)), '[[8, 3]]'::jsonb,
  'następny atak bierze wozy, które zostały');
-- L1: dwa zapisy po kolei
select is(pg_temp.save('[[1, 0, 10], [2, 0, 10], [7, 15, 4], [8, 15, 5]]'), '[[1, 0, 10], [2, 0, 10], [7, 15, 0], [8, 15, 3]]'::jsonb, 'po zapisie zostały 3 wozy');
select is(pg_temp.save('[[1, 0, 10], [2, 0, 10], [8, 15, 3]]'), '[[1, 0, 10], [2, 0, 10], [8, 15, 3]]'::jsonb,
  'drugi zapis nie odejmuje jeszcze raz');
set local role service_role;
select is(pg_temp.finish(4, true, '[10, 10]'), 'finished', 'czwarty atak wygrany');
reset role;

-- id oddziału wozów oddane żołnierzom nie chowa straty
delete from private.castle_army_pending where player_id = '00000000-0000-0000-0000-0000000137a1';
select pg_temp.army('[[1, 0, 10], [2, 0, 10], [7, 15, 3]]');
set local role service_role;
select is(pg_temp.bot(5, 2), 'ok', 'wyjazd przed podmianą id');
select is(pg_temp.finish(5, false, '[10, 10]'), 'finished', 'przegrana');
reset role;
select is(pg_temp.save('[[1, 0, 10], [7, 0, 10], [9, 15, 3]]'), '[[1, 0, 10], [7, 0, 10], [9, 15, 1]]'::jsonb,
  'strata schodzi z wozów, nie z żołnierzy o ich id');

-- ---- enforce: liczy się wynik workera ----
update public.attacks set started_at = started_at - interval '11 minutes' where attacker_id = '00000000-0000-0000-0000-0000000137a1';
update private.settings set value = 'enforce' where key = 'bot_verification_mode';
select pg_temp.army('[[1, 0, 10], [2, 0, 10], [7, 15, 4], [8, 15, 3]]');
set local role service_role;
select is(pg_temp.bot(6, 4), 'ok', 'wyjazd w enforce');
create temp table f6 on commit drop as select pg_temp.finish(6, true, '[10, 10]') as status;
select is((select status from f6), 'verifying', 'wynik czeka na workera');
select is(pg_temp.bot(7, 4), 'wagons_not_owned', 'te same wozy nie jadą w dwóch atakach');
reset role;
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
delete from private.attack_verifications where attack_id <> pg_temp.id(6);
create temp table c6 on commit drop as select pg_temp.v($q$select private.claim_verification('worker-1377')$q$) as job;
create temp table r6 on commit drop as select pg_temp.v(format('select private.submit_verification(%L, %L)', pg_temp.id(6),
  '{"won": false, "percent": 0, "stars": [false, false, false], "destroyed_ids": [], "survivors": [10, 10], "ticks": 360, "checksum": 1377, "sim_version": 501}')) as status;
select is(pg_temp.pending(6), '[[1, 0], [2, 0], [7, 4]]'::jsonb, 'telefon zgłosił wygraną, worker przegraną: wozy przepadają');

-- łup z wyniku workera: 2 × 5 + 50 unoszą ocaleli i jeden wóz
delete from private.castle_army_pending where player_id = '00000000-0000-0000-0000-0000000137a1';
select pg_temp.army('[[1, 0, 10], [2, 0, 10], [7, 15, 4]]');
set local role service_role;
select is(pg_temp.bot(8, 1), 'ok', 'jeden wóz');
reset role;
select ok((select sum(l) from unnest(private.attack_loot((select a from public.attacks a where a.id = pg_temp.id(8)), true, 100, '[2, 0]')) l)
  between 50 and 60, 'limit łupu workera to 60, z wozem');

-- ---- gracz ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000137a1", "role": "authenticated"}', true);
select throws_ok($$select attacker_wagons from public.attacks$$, '42501', null, 'gracz nie czyta wozów ataku');
select throws_ok($$select attacker_wagon_squads from public.attacks$$, '42501', null, 'ani ich oddziałów');
select throws_ok($$update public.attacks set attacker_wagons = 0, attacker_wagon_squads = null$$, '42501', null, 'i nie zmieni ich');
select throws_ok($$select * from public.begin_attack('00000000-0000-0000-0000-0000000137a1', null, 0::smallint, '[[0, 1]]', 1, p_wagons => 1::smallint)$$,
  '42501', null, 'gracz nie woła begin_attack');
select throws_ok($$select * from public.begin_bot_attack('00000000-0000-0000-0000-0000000137a1', 0::smallint, '[[0, 1]]', 1, '[]', null, 501, p_wagons => 1::smallint)$$,
  '42501', null, 'ani begin_bot_attack');
reset role;

select * from finish();
rollback;
