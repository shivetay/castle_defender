-- Testy Rawelinu (#1256, ADR 0207, migracja `*_ravelin.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Rawelin (rodzaj 66) wymaga O16, kosztuje i buduje się od poziomu 21 z krzywej gry (także całe zlecenie,
-- L22), ma 7 pól i 2×2 bez nakładania, a limit z poziomu Dworu: 1 na V.1, 2 od V.3, 3 od V.5. Zamek epoki IV go nie
-- postawi. Siła obrony liczy go jak dzieło zewnętrzne. Właściciel stawia go za pełną cenę; za darmo, bez O16 i w cudzym
-- zamku się nie da, a gracz nie woła funkcji serwera. Te same liczby liczy `tests/test_ravelin.gd`. Testy biegną też na
-- projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(30);

-- Epoka VI jest zamknięta dla graczy (`private.open_ages`, ADR 0182), a ten test sprawdza jej treść: otwiera ją w swojej
-- transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 6';

-- ---- koszt i czas od poziomu 21 ----
select is(private.build_cost(66, 21), '{28560, 23800, 14280, 1428}'::bigint[], 'Rawelin V.1: 23800 procent kosztu bazowego');
select is(private.build_cost(66, 25), '{59280, 49400, 29640, 2964}'::bigint[], 'Rawelin V.5');
select is(private.build_cost(66, 30), '{147600, 123000, 73800, 7380}'::bigint[], 'Rawelin VI.5');
select is(private.build_cost(65, 16), '{7440, 13950, 3720, 0}'::bigint[], 'Barbakan bez zmian');
select is(private.build_time_ms(66, 21), 210000000::bigint, 'Rawelin V.1: 50 s × 4200');
select is(private.new_building_ms(66, 21), 210000000::bigint, 'nowy Rawelin: czas samego poziomu 21');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 66, 22, 0, 0, 2, 2]]}}') p), 2::bigint,
  'Rawelin V.2: opłacone tylko poziomy 21 i 22');
select is(private.queue_head_ms('{"grid": {"buildings": [[7, 66, 0, 0, 0, 2, 2]]},
    "queue": {"orders": [{"building_id": 7, "level": 21}]}}'), 210000000::bigint, 'plac budowy w kolejce: czas od 21');

-- ---- siła celu PvP (Strength.fort_power; te same liczby sprawdza tests/test_ravelin.gd) ----
select is(private.defense_strength('{"grid": {"buildings": [[7, 66, 21, 0, 0, 2, 2]]}}', '{}'), 222, 'Rawelin V.1 w sile obrony');
select is(private.defense_strength('{"grid": {"buildings": [[7, 66, 0, 0, 0, 2, 2]]}}', '{}'), 0, 'plac budowy się nie liczy');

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
-- `p_n` Rawelinów w rzędzie na poziomie 21, ostatni jako plac budowy
create function pg_temp.row_of(p_n integer) returns jsonb language sql as $$
  select jsonb_agg(jsonb_build_array(10 + i, 66, case when i = p_n then 0 else 21 end, i * 3, 2, 2, 2)) from generate_series(1, p_n) i
$$;

-- ---- technologia, poziomy, kształt i nakładanie ----
select ok(private.locked_new_building(pg_temp.castle('[]'), pg_temp.castle('[[7, 66, 21, 2, 2, 2, 2]]', 21, pg_temp.all_done() - 'O16')),
  'nowy Rawelin bez O16 odrzucony');
select ok(not private.locked_new_building(pg_temp.castle('[]'), pg_temp.castle('[[7, 66, 21, 2, 2, 2, 2]]')), 'z O16 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 66, 21, 2, 2, 2, 2]]')), null, 'Rawelin V.1 przy Dworze V.1 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 66, 20, 2, 2, 2, 2]]')), 'bad_building', 'Rawelin na poziomie 20 odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 66, 21, 2, 2, 1, 1]]')), 'bad_building', 'Rawelin 1×1 odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 66, 21, 2, 2, 2, 2, 4]]')), 'bad_building', 'ósme pole (grot) odrzucone');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 66, 21, 2, 2, 2, 2], [8, 1, 1, 3, 3, 1, 1]]')), 'bad_building',
  'na kratce muru odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 66, 22, 2, 2, 2, 2]]')), 'building_over_manor',
  'Rawelin V.2 przy Dworze V.1 odrzucony');

-- ---- limity (z placem budowy) ----
-- Dwór 30 to epoka VI: jej przejście wymaga O19 (`age_locked`)
select is((select array_agg(private.castle_buildings_problem(pg_temp.castle(pg_temp.row_of(v.n), v.manor,
      case when v.manor >= 26 then pg_temp.all_done() || '["O19"]'::jsonb else pg_temp.all_done() end)) is null order by v.ord)
    from (values (1, 1, 21), (2, 2, 21), (3, 2, 23), (4, 3, 24), (5, 3, 25), (6, 4, 25), (7, 3, 30), (8, 4, 30)) v(ord, n, manor)),
  '{t, f, t, f, t, f, t, f}'::boolean[], 'limity: 1 na V.1, 2 od V.3, 3 od V.5 i w epoce VI');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 66, 0, 2, 2, 2, 2]]', 20)),
  'bad_building', 'w epoce IV nawet plac budowy odrzucony');

-- ---- zapis zamku przez gracza: właściciel tak, obcy nie ----
insert into auth.users (id) values ('00000000-0000-0000-0000-000000125601'), ('00000000-0000-0000-0000-000000125602');
update public.players set created_at = now() - interval '600 days' where id = '00000000-0000-0000-0000-000000125601';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-000000125602', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

-- Stan początkowy wpisany wprost (bez wyzwalaczy), z czystym kredytem. Złoto zamku ma pokrycie w skrzyni Poborcy (gold_budget).
create function pg_temp.start(p_castle jsonb) returns void language plpgsql as $$
begin
  set local session_replication_role = replica;
  delete from public.castles where player_id = '00000000-0000-0000-0000-000000125601';
  insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-000000125601', 1256, 12, p_castle);
  insert into public.castle_tax (player_id, paid) values ('00000000-0000-0000-0000-000000125601', 2000)
    on conflict (player_id) do update set paid = excluded.paid;
  set local session_replication_role = origin;
end;
$$;
create function pg_temp.push(p_castle jsonb) returns void language sql as $$
  update public.castles set data = p_castle where player_id = '00000000-0000-0000-0000-000000125601'
$$;
create function pg_temp.ravelin(p_amounts jsonb, p_done jsonb default pg_temp.all_done()) returns jsonb language sql as $$
  select pg_temp.castle('[[10, 66, 0, 20, 20, 2, 2]]', 21, p_done, p_amounts, '[{"building_id": 10, "kind": 66, "level": 21, "start_ms": 0}]')
$$;
grant execute on function pg_temp.push(jsonb), pg_temp.ravelin(jsonb, jsonb) to authenticated;

-- ---- całe zlecenie w bilansie (L22): jeden poziom 21, cały koszt, bez poziomów 1–20 ----
select is((select f.spend from private.build_flow(pg_temp.castle('[]'), pg_temp.ravelin('[0, 0, 0, 0]')) f),
  '{28560, 23800, 14280, 1428}'::bigint[], 'zlecenie: jeden poziom, cały koszt');
select is((select f.spend || f.refund from private.build_flow(pg_temp.ravelin('[0, 0, 0, 0]'),
    pg_temp.castle('[[10, 66, 21, 20, 20, 2, 2]]')) f), '{0, 0, 0, 0, 0, 0, 0, 0}'::bigint[], 'ukończenie niczego nie dolicza');

select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000000125601", "role": "authenticated"}', true);
select pg_temp.start(pg_temp.castle('[]', 21, pg_temp.all_done(), '[30000, 30000, 30000, 2000]'));
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.ravelin('[30000, 30000, 30000, 2000]'))$$, 'PT422', 'economy_too_fast',
  'Rawelin bez zapłaty odrzucony');
select lives_ok($$select pg_temp.push(pg_temp.ravelin('[1440, 6200, 15720, 572]'))$$, 'opłacony Rawelin przechodzi');
select is((select data -> 'grid' -> 'buildings' -> 2 from public.castles where player_id = '00000000-0000-0000-0000-000000125601'),
  '[10, 66, 0, 20, 20, 2, 2]'::jsonb, 'plac budowy Rawelinu w zamku właściciela');
select is_empty($$update public.castles set data = pg_temp.ravelin('[0, 0, 0, 0]')
  where player_id = '00000000-0000-0000-0000-000000125602' returning player_id$$, 'cudzy zamek: 0 wierszy');
reset role;
select pg_temp.start(pg_temp.castle('[]', 21, pg_temp.all_done() - 'O16', '[30000, 30000, 30000, 2000]'));
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.ravelin('[1440, 6200, 15720, 572]', pg_temp.all_done() - 'O16'))$$, 'PT422',
  'building_locked', 'opłacony Rawelin bez O16 odrzucony');

-- ---- gracz nie woła funkcji serwera ----
select throws_ok($$select private.build_cost(66, 21)$$, '42501', null, 'gracz nie wywoła build_cost');
select throws_ok($$select private.defense_strength('{}', '{}')$$, '42501', null, 'gracz nie wywoła defense_strength');
reset role;
select is((select data -> 'grid' -> 'buildings' from public.castles where player_id = '00000000-0000-0000-0000-000000125602'),
  '[[1, 5, 1, 30, 30, 2, 2]]'::jsonb, 'cudzy zamek bez Rawelinu');

select * from finish();
rollback;
