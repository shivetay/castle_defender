-- Testy panelu admina Daru władcy (#911, ADR 0119, migracja `*_login_reward_admin.sql`), pgTAP.
-- Kryteria: admin czyta ustawienia z wagami, zmienia pola dnia i mnożnik epoki, czyta log (kto, kiedy, przed/po);
-- wartości spoza twardych granic odrzuca baza (23514) także przy zapisie admina; dzień 1 to jedna paczka surowców
-- i złota; gracz i anon nie czytają ani nie zmieniają ustawień i logu (RPC 42501, tabela 0 wierszy albo 42501);
-- następne zakręcenie po zmianie używa nowej wartości, a wylosowana nagroda się nie zmienia.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(43);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000911a1'),  -- gracz A
  ('00000000-0000-0000-0000-0000000911f1');  -- admin

create function pg_temp.as_a() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000911a1", "role": "authenticated"}', true)
$$;
create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000911f1", "role": "authenticated",
    "app_metadata": {"role": "admin"}}', true)
$$;
create function pg_temp.as_server() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;
-- Pola dnia 2 z jednym polem `p_field` powtórzonym `p_n` razy.
create function pg_temp.wheel(p_field jsonb, p_n integer) returns jsonb language sql as $$
  select jsonb_agg(p_field) from generate_series(1, p_n)
$$;
-- Rzuca kod błędu i szczegół (`detail`) wywołania `p_sql`; null, gdy przeszło.
create function pg_temp.fails(p_sql text) returns text language plpgsql as $$
declare
  v_state text;
  v_detail text;
begin
  execute p_sql;
  return null;
exception when others then
  get stacked diagnostics v_state = returned_sqlstate, v_detail = pg_exception_detail;
  return v_state || ' ' || coalesce(v_detail, '');
end;
$$;
-- Bezpośredni zapis ustawień startowych do tabeli; zwraca liczbę zmienionych wierszy.
create function pg_temp.update_settings() returns integer language plpgsql as $$
declare
  n integer;
begin
  update public.login_reward_settings set config = (select config from cfg0);
  get diagnostics n = row_count;
  return n;
end;
$$;
grant execute on function pg_temp.wheel(jsonb, integer), pg_temp.fails(text), pg_temp.update_settings() to authenticated;

create temp table cfg0 as select config from public.login_reward_settings;
grant select on cfg0 to authenticated;

-- ---- admin: odczyt ----
set local role authenticated;
select pg_temp.as_admin();
select is((select config from public.admin_login_reward_settings()), (select config from cfg0),
  'admin czyta ustawienia z wagami');
select is((select count(*)::integer from public.admin_login_reward_audit()), 0, 'pusty log na start');

-- ---- admin: zapis dnia i log ----
select ok(public.admin_login_reward_set_day(2, pg_temp.wheel('{"weight": 50, "gold": 7}', 2)) is not null,
  'admin zmienia koło dnia 2');
select is((select config -> 'days' -> 1 from public.admin_login_reward_settings()), pg_temp.wheel('{"weight": 50, "gold": 7}', 2),
  'nowe pola dnia 2 w ustawieniach');
select is((select config -> 'days' -> 2 from public.admin_login_reward_settings()), (select config -> 'days' -> 2 from cfg0),
  'inne dni bez zmian');
select is((select row(actor, day, before, after)::text from public.admin_login_reward_audit()),
  row('00000000-0000-0000-0000-0000000911f1'::uuid, 2::smallint, (select config -> 'days' -> 1 from cfg0),
    pg_temp.wheel('{"weight": 50, "gold": 7}', 2))::text,
  'log: admin, dzień 2, przed i po');
select ok((select at between now() - interval '1 minute' and now() + interval '1 minute' from public.admin_login_reward_audit()),
  'log: kiedy');
select lives_ok($$select public.admin_login_reward_set_day(1, '[{"weight": 1, "wood": 300, "stone": 300, "food": 100, "gold": 15}]')$$,
  'admin zmienia paczkę dnia 1');
select lives_ok($$select public.admin_login_reward_set_day(3, pg_temp.wheel('{"weight": 1, "production": [1, 2]}', 1))$$,
  'dzień z jednym losowaniem (bez koła)');
select lives_ok($$select public.admin_login_reward_set_day(7, pg_temp.wheel('{"weight": 100, "build": 50, "name": "Skarb"}', 8))$$,
  'koło z 8 polami i granicami (waga 100, przyspieszenie 50%)');
select lives_ok($$select public.admin_login_reward_set_age_multiplier(false)$$, 'admin wyłącza mnożnik epoki');
select is((select config -> 'age_multiplier' from public.admin_login_reward_settings()), 'false'::jsonb,
  'mnożnik epoki wyłączony');
select is((select row(day, before -> 'age_multiplier', after -> 'age_multiplier')::text
    from public.admin_login_reward_audit(1)), '(,true,false)', 'log: mnożnik poza dniami (dzień null)');
select is((select count(*)::integer from public.admin_login_reward_audit()), 5, 'każda zmiana w logu');
select is((select updated_by from public.login_reward_settings), '00000000-0000-0000-0000-0000000911f1'::uuid,
  'kto zmienił ostatni: admin z tokenu');

-- ---- granice ----
select is(pg_temp.fails($$select public.admin_login_reward_set_day(2, pg_temp.wheel('{"weight": 1, "gold": 101}', 2))$$),
  '23514 gold', 'złoto ponad 100 odrzucone');
select is(pg_temp.fails($$select public.admin_login_reward_set_day(2, pg_temp.wheel('{"weight": 1, "stone": 5001}', 2))$$),
  '23514 stone', 'surowiec ponad 5000 odrzucony');
select is(pg_temp.fails($$select public.admin_login_reward_set_day(2, pg_temp.wheel('{"weight": 1, "goods": {"5": 101}}', 2))$$),
  '23514 goods', 'towary ponad 100 odrzucone');
select is(pg_temp.fails($$select public.admin_login_reward_set_day(2, pg_temp.wheel('{"weight": 1, "weapons": [0, 101]}', 2))$$),
  '23514 weapons', 'zakres towaru ponad 100 odrzucony');
select is(pg_temp.fails($$select public.admin_login_reward_set_day(2, pg_temp.wheel('{"weight": 1, "build": 4}', 2))$$),
  '23514 build', 'przyspieszenie poniżej 5% odrzucone');
select is(pg_temp.fails($$select public.admin_login_reward_set_day(2, pg_temp.wheel('{"weight": 1, "build": 51}', 2))$$),
  '23514 build', 'przyspieszenie ponad 50% odrzucone');
select is(pg_temp.fails($$select public.admin_login_reward_set_day(2, pg_temp.wheel('{"weight": 0, "gold": 1}', 2))$$),
  '23514 weight', 'waga 0 odrzucona');
select is(pg_temp.fails($$select public.admin_login_reward_set_day(2, pg_temp.wheel('{"weight": 101, "gold": 1}', 2))$$),
  '23514 weight', 'waga ponad 100 odrzucona');
select is(pg_temp.fails($$select public.admin_login_reward_set_day(2, pg_temp.wheel('{"weight": 1, "gold": 1}', 9))$$),
  '23514 fields', 'koło z 9 polami odrzucone');
select is(pg_temp.fails($$select public.admin_login_reward_set_day(2, '[]')$$), '23514 fields', 'dzień bez pól odrzucony');
select is(pg_temp.fails($$select public.admin_login_reward_set_day(2, '{"weight": 1}')$$), '23514 fields',
  'pola nie-tablica odrzucone');
select is(pg_temp.fails($$select public.admin_login_reward_set_day(8, pg_temp.wheel('{"weight": 1, "gold": 1}', 2))$$),
  'P0001 ', 'dzień spoza 1..7 odrzucony');
select is(pg_temp.fails($$select public.admin_login_reward_set_day(1, '[{"weight": 1, "build": 10}]')$$), 'P0001 ',
  'dzień 1 bez przyspieszenia (tylko surowce i złoto)');
select is(pg_temp.fails($$select public.admin_login_reward_set_day(1, pg_temp.wheel('{"weight": 1, "gold": 1}', 2))$$),
  'P0001 ', 'dzień 1 bez koła');
select is((select config -> 'days' -> 1 from public.admin_login_reward_settings()), pg_temp.wheel('{"weight": 50, "gold": 7}', 2),
  'po odrzuceniach ustawienia bez zmian');
select is((select count(*)::integer from public.admin_login_reward_audit()), 5, 'odrzucone zmiany nie trafiają do logu');

-- ---- gracz i anon: ani odczyt, ani zapis ----
select pg_temp.as_a();
select throws_ok($$select * from public.admin_login_reward_settings()$$, '42501', null, 'gracz nie czyta ustawień przez RPC');
select throws_ok($$select public.admin_login_reward_set_day(2, pg_temp.wheel('{"weight": 1, "gold": 100}', 2))$$, '42501', null,
  'gracz nie zmienia dnia');
select throws_ok($$select public.admin_login_reward_set_age_multiplier(true)$$, '42501', null, 'gracz nie zmienia mnożnika');
select throws_ok($$select * from public.admin_login_reward_audit()$$, '42501', null, 'gracz nie czyta logu przez RPC');
select is_empty($$select * from public.login_reward_audit$$, 'gracz nie widzi logu ani id admina w tabeli');
select is(pg_temp.update_settings(), 0, 'gracz nie zmienia ustawień w tabeli (0 wierszy)');
reset role;
select is((select config -> 'days' -> 1 from public.login_reward_settings), pg_temp.wheel('{"weight": 50, "gold": 7}', 2),
  'po próbach gracza ustawienia bez zmian');
set local role anon;
select throws_ok($$select * from public.admin_login_reward_settings()$$, '42501', null, 'anon nie czyta ustawień');
select throws_ok($$select count(*) from public.login_reward_audit$$, '42501', null, 'anon nie czyta logu');
reset role;

-- ---- następne zakręcenie używa nowej wartości ----
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000000911a1', 1, 12, jsonb_build_object(
  'profile', jsonb_build_object('castle_name', 'Gród'),
  'grid', jsonb_build_object('buildings', '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2], [3, 4, 1, 10, 10, 2, 2]]'::jsonb),
  'economy', jsonb_build_object('amounts', '[300, 100, 100, 0]'::jsonb),
  'research', jsonb_build_object('done', '[]'::jsonb)));
-- wczoraj odebrany dzień 1, dziś dzień 2 (koło 2 × 7 zł z panelu)
insert into public.login_reward_streaks (player_id, streak, last_day)
values ('00000000-0000-0000-0000-0000000911a1', 1, private.login_reward_today(now()) - 1);
select pg_temp.as_server();
set local role service_role;
select is((select reward from public.login_reward_claim('00000000-0000-0000-0000-0000000911a1')), '{0,0,0,7}'::integer[],
  'zakręcenie po zmianie: 7 zł z panelu');
reset role;
select pg_temp.as_admin();
set local role authenticated;
select lives_ok($$select public.admin_login_reward_set_day(2, pg_temp.wheel('{"weight": 50, "gold": 9}', 2))$$,
  'admin zmienia dzień 2 po odbiorze');
reset role;
select is((select reward from public.login_reward_claims where player_id = '00000000-0000-0000-0000-0000000911a1'),
  '{0,0,0,7}'::integer[], 'wylosowana nagroda się nie zmienia');

select * from finish();
rollback;
