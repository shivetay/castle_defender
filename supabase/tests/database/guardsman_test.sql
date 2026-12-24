-- Testy Gwardzisty z partyzaną (#962, ADR 0134, migracja `*_guardsman.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer zna 41 rodzajów jednostek i 40 towarów (od #963 42 i 41, od #964 43 i 42); Gwardzista (40) to ciężka piechota (klasa 1) epoki V z Dworu
-- drużyny (19) po A57 Gwardia. Koszt 20 żywności, kirys (38) i partyzana (39), udźwig 5, utrzymanie 1, szkolenie 80 s,
-- siła obrony 27 (w garnizonie 30). Kirys robi Płatnerz (37), a partyzanę Kuźnia (36), oba od poziomu 21 (V.1), 18 na
-- godzinę na V.1. Bez towarów zapis odpada (`unit_no_goods`), zamek epoki IV dostaje `unit_age`, a bez A57 `unit_locked`.
-- Te same liczby liczy `tests/test_guardsman.gd`. Właściciel zapisuje swój zamek, obcy gracz cudzego nie zmieni, a gracz
-- nie woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(41);

-- Epoka V jest zamknięta dla graczy (`private.open_ages`, #1084, ADR 0182), a ten test sprawdza jej treść: otwiera ją
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 5';

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (Gwardzista 40, od #963 Muszkieter 41, od #964 Strzelec wyborowy 42, od #470 Cyrulik 43, od #1087 piechota epoki VI 44–46, od #624 Strzelec konny 52, od #1254 Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(private.unit_carry(40), 5, 'Gwardzista: udźwig 5 jak piechota');
select is(private.unit_upkeep(40), 2, 'Gwardzista: utrzymanie 2 żywności na godzinę');
select is(private.unit_class(40), 1, 'Gwardzista to klasa ciężka');
select is(private.unit_res_cost(40), '{0, 0, 20, 0}'::bigint[], 'Gwardzista: 20 żywności');
select is(private.unit_goods_cost(40), '{"38": 1, "39": 1}'::jsonb, 'Gwardzista: kirys i partyzana');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_goods_cost(29), '{"32": 1, "33": 1}'::jsonb, 'Pikinier bez zmian: pika i napierśnik');
select is(private.unit_goods_cost_at(40, 4), '{"38": 1, "39": 1}'::jsonb,
  'Gwardzista w epoce V: koszt z tabeli (bez AGE_GOODS_COST)');
select is(private.unit_rules() -> 40, '[4, "A57", 19]'::jsonb, 'Gwardzista: epoka V, A57, Dwór drużyny');
select is(private.unit_rules() -> 39, '[4, "A56", 18]'::jsonb, 'Hajduk bez zmian');
select is(private.train_ms(40, 1), 80000::bigint, 'Gwardzista: 80 s na poziomie 1');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 40, 10]]}}', null), 270,
  'Gwardzista w obronie: 27 na jednostkę');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 40, 10]]}}', '{"orders": [[1, 6, 0, 0]]}'), 300,
  'Gwardzista w garnizonie: 30 na jednostkę');

-- ---- przepisy: kirys z Płatnerza i partyzana z Kuźni od poziomu 21 ----
select is(jsonb_array_length(private.goods_recipes()), 48, '48 przepisów (od #643 z saletrą, od #965 z pistoletem)');
select is(private.goods_recipes() -> 37, '[37, 21, 1, {"38": 1}]'::jsonb, 'Płatnerz od 21: 1 cykl po 1 kirysie');
select is(private.goods_recipes() -> 38, '[36, 21, 1, {"39": 1}]'::jsonb, 'Kuźnia od 21: 1 cykl po 1 partyzanie');
select is(private.goods_recipe_inputs() -> 37, '{"1": 1, "23": 3}'::jsonb, 'kirys: 3 żelaza i skóra');
select is(private.goods_recipe_inputs() -> 38, '{"23": 2}'::jsonb, 'partyzana: 2 żelaza');
select is(private.goods_recipes() -> 36, '[49, 1, 2, {"37": 1}]'::jsonb, 'lina bez zmian');
select is((select array[min(rate) filter (where good = 38), count(*)]
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 37, 21, 0, 0, 2, 2]]}}')),
  '{72, 49}'::bigint[], 'Płatnerz V.1: 18 kirysów na godzinę, ×4 przy pełnym skupieniu (#981), plan wszystkich 49 towarów (od #1091)');
select is((select min(rate) filter (where good = 39)
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 36, 25, 0, 0, 2, 2]]}}')),
  132::bigint, 'Kuźnia V.5: 22 partyzany na godzinę, ×6 przy pełnym skupieniu (#981)');
select is((select min(rate) filter (where good = 38)
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 37, 20, 0, 0, 2, 2]]}}')),
  0::bigint, 'Płatnerz IV.5: bez kirysów');
select is(private.consumption_max('{}', '{"grid": {"buildings": [[6, 36, 21, 0, 0, 2, 2]]}}'), '{432, 0, 0, 0}'::bigint[],
  'Kuźnia V.1: piki albo partyzany (4 drewna) × 18 × 6 przepisów przy pełnym skupieniu (#981), bez złota (ADR 0033)');
select is((select b.need_all from private.goods_balance('{"grid": {"buildings": [[6, 37, 21, 0, 0, 2, 2]]}}',
      jsonb_build_object('grid', '{"buildings": [[6, 37, 21, 0, 0, 2, 2]]}'::jsonb, 'goods',
        jsonb_build_object('amounts', to_jsonb(array_fill(0, array[38]) || 5 || 0))), '[]', 3600000) b where b.good = 23),
  15::bigint, '5 kirysów: zużyte 15 żelaza');

-- ---- zbrojownia ----
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[40]))))), null::text, '40 towarów przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[38]))))), null::text, 'starszy klient z 38 towarami przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[39]))))), 'bad_goods', '39 towarów odrzucone');
select is(cardinality(private.goods_amounts(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(3, array[38])))))), 49, 'zapas starszego klienta: wszystkie 49 towarów (od #1091)');

-- ---- reguły armii w zapisie ----
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), jsonb_build_array(2, 19, least(p_manor, 21), 10, 10, 2, 2))),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(21, '["O1", "G1", "A7", "G6", "A12", "O14", "G23", "A48", "A49", "A24", "G4", "G30", "G31", "G32", "G12", "G33"]', '[[1, 40, 1]]')),
  'unit_locked', 'Gwardzista bez A57 odrzucony');
select is(private.castle_army_problem(pg_temp.army(21, '["O1", "G1", "A7", "G6", "A12", "O14", "G23", "A48", "A49", "A24", "A57", "G4", "G30", "G31", "G32", "G12", "G33"]', '[[1, 40, 1]]')),
  null::text, 'Gwardzista z A57 w epoce V przechodzi');
select is(private.castle_army_problem(pg_temp.army(20, '["O1", "G1", "A57"]', '[[1, 40, 1]]')),
  'unit_age', 'Gwardzista w epoce IV odrzucony');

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

-- Zamek epoki V: Dwór V.5, Dwór drużyny V.1, badania do A57, oddziały `p_squads` i zapas 40 towarów z {towar: ilość}.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid',
      '{"buildings": [[1, 5, 25, 30, 30, 2, 2], [2, 19, 21, 10, 10, 2, 2]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "G18", "G19", "A38", "A45", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "G22", "G23", "A48", "A49", "A8", "A23", "A24", "A57", "G30", "G31", "G32", "G12", "G33"]}'::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts',
      to_jsonb(array(select coalesce((p_goods ->> g::text)::integer, 0) from generate_series(0, 39) g order by g))))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb) to authenticated;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (stan zaufany).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.castle('[]', p_goods) where player_id = '00000000-0000-0000-0000-0000000a9621';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a9621';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a9621'),
  ('00000000-0000-0000-0000-0000000a9622');
-- konto sprzed 400 dni: zabudowa do Dworu V i badania z czasu gry
update public.players set created_at = now() - interval '400 days' where id = '00000000-0000-0000-0000-0000000a9621';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a9622', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a9621", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a9621', 77, 8, pg_temp.castle('[]', '{}'))$$,
  'gracz zakłada zamek epoki V z Dworem drużyny i A57');
reset role;
-- w zbrojowni 2 partyzany, ale 1 kirys (Płatnerza nie ma, więc kirysu nie przybędzie)
select pg_temp.server_goods('{"38": 1, "39": 2}');
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 40, 2]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a9621'$$, 'PT422', 'unit_no_goods',
  '2 Gwardzistów z 1 kirysem odrzuconych');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 40, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a9621'$$,
  '1 Gwardzista z kirysem i partyzaną w zbrojowni przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000a9621'),
  '[[1, 40, 1]]'::jsonb, 'oddział zapisany');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 40, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a9622' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.unit_goods_cost(40)$$, '42501', null, 'gracz nie wywoła unit_goods_cost');
select throws_ok($$select private.goods_recipes()$$, '42501', null, 'gracz nie wywoła goods_recipes');
select throws_ok($$select private.castle_goods_problem('{}')$$, '42501', null, 'gracz nie wywoła castle_goods_problem');
reset role;

select * from finish();
rollback;
