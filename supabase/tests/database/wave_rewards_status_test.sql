-- Testy licznika nagród za fale Oblężenia (#1156, ADR 0104), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: 0/5, 3/5 i 5/5 z czasem do następnej nagrody, fale bez nagrody i starsze niż 24 h się nie liczą, licznik
-- zgadza się z `begin_wave`, gracz widzi tylko swoje fale i tylko kolumny licznika, anon nie ma dostępu.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(16);

insert into auth.users (id) values ('00000000-0000-0000-0000-0000001156a1'), ('00000000-0000-0000-0000-0000001156b1');

create function pg_temp.act_as(p_player uuid) returns void language sql as $$
  select set_config('request.jwt.claims', case when p_player is null then ''
    else json_build_object('sub', p_player, 'role', 'authenticated')::text end, true)
$$;

-- Nagrodzona fala gracza A zakończona `p_ago` temu.
create function pg_temp.rewarded(p_ago interval) returns void language sql as $$
  insert into public.pve_wave_runs (player_id, wave, status, reward, reward_wave, started_at, finished_at)
  values ('00000000-0000-0000-0000-0000001156a1', 5, 'won', '{1, 1, 1, 0}', 5, now() - p_ago - interval '1 minute', now() - p_ago)
$$;

-- ---- 0/5 ----
select pg_temp.act_as('00000000-0000-0000-0000-0000001156a1');
set local role authenticated;
select results_eq($$select used, daily_limit, next_in_s from public.wave_rewards_status()$$,
  $$values (0, 5, null::integer)$$, 'bez fal: 0/5');
reset role;

-- ---- 3/5; przegrana, samouczek i fala sprzed ponad doby się nie liczą ----
select pg_temp.rewarded(interval '20 hours');
select pg_temp.rewarded(interval '10 hours');
select pg_temp.rewarded(interval '1 hour');
select pg_temp.rewarded(interval '25 hours');
insert into public.pve_wave_runs (player_id, wave, status, reward, started_at, finished_at) values
  ('00000000-0000-0000-0000-0000001156a1', 4, 'won', '{1, 1, 1, 1}', now() - interval '2 hours', now() - interval '2 hours'),
  ('00000000-0000-0000-0000-0000001156a1', 8, 'lost', '{0, 0, 0, 0}', now() - interval '2 hours', now() - interval '2 hours');
set local role authenticated;
select results_eq($$select used, daily_limit, next_in_s from public.wave_rewards_status()$$,
  $$values (3, 5, null::integer)$$, '3/5: tylko nagrodzone z ostatnich 24 h');
reset role;

-- ---- 5/5: następna nagroda 24 h po najstarszej z pięciu ----
select pg_temp.rewarded(interval '30 minutes');
select pg_temp.rewarded(interval '10 minutes');
set local role authenticated;
select results_eq($$select used, daily_limit, next_in_s from public.wave_rewards_status()$$,
  $$values (5, 5, 4 * 3600)$$, '5/5: następna za 4 h');

-- ---- uprawnienia gracza ----
select is((select count(reward_wave)::integer from public.pve_wave_runs), 6, 'gracz widzi swoje fale');
select throws_ok($$select reward from public.pve_wave_runs$$, '42501', null, 'bez pozostałych kolumn');
select throws_ok($$select * from public.pve_wave_runs$$, '42501', null, 'bez całych wierszy');
select throws_ok($$update public.pve_wave_runs set finished_at = now() - interval '2 days'$$, '42501', null,
  'gracz nie przesunie swoich fal');
select throws_ok($$delete from public.pve_wave_runs$$, '42501', null, 'gracz nie skasuje swoich fal');
select throws_ok($$insert into public.pve_wave_runs (player_id, reward_wave) values ('00000000-0000-0000-0000-0000001156a1', 5)$$,
  '42501', null, 'gracz nie dopisze fali');
reset role;

select pg_temp.act_as('00000000-0000-0000-0000-0000001156b1');
set local role authenticated;
select is((select count(player_id)::integer from public.pve_wave_runs), 0, 'obcy gracz nie widzi cudzych fal');
select results_eq($$select used, daily_limit, next_in_s from public.wave_rewards_status()$$,
  $$values (0, 5, null::integer)$$, 'obcy gracz ma własny licznik');
reset role;

select pg_temp.act_as(null);
set local role anon;
select throws_ok($$select player_id from public.pve_wave_runs$$, '42501', null, 'anon nie czyta fal');
select throws_ok($$select * from public.wave_rewards_status()$$, '42501', null, 'anon nie woła licznika');
reset role;

-- ---- licznik zgadza się z limitem przy starcie fali ----
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000001156a1', 1, 12, '{"profile": {"castle_name": "Gród"}}');
set local role service_role;
select throws_ok($$select * from public.begin_wave('00000000-0000-0000-0000-0000001156a1', 20)$$, 'P0001',
  'wave_daily_limit', 'przy 5/5 fala nie startuje');
reset role;
update public.pve_wave_runs set finished_at = now() - interval '24 hours'
where player_id = '00000000-0000-0000-0000-0000001156a1' and finished_at = now() - interval '20 hours';
select pg_temp.act_as('00000000-0000-0000-0000-0000001156a1');
set local role authenticated;
select results_eq($$select used, daily_limit, next_in_s from public.wave_rewards_status()$$,
  $$values (4, 5, null::integer)$$, 'równo po 24 h wraca jedna nagroda');
reset role;
select pg_temp.act_as(null);
set local role service_role;
select lives_ok($$select * from public.begin_wave('00000000-0000-0000-0000-0000001156a1', 20)$$, 'i fala znowu startuje');
reset role;

select * from finish();
rollback;
