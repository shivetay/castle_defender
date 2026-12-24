-- Testy perków Mieszka I i Jana III w ataku (#1353, migracja `*_polish_perks.sql`, ADR 0238), `supabase test db` (pgTAP).
-- Kryteria: atak zapisuje wybranego władcę po obu stronach, także bez sezonu; władcę daje wybór z serwera, więc podany
-- w zapisie zamku nic nie da; Kasztelan i cofnięty władca idą bez perka, a wiking jak dotąd; gracz władcy w ataku nie zmieni.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(12);

select set_config('request.jwt.claims', '', true);
-- A Mieszko, B Jan, C Kasztelan, który podaje w zapisie Jana, D cofnięty w trakcie zamku, E Jarl
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000001353a1'), ('00000000-0000-0000-0000-0000001353b1'),
  ('00000000-0000-0000-0000-0000001353c1'), ('00000000-0000-0000-0000-0000001353d1'),
  ('00000000-0000-0000-0000-0000001353e1');
update public.players set attack_rating = 63300, defense_rating = 63300, age = 0
where id::text like '00000000-0000-0000-0000-0000001353%';
insert into public.castle_rulers (player_id, ruler) values
  ('00000000-0000-0000-0000-0000001353a1', 'mieszko'), ('00000000-0000-0000-0000-0000001353b1', 'jan'),
  ('00000000-0000-0000-0000-0000001353d1', 'kasztelan'), ('00000000-0000-0000-0000-0000001353e1', 'jarl');

create function pg_temp.castle(p_ruler text) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród', 'ruler', p_ruler),
    'grid', jsonb_build_object('buildings',
      '[[1, 5, 3, 30, 30, 2, 2], [2, 18, 3, 36, 30, 2, 2], [9, 18, 2, 50, 50, 2, 2], [3, 16, 1, 40, 30, 2, 2]]'::jsonb),
    'queue', jsonb_build_object('orders', '[]'::jsonb),
    'economy', jsonb_build_object('amounts', jsonb_build_array(1000, 1000, 1000, 0)),
    'research', jsonb_build_object('done', '["G21"]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[[1, 0, 10], [2, 0, 10]]'::jsonb))
$$;
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000001353a1', 13531, 12, pg_temp.castle('mieszko')),
  ('00000000-0000-0000-0000-0000001353b1', 13532, 12, pg_temp.castle('jan')),
  ('00000000-0000-0000-0000-0000001353c1', 13533, 12, pg_temp.castle('jan')),
  ('00000000-0000-0000-0000-0000001353d1', 13534, 12, pg_temp.castle('mieszko')),
  ('00000000-0000-0000-0000-0000001353e1', 13535, 12, pg_temp.castle('jarl'));
set local session_replication_role = origin;

select is(private.season_ruler_of(('00000000-0000-0000-0000-0000001353' || p)::uuid), r, d)
from (values ('a1', 'mieszko', 'Mieszko także bez sezonu'), ('b1', 'jan', 'Jan także bez sezonu'),
  ('c1', null, 'Jan tylko w zapisie nic nie daje'), ('d1', null, 'cofnięty władca bez perka'),
  ('e1', 'jarl', 'wiking bez zmian')) v(p, r, d);

set local role service_role;
create temp table started on commit drop as
  select * from public.begin_attack('00000000-0000-0000-0000-0000001353a1',
    '00000000-0000-0000-0000-0000001353b1', null, '[[0, 10], [0, 10]]', 1353);
select is((select a.attacker_ruler from public.attacks a where a.id = (select attack_id from started)), 'mieszko',
  'atak zapisuje Mieszka po stronie ataku');
select is((select a.defender_ruler from public.attacks a where a.id = (select attack_id from started)), 'jan',
  'atak zapisuje Jana po stronie obrony');
reset role;
select lives_ok(format($$update public.attacks set attacker_ruler = 'jan', defender_ruler = 'mieszko' where id = %L$$,
  (select attack_id from started)), 'obaj mogą być po obu stronach');
select throws_ok(format($$update public.attacks set attacker_ruler = 'krol' where id = %L$$,
  (select attack_id from started)), '23514', null, 'nieznany atakujący odrzucony');
select throws_ok(format($$update public.attacks set defender_ruler = 'krol' where id = %L$$,
  (select attack_id from started)), '23514', null, 'nieznany obrońca odrzucony');

-- ---- gracz ----
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub": "00000000-0000-0000-0000-0000001353a1", "role": "authenticated"}', true);
select throws_ok($$update public.attacks set attacker_ruler = 'jan'$$, '42501', null, 'gracz nie zmienia władcy w ataku');
select throws_ok($$select private.season_ruler_of('00000000-0000-0000-0000-0000001353b1')$$, '42501', null,
  'ani nie woła funkcji serwera');
reset role;

select * from finish();
rollback;
