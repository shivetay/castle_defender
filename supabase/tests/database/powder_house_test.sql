-- Testy Prochowni (#616, ADR 0077, migracja `*_powder_house.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Prochownia (rodzaj 44, G10 Saletra) kosztuje i buduje się od poziomu 16 z krzywej gry, poziomów 1–15 nie
-- ma, wymaga G10 i nie stoi w zamku epoki III; G10 jest w drzewku serwera (epoka IV, wymaga A12); proch (35) jest
-- towarem zbrojowni (36 towarów, zapis starszego klienta z 35 dalej przechodzi), jego przyrost ogranicza tempo
-- przepisu, a bilans zużycia (#493) bez saletry liczy dawny przepis (2 węgla drzewnego (22) i 1 kamień), dopóki serwer
-- go przyjmuje (#643; nowy przepis i koniec ulgi sprawdza `powder_from_saltpetre_test.sql`). Hakownik zużywa 2 prochu.
-- Te same liczby liczy `tests/test_powder_house.gd`. Właściciel zamku epoki IV zapisuje Prochownię i proch, zamek
-- epoki III i zamek bez G10 jej nie postawią, obcy gracz cudzego zamku nie zmieni, a gracz nie woła funkcji serwera.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(40);

-- ---- koszt i czas od poziomu 16 ----
select is(private.build_cost(44, 16), '{11160, 7440, 2790, 0}'::bigint[], 'Prochownia IV.1: 9300 procent kosztu bazowego');
select is(private.build_cost(44, 20), '{23760, 15840, 5940, 0}'::bigint[], 'Prochownia IV.5: 19800 procent');
select is(private.build_cost(43, 16), '{11160, 7440, 2790, 0}'::bigint[], 'Rusznikarnia bez zmian');
select is(private.build_time_ms(44, 16), 107250000::bigint, 'Prochownia IV.1: 65 s × 1650');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 44, 16, 0, 0, 2, 2]]}}') p),
  1::bigint, 'opłacony tylko poziom 16, bez poziomów 1–15');
select is(private.build_need_ms('{}', '{"grid": {"buildings": [[7, 44, 16, 0, 0, 2, 2]]}}'), 107250000::bigint,
  'nowa Prochownia: czas samego poziomu 16');
select is(private.queue_head_ms('{"grid": {"buildings": [[7, 44, 0, 0, 0, 2, 2]]},
    "queue": {"orders": [{"building_id": 7, "level": 16}]}}'), 107250000::bigint, 'plac budowy w kolejce: czas od 16');

-- ---- technologia ----
select is(private.tech_tree() -> 'G10', '[3, ["A12"]]'::jsonb, 'G10 Saletra: epoka IV, wymaga A12');
select ok(private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 44, 16, 0, 0, 2, 2]]}, "research": {"done": ["A12", "A55"]}}'),
  'nowa Prochownia bez G10 odrzucona');
select ok(not private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 44, 16, 0, 0, 2, 2]]}, "research": {"done": ["A12", "G10"]}}'),
  'z G10 przechodzi');

-- ---- poziomy 1–15 nie istnieją, zamek epoki III jej nie postawi ----
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 16, 0, 0, 4, 4], [7, 44, 15, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G32"]}}'), 'bad_building', 'Prochownia na poziomie 15 odrzucona');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 16, 0, 0, 4, 4], [7, 44, 16, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G32"]}}'), null::text, 'Prochownia IV.1 przy Dworze IV.1 przechodzi');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 15, 0, 0, 4, 4], [7, 44, 16, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'), 'building_over_manor', 'Prochownia przy Dworze III.5 odrzucona');

-- ---- towary ----
select is(jsonb_array_length(private.goods_recipes()), 48, '48 przepisów (od #643 z saletrą, od #965 z pistoletem)');
select is(private.goods_recipes() -> 44, '[44, 1, 1, {"35": 1}]'::jsonb, 'Prochownia: 1 cykl po 1 prochu');
select is(private.goods_recipe_inputs() -> 44, '{"22": 1, "46": 2}'::jsonb, 'proch: węgiel drzewny i 2 saletry (#643)');
select is(private.goods_recipes() -> 29, '[43, 1, 1, {"30": 1}]'::jsonb, 'hakownica bez zmian');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[36]))))), null::text, '36 towarów przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[35]))))), null::text, 'starszy klient z 35 towarami przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[34]))))), 'bad_goods', '34 towary odrzucone');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[35]) || 1001)))), 'goods_over_capacity', 'proch ponad zbrojownię odrzucony');
select is(cardinality(private.goods_amounts(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(3, array[35])))))), 49, 'zapas starszego klienta: wszystkie 49 towarów (od #1091)');
select is((select array[min(rate) filter (where good = 35), count(*)]
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 44, 16, 0, 0, 2, 2]]}}')),
  '{13, 49}'::bigint[], 'tempo Prochowni IV.1: 13 prochu na godzinę, plan wszystkich towarów (48 od #965)');
select is((select min(rate) filter (where good = 35)
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 44, 20, 0, 0, 2, 2]]}}')),
  17::bigint, 'tempo Prochowni IV.5: 17 prochu na godzinę');
select is(private.consumption_max('{}', '{"grid": {"buildings": [[6, 44, 20, 0, 0, 2, 2]]}}'),
  '{0, 17, 0, 0}'::bigint[], 'Prochownia IV.5: najwyżej 17 kamienia z dawnego przepisu, bez złota (ADR 0033)');
select is((select b.need_all from private.goods_balance('{"grid": {"buildings": [[6, 44, 16, 0, 0, 2, 2]]}}',
      jsonb_build_object('grid', '{"buildings": [[6, 44, 16, 0, 0, 2, 2]]}'::jsonb, 'goods',
        jsonb_build_object('amounts', to_jsonb(array_fill(0, array[35]) || 8))), '[]', 3600000) b where b.good = 22),
  16::bigint, '8 prochu bez saletry: dawny przepis, zużyte 16 węgla drzewnego');

-- ---- Hakownik zużywa proch ----
select is(private.unit_goods_cost(30), '{"30": 1, "34": 15, "35": 3}'::jsonb, 'Hakownik: hakownica, 15 kul i 3 prochu (#862)');
select is((select b.need_units from private.goods_balance('{}', '{"recruitment": {"squads": [[1, 30, 7]]}}', '[]', 0) b
    where b.good = 35), 21::bigint, '7 Hakowników: 21 prochu');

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

-- Zamek z Dworem `p_manor`, Prochownią na poziomie `p_house`, badaniami `p_done` i zapasem `p_goods`.
create function pg_temp.castle(p_goods jsonb, p_manor integer default 16, p_house integer default 16,
    p_done jsonb default '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "G10", "G30", "G31", "G32"]')
returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), jsonb_build_array(2, 44, p_house, 10, 10, 2, 2))),
    'research', jsonb_build_object('done', p_done),
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb, 'goods', jsonb_build_object('amounts', p_goods))
$$;
grant execute on function pg_temp.castle(jsonb, integer, integer, jsonb) to authenticated;

-- Zapas: `n` towarów, na miejscu 35 (proch) `p_powder`.
create function pg_temp.goods(p_powder integer, n integer default 36) returns jsonb language sql as $$
  select to_jsonb(array_fill(0, array[least(n, 35)]) || case when n > 35 then array[p_powder] else '{}'::integer[] end)
$$;
grant execute on function pg_temp.goods(integer, integer) to authenticated;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (jak stan zaufany), np. węgiel z poprzedniej gry (#493).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = jsonb_set(data, '{goods,amounts}', p_goods) where player_id = '00000000-0000-0000-0000-0000000a6161';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a6161';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a6161'),
  ('00000000-0000-0000-0000-0000000a6162'),
  ('00000000-0000-0000-0000-0000000a6163'),
  ('00000000-0000-0000-0000-0000000a6164');
-- konta sprzed 60 dni: zabudowa do Dworu IV.1 i badania z czasu gry
update public.players set created_at = now() - interval '60 days' where id in ('00000000-0000-0000-0000-0000000a6161',
  '00000000-0000-0000-0000-0000000a6163', '00000000-0000-0000-0000-0000000a6164');
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a6162', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a6161", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a6161', 77, 8, pg_temp.castle(pg_temp.goods(0)))$$,
  'właściciel zakłada zamek epoki IV z Prochownią i 36 towarami');
reset role;
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(8))
  where player_id = '00000000-0000-0000-0000-0000000a6161'$$, 'PT422', 'goods_no_inputs',
  '8 prochu bez węgla drzewnego odrzucone (#493)');
reset role;
-- 16 węgla drzewnego (22): proch to 2 węgla
select pg_temp.server_goods(to_jsonb(array_fill(0, array[22]) || 16 || array_fill(0, array[13])));
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(8))
  where player_id = '00000000-0000-0000-0000-0000000a6161'$$, '8 prochu po godzinie z 16 węgla przechodzi');
select ok((select (data -> 'goods' -> 'amounts' ->> 35)::integer = 8 from public.castles
    where player_id = '00000000-0000-0000-0000-0000000a6161'), '8 prochu w zbrojowni właściciela');
select lives_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(0, 35))
  where player_id = '00000000-0000-0000-0000-0000000a6161'$$, 'zapis starszego klienta (35 towarów) przechodzi');
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(0), 16, 15)
  where player_id = '00000000-0000-0000-0000-0000000a6161'$$, 'PT422', 'bad_building', 'Prochownia na poziomie 15 odrzucona');
select is_empty($$update public.castles set data = pg_temp.castle(pg_temp.goods(0))
  where player_id = '00000000-0000-0000-0000-0000000a6162' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.tech_tree()$$, '42501', null, 'gracz nie wywoła tech_tree');
reset role;
select is((select data -> 'grid' -> 'buildings' from public.castles where player_id = '00000000-0000-0000-0000-0000000a6162'),
  '[[1, 5, 1, 30, 30, 2, 2]]'::jsonb, 'cudzy zamek bez Prochowni');

-- zamek epoki III (Dwór III.5) nie postawi Prochowni
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a6163", "role": "authenticated"}', true);
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a6163', 77, 8, pg_temp.castle(pg_temp.goods(0), 15, 16,
    '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "G30", "G31", "G32"]'))$$,
  'PT422', 'building_over_manor', 'zamek epoki III z Prochownią odrzucony');
-- zamek epoki IV bez G10 nie postawi Prochowni
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a6164", "role": "authenticated"}', true);
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a6164', 77, 8, pg_temp.castle(pg_temp.goods(0), 16, 16,
    '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "G30", "G31", "G32"]'))$$,
  'PT422', 'building_locked', 'zamek epoki IV bez G10 z Prochownią odrzucony');
reset role;
set local role anon;
select throws_ok($$select private.goods_recipes()$$, '42501', null, 'anon nie wywoła goods_recipes');
reset role;

select * from finish();
rollback;
