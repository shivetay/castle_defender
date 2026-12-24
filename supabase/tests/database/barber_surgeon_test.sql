-- Testy Cyrulika i Zielarni (#470, ADR 0190, migracja `*_barber_surgeon.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Zielarnia (rodzaj 57) wymaga U13, stoi od poziomu 11 i ma limit wytwórcy; robi zioła (42) z 2 żywności
-- i opatrunki (43) z 2 lnu, po 8 na godzinę na III.1. Cyrulik (43) to jednostka specjalna epoki III po U13 za 15 żywności,
-- 2 zioła i opatrunek, a szkoli go Kaplica, czyli Kapliczka (42) od poziomu 6: zapis z samą Kapliczką dostaje
-- `unit_no_building`. Bez towarów `unit_no_goods` albo `goods_no_inputs`, za szybko `goods_too_fast`. Całe zlecenie
-- Zielarni jest w bilansie surowców (L22). Te same liczby liczy `tests/test_barber_surgeon.gd`. Właściciel zapisuje swój
-- zamek, obcy gracz cudzego nie zmieni, a gracz nie woła funkcji serwera. Testy biegną też na projekcie w chmurze,
-- w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(56);

-- Zamek epoki III: Dwór `p_manor`, budynki `p_more`, badania `p_techs` ponad progi epok, oddziały i towary {towar: ilość}.
create function pg_temp.castle(p_more jsonb default '[]', p_squads jsonb default '[]', p_goods jsonb default '{}',
    p_techs jsonb default '["U2", "U3", "U13", "U1", "G2", "G20"]', p_manor integer default 11, p_queue jsonb default '[]')
returns jsonb language sql as $$
  select jsonb_build_object(
    'grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2)) || p_more),
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'queue', jsonb_build_object('orders', p_queue),
    'research', jsonb_build_object('done', '["O1", "G1", "G4", "G6", "A2", "A7", "A43", "G18", "G19", "G30", "G31"]'::jsonb || p_techs),
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts',
      to_jsonb(array(select coalesce((p_goods ->> g::text)::integer, 0) from generate_series(0, 43) g order by g))))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb, jsonb, jsonb, integer, jsonb) to authenticated;
-- Zielarnia III.1 i Kaplica II.1 albo Kapliczka I.5
create function pg_temp.herbs() returns jsonb language sql as $$ select '[[2, 57, 11, 10, 10, 2, 2]]'::jsonb $$;
create function pg_temp.both(p_chapel integer default 6) returns jsonb language sql as $$
  select pg_temp.herbs() || jsonb_build_array(jsonb_build_array(3, 42, p_chapel, 14, 10, 2, 2))
$$;
grant execute on function pg_temp.herbs() to authenticated;
grant execute on function pg_temp.both(integer) to authenticated;

-- ---- budynek ----
select is(private.build_cost(57, 11), '{2560, 1280, 640, 0}'::bigint[], 'Zielarnia III.1: 2560 Dr, 1280 Ka, 640 Ży, bez złota');
select is(private.build_time_ms(57, 1), 50000::bigint, 'czas poziomu bazowego 50 s');
select is(private.new_building_ms(57, 11), private.build_time_ms(57, 11), 'nowa Zielarnia: czas samego poziomu 11');
select ok(private.locked_new_building(pg_temp.castle(), pg_temp.castle(pg_temp.herbs(), '[]', '{}', '["U2", "U3"]')), 'bez U13 odrzucona');
select ok(not private.locked_new_building(pg_temp.castle(), pg_temp.castle(pg_temp.herbs())), 'z U13 przechodzi');
select is(private.tech_tree() -> 'U13', '[2, ["U2", "U3"]]'::jsonb, 'U13: epoka III, wymaga U2 i U3');
select is(private.castle_buildings_problem(pg_temp.castle(pg_temp.herbs())), null::text, 'Zielarnia III.1 przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[2, 57, 0, 10, 10, 2, 2]]')), null::text, 'plac budowy przechodzi');
select is(private.castle_buildings_problem(pg_temp.castle('[[2, 57, 10, 10, 10, 2, 2]]')), 'bad_building', 'poziom 10 odrzucony');
select is(private.building_count_limit(57, 11, '{}'), 4::bigint, 'limit 4 jak inni wytwórcy');
select ok(private.building_slot_kinds() @> array['57'], 'miejsca można dokupić');

-- ---- całe zlecenie w bilansie (L22) ----
create function pg_temp.site() returns jsonb language sql as $$
  select pg_temp.castle('[[2, 57, 0, 10, 10, 2, 2]]', '[]', '{}', '["U2", "U3", "U13", "U1", "G2", "G20"]', 11,
    '[{"building_id": 2, "kind": 57, "level": 11}]')
$$;
select is((select f.spend from private.build_flow(pg_temp.castle(), pg_temp.site()) f), '{2560, 1280, 640, 0}'::bigint[],
  'zlecenie: jeden poziom, cały koszt');
select is((select f.spend || f.refund from private.build_flow(pg_temp.site(), pg_temp.castle(pg_temp.herbs())) f),
  '{0, 0, 0, 0, 0, 0, 0, 0}'::bigint[], 'ukończenie niczego nie dolicza');
select is((select f.refund from private.build_flow(pg_temp.site(), pg_temp.castle()) f), '{2560, 1280, 640, 0}'::bigint[],
  'anulowanie zwraca całość');
select is(private.build_need_ms(pg_temp.castle(), pg_temp.castle(pg_temp.herbs())), private.new_building_ms(57, 11),
  'ukończenie potrzebuje czasu poziomu 11');
select is(private.queue_head_ms(pg_temp.site()), private.build_time_ms(57, 11), 'pierwsze zlecenie: czas poziomu 11');

-- ---- towary ----
select is(private.goods_recipes() -> 41, '[57, 1, 1, {"42": 1}]'::jsonb, 'przepis ziół');
select is(private.goods_recipes() -> 42, '[57, 1, 1, {"43": 1}]'::jsonb, 'przepis opatrunków');
select is(private.goods_recipe_inputs() -> 41, '{}'::jsonb, 'zioła bez towarów na wejściu');
select is(private.goods_recipe_inputs() -> 42, '{"5": 2}'::jsonb, 'opatrunek: 2 lnu');
select is((select array_agg(rate order by good) from private.goods_plan('{}', pg_temp.castle(pg_temp.herbs())) where good in (42, 43)),
  '{16, 16}'::bigint[], 'III.1: 8 na godzinę, ×2 przy pełnym skupieniu (#981)');
select is((select array_agg(rate order by good) from private.goods_plan('{}', pg_temp.castle('[[2, 57, 15, 10, 10, 2, 2]]')) where good in (42, 43)),
  '{24, 24}'::bigint[], 'III.5: 12 na godzinę, ×2 przy pełnym skupieniu');
select is(private.consumption_max('{}', '{"grid": {"buildings": [[2, 57, 11, 10, 10, 2, 2]]}}'), '{0, 0, 32, 0}'::bigint[],
  'III.1 na samych ziołach zużywa 32 żywności na godzinę');
select is((select b.need_all from private.goods_balance(pg_temp.castle(pg_temp.herbs()),
  pg_temp.castle(pg_temp.herbs(), '[]', '{"43": 5}'), '[]', 3600000) b where b.good = 5), 10::bigint, '5 opatrunków: 10 lnu');
select is(private.castle_goods_problem(pg_temp.castle('[]', '[]', '{"42": 1000, "43": 1000}')), null::text, '44 towary przechodzą');
select is(private.castle_goods_problem(pg_temp.castle('[]', '[]', '{"43": 1001}')), 'goods_over_capacity', 'ponad zbrojownię odrzucone');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts', to_jsonb(array_fill(0, array[42]))))),
  null::text, 'starszy klient z 42 towarami przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts', to_jsonb(array_fill(0, array[45]))))),
  'bad_goods', '45 towarów odrzucone');

-- ---- jednostka ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (Cyrulik 43, od #1087 i #1089 epoka VI 44–50, od #624 Strzelec konny 52, od #1254 Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(private.unit_rules() -> 43, '[2, "U13", 42]'::jsonb, 'Cyrulik: epoka III, U13, Kaplica');
select is(private.unit_res_cost(43), '{0, 0, 15, 0}'::bigint[], '15 żywności');
select is(private.unit_goods_cost(43), '{"42": 2, "43": 1}'::jsonb, '2 zioła i opatrunek');
select is(array[private.unit_carry(43), private.unit_upkeep(43), private.unit_class(43)], '{5, 2, 4}'::integer[],
  'udźwig 5, utrzymanie 2, klasa specjalna');
select is(private.train_ms(43, 1), 60000::bigint, 'szkolenie 60 s');
select is(private.defense_strength(pg_temp.castle('[]', '[[1, 43, 10]]'), null), 0, 'bez ataku nie dodaje siły obrony');
select is(private.castle_army_problem(pg_temp.castle(pg_temp.both(), '[[1, 43, 1]]')), null::text, 'z U13 w epoce III przechodzi');
select is(private.castle_army_problem(pg_temp.castle(pg_temp.both(), '[[1, 43, 1]]', '{}', '["U2", "U3"]')), 'unit_locked', 'bez U13');
select is(private.castle_army_problem(pg_temp.castle('[]', '[[1, 43, 1]]', '{}', '["U2", "U3", "U13"]', 10)), 'unit_age', 'w epoce II');
select is((select array[missing, need_ms > 0] from private.train_plan(pg_temp.castle(pg_temp.both(5)),
  pg_temp.castle(pg_temp.both(5), '[[1, 43, 1]]')) where kind = 42), '{t, t}'::boolean[], 'Kapliczka (poziom 5) nie szkoli Cyrulika');
select is((select array[missing::text, need_ms::bigint::text] from private.train_plan(pg_temp.castle(pg_temp.both()),
  pg_temp.castle(pg_temp.both(), '[[1, 43, 1]]')) where kind = 42), array['false', private.train_ms(43, 6)::text],
  'Kaplica (poziom 6) szkoli w swoim tempie');
select ok(not (select missing from private.train_plan(pg_temp.castle('[[4, 18, 1, 20, 20, 2, 2]]'),
  pg_temp.castle('[[4, 18, 1, 20, 20, 2, 2]]', '[[1, 0, 1]]')) where kind = 18), 'Koszary na poziomie 1 dalej szkolą');

-- ---- zapis zamku przez gracza ----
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

-- Serwer ustawia zamek bez wyzwalaczy (stan zaufany), a poprzedni zapis cofa o `p_ago`.
create function pg_temp.server_castle(p_data jsonb, p_ago interval default '1 hour') returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = p_data, goods_credit = '[]', focus_credit = '{}', train_credit_ms = '{}', updated_at = now() - p_ago
    where player_id = '00000000-0000-0000-0000-0000000a4701';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000a4701'), ('00000000-0000-0000-0000-0000000a4702');
-- konto sprzed 200 dni: zabudowa do Dworu III.1 i badania z czasu gry
update public.players set created_at = now() - interval '200 days' where id = '00000000-0000-0000-0000-0000000a4701';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a4702', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a4701", "role": "authenticated"}', true);
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a4701', 77, 8, pg_temp.castle(pg_temp.both(), '[]', '{}', '["U1", "U2", "U3", "G2", "G20"]'))$$,
  'PT422', 'building_locked', 'zamek z Zielarnią bez U13 odrzucony');
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a4701', 77, 8, pg_temp.castle(pg_temp.both()))$$, 'właściciel zapisuje zamek z Zielarnią i Kaplicą');
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.both(), '[]', '{"42": 8}')
  where player_id = '00000000-0000-0000-0000-0000000a4701'$$, 'PT422', 'goods_too_fast', '8 ziół zaraz po zapisie odrzucone');
reset role;
select pg_temp.server_castle(pg_temp.castle(pg_temp.both()));
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.both(), '[]', '{"43": 8}')
  where player_id = '00000000-0000-0000-0000-0000000a4701'$$, 'PT422', 'goods_no_inputs', '8 opatrunków bez lnu odrzucone');
select lives_ok($$update public.castles set data = pg_temp.castle(pg_temp.both(), '[]', '{"42": 8}')
  where player_id = '00000000-0000-0000-0000-0000000a4701'$$, '8 ziół po godzinie przechodzi');
reset role;
-- 16 lnu starcza na 8 opatrunków; potem kolejne uczciwe zapisy z rekrutacją (L1: ciąg, nie jeden zapis)
select pg_temp.server_castle(pg_temp.castle(pg_temp.both(), '[]', '{"5": 16}'));
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(pg_temp.both(), '[]', '{"42": 8, "43": 8}')
  where player_id = '00000000-0000-0000-0000-0000000a4701'$$, '8 ziół i 8 opatrunków po godzinie z 16 lnu przechodzi');
reset role;
select pg_temp.server_castle(pg_temp.castle(pg_temp.both(), '[]', '{"42": 4, "43": 2}'));
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(pg_temp.both(), '[[1, 43, 2]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a4701'$$, '2 Cyrulików za 4 zioła i 2 opatrunki przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000a4701'),
  '[[1, 43, 2]]'::jsonb, 'oddział zapisany');
reset role;
-- sama Kapliczka z towarami w zbrojowni: nie ma kto szkolić
select pg_temp.server_castle(pg_temp.castle(pg_temp.both(5), '[]', '{"42": 4, "43": 2}'));
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.both(5), '[[1, 43, 2]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a4701'$$, 'PT422', 'unit_no_building', 'Cyrulik z Kapliczki odrzucony');
reset role;
-- bez Zielarni i bez towarów w zbrojowni
select pg_temp.server_castle(pg_temp.castle('[[3, 42, 6, 14, 10, 2, 2]]'));
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[3, 42, 6, 14, 10, 2, 2]]', '[[1, 43, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a4701'$$, 'PT422', 'unit_no_goods', 'Cyrulik bez ziół i opatrunków odrzucony');
select is_empty($$update public.castles set data = pg_temp.castle(pg_temp.both())
  where player_id = '00000000-0000-0000-0000-0000000a4702' returning player_id$$, 'cudzy zamek: 0 wierszy');

-- ---- gracz nie woła funkcji serwera ----
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.goods_recipes()$$, '42501', null, 'gracz nie wywoła goods_recipes');
select throws_ok($$select * from private.train_plan('{}', '{}')$$, '42501', null, 'gracz nie wywoła train_plan');
select throws_ok($$select private.build_cost(57, 11)$$, '42501', null, 'gracz nie wywoła build_cost');
reset role;

select * from finish();
rollback;
