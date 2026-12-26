-- Testy technologii z poziomem na epokę (ADR 0244, migracja `*_age_leveled_techs.sql`), pgTAP.
-- Kryteria: O33 i G36 mają poziom N od epoki N, własny koszt i czas epoki poza pulą doktryn, zwrot z kolejki jest równy
-- opłacie, O33 podnosi limit pułapek o 4 na poziom, a G36 skraca limit czasu budowy i badań o 1% na poziom tylko
-- zamkowi, który ją ma. Gracz nie woła funkcji serwera. Te same liczby pilnuje `tests/test_age_leveled_techs.gd`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(38);

-- najpierw jako service_role: begin_attack woła te funkcje bez uprawnień właściciela (`defense_service_role_test.sql`)
set local role service_role;
select is(private.castle_research_problem('{"research": {"done": ["O33"], "active": {"code": "G36"}}}'), null,
  'service_role: badania z O33 przechodzą');
select is(private.trap_limit('{"grid": {"buildings": [[1, 5, 5, 30, 30, 4, 4]]}, "research": {"done": ["O33"]}}'), 14::bigint,
  'service_role: limit pułapek z O33');
reset role;

-- Ulga przejścia z #954 działa 3 dni od wgrania migracji, więc w świeżej bazie CI jest otwarta i skraca trwające badanie.
-- Test sprawdza zwykłe zasady, dlatego zamyka ją w swojej transakcji.
create or replace function private.research_legacy_until() returns timestamptz language sql immutable set search_path = ''
as $$ select '2026-01-01'::timestamptz $$;

insert into auth.users (id) values ('00000000-0000-0000-0000-000000024301'), ('00000000-0000-0000-0000-000000024302');

create function pg_temp.r(p_research jsonb) returns jsonb language sql as $$
  select jsonb_build_object('research', p_research)
$$;
-- Zamek z Dworem `p_manor`, technologiami do epoki III i badaniami `p_research` (done dokłada się do nich).
create function pg_temp.castle(p_manor integer, p_done jsonb, p_research jsonb default '{}', p_traps integer default 0)
returns jsonb language sql as $$
  select jsonb_build_object(
    'grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 4, 4))),
    'research', jsonb_build_object('done',
      '["O1", "G1", "A2", "G18", "G19", "A43", "A7", "G4", "G6", "G2", "G5"]'::jsonb || p_done) || p_research,
    'defense', jsonb_build_object('traps',
      (select coalesce(jsonb_agg(jsonb_build_array(0, 10 + i % 40, 20 + i / 40, 0)), '[]'::jsonb) from generate_series(1, p_traps) i)))
$$;
grant execute on function pg_temp.castle(integer, jsonb, jsonb, integer) to authenticated;

-- ---- poziom na epokę ----
select is(array(select private.tech_max_level('O33', a) from generate_series(0, 5) a order by a), array[1, 2, 3, 4, 5, 6],
  'O33: poziom na epokę');
select is(array(select private.tech_max_level('G1', a) from generate_series(0, 5) a order by a), array[3, 5, 5, 5, 5, 5],
  'doktryny bez zmian');
select is(private.tech_level(pg_temp.r('{"done": ["O33"], "levels": {"O33": 6}}'), 'O33'), 6, 'poziom 6 z zapisu');
select is(private.castle_research_problem(pg_temp.r('{"done": ["O33"], "levels": {"O33": 2}}')), 'bad_research_level',
  'poziom 2 w epoce I odrzucony');
select is(private.castle_research_problem(pg_temp.r('{"done": ["O33"], "active": {"code": "O33"}}')), 'bad_research_level',
  'badanie poziomu 2 w epoce I odrzucone');
select is(private.castle_research_problem(pg_temp.r('{"done": ["O33"], "active": {"code": "A39"}, "queue": ["O33"]}')),
  'bad_research_level', 'poziom 2 w kolejce epoki I odrzucony');
select is(private.castle_research_problem(pg_temp.castle(6, '["O33"]', '{"levels": {"O33": 2}}')), null, 'poziom 2 w epoce II');
select is(private.castle_research_problem(pg_temp.castle(6, '["O33"]', '{"levels": {"O33": 3}}')), 'bad_research_level',
  'poziom 3 w epoce II odrzucony');
select is(private.castle_research_problem(pg_temp.castle(11, '["G36"]', '{"levels": {"G36": 3}}')), null, 'poziom 3 w epoce III');

-- ---- koszt ----
select is(private.research_spend(pg_temp.r('{"done": []}'), pg_temp.r('{"done": ["O33"]}')), '{60, 100, 40, 0}'::bigint[],
  'O33 poziom 1');
select is(private.research_spend(pg_temp.r('{"done": []}'), pg_temp.r('{"done": ["O33"], "levels": {"O33": 2}}')),
  '{330, 550, 220, 0}'::bigint[], 'O33 od zera do poziomu 2');
select is(private.research_spend(pg_temp.r('{"done": ["G36"], "levels": {"G36": 5}}'),
    pg_temp.r('{"done": ["G36"], "levels": {"G36": 5}, "active": {"code": "G36"}}')),
  '{115200, 57600, 57600, 0}'::bigint[], 'G36 poziom 6 opłacony przy starcie');
select is(private.research_spend(pg_temp.r('{"done": ["O33"], "active": {"code": "O33"}}'),
    pg_temp.r('{"done": ["O33"], "levels": {"O33": 2}}')), '{0, 0, 0, 0}'::bigint[], 'koniec opłaconego poziomu bez drugiej opłaty');
select is(private.research_spend(pg_temp.r('{"done": ["O33", "G36"], "levels": {"O33": 3}}'),
    pg_temp.r('{"done": ["O33", "G36", "G1"], "levels": {"O33": 3}}')), '{100, 50, 50, 0}'::bigint[],
  'poziomy O33 i G36 nie podnoszą kosztu doktryny');
select is(private.research_refund(pg_temp.r('{"done": ["O33"], "active": {"code": "A39"}, "queue": ["O33"]}'),
    pg_temp.r('{"done": ["O33"], "active": {"code": "A39"}, "queue": []}')), '{270, 450, 180, 0}'::bigint[],
  'anulowany poziom 2 oddaje swój koszt');

-- ---- czas ----
select is(private.research_level_need_ms(pg_temp.r('{"done": ["O33"]}'), pg_temp.r('{"done": ["O33"], "levels": {"O33": 3}}')),
  9000000::numeric, 'poziomy 2 i 3: 30 min i 2 h');
select is(private.research_level_need_ms(pg_temp.r('{"done": []}'), pg_temp.r('{"done": ["O33"]}')), 0::numeric,
  'poziom 1 liczy research_need_ms');
select is(private.research_need_ms('{}', array['O33']), 60000::numeric, 'poziom 1: minuta');
select is(private.research_head_ms(pg_temp.r('{"done": ["O33"], "active": {"code": "O33"}}')), 1800000::bigint,
  'poziom 2 w toku: kredyt 30 min');
select is(private.research_head_ms(pg_temp.r('{"done": ["G36"], "levels": {"G36": 2}, "active": {"code": "A39"}}')), 58800::bigint,
  'G36 poziom 2: minuta krótsza o 2%');

-- ---- premie ----
select is(private.trap_limit(pg_temp.castle(5, '[]')), 10::bigint, 'bez O33 sam Dwór');
select is(private.trap_limit(pg_temp.castle(30, '["O33"]', '{"levels": {"O33": 6}}')), 84::bigint, 'epoka VI: 60 i 24');
select is(private.defense_problem(pg_temp.castle(5, '["O33"]', '{}', 14)), null, '14 pułapek z O33 przechodzi');
select is(private.defense_problem(pg_temp.castle(5, '["O33"]', '{}', 15)), 'bad_defense', 'piętnasta ponad limit');
select is(private.defense_problem(pg_temp.castle(5, '[]', '{"active": {"code": "O33"}}', 11)), 'bad_defense',
  'O33 w trakcie badania nie podnosi limitu');
select is(private.build_time_cut(pg_temp.r('{"done": ["G36"], "levels": {"G36": 6}}')), 6, 'G36 poziom 6: 6% budowy');
select is(private.build_time_cut(pg_temp.r('{"done": []}')), 0, 'bez G36 budowa bez zmian');

-- ---- limit czasu badań w zapisie ----
-- G8 trwa 3,4 h, więc 3% to ponad 5 minut tolerancji. Tylko wyzwalacz badań; ALTER cofa rollback na końcu.
alter table public.castles disable trigger user;
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-000000024301', 1, 12, pg_temp.castle(11, '[]'));
alter table public.castles enable trigger castles_check_army;

-- Cofa zegar poprzedniego zapisu o `p_percent`% czasu G8 minus `p_less`; `p_data` podmienia zapis i zeruje kredyt.
create function pg_temp.before(p_data jsonb, p_percent numeric, p_less interval) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = coalesce(p_data, data),
    research_credit_ms = case when p_data is null then research_credit_ms else 0 end,
    updated_at = now() + p_less - make_interval(secs => (private.research_tech_ms('G8') * p_percent / 100000)::double precision)
  where player_id = '00000000-0000-0000-0000-000000024301';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;
create function pg_temp.push(p_done jsonb, p_research jsonb) returns void language sql as $$
  update public.castles set data = pg_temp.castle(11, p_done, p_research) where player_id = '00000000-0000-0000-0000-000000024301'
$$;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000000024301", "role": "authenticated"}', true);

select pg_temp.before(pg_temp.castle(11, '["G36"]', '{"levels": {"G36": 3}}'), 97, '0');
select lives_ok($$select pg_temp.push('["G36", "G8"]', '{"levels": {"G36": 3}}')$$, 'G36 poziom 3: 97% czasu przechodzi');
select pg_temp.before(pg_temp.castle(11, '["G36"]', '{"levels": {"G36": 3}}'), 97, '6 minutes');
select throws_ok($$select pg_temp.push('["G36", "G8"]', '{"levels": {"G36": 3}}')$$, 'PT422', 'research_too_fast',
  'szybciej niż 97% odrzucone');
select pg_temp.before(pg_temp.castle(11, '[]'), 97, '0');
select throws_ok($$select pg_temp.push('["G8"]', '{}')$$, 'PT422', 'research_too_fast', 'bez G36 pełny czas');

-- ciąg dwóch zapisów z kredytem po pierwszym (LEKCJE, L1)
select pg_temp.before(pg_temp.castle(11, '["G36"]', '{"levels": {"G36": 3}}'), 50, '0');
select lives_ok($$select pg_temp.push('["G36"]', '{"levels": {"G36": 3}, "active": {"code": "G8"}}')$$, 'pierwszy zapis: G8 trwa');
select pg_temp.before(null, 47, '6 minutes');
select throws_ok($$select pg_temp.push('["G36", "G8"]', '{"levels": {"G36": 3}}')$$, 'PT422', 'research_too_fast',
  'dwa zapisy: razem poniżej 97% odrzucone');
select pg_temp.before(null, 47, '0');
select lives_ok($$select pg_temp.push('["G36", "G8"]', '{"levels": {"G36": 3}}')$$, 'dwa zapisy: 50% i 47% przechodzi');

-- ---- uprawnienia ----
select ok(not (has_function_privilege('authenticated', f, 'EXECUTE') or has_function_privilege('anon', f, 'EXECUTE')),
  'gracz nie woła ' || f)
from unnest(array['private.work_cut(jsonb)', 'private.research_step_cost(text, integer)', 'private.tech_max_level(text, integer)']) f;

select * from finish();
rollback;
