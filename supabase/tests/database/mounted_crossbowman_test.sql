-- Testy Strzelca konnego (#624, ADR 0198, migracja `*_mounted_crossbowman.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer zna 53 rodzaje jednostek; Strzelec konny (52) to klasa szybka (3) epoki IV ze Stajni (17) po A53
-- Strzelcy konni. Koszt 20 żywności, siodło (18), koń (21), kusza (28) i 10 bełtów (29), udźwig 10, utrzymanie 4,
-- szkolenie 60 s, siła obrony 17 (w garnizonie 19). Bez towarów zapis odpada (`unit_no_goods`), zamek epoki III dostaje
-- `unit_age`, a bez A53 `unit_locked`. Atak z nim i wersją symulacji poniżej 2900 to `unsupported_version`. Te same
-- liczby liczy `tests/test_mounted_crossbowman.gd`. Właściciel zapisuje swój zamek, obcy gracz cudzego nie zmieni,
-- a gracz nie woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(31);

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (Strzelec konny 52, od #1254 Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(private.unit_carry(52), 10, 'Strzelec konny: udźwig 10 jak konnica');
select is(private.unit_upkeep(52), 4, 'Strzelec konny: utrzymanie 4 żywności na godzinę jak konnica');
select is(private.unit_class(52), 3, 'Strzelec konny to klasa szybka');
select is(private.unit_res_cost(52), '{0, 0, 20, 0}'::bigint[], 'Strzelec konny: 20 żywności');
select is(private.unit_goods_cost(52), '{"18": 1, "21": 1, "28": 1, "29": 10}'::jsonb,
  'Strzelec konny: siodło, koń, kusza i 10 bełtów');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_goods_cost(51), '{"42": 4, "43": 6}'::jsonb, 'Namiot medyka bez zmian');
select is(private.unit_rules() -> 52, '[3, "A53", 17]'::jsonb, 'Strzelec konny: epoka IV, A53, Stajnia');
select is(private.unit_rules() -> 37, '[2, "A51", 17]'::jsonb, 'Rycerz dalej ze Stajni');
select is(private.train_ms(52, 1), 60000::bigint, 'Strzelec konny: 60 s na poziomie 1');
select is(private.tech_tree() -> 'A53', '[3, ["A8", "A7"]]'::jsonb, 'A53 bez zmian: epoka IV, wymaga A8 i A7');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 52, 10]]}}', null), 170,
  'Strzelec konny w obronie: 17 na jednostkę');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 52, 10]]}}', '{"orders": [[1, 6, 0, 0]]}'), 190,
  'Strzelec konny w garnizonie: 19 na jednostkę');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 65, 10]]}}', null), 0, 'rodzaj spoza tablicy: 0');

-- ---- reguły armii w zapisie ----
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), jsonb_build_array(2, 17, least(p_manor, 16), 10, 10, 2, 2))),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(16, '["O1", "G1", "A2", "A43", "A7", "G6", "A12", "A48", "A8"]', '[[1, 52, 1]]')),
  'unit_locked', 'Strzelec konny bez A53 odrzucony');
select is(private.castle_army_problem(pg_temp.army(16, '["O1", "G1", "A2", "A43", "A7", "G6", "A12", "A48", "A8", "A53"]', '[[1, 52, 1]]')),
  null::text, 'Strzelec konny z A53 w epoce IV przechodzi');
select is(private.castle_army_problem(pg_temp.army(15, '["O1", "G1", "A53"]', '[[1, 52, 1]]')),
  'unit_age', 'Strzelec konny w epoce III odrzucony');

-- ---- atak: wersja symulacji ----
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a6241'),
  ('00000000-0000-0000-0000-0000000a6242');
select throws_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000a6241', 0, 1, 1, 'abandoned', '[[52, 1], [0, 5]]', 2800)$$,
  'P0001', 'unsupported_version', 'Strzelec konny ze starszą wersją symulacji: unsupported_version');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000a6241', 0, 1, 1, 'abandoned', '[[52, 1], [0, 5]]', 2900)$$,
  'Strzelec konny z wersją 2900 przechodzi');
select throws_ok(
  $$update public.attacks set sim_version = 2800
    where attacker_id = '00000000-0000-0000-0000-0000000a6241' and sim_version = 2900$$,
  'P0001', 'unsupported_version', 'starsza wersja zapisana przy zatwierdzeniu planu: unsupported_version');
select throws_ok(
  $$update public.attacks set sim_version = null
    where attacker_id = '00000000-0000-0000-0000-0000000a6241' and sim_version = 2900$$,
  'P0001', 'unsupported_version', 'zatwierdzenie planu ze Strzelcem konnym bez wersji symulacji: unsupported_version');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000a6241', 0, 1, 1, 'abandoned', '[[52, 1]]', null)$$,
  'start ataku (bez wersji) przechodzi');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000a6242', 0, 1, 1, 'abandoned', '[[37, 1], [0, 5]]', 2800)$$,
  'armia bez Strzelca konnego ze starszą wersją przechodzi');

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

-- Zamek epoki IV: Dwór IV.5, Stajnia IV.1, badania do A53, oddziały `p_squads` i zapas 44 towarów z {towar: ilość}.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid',
      '{"buildings": [[1, 5, 20, 30, 30, 2, 2], [2, 17, 16, 10, 10, 2, 2]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "G22", "G23", "A48", "A8", "A53", "G30", "G31", "G32", "G12", "G33"]}'::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts',
      to_jsonb(array(select coalesce((p_goods ->> g::text)::integer, 0) from generate_series(0, 43) g order by g))))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb) to authenticated;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (stan zaufany).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.castle('[]', p_goods) where player_id = '00000000-0000-0000-0000-0000000a6241';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a6241';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

-- konto sprzed 400 dni: zabudowa do Dworu IV i badania z czasu gry
update public.players set created_at = now() - interval '400 days' where id = '00000000-0000-0000-0000-0000000a6241';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a6242', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a6241", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a6241', 77, 8, pg_temp.castle('[]', '{}'))$$,
  'gracz zakłada zamek epoki IV ze Stajnią i A53');
reset role;
-- w zbrojowni po 2 siodła, konie i kusze, ale tylko 10 bełtów (na jednego Strzelca konnego)
select pg_temp.server_goods('{"18": 2, "21": 2, "28": 2, "29": 10}');
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 52, 2]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a6241'$$, 'PT422', 'unit_no_goods',
  '2 Strzelców konnych z 10 bełtami odrzuconych');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 52, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a6241'$$,
  '1 Strzelec konny z kompletem towarów w zbrojowni przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000a6241'),
  '[[1, 52, 1]]'::jsonb, 'oddział zapisany');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 52, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a6242' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.attacks_check_mounted_crossbowman()$$, '42501', null,
  'gracz nie wywoła funkcji wyzwalacza');
reset role;

select * from finish();
rollback;
