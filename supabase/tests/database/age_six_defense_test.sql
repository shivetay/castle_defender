-- Testy obrony epoki VI (#1085, ADR 0180, migracja `*_age_six_defense.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Stok (58, O20), Kazamata (59, O21), Reduta (60) i Fort zewnętrzny (61, oba O22) kosztują i budują się od
-- poziomu 26. Stok to 1×1 stawiany odcinkami, reszta 2×2 bez nakładania, z limitem z poziomu Dworu: 2–6 Kazamat i po 1–3
-- Reduty i Forty. Uczciwy zapis po opłaceniu odcinka Stoku przechodzi, a tańszy nie. Dodatkowe kratki Fosy wodnej płacą od
-- poziomu 11. Te same liczby liczy `tests/test_age_six_defense.gd`. Obcy gracz cudzego zamku nie zmieni, a gracz nie woła
-- funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(49);

-- Epoki V i VI są zamknięte dla graczy (`private.open_ages`, #1084, ADR 0182), a ten test sprawdza ich treść: otwiera je
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 6';

-- ---- koszt i czas od poziomu 26 ----
select is(private.build_cost(58, 26), '{5930, 11860, 2965, 0}'::bigint[], 'Stok VI.1');
select is(private.build_cost(59, 26), '{88950, 88950, 59300, 7116}'::bigint[], 'Kazamata VI.1');
select is(private.build_cost(60, 26), '{77090, 53370, 35580, 3558}'::bigint[], 'Reduta VI.1');
select is(private.build_cost(61, 26), '{83020, 65230, 41510, 4744}'::bigint[], 'Fort zewnętrzny VI.1');
select is(private.build_cost(59, 30), '{184500, 184500, 123000, 14760}'::bigint[], 'Kazamata VI.5');
select is((select array_agg(private.build_time_ms(k, 1) order by k) from generate_series(58, 61) k),
  '{10000, 70000, 50000, 60000}'::bigint[], 'czasy bazowe: 10, 70, 50 i 60 s');
select is(private.build_time_ms(58, 26), private.build_time_ms(39, 26), 'Stok rośnie w czasie jak fosy (ta sama baza 10 s)');
select is((select array_agg(private.new_building_ms(k, 26) - private.build_time_ms(k, 26) order by k) from generate_series(58, 61) k),
  '{0, 0, 0, 0}'::bigint[], 'nowy budynek: czas samego poziomu 26');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 59, 27, 0, 0, 2, 2]]}}') p), 2::bigint,
  'Kazamata VI.2: opłacone tylko poziomy 26 i 27');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 61, 0, 0, 0, 2, 2]]},
    "queue": {"orders": [{"building_id": 7, "level": 26}]}}') p), 1::bigint, 'nowy Fort w kolejce płaci poziom 26');
select is(private.queue_head_ms('{"grid": {"buildings": [[7, 60, 0, 0, 0, 2, 2]]},
    "queue": {"orders": [{"building_id": 7, "level": 26}]}}'), private.build_time_ms(60, 26), 'zlecenie Reduty: czas poziomu 26');
select is(private.build_cost(52, 21), '{35700, 28560, 19040, 2380}'::bigint[], 'Bastion bez zmian');

-- ---- siła celu PvP (Strength.fort_power; te same liczby sprawdza tests/test_age_six_defense.gd) ----
select is((select array_agg(private.defense_strength(jsonb_build_object('grid', jsonb_build_object('buildings',
    jsonb_build_array(jsonb_build_array(7, k, 26, 0, 0, 2, 2)))), '{}') order by k) from unnest('{52, 59, 60, 61}'::integer[]) k),
  '{358, 406, 291, 358}'::integer[], 'siła na VI.1: Bastion, Kazamata, Reduta i Fort');
select is(private.defense_strength('{"grid": {"buildings": [[7, 58, 26, 0, 0, 1, 1], [8, 59, 0, 2, 0, 2, 2]]}}', '{}'), 0,
  'Stok i plac budowy nie liczą się do siły');
select is(private.defense_strength('{"grid": {"buildings": [[7, 3, 26, 0, 0, 2, 2], [8, 41, 26, 2, 0, 2, 2]]}}', '{}'), 570,
  'Baszta i Basteja bez zmian');

-- ---- technologie ----
select is(private.tech_tree() -> 'O20', '[5, ["O19"]]'::jsonb, 'O20 Glacis: epoka VI, wymaga O19');
select is(private.tech_tree() -> 'O21', '[5, ["O17"]]'::jsonb, 'O21 Kazamaty sklepione: epoka VI, wymaga O17');
select is(private.tech_tree() -> 'O22', '[5, ["O19"]]'::jsonb, 'O22 Reduty: epoka VI, wymaga O19');
select is(private.research_tech_cost('O20'), '{158975, 264960, 105980, 0}'::bigint[], 'O20: koszt Obrony epoki VI, bez złota');
select is(private.research_tech_cost('O21'), '{145150, 241920, 96765, 0}'::bigint[], 'O21: tańsza, bo wymaga tylko O17');
select is(private.research_tech_cost('O22'), private.research_tech_cost('O20'), 'O22 kosztuje tyle co O20');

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
-- `p_n` budynków 2×2 rodzaju `p_kind` na poziomie 26 w rzędzie, ostatni jako plac budowy
create function pg_temp.row_of(p_kind integer, p_n integer) returns jsonb language sql as $$
  select jsonb_agg(jsonb_build_array(10 + i, p_kind, case when i = p_n then 0 else 26 end, i * 3, 2, 2, 2)) from generate_series(1, p_n) i
$$;
select is(private.castle_research_problem(pg_temp.castle('[]')), null, 'O20–O22 w epoce VI przechodzą');
select is(private.castle_research_problem(pg_temp.castle('[]', 25)), 'research_age', 'O20–O22 w epoce V odrzucone');
select is(private.castle_research_problem(pg_temp.castle('[]', 26, pg_temp.all_done() - 'O17')), 'research_locked', 'O21 bez O17 odrzucona');

-- ---- nowy budynek wymaga swojej technologii ----
select is((select array_agg(private.locked_new_building(pg_temp.castle('[]'),
      pg_temp.castle(jsonb_build_array(jsonb_build_array(7, v.kind, 26, 2, 2, v.side, v.side)), 26, pg_temp.all_done() - v.tech)) order by v.kind)
    from (values (58, 'O20', 1), (59, 'O21', 2), (60, 'O22', 2), (61, 'O22', 2)) v(kind, tech, side)),
  '{t, t, t, t}'::boolean[], 'bez O20, O21 i O22 odrzucone');
select is((select array_agg(private.locked_new_building(pg_temp.castle('[]'),
      pg_temp.castle(jsonb_build_array(jsonb_build_array(7, k, 26, 2, 2, 2, 2)))) order by k) from generate_series(58, 61) k),
  '{f, f, f, f}'::boolean[], 'z technologiami przechodzą');

-- ---- poziomy, kształt i nakładanie ----
select is(private.castle_buildings_problem(pg_temp.castle('[[3, 58, 26, 2, 2, 1, 1], [4, 59, 26, 4, 2, 2, 2], [5, 60, 26, 7, 2, 2, 2],
  [6, 61, 26, 10, 2, 2, 2]]')), null, 'po jednym z czterech budynków na VI.1 przechodzi');
select is((select array_agg(private.castle_buildings_problem(pg_temp.castle(jsonb_build_array(
      jsonb_build_array(7, v.kind, 25, 2, 2, v.side, v.side)))) order by v.kind)
    from (values (58, 1), (59, 2), (60, 2), (61, 2)) v(kind, side)),
  '{bad_building, bad_building, bad_building, bad_building}'::text[], 'poziom 25 odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 58, 26, 2, 2, 2, 2]]')), 'bad_building', 'Stok 2×2 odrzucony');
select is((select array_agg(private.castle_buildings_problem(pg_temp.castle(jsonb_build_array(
      jsonb_build_array(7, k, 26, 2, 2, 1, 1)))) order by k) from generate_series(59, 61) k),
  '{bad_building, bad_building, bad_building}'::text[], 'Kazamata, Reduta i Fort 1×1 odrzucone');
select is((select array_agg(private.castle_buildings_problem(pg_temp.castle(jsonb_build_array(
      jsonb_build_array(7, k, 26, 2, 2, 2, 2, 4)))) order by k) from generate_series(59, 61) k),
  '{bad_building, bad_building, bad_building}'::text[], 'ósme pole (grot) odrzucone');
select is((select array_agg(private.castle_buildings_problem(pg_temp.castle(jsonb_build_array(
      jsonb_build_array(7, k, 26, 2, 2, 2, 2), '[8, 1, 1, 3, 3, 1, 1]'::jsonb))) order by k) from generate_series(59, 61) k),
  '{bad_building, bad_building, bad_building}'::text[], 'na kratce muru odrzucone');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 59, 26, 2, 2, 2, 2], [8, 1, 1, 4, 2, 1, 1]]')), null,
  'mur tuż obok Kazamaty przechodzi');

-- ---- limity (z placem budowy) ----
select is((select array_agg(private.castle_buildings_problem(pg_temp.castle(pg_temp.row_of(v.kind, v.n), v.manor)) is null order by v.ord)
    from (values (1, 59, 2, 26), (2, 59, 3, 26), (3, 59, 6, 30), (4, 59, 7, 30), (5, 60, 1, 27), (6, 60, 2, 27), (7, 60, 2, 28),
      (8, 60, 3, 29), (9, 60, 3, 30), (10, 61, 1, 26), (11, 61, 2, 26), (12, 61, 3, 30), (13, 61, 4, 30)) v(ord, kind, n, manor)),
  '{t, f, t, f, t, f, t, f, t, t, f, t, f}'::boolean[], 'limity: Kazamata 2–6, Reduta i Fort 1–3');
select is((select array_agg(private.castle_buildings_problem(pg_temp.castle(jsonb_build_array(
      jsonb_build_array(7, k, 0, 2, 2, 2, 2)), 25)) order by k) from generate_series(59, 61) k),
  '{bad_building, bad_building, bad_building}'::text[], 'w epoce V nawet plac budowy odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle('[[7, 58, 26, 2, 2, 1, 1]]', 25)), 'building_over_manor', 'Stok w epoce V odrzucony');

-- ---- odcinki: dodatkowe kratki od startu rodzaju ----
create function pg_temp.sites(p_kind integer, p_n integer) returns jsonb language sql as $$
  select jsonb_agg(jsonb_build_array(9 + i, p_kind, 0, 19 + i, 20, 1, 1)) from generate_series(1, p_n) i
$$;
grant execute on function pg_temp.sites(integer, integer) to authenticated;
select is((select f.spend from private.build_flow(pg_temp.castle('[]'), pg_temp.castle(pg_temp.sites(58, 3), 26, pg_temp.all_done(),
    '[0, 0, 0, 0]', '[{"building_id": 10, "extra_ids": [11, 12], "level": 26}]')) f), '{17790, 35580, 8895, 3}'::bigint[],
  'odcinek 3 kratek Stoku: materiały ×3 i 3 zł');
select is((select f.spend from private.build_flow(pg_temp.castle('[]', 27), pg_temp.castle(pg_temp.sites(58, 3), 27, pg_temp.all_done(),
    '[0, 0, 0, 0]', '[{"building_id": 10, "extra_ids": [11, 12], "level": 27}]')) f), '{39150, 78300, 19575, 3}'::bigint[],
  'odcinek Stoku od razu na VI.2: oba poziomy ×3');
select is((select f.spend from private.build_flow(pg_temp.castle('[]'), pg_temp.castle(pg_temp.sites(39, 2), 26, pg_temp.all_done(),
    '[0, 0, 0, 0]', '[{"building_id": 10, "extra_ids": [11], "level": 11}]')) f), '{640, 1280, 960, 1}'::bigint[],
  'odcinek 2 kratek Fosy wodnej: dwa razy poziom 11, bez poziomów 1–10');

-- ---- zapis zamku przez gracza: właściciel tak, obcy nie ----
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000a8501'), ('00000000-0000-0000-0000-0000000a8502');
update public.players set created_at = now() - interval '600 days' where id = '00000000-0000-0000-0000-0000000a8501';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a8502', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

-- Stan początkowy wpisany wprost (bez wyzwalaczy), z czystym kredytem. Złoto zamku ma pokrycie w skrzyni Poborcy (gold_budget).
create function pg_temp.start(p_castle jsonb) returns void language plpgsql as $$
begin
  set local session_replication_role = replica;
  delete from public.castles where player_id = '00000000-0000-0000-0000-0000000a8501';
  insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-0000000a8501', 1085, 12, p_castle);
  insert into public.castle_tax (player_id, paid) values ('00000000-0000-0000-0000-0000000a8501', 4000)
    on conflict (player_id) do update set paid = excluded.paid;
  set local session_replication_role = origin;
end;
$$;
create function pg_temp.push(p_castle jsonb) returns void language sql as $$
  update public.castles set data = p_castle where player_id = '00000000-0000-0000-0000-0000000a8501'
$$;
create function pg_temp.slope(p_amounts jsonb) returns jsonb language sql as $$
  select pg_temp.castle(pg_temp.sites(58, 3), 26, pg_temp.all_done(), p_amounts,
    '[{"building_id": 10, "extra_ids": [11, 12], "kind": 58, "level": 26, "start_ms": 0}]')
$$;
create function pg_temp.redoubt(p_amounts jsonb, p_done jsonb default pg_temp.all_done()) returns jsonb language sql as $$
  select pg_temp.castle('[[10, 60, 0, 20, 20, 2, 2]]', 26, p_done, p_amounts, '[{"building_id": 10, "kind": 60, "level": 26, "start_ms": 0}]')
$$;
grant execute on function pg_temp.push(jsonb), pg_temp.slope(jsonb), pg_temp.redoubt(jsonb, jsonb) to authenticated;

select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a8501", "role": "authenticated"}', true);
select pg_temp.start(pg_temp.castle('[]', 26, pg_temp.all_done(), '[80000, 80000, 80000, 4000]'));
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.slope('[74070, 68140, 77035, 4000]'))$$, 'PT422', 'economy_too_fast',
  'odcinek Stoku za cenę jednej kratki odrzucony');
select lives_ok($$select pg_temp.push(pg_temp.slope('[62210, 44420, 71105, 3997]'))$$, 'uczciwy odcinek Stoku przechodzi');
reset role;
select pg_temp.start(pg_temp.castle('[]', 26, pg_temp.all_done(), '[80000, 80000, 80000, 4000]'));
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.redoubt('[80000, 80000, 80000, 4000]'))$$, 'PT422', 'economy_too_fast',
  'Reduta bez zapłaty odrzucona');
select lives_ok($$select pg_temp.push(pg_temp.redoubt('[2910, 26630, 44420, 442]'))$$, 'opłacona Reduta przechodzi');
select is_empty($$update public.castles set data = pg_temp.redoubt('[0, 0, 0, 0]')
  where player_id = '00000000-0000-0000-0000-0000000a8502' returning player_id$$, 'cudzy zamek: 0 wierszy');
reset role;
select pg_temp.start(pg_temp.castle('[]', 26, pg_temp.all_done() - 'O22', '[80000, 80000, 80000, 4000]'));
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.redoubt('[2910, 26630, 44420, 442]', pg_temp.all_done() - 'O22'))$$, 'PT422',
  'building_locked', 'opłacona Reduta bez O22 odrzucona');

-- ---- gracz nie woła funkcji serwera ----
select throws_ok($$select private.castle_buildings_problem('{}')$$, '42501', null, 'gracz nie wywoła castle_buildings_problem');
select throws_ok($$select private.build_cost(59, 26)$$, '42501', null, 'gracz nie wywoła build_cost');
select throws_ok($$select private.build_paid('{}')$$, '42501', null, 'gracz nie wywoła build_paid');
select throws_ok($$select private.tech_tree()$$, '42501', null, 'gracz nie wywoła tech_tree');
reset role;

select * from finish();
rollback;
