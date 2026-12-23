-- Testy Węglarza i Kopalni rudy (#462, migracja `*_iron_producers.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Węglarz (rodzaj 34, G22) i Kopalnia rudy (35, G23) kosztują i budują się od poziomu 11 z krzywej gry,
-- poziomów 1–10 nie mają, wymagają swoich technologii; węgiel drzewny (22) i żelazo (23) są towarami zbrojowni
-- (24 towary, zapis starszego klienta z 22 dalej przechodzi), ich przyrost ogranicza tempo przepisów, a zużycie
-- drewna i kamienia mieści się w górnej granicy zużycia. Te same liczby liczy `tests/test_iron.gd`.
-- Właściciel zapisuje swój zamek z nowymi budynkami i towarami, obcy gracz cudzego nie zmieni, a gracz nie woła
-- funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(37);

-- ---- koszt i czas od poziomu 11 ----
select is(private.build_cost(34, 11), '{2560, 640, 640, 0}'::bigint[], 'Węglarz III.1: 3200 procent kosztu bazowego');
select is(private.build_cost(35, 11), '{3200, 1280, 960, 0}'::bigint[], 'Kopalnia rudy III.1');
select is(private.build_cost(35, 15), '{7600, 3040, 2280, 0}'::bigint[], 'Kopalnia rudy III.5: 7600 procent');
select is(private.build_time_ms(34, 11), 24750000::bigint, 'Węglarz III.1: 45 s × 550');
select is(private.build_time_ms(35, 12), 35000000::bigint, 'Kopalnia rudy III.2: 50 s × 700');
select is(private.build_time_ms(33, 1), 0::bigint, 'Targ dalej bez czasu budowy');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 34, 11, 0, 0, 2, 2]]}}') p),
  1::bigint, 'opłacony tylko poziom 11, bez poziomów 1–10');
select is((select min(p.level) from private.build_paid('{"grid": {"buildings": [[7, 35, 13, 0, 0, 2, 2]]}}') p),
  11::bigint, 'Kopalnia III.3: opłacone poziomy od 11');
select is(private.build_need_ms('{}', '{"grid": {"buildings": [[7, 34, 11, 0, 0, 2, 2]]}}'), 24750000::bigint,
  'nowy Węglarz: czas samego poziomu 11');
select is(private.build_need_ms('{"grid": {"buildings": [[7, 34, 11, 0, 0, 2, 2]]}}',
    '{"grid": {"buildings": [[7, 34, 12, 0, 0, 2, 2]]}}'), 31500000::bigint, 'ulepszenie III.1 → III.2: 45 s × 700');
select is(private.build_need_ms('{}', '{"grid": {"buildings": [[7, 32, 6, 0, 0, 2, 2]]}}'), 6500000::bigint,
  'Młyn dalej od poziomu 6');

-- ---- technologie ----
select ok(private.locked_new_building('{}', '{"grid": {"buildings": [[7, 34, 11, 0, 0, 2, 2]]}, "research": {"done": ["G1"]}}'),
  'nowy Węglarz bez G22 odrzucony');
select ok(not private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 34, 11, 0, 0, 2, 2]]}, "research": {"done": ["G1", "G22"]}}'), 'z G22 przechodzi');
select ok(private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 35, 11, 0, 0, 2, 2]]}, "research": {"done": ["G1", "G4", "G22"]}}'),
  'Kopalnia rudy bez G23 odrzucona');

-- ---- poziomy 1–10 nie istnieją ----
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 11, 0, 0, 4, 4], [7, 34, 5, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'), 'bad_building', 'Węglarz na poziomie 5 odrzucony');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 11, 0, 0, 4, 4], [7, 35, 10, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'), 'bad_building', 'Kopalnia na poziomie 10 odrzucona');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 11, 0, 0, 4, 4], [7, 35, 11, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'), null::text, 'Kopalnia III.1 przy Dworze III.1 przechodzi');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 10, 0, 0, 4, 4], [7, 34, 11, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G4", "G30"]}}'), 'building_over_manor', 'Węglarz III.1 przy Dworze II.5 odrzucony');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 10, 0, 0, 4, 4], [7, 34, 0, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G4", "G30"]}}'), null::text, 'plac budowy Węglarza (poziom 0) przechodzi');

-- ---- towary ----
select is(private.goods_recipes() -> 20, '[34, 1, 2, {"22": 1}]'::jsonb, 'Węglarz: 2 cykle po 1 węglu drzewnym');
select is(private.goods_recipes() -> 21, '[35, 1, 1, {"23": 1}]'::jsonb, 'Kopalnia: 1 cykl po 1 żelazie');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[24]))))), null::text, '24 towary przechodzą');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[22]))))), null::text, 'starszy klient z 22 towarami przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[23]))))), 'bad_goods', '23 towary odrzucone');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[23]) || 1001)))), 'goods_over_capacity', 'żelazo ponad zbrojownię odrzucone');
select is(cardinality(private.goods_amounts(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(3, array[22])))))), 49, 'zapas starszego klienta: wszystkie 49 towarów (od #1091)');
select is((select array[min(rate) filter (where good = 22), min(rate) filter (where good = 23)]
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 34, 11, 0, 0, 2, 2], [7, 35, 13, 20, 20, 2, 2]]}}')),
  '{17, 10}'::bigint[], 'tempo: 17 węgla na godzinę (III.1) i 10 żelaza (III.3)');
select is(private.consumption_max('{}', '{"grid": {"buildings": [[6, 34, 11, 0, 0, 2, 2], [7, 35, 11, 20, 20, 2, 2]]}}'),
  '{51, 16, 0, 0}'::bigint[], 'zużycie: 51 drewna (Węglarz III.1) i 16 kamienia (Kopalnia III.1) na godzinę');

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

-- Zamek epoki III z Węglarzem III.1 i zapasem `p_goods` towarów (22 albo 24 liczby).
create function pg_temp.castle(p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 11, 30, 30, 2, 2], [2, 34, 11, 10, 10, 2, 2]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "G22", "G30", "G31"]}'::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb, 'goods', jsonb_build_object('amounts', p_goods))
$$;
grant execute on function pg_temp.castle(jsonb) to authenticated;

-- Zapas: `n` towarów, na miejscu 22 (węgiel drzewny) `p_coal`, na 23 (żelazo) `p_iron`.
create function pg_temp.goods(p_coal integer, p_iron integer, n integer default 24) returns jsonb language sql as $$
  select to_jsonb(array_fill(0, array[22]) || case when n > 22 then array[p_coal, p_iron] else '{}'::integer[] end)
$$;
grant execute on function pg_temp.goods(integer, integer, integer) to authenticated;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a4621';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a4621'),
  ('00000000-0000-0000-0000-0000000a4622');
-- konto sprzed 20 dni: zabudowa do Dworu III.1 i badania z czasu gry
update public.players set created_at = now() - interval '20 days' where id = '00000000-0000-0000-0000-0000000a4621';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a4622', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a4621", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a4621', 77, 8, pg_temp.castle(pg_temp.goods(0, 0)))$$,
  'gracz zakłada zamek epoki III z Węglarzem i 24 towarami');
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(0, 5))
  where player_id = '00000000-0000-0000-0000-0000000a4621'$$, 'PT422', 'goods_too_fast', 'żelazo bez Kopalni odrzucone');
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(17, 0))
  where player_id = '00000000-0000-0000-0000-0000000a4621'$$, 'PT422', 'goods_too_fast',
  '17 węgla zaraz po zapisie odrzucone');
reset role;
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(17, 0))
  where player_id = '00000000-0000-0000-0000-0000000a4621'$$, '17 węgla po godzinie przechodzi');
select lives_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(0, 0, 22))
  where player_id = '00000000-0000-0000-0000-0000000a4621'$$, 'zapis starszego klienta (22 towary) przechodzi');
select throws_ok($$update public.castles set data = jsonb_set(pg_temp.castle(pg_temp.goods(0, 0)), '{grid,buildings,1,2}', '3')
  where player_id = '00000000-0000-0000-0000-0000000a4621'$$, 'PT422', 'bad_building', 'Węglarz na poziomie 3 odrzucony');
select is_empty($$update public.castles set data = pg_temp.castle(pg_temp.goods(0, 0))
  where player_id = '00000000-0000-0000-0000-0000000a4622' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.goods_recipes()$$, '42501', null, 'gracz nie wywoła goods_recipes');
select throws_ok($$select private.consumption_max('{}', '{}')$$, '42501', null, 'gracz nie wywoła consumption_max');
reset role;

select * from finish();
rollback;
