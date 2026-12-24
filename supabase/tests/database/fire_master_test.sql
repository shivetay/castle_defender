-- Testy Ogniomistrza (#625, ADR 0077, migracja `*_fire_master.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer zna 33 rodzaje jednostek; Ogniomistrz (32) to jednostka specjalna epoki IV z A54 i Prochowni (44),
-- kosztuje 15 żywności, 2 prochu (35) i 2 smoły (20), ma udźwig 5 i utrzymanie 1. Bez prochu i smoły zapis odpada
-- (`unit_no_goods`), zamek epoki III dostaje `unit_age`, a bez A54 `unit_locked`. Hakownik dalej zużywa 2 prochu. Te same
-- liczby liczy `tests/test_fire_master.gd`. Właściciel zapisuje swój zamek, obcy gracz cudzego nie zmieni, a gracz nie
-- woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(26);

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (Ogniomistrz 32, od #626 działa 33–35, od #627 Wóz bojowy 36, od #469 Rycerz konny 37, od #817 Harcownik 38, od #961 Hajduk 39, od #962 Gwardzista 40, od #963 Muszkieter 41, od #964 Strzelec wyborowy 42, od #470 Cyrulik 43, od #1087 piechota epoki VI 44–46, od #624 Strzelec konny 52, od #1254 Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(private.unit_carry(32), 5, 'Ogniomistrz: udźwig 5');
select is(private.unit_upkeep(32), 2, 'Ogniomistrz: utrzymanie 2/h (ADR 0145)');
select is(private.unit_class(32), 4, 'Ogniomistrz: klasa specjalna');
select is(private.unit_res_cost(32), '{0, 0, 15, 0}'::bigint[], 'Ogniomistrz: 15 żywności');
select is(private.unit_goods_cost(32), '{"20": 2, "35": 2}'::jsonb, 'Ogniomistrz: 2 smoły i 2 prochu');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_goods_cost(30), '{"30": 1, "34": 15, "35": 3}'::jsonb, 'Hakownik dalej z prochem (#862)');
select is(private.unit_goods_cost(31), '{"31": 1}'::jsonb, 'Drab bez zmian');
select is(private.unit_rules() -> 32, '[3, "A54", 44]'::jsonb, 'Ogniomistrz: epoka IV, A54, Prochownia');
select is(private.train_ms(32, 1), 60000::bigint, 'Ogniomistrz: 60 s na poziomie 1');
select is(private.train_ms(32, 20), 5000::bigint, 'Ogniomistrz: 60 s / 12 na poziomie 20');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 32, 10]]}}', null), 150,
  'siła obrony: 10 Ogniomistrzów (15)');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 32, 10]]}}', '{"orders": [[1, 6, 0, 0, []]]}'), 160,
  'Ogniomistrzowie w garnizonie: 16 na jednostkę');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 36, 10]]}}', null), 0,
  'rodzaj 36 nie liczy się do siły');

-- ---- reguły armii w zapisie ----
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), '[2, 44, 16, 10, 10, 2, 2]'::jsonb)),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(16, '["O1", "G1", "A7", "G6", "A12", "G24", "A3", "G10", "G4", "G30", "G31", "G32"]', '[[1, 32, 5]]')),
  'unit_locked', 'Ogniomistrz bez A54 odrzucony');
select is(private.castle_army_problem(pg_temp.army(16, '["O1", "G1", "A7", "G6", "A12", "G24", "A3", "G10", "A54", "G4", "G30", "G31", "G32"]', '[[1, 32, 5]]')),
  null::text, 'Ogniomistrz z A54 w epoce IV przechodzi');
select is(private.castle_army_problem(pg_temp.army(15, '["O1", "G1", "A12", "G24", "A3", "G10", "A54"]', '[[1, 32, 5]]')),
  'unit_age', 'Ogniomistrz w epoce III odrzucony');

-- ---- bilans towarów (ADR 0035) ----
select is((select array_agg(b.need_units order by b.good) from private.goods_balance('{}',
    '{"recruitment": {"squads": [[1, 32, 7]]}}', '[]', 0) b where b.good in (20, 35)), '{14, 14}'::bigint[],
  '7 Ogniomistrzów: 14 smoły i 14 prochu');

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

-- Zamek epoki IV: Dwór IV.1, Prochownia IV.1, badania do A54 i G10, oddziały `p_squads` i zapas 36 towarów z {towar: ilość}.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid',
      '{"buildings": [[1, 5, 16, 30, 30, 2, 2], [2, 44, 16, 10, 10, 2, 2]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A38", "A45", "A40", "A41", "A44", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "G24", "A3", "G10", "A54", "G30", "G31", "G32"]}'::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts',
      to_jsonb(array(select coalesce((p_goods ->> g::text)::integer, 0) from generate_series(0, 35) g order by g))))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb) to authenticated;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (stan zaufany).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.castle('[]', p_goods) where player_id = '00000000-0000-0000-0000-0000000a6251';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a6251';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a6251'),
  ('00000000-0000-0000-0000-0000000a6252');
-- konto sprzed 60 dni: zabudowa do Dworu IV.1 i badania z czasu gry
update public.players set created_at = now() - interval '60 days' where id = '00000000-0000-0000-0000-0000000a6251';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a6252', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a6251", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a6251', 77, 8, pg_temp.castle('[]', '{}'))$$,
  'gracz zakłada zamek epoki IV z Prochownią i A54');
reset role;
-- w zbrojowni 4 prochu i 3 smoły (Smolarni nie ma, więc smoły nie przybędzie)
select pg_temp.server_goods('{"35": 4, "20": 3}');
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 32, 2]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a6251'$$, 'PT422', 'unit_no_goods',
  '2 Ogniomistrzów z 3 smoły odrzuconych');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 32, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a6251'$$,
  '1 Ogniomistrz z prochu i smoły w zbrojowni przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000a6251'),
  '[[1, 32, 1]]'::jsonb, 'oddział zapisany');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 32, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a6252' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.unit_goods_cost(32)$$, '42501', null, 'gracz nie wywoła unit_goods_cost');
reset role;

select * from finish();
rollback;
