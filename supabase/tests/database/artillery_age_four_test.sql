-- Testy dział epoki IV (#626, ADR 0078, migracja `*_artillery_age_four.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer zna 36 rodzajów jednostek; Taraśnica (33), Kolubryna (34) i Bombarda (35) to inżynieria epoki IV
-- z Prochowni (44): Taraśnica i Bombarda po A13, Kolubryna po A14. Koszt w drewnie, żelazie (23) i prochu (35), udźwig 0,
-- utrzymanie 4, 6 i 8, szkolenie 120 s, siła obrony 0. A13 (po A12) i A14 (po A13) są w drzewku epoki IV. Bez żelaza
-- i prochu zapis odpada (`unit_no_goods`), zamek epoki III dostaje `unit_age`, a bez technologii `unit_locked`. Te same
-- liczby liczy `tests/test_artillery_age_four.gd`. Właściciel zapisuje swój zamek, obcy gracz cudzego nie zmieni, a gracz
-- nie woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(35);

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (działa 33–35, od #627 Wóz bojowy 36, od #469 Rycerz konny 37, od #817 Harcownik 38, od #961 Hajduk 39, od #962 Gwardzista 40, od #963 Muszkieter 41, od #964 Strzelec wyborowy 42, od #470 Cyrulik 43, od #1087 piechota epoki VI 44–46, od #624 Strzelec konny 52, od #1254 Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(array[private.unit_carry(33), private.unit_carry(34), private.unit_carry(35)], '{0, 0, 0}'::integer[],
  'działa: udźwig 0');
select is(array[private.unit_upkeep(33), private.unit_upkeep(34), private.unit_upkeep(35)], '{8, 12, 16}'::integer[],
  'utrzymanie 8, 12 i 16 żywności na godzinę (×2, ADR 0145)');
select is(array[private.unit_class(33), private.unit_class(34), private.unit_class(35)], '{-1, -1, -1}'::integer[],
  'działa to inżynieria');
select is(private.unit_res_cost(33), '{60, 0, 0, 0}'::bigint[], 'Taraśnica: 60 drewna');
select is(private.unit_res_cost(34), '{80, 0, 0, 0}'::bigint[], 'Kolubryna: 80 drewna');
select is(private.unit_res_cost(35), '{150, 0, 0, 0}'::bigint[], 'Bombarda: 150 drewna');
select is(private.unit_goods_cost(33), '{"23": 15, "35": 2}'::jsonb, 'Taraśnica: 15 żelaza i 2 prochu');
select is(private.unit_goods_cost(34), '{"23": 25, "35": 3}'::jsonb, 'Kolubryna: 25 żelaza i 3 prochu');
select is(private.unit_goods_cost(35), '{"23": 40, "35": 5}'::jsonb, 'Bombarda: 40 żelaza i 5 prochu');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_goods_cost(32), '{"20": 2, "35": 2}'::jsonb, 'Ogniomistrz bez zmian');
select is(private.unit_rules() -> 33, '[3, "A13", 44]'::jsonb, 'Taraśnica: epoka IV, A13, Prochownia');
select is(private.unit_rules() -> 34, '[3, "A14", 44]'::jsonb, 'Kolubryna: epoka IV, A14, Prochownia');
select is(private.unit_rules() -> 35, '[3, "A13", 44]'::jsonb, 'Bombarda: epoka IV, A13, Prochownia');
select is(private.train_ms(35, 1), 120000::bigint, 'Bombarda: 120 s na poziomie 1');

-- ---- drzewko ----
select is(private.tech_tree() -> 'A13', '[3, ["A12"]]'::jsonb, 'A13 Bombardy: epoka IV, po A12');
select is(private.tech_tree() -> 'A14', '[3, ["A13"]]'::jsonb, 'A14 Kule żeliwne: epoka IV, po A13');
select is(private.tech_tree() -> 'G10', '[3, ["A12"]]'::jsonb, 'G10 dalej w drzewku');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 33, 10], [2, 34, 10], [3, 35, 10]]}}', null), 0,
  'działa w obronie nie walczą: siła 0');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 32, 10]]}}', null), 150,
  'Ogniomistrz dalej 15 na jednostkę');

-- ---- reguły armii w zapisie ----
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), '[2, 44, 16, 10, 10, 2, 2]'::jsonb)),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(16, '["O1", "G1", "A7", "G6", "A12", "G10", "G4", "G30", "G31", "G32"]', '[[1, 35, 1]]')),
  'unit_locked', 'Bombarda bez A13 odrzucona');
select is(private.castle_army_problem(pg_temp.army(16, '["O1", "G1", "A7", "G6", "A12", "G10", "A13", "G4", "G30", "G31", "G32"]', '[[1, 35, 1]]')),
  null::text, 'Bombarda z A13 w epoce IV przechodzi');
select is(private.castle_army_problem(pg_temp.army(16, '["O1", "G1", "A7", "G6", "A12", "G10", "A13", "G4", "G30", "G31", "G32"]', '[[1, 34, 1]]')),
  'unit_locked', 'Kolubryna bez A14 odrzucona');
select is(private.castle_army_problem(pg_temp.army(16, '["O1", "G1", "A7", "G6", "A12", "G10", "A13", "A14", "G4", "G30", "G31", "G32"]', '[[1, 34, 1]]')),
  null::text, 'Kolubryna z A14 przechodzi');
select is(private.castle_army_problem(pg_temp.army(15, '["O1", "G1", "A12", "G10", "A13"]', '[[1, 33, 1]]')),
  'unit_age', 'Taraśnica w epoce III odrzucona');

-- ---- bilans towarów (ADR 0035) ----
select is((select array_agg(b.need_units order by b.good) from private.goods_balance('{}',
    '{"recruitment": {"squads": [[1, 33, 2], [2, 35, 1]]}}', '[]', 0) b where b.good in (23, 35)), '{70, 9}'::bigint[],
  '2 Taraśnice i Bombarda: 70 żelaza i 9 prochu');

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

-- Zamek epoki IV: Dwór IV.1, Prochownia IV.1, badania do A13 i G10, oddziały `p_squads` i zapas 36 towarów z {towar: ilość}.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid',
      '{"buildings": [[1, 5, 16, 30, 30, 2, 2], [2, 44, 16, 10, 10, 2, 2]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A38", "A45", "A40", "A41", "A44", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "G24", "A3", "G10", "A13", "G30", "G31", "G32"]}'::jsonb,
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
  'gracz zakłada zamek epoki IV z Prochownią i A13');
reset role;
-- w zbrojowni 40 żelaza i 7 prochu (Kuźni i Węglarza nie ma, więc nic nie przybędzie)
select pg_temp.server_goods('{"23": 40, "35": 7}');
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 35, 2]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a6251'$$, 'PT422', 'unit_no_goods',
  '2 Bombardy z 40 żelaza i 7 prochu odrzucone');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 35, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a6251'$$,
  '1 Bombarda z żelaza i prochu w zbrojowni przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000a6251'),
  '[[1, 35, 1]]'::jsonb, 'oddział zapisany');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 35, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a6252' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.unit_goods_cost(35)$$, '42501', null, 'gracz nie wywoła unit_goods_cost');
select throws_ok($$select private.tech_tree()$$, '42501', null, 'gracz nie wywoła tech_tree');
reset role;

select * from finish();
rollback;
