-- Testy miejsc kolejki budowy za złoto (#447, ADR 0040, migracja `*_queue_slots.sql`), uruchamiane przez
-- `supabase test db` (pgTAP). Kryteria: ceny 100, 125, 156, 195 (razem 576, jak `tests/test_queue_slots.gd`),
-- `queue.extra_slots` tylko 0..4, zleceń najwyżej 4 + miejsca, zakup bez wydania złota odrzucony, złoto z pokryciem
-- pomniejszonym o kupione miejsca. Właściciel kupuje miejsce w swoim zamku, obcy gracz cudzego nie zmieni, a gracz
-- nie woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(22);

-- ---- ceny ----
select is(private.queue_slots_gold(0), 0::bigint, 'bez miejsc: 0 zł');
select is(private.queue_slots_gold(1), 100::bigint, 'pierwsze miejsce: 100 zł');
select is(private.queue_slots_gold(2), 225::bigint, 'dwa: 100 + 125');
select is(private.queue_slots_gold(4), 576::bigint, 'cztery: 576');
select is(private.queue_extra_slots('{"queue": {"orders": []}}'), 0::bigint, 'zapis bez pola: 0 miejsc');
select is(private.queue_extra_slots('{"queue": {"extra_slots": 3}}'), 3::bigint, 'pole z zapisu');

-- ---- kształt kolejki ----
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 1, 0, 0, 4, 4]]},
    "queue": {"orders": [], "extra_slots": 5}}'), 'bad_queue', '5 miejsc odrzucone');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 1, 0, 0, 4, 4]]},
    "queue": {"orders": [], "extra_slots": 1.5}}'), 'bad_queue', 'ułamek odrzucony');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 1, 0, 0, 4, 4]]},
    "queue": {"orders": [{}, {}, {}, {}, {}]}}'), 'queue_full', '5 zleceń bez miejsc odrzucone');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 1, 0, 0, 4, 4]]},
    "queue": {"orders": [{}, {}, {}, {}, {}], "extra_slots": 1}}'), null::text, '5 zleceń z 1 miejscem przechodzi');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 1, 0, 0, 4, 4]]},
    "queue": {"orders": [{}, {}, {}, {}, {}, {}, {}, {}, {}], "extra_slots": 4}}'), 'queue_full', '9 zleceń przy 4 miejscach odrzucone');

-- ---- bilans i pokrycie złota ----
select is((select f.spend from private.build_flow('{"queue": {"extra_slots": 1}}', '{"queue": {"extra_slots": 3}}') f),
  '{0, 0, 0, 281}'::bigint[], 'z 1 do 3 miejsc: 125 + 156 zł wydatku');
select is((select f.spend from private.build_flow('{"queue": {"extra_slots": 2}}', '{"queue": {"extra_slots": 0}}') f),
  '{0, 0, 0, 0}'::bigint[], 'spadek miejsc nie zwraca złota');
select is(private.castle_economy_problem('00000000-0000-0000-0000-0000000a4471',
    '{"economy": {"amounts": [0, 0, 0, 75]}, "queue": {"extra_slots": 1}}', 0), null::text,
  'pokrycie 175 − 100 za miejsce: 75 zł przechodzi');
select is(private.castle_economy_problem('00000000-0000-0000-0000-0000000a4471',
    '{"economy": {"amounts": [0, 0, 0, 76]}, "queue": {"extra_slots": 1}}', 0), 'gold_unbacked',
  '76 zł przy 1 miejscu bez pokrycia');

-- ---- zapis zamku przez gracza: właściciel tak, obcy nie ----
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a4471'),
  ('00000000-0000-0000-0000-0000000a4472');
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a4472', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

-- Zamek z Dworem 1, kolejką z `p_slots` miejscami i złotem `p_gold`.
create function pg_temp.castle(p_slots integer, p_gold integer) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 1, 30, 30, 2, 2]]}'::jsonb,
    'queue', jsonb_build_object('orders', '[]'::jsonb, 'extra_slots', p_slots),
    'economy', jsonb_build_object('amounts', jsonb_build_array(0, 0, 0, p_gold)))
$$;
grant execute on function pg_temp.castle(integer, integer) to authenticated;

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a4471", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a4471', 77, 8, pg_temp.castle(0, 50))$$, 'gracz zakłada zamek bez miejsc');
reset role;
-- zapas złota 150 wpisany wprost (bez wyzwalaczy): w pokryciu 175, a bilans liczy się od tego stanu
set local session_replication_role = replica;
update public.castles set data = pg_temp.castle(0, 150), economy_credit = '{0, 0, 0, 0}'
  where player_id = '00000000-0000-0000-0000-0000000a4471';
set local session_replication_role = origin;

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a4471", "role": "authenticated"}', true);
select throws_ok($$update public.castles set data = pg_temp.castle(1, 150)
  where player_id = '00000000-0000-0000-0000-0000000a4471'$$, 'PT422', 'economy_too_fast',
  'miejsce bez wydania złota odrzucone');
select throws_ok($$update public.castles set data = pg_temp.castle(5, 150)
  where player_id = '00000000-0000-0000-0000-0000000a4471'$$, 'PT422', 'bad_queue', '5 miejsc odrzucone przy zapisie');
select lives_ok($$update public.castles set data = pg_temp.castle(1, 50)
  where player_id = '00000000-0000-0000-0000-0000000a4471'$$, 'właściciel kupuje miejsce za 100 zł');
select is_empty($$update public.castles set data = pg_temp.castle(4, 0)
  where player_id = '00000000-0000-0000-0000-0000000a4472' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.queue_slots_gold(1)$$, '42501', null, 'gracz nie wywoła queue_slots_gold');
reset role;
select is((select private.queue_extra_slots(c.data) from public.castles c
    where c.player_id = '00000000-0000-0000-0000-0000000a4471'), 1::bigint, 'miejsce zapisane');

select * from finish();
rollback;
