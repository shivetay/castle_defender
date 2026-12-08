-- Testy wspólnego bilansu złota generałów (#925, migracja `*_generals_gold_budget.sql`), pgTAP.
-- Kryteria: złoto z Daru władcy i od Poborcy (źródła spoza bitew) pokrywa rekrutację generała przy zapisie zamku,
-- więc generał nie odpada po cichu (wtedy bilans widział spadek złota bez wydatku, `economy_hidden`); wydatki
-- poza generałami (szybkie bitwy) zmniejszają budżet; `ruler_gold_left` to dalej `gold_budget` minus generałowie;
-- gracz nie woła nowej funkcji.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(8);

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000925a1');
update public.players set age = 0 where id = '00000000-0000-0000-0000-0000000925a1';
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000000925a1', 925, 11, '{}');

-- trzech zwykłych generałów poziomu 1: 150 złota na rekrutację
create function pg_temp.three() returns integer language sql as $$
  select jsonb_array_length(private.checked_generals('00000000-0000-0000-0000-0000000925a1',
    '{"roster": [{"kind": 0}, {"kind": 1}, {"kind": 2}], "attack": -1, "pvp_gold": 0}', 0) -> 'roster')
$$;
create function pg_temp.budget() returns bigint language sql as $$
  select private.gold_budget('00000000-0000-0000-0000-0000000925a1', 0)
$$;

select is(pg_temp.budget(), 175::bigint, 'nowy zamek: budżet to złoto startu (50 + 125)');

-- 30 szybkich ataków po 5 zł: 150 zł wydane poza generałami, zostaje 25, więc nikt nie przechodzi
insert into public.attacks (attacker_id, bot_idx, battle_seed, status, result, loot, finished_at, quick)
select '00000000-0000-0000-0000-0000000925a1', 0, g, 'finished',
  '{"won": false, "percent": 0, "stars": [false, false, false]}', array[0, 0, 0, 0], now(), true
from generate_series(1, 30) g;
select is(pg_temp.budget(), 25::bigint, 'szybkie bitwy zmniejszają budżet złota');
select is(pg_temp.three(), 0, 'bez złota na rekrutację generałowie odpadają (szybkie bitwy liczą się też tu)');

-- Dar władcy (#49): 100 zł, budżet 125, czyli dwóch generałów
insert into public.login_reward_claims (player_id, day_key, day, slot, reward)
values ('00000000-0000-0000-0000-0000000925a1', current_date, 1, 0, array[0, 0, 0, 100]);
select is(pg_temp.three(), 2, 'złoto z Daru władcy pokrywa rekrutację generała');

-- Poborca (#372): 25 zł wypłacone ze skrzyni, budżet 150, czyli trzech
insert into public.castle_tax (player_id, paid) values ('00000000-0000-0000-0000-0000000925a1', 25);
select is(pg_temp.three(), 3, 'złoto od Poborcy pokrywa rekrutację generała');

-- górna granica złota w zapisie: ten sam budżet minus generałowie (3 × 50 zł)
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000925a1',
    '{"roster": [{"kind": 0}, {"kind": 1}, {"kind": 2}]}', 0),
  pg_temp.budget() - 150, 'ruler_gold_left to gold_budget minus rekrutacja generałów');

-- zapis zamku z generałem przechodzi z całym składem (wyzwalacz woła checked_generals)
update public.castles set data = '{"generals": {"roster": [{"kind": 0}, {"kind": 1}], "attack": -1, "pvp_gold": 0}}'
where player_id = '00000000-0000-0000-0000-0000000925a1';
select is(jsonb_array_length((select c.data -> 'generals' -> 'roster' from public.castles c
    where c.player_id = '00000000-0000-0000-0000-0000000925a1')), 2,
  'zapis zamku zostawia generałów opłaconych złotem spoza bitew');

select ok(not has_function_privilege('authenticated', 'private.gold_budget(uuid, integer)', 'EXECUTE'),
  'gracz nie woła gold_budget');

select * from finish();
rollback;
