-- Testy donżonu rosnącego z epoką (#103, ADR 0027), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: donżon (KEEP = 21) stoi na pierwszym poziomie epoki zamku (1 / 6 / 11, jak BuildGrid.keep_level_for_age
-- w grze, test `tests/test_keep_by_age.gd`), nie wyżej niż epoka liczona przez serwer, a jego skok jest darmowy
-- (bez czasu budowy i bez kosztu w bilansie). Zapis właściciela z donżonem epoki przechodzi, zawyżony donżon nie,
-- obcy gracz cudzego zamku nie zmieni, a gracz i anon nie wołają funkcji serwera.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa: liczą tylko swoje konta.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(20);

-- ---- poziom donżonu a epoka zamku ----
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 3, 30, 30, 2, 2], [2, 21, 1, 10, 10, 2, 2]]}}'),
  null, 'epoka I: donżon 1');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 5, 30, 30, 2, 2], [2, 21, 6, 10, 10, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G4", "G30"]}}'),
  'building_over_manor', 'Dwór I.5: donżon 6 za wysoko');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 6, 30, 30, 2, 2], [2, 21, 6, 10, 10, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G4", "G30"]}}'),
  null, 'epoka II: donżon 6');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 8, 30, 30, 2, 2], [2, 21, 1, 10, 10, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G4", "G30"]}}'),
  null, 'epoka II: stary zapis z donżonem 1 przechodzi');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 10, 30, 30, 2, 2], [2, 21, 11, 10, 10, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'),
  'building_over_manor', 'Dwór II.5: donżon 11 za wysoko');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 11, 30, 30, 2, 2], [2, 21, 11, 10, 10, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'),
  null, 'epoka III: donżon 11');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 15, 30, 30, 2, 2], [2, 21, 15, 10, 10, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'),
  'bad_building', 'donżon 15 nie istnieje (tylko 1 / 6 / 11)');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 8, 30, 30, 2, 2], [2, 21, 7, 10, 10, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G4", "G30"]}}'),
  'bad_building', 'donżon 7 nie istnieje');

-- ---- skok donżonu jest darmowy ----
select is(private.build_need_ms('{"grid": {"buildings": [[1, 5, 6, 30, 30, 2, 2], [2, 21, 1, 10, 10, 2, 2]]}}',
    '{"grid": {"buildings": [[1, 5, 6, 30, 30, 2, 2], [2, 21, 6, 10, 10, 2, 2]]}}'), 0::bigint, 'donżon 1 → 6 bez czasu budowy');
select is(private.build_need_ms('{"grid": {"buildings": [[1, 5, 5, 30, 30, 2, 2], [2, 21, 1, 10, 10, 2, 2]]}}',
    '{"grid": {"buildings": [[1, 5, 6, 30, 30, 2, 2], [2, 21, 6, 10, 10, 2, 2]]}}'), private.build_time_ms(5, 6),
  'przebudowa Dworu liczy się jak dotąd, donżon nie');
select is((select count(*)::integer from private.build_paid('{"grid": {"buildings": [[2, 21, 11, 10, 10, 2, 2]]}}') x
    where x.kind = 21), 0, 'poziomy donżonu poza bilansem kosztu');
select is((select count(*)::integer from private.build_paid('{"grid": {"buildings": [[3, 3, 6, 10, 10, 2, 2]]}}') x
    where x.kind = 3), 6, 'inne budynki dalej opłacone od poziomu 1');

-- ---- zapis zamku przez gracza: właściciel tak, zawyżony donżon nie, obcy nie ----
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

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a2601'),
  ('00000000-0000-0000-0000-0000000a2602');
-- konto sprzed 20 dni: zabudowa do Dworu II.1 i badania z czasu gry
update public.players set created_at = now() - interval '20 days' where id = '00000000-0000-0000-0000-0000000a2601';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a2602', 79, 8,
    '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2], [2, 21, 1, 10, 10, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a2601", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a2601', 77, 8,
   '{"grid": {"buildings": [[1, 5, 6, 30, 30, 2, 2], [2, 21, 1, 10, 10, 2, 2]]},
     "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G30"]}}')$$,
  'gracz zakłada zamek epoki II ze starym donżonem 1');
select lives_ok($$update public.castles set data =
  '{"grid": {"buildings": [[1, 5, 6, 30, 30, 2, 2], [2, 21, 6, 10, 10, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G30"]}, "economy": {"amounts": [0, 0, 0, 0]}}'
  where player_id = '00000000-0000-0000-0000-0000000a2601'$$, 'donżon rośnie do epoki II bez czasu i kosztu');
select throws_ok($$update public.castles set data =
  '{"grid": {"buildings": [[1, 5, 6, 30, 30, 2, 2], [2, 21, 11, 10, 10, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G30"]}, "economy": {"amounts": [0, 0, 0, 0]}}'
  where player_id = '00000000-0000-0000-0000-0000000a2601'$$, 'PT422', 'building_over_manor',
  'donżon epoki III w zamku epoki II odrzucony');
select is((select (data -> 'grid' -> 'buildings' -> 1 ->> 2)::integer from public.castles
    where player_id = '00000000-0000-0000-0000-0000000a2601'), 6, 'zostaje donżon epoki II');
select is_empty($$update public.castles set data =
  '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2], [2, 21, 6, 10, 10, 2, 2]]}}'
  where player_id = '00000000-0000-0000-0000-0000000a2602' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.castle_buildings_problem('{}'::jsonb)$$, '42501', null,
  'gracz nie wywoła castle_buildings_problem');
reset role;
select is((select (data -> 'grid' -> 'buildings' -> 1 ->> 2)::integer from public.castles
    where player_id = '00000000-0000-0000-0000-0000000a2602'), 1, 'cudzy donżon bez zmian');
set local role anon;
select throws_ok($$select private.build_need_ms('{}'::jsonb, '{}'::jsonb)$$, '42501', null, 'anon nie wywoła build_need_ms');
reset role;

select * from finish();
rollback;
