-- Testy opłaty zaległego utrzymania machin (#1327, ADR 0227, migracja `*_siege_pay.sql`), uruchamiane przez
-- `supabase test db` (pgTAP). Kryteria: bez prośby nic się nie dzieje; za mało złota nic nie zmienia; opłata odejmuje
-- złoto, czyści `siege_unpaid`, wchodzi do budżetu i nie przesuwa doby; powtórzona prośba nie pobiera drugi raz;
-- następny zapis z niższym złotem przechodzi; opłacona machina idzie do ataku; obcy gracz nie opłaci cudzego zamku.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(21);

-- ---- koszt ----
select is(private.siege_unpaid_cost('{"11": 2, "26": 1}', '{"11": 3, "26": 1}'), 5::bigint, '2 × 1 + 1 × 3');
select is(private.siege_unpaid_cost('{"11": 2, "26": 1}', '{"11": 1}'), 1::bigint,
  'machiny, których zamek już nie ma, nie kosztują');
select is(private.siege_unpaid_cost('{}', '{"11": 3}'), 0::bigint, 'wszystko opłacone');

-- ---- gracze i zamki ----
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000132a1'),
  ('00000000-0000-0000-0000-0000000132b1');
update public.players set attack_rating = 53500, defense_rating = 53500, age = 3
where id in ('00000000-0000-0000-0000-0000000132a1', '00000000-0000-0000-0000-0000000132b1');

-- Zamek jak w `siege_upkeep_test.sql`: Dwór 6, badania Tarana i Kota, 2 tarany i Kot, złoto `p_gold`.
create function pg_temp.castle(p_gold integer) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 6, 30, 30, 4, 4]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "A1", "A6"]}'::jsonb,
    'recruitment', '{"squads": [[1, 11, 2], [2, 22, 1]]}'::jsonb,
    'economy', jsonb_build_object('amounts', jsonb_build_array(0, 0, 0, p_gold)))
$$;
grant execute on function pg_temp.castle(integer) to authenticated;
create function pg_temp.push(p_gold integer, p_pay boolean) returns void language sql as $$
  update public.castles set data = pg_temp.castle(p_gold), siege_pay = p_pay
  where player_id = '00000000-0000-0000-0000-0000000132a1'
$$;
grant execute on function pg_temp.push(integer, boolean) to authenticated;
create function pg_temp.state() returns table (gold bigint, paid bigint, unpaid jsonb, applied integer, charged integer,
  pay boolean, at timestamptz)
language sql as $$
  select (c.data -> 'economy' -> 'amounts' ->> 3)::bigint, c.siege_upkeep_paid, c.siege_unpaid, c.loot_applied[4],
    c.siege_upkeep_charged, c.siege_pay, c.siege_upkeep_at
  from public.castles c where c.player_id = '00000000-0000-0000-0000-0000000132a1'
$$;
-- stan wpisany wprost (bez wyzwalaczy): złoto, nieopłacone i godziny od ostatniego naliczenia
create function pg_temp.set_state(p_gold integer, p_unpaid jsonb, p_hours integer) returns void language sql as $$
  update public.castles set data = pg_temp.castle(p_gold), siege_unpaid = p_unpaid,
    siege_upkeep_at = now() - make_interval(hours => p_hours)
  where player_id = '00000000-0000-0000-0000-0000000132a1'
$$;

set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data, economy_credit) values
  ('00000000-0000-0000-0000-0000000132a1', 53, 12, pg_temp.castle(2), '{0, 0, 0, 0}'),
  ('00000000-0000-0000-0000-0000000132b1', 54, 12, pg_temp.castle(50), '{0, 0, 0, 0}');
select pg_temp.set_state(2, '{"11": 2, "22": 1}', 5);
set local session_replication_role = origin;

-- ---- za mało złota ----
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000132a1", "role": "authenticated"}', true);
set local role authenticated;
select lives_ok($$select pg_temp.push(2, true)$$, 'prośba przy 2 złota z 3');
reset role;
select is((select row(gold, paid, unpaid, charged, pay)::text from pg_temp.state()),
  row(2::bigint, 0::bigint, '{"11": 2, "22": 1}'::jsonb, 0, false)::text, 'za mało złota: nic się nie zmienia');

-- ---- zapis bez prośby ----
set local session_replication_role = replica;
select pg_temp.set_state(100, '{"11": 2, "22": 1}', 5);
set local session_replication_role = origin;
set local role authenticated;
select lives_ok($$select pg_temp.push(100, false)$$, 'zwykły zapis ze złotem');
reset role;
select is((select row(gold, unpaid)::text from pg_temp.state()),
  row(100::bigint, '{"11": 2, "22": 1}'::jsonb)::text, 'bez prośby machiny dalej stoją');

-- ---- nieopłacona machina nie idzie, po opłacie idzie ----
set local role service_role;
select throws_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000132a1', null, 0::smallint, '[[22, 1]]', 1)$$,
  'P0001', 'army_siege_unpaid', 'przed opłatą Kot nie idzie');
reset role;

-- ---- obcy gracz nie opłaci cudzego zamku ----
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000132b1", "role": "authenticated"}', true);
set local role authenticated;
select lives_ok($$select pg_temp.push(100, true)$$, 'prośba obcego gracza trafia w 0 wierszy');
reset role;
select is((select row(gold, unpaid)::text from pg_temp.state()),
  row(100::bigint, '{"11": 2, "22": 1}'::jsonb)::text, 'cudzy zamek bez zmian');

-- ---- opłata ----
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000132a1", "role": "authenticated"}', true);
set local role authenticated;
select lives_ok($$select pg_temp.push(100, true)$$, 'opłata');
reset role;
select is((select row(gold, paid, unpaid, applied, charged, pay)::text from pg_temp.state()),
  row(97::bigint, 3::bigint, '{}'::jsonb, -3, 3, false)::text, '3 złota mniej, machiny opłacone, prośba wyzerowana');
select ok((select at from pg_temp.state()) between now() - interval '5 hours 1 minute' and now() - interval '4 hours 59 minutes',
  'licznik doby stoi w miejscu');
select is(private.gold_budget('00000000-0000-0000-0000-0000000132a1', 0), 172::bigint, 'budżet złota: 175 − 3');

-- ---- powtórzona prośba i następny zapis (ciąg zapisów, L1) ----
set local role authenticated;
select lives_ok($$select pg_temp.push(97, true)$$, 'powtórzona prośba, zapis z niższym złotem przechodzi');
reset role;
select is((select row(gold, paid, charged)::text from pg_temp.state()), row(97::bigint, 3::bigint, 0)::text,
  'drugi raz nic nie pobrano');
set local role service_role;
select lives_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000132a1', null, 0::smallint, '[[22, 1]]', 1)$$,
  'po opłacie Kot idzie');
reset role;

-- ---- prośba w zapisie, który nalicza nową dobę: jedna opłata ----
set local session_replication_role = replica;
select pg_temp.set_state(97, '{"22": 1}', 25);
set local session_replication_role = origin;
set local role authenticated;
select lives_ok($$select pg_temp.push(97, true)$$, 'prośba po pełnej dobie');
reset role;
select is((select row(gold, unpaid, charged)::text from pg_temp.state()), row(94::bigint, '{}'::jsonb, 3)::text,
  'nowa doba opłaca wszystko, bez drugiej opłaty');

-- ---- uprawnienia ----
select ok(not has_column_privilege('anon', 'public.castles', 'siege_pay', 'UPDATE'), 'anon nie poprosi o opłatę');
select ok(not has_function_privilege('authenticated', 'private.siege_unpaid_cost(jsonb, jsonb)', 'EXECUTE'),
  'gracz nie woła funkcji kosztu');

select * from finish();
rollback;
