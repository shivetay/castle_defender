-- Testy szybkiej bitwy za złoto (#260, ADR 0082), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: gracz i anon nie piszą ani nie czytają `quick` i nie wołają `mark_quick_attack` / `mark_quick_wave`;
-- oznaczenie cudzej albo nieznanej bitwy to błąd, zakończonej własnej nic nie zmienia; każda szybka bitwa (atak
-- i fala PvE) obniża górną granicę złota o QUICK_BATTLE_GOLD = 5, więc zapis zamku ze złotem ponad nią to
-- `gold_unbacked`; po resecie zamku szybkie bitwy liczą się od nowa. Reguła czasu w `submit_verification`: wynik bez
-- szybkiej bitwy szybszy niż oglądanie w tempie ×4 (ticks / 120 s od zatwierdzenia planu, zapas 3 s) to `too_fast`,
-- job `failed` bez skutków (łup, kampania, punkty PvE), a end_attack i attack_status zwracają `failed`; ten sam czas
-- w szybkiej bitwie i wolniejszy wynik bez niej to `verified`; porzuconego ataku reguła nie dotyczy.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(49);

-- Q atakuje boty i gra fale, O to obcy gracz. Ranking w paśmie 62 600 (bez prawdziwych graczy), bo testy biegną też
-- na projekcie w chmurze, w transakcji, która się cofa. Kolejka i tryby też wracają po rollbacku.
create temp table test_ids (id uuid primary key) on commit drop;
insert into test_ids values ('00000000-0000-0000-0000-0000000260a1'), ('00000000-0000-0000-0000-0000000260b1');
insert into auth.users (id) select id from test_ids;
update public.players set attack_rating = 62600, defense_rating = 62600, age = 0 where id in (select id from test_ids);
delete from private.attack_verifications;
-- enforce: skutki ataku na bota dopiero z wyniku workera
update private.settings set value = 'enforce' where key = 'bot_verification_mode';

-- zamek jak w bot_verification_test: dwa oddziały toporników po 10 (unoszą 5 na jednostkę), badania A1 i A7
insert into public.castles (player_id, map_seed, save_version, data)
select t.id, 2600, 8, jsonb_build_object(
  'profile', jsonb_build_object('castle_name', 'Gród'),
  'grid', jsonb_build_object('buildings', '[[1, 5, 3, 30, 30, 2, 2], [2, 18, 3, 36, 30, 2, 2], [9, 18, 2, 50, 50, 2, 2], [3, 16, 1, 40, 30, 2, 2]]'::jsonb),
  'economy', jsonb_build_object('amounts', jsonb_build_array(1000, 1000, 1000, 100)),
  'research', jsonb_build_object('done', '["A1", "A2", "G18", "G19", "A43", "A7"]'::jsonb),
  'recruitment', jsonb_build_object('squads', '[[1, 0, 10], [2, 0, 10]]'::jsonb))
from test_ids t;

create temp table plan_ok (v jsonb) on commit drop;
insert into plan_ok values ('[{"squad": 1, "manoeuvre": 0, "target": [-1, -1], "waypoints": [], "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]');
create temp table runs (n int primary key, attack_id uuid) on commit drop;
create temp table gold (k text primary key, v bigint) on commit drop;
grant select, insert on runs, plan_ok to service_role;
grant select on runs to authenticated, anon;

-- start ataku na zamek-bota 0 z planem jak Edge Function start_attack (#413)
create function pg_temp.bot(n int) returns uuid language plpgsql as $$
declare
  v uuid;
begin
  select attack_id into v from public.begin_bot_attack('00000000-0000-0000-0000-0000000260a1', 0::smallint,
    '[[0, 10], [0, 10]]', 2600 + n, (select p.v from plan_ok p), null, 501);
  insert into runs values (n, v);
  return v;
end;
$$;
create function pg_temp.id(k int) returns uuid language sql as $$
  select attack_id from runs where n = k;
$$;
grant execute on function pg_temp.id(int) to service_role, authenticated, anon;
-- koniec ataku z wynikiem z telefonu (wygrana 100 %, wszyscy ocaleli); zwraca status z end_attack
create function pg_temp.finish(n int) returns text language sql as $$
  select status from public.end_attack('00000000-0000-0000-0000-0000000260a1', pg_temp.id(n),
    '{"won": true, "percent": 100, "stars": [true, true, true]}', '[0, 0, 0, 0]', '[10, 10]');
$$;
create function pg_temp.err(q text) returns text language plpgsql as $$
begin
  execute q;
  return 'ok';
exception when others then
  return sqlerrm;
end;
$$;
grant execute on function pg_temp.err(text) to service_role, authenticated, anon;
-- zapytanie jako rola verifier: wynik jako tekst albo komunikat błędu
create function pg_temp.v(q text) returns text language plpgsql as $$
declare
  r text;
begin
  set local role verifier;
  execute q into r;
  reset role;
  return coalesce(r, '<null>');
exception when others then
  return sqlerrm;
end;
$$;
create function pg_temp.claim() returns jsonb language sql as $$
  select nullif(pg_temp.v($q$select private.claim_verification('worker-260')$q$), '<null>')::jsonb;
$$;
-- wynik workera jak VerifyJob.verify: wygrana 100 %, 1800 ticków (60 s bitwy, w tempie ×4 15 s)
create function pg_temp.submit(k int) returns text language sql as $$
  select pg_temp.v(format('select private.submit_verification(%L, %L)', pg_temp.id(k),
    jsonb_build_object('won', true, 'percent', 100, 'stars', '[true, true, true]'::jsonb,
      'destroyed_ids', '[3, 7]'::jsonb, 'survivors', '[10, 10]'::jsonb, 'ticks', 1800, 'checksum', 2600,
      'sim_version', 501)));
$$;
-- zatwierdzenie planu cofnięte o `p_ago` przed końcem bitwy (w transakcji now() stoi w miejscu)
create function pg_temp.took(k int, p_ago interval) returns int language sql as $$
  update public.attacks set launched_at = finished_at - p_ago where id = pg_temp.id(k) returning 1;
$$;
create function pg_temp.gold_left() returns bigint language sql as $$
  select private.ruler_gold_left('00000000-0000-0000-0000-0000000260a1', '{}', 0);
$$;
create function pg_temp.beaten() returns smallint language sql as $$
  select bots_beaten from public.players where id = '00000000-0000-0000-0000-0000000260a1';
$$;
create function pg_temp.pve() returns integer language sql as $$
  select pve_points from public.players where id = '00000000-0000-0000-0000-0000000260a1';
$$;

-- ---- uprawnienia: tylko serwer ----
set local role service_role;
create temp table b1 on commit drop as select pg_temp.bot(1);
create temp table w1 on commit drop as
  select run_id from public.begin_wave('00000000-0000-0000-0000-0000000260a1', 0);
grant select on w1 to authenticated, anon;
reset role;

select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000260a1", "role": "authenticated"}', true);
set local role authenticated;
select throws_ok(format($$update public.attacks set quick = true where id = %L$$, pg_temp.id(1)), '42501', null,
  'gracz nie oznaczy ataku jako szybkiego');
select throws_ok($$select quick from public.attacks$$, '42501', null, 'gracz nie czyta quick ataku');
select throws_ok(format($$update public.pve_wave_runs set quick = true where id = %L$$, (select run_id from w1)),
  '42501', null, 'gracz nie oznaczy fali jako szybkiej');
select alike(pg_temp.err(format($$select public.mark_quick_attack('00000000-0000-0000-0000-0000000260a1', %L)$$,
  pg_temp.id(1))), 'permission denied%', 'gracz nie wywoła mark_quick_attack');
select alike(pg_temp.err(format($$select public.mark_quick_wave('00000000-0000-0000-0000-0000000260a1', %L)$$,
  (select run_id from w1))), 'permission denied%', 'gracz nie wywoła mark_quick_wave');
reset role;
set local role anon;
select alike(pg_temp.err(format($$select public.mark_quick_attack('00000000-0000-0000-0000-0000000260a1', %L)$$,
  pg_temp.id(1))), 'permission denied%', 'anon nie wywoła mark_quick_attack');
select alike(pg_temp.err(format($$select public.mark_quick_wave('00000000-0000-0000-0000-0000000260a1', %L)$$,
  (select run_id from w1))), 'permission denied%', 'anon nie wywoła mark_quick_wave');
reset role;
select is((select quick from public.attacks where id = pg_temp.id(1)), false, 'atak domyślnie bez szybkiej bitwy');
select is((select quick from public.pve_wave_runs where id = (select run_id from w1)), false,
  'fala domyślnie bez szybkiej bitwy');

-- ---- oznaczenie: tylko własna bitwa w toku ----
insert into gold values ('start', pg_temp.gold_left());
set local role service_role;
select alike(pg_temp.err(format($$select public.mark_quick_attack('00000000-0000-0000-0000-0000000260b1', %L)$$,
  pg_temp.id(1))), '%attack_not_found%', 'cudzy atak: attack_not_found');
select alike(pg_temp.err($$select public.mark_quick_attack('00000000-0000-0000-0000-0000000260a1',
  '00000000-0000-0000-0000-00000000dead')$$), '%attack_not_found%', 'nieznany atak: attack_not_found');
select alike(pg_temp.err(format($$select public.mark_quick_wave('00000000-0000-0000-0000-0000000260b1', %L)$$,
  (select run_id from w1))), '%wave_not_found%', 'cudza fala: wave_not_found');
select alike(pg_temp.err($$select public.mark_quick_wave('00000000-0000-0000-0000-0000000260a1',
  '00000000-0000-0000-0000-00000000dead')$$), '%wave_not_found%', 'nieznana fala: wave_not_found');
reset role;
select is((select quick from public.attacks where id = pg_temp.id(1)), false, 'odrzucone oznaczenie nic nie zmienia');
select is(pg_temp.gold_left(), (select v from gold where k = 'start'), 'bez szybkiej bitwy granica złota bez zmian');

set local role service_role;
select lives_ok(format($$select public.mark_quick_attack('00000000-0000-0000-0000-0000000260a1', %L)$$, pg_temp.id(1)),
  'własny atak w toku oznaczony');
reset role;
select is((select quick from public.attacks where id = pg_temp.id(1)), true, 'atak jest szybki');
select is(pg_temp.gold_left(), (select v from gold where k = 'start') - 5, 'szybki atak: granica złota niżej o 5');
set local role service_role;
select lives_ok(format($$select public.mark_quick_attack('00000000-0000-0000-0000-0000000260a1', %L)$$, pg_temp.id(1)),
  'ponowne oznaczenie przechodzi');
reset role;
select is(pg_temp.gold_left(), (select v from gold where k = 'start') - 5, 'ponowne oznaczenie nie liczy się drugi raz');

set local role service_role;
select lives_ok(format($$select public.mark_quick_wave('00000000-0000-0000-0000-0000000260a1', %L)$$,
  (select run_id from w1)), 'własna fala w toku oznaczona');
reset role;
select is((select quick from public.pve_wave_runs where id = (select run_id from w1)), true, 'fala jest szybka');
select is(pg_temp.gold_left(), (select v from gold where k = 'start') - 10, 'szybka fala: granica złota niżej o kolejne 5');

-- zakończona fala: oznaczenie nic nie zmienia
update public.pve_wave_runs set started_at = now() - interval '1 minute' where id = (select run_id from w1);
set local role service_role;
select is((select status from public.end_wave('00000000-0000-0000-0000-0000000260a1', (select run_id from w1), false)),
  'lost', 'szybka fala zakończona');
create temp table w2 on commit drop as
  select run_id from public.begin_wave('00000000-0000-0000-0000-0000000260a1', 0);
select is((select status from public.end_wave('00000000-0000-0000-0000-0000000260a1', (select run_id from w2), false)),
  'lost', 'zwykła fala zakończona');
select lives_ok(format($$select public.mark_quick_wave('00000000-0000-0000-0000-0000000260a1', %L)$$,
  (select run_id from w2)), 'oznaczenie zakończonej fali przechodzi');
reset role;
select is((select quick from public.pve_wave_runs where id = (select run_id from w2)), false,
  'zakończona fala zostaje bez szybkiej bitwy');

-- ---- pokrycie złota w zapisie zamku ----
insert into gold values ('quick', pg_temp.gold_left());
select is(private.castle_economy_problem('00000000-0000-0000-0000-0000000260a1',
    jsonb_build_object('economy', jsonb_build_object('amounts', jsonb_build_array(0, 0, 0, (select v from gold where k = 'quick')))), 0),
  null::text, 'złoto w granicy po opłaconych szybkich bitwach przechodzi');
select is(private.castle_economy_problem('00000000-0000-0000-0000-0000000260a1',
    jsonb_build_object('economy', jsonb_build_object('amounts', jsonb_build_array(0, 0, 0, (select v from gold where k = 'start')))), 0),
  'gold_unbacked', 'złoto bez odjęcia opłaty za szybkie bitwy: gold_unbacked');

-- ---- reguła czasu: szybka bitwa od razu ----
set local role service_role;
select is(pg_temp.finish(1), 'verifying', 'szybki atak: wynik czeka na worker');
select lives_ok(format($$select public.mark_quick_attack('00000000-0000-0000-0000-0000000260a1', %L)$$, pg_temp.id(1)),
  'oznaczenie zakończonego ataku przechodzi');
reset role;
select is(pg_temp.claim() ->> 'attack_id', pg_temp.id(1)::text, 'worker bierze szybki atak');
select is(pg_temp.submit(1), 'verified', 'szybka bitwa: wynik od razu po zatwierdzeniu planu przyjęty');
select is(pg_temp.beaten(), 1::smallint, 'szybka bitwa: wygrana odblokowuje kampanię');

-- ---- reguła czasu: zwykła bitwa za szybko ----
insert into gold values ('pve', pg_temp.pve());
set local role service_role;
create temp table b2 on commit drop as select pg_temp.bot(2);
select is(pg_temp.finish(2), 'verifying', 'zwykły atak: wynik czeka na worker');
reset role;
create temp table t2 on commit drop as select pg_temp.took(2, interval '11 seconds');
select is(pg_temp.claim() ->> 'attack_id', pg_temp.id(2)::text, 'worker bierze zwykły atak');
select is(pg_temp.submit(2), 'too_fast', '1800 ticków w 11 s (mniej niż 15 s − 3 s): too_fast');
select is((select verification || ':' || coalesce(loot::text, '-') || ':' || (outcome_applied_at is null)::text
  from public.attacks where id = pg_temp.id(2)), 'failed:-:true', 'za szybki wynik: failed bez łupu i skutków');
select ok(not exists (select 1 from private.attack_verifications where attack_id = pg_temp.id(2)),
  'za szybki wynik schodzi z kolejki');
select is(pg_temp.pve(), (select v::integer from gold where k = 'pve'), 'za szybki wynik nie daje punktów PvE');
set local role service_role;
select is(pg_temp.finish(2), 'failed', 'end_attack po za szybkim wyniku: failed');
select is((select status from public.attack_status('00000000-0000-0000-0000-0000000260a1', pg_temp.id(2))), 'failed',
  'attack_status po za szybkim wyniku: failed');
reset role;

-- ---- reguła czasu: zwykła bitwa obejrzana w tempie ×4 ----
set local role service_role;
create temp table b3 on commit drop as select pg_temp.bot(3);
select is(pg_temp.finish(3), 'verifying', 'drugi zwykły atak czeka na worker');
reset role;
create temp table t3 on commit drop as select pg_temp.took(3, interval '12 seconds');
select is(pg_temp.claim() ->> 'attack_id', pg_temp.id(3)::text, 'worker bierze drugi zwykły atak');
select is(pg_temp.submit(3), 'verified', '1800 ticków w 12 s (15 s w tempie ×4 minus zapas 3 s): verified');
select ok((select outcome_applied_at is not null from public.attacks where id = pg_temp.id(3)),
  'wynik w czasie: skutki weszły');

-- ---- porzucony atak bez reguły czasu ----
set local role service_role;
create temp table b4 on commit drop as select pg_temp.bot(4);
reset role;
update public.attacks set status = 'abandoned' where id = pg_temp.id(4);
select is(pg_temp.claim() ->> 'attack_id', pg_temp.id(4)::text, 'porzucony atak z planem w kolejce');
select is(pg_temp.submit(4), 'verified', 'porzucony atak: wynik workera bez reguły czasu');

-- ---- reset zamku: szybkie bitwy liczą się od nowa ----
update public.players set castle_reset_at = now() + interval '1 second'
where id = '00000000-0000-0000-0000-0000000260a1';
select is(pg_temp.gold_left(), 175::bigint, 'po resecie szybkie bitwy sprzed niego nie obniżają granicy');

select * from finish();
rollback;
