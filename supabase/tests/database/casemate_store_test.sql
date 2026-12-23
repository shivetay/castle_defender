-- Testy ochrony zapasów przed łupem PvP (#609, #1086, ADR 0233, migracja `*_casemate_store.sql`), uruchamiane przez
-- `supabase test db` (pgTAP).
-- Kryteria: G11 (IV, po G8) chroni 65%, a Magazyn kazamatowy (rodzaj 69, po G16, od VI.1, jeden na zamek, 2×2) 70–78%; liczy
-- się najwyższa ochrona, także za reklamę (60%), bez sumowania. Stan bierze kopia zamku z chwili startu ataku. Łup z telefonu
-- serwer sprawdza z 50% i przycina, a z wyniku workera liczy od razu. Reklama ochrony odmawia zamkowi, który chroni co
-- najmniej 60%. Właściciel stawia budynek za pełną cenę po G16; bez G16, za darmo i w cudzym zamku się nie da. Te same
-- liczby liczy `tests/test_casemate_store.gd`. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(45);

-- Epoka VI jest zamknięta dla graczy (`private.open_ages`, ADR 0182), a ten test sprawdza jej treść: otwiera ją w swojej
-- transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 6';

-- ---- drzewko i koszty ----
select is(private.tech_tree() -> 'G11', '[3, ["G8"]]'::jsonb, 'G11: epoka IV, po G8');
select is(private.tech_tree() -> 'G16', '[5, ["G11"]]'::jsonb, 'G16: epoka VI, po G11');
select is(private.research_tech() -> 'G11', '[11520, 5760, 5760, 0, 26640000]'::jsonb, 'koszt i czas G11');
select is(private.research_tech() -> 'G16', '[195840, 97920, 97920, 0, 43200000]'::jsonb, 'koszt i czas G16');
select is(private.build_cost(69, 26), '{71160, 88950, 23720, 3558}'::bigint[], 'Magazyn kazamatowy VI.1: 59300 procent kosztu bazowego');
select is(private.build_cost(69, 30), '{147600, 184500, 49200, 7380}'::bigint[], 'Magazyn kazamatowy VI.5');
select is(private.build_cost(68, 26), '{88950, 83020, 59300, 7116}'::bigint[], 'Sztab bez zmian');
select is(private.new_building_ms(69, 26), 540000000::bigint, 'nowy budynek: czas samego poziomu 26 (60 s × 9000)');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 69, 27, 0, 0, 2, 2]]}}') p), 2::bigint,
  'VI.2: opłacone tylko poziomy 26 i 27');
select is(private.queue_head_ms('{"grid": {"buildings": [[7, 69, 0, 0, 0, 2, 2]]},
    "queue": {"orders": [{"building_id": 7, "level": 26}]}}'), 540000000::bigint, 'plac budowy w kolejce: czas od 26');

-- p_codes i wszystkie ich wymagania z drzewka
create function pg_temp.done(p_codes text[]) returns jsonb language sql security definer set search_path = '' as $$
  with recursive need(code) as (
    select unnest(p_codes)
    union
    select r.v from need n, jsonb_array_elements_text(private.tech_tree() -> n.code -> 1) r(v))
  select jsonb_agg(code order by code collate "C") from need
$$;
create function pg_temp.all_done() returns jsonb language sql as
  $$select pg_temp.done('{O1, G1, A7, G30, G6, G31, A12, G32, O14, G33, O19, G15, O10, O20, O21, O22, G16}')$$;
grant execute on function pg_temp.done(text[]), pg_temp.all_done() to authenticated;
-- zamek z Dworem `p_manor`, budynkami `p_more`, technologiami, zapasami i kolejką; Magazyn VI.1 mieści 89 500 sztuk
create function pg_temp.castle(p_more jsonb, p_manor integer default 26, p_done jsonb default pg_temp.all_done(),
    p_amounts jsonb default '[0, 0, 0, 0]', p_queue jsonb default '[]') returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2),
      jsonb_build_array(2, 25, p_manor, 40, 40, 2, 2)) || p_more),
    'research', jsonb_build_object('done', p_done), 'economy', jsonb_build_object('amounts', p_amounts),
    'queue', jsonb_build_object('orders', p_queue),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb))
$$;
grant execute on function pg_temp.castle(jsonb, integer, jsonb, jsonb, jsonb) to authenticated;


-- ---- G16, poziomy, kształt, jeden na zamek ----
select ok(not private.locked_new_building(pg_temp.castle('[]'), pg_temp.castle('[[7, 69, 26, 2, 2, 2, 2]]')), 'po G16 wolno');
select ok(private.locked_new_building(pg_temp.castle('[]'), pg_temp.castle('[[7, 69, 0, 2, 2, 2, 2]]', 26, pg_temp.all_done() - 'G16')),
  'bez G16 nawet plac budowy zablokowany');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 69, 26, 2, 2, 2, 2]]')), null, 'VI.1 przy Dworze VI.1 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 69, 26, 2, 2, 2, 2], [8, 68, 26, 6, 2, 2, 2]]')), null,
  'obok Sztabu przechodzi: limit osobny dla rodzaju');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 69, 25, 2, 2, 2, 2]]')), 'bad_building', 'poziom 25 odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 69, 26, 2, 2, 1, 1]]')), 'bad_building', '1×1 odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 69, 26, 2, 2, 2, 2], [8, 1, 1, 3, 3, 1, 1]]')), 'bad_building',
  'na kratce muru odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 69, 26, 2, 2, 2, 2], [8, 69, 0, 6, 2, 2, 2]]')), 'bad_building',
  'drugi odrzucony, także jako plac budowy');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 69, 0, 2, 2, 2, 2]]', 25)), 'bad_building',
  'w epoce V nawet plac budowy odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 69, 27, 2, 2, 2, 2]]')), 'building_over_manor',
  'VI.2 przy Dworze VI.1 odrzucony');

-- ---- procent ochrony ----
select is(private.protected_percent('{}'), 50, 'pusty zamek: 50');
select is(private.protected_percent('{"research": {"done": "G11"}}'), 50, 'zepsuta lista badań: 50');
select is(private.protected_percent('{"research": {"done": ["G11"]}}'), 65, 'G11: 65');
select is(private.protected_percent(pg_temp.castle('[[7, 69, 0, 2, 2, 2, 2]]', 26, '[]')), 50, 'plac budowy nie chroni');
select is((select array_agg(private.protected_percent(pg_temp.castle(jsonb_build_array(jsonb_build_array(7, 69, l, 2, 2, 2, 2)), 30,
    '["G11"]')) order by l) from generate_series(26, 30) l), '{70,72,74,76,78}'::integer[], 'VI.1–VI.5: 70–78, bez sumowania z G11');

-- ---- łup: A atakuje, B ma G11, C Magazyn kazamatowy VI.1 ----
update private.settings set value = 'shadow' where key in ('verification_mode', 'bot_verification_mode');
insert into auth.users (id) values ('00000000-0000-0000-0000-000000108611'), ('00000000-0000-0000-0000-000000108612'), ('00000000-0000-0000-0000-000000108613');
update public.players set created_at = now() - interval '600 days' where id = '00000000-0000-0000-0000-000000108611';
create function pg_temp.rich(p_more jsonb, p_done jsonb) returns jsonb language sql as
  $$select pg_temp.castle(p_more, 26, p_done, '[1000, 0, 0, 100]')$$;
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-000000108612', 10862, 12, pg_temp.rich('[]', '["G11"]')),
  ('00000000-0000-0000-0000-000000108613', 10863, 12, pg_temp.rich('[[7, 69, 26, 2, 2, 2, 2]]', '["G11", "G16"]'));
set local session_replication_role = origin;
insert into public.attacks (id, attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot, attacker_army)
  values ('00000000-0000-0000-0000-00001086aaa1', '00000000-0000-0000-0000-000000108611', '00000000-0000-0000-0000-000000108612', 10862, 1, '{}', pg_temp.rich('[]', '["G11"]'), '[[0, 10], [0, 10]]'),
  ('00000000-0000-0000-0000-00001086aaa2', '00000000-0000-0000-0000-000000108611', '00000000-0000-0000-0000-000000108613', 10863, 1, '{}',
    pg_temp.rich('[[7, 69, 26, 2, 2, 2, 2]]', '["G11", "G16"]'), '[[0, 10], [0, 10]]');
update public.attacks set launched_at = now() where attacker_id = '00000000-0000-0000-0000-000000108611';
select is((select array_agg(private.attack_protected_percent(t) order by t.id) from public.attacks t where t.attacker_id = '00000000-0000-0000-0000-000000108611'),
  '{65,70}'::integer[], 'ochrona z kopii zamku');
select is((select private.attack_protected_percent(jsonb_populate_record(t, '{"defender_guarded": true}')) from public.attacks t
  where t.id = '00000000-0000-0000-0000-00001086aaa1'), 65, 'G11 i reklama: wyższa, bez sumowania');
select is((select private.attack_protected_percent(jsonb_populate_record(t, '{"defender_guarded": true, "castle_snapshot": {}}'))
  from public.attacks t where t.id = '00000000-0000-0000-0000-00001086aaa1'), 60, 'sama reklama: 60');
select is((select private.attack_protected_percent(jsonb_populate_record(t, '{"defender_id": null, "bot_idx": 0}')) from public.attacks t
  where t.id = '00000000-0000-0000-0000-00001086aaa2'), 50, 'zamek-bot: 50');
-- worker: 1000 * 35 / 100 * 20 / 100 * 60 / 100 = 42 i 1000 * 30 / 100 ... = 36; złoto 4 i 3
select is((select private.attack_loot(t, true, 60, '[10, 10]') from public.attacks t where t.id = '00000000-0000-0000-0000-00001086aaa1'),
  '{42,0,0,4}'::integer[], 'łup z wyniku workera z G11');
select is((select private.attack_loot(t, true, 60, '[10, 10]') from public.attacks t where t.id = '00000000-0000-0000-0000-00001086aaa2'),
  '{36,0,0,3}'::integer[], 'łup z wyniku workera z Magazynem kazamatowym');
-- obrońca nie zmieni ochrony po starcie ataku: liczy się kopia
set local session_replication_role = replica;
update public.castles set data = pg_temp.rich('[[7, 69, 26, 2, 2, 2, 2]]', '["G11", "G16"]') where player_id = '00000000-0000-0000-0000-000000108612';
set local session_replication_role = origin;
set local role service_role;
select throws_ok($$select * from public.end_attack('00000000-0000-0000-0000-000000108611', '00000000-0000-0000-0000-00001086aaa1',
    '{"won": true, "percent": 60, "stars": [false, true, true]}', '[61, 0, 0, 6]', '[10, 10]')$$, 'P0001', 'loot_too_high',
  'łup z telefonu sprawdzany ze zwykłej ochrony');
select is((select loot from public.end_attack('00000000-0000-0000-0000-000000108611', '00000000-0000-0000-0000-00001086aaa1',
    '{"won": true, "percent": 60, "stars": [false, true, true]}', '[60, 0, 0, 6]', '[10, 10]')), '{42,0,0,4}'::integer[],
  'łup starszego klienta przycięty do 65%, z kopii ze startu');
select is((select loot from public.end_attack('00000000-0000-0000-0000-000000108611', '00000000-0000-0000-0000-00001086aaa2',
    '{"won": true, "percent": 60, "stars": [false, true, true]}', '[36, 0, 0, 3]', '[10, 10]')), '{36,0,0,3}'::integer[],
  'łup nowego klienta bez zmian');
reset role;
select is((select amounts from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-000000108612'), '{-42,0,0,-4}'::bigint[],
  'obrońca traci tylko łup po ochronie');

-- ---- reklama ochrony: odmowa, gdy zamek chroni co najmniej tyle samo ----
select is(private.ad_offer_problem('00000000-0000-0000-0000-000000108612', jsonb_populate_record(null::public.shop_offers, '{"kind": 7}'), '{}'), null,
  'zwykły zamek dostaje ochronę za reklamę');
select is(private.ad_offer_problem('00000000-0000-0000-0000-000000108612', jsonb_populate_record(null::public.shop_offers, '{"kind": 7}'),
  '{"research": {"done": ["G11"]}}'), 'protection_better', 'z G11 odmowa');
select is(private.ad_offer_problem('00000000-0000-0000-0000-000000108612', jsonb_populate_record(null::public.shop_offers, '{"kind": 6}'),
  '{"research": {"done": ["G11"]}}'), null, 'talon na zwiad bez zmian');

-- ---- zapis zamku przez gracza: właściciel tak, obcy nie ----
delete from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-000000108611';
-- Stan początkowy wpisany wprost (bez wyzwalaczy), z czystym kredytem. Złoto zamku ma pokrycie w skrzyni Poborcy (gold_budget).
create function pg_temp.start(p_castle jsonb) returns void language plpgsql as $$
begin
  set local session_replication_role = replica;
  delete from public.castles where player_id = '00000000-0000-0000-0000-000000108611';
  insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-000000108611', 1256, 12, p_castle);
  insert into public.castle_tax (player_id, paid) values ('00000000-0000-0000-0000-000000108611', 8000)
    on conflict (player_id) do update set paid = excluded.paid;
  set local session_replication_role = origin;
end;
$$;
create function pg_temp.push(p_castle jsonb) returns void language sql as $$
  update public.castles set data = p_castle where player_id = '00000000-0000-0000-0000-000000108611'
$$;
create function pg_temp.store(p_amounts jsonb, p_done jsonb default pg_temp.all_done()) returns jsonb language sql as $$
  select pg_temp.castle('[[10, 69, 0, 20, 20, 2, 2]]', 26, p_done, p_amounts,
    '[{"building_id": 10, "kind": 69, "level": 26, "start_ms": 0}]')
$$;
grant execute on function pg_temp.push(jsonb), pg_temp.store(jsonb, jsonb) to authenticated;
select is((select f.spend from private.build_flow(pg_temp.castle('[]'), pg_temp.store('[0, 0, 0, 0]')) f),
  '{71160, 88950, 23720, 3558}'::bigint[], 'zlecenie: jeden poziom, cały koszt (L22)');

select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000000108611", "role": "authenticated"}', true);
select pg_temp.start(pg_temp.castle('[]', 26, pg_temp.all_done() - 'G16', '[89500, 89500, 89500, 8000]'));
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.store('[18340, 550, 65780, 4442]', pg_temp.all_done() - 'G16'))$$, 'PT422',
  'building_locked', 'opłacony bez G16 odrzucony');
reset role;
select pg_temp.start(pg_temp.castle('[]', 26, pg_temp.all_done(), '[89500, 89500, 89500, 8000]'));
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.store('[89500, 89500, 89500, 8000]'))$$, 'PT422', 'economy_too_fast',
  'bez zapłaty odrzucony');
select lives_ok($$select pg_temp.push(pg_temp.store('[18340, 550, 65780, 4442]'))$$, 'opłacony po G16 przechodzi');
select is_empty($$update public.castles set data = pg_temp.store('[0, 0, 0, 0]') where player_id = '00000000-0000-0000-0000-000000108613' returning player_id$$,
  'cudzy zamek: 0 wierszy');

-- ---- gracz nie woła funkcji serwera ----
select throws_ok($$select private.protected_percent('{}')$$, '42501', null, 'gracz nie wywoła protected_percent');
select throws_ok($$select private.attack_protected_percent(null::public.attacks)$$, '42501', null, 'gracz nie wywoła attack_protected_percent');
reset role;

select * from finish();
rollback;
