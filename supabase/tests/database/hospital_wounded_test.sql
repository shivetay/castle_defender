-- Testy Szpitala od poziomu 16 (#617, ADR 0199), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: gotowy Szpital (HOSPITAL = 63) na poziomie 16 i wyżej daje 30% rannych, najwyższy procent bez sumowania z U2;
-- Szpital 15 i plac budowy nie leczą; zły zapis budynków nie podnosi procentu; Szpitala ponad poziomem Dworu (treść
-- z wyższej epoki niż zamek) zapis zamku nie przyjmie; klient nie woła funkcji procentu. Start ataku zapisuje 30%
-- z kopii zamku na serwerze w `attacks.attacker_wounded_pct`. Testy biegną też na projekcie w chmurze, w transakcji,
-- która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(14);

create function pg_temp.castle(manor int, hospital int, done text) returns jsonb language sql as $$
  select jsonb_build_object(
    'grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, manor, 30, 30, 2, 2),
      jsonb_build_array(2, 63, hospital, 40, 40, 2, 2))),
    'research', jsonb_build_object('done', done::jsonb));
$$;

select is(private.wounded_percent(pg_temp.castle(16, 16, '["U2"]')), 30, 'Szpital 16: 30%');
select is(private.wounded_percent(pg_temp.castle(20, 20, '["U2"]')), 30, 'Szpital 20: dalej 30%, bez sumowania');
select is(private.wounded_percent(pg_temp.castle(16, 15, '["U2"]')), 10, 'Szpital 15: samo U2');
select is(private.wounded_percent(pg_temp.castle(16, 0, '["U2"]')), 10, 'plac budowy nie leczy');
select is(private.wounded_percent(pg_temp.castle(16, 16, '[]')), 30, 'Szpital nie potrzebuje U2');
select is(private.wounded_percent(pg_temp.castle(16, 15, '[]')), 0, 'bez U2 i bez Szpitala 16: 0');
select is(private.wounded_percent(
  '{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2], [2, 63, "16", 40, 40, 2, 2]]}, "research": {"done": ["U2"]}}'),
  10, 'poziom jako tekst się nie liczy');
select is(private.wounded_percent('{"grid": {"buildings": 63}, "research": {"done": ["U2"]}}'), 10,
  'zły zapis budynków: samo U2');

-- Szpital 16 przy Dworze 11 to treść z epoki wyższej niż zamek: zapis zamku go nie przyjmie
select is(private.castle_buildings_problem(pg_temp.castle(11, 16, '["U2"]')), 'building_over_manor',
  'Szpital ponad poziomem Dworu odrzucony');

select ok(not has_function_privilege('authenticated', 'private.wounded_percent(jsonb)', 'execute'),
  'zalogowany gracz nie woła procentu rannych');
select ok(not has_function_privilege('anon', 'private.wounded_percent(jsonb)', 'execute'),
  'anonim nie woła procentu rannych');
select ok(has_function_privilege('service_role', 'private.wounded_percent(jsonb)', 'execute'),
  'serwer woła procent rannych');

-- ---- start ataku: procent z kopii zamku na serwerze ----
-- Zamek epoki III jak w `medic_tent_test.sql` (przechodzi zapis), z A12 i jego wymaganiami (przejście III → IV), potem
-- serwer ustawia mu bez wyzwalaczy Dwór i Szpital 16.
create function pg_temp.full(manor int, hospital int) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Szpital'),
    'grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, manor, 30, 30, 2, 2), jsonb_build_array(2, 63, hospital, 10, 10, 2, 2))
      || '[[3, 18, 5, 14, 10, 2, 2], [4, 16, 5, 18, 10, 2, 2]]'::jsonb),
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'queue', jsonb_build_object('orders', '[]'::jsonb),
    'research', jsonb_build_object('done',
      '["O1", "G1", "G4", "G6", "A1", "A2", "A6", "A7", "A9", "A12", "A43", "G18", "G19", "G30", "G31", "U1", "U2", "U3", "U13", "U7",
        "G2", "G20"]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[[1, 0, 10], [2, 0, 10]]'::jsonb, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts', to_jsonb(array(select 0 from generate_series(0, 43)))))
$$;
-- Bilans surowców ma własny test (`economy_growth_test.sql`); tu zapis dostaje kredyt bez limitu.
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

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000617a1');
update public.players set created_at = now() - interval '200 days', age = 2, attack_rating = 64617, defense_rating = 64617
  where id = '00000000-0000-0000-0000-0000000617a1';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000617a1', 617, 8, pg_temp.full(11, 11));
-- serwer ustawia zamek bez wyzwalaczy (stan zaufany): Dwór IV.1 i Szpital 16
select set_config('session_replication_role', 'replica', true);
update public.castles set data = pg_temp.full(16, 16) where player_id = '00000000-0000-0000-0000-0000000617a1';
update public.players set age = 3 where id = '00000000-0000-0000-0000-0000000617a1';
select set_config('session_replication_role', 'origin', true);

delete from private.attack_verifications;
update private.settings set value = 'shadow' where key in ('verification_mode', 'bot_verification_mode');
update private.settings set value = '501' where key = 'army_losses_min_sim';
create temp table runs (attack_id uuid) on commit drop;
create function pg_temp.bot() returns text language plpgsql as $$
declare
  v uuid;
begin
  select attack_id into v from public.begin_bot_attack('00000000-0000-0000-0000-0000000617a1', 0::smallint, '[[0, 10], [0, 10]]',
    6170, '[{"squad": 1, "manoeuvre": 0, "target": [-1, -1], "waypoints": [], "start": 0, "start_value": 0, "retreat": 0, "flank_left": true}]',
    null, 501);
  insert into runs values (v);
  return 'ok';
exception when others then
  return sqlerrm;
end;
$$;

select is(pg_temp.bot(), 'ok', 'atak na zamek-bota startuje');
select is((select a.attacker_wounded_pct from public.attacks a join runs r on r.attack_id = a.id), 30::smallint,
  'Szpital 16 z kopii zamku na serwerze: 30%');

select * from finish();
rollback;
