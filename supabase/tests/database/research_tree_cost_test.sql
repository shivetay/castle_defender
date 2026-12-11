-- Testy kosztu i czasu badań z miejsca w drzewku (migracja `*_research_tree_cost.sql`, #954, ADR 0125), uruchamiane
-- przez `supabase test db` (pgTAP). Kryteria: zwykła technologia kosztuje i trwa według tabeli z gry, doktryny dalej
-- płacą wspólny koszt epoki ×1,6 za krok, badanie trwające przed zmianą kończy się po dotychczasowym czasie epoki,
-- zapis z technologią opłaconą po starym, stałym koszcie jest odrzucony, a gracz nie woła funkcji serwera.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(16);

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000954a1');
update public.players set attack_rating = 63200, defense_rating = 63200, age = 0 where id = '00000000-0000-0000-0000-0000000954a1';

-- Zamek jak w economy_growth_test: Dwór 1, donżon, Chata drwala 1 i Koszary 1, zapasy `p_amounts`.
create function pg_temp.castle(p_amounts jsonb, p_extra jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings',
      '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2], [3, 4, 1, 10, 10, 2, 2], [4, 18, 1, 50, 50, 3, 3]]'::jsonb),
    'economy', jsonb_build_object('amounts', p_amounts),
    'research', jsonb_build_object('done', '[]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb)) || p_extra
$$;
grant execute on function pg_temp.castle(jsonb, jsonb) to authenticated;

create function pg_temp.push(p_amounts jsonb, p_extra jsonb default '{}') returns void language sql as $$
  update public.castles set data = pg_temp.castle(p_amounts, p_extra) where player_id = '00000000-0000-0000-0000-0000000954a1'
$$;
grant execute on function pg_temp.push(jsonb, jsonb) to authenticated;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000954a1';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

create function pg_temp.r(p_research jsonb) returns jsonb language sql as $$
  select jsonb_build_object('research', p_research)
$$;

-- ---- koszt (liczby z tabeli w #954) ----
select is(private.research_spend(pg_temp.r('{"done": []}'), pg_temp.r('{"done": ["A39", "G18", "G21"]}')),
  '{290, 130, 180, 0}'::bigint[], 'trzy korzenie epoki I: Atak 90/30/80, Gospodarka 2 × 100/50/50');
select is(private.research_spend(pg_temp.r('{"done": []}'), pg_temp.r('{"done": ["A1", "A2"]}')),
  '{260, 130, 130, 0}'::bigint[], 'dwie doktryny: wspólny koszt epoki i ×1,6');
select is(private.research_spend(pg_temp.r('{"done": ["A39", "G18", "A1"]}'), pg_temp.r('{"done": ["A39", "G18", "A1", "A2", "G19"]}')),
  '{300, 150, 150, 0}'::bigint[], 'druga doktryna (×1,6) i G19 z drzewka (140/70/70)');
select is(private.research_spend(pg_temp.r('{"done": ["A1"]}'), pg_temp.r('{"done": ["A1"], "active": {"code": "G2"}}')),
  '{160, 80, 80, 0}'::bigint[], 'doktryna w toku kosztuje krok po zbadanych doktrynach');
select is(private.research_spend(pg_temp.r('{"done": ["A39", "A1", "G18", "A2", "G1", "G19", "G2"]}'),
    pg_temp.r('{"done": ["A39", "A1", "G18", "A2", "G1", "G19", "G2"]}')),
  '{0, 0, 0, 0}'::bigint[], 'bez nowych technologii bez wydatku');
select is(private.research_spend(pg_temp.r('{"done": []}'), pg_temp.r('{"done": ["A39", "A1", "G18", "A2", "G1", "G19", "G2"]}')),
  '{1255, 612, 662, 0}'::bigint[], '3 zwykłe z drzewka i 4 doktryny (kroki 0..3)');
select is(private.research_spend(pg_temp.r('{"done": ["S5"]}'), pg_temp.r('{"done": ["S5", "S14"]}')),
  '{5130, 3075, 6155, 6155}'::bigint[], 'S14: Specjalne epoki III ×3');

-- ---- czas ----
select is(private.research_need_ms('{G18,G19,A43,A2}', '{G18,G19,A43,A2,A7}'), 252000::numeric, 'A7 ★ trwa 4,2 min');
select is(private.research_need_ms('{G18,G19,A43,A2}', '{G18,G19,A43,A2,A7}')
    + private.research_level_need_ms(pg_temp.r('{"done": ["G18", "G19", "A43", "A2"], "active": {"code": "A7"}}'),
      pg_temp.r('{"done": ["G18", "G19", "A43", "A2", "A7"]}')),
  60000::numeric, 'przejście: A7 trwające przed zmianą kończy się po dawnej minucie');
select is(private.research_legacy_discount_ms(pg_temp.r('{"done": ["G18", "G19", "A43", "A2"], "active": {"code": "A7"}}'),
    pg_temp.r('{"done": ["G18", "G19", "A43", "A2"], "active": {"code": "A7"}}')),
  0::bigint, 'bez ulgi, gdy badanie dalej trwa');

-- ---- zapis zamku ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000954a1", "role": "authenticated"}', true);
select lives_ok(
  $$insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-0000000954a1', 9541, 12, pg_temp.castle('[320, 280, 230, 50]'))$$,
  'nowe konto');
reset role;
select pg_temp.age_castle(interval '10 minutes');
set local role authenticated;
select lives_ok($$select pg_temp.push('[130, 200, 100, 50]', '{"research": {"done": ["A39", "G18"]}}')$$,
  'A39 (90/30/80) i G18 (100/50/50) po kosztach z drzewka');
reset role;
-- 3 godziny produkcji: 222 drewna (ADR 0145), 60 kamienia i 60 żywności; G19 kosztuje 140/70/70
select pg_temp.age_castle(interval '3 hours');
set local role authenticated;
select throws_ok($$select pg_temp.push('[270, 210, 110, 50]', '{"research": {"done": ["A39", "G18", "G19"]}}')$$,
  'PT422', 'economy_too_fast', 'G19 opłacona po starym, stałym koszcie 100/50/50 odrzucona');
select lives_ok($$select pg_temp.push('[200, 150, 60, 50]', '{"research": {"done": ["A39", "G18", "G19"]}}')$$,
  'G19 z kosztem z drzewka przechodzi');
reset role;

-- ---- uprawnienia ----
set local role authenticated;
select throws_ok($$select private.research_tech()$$, '42501', null, 'gracz nie woła research_tech');
select throws_ok($$select private.research_legacy_until()$$, '42501', null, 'gracz nie woła research_legacy_until');
reset role;

select * from finish();
rollback;
