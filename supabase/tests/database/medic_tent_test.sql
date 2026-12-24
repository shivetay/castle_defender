-- Testy Szpitala i namiotu medyka (#642, ADR 0194, migracja `*_medic_tent.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Szpital (rodzaj 63) wymaga U7, stoi od poziomu 11 i jest jeden; namiot (51) za 60 drewna, 25 złota, 4 zioła
-- i 6 opatrunków szkoli tylko on, najwyżej 3 w zamku, poza limitem armii. Atak z namiotem, którego serwer nie widzi
-- w zamku, odpada (`tent_not_owned`), tak samo drugi atak z tym samym namiotem. Wygrana: 25% rannych i namiot wraca;
-- przegrana: 10% i namiot przepada; w enforce liczy się wynik workera, nie telefonu. Gracz nie czyta ani nie zmienia
-- namiotu w `attacks`, nie woła startu ataku wprost i nie zapisze cudzego zamku. Testy biegną też na projekcie
-- w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(71);

-- Zamek epoki III: Dwór III.1, budynki `p_more`, oddziały, towary {towar: ilość} i badania ponad progi epok.
create function pg_temp.castle(p_more jsonb default '[]', p_squads jsonb default '[]', p_goods jsonb default '{}',
    p_techs jsonb default '["U1", "U2", "U3", "U13", "U7", "G2", "G20"]', p_queue jsonb default '[]')
returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Szpital'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 11, 30, 30, 2, 2]]'::jsonb || p_more),
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'queue', jsonb_build_object('orders', p_queue),
    'research', jsonb_build_object('done', '["O1", "G1", "G4", "G6", "A2", "A7", "A43", "G18", "G19", "G30", "G31"]'::jsonb || p_techs),
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts',
      to_jsonb(array(select coalesce((p_goods ->> g::text)::integer, 0) from generate_series(0, 43) g order by g))))
$$;
create function pg_temp.hospital(p_level integer default 11) returns jsonb language sql as $$
  select jsonb_build_array(jsonb_build_array(2, 63, p_level, 10, 10, 2, 2))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb, jsonb, jsonb, jsonb) to authenticated;
grant execute on function pg_temp.hospital(integer) to authenticated;

-- ---- Szpital ----
select is(private.tech_tree() -> 'U7', '[2, ["U2", "U13"]]'::jsonb, 'U7: epoka III, wymaga U2 i U13');
select is(private.research_tech_cost('U7'), '{1440, 1080, 4680, 0}'::bigint[], 'U7: koszt Utrzymania epoki III');
select is(private.build_cost(63, 11), '{3200, 1920, 1280, 0}'::bigint[], 'Szpital III.1: 3200 Dr, 1920 Ka, 1280 Ży, bez złota');
select is(private.build_time_ms(63, 1), 60000::bigint, 'czas poziomu bazowego 60 s');
select is(private.new_building_ms(63, 11), private.build_time_ms(63, 11), 'nowy Szpital: czas samego poziomu 11');
select ok(private.locked_new_building(pg_temp.castle(), pg_temp.castle(pg_temp.hospital(), '[]', '{}', '["U1", "U2", "U3", "U13"]')),
  'bez U7 odrzucony');
select ok(not private.locked_new_building(pg_temp.castle(), pg_temp.castle(pg_temp.hospital())), 'z U7 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle(pg_temp.hospital())), null::text, 'Szpital III.1 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle(pg_temp.hospital(0))), null::text, 'plac budowy przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle(pg_temp.hospital(10))), 'bad_building', 'poziom 10 odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle(pg_temp.hospital() || '[[3, 63, 0, 14, 10, 2, 2]]')), 'bad_building',
  'drugi Szpital odrzucony, także plac budowy');
-- całe zlecenie w bilansie (L22)
create function pg_temp.site() returns jsonb language sql as $$
  select pg_temp.castle(pg_temp.hospital(0), '[]', '{}', '["U1", "U2", "U3", "U13", "U7", "G2", "G20"]',
    '[{"building_id": 2, "kind": 63, "level": 11}]')
$$;
select is((select f.spend from private.build_flow(pg_temp.castle(), pg_temp.site()) f), '{3200, 1920, 1280, 0}'::bigint[],
  'zlecenie: jeden poziom, cały koszt');
select is((select f.spend || f.refund from private.build_flow(pg_temp.site(), pg_temp.castle(pg_temp.hospital())) f),
  '{0, 0, 0, 0, 0, 0, 0, 0}'::bigint[], 'ukończenie niczego nie dolicza');
select is(private.queue_head_ms(pg_temp.site()), private.build_time_ms(63, 11), 'pierwsze zlecenie: czas poziomu 11');

-- ---- namiot w zamku ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (od #624 Strzelec konny 52, od #1254 Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(private.unit_rules() -> 51, '[2, "U7", 63]'::jsonb, 'namiot: epoka III, U7, Szpital');
select is(private.unit_goods_cost(51), '{"42": 4, "43": 6}'::jsonb, '4 zioła i 6 opatrunków');
select is(array[private.unit_carry(51), private.unit_upkeep(51), private.unit_class(51)], '{0, 2, 4}'::integer[],
  'udźwig 0, utrzymanie 2, klasa specjalna');
select is(private.train_ms(51, 1), 600000::bigint, 'szkolenie 10 minut');
select is(private.other_spend(pg_temp.castle(), pg_temp.castle('[]', '[[7, 51, 2]]')), '{120, 0, 0, 50}'::bigint[],
  'bilans zna koszt 2 namiotów: 120 drewna i 50 złota');
select is(private.defense_strength(pg_temp.castle('[]', '[[7, 51, 3]]'), null), 0, 'nie dodaje siły obrony');
select is(private.army_total(pg_temp.castle('[]', '[[1, 0, 10], [7, 51, 3]]')), 10::bigint, 'nie zajmuje miejsca w armii');
select is(private.army_total(jsonb_set(pg_temp.castle('[]', '[[1, 0, 10]]'), '{recruitment,orders}',
  '[{"unit": 51, "building_id": 2}, {"unit": 0, "building_id": 3}]')), 11::bigint, 'szkolony namiot też nie, żołnierz tak');
select is(private.castle_army_problem(pg_temp.castle('[]', '[[7, 51, 3]]')), null::text, '3 namioty przechodzą');
select is(private.castle_army_problem(pg_temp.castle('[]', '[[7, 51, 4]]')), 'bad_army', 'czwarty odrzucony');
select is(private.castle_army_problem(jsonb_set(pg_temp.castle('[]', '[[7, 51, 3]]'), '{recruitment,orders}',
  '[{"unit": 51, "building_id": 2}]')), 'bad_army', 'czwarty w szkoleniu też');
select is(private.castle_army_problem(jsonb_set(pg_temp.castle(), '{scout}', '{"mission": {"units": [[51, 1]]}}')), 'bad_army',
  'namiot nie idzie na zwiad');
select is(private.castle_army_problem(pg_temp.castle('[]', '[[7, 51, 1]]', '{}', '["U1", "U2", "U3", "U13"]')), 'unit_locked', 'bez U7');

-- ---- zapis zamku przez gracza (A) ----
-- Bilans surowców ma własny test (`economy_growth_test.sql`); tu każdy zapis dostaje kredyt bez limitu.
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
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000642a1'), ('00000000-0000-0000-0000-0000000642a2');
update public.players set created_at = now() - interval '200 days', age = 2, attack_rating = 64642, defense_rating = 64642
  where id in ('00000000-0000-0000-0000-0000000642a1', '00000000-0000-0000-0000-0000000642a2');
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000642a1', 77, 8, pg_temp.castle(pg_temp.hospital())),
  ('00000000-0000-0000-0000-0000000642a2', 79, 8, pg_temp.castle(
    pg_temp.hospital() || '[[3, 18, 5, 14, 10, 2, 2], [4, 16, 5, 18, 10, 2, 2]]', '[[1, 0, 10], [2, 0, 10], [7, 51, 2]]'));
update public.players set age = 2 where id = '00000000-0000-0000-0000-0000000642a2';

select pg_temp.server_castle('00000000-0000-0000-0000-0000000642a1', pg_temp.castle(pg_temp.hospital(), '[]', '{"42": 12, "43": 18}'), '0 seconds');
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000642a1", "role": "authenticated"}', true);
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.hospital(), '[[7, 51, 3]]')
  where player_id = '00000000-0000-0000-0000-0000000642a1'$$, 'PT422', 'train_too_fast', '3 namioty od razu odrzucone');
reset role;
select pg_temp.server_castle('00000000-0000-0000-0000-0000000642a1', pg_temp.castle(pg_temp.hospital(), '[]', '{"42": 8, "43": 12}'));
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(pg_temp.hospital(), '[[7, 51, 2]]')
  where player_id = '00000000-0000-0000-0000-0000000642a1'$$, '2 namioty za 8 ziół i 12 opatrunków przechodzą');
reset role;
select pg_temp.server_castle('00000000-0000-0000-0000-0000000642a1', pg_temp.castle(pg_temp.hospital()));
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.hospital(), '[[7, 51, 1]]')
  where player_id = '00000000-0000-0000-0000-0000000642a1'$$, 'PT422', 'unit_no_goods', 'namiot bez towarów odrzucony');
reset role;
select pg_temp.server_castle('00000000-0000-0000-0000-0000000642a1', pg_temp.castle('[]', '[]', '{"42": 4, "43": 6}'));
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[]', '[[7, 51, 1]]')
  where player_id = '00000000-0000-0000-0000-0000000642a1'$$, 'PT422', 'unit_no_building', 'namiot bez Szpitala odrzucony');
select is_empty($$update public.castles set data = pg_temp.castle(pg_temp.hospital(), '[[7, 51, 3]]')
  where player_id = '00000000-0000-0000-0000-0000000642a2' returning player_id$$, 'cudzy zamek: 0 wierszy');
reset role;
select set_config('request.jwt.claims', '', true);

-- ---- atak z namiotem (B atakuje zamek-bota) ----
delete from private.attack_verifications;
update private.settings set value = 'shadow' where key in ('verification_mode', 'bot_verification_mode');
update private.settings set value = '501' where key = 'army_losses_min_sim';
create temp table runs (n int primary key, attack_id uuid) on commit drop;
grant select, insert on runs to service_role;
create function pg_temp.bot(n int, p_tent boolean) returns text language plpgsql as $$
declare
  v uuid;
begin
  select attack_id into v from public.begin_bot_attack('00000000-0000-0000-0000-0000000642a2', 0::smallint, '[[0, 10], [0, 10]]',
    6420 + n, '[{"squad": 1, "manoeuvre": 0, "target": [-1, -1], "waypoints": [], "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]',
    null, 501, p_tent => p_tent);
  insert into runs values (n, v);
  return 'ok';
exception when others then
  return sqlerrm;
end;
$$;
create function pg_temp.id(k int) returns uuid language sql as $$ select attack_id from runs where n = k $$;
grant execute on function pg_temp.id(int) to service_role;
create function pg_temp.finish(k int, p_won boolean, alive jsonb) returns text language sql as $$
  select status from public.end_attack('00000000-0000-0000-0000-0000000642a2', pg_temp.id(k),
    jsonb_build_object('won', p_won, 'percent', case when p_won then 100 else 0 end, 'stars', jsonb_build_array(p_won, p_won, p_won)),
    '[0, 0, 0, 0]', alive);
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
  perform set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000642a2", "role": "authenticated"}', true);
  update public.castles set data = jsonb_set(data, '{recruitment,squads}', p_squads)
    where player_id = '00000000-0000-0000-0000-0000000642a2' returning data -> 'recruitment' -> 'squads' into r;
  perform set_config('request.jwt.claims', '', true);
  return r;
end;
$$;
create function pg_temp.army(p_squads jsonb) returns void language sql as $$
  select pg_temp.server_castle('00000000-0000-0000-0000-0000000642a2', (select jsonb_set(data, '{recruitment,squads}', p_squads)
    from public.castles where player_id = '00000000-0000-0000-0000-0000000642a2'))
$$;

-- wygrana: 25% rannych, namiot wraca
set local role service_role;
select is(pg_temp.bot(1, true), 'ok', 'namiot z zamku jedzie');
select is(pg_temp.finish(1, true, '[6, 0]'), 'finished', 'wygrana przyjęta w shadow');
reset role;
select is((select array[attacker_tent::text, attacker_tent_squad::text] from public.attacks where id = pg_temp.id(1)), '{true,7}'::text[],
  'atak pamięta namiot i jego oddział');
select is(pg_temp.pending(1), '[[1, 3], [2, 8], [7, 0]]'::jsonb, 'wygrana: 25% wraca, w dół, namiot cały');
select is(pg_temp.save('[[1, 0, 10], [2, 0, 10], [7, 51, 2]]'), '[[1, 0, 7], [2, 0, 2], [7, 51, 2]]'::jsonb, 'po zapisie 2 namioty');

-- przegrana: 10% rannych, namiot przepada
select pg_temp.army('[[1, 0, 10], [2, 0, 10], [7, 51, 2]]');
set local role service_role;
select is(pg_temp.bot(2, true), 'ok', 'drugi wyjazd');
select is(pg_temp.finish(2, false, '[6, 0]'), 'finished', 'przegrana przyjęta');
reset role;
select is(pg_temp.pending(2), '[[1, 4], [2, 9], [7, 1]]'::jsonb, 'przegrana: 10% z U2, namiot stracony');
-- L1: dwa zapisy po kolei
select pg_temp.army('[[1, 0, 10], [2, 0, 10], [7, 51, 2]]');
select is(pg_temp.save('[[1, 0, 10], [2, 0, 10], [7, 51, 2]]'), '[[1, 0, 6], [2, 0, 1], [7, 51, 1]]'::jsonb, 'po zapisie został jeden namiot');
select is(pg_temp.save('[[1, 0, 6], [2, 0, 1], [7, 51, 1]]'), '[[1, 0, 6], [2, 0, 1], [7, 51, 1]]'::jsonb, 'drugi zapis nie odejmuje jeszcze raz');

-- oddział namiotu z innym id: strata schodzi z innego oddziału namiotów
select pg_temp.army('[[1, 0, 10], [2, 0, 10], [7, 51, 1]]');
set local role service_role;
select is(pg_temp.bot(3, true), 'ok', 'trzeci wyjazd');
select is(pg_temp.finish(3, false, '[10, 10]'), 'finished', 'przegrana bez poległych');
-- strata czeka na zapis, więc ten sam namiot drugi raz nie pojedzie
select is(pg_temp.bot(4, true), 'tent_not_owned', 'stracony namiot przed zapisem zamku nie jedzie drugi raz');
select is(pg_temp.bot(4, false), 'ok', 'bez namiotu atak idzie');
select is(pg_temp.finish(4, true, '[0, 10]'), 'finished', 'wygrana bez namiotu');
reset role;
select is(pg_temp.pending(4), '[[1, 9], [2, 0]]'::jsonb, 'wygrana bez namiotu: samo 10%, bez wpisu namiotu');
select is(pg_temp.save('[[1, 0, 10], [2, 0, 10], [9, 51, 1]]') -> 2, '[9, 51, 0]'::jsonb, 'zmienione id oddziału nie chowa straty');

-- spreparowany zapis: powtórzone id nie wyśle namiotu, a id namiotu oddane żołnierzom nie chowa straty
select pg_temp.army('[[1, 0, 10], [2, 0, 10], [1, 51, 1]]');
set local role service_role;
select is(pg_temp.bot(8, true), 'castle_invalid', 'zamek z powtórzonym id oddziału nie atakuje');
reset role;
select pg_temp.army('[[1, 0, 10], [2, 0, 10], [7, 51, 1]]');
set local role service_role;
select is(pg_temp.bot(9, true), 'ok', 'wyjazd przed podmianą id');
select is(pg_temp.finish(9, false, '[10, 10]'), 'finished', 'przegrana bez poległych');
reset role;
select is(pg_temp.save('[[1, 0, 10], [7, 0, 10], [9, 51, 1]]'), '[[1, 0, 10], [7, 0, 10], [9, 51, 0]]'::jsonb,
  'strata schodzi z namiotu, nie z żołnierzy o jego id');

-- namiotu nie ma w zamku albo stoi w armii
select pg_temp.army('[[1, 0, 10], [2, 0, 10]]');
set local role service_role;
select is(pg_temp.bot(5, true), 'tent_not_owned', 'bez namiotu w zamku start odpada');
select is((select count(*) from public.attacks where attacker_id = '00000000-0000-0000-0000-0000000642a2' and status = 'started'), 0::bigint,
  'odrzucony start niczego nie zapisał');
select throws_ok($$select * from public.begin_attack('00000000-0000-0000-0000-0000000642a2', null, 0::smallint, '[[51, 1]]', 1)$$,
  'P0001', 'bad_army', 'namiot w armii ataku odrzucony');
reset role;

-- porzucenie na etapie planu zwalnia namiot
select pg_temp.army('[[1, 0, 10], [2, 0, 10], [7, 51, 1]]');
update public.attacks set started_at = started_at - interval '11 minutes' where attacker_id = '00000000-0000-0000-0000-0000000642a2';
set local role service_role;
select lives_ok($$select * from public.begin_attack('00000000-0000-0000-0000-0000000642a2', null, 0::smallint, '[[0, 10]]', 1, p_tent => true)$$,
  'start bez planu, z namiotem');
select is(pg_temp.bot(6, true), 'ok', 'porzucony plan nie blokuje namiotu');
reset role;

-- ---- enforce: liczy się wynik workera, a namiot do rozliczenia jest zajęty ----
update private.settings set value = 'enforce' where key = 'bot_verification_mode';
set local role service_role;
create temp table f6 on commit drop as select pg_temp.finish(6, true, '[6, 0]') as status;
select is((select status from f6), 'verifying', 'wynik czeka na workera');
select is(pg_temp.bot(7, true), 'tent_not_owned', 'jeden namiot nie jedzie w dwóch atakach');
reset role;
select is(pg_temp.pending(6), '[]'::jsonb, 'przed rozliczeniem bez strat');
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
create temp table c6 on commit drop as select pg_temp.v($q$select private.claim_verification('worker-642')$q$) as job;
create temp table r6 on commit drop as select pg_temp.v(format('select private.submit_verification(%L, %L)', pg_temp.id(6),
  '{"won": false, "percent": 0, "stars": [false, false, false], "destroyed_ids": [], "survivors": [6, 0], "ticks": 360, "checksum": 642, "sim_version": 501}')) as status;
select is(pg_temp.pending(6), '[[1, 4], [2, 9], [7, 1]]'::jsonb, 'telefon zgłosił wygraną, worker przegraną: namiot przepada, bez premii');

-- ---- gracz ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000642a2", "role": "authenticated"}', true);
select throws_ok($$select attacker_tent from public.attacks$$, '42501', null, 'gracz nie czyta namiotu ataku');
select throws_ok($$select attacker_tent_squad from public.attacks$$, '42501', null, 'ani jego oddziału');
select throws_ok($$update public.attacks set attacker_tent = true$$, '42501', null, 'i nie zmieni go');
select throws_ok($$select * from public.begin_attack('00000000-0000-0000-0000-0000000642a2', null, 0::smallint, '[[0, 1]]', 1, p_tent => true)$$,
  '42501', null, 'gracz nie woła begin_attack');
select throws_ok($$select * from public.begin_bot_attack('00000000-0000-0000-0000-0000000642a2', 0::smallint, '[[0, 1]]', 1, '[]', null, 501, p_tent => true)$$,
  '42501', null, 'ani begin_bot_attack');
select throws_ok($$select * from public.attack_replay('00000000-0000-0000-0000-0000000642a2', '00000000-0000-0000-0000-0000000642a2')$$,
  '42501', null, 'ani attack_replay');
select throws_ok($$select private.army_paid('{}')$$, '42501', null, 'ani nie woła army_paid');
select throws_ok($$delete from private.castle_army_pending$$, '42501', null, 'ani nie skasuje czekającej straty');
reset role;

select * from finish();
rollback;
