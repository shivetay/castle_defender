-- Testy Kusznika (#467, ADR 0041, migracja `*_crossbowman.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer zna 19 rodzajów jednostek; Kusznik (18) wymaga A8, epoki III i Strzelnicy (20), zużywa kuszę (28)
-- i 10 bełtów (29), więc bez towarów zapis odpada (`unit_no_goods`). Łucznik po A47 dalej przechodzi (ewolucja
-- tylko w kliencie). Te same liczby liczy `tests/test_crossbowman.gd`. Właściciel zapisuje swój zamek, obcy gracz
-- cudzego nie zmieni, a gracz nie woła funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji,
-- która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(27);

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (od #622 Pikinier 29 i Hakownik 30, od #623 Drab 31, od #625 Ogniomistrz 32, od #626 działa 33–35, od #627 Wóz bojowy 36, od #469 Rycerz konny 37, od #817 Harcownik 38, od #961 Hajduk 39, od #962 Gwardzista 40, od #963 Muszkieter 41, od #964 Strzelec wyborowy 42, od #470 Cyrulik 43, od #1087 piechota epoki VI 44–46, od #624 Strzelec konny 52, od #1254 Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(private.unit_carry(18), 5, 'udźwig jak piechota');
select is(private.unit_upkeep(18), 6, 'utrzymanie 6/h (skala armii, #862, ×2 z ADR 0145)');
select is(private.unit_class(18), 2, 'klasa strzelecka');
select is(private.unit_res_cost(18), '{0, 0, 23, 0}'::bigint[], 'Kusznik: 23 żywności (#862)');
select is(private.unit_goods_cost(18), '{"28": 1, "29": 15}'::jsonb, 'Kusznik: kusza i 15 bełtów (#862)');
select is(private.unit_goods_cost(2), '{"15": 1, "17": 30}'::jsonb, 'Łucznik: łuk i 30 strzał (#862)');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_rules() -> 18, '[2, "A8", 20]'::jsonb, 'Kusznik: epoka III, A8, Strzelnica');
select is(private.train_ms(18, 1), 45000::bigint, 'czas szkolenia na poziomie 1');
select is(private.unit_carry(16), 5, 'Pawężnik bez zmian');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 18, 10]]}}', null), 120,
  'siła obrony: 10 Kuszników (12)');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 18, 10]]}}',
    '{"orders": [[1, 6, 0, 0, []]]}'), 130, 'Kusznicy w garnizonie: 13 na jednostkę');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 36, 10]]}}', null), 0,
  'rodzaj 36 nie liczy się do siły (19 to Puklerznik, 20–22 inżynieria)');

-- ---- reguły armii w zapisie ----
create function pg_temp.army(p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 11, 30, 30, 2, 2], [2, 20, 1, 10, 10, 3, 2]]}'::jsonb,
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army('["O1", "G1", "A7", "G6", "G4", "G30", "G31"]', '[[1, 18, 5]]')), 'unit_locked',
  'Kusznik bez A8 odrzucony');
select is(private.castle_army_problem(pg_temp.army('["O1", "G1", "A7", "G6", "A8", "G4", "G30", "G31"]', '[[1, 18, 5]]')),
  null::text, 'Kusznik z A8 w epoce III przechodzi');
select is(private.castle_army_problem(jsonb_set(pg_temp.army('["O1", "G1", "A7", "A8", "G4", "G30"]', '[[1, 18, 5]]'),
    '{grid,buildings,0,2}', '10')), 'unit_age', 'Kusznik w epoce II odrzucony');
select is(private.castle_army_problem(pg_temp.army('["O1", "G1", "A7", "G6", "A47", "G4", "G30", "G31"]', '[[1, 2, 5]]')),
  null::text, 'Łucznik po A47 dalej przechodzi (ewolucja tylko w kliencie)');

-- ---- bilans towarów (ADR 0035) ----
select is((select array_agg(b.need_units order by b.good) filter (where b.good in (28, 29))
    from private.goods_balance('{}', '{"recruitment": {"squads": [[1, 18, 5]]}}', '[]', 0) b),
  '{5, 75}'::bigint[], '5 Kuszników: 5 kusz i 75 bełtów');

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

-- Zamek epoki III: Dwór III.1, Strzelnica 1 (A44), badania do A8, oddziały `p_squads` i zapas 30 towarów z {towar: ilość}.
create function pg_temp.castle(p_squads jsonb, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 11, 30, 30, 2, 2], [2, 20, 1, 10, 10, 3, 2]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A40", "A41", "A44", "G22", "G23", "A48", "A8", "G30", "G31"]}'::jsonb,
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
  update public.castles set data = pg_temp.castle('[]', p_goods) where player_id = '00000000-0000-0000-0000-0000000a4671';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a4671';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a4671'),
  ('00000000-0000-0000-0000-0000000a4672');
-- konto sprzed 20 dni: zabudowa do Dworu III.1 i badania z czasu gry
update public.players set created_at = now() - interval '20 days' where id = '00000000-0000-0000-0000-0000000a4671';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a4672', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a4671", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a4671', 77, 8, pg_temp.castle('[]', '{}'))$$,
  'gracz zakłada zamek epoki III ze Strzelnicą i A8');
reset role;
-- w zbrojowni 3 kusze i 40 bełtów
select pg_temp.server_goods('{"28": 3, "29": 40}');
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 18, 3]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a4671'$$, 'PT422', 'unit_no_goods',
  '3 Kuszników z 40 bełtów odrzuconych');
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 18, 2]]', '{"28": 1, "29": 10}')
  where player_id = '00000000-0000-0000-0000-0000000a4671'$$,
  '2 Kuszników z 2 kusz i 30 bełtów przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000a4671'),
  '[[1, 18, 2]]'::jsonb, 'oddziały zapisane');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 18, 2]]', '{}')
  where player_id = '00000000-0000-0000-0000-0000000a4672' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.unit_goods_cost(18)$$, '42501', null, 'gracz nie wywoła unit_goods_cost');
select throws_ok($$select private.unit_count()$$, '42501', null, 'gracz nie wywoła unit_count');
reset role;

select * from finish();
rollback;
