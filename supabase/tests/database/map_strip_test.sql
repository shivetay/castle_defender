-- Testy mapy z pasem (#1364, ADR 0240, migracja `*_map_strip.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: kratki planu 0..71 od wersji symulacji 3100, wcześniej i bez wersji 0..63 (`bad_plan`); zamek, obrona i zarys
-- zostają w 0..63; `defense_history` oznacza ataki sprzed pasa (`old_map`) i nie rusza `has_replay`; gracz nie woła funkcji
-- serwera. Te same liczby liczy `tests/test_map_strip.gd`. Testy biegną też na projekcie w chmurze, w transakcji, która
-- się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(20);

-- ---- kształt planu ----
select lives_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 1, "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "target": [71, 0], "waypoints": [[0, 71]], "hold": [71, 71]}]', 1)$$, 'cel, trasa i postój na pasie');
select throws_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 1, "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "target": [72, 0], "waypoints": []}]', 1)$$, 'P0001', 'bad_plan', 'cel poza mapą');
select throws_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 1, "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "target": [30, 30], "waypoints": [[0, 72]]}]', 1)$$, 'P0001', 'bad_plan', 'trasa poza mapą');
select throws_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 1, "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "target": [30, 30], "waypoints": [], "hold": [-1, 4]}]', 1)$$, 'P0001', 'bad_plan', 'postój z kratką ujemną');

-- ---- wersja symulacji ----
insert into auth.users (id) values ('00000000-0000-0000-0000-0000001364a1'), ('00000000-0000-0000-0000-0000001364b1');
select lives_ok($$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, orders, sim_version)
    values ('00000000-0000-0000-0000-0000001364a1', 0, 1, 1, 'abandoned', '[[0, 5]]', '[{"squad": 1, "manoeuvre": 1, "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "target": [71, 0], "waypoints": [[0, 71]], "hold": [71, 71]}]', 3100)$$, 'pas od wersji 3100');
select throws_ok($$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, orders, sim_version)
    values ('00000000-0000-0000-0000-0000001364a1', 0, 1, 1, 'abandoned', '[[0, 5]]', '[{"squad": 1, "manoeuvre": 1, "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "target": [64, 0], "waypoints": []}]', 3000)$$, 'P0001', 'bad_plan', 'cel na pasie w starszej wersji');
select throws_ok($$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, orders, sim_version)
    values ('00000000-0000-0000-0000-0000001364a1', 0, 1, 1, 'abandoned', '[[0, 5]]', '[{"squad": 1, "manoeuvre": 1, "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "target": [30, 30], "waypoints": [[5, 5], [0, 64]]}]', 3000)$$, 'P0001', 'bad_plan', 'trasa na pasie w starszej wersji');
select throws_ok($$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, orders, sim_version)
    values ('00000000-0000-0000-0000-0000001364a1', 0, 1, 1, 'abandoned', '[[0, 5]]', '[{"squad": 1, "manoeuvre": 1, "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "target": [30, 30], "waypoints": [], "hold": [64, 9]}]', 3000)$$, 'P0001', 'bad_plan', 'postój na pasie w starszej wersji');
select throws_ok($$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, orders, sim_version)
    values ('00000000-0000-0000-0000-0000001364a1', 0, 1, 1, 'abandoned', '[[0, 5]]', '[{"squad": 1, "manoeuvre": 1, "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "target": [64, 0], "waypoints": []}]', null)$$, 'P0001', 'bad_plan', 'cel na pasie bez wersji');
select lives_ok($$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, orders, sim_version)
    values ('00000000-0000-0000-0000-0000001364a1', 0, 1, 1, 'abandoned', '[[0, 5]]', '[{"squad": 1, "manoeuvre": 1, "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "target": [63, 63], "waypoints": [[0, 63]], "hold": [63, 0]}]', 3000)$$, 'stara mapa w starszej wersji');
select lives_ok($$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, orders, sim_version)
    values ('00000000-0000-0000-0000-0000001364a1', 0, 1, 1, 'abandoned', '[[0, 5]]', '[{"squad": 1, "manoeuvre": 1, "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "target": [-1, -1], "waypoints": []}]', null)$$, 'plan bez celu i bez wersji');
select throws_ok($$update public.attacks set sim_version = 3000 where attacker_id = '00000000-0000-0000-0000-0000001364a1' and sim_version = 3100$$,
  'P0001', 'bad_plan', 'zmiana wersji nie omija limitu');

-- ---- zamek i obrona bez zmian: pas nie ma w nich numerów ----
select ok(private.defense_cell_ok('[63, 63]', false), 'stanowisko w rogu terenu zamku');
select ok(not private.defense_cell_ok('[64, 10]', false), 'stanowisko poza terenem zamku odrzucone');

-- ---- historia obron ----
insert into public.attacks (attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot,
  attacker_army, orders, status, result, loot, started_at, finished_at, sim_version)
select '00000000-0000-0000-0000-0000001364a1', '00000000-0000-0000-0000-0000001364b1', 1, i, '{}', '{}', '[[0, 5]]', '[{"squad": 1}]', 'finished',
  '{"won": true, "percent": 50, "stars": [true, false, false]}', array[0, 0, 0, 0],
  now() - make_interval(hours => i), now() - make_interval(hours => i), (array[3100, 3000, null])[i]
from generate_series(1, 3) as i;
set local role service_role;
create temp table h on commit drop as
  select a.battle_seed, x.old_map, x.has_replay from public.defense_history('00000000-0000-0000-0000-0000001364b1') x join public.attacks a on a.id = x.id;
select is((select old_map from h where battle_seed = 1), false, 'atak z nowej mapy');
select is((select old_map from h where battle_seed = 2), true, 'atak sprzed pasa');
select is((select old_map from h where battle_seed = 3), true, 'atak bez wersji jest sprzed pasa');
select ok((select bool_and(has_replay) from h), 'has_replay bez zmian: stara gra ogląda swoje powtórki');

-- ---- gracz nie woła funkcji serwera ----
reset role;
set local role authenticated;
select throws_ok($$select * from public.defense_history('00000000-0000-0000-0000-0000001364b1')$$, '42501', null, 'gracz nie wywoła defense_history');
select throws_ok($$select private.plan_cell('[1, 1]', 0)$$, '42501', null, 'gracz nie wywoła plan_cell');
reset role;

select * from finish();
rollback;
