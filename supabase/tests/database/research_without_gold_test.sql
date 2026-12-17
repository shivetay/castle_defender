-- Testy badań bez złota (migracja `*_research_without_gold.sql`, ADR 0175), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: złoto kosztują tylko technologie przejścia (5/10/15 zł), zapis z nową ceną przechodzi, zapis starej gry ze
-- starą ceną przechodzi tylko do podniesienia `min_code` ponad 2400, a zwrot po starej cenie nie dopisuje złota.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(19);

-- ---- cennik ----
select results_eq($$select t.key, (t.value ->> 3)::integer from jsonb_each(private.research_tech()) t
    where (t.value ->> 3)::integer <> 0 order by t.key collate "C"$$,
  $$values ('A12', 10), ('G31', 5), ('G32', 10), ('G33', 15), ('G6', 5), ('O14', 15)$$,
  'złoto tylko w technologiach przejścia');
select is(private.research_tech_cost('A6'), '{565, 185, 500, 0}'::bigint[], 'A6: udział złota przeszedł na żywność');
select is(private.research_old_price_diff('{"research": {"done": ["A1"]}}', '{"research": {"done": ["A1"], "active": {"code": "A6"}}}'),
  '{125, 125, 0}'::bigint[], 'A6: stara cena miała 125 żywności mniej i 125 złota więcej');
select is(private.research_old_price_diff('{"research": {"done": ["A1"], "queue": ["A6"]}}', '{"research": {"done": ["A1"], "queue": []}}'),
  '{0, 0, 0}'::bigint[], 'anulowane badanie bez starej ceny');
select is(private.research_old_price_diff('{"research": {"done": ["G4"]}}', '{"research": {"done": ["G4"], "active": {"code": "G6"}}}'),
  '{0, 0, -5}'::bigint[], 'G6: stara gra nie płaci 5 zł');
select is(private.research_old_price_diff('{"research": {"done": ["G4"], "queue": ["G6"]}}', '{"research": {"done": ["G4"], "queue": []}}'),
  '{0, 0, 5}'::bigint[], 'G6 anulowana: bez zwrotu 5 zł w czasie ulgi');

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
select set_config('request.headers', '{"x-client-version": "2401"}', true);
update public.client_versions set min_code = 2400, recommended_code = 2400;
select pg_temp.start(pg_temp.castle(null, '[]', '[1000, 1000, 1000, 170]'));
set local role authenticated;
select lives_ok($$select pg_temp.push(pg_temp.castle('A6', '[]', '[435, 815, 500, 170]'))$$, 'nowa cena A6 przechodzi');
reset role;

select pg_temp.start(pg_temp.castle(null, '[]', '[1000, 1000, 1000, 170]'));
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.castle('A6', '[]', '[435, 815, 700, 170]'))$$,
  'PT422', 'economy_too_fast', 'A6 taniej niż po obu cenach odrzucona');
select throws_ok($$select pg_temp.push(pg_temp.castle('A6', '[]', '[435, 815, 625, 170]'))$$,
  'PT422', 'economy_too_fast', 'stara żywność bez zapłaty złotem odrzucona (anulowanie dopisałoby żywność)');
select throws_ok($$select pg_temp.push(pg_temp.castle(null, '[]', '[1000, 1000, 1000, 45]'))$$,
  'PT422', 'economy_hidden', 'spadek 125 złota bez badania dalej odrzucony');
select lives_ok($$select pg_temp.push(pg_temp.castle('A6', '[]', '[435, 815, 625, 45]'))$$,
  'stara gra: A6 po starej cenie przechodzi, dopóki min_code ją wpuszcza');
reset role;

-- zwrot: dodanie za 0 zł i anulowanie po starej cenie nie dopisuje 125 złota
select pg_temp.start(pg_temp.castle('A39', '["A6"]', '[400, 800, 500, 45]'));
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.castle('A39', '[]', '[965, 985, 1000, 170]'))$$,
  'PT422', 'economy_too_fast', 'zwrot złota po starej cenie odrzucony');
select lives_ok($$select pg_temp.push(pg_temp.castle('A39', '[]', '[965, 985, 1000, 45]'))$$, 'zwrot po nowej cenie przechodzi');
reset role;

-- po podniesieniu min_code ulga znika
update public.client_versions set min_code = 2401, recommended_code = 2401;
select pg_temp.start(pg_temp.castle(null, '[]', '[1000, 1000, 1000, 170]'));
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.castle('A6', '[]', '[435, 815, 625, 45]'))$$,
  'PT422', 'economy_too_fast', 'stara cena odrzucona, gdy min_code nie wpuszcza starej gry');
select lives_ok($$select pg_temp.push(pg_temp.castle('A6', '[]', '[435, 815, 500, 170]'))$$, 'nowa cena dalej przechodzi');

-- ---- uprawnienia ----
select throws_ok($$select private.research_old_price()$$, '42501', null, 'gracz nie woła research_old_price');
select throws_ok($$select private.research_old_price_ok()$$, '42501', null, 'gracz nie woła research_old_price_ok');
select throws_ok($$select private.research_old_price_diff('{}', '{}')$$, '42501', null, 'gracz nie woła research_old_price_diff');
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000174a2", "role": "authenticated"}', true);
select is_empty($$update public.castles set data = '{}' where player_id = '00000000-0000-0000-0000-0000000174a1' returning player_id$$,
  'cudzy zamek: 0 wierszy');
reset role;

select * from finish();
rollback;
