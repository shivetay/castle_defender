-- Testy piechoty epoki VI (#1087, ADR 0179, migracja `*_age_six_infantry.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer zna 51 rodzajów jednostek (od #1089 z artylerią), 47 towarów i 46 przepisów (od #643 z saletrą). Fizylier (44, Plac łuczniczy, A17), Woltyżer (45,
-- Kwatery, A29) i Grenadier (46, Dwór drużyny, A19) to epoka VI: w zamku epoki V dostają `unit_age`, bez technologii
-- `unit_locked`. A17 jest w epoce V po A15, a A19 i A29 w epoce VI po A17. Karabin robi Puszkarz od 26 z 4 żelaza i drewna,
-- granat Prochownia od 26 z żelaza i prochu, po 23 na godzinę na VI.1. Bez towarów zapis odpada (`unit_no_goods`), karabiny
-- zaraz po zapisie to `goods_too_fast`, a bez żelaza `goods_no_inputs`. Starszy klient z 42 towarami dalej zapisuje zamek.
-- Te same liczby liczy `tests/test_age_six_infantry.gd`. Właściciel zapisuje swój zamek, obcy gracz cudzego nie zmieni,
-- a gracz nie woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(66);

-- Epoki V i VI są zamknięte dla graczy (`private.open_ages`, #1084, ADR 0182), a ten test sprawdza ich treść: otwiera je
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 6';

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (od #624 Strzelec konny 52, od #1254 Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is((select array_agg(private.unit_class(u) order by u) from generate_series(44, 46) u), '{2, 0, 1}'::integer[],
  'Fizylier to strzelec, Woltyżer lekka, a Grenadier ciężka piechota');
select is((select array_agg(private.unit_carry(u) order by u) from generate_series(44, 46) u), '{5, 5, 5}'::integer[], 'udźwig 5');
select is((select array_agg(private.unit_upkeep(u) order by u) from generate_series(44, 46) u), '{2, 2, 2}'::integer[],
  'utrzymanie 2 żywności na godzinę');
select is((select array_agg(private.train_ms(u, 1) order by u) from generate_series(44, 46) u), '{100000, 100000, 100000}'::bigint[],
  'szkolenie 100 s na poziomie 1');
select is(private.unit_res_cost(44), '{0, 0, 24, 0}'::bigint[], 'Fizylier: 24 żywności');
select is(private.unit_res_cost(45), '{0, 0, 19, 0}'::bigint[], 'Woltyżer: 19 żywności');
select is(private.unit_res_cost(46), '{0, 0, 20, 0}'::bigint[], 'Grenadier: 20 żywności');
select is(private.unit_goods_cost(44), '{"34": 15, "35": 3, "44": 1}'::jsonb, 'Fizylier: karabin, 15 kul i 3 prochu');
select is(private.unit_goods_cost(45), '{"34": 10, "35": 2, "44": 1}'::jsonb, 'Woltyżer: karabin, 10 kul i 2 prochu');
select is(private.unit_goods_cost(46), '{"24": 1, "45": 3}'::jsonb, 'Grenadier: miecz i 3 granaty');
select is(private.unit_goods_cost_at(46, 5), '{"24": 1, "45": 3}'::jsonb, 'Grenadier w epoce VI: koszt z tabeli');
select is(private.unit_rules() -> 44, '[5, "A17", 20]'::jsonb, 'Fizylier: epoka VI, A17, Plac łuczniczy');
select is(private.unit_rules() -> 45, '[5, "A29", 18]'::jsonb, 'Woltyżer: epoka VI, A29, Kwatery');
select is(private.unit_rules() -> 46, '[5, "A19", 19]'::jsonb, 'Grenadier: epoka VI, A19, Dwór drużyny');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 44, 10], [2, 45, 10], [3, 46, 10]]}}', null), 700,
  'siła obrony: 22 za Fizyliera, 18 za Woltyżera i 30 za Grenadiera');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 44, 10], [2, 45, 10], [3, 46, 10]]}}',
  '{"orders": [[1, 6, 0, 0], [2, 6, 0, 0], [3, 6, 0, 0]]}'), 750, 'siła w garnizonie: 24, 19 i 32');

-- ---- technologie ----
select is(private.tech_tree() -> 'A17', '[4, ["A15"]]'::jsonb, 'A17 Bagnet: epoka V, wymaga A15');
select is(private.tech_tree() -> 'A19', '[5, ["A17"]]'::jsonb, 'A19 Kolumna szturmowa: epoka VI, wymaga A17');
select is(private.tech_tree() -> 'A29', '[5, ["A17"]]'::jsonb, 'A29 Strzelcy lekcy: epoka VI, wymaga A17');
select is(private.research_tech_cost('A17'), '{57020, 19005, 50685, 0}'::bigint[], 'A17: koszt Ataku epoki V');
select is(private.research_tech_cost('A19'), '{207360, 69120, 184320, 0}'::bigint[], 'A19: koszt Ataku epoki VI, bez złota');
select is(private.research_tech_cost('A29'), private.research_tech_cost('A19'), 'A29 kosztuje tyle co A19');
select is(private.research_need_ms('{}', '{A19}'), 52920000::numeric, 'A19 trwa 14 h 42 min');

-- p_codes i wszystkie ich wymagania z drzewka
create function pg_temp.done(p_codes text[]) returns jsonb language sql security definer set search_path = '' as $$
  with recursive need(code) as (
    select unnest(p_codes)
    union
    select r.v from need n, jsonb_array_elements_text(private.tech_tree() -> n.code -> 1) r(v))
  select jsonb_agg(code order by code collate "C") from need
$$;
-- wszystko, czego potrzebuje zamek epoki VI z Puszkarzem, Prochownią, Grotnikiem, Kopalnią rudy i piechotą
create function pg_temp.all_done() returns jsonb language sql as
  $$select pg_temp.done('{O1, G1, A7, G30, G6, G31, A12, G32, O14, G33, O19, G15, A55, G10, A44, A45, A19, A29}')$$;
grant execute on function pg_temp.done(text[]), pg_temp.all_done() to authenticated;
-- wiersz z Dworem na poziomie `p_manor` i technologiami `p_done`
create function pg_temp.study(p_manor integer, p_done jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2))),
    'research', jsonb_build_object('done', p_done))
$$;
select is(private.castle_research_problem(pg_temp.study(26, pg_temp.all_done())), null, 'A17, A19 i A29 w epoce VI przechodzą');
select is(private.castle_research_problem(pg_temp.study(25, pg_temp.all_done() - 'A19' - 'A29')), null, 'A17 w epoce V przechodzi');
select is(private.castle_research_problem(pg_temp.study(25, pg_temp.all_done() - 'A29')), 'research_age', 'A19 w epoce V odrzucona');
select is(private.castle_research_problem(pg_temp.study(25, pg_temp.all_done() - 'A19')), 'research_age', 'A29 w epoce V odrzucona');
select is(private.castle_research_problem(pg_temp.study(26, pg_temp.all_done() - 'A17')), 'research_locked', 'A19 i A29 bez A17 odrzucone');
select is(private.castle_research_problem(pg_temp.study(26, pg_temp.all_done() - 'A15')), 'research_locked', 'A17 bez A15 odrzucona');

-- ---- przepisy ----
select is(jsonb_array_length(private.goods_recipes()), 48, '48 przepisów (od #643 z saletrą, od #965 z pistoletem)');
select is(private.goods_recipes() -> 43, '[43, 26, 1, {"44": 1}]'::jsonb, 'Puszkarz od 26: 1 cykl po 1 karabinie');
select is(private.goods_recipes() -> 45, '[44, 26, 1, {"45": 1}]'::jsonb, 'Prochownia od 26: 1 cykl po 1 granacie');
select is(private.goods_recipe_inputs() -> 43, '{"23": 4}'::jsonb, 'karabin: 4 żelaza');
select is(private.goods_recipe_inputs() -> 45, '{"23": 1, "35": 1}'::jsonb, 'granat: żelazo i proch');
select is(private.goods_recipes() -> 40, '[43, 21, 1, {"41": 1}]'::jsonb, 'gwintówka bez zmian');
select is((select array[min(rate) filter (where good = 44), min(rate) filter (where good = 45), min(rate) filter (where good = 35), count(*)]
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 43, 26, 0, 0, 2, 2], [7, 44, 26, 4, 0, 2, 2]]}}')),
  '{115, 46, 46, 49}'::bigint[], 'VI.1 przy pełnym skupieniu (#981): 23 karabiny ×5 (od #965 z pistoletem), 23 granaty ×2 i 23 prochu ×2, plan 49 towarów (od #1091)');
select is((select array[min(rate) filter (where good = 44), min(rate) filter (where good = 45), min(rate) filter (where good = 35)]
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 43, 25, 0, 0, 2, 2], [7, 44, 25, 4, 0, 2, 2]]}}')),
  '{0, 0, 22}'::bigint[], 'V.5: bez karabinów i granatów, proch jak dotąd (jeden przepis)');
select is((private.consumption_max('{}', '{"grid": {"buildings": [[6, 43, 26, 0, 0, 2, 2]]}}'))[4], 0::bigint, 'karabin bez złota (ADR 0033)');
select is((select array_agg(b.need_all order by b.good) from private.goods_balance('{"grid": {"buildings": [[7, 44, 26, 0, 0, 2, 2]]}}',
      jsonb_build_object('grid', '{"buildings": [[7, 44, 26, 0, 0, 2, 2]]}'::jsonb, 'goods',
        jsonb_build_object('amounts', to_jsonb(array_fill(0, array[45]) || 5))), '[]', 3600000) b where b.good in (0, 23, 35)),
  '{0, 5, 5}'::bigint[], '5 granatów: zużyte 5 żelaza i 5 prochu');

-- ---- zbrojownia ----
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[46]))))), null::text, '46 towarów przechodzą');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[42]))))), null::text, 'starszy klient z 42 towarami przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[43]))))), 'bad_goods', '43 towary odrzucone');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[50]))))), 'bad_goods', '50 towarów odrzucone (od #965 gra zapisuje 48)');
select is(cardinality(private.goods_amounts(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(3, array[42])))))), 49, 'zapas starszego klienta: wszystkie 49 towarów (od #1091)');

-- ---- reguły armii w zapisie ----
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), jsonb_build_array(2, 18, p_manor, 10, 10, 2, 2),
      jsonb_build_array(3, 19, p_manor, 14, 10, 2, 2), jsonb_build_array(4, 20, p_manor, 18, 10, 2, 2))),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(26, pg_temp.all_done(), '[[1, 44, 1], [2, 45, 1], [3, 46, 1]]')), null::text,
  'piechota epoki VI w epoce VI przechodzi');
select is(private.castle_army_problem(pg_temp.army(26, pg_temp.all_done() - 'A19' - 'A29' - 'A17', '[[1, 44, 1]]')), 'unit_locked',
  'Fizylier bez A17 odrzucony');
select is(private.castle_army_problem(pg_temp.army(26, pg_temp.all_done() - 'A29', '[[1, 45, 1]]')), 'unit_locked', 'Woltyżer bez A29 odrzucony');
select is(private.castle_army_problem(pg_temp.army(26, pg_temp.all_done() - 'A19', '[[1, 46, 1]]')), 'unit_locked', 'Grenadier bez A19 odrzucony');
select is(private.castle_army_problem(pg_temp.army(25, pg_temp.all_done(), '[[1, 44, 1]]')), 'unit_age', 'Fizylier w epoce V odrzucony');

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

-- Zamek epoki VI: Dwór, Puszkarz, Prochownia i budynki piechoty na VI.1, badania do A19 i A29, oddziały `p_squads`
-- i zapas `p_count` towarów z {towar: ilość}.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb, p_count integer default 46) returns jsonb language sql as $$
  select jsonb_build_object('grid',
      '{"buildings": [[1, 5, 26, 30, 30, 2, 2], [2, 43, 26, 10, 10, 2, 2], [3, 44, 26, 14, 10, 2, 2], [4, 18, 26, 18, 10, 2, 2],
        [5, 19, 26, 22, 10, 2, 2], [6, 20, 26, 26, 10, 2, 2]]}'::jsonb,
    'research', jsonb_build_object('done', pg_temp.all_done()),
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts',
      to_jsonb(array(select coalesce((p_goods ->> g::text)::integer, 0) from generate_series(0, p_count - 1) g order by g))))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb, integer) to authenticated;

-- Serwer ustawia zapas i oddziały zamku bez wyzwalaczy (stan zaufany).
create function pg_temp.server_goods(p_goods jsonb, p_squads jsonb default '[]') returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.castle(p_squads, p_goods) where player_id = '00000000-0000-0000-0000-0000000a8701';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;
create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a8701';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000a8701'), ('00000000-0000-0000-0000-0000000a8702');
-- konto sprzed 600 dni: zabudowa do Dworu VI i badania z czasu gry
update public.players set created_at = now() - interval '600 days' where id = '00000000-0000-0000-0000-0000000a8701';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a8702', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a8701", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a8701', 77, 8, pg_temp.castle('[]', '{}'))$$, 'gracz zakłada zamek epoki VI');
reset role;
-- towary na 1 Fizyliera, 1 Woltyżera i 1 Grenadiera
select pg_temp.server_goods('{"24": 1, "34": 25, "35": 5, "44": 2, "45": 3}');
select pg_temp.age_castle(interval '1 second');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 46, 2]]', '{"34": 25, "35": 5, "44": 2}')
  where player_id = '00000000-0000-0000-0000-0000000a8701'$$, 'PT422', null, '2 Grenadierów z 1 mieczem i 3 granatami odrzuconych');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 44, 1], [2, 45, 1], [3, 46, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a8701'$$, 'po jednej jednostce z towarów w zbrojowni przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000a8701'),
  '[[1, 44, 1], [2, 45, 1], [3, 46, 1]]'::jsonb, 'oddziały zapisane');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 46, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a8702' returning player_id$$, 'cudzy zamek: 0 wierszy');
reset role;
-- karabiny i granaty z wytwórców: zaraz po zapisie za szybko, po godzinie bez żelaza
select pg_temp.server_goods('{}');
select pg_temp.age_castle(interval '1 second');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[]', '{"44": 20}') where player_id = '00000000-0000-0000-0000-0000000a8701'$$,
  'PT422', 'goods_too_fast', '20 karabinów zaraz po zapisie odrzuconych');
select throws_ok($$update public.castles set data = pg_temp.castle('[]', '{"45": 20}') where player_id = '00000000-0000-0000-0000-0000000a8701'$$,
  'PT422', 'goods_too_fast', '20 granatów zaraz po zapisie odrzuconych');
reset role;
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[]', '{"44": 8}') where player_id = '00000000-0000-0000-0000-0000000a8701'$$,
  'PT422', 'goods_no_inputs', '8 karabinów po godzinie bez żelaza odrzuconych');
select throws_ok($$update public.castles set data = pg_temp.castle('[]', '{"45": 8}') where player_id = '00000000-0000-0000-0000-0000000a8701'$$,
  'PT422', 'goods_no_inputs', '8 granatów po godzinie bez żelaza odrzuconych');
reset role;
-- z żelazem i prochem w zbrojowni granaty przechodzą
select pg_temp.server_goods('{"23": 8, "35": 8}');
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle('[]', '{"45": 8}') where player_id = '00000000-0000-0000-0000-0000000a8701'$$,
  '8 granatów z 8 żelaza i 8 prochu po godzinie przechodzi');
-- starsza gra bez karabinów i granatów zapisuje 42 towary
select lives_ok($$update public.castles set data = pg_temp.castle('[]', '{}', 42) where player_id = '00000000-0000-0000-0000-0000000a8701'$$,
  'starszy klient z 42 towarami zapisuje zamek');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.unit_goods_cost(44)$$, '42501', null, 'gracz nie wywoła unit_goods_cost');
select throws_ok($$select private.goods_recipes()$$, '42501', null, 'gracz nie wywoła goods_recipes');
select throws_ok($$select private.castle_goods_problem('{}')$$, '42501', null, 'gracz nie wywoła castle_goods_problem');
select throws_ok($$select private.tech_tree()$$, '42501', null, 'gracz nie wywoła tech_tree');
reset role;

select * from finish();
rollback;
