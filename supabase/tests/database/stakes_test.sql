-- Testy Częstokołu (#390, migracja `*_stakes.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Częstokół (rodzaj 48) kosztuje i buduje się od poziomu 6 z krzywej gry (czas jak umocnienia), wymaga O4,
-- a zapis z nim na poziomie 1–5 albo ponad 10 jest odrzucany. O4 jest w drzewku (epoka II, wymaga O3). Te same liczby
-- liczy `tests/test_stakes.gd`. Właściciel zapisuje swój zamek z Częstokołem po O4, obcy gracz cudzego nie zmieni,
-- a gracz nie woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(19);

-- ---- koszt i czas od poziomu 6 ----
select is(private.build_cost(48, 6), '{170, 0, 85, 0}'::bigint[], 'Częstokół II.1: 850 procent kosztu bazowego');
select is(private.build_cost(48, 10), '{500, 0, 250, 0}'::bigint[], 'Częstokół II.5: 2500 procent');
select is(private.build_time_ms(48, 6), 1100000::bigint, 'Częstokół II.1: 10 s × 110 (jak umocnienia)');
select is(private.build_time_ms(48, 10), 2550000::bigint, 'Częstokół II.5: 10 s × 255');
select is(private.build_time_ms(46, 1), 60000::bigint, 'Warsztat oblężniczy bez zmian');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 48, 6, 0, 0, 1, 1]]}}') p),
  1::bigint, 'opłacony tylko poziom 6');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 48, 0, 0, 0, 1, 1]]},
    "queue": {"orders": [{"building_id": 7, "level": 6}]}}') p), 1::bigint, 'nowy Częstokół w kolejce płaci poziom 6');

-- ---- technologia O4 i poziomy 6–10 ----
select ok(private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 48, 6, 0, 0, 1, 1]]}, "research": {"done": ["O3"]}}'),
  'nowy Częstokół bez O4 odrzucony');
select ok(not private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 48, 6, 0, 0, 1, 1]]}, "research": {"done": ["O4"]}}'),
  'z O4 przechodzi');
select is(private.tech_tree() -> 'O4', '[1, ["O3"]]'::jsonb, 'O4: epoka II, wymaga O3');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 6, 30, 30, 2, 2], [7, 48, 5, 0, 0, 1, 1]]},
    "research": {"done": ["O1", "G1", "A7", "G4", "G30"]}}'), 'bad_building', 'Częstokół na poziomie 5 odrzucony');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 11, 30, 30, 2, 2], [7, 48, 11, 0, 0, 1, 1]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'), 'bad_building', 'Częstokół na poziomie 11 odrzucony');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 11, 30, 30, 2, 2], [7, 48, 10, 0, 0, 1, 1]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'), null, 'Częstokół II.5 w zamku epoki III przechodzi');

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

-- Zamek epoki II (Dwór II.1) z Częstokołem na poziomie 6 i badaniami `p_done`.
create function pg_temp.castle(p_done jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings',
      jsonb_build_array('[1, 5, 6, 30, 30, 2, 2]'::jsonb, '[2, 48, 6, 10, 10, 1, 1]'::jsonb)),
    'research', jsonb_build_object('done', p_done), 'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb)
$$;
grant execute on function pg_temp.castle(jsonb) to authenticated;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a3901'),
  ('00000000-0000-0000-0000-0000000a3902');
-- konto sprzed 20 dni: zabudowa do Dworu II.1 i badania z czasu gry
update public.players set created_at = now() - interval '20 days' where id = '00000000-0000-0000-0000-0000000a3901';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a3902', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a3901", "role": "authenticated"}', true);
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a3901', 77, 8, pg_temp.castle('["O1", "G1", "G18", "G19", "A2", "A43", "A7", "O2", "O3", "G4", "G30"]'))$$,
  'PT422', 'building_locked', 'zamek z Częstokołem bez O4 odrzucony');
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a3901', 77, 8, pg_temp.castle('["O1", "G1", "G18", "G19", "A2", "A43", "A7", "O2", "O3", "O4", "G4", "G30"]'))$$,
  'gracz zakłada zamek epoki II z Częstokołem po O4');
-- nowe badanie (G2) uruchamia kontrolę zabudowy; Częstokół już stał, więc zapis przechodzi
select lives_ok($$update public.castles set data = pg_temp.castle('["O1", "G1", "G18", "G19", "A2", "A43", "A7", "O2", "O3", "O4", "G2", "G4", "G30"]')
  where player_id = '00000000-0000-0000-0000-0000000a3901'$$, 'właściciel zapisuje zamek z Częstokołem, który już stał');
select is_empty($$update public.castles set data = pg_temp.castle('["O2", "O3", "O4"]')
  where player_id = '00000000-0000-0000-0000-0000000a3902' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.build_cost(48, 6)$$, '42501', null, 'gracz nie wywoła build_cost');
select throws_ok($$select private.castle_buildings_problem('{}')$$, '42501', null,
  'gracz nie wywoła castle_buildings_problem');
reset role;

select * from finish();
rollback;
