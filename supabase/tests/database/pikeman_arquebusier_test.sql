-- Testy Pikiniera i Hakownika (#622, ADR 0072, migracja `*_pikeman_arquebusier.sql`), uruchamiane przez `supabase test db`
-- (pgTAP). Kryteria: serwer zna 33 rodzaje jednostek (od #623 Drab 31, od #625 Ogniomistrz 32); Pikinier (29) wymaga A24, epoki IV i Domu drużyny (19), zużywa
-- pikę (32) i napierśnik (33); Hakownik (30) wymaga A55, epoki IV i Strzelnicy (20), zużywa hakownicę (30) i 10 kul (34).
-- Bez towarów zapis odpada (`unit_no_goods`), zamek epoki III dostaje `unit_age`, a bez technologii `unit_locked`. Te same
-- liczby liczy `tests/test_pikeman_arquebusier.gd`. Właściciel zapisuje swój zamek, obcy gracz cudzego nie zmieni, a gracz
-- nie woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(34);

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (Pikinier 29, Hakownik 30, od #623 Drab 31, od #625 Ogniomistrz 32, od #626 działa 33–35, od #627 Wóz bojowy 36, od #469 Rycerz konny 37, od #817 Harcownik 38, od #961 Hajduk 39, od #962 Gwardzista 40, od #963 Muszkieter 41, od #964 Strzelec wyborowy 42, od #470 Cyrulik 43, od #1087 piechota epoki VI 44–46, od #624 Strzelec konny 52, od #1254 Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(private.unit_carry(29), 5, 'Pikinier: udźwig 5');
select is(private.unit_carry(30), 5, 'Hakownik: udźwig 5');
select is(private.unit_upkeep(29), 2, 'Pikinier: utrzymanie 2/h (ADR 0145)');
select is(private.unit_upkeep(30), 6, 'Hakownik: utrzymanie 6/h (skala armii, #862, ×2 z ADR 0145)');
select is(private.unit_class(29), 1, 'Pikinier: klasa ciężka');
select is(private.unit_class(30), 2, 'Hakownik: klasa strzelecka');
select is(private.unit_res_cost(29), '{0, 0, 20, 0}'::bigint[], 'Pikinier: 20 żywności');
select is(private.unit_res_cost(30), '{0, 0, 23, 0}'::bigint[], 'Hakownik: 23 żywności (#862)');
select is(private.unit_goods_cost(29), '{"32": 1, "33": 1}'::jsonb, 'Pikinier: pika i napierśnik');
select is(private.unit_goods_cost(30), '{"30": 1, "34": 15, "35": 3}'::jsonb, 'Hakownik: hakownica, 15 kul i 3 prochu (#862)');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_rules() -> 29, '[3, "A24", 19]'::jsonb, 'Pikinier: epoka IV, A24, Dom drużyny');
select is(private.unit_rules() -> 30, '[3, "A55", 20]'::jsonb, 'Hakownik: epoka IV, A55, Strzelnica');
select is(private.train_ms(29, 1), 70000::bigint, 'Pikinier: 70 s na poziomie 1');
select is(private.train_ms(30, 20), 6250::bigint, 'Hakownik: 75 s / 12 na poziomie 20');
select is(private.unit_goods_cost(18), '{"28": 1, "29": 15}'::jsonb, 'Kusznik: kusza i 15 bełtów (#862)');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 29, 10], [2, 30, 10]]}}', null), 310,
  'siła obrony: 10 Pikinierów (15) i 10 Hakowników (16)');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 29, 10]]}}', '{"orders": [[1, 6, 0, 0, []]]}'), 160,
  'Pikinierzy w garnizonie: 16 na jednostkę');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 36, 10]]}}', null), 0,
  'rodzaj 36 nie liczy się do siły');

-- ---- reguły armii w zapisie ----
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), '[2, 19, 1, 10, 10, 3, 2]'::jsonb, '[3, 20, 1, 14, 10, 3, 2]'::jsonb)),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(16, '["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G32"]', '[[1, 29, 5]]')), 'unit_locked',
  'Pikinier bez A24 odrzucony');
select is(private.castle_army_problem(pg_temp.army(16, '["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G32"]', '[[1, 30, 5]]')), 'unit_locked',
  'Hakownik bez A55 odrzucony');
select is(private.castle_army_problem(pg_temp.army(16, '["O1", "G1", "A7", "G6", "A12", "A24", "A55", "G4", "G30", "G31", "G32"]',
    '[[1, 29, 5], [2, 30, 5]]')), null::text, 'Pikinier z A24 i Hakownik z A55 w epoce IV przechodzą');
select is(private.castle_army_problem(pg_temp.army(15, '["O1", "G1", "A7", "G6", "A24", "A55", "G4", "G30", "G31"]', '[[1, 29, 5]]')),
  'unit_age', 'Pikinier w epoce III odrzucony');
select is(private.castle_army_problem(pg_temp.army(15, '["O1", "G1", "A7", "G6", "A24", "A55", "G4", "G30", "G31"]', '[[1, 30, 5]]')),
  'unit_age', 'Hakownik w epoce III odrzucony');

-- ---- bilans towarów (ADR 0035) ----
select is((select array_agg(b.need_units order by b.good) filter (where b.good in (30, 32, 33, 34))
    from private.goods_balance('{}', '{"recruitment": {"squads": [[1, 29, 5], [2, 30, 2]]}}', '[]', 0) b),
  '{2, 5, 5, 30}'::bigint[], '5 Pikinierów i 2 Hakowników: 2 hakownice, 5 pik, 5 napierśników i 30 kul');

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

-- Zamek epoki IV: Dwór IV.1, Dom drużyny 1, Strzelnica 1, badania do A24 i A55, oddziały `p_squads`
-- i zapas 35 towarów z {towar: ilość}.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid',
      '{"buildings": [[1, 5, 16, 30, 30, 2, 2], [2, 19, 1, 10, 10, 3, 2], [3, 20, 1, 14, 10, 3, 2]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A38", "A45", "A40", "A41", "A44", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "A8", "A23", "A24", "A55", "G30", "G31", "G32"]}'::jsonb,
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
  update public.castles set data = pg_temp.castle('[]', p_goods) where player_id = '00000000-0000-0000-0000-0000000a6221';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a6221';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a6221'),
  ('00000000-0000-0000-0000-0000000a6222');
-- konto sprzed 60 dni: zabudowa do Dworu IV.1 i badania z czasu gry
update public.players set created_at = now() - interval '60 days' where id = '00000000-0000-0000-0000-0000000a6221';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a6222', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a6221", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a6221', 77, 8, pg_temp.castle('[]', '{}'))$$,
  'gracz zakłada zamek epoki IV z Domem drużyny, Strzelnicą, A24 i A55');
reset role;
-- w zbrojowni 3 piki, 2 napierśniki, 2 hakownice, 20 kul i 3 prochu (#862)
select pg_temp.server_goods('{"32": 3, "33": 2, "30": 2, "34": 20, "35": 3}');
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 29, 3]]', '{"30": 2, "34": 20, "35": 3}')
  where player_id = '00000000-0000-0000-0000-0000000a6221'$$, 'PT422', 'unit_no_goods',
  '3 Pikinierów z 2 napierśników odrzuconych');
select throws_ok($$update public.castles set data = pg_temp.castle('[[2, 30, 2]]', '{"32": 3, "33": 2}')
  where player_id = '00000000-0000-0000-0000-0000000a6221'$$, 'PT422', 'unit_no_goods',
  '2 Hakowników z 20 kul odrzuconych');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 29, 2], [2, 30, 1]]', '{"32": 1, "30": 1, "34": 5}')
  where player_id = '00000000-0000-0000-0000-0000000a6221'$$,
  '2 Pikinierów i Hakownik z towarów w zbrojowni przechodzą');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000a6221'),
  '[[1, 29, 2], [2, 30, 1]]'::jsonb, 'oddziały zapisane');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 29, 2]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a6222' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.unit_goods_cost(29)$$, '42501', null, 'gracz nie wywoła unit_goods_cost');
reset role;

select * from finish();
rollback;
