-- Testy zerowania zamków na start sezonu (#813, ADR 0107), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: start sezonu zeruje zamek, ranking PvE, boosty, tarcze i paczki sprzed sezonu, a konto, nick i Elo
-- zostają; gracz z atakiem w toku zostaje wyzerowany dopiero po jego końcu i do tego czasu nie atakuje ani nie jest
-- celem; seed sezonu jest deterministyczny (ten sam gracz i sezon, ten sam seed), a nowy zamek przyjmuje tylko seed
-- z łańcucha `WorldSeed.first_playable`; `hash2` zgadza się z GDScript; nowe konto w sezonie się nie zeruje; nagrody
-- fal liczą się od startu sezonu; gracz czyta tylko swoje kolumny i ich nie zmieni.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(37);

-- A = a1 (gracz z zamkiem), B = b1 (atak w toku), C = c1 (obrońca B)
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000813a1'), ('00000000-0000-0000-0000-0000000813b1'),
  ('00000000-0000-0000-0000-0000000813c1');

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.castle() returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', '[500, 300, 300, 50]'::jsonb),
    'research', jsonb_build_object('done', '[]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb))
$$;
grant execute on function pg_temp.castle() to authenticated;

-- ---- hash2 i łańcuch: te same wektory co tests/test_world_seed.gd ----
select is(private.hash2(1, 1, 388821), 889606337::bigint, 'hash2(1, 1, 0x5eed5) jak w GDScript');
select is(private.hash2(2147483647, 31, 388821), 2078961476::bigint, 'hash2 z zawijaniem 64-bitowym jak w GDScript');
select is(private.hash2(1999999999, 13, 388821), 884613809::bigint, 'hash2(1999999999, 13, 0x5eed5) jak w GDScript');
select is(private.hash2(24301, 0, 0), 1825898090::bigint, 'hash2(0x5eed, 0, 0) jak w GDScript');
select is(private.seed_candidate(123456789, 1), 1802468919::bigint, 'next_candidate(123456789, 1) jak w GDScript');
select is(private.seed_candidate(123456789, 31), 37614623::bigint, 'next_candidate(123456789, 31) jak w GDScript');
select ok(private.season_seed_ok(123456789, 123456789), 'pierwszy seed łańcucha');
select ok(private.season_seed_ok(123456789, 336834156), 'kandydat 2 łańcucha');
select ok(private.season_seed_ok(123456789, 1337), 'seed zapasowy');
select ok(not private.season_seed_ok(123456789, 123456790), 'seed spoza łańcucha');

-- ---- determinizm seeda sezonu ----
select is(private.season_seed(1, '00000000-0000-0000-0000-0000000813a1'),
  private.season_seed(1, '00000000-0000-0000-0000-0000000813a1'), 'ten sam gracz i sezon, ten sam seed');
select isnt(private.season_seed(1, '00000000-0000-0000-0000-0000000813a1'),
  private.season_seed(2, '00000000-0000-0000-0000-0000000813a1'), 'inny sezon, inny seed');
select ok(private.season_seed(1, '00000000-0000-0000-0000-0000000813a1') between 1 and 2147483647,
  'seed w zakresie kolumny map_seed');

-- ---- stan przed sezonem: A ma zamek, ranking PvE, boost, tarczę i paczki; B atakuje C ----
update public.players set nickname = 'Alfa', attack_rating = 1200, age = 1, bots_beaten = 4, pve_points = 300,
  pve_wins = 3, created_at = now() - interval '30 days'
where id = '00000000-0000-0000-0000-0000000813a1';
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000813a1', 4242, 12, pg_temp.castle()),
  ('00000000-0000-0000-0000-0000000813b1', 4343, 12, pg_temp.castle()),
  ('00000000-0000-0000-0000-0000000813c1', 4444, 12, pg_temp.castle());
insert into public.castle_loot_pending (player_id, amounts) values ('00000000-0000-0000-0000-0000000813a1', '{10, 0, 0, 0}');
insert into private.pve_awards (player_id, bot_idx) values ('00000000-0000-0000-0000-0000000813a1', 0);
insert into private.pve_endless_progress (player_id, rewarded) values ('00000000-0000-0000-0000-0000000813a1', 3);
insert into public.castle_boosts (player_id, resource, starts_at, ends_at)
  values ('00000000-0000-0000-0000-0000000813a1', 0, now(), now() + interval '1 day');
insert into private.castle_build_bonus (player_id, ms) values ('00000000-0000-0000-0000-0000000813a1', 60000);
insert into public.shields (player_id, until) values ('00000000-0000-0000-0000-0000000813a1', now() + interval '8 hours');
insert into public.mail_messages (recipient_id, batch_id, title, body, reward, created_at, expires_at) values
  ('00000000-0000-0000-0000-0000000813a1', gen_random_uuid(), 'Paczka', 'Surowce', '{100, 0, 0, 0}',
    now() - interval '1 day', now() + interval '13 days'),
  ('00000000-0000-0000-0000-0000000813a1', gen_random_uuid(), 'List', 'Bez nagrody', null,
    now() - interval '1 day', now() + interval '13 days');
insert into public.pve_wave_runs (player_id, wave, status, reward, started_at, finished_at)
  values ('00000000-0000-0000-0000-0000000813a1', 0, 'won', '{0, 0, 0, 0}', now() - interval '2 days', now() - interval '2 days');
insert into public.attacks (attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot)
  values ('00000000-0000-0000-0000-0000000813b1', '00000000-0000-0000-0000-0000000813c1', 1, 1, '{}', '{}');
select is(private.pve_progress('00000000-0000-0000-0000-0000000813a1'), 1, 'przed sezonem fala 0 wygrana');

-- ---- start sezonu ----
insert into public.seasons (starts_at, ends_at) values (now(), now() + interval '42 days');
select private.season_tick();

select is((select castle_season from public.players where id = '00000000-0000-0000-0000-0000000813a1'), 1,
  'A ma zamek z Sezonu 1');
select ok(not exists (select 1 from public.castles where player_id = '00000000-0000-0000-0000-0000000813a1'),
  'zamek A usunięty');
select ok(not exists (select 1 from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000813a1'),
  'łup w drodze A usunięty');
select results_eq($$select age, bots_beaten, pve_points, pve_wins from public.players
    where id = '00000000-0000-0000-0000-0000000813a1'$$,
  $$values (0::smallint, 0::smallint, 0, 0)$$, 'epoka, kampania i ranking PvE od zera');
select ok(not exists (select 1 from private.pve_awards where player_id = '00000000-0000-0000-0000-0000000813a1')
  and not exists (select 1 from private.pve_endless_progress where player_id = '00000000-0000-0000-0000-0000000813a1'),
  'punkty za boty i licznik fal Oblężenia od nowa');
select ok(not exists (select 1 from public.castle_boosts where player_id = '00000000-0000-0000-0000-0000000813a1')
  and not exists (select 1 from private.castle_build_bonus where player_id = '00000000-0000-0000-0000-0000000813a1')
  and not exists (select 1 from public.shields where player_id = '00000000-0000-0000-0000-0000000813a1'),
  'boost, bonus budowy i tarcza usunięte');
select is((select expires_at from public.mail_messages where title = 'Paczka'),
  (select begun_at from public.seasons where number = 1), 'paczka sprzed sezonu wygasa ze startem');
select ok((select expires_at > now() from public.mail_messages where title = 'List'), 'list bez nagrody zostaje');
select results_eq($$select nickname, attack_rating, castle_reset_at, season_seed from public.players
    where id = '00000000-0000-0000-0000-0000000813a1'$$,
  $$select 'Alfa'::text, 1000, (select begun_at from public.seasons where number = 1),
    private.season_seed(1, '00000000-0000-0000-0000-0000000813a1')$$,
  'nick zostaje, Elo z #639, reset od startu sezonu, seed sezonu');
select is(private.pve_progress('00000000-0000-0000-0000-0000000813a1'), 0, 'nagrody fal od startu sezonu');

-- ---- atak w toku: B i C czekają ----
select ok(exists (select 1 from public.castles where player_id = '00000000-0000-0000-0000-0000000813b1')
  and (select castle_season from public.players where id = '00000000-0000-0000-0000-0000000813b1') is null,
  'B z atakiem w toku zachowuje zamek');
select throws_ok($$insert into public.attacks (attacker_id, bot_idx, battle_seed)
    values ('00000000-0000-0000-0000-0000000813b1', 0, 1)$$, 'P0001', 'season_reset_pending',
  'B przed zerowaniem nie zaczyna ataku');
select throws_ok($$insert into public.attacks (attacker_id, defender_id, map_seed, battle_seed, defense_snapshot,
    castle_snapshot) values ('00000000-0000-0000-0000-0000000813a1', '00000000-0000-0000-0000-0000000813c1', 1, 1, '{}', '{}')$$,
  'P0001', 'season_reset_pending', 'C przed zerowaniem nie jest celem');
update public.attacks set status = 'abandoned', finished_at = now()
where attacker_id = '00000000-0000-0000-0000-0000000813b1';
select private.season_tick();
select ok(not exists (select 1 from public.castles where player_id in
    ('00000000-0000-0000-0000-0000000813b1', '00000000-0000-0000-0000-0000000813c1'))
  and (select count(*) from public.players where id in
    ('00000000-0000-0000-0000-0000000813b1', '00000000-0000-0000-0000-0000000813c1') and castle_season = 1) = 2,
  'po końcu ataku kolejny tick zeruje B i C');

-- ---- nowe konto w sezonie ----
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000813d1');
select is((select castle_season from public.players where id = '00000000-0000-0000-0000-0000000813d1'), 1,
  'nowe konto w sezonie ma zamek z tego sezonu');
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000813d1', 777, 12, pg_temp.castle());
select private.season_tick();
select ok(exists (select 1 from public.castles where player_id = '00000000-0000-0000-0000-0000000813d1'),
  'tick nie zeruje nowego konta');

-- ---- gracz: odczyt i nowy zamek ----
-- seedy liczy serwer (`private`), więc test zapisuje je przed zmianą roli
create temp table seeds on commit drop as
  select private.season_seed(1, '00000000-0000-0000-0000-0000000813a1') as first,
    private.seed_candidate(private.season_seed(1, '00000000-0000-0000-0000-0000000813a1'), 3) as third;
grant select on seeds to authenticated;
set local role authenticated;
select pg_temp.as_player('00000000-0000-0000-0000-0000000813a1');
select is((select count(*)::integer from public.players where season_seed is not null), 1,
  'gracz widzi tylko swój seed sezonu');
select throws_ok($$update public.players set castle_season = 9, season_seed = 1
    where id = '00000000-0000-0000-0000-0000000813a1'$$, '42501', null, 'gracz nie zmieni kolumn sezonu');
select throws_ok(format($$insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-0000000813a1', %s, 12, pg_temp.castle())$$,
    (select case when first = 4242 then 4243 else 4242 end from seeds)),
  'PT422', 'map_seed_changed', 'stary seed po zerowaniu odrzucony');
select lives_ok(format($$insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-0000000813a1', %s, 12, pg_temp.castle())$$,
    (select third from seeds)),
  'seed z łańcucha sezonu przyjęty');
reset role;

-- ---- „Zacznij od nowa” w sezonie: ten sam seed co zamek ----
update public.players set castle_reset_at = now() - interval '1 hour' where id = '00000000-0000-0000-0000-0000000813a1';
select private.reset_castle_rows('00000000-0000-0000-0000-0000000813a1');
select results_eq($$select season_seed, reset_map_seed from public.players where id = '00000000-0000-0000-0000-0000000813a1'$$,
  $$select null::bigint, private.seed_candidate(private.season_seed(1, '00000000-0000-0000-0000-0000000813a1'), 3)$$,
  'reset w sezonie wraca do zasady tego samego seeda');
select throws_ok(format($$insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-0000000813a1', %s, 12, pg_temp.castle())$$,
    private.season_seed(1, '00000000-0000-0000-0000-0000000813a1')),
  'PT422', 'map_seed_changed', 'po resecie inny seed z łańcucha odrzucony');
-- reset bez zamku na serwerze nie gubi łańcucha sezonu
update public.players set castle_reset_at = now() - interval '1 hour', season_seed = 4141
where id = '00000000-0000-0000-0000-0000000813b1';
select private.reset_castle_rows('00000000-0000-0000-0000-0000000813b1');
select is((select season_seed from public.players where id = '00000000-0000-0000-0000-0000000813b1'), 4141::bigint,
  'reset bez zamku zostawia seed sezonu');

select * from finish();
rollback;
