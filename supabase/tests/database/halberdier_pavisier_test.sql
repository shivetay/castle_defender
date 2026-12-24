-- Testy Pawężnika i Halabardnika (#466, ADR 0038, migracja `*_halberdier_pavisier.sql`), uruchamiane przez
-- `supabase test db` (pgTAP). Kryteria: serwer zna 18 rodzajów jednostek i A23 w drzewku; Pawężnik (16) wymaga A8,
-- Halabardnik (17) A23, obaj epoki III i Domu drużyny (19); każdy zużywa kolczugę (26) i pawęż (tarcza, 8) albo
-- halabardę (25), więc bez towarów zapis odpada (`unit_no_goods`). Tarczownik po A8 dalej przechodzi (ewolucja tylko
-- w kliencie). Te same liczby liczy `tests/test_halberdier_pavisier.gd`. Właściciel zapisuje swój zamek, obcy gracz
-- cudzego nie zmieni, a gracz nie woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji,
-- która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(32);

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (od #622 Pikinier 29 i Hakownik 30, od #623 Drab 31, od #625 Ogniomistrz 32, od #626 działa 33–35, od #627 Wóz bojowy 36, od #469 Rycerz konny 37, od #817 Harcownik 38, od #961 Hajduk 39, od #962 Gwardzista 40, od #963 Muszkieter 41, od #964 Strzelec wyborowy 42, od #470 Cyrulik 43, od #1087 piechota epoki VI 44–46, od #624 Strzelec konny 52, od #1254 Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(array[private.unit_carry(16), private.unit_carry(17)], '{5, 5}'::integer[], 'udźwig jak piechota');
select is(array[private.unit_upkeep(16), private.unit_upkeep(17)], '{2, 2}'::integer[], 'utrzymanie 2/h (ADR 0145)');
select is(array[private.unit_class(16), private.unit_class(17)], '{1, 1}'::integer[], 'obaj w klasie ciężkiej');
select is(private.unit_res_cost(16), '{0, 0, 20, 0}'::bigint[], 'Pawężnik: 20 żywności');
select is(private.unit_res_cost(17), '{0, 0, 20, 0}'::bigint[], 'Halabardnik: 20 żywności');
select is(private.unit_goods_cost(16), '{"8": 1, "26": 1}'::jsonb, 'Pawężnik: tarcza i kolczuga');
select is(private.unit_goods_cost(17), '{"25": 1, "26": 1}'::jsonb, 'Halabardnik: halabarda i kolczuga');
select is(private.unit_goods_cost(3), '{"6": 1, "8": 1}'::jsonb, 'Tarczownik bez zmian');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_rules() -> 16, '[2, "A8", 19]'::jsonb, 'Pawężnik: epoka III, A8, Dom drużyny');
select is(private.unit_rules() -> 17, '[2, "A23", 19]'::jsonb, 'Halabardnik: epoka III, A23, Dom drużyny');
select is(array[private.train_ms(16, 1), private.train_ms(17, 1), private.train_ms(3, 1)],
  '{50000, 60000, 40000}'::bigint[], 'czas szkolenia na poziomie 1');
select is(private.tech_tree() -> 'A23', '[2, ["A8"]]'::jsonb, 'A23 Halabarda: epoka III, wymaga A8');
select is(private.tech_tree() -> 'A8', '[2, ["A2", "A48"]]'::jsonb, 'A8 bez zmian');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 16, 10], [2, 17, 10]]}}', null), 290,
  'siła obrony: 10 Pawężników (13) i 10 Halabardników (16)');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 16, 10]]}}',
    '{"orders": [[1, 6, 0, 0, []]]}'), 150, 'Pawężnicy w garnizonie: 15 na jednostkę');

-- ---- reguły armii w zapisie ----
create function pg_temp.army(p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 11, 30, 30, 2, 2], [2, 19, 1, 10, 10, 2, 2]]}'::jsonb,
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army('["O1", "G1", "A7", "G6", "A8", "G4", "G30", "G31"]', '[[1, 17, 5]]')), 'unit_locked',
  'Halabardnik bez A23 odrzucony');
select is(private.castle_army_problem(pg_temp.army('["O1", "G1", "A7", "G6", "A8", "A23", "G4", "G30", "G31"]', '[[1, 17, 5], [2, 16, 5]]')),
  null::text, 'Halabardnik z A23 i Pawężnik z A8 w epoce III przechodzą');
select is(private.castle_army_problem(jsonb_set(pg_temp.army('["O1", "G1", "A7", "A8", "A23", "G4", "G30"]', '[[1, 16, 5]]'),
    '{grid,buildings,0,2}', '10')), 'unit_age', 'Pawężnik w epoce II odrzucony');
select is(private.castle_army_problem(pg_temp.army('["O1", "G1", "A7", "G6", "A21", "A8", "G4", "G30", "G31"]', '[[1, 3, 5]]')),
  null::text, 'Tarczownik po A8 dalej przechodzi (ewolucja tylko w kliencie)');
select is(private.castle_army_problem(pg_temp.army('["O1", "G1", "A7", "G6", "G4", "G30", "G31"]', '[[1, 65, 5]]')), 'bad_army',
  'rodzaj 65 nie istnieje (19 to Puklerznik, 20–22 inżynieria, 23–26 artyleria, 27–28 Wieża i Górnik, 29–30 Pikinier i Hakownik, 31 Drab, 32 Ogniomistrz, 33–35 działa, 36 Wóz bojowy, 37 Rycerz konny, 38 Harcownik, 39 Hajduk, 40 Gwardzista, 41 Muszkieter, 42 Strzelec wyborowy, 43 Cyrulik, 44–46 piechota epoki VI, 47–50 artyleria epoki VI, 51 Namiot medyka, 52 Strzelec konny, 53 Husarz, 54 Rajtar, 55 Dragon)');

-- ---- bilans towarów (ADR 0035) ----
select is((select array_agg(b.need_units order by b.good) filter (where b.good in (8, 25, 26))
    from private.goods_balance('{}', '{"recruitment": {"squads": [[1, 17, 5], [2, 16, 4]]}}', '[]', 0) b),
  '{4, 5, 9}'::bigint[], '5 Halabardników i 4 Pawężników: 4 tarcze, 5 halabard, 9 kolczug');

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

-- Zamek epoki III: Dwór III.1, Dom drużyny 1, badania do A8 i A23, oddziały `p_squads` i zapas 30 towarów
-- z {towar: ilość}.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 11, 30, 30, 2, 2], [2, 19, 1, 10, 10, 2, 2]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A38", "A45", "G22", "G23", "A48", "A8", "A23", "G30", "G31"]}'::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts',
      to_jsonb(array(select coalesce((p_goods ->> g::text)::integer, 0) from generate_series(0, 29) g order by g))))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb) to authenticated;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (stan zaufany).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.castle('[]', p_goods) where player_id = '00000000-0000-0000-0000-0000000a4661';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a4661';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a4661'),
  ('00000000-0000-0000-0000-0000000a4662');
-- konto sprzed 20 dni: zabudowa do Dworu III.1 i badania z czasu gry
update public.players set created_at = now() - interval '20 days' where id = '00000000-0000-0000-0000-0000000a4661';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a4662', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a4661", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a4661', 77, 8, pg_temp.castle('[]', '{}'))$$,
  'gracz zakłada zamek epoki III z Domem drużyny i A23');
reset role;
-- w zbrojowni 3 tarcze, 3 halabardy i 6 kolczug
select pg_temp.server_goods('{"8": 3, "25": 3, "26": 6}');
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 17, 4]]', '{"8": 3, "26": 2}')
  where player_id = '00000000-0000-0000-0000-0000000a4661'$$, 'PT422', 'unit_no_goods',
  '4 Halabardników z 3 halabard odrzuconych');
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 17, 3], [2, 16, 4]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a4661'$$, 'PT422', 'unit_no_goods',
  '3 Halabardników i 4 Pawężników z 6 kolczug odrzuconych');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 17, 3], [2, 16, 3]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a4661'$$,
  '3 Halabardników i 3 Pawężników z 3 halabard, 3 tarcz i 6 kolczug przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000a4661'),
  '[[1, 17, 3], [2, 16, 3]]'::jsonb, 'oddziały zapisane');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 17, 3]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a4662' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.unit_goods_cost(16)$$, '42501', null, 'gracz nie wywoła unit_goods_cost');
select throws_ok($$select private.tech_tree()$$, '42501', null, 'gracz nie wywoła tech_tree');
reset role;

select * from finish();
rollback;
