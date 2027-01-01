-- Testy limitu budynków produkcji i miejsc ponad limit (#1025, ADR 0145, migracja `*_building_limits.sql`),
-- uruchamiane przez `supabase test db` (pgTAP). Kryteria: limit Chaty drwala, Rybaka, Pola i Kamieniołomu 4/6/8/10/12,
-- Magazynu 5/6/7/8/9 w epokach Dworu I–V plus kupione miejsca (najwyżej 4: 300, 800, 1500 i 2500 zł); nowy budynek ponad limit
-- odrzucony, zamek już ponad limitem przechodzi, dopóki liczby nie zwiększa; zakup to wydatek złota w bilansie i w budżecie
-- złota, kupionego miejsca nie da się zdjąć, gracz nie zapisze kolumny serwera, obcy nie zmieni cudzego zamku.
-- Te same liczby liczy `tests/test_building_limit.gd`. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(50);

-- ---- limit z epoki Dworu i kupionych miejsc ----
select is(private.building_count_limit(4, 1, '{}'), 4::bigint, 'Chata drwala, Dwór I.1: 4');
select is(private.building_count_limit(4, 5, '{}'), 4::bigint, 'Dwór I.5: dalej 4');
select is(private.building_count_limit(28, 6, '{}'), 6::bigint, 'Pole, Dwór II.1: 6');
select is(private.building_count_limit(30, 25, '{}'), 12::bigint, 'Kamieniołom, Dwór V.5: 12');
select is(private.building_count_limit(16, 11, '{}'), 8::bigint, 'Rybak, Dwór III.1: 8');
select is(private.building_count_limit(25, 1, '{}'), 5::bigint, 'Magazyn, epoka I: 5');
select is(private.building_count_limit(25, 25, '{}'), 9::bigint, 'Magazyn, epoka V: 9');
select is(private.building_count_limit(4, 1, '{"4": 2}'), 6::bigint, 'dwa kupione miejsca: +2');
select is(private.building_count_limit(4, 1, '{"28": 2}'), 4::bigint, 'miejsca innego rodzaju się nie liczą');
select is(private.building_count_limit(25, 25, '{"25": 4}'), 13::bigint, 'cztery kupione miejsca: Magazyn V 9 + 4');
select is(private.building_count_limit(3, 1, '{}'), null::bigint, 'baszta bez tego limitu');
select is(private.building_slots_gold('{"4": 1, "25": 2}'), 1400::bigint, 'ceny: 300 + (300 + 800)');
select is(private.building_slots_gold('{"3": 2}'), 0::bigint, 'rodzaj bez limitu nic nie kosztuje');
select is(private.building_slots_gold('{"4": 4, "28": 3}'), 7700::bigint, 'ceny rosną: 5100 + 2600');

-- ---- nowy budynek ponad limit ----
-- Zamek z Dworem `p_manor`, `p_huts` Chatami drwala (ostatnia na poziomie `p_last`, 0 = plac budowy).
create function pg_temp.grid(p_manor integer, p_huts integer, p_last integer default 1) returns jsonb language sql as $$
  select jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2))
    || coalesce((select jsonb_agg(jsonb_build_array(10 + i, 4, case when i = p_huts then p_last else 1 end, i * 3, 0, 2, 2)
      order by i) from generate_series(1, p_huts) i), '[]'::jsonb))
$$;
grant execute on function pg_temp.grid(integer, integer, integer) to authenticated;

select ok(private.building_limit_problem(jsonb_build_object('grid', pg_temp.grid(1, 4)),
  jsonb_build_object('grid', pg_temp.grid(1, 5, 0)), '{}'), 'piąta Chata przy Dworze I odrzucona');
select ok(not private.building_limit_problem(jsonb_build_object('grid', pg_temp.grid(1, 4)),
  jsonb_build_object('grid', pg_temp.grid(1, 5, 0)), '{"4": 1}'), 'z kupionym miejscem przechodzi');
select ok(not private.building_limit_problem(jsonb_build_object('grid', pg_temp.grid(6, 4)),
  jsonb_build_object('grid', pg_temp.grid(6, 6, 0)), '{}'), 'Dwór II: 6 Chat przechodzi');
select ok(not private.building_limit_problem(jsonb_build_object('grid', pg_temp.grid(1, 9)),
  jsonb_build_object('grid', pg_temp.grid(1, 9)), '{}'), 'zamek ponad limitem bez nowego budynku przechodzi');
select ok(not private.building_limit_problem(jsonb_build_object('grid', pg_temp.grid(1, 9)),
  jsonb_build_object('grid', pg_temp.grid(1, 8)), '{}'), 'rozbiórka ponad limitem przechodzi');
select ok(private.building_limit_problem(jsonb_build_object('grid', pg_temp.grid(1, 8)),
  jsonb_build_object('grid', pg_temp.grid(1, 9, 0)), '{}'), 'ponowna budowa ponad limit odrzucona');

-- ---- jedna Kasztelania (24) na zamek ----
-- Zamek z `p_n` Kasztelaniami (ostatnia na poziomie `p_last`, 0 = plac budowy). Ruina zostaje w zabudowie ze swoim poziomem.
create function pg_temp.seal(p_n integer, p_last integer default 0) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 2, 2]]'::jsonb
    || coalesce((select jsonb_agg(jsonb_build_array(10 + i, 24, case when i = p_n then p_last else 1 end, i * 3, 0, 2, 2)) from generate_series(1, p_n) i), '[]'::jsonb)),
    'queue', '{"orders": []}'::jsonb, 'research', '{"done": ["O2"]}'::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb)
$$;
grant execute on function pg_temp.seal(integer, integer) to authenticated;
select is(private.building_count_limit(24, 30, '{}'), 1::bigint, 'Kasztelania: jedna też w epoce VI');
select ok(not private.building_limit_problem(pg_temp.seal(0), pg_temp.seal(1), '{}'), 'pierwsza Kasztelania przechodzi');
select ok(private.building_limit_problem(pg_temp.seal(1), pg_temp.seal(2), '{}'), 'druga Kasztelania odrzucona');
select ok(not private.building_limit_problem(pg_temp.seal(2), pg_temp.seal(2), '{}'), 'dwie sprzed limitu przechodzą');
select ok(not private.building_limit_problem(pg_temp.seal(2), pg_temp.seal(1), '{}'), 'rozbiórka nadmiarowej przechodzi');
select ok(private.building_limit_problem(pg_temp.seal(2), pg_temp.seal(3), '{}'), 'trzecia odrzucona');
select ok(not private.building_limit_problem(pg_temp.seal(2, 1), pg_temp.seal(2, 2), '{}'), 'ulepszenie jednej z dwóch przechodzi');
select ok(private.building_limit_problem(pg_temp.seal(1, 1), pg_temp.seal(2), '{}'), 'gotowa albo w ruinie też się liczy');

-- ---- bilans: cena nowych miejsc to wydatek złota ----
select is((select f.spend[4] from private.build_flow('{"queue": {"orders": []}}',
    '{"queue": {"orders": [], "building_slots": {"4": 1}}}') f), 300::bigint, 'pierwsze miejsce: 300 zł w bilansie');
select is((select f.spend[4] from private.build_flow('{"queue": {"orders": [], "building_slots": {"4": 1}}}',
    '{"queue": {"orders": [], "building_slots": {"4": 2, "25": 1}}}') f), 1100::bigint, 'drugie i Magazyn: 800 + 300');
select is((select f.spend[4] from private.build_flow('{"queue": {"orders": [], "building_slots": {"4": 2}}}',
    '{"queue": {"orders": [], "building_slots": {"4": 4}}}') f), 4000::bigint, 'trzecie i czwarte: 1500 + 2500');

-- ---- zapis zamku przez gracza ----
-- A: właściciel z 4 Chatami, B: zamek już ponad limitem (6 Chat), C: nowy gracz, D: jedna Kasztelania, E: dwie sprzed limitu.
insert into auth.users (id) values
  ('00000000-0000-0000-0000-000001025a01'),
  ('00000000-0000-0000-0000-000001025b01'),
  ('00000000-0000-0000-0000-000001025c01'),
  ('00000000-0000-0000-0000-000001025d01'),
  ('00000000-0000-0000-0000-000001025e01');

create function pg_temp.castle(p_huts integer, p_slots jsonb, p_gold integer, p_last integer default 1)
returns jsonb language sql as $$
  select jsonb_build_object('grid', pg_temp.grid(1, p_huts, p_last),
    'queue', jsonb_build_object('orders', '[]'::jsonb, 'building_slots', p_slots),
    'economy', jsonb_build_object('amounts', jsonb_build_array(0, 0, 0, p_gold)))
$$;
grant execute on function pg_temp.castle(integer, jsonb, integer, integer) to authenticated;
create function pg_temp.push(p_huts integer, p_slots jsonb, p_gold integer, p_last integer default 1) returns void
language sql as $$
  update public.castles set data = pg_temp.castle(p_huts, p_slots, p_gold, p_last)
  where player_id = '00000000-0000-0000-0000-000001025a01'
$$;
grant execute on function pg_temp.push(integer, jsonb, integer, integer) to authenticated;

-- Stan wpisany wprost (bez wyzwalaczy): zabudowa nie przeszłaby jednym zapisem sprawdzania czasu budowy, a ten test
-- sprawdza limit i miejsca. Złoto A ma pokrycie z Poborcy (2000 zł).
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data, economy_credit) values
  ('00000000-0000-0000-0000-000001025a01', 77, 12, pg_temp.castle(4, '{}', 1000), '{0, 0, 0, 0}'),
  ('00000000-0000-0000-0000-000001025b01', 78, 12, pg_temp.castle(6, '{}', 0), '{0, 0, 0, 0}'),
  ('00000000-0000-0000-0000-000001025d01', 80, 12, pg_temp.seal(1, 1), '{0, 0, 0, 0}'),
  ('00000000-0000-0000-0000-000001025e01', 81, 12, pg_temp.seal(2, 1), '{0, 0, 0, 0}');
insert into public.castle_tax (player_id, paid) values ('00000000-0000-0000-0000-000001025a01', 2000);
set local session_replication_role = origin;

select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000001025a01", "role": "authenticated"}', true);
set local role authenticated;
select throws_ok($$select pg_temp.push(5, '{}', 1000, 0)$$, 'PT422', 'building_limit', 'piąta Chata bez miejsca odrzucona');
select throws_ok($$select pg_temp.push(4, '{"4": 1}', 1000)$$, 'PT422', 'economy_too_fast',
  'miejsce bez odjęcia 300 zł odrzucone');
select lives_ok($$select pg_temp.push(4, '{"4": 1}', 700)$$, 'miejsce za 300 zł');
reset role;
select is((select c.building_slots from public.castles c where c.player_id = '00000000-0000-0000-0000-000001025a01'),
  '{"4": 1}'::jsonb, 'serwer zapisał kupione miejsce');
select is(private.gold_budget('00000000-0000-0000-0000-000001025a01', 0), 1875::bigint, 'budżet złota: 175 + 2000 − 300');

set local role authenticated;
select lives_ok($$select pg_temp.push(4, '{}', 700)$$, 'zapis bez miejsc przechodzi');
reset role;
select is((select c.data -> 'queue' -> 'building_slots' from public.castles c
    where c.player_id = '00000000-0000-0000-0000-000001025a01'), '{"4": 1}'::jsonb, 'kupionego miejsca nie da się zdjąć');

set local role authenticated;
select throws_ok($$select pg_temp.push(4, '{"3": 1}', 700)$$, 'PT422', 'bad_queue', 'miejsce rodzaju bez limitu odrzucone');
select throws_ok($$select pg_temp.push(4, '{"4": 5}', 700)$$, 'PT422', 'bad_queue', 'piąte miejsce odrzucone');
select throws_ok($$select pg_temp.push(6, '{"4": 1}', 700, 0)$$, 'PT422', 'building_limit',
  'szósta Chata przy limicie 4 + 1 odrzucona');

-- ---- uprawnienia: kolumna serwera, obcy gracz, funkcje ----
select throws_ok($$update public.castles set building_slots = '{"4": 2}'
    where player_id = '00000000-0000-0000-0000-000001025a01'$$, '42501', null, 'gracz nie zapisze building_slots');
select is_empty($$update public.castles set data = pg_temp.castle(6, '{"4": 2}', 0)
  where player_id = '00000000-0000-0000-0000-000001025b01' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.building_count_limit(4, 1, '{}')$$, '42501', null, 'gracz nie woła funkcji serwera');

-- B: zamek sprzed limitu z 6 Chatami przy Dworze I zostaje, rozbiórka przechodzi, nowa Chata ponad limit nie
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000001025b01", "role": "authenticated"}', true);
select lives_ok($$update public.castles set data = pg_temp.castle(5, '{}', 0)
  where player_id = '00000000-0000-0000-0000-000001025b01'$$, 'zamek ponad limitem: rozbiórka przechodzi');
select throws_ok($$update public.castles set data = pg_temp.castle(6, '{}', 0, 0)
  where player_id = '00000000-0000-0000-0000-000001025b01'$$, 'PT422', 'building_limit',
  'zamek ponad limitem: nowa Chata odrzucona');

-- C: nowy zamek z 5 Chatami przy Dworze I
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000001025c01", "role": "authenticated"}', true);
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-000001025c01', 79, 12, pg_temp.castle(5, '{}', 0))$$, 'PT422', 'building_limit',
  'nowy zamek ponad limitem odrzucony');

-- D i E: Kasztelania przez zapis zamku
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000001025d01", "role": "authenticated"}', true);
select throws_ok($$update public.castles set data = pg_temp.seal(2)
  where player_id = '00000000-0000-0000-0000-000001025d01'$$, 'PT422', 'building_limit', 'zapis z drugą Kasztelanią odrzucony');
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000001025e01", "role": "authenticated"}', true);
select throws_ok($$update public.castles set data = pg_temp.seal(3)
  where player_id = '00000000-0000-0000-0000-000001025e01'$$, 'PT422', 'building_limit', 'zapis z trzecią odrzucony');
select lives_ok($$update public.castles set data = pg_temp.seal(1, 1)
  where player_id = '00000000-0000-0000-0000-000001025e01'$$, 'zapis po rozbiórce nadmiarowej przechodzi');
reset role;

select * from finish();
rollback;
