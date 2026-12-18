-- Testy szkieletu epoki VI (#1084, ADR 0182), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer liczy poziomy 26–30 tymi samymi liczbami co gra (te same wartości liczą testy gry
-- `tests/test_age_six.gd`), przejście V → VI wymaga Dworu 26+, O19 i G15, poziom ponad 30 jest odrzucany, a Dwór nie wchodzi
-- do epoki ponad `private.open_ages`, także gdy gracz zmodyfikuje grę. Zamek, który już jest w takiej epoce, zapisuje się
-- dalej. Gracz nie woła funkcji serwera.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa: liczą tylko swoje konta.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(62);

-- ---- koszt i czas budowy ----
select is(private.build_cost(3, 25), '{59280, 19760, 19760, 0}'::bigint[], 'Wieża V.5 bez zmian: 49400 procent');
select is(private.build_cost(3, 26), '{71160, 23720, 23720, 0}'::bigint[], 'Wieża VI.1: 59300 procent');
select is(private.build_cost(3, 30), '{147600, 49200, 49200, 0}'::bigint[], 'Wieża VI.5: 123000 procent');
select is(private.build_cost(5, 30), '{368000, 303000, 303000, 0}'::bigint[], 'przebudowa Dworu na Cytadelę');
select is(private.build_cost(5, 26), '{0, 0, 0, 0}'::bigint[], 'Dwór ma jeden płatny poziom na epokę (ADR 0123)');
select is((private.build_cost(53, 16))[4], 967::bigint, 'Kopalnia VI.1: 967 zł');
select is((private.build_cost(53, 18))[4], 2917::bigint, 'Kopalnia VI.3: 2917 zł');
select is(private.build_time_ms(3, 26), 540000000::bigint, 'Wieża VI.1: 60 s × 9000');
select is(private.build_time_ms(3, 30), 900000000::bigint, 'Wieża VI.5: 60 s × 15000');
select is(private.build_time_ms(0, 26), 22725000::bigint, 'wał VI.1: ×4545 (4395 + połowa przyrostu ponad poziom 25)');
select is(private.build_time_ms(0, 30), 37725000::bigint, 'wał VI.5: ×7545');
select is(private.build_time_ms(5, 30), 504000000::bigint, 'przebudowa Dworu na VI: 140 h');
select is(private.build_time_ms(3, 31), 0::bigint, 'poziomu 31 nie ma');
select is(private.new_building_ms(3, 26), 1080000000::bigint, 'nowa Wieża od epoki VI: czas poziomu 26 × 200 procent');

-- ---- premie i limity ----
select is(private.castle_capacity('{"grid": {"buildings": [[1, 25, 30, 0, 0, 2, 2]]}}'), 185500, 'Magazyn VI.5: 1000 + 184500');
select is(private.mill_food_percent(30), 100, 'Młyn VI.5: +100');
select is(private.train_ms(0, 30), 800::bigint, 'Koszary VI.5: 2500 procent tempa');
select is(private.army_limit('{"grid": {"buildings": [[1, 5, 30, 0, 0, 4, 4]]}}'), 180, 'Dwór VI.5: 165 + 5 × 3');
select is(private.trap_limit('{"grid": {"buildings": [[1, 5, 30, 0, 0, 4, 4]]}}'), 60::bigint, 'pułapki: 2 na poziom Dworu');
select is(private.building_count_limit(4, 30, '{}'), 14::bigint, 'Chaty drwala: 14');
select is(private.building_count_limit(25, 30, '{}'), 10::bigint, 'Magazyny: 10');
select is(private.building_count_limit(9, 30, '{}'), 4::bigint, 'wytwórcy: 4 jak dotąd');
select is(private.defense_strength('{"grid": {"buildings": [[1, 0, 30, 0, 0, 1, 1]]}}', null), 186, 'siła wału VI.5');
select is(private.defense_strength('{"grid": {"buildings": [[1, 3, 30, 0, 0, 2, 2]]}}', null), 328, 'siła Wieży VI.5');
select is((private.production_max('{"grid": {"buildings": [[1, 4, 30, 0, 0, 2, 2]]}}', '{"grid": {"buildings": [[1, 4, 30, 0, 0, 2, 2]]}}'))[1],
  2396::bigint, 'drewno: 20 + Chata drwala VI.5 (2376)');

-- ---- badania i fale ----
select is(private.tech_tree() -> 'O16', '[4, ["O12", "O14"]]'::jsonb, 'O16 Rawelin w epoce V');
select is(private.tech_tree() -> 'O19', '[4, ["O16", "O17"]]'::jsonb, 'O19 System fortów zewnętrznych w epoce V');
select is(private.research_tech_cost('O19'), array[67390, 112320, 44925, 20]::bigint[], 'O19: warunek przejścia, 20 zł');
select is(private.research_tech_cost('O16'), array[39740, 66240, 26495, 0]::bigint[], 'O16 bez złota (ADR 0175)');
select is(private.research_cost(5, 0), '{102400, 76800, 51200, 0}'::bigint[], 'doktryna epoki VI');
select is(private.doctrine_max_level(5), 5, 'doktryny w epoce VI do poziomu 5');
select is(private.research_old_price() ? 'G15', false, 'G15 bez ulgi na starą cenę: epoka V jest zamknięta');
select is(private.open_ages(), 4, 'otwarte epoki I–IV (Ages.OPEN_COUNT)');
select is(private.pve_endless_wave(9999), '{3, 80}'::integer[], 'pułap fal w epoce IV, póki epoka V zamknięta');

-- ---- epoka zamku i przejście V → VI ----
-- p_codes i wszystkie ich wymagania z drzewka
-- czyta drzewko ze schematu `private`, więc działa z prawami właściciela
create function pg_temp.done(p_codes text[]) returns jsonb language sql security definer set search_path = '' as $$
  with recursive need(code) as (
    select unnest(p_codes)
    union
    select r.v from need n, jsonb_array_elements_text(private.tech_tree() -> n.code -> 1) r(v))
  select jsonb_agg(code order by code collate "C") from need
$$;
-- Dwór na poziomie p_manor z technologiami p_done, zleceniem przebudowy p_order i dodatkowymi budynkami
create function pg_temp.castle(p_manor integer, p_done jsonb, p_order integer default null, p_extra jsonb default '[]') returns jsonb
language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2)) || p_extra),
    'queue', jsonb_build_object('orders', case when p_order is null then '[]'::jsonb
      else jsonb_build_array(jsonb_build_object('building_id', 1, 'level', p_order)) end),
    'research', jsonb_build_object('done', p_done), 'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb)
$$;
create function pg_temp.all_done() returns jsonb language sql as $$select pg_temp.done('{O1, G1, A7, G30, G6, G31, A12, G32, O14, G33, O19, G15}')$$;
grant execute on function pg_temp.done(text[]), pg_temp.castle(integer, jsonb, integer, jsonb), pg_temp.all_done() to authenticated;

select is(private.castle_age(pg_temp.castle(25, pg_temp.all_done())), 4::smallint, 'Dwór V.5 z O19: jeszcze epoka V');
select is(private.castle_age(pg_temp.castle(30, pg_temp.all_done() - 'O19')), 4::smallint, 'Dwór 30 bez O19: epoka V');
select is(private.castle_age(pg_temp.castle(30, pg_temp.all_done())), 5::smallint, 'Dwór 30 i O19: epoka VI');
select is(private.castle_manor_level(pg_temp.castle(99, '[]')), 30::smallint, 'poziom Dworu przycięty do 30');
select is(private.castle_buildings_problem(pg_temp.castle(30, pg_temp.all_done() - 'O19')), 'age_locked', 'Dwór 30 bez O19 odrzucony');
select is(private.castle_buildings_problem(pg_temp.castle(30, pg_temp.all_done(), null, '[[2, 3, 30, 10, 10, 2, 2], [3, 21, 26, 20, 20, 2, 2]]')),
  null, 'Wieża VI.5 i donżon na poziomie 26');
select is(private.castle_buildings_problem(pg_temp.castle(30, pg_temp.all_done(), null, '[[3, 21, 27, 20, 20, 2, 2]]')),
  'bad_building', 'donżon tylko na pierwszym poziomie epoki');
select is(private.castle_buildings_problem(pg_temp.castle(31, pg_temp.all_done())), 'bad_building', 'poziom 31 spoza gry');
select is(private.castle_buildings_problem(pg_temp.castle(30, pg_temp.all_done(), null, (select jsonb_agg(jsonb_build_array(10 + i, 52, 21, i * 3, 1, 2, 2))
  from generate_series(1, 7) i))), 'bad_building', 'siódmy Bastion w epoce VI odrzucony');

-- ---- zamknięta epoka ----
select ok(private.locked_new_building(pg_temp.castle(20, pg_temp.all_done()), pg_temp.castle(25, pg_temp.all_done())),
  'zamknięta epoka V: Dwór V odrzucony mimo O14 i G33');
select ok(private.locked_new_building(pg_temp.castle(20, pg_temp.all_done()), pg_temp.castle(20, pg_temp.all_done(), 25)),
  'zamknięta epoka V: przebudowa w kolejce odrzucona');
select ok(not private.locked_new_building(pg_temp.castle(15, pg_temp.all_done()), pg_temp.castle(20, pg_temp.all_done())),
  'epoka IV dalej otwarta');
select ok(not private.locked_new_building(pg_temp.castle(25, pg_temp.all_done()), pg_temp.castle(25, pg_temp.all_done())),
  'zamek, który już jest w epoce V, zapisuje się dalej');
select ok(private.locked_new_building(pg_temp.castle(25, pg_temp.all_done()), pg_temp.castle(30, pg_temp.all_done())),
  'zamek w zamkniętej epoce V nie wejdzie do VI');

create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 5';
select ok(not private.locked_new_building(pg_temp.castle(20, pg_temp.all_done()), pg_temp.castle(25, pg_temp.all_done())),
  'po otwarciu epoki V Dwór V przechodzi');
select ok(private.locked_new_building(pg_temp.castle(25, pg_temp.all_done()), pg_temp.castle(25, pg_temp.all_done(), 30)),
  'otwarta V, zamknięta VI: Cytadela w kolejce odrzucona');
select ok(private.locked_new_building(pg_temp.castle(20, pg_temp.all_done()), pg_temp.castle(30, pg_temp.all_done())),
  'otwarta V, zamknięta VI: skok z IV do VI odrzucony');

create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 6';
select ok(not private.locked_new_building(pg_temp.castle(25, pg_temp.all_done()), pg_temp.castle(30, pg_temp.all_done())),
  'po otwarciu epoki VI Cytadela z G15 przechodzi');
select ok(private.locked_new_building(pg_temp.castle(25, pg_temp.all_done()), pg_temp.castle(30, pg_temp.all_done() - 'G15')),
  'Cytadela bez G15 odrzucona');

-- ---- zapis zamku przez gracza ----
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
create trigger castles_economy_free before insert on public.castles for each row execute function pg_temp.economy_free();
create trigger castles_economy_free_after after insert or update of data on public.castles for each row execute function pg_temp.economy_free();

insert into auth.users (id) values ('00000000-0000-0000-0000-000000108401');
-- konto sprzed 400 dni: zabudowa i badania z czasu gry
update public.players set created_at = now() - interval '400 days' where id = '00000000-0000-0000-0000-000000108401';

create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 4';
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000000108401", "role": "authenticated"}', true);
select throws_ok($$insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-000000108401', 84, 12, pg_temp.castle(20, pg_temp.done('{O1, G1, A7, G30, G6, G31, A12, G32, O14, G33}'), 25))$$,
  'PT422', 'building_locked', 'zmodyfikowana gra nie zapisze przebudowy Dworu na zamkniętą epokę V');
reset role;
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 6';
set local role authenticated;
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-000000108401', 84, 12, pg_temp.castle(25, pg_temp.all_done(), 30))$$,
  'po otwarciu epok gracz zapisuje przebudowę Dworu na Cytadelę');
select lives_ok($$update public.castles set data = pg_temp.castle(30, pg_temp.all_done())
  where player_id = '00000000-0000-0000-0000-000000108401'$$, 'gracz zapisuje zamek po przebudowie Dworu na VI');
select is((select age from public.players where id = '00000000-0000-0000-0000-000000108401'), 5::smallint, 'zapis zamku podnosi epokę do VI');
select is((select count(*)::integer from public.progress_marks where player_id = '00000000-0000-0000-0000-000000108401' and kind = 'manor' and value = 30),
  1, 'znacznik Dworu 30 zapisany');
select throws_ok($$select private.open_ages()$$, '42501', null, 'gracz nie wywoła open_ages');
reset role;

-- zwiad i Fałszywe stanowisko (#448) w epoce VI
select is(private.scout_intel('{"grid": {"buildings": [[7, 3, 27, 0, 0, 2, 2], [8, 56, 11, 3, 0, 2, 2]]}}', '{}', array[0, 0, 8, 8]) -> 'buildings',
  '[[0, 0, 2, 2, 3, 27], [3, 0, 2, 2, 3, 27]]'::jsonb, 'raport podaje poziom 27 i pokazuje makietę jako basztę na tym samym poziomie');
select is(private.building_count_limit(56, 26, '{}'), 2::bigint, 'w epoce VI dalej najwyżej 2 Fałszywe stanowiska');

-- Kopalnia złota do poziomu 18 (3 poziomy na epokę)
select lives_ok($$insert into public.castle_tax (player_id, since, age, mine_since, mine_level)
  values ('00000000-0000-0000-0000-000000108401', now(), 5, now(), 18)
  on conflict (player_id) do update set mine_level = 18$$, 'Kopalnia złota VI.3 (poziom 18) mieści się w `castle_tax`');

select * from finish();
rollback;
