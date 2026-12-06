-- Testy poprawki generała ze sklepu (#599, migracja `*_shop_general_gold.sql`), uruchamiane przez `supabase test db`.
-- Kryteria: zakup zdejmuje cenę przez łup czekający; zapis zamku po zakupie (Wieszcz w składzie, złoto bez zmian)
-- przechodzi bilans i dostaje -150 zł w `loot_applied`; wydatek na generałów nie liczy rekrutacji sklepowemu;
-- zakup bez złota po łupie czekającym odrzucony.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(8);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000599e1'),  -- gracz A: 170 złota
  ('00000000-0000-0000-0000-0000000599e2');  -- gracz B: 170 złota, ale 100 straty czeka w łupie
update public.players set attack_rating = 63410, defense_rating = 63410 where id::text like '00000000-0000-0000-0000-0000000599e%';

create function pg_temp.castle(p_gold integer, p_generals jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 1, 30, 30, 2, 2]]}'::jsonb,
    'research', '{"done": []}'::jsonb,
    'economy', jsonb_build_object('amounts', jsonb_build_array(0, 0, 0, p_gold)), 'generals', p_generals)
$$;
grant execute on function pg_temp.castle(integer, jsonb) to authenticated;
create temp table ids (name text primary key, id bigint);
grant select on ids to service_role;

-- ---- wydatek na generałów ----
select is((select gold from private.generals_change('{"roster": []}', '{"roster": [{"kind": 3, "level": 1}]}')),
  0::bigint, 'Wieszcz bez opłaty rekrutacji');
select is((select gold from private.generals_change('{"roster": []}',
    '{"roster": [{"kind": 3, "level": 2}, {"kind": 0, "level": 1}]}')),
  130::bigint, 'awans sklepowego 80 i rekrutacja zwykłego 50');

-- stan zaufany wpisany wprost: test sprawdza zakup i zapis po nim
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data, economy_credit) values
  ('00000000-0000-0000-0000-0000000599e1', 77, 12, pg_temp.castle(170, '{"roster": []}'), '{0, 0, 0, 0}'),
  ('00000000-0000-0000-0000-0000000599e2', 78, 12, pg_temp.castle(170, '{"roster": []}'), '{0, 0, 0, 0}');
set local session_replication_role = origin;
insert into public.castle_loot_pending (player_id, amounts) values ('00000000-0000-0000-0000-0000000599e2', '{0, 0, 0, -100}');
with g as (insert into public.shop_groups (name, sort_order, active) values ('Dwór', 1, true) returning id)
  insert into ids select 'g', id from g;
with x as (insert into public.shop_offers (group_id, slot, name, kind, general, price_gold, cooldown_minutes, active)
  values ((select id from ids where name = 'g'), 1, 'Wieszcz', 5, 3, 150, 60, true) returning id)
  insert into ids select 'seer', id from x;

-- ---- zakup ----
set local role service_role;
select is((select general from public.claim_offer('00000000-0000-0000-0000-0000000599e1', (select id from ids where name = 'seer'))),
  3::smallint, 'A kupuje Wieszcza');
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000599e2', (select id from ids where name = 'seer'))$$,
  'P0001', 'no_gold', 'B: 170 zł minus 100 straty czekającej to za mało');
reset role;
select is((select amounts from public.castle_loot_pending where player_id = '00000000-0000-0000-0000-0000000599e1'),
  '{0, 0, 0, -150}'::bigint[], 'cena czeka w łupie');

-- ---- zapis zamku po zakupie (tak zapisuje gra: złoto bez zmian, Wieszcz w składzie) ----
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000599e1", "role": "authenticated"}', true);
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(170, '{"roster": [{"kind": 3, "level": 1}], "attack": -1}')
  where player_id = '00000000-0000-0000-0000-0000000599e1'$$, 'zapis po zakupie przechodzi bilans');
reset role;
select is((select row(data -> 'economy' -> 'amounts' -> 3, loot_applied)::text from public.castles
    where player_id = '00000000-0000-0000-0000-0000000599e1'), '(20,"{0,0,0,-150}")',
  'serwer zdjął 150 zł i oddał zmianę w loot_applied');
select is((select data -> 'generals' -> 'roster' -> 0 ->> 'kind' from public.castles
    where player_id = '00000000-0000-0000-0000-0000000599e1'), '3', 'Wieszcz w zapisie');

select * from finish();
rollback;
