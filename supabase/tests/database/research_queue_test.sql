-- Testy kolejki badań z miejscami za złoto (#527, ADR 0102, migracja `*_research_queue.sql`), uruchamiane przez
-- `supabase test db` (pgTAP). Kryteria: kształt `research.queue` i `research.extra_slots` (0..4), najwyżej
-- 1 + miejsca czekających, tylko przy badaniu w toku, wymagania już zbadane, bez perków władcy; koszt kolejki
-- w bilansie, zwrot za anulowane czekające (doktryna: najwyższy krok), brak zwrotu za usuniętą zbadaną technologię;
-- ceny miejsc jak w kolejce budowy (jak `tests/test_research_queue.gd`) i złoto z pokryciem pomniejszonym o miejsca.
-- Właściciel dodaje badanie do kolejki w swoim zamku, obcy gracz cudzego nie zmieni, a gracz nie woła funkcji
-- serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(30);

-- ---- kształt ----
select is(private.research_queue('{"research": {"done": []}}'), '{}'::text[], 'zapis bez kolejki: pusta');
select is(private.research_queue('{"research": {"queue": ["O1", "A39"]}}'), '{O1,A39}'::text[], 'kolejność z zapisu');
select is(private.research_queue('{"research": {"queue": ["O1", "O1"]}}'), null::text[], 'powtórka: zły kształt');
select is(private.research_queue('{"research": {"queue": ["XX"]}}'), null::text[], 'nieznany kod: zły kształt');
select is(private.research_extra_slots('{"research": {"extra_slots": 3}}'), 3::bigint, 'miejsca z zapisu');
select is(private.research_extra_slots('{"research": {}}'), 0::bigint, 'bez pola: 0 miejsc');

-- ---- reguły kolejki ----
select is(private.castle_research_problem('{"research": {"done": [], "active": {"code": "A39"}, "queue": ["O1"]}}'),
  null::text, 'jedno czekające bez zakupu przechodzi');
select is(private.castle_research_problem('{"research": {"done": [], "active": {"code": "A39"}, "queue": ["O1", "O2"]}}'),
  'research_queue_full', 'dwa czekające bez zakupu odrzucone');
select is(private.castle_research_problem('{"research": {"done": [], "active": {"code": "A39"}, "queue": ["O1", "O2"],
    "extra_slots": 1}}'), null::text, 'dwa czekające z 1 miejscem przechodzą');
select is(private.castle_research_problem('{"research": {"done": [], "active": {"code": "A39"}, "extra_slots": 5}}'),
  'bad_research_queue', '5 miejsc odrzucone');
select is(private.castle_research_problem('{"research": {"done": [], "queue": ["O1"]}}'),
  'bad_research_queue', 'kolejka bez badania w toku odrzucona');
select is(private.castle_research_problem('{"research": {"done": [], "active": {"code": "O1"}, "queue": ["O1"]}}'),
  'bad_research_queue', 'kod w toku i w kolejce odrzucony');
select is(private.castle_research_problem('{"research": {"done": [], "active": {"code": "O2"}, "queue": ["O3"]}}'),
  'research_locked', 'O3 za trwającym O2 odrzucone: wymagania muszą być zbadane');
select is(private.castle_research_problem('{"research": {"done": [], "active": {"code": "A39"}, "queue": ["A60"]}}'),
  'bad_research_queue', 'perk władcy w kolejce odrzucony');
select is(private.castle_research_problem('{"research": {"done": ["O1"], "active": {"code": "A39"}, "queue": ["O1"]}}'),
  'bad_research_queue', 'zbadana zwykła technologia w kolejce odrzucona');
select is(private.castle_research_problem('{"research": {"done": ["A2"], "active": {"code": "A39"}, "queue": ["A47"]}}'),
  'research_age', 'technologia późniejszej epoki odrzucona');

-- ---- bilans ----
select is(private.research_spend('{"research": {"done": [], "active": {"code": "A39"}}}',
    '{"research": {"done": [], "active": {"code": "A39"}, "queue": ["O1"]}}'),
  '{90, 150, 60, 0}'::bigint[], 'dodanie O1 do kolejki kosztuje jak start');
select is(private.research_spend('{"research": {"done": [], "active": {"code": "A39"}, "queue": ["O1"]}}',
    '{"research": {"done": [], "active": {"code": "A39"}}}'),
  '{-90, -150, -60, 0}'::bigint[], 'anulowanie zwraca koszt O1');
select is(private.research_spend('{"research": {"done": [], "active": {"code": "G1"}, "queue": ["G2"]}}',
    '{"research": {"done": [], "active": {"code": "G1"}}}'),
  '{-160, -80, -80, 0}'::bigint[], 'anulowana doktryna oddaje najwyższy krok (1)');
select is(private.research_spend('{"research": {"done": [], "active": {"code": "G1"}, "queue": ["G2"]}}',
    '{"research": {"done": [], "active": {"code": "G1"}, "queue": ["A2"]}}'),
  '{0, 0, 0, 0}'::bigint[], 'zamiana doktryny w kolejce: krok zwrócony i opłacony');
select is(private.research_spend('{"research": {"done": [], "active": {"code": "A39"}, "queue": ["O1"]}}',
    '{"research": {"done": ["A39"], "active": {"code": "O1"}}}'),
  '{0, 0, 0, 0}'::bigint[], 'start z kolejki nic nie kosztuje');
select is(private.research_spend('{"research": {"done": ["A39"]}}', '{"research": {"done": []}}'),
  '{0, 0, 0, 0}'::bigint[], 'usunięta zbadana technologia bez zwrotu');
select is(private.research_spend('{"research": {"extra_slots": 1}}', '{"research": {"extra_slots": 3}}'),
  '{0, 0, 0, 281}'::bigint[], 'z 1 do 3 miejsc: 125 + 156 zł');
select is(private.castle_economy_problem('00000000-0000-0000-0000-0000000a5271',
    '{"economy": {"amounts": [0, 0, 0, 75]}, "research": {"extra_slots": 1}}', 0), null::text,
  'pokrycie 175 − 100 za miejsce badań: 75 zł przechodzi');
select is(private.castle_economy_problem('00000000-0000-0000-0000-0000000a5271',
    '{"economy": {"amounts": [0, 0, 0, 76]}, "research": {"extra_slots": 1}}', 0), 'gold_unbacked',
  '76 zł przy 1 miejscu badań bez pokrycia');

-- ---- zapis zamku przez gracza: właściciel tak, obcy nie ----
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a5271'),
  ('00000000-0000-0000-0000-0000000a5272');
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a5272', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

-- Zamek z Dworem 1, trwającym A39, kolejką `p_queue` i zapasami `p_wood`/`p_stone`/`p_food`.
create function pg_temp.castle(p_queue jsonb, p_wood integer, p_stone integer, p_food integer) returns jsonb
language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 1, 30, 30, 2, 2]]}'::jsonb,
    'research', jsonb_build_object('done', '[]'::jsonb, 'queue', p_queue,
      'active', '{"code": "A39", "start_ms": 0, "duration_ms": 60000, "cost": [100, 50, 50, 0]}'::jsonb),
    'economy', jsonb_build_object('amounts', jsonb_build_array(p_wood, p_stone, p_food, 0)))
$$;
grant execute on function pg_temp.castle(jsonb, integer, integer, integer) to authenticated;

-- stan początkowy wpisany wprost (bez wyzwalaczy): bilans liczy się od niego
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a5271', 77, 8, pg_temp.castle('[]', 300, 200, 200));
set local session_replication_role = origin;

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a5271", "role": "authenticated"}', true);
select throws_ok($$update public.castles set data = pg_temp.castle('["O1"]', 300, 200, 200)
  where player_id = '00000000-0000-0000-0000-0000000a5271'$$, 'PT422', 'economy_too_fast',
  'kolejka bez zapłaty odrzucona');
select throws_ok($$update public.castles set data = pg_temp.castle('["O1", "O2"]', 100, 100, 100)
  where player_id = '00000000-0000-0000-0000-0000000a5271'$$, 'PT422', 'research_queue_full',
  'drugie czekające bez miejsca odrzucone');
select lives_ok($$update public.castles set data = pg_temp.castle('["O1"]', 210, 50, 140)
  where player_id = '00000000-0000-0000-0000-0000000a5271'$$, 'właściciel dodaje O1 do kolejki za koszt 90/150/60');
select is_empty($$update public.castles set data = pg_temp.castle('["O1"]', 0, 0, 0)
  where player_id = '00000000-0000-0000-0000-0000000a5272' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.research_queue('{}')$$, '42501', null, 'gracz nie wywoła research_queue');
reset role;

select * from finish();
rollback;
