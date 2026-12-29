-- Testy nagród za fale Oblężenia po samouczku (#843, ADR 0104), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: nagroda i towary liczone przez serwer z jego licznika (fala 9999 z telefonu daje nagrodę kolejnej
-- fali z licznika), najwyżej 5 nagrodzonych fal na dobę, wygrana najwcześniej 30 s po starcie, towary do zbrojowni
-- przy zapisie zamku (z `goods_applied`, nadmiar ponad 1000 przepada), gracz nie czyta licznika i nie dopisuje sobie
-- towarów, licznik znika z kontem.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(31);

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000843a1'), ('00000000-0000-0000-0000-0000000843b1');

-- Zamek jak w pve_wave_test, z 38 towarami: wszystkie `p_goods`.
create function pg_temp.castle(p_amounts jsonb, p_goods integer default 0) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings',
      '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2], [3, 4, 1, 10, 10, 2, 2], [4, 18, 1, 50, 50, 3, 3]]'::jsonb),
    'economy', jsonb_build_object('amounts', p_amounts),
    'goods', jsonb_build_object('amounts', (select jsonb_agg(p_goods) from generate_series(1, 38))),
    'research', jsonb_build_object('done', '[]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[[1, 13, 4]]'::jsonb, 'orders', '[]'::jsonb),
    'pve', jsonb_build_object('cleared', 5))
$$;
grant execute on function pg_temp.castle(jsonb, integer) to authenticated;

create function pg_temp.push(p_goods integer default 0) returns void language sql as $$
  update public.castles set data = pg_temp.castle('[480, 300, 280, 50]', p_goods)
  where player_id = '00000000-0000-0000-0000-0000000843a1'
$$;
grant execute on function pg_temp.push(integer) to authenticated;

create function pg_temp.as_a() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000843a1", "role": "authenticated"}', true)
$$;

create function pg_temp.begin(p_player uuid, p_wave integer, p_ago interval default interval '1 minute') returns uuid
language plpgsql as $$
declare
  v_id uuid;
begin
  select run_id into v_id from public.begin_wave(p_player, p_wave);
  update public.pve_wave_runs set started_at = now() - p_ago where id = v_id;
  return v_id;
end;
$$;

-- ---- wzór jak w grze (PveWaves) ----
select is(private.pve_wave_reward(5), '{200, 120, 200, 0}'::integer[], 'fala 6: 20 wrogów epoki I');
select is(private.pve_wave_reward(26), '{300, 180, 300, 0}'::integer[], 'fala 27: 15 wrogów epoki II, razy 2');
select is(private.pve_wave_reward(4), '{500, 300, 500, 50}'::integer[], 'fala samouczka bez zmian');
select is(private.pve_endless_wave(9999), '{4, 80}'::integer[], 'pułap: 80 wrogów epoki V, póki epoka VI zamknięta (#1082)');
select is(private.pve_wave_goods(5), '{"0": 4, "2": 4, "3": 4, "4": 4, "5": 4}'::jsonb, 'towary fali 6');
select is(private.pve_wave_goods(9999), '{"0": 16, "5": 16, "22": 16, "23": 16, "35": 16}'::jsonb, 'towary epoki V z prochem, bez saletry, póki epoka VI zamknięta (#1082)');
select is(private.pve_wave_goods(4), '{}'::jsonb, 'samouczek bez towarów');

-- ---- zamek po samouczku ----
select pg_temp.as_a();
set local role authenticated;
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000000843a1', 1, 12, pg_temp.castle('[480, 300, 280, 50]'));
reset role;
select set_config('request.jwt.claims', '', true);
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000000843b1', 1, 12, pg_temp.castle('[480, 300, 280, 50]'));
-- 5 fal samouczka obronionych dwa dni temu
insert into public.pve_wave_runs (player_id, wave, status, reward, started_at, finished_at)
select p, 4, 'won', '{0, 0, 0, 0}', now() - interval '2 days', now() - interval '2 days'
from unnest(array['00000000-0000-0000-0000-0000000843a1', '00000000-0000-0000-0000-0000000843b1']::uuid[]) p;

-- ---- gracz nie dotyka licznika i kolejki ----
select pg_temp.as_a();
set local role authenticated;
select throws_ok($$select * from private.pve_endless_progress$$, '42501', null, 'gracz nie czyta licznika');
select throws_ok($$select private.add_goods_pending('00000000-0000-0000-0000-0000000843a1', '{"23": 500}')$$,
  '42501', null, 'gracz nie dopisze sobie towarów');
select throws_ok($$update public.castles set goods_applied = '{"23": 500}' where player_id = '00000000-0000-0000-0000-0000000843a1'$$,
  '42501', null, 'gracz nie ustawi goods_applied');
reset role;

-- ---- fala 6 przez serwer ----
set local role service_role;
create temp table runs (name text primary key, id uuid);
insert into runs values ('w5_fast', pg_temp.begin('00000000-0000-0000-0000-0000000843a1', 5, interval '10 seconds'));
select throws_ok($$select * from public.end_wave('00000000-0000-0000-0000-0000000843a1', (select id from runs where name = 'w5_fast'), true)$$,
  'P0001', 'wave_too_fast', 'wygrana po 10 s odrzucona (ENDLESS_MIN_S = 30)');
insert into runs values ('w5', pg_temp.begin('00000000-0000-0000-0000-0000000843a1', 5));
select results_eq($$select status, reward, goods, reward_wave::integer from public.end_wave('00000000-0000-0000-0000-0000000843a1',
    (select id from runs where name = 'w5'), true)$$,
  $$values ('won'::text, '{200, 120, 200, 0}'::integer[], '{"0": 4, "2": 4, "3": 4, "4": 4, "5": 4}'::jsonb, 5)$$,
  'fala 6: zasoby, towary i licznik');
select results_eq($$select reward_wave::integer from public.end_wave('00000000-0000-0000-0000-0000000843a1',
    (select id from runs where name = 'w5'), true)$$, $$values (5)$$, 'ponowienie zwraca zapisany wynik');
select is((select rewarded from private.pve_endless_progress where player_id = '00000000-0000-0000-0000-0000000843a1'), 1,
  'licznik raz, mimo ponowienia');

-- ---- oszust: fala 9999 ----
insert into runs values ('w9999', pg_temp.begin('00000000-0000-0000-0000-0000000843a1', 9999));
select results_eq($$select reward, reward_wave::integer from public.end_wave('00000000-0000-0000-0000-0000000843a1',
    (select id from runs where name = 'w9999'), true)$$,
  $$values (private.pve_wave_reward(6), 6)$$, 'fala 9999 z telefonu: nagroda kolejnej fali z licznika (fala 7)');
select throws_ok($$select pg_temp.begin('00000000-0000-0000-0000-0000000843a1', 9999)$$, 'P0001', 'wave_done',
  'po fali 9999 nie ma kolejnych nagród');
select is((select amounts from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000843a1'),
  array[200 + (private.pve_wave_reward(6))[1], 120 + (private.pve_wave_reward(6))[2], 200 + (private.pve_wave_reward(6))[3], 0]::bigint[],
  'zasoby obu fal czekają na zapis');
select is((select goods from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000843a1'),
  (select jsonb_object_agg(k, 4 + (private.pve_wave_goods(6) ->> k)::integer) from jsonb_object_keys(private.pve_wave_goods(6)) k),
  'towary obu fal sumują się w kolejce');
reset role;

-- ---- zapis zamku scala towary ----
select pg_temp.as_a();
set local role authenticated;
select lives_ok($$select pg_temp.push()$$, 'zapis po falach');
reset role;
select is((select (data -> 'goods' -> 'amounts' ->> 0)::integer from public.castles
    where player_id = '00000000-0000-0000-0000-0000000843a1'), 4 + (private.pve_wave_goods(6) ->> '0')::integer,
  'skóry w zbrojowni');
select is((select goods_applied from public.castles where player_id = '00000000-0000-0000-0000-0000000843a1'),
  (select jsonb_object_agg(k, 4 + (private.pve_wave_goods(6) ->> k)::integer) from jsonb_object_keys(private.pve_wave_goods(6)) k),
  'telefon dostaje towary w goods_applied');
select is((select loot_applied from public.castles where player_id = '00000000-0000-0000-0000-0000000843a1'),
  array[200 + (private.pve_wave_reward(6))[1], 120 + (private.pve_wave_reward(6))[2], 200 + (private.pve_wave_reward(6))[3], 0]::integer[],
  'i zasoby w loot_applied');

-- nadmiar ponad zbrojownię przepada
select set_config('request.jwt.claims', '', true);
update public.castles set data = jsonb_set(data, '{goods,amounts,23}', '990') where player_id = '00000000-0000-0000-0000-0000000843a1';
set local role service_role;
select private.add_goods_pending('00000000-0000-0000-0000-0000000843a1', '{"23": 50}');
reset role;
select pg_temp.as_a();
set local role authenticated;
select lives_ok($$update public.castles set data = data where player_id = '00000000-0000-0000-0000-0000000843a1'$$,
  'zapis z prawie pełnym żelazem');
select is((select (data -> 'goods' -> 'amounts' ->> 23)::integer from public.castles
    where player_id = '00000000-0000-0000-0000-0000000843a1'), 1000, 'żelazo do 1000, nadmiar przepada');
select is((select goods_applied from public.castles where player_id = '00000000-0000-0000-0000-0000000843a1'),
  '{"23": 10}'::jsonb, 'goods_applied: tylko to, co weszło');
reset role;

-- ---- limit dzienny ----
select set_config('request.jwt.claims', '', true);
insert into public.pve_wave_runs (player_id, wave, status, reward, reward_wave, started_at, finished_at)
select '00000000-0000-0000-0000-0000000843b1', 4 + w, 'won', '{1, 1, 1, 0}', 4 + w, now() - interval '3 hours', now() - interval '3 hours'
from generate_series(1, 5) w;
set local role service_role;
select throws_ok($$select pg_temp.begin('00000000-0000-0000-0000-0000000843b1', 10)$$, 'P0001', 'wave_daily_limit',
  'szósta nagradzana fala w dobie nie startuje');
reset role;
update public.pve_wave_runs set finished_at = now() - interval '25 hours' where player_id = '00000000-0000-0000-0000-0000000843b1';
set local role service_role;
select lives_ok($$select pg_temp.begin('00000000-0000-0000-0000-0000000843b1', 10)$$, 'po dobie znowu można');
reset role;

-- ---- konto ----
delete from auth.users where id = '00000000-0000-0000-0000-0000000843a1';
select is((select count(*)::integer from private.pve_endless_progress where player_id = '00000000-0000-0000-0000-0000000843a1'), 0,
  'licznik znika z kontem');

-- ---- epoka VI po otwarciu (#1092): skład z artylerią ma 18 wrogów, a towary saletrę; transakcja cofa podmianę ----
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 6';
select is((select min(w) from generate_series(5, 200) w where private.pve_endless_wave(w) = '{5, 18}'::integer[]),
  (select max(w) + 1 from generate_series(5, 200) w where (private.pve_endless_wave(w))[1] = 4),
  'pierwsza fala epoki VI ma 18 wrogów');
select is(private.pve_endless_wave(9999), '{5, 80}'::integer[], 'pułap epoki VI: 80 wrogów');
select is(private.pve_wave_goods(9999), '{"0": 16, "5": 16, "22": 16, "23": 16, "35": 16, "46": 16}'::jsonb,
  'towary epoki VI: jak w V i saletra');

select * from finish();
rollback;
