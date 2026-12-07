-- Testy perków wrodzonych władców sezonowych (#872, migracja `*_ruler_innate_perks.sql`, ADR 0096, 0112), `supabase test db`
-- (pgTAP). Kryteria: atak zapisuje władców obu stron z wyboru na sezon, gracz ich nie czyta; Wódz obcina limit łupu
-- z PvP do 90%; Wojewoda podnosi utrzymanie armii w ataku do 115% w górę i skraca szkolenie do 80%; Starosta podnosi
-- limit produkcji drewna i kamienia o 15 punktów; władca z zapisu zamku liczy się tylko, gdy jest znany.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(19);

-- bilans surowców ma własny test (`economy_growth_test.sql`): tu każdy zapis zamku dostaje kredyt bez limitu
create function pg_temp.economy_free() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' and tg_when = 'BEFORE' then
    new.economy_credit := '{1000000000, 1000000000, 1000000000, 1000000000}';
    return new;
  end if;
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set economy_credit = '{1000000000, 1000000000, 1000000000, 1000000000}',
    hide_credit = '{1000000000, 1000000000, 1000000000, 1000000000}' where player_id = new.player_id;
  perform set_config('session_replication_role', 'origin', true);
  return null;
end;
$$;
create trigger castles_economy_free before insert on public.castles
  for each row execute function pg_temp.economy_free();
create trigger castles_economy_free_after after insert or update of data on public.castles
  for each row execute function pg_temp.economy_free();

-- Sezon 2 trwa od doby; konta po jego starcie, więc ich zamki należą do Sezonu 2
select set_config('request.jwt.claims', '', true);
insert into public.seasons (starts_at, ends_at) values (now() - interval '50 days', now() - interval '2 hours');
update public.seasons set status = 'settled', settled_at = now() - interval '1 hour' where number = 1;
insert into public.seasons (starts_at, ends_at) values (now() - interval '1 day', now() + interval '30 days');
select private.season_tick();

-- A (Wódz) atakuje B (Komes), W to Wojewoda, K Kasztelan
create temp table test_ids (id uuid primary key) on commit drop;
insert into test_ids values
  ('00000000-0000-0000-0000-0000000872a1'), ('00000000-0000-0000-0000-0000000872b1'),
  ('00000000-0000-0000-0000-0000000872c1'), ('00000000-0000-0000-0000-0000000872d1');
insert into auth.users (id) select id from test_ids;
update public.players set attack_rating = 63300, defense_rating = 63300, age = 0 where id in (select id from test_ids);
insert into public.season_rulers (player_id, season, ruler)
select t.id::uuid, (select p.castle_season from public.players p where p.id = t.id::uuid), t.ruler
from (values ('00000000-0000-0000-0000-0000000872a1', 'wodz'), ('00000000-0000-0000-0000-0000000872b1', 'komes'),
  ('00000000-0000-0000-0000-0000000872c1', 'wojewoda')) as t(id, ruler);

-- Zamek z Dworem, dwoma Koszarami i Rybakiem (żywność 20 + 40 = 60), dwa oddziały po 10 toporników
create function pg_temp.castle(p_ruler text) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród', 'ruler', p_ruler),
    'grid', jsonb_build_object('buildings',
      '[[1, 5, 3, 30, 30, 2, 2], [2, 18, 3, 36, 30, 2, 2], [9, 18, 2, 50, 50, 2, 2], [3, 16, 1, 40, 30, 2, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', jsonb_build_array(1000, 1000, 1000, 0)),
    'research', jsonb_build_object('done', '["G21"]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[[1, 0, 10], [2, 0, 10]]'::jsonb))
$$;
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000872a1', 8721, 12, pg_temp.castle('wodz')),
  ('00000000-0000-0000-0000-0000000872b1', 8722, 12, pg_temp.castle('komes')),
  ('00000000-0000-0000-0000-0000000872c1', 8723, 12, pg_temp.castle('wojewoda')),
  ('00000000-0000-0000-0000-0000000872d1', 8724, 12, pg_temp.castle('kasztelan'));
set local session_replication_role = origin;

-- ---- władca z zapisu zamku ----
select is(private.castle_ruler('{"profile": {"ruler": "starosta"}}'), 'starosta', 'władca sezonowy z profilu');
select is(private.castle_ruler('{"profile": {"ruler": "kasztelan"}}'), null, 'Kasztelan bez perka');
select is(private.castle_ruler('{"profile": {"ruler": "krol"}}'), null, 'nieznany władca się nie liczy');
select is(private.castle_ruler('{"profile": "wodz"}'), null, 'zły kształt profilu');

-- ---- Starosta w limicie produkcji: gród 20 drewna i kamienia, ze Starostą 23 ----
select is(private.production_max('{}', '{"profile": {"ruler": "starosta"}}'),
  array[23, 23, 20, 0]::bigint[], 'Starosta: +15% drewna i kamienia, żywność bez zmian');
select is(private.production_max('{"profile": {"ruler": "starosta"}}', '{"profile": {"ruler": "komes"}}'),
  array[20, 20, 20, 0]::bigint[], 'liczy się władca nowego zapisu');

-- ---- Wojewoda w szkoleniu: jeden topornik więcej w Koszarach ----
select is((select need_ms from private.train_plan(pg_temp.castle('wojewoda'),
    pg_temp.castle('wojewoda') || '{"recruitment": {"squads": [[1, 0, 10], [2, 0, 10], [3, 0, 1]]}}') where kind = 18),
  (select need_ms * 80 / 100 from private.train_plan(pg_temp.castle('kasztelan'),
    pg_temp.castle('kasztelan') || '{"recruitment": {"squads": [[1, 0, 10], [2, 0, 10], [3, 0, 1]]}}') where kind = 18),
  'Wojewoda: szkolenie 80% czasu');

-- ---- atak: władcy z wyboru na sezon ----
set local role service_role;
create temp table started on commit drop as
  select * from public.begin_attack('00000000-0000-0000-0000-0000000872a1',
    '00000000-0000-0000-0000-0000000872b1', null, '[[0, 10], [0, 10]]', 872);
select is((select a.attacker_ruler from public.attacks a where a.id = (select attack_id from started)), 'wodz',
  'atak zapisuje władcę atakującego');
select is((select a.defender_ruler from public.attacks a where a.id = (select attack_id from started)), 'komes',
  'atak zapisuje władcę obrońcy');
select is((select a.defender_ruler from public.attacks a
    where a.id = (select attack_id from public.begin_attack('00000000-0000-0000-0000-0000000872d1', null, 0::smallint,
      '[[0, 10]]', 873))), null, 'atak na zamek-bota bez władcy obrońcy');
select is((select a.attacker_ruler from public.attacks a
    where a.attacker_id = '00000000-0000-0000-0000-0000000872d1'), null, 'Kasztelan to brak władcy');
create temp table l1 on commit drop as
  select * from public.launch_attack('00000000-0000-0000-0000-0000000872a1', (select attack_id from started),
    '[{"squad": 1, "manoeuvre": 0, "target": [-1, -1], "waypoints": [], "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]',
    null);

-- ---- Wódz w limicie łupu: zwykły limit drewna przy 60% to 60, z Wodzem 54 ----
select throws_ok(format($$select * from public.end_attack('00000000-0000-0000-0000-0000000872a1', %L,
    '{"won": true, "percent": 60, "stars": [false, true, true]}', '[55, 0, 0, 0]', '[10, 10]')$$,
    (select attack_id from started)), 'P0001', 'loot_too_high', 'Wódz: ponad 90% limitu odrzucone');
select lives_ok(format($$select * from public.end_attack('00000000-0000-0000-0000-0000000872a1', %L,
    '{"won": true, "percent": 60, "stars": [false, true, true]}', '[54, 0, 0, 0]', '[10, 10]')$$,
    (select attack_id from started)), 'Wódz: 90% limitu przyjęte');
-- attack_loot woła tylko serwer (właściciel funkcji), jak w `castle_doctrine_test.sql`
reset role;
select is(private.attack_loot((select a from public.attacks a where a.id = (select attack_id from started)),
    true, 60, '[10, 10]'), array[33, 33, 33, 0], 'łup z workera z Wodzem: po 54, przycięty do udźwigu 100');

set local role service_role;
-- ---- Wojewoda w utrzymaniu: 52 toporniki jedzą 60 (mieści się), 53 jedzą 61 (ponad 60) ----
select lives_ok($$insert into public.attacks (attacker_id, bot_idx, battle_seed, map_seed, attacker_army)
  values ('00000000-0000-0000-0000-0000000872c1', 0, 1, 1, '[[0, 10], [0, 10], [0, 10], [0, 10], [0, 10], [0, 2]]')$$,
  'Wojewoda: 52 Ży/h × 115% w górę = 60 mieści się');
select throws_ok($$insert into public.attacks (attacker_id, bot_idx, battle_seed, map_seed, attacker_army)
  values ('00000000-0000-0000-0000-0000000872c1', 0, 2, 1, '[[0, 10], [0, 10], [0, 10], [0, 10], [0, 10], [0, 3]]')$$,
  'P0001', 'army_over_upkeep', 'Wojewoda: 53 Ży/h × 115% = 61 ponad produkcję');
select lives_ok($$insert into public.attacks (attacker_id, bot_idx, battle_seed, map_seed, attacker_army)
  values ('00000000-0000-0000-0000-0000000872d1', 0, 3, 1, '[[0, 10], [0, 10], [0, 10], [0, 10], [0, 10], [0, 3]]')$$,
  'bez Wojewody wyzwalacz nie sprawdza utrzymania');
reset role;

-- ---- gracz nie czyta władców ataku i nie woła funkcji serwera ----
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000872b1", "role": "authenticated"}', true);
set local role authenticated;
select throws_ok($$select attacker_ruler, defender_ruler from public.attacks limit 1$$, '42501', null,
  'gracz nie czyta władców ataku');
select throws_ok($$select private.castle_ruler('{}')$$, '42501', null, 'gracz nie woła funkcji serwera');
reset role;

select * from finish();
rollback;
