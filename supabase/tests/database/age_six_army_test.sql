-- Testy wojska epoki VI (#794, ADR 0237, migracja `*_age_six_army.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: serwer zna U11 (wymaga U7), U12 (wymaga U9) i G17 (wymaga G14), wszystkie z epoki VI. U11 zwraca 50% rannych,
-- bez sumowania z U2 i Szpitalem. G17 skraca szkolenie do 70%, z Wojewodą do 56%. U12 z kopii zamku na serwerze dodaje
-- 1 oddział w każdej fali (9 zamiast 8), a bez niej 9 oddziałów to `bad_army`. Gracz nie woła funkcji serwera i nie zmieni
-- cudzego zamku. Te same liczby liczy `tests/test_age_six_army.gd`. Testy biegną też na projekcie w chmurze, w transakcji,
-- która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(44);

-- Epoki V i VI są zamknięte dla graczy (`private.open_ages`, #1084, ADR 0182), a ten test sprawdza ich treść: otwiera je
-- w swojej transakcji.
create or replace function private.open_ages() returns integer language sql immutable set search_path = '' as 'select 6';

-- ---- drzewko i koszt badań ----
select is(private.tech_tree() -> 'U11', '[5, ["U7"]]'::jsonb, 'U11 Chirurgia polowa: epoka VI, wymaga U7');
select is(private.tech_tree() -> 'U12', '[5, ["U9"]]'::jsonb, 'U12 Ordre de bataille: epoka VI, wymaga U9');
select is(private.tech_tree() -> 'G17', '[5, ["G14"]]'::jsonb, 'G17 Intendentura: epoka VI, wymaga G14');
select is(private.tech_tree() -> 'A34', '[5, ["A16"]]'::jsonb, 'A34 z poprzedniej wersji drzewka zostaje');
select is(private.research_tech_cost('U11'), '{82940, 62205, 269565, 0}'::bigint[], 'koszt U11');
select is(private.research_tech_cost('U12'), '{82940, 62205, 269565, 0}'::bigint[], 'koszt U12');
select is(private.research_tech_cost('G17'), '{207360, 103680, 103680, 0}'::bigint[], 'koszt G17');
select is(private.research_need_ms('{}', '{U11}'), 46440000::numeric, 'U11 trwa 12 h 54 min');
select is(private.research_need_ms('{}', '{G17}'), 46440000::numeric, 'G17 trwa 12 h 54 min');

-- p_codes i wszystkie ich wymagania z drzewka
create function pg_temp.done(p_codes text[]) returns jsonb language sql security definer set search_path = '' as $$
  with recursive need(code) as (
    select unnest(p_codes)
    union
    select r.v from need n, jsonb_array_elements_text(private.tech_tree() -> n.code -> 1) r(v))
  select jsonb_agg(code order by code collate "C") from need
$$;
-- wszystko, czego potrzebuje zamek epoki VI, i trzy badania z tego ticketu
create function pg_temp.all_done() returns jsonb language sql as
  $$select pg_temp.done('{O1, G1, A7, G30, G6, G31, A12, G32, O14, G33, O19, G15, U11, U12, G17}')$$;
create function pg_temp.study(p_manor integer, p_done jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2))),
    'research', jsonb_build_object('done', p_done))
$$;
select is(private.castle_research_problem(pg_temp.study(26, pg_temp.all_done())), null, 'trzy badania w epoce VI przechodzą');
select is(private.castle_research_problem(pg_temp.study(25, pg_temp.all_done())), 'research_age', 'w epoce V odrzucone');
select is(private.castle_research_problem(pg_temp.study(26, pg_temp.all_done() - 'U7')), 'research_locked', 'U11 bez U7 odrzucona');
select is(private.castle_research_problem(pg_temp.study(26, pg_temp.all_done() - 'U9')), 'research_locked', 'U12 bez U9 odrzucona');
select is(private.castle_research_problem(pg_temp.study(26, pg_temp.all_done() - 'G14')), 'research_locked', 'G17 bez G14 odrzucona');

-- ---- U11: ranni ----
create function pg_temp.hurt(p_hospital integer, p_done jsonb) returns integer language sql as $$
  select private.wounded_percent(jsonb_build_object(
    'grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, 26, 30, 30, 2, 2),
      jsonb_build_array(2, 63, p_hospital, 10, 10, 2, 2))),
    'research', jsonb_build_object('done', p_done)))
$$;
select is(pg_temp.hurt(26, '["U2", "U11"]'), 50, 'U11 ze Szpitalem i U2: 50%, bez sumowania');
select is(pg_temp.hurt(1, '["U11"]'), 50, 'U11 z niskim Szpitalem: 50%');
select is(pg_temp.hurt(26, '["U2"]'), 30, 'bez U11 dalej Szpital: 30%');
select is(pg_temp.hurt(1, '["U2"]'), 10, 'samo U2: 10%');

-- ---- G17: szkolenie ----
create function pg_temp.need(p_ruler text, p_done jsonb) returns numeric language sql as $$
  select p.need_ms from private.train_plan(
    jsonb_build_object('grid', jsonb_build_object('buildings', '[[1, 5, 26, 30, 30, 2, 2], [2, 18, 1, 10, 10, 2, 2]]'::jsonb),
      'profile', jsonb_build_object('ruler', p_ruler), 'research', jsonb_build_object('done', p_done),
      'recruitment', '{"squads": []}'::jsonb),
    jsonb_build_object('grid', jsonb_build_object('buildings', '[[1, 5, 26, 30, 30, 2, 2], [2, 18, 1, 10, 10, 2, 2]]'::jsonb),
      'profile', jsonb_build_object('ruler', p_ruler), 'research', jsonb_build_object('done', p_done),
      'recruitment', '{"squads": [[1, 0, 10]]}'::jsonb)) p
  where p.kind = 18
$$;
select ok(pg_temp.need('kasztelan', '[]') > 0, 'bez badania szkolenie ma czas');
select is(pg_temp.need('kasztelan', '["G17"]'), pg_temp.need('kasztelan', '[]') * 70 / 100, 'G17: 70% czasu');
select is(pg_temp.need('wojewoda', '["G17"]'), pg_temp.need('kasztelan', '[]') * 56 / 100, 'G17 z Wojewodą: 56% czasu');
select is(pg_temp.need('wojewoda', '[]'), pg_temp.need('kasztelan', '[]') * 80 / 100, 'sam Wojewoda dalej 80%');

-- ---- U12: limit fali ----
select is(private.attack_squad_limit(5, '{"research": {"done": ["U12"]}}'), 9::smallint, 'epoka VI z U12: 9');
select is(private.attack_squad_limit(5, '{"research": {"done": []}}'), 8::smallint, 'epoka VI bez U12: 8');
select is(private.attack_squad_limit(0, null), 5::smallint, 'bez zamku sam limit epoki');
select is(private.attack_squad_limit(null, '{"research": 1}'), 5::smallint, 'zły zapis badań nie daje premii');

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000794a1'), ('00000000-0000-0000-0000-0000000794a2');
-- A: epoka VI z U12, B: to samo bez U12. Po 40 oddziałów po 3 toporniki. Zapis serwera, bez wyzwalaczy.
select set_config('session_replication_role', 'replica', true);
update public.players set age = 5, created_at = now() - interval '900 days'
where id in ('00000000-0000-0000-0000-0000000794a1', '00000000-0000-0000-0000-0000000794a2');
insert into public.castles (player_id, map_seed, save_version, data)
select x.id, x.seed, 8, jsonb_build_object(
    'grid', '{"buildings": [[1, 5, 26, 30, 30, 2, 2], [2, 18, 26, 36, 30, 2, 2], [3, 16, 26, 40, 30, 2, 2]]}'::jsonb,
    'research', jsonb_build_object('done', x.done),
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', jsonb_build_object('squads', (select jsonb_agg(jsonb_build_array(i, 0, 3) order by i) from generate_series(1, 40) i)))
from (values ('00000000-0000-0000-0000-0000000794a1'::uuid, 7941, pg_temp.all_done()),
  ('00000000-0000-0000-0000-0000000794a2'::uuid, 7942, pg_temp.all_done() - 'U12')) as x(id, seed, done);
select set_config('session_replication_role', 'origin', true);

-- start na bota 0 z `p_n` oddziałami po 1 toporniku: 'ok' albo komunikat błędu (poprzednie ataki odsunięte w czasie)
create function pg_temp.start(p_who uuid, p_n int, p_front int, p_sizes smallint[]) returns text language plpgsql as $$
begin
  update public.attacks set started_at = started_at - interval '11 minutes' where attacker_id = p_who;
  perform * from public.begin_attack(p_who, null, 0::smallint,
    (select jsonb_agg('[0, 1]'::jsonb) from generate_series(1, p_n)), 794, p_front::smallint, null, p_sizes);
  return 'ok';
exception when others then
  return sqlerrm;
end;
$$;
grant execute on function pg_temp.start(uuid, int, int, smallint[]) to service_role;
set local role service_role;
select is(pg_temp.start('00000000-0000-0000-0000-0000000794a1', 9, 9, null), 'ok', 'U12: 9 oddziałów w fali');
select is((select array[a.attacker_front, a.attacker_squad_limit] from public.attacks a
    where a.attacker_id = '00000000-0000-0000-0000-0000000794a1' order by a.started_at desc limit 1),
  array[9, 9]::smallint[], 'limit 9 zapisany przy ataku');
select is(pg_temp.start('00000000-0000-0000-0000-0000000794a1', 36, 9, '{9,9,9,9}'), 'ok', 'U12: 4 fale po 9');
select is(pg_temp.start('00000000-0000-0000-0000-0000000794a1', 10, 10, null), 'bad_army', 'U12: 10 oddziałów w fali odrzucone');
select is(pg_temp.start('00000000-0000-0000-0000-0000000794a1', 11, 1, null), 'bad_army', 'U12: 10 oddziałów w 2. fali odrzucone');
select is(pg_temp.start('00000000-0000-0000-0000-0000000794a2', 8, 8, null), 'ok', 'bez U12: 8 oddziałów');
select is(pg_temp.start('00000000-0000-0000-0000-0000000794a2', 9, 9, null), 'bad_army', 'bez U12: 9 oddziałów odrzucone');
select is(pg_temp.start('00000000-0000-0000-0000-0000000794a2', 9, null, null), 'bad_army', 'bez U12 i bez frontu: 9 odrzucone');
select is((select a.attacker_wounded_pct from public.attacks a
    where a.attacker_id = '00000000-0000-0000-0000-0000000794a1' order by a.started_at desc limit 1),
  50::smallint, 'atak zapisuje 50% rannych z U11');
reset role;

-- ---- zakresy kolumn ----
select throws_ok($$update public.attacks set attacker_squad_limit = 10 where attacker_id = '00000000-0000-0000-0000-0000000794a1'$$,
  '23514', null, 'limit 10 poza zakresem kolumny');
select throws_ok($$update public.attacks set attacker_front = 14 where attacker_id = '00000000-0000-0000-0000-0000000794a1'$$,
  '23514', null, '1. fala z 14 wpisami poza zakresem kolumny');

-- ---- gracz: tylko własny zamek, bez funkcji serwera ----
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000794a2", "role": "authenticated"}', true);
set local role authenticated;
select is((select count(*) from public.castles where player_id = '00000000-0000-0000-0000-0000000794a2'), 1::bigint, 'właściciel czyta swój zamek');
select is_empty($$update public.castles set data = '{}' where player_id = '00000000-0000-0000-0000-0000000794a1' returning player_id$$,
  'cudzy zamek: 0 wierszy');
select throws_ok($$select private.attack_squad_limit(5, '{}')$$, '42501', null, 'gracz nie wywoła attack_squad_limit');
select throws_ok($$select private.wounded_percent('{}')$$, '42501', null, 'gracz nie wywoła wounded_percent');
select throws_ok($$select * from private.train_plan('{}', '{}')$$, '42501', null, 'gracz nie wywoła train_plan');
select throws_ok($$select * from public.begin_attack('00000000-0000-0000-0000-0000000794a2', null, 0::smallint, '[[0, 1]]', 1)$$,
  '42501', null, 'gracz nie zaczyna ataku z pominięciem Edge Function');
reset role;
set local role anon;
select throws_ok($$select private.attack_squad_limit(5, '{}')$$, '42501', null, 'anon nie wywoła attack_squad_limit');
reset role;

select * from finish();
rollback;
