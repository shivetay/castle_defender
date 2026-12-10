-- Testy perków władcy epoki III i zamiany perka (#39, ADR 0054, migracja `*_ruler_perks_age_three.sql`), uruchamiane
-- przez `supabase test db` (pgTAP). Kryteria: serwer liczy poziom 3 linii i perk zamiany z badań (od epoki III), perk
-- zamiany zastępuje linię, dwa perki zamiany to brak perka; S14 kosztuje i trwa 3 razy więcej; zamiana perka z linii
-- kosztuje 500 zł (wydatek w bilansie zapisu i w budżecie złota, odmowa bez pokrycia), zamek bez perka z linii nie
-- płaci; gracz nie zapisze kolumny stanu zamiany i nie zmieni cudzego zamku; Kupiec daje +10% złota z fali PvE.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(32);

-- Zamek epoki III (Dwór 11 i technologie przejścia) z badaniami `p_done`.
create function pg_temp.age3(p_done jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 11, 30, 30, 2, 2]]}'::jsonb,
    'research', jsonb_build_object('done', '["O1", "G1", "A7", "G6"]'::jsonb || p_done))
$$;
create function pg_temp.age2(p_done jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 6, 30, 30, 2, 2]]}'::jsonb,
    'research', jsonb_build_object('done', '["O1", "G1", "A7"]'::jsonb || p_done))
$$;

-- ---- perk z badań (RulerPerks.from_done) ----
select is(private.castle_ruler_perk(pg_temp.age3('["A60", "A61", "A62"]')), 8::smallint, 'A62: Oblegający');
select is(private.castle_ruler_perk(pg_temp.age3('["O23", "O24", "O28"]')), 9::smallint, 'O28: Gospodarz grodu III');
select is(private.castle_ruler_perk(pg_temp.age3('["G25", "G26", "G27"]')), 10::smallint, 'G27: Kupiec');
select is(private.castle_ruler_perk(pg_temp.age3('["U14", "U15", "U16"]')), 11::smallint, 'U16: Ukochany władca III');
select is(private.castle_ruler_perk(pg_temp.age2('["A60", "A61", "A62"]')), 1::smallint, 'poziom 3 w epoce II: Łupieżca');
select is(private.castle_ruler_perk(pg_temp.age3('["A60", "A62"]')), 0::smallint, 'poziom 3 bez poziomu 2: Zdobywca');
select is(private.castle_ruler_perk(pg_temp.age3('["S14", "A63"]')), 12::smallint, 'A63: Wódz-uzdrowiciel');
select is(private.castle_ruler_perk(pg_temp.age3('["U14", "U15", "U16", "S14", "O29"]')), 13::smallint,
  'perk zamiany zastępuje linię');
select is(private.castle_ruler_perk(pg_temp.age3('["S14", "A63", "O29"]')), -1::smallint, 'dwa perki zamiany: brak');
select is(private.castle_ruler_perk(pg_temp.age2('["S14", "O29"]')), -1::smallint, 'perk zamiany poniżej epoki III');

-- ---- drzewko, koszt i czas ----
select is(private.tech_tree() -> 'S14', '[2, ["S5"]]'::jsonb, 'S14: epoka III, wymaga S5');
select is(private.tech_tree() -> 'A63', '[2, ["S14"]]'::jsonb, 'A63 wymaga S14');
select is(private.tech_tree() -> 'G27', '[2, ["G26"]]'::jsonb, 'G27 wymaga G26');
select is(private.research_spend('{"research": {"done": ["S5"]}}', '{"research": {"done": ["S5"], "active": {"code": "S14"}}}'),
  array[5130, 3075, 6155, 6155]::bigint[], 'S14 kosztuje 3 razy więcej niż z drzewka');
select is(private.research_spend('{"research": {"done": ["S14"]}}', '{"research": {"done": ["S14"], "active": {"code": "A63"}}}'),
  array[3725, 1240, 2480, 825]::bigint[], 'umiejętność zamiany: koszt z drzewka (opłatę liczy wyzwalacz)');
select is(private.research_head_ms('{"research": {"done": ["S5"], "active": {"code": "S14"}}}'), 48600000::bigint,
  'S14 w toku: 13,5 h');
select is(private.research_need_ms('{S5}', '{S5,S14}'), 48600000::numeric, 'S14 zbadane: 13,5 h');

-- ---- zamiana perka: opłata 500 zł ----
update private.settings set value = 'shadow' where key in ('verification_mode', 'bot_verification_mode');
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000039a1'),
  ('00000000-0000-0000-0000-0000000039b1'),
  ('00000000-0000-0000-0000-0000000039c1');
update public.players set attack_rating = 63939, defense_rating = 63939 where id in ('00000000-0000-0000-0000-0000000039a1',
  '00000000-0000-0000-0000-0000000039b1', '00000000-0000-0000-0000-0000000039c1');

-- Zamek z Dworem 1, badaniami `p_done`, badaniem w toku `p_active` i złotem `p_gold`.
create function pg_temp.castle(p_done jsonb, p_active text, p_gold integer) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 1, 30, 30, 2, 2]]}'::jsonb,
    'research', jsonb_build_object('done', p_done)
      || case when p_active is null then '{}'::jsonb else jsonb_build_object('active', jsonb_build_object('code', p_active)) end,
    'economy', jsonb_build_object('amounts', jsonb_build_array(0, 0, 0, p_gold)))
$$;
grant execute on function pg_temp.castle(jsonb, text, integer) to authenticated;
create function pg_temp.push(p_player uuid, p_done jsonb, p_gold integer) returns void language sql as $$
  update public.castles set data = pg_temp.castle(p_done, 'A63', p_gold) where player_id = p_player
$$;
grant execute on function pg_temp.push(uuid, jsonb, integer) to authenticated;
create function pg_temp.swap(p_player uuid) returns smallint language sql as $$
  select c.ruler_perk_swap from public.castles c where c.player_id = p_player
$$;

-- Stan wpisany wprost (bez wyzwalaczy): A ma linię Zdobywcy i S14, a A63 jest już w toku w poprzednim zapisie,
-- więc kolejny zapis nie liczy kosztu badania, tylko opłatę za zamianę. B tak samo, ale bez złota na zamianę.
-- C nie ma perka z linii. A i C mają 1000 zł łupu z zakończonego ataku (źródło złota w budżecie).
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data, economy_credit) values
  ('00000000-0000-0000-0000-0000000039a1', 77, 12,
    pg_temp.castle('["S1", "S3", "S5", "S14", "A60"]', 'A63', 600), '{0, 0, 0, 0}'),
  ('00000000-0000-0000-0000-0000000039b1', 78, 12,
    pg_temp.castle('["S1", "S3", "S5", "S14", "A60"]', 'A63', 150), '{0, 0, 0, 0}'),
  ('00000000-0000-0000-0000-0000000039c1', 79, 12,
    pg_temp.castle('["S1", "S3", "S5", "S14"]', 'A63', 600), '{0, 0, 0, 0}');
insert into public.attacks (id, attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot,
    attacker_army, status, result, loot, finished_at, bot_idx)
  values ('00000000-0000-0000-0000-00000039aaa1', '00000000-0000-0000-0000-0000000039a1', null, 1, 1, '{}', '{}',
    '[[0, 1]]', 'finished', '{"won": true}', '{0, 0, 0, 1000}', now(), 0),
  ('00000000-0000-0000-0000-00000039ccc1', '00000000-0000-0000-0000-0000000039c1', null, 1, 1, '{}', '{}',
    '[[0, 1]]', 'finished', '{"won": true}', '{0, 0, 0, 1000}', now(), 0);
set local session_replication_role = origin;

select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000039a1', '{}', 0), 1175::bigint,
  'budżet złota A przed zamianą: 175 + 1000');

select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000039a1", "role": "authenticated"}', true);
set local role authenticated;
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000000039a1', '["S1", "S3", "S5", "S14", "A60"]', 600)$$,
  'PT422', 'economy_too_fast', 'zamiana bez odjęcia 500 zł odrzucona');
select lives_ok($$select pg_temp.push('00000000-0000-0000-0000-0000000039a1', '["S1", "S3", "S5", "S14", "A60"]', 100)$$,
  'zamiana za 500 zł');
reset role;
select is(pg_temp.swap('00000000-0000-0000-0000-0000000039a1'), 2::smallint, 'zamiana opłacona');
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000039a1', '{}', 0), 675::bigint,
  'budżet złota: 1175 − 500 za zamianę');

-- kolejny zapis po zamianie nie każe płacić drugi raz, a stan nie maleje
set local role authenticated;
select lives_ok($$select pg_temp.push('00000000-0000-0000-0000-0000000039a1', '["S1", "S3", "S5", "S14", "A60"]', 100)$$,
  'kolejny zapis bez drugiej opłaty');
reset role;
select is(pg_temp.swap('00000000-0000-0000-0000-0000000039a1'), 2::smallint, 'stan zamiany nie maleje');

-- B: brak pokrycia 500 zł w budżecie złota (175)
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000039b1", "role": "authenticated"}', true);
set local role authenticated;
select throws_ok($$select pg_temp.push('00000000-0000-0000-0000-0000000039b1', '["S1", "S3", "S5", "S14", "A60"]', 0)$$,
  'PT422', 'ruler_swap_unbacked', 'zamiana bez pokrycia w budżecie złota odrzucona');
reset role;
select is(pg_temp.swap('00000000-0000-0000-0000-0000000039b1'), 0::smallint, 'bez zamiany stan bez zmian');

-- C: perk zamiany bez perka z linii jest bez opłaty
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000039c1", "role": "authenticated"}', true);
set local role authenticated;
select lives_ok($$select pg_temp.push('00000000-0000-0000-0000-0000000039c1', '["S1", "S3", "S5", "S14"]', 600)$$,
  'perk zamiany bez linii: bez opłaty');
reset role;
select is(pg_temp.swap('00000000-0000-0000-0000-0000000039c1'), 0::smallint, 'bez linii bez zamiany');

-- ---- uprawnienia ----
set local role authenticated;
select throws_ok($$update public.castles set ruler_perk_swap = 0 where player_id = '00000000-0000-0000-0000-0000000039c1'$$,
  '42501', null, 'gracz nie zapisze ruler_perk_swap');
select is_empty($$update public.castles set data = pg_temp.castle('["S1"]', null, 0)
  where player_id = '00000000-0000-0000-0000-0000000039a1' returning player_id$$, 'cudzy zamek: 0 wierszy');
reset role;

-- ---- Kupiec w nagrodzie fali PvE ----
set local session_replication_role = replica;
update public.castles set data = pg_temp.age3('["G25", "G26", "G27"]') where player_id = '00000000-0000-0000-0000-0000000039c1';
insert into public.pve_wave_runs (id, player_id, wave, started_at)
  values ('00000000-0000-0000-0000-00000039dddd', '00000000-0000-0000-0000-0000000039c1', 0, now() - interval '1 minute');
set local session_replication_role = origin;
set local role service_role;
select lives_ok($$select public.end_wave('00000000-0000-0000-0000-0000000039c1', '00000000-0000-0000-0000-00000039dddd', true)$$,
  'koniec fali z Kupcem');
reset role;
-- PveWaves.REWARDS[0] = [100, 50, 100, 10]: złoto 10 → 11
select is((select r.reward from public.pve_wave_runs r where r.id = '00000000-0000-0000-0000-00000039dddd'),
  array[100, 50, 100, 11]::integer[], 'Kupiec: +10% złota z fali');

select * from finish();
rollback;
