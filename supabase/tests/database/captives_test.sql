-- Testy jeńców (#1424, ADR 0256, migracja `*_captives.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: 2 jeńców za gwiazdkę wygranego ataku na gracza, raz na atak i dopiero po wejściu skutków; przegrana, zamek-bot
-- i Odwet nic nie dają; najwyżej 24 na dobę i 30 w zamku; wysłani znikają i skracają budowę w toku o 5 minut razy epoka,
-- za 15 zł od wysłania, a powtórzone żądanie nic nie zużywa i nie pobiera; gracz nie ma dostępu; jeńcy znikają z zamkiem i kontem.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(44);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000001424c1'), ('00000000-0000-0000-0000-0000001424d1'), ('00000000-0000-0000-0000-0000001424e1');

-- Zamek z Dworem na poziomie `p_manor` (11 = epoka III), `p_orders` w kolejce budowy i `p_gold` złota.
create function pg_temp.castle(p_manor integer, p_orders jsonb, p_gold integer default 0) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2))),
    'research', '{"done": ["O1", "G1", "A7", "G6"]}'::jsonb, 'queue', jsonb_build_object('orders', p_orders),
    'economy', jsonb_build_object('amounts', jsonb_build_array(0, 0, 0, p_gold)))
$$;
create function pg_temp.set_castle(p_data jsonb) returns void language plpgsql as $$
begin
  set local session_replication_role = replica;
  update public.castles set data = p_data where player_id = '00000000-0000-0000-0000-0000001424c1';
  set local session_replication_role = origin;
end;
$$;
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000001424c1', 1, 12, pg_temp.castle(1, '[]')),
  ('00000000-0000-0000-0000-0000001424d1', 2, 12, pg_temp.castle(1, '[]'));
set local session_replication_role = origin;

-- Zakończony atak c1 bez skutków, wstawiony bez wyzwalaczy; skutki wchodzą osobno, jak po weryfikacji.
create function pg_temp.attack(p_result jsonb, p_bot boolean default false, p_revenge uuid default null) returns uuid
language plpgsql as $$
declare
  v uuid;
begin
  set local session_replication_role = replica;
  insert into public.attacks (attacker_id, defender_id, bot_idx, map_seed, battle_seed, status, result, started_at, finished_at, revenge_of)
  values ('00000000-0000-0000-0000-0000001424c1', case when p_bot then null else '00000000-0000-0000-0000-0000001424d1'::uuid end,
    case when p_bot then 0 end, 1, 1, 'finished', p_result, now() - interval '5 minutes', now(), p_revenge)
  returning id into v;
  set local session_replication_role = origin;
  return v;
end;
$$;
create function pg_temp.apply(p uuid) returns void language sql as $$
  update public.attacks set outcome_applied_at = now() where id = p
$$;
create function pg_temp.win(p_stars integer) returns jsonb language sql as $$
  select jsonb_build_object('won', true, 'percent', 50, 'stars', jsonb_build_array(p_stars >= 3, p_stars >= 2, true))
$$;
create function pg_temp.held() returns integer language sql as $$
  select coalesce((select held from private.castle_captives where player_id = '00000000-0000-0000-0000-0000001424c1'), 0)::integer
$$;
create function pg_temp.status() returns text language sql as $$
  select row(s.held, s.day_left, s.last_gain)::text from public.captives_status('00000000-0000-0000-0000-0000001424c1') s
$$;
create function pg_temp.send(p_count integer, p_key integer) returns text language sql as $$
  select row(s.held, s.build_minutes)::text from public.captives_send('00000000-0000-0000-0000-0000001424c1', p_count,
    ('00000000-0000-0000-0000-' || lpad(p_key::text, 12, '0'))::uuid) s
$$;
grant execute on function pg_temp.status(), pg_temp.send(integer, integer) to service_role;

-- ---- naliczanie ----
create temp table runs (n integer primary key, id uuid) on commit drop;
select is(pg_temp.status(), '(0,24,0)', 'na starcie zero jeńców i pełna doba');
insert into runs values (1, pg_temp.attack(pg_temp.win(1)));
select is(pg_temp.held(), 0, 'atak w weryfikacji jeszcze nic nie daje');
select pg_temp.apply((select id from runs where n = 1));
select is(pg_temp.held(), 2, 'wygrana na 1 gwiazdkę: 2 jeńców');
update public.attacks set outcome_applied_at = now() where id = (select id from runs where n = 1);
select is(pg_temp.held(), 2, 'ten sam atak liczy się raz');
select pg_temp.apply(pg_temp.attack(pg_temp.win(2)));
select is(pg_temp.held(), 6, 'dwie gwiazdki: 4');
insert into runs values (3, pg_temp.attack(pg_temp.win(3)));
select pg_temp.apply((select id from runs where n = 3));
select is(pg_temp.held(), 12, 'trzy gwiazdki: 6');
select is((select last_attack from public.captives_status('00000000-0000-0000-0000-0000001424c1')), (select id from runs where n = 3),
  'stan podaje ostatni atak');
select is(pg_temp.status(), '(12,12,6)', 'stan podaje jeńców, resztę doby i ostatni zysk');

select pg_temp.apply(pg_temp.attack('{"won": false, "percent": 60, "stars": [true, true, false]}'));
select is(pg_temp.held(), 12, 'przegrana z gwiazdkami nic nie daje');
select pg_temp.apply(pg_temp.attack(pg_temp.win(3), true));
select is(pg_temp.held(), 12, 'zamek-bot nic nie daje');
select pg_temp.apply(pg_temp.attack(pg_temp.win(3), false, (select id from runs where n = 1)));
select is(pg_temp.held(), 12, 'Odwet nic nie daje');
select is((select count(*) from private.castle_captives where player_id = '00000000-0000-0000-0000-0000001424d1'), 0::bigint,
  'obrońca nie ma wiersza i nic nie traci');

-- ---- limity ----
select pg_temp.apply(pg_temp.attack(pg_temp.win(3)));
select pg_temp.apply(pg_temp.attack(pg_temp.win(2)));
select is(pg_temp.status(), '(22,2,4)', 'do limitu doby zostało 2');
select pg_temp.apply(pg_temp.attack(pg_temp.win(3)));
select is(pg_temp.status(), '(24,0,2)', 'limit doby ucina szóstkę do 2');
select pg_temp.apply(pg_temp.attack(pg_temp.win(3)));
select is(pg_temp.status(), '(24,0,0)', 'po limicie doby nic');
update private.castle_captives set day = day - 1;
select is(pg_temp.status(), '(24,24,0)', 'nowa doba: limit od nowa');
select pg_temp.apply(pg_temp.attack(pg_temp.win(2)));
select pg_temp.apply(pg_temp.attack(pg_temp.win(2)));
select is(pg_temp.status(), '(30,18,2)', 'najwyżej 30 w zamku, a limit doby liczy tylko przyjętych');

-- ---- wysyłanie ----
set local role service_role;
select throws_ok($$select pg_temp.send(5, 1)$$, 'P0001', 'no_build', 'bez budowy w toku jeńcy zostają');
select throws_ok($$select pg_temp.send(0, 1)$$, 'P0001', 'bad_count', 'zero jeńców');
select throws_ok($$select pg_temp.send(31, 1)$$, 'P0001', 'bad_count', 'ponad 30 jeńców');
select throws_ok($$select pg_temp.send(-1, 1)$$, 'P0001', 'bad_count', 'ujemna liczba');
reset role;
select pg_temp.set_castle(pg_temp.castle(1, '[{"building_id": 1, "kind": 5, "level": 2, "start_ms": 0, "duration_ms": 1}]', 14));
set local role service_role;
select throws_ok($$select pg_temp.send(5, 1)$$, 'P0001', 'no_gold', '14 zł nie wystarczy');
reset role;
select is(pg_temp.held(), 30, 'odmowy niczego nie zużywają');
select pg_temp.set_castle(pg_temp.castle(1, '[{"building_id": 1, "kind": 5, "level": 2, "start_ms": 0, "duration_ms": 1}]', 40));
create temp table budget on commit drop as select private.gold_budget('00000000-0000-0000-0000-0000001424c1', 0) as was;
set local role service_role;
select is(pg_temp.send(5, 1), '(25,25)', 'epoka I: 5 jeńców to 25 minut');
select is(pg_temp.send(5, 1), '(25,25)', 'powtórka z tym samym kluczem: ta sama odpowiedź');
reset role;
select is((select ms from private.castle_build_bonus where player_id = '00000000-0000-0000-0000-0000001424c1'), 25::bigint * 60000,
  'powtórka nie dodała minut');
select is((select amounts from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000001424c1'),
  '{0,0,0,-15}'::bigint[], 'jedno wysłanie to 15 zł, powtórka nie pobiera drugi raz');
select is(private.gold_budget('00000000-0000-0000-0000-0000001424c1', 0), (select was - 15 from budget), 'budżet złota zna opłatę');
-- zapis zamku po wysłaniu (L5): telefon ma jeszcze 40 zł, a cenę zdejmuje serwer
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001424c1", "role": "authenticated"}', true);
set local role authenticated;
select lives_ok($$update public.castles set data = data where player_id = '00000000-0000-0000-0000-0000001424c1'$$,
  'zapis zamku po wysłaniu przechodzi');
reset role;
select is((select row(data -> 'economy' -> 'amounts' -> 3, loot_applied)::text from public.castles
  where player_id = '00000000-0000-0000-0000-0000001424c1'), '(25,"{0,0,0,-15}")', 'serwer zdjął 15 zł i oddał zmianę w loot_applied');
select set_config('request.jwt.claims', '', true);
delete from private.castle_build_bonus where player_id = '00000000-0000-0000-0000-0000001424c1';
select pg_temp.set_castle(pg_temp.castle(11, '[{"building_id": 1, "kind": 5, "level": 15, "start_ms": 0, "duration_ms": 1}]', 25));
set local role service_role;
select is(pg_temp.send(20, 2), '(5,300)', 'epoka III: 20 jeńców po 15 minut');
select throws_ok($$select pg_temp.send(6, 3)$$, 'P0001', 'not_enough_captives', 'nie więcej, niż jest');
select throws_ok($$select * from public.captives_send('00000000-0000-0000-0000-0000001424d1', 1, gen_random_uuid())$$, 'P0001',
  'not_enough_captives', 'gracz bez jeńców');
select throws_ok($$select pg_temp.send(1, 4)$$, 'P0001', 'no_gold', 'złoto wydane przed zapisem nie liczy się drugi raz');
reset role;
select is((select ms from private.castle_build_bonus where player_id = '00000000-0000-0000-0000-0000001424c1'), 300::bigint * 60000,
  'minuty wysłania czekają na zapis zamku');

-- ---- uprawnienia ----
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001424c1", "role": "authenticated"}', true);
set local role authenticated;
select throws_ok($$select * from public.captives_status('00000000-0000-0000-0000-0000001424c1')$$, '42501', null, 'gracz nie woła captives_status');
select throws_ok($$select * from public.captives_send('00000000-0000-0000-0000-0000001424c1', 1, gen_random_uuid())$$, '42501', null,
  'gracz nie woła captives_send');
select throws_ok($$select * from private.castle_captives$$, '42501', null, 'gracz nie czyta tabeli');
select throws_ok($$update private.castle_captives set held = 30$$, '42501', null, 'gracz nie dopisze jeńców');
reset role;
set local role anon;
select throws_ok($$select * from public.captives_status('00000000-0000-0000-0000-0000001424c1')$$, '42501', null, 'anon też nie');
reset role;

-- ---- kasowanie ----
select is((select relrowsecurity from pg_class where oid = 'private.castle_captives'::regclass), true, 'RLS włączone');
select set_config('request.jwt.claims', '', true);
delete from public.castles where player_id = '00000000-0000-0000-0000-0000001424c1';
select is((select count(*) from private.castle_captives), 0::bigint, 'reset zamku kasuje jeńców');
select lives_ok($$select pg_temp.apply(pg_temp.attack(pg_temp.win(3)))$$, 'atak gracza bez zamku na serwerze: bez błędu');
select is((select count(*) from private.castle_captives), 0::bigint, 'i bez jeńców');

select * from finish();
rollback;
