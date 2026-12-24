-- Testy perków generałów według tematu i płatnej zmiany perka (#1184, ADR 0178, migracja `*_general_perk_themes.sql`),
-- uruchamiane przez `supabase test db`.
-- Kryteria: perk spoza listy rodzaju odpada (a dawny wspólny dopiero, gdy `min_code` nie wpuszcza starej gry); zmiana
-- kosztuje 50 złota, także kilka między zapisami; perka nie da się zdjąć za darmo; perk spoza tematu wymienia się za darmo.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(24);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000001184a1'), ('00000000-0000-0000-0000-0000001184b1');
update public.players set attack_rating = 63840, defense_rating = 63840, age = 0
where id in ('00000000-0000-0000-0000-0000001184a1', '00000000-0000-0000-0000-0000001184b1');

create function pg_temp.change(p_old text, p_new text) returns text language sql as $$
  select row(c.dropped, c.gold, c.restored)::text from private.generals_change(p_old::jsonb, p_new::jsonb) c
$$;
-- zamek epoki II (Dwór poz. 6 i badania O1, G1, A7)
create function pg_temp.castle(p_gold integer, p_generals jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 6, 30, 30, 4, 4]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "A7"]}'::jsonb,
    'economy', jsonb_build_object('amounts', jsonb_build_array(0, 0, 0, p_gold)), 'generals', p_generals)
$$;
grant execute on function pg_temp.castle(integer, jsonb) to authenticated;

-- ---- listy perków ----
select is((select count(*)::integer from private.general_kind_perks()), private.general_max() + 1, 'lista każdego rodzaju');
select ok(not exists (select 1 from private.general_kind_perks() k cross join unnest(k.perks) p
    where private.general_perk_age(p) > 5), 'każdy perk z listy jest w katalogu, z epok I-VI');
select ok(private.general_perk_fits(0, 4), 'Wódz: Zaprawieni');
select ok(not private.general_perk_fits(0, 0), 'Wódz: bez Szybkiego marszu');
select ok(not private.general_perk_fits(0, null), 'brak perka to nie perk');
select ok(private.general_perk_accepted(0, 0), 'stara gra: dawny wspólny perk przyjęty');
select ok(not private.general_perk_accepted(0, 5), 'nowy perk innego tematu nigdy');

-- ---- generał ataku ----
select is(private.castle_general(pg_temp.castle(0, '{"roster": [{"kind": 0, "level": 3, "perk": 5}]}'), 0),
  '{"kind": 0, "level": 3, "perk": -1}'::jsonb, 'Wódz z Pościgiem idzie do ataku bez perka');
select is(private.castle_general(pg_temp.castle(0, '{"roster": [{"kind": 1, "level": 3, "perk": 5}]}'), 1),
  '{"kind": 1, "level": 3, "perk": 5}'::jsonb, 'Łowczy z Pościgiem');

-- ---- różnica zapisów ----
select is(pg_temp.change('{"roster": [{"kind": 0, "level": 3, "perk": -1}]}', '{"roster": [{"kind": 0, "level": 3, "perk": 4}]}'),
  '("{0,0,0,0}",0,0)', 'pierwszy wybór za darmo');
select is(pg_temp.change('{"roster": [{"kind": 0, "level": 3, "perk": 4}]}', '{"roster": [{"kind": 0, "level": 3, "perk": 1}]}'),
  '("{0,0,0,0}",0,1)', 'zmiana bez licznika i tak się liczy');
select is(pg_temp.change('{"roster": [{"kind": 0, "level": 3, "perk": 4}]}',
    '{"roster": [{"kind": 0, "level": 3, "perk": 1}], "perk_changes": 1}'), '("{0,0,0,0}",0,1)', 'ta sama zmiana z licznikiem raz');
select is(pg_temp.change('{"roster": [{"kind": 0, "level": 3, "perk": 4}], "perk_changes": 1}',
    '{"roster": [{"kind": 0, "level": 3, "perk": 4}], "perk_changes": 3}'), '("{0,0,0,0}",0,2)',
  'tam i z powrotem bez sieci: dwie opłaty');
select is(pg_temp.change('{"roster": [{"kind": 0, "level": 3, "perk": 0}]}', '{"roster": [{"kind": 0, "level": 3, "perk": 4}]}'),
  '("{0,0,0,0}",0,0)', 'perk spoza tematu wymieniony za darmo');

-- ---- zapis zamku ----
-- 8 ataków na gracza po 100 złota: pokrycie poziomu 3 (jak w general_budget_test.sql)
insert into public.attacks (attacker_id, defender_id, battle_seed, status, result, loot, finished_at, castle_snapshot,
  defense_snapshot)
select '00000000-0000-0000-0000-0000001184a1', '00000000-0000-0000-0000-0000001184b1', 100 + g, 'finished',
  '{"won": true, "percent": 60, "stars": [false, true, true]}', array[0, 0, 0, 100], now(), '{}', '{}'
from generate_series(1, 8) g;
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data, economy_credit) values
  ('00000000-0000-0000-0000-0000001184a1', 91, 12,
    pg_temp.castle(400, '{"roster": [{"kind": 0, "level": 3, "xp": 0, "perk": 4}], "attack": 0}'), '{0, 0, 0, 0}');
set local session_replication_role = origin;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001184a1", "role": "authenticated"}', true);

set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle(400,
    '{"roster": [{"kind": 0, "level": 3, "xp": 0, "perk": 1}], "attack": 0}')
  where player_id = '00000000-0000-0000-0000-0000001184a1'$$, 'PT422', 'economy_too_fast', 'zmiana perka bez 50 złota odrzucona');
select lives_ok($$update public.castles set data = pg_temp.castle(350,
    '{"roster": [{"kind": 0, "level": 3, "xp": 0, "perk": 1}], "attack": 0, "perk_changes": 1}')
  where player_id = '00000000-0000-0000-0000-0000001184a1'$$, 'zmiana perka za 50 złota');
select lives_ok($$update public.castles set data = pg_temp.castle(350,
    '{"roster": [{"kind": 0, "level": 3, "xp": 0, "perk": 1}], "attack": 0, "perk_changes": 1}')
  where player_id = '00000000-0000-0000-0000-0000001184a1'$$, 'kolejny zapis bez zmian nie płaci drugi raz');
select lives_ok($$update public.castles set data = pg_temp.castle(150,
    '{"roster": [{"kind": 0, "level": 3, "xp": 0, "perk": 1}], "attack": 0, "perk_changes": 5}')
  where player_id = '00000000-0000-0000-0000-0000001184a1'$$, 'cztery zmiany między zapisami: spadek o 200 złota przechodzi');
select lives_ok($$update public.castles set data = pg_temp.castle(150,
    '{"roster": [{"kind": 0, "level": 3, "xp": 0, "perk": -1}], "attack": 0}')
  where player_id = '00000000-0000-0000-0000-0000001184a1'$$, 'zapis bez perka');
reset role;
select is((select data -> 'generals' from public.castles where player_id = '00000000-0000-0000-0000-0000001184a1'),
  '{"roster": [{"kind": 0, "level": 3, "xp": 0, "perk": 1}], "attack": 0, "pvp_gold": 0, "perk_changes": 5}'::jsonb,
  'perk i licznik zostają: nie da się ich zgubić, żeby wybrać za darmo');
select is((select generals_restored from public.castles where player_id = '00000000-0000-0000-0000-0000001184a1')::integer, 5,
  'pięć płatnych zmian w liczniku serwera');
select is(private.checked_generals('00000000-0000-0000-0000-0000001184a1',
    '{"roster": [{"kind": 0, "level": 3, "perk": 5}]}', 1) -> 'roster' -> 0 -> 'perk', '1'::jsonb,
  'perk innego tematu odrzucony, zostaje wybrany');

-- ---- po odcięciu starej gry ----
update public.client_versions set min_code = 2500, recommended_code = 2500;
select ok(not private.general_perk_accepted(0, 0), 'dawny wspólny perk już nie przechodzi');
select is(private.castle_general(pg_temp.castle(0, '{"roster": [{"kind": 0, "level": 3, "perk": 0}]}'), 0),
  '{"kind": 0, "level": 3, "perk": -1}'::jsonb, 'Wódz z Szybkim marszem idzie do ataku bez perka');

select * from finish();
rollback;
