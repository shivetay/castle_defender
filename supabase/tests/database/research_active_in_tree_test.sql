-- Kod spoza drzewka nie przejdzie w żadnym miejscu badań (migracja `*_research_active_in_tree.sql`): zbadane,
-- pierwszy i drugi slot, kolejka. Przykładem jest usunięta S8. Gracz zapisuje własny zamek jako `authenticated`.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa: liczą tylko swoje konto.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(7);

create function pg_temp.economy_free() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' and tg_when = 'BEFORE' then
    new.economy_credit := '{1000000000, 1000000000, 1000000000, 1000000000}';
    return new;
  end if;
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set economy_credit = '{1000000000, 1000000000, 1000000000, 1000000000}',
    hide_credit = '{1000000000, 1000000000, 1000000000, 1000000000}' where player_id = new.player_id;
  perform set_config('session_replication_role', 'origin', true);
  return null;
end;
$$;
create trigger castles_economy_free before insert on public.castles
  for each row execute function pg_temp.economy_free();
create trigger castles_economy_free_after after insert or update of data on public.castles
  for each row execute function pg_temp.economy_free();

-- Zamek z Dworem III.5 (z technologiami przejścia, inaczej `research_age`), U10 (dwa badania naraz) i polami `p_slots`.
create function pg_temp.castle(p_slots text) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, 15, 30, 30, 2, 2))),
    'research', '{"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "G30", "G31", "S1", "U1", "U4", "U6", "U10"]}'::jsonb || p_slots::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb)
$$;

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000a5901');
update public.players set created_at = now() - interval '60 days' where id = '00000000-0000-0000-0000-0000000a5901';

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a5901", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a5901', 81, 8, pg_temp.castle('{}'))$$, 'gracz zakłada zamek');
select throws_ok($$update public.castles set data = pg_temp.castle('{"active": {"code": "S8"}}')
  where player_id = '00000000-0000-0000-0000-0000000a5901'$$, 'PT422', 'bad_research_active', 'S8 w pierwszym slocie');
select throws_ok($$update public.castles set data = pg_temp.castle('{"active": {"code": "Z99"}}')
  where player_id = '00000000-0000-0000-0000-0000000a5901'$$, 'PT422', 'bad_research_active', 'zmyślony kod w pierwszym slocie');
select throws_ok($$update public.castles set data = pg_temp.castle('{"active": {"code": "A1"}, "active2": {"code": "S8"}}')
  where player_id = '00000000-0000-0000-0000-0000000a5901'$$, 'PT422', 'bad_research_active', 'S8 w drugim slocie');
select throws_ok($$update public.castles set data = pg_temp.castle('{"active": {"code": "A1"}, "queue": ["S8"]}')
  where player_id = '00000000-0000-0000-0000-0000000a5901'$$, 'PT422', 'bad_research_queue', 'S8 w kolejce');
select throws_ok($$update public.castles set data = jsonb_set(pg_temp.castle('{}'), '{research,done}', '["S1", "S8"]')
  where player_id = '00000000-0000-0000-0000-0000000a5901'$$, 'PT422', 'bad_research', 'S8 w zbadanych');
select lives_ok($$update public.castles set data = pg_temp.castle('{"active": {"code": "A1"}}')
  where player_id = '00000000-0000-0000-0000-0000000a5901'$$, 'technologia z drzewka w pierwszym slocie przechodzi');
reset role;

select * from finish();
rollback;
