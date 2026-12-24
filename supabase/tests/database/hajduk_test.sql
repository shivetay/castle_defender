-- Testy Hajduka (#961, ADR 0131, migracja `*_hajduk.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer zna 40 rodzajów jednostek; Hajduk (39) to lekka piechota (klasa 0) epoki V z Kwater (18) po A56
-- Hajducy. Koszt 19 żywności, miecz (24), hakownica (30), 5 kul (34) i proch (35), udźwig 5, utrzymanie 1, szkolenie 35 s,
-- siła obrony 17 (w garnizonie 19). Bez towarów zapis odpada (`unit_no_goods`), zamek epoki IV dostaje `unit_age`, a bez
-- A56 `unit_locked`. Te same liczby liczy `tests/test_hajduk.gd`. Właściciel zapisuje swój zamek, obcy gracz cudzego nie
-- zmieni, a gracz nie woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(26);

-- Epoka V jest zamknięta dla graczy (`private.open_ages`, #1084, ADR 0182), a ten test sprawdza jej treść: otwiera ją
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 5';

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (Hajduk 39, od #962 Gwardzista 40, od #963 Muszkieter 41, od #964 Strzelec wyborowy 42, od #470 Cyrulik 43, od #1087 piechota epoki VI 44–46, od #624 Strzelec konny 52, od #1254 Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(private.unit_carry(39), 5, 'Hajduk: udźwig 5 jak lekka piechota');
select is(private.unit_upkeep(39), 2, 'Hajduk: utrzymanie 2 żywności na godzinę');
select is(private.unit_class(39), 0, 'Hajduk to klasa lekka');
select is(private.unit_res_cost(39), '{0, 0, 19, 0}'::bigint[], 'Hajduk: 19 żywności');
select is(private.unit_goods_cost(39), '{"24": 1, "30": 1, "34": 5, "35": 1}'::jsonb,
  'Hajduk: miecz, hakownica, 5 kul i proch');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_goods_cost(19), '{"8": 1, "24": 1}'::jsonb, 'Puklerznik bez zmian');
select is(private.unit_goods_cost_at(39, 4), '{"24": 1, "30": 1, "34": 5, "35": 1}'::jsonb,
  'Hajduk w epoce V: koszt z tabeli (bez AGE_GOODS_COST)');
select is(private.unit_rules() -> 39, '[4, "A56", 18]'::jsonb, 'Hajduk: epoka V, A56, Kwatery');
select is(private.unit_rules() -> 38, '[0, "", 21]'::jsonb, 'Harcownik dalej z Donżonu');
select is(private.train_ms(39, 1), 35000::bigint, 'Hajduk: 35 s na poziomie 1');
select is(private.train_ms(39, 25), 35000::bigint * 100 / 1790, 'Hajduk na poziomie 25: tempo epoki V');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 39, 10]]}}', null), 170,
  'Hajduk w obronie: 17 na jednostkę');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 39, 10]]}}', '{"orders": [[1, 6, 0, 0]]}'), 190,
  'Hajduk w garnizonie: 19 na jednostkę');

-- ---- reguły armii w zapisie ----
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), jsonb_build_array(2, 18, least(p_manor, 21), 10, 10, 2, 2))),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(21, '["O1", "G1", "A7", "G6", "A12", "O14", "G23", "A48", "A55", "G4", "G30", "G31", "G32", "G12", "G33"]', '[[1, 39, 1]]')),
  'unit_locked', 'Hajduk bez A56 odrzucony');
select is(private.castle_army_problem(pg_temp.army(21, '["O1", "G1", "A7", "G6", "A12", "O14", "G23", "A48", "A55", "A56", "G4", "G30", "G31", "G32", "G12", "G33"]', '[[1, 39, 1]]')),
  null::text, 'Hajduk z A56 w epoce V przechodzi');
select is(private.castle_army_problem(pg_temp.army(20, '["O1", "G1", "A56"]', '[[1, 39, 1]]')),
  'unit_age', 'Hajduk w epoce IV odrzucony');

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

-- Zamek epoki V: Dwór V.5, Kwatery V.1, badania do A56, oddziały `p_squads` i zapas 38 towarów z {towar: ilość}.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid',
      '{"buildings": [[1, 5, 25, 30, 30, 2, 2], [2, 18, 21, 10, 10, 2, 2]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "O11", "O13", "O14", "G22", "G23", "A48", "A55", "A56", "G30", "G31", "G32", "G12", "G33"]}'::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts',
      to_jsonb(array(select coalesce((p_goods ->> g::text)::integer, 0) from generate_series(0, 37) g order by g))))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb) to authenticated;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (stan zaufany).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.castle('[]', p_goods) where player_id = '00000000-0000-0000-0000-0000000a9611';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a9611';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a9611'),
  ('00000000-0000-0000-0000-0000000a9612');
-- konto sprzed 400 dni: zabudowa do Dworu V i badania z czasu gry
update public.players set created_at = now() - interval '400 days' where id = '00000000-0000-0000-0000-0000000a9611';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a9612', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a9611", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a9611', 77, 8, pg_temp.castle('[]', '{}'))$$,
  'gracz zakłada zamek epoki V z Kwaterami i A56');
reset role;
-- w zbrojowni po 2 hakownice, 10 kul i 2 prochy, ale 1 miecz (Kuźni nie ma, więc miecza nie przybędzie)
select pg_temp.server_goods('{"24": 1, "30": 2, "34": 10, "35": 2}');
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 39, 2]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a9611'$$, 'PT422', 'unit_no_goods',
  '2 Hajduków z 1 mieczem odrzuconych');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 39, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a9611'$$,
  '1 Hajduk z kompletem towarów w zbrojowni przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000a9611'),
  '[[1, 39, 1]]'::jsonb, 'oddział zapisany');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 39, 1]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a9612' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.unit_goods_cost(39)$$, '42501', null, 'gracz nie wywoła unit_goods_cost');
select throws_ok($$select private.defense_strength('{}', null)$$, '42501', null, 'gracz nie wywoła defense_strength');
reset role;

select * from finish();
rollback;
