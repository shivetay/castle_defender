-- Koszt sprawdzeń zapisu dużego zamku (docs/LEKCJE.md, L13), uruchamiane przez `supabase test db` (pgTAP).
-- 1. Szybsze czytanie siatki daje to samo co wzór na `private.json_int`, także dla zepsutych zapisów.
-- 2. Reguły funkcji, które liczą wspólną wartość raz: epoki technologii, blokady budynków, koszt budowy i badań.
-- 3. Strażnik kosztu: liczba wywołań funkcji przy zapisie zamku z ~500 budynkami. Liczba wywołań nie zależy od
--    maszyny, więc test nie pada od wolnego CI. Gdy padnie po Twojej zmianie, licz wartość raz i trzymaj ją
--    w zmiennej albo w `with ... as materialized`, zamiast podnosić próg.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(29);

-- Epoki V i VI są zamknięte dla graczy (`private.open_ages`, #1084, ADR 0178), a ten test sprawdza ich progi: otwiera je
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 6';

-- ---- 1. wzór: definicje sprzed zmiany ----
create function pg_temp.ref_rows(p_castle jsonb) returns table(id bigint, kind bigint, lvl bigint, ord bigint)
language sql as $$
  select * from (
    select private.json_int(x.e -> 0, 1, 2147483647) as id, private.json_int(x.e -> 1, 0, 2147483647) as kind,
      private.json_int(x.e -> 2, -2147483648, 2147483647) as lvl, x.ord
    from jsonb_array_elements(case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
        then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end) with ordinality as x(e, ord)
    where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end) b
  where b.id is not null and b.kind is not null and b.lvl is not null
$$;

create temp table cases (n serial, castle jsonb);
insert into cases (castle) values
  (null), ('null'), ('5'), ('[]'), ('{}'), ('{"grid": null}'), ('{"grid": []}'), ('{"grid": {"buildings": 5}}'),
  ('{"grid": {"buildings": {}}}'), ('{"grid": {"buildings": []}}');
-- każda zła wartość w każdym z trzech pól budynku, obok poprawnego Dworu i budynku z tym samym id
insert into cases (castle)
select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
    jsonb_set('[7, 5, 11, 1, 1, 4, 4]', array[f::text], v),
    '[7, 26, 3, 5, 5, 1, 1]'::jsonb, '[9, 5, 6, 9, 9, 4, 4]'::jsonb, '[1, 5, 1]'::jsonb, '"x"'::jsonb, 'null'::jsonb,
    '[3, 52, 21, 5, 5, 2, 2, 4]'::jsonb)),
  'research', '{"done": ["O1", "G1", "A7", "G6", "A12", "O14"]}'::jsonb)
from generate_series(0, 2) f,
  unnest(array['null', 'true', '"5"', '5', '5.0', '5.5', '-1', '0', '31', '2147483647', '2147483648', '-2147483648',
    '-2147483649', '1e30', '1e-9', '{}', '[]', '[5]']::jsonb[]) v;

select is((select count(*)::integer from cases), 64, 'zestaw zapisów do porównania');
select is_empty($$
  select c.n, l.id, l.kind, l.level from cases c, private.castle_levels(c.castle) l
  except all
  select n, id, kind, lvl from (select distinct on (c.n, r.id) c.n, r.id, r.kind, r.lvl
    from cases c, pg_temp.ref_rows(c.castle) r order by c.n, r.id, r.ord) x$$,
  'castle_levels: nic ponad wzór');
select is_empty($$
  select n, id, kind, lvl from (select distinct on (c.n, r.id) c.n, r.id, r.kind, r.lvl
    from cases c, pg_temp.ref_rows(c.castle) r order by c.n, r.id, r.ord) x
  except all
  select c.n, l.id, l.kind, l.level from cases c, private.castle_levels(c.castle) l$$,
  'castle_levels: nic nie brakuje');
select is_empty($$
  select c.n, b.id, b.kind, b.level::bigint from cases c, private.castle_buildings(c.castle) b
  except all
  select c.n, l.id, l.kind, least(greatest(l.level, 0), 30) from cases c, private.castle_levels(c.castle) l$$,
  'castle_buildings: te same budynki z poziomem 0..30');
select is((select count(*) from cases c, private.castle_buildings(c.castle)),
  (select count(*) from cases c, private.castle_levels(c.castle)), 'castle_buildings: tyle samo budynków');
select is_empty($$
  select c.n, private.castle_manor_level(c.castle)::bigint from cases c
  except all
  select c.n, coalesce((select least(greatest(r.lvl, 0), 30) from pg_temp.ref_rows(c.castle) r
    where r.kind = 5 order by r.id limit 1), 0) from cases c$$,
  'castle_manor_level: Dwór jak we wzorze');
select is_empty($$
  select c.n, private.castle_age(c.castle)::bigint from cases c
  except all
  select c.n, case when c.castle -> 'research' is null then 0
    else (array[0, 1, 2, 3, 4, 4])[greatest(private.castle_manor_level(c.castle) - 1, 0) / 5 + 1] end from cases c$$,
  'castle_age: epoka z Dworu i zbadanych przejść');

-- miejsce i trofeum szukane po rodzaju: te same budynki co przy `json_int`, także gdy rodzaj jest zepsuty
create temp table kinds as
select v, jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array('"x"'::jsonb, '[1, 33, 1]'::jsonb,
    jsonb_build_array(2, v, 1, 7, 8, 1, 1, 3, 2), '[3, 33, 1, 20, 21, 1, 1]'::jsonb, '[4, 50, 1, 22, 23, 1, 1, 4, 1]'::jsonb))) as castle
from unnest(array['null', '"33"', '33', '33.0', '33.5', '50', '50.0', '"50"', '0', '-1', '2147483648', '1e30', '[33]', '{}']::jsonb[]) v;
select is_empty($$
  select k.v, p.kind from kinds k, (values (33), (50), (0), (-1), (null)) p(kind)
  where private.fixed_rect(k.castle, p.kind) is distinct from (
    select jsonb_build_array(x.e -> 3, x.e -> 4, x.e -> 5, x.e -> 6)
    from jsonb_array_elements(k.castle -> 'grid' -> 'buildings') with ordinality x(e, ord)
    where case when jsonb_typeof(x.e) = 'array' then jsonb_array_length(x.e) >= 7 else false end
      and private.json_int(x.e -> 1, 0, 2147483647) = p.kind order by x.ord limit 1)$$,
  'fixed_rect: ten sam budynek co we wzorze');
select is_empty($$
  select k.v from kinds k
  where (select count(*) from private.castle_trophies(k.castle))
    <> 1 + coalesce((private.json_int(k.v, 0, 2147483647) = 50)::integer, 0)
    or (select count(*) from private.castle_trophies(k.castle) t where t.well_formed and t.season in (3, 4))
    <> 1 + coalesce((private.json_int(k.v, 0, 2147483647) = 50)::integer, 0)$$,
  'castle_trophies: te same trofea co we wzorze');

-- ---- 2. reguły funkcji, które liczą wspólną wartość raz ----
-- zamek z Dworem epoki a i wszystkimi technologiami do epoki t
create function pg_temp.aged(a integer, t integer, p_queue jsonb default '[]') returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, a * 5 + 1, 30, 30, 4, 4))),
    'research', jsonb_build_object('done', (select jsonb_agg(k.key) from jsonb_each(private.tech_tree()) k
        where (k.value ->> 0)::integer <= t), 'queue', p_queue))
$$;
select is_empty($$
  select a, t, private.castle_research_problem(pg_temp.aged(a, t)) from generate_series(0, 5) a, generate_series(0, 4) t
  where private.castle_research_problem(pg_temp.aged(a, t)) is distinct from case when t > a then 'research_age' end$$,
  'castle_research_problem: technologia ponad epokę zamku odrzucona w każdej z 30 par');
select is(private.castle_research_problem('{"research": {"done": ["A4"]}}'), 'research_locked',
  'castle_research_problem: A4 bez wymaganej A1 odrzucone');

-- próg poziomu i technologia: (rodzaj, poziom, technologia) z `locked_new_building`
create temp table gates (kind integer, lvl integer, tech text);
insert into gates values (42, 6, 'U3'), (54, 7, 'G32'), (55, 13, 'G15'), (5, 6, 'G30'), (5, 11, 'G31'), (5, 16, 'G32'), (5, 21, 'G33'), (5, 26, 'G15');
create function pg_temp.one(p_kind integer, p_lvl integer, p_done jsonb, p_order integer default null) returns jsonb
language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(9, p_kind, p_lvl, 30, 30, 1, 1))),
    'queue', jsonb_build_object('orders', case when p_order is null then '[]'::jsonb
      else jsonb_build_array(jsonb_build_object('building_id', 9, 'level', p_order)) end),
    'research', jsonb_build_object('done', p_done))
$$;
select is_empty($$select * from gates where not private.locked_new_building(pg_temp.one(kind, lvl - 1, '[]'), pg_temp.one(kind, lvl, '[]'))
  or not private.locked_new_building(pg_temp.one(kind, lvl - 1, '[]'), pg_temp.one(kind, lvl - 1, '[]', lvl))$$,
  'locked_new_building: próg bez technologii zablokowany, w zabudowie i w kolejce');
select is_empty($$select * from gates where
  private.locked_new_building(pg_temp.one(kind, lvl - 1, '[]'), pg_temp.one(kind, lvl, jsonb_build_array(tech)))
  or private.locked_new_building(pg_temp.one(kind, lvl, '[]'), pg_temp.one(kind, lvl, '[]'))$$,
  'locked_new_building: z technologią albo z poziomem sprzed zmiany wolno');

-- wydatek: suma kosztów nowych poziomów; zwrot: zlecenie, które zniknęło bez poziomu
select is((select f.spend from private.build_flow(pg_temp.one(26, 1, '[]'), pg_temp.one(26, 3, '[]', 4)) f),
  (select array_agg(s order by i) from (select i, sum((private.build_cost(26, l))[i])::bigint s
    from generate_series(1, 4) i, generate_series(2, 4) l group by i) x), 'build_flow: koszt poziomów 2, 3 i zlecenia 4');
select is((select f.refund from private.build_flow(pg_temp.one(26, 1, '[]', 2), pg_temp.one(26, 1, '[]')) f),
  (select array_agg((private.build_cost(26, 2))[i]::bigint order by i) from generate_series(1, 4) i),
  'build_flow: zwrot anulowanego zlecenia');

-- skrót w `other_spend` jest poprawny tylko, póki `research_spend` czyta wyłącznie `research`
select is_empty($$
  select a from generate_series(0, 4) a
  where private.research_spend(pg_temp.aged(a, a, '["A1", "S1"]'), pg_temp.aged(4 - a, a, '["A1", "S1"]') || '{"economy": {"amounts": [1, 2, 3, 4]},
      "goods": {"a": 1}, "queue": {"orders": [1]}, "recruitment": {}, "generals": {}, "profile": {}}')
    is distinct from array[0, 0, 0, 0]::bigint[]$$,
  'research_spend: to samo `research` nic nie kosztuje, cokolwiek zmieni się obok');

-- ---- 3. koszt zapisu dużego zamku ----
set local track_functions = 'all';
-- plan ogólny, jak na długo otwartym połączeniu PostgREST: wyrażenia bez kolumn nie zwijają się przy planowaniu
set local plan_cache_mode = force_generic_plan;
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000013a1');

-- Dwór, donżon, Chata drwala i 500 odcinków palisady (WALL_KIND = 26)
create function pg_temp.big(p_wood integer, p_extra jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', '{"castle_name": "T"}'::jsonb,
    'grid', jsonb_build_object('buildings',
      '[[1, 5, 5, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2], [3, 4, 1, 10, 10, 2, 2], [4, 18, 1, 50, 50, 3, 3]]'::jsonb
      || (select jsonb_agg(jsonb_build_array(i + 10, 26, 1, i % 64, i / 64, 1, 1)) from generate_series(0, 499) i)),
    'economy', jsonb_build_object('amounts', jsonb_build_array(p_wood, 280, 230, 50)),
    'queue', '{"orders": []}'::jsonb,
    'research', '{"done": ["A1", "A2", "O1", "G1", "G2"]}'::jsonb,
    'recruitment', '{"squads": [[1, 0, 10]], "orders": []}'::jsonb) || p_extra
$$;

create function pg_temp.calls(p_fn text) returns bigint language sql volatile as $$
  select coalesce(sum(f.calls), 0)::bigint from pg_stat_xact_user_functions f
  where f.schemaname = 'private' and f.funcname = p_fn
$$;

create temp table cost (push text, fn text, calls bigint);

-- Zapis gracza z podanym zamkiem; do `cost` idzie, ile razy policzyła się każda funkcja.
create function pg_temp.push(p_name text, p_data jsonb) returns void language plpgsql as $$
declare
  v_fns text[] := array['castle_levels', 'json_int', 'castle_age', 'build_paid', 'research_spend', 'goods_balance',
    'castle_economy_problem', 'castle_stock_problem'];
  v_before bigint[];
begin
  set local session_replication_role = replica;
  delete from public.castles where player_id = '00000000-0000-0000-0000-0000000013a1';
  insert into public.castles (player_id, map_seed, save_version, data, updated_at)
  values ('00000000-0000-0000-0000-0000000013a1', 131, 12, pg_temp.big(300), now() - interval '1 hour');
  set local session_replication_role = origin;
  v_before := array(select pg_temp.calls(f) from unnest(v_fns) with ordinality u(f, o) order by o);
  perform set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000013a1", "role": "authenticated"}', true);
  set local role authenticated;
  update public.castles set data = p_data where player_id = '00000000-0000-0000-0000-0000000013a1';
  reset role;
  insert into cost select p_name, u.f, pg_temp.calls(u.f) - v_before[u.o] from unnest(v_fns) with ordinality u(f, o);
end;
$$;

select lives_ok($$select pg_temp.push('zapasy', pg_temp.big(310))$$, 'duży zamek: zwykły zapis przechodzi');
select lives_ok($$select pg_temp.push('budowa', jsonb_set(pg_temp.big(310), '{grid,buildings,6,2}', '2'))$$,
  'duży zamek: zapis z ulepszonym odcinkiem przechodzi');
select lives_ok($$select pg_temp.push('wojsko', pg_temp.big(310, '{"recruitment": {"squads": [], "orders": []}}'))$$,
  'duży zamek: zapis ze zmianą wojska przechodzi');

-- przed zmianą: 155927 przy zwykłym zapisie i 364730 przy budowie; po zmianie 753 i 3916
select cmp_ok((select max(calls) from cost where fn = 'json_int'), '<', 4500::bigint,
  'json_int nie liczy się trzy razy na budynek przy każdym czytaniu siatki (504 budynki)');
select cmp_ok((select calls from cost where fn = 'json_int' and push = 'zapasy'), '<', 1000::bigint,
  'zwykły zapis: żadne sprawdzenie nie woła json_int dla każdego budynku więcej niż raz');
select cmp_ok((select calls from cost where fn = 'castle_levels' and push = 'zapasy'), '<', 35::bigint,
  'zwykły zapis: siatka czytana najwyżej 34 razy (jest 29)');
select cmp_ok((select calls from cost where fn = 'castle_levels' and push = 'budowa'), '<', 70::bigint,
  'zapis z budową: siatka czytana najwyżej 69 razy (było 77, jest 63)');
select cmp_ok((select calls from cost where fn = 'build_paid' and push = 'budowa'), '<', 6::bigint,
  'zapis z budową: opłacone poziomy najwyżej 5 razy (było 10, jest 3)');
select cmp_ok((select calls from cost where fn = 'castle_age' and push = 'budowa'), '<', 14::bigint,
  'epoka zamku nie liczy się przy każdej z 5 technologii (było 16, jest 11)');
select is((select sum(calls) from cost where fn = 'research_spend'), 0::numeric,
  'bez zmiany badań ich koszt się nie liczy');

-- te same dane dwa razy (bilans towarów dla wojska i skupienia, budżet złota przed scaleniem łupu): było po 2
select is((select max(calls) from cost where fn = 'goods_balance'), 1::bigint,
  'bilans towarów liczy się raz na zapis');
select is((select max(calls) from cost where fn = 'castle_economy_problem'), 1::bigint,
  'budżet złota liczy się raz na zapis, po scaleniu łupu');
select is((select max(calls) from cost where fn = 'castle_stock_problem'), 2::bigint,
  'kształt i pojemność zapasów: przed bilansem i po scaleniu łupu');

select * from finish();
rollback;
