-- Testy inżynierii epok I–II (#105 PR (a), ADR 0046, migracja `*_siege_engineering.sql`), uruchamiane przez
-- `supabase test db` (pgTAP). Kryteria: serwer zna 23 rodzaje jednostek; Cieśla (20) to epoka I bez technologii,
-- Drabiniarz (21) epoka II i A5, Kot (22) epoka II i A6, wszyscy z Koszar (18); Kot zużywa 2 mokre skóry (9) i nie
-- ma siły obrony; Taran je 5 Ży/h. Te same liczby liczy `tests/test_siege_engineering.gd`. Właściciel zapisuje swój
-- zamek z Cieślą, obcy gracz cudzego nie zmieni, a gracz nie woła funkcji serwera. Testy biegną też na projekcie
-- w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(35);

-- ---- tabele jednostek ----
select is(private.unit_count(), 65, '65 rodzajów jednostek (od #622 Pikinier 29 i Hakownik 30, od #623 Drab 31, od #625 Ogniomistrz 32, od #626 działa 33–35, od #627 Wóz bojowy 36, od #469 Rycerz konny 37, od #817 Harcownik 38, od #961 Hajduk 39, od #962 Gwardzista 40, od #963 Muszkieter 41, od #964 Strzelec wyborowy 42, od #470 Cyrulik 43, od #1087 piechota epoki VI 44–46, od #624 Strzelec konny 52, od #1254 Husarz 53, od #965 Rajtar 54, od #1255 Dragon 55, od #1260 Moździerz 56 i Kartauna 57, od #1261 Saper 58, od #1262 Petardier 59, od #1088 Ułan 60 i Kirasjer 61, od #1091 Dobosz 62, od #1090 Minier 63 i Pontonier 64)');
select is(array[private.unit_carry(20), private.unit_carry(21), private.unit_carry(22)], array[5, 5, 0],
  'udźwig: ludzie 5, Kot 0');
select is(array[private.unit_upkeep(20), private.unit_upkeep(21), private.unit_upkeep(22)], array[2, 2, 8],
  'utrzymanie: Cieśla i Drabiniarz 2, Kot 8 (ADR 0145)');
select is(private.unit_upkeep(11), 10, 'Taran je 10 Ży/h (było 0, ×2 z ADR 0145)');
select is(array[private.unit_class(20), private.unit_class(21), private.unit_class(22)], array[-1, -1, -1],
  'inżynieria poza klasami bojowymi');
select is(private.unit_res_cost(20), '{0, 0, 10, 0}'::bigint[], 'Cieśla: 10 żywności');
select is(private.unit_res_cost(21), '{15, 0, 10, 0}'::bigint[], 'Drabiniarz: 15 drewna i 10 żywności');
select is(private.unit_res_cost(22), '{50, 0, 0, 0}'::bigint[], 'Kot: 50 drewna');
select is(private.unit_goods_cost(20), '{}'::jsonb, 'Cieśla bez towarów');
select is(private.unit_goods_cost(21), '{}'::jsonb, 'Drabiniarz bez towarów');
select is(private.unit_goods_cost(22), '{"9": 2}'::jsonb, 'Kot: 2 mokre skóry');
select is(private.unit_goods_cost(private.unit_count()), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.unit_rules() -> 20, '[0, "", 18]'::jsonb, 'Cieśla: epoka I, bez badań, Koszary');
select is(private.unit_rules() -> 21, '[1, "A5", 18]'::jsonb, 'Drabiniarz: epoka II, A5, Koszary');
select is(private.unit_rules() -> 22, '[1, "A6", 46]'::jsonb, 'Kot: epoka II, A6, Warsztat oblężniczy (#662)');
select is(array[private.train_ms(20, 1), private.train_ms(21, 1), private.train_ms(22, 1)],
  array[20000, 25000, 75000]::bigint[], 'czasy szkolenia na poziomie 1');
select is(private.unit_carry(18), 5, 'Kusznik bez zmian');

-- ---- siła obrony ----
select is(private.defense_strength('{"recruitment": {"squads": [[1, 20, 10], [2, 21, 10]]}}', null), 130,
  'siła obrony: 10 Cieśli (6) i 10 Drabiniarzy (7)');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 20, 10], [2, 21, 10]]}}',
    '{"orders": [[1, 6, 0, 0, []], [2, 6, 0, 0, []]]}'), 140, 'w garnizonie: Cieśla 6, Drabiniarz 8');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 22, 10]]}}',
    '{"orders": [[1, 6, 0, 0, []]]}'), 0, 'Kot nie walczy: siła 0, także w garnizonie');
select is(private.defense_strength('{"recruitment": {"squads": [[1, 36, 10]]}}', null), 0,
  'rodzaj 36 nie liczy się do siły');

-- ---- reguły armii w zapisie ----
-- Dwór na poziomie `p_manor` (1 = epoka I, 6 = epoka II z kluczowymi O1, G1 i A7) i Koszary 1.
create function pg_temp.army(p_manor integer, p_done jsonb, p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings',
      jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2), '[2, 18, 1, 10, 10, 3, 3]'::jsonb)),
    'research', jsonb_build_object('done', p_done), 'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
select is(private.castle_army_problem(pg_temp.army(1, '[]', '[[1, 20, 5]]')), null::text,
  'Cieśla w epoce I bez badań przechodzi');
select is(private.castle_army_problem(pg_temp.army(6, '["O1", "G1", "A7", "A4"]', '[[1, 21, 5]]')), 'unit_locked',
  'Drabiniarz bez A5 odrzucony');
select is(private.castle_army_problem(pg_temp.army(6, '["O1", "G1", "A7", "A1", "A4", "A5"]', '[[1, 21, 5]]')), null::text,
  'Drabiniarz z A5 w epoce II przechodzi');
select is(private.castle_army_problem(pg_temp.army(1, '["A1", "A4", "A5"]', '[[1, 21, 5]]')), 'unit_age',
  'Drabiniarz w epoce I odrzucony');
select is(private.castle_army_problem(pg_temp.army(6, '["O1", "G1", "A7", "A1"]', '[[1, 22, 5]]')), 'unit_locked',
  'Kot bez A6 odrzucony');
select is(private.castle_army_problem(pg_temp.army(6, '["O1", "G1", "A7", "A1", "A6"]', '[[1, 22, 5]]')), null::text,
  'Kot z A6 w epoce II przechodzi');

-- ---- bilans towarów (ADR 0035) ----
select is((select b.need_units from private.goods_balance('{}', '{"recruitment": {"squads": [[1, 22, 5]]}}', '[]', 0) b
    where b.good = 9), 10::bigint, '5 Kotów: 10 mokrych skór');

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

-- Zamek epoki I: Dwór 1, Koszary 1, oddziały `p_squads`.
create function pg_temp.castle(p_squads jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 1, 30, 30, 2, 2], [2, 18, 1, 10, 10, 3, 3]]}'::jsonb,
    'research', '{"done": []}'::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads', p_squads, 'orders', '[]'::jsonb))
$$;
grant execute on function pg_temp.castle(jsonb) to authenticated;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a1051';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a1051'),
  ('00000000-0000-0000-0000-0000000a1052');
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a1052', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a1051", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a1051', 77, 8, pg_temp.castle('[]'))$$,
  'gracz zakłada zamek epoki I z Koszarami');
reset role;
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle('[[1, 20, 3]]')
  where player_id = '00000000-0000-0000-0000-0000000a1051'$$, '3 Cieśli w epoce I przechodzi');
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000000a1051'),
  '[[1, 20, 3]]'::jsonb, 'oddziały zapisane');
select throws_ok($$update public.castles set data = pg_temp.castle('[[1, 20, 3], [2, 22, 1]]')
  where player_id = '00000000-0000-0000-0000-0000000a1051'$$, 'PT422', null,
  'Kot w epoce I bez A6 odrzucony');
select is_empty($$update public.castles set data = pg_temp.castle('[[1, 20, 3]]')
  where player_id = '00000000-0000-0000-0000-0000000a1052' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.unit_rules()$$, '42501', null, 'gracz nie wywoła unit_rules');
select throws_ok($$select private.unit_upkeep(11)$$, '42501', null, 'gracz nie wywoła unit_upkeep');
reset role;

select * from finish();
rollback;
