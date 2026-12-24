-- Testy Muszkietera (#963, ADR 0135, migracja `*_musketeer.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer zna 42 rodzaje jednostek, 41 towarów i 105 technologii (od #964 43, 42 i 106); Muszkieter (41) to piechota strzelecka
-- (klasa 2) epoki V z Placu łuczniczego (20) po A15 Muszkiet (epoka V, wymaga A13). Koszt 24 żywności, muszkiet (40),
-- 15 kul (34) i 3 prochu (35), udźwig 5, utrzymanie 1, szkolenie 80 s, siła obrony 20 (w garnizonie 21). Muszkiet robi
-- Puszkarz (43) od poziomu 21 (V.1) z 3 żelaza i drewna, 18 na godzinę na V.1. Bez towarów zapis odpada
-- (`unit_no_goods`), zamek epoki IV dostaje `unit_age`, a bez A15 `unit_locked`; A15 w epoce IV i bez A13 też odpada.
-- Muszkiety w zapisie zaraz po poprzednim odpadają jako `goods_too_fast`, a bez żelaza jako `goods_no_inputs`.
-- Te same liczby liczy `tests/test_musketeer.gd`. Właściciel zapisuje swój zamek, obcy gracz cudzego nie zmieni, a gracz
-- nie woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(50);

-- Epoka V jest zamknięta dla graczy (`private.open_ages`, #1084, ADR 0182), a ten test sprawdza jej treść: otwiera ją
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 5';

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (Muszkieter 41, od #964 Strzelec wyborowy 42, od #470 Cyrulik 43, od #1087 piechota epoki VI 44–46, od #624 Strzelec konny 52, od #1254 Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(private.unit_carry(41), 5, 'Muszkieter: udźwig 5 jak Hakownik');
select is(private.unit_upkeep(41), 2, 'Muszkieter: utrzymanie 2 żywności na godzinę');
select is(private.unit_class(41), 2, 'Muszkieter to klasa strzelecka');
select is(private.unit_res_cost(41), '{0, 0, 24, 0}'::bigint[], 'Muszkieter: 24 żywności');
select is(private.unit_goods_cost(41), '{"34": 15, "35": 3, "40": 1}'::jsonb, 'Muszkieter: muszkiet, 15 kul i 3 prochu');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_goods_cost(30), '{"30": 1, "34": 15, "35": 3}'::jsonb, 'Hakownik bez zmian: hakownica, kule i proch');
select is(private.unit_goods_cost_at(41, 4), '{"34": 15, "35": 3, "40": 1}'::jsonb,
  'Muszkieter w epoce V: koszt z tabeli (bez AGE_GOODS_COST)');
select is(private.unit_rules() -> 41, '[4, "A15", 20]'::jsonb, 'Muszkieter: epoka V, A15, Plac łuczniczy');
select is(private.unit_rules() -> 40, '[4, "A57", 19]'::jsonb, 'Gwardzista bez zmian');
select is(private.train_ms(41, 1), 80000::bigint, 'Muszkieter: 80 s na poziomie 1');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 41, 10]]}}', null), 200,
  'Muszkieter w obronie: 20 na jednostkę');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 41, 10]]}}', '{"orders": [[1, 6, 0, 0]]}'), 210,
  'Muszkieter w garnizonie: 21 na jednostkę');

-- ---- technologia A15 ----
select is(private.tech_tree() -> 'A15', '[4, ["A13"]]'::jsonb, 'A15 Muszkiet: epoka V, wymaga A13');
select is(private.tech_tree() -> 'A57', '[4, ["A49", "A24"]]'::jsonb, 'A57 bez zmian');
select is(private.research_tech_cost('A15'), '{46655, 15550, 41470, 0}'::bigint[], 'A15: koszt Ataku z drzewka');
select is(private.research_need_ms('{}', '{A15}'), 38700000::numeric, 'A15 trwa 10 h 45 min');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 20, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "A13", "A15", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'),
  'research_age', 'A15 w epoce IV odrzucona');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "A15", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'),
  'research_locked', 'A15 bez A13 odrzucona');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "A13", "A15", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]}}'),
  null, 'A15 w epoce V z A13 przechodzi');

-- ---- przepis: muszkiet z Puszkarza od poziomu 21 ----
select is(jsonb_array_length(private.goods_recipes()), 48, '48 przepisów (od #643 z saletrą, od #965 z pistoletem)');
select is(private.goods_recipes() -> 39, '[43, 21, 1, {"40": 1}]'::jsonb, 'Puszkarz od 21: 1 cykl po 1 muszkiecie');
select is(private.goods_recipe_inputs() -> 39, '{"23": 3}'::jsonb, 'muszkiet: 3 żelaza');
select is(private.goods_recipes() -> 29, '[43, 1, 1, {"30": 1}]'::jsonb, 'hakownica bez zmian');
select is((select array[min(rate) filter (where good = 40), count(*)]
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 43, 21, 0, 0, 2, 2]]}}')),
  '{72, 49}'::bigint[], 'Puszkarz V.1: 18 muszkietów na godzinę, ×4 przy pełnym skupieniu (#981, od #965 z pistoletem), plan wszystkich 49 towarów (od #1091)');
select is((select min(rate) filter (where good = 40)
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 43, 25, 0, 0, 2, 2]]}}')),
  88::bigint, 'Puszkarz V.5: 22 muszkiety na godzinę, ×4 przy pełnym skupieniu (#981, od #965 z pistoletem)');
select is((select min(rate) filter (where good = 40)
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 43, 20, 0, 0, 2, 2]]}}')),
  0::bigint, 'Puszkarz IV.5: bez muszkietów');
select is(private.consumption_max('{}', '{"grid": {"buildings": [[6, 43, 21, 0, 0, 2, 2]]}}'), '{72, 0, 0, 0}'::bigint[],
  'Puszkarz V.1: 1 drewno × 18 × 4 przepisy przy pełnym skupieniu (#981, od #965 z pistoletem), bez złota (ADR 0033)');
select is((select b.need_all from private.goods_balance('{"grid": {"buildings": [[6, 43, 21, 0, 0, 2, 2]]}}',
      jsonb_build_object('grid', '{"buildings": [[6, 43, 21, 0, 0, 2, 2]]}'::jsonb, 'goods',
        jsonb_build_object('amounts', to_jsonb(array_fill(0, array[40]) || 5))), '[]', 3600000) b where b.good = 23),
  15::bigint, '5 muszkietów: zużyte 15 żelaza');

-- ---- zbrojownia ----
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[41]))))), null::text, '41 towarów przechodzi (od #964 starszy klient)');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[40]))))), null::text, 'starszy klient z 40 towarami przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[43]))))), 'bad_goods', '43 towary odrzucone (gra zapisuje 42, 44, 46 albo 47)');
select is(cardinality(private.goods_amounts(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(3, array[40])))))), 49, 'zapas starszego klienta: wszystkie 49 towarów (od #1091)');

-- ---- reguły armii w zapisie ----
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), jsonb_build_array(2, 20, least(p_manor, 21), 10, 10, 2, 2))),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(21, '["O1", "G1", "A7", "G6", "A12", "O14", "A13", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]', '[[1, 41, 1]]')),
  'unit_locked', 'Muszkieter bez A15 odrzucony');
select is(private.castle_army_problem(pg_temp.army(21, '["O1", "G1", "A7", "G6", "A12", "O14", "A13", "A15", "G4", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]', '[[1, 41, 1]]')),
  null::text, 'Muszkieter z A15 w epoce V przechodzi');
select is(private.castle_army_problem(pg_temp.army(20, '["O1", "G1", "A15"]', '[[1, 41, 1]]')),
  'unit_age', 'Muszkieter w epoce IV odrzucony');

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

-- Zamek epoki V: Dwór V.5, Plac łuczniczy V.1, badania do A15, oddziały `p_squads` i zapas 41 towarów z {towar: ilość}.
-- `p_gunsmith` dokłada Puszkarza V.1 (z A55 i jej wymaganiami), który robi muszkiety.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb, p_gunsmith boolean default false) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings',
      '[[1, 5, 25, 30, 30, 2, 2], [2, 20, 21, 10, 10, 2, 2]]'::jsonb
        || case when p_gunsmith then '[[3, 43, 21, 20, 20, 2, 2]]'::jsonb else '[]'::jsonb end),
    'research', jsonb_build_object('done',
      '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A40", "A41", "A44", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "A13", "A15", "G30", "G31", "G22", "G23", "G32", "G12", "G33"]'::jsonb
        || case when p_gunsmith then '["A48", "A55"]'::jsonb else '[]'::jsonb end),
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts',
      to_jsonb(array(select coalesce((p_goods ->> g::text)::integer, 0) from generate_series(0, 40) g order by g))))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb, boolean) to authenticated;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (stan zaufany).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.castle('[]', p_goods) where player_id = '00000000-0000-0000-0000-0000000a9631';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval, p_player uuid default '00000000-0000-0000-0000-0000000a9631')
    returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = p_player;
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a9631'),
  ('00000000-0000-0000-0000-0000000a9632'),
  ('00000000-0000-0000-0000-0000000a9633');
-- konta sprzed 400 i 500 dni: zabudowa do Dworu V (drugie też z Puszkarzem V.1) i badania z czasu gry
update public.players set created_at = now() - interval '400 days' where id = '00000000-0000-0000-0000-0000000a9631';
update public.players set created_at = now() - interval '500 days' where id = '00000000-0000-0000-0000-0000000a9633';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a9632', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a9631", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a9631', 77, 8, pg_temp.castle('[]', '{}'))$$,
  'gracz zakłada zamek epoki V z Placem łuczniczym i A15');
reset role;
-- w zbrojowni 1 muszkiet, 30 kul i 6 prochu (Puszkarza nie ma, więc muszkietów nie przybędzie)
select pg_temp.server_goods('{"34": 30, "35": 6, "40": 1}');
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 41, 2]]', '{"34": 0, "35": 0, "40": 0}')
  where player_id = '00000000-0000-0000-0000-0000000a9631'$$, 'PT422', 'unit_no_goods',
  '2 Muszkieterów z 1 muszkietem odrzuconych');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 41, 1]]', '{"34": 15, "35": 3}')
  where player_id = '00000000-0000-0000-0000-0000000a9631'$$,
  '1 Muszkieter z muszkietem, kulami i prochem w zbrojowni przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000a9631'),
  '[[1, 41, 1]]'::jsonb, 'oddział zapisany');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 41, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a9632' returning player_id$$, 'cudzy zamek: 0 wierszy');
-- muszkiety z Puszkarza w zapisie: zaraz po poprzednim za szybko, po godzinie bez żelaza (muszkiet to 3 żelaza)
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a9633", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a9633', 78, 8, pg_temp.castle('[]', '{}', true))$$,
  'gracz zakłada zamek epoki V z Puszkarzem V.1');
select throws_ok($$update public.castles set data = pg_temp.castle('[]', '{"40": 8}', true)
  where player_id = '00000000-0000-0000-0000-0000000a9633'$$, 'PT422', 'goods_too_fast',
  '8 muszkietów zaraz po zapisie odrzuconych');
reset role;
select pg_temp.age_castle(interval '1 hour', '00000000-0000-0000-0000-0000000a9633');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[]', '{"40": 8}', true)
  where player_id = '00000000-0000-0000-0000-0000000a9633'$$, 'PT422', 'goods_no_inputs',
  '8 muszkietów po godzinie bez żelaza odrzuconych');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.unit_goods_cost(41)$$, '42501', null, 'gracz nie wywoła unit_goods_cost');
select throws_ok($$select private.goods_recipes()$$, '42501', null, 'gracz nie wywoła goods_recipes');
select throws_ok($$select private.castle_goods_problem('{}')$$, '42501', null, 'gracz nie wywoła castle_goods_problem');
select throws_ok($$select private.tech_tree()$$, '42501', null, 'gracz nie wywoła tech_tree');
reset role;

select * from finish();
rollback;
