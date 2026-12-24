-- Testy Rycerza konnego (#469, ADR 0091, migracja `*_knight.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer zna 38 rodzajów jednostek; Rycerz konny (37) to konnica (klasa szybka) epoki III ze Stajni (17)
-- po A51 Rycerstwo. Koszt 25 żywności, kopia (12), siodło (18), koń (21), miecz (24) i zbroja płytowa (27), udźwig 10,
-- utrzymanie 2, szkolenie 75 s, siła obrony 39 (w garnizonie 43). Bez towarów zapis odpada (`unit_no_goods`), zamek
-- epoki II dostaje `unit_age`, a bez A51 `unit_locked`. Te same liczby liczy `tests/test_knight.gd`. Właściciel zapisuje
-- swój zamek, obcy gracz cudzego nie zmieni, a gracz nie woła funkcji serwera. Testy biegną też na projekcie w chmurze,
-- w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(25);

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (Rycerz konny 37, od #817 Harcownik 38, od #961 Hajduk 39, od #962 Gwardzista 40, od #963 Muszkieter 41, od #964 Strzelec wyborowy 42, od #470 Cyrulik 43, od #1087 piechota epoki VI 44–46, od #624 Strzelec konny 52, od #1254 Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(private.unit_carry(37), 10, 'Rycerz konny: udźwig 10 jak konnica');
select is(private.unit_upkeep(37), 4, 'Rycerz konny: utrzymanie 4 żywności na godzinę');
select is(private.unit_class(37), 3, 'Rycerz konny to klasa szybka');
select is(private.unit_res_cost(37), '{0, 0, 25, 0}'::bigint[], 'Rycerz konny: 25 żywności');
select is(private.unit_goods_cost(37), '{"12": 1, "18": 1, "21": 1, "24": 1, "27": 1}'::jsonb,
  'Rycerz konny: kopia, siodło, koń, miecz i zbroja płytowa');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_goods_cost(36), '{"19": 1, "21": 1, "23": 20}'::jsonb, 'Wóz bojowy bez zmian');
select is(private.unit_goods_cost_at(37, 3), '{"12": 1, "18": 1, "21": 1, "24": 1, "27": 1}'::jsonb,
  'Rycerz konny w epoce IV: ten sam koszt (#534)');
select is(private.unit_rules() -> 37, '[2, "A51", 17]'::jsonb, 'Rycerz konny: epoka III, A51, Stajnia');
select is(private.unit_rules() -> 11, '[1, "A6", 46]'::jsonb, 'Taran dalej z Warsztatu oblężniczego (#662)');
select is(private.train_ms(37, 1), 75000::bigint, 'Rycerz konny: 75 s na poziomie 1');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 37, 10]]}}', null), 390,
  'Rycerz konny w obronie: 39 na jednostkę');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 37, 10]]}}', '{"orders": [[1, 6, 0, 0]]}'), 430,
  'Rycerz konny w garnizonie: 43 na jednostkę');

-- ---- reguły armii w zapisie ----
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), '[2, 17, 11, 10, 10, 3, 2]'::jsonb)),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(11, '["O1", "G1", "A7", "A22", "G6", "A48", "A49", "G4", "G30", "G31"]', '[[1, 37, 1]]')),
  'unit_locked', 'Rycerz konny bez A51 odrzucony');
select is(private.castle_army_problem(pg_temp.army(11, '["O1", "G1", "A7", "A22", "G6", "A48", "A49", "A51", "G4", "G30", "G31"]', '[[1, 37, 1]]')),
  null::text, 'Rycerz konny z A51 w epoce III przechodzi');
select is(private.castle_army_problem(pg_temp.army(10, '["O1", "G1", "A51"]', '[[1, 37, 1]]')),
  'unit_age', 'Rycerz konny w epoce II odrzucony');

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

-- Zamek epoki III: Dwór III.1, Stajnia III.1, badania do A51, oddziały `p_squads` i zapas 37 towarów z {towar: ilość}.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid',
      '{"buildings": [[1, 5, 11, 30, 30, 2, 2], [2, 17, 11, 10, 10, 3, 2]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "A22", "G4", "G6", "A38", "A45", "A40", "A41", "A44", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "A49", "A51", "G24", "G30", "G31", "G32"]}'::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts',
      to_jsonb(array(select coalesce((p_goods ->> g::text)::integer, 0) from generate_series(0, 36) g order by g))))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb) to authenticated;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (stan zaufany).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.castle('[]', p_goods) where player_id = '00000000-0000-0000-0000-0000000a4691';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a4691';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a4691'),
  ('00000000-0000-0000-0000-0000000a4692');
-- konto sprzed 60 dni: zabudowa do Dworu III.1 i badania z czasu gry
update public.players set created_at = now() - interval '60 days' where id = '00000000-0000-0000-0000-0000000a4691';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a4692', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a4691", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a4691', 77, 8, pg_temp.castle('[]', '{}'))$$,
  'gracz zakłada zamek epoki III ze Stajnią i A51');
reset role;
-- w zbrojowni po 2 kopie, siodła i zbroje płytowe, 4 konie i 1 miecz (Kuźni nie ma, więc miecza nie przybędzie)
select pg_temp.server_goods('{"12": 2, "18": 2, "21": 4, "24": 1, "27": 2}');
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 37, 2]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a4691'$$, 'PT422', 'unit_no_goods',
  '2 Rycerzy z 1 mieczem odrzuconych');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 37, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a4691'$$,
  '1 Rycerz z kompletem towarów w zbrojowni przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000a4691'),
  '[[1, 37, 1]]'::jsonb, 'oddział zapisany');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 37, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a4692' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.unit_goods_cost(37)$$, '42501', null, 'gracz nie wywoła unit_goods_cost');
select throws_ok($$select private.defense_strength('{}', null)$$, '42501', null, 'gracz nie wywoła defense_strength');
reset role;

select * from finish();
rollback;
