-- Testy doktryn zamku z S5 Doktryna (#107, ADR 0047, migracja `*_castle_doctrine.sql`), uruchamiane przez
-- `supabase test db` (pgTAP). Kryteria: doktryna tylko przy zbadanym S5; pierwszy wybór darmowy i bez blokady;
-- każda zmiana 100 zł (wydatek w bilansie zapisu i w budżecie złota), potem blokada 8 h według zegara serwera;
-- zmiana bez pokrycia albo w blokadzie wraca do poprzedniej doktryny, a doktryny z S5 nie da się zdjąć; gracz nie
-- zapisze kolumn serwera; obcy gracz nie zmieni cudzego zamku; `launch_attack` i `attack_replay` oddają doktrynę
-- atakującego z serwera; Kupiecka: +15% łupu z gracza, +10% złota z zamku-bota i z fali PvE.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(39);

-- ---- doktryna z zapisu ----
select is(private.castle_doctrine('{"doctrine": 1}'), -1::smallint, 'bez S5 bez doktryny');
select is(private.castle_doctrine('{"doctrine": 1, "research": {"done": ["S1", "S3", "S5"]}}'), 1::smallint,
  'z S5 doktryna z zapisu');
select is(private.castle_doctrine('{"doctrine": 3, "research": {"done": ["S5"]}}'), -1::smallint, 'numer spoza 0..2');
select is(private.castle_doctrine('{"doctrine": "1", "research": {"done": ["S5"]}}'), -1::smallint, 'zły typ');
select is(private.castle_doctrine('{"research": {"done": ["S5"]}}'), -1::smallint, 'stary zapis bez pola');
select is(private.tech_tree() -> 'S5', '[2, ["S3"]]'::jsonb, 'drzewko zna S5: epoka III, wymaga S3');

-- skutki ataków od razu (tryb shadow), także gdy projekt w chmurze ma enforce
update private.settings set value = 'shadow' where key in ('verification_mode', 'bot_verification_mode');

-- ---- gracze i zamki ----
-- A: właściciel z S5, B: obcy gracz bez S5. Ranking w paśmie 64 107 (bez prawdziwych graczy).
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000107a1'),
  ('00000000-0000-0000-0000-0000000107b1');
update public.players set attack_rating = 64107, defense_rating = 64107 where id in ('00000000-0000-0000-0000-0000000107a1',
  '00000000-0000-0000-0000-0000000107b1');

-- Zamek z Dworem 1, badaniami `p_done`, doktryną `p_doctrine` (null: bez pola) i złotem `p_gold`.
create function pg_temp.castle(p_done jsonb, p_doctrine integer, p_gold integer) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 1, 30, 30, 2, 2]]}'::jsonb,
    'research', jsonb_build_object('done', p_done),
    'economy', jsonb_build_object('amounts', jsonb_build_array(0, 0, 0, p_gold)))
    || case when p_doctrine is null then '{}'::jsonb else jsonb_build_object('doctrine', p_doctrine) end
$$;
grant execute on function pg_temp.castle(jsonb, integer, integer) to authenticated;
create function pg_temp.push(p_doctrine integer, p_gold integer) returns void language sql as $$
  update public.castles set data = pg_temp.castle('["S1", "S3", "S5"]', p_doctrine, p_gold)
  where player_id = '00000000-0000-0000-0000-0000000107a1'
$$;
grant execute on function pg_temp.push(integer, integer) to authenticated;
create function pg_temp.state() returns table (doctrine smallint, paid integer, at timestamptz) language sql as $$
  select private.castle_doctrine(c.data), c.doctrine_paid, c.doctrine_changed_at
  from public.castles c where c.player_id = '00000000-0000-0000-0000-0000000107a1'
$$;

-- Stan wpisany wprost (bez wyzwalaczy): badania z S5 nie przeszłyby jednym zapisem sprawdzania czasu badań, a ten
-- test sprawdza doktrynę. Zapisy gracza zmieniają potem tylko doktrynę i złoto (pozostałe części się nie zmieniają).
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data, economy_credit) values
  ('00000000-0000-0000-0000-0000000107a1', 77, 12, pg_temp.castle('["S1", "S3", "S5"]', null, 150), '{0, 0, 0, 0}'),
  ('00000000-0000-0000-0000-0000000107b1', 78, 12, pg_temp.castle('["S1"]', null, 50), '{0, 0, 0, 0}');
set local session_replication_role = origin;

-- ---- wybór i zmiana przez właściciela ----
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000107a1", "role": "authenticated"}', true);
set local role authenticated;
select lives_ok($$select pg_temp.push(0, 150)$$, 'pierwszy wybór bez złota');
reset role;
select is((select doctrine from pg_temp.state()), 0::smallint, 'Rycerska przyjęta');
select is((select paid from pg_temp.state()), 0, 'pierwszy wybór darmowy');
select isnt((select at from pg_temp.state()), null::timestamptz, 'chwila wyboru zapisana');

set local role authenticated;
select throws_ok($$select pg_temp.push(1, 150)$$, 'PT422', 'economy_too_fast',
  'zmiana bez odjęcia 100 zł odrzucona (pierwszy wybór nie uruchomił blokady)');
select lives_ok($$select pg_temp.push(1, 50)$$, 'zmiana za 100 zł');
reset role;
select is((select doctrine from pg_temp.state()), 1::smallint, 'Murów przyjęta');
select is((select paid from pg_temp.state()), 1, 'płatna zmiana policzona');
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000107a1', '{}', 0), 75::bigint,
  'budżet złota: 175 − 100 za zmianę');

set local role authenticated;
select lives_ok($$select pg_temp.push(2, 50)$$, 'zmiana w blokadzie bez opłaty przechodzi');
reset role;
select is((select doctrine from pg_temp.state()), 1::smallint, 'w blokadzie 8 h doktryna wraca do poprzedniej');
select is((select paid from pg_temp.state()), 1, 'w blokadzie bez opłaty');
set local role authenticated;
select throws_ok($$select pg_temp.push(2, 0)$$, 'PT422', 'economy_hidden', 'złoto zabrane za odrzuconą zmianę: zapis odrzucony');
select lives_ok($$select pg_temp.push(-1, 50)$$, 'zapis bez doktryny przechodzi');
reset role;
select is((select doctrine from pg_temp.state()), 1::smallint, 'z S5 doktryny nie da się zdjąć');

-- 8 h później (chwila zmiany cofnięta wprost): budżet 75 zł nie pokrywa kolejnej zmiany
set local session_replication_role = replica;
update public.castles set doctrine_changed_at = now() - interval '9 hours'
  where player_id = '00000000-0000-0000-0000-0000000107a1';
set local session_replication_role = origin;
set local role authenticated;
select lives_ok($$select pg_temp.push(2, 50)$$, 'zmiana bez pokrycia nie przerywa zapisu');
reset role;
select is((select doctrine from pg_temp.state()), 1::smallint, 'zmiana bez pokrycia 100 zł wraca do poprzedniej');

-- ---- uprawnienia: kolumny serwera, obcy gracz ----
set local role authenticated;
select throws_ok($$update public.castles set doctrine_paid = 0 where player_id = '00000000-0000-0000-0000-0000000107a1'$$,
  '42501', null, 'gracz nie zapisze doctrine_paid');
select throws_ok($$update public.castles set doctrine_changed_at = null
    where player_id = '00000000-0000-0000-0000-0000000107a1'$$, '42501', null, 'gracz nie zapisze doctrine_changed_at');
select is_empty($$update public.castles set data = pg_temp.castle('["S1", "S3", "S5"]', 2, 0)
  where player_id = '00000000-0000-0000-0000-0000000107b1' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.castle_doctrine('{}')$$, '42501', null, 'gracz nie woła funkcji serwera');
select throws_ok($$select attacker_doctrine from public.attacks limit 1$$, '42501', null,
  'gracz nie czyta doktryny atakującego');
-- B bez S5: doktryna z zapisu odpada
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000107b1", "role": "authenticated"}', true);
select lives_ok($$update public.castles set data = pg_temp.castle('["S1"]', 2, 50)
  where player_id = '00000000-0000-0000-0000-0000000107b1'$$, 'zapis bez S5 z doktryną przechodzi');
reset role;
select is((select (c.data ->> 'doctrine')::integer from public.castles c
    where c.player_id = '00000000-0000-0000-0000-0000000107b1'), -1, 'bez S5 serwer zapisuje brak doktryny');

-- ---- atak: doktryna atakującego z serwera i Kupiecka w łupie ----
-- A ma Kupiecką (wpisaną wprost), atakuje B; zapasy B z kopii zamku: 1000 drewna, 100 złota
set local session_replication_role = replica;
update public.castles set data = pg_temp.castle('["S1", "S3", "S5"]', 2, 50)
  where player_id = '00000000-0000-0000-0000-0000000107a1';
set local session_replication_role = origin;
insert into public.attacks (id, attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot,
    attacker_army)
  values ('00000000-0000-0000-0000-00000107aaa1', '00000000-0000-0000-0000-0000000107a1',
    '00000000-0000-0000-0000-0000000107b1', 78, 1, '{}', '{"economy": {"amounts": [1000, 0, 0, 100]}}',
    '[[0, 10], [0, 10]]');
set local role service_role;
select is((select doctrine from public.launch_attack('00000000-0000-0000-0000-0000000107a1',
    '00000000-0000-0000-0000-00000107aaa1',
    '[{"squad": 1, "manoeuvre": 0, "target": [-1, -1], "waypoints": [], "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]',
    null)), 2::smallint, 'launch_attack oddaje doktrynę atakującego z zamku na serwerze');
-- limit drewna przy 60%: 1000 * 50 / 100 * 20 / 100 * 60 / 100 = 60, z Kupiecką 69
select throws_ok($$select * from public.end_attack('00000000-0000-0000-0000-0000000107a1',
    '00000000-0000-0000-0000-00000107aaa1', '{"won": true, "percent": 60, "stars": [false, true, true]}',
    '[70, 0, 0, 0]', '[10, 10]')$$, 'P0001', 'loot_too_high', 'ponad 115% limitu: odrzucone');
select lives_ok($$select * from public.end_attack('00000000-0000-0000-0000-0000000107a1',
    '00000000-0000-0000-0000-00000107aaa1', '{"won": true, "percent": 60, "stars": [false, true, true]}',
    '[69, 0, 0, 0]', '[10, 10]')$$, 'Kupiecka: 115% limitu przyjęte');
select is((select doctrine from public.attack_replay('00000000-0000-0000-0000-0000000107b1',
    '00000000-0000-0000-0000-00000107aaa1')), 2::smallint, 'powtórka u obrońcy z tą samą doktryną');
reset role;

-- łup z wyniku workera (attack_loot) tak samo: drewno 60 → 69, złoto 100 * 50 / 100 * 20 / 100 * 60 / 100 = 6 → 6
select is((select private.attack_loot(t, true, 60, '[10, 10]') from public.attacks t
    where t.id = '00000000-0000-0000-0000-00000107aaa1'), '{69, 0, 0, 6}'::integer[],
  'łup z wyniku workera z Kupiecką');

-- zamek-bot 30: skarbiec złota 20 + 10 * 30 = 320, przy 100%: 32, z Kupiecką 35
insert into public.attacks (id, attacker_id, bot_idx, map_seed, battle_seed, attacker_army, attacker_doctrine)
  values ('00000000-0000-0000-0000-00000107bbb1', '00000000-0000-0000-0000-0000000107a1', 30, 1, 1,
    '[[0, 10], [0, 10]]', 2);
set local role service_role;
select throws_ok($$select * from public.end_attack('00000000-0000-0000-0000-0000000107a1',
    '00000000-0000-0000-0000-00000107bbb1', '{"won": true, "percent": 100, "stars": [true, true, true]}',
    '[0, 0, 0, 36]', '[10, 10]')$$, 'P0001', 'loot_too_high', 'bot: ponad 110% złota odrzucone');
select lives_ok($$select * from public.end_attack('00000000-0000-0000-0000-0000000107a1',
    '00000000-0000-0000-0000-00000107bbb1', '{"won": true, "percent": 100, "stars": [true, true, true]}',
    '[0, 0, 0, 35]', '[10, 10]')$$, 'bot: 110% złota przyjęte');

-- ---- fala PvE: złoto z Kupiecką ----
create temp table wave_run on commit drop as
  select run_id from public.begin_wave('00000000-0000-0000-0000-0000000107a1', 0);
update public.pve_wave_runs set started_at = now() - interval '1 minute' where id = (select run_id from wave_run);
select is((select reward from public.end_wave('00000000-0000-0000-0000-0000000107a1', (select run_id from wave_run), true)),
  '{100, 50, 100, 11}'::integer[], 'fala z Kupiecką: 10 → 11 złota');
reset role;
-- 50 + 125 + 1 (dodatek z fali) + 35 (złoto z bota) − 100 (zmiana doktryny)
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000107a1', '{}', 0), 111::bigint,
  'budżet złota z dodatkiem z fali i łupem z bota');

select * from finish();
rollback;
