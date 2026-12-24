-- Testy ręcznego postoju Ostrzału (#730, ADR 0073, migracja `*_fire_hold.sql`), uruchamiane przez `supabase test db`
-- (pgTAP). Kryteria: `check_plan` przyjmuje `hold` tylko przy manewrze 1 i tylko z kratką 0..71 (mapa z pasem, #1364); plan bez `hold`
-- przechodzi jak dotąd; gracz nie woła funkcji serwera. Te same reguły liczy `tests/test_fire_hold.gd`
-- (AttackPlan.from_server). Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(9);

select lives_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 1, "target": [30, 30], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "hold": [12, 40]}]', 1)$$,
  'check_plan przyjmuje hold przy Ostrzale');
select lives_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 1, "target": [-1, -1], "waypoints": [[5, 5]],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]', 1)$$,
  'Ostrzał bez hold jak dotąd');
select lives_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 1, "target": [30, 30], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "hold": [0, 71]}]', 1)$$,
  'hold na brzegu mapy');
select throws_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 0, "target": [30, 30], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "hold": [12, 40]}]', 1)$$, 'P0001', 'bad_plan',
  'hold przy Szturmie frontalnym odrzucony');
select throws_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 1, "target": [30, 30], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "hold": [-1, -1]}]', 1)$$, 'P0001', 'bad_plan',
  'hold (-1, -1) odrzucony (brak postoju to brak klucza)');
select throws_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 1, "target": [30, 30], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "hold": [12, 72]}]', 1)$$, 'P0001', 'bad_plan',
  'hold poza mapą odrzucony');
select throws_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 1, "target": [30, 30], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "hold": [12.5, 4]}]', 1)$$, 'P0001', 'bad_plan',
  'hold z ułamkiem odrzucony');
select throws_ok($$select private.check_plan('[{"squad": 1, "manoeuvre": 1, "target": [30, 30], "waypoints": [],
    "start": 0, "start_value": 0, "retreat": 0, "flank_left": true, "hold": "12,40"}]', 1)$$, 'P0001', 'bad_plan',
  'hold nie jako tablica odrzucony');

-- ---- gracz nie woła funkcji serwera ----
set local role authenticated;
select throws_ok($$select private.check_plan('[]', 1)$$, '42501', null, 'gracz nie wywoła check_plan');

reset role;

select * from finish();
rollback;
