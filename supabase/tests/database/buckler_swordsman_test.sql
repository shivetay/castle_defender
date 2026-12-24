-- Testy Puklerznika (#468, ADR 0044, migracja `*_buckler_swordsman.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer zna 20 rodzajów jednostek; Puklerznik (19) wymaga A50, epoki III i Koszar (18), zużywa miecz (24)
-- i drewnianą tarczę (8), więc bez towarów zapis odpada (`unit_no_goods`). Te same liczby liczy
-- `tests/test_buckler_swordsman.gd`. Właściciel zapisuje swój zamek, obcy gracz cudzego nie zmieni, a gracz nie woła
-- funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(26);

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (od #622 Pikinier 29 i Hakownik 30, od #623 Drab 31, od #625 Ogniomistrz 32, od #626 działa 33–35, od #627 Wóz bojowy 36, od #469 Rycerz konny 37, od #817 Harcownik 38, od #961 Hajduk 39, od #962 Gwardzista 40, od #963 Muszkieter 41, od #964 Strzelec wyborowy 42, od #470 Cyrulik 43, od #1087 piechota epoki VI 44–46, od #624 Strzelec konny 52, od #1254 Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(private.unit_carry(19), 5, 'udźwig jak piechota');
select is(private.unit_upkeep(19), 2, 'utrzymanie 2/h (ADR 0145)');
select is(private.unit_class(19), 0, 'klasa lekka');
select is(private.unit_res_cost(19), '{0, 0, 19, 0}'::bigint[], 'Puklerznik: 19 żywności (skala armii, #862)');
select is(private.unit_goods_cost(19), '{"8": 1, "24": 1}'::jsonb, 'Puklerznik: tarcza i miecz');
select is(private.unit_goods_cost(18), '{"28": 1, "29": 15}'::jsonb, 'Kusznik: kusza i 15 bełtów (#862)');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_rules() -> 19, '[2, "A50", 18]'::jsonb, 'Puklerznik: epoka III, A50, Koszary');
select is(private.train_ms(19, 1), 30000::bigint, 'czas szkolenia na poziomie 1');
select is(private.tech_tree() -> 'A50', '[2, ["A48"]]'::jsonb, 'A50 bez zmian: epoka III, wymaga A48');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 19, 10]]}}', null), 120,
  'siła obrony: 10 Puklerzników (12)');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 19, 10]]}}',
    '{"orders": [[1, 6, 0, 0, []]]}'), 130, 'Puklerznicy w garnizonie: 13 na jednostkę');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 36, 10]]}}', null), 0,
  'rodzaj 36 nie liczy się do siły');

-- ---- reguły armii w zapisie ----
create function pg_temp.army(p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 11, 30, 30, 2, 2], [2, 18, 1, 10, 10, 3, 3]]}'::jsonb,
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army('["O1", "G1", "A7", "G6", "G4", "G30", "G31"]', '[[1, 19, 5]]')), 'unit_locked',
  'Puklerznik bez A50 odrzucony');
select is(private.castle_army_problem(pg_temp.army('["O1", "G1", "A7", "G6", "A50", "G4", "G30", "G31"]', '[[1, 19, 5]]')),
  null::text, 'Puklerznik z A50 w epoce III przechodzi');
select is(private.castle_army_problem(jsonb_set(pg_temp.army('["O1", "G1", "A7", "G6", "A50", "G4", "G30", "G31"]', '[[1, 19, 5]]'),
    '{grid,buildings,0,2}', '10')), 'unit_age', 'Puklerznik w epoce II odrzucony');

-- ---- bilans towarów (ADR 0035) ----
select is((select array_agg(b.need_units order by b.good) filter (where b.good in (8, 24))
    from private.goods_balance('{}', '{"recruitment": {"squads": [[1, 19, 5]]}}', '[]', 0) b),
  '{5, 5}'::bigint[], '5 Puklerzników: 5 tarcz i 5 mieczy');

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

-- Zamek epoki III: Dwór III.1, Koszary 1, badania do A50, oddziały `p_squads` i zapas 30 towarów z {towar: ilość}.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 11, 30, 30, 2, 2], [2, 18, 1, 10, 10, 3, 3]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "G22", "G23", "A48", "A50", "G30", "G31"]}'::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts',
      to_jsonb(array(select coalesce((p_goods ->> g::text)::integer, 0) from generate_series(0, 29) g order by g))))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb) to authenticated;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (stan zaufany).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.castle('[]', p_goods) where player_id = '00000000-0000-0000-0000-0000000a4681';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a4681';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a4681'),
  ('00000000-0000-0000-0000-0000000a4682');
-- konto sprzed 20 dni: zabudowa do Dworu III.1 i badania z czasu gry
update public.players set created_at = now() - interval '20 days' where id = '00000000-0000-0000-0000-0000000a4681';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a4682', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a4681", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a4681', 77, 8, pg_temp.castle('[]', '{}'))$$,
  'gracz zakłada zamek epoki III z Koszarami i A50');
reset role;
-- w zbrojowni 3 miecze i 2 tarcze
select pg_temp.server_goods('{"24": 3, "8": 2}');
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 19, 3]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a4681'$$, 'PT422', 'unit_no_goods',
  '3 Puklerzników z 2 tarcz odrzuconych');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 19, 2]]', '{"24": 1}')
  where player_id = '00000000-0000-0000-0000-0000000a4681'$$,
  '2 Puklerzników z 2 mieczy i 2 tarcz przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000a4681'),
  '[[1, 19, 2]]'::jsonb, 'oddziały zapisane');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 19, 2]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a4682' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.unit_goods_cost(19)$$, '42501', null, 'gracz nie wywoła unit_goods_cost');
select throws_ok($$select private.unit_count()$$, '42501', null, 'gracz nie wywoła unit_count');
reset role;

select * from finish();
rollback;
