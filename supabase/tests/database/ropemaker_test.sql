-- Testy Powroźnika i liny (#819, migracja `*_ropemaker.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Powroźnik (rodzaj 49) kosztuje i buduje się od poziomu 6 z krzywej gry (czas jak Cięciwiarz), wymaga G29,
-- a zapis z nim na poziomie 1–5 jest odrzucany. G29 jest w drzewku (epoka II, wymaga G20). Przepis: 3 lnu (5) → 1 lina
-- (37), 8–15 na godzinę na II.1–II.5, bez surowców. Linę zużywa Taran (1, obok 2 mokrych skór) i Perriera (2).
-- Te same liczby liczy `tests/test_ropemaker.gd`. Właściciel zapisuje swój zamek z Powroźnikiem po G29, obcy gracz
-- cudzego nie zmieni, a gracz nie woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji,
-- która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(38);

-- ---- koszt i czas od poziomu 6 ----
select is(private.build_cost(49, 6), '{680, 0, 170, 0}'::bigint[], 'Powroźnik II.1: 850 procent kosztu bazowego');
select is(private.build_cost(49, 10), '{2000, 0, 500, 0}'::bigint[], 'Powroźnik II.5: 2500 procent');
select is(private.build_time_ms(49, 6), private.build_time_ms(10, 6), 'Powroźnik II.1: czas jak Cięciwiarz');
select is(private.build_time_ms(49, 1), 40000::bigint, 'czas poziomu bazowego: 40 s');
select is(private.build_time_ms(48, 6), 1100000::bigint, 'Częstokół bez zmian');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 49, 6, 0, 0, 2, 2]]}}') p),
  1::bigint, 'opłacony tylko poziom 6');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 49, 0, 0, 0, 2, 2]]},
    "queue": {"orders": [{"building_id": 7, "level": 6}]}}') p), 1::bigint, 'nowy Powroźnik w kolejce płaci poziom 6');
select is(private.queue_head_ms('{"grid": {"buildings": [[7, 49, 0, 0, 0, 2, 2]]},
    "queue": {"orders": [{"building_id": 7, "level": 6}]}}'), private.build_time_ms(49, 6),
  'pierwsze zlecenie nowego Powroźnika: czas samego poziomu 6');

-- ---- technologia G29 i poziomy od 6 ----
select ok(private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 49, 6, 0, 0, 2, 2]]}, "research": {"done": ["G20"]}}'),
  'nowy Powroźnik bez G29 odrzucony');
select ok(not private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 49, 6, 0, 0, 2, 2]]}, "research": {"done": ["G29"]}}'),
  'z G29 przechodzi');
select is(private.tech_tree() -> 'G29', '[1, ["G20"]]'::jsonb, 'G29: epoka II, wymaga G20');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 6, 30, 30, 2, 2], [7, 49, 5, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G4", "G30"]}}'), 'bad_building', 'Powroźnik na poziomie 5 odrzucony');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 11, 30, 30, 2, 2], [7, 49, 11, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'), null, 'Powroźnik ulepsza się dalej w epoce III');

-- ---- lina: przepis, zapas i bilans ----
select is(jsonb_array_length(private.goods_recipes()), 48, '48 przepisów (od #643 z saletrą, od #965 z pistoletem)');
select is(private.goods_recipes() -> 36, '[49, 1, 2, {"37": 1}]'::jsonb, 'Powroźnik: 2 cykle po 1 linie');
select is(private.goods_recipe_inputs() -> 36, '{"5": 3}'::jsonb, 'lina: 3 lnu');
select is(private.goods_recipes() -> 35, '[36, 16, 1, {"36": 1}]'::jsonb, 'puklerz żelazny bez zmian');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[38]))))), null, '38 towarów przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[37]))))), null, 'zapis starszego klienta (37 towarów) przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[37]) || 1001)))), 'goods_over_capacity', 'lina ponad zbrojownię odrzucona');
select is((select array[min(rate) filter (where good = 37), count(*)]
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 49, 6, 0, 0, 2, 2]]}}')),
  '{8, 49}'::bigint[], 'tempo Powroźnika II.1: 8 lin na godzinę, plan wszystkich 49 towarów (od #1091)');
select is((select min(rate) filter (where good = 37)
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 49, 10, 0, 0, 2, 2]]}}')),
  15::bigint, 'tempo Powroźnika II.5: 15 lin na godzinę');
select is(private.consumption_max('{}', '{"grid": {"buildings": [[6, 49, 10, 0, 0, 2, 2]]}}'),
  '{0, 0, 0, 0}'::bigint[], 'Powroźnik nie zużywa surowców ani złota (ADR 0033)');
select is((select b.need_all from private.goods_balance('{"grid": {"buildings": [[6, 49, 6, 0, 0, 2, 2]]}}',
      jsonb_build_object('grid', '{"buildings": [[6, 49, 6, 0, 0, 2, 2]]}'::jsonb, 'goods',
        jsonb_build_object('amounts', to_jsonb(array_fill(0, array[37]) || 8))), '[]', 3600000) b where b.good = 5),
  24::bigint, '8 lin: zużyte 24 lnu');

-- ---- Taran i Perriera zużywają linę ----
select is(private.unit_goods_cost(11), '{"9": 2, "37": 1}'::jsonb, 'Taran: 2 mokre skóry i lina');
select is(private.unit_goods_cost(24), '{"37": 2}'::jsonb, 'Perriera: 2 liny');
select is(private.unit_goods_cost(21), '{}'::jsonb, 'Drabiniarz bez liny');
select is((select b.need_units from private.goods_balance('{}', '{"recruitment": {"squads": [[1, 11, 3], [2, 24, 2]]}}',
    '[]', 0) b where b.good = 37), 7::bigint, '3 Tarany i 2 Perriery: 7 lin');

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

-- Zamek z Dworem `p_manor`, Powroźnikiem na poziomie `p_level`, badaniami `p_done` i zapasem `p_goods`.
create function pg_temp.castle(p_goods jsonb, p_manor integer default 6, p_level integer default 6,
    p_done jsonb default '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G2", "G20", "G29", "G4", "G30"]')
returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), jsonb_build_array(2, 49, p_level, 10, 10, 2, 2))),
    'research', jsonb_build_object('done', p_done),
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb, 'goods', jsonb_build_object('amounts', p_goods))
$$;
grant execute on function pg_temp.castle(jsonb, integer, integer, jsonb) to authenticated;

-- Zapas: 38 towarów, na miejscu 37 (lina) `p_rope`.
create function pg_temp.goods(p_rope integer) returns jsonb language sql as $$
  select to_jsonb(array_fill(0, array[37]) || p_rope)
$$;
grant execute on function pg_temp.goods(integer) to authenticated;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (jak stan zaufany), np. len z poprzedniej gry (#493).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = jsonb_set(data, '{goods,amounts}', p_goods) where player_id = '00000000-0000-0000-0000-0000000a8191';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a8191';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a8191'),
  ('00000000-0000-0000-0000-0000000a8192'),
  ('00000000-0000-0000-0000-0000000a8193');
-- konta sprzed 20 dni: zabudowa do Dworu II.1 i badania z czasu gry
update public.players set created_at = now() - interval '20 days' where id in ('00000000-0000-0000-0000-0000000a8191',
  '00000000-0000-0000-0000-0000000a8193');
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a8192', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a8191", "role": "authenticated"}', true);
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a8191', 77, 8, pg_temp.castle(pg_temp.goods(0), 6, 6,
    '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G2", "G20", "G4", "G30"]'))$$,
  'PT422', 'building_locked', 'zamek z Powroźnikiem bez G29 odrzucony');
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a8191', 77, 8, pg_temp.castle(pg_temp.goods(0), 6, 5))$$,
  'PT422', 'bad_building', 'Powroźnik na poziomie 5 odrzucony');
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a8191', 77, 8, pg_temp.castle(pg_temp.goods(0)))$$,
  'właściciel zakłada zamek epoki II z Powroźnikiem po G29 i 38 towarami');
reset role;
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(8))
  where player_id = '00000000-0000-0000-0000-0000000a8191'$$, 'PT422', 'goods_no_inputs',
  '8 lin bez lnu odrzucone (#493)');
reset role;
-- 24 lnu (5): lina to 3 lnu
select pg_temp.server_goods(to_jsonb(array_fill(0, array[5]) || 24 || array_fill(0, array[32])));
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(8))
  where player_id = '00000000-0000-0000-0000-0000000a8191'$$, '8 lin po godzinie z 24 lnu przechodzi');
select ok((select (data -> 'goods' -> 'amounts' ->> 37)::integer = 8 from public.castles
    where player_id = '00000000-0000-0000-0000-0000000a8191'), '8 lin w zbrojowni właściciela');
select is_empty($$update public.castles set data = pg_temp.castle(pg_temp.goods(0))
  where player_id = '00000000-0000-0000-0000-0000000a8192' returning player_id$$, 'cudzy zamek: 0 wierszy');
-- zamek epoki I (Dwór 5) nie zbada G29 (technologia epoki II), więc nie postawi Powroźnika
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a8193", "role": "authenticated"}', true);
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a8193', 77, 8, pg_temp.castle(pg_temp.goods(0), 5, 6,
    '["G18", "G19", "G2", "G20", "G29"]'))$$,
  'PT422', 'research_age', 'zamek epoki I z G29 i Powroźnikiem odrzucony');
reset role;

-- ---- gracz nie woła funkcji serwera ----
set local role authenticated;
select throws_ok($$select private.goods_recipes()$$, '42501', null, 'gracz nie wywoła goods_recipes');
select throws_ok($$select private.unit_goods_cost(11)$$, '42501', null, 'gracz nie wywoła unit_goods_cost');
reset role;

select * from finish();
rollback;
