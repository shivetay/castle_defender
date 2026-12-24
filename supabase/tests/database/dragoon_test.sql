-- Testy Dragona (#1255, ADR 0206, migracja `*_dragoon.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer zna 58 rodzajów jednostek. Dragon (55) to klasa szybka (3) epoki V ze Stajni (17) po A27, jak Rajtar.
-- Koszt 22 żywności, siodło (18), koń (21), 10 kul (34), 2 prochu (35) i muszkiet (40), udźwig 10, utrzymanie 4,
-- szkolenie 100 s, siła obrony 22 (w garnizonie 24). Bez towarów zapis odpada (`unit_no_goods`), zamek epoki IV dostaje
-- `unit_age`, a bez A27 `unit_locked`. Fale epoki V mają obok Rajtara jednego Dragona (16 wrogów w składzie). Atak z nim i wersją symulacji poniżej 2900 to `unsupported_version`. Te same
-- liczby liczy `tests/test_dragoon.gd`. Właściciel zapisuje swój zamek, obcy gracz cudzego nie zmieni, a gracz nie woła
-- funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(31);

-- Epoka V jest zamknięta dla graczy (`private.open_ages`, #1084, ADR 0182), a ten test sprawdza jej treść: otwiera ją
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 5';

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(private.unit_carry(55), 10, 'Dragon: udźwig 10');
select is(private.unit_upkeep(55), 4, 'Dragon: utrzymanie 4 żywności na godzinę');
select is(private.unit_class(55), 3, 'Dragon to klasa szybka');
select is(private.unit_res_cost(55), '{0, 0, 22, 0}'::bigint[], 'Dragon: 22 żywności');
select is(private.unit_goods_cost(55), '{"18": 1, "21": 1, "34": 10, "35": 2, "40": 1}'::jsonb,
  'Dragon: siodło, koń, 10 kul, 2 prochu i muszkiet');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_goods_cost(54), '{"18": 1, "21": 1, "34": 10, "35": 2, "47": 2}'::jsonb, 'Rajtar bez zmian');
select is(private.unit_rules() -> 55, '[4, "A27", 17]'::jsonb, 'Dragon: epoka V, A27, Stajnia');
select is(private.unit_rules() -> 54, '[4, "A27", 17]'::jsonb, 'Rajtar bez zmian');
select is(private.train_ms(55, 1), 100000::bigint, 'Dragon: 100 s na poziomie 1');

-- ---- fale po samouczku: w epoce V obok Rajtara Dragon (16 wrogów w składzie bazowym) ----
select is(private.pve_endless_wave(92), '{4, 16}'::integer[], 'pierwsza fala epoki V: 16 wrogów z Dragonem');
select is(private.pve_endless_wave(9999), '{4, 80}'::integer[], 'pułap fal w epoce V: 80 wrogów');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 55, 10]]}}', null), 220,
  'Dragon w obronie: 22 na jednostkę');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 55, 10]]}}', '{"orders": [[1, 6, 0, 0]]}'), 240,
  'Dragon w garnizonie: 24 na jednostkę');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 65, 10]]}}', null), 0, 'rodzaj spoza tablicy: 0');

-- ---- reguły armii w zapisie ----
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), jsonb_build_array(2, 17, least(p_manor, 21), 10, 10, 2, 2))),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(21, '["O1", "G1", "A2", "A43", "A7", "G6", "A1", "A6", "A9", "A12", "O14", "A13", "A15", "G4", "G30", "G31", "G32", "G12", "G33"]', '[[1, 55, 1]]')),
  'unit_locked', 'Dragon bez A27 odrzucony');
select is(private.castle_army_problem(pg_temp.army(21, '["O1", "G1", "A2", "A43", "A7", "G6", "A1", "A6", "A9", "A12", "O14", "A13", "A15", "A27", "G4", "G30", "G31", "G32", "G12", "G33"]', '[[1, 55, 1]]')),
  null::text, 'Dragon z A27 w epoce V przechodzi');
select is(private.castle_army_problem(pg_temp.army(20, '["O1", "G1", "A27"]', '[[1, 55, 1]]')),
  'unit_age', 'Dragon w epoce IV odrzucony');

-- ---- atak: wersja symulacji ----
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000c1255'),
  ('00000000-0000-0000-0000-0000000c1256');
select throws_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000c1255', 0, 1, 1, 'abandoned', '[[55, 1], [0, 5]]', 2800)$$,
  'P0001', 'unsupported_version', 'Dragon ze starszą wersją symulacji: unsupported_version');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000c1255', 0, 1, 1, 'abandoned', '[[55, 1], [0, 5]]', 2900)$$,
  'Dragon z wersją 2900 przechodzi');
select throws_ok(
  $$update public.attacks set sim_version = null
    where attacker_id = '00000000-0000-0000-0000-0000000c1255' and sim_version = 2900$$,
  'P0001', 'unsupported_version', 'zatwierdzenie planu z Dragonem bez wersji symulacji: unsupported_version');
select lives_ok(
  $$insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version)
    values ('00000000-0000-0000-0000-0000000c1256', 0, 1, 1, 'abandoned', '[[37, 1], [0, 5]]', 2800)$$,
  'armia bez Dragona ze starszą wersją przechodzi');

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

-- Zamek epoki V: Dwór V.5, Stajnia V.1, badania do A27, oddziały `p_squads` i zapas 48 towarów z {towar: ilość}.
-- Bez Puszkarza: muszkietów nie przybędzie, więc brak muszkietu to `unit_no_goods`.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid',
      '{"buildings": [[1, 5, 25, 30, 30, 2, 2], [2, 17, 21, 10, 10, 2, 2]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "G18", "G19", "A38", "A45", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "G22", "G23", "A48", "A49", "A8", "A23", "A24", "A13", "A15", "A27", "G30", "G31", "G32", "G12", "G33"]}'::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts',
      to_jsonb(array(select coalesce((p_goods ->> g::text)::integer, 0) from generate_series(0, 47) g order by g))))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb) to authenticated;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (stan zaufany).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.castle('[]', p_goods) where player_id = '00000000-0000-0000-0000-0000000c1255';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000c1255';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

-- konto sprzed 400 dni: zabudowa do Dworu V i badania z czasu gry
update public.players set created_at = now() - interval '400 days' where id = '00000000-0000-0000-0000-0000000c1255';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000c1256', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000c1255", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000c1255', 77, 8, pg_temp.castle('[]', '{}'))$$,
  'gracz zakłada zamek epoki V ze Stajnią i A27');
reset role;
-- w zbrojowni 2 siodła, 2 konie, 20 kul, 4 prochu, ale tylko 1 muszkiet (na jednego Dragona)
select pg_temp.server_goods('{"18": 2, "21": 2, "34": 20, "35": 4, "40": 1}');
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 55, 2]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000c1255'$$, 'PT422', 'unit_no_goods',
  '2 Dragonów z 1 muszkietem odrzuconych');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 55, 1]]', '{"18": 1, "21": 1, "34": 10, "35": 2}')
  where player_id = '00000000-0000-0000-0000-0000000c1255'$$,
  '1 Dragon z kompletem towarów w zbrojowni przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000c1255'),
  '[[1, 55, 1]]'::jsonb, 'oddział zapisany');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 55, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000c1256' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.pve_endless_wave(92)$$, '42501', null, 'gracz nie wywoła pve_endless_wave');
select throws_ok($$select private.attacks_check_dragoon()$$, '42501', null,
  'gracz nie wywoła funkcji wyzwalacza');
reset role;

select * from finish();
rollback;
