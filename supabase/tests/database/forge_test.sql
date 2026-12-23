-- Testy Kuźni (#463, migracja `*_forge.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Kuźnia (rodzaj 36, A48) kosztuje i buduje się od poziomu 11 z krzywej gry, poziomów 1–10 nie ma,
-- wymaga A48; miecz (24) i halabarda (25) są towarami zbrojowni (26 towarów, zapis starszego klienta z 22 albo 24
-- dalej przechodzi), ich przyrost ogranicza tempo przepisów, a zużycie drewna mieści się w górnej granicy zużycia.
-- Te same liczby liczy `tests/test_forge.gd`. Właściciel zapisuje swój zamek z Kuźnią i bronią, obcy gracz cudzego
-- nie zmieni, a gracz nie woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(31);

-- ---- koszt i czas od poziomu 11 ----
select is(private.build_cost(36, 11), '{3200, 1920, 960, 0}'::bigint[], 'Kuźnia III.1: 3200 procent kosztu bazowego');
select is(private.build_cost(36, 15), '{7600, 4560, 2280, 0}'::bigint[], 'Kuźnia III.5: 7600 procent');
select is(private.build_cost(35, 11), '{3200, 1280, 960, 0}'::bigint[], 'Kopalnia rudy bez zmian');
select is(private.build_time_ms(36, 11), 30250000::bigint, 'Kuźnia III.1: 55 s × 550');
select is(private.build_time_ms(36, 12), 38500000::bigint, 'Kuźnia III.2: 55 s × 700');
select is(private.build_time_ms(33, 1), 0::bigint, 'Targ dalej bez czasu budowy');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 36, 11, 0, 0, 2, 2]]}}') p),
  1::bigint, 'opłacony tylko poziom 11, bez poziomów 1–10');
select is(private.build_need_ms('{}', '{"grid": {"buildings": [[7, 36, 11, 0, 0, 2, 2]]}}'), 30250000::bigint,
  'nowa Kuźnia: czas samego poziomu 11');

-- ---- technologia ----
select ok(private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 36, 11, 0, 0, 2, 2]]}, "research": {"done": ["G1", "G4", "G22", "G23"]}}'),
  'nowa Kuźnia bez A48 odrzucona');
select ok(not private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 36, 11, 0, 0, 2, 2]]}, "research": {"done": ["G1", "G4", "G22", "G23", "A48"]}}'),
  'z A48 przechodzi');

-- ---- poziomy 1–10 nie istnieją ----
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 11, 0, 0, 4, 4], [7, 36, 5, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'), 'bad_building', 'Kuźnia na poziomie 5 odrzucona');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 11, 0, 0, 4, 4], [7, 36, 11, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'), null::text, 'Kuźnia III.1 przy Dworze III.1 przechodzi');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 10, 0, 0, 4, 4], [7, 36, 11, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G4", "G30"]}}'), 'building_over_manor', 'Kuźnia III.1 przy Dworze II.5 odrzucona');

-- ---- towary ----
select is(private.goods_recipes() -> 22, '[36, 1, 1, {"24": 1}]'::jsonb, 'Kuźnia: 1 cykl po 1 mieczu');
select is(private.goods_recipes() -> 23, '[36, 1, 1, {"25": 1}]'::jsonb, 'Kuźnia: 1 cykl po 1 halabardzie');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[26]))))), null::text, '26 towarów przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[24]))))), null::text, 'starszy klient z 24 towarami przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[25]))))), 'bad_goods', '25 towarów odrzucone');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[25]) || 1001)))), 'goods_over_capacity', 'halabardy ponad zbrojownię odrzucone');
select is(cardinality(private.goods_amounts(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(3, array[24])))))), 49, 'zapas starszego klienta: wszystkie 49 towarów (od #1091)');
select is((select array[min(rate) filter (where good = 24), min(rate) filter (where good = 25)]
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 36, 13, 0, 0, 2, 2]]}}')),
  '{20, 20}'::bigint[], 'tempo Kuźni III.3 przy pełnym skupieniu (#981): 20 mieczy albo 20 halabard na godzinę');
select is(private.consumption_max('{}', '{"grid": {"buildings": [[6, 36, 11, 0, 0, 2, 2]]}}'),
  '{48, 0, 0, 0}'::bigint[], 'zużycie Kuźni III.1: halabardy (3 drewna) × 8 × 2 przy pełnym skupieniu (#981)');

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

-- Zamek epoki III z Kuźnią III.1 i zapasem `p_goods` towarów (22, 24 albo 26 liczb).
create function pg_temp.castle(p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 11, 30, 30, 2, 2], [2, 36, 11, 10, 10, 2, 2]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "G22", "G23", "A48", "G30", "G31"]}'::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb, 'goods', jsonb_build_object('amounts', p_goods))
$$;
grant execute on function pg_temp.castle(jsonb) to authenticated;

-- Zapas: `n` towarów, na miejscu 24 (miecz) `p_swords`, na 25 (halabarda) `p_halberds`.
create function pg_temp.goods(p_swords integer, p_halberds integer, n integer default 26) returns jsonb language sql as $$
  select to_jsonb(array_fill(0, array[least(n, 24)])
    || case when n > 24 then array[p_swords, p_halberds] else '{}'::integer[] end)
$$;
grant execute on function pg_temp.goods(integer, integer, integer) to authenticated;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a4631';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (jak stan zaufany), np. żelazo z poprzedniej gry (#493).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = jsonb_set(data, '{goods,amounts}', p_goods) where player_id = '00000000-0000-0000-0000-0000000a4631';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a4631'),
  ('00000000-0000-0000-0000-0000000a4632');
-- konto sprzed 20 dni: zabudowa do Dworu III.1 i badania z czasu gry
update public.players set created_at = now() - interval '20 days' where id = '00000000-0000-0000-0000-0000000a4631';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a4632', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a4631", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a4631', 77, 8, pg_temp.castle(pg_temp.goods(0, 0)))$$,
  'gracz zakłada zamek epoki III z Kuźnią i 26 towarami');
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(8, 0))
  where player_id = '00000000-0000-0000-0000-0000000a4631'$$, 'PT422', 'goods_too_fast',
  '8 mieczy zaraz po zapisie odrzucone');
reset role;
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(8, 8))
  where player_id = '00000000-0000-0000-0000-0000000a4631'$$, 'PT422', 'goods_no_inputs', '8 mieczy i 8 halabard bez żelaza odrzucone (#493)');
reset role;
-- 16 żelaza w zbrojowni: Kuźnia zużywa 1 na miecz i 1 na halabardę
select pg_temp.server_goods(to_jsonb(array_fill(0, array[23]) || array[16, 0, 0]));
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(8, 8))
  where player_id = '00000000-0000-0000-0000-0000000a4631'$$, '8 mieczy i 8 halabard z 16 żelaza po godzinie przechodzi');
select lives_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(0, 0, 24))
  where player_id = '00000000-0000-0000-0000-0000000a4631'$$, 'zapis starszego klienta (24 towary) przechodzi');
select throws_ok($$update public.castles set data = jsonb_set(pg_temp.castle(pg_temp.goods(0, 0)), '{grid,buildings,1,2}', '3')
  where player_id = '00000000-0000-0000-0000-0000000a4631'$$, 'PT422', 'bad_building', 'Kuźnia na poziomie 3 odrzucona');
select is_empty($$update public.castles set data = pg_temp.castle(pg_temp.goods(0, 0))
  where player_id = '00000000-0000-0000-0000-0000000a4632' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.goods_recipes()$$, '42501', null, 'gracz nie wywoła goods_recipes');
select throws_ok($$select private.castle_goods_problem('{}')$$, '42501', null, 'gracz nie wywoła castle_goods_problem');
reset role;

select * from finish();
rollback;
