-- Testy drugiego startu ataku (#834, ADR 0110, migracja `*_second_attack_start.sql`), uruchamiane przez
-- `supabase test db` (pgTAP). Kryteria: `launch_attack` przyjmuje drugi start na stronie odsłoniętej zwiadem atakującego
-- z doby i zapisuje go z kluczem `second` w rozkazie; odrzuca drugi start nieodsłonięty (`side_hidden`), równy pierwszej
-- stronie albo spoza 0..3 (`bad_side`), ze starą wersją symulacji (`unsupported_version`), `second` bez drugiego startu
-- i `second` inne niż true (`bad_plan`); `begin_bot_attack` odrzuca `second` (na zamku-bocie jeden start); ponowienie
-- nie zmienia drugiego startu; powtórka i job workera go oddają; gracz nie czyta kolumny i nie woła funkcji. Pierwszy
-- start też wymaga zwiadu (ADR 0232), a obie strony naraz muszą być odsłonięte i różne. Testy
-- biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(22);

-- A atakuje siedem zamków po zwiadzie sukces z obszarem w lewym górnym rogu zamku (północ i zachód odsłonięte).
-- Ranking w paśmie 66 020 (bez prawdziwych graczy).
create temp table second_attacks (tag text primary key, id uuid not null, defender uuid not null) on commit drop;
insert into second_attacks values
  ('open', gen_random_uuid(), '00000000-0000-0000-0000-0000000834b1'),
  ('hidden', gen_random_uuid(), '00000000-0000-0000-0000-0000000834b2'),
  ('same', gen_random_uuid(), '00000000-0000-0000-0000-0000000834b3'),
  ('old_sim', gen_random_uuid(), '00000000-0000-0000-0000-0000000834b4'),
  ('orphan', gen_random_uuid(), '00000000-0000-0000-0000-0000000834b5'),
  ('not_true', gen_random_uuid(), '00000000-0000-0000-0000-0000000834b6'),
  ('range', gen_random_uuid(), '00000000-0000-0000-0000-0000000834b7');
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000834a1');
insert into auth.users (id) select defender from second_attacks;
update public.players set attack_rating = 66020, defense_rating = 66020, age = 0
where id in (select defender from second_attacks) or id = '00000000-0000-0000-0000-0000000834a1';
update private.settings set value = 'shadow' where key in ('verification_mode', 'bot_verification_mode');
insert into private.sim_versions (version, supported) values (1001, true), (1101, true)
  on conflict (version) do update set supported = true;

insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000834a1', 8341, 8, jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Dwa starty'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 3, 30, 30, 2, 2], [2, 18, 3, 36, 30, 2, 2], [3, 16, 1, 40, 30, 2, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', jsonb_build_array(1000, 1000, 1000, 100)),
    'recruitment', jsonb_build_object('squads', '[[1, 0, 3], [2, 0, 3]]'::jsonb)));

-- zwiady A: sukces 20% z obszarem [20, 20, 1, 1] zabudowy [20, 20, 5, 5] (północ 0 i zachód 3)
insert into private.scout_missions (attacker_id, defender_id, duration, trackers, scouts, started_at, ends_at, outcome,
  percent, returned, intel)
select '00000000-0000-0000-0000-0000000834a1', s.defender, 0, 1, 0, now() - interval '1 hour',
  now() - interval '50 minutes', 0, 20, 1, '{"region": [20, 20, 1, 1]}'::jsonb
from second_attacks s;

-- ataki A w toku na dwa oddziały; wstawione bez wyzwalaczy startu, jak po begin_attack
set local session_replication_role = replica;
insert into public.attacks (id, attacker_id, defender_id, map_seed, battle_seed, status, started_at, castle_snapshot,
  defense_snapshot, attacker_army)
select s.id, '00000000-0000-0000-0000-0000000834a1', s.defender, 1, 1, 'started', now(),
  '{"grid": {"buildings": [[1, 21, 1, 20, 20, 5, 5]]}}', '{}', '[[0, 3], [0, 3]]'
from second_attacks s;
set local session_replication_role = origin;

-- plan: oddział 1 bez klucza, oddział 2 z `second` (wartość `second`: JSON)
create function pg_temp.plan(second text) returns jsonb language sql as $$
  select jsonb_build_array(
    '{"squad": 1, "manoeuvre": 0, "target": [-1, -1], "waypoints": [], "start": 0, "start_value": 0, "retreat": 0,
      "flank_left": true}'::jsonb,
    '{"squad": 2, "manoeuvre": 0, "target": [-1, -1], "waypoints": [], "start": 0, "start_value": 0, "retreat": 0,
      "flank_left": true}'::jsonb || case when second is null then '{}'::jsonb
        else jsonb_build_object('second', second::jsonb) end)
$$;
create function pg_temp.launch(tag text, side int, side2 int, second text default 'true', sim int default 1101)
returns text language plpgsql as $$
declare
  r record;
begin
  select * into r from public.launch_attack('00000000-0000-0000-0000-0000000834a1',
    (select s.id from second_attacks s where s.tag = launch.tag), pg_temp.plan(second), null, sim, side::smallint,
    side2::smallint);
  return coalesce(r.side::text, 'null') || '/' || coalesce(r.side2::text, 'null') || '/'
    || coalesce(r.plan -> 1 ->> 'second', '-');
exception when others then
  return sqlerrm;
end;
$$;
create function pg_temp.stored(tag text) returns smallint language sql as $$
  select a.attack_side2 from public.attacks a where a.id = (select s.id from second_attacks s where s.tag = stored.tag)
$$;
grant select on second_attacks to service_role;
grant execute on function pg_temp.plan(text), pg_temp.launch(text, int, int, text, int), pg_temp.stored(text)
  to service_role;

set local role service_role;

-- ---- atak na gracza ----
select is(pg_temp.launch('hidden', null, 2), 'side_hidden', 'drugi start na południu nieodsłoniętym');
select is(pg_temp.stored('hidden'), null::smallint, 'odrzucony drugi start niczego nie zapisuje');
select is(pg_temp.launch('same', 3, 3), 'bad_side', 'drugi start na pierwszej stronie');
select is(pg_temp.launch('same', 2, 0), 'side_hidden', 'pierwszy start nieodsłonięty, drugi odsłonięty');
select is(pg_temp.stored('same'), null::smallint, 'odrzucona para niczego nie zapisuje');
select is(pg_temp.launch('same', 3, 0), '3/0/true', 'oba starty na odsłoniętych stronach');
select is(pg_temp.launch('range', null, 4), 'bad_side', 'drugi start spoza 0..3');
select is(pg_temp.launch('old_sim', null, 0, 'true', 1001), 'unsupported_version', 'drugi start ze starą wersją');
select is(pg_temp.launch('orphan', null, null), 'bad_plan', '`second` bez drugiego startu');
select is(pg_temp.launch('not_true', null, 0, '1'), 'bad_plan', '`second` tylko jako true');
select is(pg_temp.launch('not_true', null, 0, 'false'), 'bad_plan', '`second: false` też odpada');
select is(pg_temp.launch('open', null, 0), 'null/0/true', 'pierwszy start domyślny, drugi na odsłoniętej północy');
select is(pg_temp.stored('open'), 0::smallint, 'drugi start zapisany przy ataku');
select is(pg_temp.launch('open', null, 3), 'null/0/true', 'ponowienie nie zmienia startów');
select is(pg_temp.launch('range', null, null, null), 'null/null/-', 'bez drugiego startu jak dotąd');

-- ---- zamek-bot: `second` odpada ----
create function pg_temp.bot() returns text language plpgsql as $$
declare
  r record;
begin
  select * into r from public.begin_bot_attack('00000000-0000-0000-0000-0000000834a1', 0::smallint,
    '[[0, 3], [0, 3]]', 8340, pg_temp.plan('true'), null, 1101, null, null);
  return 'ok';
exception when others then
  return sqlerrm;
end;
$$;
reset role;
grant execute on function pg_temp.bot() to service_role;
set local role service_role;
select is(pg_temp.bot(), 'bad_plan', 'bot: drugi start nie istnieje');
reset role;

-- ---- powtórka i job workera ----
set local session_replication_role = replica;
update public.attacks set status = 'finished', finished_at = now(), attacker_techs = '{}',
  result = '{"won": false, "percent": 0, "stars": [false, false, false]}', loot = array[0, 0, 0, 0]
where id = (select id from second_attacks where tag = 'open');
set local session_replication_role = origin;
set local role service_role;
select is((select side2 from public.attack_replay('00000000-0000-0000-0000-0000000834b1',
  (select id from second_attacks where tag = 'open'))), 0::smallint, 'powtórka u obrońcy z drugim startem');
reset role;
delete from private.attack_verifications;
insert into private.attack_verifications (attack_id, not_before)
  select id, now() - interval '1 minute' from second_attacks where tag = 'open';
select is((select (private.claim_verification('worker-834') ->> 'side2')::int), 0, 'job workera niesie drugi start');

-- ---- gracz nie czyta drugiego startu i nie woła funkcji ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000834a1"}', true);
select throws_ok($$select attack_side2 from public.attacks$$, '42501', null, 'gracz nie czyta drugiego startu');
select lives_ok($$select id, status from public.attacks$$, 'gracz czyta swoje ataki jak dotąd');
select throws_ok($$select private.check_second_plan('[]', 1, null::smallint)$$, '42501', null,
  'gracz nie woła check_second_plan');
select throws_ok($$select * from public.launch_attack('00000000-0000-0000-0000-0000000834a1', gen_random_uuid(), '[]',
    null, 1101, 0::smallint, 1::smallint)$$, '42501', null, 'gracz nie woła launch_attack');
reset role;

select * from finish();
rollback;
