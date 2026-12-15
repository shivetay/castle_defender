-- Testy ochrony nowego gracza (#1124, ADR 0166, migracja `*_newcomer_protection.sql`), pgTAP.
-- Kryteria: 24 h od pierwszego zapisu zamku przez gracza, raz na konto; chroni w doborze i przy starcie ataku; kończy ją
-- atak na gracza, 5. fala samouczka i rezygnacja; atak na bota jej nie kończy; klient nie przedłuży ani nie odnowi
-- ochrony, nie zobaczy i nie ruszy cudzej.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(33);

create temp table test_ids (id uuid primary key) on commit drop;
insert into test_ids values
  ('00000000-0000-0000-0000-0000000166a1'), ('00000000-0000-0000-0000-0000000166b1'),
  ('00000000-0000-0000-0000-0000000166c1'), ('00000000-0000-0000-0000-0000000166d1');
insert into auth.users (id) select id from test_ids;
-- pasmo Elo 60 000, w którym nie ma prawdziwych graczy (jak w match_targets_test.sql)
update public.players set attack_rating = 60000, defense_rating = 60000, age = 0 where id in (select id from test_ids);

create function pg_temp.act_as(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', case when p_id is null then ''
    else jsonb_build_object('sub', p_id, 'role', 'authenticated')::text end, true)
$$;
create function pg_temp.save_castle(p_id uuid) returns void language plpgsql as $$
begin
  perform pg_temp.act_as(p_id);
  insert into public.castles (player_id, map_seed, save_version, data)
  values (p_id, 166, 11, '{"profile": {"castle_name": "Gród"}}');
  perform pg_temp.act_as(null);
end;
$$;
create function pg_temp.until_of(p_id uuid) returns timestamptz language sql as $$
  select n.until from public.newcomer_protection n where n.player_id = p_id
$$;
create function pg_temp.protect(p_id uuid) returns void language sql as $$
  update public.newcomer_protection set until = now() + interval '24 hours' where player_id = p_id
$$;
create function pg_temp.attack(p_from uuid, p_to uuid, p_bot smallint default null) returns void language sql as $$
  insert into public.attacks (attacker_id, defender_id, bot_idx, map_seed, battle_seed, attacker_army, status,
    finished_at, result)
  values (p_from, p_to, p_bot, 1, 1, '[[0, 10]]', 'finished', now(), '{"won": false}')
$$;

-- początek
select pg_temp.act_as('00000000-0000-0000-0000-0000000166b1');
select is(public.newcomer_protection_left(), 86400, 'przed pierwszym zapisem czeka pełne 24 h');
select pg_temp.save_castle('00000000-0000-0000-0000-0000000166b1');
select is(pg_temp.until_of('00000000-0000-0000-0000-0000000166b1'), now() + interval '24 hours',
  'pierwszy zapis zamku daje 24 h');
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000000166a1', 166, 11, '{"profile": {"castle_name": "Gród"}}');
select is(pg_temp.until_of('00000000-0000-0000-0000-0000000166a1'), null, 'zamek założony przez serwer: bez ochrony');
select pg_temp.act_as('00000000-0000-0000-0000-0000000166a1');
select is(public.newcomer_protection_left(), 0, 'zamek bez wiersza ochrony: 0 s');
select pg_temp.act_as(null);

-- dobór i start ataku
select is((select count(*)::int from private.match_candidates('00000000-0000-0000-0000-0000000166a1') c
  where c.id = '00000000-0000-0000-0000-0000000166b1'), 0, 'nowy gracz nie jest celem doboru');
select throws_ok($$select pg_temp.attack('00000000-0000-0000-0000-0000000166a1', '00000000-0000-0000-0000-0000000166b1')$$,
  'P0001', 'target_shielded', 'start ataku na nowego gracza odpada');

-- atak na bota zostawia ochronę, na gracza kończy
select pg_temp.attack('00000000-0000-0000-0000-0000000166b1', null, 0::smallint);
select is(pg_temp.until_of('00000000-0000-0000-0000-0000000166b1'), now() + interval '24 hours',
  'atak na zamek-bota nie kończy ochrony');
select lives_ok($$select pg_temp.attack('00000000-0000-0000-0000-0000000166b1', '00000000-0000-0000-0000-0000000166a1')$$,
  'nowy gracz może zaatakować gracza');
select is(pg_temp.until_of('00000000-0000-0000-0000-0000000166b1'), now(), 'atak na gracza kończy ochronę');
select is((select count(*)::int from private.match_candidates('00000000-0000-0000-0000-0000000166a1') c
  where c.id = '00000000-0000-0000-0000-0000000166b1'), 1, 'po końcu ochrony gracz jest celem');
select lives_ok($$select pg_temp.attack('00000000-0000-0000-0000-0000000166a1', '00000000-0000-0000-0000-0000000166b1')$$,
  'po końcu ochrony można go zaatakować');

-- raz na konto
delete from public.castles where player_id = '00000000-0000-0000-0000-0000000166b1';
select pg_temp.save_castle('00000000-0000-0000-0000-0000000166b1');
select is(pg_temp.until_of('00000000-0000-0000-0000-0000000166b1'), now(), 'nowy zamek nie odnawia ochrony');

-- samouczek
select pg_temp.protect('00000000-0000-0000-0000-0000000166b1');
insert into public.pve_wave_runs (player_id, wave) values
  ('00000000-0000-0000-0000-0000000166b1', 3);
update public.pve_wave_runs set status = 'won', finished_at = now(), reward = '{0, 0, 0, 0}'
where player_id = '00000000-0000-0000-0000-0000000166b1' and wave = 3;
select is(pg_temp.until_of('00000000-0000-0000-0000-0000000166b1'), now() + interval '24 hours', '4. fala: ochrona trwa');
insert into public.pve_wave_runs (player_id, wave) values
  ('00000000-0000-0000-0000-0000000166b1', 4);
update public.pve_wave_runs set status = 'lost', finished_at = now(), reward = '{0, 0, 0, 0}'
where player_id = '00000000-0000-0000-0000-0000000166b1' and wave = 4;
select is(pg_temp.until_of('00000000-0000-0000-0000-0000000166b1'), now() + interval '24 hours',
  'przegrana 5. fala: ochrona trwa');
insert into public.pve_wave_runs (player_id, wave) values
  ('00000000-0000-0000-0000-0000000166b1', 4);
update public.pve_wave_runs set status = 'won', finished_at = now(), reward = '{0, 0, 0, 0}'
where player_id = '00000000-0000-0000-0000-0000000166b1' and wave = 4 and status = 'started';
select is(pg_temp.until_of('00000000-0000-0000-0000-0000000166b1'), now(), 'wygrana 5. fala kończy ochronę');

-- klient: czyta tylko swoje i może tylko skończyć
select pg_temp.save_castle('00000000-0000-0000-0000-0000000166c1');
select pg_temp.protect('00000000-0000-0000-0000-0000000166b1');
select pg_temp.act_as('00000000-0000-0000-0000-0000000166b1');
set local role authenticated;
select is((select count(*)::int from public.newcomer_protection), 1, 'gracz widzi tylko swój wiersz');
select is(public.newcomer_protection_left(), 86400, 'stan własnej ochrony');
select throws_ok($$update public.newcomer_protection set until = now() + interval '1 year'$$, '42501', null,
  'klient nie przedłuży ochrony');
select throws_ok($$delete from public.newcomer_protection$$, '42501', null, 'klient nie skasuje wiersza');
select throws_ok($$update public.newcomer_protection set player_id = '00000000-0000-0000-0000-0000000166d1'$$, '42501', null,
  'klient nie przepisze ochrony na inne konto');
select throws_ok($$insert into public.newcomer_protection (player_id, until)
  values ('00000000-0000-0000-0000-0000000166d1', now())$$, '42501', null, 'klient nie skończy cudzej ochrony wstawieniem');
update public.newcomer_protection set until = now() where player_id = '00000000-0000-0000-0000-0000000166c1';
select lives_ok($$select public.end_newcomer_protection()$$, 'rezygnacja z własnej ochrony');
select is(public.newcomer_protection_left(), 0, 'po rezygnacji 0 s');
select lives_ok($$select public.end_newcomer_protection()$$, 'druga rezygnacja nic nie psuje');
reset role;
select is(pg_temp.until_of('00000000-0000-0000-0000-0000000166c1'), now() + interval '24 hours', 'cudza ochrona nietknięta');

-- rezygnacja przed pierwszym zapisem zamku
select pg_temp.act_as('00000000-0000-0000-0000-0000000166d1');
set local role authenticated;
select throws_ok($$insert into public.newcomer_protection (player_id, until)
  values ('00000000-0000-0000-0000-0000000166d1', now() + interval '1 year')$$, '42501', null,
  'klient nie nada sobie ochrony');
select lives_ok($$select public.end_newcomer_protection()$$, 'rezygnacja bez zamku');
reset role;
select pg_temp.save_castle('00000000-0000-0000-0000-0000000166d1');
select is(pg_temp.until_of('00000000-0000-0000-0000-0000000166d1'), now(), 'zamek po rezygnacji nie dostaje ochrony');

select pg_temp.act_as(null);
set local role anon;
select throws_ok($$select * from public.newcomer_protection$$, '42501', null, 'anon nie czyta');
select throws_ok($$select public.newcomer_protection_left()$$, '42501', null, 'anon nie woła stanu');
select throws_ok($$select public.end_newcomer_protection()$$, '42501', null, 'anon nie woła rezygnacji');
reset role;
set local role service_role;
select lives_ok($$select * from private.match_candidates('00000000-0000-0000-0000-0000000166a1')$$,
  'service_role liczy dobór');
select throws_ok($$update public.newcomer_protection set until = now()$$, '42501', null, 'service_role nie zapisuje');
reset role;

select * from finish();
rollback;
