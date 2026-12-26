-- Testy zaopatrzenia armii (#1376, ADR 0243, migracja `*_army_supply.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: schodzi tylko nadwyżka ponad 300; bez zgody (`goods.supply`, starsza gra) nic nie schodzi; raz na dobę
-- i najwyżej jedna doba; ciąg zapisów po naliczeniu przechodzi, a zapis z towarami sprzed naliczenia odpada; premia skraca
-- szkolenie; klient nie ustawi premii sam; obcy gracz nie zmieni cudzego zamku.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(30);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000001376a1'),
  ('00000000-0000-0000-0000-0000001376b1');
update public.players set attack_rating = 137600, defense_rating = 137600, age = 1
where id in ('00000000-0000-0000-0000-0000001376a1', '00000000-0000-0000-0000-0000001376b1');

-- Zapas 49 towarów z podanymi sztukami, np. {"17": 1000}.
create function pg_temp.stock(p_goods jsonb) returns jsonb language sql as $$
  select jsonb_agg(coalesce((p_goods ->> i::text)::integer, 0) order by i) from generate_series(0, 48) i
$$;
-- Zamek epoki II (Dwór `p_manor`), Kwatery 1. `p_supply` null: starsza gra bez pola.
create function pg_temp.castle(p_goods jsonb, p_supply boolean, p_squads jsonb, p_food integer default 900,
  p_manor integer default 6) returns jsonb language sql as $$
  select jsonb_build_object(
    'grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 4, 4),
      '[2, 18, 1, 50, 50, 3, 3]'::jsonb)),
    'research', '{"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "A1", "A6"]}'::jsonb,
    'recruitment', jsonb_build_object('squads', p_squads),
    'goods', jsonb_build_object('amounts', pg_temp.stock(p_goods))
      || case when p_supply is null then '{}'::jsonb else jsonb_build_object('supply', p_supply) end,
    'economy', jsonb_build_object('amounts', jsonb_build_array(300, 300, p_food, 50)))
$$;
-- 20 Łuczników, 10 Jeźdźców i 2 Tarany: na dobę 10 łuków (15), 300 strzał (17) i 5 siodeł (18), bez koni i bez Tarana.
create function pg_temp.army() returns jsonb language sql as
  $$select '[[1, 2, 10], [2, 2, 10], [3, 6, 10], [4, 11, 2]]'::jsonb$$;
create function pg_temp.push(p_data jsonb) returns void language sql as $$
  update public.castles set data = p_data where player_id = '00000000-0000-0000-0000-0000001376a1'
$$;
grant execute on function pg_temp.stock(jsonb), pg_temp.castle(jsonb, boolean, jsonb, integer, integer), pg_temp.army(),
  pg_temp.push(jsonb) to authenticated;
-- stan wpisany wprost, bez wyzwalaczy: godziny od naliczenia (null: nigdy), koniec premii i sekundy od zapisu
create function pg_temp.set_state(p_data jsonb, p_hours integer, p_until timestamptz default null,
  p_saved_s integer default 60) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = p_data, supply_at = now() - make_interval(hours => p_hours), supplied_until = p_until,
    updated_at = now() - make_interval(secs => p_saved_s), train_credit_ms = '{}', goods_credit = '[]'
  where player_id = '00000000-0000-0000-0000-0000001376a1';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;
-- [łuki, strzały, siodła, konie], zużyte, ms premii
create function pg_temp.state() returns text language sql as $$
  select row(c.data -> 'goods' -> 'amounts' -> 15, c.data -> 'goods' -> 'amounts' -> 17,
    c.data -> 'goods' -> 'amounts' -> 18, c.data -> 'goods' -> 'amounts' -> 21, c.supply_applied, c.supply_left_ms)::text
  from public.castles c where c.player_id = '00000000-0000-0000-0000-0000001376a1'
$$;

-- ---- zapotrzebowanie i nadwyżka ----
select is(private.supply_demand(pg_temp.castle('{}', true, pg_temp.army())),
  '{"15": 10, "17": 300, "18": 5}'::jsonb, 'połowa kosztu szkolenia, bez koni i bez machin');
select is(private.supply_demand(pg_temp.castle('{}', true, '[[1, 0, 1]]')), '{}'::jsonb, 'jedna jednostka: zaokrąglone w dół');
select is(private.supply_demand('{}'), '{}'::jsonb, 'zamek bez wojska');
select is((select row(t.taken, t.supplied)::text from private.supply_take('{"0": 100}', '[340]') t),
  row('{"0": 40}'::jsonb, false)::text, 'schodzi tylko ponad 300, a 40% pokrycia to za mało');
select is((select row(t.taken, t.supplied)::text from private.supply_take('{"0": 100}', '[350]') t),
  row('{"0": 50}'::jsonb, true)::text, 'połowa pokrycia daje premię');
select is((select row(t.taken, t.supplied)::text from private.supply_take('{}', '[1000]') t),
  row('{}'::jsonb, false)::text, 'armia bez kosztu w towarach nie ma premii');

set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000001376a1', 1376, 12, pg_temp.castle('{}', true, pg_temp.army())),
  ('00000000-0000-0000-0000-0000001376b1', 1377, 12, pg_temp.castle('{}', true, pg_temp.army()));
set local session_replication_role = origin;
create temp table t_stock as select '{"15": 305, "17": 1000, "18": 100, "21": 900}'::jsonb as full_stock,
  '{"15": 300, "17": 700, "18": 100, "21": 900}'::jsonb as after_stock;
grant select on t_stock to authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001376a1", "role": "authenticated"}', true);

-- ---- pierwszy zapis po migracji: bez naliczeń wstecz ----
select pg_temp.set_state(pg_temp.castle(full_stock, true, pg_temp.army()), null) from t_stock;
set local role authenticated;
select lives_ok($$select pg_temp.push(pg_temp.castle(full_stock, true, pg_temp.army())) from t_stock$$, 'pierwszy zapis');
reset role;
select is(pg_temp.state(), row('305'::jsonb, '1000'::jsonb, '100'::jsonb, '900'::jsonb, '{}'::jsonb, 0)::text, 'nic nie schodzi');

-- ---- starsza gra i wyłączony przełącznik ----
select pg_temp.set_state(pg_temp.castle(full_stock, null, pg_temp.army()), 30) from t_stock;
set local role authenticated;
select lives_ok($$select pg_temp.push(pg_temp.castle(full_stock, null, pg_temp.army())) from t_stock$$, 'zapis starszej gry');
reset role;
select is(pg_temp.state(), row('305'::jsonb, '1000'::jsonb, '100'::jsonb, '900'::jsonb, '{}'::jsonb, 0)::text,
  'starsza gra nic nie traci');
select pg_temp.set_state(pg_temp.castle(full_stock, false, pg_temp.army()), 30) from t_stock;
set local role authenticated;
select lives_ok($$select pg_temp.push(pg_temp.castle(full_stock, false, pg_temp.army())) from t_stock$$, 'zapis z wyłączonym');
reset role;
select is(pg_temp.state(), row('305'::jsonb, '1000'::jsonb, '100'::jsonb, '900'::jsonb, '{}'::jsonb, 0)::text,
  'wyłączone nic nie zużywa');

set local role authenticated;
select throws_ok($$select pg_temp.push(jsonb_set(pg_temp.castle(full_stock, true, pg_temp.army()), '{goods,supply}',
    '{"x": 1}')) from t_stock$$, 'PT422', 'bad_goods', 'przełącznik to tylko true albo false');
reset role;

-- ---- przed upływem doby ----
select pg_temp.set_state(pg_temp.castle(full_stock, true, pg_temp.army()), 23) from t_stock;
set local role authenticated;
select lives_ok($$select pg_temp.push(pg_temp.castle(full_stock, true, pg_temp.army())) from t_stock$$, 'zapis po 23 godzinach');
reset role;
select is(pg_temp.state(), row('305'::jsonb, '1000'::jsonb, '100'::jsonb, '900'::jsonb, '{}'::jsonb, 0)::text, 'doba jeszcze trwa');

-- ---- po pięciu dobach schodzi jedna ----
select pg_temp.set_state(pg_temp.castle(full_stock, true, pg_temp.army()), 120) from t_stock;
set local role authenticated;
select lives_ok($$select pg_temp.push(pg_temp.castle(full_stock, true, pg_temp.army())) from t_stock$$, 'zapis po 5 dobach');
reset role;
select is(pg_temp.state(),
  row('300'::jsonb, '700'::jsonb, '100'::jsonb, '900'::jsonb, '{"15": 5, "17": 300}'::jsonb, 86400000)::text,
  'jedna doba, tylko nadwyżki, konie zostają, premia na 24 godziny');

-- ---- ciąg zapisów po naliczeniu (L1) ----
set local role authenticated;
select lives_ok($$select pg_temp.push(pg_temp.castle(after_stock, true, pg_temp.army())) from t_stock$$,
  'następny zapis z odjętymi towarami przechodzi');
select throws_ok($$select pg_temp.push(pg_temp.castle(full_stock, true, pg_temp.army())) from t_stock$$,
  'PT422', 'goods_too_fast', 'zapis z towarami sprzed naliczenia odpada');
reset role;
select is(pg_temp.state(), row('300'::jsonb, '700'::jsonb, '100'::jsonb, '900'::jsonb, '{}'::jsonb, 86400000)::text,
  'drugi zapis nie nalicza drugi raz, a premia trwa');

-- ---- epoka I nie zużywa ----
select pg_temp.set_state(pg_temp.castle(full_stock, true, '[[1, 2, 10]]', 900, 5), 30) from t_stock;
set local role authenticated;
select lives_ok($$select pg_temp.push(pg_temp.castle(full_stock, true, '[[1, 2, 10]]', 900, 5)) from t_stock$$, 'zapis epoki I');
reset role;
select is(pg_temp.state(), row('305'::jsonb, '1000'::jsonb, '100'::jsonb, '900'::jsonb, '{}'::jsonb, 0)::text,
  'zaopatrzenie działa od epoki II');

-- ---- premia: 45 toporników w Kwaterach 1 to 900 s, z premią 810 s; minęło 540 s, tolerancja 300 s ----
select pg_temp.set_state(pg_temp.castle('{"13": 45}', true, '[]'), 1, null, 540);
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.castle('{}', true,
    '[[1, 0, 10], [2, 0, 10], [3, 0, 10], [4, 0, 10], [5, 0, 5]]', 315))$$,
  'PT422', 'train_too_fast', 'bez premii za szybko');
reset role;
select pg_temp.set_state(pg_temp.castle('{"13": 45}', true, '[]'), 1, now() + interval '5 hours', 540);
set local role authenticated;
select lives_ok($$select pg_temp.push(pg_temp.castle('{}', true,
    '[[1, 0, 10], [2, 0, 10], [3, 0, 10], [4, 0, 10], [5, 0, 5]]', 315))$$, 'z premią przechodzi');
reset role;
select pg_temp.set_state(pg_temp.castle('{"13": 45}', true, '[]'), 1, now() - interval '30 minutes', 540);
set local role authenticated;
select lives_ok($$select pg_temp.push(pg_temp.castle('{}', true,
    '[[1, 0, 10], [2, 0, 10], [3, 0, 10], [4, 0, 10], [5, 0, 5]]', 315))$$,
  'kolejka zlecona pod koniec premii przechodzi w godzinie zapasu');
reset role;
select pg_temp.set_state(pg_temp.castle('{"13": 45}', true, '[]'), 1, now() - interval '3 hours', 540);
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.castle('{}', true,
    '[[1, 0, 10], [2, 0, 10], [3, 0, 10], [4, 0, 10], [5, 0, 5]]', 315))$$,
  'PT422', 'train_too_fast', 'premia sprzed 3 godzin już nie działa');

-- ---- klient nie ustawia kolumn serwera, a obcy gracz nie zmienia cudzego zamku ----
select throws_ok($$update public.castles set supplied_until = now() + interval '1 year'$$, '42501', null,
  'klient nie przedłuży premii');
select throws_ok($$update public.castles set supply_at = now()$$, '42501', null, 'klient nie przesunie doby');
reset role;
select pg_temp.set_state(pg_temp.castle(full_stock, true, pg_temp.army()), 30) from t_stock;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001376b1", "role": "authenticated"}', true);
set local role authenticated;
select lives_ok($$select pg_temp.push(pg_temp.castle('{}', true, '[]'))$$, 'zapis obcego gracza trafia w 0 wierszy');
reset role;
select is((select data -> 'goods' -> 'amounts' -> 17 from public.castles
  where player_id = '00000000-0000-0000-0000-0000001376a1'), '1000'::jsonb, 'cudzy zamek bez zmian');

select * from finish();
rollback;
