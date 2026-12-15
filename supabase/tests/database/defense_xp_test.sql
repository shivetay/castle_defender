-- Testy PD komendanta za obronę przed graczem (ADR 0163, migracja `*_defense_xp.sql`), pgTAP.
-- Kryteria: odparta obrona daje 40 PD, przegrana 20, raz na atak i dopiero po wejściu skutków (enforce: po workerze);
-- bez komendanta albo z komendantem spoza składu nic; najwyżej 20 obron na dobę; `checked_generals` przepuszcza
-- dokładnie tyle PD, ile przyznał serwer, także na poziomie 2 (PD z PvP) i tylko od początku liczenia zamku; gracz czyta
-- tylko swoje wiersze i niczego nie zapisuje.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(25);

create temp table test_ids (id uuid primary key) on commit drop;
insert into test_ids values
  ('00000000-0000-0000-0000-0000000163a1'), ('00000000-0000-0000-0000-0000000163d1'),
  ('00000000-0000-0000-0000-0000000163d2');
insert into auth.users (id) select id from test_ids;
update public.players set age = 0 where id in (select id from test_ids);
insert into public.castles (player_id, map_seed, save_version, data) select id, 163, 11, '{}' from test_ids;

-- atak a1 na p_defender z komendantem `p_commander` w kopii obrony; generał 0 jest w składzie kopii zamku
create function pg_temp.attack(n int, p_defender uuid, p_commander jsonb) returns uuid language sql as $$
  insert into public.attacks (attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot,
    attacker_army, status, launched_at)
  values ('00000000-0000-0000-0000-0000000163a1', p_defender, 1, n, jsonb_build_object('commander', p_commander),
    '{"generals": {"roster": [{"kind": 0, "level": 1, "xp": 0, "perk": -1}]}}', '[[0, 10]]', 'started', now())
  returning id
$$;
-- koniec ataku; `p_applied` = skutki wchodzą od razu (bez enforce)
create function pg_temp.finish(p uuid, p_won boolean, p_applied boolean default true) returns void language sql as $$
  update public.attacks set status = 'finished', finished_at = now(), loot = array[0, 0, 0, 0],
    result = jsonb_build_object('won', p_won, 'percent', 10, 'stars', jsonb_build_array(false, false, p_won)),
    outcome_applied_at = case when p_applied then now() end
  where id = p
$$;
create function pg_temp.xp(p uuid) returns integer language sql as $$
  select d.xp::integer from public.defense_xp d where d.attack_id = p
$$;
-- PD, które zostają z 300 zadeklarowanych w zapisie d1 na danym poziomie
create function pg_temp.kept(p_level int) returns integer language sql as $$
  select (private.checked_generals('00000000-0000-0000-0000-0000000163d1',
    jsonb_build_object('roster', jsonb_build_array(jsonb_build_object('kind', 0, 'level', p_level, 'xp', 300)),
      'attack', -1, 'pvp_gold', 0), 0) -> 'roster' -> 0 ->> 'xp')::integer
$$;

select is(pg_temp.kept(1), 200, 'bez obron: 200 PD z zapasu na bitwy bez sieci');
select is(pg_temp.kept(2), 0, 'bez obron: od poziomu 2 żadnych PD (nie ma PvP)');

create temp table runs (n int primary key, id uuid) on commit drop;
-- naraz trwa najwyżej jeden atak na obrońcę (attacks_one_started_per_defender), więc ataki idą po kolei
insert into runs values (1, pg_temp.attack(1, '00000000-0000-0000-0000-0000000163d1', '0'));
select is(pg_temp.xp((select id from runs where n = 1)), null, 'atak w toku nie daje PD');
select pg_temp.finish((select id from runs where n = 1), false);
select is(pg_temp.xp((select id from runs where n = 1)), 40, 'odparta obrona: 20 + 20 PD');
select is((select general::integer from public.defense_xp where attack_id = (select id from runs where n = 1)), 0,
  'PD dostaje komendant z kopii obrony');
insert into runs values (2, pg_temp.attack(2, '00000000-0000-0000-0000-0000000163d1', '0'));
select pg_temp.finish((select id from runs where n = 2), true);
select is(pg_temp.xp((select id from runs where n = 2)), 20, 'przegrana obrona: 20 PD');
insert into runs values (3, pg_temp.attack(3, '00000000-0000-0000-0000-0000000163d1', '-1'));
select pg_temp.finish((select id from runs where n = 3), false);
select is(pg_temp.xp((select id from runs where n = 3)), null, 'obrona bez komendanta nic nie daje');
insert into runs values (4, pg_temp.attack(4, '00000000-0000-0000-0000-0000000163d1', '1'));
select pg_temp.finish((select id from runs where n = 4), false);
select is(pg_temp.xp((select id from runs where n = 4)), null, 'komendant spoza składu nic nie dostaje');

-- enforce: PD dopiero, gdy worker policzy skutki
insert into runs values (5, pg_temp.attack(5, '00000000-0000-0000-0000-0000000163d1', '0'));
select pg_temp.finish((select id from runs where n = 5), false, false);
select is(pg_temp.xp((select id from runs where n = 5)), null, 'wynik w weryfikacji jeszcze nie daje PD');
update public.attacks set outcome_applied_at = now() where id = (select id from runs where n = 5);
select is(pg_temp.xp((select id from runs where n = 5)), 40, 'po wejściu skutków PD są');
update public.attacks set outcome_applied_at = null where id = (select id from runs where n = 5);
update public.attacks set outcome_applied_at = now() where id = (select id from runs where n = 5);
select is((select count(*) from public.defense_xp where attack_id = (select id from runs where n = 5)), 1::bigint,
  'jeden atak daje PD raz');

insert into runs values (6, pg_temp.attack(6, '00000000-0000-0000-0000-0000000163d1', '0'));
update public.attacks set status = 'abandoned' where id = (select id from runs where n = 6);
select is(pg_temp.xp((select id from runs where n = 6)), null, 'porzucony atak nic nie daje');

-- granice PD w zapisie: 40 + 20 + 40 = 100 z obron
select is(pg_temp.kept(1), 300, 'poziom 1: 200 + 100 PD z obron');
-- 100 z 300 ogółem idzie na awans na poziom 2, PD z PvP jest 100
select is(pg_temp.kept(2), 100, 'poziom 2: najwyżej tyle PD, ile przyznał serwer za obrony');

-- limit doby: trzy obrony wyżej, siedemnaście dopełnia dwadzieścia, kolejna już nic
do $$
begin
  for n in 101 .. 117 loop
    perform pg_temp.finish(pg_temp.attack(n, '00000000-0000-0000-0000-0000000163d1', '0'), false);
  end loop;
end;
$$;
select is((select count(*) from public.defense_xp where player_id = '00000000-0000-0000-0000-0000000163d1'), 20::bigint,
  '20 obron na dobę daje PD');
select pg_temp.finish(pg_temp.attack(118, '00000000-0000-0000-0000-0000000163d1', '0'), false);
select is((select count(*) from public.defense_xp where player_id = '00000000-0000-0000-0000-0000000163d1'), 20::bigint,
  'najwyżej 20 obron na dobę');
update public.defense_xp set granted_at = now() - interval '25 hours'
where player_id = '00000000-0000-0000-0000-0000000163d1';
insert into runs values (14, pg_temp.attack(14, '00000000-0000-0000-0000-0000000163d1', '0'));
select pg_temp.finish((select id from runs where n = 14), false);
select is(pg_temp.xp((select id from runs where n = 14)), 40, 'po dobie limit się odnawia');

-- reset zamku: PD sprzed resetu znikają
update public.players set castle_reset_at = now() - interval '1 hour' where id = '00000000-0000-0000-0000-0000000163d1';
select is(pg_temp.kept(1), 240, 'po resecie liczy się tylko obrona po nim');
select is((select count(*) from public.defense_xp where player_id = '00000000-0000-0000-0000-0000000163d1'), 1::bigint,
  'nowy zamek nie pobierze PD starego');
-- usunięty atak (retencja albo konto napastnika) nie zabiera obrońcy PD
delete from public.attacks where id = (select id from runs where n = 14);
select is(pg_temp.kept(1), 240, 'po usunięciu ataku PD zostają');

-- uprawnienia
insert into runs values (21, pg_temp.attack(21, '00000000-0000-0000-0000-0000000163d2', '0'));
select pg_temp.finish((select id from runs where n = 21), false);
set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-0000000163d2", "role": "authenticated"}';
select is((select array_agg(d.xp::integer) from public.defense_xp d), array[40], 'gracz widzi tylko swoje PD');
select throws_ok('select attack_id from public.defense_xp', '42501', null, 'gracz nie czyta id ataku');
select throws_ok($$update public.defense_xp set xp = 40$$, '42501', null, 'gracz nie zmienia PD');
select throws_ok($$insert into public.defense_xp (attack_id, player_id, general, xp)
  values (gen_random_uuid(), '00000000-0000-0000-0000-0000000163d2', 0, 40)$$, '42501', null, 'gracz nie dopisuje PD');
reset role;
set local role anon;
select throws_ok('select id from public.defense_xp', '42501', null, 'anon nie ma dostępu');
reset role;

select * from finish();
rollback;
