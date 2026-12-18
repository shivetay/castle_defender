-- Testy Saletrzarni i saletry (#643, ADR 0183, migracja `*_saltpetre_works.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Saletrzarnia (61, G10) kosztuje i buduje się od poziomu 16 z krzywej gry, poziomów 1–15 nie ma, nie stoi w zamku
-- epoki III, a limit i miejsca za złoto ma jak inni wytwórcy. Saletra (44) to 45. towar: 27–35 na godzinę na IV.1–IV.5 z 2 żywności
-- i 1 drewna. Proch robi się po staremu. Zapis starszego klienta z 44 towarami przechodzi. Właściciel stawia Saletrzarnię za
-- pełną cenę i zapisuje saletrę z godziny pracy; za darmo, za szybko i w cudzym zamku się nie da, a gracz nie woła funkcji serwera.
-- Te same liczby liczy `tests/test_saltpetre_works.gd`. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(43);

-- ---- koszt i czas od poziomu 16 ----
select is(private.build_cost(61, 16), '{9300, 5580, 2790, 0}'::bigint[], 'Saletrzarnia IV.1: 9300 procent kosztu bazowego');
select is(private.build_cost(61, 20), '{19800, 11880, 5940, 0}'::bigint[], 'Saletrzarnia IV.5: 19800 procent');
select is(private.build_cost(44, 16), '{11160, 7440, 2790, 0}'::bigint[], 'Prochownia bez zmian');
select is(private.build_cost(60, 26), '{83020, 65230, 41510, 4744}'::bigint[], 'Fort zewnętrzny bez zmian');
select is(private.build_time_ms(61, 16), 74250000::bigint, 'Saletrzarnia IV.1: 45 s × 1650');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 61, 16, 0, 0, 2, 2]]}}') p),
  1::bigint, 'opłacony tylko poziom 16, bez poziomów 1–15');
select is(private.build_need_ms('{}', '{"grid": {"buildings": [[7, 61, 16, 0, 0, 2, 2]]}}'), 74250000::bigint,
  'nowa Saletrzarnia: czas samego poziomu 16');
select is(private.queue_head_ms('{"grid": {"buildings": [[7, 61, 0, 0, 0, 2, 2]]},
    "queue": {"orders": [{"building_id": 7, "level": 16}]}}'), 74250000::bigint, 'plac budowy w kolejce: czas od 16');

-- ---- technologia, poziomy i limit ----
select ok(private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 61, 16, 0, 0, 2, 2]]}, "research": {"done": ["A12"]}}'), 'nowa Saletrzarnia bez G10 odrzucona');
select ok(not private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 61, 16, 0, 0, 2, 2]]}, "research": {"done": ["A12", "G10"]}}'), 'z G10 przechodzi');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 16, 0, 0, 4, 4], [7, 61, 15, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G32"]}}'), 'bad_building', 'Saletrzarnia na poziomie 15 odrzucona');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 16, 0, 0, 4, 4], [7, 61, 16, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G32"]}}'), null::text, 'Saletrzarnia IV.1 przy Dworze IV.1 przechodzi');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 15, 0, 0, 4, 4], [7, 61, 16, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'), 'building_over_manor', 'Saletrzarnia przy Dworze III.5 odrzucona');
select is(private.building_count_limit(61, 16, '{}'), 4::bigint, 'limit 4 jak inni wytwórcy');
select is(private.building_count_limit(61, 16, '{"61": 4}'), 8::bigint, 'z czterema kupionymi miejscami 8');
select is(private.building_slots_gold('{"61": 1}'), 300::bigint, 'pierwsze miejsce za 300 złota');

-- ---- saletra: przepis, zapas i bilans ----
select is(jsonb_array_length(private.goods_recipes()), 44, '44 przepisy');
select is(private.goods_recipes() -> 43, '[61, 1, 2, {"44": 1}]'::jsonb, 'Saletrzarnia: 2 cykle po 1 saletrze');
select is(private.goods_recipe_inputs() -> 43, '{}'::jsonb, 'saletra bez towarów na wejściu');
select is(private.goods_recipes() -> 34, '[44, 1, 1, {"35": 1}]'::jsonb, 'proch: przepis bez zmian');
select is(private.goods_recipe_inputs() -> 34, '{"22": 2}'::jsonb, 'proch dalej z 2 węgla drzewnego');
select is((select array[min(rate) filter (where good = 44), count(*)]
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 61, 16, 0, 0, 2, 2]]}}')),
  '{27, 45}'::bigint[], 'Saletrzarnia IV.1: 27 saletry na godzinę, plan 45 towarów');
select is((select min(rate) filter (where good = 44)
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 61, 20, 0, 0, 2, 2]]}}')),
  35::bigint, 'Saletrzarnia IV.5: 35 na godzinę');
select is(private.consumption_max('{}', '{"grid": {"buildings": [[6, 61, 16, 0, 0, 2, 2]]}}'),
  '{27, 0, 54, 0}'::bigint[], 'Saletrzarnia IV.1 bierze 27 drewna i 54 żywności na godzinę, bez złota (ADR 0033)');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[45]))))), null::text, '45 towarów przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[44]))))), null::text, 'zapis starszego klienta (44 towary) przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[46]))))), 'bad_goods', '46 towarów odrzucone');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[44]) || 1001)))), 'goods_over_capacity', 'saletra ponad zbrojownię odrzucona');

-- ---- zapis zamku przez gracza: właściciel tak, obcy nie ----
-- p_codes i wszystkie ich wymagania z drzewka
create function pg_temp.done(p_codes text[]) returns jsonb language sql security definer set search_path = '' as $$
  with recursive need(code) as (
    select unnest(p_codes)
    union
    select r.v from need n, jsonb_array_elements_text(private.tech_tree() -> n.code -> 1) r(v))
  select jsonb_agg(code order by code collate "C") from need
$$;
create function pg_temp.all_done() returns jsonb language sql as
  $$select pg_temp.done('{O1, G1, A7, G30, G6, G31, A12, G32, G10}')$$;
-- zamek IV.1 z Magazynem (mieści 18 500), Saletrzarnią na poziomie `p_level` (0: plac budowy w kolejce, null: bez niej),
-- zapasami i `p_goods` saletry
create function pg_temp.castle(p_level integer, p_amounts jsonb, p_goods integer default 0,
    p_done jsonb default pg_temp.all_done()) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, 16, 30, 30, 2, 2),
      jsonb_build_array(2, 25, 16, 40, 40, 3, 2)) || case when p_level is null then '[]'::jsonb
        else jsonb_build_array(jsonb_build_array(10, 61, p_level, 20, 20, 2, 2)) end),
    'research', jsonb_build_object('done', p_done), 'economy', jsonb_build_object('amounts', p_amounts),
    'queue', jsonb_build_object('orders', case when p_level = 0
      then '[{"building_id": 10, "kind": 61, "level": 16, "start_ms": 0}]'::jsonb else '[]'::jsonb end),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts', to_jsonb(array_fill(0, array[44]) || p_goods)))
$$;
-- stan początkowy wpisany wprost (bez wyzwalaczy) sprzed `p_ago`, z czystym kredytem
create function pg_temp.start(p_castle jsonb, p_ago interval default '0') returns void language plpgsql as $$
begin
  set local session_replication_role = replica;
  delete from public.castles where player_id = '00000000-0000-0000-0000-0000000a6431';
  insert into public.castles (player_id, map_seed, save_version, data, updated_at)
    values ('00000000-0000-0000-0000-0000000a6431', 643, 12, p_castle, now() - p_ago);
  set local session_replication_role = origin;
end;
$$;
create function pg_temp.push(p_castle jsonb) returns void language sql as $$
  update public.castles set data = p_castle where player_id = '00000000-0000-0000-0000-0000000a6431'
$$;
grant execute on function pg_temp.done(text[]), pg_temp.all_done(), pg_temp.castle(integer, jsonb, integer, jsonb),
  pg_temp.push(jsonb) to authenticated;

select is((select f.spend from private.build_flow(pg_temp.castle(null, '[0, 0, 0, 0]'), pg_temp.castle(0, '[0, 0, 0, 0]')) f),
  '{9300, 5580, 2790, 0}'::bigint[], 'zlecenie nowej Saletrzarni: sam poziom 16');

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000a6431'), ('00000000-0000-0000-0000-0000000a6432');
update public.players set created_at = now() - interval '600 days' where id = '00000000-0000-0000-0000-0000000a6431';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a6432', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a6431", "role": "authenticated"}', true);

select pg_temp.start(pg_temp.castle(null, '[18000, 18000, 18000, 0]'));
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.castle(0, '[18000, 18000, 18000, 0]'))$$, 'PT422', 'economy_too_fast',
  'Saletrzarnia bez zapłaty odrzucona');
select lives_ok($$select pg_temp.push(pg_temp.castle(0, '[8700, 12420, 15210, 0]'))$$, 'opłacona Saletrzarnia przechodzi');
select is_empty($$update public.castles set data = pg_temp.castle(0, '[0, 0, 0, 0]')
  where player_id = '00000000-0000-0000-0000-0000000a6432' returning player_id$$, 'cudzy zamek: 0 wierszy');
reset role;

select pg_temp.start(pg_temp.castle(null, '[18000, 18000, 18000, 0]', 0, pg_temp.all_done() - 'G10'));
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.castle(0, '[8700, 12420, 15210, 0]', 0, pg_temp.all_done() - 'G10'))$$,
  'PT422', 'building_locked', 'opłacona Saletrzarnia bez G10 odrzucona');
reset role;

-- godzina pracy na IV.1: 27 saletry za 27 drewna i 54 żywności, a gród daje po 20 drewna, kamienia i żywności
select pg_temp.start(pg_temp.castle(16, '[18000, 18000, 18000, 0]'), '1 hour');
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.castle(16, '[17993, 18020, 17966, 0]', 61))$$, 'PT422', 'goods_too_fast',
  '60 saletry po godzinie odrzucone');
select lives_ok($$select pg_temp.push(pg_temp.castle(16, '[17993, 18020, 17966, 0]', 27))$$, '27 saletry po godzinie przechodzi');
select is((select (data -> 'goods' -> 'amounts' ->> 44)::integer from public.castles
    where player_id = '00000000-0000-0000-0000-0000000a6431'), 27, '27 saletry w zbrojowni właściciela');
select lives_ok($$select pg_temp.push(jsonb_set(pg_temp.castle(16, '[17993, 18020, 17966, 0]'), '{goods,amounts}',
    to_jsonb(array_fill(0, array[44]))))$$, 'ten sam zamek ze starszej gry (44 towary) przechodzi');

-- ---- gracz nie woła funkcji serwera ----
select throws_ok($$select private.goods_recipes()$$, '42501', null, 'gracz nie wywoła goods_recipes');
select throws_ok($$select private.building_slot_kinds()$$, '42501', null, 'gracz nie wywoła building_slot_kinds');
select throws_ok($$select private.build_cost(61, 16)$$, '42501', null, 'gracz nie wywoła build_cost');
select throws_ok($$select private.goods_balance('{}', '{}', '[]', 0)$$, '42501', null, 'gracz nie wywoła goods_balance');
reset role;
set local role anon;
select throws_ok($$select private.goods_recipes()$$, '42501', null, 'anon nie wywoła goods_recipes');
reset role;
select is((select data -> 'grid' -> 'buildings' from public.castles where player_id = '00000000-0000-0000-0000-0000000a6432'),
  '[[1, 5, 1, 30, 30, 2, 2]]'::jsonb, 'cudzy zamek bez Saletrzarni');

select * from finish();
rollback;
