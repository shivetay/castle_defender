-- Testy małych kosztów w złocie (migracja `*_small_gold_costs.sql`, #1424, ADR 0255), uruchamiane przez `supabase test db`
-- (pgTAP). Kryteria: nowe ceny Dworu i technologii przejścia przechodzą, stare tylko do 2 dni po podniesieniu `min_code`
-- do 3400, zwrot to cena zapłacona, dodawanie i anulowanie w pętli nie daje złota, a „Odbuduj od razu” tłumaczy spadek
-- złota tylko prawdziwym atakiem ze zniszczeniami.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(46);

insert into auth.users (id) values ('00000000-0000-0000-0000-0000001424a1'), ('00000000-0000-0000-0000-0000001424a2');

-- Zamek z Dworem na poziomie `p_manor` i technologiami przejścia epoki I; `p_more` dokłada pola zapisu.
create function pg_temp.castle(p_manor integer, p_gold integer, p_research jsonb default '{}', p_orders jsonb default '[]',
  p_more jsonb default '{}', p_stock jsonb default '[0, 0, 0]') returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2))),
    'research', jsonb_build_object('done', '["A1", "A2", "G18", "G19", "A43", "A7", "O1", "G1", "G4", "G30"]'::jsonb) || p_research,
    'queue', jsonb_build_object('orders', p_orders),
    'economy', jsonb_build_object('amounts', p_stock || to_jsonb(p_gold))) || p_more
$$;
-- Zlecenie przebudowy Dworu na epokę II z zapisaną ceną w złocie.
create function pg_temp.manor(p_paid integer) returns jsonb language sql as $$
  select jsonb_build_array(jsonb_build_object('building_id', 1, 'kind', 5, 'level', 10, 'start_ms', 0, 'duration_ms', 36000000,
    'cost', jsonb_build_array(9000, 7600, 7600, p_paid)))
$$;
create function pg_temp.queued(p_gold jsonb default null) returns jsonb language sql as $$
  select '{"active": {"code": "A39", "start_ms": 0, "duration_ms": 60000, "cost": [90, 30, 80, 0]}, "queue": ["G6"]}'::jsonb
    || case when p_gold is null then '{}'::jsonb else jsonb_build_object('queue_gold', jsonb_build_object('G6', p_gold)) end
$$;
create function pg_temp.idle() returns jsonb language sql as $$
  select '{"active": {"code": "A39", "start_ms": 0, "duration_ms": 60000, "cost": [90, 30, 80, 0]}, "queue": []}'::jsonb
$$;
create function pg_temp.start(p_castle jsonb) returns void language plpgsql as $$
begin
  set local session_replication_role = replica;
  delete from public.castles where player_id = '00000000-0000-0000-0000-0000001424a1';
  insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-0000001424a1', 1424, 12, p_castle);
  set local session_replication_role = origin;
end;
$$;
create function pg_temp.push(p_castle jsonb) returns void language sql as $$
  update public.castles set data = p_castle where player_id = '00000000-0000-0000-0000-0000001424a1'
$$;
grant execute on function pg_temp.castle(integer, integer, jsonb, jsonb, jsonb, jsonb), pg_temp.manor(integer), pg_temp.queued(jsonb),
  pg_temp.idle(), pg_temp.push(jsonb) to authenticated;

-- ---- cennik ----
select is((select array_agg((private.build_cost(5, l))[4] order by l) from unnest(array[10, 15, 20, 25, 30]) l),
  '{20, 40, 60, 80, 100}'::bigint[], 'Dwór: 20/40/60/80/100 zł przy przejściu do epok II–VI');
select is((private.build_cost(5, 11))[4], 0::bigint, 'pośredni poziom Dworu bez złota');

-- ---- private.gold_price_change: Dwór ----
select is(private.gold_price_change(pg_temp.castle(5, 0), pg_temp.castle(5, 0, '{}', pg_temp.manor(20)), true), 0::bigint,
  'nowa cena: nic do odjęcia');
select is(private.gold_price_change(pg_temp.castle(5, 0), pg_temp.castle(5, 0, '{}', pg_temp.manor(0)), true), 20::bigint,
  'stara gra nie płaci 20 zł');
select is(private.gold_price_change(pg_temp.castle(5, 0), pg_temp.castle(5, 0, '{}', pg_temp.manor(0)), false), 0::bigint,
  'po okresie przejściowym płaci się całość');
select is(private.gold_price_change(pg_temp.castle(5, 0, '{}', pg_temp.manor(0)), pg_temp.castle(5, 0), false), -20::bigint,
  'anulowane zlecenie za 0 zł: zwrot 20 zł się nie należy, także po okresie przejściowym');
select is(private.gold_price_change(pg_temp.castle(5, 0, '{}', pg_temp.manor(20)), pg_temp.castle(5, 0), true), 0::bigint,
  'anulowane zlecenie za 20 zł: cały zwrot');
select is(private.gold_price_change(pg_temp.castle(5, 0, '{}', pg_temp.manor(0)), pg_temp.castle(5, 0, '{}', pg_temp.manor(20)), true),
  -20::bigint, 'podniesiona cena zapłacona kosztuje różnicę');
select is(private.gold_price_change(pg_temp.castle(5, 0, '{}', pg_temp.manor(0)), pg_temp.castle(10, 0), false), 0::bigint,
  'ukończona budowa opłacona po starej cenie: bez dopłaty');
select is(private.gold_price_change(pg_temp.castle(5, 0), pg_temp.castle(10, 0), true), 20::bigint,
  'stara gra: zlecona i ukończona między zapisami');
select is(private.gold_price_change(pg_temp.castle(10, 0), pg_temp.castle(10, 0), true), 0::bigint, 'dawna przebudowa bez zmian');
select is(private.gold_price_change(pg_temp.castle(5, 0, '{}', pg_temp.manor(9999)), pg_temp.castle(5, 0), true), 0::bigint,
  'zawyżona cena w zapisie nie daje więcej niż cennik');

-- ---- private.gold_price_change: kolejka badań ----
select is(private.gold_price_change(pg_temp.castle(6, 0, pg_temp.idle()), pg_temp.castle(6, 0, pg_temp.queued()), true), 5::bigint,
  'G6 ze starej gry: 5 zł mniej');
select is(private.gold_price_change(pg_temp.castle(6, 0, pg_temp.idle()), pg_temp.castle(6, 0, pg_temp.queued('10')), true), 0::bigint,
  'G6 z nowej gry: cała cena');
select is(private.gold_price_change(pg_temp.castle(6, 0, pg_temp.queued()), pg_temp.castle(6, 0, pg_temp.idle()), false), -5::bigint,
  'G6 opłacona po starej cenie: zwrot 5 zł');
select is(private.gold_price_change(pg_temp.castle(6, 0, pg_temp.queued('10')), pg_temp.castle(6, 0, pg_temp.idle()), true), 0::bigint,
  'G6 opłacona po nowej cenie: zwrot 10 zł');
select is(private.gold_price_change(pg_temp.castle(6, 0, pg_temp.queued()), pg_temp.castle(6, 0, pg_temp.queued('10')), true), -5::bigint,
  'dopisana wyższa cena kosztuje różnicę');
select is(private.gold_price_change(pg_temp.castle(6, 0, pg_temp.idle()), pg_temp.castle(6, 0, pg_temp.queued('0')), true), 5::bigint,
  'zaniżona cena: najwyżej do starej');
select is(private.gold_price_change(pg_temp.castle(6, 0, pg_temp.queued()),
  pg_temp.castle(6, 0, '{"active": {"code": "G6", "start_ms": 0, "duration_ms": 1, "cost": [1010, 505, 505, 5]}}'), false), 0::bigint,
  'start z kolejki bez dopłaty');
select is(private.gold_price_change(
  pg_temp.castle(6, 0, '{"active": {"code": "G6", "start_ms": 0, "duration_ms": 1, "cost": [1010, 505, 505, 5]}}'),
  pg_temp.castle(6, 0, pg_temp.queued('10')), true), -5::bigint, 'cofnięcie do kolejki z wyższą ceną kosztuje różnicę');
select lives_ok($$select private.gold_price_change('{"grid": 1, "queue": [], "research": {"done": {}, "queue": "x", "active": 3}}',
  '{"grid": {"buildings": [1, [1], null]}, "queue": {"orders": [1, {}]}, "research": 5}', true)$$, 'zły kształt zapisu: bez błędu');

-- ---- zapis zamku w okresie przejściowym ----
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001424a1", "role": "authenticated"}', true);
select set_config('request.headers', '{"x-client-version": "9999"}', true);
update public.client_versions set min_code = 3300, recommended_code = 3300;
select is(private.old_gold_price_ok(), true, 'stare ceny, dopóki min_code wpuszcza starą grę');

select pg_temp.start(pg_temp.castle(5, 100, '{}', '[]', '{}', '[9000, 7600, 7600]'));
set local role authenticated;
select lives_ok($$select pg_temp.push(pg_temp.castle(5, 80, '{}', pg_temp.manor(20)))$$, 'Dwór za 20 zł przechodzi');
reset role;
select pg_temp.start(pg_temp.castle(5, 100, '{}', '[]', '{}', '[9000, 7600, 7600]'));
set local role authenticated;
select lives_ok($$select pg_temp.push(pg_temp.castle(5, 100, '{}', pg_temp.manor(0)))$$, 'stara gra: Dwór bez złota przechodzi');
select throws_ok($$select pg_temp.push(pg_temp.castle(5, 120, '{}', '[]', '{}', '[1000, 1000, 1000]'))$$,
  'PT422', 'economy_too_fast', 'anulowanie nie dopisuje 20 zł');
select throws_ok($$select pg_temp.push(pg_temp.castle(5, 100, '{}', pg_temp.manor(20)))$$,
  'PT422', 'economy_too_fast', 'dopisanie ceny do zlecenia bez dopłaty odrzucone');
select lives_ok($$select pg_temp.push(pg_temp.castle(5, 100, '{}', '[]', '{}', '[1000, 1000, 1000]'))$$, 'anulowanie bez złota przechodzi');
reset role;

-- badania: dodanie po starej cenie i anulowanie, dwa razy z rzędu
select pg_temp.start(pg_temp.castle(6, 100, pg_temp.idle(), '[]', '{}', '[1010, 1000, 1000]'));
set local role authenticated;
select lives_ok($$select pg_temp.push(pg_temp.castle(6, 95, pg_temp.queued(), '[]', '{}', '[0, 495, 495]'))$$, 'pętla: G6 za 5 zł');
select throws_ok($$select pg_temp.push(pg_temp.castle(6, 105, pg_temp.idle(), '[]', '{}', '[1000, 1000, 1000]'))$$,
  'PT422', 'economy_too_fast', 'pętla: zwrot 10 zł odrzucony');
select lives_ok($$select pg_temp.push(pg_temp.castle(6, 100, pg_temp.idle(), '[]', '{}', '[1000, 1000, 1000]'))$$, 'pętla: zwrot 5 zł');
reset role;
select pg_temp.start(pg_temp.castle(6, 100, pg_temp.idle(), '[]', '{}', '[1010, 1000, 1000]'));
set local role authenticated;
select lives_ok($$select pg_temp.push(pg_temp.castle(6, 90, pg_temp.queued('10'), '[]', '{}', '[0, 495, 495]'))$$, 'nowa gra: G6 za 10 zł');
select lives_ok($$select pg_temp.push(pg_temp.castle(6, 100, pg_temp.idle(), '[]', '{}', '[1000, 1000, 1000]'))$$, 'nowa gra: zwrot 10 zł');
reset role;

-- ---- koniec okresu przejściowego ----
update public.client_versions set min_code = 3400, recommended_code = 3400;
select is((select value::timestamptz from private.settings where key = 'old_gold_price_until'), now() + interval '2 days',
  'podniesienie min_code zapisuje koniec za 2 dni');
select is(private.old_gold_price_ok(), true, 'przez 2 dni stare ceny dalej przechodzą');
update private.settings set value = (now() - interval '1 minute')::text where key = 'old_gold_price_until';
update public.client_versions set min_code = 3500, recommended_code = 3500;
select is(private.old_gold_price_ok(), false, 'kolejne podniesienie min_code niczego nie wznawia');
select pg_temp.start(pg_temp.castle(5, 100, '{}', '[]', '{}', '[9000, 7600, 7600]'));
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.castle(5, 100, '{}', pg_temp.manor(0)))$$,
  'PT422', 'economy_too_fast', 'po 2 dniach Dwór bez złota odrzucony');
select lives_ok($$select pg_temp.push(pg_temp.castle(5, 80, '{}', pg_temp.manor(20)))$$, 'nowa cena dalej przechodzi');
reset role;

-- ---- „Odbuduj od razu” ----
-- Atak ze zniszczeniami godzinę temu, atak bez zniszczeń i atak sprzed 10 godzin. Czas ataku w ms jak w DefenseLog.
set local session_replication_role = replica;
insert into public.attacks (attacker_id, defender_id, map_seed, battle_seed, status, result, started_at, finished_at, destroyed) values
  ('00000000-0000-0000-0000-0000001424a2', '00000000-0000-0000-0000-0000001424a1', 1424, 1, 'finished', '{}', now() - interval '65 minutes', now() - interval '1 hour', '{1}'),
  ('00000000-0000-0000-0000-0000001424a2', '00000000-0000-0000-0000-0000001424a1', 1424, 2, 'finished', '{}', now() - interval '65 minutes', now() - interval '1 hour', '{}'),
  ('00000000-0000-0000-0000-0000001424a2', '00000000-0000-0000-0000-0000001424a1', 1424, 3, 'finished', '{}', now() - interval '11 hours', now() - interval '10 hours', '{1}');
set local session_replication_role = origin;
create function pg_temp.rebuilt(p_ago interval) returns jsonb language sql stable as $$
  select jsonb_build_object('ruins', jsonb_build_object('rebuilt_ms', floor(extract(epoch from now() - p_ago))::bigint * 1000))
$$;
grant execute on function pg_temp.rebuilt(interval) to authenticated;
select is(private.ruin_gold_max('00000000-0000-0000-0000-0000001424a1', '{}', pg_temp.castle(5, 0, '{}', '[]', pg_temp.rebuilt('1 hour'))),
  3::bigint, 'epoka I: 3 zł za jeden atak ze zniszczeniami, stary atak się nie liczy');
select is(private.ruin_gold_max('00000000-0000-0000-0000-0000001424a1', pg_temp.rebuilt('1 hour'), pg_temp.rebuilt('1 hour')), 0::bigint,
  'ta sama odbudowa drugi raz: zero');
select is(private.ruin_gold_max('00000000-0000-0000-0000-0000001424a1', '{}', pg_temp.rebuilt('2 hours')), 0::bigint,
  'odbudowa sprzed ataku: zero');
select is(private.ruin_gold_max('00000000-0000-0000-0000-0000001424a2', '{}', pg_temp.rebuilt('1 hour')), 0::bigint,
  'gracz, którego nikt nie zaatakował: zero');
select is(private.ruin_gold_max('00000000-0000-0000-0000-0000001424a1', '{}', '{"ruins": {"rebuilt_ms": "x"}}'), 0::bigint,
  'zły kształt: zero bez błędu');

-- zapas na ukryty spadek to 20 zł, więc 23 zł przechodzi tylko z odbudową
select pg_temp.start(pg_temp.castle(5, 100));
set local role authenticated;
select throws_ok($$select pg_temp.push(pg_temp.castle(5, 77))$$, 'PT422', 'economy_hidden', 'spadek o 23 zł bez odbudowy odrzucony');
select lives_ok($$select pg_temp.push(pg_temp.castle(5, 77, '{}', '[]', pg_temp.rebuilt('1 hour')))$$, 'spadek o 23 zł z odbudową za 3 zł przechodzi');

-- ---- uprawnienia ----
select throws_ok($$select private.gold_price_change('{}', '{}', true)$$, '42501', null, 'gracz nie woła gold_price_change');
reset role;
select ok(not has_function_privilege('authenticated', 'private.gold_price_rows(jsonb)', 'execute')
  and not has_function_privilege('authenticated', 'private.old_gold_price_ok()', 'execute')
  and not has_function_privilege('authenticated', 'private.ruin_gold_max(uuid, jsonb, jsonb)', 'execute')
  and not has_function_privilege('authenticated', 'private.start_gold_price_grace()', 'execute'), 'ani pozostałych funkcji');

select * from finish();
rollback;
