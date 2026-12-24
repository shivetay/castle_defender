-- Testy Husarza (#1254, ADR 0204, migracja `*_hussar.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer zna 54 rodzaje jednostek i A26 Kopia husarska (epoka V, wymaga A22). Husarz (53) to klasa szybka (3)
-- epoki V ze Stajni (17) po A26. Koszt 25 żywności, kopia (12), siodło (18), koń (21), miecz (24) i napierśnik (33),
-- udźwig 15, utrzymanie 6, szkolenie 90 s, siła obrony 37 (w garnizonie 41). A26 w zamku epoki IV to `research_age`,
-- bez A22 `research_locked`. Bez towarów zapis odpada (`unit_no_goods`), zamek epoki IV dostaje `unit_age`, a bez A26
-- `unit_locked`. Atak z nim i wersją symulacji poniżej 2900 to `unsupported_version`. Te same liczby liczy
-- `tests/test_hussar.gd`. Właściciel zapisuje swój zamek, obcy gracz cudzego nie zmieni, a gracz nie woła funkcji
-- serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(35);

-- Epoka V jest zamknięta dla graczy (`private.open_ages`, #1084, ADR 0182), a ten test sprawdza jej treść: otwiera ją
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 5';

-- ---- drzewko i koszt badań ----
select is(private.tech_tree() -> 'A26', '[4, ["A22"]]'::jsonb, 'A26 Kopia husarska: epoka V, wymaga A22');
select is(private.tech_tree() -> 'A57', '[4, ["A49", "A24"]]'::jsonb, 'A57 z poprzedniej wersji drzewka zostaje');
select is(private.research_tech_cost('A26'), array[49245, 16415, 43775, 0]::bigint[], 'koszt A26, bez złota');
select ok(not ('A26' = any (private.research_doctrines()) or 'A26' = any (private.research_leveled())),
  'A26 nie jest doktryną');

-- Zamek z Dworem na poziomie `p_manor` i badaniami do epoki V (bez A22 i A26) oraz `p_extra`.
create function pg_temp.research(p_manor integer, p_extra text) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2))),
    'research', jsonb_build_object('done', '["O1", "G1", "G18", "G19", "A38", "A45", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "G22", "G23", "A48", "A49", "A8", "A23", "A24", "G30", "G31", "G32", "G12", "G33"]'::jsonb
      || p_extra::jsonb), 'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb)
$$;
select is(private.castle_research_problem(pg_temp.research(20, '["A22", "A26"]')), 'research_age', 'A26 w epoce IV odrzucona');
select is(private.castle_research_problem(pg_temp.research(21, '["A26"]')), 'research_locked', 'A26 bez A22 odrzucona');
select is(private.castle_research_problem(pg_temp.research(21, '["A22", "A26"]')), null, 'A26 w epoce V z A22 przechodzi');

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(private.unit_carry(53), 15, 'Husarz: udźwig 15');
select is(private.unit_upkeep(53), 6, 'Husarz: utrzymanie 6 żywności na godzinę');
select is(private.unit_class(53), 3, 'Husarz to klasa szybka');
select is(private.unit_res_cost(53), '{0, 0, 25, 0}'::bigint[], 'Husarz: 25 żywności');
select is(private.unit_goods_cost(53), '{"12": 1, "18": 1, "21": 1, "24": 1, "33": 1}'::jsonb,
  'Husarz: kopia, siodło, koń, miecz i napierśnik');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_goods_cost(52), '{"18": 1, "21": 1, "28": 1, "29": 10}'::jsonb, 'Strzelec konny bez zmian');
select is(private.unit_rules() -> 53, '[4, "A26", 17]'::jsonb, 'Husarz: epoka V, A26, Stajnia');
select is(private.unit_rules() -> 37, '[2, "A51", 17]'::jsonb, 'Rycerz dalej ze Stajni');
select is(private.train_ms(53, 1), 90000::bigint, 'Husarz: 90 s na poziomie 1');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 53, 10]]}}', null), 370,
  'Husarz w obronie: 37 na jednostkę');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 53, 10]]}}', '{"orders": [[1, 6, 0, 0]]}'), 410,
  'Husarz w garnizonie: 41 na jednostkę');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 65, 10]]}}', null), 0, 'rodzaj spoza tablicy: 0');

-- ---- reguły armii w zapisie ----
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), jsonb_build_array(2, 17, least(p_manor, 21), 10, 10, 2, 2))),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(21, '["O1", "G1", "A2", "A43", "A7", "A22", "G6", "A12", "O14", "G4", "G30", "G31", "G32", "G12", "G33"]', '[[1, 53, 1]]')),
  'unit_locked', 'Husarz bez A26 odrzucony');
select is(private.castle_army_problem(pg_temp.army(21, '["O1", "G1", "A2", "A43", "A7", "A22", "A26", "G6", "A12", "O14", "G4", "G30", "G31", "G32", "G12", "G33"]', '[[1, 53, 1]]')),
  null::text, 'Husarz z A26 w epoce V przechodzi');
select is(private.castle_army_problem(pg_temp.army(20, '["O1", "G1", "A26"]', '[[1, 53, 1]]')),
  'unit_age', 'Husarz w epoce IV odrzucony');

-- ---- atak: wersja symulacji ----
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000c1254'),
  ('00000000-0000-0000-0000-0000000c1255');
select throws_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000c1254', 0, 1, 1, 'abandoned', '[[53, 1], [0, 5]]', 2800)$$,
  'P0001', 'unsupported_version', 'Husarz ze starszą wersją symulacji: unsupported_version');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000c1254', 0, 1, 1, 'abandoned', '[[53, 1], [0, 5]]', 2900)$$,
  'Husarz z wersją 2900 przechodzi');
select throws_ok(
  $$update public.attacks set sim_version = null
    where attacker_id = '00000000-0000-0000-0000-0000000c1254' and sim_version = 2900$$,
  'P0001', 'unsupported_version', 'zatwierdzenie planu z Husarzem bez wersji symulacji: unsupported_version');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000c1255', 0, 1, 1, 'abandoned', '[[37, 1], [0, 5]]', 2800)$$,
  'armia bez Husarza ze starszą wersją przechodzi');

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

-- Zamek epoki V: Dwór V.5, Stajnia V.1, badania do A26, oddziały `p_squads` i zapas 44 towarów z {towar: ilość}.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid',
      '{"buildings": [[1, 5, 25, 30, 30, 2, 2], [2, 17, 21, 10, 10, 2, 2]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "G18", "G19", "A38", "A45", "A2", "A43", "A7", "A22", "A26", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "G22", "G23", "A48", "A49", "A8", "A23", "A24", "G30", "G31", "G32", "G12", "G33"]}'::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts',
      to_jsonb(array(select coalesce((p_goods ->> g::text)::integer, 0) from generate_series(0, 43) g order by g))))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb) to authenticated;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (stan zaufany).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.castle('[]', p_goods) where player_id = '00000000-0000-0000-0000-0000000c1254';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000c1254';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

-- konto sprzed 400 dni: zabudowa do Dworu V i badania z czasu gry
update public.players set created_at = now() - interval '400 days' where id = '00000000-0000-0000-0000-0000000c1254';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000c1255', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000c1254", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000c1254', 77, 8, pg_temp.castle('[]', '{}'))$$,
  'gracz zakłada zamek epoki V ze Stajnią i A26');
reset role;
-- w zbrojowni po 2 kopie, siodła, konie i miecze, ale tylko 1 napierśnik (na jednego Husarza)
select pg_temp.server_goods('{"12": 2, "18": 2, "21": 2, "24": 2, "33": 1}');
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 53, 2]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000c1254'$$, 'PT422', 'unit_no_goods',
  '2 Husarzy z 1 napierśnikiem odrzuconych');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 53, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000c1254'$$,
  '1 Husarz z kompletem towarów w zbrojowni przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000c1254'),
  '[[1, 53, 1]]'::jsonb, 'oddział zapisany');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 53, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000c1255' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.tech_tree()$$, '42501', null, 'gracz nie wywoła tech_tree');
select throws_ok($$select private.attacks_check_hussar()$$, '42501', null,
  'gracz nie wywoła funkcji wyzwalacza');
reset role;

select * from finish();
rollback;
