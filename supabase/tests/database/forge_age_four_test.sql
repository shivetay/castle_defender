-- Testy wytwórców epoki IV (#621, migracja `*_forge_age_four.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: od poziomu 16 Kuźnia (36) robi topór żelazny (31) i pikę (32), Płatnerz (37) napierśnik (33), a Strzałmistrz
-- (12) kule (34); budynek epoki III (poziom do 15) nowych towarów nie robi. Zbrojownia ma 35 towarów, a zapis starszego
-- klienta z 31 dalej przechodzi. Bilans zużycia (#493) liczy żelazo (napierśnik także skórę). Te same liczby liczy
-- `tests/test_forge_age_four.gd`. Właściciel zamku epoki IV zapisuje piki z żelaza, zamek epoki III ich nie dostaje,
-- obcy gracz cudzego zamku nie zmieni, a gracz nie woła funkcji serwera.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(31);

-- ---- przepisy ----
select is(jsonb_array_length(private.goods_recipes()), 48, '48 przepisów (od #643 z saletrą, od #965 z pistoletem)');
select is(private.goods_recipes() -> 30, '[36, 16, 1, {"31": 1}]'::jsonb, 'Kuźnia od 16: topór żelazny');
select is(private.goods_recipes() -> 31, '[36, 16, 1, {"32": 1}]'::jsonb, 'Kuźnia od 16: pika');
select is(private.goods_recipes() -> 32, '[37, 16, 1, {"33": 1}]'::jsonb, 'Płatnerz od 16: napierśnik');
select is(private.goods_recipes() -> 33, '[12, 16, 3, {"34": 10}]'::jsonb, 'Strzałmistrz od 16: 10 kul na cykl');
select is(private.goods_recipes() -> 29, '[43, 1, 1, {"30": 1}]'::jsonb, 'hakownica bez zmian');
select is(private.goods_recipe_inputs() -> 30, '{"23": 1}'::jsonb, 'topór: 1 żelazo');
select is(private.goods_recipe_inputs() -> 31, '{"23": 1}'::jsonb, 'pika: 1 żelazo');
select is(private.goods_recipe_inputs() -> 32, '{"1": 1, "23": 2}'::jsonb, 'napierśnik: 2 żelaza i skóra');
select is(private.goods_recipe_inputs() -> 33, '{"23": 1}'::jsonb, 'kule: 1 żelazo');

-- ---- tempo: nic w epoce III, od IV.1 ----
select is((select array[min(rate) filter (where good = 31), min(rate) filter (where good = 32),
      min(rate) filter (where good = 33), min(rate) filter (where good = 34)]
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 36, 15, 0, 0, 2, 2], [7, 37, 15, 4, 0, 2, 2],
      [8, 12, 15, 8, 0, 2, 2]]}}')), '{0, 0, 0, 0}'::bigint[], 'budynki III.5: bez nowych towarów');
select is((select array[min(rate) filter (where good = 31), min(rate) filter (where good = 32),
      min(rate) filter (where good = 33), min(rate) filter (where good = 34), count(*)]
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 36, 16, 0, 0, 2, 2], [7, 37, 16, 4, 0, 2, 2],
      [8, 12, 16, 8, 0, 2, 2]]}}')), '{65, 65, 39, 1600, 49}'::bigint[],
  'IV.1 przy pełnym skupieniu (#981): 65 toporów, 65 pik (Kuźnia ×5), 39 napierśników (×3) i 1600 kul (×4) na godzinę, plan 49 towarów (od #1091)');
select is(private.consumption_max('{}', '{"grid": {"buildings": [[6, 36, 15, 0, 0, 2, 2]]}}'), '{72, 0, 0, 0}'::bigint[],
  'Kuźnia III.5: halabardy (3 drewna) × 12 × 2 przy pełnym skupieniu (#981), bez przepisów epoki IV');
select is(private.consumption_max('{}', '{"grid": {"buildings": [[6, 36, 16, 0, 0, 2, 2]]}}'), '{260, 0, 0, 0}'::bigint[],
  'Kuźnia IV.1: piki (4 drewna) × 13 × 5 przepisów przy pełnym skupieniu (#981), bez złota (ADR 0033)');

-- ---- zbrojownia ----
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[35]))))), null::text, '35 towarów przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[31]))))), null::text, 'starszy klient z 31 towarami przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[34]))))), 'bad_goods', '34 towary odrzucone');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[34]) || 1001)))), 'goods_over_capacity', 'kule ponad zbrojownię odrzucone');
select is((select array_agg(b.need_all order by b.good) from private.goods_balance(
      '{"grid": {"buildings": [[6, 37, 16, 0, 0, 2, 2]]}}',
      jsonb_build_object('grid', '{"buildings": [[6, 37, 16, 0, 0, 2, 2]]}'::jsonb, 'goods',
        jsonb_build_object('amounts', to_jsonb(array_fill(0, array[33]) || 5 || 0))), '[]', 3600000) b
    where b.good in (1, 23)), '{5, 10}'::bigint[], '5 napierśników: zużyte 5 skór i 10 żelaza');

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

-- Zamek z Dworem i Kuźnią na poziomie `p_level` (16: epoka IV, 15: epoka III) i zapasem `p_goods`.
create function pg_temp.castle(p_goods jsonb, p_level integer default 16) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_level, 30, 30, 2, 2), jsonb_build_array(2, 36, p_level, 10, 10, 2, 2))),
    'research', '{"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "G30", "G31", "G32"]}'::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb, 'goods', jsonb_build_object('amounts', p_goods))
$$;
grant execute on function pg_temp.castle(jsonb, integer) to authenticated;

-- Zapas: `n` towarów, na miejscu 32 (pika) `p_pike` (gdy się mieści).
create function pg_temp.goods(p_pike integer, n integer default 35) returns jsonb language sql as $$
  select case when n > 32 then jsonb_set(to_jsonb(array_fill(0, array[n])), '{32}', to_jsonb(p_pike))
    else to_jsonb(array_fill(0, array[n])) end
$$;
grant execute on function pg_temp.goods(integer, integer) to authenticated;

-- Serwer ustawia zamkowi `p_player` żelazo (23) w zbrojowni bez wyzwalaczy (jak stan zaufany, #493).
create function pg_temp.server_iron(p_player uuid, p_iron integer) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = jsonb_set(data, '{goods,amounts}',
    jsonb_set(to_jsonb(array_fill(0, array[35])), '{23}', to_jsonb(p_iron))) where player_id = p_player;
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_player uuid, p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = p_player;
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a6211'),
  ('00000000-0000-0000-0000-0000000a6212'),
  ('00000000-0000-0000-0000-0000000a6213');
-- konta sprzed 60 dni: zabudowa do Dworu IV.1 i badania z czasu gry
update public.players set created_at = now() - interval '60 days' where id in ('00000000-0000-0000-0000-0000000a6211',
  '00000000-0000-0000-0000-0000000a6213');
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a6212', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a6211", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a6211', 77, 8, pg_temp.castle(pg_temp.goods(0)))$$,
  'właściciel zakłada zamek epoki IV z Kuźnią IV.1 i 35 towarami');
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(10))
  where player_id = '00000000-0000-0000-0000-0000000a6211'$$, 'PT422', 'goods_too_fast',
  '10 pik zaraz po zapisie odrzucone (do 65 na godzinę przy pełnym skupieniu, #981)');
reset role;
select pg_temp.age_castle('00000000-0000-0000-0000-0000000a6211', interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(5))
  where player_id = '00000000-0000-0000-0000-0000000a6211'$$, 'PT422', 'goods_no_inputs',
  '5 pik bez żelaza odrzucone (#493)');
reset role;
select pg_temp.server_iron('00000000-0000-0000-0000-0000000a6211', 5);
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(5))
  where player_id = '00000000-0000-0000-0000-0000000a6211'$$, '5 pik po godzinie z 5 żelaza przechodzi');
select ok((select (data -> 'goods' -> 'amounts' ->> 32)::integer = 5 from public.castles
    where player_id = '00000000-0000-0000-0000-0000000a6211'), '5 pik w zbrojowni właściciela');
select lives_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(0, 31))
  where player_id = '00000000-0000-0000-0000-0000000a6211'$$, 'zapis starszego klienta (31 towarów) przechodzi');
select is_empty($$update public.castles set data = pg_temp.castle(pg_temp.goods(0))
  where player_id = '00000000-0000-0000-0000-0000000a6212' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.goods_recipes()$$, '42501', null, 'gracz nie wywoła goods_recipes');
reset role;
select is((select data -> 'grid' -> 'buildings' from public.castles where player_id = '00000000-0000-0000-0000-0000000a6212'),
  '[[1, 5, 1, 30, 30, 2, 2]]'::jsonb, 'cudzy zamek bez zmian');

-- zamek epoki III (Dwór i Kuźnia III.5) nie dostanie pik nawet z żelazem
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a6213", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a6213', 77, 8, pg_temp.castle(pg_temp.goods(0), 15))$$,
  'właściciel zakłada zamek epoki III z Kuźnią III.5');
reset role;
select pg_temp.age_castle('00000000-0000-0000-0000-0000000a6213', interval '1 hour');
select pg_temp.server_iron('00000000-0000-0000-0000-0000000a6213', 5);
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(1), 15)
  where player_id = '00000000-0000-0000-0000-0000000a6213'$$, 'PT422', 'goods_too_fast',
  'pika w zamku epoki III odrzucona');
reset role;
set local role anon;
select throws_ok($$select private.castle_goods_problem('{}')$$, '42501', null, 'anon nie wywoła castle_goods_problem');
reset role;

select * from finish();
rollback;
