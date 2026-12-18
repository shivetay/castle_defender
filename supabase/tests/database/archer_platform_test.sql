-- Testy Pomostu strzeleckiego (#389, ADR 0043, migracja `*_archer_platform.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Pomost (rodzaj 40) kosztuje i buduje się od poziomu 1 z krzywej gry, czas liczy jak umocnienia, a do siły
-- obrony wchodzi jak wał. Te same liczby liczy `tests/test_archer_platform.gd`. Właściciel zapisuje swój zamek
-- z Pomostem, obcy gracz cudzego nie zmieni, a gracz nie woła funkcji serwera. Testy biegną też na projekcie
-- w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(17);

-- ---- koszt i czas ----
select is(private.build_cost(40, 1), '{30, 0, 10, 0}'::bigint[], 'Pomost poziom 1: koszt bazowy');
select is(private.build_cost(40, 6), '{255, 0, 85, 0}'::bigint[], 'Pomost II.1: 850 procent kosztu bazowego');
select is(private.build_cost(39, 11), '{320, 640, 480, 0}'::bigint[], 'Fosa wodna bez zmian');
select is(private.build_time_ms(40, 1), 20000::bigint, 'Pomost poziom 1: 20 s');
select is(private.build_time_ms(40, 6), 2200000::bigint, 'Pomost II.1: 20 s × 110 (jak umocnienia)');
select is(private.build_time_ms(0, 6), 550000::bigint, 'Wał II.1 bez zmian: 5 s × 110');
select is(private.build_time_ms(39, 11), 3200000::bigint, 'Fosa wodna bez zmian');
select is(private.build_need_ms('{}', '{"grid": {"buildings": [[7, 40, 1, 0, 0, 1, 1]]}}'), 20000::bigint,
  'nowy Pomost: czas poziomu 1');

-- ---- siła obrony: Pomost jak wał ----
select is(private.defense_strength('{"grid": {"buildings": [[7, 40, 4, 0, 0, 1, 1]]}}', null), 9,
  'Pomost poziom 4: 9 jak wał');
select is(private.defense_strength('{"grid": {"buildings": [[7, 0, 4, 0, 0, 1, 1]]}}', null), 9, 'wał poziom 4 bez zmian');
select is(private.defense_strength('{"grid": {"buildings": [[7, 40, 0, 0, 0, 1, 1]]}}', null), 0, 'plac budowy Pomostu: 0');
select is(private.defense_strength('{"grid": {"buildings": [[7, 40, 99, 0, 0, 1, 1], [8, 3, 1, 2, 2, 2, 2]]}}', null), 209,
  'Pomost ponad 30 jak 30 (186, #1084) i wieża poziom 1 (23) bez zmian');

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

-- Zamek epoki I z Dworem na poziomie 1 i Pomostem na poziomie `p_level`.
create function pg_temp.castle(p_level integer) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings',
      jsonb_build_array('[1, 5, 1, 30, 30, 2, 2]'::jsonb, jsonb_build_array(2, 40, p_level, 10, 10, 1, 1))),
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb)
$$;
grant execute on function pg_temp.castle(integer) to authenticated;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a3891'),
  ('00000000-0000-0000-0000-0000000a3892');
update public.players set created_at = now() - interval '20 days' where id = '00000000-0000-0000-0000-0000000a3891';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a3892', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a3891", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a3891', 77, 8, pg_temp.castle(1))$$,
  'gracz zakłada zamek epoki I z Pomostem, bez technologii');
select throws_ok($$update public.castles set data = pg_temp.castle(2)
  where player_id = '00000000-0000-0000-0000-0000000a3891'$$, 'PT422', 'building_over_manor',
  'Pomost ponad poziom Dworu odrzucony');
select is_empty($$update public.castles set data = pg_temp.castle(1)
  where player_id = '00000000-0000-0000-0000-0000000a3892' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.build_cost(40, 1)$$, '42501', null, 'gracz nie wywoła build_cost');
select throws_ok($$select private.defense_strength('{}', null)$$, '42501', null, 'gracz nie wywoła defense_strength');
reset role;

select * from finish();
rollback;
