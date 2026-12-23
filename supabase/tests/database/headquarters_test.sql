-- Testy Sztabu (#1086, ADR 0231, migracja `*_headquarters.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Sztab (rodzaj 68) stoi od poziomu 26 bez technologii, jeden na zamek (z placem budowy), ma 7 pól i 2×2 bez
-- nakładania, kosztuje i buduje się z krzywej gry (także całe zlecenie, L22). Zamek epoki V go nie postawi. Dobosza (62)
-- szkoli Sztab, a nie Kwatery. Właściciel stawia Sztab za pełną cenę; za darmo i w cudzym zamku się nie da, a gracz nie woła
-- funkcji serwera. Te same liczby liczy `tests/test_headquarters.gd`. Testy biegną też na projekcie w chmurze, w transakcji,
-- która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(29);

-- Epoka VI jest zamknięta dla graczy (`private.open_ages`, ADR 0182), a ten test sprawdza jej treść: otwiera ją w swojej
-- transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 6';

-- ---- koszt i czas od poziomu 26 ----
select is(private.build_cost(68, 26), '{88950, 83020, 59300, 7116}'::bigint[], 'Sztab VI.1: 59300 procent kosztu bazowego');
select is(private.build_cost(68, 30), '{184500, 172200, 123000, 14760}'::bigint[], 'Sztab VI.5');
select is(private.build_cost(67, 21), '{3570, 4760, 2380, 0}'::bigint[], 'Droga kryta bez zmian');
select is(private.build_time_ms(68, 26), 630000000::bigint, 'Sztab VI.1: 70 s × 9000');
select is(private.build_time_ms(68, 30), 1050000000::bigint, 'Sztab VI.5: 70 s × 15000');
select is(private.new_building_ms(68, 26), 630000000::bigint, 'nowy Sztab: czas samego poziomu 26');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 68, 27, 0, 0, 2, 2]]}}') p), 2::bigint,
  'Sztab VI.2: opłacone tylko poziomy 26 i 27');
select is(private.queue_head_ms('{"grid": {"buildings": [[7, 68, 0, 0, 0, 2, 2]]},
    "queue": {"orders": [{"building_id": 7, "level": 26}]}}'), 630000000::bigint, 'plac budowy w kolejce: czas od 26');

-- p_codes i wszystkie ich wymagania z drzewka
create function pg_temp.done(p_codes text[]) returns jsonb language sql security definer set search_path = '' as $$
  with recursive need(code) as (
    select unnest(p_codes)
    union
    select r.v from need n, jsonb_array_elements_text(private.tech_tree() -> n.code -> 1) r(v))
  select jsonb_agg(code order by code collate "C") from need
$$;
create function pg_temp.all_done() returns jsonb language sql as
  $$select pg_temp.done('{O1, G1, A7, G30, G6, G31, A12, G32, O14, G33, O19, G15, O10, O20, O21, O22}')$$;
grant execute on function pg_temp.done(text[]), pg_temp.all_done() to authenticated;
-- zamek z Dworem `p_manor`, budynkami `p_more`, technologiami, zapasami i kolejką; Magazyn VI.1 mieści 89 500 sztuk
create function pg_temp.castle(p_more jsonb, p_manor integer default 26, p_done jsonb default pg_temp.all_done(),
    p_amounts jsonb default '[0, 0, 0, 0]', p_queue jsonb default '[]') returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2),
      jsonb_build_array(2, 25, p_manor, 40, 40, 2, 2)) || p_more),
    'research', jsonb_build_object('done', p_done), 'economy', jsonb_build_object('amounts', p_amounts),
    'queue', jsonb_build_object('orders', p_queue),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb))
$$;
grant execute on function pg_temp.castle(jsonb, integer, jsonb, jsonb, jsonb) to authenticated;

-- ---- bez technologii, poziomy, kształt i nakładanie ----
select ok(not private.locked_new_building(pg_temp.castle('[]'), pg_temp.castle('[[7, 68, 26, 2, 2, 2, 2]]')), 'bez własnej technologii');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 68, 26, 2, 2, 2, 2]]')), null, 'Sztab VI.1 przy Dworze VI.1 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 68, 25, 2, 2, 2, 2]]')), 'bad_building', 'Sztab na poziomie 25 odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 68, 26, 2, 2, 1, 1]]')), 'bad_building', 'Sztab 1×1 odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 68, 26, 2, 2, 2, 2, 4]]')), 'bad_building', 'ósme pole odrzucone');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 68, 26, 2, 2, 2, 2], [8, 1, 1, 3, 3, 1, 1]]')), 'bad_building',
  'na kratce muru odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 68, 27, 2, 2, 2, 2]]')), 'building_over_manor',
  'Sztab VI.2 przy Dworze VI.1 odrzucony');

-- ---- jeden na zamek, dopiero w epoce VI ----
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 68, 26, 2, 2, 2, 2], [8, 68, 0, 6, 2, 2, 2]]')), 'bad_building',
  'drugi Sztab odrzucony, także jako plac budowy');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 68, 0, 2, 2, 2, 2]]', 25)), 'bad_building',
  'w epoce V nawet plac budowy odrzucony');

-- ---- Dobosza szkoli Sztab ----
create function pg_temp.drummer(p_kind integer) returns table(missing boolean, need_ms numeric) language sql as $$
  select p.missing, p.need_ms from private.train_plan(pg_temp.castle(jsonb_build_array(jsonb_build_array(7, p_kind, 26, 2, 2, 2, 2))),
    jsonb_set(pg_temp.castle(jsonb_build_array(jsonb_build_array(7, p_kind, 26, 2, 2, 2, 2))), '{recruitment, squads}', '[[1, 62, 1]]')) p
  where p.kind = 68
$$;
select is(private.unit_rules() -> 62 -> 2, '68'::jsonb, 'budynek Dobosza: Sztab');
select ok((select missing from pg_temp.drummer(18)), 'Dobosz z samymi Kwaterami: brak budynku');
select ok((select not missing and need_ms = private.train_ms(62, 26) from pg_temp.drummer(68)), 'ze Sztabem: czas z poziomu Sztabu');

-- ---- zapis zamku przez gracza: właściciel tak, obcy nie ----
insert into auth.users (id) values ('00000000-0000-0000-0000-000000108601'), ('00000000-0000-0000-0000-000000108602');
update public.players set created_at = now() - interval '600 days' where id = '00000000-0000-0000-0000-000000108601';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-000000108602', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

-- Stan początkowy wpisany wprost (bez wyzwalaczy), z czystym kredytem. Złoto zamku ma pokrycie w skrzyni Poborcy (gold_budget).
create function pg_temp.start(p_castle jsonb) returns void language plpgsql as $$
begin
  set local session_replication_role = replica;
  delete from public.castles where player_id = '00000000-0000-0000-0000-000000108601';
  insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-000000108601', 1256, 12, p_castle);
  insert into public.castle_tax (player_id, paid) values ('00000000-0000-0000-0000-000000108601', 8000)
    on conflict (player_id) do update set paid = excluded.paid;
  set local session_replication_role = origin;
end;
$$;
create function pg_temp.push(p_castle jsonb) returns void language sql as $$
  update public.castles set data = p_castle where player_id = '00000000-0000-0000-0000-000000108601'
$$;
create function pg_temp.staff(p_amounts jsonb) returns jsonb language sql as $$
  select pg_temp.castle('[[10, 68, 0, 20, 20, 2, 2]]', 26, pg_temp.all_done(), p_amounts,
    '[{"building_id": 10, "kind": 68, "level": 26, "start_ms": 0}]')
$$;
grant execute on function pg_temp.push(jsonb), pg_temp.staff(jsonb) to authenticated;

-- ---- całe zlecenie w bilansie (L22): jeden poziom 26, cały koszt, bez poziomów 1–25 ----
select is((select f.spend from private.build_flow(pg_temp.castle('[]'), pg_temp.staff('[0, 0, 0, 0]')) f),
  '{88950, 83020, 59300, 7116}'::bigint[], 'zlecenie: jeden poziom, cały koszt');
select is((select f.spend || f.refund from private.build_flow(pg_temp.staff('[0, 0, 0, 0]'),
    pg_temp.castle('[[10, 68, 26, 20, 20, 2, 2]]')) f), '{0, 0, 0, 0, 0, 0, 0, 0}'::bigint[], 'ukończenie niczego nie dolicza');

select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000000108601", "role": "authenticated"}', true);
select pg_temp.start(pg_temp.castle('[]', 26, pg_temp.all_done(), '[89500, 89500, 89500, 8000]'));
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.staff('[89500, 89500, 89500, 8000]'))$$, 'PT422', 'economy_too_fast',
  'Sztab bez zapłaty odrzucony');
select lives_ok($$select pg_temp.push(pg_temp.staff('[550, 6480, 30200, 884]'))$$, 'opłacony Sztab przechodzi');
select is((select data -> 'grid' -> 'buildings' -> 2 from public.castles where player_id = '00000000-0000-0000-0000-000000108601'),
  '[10, 68, 0, 20, 20, 2, 2]'::jsonb, 'plac budowy Sztabu w zamku właściciela');
select is_empty($$update public.castles set data = pg_temp.staff('[0, 0, 0, 0]')
  where player_id = '00000000-0000-0000-0000-000000108602' returning player_id$$, 'cudzy zamek: 0 wierszy');

-- ---- gracz nie woła funkcji serwera ----
select throws_ok($$select private.build_cost(68, 26)$$, '42501', null, 'gracz nie wywoła build_cost');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
reset role;
select is((select data -> 'grid' -> 'buildings' from public.castles where player_id = '00000000-0000-0000-0000-000000108602'),
  '[[1, 5, 1, 30, 30, 2, 2]]'::jsonb, 'cudzy zamek bez Sztabu');

select * from finish();
rollback;
