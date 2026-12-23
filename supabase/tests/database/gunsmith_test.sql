-- Testy Rusznikarni (#620, migracja `*_gunsmith.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Rusznikarnia (rodzaj 43, A55) kosztuje i buduje się od poziomu 16 z krzywej gry, poziomów 1–15 nie ma,
-- wymaga A55 i nie stoi w zamku epoki III; hakownica (30) jest towarem zbrojowni (31 towarów, zapis starszego klienta
-- z 30 dalej przechodzi), jej przyrost ogranicza tempo przepisu, a bilans zużycia (#493) liczy 2 żelaza na sztukę. Te
-- same liczby liczy `tests/test_gunsmith.gd`. Właściciel zamku epoki IV zapisuje Rusznikarnię i hakownice, zamek
-- epoki III i zamek bez A55 jej nie postawią, obcy gracz cudzego zamku nie zmieni, a gracz nie woła funkcji serwera.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(41);

-- ---- koszt i czas od poziomu 16 ----
select is(private.build_cost(43, 16), '{11160, 7440, 2790, 0}'::bigint[], 'Rusznikarnia IV.1: 9300 procent kosztu bazowego');
select is(private.build_cost(43, 20), '{23760, 15840, 5940, 0}'::bigint[], 'Rusznikarnia IV.5: 19800 procent');
select is(private.build_cost(38, 11), '{3200, 1920, 960, 0}'::bigint[], 'Warsztat kuszniczy bez zmian');
select is(private.build_time_ms(43, 16), 107250000::bigint, 'Rusznikarnia IV.1: 65 s × 1650');
select is(private.build_time_ms(43, 20), 227500000::bigint, 'Rusznikarnia IV.5: 65 s × 3500');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 43, 16, 0, 0, 2, 2]]}}') p),
  1::bigint, 'opłacony tylko poziom 16, bez poziomów 1–15');
select is(private.build_need_ms('{}', '{"grid": {"buildings": [[7, 43, 16, 0, 0, 2, 2]]}}'), 107250000::bigint,
  'nowa Rusznikarnia: czas samego poziomu 16');
select is(private.queue_head_ms('{"grid": {"buildings": [[7, 43, 0, 0, 0, 2, 2]]},
    "queue": {"orders": [{"building_id": 7, "level": 16}]}}'), 107250000::bigint, 'plac budowy w kolejce: czas od 16');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 43, 0, 0, 0, 2, 2]]},
    "queue": {"orders": [{"building_id": 7, "level": 16}]}}') p where p.queued), 1::bigint,
  'zlecenie nowej Rusznikarni płaci tylko poziom 16');

-- ---- technologia ----
select ok(private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 43, 16, 0, 0, 2, 2]]}, "research": {"done": ["A12", "A48"]}}'),
  'nowa Rusznikarnia bez A55 odrzucona');
select ok(not private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 43, 16, 0, 0, 2, 2]]}, "research": {"done": ["A12", "A48", "A55"]}}'),
  'z A55 przechodzi');

-- ---- poziomy 1–15 nie istnieją, zamek epoki III jej nie postawi ----
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 16, 0, 0, 4, 4], [7, 43, 15, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G32"]}}'), 'bad_building', 'Rusznikarnia na poziomie 15 odrzucona');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 16, 0, 0, 4, 4], [7, 43, 1, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G32"]}}'), 'bad_building', 'Rusznikarnia na poziomie 1 odrzucona');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 16, 0, 0, 4, 4], [7, 43, 16, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G32"]}}'), null::text, 'Rusznikarnia IV.1 przy Dworze IV.1 przechodzi');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 15, 0, 0, 4, 4], [7, 43, 16, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'), 'building_over_manor', 'Rusznikarnia przy Dworze III.5 odrzucona');

-- ---- towary ----
select is(jsonb_array_length(private.goods_recipes()), 48, '48 przepisów (od #643 z saletrą, od #965 z pistoletem)');
select is(private.goods_recipes() -> 29, '[43, 1, 1, {"30": 1}]'::jsonb, 'Rusznikarnia: 1 cykl po 1 hakownicy');
select is(private.goods_recipe_inputs() -> 29, '{"23": 2}'::jsonb, 'hakownica: 2 żelaza');
select is(private.goods_recipes() -> 26, '[38, 1, 1, {"28": 1}]'::jsonb, 'kusza bez zmian');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[31]))))), null::text, '31 towarów przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[30]))))), null::text, 'starszy klient z 30 towarami przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[32]))))), 'bad_goods', '32 towary odrzucone (31 albo 35, #621)');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[30]) || 1001)))), 'goods_over_capacity', 'hakownice ponad zbrojownię odrzucone');
select is(cardinality(private.goods_amounts(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(3, array[30])))))), 49, 'zapas starszego klienta: wszystkie 49 towarów (od #1091)');
select is((select array[min(rate) filter (where good = 30), count(*)]
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 43, 16, 0, 0, 2, 2]]}}')),
  '{13, 49}'::bigint[], 'tempo Rusznikarni IV.1: 13 hakownic na godzinę, plan wszystkich towarów (48 od #965)');
select is((select min(rate) filter (where good = 30)
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 43, 20, 0, 0, 2, 2]]}}')),
  17::bigint, 'tempo Rusznikarni IV.5: 17 hakownic na godzinę');
select is(private.consumption_max('{}', '{"grid": {"buildings": [[6, 43, 20, 0, 0, 2, 2]]}}'),
  '{17, 0, 0, 0}'::bigint[], 'Rusznikarnia IV.5: 17 cykli × 1 drewno, bez złota (ADR 0033)');
select is((select b.need_all from private.goods_balance('{"grid": {"buildings": [[6, 43, 16, 0, 0, 2, 2]]}}',
      jsonb_build_object('grid', '{"buildings": [[6, 43, 16, 0, 0, 2, 2]]}'::jsonb, 'goods',
        jsonb_build_object('amounts', to_jsonb(array_fill(0, array[30]) || 8))), '[]', 3600000) b where b.good = 23),
  16::bigint, '8 hakownic: zużyte 16 żelaza');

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

-- Zamek z Dworem `p_manor`, Rusznikarnią na poziomie `p_gunsmith`, badaniami `p_done` i zapasem `p_goods`.
create function pg_temp.castle(p_goods jsonb, p_manor integer default 16, p_gunsmith integer default 16,
    p_done jsonb default '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "A55", "G30", "G31", "G32"]')
returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), jsonb_build_array(2, 43, p_gunsmith, 10, 10, 2, 2))),
    'research', jsonb_build_object('done', p_done),
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb, 'goods', jsonb_build_object('amounts', p_goods))
$$;
grant execute on function pg_temp.castle(jsonb, integer, integer, jsonb) to authenticated;

-- Zapas: `n` towarów, na miejscu 30 (hakownica) `p_arquebus`.
create function pg_temp.goods(p_arquebus integer, n integer default 31) returns jsonb language sql as $$
  select to_jsonb(array_fill(0, array[least(n, 30)]) || case when n > 30 then array[p_arquebus] else '{}'::integer[] end)
$$;
grant execute on function pg_temp.goods(integer, integer) to authenticated;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (jak stan zaufany), np. żelazo z poprzedniej gry (#493).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = jsonb_set(data, '{goods,amounts}', p_goods) where player_id = '00000000-0000-0000-0000-0000000a6201';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a6201';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a6201'),
  ('00000000-0000-0000-0000-0000000a6202'),
  ('00000000-0000-0000-0000-0000000a6203'),
  ('00000000-0000-0000-0000-0000000a6204');
-- konta sprzed 60 dni: zabudowa do Dworu IV.1 i badania z czasu gry
update public.players set created_at = now() - interval '60 days' where id in ('00000000-0000-0000-0000-0000000a6201',
  '00000000-0000-0000-0000-0000000a6203', '00000000-0000-0000-0000-0000000a6204');
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a6202', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a6201", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a6201', 77, 8, pg_temp.castle(pg_temp.goods(0)))$$,
  'właściciel zakłada zamek epoki IV z Rusznikarnią i 31 towarami');
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(8))
  where player_id = '00000000-0000-0000-0000-0000000a6201'$$, 'PT422', 'goods_too_fast',
  '8 hakownic zaraz po zapisie odrzucone');
reset role;
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(8))
  where player_id = '00000000-0000-0000-0000-0000000a6201'$$, 'PT422', 'goods_no_inputs',
  '8 hakownic bez żelaza odrzucone (#493)');
reset role;
-- 16 żelaza (23): hakownica to 2 żelaza
select pg_temp.server_goods(to_jsonb(array_fill(0, array[23]) || 16 || array_fill(0, array[7])));
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(8))
  where player_id = '00000000-0000-0000-0000-0000000a6201'$$, '8 hakownic po godzinie z 16 żelaza przechodzi');
select ok((select (data -> 'goods' -> 'amounts' ->> 30)::integer = 8 from public.castles
    where player_id = '00000000-0000-0000-0000-0000000a6201'), '8 hakownic w zbrojowni właściciela');
select lives_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(0, 30))
  where player_id = '00000000-0000-0000-0000-0000000a6201'$$, 'zapis starszego klienta (30 towarów) przechodzi');
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(0), 16, 15)
  where player_id = '00000000-0000-0000-0000-0000000a6201'$$, 'PT422', 'bad_building', 'Rusznikarnia na poziomie 15 odrzucona');
select is_empty($$update public.castles set data = pg_temp.castle(pg_temp.goods(0))
  where player_id = '00000000-0000-0000-0000-0000000a6202' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.goods_recipes()$$, '42501', null, 'gracz nie wywoła goods_recipes');
reset role;
select is((select data -> 'grid' -> 'buildings' from public.castles where player_id = '00000000-0000-0000-0000-0000000a6202'),
  '[[1, 5, 1, 30, 30, 2, 2]]'::jsonb, 'cudzy zamek bez Rusznikarni');

-- zamek epoki III (Dwór III.5) nie postawi Rusznikarni
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a6203", "role": "authenticated"}', true);
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a6203', 77, 8, pg_temp.castle(pg_temp.goods(0), 15, 16,
    '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "G30", "G31", "G32"]'))$$,
  'PT422', 'building_over_manor', 'zamek epoki III z Rusznikarnią odrzucony');
-- zamek epoki IV bez A55 nie postawi Rusznikarni
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a6204", "role": "authenticated"}', true);
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a6204', 77, 8, pg_temp.castle(pg_temp.goods(0), 16, 16,
    '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "G30", "G31", "G32"]'))$$,
  'PT422', 'building_locked', 'zamek epoki IV bez A55 z Rusznikarnią odrzucony');
reset role;
set local role anon;
select throws_ok($$select private.castle_goods_problem('{}')$$, '42501', null, 'anon nie wywoła castle_goods_problem');
reset role;

select * from finish();
rollback;
