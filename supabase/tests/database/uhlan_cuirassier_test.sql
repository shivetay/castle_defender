-- Testy jazdy epoki VI (#1088, ADR 0229, migracja `*_uhlan_cuirassier.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer zna 62 rodzaje jednostek i A28 Kirys i lanca (epoka VI, wymaga A26). Ułan (60) i Kirasjer (61) to klasa
-- szybka (3) epoki VI ze Stajni (17) po A28. Ułan: 22 żywności, kopia (12), siodło (18), koń (21), miecz (24), udźwig 10,
-- utrzymanie 4, siła obrony 29. Kirasjer: 25 żywności, siodło, koń, miecz, kirys (38), udźwig 15, utrzymanie 6, siła 40.
-- A28 w zamku epoki V to `research_age`, bez A26 `research_locked`. Bez towarów zapis odpada (`unit_no_goods`), zamek
-- epoki V dostaje `unit_age`, a bez A28 `unit_locked`. Atak z nimi i wersją symulacji poniżej 3000 to
-- `unsupported_version`. Te same liczby liczy `tests/test_uhlan_cuirassier.gd`. Właściciel zapisuje swój zamek, obcy gracz
-- cudzego nie zmieni, a gracz nie woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(49);

-- Epoki V i VI są zamknięte dla graczy (`private.open_ages`, #1084, ADR 0182), a ten test sprawdza ich treść: otwiera je
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 6';

-- ---- drzewko i koszt badań ----
select is(private.tech_tree() -> 'A28', '[5, ["A26"]]'::jsonb, 'A28 Kirys i lanca: epoka VI, wymaga A26');
select is(private.tech_tree() -> 'A26', '[4, ["A22"]]'::jsonb, 'A26 z poprzedniej wersji drzewka zostaje');
select ok(not (private.tech_tree() ? 'S8'), 'usunięta S8 nie wraca');
select is(private.research_tech_cost('A28'), '{207360, 69120, 184320, 0}'::bigint[], 'koszt A28, bez złota');
select is(private.research_need_ms('{}', '{A28}'), 52920000::numeric, 'A28 trwa 14 h 42 min');
select ok(not ('A28' = any (private.research_doctrines()) or 'A28' = any (private.research_leveled())),
  'A28 nie jest doktryną');

-- p_codes i wszystkie ich wymagania z drzewka
create function pg_temp.done(p_codes text[]) returns jsonb language sql security definer set search_path = '' as $$
  with recursive need(code) as (
    select unnest(p_codes)
    union
    select r.v from need n, jsonb_array_elements_text(private.tech_tree() -> n.code -> 1) r(v))
  select jsonb_agg(code order by code collate "C") from need
$$;
-- wszystko, czego potrzebuje zamek epoki VI ze Stajnią i jazdą
create function pg_temp.all_done() returns jsonb language sql as
  $$select pg_temp.done('{O1, G1, A7, G30, G6, G31, A12, G32, O14, G33, O19, G15, A28}')$$;
grant execute on function pg_temp.done(text[]), pg_temp.all_done() to authenticated;
-- wiersz z Dworem na poziomie `p_manor` i technologiami `p_done`
create function pg_temp.study(p_manor integer, p_done jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2))),
    'research', jsonb_build_object('done', p_done))
$$;
select is(private.castle_research_problem(pg_temp.study(26, pg_temp.all_done())), null, 'A28 w epoce VI z A26 przechodzi');
select is(private.castle_research_problem(pg_temp.study(25, pg_temp.all_done())), 'research_age', 'A28 w epoce V odrzucona');
select is(private.castle_research_problem(pg_temp.study(26, pg_temp.all_done() - 'A26')), 'research_locked', 'A28 bez A26 odrzucona');

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is((select array_agg(private.unit_class(u) order by u) from generate_series(60, 61) u), '{3, 3}'::integer[], 'klasa szybka');
select is((select array_agg(private.unit_carry(u) order by u) from generate_series(60, 61) u), '{10, 15}'::integer[], 'udźwig 10 i 15');
select is((select array_agg(private.unit_upkeep(u) order by u) from generate_series(60, 61) u), '{4, 6}'::integer[],
  'utrzymanie 4 i 6 żywności na godzinę');
select is((select array_agg(private.train_ms(u, 1) order by u) from generate_series(60, 61) u), '{100000, 100000}'::bigint[],
  'szkolenie 100 s na poziomie 1');
select is(private.unit_res_cost(60), '{0, 0, 22, 0}'::bigint[], 'Ułan: 22 żywności');
select is(private.unit_res_cost(61), '{0, 0, 25, 0}'::bigint[], 'Kirasjer: 25 żywności');
select is(private.unit_goods_cost(60), '{"12": 1, "18": 1, "21": 1, "24": 1}'::jsonb, 'Ułan: kopia, siodło, koń i miecz');
select is(private.unit_goods_cost(61), '{"18": 1, "21": 1, "24": 1, "38": 1}'::jsonb, 'Kirasjer: siodło, koń, miecz i kirys');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_goods_cost(59), '{"23": 5, "35": 4}'::jsonb, 'Petardier bez zmian');
select is(private.unit_rules() -> 60, '[5, "A28", 17]'::jsonb, 'Ułan: epoka VI, A28, Stajnia');
select is(private.unit_rules() -> 61, '[5, "A28", 17]'::jsonb, 'Kirasjer: epoka VI, A28, Stajnia');
select is(private.unit_rules() -> 53, '[4, "A26", 17]'::jsonb, 'Husarz dalej ze Stajni');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 60, 10], [2, 61, 10]]}}', null), 690,
  'siła obrony: 29 za Ułana i 40 za Kirasjera');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 60, 10], [2, 61, 10]]}}',
  '{"orders": [[1, 6, 0, 0], [2, 6, 0, 0]]}'), 750, 'siła w garnizonie: 31 i 44');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 65, 10]]}}', null), 0, 'rodzaj spoza tablicy: 0');

-- ---- reguły armii w zapisie ----
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), jsonb_build_array(2, 17, p_manor, 10, 10, 2, 2))),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(26, pg_temp.all_done(), '[[1, 60, 1], [2, 61, 1]]')), null::text,
  'jazda epoki VI w epoce VI przechodzi');
select is(private.castle_army_problem(pg_temp.army(26, pg_temp.all_done() - 'A28', '[[1, 60, 1]]')), 'unit_locked', 'Ułan bez A28 odrzucony');
select is(private.castle_army_problem(pg_temp.army(26, pg_temp.all_done() - 'A28', '[[1, 61, 1]]')), 'unit_locked', 'Kirasjer bez A28 odrzucony');
select is(private.castle_army_problem(pg_temp.army(25, pg_temp.all_done(), '[[1, 60, 1]]')), 'unit_age', 'Ułan w epoce V odrzucony');
select is(private.castle_army_problem(pg_temp.army(25, pg_temp.all_done(), '[[1, 61, 1]]')), 'unit_age', 'Kirasjer w epoce V odrzucony');

-- ---- atak: wersja symulacji ----
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a8801'),
  ('00000000-0000-0000-0000-0000000a8802');
select throws_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000a8801', 0, 1, 1, 'abandoned', '[[60, 1], [0, 5]]', 2900)$$,
  'P0001', 'unsupported_version', 'Ułan ze starszą wersją symulacji: unsupported_version');
select throws_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000a8801', 0, 1, 1, 'abandoned', '[[0, 5], [61, 1]]', 2900)$$,
  'P0001', 'unsupported_version', 'Kirasjer ze starszą wersją symulacji: unsupported_version');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000a8801', 0, 1, 1, 'abandoned', '[[60, 1], [61, 1]]', 3000)$$,
  'jazda epoki VI z wersją 3000 przechodzi');
select throws_ok(
  $$update public.attacks set sim_version = null
    where attacker_id = '00000000-0000-0000-0000-0000000a8801' and sim_version = 3000$$,
  'P0001', 'unsupported_version', 'zatwierdzenie planu bez wersji symulacji: unsupported_version');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000a8802', 0, 1, 1, 'abandoned', '[[53, 1], [0, 5]]', 2900)$$,
  'armia bez jazdy epoki VI ze starszą wersją przechodzi');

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

-- Zamek epoki VI: Dwór i Stajnia VI.1, badania do A28, oddziały `p_squads` i zapas 48 towarów z {towar: ilość}.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 26, 30, 30, 2, 2], [2, 17, 26, 10, 10, 2, 2]]}'::jsonb,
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
  update public.castles set data = pg_temp.castle('[]', p_goods) where player_id = '00000000-0000-0000-0000-0000000a8801';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;
create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a8801';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

-- konto sprzed 600 dni: zabudowa do Dworu VI i badania z czasu gry
update public.players set created_at = now() - interval '600 days' where id = '00000000-0000-0000-0000-0000000a8801';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a8802', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a8801", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a8801', 77, 8, pg_temp.castle('[]', '{}'))$$,
  'gracz zakłada zamek epoki VI ze Stajnią i A28');
reset role;
-- w zbrojowni po 2 siodła, konie i miecze, ale tylko 1 kopia (na Ułana) i 1 kirys (na Kirasjera)
select pg_temp.server_goods('{"12": 1, "18": 2, "21": 2, "24": 2, "38": 1}');
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 60, 2]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a8801'$$, 'PT422', 'unit_no_goods', '2 Ułanów z 1 kopią odrzuconych');
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 61, 2]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a8801'$$, 'PT422', 'unit_no_goods', '2 Kirasjerów z 1 kirysem odrzuconych');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 60, 1], [2, 61, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a8801'$$, 'Ułan i Kirasjer z kompletem towarów w zbrojowni przechodzą');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000a8801'),
  '[[1, 60, 1], [2, 61, 1]]'::jsonb, 'oddziały zapisane');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 61, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a8802' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.tech_tree()$$, '42501', null, 'gracz nie wywoła tech_tree');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.attacks_check_age_six_cavalry()$$, '42501', null, 'gracz nie wywoła funkcji wyzwalacza');
reset role;
-- żywy zapis bez A28: serwer trzyma zamek bez tej technologii, z towarami na 1 Ułana
create function pg_temp.without_a28(p_squads jsonb, p_goods jsonb) returns jsonb language sql as
  $$select jsonb_set(pg_temp.castle(p_squads, p_goods), '{research,done}', pg_temp.all_done() - 'A28')$$;
grant execute on function pg_temp.without_a28(jsonb, jsonb) to authenticated;
select set_config('session_replication_role', 'replica', true);
update public.castles set data = pg_temp.without_a28('[]', '{"12": 1, "18": 1, "21": 1, "24": 1}')
  where player_id = '00000000-0000-0000-0000-0000000a8801';
select set_config('session_replication_role', 'origin', true);
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.without_a28('[[1, 60, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a8801'$$, 'PT422', 'unit_locked', 'zapis z Ułanem bez A28 odrzucony');
reset role;
-- bez logowania też nic
set local role anon;
select throws_ok($$select private.tech_tree()$$, '42501', null, 'anon nie wywoła tech_tree');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'anon nie wywoła unit_rules');
select throws_ok($$select private.attacks_check_age_six_cavalry()$$, '42501', null, 'anon nie wywoła funkcji wyzwalacza');
reset role;

select * from finish();
rollback;
