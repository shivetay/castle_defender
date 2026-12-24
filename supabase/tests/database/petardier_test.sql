-- Testy Petardiera (#1262, ADR 0217, migracja `*_petardier.sql`), uruchamiane przez `supabase test db` (pgTAP). Kryteria:
-- serwer zna 62 rodzaje jednostek (od #1088) i A32 Petarda (epoka V, wymaga A16). Petardier (59) to inżynier epoki V z Kuźni (36) po
-- A32: 15 żywności, 5 żelaza (23), 4 prochu (35), utrzymanie 2, udźwig 0, szkolenie 60 s, siła obrony 0. A32 w epoce IV to
-- `research_age`, bez A16 `research_locked`. Petardier bez A32 to `unit_locked`, w epoce IV `unit_age`, bez towarów
-- `unit_no_goods`, a atak z nim i wersją symulacji poniżej 2900 to `unsupported_version`. Te same liczby liczy
-- `tests/test_petardier.gd`. Właściciel zapisuje swój zamek, obcy gracz cudzego nie zmieni, a gracz nie woła funkcji
-- serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(35);

-- Epoka V jest zamknięta dla graczy (`private.open_ages`, #1084, ADR 0182), a ten test sprawdza jej treść: otwiera ją
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 5';

-- ---- drzewko i badania ----
select is(private.tech_tree() -> 'A32', '[4, ["A16"]]'::jsonb, 'A32 Petarda: epoka V, wymaga A16');
select is(private.tech_tree() -> 'A16', '[4, ["A14"]]'::jsonb, 'A16 bez zmian');
select is(private.research_tech_cost('A32'), array[59615, 19870, 52990, 0]::bigint[], 'koszt A32, bez złota');

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(private.unit_carry(59), 0, 'udźwig 0');
select is(private.unit_upkeep(59), 2, 'utrzymanie 2');
select is(private.unit_class(59), -1, 'inżynieria');
select is(private.unit_res_cost(59), '{0, 0, 15, 0}'::bigint[], '15 żywności');
select is(private.unit_goods_cost(59), '{"23": 5, "35": 4}'::jsonb, '5 żelaza i 4 prochu');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_rules() -> 59, '[4, "A32", 36]'::jsonb, 'epoka V, A32, Kuźnia');
select is(private.unit_rules() -> 58, '[4, "A16", 36]'::jsonb, 'Saper bez zmian');
select is(private.train_ms(59, 1), 60000::bigint, 'szkolenie 60 s na poziomie 1');
select is(private.siege_upkeep_rate(59), 0, 'bez złota na dobę');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 59, 10]]}}', null), 0, 'Petardier w obronie nie walczy');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 58, 10]]}}', null), 120, 'Saper bez zmian');

-- ---- reguły armii w zapisie ----
-- p_codes i wszystkie ich wymagania z drzewka
create function pg_temp.done(p_codes text[]) returns jsonb language sql security definer set search_path = '' as $$
  with recursive need(code) as (
    select unnest(p_codes)
    union
    select r.v from need n, jsonb_array_elements_text(private.tech_tree() -> n.code -> 1) r(v))
  select jsonb_agg(code order by code collate "C") from need
$$;
-- wszystko, czego potrzebuje zamek epoki V z Petardierem
create function pg_temp.all_done() returns jsonb language sql as
  $$select pg_temp.done('{O1, G1, A7, G30, G6, G31, A12, G32, O14, G33, G10, A44, A45, A48, A16, A32}')$$;
grant execute on function pg_temp.done(text[]), pg_temp.all_done() to authenticated;
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), jsonb_build_array(2, 36, p_manor, 10, 10, 2, 2))),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(21, pg_temp.all_done(), '[[1, 59, 1]]')), null::text, 'Petardier z A32 w epoce V przechodzi');
select is(private.castle_army_problem(pg_temp.army(21, pg_temp.all_done() - 'A32', '[[1, 59, 1]]')), 'unit_locked', 'Petardier bez A32 odrzucony');
select is(private.castle_army_problem(pg_temp.army(20, pg_temp.all_done(), '[[1, 59, 1]]')), 'unit_age', 'Petardier w epoce IV odrzucony');
select is(private.castle_research_problem(pg_temp.army(21, pg_temp.all_done(), '[]')), null::text, 'A32 w epoce V z A16 przechodzi');
select is(private.castle_research_problem(pg_temp.army(21, pg_temp.all_done() - 'A16', '[]')), 'research_locked', 'A32 bez A16 odrzucona');
select is(private.castle_research_problem(pg_temp.army(20, pg_temp.all_done(), '[]')), 'research_age', 'A32 w epoce IV odrzucona');

-- ---- atak: wersja symulacji ----
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000e1260'), ('00000000-0000-0000-0000-0000000e1261');
select throws_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000e1260', 0, 1, 1, 'abandoned', '[[0, 5], [59, 1]]', 2800)$$,
  'P0001', 'unsupported_version', 'Petardier ze starszą wersją symulacji: unsupported_version');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000e1260', 0, 1, 1, 'abandoned', '[[59, 1]]', 2900)$$,
  'Petardier z wersją 2900 przechodzi');
select throws_ok(
  $$update public.attacks set sim_version = null where attacker_id = '00000000-0000-0000-0000-0000000e1260' and sim_version = 2900$$,
  'P0001', 'unsupported_version', 'zatwierdzenie planu bez wersji symulacji: unsupported_version');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000e1261', 0, 1, 1, 'abandoned', '[[28, 1], [0, 5]]', 2800)$$,
  'Górnik ze starszą wersją dalej przechodzi');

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

-- Zamek epoki V: Dwór i Kuźnia na V.1, badania do A32, oddziały `p_squads` i zapas towarów z {towar: ilość}.
-- Bez Kopalni rudy i węgla: żelaza ani prochu nie przybędzie, więc ich brak to `unit_no_goods`.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid',
      '{"buildings": [[1, 5, 21, 30, 30, 2, 2], [2, 36, 21, 10, 10, 2, 2]]}'::jsonb,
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
  update public.castles set data = pg_temp.castle('[]', p_goods) where player_id = '00000000-0000-0000-0000-0000000e1260';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;
create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000e1260';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

-- konto sprzed 400 dni: zabudowa do Dworu V i badania z czasu gry
update public.players set created_at = now() - interval '400 days' where id = '00000000-0000-0000-0000-0000000e1260';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000e1261', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000e1260", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000e1260', 77, 8, pg_temp.castle('[]', '{}'))$$, 'gracz zakłada zamek epoki V z Kuźnią i A32');
reset role;
-- żelazo i proch dokładnie na dwóch Petardierów
select pg_temp.server_goods('{"23": 10, "35": 8}');
select pg_temp.age_castle(interval '1 second');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 59, 3]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000e1260'$$, 'PT422', 'unit_no_goods', '3 Petardierów z towarów na dwóch odrzuconych');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 59, 2]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000e1260'$$, '2 Petardierów z żelaza i prochu w zbrojowni przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000e1260'),
  '[[1, 59, 2]]'::jsonb, 'oddziały zapisane');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 59, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000e1261' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.unit_goods_cost(59)$$, '42501', null, 'gracz nie wywoła unit_goods_cost');
select throws_ok($$select private.defense_strength('{}', null)$$, '42501', null, 'gracz nie wywoła defense_strength');
select throws_ok($$select private.attacks_check_petardier()$$, '42501', null, 'gracz nie wywoła funkcji wyzwalacza');
reset role;

select * from finish();
rollback;
