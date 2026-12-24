-- Testy Strzelca wyborowego (#964, ADR 0136, migracja `*_sharpshooter.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer zna 44 rodzaje jednostek, 44 towary i 106 technologii; Strzelec wyborowy (42) to jednostka
-- specjalna (klasa 4) epoki V z Puszkarza (43) po A58 Gwintówka (epoka V, wymaga A15). Koszt 20 żywności, gwintówka
-- (41), 10 kul (34) i 2 prochu (35), udźwig 5, utrzymanie 1, szkolenie 80 s, siła obrony 27 (w garnizonie 27).
-- Gwintówkę robi Puszkarz od poziomu 21 (V.1) z 4 żelaza i drewna, 18 na godzinę na V.1. Bez towarów zapis odpada
-- (`unit_no_goods`; z kulami i prochem, ale bez gwintówki odpada już w bilansie towarów jako `goods_no_inputs`, bo brakującą
-- gwintówkę musiałby zrobić Puszkarz bez żelaza), zamek epoki IV dostaje `unit_age`, a bez A58
-- `unit_locked`; A58 w epoce IV i bez A15 też odpada. Gwintówki w zapisie zaraz po poprzednim odpadają jako
-- `goods_too_fast`, a bez żelaza jako `goods_no_inputs`.
-- Te same liczby liczy `tests/test_sharpshooter.gd`. Właściciel zapisuje swój zamek, obcy gracz cudzego nie zmieni,
-- a gracz nie woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(51);

-- Epoka V jest zamknięta dla graczy (`private.open_ages`, #1084, ADR 0182), a ten test sprawdza jej treść: otwiera ją
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 5';

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (Strzelec wyborowy 42, od #470 Cyrulik 43, od #1087 piechota epoki VI 44–46, od #624 Strzelec konny 52, od #1254 Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(private.unit_carry(42), 5, 'Strzelec wyborowy: udźwig 5 jak Muszkieter');
select is(private.unit_upkeep(42), 2, 'Strzelec wyborowy: utrzymanie 2 żywności na godzinę');
select is(private.unit_class(42), 4, 'Strzelec wyborowy to klasa specjalna');
select is(private.unit_res_cost(42), '{0, 0, 20, 0}'::bigint[], 'Strzelec wyborowy: 20 żywności');
select is(private.unit_goods_cost(42), '{"34": 10, "35": 2, "41": 1}'::jsonb, 'Strzelec wyborowy: gwintówka, 10 kul i 2 prochu');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_goods_cost(41), '{"34": 15, "35": 3, "40": 1}'::jsonb, 'Muszkieter bez zmian: muszkiet, kule i proch');
select is(private.unit_goods_cost_at(42, 4), '{"34": 10, "35": 2, "41": 1}'::jsonb,
  'Strzelec wyborowy w epoce V: koszt z tabeli (bez AGE_GOODS_COST)');
select is(private.unit_rules() -> 42, '[4, "A58", 43]'::jsonb, 'Strzelec wyborowy: epoka V, A58, Puszkarz');
select is(private.unit_rules() -> 41, '[4, "A15", 20]'::jsonb, 'Muszkieter bez zmian');
select is(private.train_ms(42, 1), 80000::bigint, 'Strzelec wyborowy: 80 s na poziomie 1');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 42, 10]]}}', null), 270,
  'Strzelec wyborowy w obronie: 27 na jednostkę');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 42, 10]]}}', '{"orders": [[1, 6, 0, 0]]}'), 270,
  'Strzelec wyborowy w garnizonie: 27 na jednostkę');

-- ---- technologia A58 ----
select is(private.tech_tree() -> 'A58', '[4, ["A15"]]'::jsonb, 'A58 Gwintówka: epoka V, wymaga A15');
select is(private.tech_tree() -> 'A15', '[4, ["A13"]]'::jsonb, 'A15 bez zmian');
select is(private.research_tech_cost('A58'), '{57020, 19005, 50685, 0}'::bigint[], 'A58: koszt Ataku z drzewka');
select is(private.research_need_ms('{}', '{A58}'), 48600000::numeric, 'A58 trwa 13 h 30 min');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 20, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "A13", "A15", "A58", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'),
  'research_age', 'A58 w epoce IV odrzucona');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "A13", "A58", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'),
  'research_locked', 'A58 bez A15 odrzucona');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "A13", "A15", "A58", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'),
  null, 'A58 w epoce V z A15 przechodzi');

-- ---- przepis: gwintówka z Puszkarza od poziomu 21 ----
select is(jsonb_array_length(private.goods_recipes()), 48, '48 przepisów (od #643 z saletrą, od #965 z pistoletem)');
select is(private.goods_recipes() -> 40, '[43, 21, 1, {"41": 1}]'::jsonb, 'Puszkarz od 21: 1 cykl po 1 gwintówce');
select is(private.goods_recipe_inputs() -> 40, '{"23": 4}'::jsonb, 'gwintówka: 4 żelaza');
select is(private.goods_recipes() -> 39, '[43, 21, 1, {"40": 1}]'::jsonb, 'muszkiet bez zmian');
select is((select array[min(rate) filter (where good = 41), count(*)]
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 43, 21, 0, 0, 2, 2]]}}')),
  '{72, 49}'::bigint[], 'Puszkarz V.1: 18 gwintówek na godzinę, ×4 przy pełnym skupieniu (#981, od #965 z pistoletem), plan wszystkich 49 towarów (od #1091)');
select is((select min(rate) filter (where good = 41)
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 43, 25, 0, 0, 2, 2]]}}')),
  88::bigint, 'Puszkarz V.5: 22 gwintówki na godzinę, ×4 przy pełnym skupieniu (#981, od #965 z pistoletem)');
select is((select min(rate) filter (where good = 41)
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 43, 20, 0, 0, 2, 2]]}}')),
  0::bigint, 'Puszkarz IV.5: bez gwintówek');
select is(private.consumption_max('{}', '{"grid": {"buildings": [[6, 43, 21, 0, 0, 2, 2]]}}'), '{72, 0, 0, 0}'::bigint[],
  'Puszkarz V.1: 1 drewno × 18 × 4 przepisy przy pełnym skupieniu (#981, od #965 z pistoletem), bez złota (ADR 0033)');
select is((select b.need_all from private.goods_balance('{"grid": {"buildings": [[6, 43, 21, 0, 0, 2, 2]]}}',
      jsonb_build_object('grid', '{"buildings": [[6, 43, 21, 0, 0, 2, 2]]}'::jsonb, 'goods',
        jsonb_build_object('amounts', to_jsonb(array_fill(0, array[41]) || 5))), '[]', 3600000) b where b.good = 23),
  20::bigint, '5 gwintówek: zużyte 20 żelaza');

-- ---- zbrojownia ----
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[42]))))), null::text, 'starszy klient z 42 towarami przechodzi (od #470)');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[41]))))), null::text, 'starszy klient z 41 towarami przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[43]))))), 'bad_goods', '43 towary odrzucone');
select is(cardinality(private.goods_amounts(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(3, array[41])))))), 49, 'zapas starszego klienta: wszystkie 49 towarów (od #1091)');

-- ---- reguły armii w zapisie ----
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), jsonb_build_array(2, 43, least(p_manor, 21), 10, 10, 2, 2))),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(21, '["O1", "G1", "A7", "G6", "A12", "O14", "A13", "A15", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]', '[[1, 42, 1]]')),
  'unit_locked', 'Strzelec wyborowy bez A58 odrzucony');
select is(private.castle_army_problem(pg_temp.army(21, '["O1", "G1", "A7", "G6", "A12", "O14", "A13", "A15", "A58", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]', '[[1, 42, 1]]')),
  null::text, 'Strzelec wyborowy z A58 w epoce V przechodzi');
select is(private.castle_army_problem(pg_temp.army(20, '["O1", "G1", "A58"]', '[[1, 42, 1]]')),
  'unit_age', 'Strzelec wyborowy w epoce IV odrzucony');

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

-- Zamek epoki V: Dwór V.5, Puszkarz V.1, badania do A58 (z A55 dla Puszkarza), oddziały `p_squads` i zapas 42 towarów
-- z {towar: ilość}.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid',
      '{"buildings": [[1, 5, 25, 30, 30, 2, 2], [2, 43, 21, 10, 10, 2, 2]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A40", "A41", "A44", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "A55", "O11", "O13", "O14", "A13", "A15", "A58", "G30", "G31", "G32", "G12", "G33"]}'::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts',
      to_jsonb(array(select coalesce((p_goods ->> g::text)::integer, 0) from generate_series(0, 41) g order by g))))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb) to authenticated;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (stan zaufany).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.castle('[]', p_goods) where player_id = '00000000-0000-0000-0000-0000000a9641';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a9641';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a9641'),
  ('00000000-0000-0000-0000-0000000a9642');
-- konto sprzed 400 dni: zabudowa do Dworu V i badania z czasu gry
update public.players set created_at = now() - interval '400 days' where id = '00000000-0000-0000-0000-0000000a9641';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a9642', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a9641", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a9641', 77, 8, pg_temp.castle('[]', '{}'))$$,
  'gracz zakłada zamek epoki V z Puszkarzem i A58');
reset role;
-- w zbrojowni 20 kul i 4 prochu, ale bez gwintówek: brakującą gwintówkę serwer liczy jako robotę Puszkarza, a bez żelaza
-- jej nie zrobi, więc zapis odpada w bilansie towarów (`goods_no_inputs`), zanim dojdzie do kosztu jednostki
select pg_temp.server_goods('{"34": 20, "35": 4}');
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 42, 1]]', '{"34": 10, "35": 2}')
  where player_id = '00000000-0000-0000-0000-0000000a9641'$$, 'PT422', 'goods_no_inputs',
  'Strzelec wyborowy z kulami i prochem, ale bez gwintówki odrzucony');
reset role;
-- w zbrojowni 2 gwintówki, 10 kul i 4 prochu; kul nie przybędzie (bez Grotnika), a Puszkarz bez żelaza nie zrobi gwintówek
select pg_temp.server_goods('{"34": 10, "35": 4, "41": 2}');
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 42, 2]]', '{"34": 0, "35": 0, "41": 0}')
  where player_id = '00000000-0000-0000-0000-0000000a9641'$$, 'PT422', 'unit_no_goods',
  '2 Strzelców wyborowych z 10 kulami odrzuconych');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 42, 1]]', '{"35": 2, "41": 1}')
  where player_id = '00000000-0000-0000-0000-0000000a9641'$$,
  '1 Strzelec wyborowy z gwintówką, kulami i prochem w zbrojowni przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000a9641'),
  '[[1, 42, 1]]'::jsonb, 'oddział zapisany');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 42, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a9642' returning player_id$$, 'cudzy zamek: 0 wierszy');
-- gwintówki z Puszkarza w zapisie: zaraz po poprzednim za szybko, po godzinie bez żelaza (gwintówka to 4 żelaza)
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 42, 1]]', '{"35": 2, "41": 9}')
  where player_id = '00000000-0000-0000-0000-0000000a9641'$$, 'PT422', 'goods_too_fast',
  '8 gwintówek zaraz po zapisie odrzuconych (Puszkarz V.1 robi 18 na godzinę)');
reset role;
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 42, 1]]', '{"35": 2, "41": 9}')
  where player_id = '00000000-0000-0000-0000-0000000a9641'$$, 'PT422', 'goods_no_inputs',
  '8 gwintówek po godzinie bez żelaza odrzuconych');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.unit_goods_cost(42)$$, '42501', null, 'gracz nie wywoła unit_goods_cost');
select throws_ok($$select private.goods_recipes()$$, '42501', null, 'gracz nie wywoła goods_recipes');
select throws_ok($$select private.castle_goods_problem('{}')$$, '42501', null, 'gracz nie wywoła castle_goods_problem');
select throws_ok($$select private.tech_tree()$$, '42501', null, 'gracz nie wywoła tech_tree');
select throws_ok($$select private.research_tech()$$, '42501', null, 'gracz nie wywoła research_tech');
reset role;

select * from finish();
rollback;
