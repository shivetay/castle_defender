-- Testy Drogi krytej (#1257, ADR 0210, migracja `*_covered_way.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Droga kryta (rodzaj 67) wymaga O16, kosztuje i buduje się od poziomu 21 z krzywej umocnień, także każda kratka
-- odcinka całego zlecenia (L22), ma 7 pól i 1×1, a limit w kratkach z poziomu Dworu: 6 na V.1 do 14 na V.5 i w epoce VI.
-- Zamek epoki IV jej nie postawi. Do siły obrony się nie liczy. Właściciel stawia odcinek za pełną cenę; za darmo, bez O16
-- i w cudzym zamku się nie da, a gracz nie woła funkcji serwera. Te same liczby liczy `tests/test_covered_way.gd`. Testy
-- biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(31);

-- Epoka VI jest zamknięta dla graczy (`private.open_ages`, ADR 0182), a ten test sprawdza jej treść: otwiera ją w swojej
-- transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 6';

-- ---- koszt i czas od poziomu 21 ----
select is(private.build_cost(67, 21), '{3570, 4760, 2380, 0}'::bigint[], 'kratka V.1: 23800 procent kosztu bazowego');
select is(private.build_cost(67, 25), '{7410, 9880, 4940, 0}'::bigint[], 'kratka V.5');
select is(private.build_cost(67, 30), '{18450, 24600, 12300, 0}'::bigint[], 'kratka VI.5');
select is(private.build_cost(66, 21), '{28560, 23800, 14280, 1428}'::bigint[], 'Rawelin bez zmian');
select is(private.build_time_ms(67, 21), 21450000::bigint, 'kratka V.1: 10 s × 2145, krzywa umocnień');
select is(private.new_building_ms(67, 21), 21450000::bigint, 'nowa kratka: czas samego poziomu 21');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 67, 22, 0, 0, 1, 1]]}}') p), 2::bigint,
  'kratka V.2: opłacone tylko poziomy 21 i 22');
select is(private.queue_head_ms('{"grid": {"buildings": [[7, 67, 0, 0, 0, 1, 1], [8, 67, 0, 1, 0, 1, 1], [9, 67, 0, 2, 0, 1, 1]]},
    "queue": {"orders": [{"building_id": 7, "level": 21, "extra_ids": [8, 9]}]}}'), 64350000::bigint, 'odcinek 3 kratek: czas ×3');
select is(private.defense_strength('{"grid": {"buildings": [[7, 67, 21, 0, 0, 1, 1]]}}', '{}'), 0, 'nie liczy się do siły obrony');

-- p_codes i wszystkie ich wymagania z drzewka
create function pg_temp.done(p_codes text[]) returns jsonb language sql security definer set search_path = '' as $$
  with recursive need(code) as (
    select unnest(p_codes)
    union
    select r.v from need n, jsonb_array_elements_text(private.tech_tree() -> n.code -> 1) r(v))
  select jsonb_agg(code order by code collate "C") from need
$$;
create function pg_temp.all_done() returns jsonb language sql as
  $$select pg_temp.done('{O1, G1, A7, G30, G6, G31, A12, G32, O14, G33, O16}')$$;
grant execute on function pg_temp.done(text[]), pg_temp.all_done() to authenticated;
-- zamek z Dworem `p_manor`, Magazynem na tym samym poziomie, budynkami `p_more`, technologiami, zapasami i kolejką
create function pg_temp.castle(p_more jsonb, p_manor integer default 21, p_done jsonb default pg_temp.all_done(),
    p_amounts jsonb default '[0, 0, 0, 0]', p_queue jsonb default '[]') returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2),
      jsonb_build_array(2, 25, p_manor, 40, 40, 2, 2)) || p_more),
    'research', jsonb_build_object('done', p_done), 'economy', jsonb_build_object('amounts', p_amounts),
    'queue', jsonb_build_object('orders', p_queue),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb))
$$;
grant execute on function pg_temp.castle(jsonb, integer, jsonb, jsonb, jsonb) to authenticated;
-- `p_n` kratek w rzędzie na poziomie 21, ostatnia jako plac budowy
create function pg_temp.row_of(p_n integer) returns jsonb language sql as $$
  select jsonb_agg(jsonb_build_array(10 + i, 67, case when i = p_n then 0 else 21 end, i, 2, 1, 1)) from generate_series(1, p_n) i
$$;

-- ---- technologia, poziomy i kształt ----
select ok(private.locked_new_building(pg_temp.castle('[]'), pg_temp.castle('[[7, 67, 21, 2, 2, 1, 1]]', 21, pg_temp.all_done() - 'O16')),
  'nowa Droga kryta bez O16 odrzucona');
select ok(not private.locked_new_building(pg_temp.castle('[]'), pg_temp.castle('[[7, 67, 21, 2, 2, 1, 1]]')), 'z O16 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 67, 21, 2, 2, 1, 1]]')), null, 'V.1 przy Dworze V.1 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 67, 20, 2, 2, 1, 1]]')), 'bad_building', 'na poziomie 20 odrzucona');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 67, 21, 2, 2, 2, 2]]')), 'bad_building', '2×2 odrzucona');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 67, 21, 2, 2, 1, 1, 4]]')), 'bad_building', 'ósme pole odrzucone');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 67, 22, 2, 2, 1, 1]]')), 'building_over_manor',
  'V.2 przy Dworze V.1 odrzucona');

-- ---- limity w kratkach (z placem budowy) ----
-- Dwór 30 to epoka VI: jej przejście wymaga O19 (`age_locked`)
select is((select array_agg(private.castle_buildings_problem(pg_temp.castle(pg_temp.row_of(v.n), v.manor,
      case when v.manor >= 26 then pg_temp.all_done() || '["O19"]'::jsonb else pg_temp.all_done() end)) is null order by v.ord)
    from (values (1, 6, 21), (2, 7, 21), (3, 8, 22), (4, 9, 22), (5, 14, 25), (6, 15, 25), (7, 14, 30), (8, 15, 30)) v(ord, n, manor)),
  '{t, f, t, f, t, f, t, f}'::boolean[], 'limity: 6 na V.1, 8 na V.2, 14 na V.5 i w epoce VI');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 67, 0, 2, 2, 1, 1]]', 20)),
  'bad_building', 'w epoce IV nawet plac budowy odrzucony');

-- ---- zapis zamku przez gracza: właściciel tak, obcy nie ----
insert into auth.users (id) values ('00000000-0000-0000-0000-000000125701'), ('00000000-0000-0000-0000-000000125702');
update public.players set created_at = now() - interval '600 days' where id = '00000000-0000-0000-0000-000000125701';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-000000125702', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

-- Stan początkowy wpisany wprost (bez wyzwalaczy), z czystym kredytem. Złoto zamku ma pokrycie w skrzyni Poborcy (gold_budget).
create function pg_temp.start(p_castle jsonb) returns void language plpgsql as $$
begin
  set local session_replication_role = replica;
  delete from public.castles where player_id = '00000000-0000-0000-0000-000000125701';
  insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-000000125701', 1257, 12, p_castle);
  insert into public.castle_tax (player_id, paid) values ('00000000-0000-0000-0000-000000125701', 2000)
    on conflict (player_id) do update set paid = excluded.paid;
  set local session_replication_role = origin;
end;
$$;
create function pg_temp.push(p_castle jsonb) returns void language sql as $$
  update public.castles set data = p_castle where player_id = '00000000-0000-0000-0000-000000125701'
$$;
-- odcinek `p_n` kratek na placu budowy, całe zlecenie w kolejce
create function pg_temp.way(p_n integer, p_amounts jsonb, p_done jsonb default pg_temp.all_done()) returns jsonb language sql as $$
  select pg_temp.castle((select jsonb_agg(jsonb_build_array(9 + i, 67, 0, 19 + i, 20, 1, 1)) from generate_series(1, p_n) i), 21, p_done,
    p_amounts, jsonb_build_array(jsonb_build_object('building_id', 10, 'kind', 67, 'level', 21, 'start_ms', 0,
      'extra_ids', (select coalesce(jsonb_agg(9 + i), '[]'::jsonb) from generate_series(2, p_n) i))))
$$;
grant execute on function pg_temp.push(jsonb), pg_temp.way(integer, jsonb, jsonb) to authenticated;

-- ---- całe zlecenie w bilansie (L22): każda kratka tylko od poziomu 21, dopłata 0, 1, 3 zł ----
select is((select f.spend from private.build_flow(pg_temp.castle('[]'), pg_temp.way(1, '[0, 0, 0, 0]')) f),
  '{3570, 4760, 2380, 0}'::bigint[], '1 kratka: bez dopłaty');
select is((select f.spend from private.build_flow(pg_temp.castle('[]'), pg_temp.way(2, '[0, 0, 0, 0]')) f),
  '{7140, 9520, 4760, 1}'::bigint[], '2 kratki: 1 zł');
select is((select f.spend from private.build_flow(pg_temp.castle('[]'), pg_temp.way(3, '[0, 0, 0, 0]')) f),
  '{10710, 14280, 7140, 3}'::bigint[], '3 kratki: 3 zł');

select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000000125701", "role": "authenticated"}', true);
select pg_temp.start(pg_temp.castle('[]', 21, pg_temp.all_done(), '[30000, 30000, 30000, 2000]'));
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.way(3, '[30000, 30000, 30000, 2000]'))$$, 'PT422', 'economy_too_fast',
  'odcinek bez zapłaty odrzucony');
select throws_ok($$select pg_temp.push(pg_temp.way(3, '[26430, 25240, 27620, 2000]'))$$, 'PT422', 'economy_too_fast',
  'odcinek 3 kratek za cenę jednej odrzucony');
select lives_ok($$select pg_temp.push(pg_temp.way(3, '[19290, 15720, 22860, 1997]'))$$, 'opłacony odcinek przechodzi');
select is((select data -> 'grid' -> 'buildings' -> 4 from public.castles where player_id = '00000000-0000-0000-0000-000000125701'),
  '[12, 67, 0, 22, 20, 1, 1]'::jsonb, 'trzecia kratka w zamku właściciela');
select is_empty($$update public.castles set data = pg_temp.way(1, '[0, 0, 0, 0]')
  where player_id = '00000000-0000-0000-0000-000000125702' returning player_id$$, 'cudzy zamek: 0 wierszy');
reset role;
select pg_temp.start(pg_temp.castle('[]', 21, pg_temp.all_done() - 'O16', '[30000, 30000, 30000, 2000]'));
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.way(3, '[19290, 15720, 22860, 1997]', pg_temp.all_done() - 'O16'))$$, 'PT422',
  'building_locked', 'opłacony odcinek bez O16 odrzucony');

-- ---- gracz nie woła funkcji serwera ----
select throws_ok($$select private.build_cost(67, 21)$$, '42501', null, 'gracz nie wywoła build_cost');
select throws_ok($$select private.castle_buildings_problem('{}')$$, '42501', null, 'gracz nie wywoła castle_buildings_problem');
select throws_ok($$select * from private.segment_orders('{}')$$, '42501', null, 'gracz nie wywoła segment_orders');
reset role;
select is((select data -> 'grid' -> 'buildings' from public.castles where player_id = '00000000-0000-0000-0000-000000125702'),
  '[[1, 5, 1, 30, 30, 2, 2]]'::jsonb, 'cudzy zamek bez Drogi krytej');

select * from finish();
rollback;
