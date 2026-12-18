-- Testy Banku (#1041, ADR 0148, migracja `*_bank.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: G15 Bank i weksle jest w drzewku w epoce V z wymaganiem G33, G13 i G7 (#449) i kosztuje 20 zł jako technologia przejścia V → VI; Kantor (55) od
-- poziomu 13 to Bank: poziomy 13–15 przechodzą w epoce V Dworu, a nowy poziom 13+ bez G15 jest zablokowany (także zlecenie
-- w kolejce i pierwszy zapis zamku). Gotowy Bank daje +20% złota Poborcy i Kopalni (z podatkiem dodawanie: 100 + podatek
-- + 20, reszty setnych dalej), a jego pojawienie się i zniknięcie zamyka okresy. Łup złota z zamku z Bankiem to 90%
-- (end_attack przycina łup z telefonu, attack_loot liczy go wprost), także z ochroną magazynu i przed perkiem atakującego. Gracz czyta tylko swoją skrzynię, obcy nic, a premii
-- nie ustawi nikt poza serwerem. Te same liczby pilnuje `tests/test_bank.gd`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(48);

-- Epoka V jest zamknięta dla graczy (`private.open_ages`, #1084, ADR 0182), a ten test sprawdza jej treść: otwiera ją
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 5';

-- skutki ataków od razu (tryb shadow), także gdy projekt w chmurze ma enforce
update private.settings set value = 'shadow' where key in ('verification_mode', 'bot_verification_mode');

insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000001041'),  -- gracz A (Poborca, Kopalnia i Bank)
  ('00000000-0000-0000-0000-0000000010c1'),  -- gracz B (obcy)
  ('00000000-0000-0000-0000-0000000010a1'),  -- atakujący
  ('00000000-0000-0000-0000-0000000010d1'),  -- obrońca z Bankiem
  ('00000000-0000-0000-0000-0000000010e1'),  -- obrońca z Bankiem i ochroną magazynu
  ('00000000-0000-0000-0000-0000000010f1');  -- obrońca z Bankiem, atakujący z perkiem Łupieżcy

create function pg_temp.as_a() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000000001041", "role": "authenticated"}', true)
$$;
create function pg_temp.as_b() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000010c1", "role": "authenticated"}', true)
$$;

-- Badania zamku epoki V z G15 i wszystkimi wymaganiami: G15 ← G33, G13, G7; G7 ← G5 ← G2; G33 ← G32, G12; G32 ← G31, G23; G31 ← G30, G6;
-- G23 ← G4, G22; G13 ← G10, G23; G10 ← A12; A12 ← A9 ← A6 ← A1; G12 ← G4; G4, G22 ← G1; przejścia O1, G1, A7, G30, G6,
-- G31, A12, G32, O14 i G33; O14 ← O11, O13; O13 ← O11; O11 ← A12.
create function pg_temp.all_done() returns jsonb language sql as $$
  select '["O1", "G1", "A7", "A1", "A6", "A9", "G4", "G22", "G30", "G6", "G31", "G23", "A12", "G32", "G10", "G12", "G13",
    "O11", "O13", "O14", "G33", "G15", "G2", "G5", "G7"]'::jsonb
$$;
-- Te same badania bez G15.
create function pg_temp.no_g15() returns jsonb language sql as $$
  select pg_temp.all_done() - 'G15'
$$;
-- Bez G7 Prawo targowe (#449, +2% złota skrzyni, osobny test `market_law_test.sql`): skrzynia z samą premią Banku.
create function pg_temp.no_g7() returns jsonb language sql as $$
  select pg_temp.all_done() - 'G7'
$$;

-- Zamek: Dwór na poziomie `p_manor`, donżon, Poborca (gotowy, gdy `p_collector`), Kopalnia na poziomie `p_mine` (null:
-- bez Kopalni), Kantor (id 4) na poziomie `p_exchange` (null: bez Kantora), badania `p_done` i złoto w magazynie `p_gold`.
create function pg_temp.castle(p_exchange integer, p_manor integer default 21, p_mine integer default null,
  p_collector boolean default false, p_done jsonb default pg_temp.all_done(), p_gold integer default 0) returns jsonb
language sql as $$
  select jsonb_build_object(
    'grid', jsonb_build_object('buildings',
      jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 4, 4), jsonb_build_array(2, 21, 1, 40, 40, 2, 2))
      || case when p_mine is null then '[]'::jsonb
        else jsonb_build_array(jsonb_build_array(3, 53, p_mine, 10, 10, 2, 2)) end
      || case when p_collector then jsonb_build_array(jsonb_build_array(5, 47, 1, 14, 10, 2, 2)) else '[]'::jsonb end
      || case when p_exchange is null then '[]'::jsonb
        else jsonb_build_array(jsonb_build_array(4, 55, p_exchange, 22, 20, 2, 2)) end),
    'economy', jsonb_build_object('amounts', jsonb_build_array(0, 0, 0, p_gold)),
    'research', jsonb_build_object('done', p_done))
$$;

create function pg_temp.chest() returns public.castle_tax language sql as $$
  select * from public.castle_tax where player_id = '00000000-0000-0000-0000-000000001041'
$$;
-- Zegary Poborcy i Kopalni gracza A cofnięte o `p_ago` (zapis serwera, jakby czas minął).
create function pg_temp.rewind(p_ago interval) returns void language sql as $$
  update public.castle_tax set since = case when since is null then null else now() - p_ago end,
    mine_since = case when mine_since is null then null else now() - p_ago end
  where player_id = '00000000-0000-0000-0000-000000001041'
$$;

-- ---- technologia i koszt ----
select is(private.tech_tree() -> 'G15', '[4, ["G33", "G13", "G7"]]'::jsonb, 'G15 w epoce V, wymaga G33, G13 i G7');
select is(private.research_tech_cost('G15'), array[112320, 56160, 56160, 20]::bigint[], 'G15: warunek przejścia V → VI, 20 zł (#1084, ADR 0175)');
select is(private.build_cost(55, 13), array[5000, 4000, 2000, 1167]::bigint[], 'Bank poziom 13 (V.1): koszt i 1167 zł');
select is(private.build_cost(55, 15), array[7600, 6080, 3040, 3512]::bigint[], 'Bank poziom 15 (V.3): 3512 zł');

-- ---- poziomy ----
select is(private.castle_buildings_problem(pg_temp.castle(13)), null::text, 'epoka V: Bank 13 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle(15)), null::text, 'epoka V: Bank 15 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle(13, 20)), 'building_over_manor', 'Dwór epoki IV: Bank odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle(9)), 'bad_building', 'Kantor poniżej poziomu 10 dalej odrzucony');

-- ---- G15 przy przebudowie na Bank ----
select ok(private.locked_new_building(pg_temp.castle(12, 21, null, false, pg_temp.no_g15()),
    pg_temp.castle(13, 21, null, false, pg_temp.no_g15())), 'Kantor 12 → Bank 13 bez G15 odrzucony');
select ok(not private.locked_new_building(pg_temp.castle(12), pg_temp.castle(13)), 'Kantor 12 → Bank 13 z G15 przechodzi');
select ok(private.locked_new_building(pg_temp.castle(12, 21, null, false, pg_temp.no_g15()),
    pg_temp.castle(12, 21, null, false, pg_temp.no_g15()) || '{"queue": {"orders": [{"building_id": 4, "level": 13}]}}'),
  'Kantor 12 z przebudową na Bank w kolejce bez G15 odrzucony');
select ok(not private.locked_new_building(pg_temp.castle(12),
    pg_temp.castle(12) || '{"queue": {"orders": [{"building_id": 4, "level": 13}]}}'),
  'Kantor 12 z przebudową na Bank w kolejce z G15 przechodzi');
select ok(private.locked_new_building(private.start_buildings(pg_temp.castle(13, 21, null, false, pg_temp.no_g15())),
    pg_temp.castle(13, 21, null, false, pg_temp.no_g15())), 'pierwszy zapis zamku (INSERT) z Bankiem bez G15 odrzucony');
select ok(not private.locked_new_building(private.start_buildings(pg_temp.castle(13)), pg_temp.castle(13)),
  'pierwszy zapis zamku (INSERT) z Bankiem z G15 przechodzi');
select ok(not private.locked_new_building(pg_temp.castle(13, 21, null, false, pg_temp.no_g15()),
    pg_temp.castle(13, 21, null, false, pg_temp.no_g15()) || '{"profile": {}}'), 'stojący Bank nic nie traci');

-- ---- premia ----
select is(private.bank_percent(pg_temp.castle(13)), 20::smallint, 'Bank: +20%');
select is(private.bank_percent(pg_temp.castle(12)), 0::smallint, 'Kantor 12: bez premii');
select is(private.bank_percent(pg_temp.castle(null)), 0::smallint, 'bez Kantora: bez premii');
select ok(not has_function_privilege('authenticated', 'private.bank_percent(jsonb)', 'EXECUTE'), 'gracz nie woła premii');

-- ---- skrzynia: epoka V (5 zł na dobę), Kopalnia 3 (2 zł co 8 h), Kantor na 10 dób ----
-- tylko wyzwalacz skrzyni: reguły zapisu zamku mają własne testy; ALTER cofa rollback na końcu
alter table public.castles disable trigger user;
alter table public.castles enable trigger castles_tax;
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-000000001041', 1, 12, pg_temp.castle(12, 21, 3, true, pg_temp.no_g7())),
  ('00000000-0000-0000-0000-0000000010c1', 2, 12, pg_temp.castle(null, 21, null, true, pg_temp.no_g7()));
select is((pg_temp.chest()).bank_percent, 0::smallint, 'Kantor 12: skrzynia bez premii');

-- 2 doby: Poborca 2 × 5 = 10 zł, Kopalnia 6 cykli × 2 = 12 zł
select pg_temp.rewind('2 days 1 hour');
-- przebudowa na Bank zamyka oba okresy po starej premii i uruchamia zegary od nowa
update public.castles set data = pg_temp.castle(13, 21, 3, true, pg_temp.no_g7())
where player_id = '00000000-0000-0000-0000-000000001041';
select results_eq($$select t.bank_percent, t.banked_days, t.banked_gold, t.mine_banked_gold, t.mine_cents, t.since,
    t.mine_since from public.castle_tax t where t.player_id = '00000000-0000-0000-0000-000000001041'$$,
  $$values (20::smallint, 2::smallint, 10, 12, 0::smallint, now(), now())$$,
  'Bank: okresy zamknięte bez premii, zegary od nowa');

-- 3 doby z Bankiem: Poborca 3 × 5 × 120% = 18 zł, Kopalnia 9 cykli × 2 × 120% = 21,60 zł
select pg_temp.rewind('3 days 1 hour');
select pg_temp.as_a();
set local role authenticated;
select results_eq('select gold, days, mine_gold, rate, mine_rate from public.tax_status()', $$values (28, 5, 33, 5, 2)$$,
  'Bank: +20% złota Poborcy i Kopalni, stawki bez Banku');
select is((select bank_percent from public.castle_tax), 20::smallint, 'właściciel widzi premię Banku');
select throws_ok($$update public.castle_tax set bank_percent = 0$$, '42501', null, 'gracz nie ustawia premii Banku');
reset role;
select pg_temp.as_b();
set local role authenticated;
select is((select count(*) from public.castle_tax where player_id = '00000000-0000-0000-0000-000000001041'), 0::bigint,
  'obcy gracz nie widzi cudzej skrzyni z Bankiem');
select is((select count(*) from public.tax_status() where mine_gold > 0), 0::bigint, 'obcy dostaje tylko swoją skrzynię');
reset role;
select results_eq($$select gold, days from public.claim_tax('00000000-0000-0000-0000-000000001041')$$,
  $$values (61, 5)$$, 'odbiór z Bankiem: 28 + 33 zł');
select results_eq($$select t.tax_cents, t.mine_cents, t.paid from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-000000001041'$$,
  $$values (0::smallint, 60::smallint, 61::bigint)$$, 'reszta 60 setnych Kopalni przechodzi dalej');

-- z podatkiem +10%: Poborca 5 × 130% = 6,50 zł na dobę, Kopalnia 3 cykle × 2 × 120% + 0,60 = 7,80 zł
select is((select tax_percent from public.set_tax_percent('00000000-0000-0000-0000-000000001041', 10)), 10,
  'podatek z Bankiem się zmienia');
select pg_temp.rewind('1 day 1 hour');
select pg_temp.as_a();
set local role authenticated;
select results_eq('select gold, days, mine_gold from public.tax_status()', $$values (6, 1, 7)$$,
  'podatek i Bank się sumują: 100 + 10 + 20');
reset role;
select results_eq($$select gold from public.claim_tax('00000000-0000-0000-0000-000000001041')$$, $$values (13)$$,
  'odbiór z podatkiem i Bankiem');
select results_eq($$select t.tax_cents, t.mine_cents from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-000000001041'$$,
  $$values (50::smallint, 80::smallint)$$, 'reszty setnych Poborcy i Kopalni');

-- utrata Banku zamyka okresy po premii 20: Poborca 6,50 + 0,50 = 7 zł, Kopalnia 7,20 + 0,80 = 8 zł
select pg_temp.rewind('1 day 1 hour');
update public.castles set data = pg_temp.castle(12, 21, 3, true, pg_temp.no_g7())
where player_id = '00000000-0000-0000-0000-000000001041';
select results_eq($$select t.bank_percent, t.banked_gold, t.tax_cents, t.mine_banked_gold, t.mine_cents
    from public.castle_tax t where t.player_id = '00000000-0000-0000-0000-000000001041'$$,
  $$values (0::smallint, 7, 0::smallint, 8, 0::smallint)$$, 'utrata Banku: okresy zamknięte z premią');

-- ograniczenia kolumn
select throws_ok($$update public.castle_tax set bank_percent = 10 where player_id = '00000000-0000-0000-0000-000000001041'$$,
  '23514', null, 'premia spoza 0 i 20 łamie ograniczenie kolumny');
select throws_ok($$update public.castle_tax set mine_cents = 100 where player_id = '00000000-0000-0000-0000-000000001041'$$,
  '23514', null, 'reszta Kopalni ponad 99 setnych łamie ograniczenie kolumny');

-- zapis z telefonu (rola authenticated) z Bankiem: wyzwalacz (SECURITY DEFINER) liczy premię gracza
select pg_temp.as_b();
set local role authenticated;
update public.castles set data = pg_temp.castle(13, 21, null, true, pg_temp.no_g7())
where player_id = '00000000-0000-0000-0000-0000000010c1';
select is((select bank_percent from public.castle_tax), 20::smallint, 'zapis gracza z Bankiem: premia 20');
reset role;
select is((pg_temp.chest()).bank_percent, 0::smallint, 'zapis gracza B nie zmienia skrzyni gracza A');

-- ---- łup złota z zamku z Bankiem: 90% ----
alter table public.castles enable trigger user;
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000010a1', 10411, 12, pg_temp.castle(null, 1)),
  ('00000000-0000-0000-0000-0000000010d1', 10412, 12, pg_temp.castle(13, 21, null, false, pg_temp.all_done(), 1000)),
  ('00000000-0000-0000-0000-0000000010e1', 10413, 12, pg_temp.castle(13, 21, null, false, pg_temp.all_done(), 1000)),
  ('00000000-0000-0000-0000-0000000010f1', 10414, 12, pg_temp.castle(13, 21, null, false, pg_temp.all_done(), 700));
set local session_replication_role = origin;
insert into public.attacks (id, attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot,
    attacker_army)
  values ('00000000-0000-0000-0000-00000104aaa1', '00000000-0000-0000-0000-0000000010a1',
    '00000000-0000-0000-0000-0000000010d1', 10412, 1, '{}', pg_temp.castle(13, 21, null, false, pg_temp.all_done(), 1000),
    '[[0, 10], [0, 10]]');
-- plan zatwierdzony (jak po `launch_attack`): koniec ataku na gracza wymaga `launched_at`
update public.attacks set launched_at = now() where id = '00000000-0000-0000-0000-00000104aaa1';
-- limit złota przy 60%: 1000 * 50 / 100 * 20 / 100 * 60 / 100 = 60, z Bankiem 60 * 90 / 100 = 54
set local role service_role;
select throws_ok($$select * from public.end_attack('00000000-0000-0000-0000-0000000010a1',
    '00000000-0000-0000-0000-00000104aaa1', '{"won": true, "percent": 60, "stars": [false, true, true]}',
    '[0, 0, 0, 61]', '[10, 10]')$$, 'P0001', 'loot_too_high', 'łup z telefonu sprawdzany bez Banku');
select is((select loot from public.end_attack('00000000-0000-0000-0000-0000000010a1',
    '00000000-0000-0000-0000-00000104aaa1', '{"won": true, "percent": 60, "stars": [false, true, true]}',
    '[0, 0, 0, 60]', '[10, 10]')), '{0,0,0,54}'::integer[], 'łup złota z Bankiem przycięty do 90%');
reset role;
select is((select amounts from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000010d1'),
  '{0,0,0,-54}'::bigint[], 'obrońca z Bankiem traci 90% łupu złota');
select is((select private.attack_loot(t, true, 60, '[10, 10]') from public.attacks t
    where t.id = '00000000-0000-0000-0000-00000104aaa1'), '{0,0,0,54}'::integer[], 'łup z wyniku workera z Bankiem');
-- ten sam atak z kopią zamku bez Banku (Kantor 12); drugiego ataku w toku na obrońcę nie da się wpisać
select is((select private.attack_loot(jsonb_populate_record(t, jsonb_build_object('castle_snapshot',
      pg_temp.castle(12, 21, null, false, pg_temp.all_done(), 1000))), true, 60, '[10, 10]') from public.attacks t
    where t.id = '00000000-0000-0000-0000-00000104aaa1'), '{0,0,0,60}'::integer[], 'Kantor 12: zwykły łup');

-- Bank i ochrona magazynu (#638): 1000 * 40 / 100 * 20 / 100 * 60 / 100 = 48, z Bankiem 48 * 90 / 100 = 43;
-- telefon sprawdzony limitem 60 bez ochrony i Banku, potem przycięty
insert into public.attacks (id, attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot,
    attacker_army)
  values ('00000000-0000-0000-0000-00000104aaa3', '00000000-0000-0000-0000-0000000010a1',
    '00000000-0000-0000-0000-0000000010e1', 10413, 1, '{}', pg_temp.castle(13, 21, null, false, pg_temp.all_done(), 1000),
    '[[0, 10], [0, 10]]');
update public.attacks set launched_at = now(), defender_guarded = true where id = '00000000-0000-0000-0000-00000104aaa3';
set local role service_role;
select throws_ok($$select * from public.end_attack('00000000-0000-0000-0000-0000000010a1',
    '00000000-0000-0000-0000-00000104aaa3', '{"won": true, "percent": 60, "stars": [false, true, true]}',
    '[0, 0, 0, 61]', '[10, 10]')$$, 'P0001', 'loot_too_high', 'Bank i ochrona: łup z telefonu sprawdzany zwykłym limitem');
select is((select loot from public.end_attack('00000000-0000-0000-0000-0000000010a1',
    '00000000-0000-0000-0000-00000104aaa3', '{"won": true, "percent": 60, "stars": [false, true, true]}',
    '[0, 0, 0, 60]', '[10, 10]')), '{0,0,0,43}'::integer[], 'Bank i ochrona: złoto przycięte do 48 × 90% = 43');
reset role;

-- Bank przed perkami i doktryną atakującego: 700 zł → 42, Bank 37, Łupieżca (115%) 42; odwrotnie byłoby 48 → 43.
-- Telefon bez Banku: 42 × 115% = 48 przechodzi, 49 odrzucone
insert into public.attacks (id, attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot,
    attacker_army)
  values ('00000000-0000-0000-0000-00000104aaa4', '00000000-0000-0000-0000-0000000010a1',
    '00000000-0000-0000-0000-0000000010f1', 10414, 1, '{}', pg_temp.castle(13, 21, null, false, pg_temp.all_done(), 700),
    '[[0, 10], [0, 10]]');
update public.attacks set launched_at = now(), attacker_ruler_perk = 1 where id = '00000000-0000-0000-0000-00000104aaa4';
set local role service_role;
select throws_ok($$select * from public.end_attack('00000000-0000-0000-0000-0000000010a1',
    '00000000-0000-0000-0000-00000104aaa4', '{"won": true, "percent": 60, "stars": [false, true, true]}',
    '[0, 0, 0, 49]', '[10, 10]')$$, 'P0001', 'loot_too_high', 'Bank i Łupieżca: łup z telefonu sprawdzany bez Banku');
select is((select loot from public.end_attack('00000000-0000-0000-0000-0000000010a1',
    '00000000-0000-0000-0000-00000104aaa4', '{"won": true, "percent": 60, "stars": [false, true, true]}',
    '[0, 0, 0, 48]', '[10, 10]')), '{0,0,0,42}'::integer[], 'Bank i Łupieżca: Bank przed perkiem (42, a nie 43)');
reset role;
-- te same połączenia w wyniku workera
select is((select private.attack_loot(t, true, 60, '[10, 10]') from public.attacks t
    where t.id = '00000000-0000-0000-0000-00000104aaa3'), '{0,0,0,43}'::integer[], 'worker: Bank i ochrona');
select is((select private.attack_loot(t, true, 60, '[10, 10]') from public.attacks t
    where t.id = '00000000-0000-0000-0000-00000104aaa4'), '{0,0,0,42}'::integer[], 'worker: Bank przed Łupieżcą');

select * from finish();
rollback;
