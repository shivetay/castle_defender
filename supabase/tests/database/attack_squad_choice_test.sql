-- Testy przypisania oddziałów ataku przy wyborze składu (#653, #659, ADR 0063), uruchamiane przez
-- `supabase test db` (pgTAP). Kryteria: wpis armii [rodzaj, liczba] dostaje pierwszy wolny oddział tego rodzaju
-- i tej samej liczby (oddział pominięty przez gracza nie dostaje strat), a bez takiego oddziału pierwszy wolny
-- oddział tego rodzaju jak dotąd; garnizon Dworu nigdy.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(6);

-- Ranking w paśmie 65 300 (bez prawdziwych graczy), bo testy biegną też na projekcie w chmurze, w transakcji,
-- która się cofa.
create temp table test_ids (id uuid primary key) on commit drop;
insert into test_ids values ('00000000-0000-0000-0000-0000000653a1');
insert into auth.users (id) select id from test_ids;
update public.players set attack_rating = 65300, defense_rating = 65300, age = 0 where id in (select id from test_ids);
update private.settings set value = 'shadow' where key in ('verification_mode', 'bot_verification_mode');

-- toporniki: 1 i 2 po 10, 3 to 5 jednostek, 4 (10) to garnizon Dworu (zadanie 6)
insert into public.castles (player_id, map_seed, save_version, data)
select t.id, 6530, 8, jsonb_build_object(
  'profile', jsonb_build_object('castle_name', 'Gród'),
  'grid', jsonb_build_object('buildings', '[[1, 5, 3, 30, 30, 2, 2], [2, 18, 3, 36, 30, 2, 2], [9, 18, 2, 50, 50, 2, 2], [3, 16, 1, 40, 30, 2, 2]]'::jsonb),
  'economy', jsonb_build_object('amounts', jsonb_build_array(1000, 1000, 1000, 100)),
  'research', jsonb_build_object('done', '["A1", "A2", "G18", "G19", "A43", "A7"]'::jsonb),
  'recruitment', jsonb_build_object('squads', '[[1, 0, 10], [2, 0, 10], [3, 0, 5], [4, 0, 10]]'::jsonb),
  'defense', jsonb_build_object('orders', '[[4, 6, 30, 30, []]]'::jsonb))
from test_ids t;

create temp table plan_ok (v jsonb) on commit drop;
insert into plan_ok values ('[{"squad": 1, "manoeuvre": 0, "target": [-1, -1], "waypoints": [], "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]');
grant select on plan_ok to service_role;

-- start wyprawy na bota z armią `army` i id oddziałów zapisane przy ataku; poprzednie ataki odsuwamy w czasie,
-- żeby limit startów nie blokował kolejnego
create function pg_temp.squads_for(n int, army text) returns integer[] language plpgsql as $$
declare
  v uuid;
  r integer[];
begin
  update public.attacks set started_at = started_at - interval '11 minutes'
  where attacker_id = '00000000-0000-0000-0000-0000000653a1';
  select attack_id into v from public.begin_bot_attack('00000000-0000-0000-0000-0000000653a1', 0::smallint,
    army::jsonb, 6530 + n, (select p.v from plan_ok p), null, 501);
  select attacker_squads into r from public.attacks where id = v;
  return r;
end;
$$;
grant execute on function pg_temp.squads_for(int, text) to service_role;

set local role service_role;
select is(pg_temp.squads_for(1, '[[0, 5]]'), array[3], 'same 5 toporników: oddział 3, nie pierwszy oddział rodzaju');
select is(pg_temp.squads_for(2, '[[0, 10], [0, 5]]'), array[1, 3], '10 i 5: oddziały 1 i 3, oddział 2 w domu');
select is(pg_temp.squads_for(3, '[[0, 10], [0, 10]]'), array[1, 2], 'dwa takie same: pierwsze w kolejności zamku');
select is(pg_temp.squads_for(4, '[[0, 5], [0, 10]]'), array[3, 1], 'każdy wpis po swojej liczbie');
select is(pg_temp.squads_for(5, '[[0, 7]]'), array[1], 'bez oddziału tej liczby: pierwszy oddział rodzaju');
select is(pg_temp.squads_for(6, '[[0, 10], [0, 10], [0, 5]]'), array[1, 2, 3], 'garnizon 4 nie idzie do ataku');
reset role;

select * from finish();
rollback;
