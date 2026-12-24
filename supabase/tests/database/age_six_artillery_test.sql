-- Testy artylerii epoki VI (#1089, ADR 0184, migracja `*_age_six_artillery.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer zna 51 rodzajów jednostek. Działo 12-funtowe (47, A14), Haubica (48, A18), Artyleria konna (49, A20) i Rakiety
-- (50, A37) to epoka VI z Prochowni: w zamku epoki V dostają `unit_age`, bez technologii `unit_locked`, bez towarów zapis
-- odpada. W obronie nie walczą, więc siła obrony ich nie liczy, a machiny płacą złotem. A16 jest w epoce V po A14, a A18, A20
-- i A37 w epoce VI. Manewr 13 (Bombardowanie) przechodzi tylko w epoce VI, z A18 i dla Haubicy. Te same liczby liczy
-- `tests/test_age_six_artillery.gd`. Właściciel zapisuje swój zamek, obcy gracz cudzego nie zmieni, a gracz nie woła funkcji
-- serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(53);

-- Epoki V i VI są zamknięte dla graczy (`private.open_ages`, #1084, ADR 0182), a ten test sprawdza ich treść: otwiera je
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 6';

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (od #624 Strzelec konny 52, od #1254 Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is((select array_agg(private.unit_class(u) order by u) from generate_series(47, 50) u), '{-1, -1, -1, -1}'::integer[], 'inżynieria');
select is((select array_agg(private.unit_carry(u) order by u) from generate_series(47, 50) u), '{0, 0, 0, 0}'::integer[], 'udźwig 0');
select is((select array_agg(private.unit_upkeep(u) order by u) from generate_series(47, 50) u), '{8, 8, 6, 4}'::integer[],
  'utrzymanie w żywności na godzinę');
select is((select array_agg(private.train_ms(u, 1) order by u) from generate_series(47, 50) u),
  '{120000, 120000, 120000, 120000}'::bigint[], 'szkolenie 120 s na poziomie 1');
select is((select array_agg((private.unit_res_cost(u))[1] order by u) from generate_series(47, 50) u), '{120, 120, 100, 60}'::bigint[],
  'drewno');
select is(private.unit_goods_cost(47), '{"23": 40, "35": 5}'::jsonb, 'Działo 12-funtowe: 40 żelaza i 5 prochu');
select is(private.unit_goods_cost(48), '{"23": 35, "35": 6}'::jsonb, 'Haubica: 35 żelaza i 6 prochu');
select is(private.unit_goods_cost(49), '{"19": 1, "21": 1, "23": 25, "35": 4}'::jsonb,
  'Artyleria konna: uprząż, koń, 25 żelaza i 4 prochu');
select is(private.unit_goods_cost(50), '{"23": 10, "35": 8}'::jsonb, 'Rakiety: 10 żelaza i 8 prochu');
select is(private.unit_goods_cost_at(49, 5), private.unit_goods_cost(49), 'Artyleria konna w epoce VI: koszt z tabeli');
select is(private.unit_rules() -> 47, '[5, "A14", 44]'::jsonb, 'Działo 12-funtowe: epoka VI, A14, Prochownia');
select is(private.unit_rules() -> 48, '[5, "A18", 44]'::jsonb, 'Haubica: epoka VI, A18, Prochownia');
select is(private.unit_rules() -> 49, '[5, "A20", 44]'::jsonb, 'Artyleria konna: epoka VI, A20, Prochownia');
select is(private.unit_rules() -> 50, '[5, "A37", 44]'::jsonb, 'Rakiety: epoka VI, A37, Prochownia');
select is((select array_agg(private.siege_upkeep_rate(u) order by u) from generate_series(46, 51) u), '{0, 3, 3, 3, 1, 0}'::integer[],
  'złoto na dobę: działa 3, Rakiety 1, piechota nic');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 47, 10], [2, 48, 10], [3, 49, 10], [4, 50, 10], [5, 46, 10]]}}', null),
  300, 'siła obrony: tylko 10 Grenadierów po 30');

-- ---- technologie ----
select is(private.tech_tree() -> 'A16', '[4, ["A14"]]'::jsonb, 'A16 Szkoła saperów: epoka V, wymaga A14');
select is(private.tech_tree() -> 'A18', '[5, ["A16"]]'::jsonb, 'A18 Haubica: epoka VI, wymaga A16');
select is(private.tech_tree() -> 'A20', '[5, ["A18"]]'::jsonb, 'A20 Artyleria konna: epoka VI, wymaga A18');
select is(private.tech_tree() -> 'A37', '[5, ["A18"]]'::jsonb, 'A37 Rakiety: epoka VI, wymaga A18');
select is(private.research_tech_cost('A16'), '{49245, 16415, 43775, 0}'::bigint[], 'A16: koszt Ataku epoki V, bez złota');
select is(private.research_tech_cost('A18'), private.research_tech_cost('A19'), 'A18 kosztuje tyle co A19, bez złota');
select is(private.research_tech_cost('A37'), private.research_tech_cost('A20'), 'A37 kosztuje tyle co A20');

-- p_codes i wszystkie ich wymagania z drzewka
create function pg_temp.done(p_codes text[]) returns jsonb language sql security definer set search_path = '' as $$
  with recursive need(code) as (
    select unnest(p_codes)
    union
    select r.v from need n, jsonb_array_elements_text(private.tech_tree() -> n.code -> 1) r(v))
  select jsonb_agg(code order by code collate "C") from need
$$;
-- wszystko, czego potrzebuje zamek epoki VI z artylerią
create function pg_temp.all_done() returns jsonb language sql as
  $$select pg_temp.done('{O1, G1, A7, G30, G6, G31, A12, G32, O14, G33, O19, G15, A55, G10, A44, A45, A20, A37}')$$;
grant execute on function pg_temp.done(text[]), pg_temp.all_done() to authenticated;
-- wiersz z Dworem na poziomie `p_manor` i technologiami `p_done`
create function pg_temp.study(p_manor integer, p_done jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2))),
    'research', jsonb_build_object('done', p_done))
$$;
select is(private.castle_research_problem(pg_temp.study(26, pg_temp.all_done())), null, 'A16, A18, A20 i A37 w epoce VI przechodzą');
select is(private.castle_research_problem(pg_temp.study(25, pg_temp.all_done() - 'A18' - 'A20' - 'A37')), null, 'A16 w epoce V przechodzi');
select is(private.castle_research_problem(pg_temp.study(25, pg_temp.all_done() - 'A20' - 'A37')), 'research_age', 'A18 w epoce V odrzucona');
select is(private.castle_research_problem(pg_temp.study(26, pg_temp.all_done() - 'A16')), 'research_locked', 'A18 bez A16 odrzucona');
select is(private.castle_research_problem(pg_temp.study(26, pg_temp.all_done() - 'A18')), 'research_locked', 'A20 i A37 bez A18 odrzucone');

-- ---- Bombardowanie ----
create function pg_temp.plan(p_manoeuvre integer) returns jsonb language sql as $$
  select jsonb_build_array(jsonb_build_object('squad', 1, 'manoeuvre', p_manoeuvre, 'target', '[30, 30]'::jsonb, 'waypoints', '[]'::jsonb,
    'start', 0, 'start_value', 0, 'retreat', 0, 'flank_left', true))
$$;
select lives_ok($$select private.check_plan(pg_temp.plan(13), 1)$$, 'check_plan przyjmuje Bombardowanie (13)');
select throws_ok($$select private.check_plan(pg_temp.plan(14), 1)$$, 'P0001', 'bad_plan', 'check_plan odrzuca manewr 14');
select is(private.plan_techs_problem(pg_temp.plan(13), '["A18"]', 5, '[[48, 1]]'), null::text, 'Haubica z A18 w epoce VI bombarduje');
select is(private.plan_techs_problem(pg_temp.plan(13), '["A18"]', 4, '[[48, 1]]'), 'bad_plan', 'w epoce V nie');
select is(private.plan_techs_problem(pg_temp.plan(13), '["A16"]', 5, '[[48, 1]]'), 'bad_plan', 'bez A18 nie');
select is(private.plan_techs_problem(pg_temp.plan(13), '["A18"]', 5, '[[50, 1]]'), 'bad_plan', 'Rakiety nie bombardują');
select is(private.plan_techs_problem(pg_temp.plan(13), '["A18"]', 5, '[]'), 'bad_plan', 'rozkaz dla nieistniejącego oddziału odrzucony');
select is(private.plan_techs_problem(pg_temp.plan(13), '["A18"]', 5), null::text, 'bez znanej armii liczą się epoka i technologia');
select is(private.plan_techs_problem(pg_temp.plan(12), '["A64"]', 5, '[[48, 1]]'), 'bad_plan', 'Na machiny dalej tylko konnica');

-- ---- reguły armii w zapisie ----
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), jsonb_build_array(2, 44, p_manor, 10, 10, 2, 2))),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(26, pg_temp.all_done(), '[[1, 47, 1], [2, 48, 1], [3, 49, 1], [4, 50, 1]]')), null::text,
  'artyleria epoki VI w epoce VI przechodzi');
select is(private.castle_army_problem(pg_temp.army(26, pg_temp.all_done() - 'A37', '[[1, 50, 1]]')), 'unit_locked', 'Rakiety bez A37 odrzucone');
select is(private.castle_army_problem(pg_temp.army(26, pg_temp.all_done() - 'A20', '[[1, 49, 1]]')), 'unit_locked',
  'Artyleria konna bez A20 odrzucona');
select is(private.castle_army_problem(pg_temp.army(25, pg_temp.all_done(), '[[1, 47, 1]]')), 'unit_age', 'Działo 12-funtowe w epoce V odrzucone');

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

-- Zamek epoki VI: Dwór i Prochownia na VI.1, badania do A20 i A37, oddziały `p_squads` i zapas towarów z {towar: ilość}.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid',
      '{"buildings": [[1, 5, 26, 30, 30, 2, 2], [2, 44, 26, 10, 10, 2, 2]]}'::jsonb,
    'research', jsonb_build_object('done', pg_temp.all_done()),
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts',
      to_jsonb(array(select coalesce((p_goods ->> g::text)::integer, 0) from generate_series(0, 46) g order by g))))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb) to authenticated;

-- Serwer ustawia zapas i oddziały zamku bez wyzwalaczy (stan zaufany).
create function pg_temp.server_goods(p_goods jsonb, p_squads jsonb default '[]') returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.castle(p_squads, p_goods) where player_id = '00000000-0000-0000-0000-0000000a8901';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;
create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a8901';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000a8901'), ('00000000-0000-0000-0000-0000000a8902');
-- konto sprzed 600 dni: zabudowa do Dworu VI i badania z czasu gry
update public.players set created_at = now() - interval '600 days' where id = '00000000-0000-0000-0000-0000000a8901';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a8902', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a8901", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a8901', 77, 8, pg_temp.castle('[]', '{}'))$$, 'gracz zakłada zamek epoki VI');
reset role;
-- towary na 1 sztukę każdego rodzaju: 110 żelaza, 23 prochu, koń i uprząż
select pg_temp.server_goods('{"19": 1, "21": 1, "23": 110, "35": 23}');
select pg_temp.age_castle(interval '1 second');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 49, 2]]', '{"23": 60, "35": 15}')
  where player_id = '00000000-0000-0000-0000-0000000a8901'$$, 'PT422', null, '2 Artylerie konne z 1 koniem odrzucone');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 47, 1], [2, 48, 1], [3, 49, 1], [4, 50, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a8901'$$, 'po jednej sztuce z towarów w zbrojowni przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000a8901'),
  '[[1, 47, 1], [2, 48, 1], [3, 49, 1], [4, 50, 1]]'::jsonb, 'oddziały zapisane');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 47, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a8902' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.unit_goods_cost(47)$$, '42501', null, 'gracz nie wywoła unit_goods_cost');
select throws_ok($$select private.siege_upkeep_rate(47)$$, '42501', null, 'gracz nie wywoła siege_upkeep_rate');
select throws_ok($$select private.check_plan('[]', 1)$$, '42501', null, 'gracz nie wywoła check_plan');
select throws_ok($$select private.plan_techs_problem('[]', '[]', 5, '[]')$$, '42501', null, 'gracz nie wywoła plan_techs_problem');
select throws_ok($$select private.tech_tree()$$, '42501', null, 'gracz nie wywoła tech_tree');
reset role;

select * from finish();
rollback;
