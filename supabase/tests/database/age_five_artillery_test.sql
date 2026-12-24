-- Testy artylerii epoki V (#1260, ADR 0212, migracja `*_age_five_artillery.sql`), uruchamiane przez `supabase test db`
-- (pgTAP). Kryteria: Moździerz (56) i Kartauna (57) to inżynieria epoki V z Prochowni (44)
-- po A14: 100 i 180 drewna, 30 i 50 żelaza (23), 5 i 7 prochu (35), utrzymanie 12 i 20, udźwig 0, szkolenie 120 s, po 3 złota
-- na dobę, w obronie 0. Bez A14 `unit_locked`, w epoce IV `unit_age`, bez żelaza `unit_no_goods`, a atak z nimi i wersją
-- symulacji poniżej 2900 to `unsupported_version`. Te same liczby liczy `tests/test_age_five_artillery.gd`. Właściciel
-- zapisuje swój zamek, obcy gracz cudzego nie zmieni, a gracz nie woła funkcji serwera. Testy biegną też na projekcie
-- w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(36);

-- Epoka V jest zamknięta dla graczy (`private.open_ages`, #1084, ADR 0182), a ten test sprawdza jej treść: otwiera ją
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 5';

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (Moździerz 56, Kartauna 57, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(array[private.unit_carry(56), private.unit_carry(57)], '{0, 0}'::integer[], 'udźwig 0');
select is(array[private.unit_upkeep(56), private.unit_upkeep(57)], '{12, 20}'::integer[], 'utrzymanie 12 i 20');
select is(array[private.unit_class(56), private.unit_class(57)], '{-1, -1}'::integer[], 'inżynieria');
select is(private.unit_res_cost(56), '{100, 0, 0, 0}'::bigint[], 'Moździerz: 100 drewna');
select is(private.unit_res_cost(57), '{180, 0, 0, 0}'::bigint[], 'Kartauna: 180 drewna');
select is(private.unit_goods_cost(56), '{"23": 30, "35": 5}'::jsonb, 'Moździerz: 30 żelaza i 5 prochu');
select is(private.unit_goods_cost(57), '{"23": 50, "35": 7}'::jsonb, 'Kartauna: 50 żelaza i 7 prochu');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_rules() -> 56, '[4, "A14", 44]'::jsonb, 'Moździerz: epoka V, A14, Prochownia');
select is(private.unit_rules() -> 57, '[4, "A14", 44]'::jsonb, 'Kartauna: epoka V, A14, Prochownia');
select is(private.unit_rules() -> 55, '[4, "A27", 17]'::jsonb, 'Dragon bez zmian');
select is(array[private.train_ms(56, 1), private.train_ms(57, 1)]::bigint[], '{120000, 120000}'::bigint[], 'szkolenie 120 s na poziomie 1');
select is((select array_agg(private.siege_upkeep_rate(u) order by u) from generate_series(47, 58) u),
  '{3, 3, 3, 1, 0, 0, 0, 0, 0, 3, 3, 0}'::integer[], 'złoto na dobę: nowe działa po 3, reszta bez zmian');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 56, 10], [2, 57, 10], [3, 55, 10]]}}', null), 220,
  'w obronie liczy się tylko 10 Dragonów po 22');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 56, 10], [2, 57, 10]]}}', '{"orders": [[1, 6, 0, 0], [2, 6, 0, 0]]}'), 0,
  'działa w garnizonie: 0');

-- ---- reguły armii w zapisie ----
-- p_codes i wszystkie ich wymagania z drzewka
create function pg_temp.done(p_codes text[]) returns jsonb language sql security definer set search_path = '' as $$
  with recursive need(code) as (
    select unnest(p_codes)
    union
    select r.v from need n, jsonb_array_elements_text(private.tech_tree() -> n.code -> 1) r(v))
  select jsonb_agg(code order by code collate "C") from need
$$;
-- wszystko, czego potrzebuje zamek epoki V z artylerią
create function pg_temp.all_done() returns jsonb language sql as
  $$select pg_temp.done('{O1, G1, A7, G30, G6, G31, A12, G32, O14, G33, G10, A44, A45, A14}')$$;
grant execute on function pg_temp.done(text[]), pg_temp.all_done() to authenticated;
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), jsonb_build_array(2, 44, p_manor, 10, 10, 2, 2))),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(21, pg_temp.all_done(), '[[1, 56, 1], [2, 57, 1]]')), null::text,
  'Moździerz i Kartauna z A14 w epoce V przechodzą');
select is(private.castle_army_problem(pg_temp.army(21, pg_temp.all_done() - 'A14', '[[1, 56, 1]]')), 'unit_locked', 'Moździerz bez A14 odrzucony');
select is(private.castle_army_problem(pg_temp.army(21, pg_temp.all_done() - 'A14', '[[1, 57, 1]]')), 'unit_locked', 'Kartauna bez A14 odrzucona');
select is(private.castle_army_problem(pg_temp.army(20, pg_temp.all_done(), '[[1, 56, 1]]')), 'unit_age', 'Moździerz w epoce IV odrzucony');
select is(private.castle_army_problem(pg_temp.army(20, pg_temp.all_done(), '[[1, 57, 1]]')), 'unit_age', 'Kartauna w epoce IV odrzucona');

-- ---- atak: wersja symulacji ----
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000c1260'), ('00000000-0000-0000-0000-0000000c1261');
select throws_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000c1260', 0, 1, 1, 'abandoned', '[[56, 1], [0, 5]]', 2800)$$,
  'P0001', 'unsupported_version', 'Moździerz ze starszą wersją symulacji: unsupported_version');
select throws_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000c1260', 0, 1, 1, 'abandoned', '[[0, 5], [57, 1]]', 2800)$$,
  'P0001', 'unsupported_version', 'Kartauna ze starszą wersją symulacji: unsupported_version');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000c1260', 0, 1, 1, 'abandoned', '[[56, 1], [57, 1]]', 2900)$$,
  'oba działa z wersją 2900 przechodzą');
select throws_ok(
  $$update public.attacks set sim_version = null where attacker_id = '00000000-0000-0000-0000-0000000c1260' and sim_version = 2900$$,
  'P0001', 'unsupported_version', 'zatwierdzenie planu bez wersji symulacji: unsupported_version');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000c1261', 0, 1, 1, 'abandoned', '[[35, 1], [0, 5]]', 2800)$$,
  'Bombarda ze starszą wersją dalej przechodzi');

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

-- Zamek epoki V: Dwór i Prochownia na V.1, badania do A14, oddziały `p_squads` i zapas towarów z {towar: ilość}.
-- Bez Kopalni i Kuźni: żelaza nie przybędzie, więc brak żelaza to `unit_no_goods`.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid',
      '{"buildings": [[1, 5, 21, 30, 30, 2, 2], [2, 44, 21, 10, 10, 2, 2]]}'::jsonb,
    'research', jsonb_build_object('done', pg_temp.all_done()),
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts',
      to_jsonb(array(select coalesce((p_goods ->> g::text)::integer, 0) from generate_series(0, 47) g order by g))))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb) to authenticated;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (stan zaufany).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.castle('[]', p_goods) where player_id = '00000000-0000-0000-0000-0000000c1260';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;
create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000c1260';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

-- konto sprzed 400 dni: zabudowa do Dworu V i badania z czasu gry
update public.players set created_at = now() - interval '400 days' where id = '00000000-0000-0000-0000-0000000c1260';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000c1261', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000c1260", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000c1260', 77, 8, pg_temp.castle('[]', '{}'))$$, 'gracz zakłada zamek epoki V z Prochownią i A14');
reset role;
-- towary dokładnie na jeden Moździerz i jedną Kartaunę: 80 żelaza i 12 prochu
select pg_temp.server_goods('{"23": 80, "35": 12}');
select pg_temp.age_castle(interval '1 second');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 57, 2]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000c1260'$$, 'PT422', 'unit_no_goods', '2 Kartauny z 80 żelaza odrzucone');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 56, 1], [2, 57, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000c1260'$$, 'Moździerz i Kartauna z towarów w zbrojowni przechodzą');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000c1260'),
  '[[1, 56, 1], [2, 57, 1]]'::jsonb, 'oddziały zapisane');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 56, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000c1261' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.unit_goods_cost(56)$$, '42501', null, 'gracz nie wywoła unit_goods_cost');
select throws_ok($$select private.siege_upkeep_rate(56)$$, '42501', null, 'gracz nie wywoła siege_upkeep_rate');
select throws_ok($$select private.defense_strength('{}', null)$$, '42501', null, 'gracz nie wywoła defense_strength');
select throws_ok($$select private.attacks_check_age_five_artillery()$$, '42501', null, 'gracz nie wywoła funkcji wyzwalacza');
reset role;

select * from finish();
rollback;
