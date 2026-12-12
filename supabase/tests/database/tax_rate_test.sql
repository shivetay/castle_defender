-- Testy podatku Poborcy (#1037, ADR 0148, migracja `*_tax_rate.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: stawkę 0 / 5 / 10% zmienia tylko service_role (Edge Function `tax_set`) dla zamku z gotowym Poborcą;
-- zła stawka, ta sama stawka i zmiana przed upływem 24 h są odrzucane; zmiana zamyka okres (pełne doby po starej
-- stawce, niepełna przepada). Złoto Poborcy z podatkiem: doby × stawka epoki × (100 + podatek) setnych, całe złote
-- w dół, reszta setnych przechodzi dalej (także przez odbiór i zmianę epoki). Start ataku wpisuje stawkę obrońcy
-- z serwera do kopii zamku (nadpisuje wartość z zapisu telefonu; bez Poborcy 0). Gracz nie zmienia stawki sam, obcy
-- nic, anon nic. Te same liczby pilnuje `tests/test_tax_rate.gd`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(39);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000001037a1'),  -- gracz A (Poborca)
  ('00000000-0000-0000-0000-0000001037b1');  -- gracz B (bez Poborcy)

create function pg_temp.as_a() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001037a1", "role": "authenticated"}', true)
$$;
create function pg_temp.as_b() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001037b1", "role": "authenticated"}', true)
$$;

-- Zamek: Dwór na poziomie `p_manor`, donżon, Poborca na poziomie `p_collector` (null: bez Poborcy), badania `p_done`.
create function pg_temp.castle(p_collector integer, p_manor integer default 1,
  p_done jsonb default '["G28"]') returns jsonb language sql as $$
  select jsonb_build_object(
    'grid', jsonb_build_object('buildings',
      jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 4, 4), jsonb_build_array(2, 21, 1, 40, 40, 2, 2))
      || case when p_collector is null then '[]'::jsonb
        else jsonb_build_array(jsonb_build_array(3, 47, p_collector, 10, 10, 2, 2)) end),
    'economy', jsonb_build_object('amounts', '[0, 0, 0, 0]'::jsonb),
    'research', jsonb_build_object('done', p_done))
$$;

create function pg_temp.rewind(p_ago interval) returns void language sql as $$
  update public.castle_tax set since = now() - p_ago where player_id = '00000000-0000-0000-0000-0000001037a1'
$$;
create function pg_temp.tax() returns public.castle_tax language sql as $$
  select * from public.castle_tax where player_id = '00000000-0000-0000-0000-0000001037a1'
$$;

-- ---- uprawnienia ----
select ok(not has_function_privilege('authenticated', 'public.set_tax_percent(uuid, integer)', 'EXECUTE'),
  'gracz nie zmienia podatku sam');
select ok(not has_function_privilege('anon', 'public.set_tax_percent(uuid, integer)', 'EXECUTE'), 'anon nie zmienia podatku');
select ok(has_function_privilege('service_role', 'public.set_tax_percent(uuid, integer)', 'EXECUTE'),
  'podatek zmienia Edge Function');
select ok(not has_function_privilege('authenticated', 'private.attacks_tax()', 'EXECUTE'), 'gracz nie woła wyzwalacza');
select ok(not has_function_privilege('authenticated', 'private.tax_gold_cents(integer, integer, integer)', 'EXECUTE'),
  'gracz nie woła rachunku serwera');

-- ---- rachunek ----
select is(private.tax_gold_cents(3, 0, 0), 300, 'bez podatku: 3 doby po 1 zł');
select is(private.tax_gold_cents(3, 0, 10), 330, '+10%: 3 doby po 1,10 zł');
select is(private.tax_gold_cents(7, 3, 5), 2940, '+5% w epoce IV: 7 × 4 × 105');

-- ---- zegar i zmiana stawki ----
-- tylko wyzwalacz skrzyni (jak w tax_collector_test): reguły zapisu zamku mają własne testy; rollback cofa ALTER
alter table public.castles disable trigger user;
alter table public.castles enable trigger castles_tax;
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000001037a1', 1, 12, pg_temp.castle(1)),
  ('00000000-0000-0000-0000-0000001037b1', 2, 12, pg_temp.castle(null));
select is((pg_temp.tax()).tax_percent, 0::smallint, 'nowa skrzynia: bez podatku');

select pg_temp.rewind('2 days 5 hours');
select throws_ok($$select * from public.set_tax_percent('00000000-0000-0000-0000-0000001037a1', 3)$$, 'P0001',
  'bad_tax_percent', 'stawka spoza 0/5/10 odrzucona');
select throws_ok($$select * from public.set_tax_percent('00000000-0000-0000-0000-0000001037a1', 15)$$, 'P0001',
  'bad_tax_percent', 'ponad 10% odrzucone');
select throws_ok($$select * from public.set_tax_percent('00000000-0000-0000-0000-0000001037a1', null)$$, 'P0001',
  'bad_tax_percent', 'brak stawki odrzucony');
select throws_ok($$select * from public.set_tax_percent('00000000-0000-0000-0000-0000001037b1', 5)$$, 'P0001',
  'no_tax_collector', 'zamek bez Poborcy');
select throws_ok($$select * from public.set_tax_percent('00000000-0000-0000-0000-0000001037a1', 0)$$, 'P0001',
  'tax_unchanged', 'ta sama stawka odrzucona');

select results_eq($$select tax_percent, changed_at from public.set_tax_percent('00000000-0000-0000-0000-0000001037a1', 10)$$,
  $$values (10, now())$$, 'podatek +10%');
select results_eq($$select t.banked_days, t.banked_gold, t.tax_cents, t.since, t.tax_percent, t.tax_changed_at
    from public.castle_tax t where t.player_id = '00000000-0000-0000-0000-0000001037a1'$$,
  $$values (2::smallint, 2, 0::smallint, now(), 10::smallint, now())$$,
  'zmiana zamyka okres: 2 pełne doby po starej stawce, 5 h przepada, zegar od teraz');
select throws_ok($$select * from public.set_tax_percent('00000000-0000-0000-0000-0000001037a1', 5)$$, 'P0001',
  'tax_cooldown', 'druga zmiana przed upływem 24 h odrzucona');
select throws_ok($$select * from public.set_tax_percent('00000000-0000-0000-0000-0000001037a1', 0)$$, 'P0001',
  'tax_cooldown', 'powrót do 0% też czeka 24 h');

select pg_temp.as_a();
set local role authenticated;
select results_eq('select gold, days, tax_percent, tax_change_in_s from public.tax_status()',
  $$values (2, 2, 10, 86400)$$, 'stan: 2 zł zamknięte, +10%, zmiana za 24 h');
select throws_ok($$update public.castle_tax set tax_percent = 0$$, '42501', null, 'gracz nie zmienia stawki w tabeli');
select throws_ok($$select * from public.set_tax_percent('00000000-0000-0000-0000-0000001037a1', 0)$$, '42501', null,
  'gracz nie woła funkcji zmiany wprost');
reset role;
select pg_temp.as_b();
set local role authenticated;
select is((select count(*) from public.tax_status()), 0::bigint, 'obcy gracz nie widzi cudzej stawki');
reset role;

-- 3 pełne doby po 1,10 zł: 3,30 zł → 3 zł do skrzyni, 30 setnych dalej
select pg_temp.rewind('3 days 2 hours');
select pg_temp.as_a();
set local role authenticated;
select results_eq('select gold, days, rate from public.tax_status()', $$values (5, 5, 1)$$,
  'po 3 dobach z +10%: 2 + 3 zł (3,30 w dół), stawka epoki bez zmian');
reset role;
select results_eq($$select gold, days from public.claim_tax('00000000-0000-0000-0000-0000001037a1')$$,
  $$values (5, 5)$$, 'odbiór: 5 zł');
select results_eq($$select t.tax_cents, t.paid from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-0000001037a1'$$,
  $$values (30::smallint, 5::bigint)$$, 'reszta 30 setnych zostaje po odbiorze, 5 zł w pokryciu złota');

-- 7 dób po 1,10 zł + 0,30 zł reszty = 8,00 zł: reszta nie przepada przy odbiorach
select pg_temp.rewind('7 days 2 hours');
select pg_temp.as_a();
set local role authenticated;
select results_eq('select gold, days from public.tax_status()', $$values (8, 7)$$,
  'pełna skrzynia: 7,70 + 0,30 = 8 zł');
reset role;

-- zmiana epoki zamyka okres z podatkiem: 7 dób po 1,10 zł + reszta do skrzyni, zegar po stawce epoki II
update public.castles set data = pg_temp.castle(1, 6, '["G28", "O1", "G1", "A7"]')
where player_id = '00000000-0000-0000-0000-0000001037a1';
select results_eq($$select t.banked_days, t.banked_gold, t.tax_cents, t.age, t.tax_percent from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-0000001037a1'$$,
  $$values (7::smallint, 8, 0::smallint, 1::smallint, 10::smallint)$$,
  'nowa epoka: 8 zł zamknięte z podatkiem, stawka podatku zostaje');

-- po 24 h wolno zmienić; pełna skrzynia nie rośnie, okres i tak się zamyka
update public.castle_tax set tax_changed_at = now() - interval '25 hours'
where player_id = '00000000-0000-0000-0000-0000001037a1';
select results_eq($$select tax_percent from public.set_tax_percent('00000000-0000-0000-0000-0000001037a1', 5)$$,
  $$values (5)$$, 'po 24 h zmiana na +5% przechodzi');
select is((pg_temp.tax()).banked_gold, 8, 'pełna skrzynia: bez dopisku');

-- ---- bitwa: stawka obrońcy w kopii zamku przy starcie ataku ----
-- telefon obrońcy wpisał do zapisu 0%, serwer ma +5%: liczy się serwer
insert into public.attacks (id, attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot,
    attacker_army)
  values ('00000000-0000-0000-0000-00001037aaa1', '00000000-0000-0000-0000-0000001037b1',
    '00000000-0000-0000-0000-0000001037a1', 1, 1, '{}',
    '{"economy": {"amounts": [0, 0, 0, 0]}, "tax_percent": 0}', '[[0, 10], [0, 10]]');
select is((select a.castle_snapshot -> 'tax_percent' from public.attacks a where a.id = '00000000-0000-0000-0000-00001037aaa1'),
  '5'::jsonb, 'kopia zamku obrońcy: stawka ze skrzyni serwera');
select is((select a.castle_snapshot -> 'economy' from public.attacks a where a.id = '00000000-0000-0000-0000-00001037aaa1'),
  '{"amounts": [0, 0, 0, 0]}'::jsonb, 'reszta kopii bez zmian');
-- obrońca bez skrzyni, a w zapisie telefonu 10%: w kopii 0
insert into public.attacks (id, attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot,
    attacker_army)
  values ('00000000-0000-0000-0000-00001037bbb1', '00000000-0000-0000-0000-0000001037a1',
    '00000000-0000-0000-0000-0000001037b1', 2, 1, '{}', '{"tax_percent": 10}', '[[0, 10], [0, 10]]');
select is((select a.castle_snapshot -> 'tax_percent' from public.attacks a where a.id = '00000000-0000-0000-0000-00001037bbb1'),
  '0'::jsonb, 'obrońca bez Poborcy: 0, wartość z telefonu nadpisana');
-- zmiana stawki po starcie nie zmienia kopii
update public.castle_tax set tax_changed_at = now() - interval '25 hours'
where player_id = '00000000-0000-0000-0000-0000001037a1';
select lives_ok($$select * from public.set_tax_percent('00000000-0000-0000-0000-0000001037a1', 0)$$, 'obniżka po starcie');
select is((select a.castle_snapshot -> 'tax_percent' from public.attacks a where a.id = '00000000-0000-0000-0000-00001037aaa1'),
  '5'::jsonb, 'atak w toku liczy stawkę z chwili startu');
select ok(not has_column_privilege('authenticated', 'public.attacks', 'castle_snapshot', 'UPDATE'),
  'gracz nie zmienia kopii zamku w ataku');

-- wyburzony Poborca: zegar stoi, podatek nie działa ani w bitwie, ani w zmianie
update public.castle_tax set tax_changed_at = now() - interval '25 hours', tax_percent = 10
where player_id = '00000000-0000-0000-0000-0000001037a1';
update public.castles set data = pg_temp.castle(null, 6, '["G28", "O1", "G1", "A7"]')
where player_id = '00000000-0000-0000-0000-0000001037a1';
select throws_ok($$select * from public.set_tax_percent('00000000-0000-0000-0000-0000001037a1', 5)$$, 'P0001',
  'no_tax_collector', 'bez gotowego Poborcy zmiana odrzucona');
delete from public.attacks where id = '00000000-0000-0000-0000-00001037aaa1';
insert into public.attacks (id, attacker_id, defender_id, map_seed, battle_seed, defense_snapshot, castle_snapshot,
    attacker_army)
  values ('00000000-0000-0000-0000-00001037aaa2', '00000000-0000-0000-0000-0000001037b1',
    '00000000-0000-0000-0000-0000001037a1', 1, 2, '{}', '{}', '[[0, 10], [0, 10]]');
select is((select a.castle_snapshot -> 'tax_percent' from public.attacks a where a.id = '00000000-0000-0000-0000-00001037aaa2'),
  '0'::jsonb, 'wyburzony Poborca: bez kary w bitwie');
select pg_temp.as_a();
set local role authenticated;
select is((select tax_percent from public.tax_status()), 0, 'wyburzony Poborca: stan bez podatku, jak w bitwie');
reset role;

-- zamek-bot: bez kopii zamku gracza, wyzwalacz nic nie dopisuje
insert into public.attacks (id, attacker_id, bot_idx, map_seed, battle_seed, attacker_army)
  values ('00000000-0000-0000-0000-00001037ccc1', '00000000-0000-0000-0000-0000001037a1', 0, 3, 1,
    '[[0, 10], [0, 10]]');
select is((select a.castle_snapshot from public.attacks a where a.id = '00000000-0000-0000-0000-00001037ccc1'),
  null::jsonb, 'zamek-bot bez zmian');

select * from finish();
rollback;
