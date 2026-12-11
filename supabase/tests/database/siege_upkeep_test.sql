-- Testy utrzymania machin w złocie (#535, ADR 0146, migracja `*_siege_upkeep.sql`), uruchamiane przez
-- `supabase test db` (pgTAP). Kryteria: stawki małe 1, duże 3, ludzie-inżynierowie 0; w każdej dobie najpierw małe,
-- potem duże, saldo nie schodzi poniżej 0; pierwszy zapis po migracji bez naliczeń wstecz; zapis gracza po pełnych
-- dobach odejmuje złoto, zwraca je w `loot_applied` i pomniejsza budżet złota; najwyżej 7 dób naraz; gracz nie
-- zapisze kolumn serwera, a obcy gracz nie zmieni cudzego zamku; plan ataku z nieopłaconą machiną dostaje
-- `army_siege_unpaid`. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(29);

-- ---- stawki ----
select is(array[private.siege_upkeep_rate(11), private.siege_upkeep_rate(22), private.siege_upkeep_rate(23),
    private.siege_upkeep_rate(24), private.siege_upkeep_rate(36)], array[1, 1, 1, 1, 1],
  'małe: Taran, Kot, Balista, Perriera, Wóz bojowy po 1');
select is(array[private.siege_upkeep_rate(25), private.siege_upkeep_rate(26), private.siege_upkeep_rate(27),
    private.siege_upkeep_rate(33), private.siege_upkeep_rate(34), private.siege_upkeep_rate(35)],
  array[3, 3, 3, 3, 3, 3], 'duże: Mangonela, Trebusz, Wieża, Taraśnica, Kolubryna, Bombarda po 3');
select is(array[private.siege_upkeep_rate(12), private.siege_upkeep_rate(20), private.siege_upkeep_rate(21),
    private.siege_upkeep_rate(28), private.siege_upkeep_rate(0), private.siege_upkeep_rate(15)],
  array[0, 0, 0, 0, 0, 0], 'Kopacz, Cieśla, Drabiniarz, Górnik, piechota i Wóz taborowy nie płacą');

-- ---- machiny z oddziałów ----
select is(private.siege_counts('{"recruitment": {"squads": [[1, 11, 3], [2, 26, 2], [3, 11, 1], [4, 0, 10], [5, 20, 4]]}}'),
  '{"11": 4, "26": 2}'::jsonb, 'sumy machin po rodzaju, bez piechoty i Cieśli');
select is(private.siege_counts('{"recruitment": {"squads": [[1, 11, 0], "zły", [2, 99, 3], [3, 25, 11]]}}'),
  '{}'::jsonb, 'puste, złe i za duże wpisy odpadają');
select is(private.siege_counts('{}'), '{}'::jsonb, 'zapis bez wojska');

-- ---- naliczenie ----
select is((select row(a.charge, a.unpaid)::text from private.siege_accrue('{"11": 2, "26": 1}', 100, 1) a),
  row(5::bigint, '{}'::jsonb)::text, 'jedna doba: 2 × 1 + 1 × 3');
select is((select row(a.charge, a.unpaid)::text from private.siege_accrue('{"11": 2, "26": 1}', 100, 3) a),
  row(15::bigint, '{}'::jsonb)::text, 'trzy doby');
select is((select row(a.charge, a.unpaid)::text from private.siege_accrue('{"26": 1, "11": 2}', 4, 1) a),
  row(2::bigint, '{"26": 1}'::jsonb)::text, 'brak złota: najpierw małe, Trebusz stoi, 2 złota zostaje');
select is((select row(a.charge, a.unpaid)::text from private.siege_accrue('{"11": 2, "26": 1}', 6, 2) a),
  row(6::bigint, '{"11": 1, "26": 1}'::jsonb)::text,
  'doba 1 opłacona (5), w dobie 2 tylko jeden taran; liczy się ostatnia doba');
select is((select row(a.charge, a.unpaid)::text from private.siege_accrue('{"36": 1, "23": 1}', 1, 1) a),
  row(1::bigint, '{"36": 1}'::jsonb)::text, 'w grupie po numerze: Balista przed Wozem bojowym');
select is((select row(a.charge, a.unpaid)::text from private.siege_accrue('{"11": 2}', 0, 0) a),
  row(0::bigint, '{}'::jsonb)::text, 'zero dób nic nie kosztuje');

-- ---- gracze i zamki ----
-- A: właściciel z 2 taranami i Kotem, B: obcy gracz. Ranking w paśmie 53 500 (bez prawdziwych graczy).
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000535a1'),
  ('00000000-0000-0000-0000-0000000535b1');
update public.players set attack_rating = 53500, defense_rating = 53500, age = 3
where id in ('00000000-0000-0000-0000-0000000535a1', '00000000-0000-0000-0000-0000000535b1');

-- Zamek z Dworem 6 (epoka II), badaniami Tarana i Kota (A6), 2 taranami i Kotem oraz złotem `p_gold`. Machiny
-- spoza epoki albo badań dałyby w `begin_attack` odmowę `castle_invalid` przed sprawdzeniem utrzymania.
create function pg_temp.castle(p_gold integer) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 6, 30, 30, 4, 4]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "A1", "A6"]}'::jsonb,
    'recruitment', '{"squads": [[1, 11, 2], [2, 22, 1]]}'::jsonb,
    'economy', jsonb_build_object('amounts', jsonb_build_array(0, 0, 0, p_gold)))
$$;
grant execute on function pg_temp.castle(integer) to authenticated;
create function pg_temp.push(p_gold integer) returns void language sql as $$
  update public.castles set data = pg_temp.castle(p_gold) where player_id = '00000000-0000-0000-0000-0000000535a1'
$$;
grant execute on function pg_temp.push(integer) to authenticated;
create function pg_temp.state() returns table (gold bigint, at timestamptz, paid bigint, unpaid jsonb, applied integer,
  charged integer)
language sql as $$
  select (c.data -> 'economy' -> 'amounts' ->> 3)::bigint, c.siege_upkeep_at, c.siege_upkeep_paid, c.siege_unpaid,
    c.loot_applied[4], c.siege_upkeep_charged
  from public.castles c where c.player_id = '00000000-0000-0000-0000-0000000535a1'
$$;
-- cofa licznik o `p_hours` godzin (bez wyzwalaczy)
create function pg_temp.rewind(p_hours integer) returns void language sql as $$
  update public.castles set siege_upkeep_at = now() - make_interval(hours => p_hours)
  where player_id = '00000000-0000-0000-0000-0000000535a1'
$$;

-- Stan wpisany wprost (bez wyzwalaczy), jak po migracji: bez `siege_upkeep_at`. Zapisy gracza zmieniają potem tylko
-- złoto (o tyle, ile odjął serwer), więc bilans wojska i badań nie startuje.
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data, economy_credit) values
  ('00000000-0000-0000-0000-0000000535a1', 53, 12, pg_temp.castle(100), '{0, 0, 0, 0}'),
  ('00000000-0000-0000-0000-0000000535b1', 54, 12, pg_temp.castle(50), '{0, 0, 0, 0}');
set local session_replication_role = origin;

-- ---- pierwszy zapis po migracji: bez naliczeń wstecz ----
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000535a1", "role": "authenticated"}', true);
set local role authenticated;
select lives_ok($$select pg_temp.push(100)$$, 'pierwszy zapis po migracji');
reset role;
select is((select row(gold, paid, applied)::text from pg_temp.state()), row(100::bigint, 0::bigint, 0)::text,
  'bez opłaty za czas sprzed migracji');
select isnt((select at from pg_temp.state()), null::timestamptz, 'licznik doby wystartował');

-- ---- niepełna doba ----
set local session_replication_role = replica;
select pg_temp.rewind(23);
set local session_replication_role = origin;
set local role authenticated;
select lives_ok($$select pg_temp.push(100)$$, 'zapis po 23 h');
reset role;
select is((select row(gold, paid, charged)::text from pg_temp.state()), row(100::bigint, 0::bigint, 0)::text,
  'niepełna doba nic nie kosztuje');

-- ---- dwie pełne doby ----
set local session_replication_role = replica;
select pg_temp.rewind(49);
set local session_replication_role = origin;
set local role authenticated;
select lives_ok($$select pg_temp.push(100)$$, 'zapis po 49 h');
reset role;
select is((select row(gold, paid, applied, unpaid, charged)::text from pg_temp.state()),
  row(94::bigint, 6::bigint, -6, '{}'::jsonb, 6)::text, 'dwie doby po 3 złota, strata w loot_applied i opłata zapisu');
select ok((select at from pg_temp.state()) between now() - interval '1 hour 1 minute' and now() - interval '59 minutes',
  'licznik przesunięty o pełne doby, reszta godziny zostaje');
select is(private.gold_budget('00000000-0000-0000-0000-0000000535a1', 0), 169::bigint,
  'budżet złota: 175 − 6 za utrzymanie');

-- ---- długa nieobecność i brak złota: najwyżej 7 dób ----
set local session_replication_role = replica;
select pg_temp.rewind(30 * 24);
update public.castles set data = jsonb_set(data, '{economy,amounts,3}', '20')
where player_id = '00000000-0000-0000-0000-0000000535a1';
set local session_replication_role = origin;
set local role authenticated;
select lives_ok($$select pg_temp.push(20)$$, 'zapis po 30 dobach');
reset role;
select is((select row(gold, paid, unpaid)::text from pg_temp.state()),
  row(0::bigint, 26::bigint, '{"22": 1}'::jsonb)::text,
  '7 dób z 30: 6 × 3, w 7. dobie tarany za ostatnie 2 złota, Kot stoi');

-- ---- gracz nie pisze kolumn serwera, obcy nie zmienia cudzego zamku ----
set local role authenticated;
select throws_ok($$update public.castles set siege_upkeep_paid = 0 where player_id = '00000000-0000-0000-0000-0000000535a1'$$,
  '42501', null, 'gracz nie zapisze siege_upkeep_paid');
select throws_ok($$update public.castles set siege_unpaid = '{}' where player_id = '00000000-0000-0000-0000-0000000535a1'$$,
  '42501', null, 'gracz nie zapisze siege_unpaid');
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000535b1", "role": "authenticated"}', true);
update public.castles set data = pg_temp.castle(0) where player_id = '00000000-0000-0000-0000-0000000535a1';
reset role;
select is((select paid from pg_temp.state()), 26::bigint, 'obcy gracz nie zmienił cudzego zamku');

-- ---- start ataku z nieopłaconą machiną ----
-- Kot je 8 Ży/h, 2 tarany 20 przy 20 (`unit_upkeep` ×2 z `*_slower_ages_numbers.sql`): mieszczą się, więc odmowa
-- idzie tylko z utrzymania w złocie
set local role service_role;
select throws_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000535a1', null, 0::smallint, '[[22, 1]]', 1)$$,
  'P0001', 'army_siege_unpaid', 'nieopłacony Kot nie idzie do ataku');
select lives_ok(
  $$select * from public.begin_attack('00000000-0000-0000-0000-0000000535a1', null, 0::smallint, '[[11, 2]]', 1)$$,
  'opłacone tarany idą');
reset role;
select is((select count(*)::int from public.attacks where attacker_id = '00000000-0000-0000-0000-0000000535a1'),
  1, 'odrzucony start niczego nie zapisał');

select * from finish();
rollback;
