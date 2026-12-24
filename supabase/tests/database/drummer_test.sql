-- Testy Dobosza i bębna (#1091, ADR 0230, migracja `*_drummer.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer zna 65 rodzajów jednostek (od #1090), 49 towarów i A59 Bębny wojskowe (epoka VI, wymaga U8). Dobosz (62) to jednostka
-- specjalna (4) epoki VI ze Sztabu (68, #1086) po A59: 15 żywności i bęben (48), udźwig 5, utrzymanie 2, siła obrony 0, w oddziale
-- sam. Bęben robi Rymarz (13) od poziomu 26 z 2 skór i 2 drewna. W armii ataku Dobosz stoi zaraz za swoim oddziałem, najwyżej
-- 2 na falę, poza limitem oddziałów; inaczej `bad_army`. Atak z nim i wersją symulacji poniżej 3000 to `unsupported_version`.
-- Te same liczby liczy `tests/test_drummer.gd`. Właściciel zapisuje swój zamek, obcy gracz cudzego nie zmieni, a gracz nie
-- woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(72);

-- Epoki V i VI są zamknięte dla graczy (`private.open_ages`, #1084, ADR 0182), a ten test sprawdza ich treść: otwiera je
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 6';

-- ---- drzewko i koszt badań ----
select is(private.tech_tree() -> 'A59', '[5, ["U8"]]'::jsonb, 'A59 Bębny wojskowe: epoka VI, wymaga U8');
select is(private.tech_tree() -> 'A28', '[5, ["A26"]]'::jsonb, 'A28 z poprzedniej wersji drzewka zostaje');
select is(private.research_tech_cost('A59'), '{176255, 58750, 156670, 0}'::bigint[], 'koszt A59, bez złota');
select is(private.research_need_ms('{}', '{A59}'), 43200000::numeric, 'A59 trwa 12 h');

-- p_codes i wszystkie ich wymagania z drzewka
create function pg_temp.done(p_codes text[]) returns jsonb language sql security definer set search_path = '' as $$
  with recursive need(code) as (
    select unnest(p_codes)
    union
    select r.v from need n, jsonb_array_elements_text(private.tech_tree() -> n.code -> 1) r(v))
  select jsonb_agg(code order by code collate "C") from need
$$;
-- wszystko, czego potrzebuje zamek epoki VI z Doboszem
create function pg_temp.all_done() returns jsonb language sql as
  $$select pg_temp.done('{O1, G1, A7, G30, G6, G31, A12, G32, O14, G33, O19, G15, A59}')$$;
grant execute on function pg_temp.done(text[]), pg_temp.all_done() to authenticated;
create function pg_temp.study(p_manor integer, p_done jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2))),
    'research', jsonb_build_object('done', p_done))
$$;
select is(private.castle_research_problem(pg_temp.study(26, pg_temp.all_done())), null, 'A59 w epoce VI z U8 przechodzi');
select is(private.castle_research_problem(pg_temp.study(25, pg_temp.all_done())), 'research_age', 'A59 w epoce V odrzucona');
select is(private.castle_research_problem(pg_temp.study(26, pg_temp.all_done() - 'U8')), 'research_locked', 'A59 bez U8 odrzucona');

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(private.unit_class(62), 4, 'klasa specjalna');
select is(private.unit_carry(62), 5, 'udźwig 5');
select is(private.unit_upkeep(62), 2, 'utrzymanie 2 żywności na godzinę');
select is(private.train_ms(62, 1), 100000::bigint, 'szkolenie 100 s na poziomie 1');
select is(private.unit_res_cost(62), '{0, 0, 15, 0}'::bigint[], '15 żywności');
select is(private.unit_goods_cost(62), '{"48": 1}'::jsonb, '1 bęben');
select is(private.unit_rules() -> 62, '[5, "A59", 68]'::jsonb, 'epoka VI, A59, Sztab (#1086)');
select is(private.unit_rules() -> 61, '[5, "A28", 17]'::jsonb, 'Kirasjer dalej ze Stajni');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 62, 1], [2, 60, 10]]}}', null), 290,
  'siła obrony: Dobosz nie broni, Ułan bez zmian');

-- ---- towar i przepis ----
select is(jsonb_array_length(private.goods_recipes()), 48, '48 przepisów z bębnem na końcu');
select is(private.goods_recipes() -> 47, '[13, 26, 2, {"48": 1}]'::jsonb, 'Rymarz od 26: 2 cykle po 1 bębnie');
select is(private.goods_recipe_inputs() -> 47, '{"1": 2}'::jsonb, 'bęben: 2 skóry');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[49]))))), null::text, '49 towarów przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[48]))))), null::text, '48 towarów starszego klienta przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[50]))))), 'bad_goods', '50 towarów odrzucone');

select is((private.consumption_max('{}', '{"grid": {"buildings": [[1, 13, 26, 0, 0, 2, 2]]}}'))[1],
  2 * 47 * private.focus_lines(13, 26)::bigint, 'Rymarz VI.1: do 47 bębnów po 2 drewna na godzinę i linię skupienia');

-- ---- reguły armii w zapisie ----
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), jsonb_build_array(2, 18, p_manor, 10, 10, 2, 2))),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(26, pg_temp.all_done(), '[[1, 62, 1], [2, 62, 1], [3, 62, 0]]')), null::text,
  'Dobosze w osobnych oddziałach przechodzą');
select is(private.castle_army_problem(pg_temp.army(26, pg_temp.all_done(), '[[1, 62, 2]]')), 'bad_army', '2 Doboszów w oddziale odrzuconych');
select is(private.castle_army_problem(pg_temp.army(26, pg_temp.all_done() - 'A59', '[[1, 62, 1]]')), 'unit_locked', 'Dobosz bez A59 odrzucony');
select is(private.castle_army_problem(pg_temp.army(25, pg_temp.all_done(), '[[1, 62, 1]]')), 'unit_age', 'Dobosz w epoce V odrzucony');

-- ---- fale armii ----
insert into auth.users (id) values ('00000000-0000-0000-0000-0000001091a1'), ('00000000-0000-0000-0000-0000001091a2'), ('00000000-0000-0000-0000-0000001091a3');
-- A: epoka VI, 32 oddziały po 3 toporniki i 8 Doboszów; B: bez Dobosza. Zapis serwera, bez wyzwalaczy.
select set_config('session_replication_role', 'replica', true);
update public.players set age = 5, created_at = now() - interval '900 days' where id in ('00000000-0000-0000-0000-0000001091a1', '00000000-0000-0000-0000-0000001091a2');
insert into public.castles (player_id, map_seed, save_version, data)
select x.id, x.seed, 8, jsonb_build_object(
    'grid', '{"buildings": [[1, 5, 26, 30, 30, 2, 2], [2, 18, 26, 36, 30, 2, 2], [3, 16, 26, 40, 30, 2, 2]]}'::jsonb,
    'research', jsonb_build_object('done', pg_temp.all_done()),
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads',
      (select jsonb_agg(jsonb_build_array(i, case when i <= 32 then 0 else 62 end, case when i <= 32 then 3 else 1 end) order by i)
       from generate_series(1, x.squads) i)))
from (values ('00000000-0000-0000-0000-0000001091a1'::uuid, 10911, 40), ('00000000-0000-0000-0000-0000001091a2'::uuid, 10912, 32)) as x(id, seed, squads);
select set_config('session_replication_role', 'origin', true);

-- armia z napisu: `t` topornik, `r` taran, `d` Dobosz, `D` 2 Doboszów w oddziale
create function pg_temp.squads(p text) returns jsonb language sql as $$
  select jsonb_agg(case c when 't' then '[0, 1]' when 'r' then '[11, 1]' when 'd' then '[62, 1]' else '[62, 2]' end::jsonb order by i)
  from regexp_split_to_table(p, '') with ordinality as s(c, i)
$$;
-- start na bota 0: 'ok' albo komunikat błędu (poprzednie ataki odsunięte w czasie)
create function pg_temp.start(p_who uuid, p_army text, p_front int, p_sizes smallint[]) returns text language plpgsql as $$
begin
  update public.attacks set started_at = started_at - interval '11 minutes' where attacker_id = p_who;
  perform * from public.begin_attack(p_who, null, 0::smallint, pg_temp.squads(p_army), 1091, p_front::smallint, null, p_sizes);
  return 'ok';
exception when others then
  return sqlerrm;
end;
$$;
grant execute on function pg_temp.squads(text), pg_temp.start(uuid, text, int, smallint[]) to service_role;
set local role service_role;
select is(pg_temp.start('00000000-0000-0000-0000-0000001091a1', 'tdt', null, null), 'ok', 'Dobosz za swoim oddziałem przechodzi');
select is(pg_temp.start('00000000-0000-0000-0000-0000001091a1', 'tdtdtttttt', null, null), 'ok', '8 oddziałów i 2 Doboszów w fali');
select is(pg_temp.start('00000000-0000-0000-0000-0000001091a1', 'tdtdttttttttttttttt', 10, null), 'bad_army', 'więcej niż 8 oddziałów w 2. fali');
select is(pg_temp.start('00000000-0000-0000-0000-0000001091a1', 'tdtdtttttttdtdtttttt', 10, null), 'ok', 'dwie pełne fale z Doboszami');
select is(pg_temp.start('00000000-0000-0000-0000-0000001091a1', repeat('tdtdtttttt', 4), 10, '{10,10,10,10}'), 'ok', '4 pełne fale z 8 Doboszami');
select is((select a.attacker_front from public.attacks a where a.attacker_id = '00000000-0000-0000-0000-0000001091a1' order by a.started_at desc limit 1),
  10::smallint, '1. fala z 10 wpisami zapisana');
select is(pg_temp.start('00000000-0000-0000-0000-0000001091a1', 'ttttttttt', null, null), 'bad_army', '9 oddziałów bez Dobosza');
select is(pg_temp.start('00000000-0000-0000-0000-0000001091a1', 'ttttttttt', 9, null), 'bad_army', '9 oddziałów w 1. fali');
select is(pg_temp.start('00000000-0000-0000-0000-0000001091a1', 'tttttttttd', null, null), 'bad_army', '9 oddziałów i Dobosz');
select is(pg_temp.start('00000000-0000-0000-0000-0000001091a1', 'tdtdtd', null, null), 'bad_army', '3 Doboszów w fali');
select is(pg_temp.start('00000000-0000-0000-0000-0000001091a1', 'dt', null, null), 'bad_army', 'Dobosz przed oddziałem');
select is(pg_temp.start('00000000-0000-0000-0000-0000001091a1', 'd', null, null), 'bad_army', 'sam Dobosz');
select is(pg_temp.start('00000000-0000-0000-0000-0000001091a1', 'tdd', null, null), 'bad_army', '2 Doboszów przy jednym oddziale');
select is(pg_temp.start('00000000-0000-0000-0000-0000001091a1', 'tD', null, null), 'bad_army', '2 Doboszów w jednym wpisie');
select is(pg_temp.start('00000000-0000-0000-0000-0000001091a1', 'trd', null, null), 'bad_army', 'Dobosz przy taranie');
select is(pg_temp.start('00000000-0000-0000-0000-0000001091a1', 'td', 1, null), 'bad_army', 'Dobosz pierwszy w 2. fali');
select is(pg_temp.start('00000000-0000-0000-0000-0000001091a1', 'tttdt', 1, '{1,2,2}'), 'bad_army', 'Dobosz pierwszy w 3. fali');
select is(pg_temp.start('00000000-0000-0000-0000-0000001091a2', 'td', null, null), 'army_not_owned', 'Dobosz, którego nie ma w zamku');
reset role;
-- 8 oddziałów po 1 toporniku w limicie i wszyscy Dobosze po 5 (#1343); 9. oddział już się nie liczy
create function pg_temp.cap(p_army jsonb) returns bigint language sql as $$
  select private.attack_field_capacity(jsonb_populate_record(null::public.attacks,
      jsonb_build_object('attacker_army', p_army, 'attacker_squad_limit', 8)),
    (select jsonb_agg(x -> 1) from jsonb_array_elements(p_army) x))
$$;
select is(pg_temp.cap(pg_temp.squads('tdtdtttttt')), 8 * private.unit_carry(0) + 10::bigint, 'łup pełnej fali: 8 oddziałów i 2 Doboszów');
select is(pg_temp.cap(pg_temp.squads('tdtdttttttttdt')), 8 * private.unit_carry(0) + 15::bigint, 'rezerwy ponad limit nie dokładają łupu, Dobosz z rezerwy tak');

-- ---- atak: wersja symulacji ----
select throws_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000001091a2', 0, 1, 1, 'abandoned', '[[0, 5], [62, 1]]', 2999)$$,
  'P0001', 'unsupported_version', 'Dobosz ze starszą wersją symulacji: unsupported_version');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000001091a2', 0, 1, 1, 'abandoned', '[[0, 5], [62, 1]]', 3000)$$,
  'Dobosz z wersją 3000 przechodzi');
select throws_ok(
  $$update public.attacks set sim_version = null where attacker_id = '00000000-0000-0000-0000-0000001091a2' and sim_version = 3000$$,
  'P0001', 'unsupported_version', 'zatwierdzenie planu bez wersji symulacji: unsupported_version');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000001091a2', 0, 1, 1, 'abandoned', '[[0, 5]]', 2900)$$,
  'armia bez Dobosza ze starszą wersją przechodzi');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version, orders)
    values ('00000000-0000-0000-0000-0000001091a2', 0, 1, 1, 'abandoned', '[[0, 5], [62, 1]]', 3000, '[{"squad": 1, "manoeuvre": 0, "target": [-1, -1], "waypoints": [], "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]')$$,
  'plan z rozkazem oddziału przechodzi');
select throws_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version, orders)
    values ('00000000-0000-0000-0000-0000001091a2', 0, 1, 1, 'abandoned', '[[0, 5], [62, 1]]', 3000, '[{"squad": 2, "manoeuvre": 0, "target": [-1, -1], "waypoints": [], "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]')$$,
  'P0001', 'bad_plan', 'rozkaz dla Dobosza odrzucony');

select lives_ok(
  $$with a as (insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army)
      values ('00000000-0000-0000-0000-0000001091a2', 0, 1, 2, 'abandoned', '[[0, 5], [62, 1]]') returning id) select id from a$$,
  'porzucony atak z Doboszem bez wersji');
select lives_ok($$update public.attacks set orders = '[]' where attacker_id = '00000000-0000-0000-0000-0000001091a2' and battle_seed = 2$$,
  'czyszczenie starych ataków zeruje plan mimo braku wersji');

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

-- Zamek epoki VI: Dwór, Sztab i Rymarz VI.1, badania do A59, oddziały `p_squads` i zapas 49 towarów z {towar: ilość}.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 26, 30, 30, 2, 2], [2, 68, 26, 10, 10, 2, 2], [3, 13, 26, 14, 10, 2, 2]]}'::jsonb,
    'research', jsonb_build_object('done', pg_temp.all_done()),
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts',
      to_jsonb(array(select coalesce((p_goods ->> g::text)::integer, 0) from generate_series(0, 48) g order by g))))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb) to authenticated;
-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (stan zaufany), a zapis cofa w czasie o `p_ago`.
create function pg_temp.server_goods(p_goods jsonb, p_ago interval) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.castle('[]', p_goods), updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000001091a3';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

-- konto sprzed 900 dni: zabudowa do Dworu VI i badania z czasu gry
update public.players set created_at = now() - interval '900 days' where id = '00000000-0000-0000-0000-0000001091a3';
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001091a3", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000001091a3', 77, 8, pg_temp.castle('[]', '{}'))$$, 'gracz zakłada zamek epoki VI ze Sztabem, Rymarzem i A59');
reset role;
select pg_temp.server_goods('{"1": 10}', interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[]', '{"1": 10, "48": 3}') where player_id = '00000000-0000-0000-0000-0000001091a3'$$,
  'PT422', 'goods_no_inputs', '3 bębny bez zużytej skóry odrzucone');
select lives_ok($$update public.castles set data = pg_temp.castle('[]', '{"1": 4, "48": 3}') where player_id = '00000000-0000-0000-0000-0000001091a3'$$,
  '3 bębny z 6 skór po godzinie przechodzą');
reset role;
select pg_temp.server_goods('{"1": 900}', interval '0');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[]', '{"1": 500, "48": 200}') where player_id = '00000000-0000-0000-0000-0000001091a3'$$,
  'PT422', 'goods_too_fast', '200 bębnów zaraz po zapisie odrzuconych');
reset role;
select pg_temp.server_goods('{"48": 1}', interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 62, 1], [2, 62, 1]]', '{}') where player_id = '00000000-0000-0000-0000-0000001091a3'$$,
  'PT422', 'goods_no_inputs', '2 Doboszów z 1 bębnem odrzuconych');
reset role;
-- ten sam zamek z Kwaterami zamiast Sztabu (#1086): bęben jest, ale nie ma kto szkolić
create function pg_temp.barracks_castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_set(pg_temp.castle(p_squads, p_goods), '{grid, buildings, 1}', '[2, 18, 26, 10, 10, 2, 2]')
$$;
grant execute on function pg_temp.barracks_castle(jsonb, jsonb) to authenticated;
set local session_replication_role = replica;
update public.castles set data = pg_temp.barracks_castle('[]', '{"48": 1}') where player_id = '00000000-0000-0000-0000-0000001091a3';
set local session_replication_role = origin;
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.barracks_castle('[[1, 62, 1]]', '{}') where player_id = '00000000-0000-0000-0000-0000001091a3'$$,
  'PT422', 'unit_no_building', 'Dobosz z samymi Kwaterami odrzucony');
reset role;
select pg_temp.server_goods('{"48": 1}', interval '1 hour');
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 62, 1]]', '{}') where player_id = '00000000-0000-0000-0000-0000001091a3'$$,
  'Dobosz z bębnem w zbrojowni przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000001091a3'), '[[1, 62, 1]]'::jsonb, 'oddział zapisany');
select is_empty($$update public.castles set data = pg_temp.castle('[]', '{}') where player_id = '00000000-0000-0000-0000-0000001091a1' returning player_id$$,
  'cudzy zamek: 0 wierszy');
select throws_ok($$select private.army_waves_ok('[]', '{1}', 8)$$, '42501', null, 'gracz nie wywoła army_waves_ok');
select throws_ok($$select private.attacks_check_drummer()$$, '42501', null, 'gracz nie wywoła funkcji wyzwalacza');
select throws_ok($$select private.attacks_check_helper_orders()$$, '42501', null, 'gracz nie wywoła wyzwalacza rozkazów');
select throws_ok($$select private.goods_recipes()$$, '42501', null, 'gracz nie wywoła goods_recipes');
select throws_ok($$select * from public.begin_attack('00000000-0000-0000-0000-0000001091a3', null, 0::smallint, '[[62, 1]]', 1)$$, '42501', null,
  'gracz nie zaczyna ataku z pominięciem Edge Function');
reset role;
set local role anon;
select throws_ok($$select private.army_waves_ok('[]', '{1}', 8)$$, '42501', null, 'anon nie wywoła army_waves_ok');
select throws_ok($$select private.attacks_check_drummer()$$, '42501', null, 'anon nie wywoła funkcji wyzwalacza');
reset role;

select * from finish();
rollback;
