-- Testy badań bez złota (migracja `*_research_without_gold.sql`, ADR 0175), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: złoto kosztują tylko technologie przejścia (10/20/30/20 zł, ADR 0255), zapis z ceną przechodzi, tańszy nie,
-- a zwrot ucięty do pojemności magazynu nie jest ukrytym spadkiem. Stare ceny przejścia: `small_gold_costs_test.sql`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(12);

-- ---- cennik ----
select results_eq($$select t.key, (t.value ->> 3)::integer from jsonb_each(private.research_tech()) t
    where (t.value ->> 3)::integer <> 0 order by t.key collate "C"$$,
  $$values ('A12', 20), ('G15', 40), ('G31', 10), ('G32', 20), ('G33', 30), ('G6', 10), ('O14', 30), ('O19', 40)$$,
  'złoto tylko w technologiach przejścia');
select is(private.research_tech_cost('A6'), '{565, 185, 500, 0}'::bigint[], 'A6: udział złota przeszedł na żywność');

-- ---- zapis zamku ----
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000174a1'), ('00000000-0000-0000-0000-0000000174a2');

-- Zamek epoki II (Dwór 6) z technologiami przejścia, badaniem w toku `p_active`, kolejką `p_queue` i zapasami.
create function pg_temp.castle(p_active text, p_queue jsonb, p_amounts jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 6, 30, 30, 2, 2]]}'::jsonb,
    'research', jsonb_build_object('done', '["A1", "A2", "G18", "G19", "A43", "A7", "O1", "G1", "G4", "G30"]'::jsonb, 'queue', p_queue)
      || case when p_active is null then '{}'::jsonb
        else jsonb_build_object('active', jsonb_build_object('code', p_active, 'start_ms', 0, 'duration_ms', 60000)) end,
    'economy', jsonb_build_object('amounts', p_amounts))
$$;
grant execute on function pg_temp.castle(text, jsonb, jsonb) to authenticated;

-- Stan początkowy wpisany wprost (bez wyzwalaczy), z czystym kredytem.
create function pg_temp.start(p_castle jsonb) returns void language plpgsql as $$
begin
  set local session_replication_role = replica;
  delete from public.castles where player_id = '00000000-0000-0000-0000-0000000174a1';
  insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-0000000174a1', 174, 12, p_castle);
  set local session_replication_role = origin;
end;
$$;

create function pg_temp.push(p_castle jsonb) returns void language sql as $$
  update public.castles set data = p_castle where player_id = '00000000-0000-0000-0000-0000000174a1'
$$;
grant execute on function pg_temp.push(jsonb) to authenticated;

select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000174a1", "role": "authenticated"}', true);

-- zapis niesie wersję gry: bez nagłówka `min_code` odrzuca go jako `update_required`, zanim policzy bilans
select set_config('request.headers', '{"x-client-version": "9999"}', true);
select pg_temp.start(pg_temp.castle(null, '[]', '[1000, 1000, 1000, 170]'));
set local role authenticated;
select lives_ok($$select pg_temp.push(pg_temp.castle('A6', '[]', '[435, 815, 500, 170]'))$$, 'nowa cena A6 przechodzi');
reset role;

select pg_temp.start(pg_temp.castle(null, '[]', '[1000, 1000, 1000, 170]'));
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.castle('A6', '[]', '[435, 815, 700, 170]'))$$,
  'PT422', 'economy_too_fast', 'A6 taniej odrzucona');
select throws_ok($$select pg_temp.push(pg_temp.castle('A6', '[]', '[435, 815, 625, 170]'))$$,
  'PT422', 'economy_too_fast', 'stara żywność bez zapłaty złotem odrzucona (anulowanie dopisałoby żywność)');
select throws_ok($$select pg_temp.push(pg_temp.castle(null, '[]', '[1000, 1000, 1000, 45]'))$$,
  'PT422', 'economy_hidden', 'spadek 125 złota bez badania dalej odrzucony');
reset role;

-- ---- zwrot ponad pojemność (1000) ----
select is(private.research_refund(pg_temp.castle('A39', '["A6"]', '[0, 0, 0, 0]'), pg_temp.castle('A39', '[]', '[0, 0, 0, 0]')),
  '{565, 185, 500, 0}'::bigint[], 'zwrot za anulowane A6');
select is(private.research_refund(pg_temp.castle('A39', '["A6"]', '[0, 0, 0, 0]'), pg_temp.castle('A6', '[]', '[0, 0, 0, 0]')),
  '{0, 0, 0, 0}'::bigint[], 'start z kolejki to nie zwrot');
select pg_temp.start(pg_temp.castle('A39', '["A6"]', '[900, 900, 900, 45]'));
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.castle('A39', '[]', '[1000, 1000, 600, 45]'))$$,
  'PT422', 'economy_hidden', 'zwrot nie ukrywa większego spadku żywności');
select lives_ok($$select pg_temp.push(pg_temp.castle('A39', '[]', '[1000, 1000, 1000, 45]'))$$,
  'anulowanie przy pełnym magazynie: zwrot ucięty do pojemności przechodzi');
reset role;

-- ---- uprawnienia ----
set local role authenticated;
select throws_ok($$select private.research_refund('{}', '{}')$$, '42501', null, 'gracz nie woła research_refund');
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000174a2", "role": "authenticated"}', true);
select is_empty($$update public.castles set data = '{}' where player_id = '00000000-0000-0000-0000-0000000174a1' returning player_id$$,
  'cudzy zamek: 0 wierszy');
reset role;

select * from finish();
rollback;
