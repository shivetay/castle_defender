-- Testy szkieletu epoki III (#104, ADR 0022), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer liczy poziomy 11–15 tymi samymi liczbami co gra (koszt i czas z ciągłej krzywej, umocnienia
-- z połową przyrostu ponad poziom 10, Dwór z tabeli, produkcja, Magazyn, tempo wytwórców i szkolenia, Młyn, limit
-- armii i pułapek, siła umocnień do poziomu 15; te same wartości liczą testy gry `tests/test_age_three.gd`),
-- przejście II → III wymaga Dworu 11 i G6, zapis zamku właściciela podnosi jego epokę do III, obcy gracz cudzej
-- epoki nie zmieni, a gracz nie woła funkcji serwera.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa: liczą tylko swoje konta.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(58);

-- ---- koszt budowy (BuildConfig.cost) ----
select is(private.build_cost(3, 10), '{3000, 1000, 1000, 0}'::bigint[], 'Wieża II.5 bez zmian: 2500 procent');
select is(private.build_cost(3, 11), '{3840, 1280, 1280, 0}'::bigint[], 'Wieża III.1: 3200 procent');
select is(private.build_cost(3, 15), '{9120, 3040, 3040, 0}'::bigint[], 'Wieża III.5: 7600 procent');
select is(private.build_cost(0, 11), '{320, 0, 320, 0}'::bigint[], 'wał III.1: koszt z krzywej');
select is(private.build_cost(5, 11), '{0, 0, 0, 0}'::bigint[], 'Dwór w środku epoki III za darmo (ADR 0123)');
select is(private.build_cost(5, 13), '{0, 0, 0, 0}'::bigint[], 'Dwór III.3 za darmo');
select is(private.build_cost(5, 15), '{27600, 22900, 22900, 40}'::bigint[], 'przebudowa Dworu na epokę III: suma dawnych 11–15');
select is(private.build_cost(3, 99), '{147600, 49200, 49200, 0}'::bigint[], 'poziom ponad 30 jak 30 (epoka VI, #1084)');

-- ---- czas budowy (BuildConfig.time_ms) ----
select is(private.build_time_ms(3, 10), 25200000::bigint, 'Wieża II.5 bez zmian: 7 h');
select is(private.build_time_ms(3, 11), 33000000::bigint, 'Wieża III.1: ×550');
select is(private.build_time_ms(3, 15), 81000000::bigint, 'Wieża III.5: ×1350, 22,5 h');
select is(private.build_time_ms(0, 10), 1275000::bigint, 'wał II.5 bez zmian: ×255');
select is(private.build_time_ms(0, 11), 1600000::bigint, 'wał III.1: ×320 (255 + połowa przyrostu ponad poziom 10)');
select is(private.build_time_ms(2, 12), 11850000::bigint, 'brama III.2: ×395');
select is(private.build_time_ms(1, 13), 4850000::bigint, 'palisada III.3: ×485');
select is(private.build_time_ms(26, 15), 3600000::bigint, 'fosa III.5: ×720');
select is(private.build_time_ms(5, 11), 0::bigint, 'Dwór w środku epoki III bez czasu (ADR 0123)');
select is(private.build_time_ms(5, 15), 93600000::bigint, 'przebudowa Dworu na III: 26 h (#947, ADR 0145)');
select is(private.build_time_ms(3, 31), 0::bigint, 'poziomu 31 nie ma (epoka VI, #1084)');

-- ---- premie poziomów 11–15 ----
select is(private.army_limit('{"grid": {"buildings": [[1, 5, 11, 0, 0, 4, 4]]}}'), 96, 'Dwór III.1: 90 + 6');
select is(private.army_limit('{"grid": {"buildings": [[1, 5, 15, 0, 0, 4, 4]]}}'), 120, 'Dwór III.5: 90 + 30');
select is(private.army_limit('{"grid": {"buildings": [[1, 5, 15, 0, 0, 4, 4], [2, 18, 15, 0, 0, 3, 3]]}}'), 180,
  'Kwatery III.5: 4 za każdy z 15 poziomów (ADR 0168)');
select is(private.army_limit('{"grid": {"buildings": [[1, 5, 50, 0, 0, 4, 4]]}}'), 180, 'poziom Dworu przycięty do 30 (#1084)');
select is(private.food_production('{"grid": {"buildings": [[1, 16, 15, 0, 0, 2, 2], [2, 28, 15, 0, 0, 2, 2]]}}'), 1253,
  'Rybak i Pole III.5: 20 + 513 + 720 (ADR 0145: −10%)');
select is(private.castle_capacity('{"grid": {"buildings": [[1, 25, 11, 0, 0, 2, 2]]}}'), 8500, 'Magazyn III.1: 1000 + 7500');
select is(private.castle_capacity('{"grid": {"buildings": [[1, 25, 15, 0, 0, 2, 2]]}}'), 16000, 'Magazyn III.5: 1000 + 15000');
select is(private.production_max('{}',
    '{"grid": {"buildings": [[1, 5, 15, 30, 30, 4, 4], [3, 4, 15, 10, 10, 2, 2], [4, 30, 15, 20, 10, 2, 2], [5, 6, 15, 10, 20, 2, 2]]}}'),
  '{740, 533, 170, 0}'::bigint[], 'produkcja III.5: Chata drwala 720, Kamieniołom 513, Chata myśliwego 2 × 75');
select is(private.consumption_max('{}', '{"grid": {"buildings": [[1, 5, 15, 30, 30, 4, 4], [6, 17, 15, 10, 20, 3, 3]]}}'),
  '{0, 0, 120, 0}'::bigint[], 'zużycie Stajni III.5: 12 cykli × 10 żywności');
select is((select g.rate from private.goods_plan('{}', '{"grid": {"buildings": [[1, 5, 15, 30, 30, 4, 4], [5, 6, 15, 10, 20, 2, 2]]}}') g
    where g.good = 0), 150::bigint, 'towary III.5: Chata myśliwego 75 cykli × 2 surowe skóry');
select is(private.mill_food_percent(10), 20, 'Młyn II.5 bez zmian: +20');
select is(private.mill_food_percent(11), 24, 'Młyn III.1: +24');
select is(private.mill_food_percent(15), 40, 'Młyn III.5: +40');
select is(private.train_ms(0, 15), 2702::bigint, 'Koszary III.5: 740 procent tempa');
select is(private.train_ms(0, 99), 800::bigint, 'poziom ponad 30 jak 30 (epoka VI, #1084)');
select is(private.trap_limit('{"grid": {"buildings": [[1, 5, 15, 0, 0, 4, 4]]}}'), 30::bigint, 'pułapki przy Dworze III.5');
select is(private.trap_limit('{"grid": {"buildings": [[1, 5, 99, 0, 0, 4, 4]]}}'), 60::bigint, 'pułapki: Dwór najwyżej 30 (#1084)');
select is(private.defense_strength('{"grid": {"buildings": [[4, 3, 15, 31, 28, 2, 2], [5, 1, 99, 30, 30, 1, 1]]}}', null), 242,
  'siła umocnień: Wieża III.5 (118) i palisada przycięta do 30 (124, #1084)');
select is((select sum(x.level)::integer from private.build_paid(
    '{"grid": {"buildings": [[1, 1, 11, 0, 0, 1, 1]]}, "queue": {"orders": [{"building_id": 1, "level": 12}]}}') x
    where x.queued), 12, 'zlecenie poziomu 12 w kolejce jest opłacone');
select is(private.queue_head_ms('{"grid": {"buildings": [[1, 5, 10, 0, 0, 4, 4]]}, "queue": {"orders": [{"building_id": 1, "level": 15}]}}'),
  93600000::bigint, 'przebudowa Dworu na III w toku: 26 h (#947, ADR 0145)');

-- ---- epoka zamku i przejście II → III ----
select is(private.castle_age('{"grid": {"buildings": [[1, 5, 10, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'),
  1::smallint, 'Dwór II.5 z G6: jeszcze epoka II');
select is(private.castle_age('{"grid": {"buildings": [[1, 5, 11, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G4", "G30"]}}'),
  1::smallint, 'Dwór 11 bez G6: epoka II');
select is(private.castle_age('{"grid": {"buildings": [[1, 5, 11, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G4", "G6", "G30", "G31"]}}'),
  2::smallint, 'Dwór 11 i G6: epoka III');
select is(private.castle_age('{"grid": {"buildings": [[1, 5, 99, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'),
  2::smallint, 'poziom ponad 15 przycięty, najwyżej epoka III');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 11, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G4", "G30"]}}'),
  'age_locked', 'Dwór 11 bez G6 odrzucony');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 11, 30, 30, 2, 2]]}, "research": {"done": ["G6"]}}'),
  'age_locked', 'Dwór 11 bez technologii I → II odrzucony');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 15, 30, 30, 2, 2], [2, 3, 15, 10, 10, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'),
  null, 'Dwór i Wieża III.5 z G6');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 10, 30, 30, 2, 2], [2, 3, 11, 10, 10, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'),
  'building_over_manor', 'Wieża III.1 przy Dworze II.5');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 21, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G32"]}}'),
  'age_locked', 'Dwór 21 bez O14 to epoka V bez technologii przejścia (#956)');

-- ---- zapis zamku przez gracza: właściciel tak, obcy nie ----
-- Bilans surowców ma własny test (`economy_growth_test.sql`); tu każdy zapis dostaje kredyt bez limitu.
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

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a3e01'),
  ('00000000-0000-0000-0000-0000000a3e02');
-- konto sprzed 20 dni: zabudowa do Dworu II.5 i badania z czasu gry, a przebudowa Dworu na III.1 jest w kolejce
update public.players set created_at = now() - interval '20 days' where id = '00000000-0000-0000-0000-0000000a3e01';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a3e02', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a3e01", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a3e01', 77, 8,
   '{"grid": {"buildings": [[1, 5, 10, 30, 30, 2, 2]]},
     "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "G30", "G31"]},
     "queue": {"orders": [{"building_id": 1, "level": 11}]}}')$$,
  'gracz zakłada zamek z Dworem II.5 i G6');
select is((select age from public.players where id = '00000000-0000-0000-0000-0000000a3e01'), 1::smallint,
  'Dwór II.5: epoka II');
select throws_ok($$update public.castles set data =
  '{"grid": {"buildings": [[1, 5, 11, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G30"]},
    "economy": {"amounts": [0, 0, 0, 0]}}'
  where player_id = '00000000-0000-0000-0000-0000000a3e01'$$, 'PT422', 'age_locked', 'Dwór III.1 bez G6 odrzucony');
select lives_ok($$update public.castles set data =
  '{"grid": {"buildings": [[1, 5, 11, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "G30", "G31"]},
    "economy": {"amounts": [0, 0, 0, 0]}}'
  where player_id = '00000000-0000-0000-0000-0000000a3e01'$$, 'gracz zapisuje zamek po przebudowie Dworu na III.1');
select is((select age from public.players where id = '00000000-0000-0000-0000-0000000a3e01'), 2::smallint,
  'zapis zamku podnosi epokę do III');
select is_empty($$update public.castles set data =
  '{"grid": {"buildings": [[1, 5, 11, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "G30", "G31"]},
    "economy": {"amounts": [0, 0, 0, 0]}}'
  where player_id = '00000000-0000-0000-0000-0000000a3e02' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.castle_age('{}'::jsonb)$$, '42501', null, 'gracz nie wywoła castle_age');
select throws_ok($$select private.build_cost(3, 11)$$, '42501', null, 'gracz nie wywoła build_cost');
reset role;
select is((select age from public.players where id = '00000000-0000-0000-0000-0000000a3e02'), 0::smallint,
  'cudza epoka bez zmian');
set local role anon;
select throws_ok($$select private.build_time_ms(3, 11)$$, '42501', null, 'anon nie wywoła build_time_ms');
reset role;

select * from finish();
rollback;
