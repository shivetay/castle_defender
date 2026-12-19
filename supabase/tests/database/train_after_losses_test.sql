-- Czas szkolenia, towary i zakaz jednostek epoki I zaraz po bitwie ze stratami (#1231, docs/LEKCJE.md, L26), uruchamiane
-- przez `supabase test db` (pgTAP). Kryteria: przyrost armii liczy się z zamku wysłanego przez telefon, przed
-- odjęciem poległych; uczciwe szkolenie w miejsce poległych przechodzi, a limit armii liczy się bez nich.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(10);

insert into auth.users (id) values ('00000000-0000-0000-0000-0000001231a1');
update public.players set attack_rating = 123110, defense_rating = 123110, age = 0 where id = '00000000-0000-0000-0000-0000001231a1';

-- Zamek: Dwór 3 i Koszary 1 (limit armii 34), oddziały `p_squads`, `p_orders` zleceń topornika (13 żywności i towar 13)
-- i `p_good` sztuk towaru 13.
create function pg_temp.castle(p_food integer, p_squads jsonb, p_orders integer default 0, p_good integer default 0,
  p_extra jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 3, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2], [4, 18, 1, 50, 50, 3, 3]]'::jsonb),
    'economy', jsonb_build_object('amounts', jsonb_build_array(300, 300, p_food, 50)),
    'research', jsonb_build_object('done', '["A1"]'::jsonb),
    'goods', jsonb_build_object('amounts', to_jsonb(array_fill(0, array[13]) || p_good || array_fill(0, array[8]))),
    'recruitment', jsonb_build_object('squads', p_squads, 'next_squad', 20, 'orders', coalesce((
      select jsonb_agg(jsonb_build_object('unit', 0, 'building_id', 4, 'squad_id', 4 + (n - 1) / 10))
      from generate_series(1, p_orders) n), '[]'::jsonb))) || p_extra
$$;
-- Zapis jak z telefonu (PATCH).
create function pg_temp.push(p_food integer, p_squads jsonb, p_orders integer default 0, p_good integer default 0,
  p_extra jsonb default '{}') returns void language sql as $$
  update public.castles set data = pg_temp.castle(p_food, p_squads, p_orders, p_good, p_extra)
  where player_id = '00000000-0000-0000-0000-0000001231a1'
$$;
grant execute on function pg_temp.castle(integer, jsonb, integer, integer, jsonb),
  pg_temp.push(integer, jsonb, integer, integer, jsonb) to authenticated;

-- Stan z serwera sprzed `p_ago`, po którym w oddziałach 1.. poległo `p_fallen` jednostek rodzaju `p_unit`; dalej gra gracz.
create function pg_temp.battle(p_unit integer, p_fallen integer[], p_data jsonb, p_ago interval default '0') returns void
language plpgsql as $$
begin
  perform set_config('request.jwt.claims', '', true);
  delete from private.castle_army_pending where player_id = '00000000-0000-0000-0000-0000001231a1';
  update public.castles set data = p_data where player_id = '00000000-0000-0000-0000-0000001231a1';
  update public.attacks set attacker_squads = (select array_agg(i) from generate_series(1, cardinality(p_fallen)) i),
    attacker_army = (select jsonb_agg(jsonb_build_array(p_unit, f)) from unnest(p_fallen) f)
  where id = '00000000-0000-0000-0000-000001231aaaa';
  delete from private.castle_army_pending where player_id = '00000000-0000-0000-0000-0000001231a1';
  insert into private.castle_army_pending (attack_id, player_id, squad_id, fallen)
  select '00000000-0000-0000-0000-000001231aaaa', '00000000-0000-0000-0000-0000001231a1', i, f
  from unnest(p_fallen) with ordinality as x(f, i);
  -- kredyty od zera, a updated_at ustawia bump_revision, więc bez wyzwalaczy
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set updated_at = now() - p_ago, train_credit_ms = '{}', goods_credit = '[]'
  where player_id = '00000000-0000-0000-0000-0000001231a1';
  perform set_config('session_replication_role', 'origin', true);
  perform set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000001231a1", "role": "authenticated"}', true);
end;
$$;

insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000001231a1', 12311, 12, pg_temp.castle(900, '[[1, 0, 10], [2, 0, 10], [3, 0, 10]]'));
insert into public.attacks (id, attacker_id, bot_idx, map_seed, battle_seed, status, attacker_army, attacker_squads)
values ('00000000-0000-0000-0000-000001231aaaa', '00000000-0000-0000-0000-0000001231a1', 0, 1, 1, 'abandoned',
  '[[0, 10], [0, 10], [0, 10]]', array[1, 2, 3]);

-- ---- czas: 30 toporników to 600 s w Koszarach 1, tolerancja 300 s ----
select pg_temp.battle(0, '{10, 10, 10}', pg_temp.castle(900, '[[1, 0, 10], [2, 0, 10], [3, 0, 10]]', 0, 30));
set local role authenticated;
select throws_ok($$select pg_temp.push(510, '[[1, 0, 10], [2, 0, 10], [3, 0, 10], [4, 0, 10], [5, 0, 10], [6, 0, 10]]')$$,
  'PT422', 'train_too_fast', '30 toporników w miejsce poległych bez czasu szkolenia odrzuconych');
select throws_ok($$select pg_temp.push(510, '[[1.0, 0, 10], [2.0, 0, 10], [3.0, 0, 10], [4, 0, 10], [5, 0, 10], [6, 0, 10]]')$$,
  'PT422', 'train_too_fast', 'id oddziału 1.0 to ten sam oddział co 1');

-- ---- towary: topornik kosztuje sztukę towaru 13 ----
select throws_ok($$select pg_temp.push(510, '[[1, 0, 10], [2, 0, 10], [3, 0, 10], [4, 0, 0], [5, 0, 0], [6, 0, 0]]', 30, 30)$$,
  'PT422', 'unit_no_goods', 'zlecenia w miejsce poległych bez towarów odrzucone');
select lives_ok($$select pg_temp.push(510, '[[1, 0, 10], [2, 0, 10], [3, 0, 10], [4, 0, 0], [5, 0, 0], [6, 0, 0]]', 30)$$,
  'zlecenia z towarami przechodzą, a limit armii nie liczy poległych (60 ponad 34)');
reset role;
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000001231a1'),
  '[[1, 0, 0], [2, 0, 0], [3, 0, 0], [4, 0, 0], [5, 0, 0], [6, 0, 0]]'::jsonb, 'polegli odjęci raz');

-- ---- uczciwe szkolenie zleconych przed bitwą i same straty ----
select pg_temp.battle(0, '{10}', pg_temp.castle(900, '[[1, 0, 10], [4, 0, 0]]', 10), interval '10 minutes');
set local role authenticated;
select lives_ok($$select pg_temp.push(900, '[[1, 0, 10], [4, 0, 10]]')$$, '10 toporników wyszkolonych przez 10 minut przechodzi');
reset role;
select pg_temp.battle(0, '{10, 4}', pg_temp.castle(900, '[[1, 0, 10], [2, 0, 10]]'));
set local role authenticated;
select lives_ok($$select pg_temp.push(900, '[[1, 0, 10], [2, 0, 10]]')$$, 'same straty przechodzą');
reset role;
select is((select data -> 'recruitment' -> 'squads' from public.castles where player_id = '00000000-0000-0000-0000-0000001231a1'),
  '[[1, 0, 0], [2, 0, 6]]'::jsonb, 'straty odjęte');

-- ---- chłop (13) tylko w epoce I: polegli nie robią miejsca na nowych w epoce II ----
create temp table age2 (v jsonb) on commit drop;
insert into age2 values ('{"grid": {"buildings": [[1, 5, 6, 0, 0, 4, 4], [4, 18, 1, 10, 10, 3, 3]]},
  "research": {"done": ["A1", "O1", "G1", "G18", "G19", "A2", "A43", "A7"]}}');
grant select on age2 to authenticated;
select pg_temp.battle(13, '{10}', pg_temp.castle(900, '[[1, 13, 10]]', 0, 0, (select v from age2)));
set local role authenticated;
select throws_ok($$select pg_temp.push(840, '[[1, 13, 10], [4, 13, 10]]', 0, 0, (select v from age2))$$,
  'PT422', 'unit_era_passed', 'nowi chłopi w miejsce poległych w epoce II odrzuceni');
select lives_ok($$select pg_temp.push(900, '[[1, 13, 10]]', 0, 0, (select v from age2))$$, 'strata chłopów w epoce II przechodzi');
reset role;

select * from finish();
rollback;
