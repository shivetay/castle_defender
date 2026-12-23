-- Testy Płatnerza (#464, migracja `*_armorer.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Płatnerz (rodzaj 37, A49) kosztuje i buduje się od poziomu 11 z krzywej gry, poziomów 1–10 nie ma,
-- wymaga A49; kolczuga (26) i zbroja płytowa (27) są towarami zbrojowni (28 towarów, zapis starszego klienta z 22,
-- 24 albo 26 dalej przechodzi), ich przyrost ogranicza tempo przepisów, a Płatnerz nie zużywa surowców z paska
-- ani złota (ADR 0033). Te same liczby liczy `tests/test_armorer.gd`. Właściciel zapisuje swój zamek z Płatnerzem
-- i pancerzami, obcy gracz cudzego
-- nie zmieni, a gracz nie woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(31);

-- ---- koszt i czas od poziomu 11 ----
select is(private.build_cost(37, 11), '{3520, 2240, 960, 0}'::bigint[], 'Płatnerz III.1: 3200 procent kosztu bazowego');
select is(private.build_cost(37, 15), '{8360, 5320, 2280, 0}'::bigint[], 'Płatnerz III.5: 7600 procent');
select is(private.build_cost(36, 11), '{3200, 1920, 960, 0}'::bigint[], 'Kuźnia bez zmian');
select is(private.build_time_ms(37, 11), 33000000::bigint, 'Płatnerz III.1: 60 s × 550');
select is(private.build_time_ms(37, 12), 42000000::bigint, 'Płatnerz III.2: 60 s × 700');
select is(private.build_time_ms(33, 1), 0::bigint, 'Targ dalej bez czasu budowy');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 37, 11, 0, 0, 2, 2]]}}') p),
  1::bigint, 'opłacony tylko poziom 11, bez poziomów 1–10');
select is(private.build_need_ms('{}', '{"grid": {"buildings": [[7, 37, 11, 0, 0, 2, 2]]}}'), 33000000::bigint,
  'nowy Płatnerz: czas samego poziomu 11');

-- ---- technologia ----
select ok(private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 37, 11, 0, 0, 2, 2]]}, "research": {"done": ["G1", "G4", "G22", "G23", "A48"]}}'),
  'nowy Płatnerz bez A49 odrzucony');
select ok(not private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 37, 11, 0, 0, 2, 2]]}, "research": {"done": ["G1", "G4", "G22", "G23", "A48", "A49"]}}'),
  'z A49 przechodzi');

-- ---- poziomy 1–10 nie istnieją ----
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 11, 0, 0, 4, 4], [7, 37, 5, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'), 'bad_building', 'Płatnerz na poziomie 5 odrzucony');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 11, 0, 0, 4, 4], [7, 37, 11, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'), null::text, 'Płatnerz III.1 przy Dworze III.1 przechodzi');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 10, 0, 0, 4, 4], [7, 37, 11, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G4", "G30"]}}'), 'building_over_manor', 'Płatnerz III.1 przy Dworze II.5 odrzucony');

-- ---- towary ----
select is(private.goods_recipes() -> 24, '[37, 1, 1, {"26": 1}]'::jsonb, 'Płatnerz: 1 cykl po 1 kolczudze');
select is(private.goods_recipes() -> 25, '[37, 1, 1, {"27": 1}]'::jsonb, 'Płatnerz: 1 cykl po 1 zbroi płytowej');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[28]))))), null::text, '28 towarów przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[26]))))), null::text, 'starszy klient z 26 towarami przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[27]))))), 'bad_goods', '27 towarów odrzucone');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[27]) || 1001)))), 'goods_over_capacity', 'zbroje ponad zbrojownię odrzucone');
select is(cardinality(private.goods_amounts(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(3, array[26])))))), 49, 'zapas starszego klienta: wszystkie 49 towarów (od #1091)');
select is((select array[min(rate) filter (where good = 26), min(rate) filter (where good = 27)]
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 37, 13, 0, 0, 2, 2]]}}')),
  '{20, 20}'::bigint[], 'tempo Płatnerza III.3 przy pełnym skupieniu (#981): 20 kolczug albo 20 zbroi na godzinę');
select is(private.consumption_max('{}', '{"grid": {"buildings": [[6, 37, 15, 0, 0, 2, 2]]}}'),
  '{0, 0, 0, 0}'::bigint[], 'Płatnerz nie zużywa surowców z paska ani złota (ADR 0033)');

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

-- Zamek epoki III z Płatnerzem III.1 i zapasem `p_goods` towarów (26 albo 28 liczb).
create function pg_temp.castle(p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 11, 30, 30, 2, 2], [2, 37, 11, 10, 10, 2, 2]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "G22", "G23", "A48", "A49", "G30", "G31"]}'::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb, 'goods', jsonb_build_object('amounts', p_goods))
$$;
grant execute on function pg_temp.castle(jsonb) to authenticated;

-- Zapas: `n` towarów, na miejscu 26 (kolczuga) `p_mail`, na 27 (zbroja płytowa) `p_plate`.
create function pg_temp.goods(p_mail integer, p_plate integer, n integer default 28) returns jsonb language sql as $$
  select to_jsonb(array_fill(0, array[least(n, 26)])
    || case when n > 26 then array[p_mail, p_plate] else '{}'::integer[] end)
$$;
grant execute on function pg_temp.goods(integer, integer, integer) to authenticated;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a4641';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (jak stan zaufany), np. żelazo z poprzedniej gry (#493).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = jsonb_set(data, '{goods,amounts}', p_goods) where player_id = '00000000-0000-0000-0000-0000000a4641';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a4641'),
  ('00000000-0000-0000-0000-0000000a4642');
-- konto sprzed 20 dni: zabudowa do Dworu III.1 i badania z czasu gry
update public.players set created_at = now() - interval '20 days' where id = '00000000-0000-0000-0000-0000000a4641';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a4642', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a4641", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a4641', 77, 8, pg_temp.castle(pg_temp.goods(0, 0)))$$,
  'gracz zakłada zamek epoki III z Płatnerzem i 28 towarami');
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(8, 0))
  where player_id = '00000000-0000-0000-0000-0000000a4641'$$, 'PT422', 'goods_too_fast',
  '8 kolczug zaraz po zapisie odrzucone');
reset role;
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(8, 8))
  where player_id = '00000000-0000-0000-0000-0000000a4641'$$, 'PT422', 'goods_no_inputs', '8 kolczug i 8 zbroi bez żelaza i skóry odrzucone (#493)');
reset role;
-- 40 żelaza i 16 skóry: kolczuga 2 żelaza i 1 skóra, zbroja płytowa 3 żelaza i 1 skóra
select pg_temp.server_goods(to_jsonb(array[0, 16] || array_fill(0, array[21]) || array[40, 0, 0, 0, 0]));
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(8, 8))
  where player_id = '00000000-0000-0000-0000-0000000a4641'$$, '8 kolczug i 8 zbroi z 40 żelaza i 16 skóry po godzinie przechodzi');
select lives_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(0, 0, 26))
  where player_id = '00000000-0000-0000-0000-0000000a4641'$$, 'zapis starszego klienta (26 towarów) przechodzi');
select throws_ok($$update public.castles set data = jsonb_set(pg_temp.castle(pg_temp.goods(0, 0)), '{grid,buildings,1,2}', '3')
  where player_id = '00000000-0000-0000-0000-0000000a4641'$$, 'PT422', 'bad_building', 'Płatnerz na poziomie 3 odrzucony');
select is_empty($$update public.castles set data = pg_temp.castle(pg_temp.goods(0, 0))
  where player_id = '00000000-0000-0000-0000-0000000a4642' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.goods_recipes()$$, '42501', null, 'gracz nie wywoła goods_recipes');
select throws_ok($$select private.castle_goods_problem('{}')$$, '42501', null, 'gracz nie wywoła castle_goods_problem');
reset role;

select * from finish();
rollback;
