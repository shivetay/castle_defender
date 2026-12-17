-- Testy Odlewni dział (#960, ADR 0130, migracja `*_foundry.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Odlewnia (rodzaj 51) kosztuje i buduje się od poziomu 21 jak Prochownia, wymaga G13, stoi najwyżej jedna,
-- a zapis z nią na poziomie 1–20 jest odrzucany. Gotowa Odlewnia w poprzednim albo bieżącym zapisie podwaja żelazo (23)
-- z Kopalni rudy (35): cykl daje 2 żelaza z tego samego węgla (22) i kamienia. Te same liczby liczy `tests/test_foundry.gd`.
-- Właściciel zapisuje swój zamek epoki V z Odlewnią po G13 i podwojonym żelazem, obcy gracz cudzego nie zmieni, zamek
-- epoki IV Odlewni nie postawi, a gracz nie woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji,
-- która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(32);

-- Epoka V jest zamknięta dla graczy (`private.open_ages`, #1084, ADR 0178), a ten test sprawdza jej treść: otwiera ją
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 5';

-- ---- koszt i czas od poziomu 21 ----
select is(private.build_cost(51, 21), '{28560, 19040, 7140, 0}'::bigint[], 'Odlewnia V.1: 23800 procent kosztu bazowego');
select is(private.build_cost(51, 25), '{59280, 39520, 14820, 0}'::bigint[], 'Odlewnia V.5: 49400 procent');
select is(private.build_time_ms(51, 1), 65000::bigint, 'czas poziomu bazowego: 65 s jak Prochownia');
select is(private.build_time_ms(51, 21), private.build_time_ms(44, 21), 'Odlewnia V.1: czas jak Prochownia');
select is(private.build_time_ms(50, 1), 0::bigint, 'Trofeum sezonu dalej bez czasu');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 51, 21, 0, 0, 3, 2]]}}') p),
  1::bigint, 'opłacony tylko poziom 21');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 51, 0, 0, 0, 3, 2]]},
    "queue": {"orders": [{"building_id": 7, "level": 21}]}}') p), 1::bigint, 'nowa Odlewnia w kolejce płaci poziom 21');
select is(private.queue_head_ms('{"grid": {"buildings": [[7, 51, 0, 0, 0, 3, 2]]},
    "queue": {"orders": [{"building_id": 7, "level": 21}]}}'), private.build_time_ms(51, 21),
  'pierwsze zlecenie nowej Odlewni: czas samego poziomu 21');
select is(private.new_building_ms(51, 21), private.build_time_ms(51, 21), 'nowa Odlewnia: czas poziomu 21');

-- ---- technologia G13, poziomy od 21 i jedna na zamek ----
select ok(private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 51, 21, 0, 0, 3, 2]]}, "research": {"done": ["G10", "G23"]}}'),
  'nowa Odlewnia bez G13 odrzucona');
select ok(not private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 51, 21, 0, 0, 3, 2]]}, "research": {"done": ["G13"]}}'),
  'z G13 przechodzi');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2], [7, 51, 20, 0, 0, 3, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14", "G4", "G30", "G31", "G32", "G12", "G33"]}}'), 'bad_building', 'Odlewnia na poziomie 20 odrzucona');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2], [7, 51, 21, 0, 0, 3, 2],
    [8, 51, 0, 10, 0, 3, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14", "G4", "G30", "G31", "G32", "G12", "G33"]}}'), 'bad_building',
  'druga Odlewnia (plac budowy) odrzucona');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 25, 30, 30, 2, 2], [7, 51, 25, 0, 0, 3, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "A12", "O14", "G4", "G30", "G31", "G32", "G12", "G33"]}}'), null, 'jedna Odlewnia V.5 w zamku epoki V');

-- ---- żelazo ×2: przepisy, górna granica i bilans ----
select is(private.goods_recipes_for('{}', '{"grid": {"buildings": [[6, 35, 21, 0, 0, 2, 2]]}}') -> 21,
  '[35, 1, 1, {"23": 1}]'::jsonb, 'bez Odlewni Kopalnia daje 1 żelazo z cyklu');
select is(private.goods_recipes_for('{}', '{"grid": {"buildings": [[6, 35, 21, 0, 0, 2, 2], [7, 51, 21, 0, 0, 3, 2]]}}') -> 21,
  '[35, 1, 1, {"23": 2}]'::jsonb, 'z Odlewnią 2 żelaza z cyklu');
select is(private.goods_recipes_for('{"grid": {"buildings": [[7, 51, 21, 0, 0, 3, 2]]}}', '{}') -> 21,
  '[35, 1, 1, {"23": 2}]'::jsonb, 'Odlewnia z poprzedniego zapisu też się liczy');
select is(private.goods_recipes_for('{}', '{"grid": {"buildings": [[7, 51, 21, 0, 0, 3, 2]]}}') - 21,
  private.goods_recipes() - 21, 'inne przepisy bez zmian');
select is((select rate from private.goods_plan('{}', '{"grid": {"buildings": [[6, 35, 21, 0, 0, 2, 2]]}}') where good = 23),
  18::bigint, 'Kopalnia V.1: 18 żelaza na godzinę');
select is((select rate from private.goods_plan('{}', '{"grid": {"buildings": [[6, 35, 21, 0, 0, 2, 2],
    [7, 51, 21, 0, 0, 3, 2]]}}') where good = 23), 36::bigint, 'Kopalnia V.1 z Odlewnią: 36 żelaza na godzinę');
select is((select rate from private.goods_plan('{}', '{"grid": {"buildings": [[6, 35, 21, 0, 0, 2, 2],
    [7, 51, 0, 0, 0, 3, 2]]}}') where good = 23), 18::bigint, 'plac budowy Odlewni nie podwaja');
select is((select b.need_all from private.goods_balance('{"grid": {"buildings": [[6, 35, 21, 0, 0, 2, 2], [7, 51, 21, 0, 0, 3, 2]]}}',
      jsonb_build_object('grid', '{"buildings": [[6, 35, 21, 0, 0, 2, 2], [7, 51, 21, 0, 0, 3, 2]]}'::jsonb, 'goods',
        jsonb_build_object('amounts', to_jsonb(array_fill(0, array[23]) || 36 || array_fill(0, array[14])))), '[]', 3600000) b
    where b.good = 22), 18::bigint, '36 żelaza z Odlewnią: zużyte 18 węgla');
select is((select b.need_all from private.goods_balance('{"grid": {"buildings": [[6, 35, 21, 0, 0, 2, 2]]}}',
      jsonb_build_object('grid', '{"buildings": [[6, 35, 21, 0, 0, 2, 2]]}'::jsonb, 'goods',
        jsonb_build_object('amounts', to_jsonb(array_fill(0, array[23]) || 36 || array_fill(0, array[14])))), '[]', 3600000) b
    where b.good = 22), 36::bigint, '36 żelaza bez Odlewni: zużyte 36 węgla');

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

-- Zamek z Dworem `p_manor`, Kopalnią rudy V.1, Odlewnią na poziomie `p_level`, badaniami `p_done` i żelazem `p_iron`.
create function pg_temp.castle(p_iron integer, p_manor integer default 25, p_level integer default 21,
    p_done jsonb default '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13",
      "O14", "G22", "G23", "G10", "G13", "G30", "G31", "G32", "G12", "G33"]')
returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), jsonb_build_array(2, 35, least(p_manor, 21), 10, 10, 2, 2),
      jsonb_build_array(3, 51, p_level, 14, 10, 3, 2))),
    'research', jsonb_build_object('done', p_done),
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'goods', jsonb_build_object('amounts', to_jsonb(array_fill(0, array[23]) || p_iron || array_fill(0, array[14]))))
$$;
grant execute on function pg_temp.castle(integer, integer, integer, jsonb) to authenticated;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (jak stan zaufany), np. węgiel z poprzedniej gry (#493).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = jsonb_set(data, '{goods,amounts}', p_goods) where player_id = '00000000-0000-0000-0000-0000000a9601';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a9601';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a9601'),
  ('00000000-0000-0000-0000-0000000a9602'),
  ('00000000-0000-0000-0000-0000000a9603');
-- konta sprzed 400 dni: zabudowa do Dworu V i badania z czasu gry
update public.players set created_at = now() - interval '400 days' where id in ('00000000-0000-0000-0000-0000000a9601',
  '00000000-0000-0000-0000-0000000a9603');
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a9602', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a9601", "role": "authenticated"}', true);
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a9601', 77, 8, pg_temp.castle(0, 25, 21,
    '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "G22", "G23",
      "G10", "G30", "G31", "G32", "G12", "G33"]'))$$,
  'PT422', 'building_locked', 'zamek z Odlewnią bez G13 odrzucony');
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a9601', 77, 8, pg_temp.castle(0, 25, 20))$$,
  'PT422', 'bad_building', 'Odlewnia na poziomie 20 odrzucona');
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a9601', 77, 8, pg_temp.castle(0))$$,
  'właściciel zakłada zamek epoki V z Kopalnią i Odlewnią po G13');
reset role;
select pg_temp.age_castle(interval '1 hour');
-- 18 węgla (22): godzina Kopalni V.1 to 18 cykli po 1 węglu
select pg_temp.server_goods(to_jsonb(array_fill(0, array[22]) || 18 || array_fill(0, array[15])));
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(36)
  where player_id = '00000000-0000-0000-0000-0000000a9601'$$, '36 żelaza po godzinie z Odlewnią i 18 węgla przechodzi');
select ok((select (data -> 'goods' -> 'amounts' ->> 23)::integer = 36 from public.castles
    where player_id = '00000000-0000-0000-0000-0000000a9601'), '36 żelaza w zbrojowni właściciela');
select is_empty($$update public.castles set data = pg_temp.castle(0)
  where player_id = '00000000-0000-0000-0000-0000000a9602' returning player_id$$, 'cudzy zamek: 0 wierszy');
-- zamek epoki IV (Dwór 20) nie postawi Odlewni: G13 to technologia epoki V
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a9603", "role": "authenticated"}', true);
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a9603', 77, 8, pg_temp.castle(0, 20))$$,
  'PT422', null, 'zamek epoki IV z G13 i Odlewnią odrzucony');
reset role;

-- ---- gracz nie woła funkcji serwera ----
set local role authenticated;
select throws_ok($$select private.goods_recipes_for('{}', '{}')$$, '42501', null, 'gracz nie wywoła goods_recipes_for');
select throws_ok($$select private.build_cost(51, 21)$$, '42501', null, 'gracz nie wywoła build_cost');
reset role;

select * from finish();
rollback;
