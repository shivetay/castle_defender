-- Testy Draba (#623, ADR 0075, migracja `*_mercenary.sql`), uruchamiane przez `supabase test db` (pgTAP). Kryteria: serwer
-- zna 33 rodzaje jednostek (od #625 Ogniomistrz 32); Drab (31) to lekka jednostka epoki IV z A52 i Koszar (18), zużywa topór żelazny (31).
-- Bez topora zapis odpada (`unit_no_goods`), zamek epoki III dostaje `unit_age`, a bez A52 `unit_locked`. Te same liczby
-- liczy `tests/test_mercenary.gd`. Właściciel zapisuje swój zamek, obcy gracz cudzego nie zmieni, a gracz nie woła
-- funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(25);

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (Drab 31, od #625 Ogniomistrz 32, od #626 działa 33–35, od #627 Wóz bojowy 36, od #469 Rycerz konny 37, od #817 Harcownik 38, od #961 Hajduk 39, od #962 Gwardzista 40, od #963 Muszkieter 41, od #964 Strzelec wyborowy 42, od #470 Cyrulik 43, od #1087 piechota epoki VI 44–46, od #624 Strzelec konny 52, od #1254 Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(private.unit_carry(31), 5, 'Drab: udźwig 5');
select is(private.unit_upkeep(31), 2, 'Drab: utrzymanie 2/h (ADR 0145)');
select is(private.unit_class(31), 0, 'Drab: klasa lekka');
select is(private.unit_res_cost(31), '{0, 0, 13, 0}'::bigint[], 'Drab: 13 żywności (skala armii, #862)');
select is(private.unit_goods_cost(31), '{"31": 1}'::jsonb, 'Drab: topór żelazny');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_rules() -> 31, '[3, "A52", 18]'::jsonb, 'Drab: epoka IV, A52, Koszary');
select is(private.train_ms(31, 1), 25000::bigint, 'Drab: 25 s na poziomie 1');
select is(private.train_ms(31, 20), 2083::bigint, 'Drab: 25 s / 12 na poziomie 20');
select is(private.unit_goods_cost(0), '{"13": 1}'::jsonb, 'Wojownik z toporem bez zmian (kamienny topór)');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 31, 10]]}}', null), 140,
  'siła obrony: 10 Drabów (14)');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 31, 10]]}}', '{"orders": [[1, 6, 0, 0, []]]}'), 150,
  'Drabi w garnizonie: 15 na jednostkę');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 36, 10]]}}', null), 0,
  'rodzaj 36 nie liczy się do siły');

-- ---- reguły armii w zapisie ----
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), '[2, 18, 1, 10, 10, 3, 3]'::jsonb)),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(16, '["O1", "G1", "A7", "G6", "A12", "G4", "G22", "G23", "A48", "G30", "G31", "G32"]', '[[1, 31, 5]]')),
  'unit_locked', 'Drab bez A52 odrzucony');
select is(private.castle_army_problem(pg_temp.army(16, '["O1", "G1", "A7", "G6", "A12", "G4", "G22", "G23", "A48", "A52", "G30", "G31", "G32"]', '[[1, 31, 5]]')),
  null::text, 'Drab z A52 w epoce IV przechodzi');
select is(private.castle_army_problem(pg_temp.army(15, '["O1", "G1", "G4", "G22", "G23", "A48", "A52"]', '[[1, 31, 5]]')),
  'unit_age', 'Drab w epoce III odrzucony');

-- ---- bilans towarów (ADR 0035) ----
select is((select b.need_units from private.goods_balance('{}', '{"recruitment": {"squads": [[1, 31, 7]]}}', '[]', 0) b
    where b.good = 31), 7::bigint, '7 Drabów: 7 toporów żelaznych');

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

-- Zamek epoki IV: Dwór IV.1, Koszary 1, badania do A52, oddziały `p_squads` i zapas 35 towarów z {towar: ilość}.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid',
      '{"buildings": [[1, 5, 16, 30, 30, 2, 2], [2, 18, 1, 10, 10, 3, 3]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A38", "A45", "A40", "A41", "A44", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "A52", "G30", "G31", "G32"]}'::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts',
      to_jsonb(array(select coalesce((p_goods ->> g::text)::integer, 0) from generate_series(0, 34) g order by g))))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb) to authenticated;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (stan zaufany).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.castle('[]', p_goods) where player_id = '00000000-0000-0000-0000-0000000a6231';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a6231';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a6231'),
  ('00000000-0000-0000-0000-0000000a6232');
-- konto sprzed 60 dni: zabudowa do Dworu IV.1 i badania z czasu gry
update public.players set created_at = now() - interval '60 days' where id = '00000000-0000-0000-0000-0000000a6231';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a6232', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a6231", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a6231', 77, 8, pg_temp.castle('[]', '{}'))$$,
  'gracz zakłada zamek epoki IV z Koszarami i A52');
reset role;
-- w zbrojowni 3 topory żelazne
select pg_temp.server_goods('{"31": 3}');
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 31, 4]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a6231'$$, 'PT422', 'unit_no_goods',
  '4 Drabów z 3 toporów odrzuconych');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 31, 3]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a6231'$$,
  '3 Drabów z toporów w zbrojowni przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000a6231'),
  '[[1, 31, 3]]'::jsonb, 'oddział zapisany');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 31, 2]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a6232' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.unit_goods_cost(31)$$, '42501', null, 'gracz nie wywoła unit_goods_cost');
reset role;

select * from finish();
rollback;
