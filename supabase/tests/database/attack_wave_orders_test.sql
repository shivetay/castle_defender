-- Testy rozkazów dla każdej fali ataku (ADR 0176), uruchamiane przez `supabase test db` (pgTAP). Kryteria: plan
-- przyjmuje rozkaz dowolnego oddziału armii, osłona i start po oddziale tylko w tej samej fali (przy 2 i przy 3 falach),
-- rozkaz rezerwy wymaga wersji symulacji po 0.24.1, a pełny plan 4 × 8 oddziałów mieści się w limicie rozmiaru.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(19);

-- W: 10 oddziałów po 3 toporniki (Dwór 3, Rybak), epoka I (limit 5 oddziałów na falę); ranking poza pasmem graczy.
insert into auth.users (id) values ('00000000-0000-0000-0000-0000001740a1');
update public.players set attack_rating = 67200, defense_rating = 67200, age = 0
where id = '00000000-0000-0000-0000-0000001740a1';
update private.settings set value = 'shadow' where key in ('verification_mode', 'bot_verification_mode');
insert into private.sim_versions (version, supported) values (2401, true), (2402, true)
  on conflict (version) do update set supported = true;
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000001740a1', 17401, 8, jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Rozkazy'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 3, 30, 30, 2, 2], [2, 18, 3, 36, 30, 2, 2], [3, 16, 3, 40, 30, 2, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', jsonb_build_array(1000, 1000, 1000, 100)),
    'research', jsonb_build_object('done', '["A1", "A2", "A21", "A38", "G18", "G19", "A43", "A7"]'::jsonb),
    'recruitment', jsonb_build_object('squads',
      '[[1, 0, 3], [2, 0, 3], [3, 0, 3], [4, 0, 3], [5, 0, 3], [6, 0, 3], [7, 0, 3], [8, 0, 3], [9, 0, 3], [10, 0, 3]]'::jsonb)));

-- rozkaz oddziału `squad` ze startem `start`/`val` i dopiskiem `extra`
create function pg_temp.o(squad int, start int default 0, val int default 0, extra jsonb default '{}') returns jsonb
language sql as $$
  select jsonb_build_object('squad', squad, 'manoeuvre', 0, 'target', '[-1, -1]'::jsonb, 'waypoints', '[]'::jsonb,
    'start', start, 'start_value', val, 'retreat', 0, 'flank_left', true) || extra
$$;
-- start na bota 0 z 6 oddziałami: zapisane rozkazy przy ataku równe wysłanym → `ok`, inaczej komunikat błędu
create function pg_temp.bot(front int, sizes smallint[], plan jsonb, sim int default 2402) returns text
language plpgsql as $$
declare
  r record;
begin
  update public.attacks set started_at = started_at - interval '11 minutes'
  where attacker_id = '00000000-0000-0000-0000-0000001740a1';
  select * into r from public.begin_bot_attack('00000000-0000-0000-0000-0000001740a1', 0::smallint,
    (select jsonb_agg('[0, 1]'::jsonb) from generate_series(1, 6)), 17400, plan, null, sim, front::smallint, null, sizes);
  return case when r.plan = plan then 'ok' else 'inny plan' end;
exception when others then
  return sqlerrm;
end;
$$;
-- pełny plan `n` rozkazów: 3 punkty trasy i ręczny postój (największy rozkaz)
create function pg_temp.full_plan(n int) returns jsonb language sql as $$
  select jsonb_agg(pg_temp.o(i, 1, 600, '{"manoeuvre": 1, "target": [63, 63], "waypoints": [[61, 62], [62, 63], [63, 61]],
    "retreat": 70, "hold": [60, 60], "second": true}'::jsonb)) from generate_series(1, n) as i
$$;
create function pg_temp.err(q text) returns text language plpgsql as $$
begin
  execute q;
  return 'ok';
exception when others then
  return sqlerrm;
end;
$$;
grant execute on function pg_temp.o(int, int, int, jsonb), pg_temp.bot(int, smallint[], jsonb, int),
  pg_temp.full_plan(int), pg_temp.err(text) to service_role, authenticated;

set local role service_role;

-- ---- dwie fale: 2 + 4 ----
select is(pg_temp.bot(2, null, jsonb_build_array(pg_temp.o(1), pg_temp.o(3), pg_temp.o(6))), 'ok', 'rozkazy 2. fali');
select is(pg_temp.bot(2, null, jsonb_build_array(pg_temp.o(3))), 'ok', 'sam rozkaz rezerwy');
select is(pg_temp.bot(2, null, jsonb_build_array(pg_temp.o(7))), 'bad_plan', 'oddział spoza armii');
select is(pg_temp.bot(2, null, jsonb_build_array(pg_temp.o(3, 2, 6))), 'ok', 'start po oddziale 2. fali');
select is(pg_temp.bot(2, null, jsonb_build_array(pg_temp.o(3, 2, 1))), 'bad_plan', 'rezerwa czeka na 1. falę');
select is(pg_temp.bot(2, null, jsonb_build_array(pg_temp.o(1, 2, 3))), 'bad_plan', '1. fala czeka na rezerwę');
select is(pg_temp.bot(2, null, jsonb_build_array(pg_temp.o(3, 0, 0, '{"escort": 4}'))), 'ok', 'partner w 2. fali');
select is(pg_temp.bot(2, null, jsonb_build_array(pg_temp.o(3, 0, 0, '{"escort": 1}'))), 'bad_plan', 'partner z 1. fali');

-- ---- trzy fale: 2 + 1 + 3 ----
select is(pg_temp.bot(2, '{2,1,3}', jsonb_build_array(pg_temp.o(3), pg_temp.o(4, 2, 6))), 'ok', 'rozkazy 2. i 3. fali');
select is(pg_temp.bot(2, '{2,1,3}', jsonb_build_array(pg_temp.o(4, 2, 3))), 'bad_plan', '3. fala czeka na 2.');
select is(pg_temp.bot(2, '{2,1,3}', jsonb_build_array(pg_temp.o(3, 2, 4))), 'bad_plan', '2. fala czeka na 3.');
select is(pg_temp.bot(2, '{2,1,3}', jsonb_build_array(pg_temp.o(6, 0, 0, '{"escort": 4}'))), 'ok', 'partner w 3. fali');
select is(pg_temp.bot(2, '{2,1,3}', jsonb_build_array(pg_temp.o(6, 0, 0, '{"escort": 2}'))), 'bad_plan', 'partner z 1. fali przy 3 falach');

-- ---- wersja symulacji ----
select is(pg_temp.bot(2, null, jsonb_build_array(pg_temp.o(3)), 2401), 'unsupported_version', 'pack 0.24.1 nie zna rozkazów rezerw');
select is(pg_temp.bot(2, null, jsonb_build_array(pg_temp.o(1)), 2401), 'ok', 'starszy klient: plan 1. fali jak dotąd');

-- ---- rozmiar planu ----
select is(pg_temp.err($$select private.check_second_plan(pg_temp.full_plan(32), 32, 0::smallint)$$), 'ok', 'pełny plan 4 × 8');
select cmp_ok(pg_column_size(pg_temp.full_plan(32)), '<=', 16384, 'mieści się też w ograniczeniu kolumny');
select is(pg_temp.err($$select private.check_second_plan(pg_temp.full_plan(33), 32, 0::smallint)$$), 'bad_plan',
  'więcej rozkazów niż oddziałów');
reset role;
select ok(not has_function_privilege('authenticated', 'private.attacks_check_plan_front()', 'execute')
  and not has_function_privilege('authenticated', 'private.check_plan(jsonb, integer)', 'execute'),
  'gracz nie woła sprawdzania planu');

select * from finish();
rollback;
