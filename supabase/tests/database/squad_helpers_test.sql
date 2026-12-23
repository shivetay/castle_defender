-- Testy pomocników oddziałów (#1343, ADR 0234, migracja `*_squad_helpers.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: Drabiniarz (21), Cyrulik (43), Cieśla (20), Kopacz (12), Kot (22) i Dobosz (62) stoją w armii po 1 zaraz za
-- oddziałem, do którego pasują, najwyżej 4 na falę (2 Doboszów), poza limitem oddziałów; inaczej `bad_army`. Starsza symulacja
-- (poniżej 3000) ma z tych jednostek zwykłe oddziały. Kilku pomocników schodzi z jednego oddziału zamku, a polegli się w nim
-- sumują. Pomocnik nie ma rozkazu (`bad_plan`), a gracz nie woła żadnej z funkcji. Te same reguły liczy
-- `tests/test_squad_helpers.gd`. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(49);

-- ---- kto komu pomaga ----
select ok(private.helper_fits(21, 0) and private.helper_fits(21, 17), 'Drabiniarz przy toporniku i halabardniku');
select ok(not private.helper_fits(21, 2) and not private.helper_fits(21, 11), 'Drabiniarz nie przy łuczniku i taranie');
select ok(private.helper_fits(22, 11) and not private.helper_fits(22, 0), 'Kot przy taranie, nie przy toporniku');
select ok(private.helper_fits(43, 2) and private.helper_fits(20, 4) and private.helper_fits(12, 0), 'Cyrulik, Cieśla i Kopacz przy ludziach');
select ok(not private.helper_fits(43, 11) and not private.helper_fits(20, 11), 'Cyrulik i Cieśla nie przy taranie');
select ok(not private.helper_fits(43, 20) and not private.helper_fits(22, 20), 'pomocnik nie ma pomocnika');
select ok(not private.helper_fits(4, 0), 'Żagwiarz nie jest pomocnikiem');
select ok(not private.helper_fits(20, null), 'pomocnik nie stoi na początku fali');

-- ---- armia ----
-- badania epoki III z Drabiniarzem, taranem, Kotem i Cyrulikiem, ze wszystkimi wymaganiami z drzewka
create function pg_temp.done(p_codes text[]) returns jsonb language sql as $$
  with recursive need(code) as (
    select unnest(p_codes)
    union
    select r.v from need n, jsonb_array_elements_text(private.tech_tree() -> n.code -> 1) r(v))
  select jsonb_agg(code order by code collate "C") from need
$$;
insert into auth.users (id) values ('00000000-0000-0000-0000-0000001343a1');
select set_config('session_replication_role', 'replica', true);
update public.players set age = 2, created_at = now() - interval '900 days' where id = '00000000-0000-0000-0000-0000001343a1';
-- epoka III (limit 7): 20 oddziałów po 3 toporników, taran, 4 Cieśli w jednym oddziale, 2 oddziały Drabiniarzy (3 i 1), Kot
-- i 2 Cyrulików. Zapis serwera, bez wyzwalaczy.
insert into public.castles (player_id, map_seed, save_version, data)
select '00000000-0000-0000-0000-0000001343a1', 13431, 8, jsonb_build_object(
  'grid', '{"buildings": [[1, 5, 15, 30, 30, 2, 2], [2, 18, 15, 36, 30, 2, 2], [3, 16, 15, 40, 30, 2, 2]]}'::jsonb,
  'research', jsonb_build_object('done', pg_temp.done('{O1, G1, A7, G30, G6, G31, A5, A6, U13}')),
  'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
  'recruitment', jsonb_build_object('squads',
    (select jsonb_agg(jsonb_build_array(i, 0, 3) order by i) from generate_series(1, 20) i)
    || '[[31, 11, 1], [32, 20, 4], [33, 21, 3], [34, 21, 1], [35, 22, 1], [36, 43, 2]]'::jsonb));
select set_config('session_replication_role', 'origin', true);
select is((select private.castle_resources_problem(c.player_id, c.data, c.ruler_perk_paid) from public.castles c
  where c.player_id = '00000000-0000-0000-0000-0000001343a1'), null, 'zamek testu jest poprawny');

-- armia z napisu: `t` topornik, `r` taran, `c` Cieśla, `l` Drabiniarz, `k` Kot, `m` Cyrulik, `C` 2 Cieśli w jednym wpisie
create function pg_temp.squads(p text) returns jsonb language sql as $$
  select jsonb_agg((case c when 't' then '[0, 1]' when 'r' then '[11, 1]' when 'c' then '[20, 1]' when 'l' then '[21, 1]'
    when 'k' then '[22, 1]' when 'm' then '[43, 1]' else '[20, 2]' end)::jsonb order by i)
  from regexp_split_to_table(p, '') with ordinality as s(c, i)
$$;
create function pg_temp.start(p_army text, p_front int, p_sizes smallint[]) returns text language plpgsql as $$
begin
  update public.attacks set started_at = started_at - interval '11 minutes' where attacker_id = '00000000-0000-0000-0000-0000001343a1';
  perform * from public.begin_attack('00000000-0000-0000-0000-0000001343a1', null, 0::smallint, pg_temp.squads(p_army), 1343,
    p_front::smallint, null, p_sizes);
  return 'ok';
exception when others then
  return sqlerrm;
end;
$$;
-- wersja symulacji trafia do ostatniego ataku (jak w launch_attack)
create function pg_temp.sim(p_sim int) returns text language plpgsql as $$
begin
  update public.attacks set sim_version = p_sim where id = (select a.id from public.attacks a
    where a.attacker_id = '00000000-0000-0000-0000-0000001343a1' order by a.started_at desc limit 1);
  return 'ok';
exception when others then
  return sqlerrm;
end;
$$;
create function pg_temp.last_squads() returns integer[] language sql as $$
  select a.attacker_squads from public.attacks a where a.attacker_id = '00000000-0000-0000-0000-0000001343a1' order by a.started_at desc limit 1
$$;
grant execute on function pg_temp.squads(text), pg_temp.start(text, int, smallint[]), pg_temp.sim(int) to service_role;

set local role service_role;
select is(pg_temp.start('tctctltmttt', null, null), 'ok', '7 oddziałów i 4 pomocników w fali');
select is(pg_temp.sim(3000), 'ok', 'symulacja 3000 zna ten układ');
select is(pg_temp.start('tctctltmttt', null, null), 'ok', 'ten sam układ jeszcze raz');
select is(pg_temp.sim(2999), 'bad_army', 'starsza gra nie ominie limitu oddziałów pomocnikami');
select is(pg_temp.start('tctctltmttt', null, null), 'ok', 'i jeszcze raz');
select is(pg_temp.sim(null), 'bad_army', 'zapis bez wersji symulacji liczy się jak starsza gra');
select is(pg_temp.start('tctctctctmtt', null, null), 'bad_army', '5 pomocników w fali');
select is(pg_temp.start('tctctltmtttt', null, null), 'bad_army', '8 oddziałów w epoce III');
select is(pg_temp.start('tctctltmttttctcttttt', 11, null), 'ok', 'dwie fale, w każdej swoi pomocnicy');
select is((select a.attacker_front from public.attacks a where a.attacker_id = '00000000-0000-0000-0000-0000001343a1' order by a.started_at desc limit 1),
  11::smallint, '1. fala z 11 wpisami zapisana');
select is(pg_temp.start('rk', null, null), 'ok', 'Kot przy taranie');
select is(pg_temp.sim(3000), 'ok', 'Kot przy taranie w symulacji 3000');
select is(pg_temp.start('tctctctctc', null, null), 'bad_army', '5 Cieśli w jednej fali');
select is(pg_temp.start('tctctttctct', 6, null), 'ok', '4 Cieśli z jednego oddziału w dwóch falach');
select is(pg_temp.start('tctctttctctc', 6, null), 'army_not_owned', '5 Cieśli przy 4 w zamku');

-- układ starszej gry: te jednostki jako zwykłe oddziały
select is(pg_temp.start('Ct', null, null), 'ok', 'oddział 2 Cieśli: start przyjmuje, wersji jeszcze nie zna');
select is(pg_temp.sim(3000), 'bad_army', 'nowa gra nie wyśle oddziału Cieśli');
select is(pg_temp.start('Ct', null, null), 'ok', 'ten sam układ jeszcze raz');
select is(pg_temp.sim(2900), 'ok', 'starsza gra dalej może');
select is(pg_temp.start('tcc', null, null), 'ok', 'dwóch Cieśli po toporniku: tylko układ starszej gry');
select is(pg_temp.sim(3000), 'bad_army', 'dwóch pomocników przy jednym oddziale');
select is(pg_temp.start('lt', null, null), 'ok', 'Drabiniarz na początku fali: tylko układ starszej gry');
select is(pg_temp.sim(3000), 'bad_army', 'pomocnik na początku fali');
select is(pg_temp.start('rl', null, null), 'ok', 'Drabiniarz za taranem: tylko układ starszej gry');
select is(pg_temp.sim(3000), 'bad_army', 'Drabiniarz nie pasuje do tarana');
select is(pg_temp.start('tcctctcttm', null, null), 'bad_army', 'ani nowy, ani stary układ');
reset role;

-- ---- oddziały zamku za wpisami armii ----
select is(pg_temp.start('tctctltl', null, null), 'ok', '2 Cieśli i 2 Drabiniarzy');
select is(pg_temp.last_squads(), array[1, 32, 2, 32, 3, 34, 4, 33],
  'Cieśle z oddziału 32, Drabiniarz najpierw z jednoosobowego 34, potem z 33');

-- ---- straty: polegli z jednego oddziału się sumują ----
create temp table hit on commit drop as
  select a.id from public.attacks a where a.attacker_id = '00000000-0000-0000-0000-0000001343a1' order by a.started_at desc limit 1;
update public.attacks set server_losses = true, sim_version = 3000 where id = (select id from hit);
update public.attacks set claimed_result = '{"won": false, "survivors": [1, 0, 0, 0, 1, 1, 1, 0]}', attacker_wounded_pct = 0,
  outcome_applied_at = now() where id = (select id from hit);
select is((select jsonb_agg(jsonb_build_array(squad_id, fallen) order by squad_id) from private.castle_army_pending
    where attack_id = (select id from hit)),
  '[[1, 0], [2, 1], [3, 0], [4, 0], [32, 2], [33, 1], [34, 0]]'::jsonb, 'obaj polegli Cieśle schodzą z oddziału 32');

-- ---- capacity łupu ----
create function pg_temp.cap(p_army jsonb, p_sim int) returns bigint language sql as $$
  select private.attack_field_capacity(jsonb_populate_record(null::public.attacks,
      jsonb_build_object('attacker_army', p_army, 'attacker_squad_limit', 2, 'sim_version', p_sim)),
    (select jsonb_agg(x -> 1) from jsonb_array_elements(p_army) x))
$$;
select is(pg_temp.cap(pg_temp.squads('tctct'), 3000), (2 * private.unit_carry(0) + 2 * private.unit_carry(20))::bigint,
  '2 oddziały w limicie i obaj pomocnicy');
select is(pg_temp.cap(pg_temp.squads('tctct'), 2900), (2 * greatest(private.unit_carry(0), private.unit_carry(20)))::bigint,
  'starsza gra: pomocnicy to zwykłe oddziały w limicie');

-- ---- rozkazy ----
create function pg_temp.order_for(p_squad int, p_sim int) returns text language plpgsql as $$
begin
  insert into public.attacks (attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, sim_version, orders)
  values ('00000000-0000-0000-0000-0000001343a1', 0, 1, 1, 'abandoned', '[[0, 3], [20, 1]]', p_sim, jsonb_build_array(jsonb_build_object(
    'squad', p_squad, 'manoeuvre', 0, 'target', '[-1, -1]'::jsonb, 'waypoints', '[]'::jsonb, 'start', 0, 'start_value', 0, 'retreat', 0,
    'flank_left', true)));
  return 'ok';
exception when others then
  return sqlerrm;
end;
$$;
select is(pg_temp.order_for(1, 3000), 'ok', 'rozkaz oddziału przechodzi');
select is(pg_temp.order_for(2, 3000), 'bad_plan', 'rozkaz pomocnika odrzucony');
select is(pg_temp.order_for(2, 2900), 'ok', 'w starszej grze Cieśla ma rozkaz');

-- ---- gracz nie woła funkcji serwera ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001343a1", "role": "authenticated"}', true);
select throws_ok($$select private.helper_units()$$, '42501', null, 'gracz nie wywoła helper_units');
select throws_ok($$select private.helper_fits(20, 0)$$, '42501', null, 'gracz nie wywoła helper_fits');
select throws_ok($$select private.army_layout_ok('[]', '{1}', 8, 3000)$$, '42501', null, 'gracz nie wywoła army_layout_ok');
select throws_ok($$select private.army_wave_sizes(1, null, null)$$, '42501', null, 'gracz nie wywoła army_wave_sizes');
select throws_ok($$select private.attacks_check_helpers()$$, '42501', null, 'gracz nie wywoła funkcji wyzwalacza');
reset role;
set local role anon;
select throws_ok($$select private.army_layout_ok('[]', '{1}', 8, 3000)$$, '42501', null, 'anon nie wywoła army_layout_ok');
reset role;

select * from finish();
rollback;
