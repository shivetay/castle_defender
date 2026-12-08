-- Testy Daru władcy (#49, ADR 0119, migracja `*_login_reward.sql`), pgTAP.
-- Kryteria: ustawienia z twardymi granicami (wyzwalacz z #911), gracz ich nie czyta; gracz nie woła status, claim ani build
-- i nie pisze serii ani odbiorów, czyta tylko własne; odbiór raz na dobę Europe/Warsaw, seria 1..7 i od nowa,
-- opuszczona doba wraca do dnia 1; losowanie z wag i pul epoki na serwerze, wynik zapisany; nagroda do
-- castle_loot_pending (surowce, złoto, towary), złoto w budżecie złota; przyspieszenie od razu przy budowie,
-- inaczej czeka do 7 dni; kasowanie z kontem.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(74);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000049a1'),  -- gracz A
  ('00000000-0000-0000-0000-0000000049b1');  -- gracz B

create function pg_temp.as_a() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000049a1", "role": "authenticated"}', true)
$$;
create function pg_temp.as_b() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000049b1", "role": "authenticated"}', true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;

-- Zamek epoki I: Dwór 1, donżon, Chata drwala 1 (pojemność 1000), zapasy 300/100/100/0, bez kolejki.
create function pg_temp.castle() returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2], [3, 4, 1, 10, 10, 2, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', '[300, 100, 100, 0]'::jsonb),
    'research', jsonb_build_object('done', '[]'::jsonb))
$$;
-- Ten sam zamek z Dworem 2 w budowie.
create function pg_temp.building() returns jsonb language sql as $$
  select pg_temp.castle() || jsonb_build_object('queue', jsonb_build_object('orders',
    '[{"building_id": 1, "kind": 5, "level": 2, "cost": [0, 0, 0, 0], "start_ms": 0, "duration_ms": 1}]'::jsonb))
$$;
-- Wszystkie 7 dni z jednym polem `p_field` (startowe pule i mnożniki).
create function pg_temp.config(p_field jsonb) returns jsonb language sql as $$
  select jsonb_set((select config from public.login_reward_settings), '{days}',
    (select jsonb_agg(jsonb_build_array(p_field)) from generate_series(1, 7)))
$$;
-- Doba później: ostatni odbiór A i jego wpisy przesunięte o dzień wstecz.
create function pg_temp.next_day() returns void language sql as $$
  update public.login_reward_streaks set last_day = last_day - 1 where player_id = '00000000-0000-0000-0000-0000000049a1';
  update public.login_reward_claims set day_key = day_key - 1, claimed_at = claimed_at - interval '1 day'
  where player_id = '00000000-0000-0000-0000-0000000049a1';
$$;
create function pg_temp.claim() returns text language sql as $$
  select row(c.day, c.slot, c.fields, c.reward, c.goods, c.build_percent, c.build_minutes, c.build_pending)::text
  from public.login_reward_claim('00000000-0000-0000-0000-0000000049a1') c
$$;
grant execute on function pg_temp.claim() to service_role;

-- ---- ustawienia ----
select is(private.login_reward_config_problem((select config from public.login_reward_settings)), null,
  'startowe ustawienia przechodzą walidację');
select is((select array_agg(jsonb_array_length(d.value) order by d.ord) from public.login_reward_settings s,
    jsonb_array_elements(s.config -> 'days') with ordinality d(value, ord)), '{1,6,1,1,4,5,3}'::integer[],
  'startowe dni: paczka, koło 6, towar, broń, 4 paczki, 5 przyspieszeń, 3 duże paczki');
select throws_ok($$update public.login_reward_settings set config = pg_temp.config('{"weight": 1, "gold": 101}')$$,
  '23514', null, 'złoto ponad 100 odrzucone');
select throws_ok($$update public.login_reward_settings set config = pg_temp.config('{"weight": 1, "wood": 5001}')$$,
  '23514', null, 'surowiec ponad 5000 odrzucony');
select throws_ok($$update public.login_reward_settings set config = pg_temp.config('{"weight": 1, "goods": {"5": 101}}')$$,
  '23514', null, 'towar ponad 100 odrzucony');
select throws_ok($$update public.login_reward_settings set config = pg_temp.config('{"weight": 1, "build": 51}')$$,
  '23514', null, 'przyspieszenie ponad 50% odrzucone');
select throws_ok($$update public.login_reward_settings set config = pg_temp.config('{"weight": 1, "build": 4}')$$,
  '23514', null, 'przyspieszenie poniżej 5% odrzucone');
select throws_ok($$update public.login_reward_settings set config = pg_temp.config('{"weight": 0, "gold": 1}')$$,
  '23514', null, 'waga 0 odrzucona');
select throws_ok($$update public.login_reward_settings set config = pg_temp.config('{"weight": 101, "gold": 1}')$$,
  '23514', null, 'waga ponad 100 odrzucona');
select throws_ok($$update public.login_reward_settings set config = pg_temp.config('{"weight": 1, "gold": 0}')$$,
  '23514', null, 'pole bez nagrody odrzucone');
select throws_ok($$update public.login_reward_settings set config = pg_temp.config('{"weight": 1, "gold": 1, "x": 1}')$$,
  '23514', null, 'nieznany klucz odrzucony');
select throws_ok($$update public.login_reward_settings set config = pg_temp.config('{"weight": 1, "production": [9, 5]}')$$,
  '23514', null, 'zakres towaru od większej liczby odrzucony');
select throws_ok($$update public.login_reward_settings set config = jsonb_set(config, '{days,1}',
    (select jsonb_agg('{"weight": 1, "gold": 1}'::jsonb) from generate_series(1, 9)))$$,
  '23514', null, 'koło z 9 polami odrzucone');
select throws_ok($$update public.login_reward_settings set config = jsonb_set(config, '{days}', '[]')$$,
  '23514', null, 'mniej niż 7 dni odrzucone');
select throws_ok($$update public.login_reward_settings set config = jsonb_set(config, '{days,0}', '"x"')$$,
  '23514', null, 'dzień nie-tablica odrzucony bez błędu rzutowania');
select throws_ok($$insert into public.login_reward_settings (id, config) select 2, config from public.login_reward_settings$$,
  '23514', null, 'tylko jeden wiersz ustawień');

-- ---- gracz: brak dostępu do ustawień, funkcji i zapisu ----
select pg_temp.as_a();
set local role authenticated;
select is_empty($$select config from public.login_reward_settings$$, 'gracz nie czyta ustawień (wag, RLS admina z #911)');
select throws_ok($$select * from public.login_reward_status('00000000-0000-0000-0000-0000000049a1')$$, '42501', null,
  'gracz nie woła login_reward_status');
select throws_ok($$select * from public.login_reward_claim('00000000-0000-0000-0000-0000000049a1')$$, '42501', null,
  'gracz nie woła login_reward_claim');
select throws_ok($$select * from public.login_reward_build('00000000-0000-0000-0000-0000000049a1')$$, '42501', null,
  'gracz nie woła login_reward_build');
select throws_ok($$insert into public.login_reward_streaks (player_id, streak, last_day)
    values ('00000000-0000-0000-0000-0000000049a1', 7, current_date)$$, '42501', null, 'gracz nie dopisze serii');
select throws_ok($$insert into public.login_reward_claims (player_id, day_key, day, slot, reward)
    values ('00000000-0000-0000-0000-0000000049a1', current_date, 7, 0, '{0, 0, 0, 100}')$$, '42501', null,
  'gracz nie dopisze odbioru');
select throws_ok($$select private.login_reward_pick('[]', 0)$$, '42501', null, 'gracz nie woła funkcji z private');
reset role;
set local role anon;
select throws_ok($$select count(*) from public.login_reward_claims$$, '42501', null, 'anon nie czyta odbiorów');
select throws_ok($$select count(*) from public.login_reward_streaks$$, '42501', null, 'anon nie czyta serii');
reset role;

-- ---- odbiór bez zamku ----
select pg_temp.as_server();
set local role service_role;
select throws_ok($$select pg_temp.claim()$$, 'P0001', 'no_castle', 'bez zamku nie ma daru');
select throws_ok($$select * from public.login_reward_claim('00000000-0000-0000-0000-00000000ffff')$$, 'P0001',
  'player_not_found', 'nieznany gracz');
reset role;
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000000049a1', 1, 12, pg_temp.castle());
create temp table gold0 as select private.ruler_gold_left('00000000-0000-0000-0000-0000000049a1', '{}', 0) as g;

-- ---- dzień 1: paczka ----
set local role service_role;
select is((select row(day, claimed, broken, fields, slot, build_percent, day_key)::text
    from public.login_reward_status('00000000-0000-0000-0000-0000000049a1')),
  row(1, false, false, '[{"gold": 10, "wood": 200, "stone": 200}]'::jsonb, null::smallint, 0,
    private.login_reward_today(now()))::text,
  'status: dzień 1, pole paczki bez wagi, bez przerwanej serii');
select ok((select next_in_s between 1 and 25 * 3600 from public.login_reward_status('00000000-0000-0000-0000-0000000049a1')),
  'sekundy do następnej doby');
select is(pg_temp.claim(), '(1,0,1,"{200,200,0,10}",{},,0,f)', 'odbiór dnia 1: 200 drewna i kamienia, 10 zł');
select throws_ok($$select pg_temp.claim()$$, 'P0001', 'already_claimed', 'drugi odbiór tej samej doby odrzucony');
select is((select row(day, claimed, slot, reward)::text
    from public.login_reward_status('00000000-0000-0000-0000-0000000049a1')),
  '(1,t,0,"{200,200,0,10}")', 'status po odbiorze: dzisiejszy wynik');
reset role;
select is((select amounts from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000049a1'),
  '{200, 200, 0, 10}'::bigint[], 'nagroda czeka w castle_loot_pending');
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000049a1', '{}', 0) - (select g from gold0), 10::bigint,
  'złoto z daru w budżecie złota');

-- ---- seria: dzień 2 (koło), opuszczona doba, po dniu 7 od nowa ----
select pg_temp.next_day();
set local role service_role;
select is((select row(day, claimed, broken, jsonb_array_length(fields))::text
    from public.login_reward_status('00000000-0000-0000-0000-0000000049a1')), '(2,f,f,6)', 'następna doba: dzień 2, koło 6 pól');
select ok((select fields -> 5 = '{"build": 10}'::jsonb and fields -> 4 = '{"wood": 500, "stone": 500}'::jsonb
    from public.login_reward_status('00000000-0000-0000-0000-0000000049a1')), 'pola koła bez wag');
select matches(pg_temp.claim(), '^\(2,[0-5],6,', 'odbiór dnia 2: pole koła 0..5');
reset role;
select is((select streak from public.login_reward_streaks where player_id = '00000000-0000-0000-0000-0000000049a1'), 2::smallint,
  'seria: dzień 2');
select pg_temp.next_day();
select pg_temp.next_day();
set local role service_role;
select is((select row(day, broken)::text from public.login_reward_status('00000000-0000-0000-0000-0000000049a1')), '(1,t)',
  'opuszczona doba: seria przerwana, dzień 1');
reset role;
select is(private.login_reward_next_day('2026-12-07', 7, '2026-12-08'), 1, 'po dniu 7 znowu dzień 1');
select is(private.login_reward_next_day('2026-12-07', 3, '2026-12-08'), 4, 'odbiór wczoraj: kolejny dzień');
select is(private.login_reward_next_day(null, null, '2026-12-08'), 1, 'pierwszy odbiór: dzień 1');

-- ---- losowanie ----
select is(private.login_reward_pick((select config -> 'days' -> 1 from public.login_reward_settings), 0), 0,
  'koło: początek wag to pole 0');
select is(private.login_reward_pick((select config -> 'days' -> 1 from public.login_reward_settings), 0.39), 1,
  'koło: 39 z 100 to pole 1 (wagi 20, 20, ...)');
select is(private.login_reward_pick((select config -> 'days' -> 1 from public.login_reward_settings), 0.9999), 5,
  'koło: koniec wag to ostatnie pole');
select is(private.login_reward_pool_good((select config -> 'pools' -> 'production' from public.login_reward_settings), 0, 0.9999),
  5, 'epoka I: towar do produkcji z epoki I (Len)');
select is(private.login_reward_pool_good((select config -> 'pools' -> 'production' from public.login_reward_settings), 2, 0.9999),
  23, 'epoka III: także towary epoki III (Żelazo)');
select is(private.login_reward_pool_good('[[], [], [], []]', 3, 0.5), null, 'pusta pula: bez towaru');
select is((select row(d.reward, d.goods, d.build)::text from private.login_reward_draw('{"weight": 1, "wood": 300, "gold": 15,
    "goods": {"0": 10}, "build": 10}', (select config from public.login_reward_settings), 2) d),
  '("{900,0,0,15}","{""0"": 10}",10)', 'epoka III: surowce ×3, złoto i stałe towary bez mnożnika');
select is((select d.goods from private.login_reward_draw('{"weight": 1, "weapons": [4, 4]}',
    jsonb_set((select config from public.login_reward_settings), '{pools,weapons}', '[[17], [], [], []]'), 0) d),
  '{"17": 12}'::jsonb, 'amunicja (strzały) ×3');
select ok((select (d.goods ->> (select k from jsonb_object_keys(d.goods) k))::integer between 5 and 15
    and (select k::integer from jsonb_object_keys(d.goods) k) in (0, 2, 3, 4, 5)
    from private.login_reward_draw('{"weight": 1, "production": [5, 15]}', (select config from public.login_reward_settings), 0) d),
  'towar do produkcji epoki I, 5..15 sztuk');

-- ---- towary do castle_loot_pending ----
delete from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000049a1';
update public.login_reward_settings set config = pg_temp.config('{"weight": 1, "name": "Paczka Myśliwego", "goods": {"0": 10},
  "wood": 400}');
set local role service_role;
select is(pg_temp.claim(), '(1,0,1,"{400,0,0,0}","{""0"": 10}",,0,f)', 'paczka Myśliwego po przerwie: dzień 1');
reset role;
select is((select row(amounts, goods)::text from public.castle_loot_pending
    where player_id = '00000000-0000-0000-0000-0000000049a1'), '("{400,0,0,0}","{""0"": 10}")',
  'surowce i towary czekają na zapis zamku');

-- ---- przyspieszenie budowy ----
-- wcześniejszy odbiór z koła startowej konfiguracji mógł wylosować przyspieszenie (random()), więc test startuje od zera
update public.login_reward_streaks set build_percent = 0, build_until = null
  where player_id = '00000000-0000-0000-0000-0000000049a1';
update public.login_reward_settings set config = pg_temp.config('{"weight": 1, "build": 10}');
select pg_temp.next_day();
set local role service_role;
select is(pg_temp.claim(), '(2,0,1,"{0,0,0,0}",{},10,0,t)', 'bez budowy przyspieszenie czeka');
reset role;
select ok((select build_percent = 10 and build_until between now() + interval '7 days' - interval '1 minute'
    and now() + interval '7 days' from public.login_reward_streaks where player_id = '00000000-0000-0000-0000-0000000049a1'),
  'czeka 10% do 7 dni');
set local role service_role;
select is((select row(build_percent, build_until is not null)::text
    from public.login_reward_status('00000000-0000-0000-0000-0000000049a1')), '(10,t)', 'status pokazuje czekające przyspieszenie');
select throws_ok($$select * from public.login_reward_build('00000000-0000-0000-0000-0000000049a1')$$, 'P0001', 'no_build',
  'bez budowy w toku przyspieszenie dalej czeka');
reset role;
select pg_temp.next_day();
set local role service_role;
select is(pg_temp.claim(), '(3,0,1,"{0,0,0,0}",{},10,0,t)', 'drugie przyspieszenie bez budowy');
reset role;
select is((select build_percent from public.login_reward_streaks where player_id = '00000000-0000-0000-0000-0000000049a1'),
  20::smallint, 'czekające przyspieszenia sumują się');
update public.castles set data = pg_temp.building() where player_id = '00000000-0000-0000-0000-0000000049a1';
create temp table want as select greatest(1, ceil(private.queue_head_ms(pg_temp.building()) * 20 / 100.0 / 60000)::integer) as m;
grant select on want to service_role;
set local role service_role;
select is((select row(build_minutes, build_percent)::text from public.login_reward_build('00000000-0000-0000-0000-0000000049a1')),
  row((select m from want), 20)::text,
  'czekające przyspieszenie idzie do budowy w toku');
select throws_ok($$select * from public.login_reward_build('00000000-0000-0000-0000-0000000049a1')$$, 'P0001', 'no_pending',
  'przyspieszenie zużyte raz');
reset role;
select is((select ms from private.castle_build_bonus where player_id = '00000000-0000-0000-0000-0000000049a1'),
  (select m from want)::bigint * 60000,
  'minuty czekają na zapis zamku w castle_build_bonus');
select pg_temp.next_day();
set local role service_role;
select matches(pg_temp.claim(), '^\(4,0,1,"\{0,0,0,0\}",\{\},10,[1-9][0-9]*,f\)$', 'przy budowie przyspieszenie od razu');
reset role;
-- przeterminowane czekające przyspieszenie nie działa
update public.login_reward_streaks set build_percent = 30, build_until = now() - interval '1 second'
where player_id = '00000000-0000-0000-0000-0000000049a1';
set local role service_role;
select is((select build_percent from public.login_reward_status('00000000-0000-0000-0000-0000000049a1')), 0::smallint,
  'po 7 dniach przyspieszenie przepada');
select throws_ok($$select * from public.login_reward_build('00000000-0000-0000-0000-0000000049a1')$$, 'P0001', 'no_pending',
  'przeterminowane przyspieszenie nie działa');
reset role;

-- ---- odbiory sprzed resetu zamku ----
update public.players set castle_reset_at = now() - interval '1 hour' where id = '00000000-0000-0000-0000-0000000049a1';
select pg_temp.next_day();
update public.login_reward_settings set config = pg_temp.config('{"weight": 1, "gold": 7}');
set local role service_role;
select is(pg_temp.claim(), '(5,0,1,"{0,0,0,7}",{},,0,f)', 'seria przechodzi przez reset zamku');
reset role;
select is((select count(*)::integer from public.login_reward_claims where player_id = '00000000-0000-0000-0000-0000000049a1'),
  1, 'odbiory sprzed resetu skasowane, dzisiejszy zostaje');

-- ---- gracz czyta tylko własne ----
select pg_temp.as_a();
set local role authenticated;
select is((select streak from public.login_reward_streaks), 5::smallint, 'gracz A czyta swoją serię');
select is((select count(*)::integer from public.login_reward_claims), 1, 'gracz A czyta swoje odbiory');
select throws_ok($$update public.login_reward_streaks set streak = 7$$, '42501', null, 'gracz A nie zmieni swojej serii');
select throws_ok($$delete from public.login_reward_claims$$, '42501', null, 'gracz A nie skasuje odbiorów');
reset role;
select pg_temp.as_b();
set local role authenticated;
select is((select count(*)::integer from public.login_reward_streaks), 0, 'gracz B nie widzi serii A');
select is((select count(*)::integer from public.login_reward_claims), 0, 'gracz B nie widzi odbiorów A');
reset role;

-- ---- kasowanie z kontem ----
delete from auth.users where id = '00000000-0000-0000-0000-0000000049a1';
select is((select count(*)::integer from public.login_reward_streaks where player_id = '00000000-0000-0000-0000-0000000049a1')
  + (select count(*)::integer from public.login_reward_claims where player_id = '00000000-0000-0000-0000-0000000049a1'), 0,
  'seria i odbiory znikają z kontem');

select * from finish();
rollback;
