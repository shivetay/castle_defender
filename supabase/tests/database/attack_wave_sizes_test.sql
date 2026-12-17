-- Testy ataku z 3 i 4 falami (#1147, ADR 0172), uruchamiane przez `supabase test db` (pgTAP). Kryteria: `begin_attack`
-- z `p_waves` przyjmuje 3..4 fale po 1..limit epoki oddziałów, których suma to cała armia, a miejsca, utrzymanie
-- i własność sprawdza dla całej armii; wielkości fal zapisują się przy ataku i wracają w odpowiedzi, jobie workera
-- i powtórce. Taki atak wymaga wersji symulacji po 0.21.0. Gracz kolumny nie widzi.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(25);

-- W1: 10 oddziałów po 3 toporniki (30 sztuk, Dwór 3, Rybak). W2: 4 × 3 toporniki bez budynków (10 miejsc).
-- D: obrońca do powtórki. Wszyscy w epoce I (limit 5 oddziałów na falę); ranking poza pasmem prawdziwych graczy.
create temp table size_ids (id uuid primary key) on commit drop;
insert into size_ids values ('00000000-0000-0000-0000-0000001147a1'), ('00000000-0000-0000-0000-0000001147a2'),
  ('00000000-0000-0000-0000-0000001147d1');
insert into auth.users (id) select id from size_ids;
update public.players set attack_rating = 67100, defense_rating = 67100, age = 0 where id in (select id from size_ids);
update private.settings set value = 'shadow' where key in ('verification_mode', 'bot_verification_mode');
insert into private.sim_versions (version, supported) values (2100, true), (2101, true)
  on conflict (version) do update set supported = true;

insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000001147a1', 11471, 8, jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Cztery fale'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 3, 30, 30, 2, 2], [2, 18, 3, 36, 30, 2, 2], [3, 16, 3, 40, 30, 2, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', jsonb_build_array(1000, 1000, 1000, 100)),
    'research', jsonb_build_object('done', '["A1", "A2", "G18", "G19", "A43", "A7"]'::jsonb),
    'recruitment', jsonb_build_object('squads',
      '[[1, 0, 3], [2, 0, 3], [3, 0, 3], [4, 0, 3], [5, 0, 3], [6, 0, 3], [7, 0, 3], [8, 0, 3], [9, 0, 3], [10, 0, 3]]'::jsonb))),
  ('00000000-0000-0000-0000-0000001147a2', 11472, 8, jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Ciasny'),
    'recruitment', jsonb_build_object('squads', '[[1, 0, 3], [2, 0, 3], [3, 0, 3], [4, 0, 3]]'::jsonb)));

-- `n` oddziałów po jednym toporniku
create function pg_temp.army(n int) returns jsonb language sql as $$
  select jsonb_agg('[0, 1]'::jsonb) from generate_series(1, n)
$$;
-- start na bota 0 gracza W1 (poprzednie ataki odsunięte w czasie): fale z odpowiedzi albo komunikat błędu
create function pg_temp.start(n int, front int, sizes smallint[]) returns text language plpgsql as $$
declare
  r record;
begin
  update public.attacks set started_at = started_at - interval '11 minutes'
  where attacker_id = '00000000-0000-0000-0000-0000001147a1';
  select * into r from public.begin_attack('00000000-0000-0000-0000-0000001147a1', null, 0::smallint, pg_temp.army(n),
    11470, front::smallint, null, sizes);
  return coalesce(r.waves::text, 'null');
exception when others then
  return sqlerrm;
end;
$$;
-- start na bota 0 z planem oddziału `squad` i wersją symulacji `sim`
create function pg_temp.bot(n int, front int, sizes smallint[], squad int, sim int) returns text language plpgsql as $$
declare
  r record;
begin
  update public.attacks set started_at = started_at - interval '11 minutes'
  where attacker_id = '00000000-0000-0000-0000-0000001147a1';
  select * into r from public.begin_bot_attack('00000000-0000-0000-0000-0000001147a1', 0::smallint, pg_temp.army(n),
    11470, jsonb_build_array(jsonb_build_object('squad', squad, 'manoeuvre', 0, 'target', '[-1, -1]'::jsonb,
      'waypoints', '[]'::jsonb, 'start', 0, 'start_value', 0, 'retreat', 0, 'flank_left', true)),
    null, sim, front::smallint, null, sizes);
  return coalesce(r.waves::text, 'null');
exception when others then
  return sqlerrm;
end;
$$;
create function pg_temp.err(q text) returns text language plpgsql as $$
begin
  execute q;
  return 'ok';
exception when others then
  return sqlerrm;
end;
$$;
grant execute on function pg_temp.army(int), pg_temp.start(int, int, smallint[]),
  pg_temp.bot(int, int, smallint[], int, int), pg_temp.err(text) to service_role, authenticated;

set local role service_role;

-- ---- limity w begin_attack ----
select is(pg_temp.start(20, 5, '{5,5,5,5}'), '{5,5,5,5}', '4 pełne fale epoki I');
select is((select a.attacker_waves from public.attacks a
    where a.attacker_id = '00000000-0000-0000-0000-0000001147a1' order by a.started_at desc limit 1),
  '{5,5,5,5}'::smallint[], 'wielkości fal zapisane przy ataku');
select is(pg_temp.start(6, 2, '{2,1,3}'), '{2,1,3}', '3 niepełne fale');
select is(pg_temp.start(10, 5, null), 'null', 'dwie fale bez wielkości: jak dotąd');
select is(pg_temp.start(11, 5, null), 'bad_army', 'ponad dwie fale bez wielkości');
select is(pg_temp.start(21, 5, '{5,5,5,5}'), 'bad_army', 'armia większa niż suma fal');
select is(pg_temp.start(19, 5, '{5,5,5,5}'), 'bad_army', 'armia mniejsza niż suma fal');
select is(pg_temp.start(21, 5, '{5,5,5,5,1}'), 'bad_army', '5 fal');
select is(pg_temp.start(10, 5, '{5,5}'), 'bad_army', 'wielkości tylko od 3 fal');
select is(pg_temp.start(13, 5, '{5,6,2}'), 'bad_army', 'fala ponad limit epoki');
select is(pg_temp.start(8, 5, '{5,0,3}'), 'bad_army', 'pusta fala w środku');
select is(pg_temp.start(8, 5, '{5,-1,4}'), 'bad_army', 'ujemna fala');
select is(pg_temp.start(8, 5, '{5,null,3}'), 'bad_army', 'fala bez liczby');
select is(pg_temp.start(8, 4, '{5,2,1}'), 'bad_army', '1. fala inna niż front');
select is(pg_temp.start(8, null, '{5,2,1}'), 'bad_army', 'wielkości bez frontu');
select is(pg_temp.err($$select * from public.begin_attack('00000000-0000-0000-0000-0000001147a2', null, 0::smallint,
    '[[0, 3], [0, 3], [0, 3], [0, 3]]', 1, 1::smallint, null, '{1,1,1,1}')$$), 'army_over_limit',
  '12 toporników w 4 falach przy 10 miejscach: miejsca liczą się dla wszystkich fal');
select is(pg_temp.err($$select * from public.begin_attack('00000000-0000-0000-0000-0000001147a1', null, 0::smallint,
    '[[0, 10], [0, 10], [0, 10], [0, 10]]', 1, 1::smallint, null, '{1,1,1,1}')$$), 'army_not_owned',
  'więcej toporników niż w zamku: własność liczy się dla wszystkich fal');

-- ---- plan i wersja symulacji ----
select is(pg_temp.bot(6, 2, '{2,1,3}', 1, 2100), 'unsupported_version', 'pack 0.21.0 nie zna 3 fal');
select is(pg_temp.bot(3, 2, null, 1, 2100), 'null', 'dwie fale z packiem 0.21.0 jak dotąd');
select is(pg_temp.bot(6, 2, '{2,1,3}', 3, 2101), 'unsupported_version', 'rozkaz dla 2. fali ze starszym packiem (ADR 0176)');
select is(pg_temp.bot(6, 2, '{2,1,3}', 1, 2101), '{2,1,3}', 'plan 1. fali z nowym packiem');
reset role;

-- ---- worker i powtórka ----
create temp table size_attack on commit drop as
  select a.id from public.attacks a
  where a.attacker_id = '00000000-0000-0000-0000-0000001147a1' and a.attacker_waves is not null and a.sim_version = 2101
  order by a.started_at desc limit 1;
-- porzucony atak z zatwierdzonym planem (#425) wchodzi do kolejki; inne joby czekają
update public.attacks set status = 'abandoned' where id in (select id from size_attack);
update private.attack_verifications set not_before = now() + interval '1 hour';
update private.attack_verifications set not_before = now() - interval '1 minute'
where attack_id in (select id from size_attack);
select is((select private.claim_verification('worker-1147') -> 'waves'), '[2, 1, 3]'::jsonb, 'job workera niesie wielkości fal');

insert into public.attacks (attacker_id, defender_id, map_seed, battle_seed, attacker_army, status, finished_at, result,
    castle_snapshot, defense_snapshot, orders, attacker_techs, attacker_front, attacker_squad_limit, attacker_waves,
    sim_version)
values ('00000000-0000-0000-0000-0000001147a1', '00000000-0000-0000-0000-0000001147d1', 11473, 1, pg_temp.army(6),
  'finished', now(), '{}', '{}', '{}', '[]', '{}', 2, 5, '{2,1,3}', 2101);
select is((select r.waves from public.attacks a,
    lateral public.attack_replay('00000000-0000-0000-0000-0000001147d1', a.id) r
    where a.defender_id = '00000000-0000-0000-0000-0000001147d1'), '{2,1,3}'::smallint[], 'powtórka niesie wielkości fal');

-- ---- gracz nie widzi wielkości fal ani nie woła funkcji ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001147a1", "role": "authenticated"}', true);
select is(pg_temp.err($$select attacker_waves from public.attacks$$),
  'permission denied for table attacks', 'atakujący nie czyta wielkości fal (tylko serwer)');
select is(pg_temp.err($$select * from public.begin_attack('00000000-0000-0000-0000-0000001147a1', null, 0::smallint,
    '[[0, 1], [0, 1], [0, 1]]', 1, 1::smallint, null, '{1,1,1}')$$), 'permission denied for function begin_attack',
  'gracz nie zaczyna ataku z pominięciem Edge Function');
reset role;

select * from finish();
rollback;
