-- Testy generałów epoki V (#114, ADR 0221, migracja `*_generals_age_v.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: katalog ma rodzaje 20..23 z epoki V, Rotmistrz najemny (22) i Obrońca bastionu (23) są ze sklepu, a nie
-- unikalni; tematy perków z ADR 0221; zamek epoki IV nie zachowa ich w zapisie ani nie wyśle do bitwy, zamek epoki V tak;
-- sklepowych bez zakupu zapis zdejmuje; ofert zamek epoki IV nie kupi (age_locked), a zamek epoki V tak; gracz bez roli
-- admina nie dodaje oferty.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(17);

delete from public.shop_offers;
delete from public.shop_groups;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000114f1'),  -- admin
  ('00000000-0000-0000-0000-0000000114a1'),  -- gracz A: zamek epoki IV
  ('00000000-0000-0000-0000-0000000114b1');  -- gracz B: zamek epoki V
update public.players set attack_rating = 63500, defense_rating = 63500, age = 0
where id::text like '00000000-0000-0000-0000-0000000114%';

-- Zamek: Dwór na poziomie `p_manor` (16 i badania do A12: epoka IV; 21 i O14: epoka V), 170 złota.
create function pg_temp.castle(p_manor integer, p_done jsonb, p_generals jsonb) returns jsonb language sql as $$
  select jsonb_build_object(
    'grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 4, 4))),
    'economy', jsonb_build_object('amounts', jsonb_build_array(0, 0, 0, 170)),
    'research', jsonb_build_object('done', p_done),
    'generals', p_generals)
$$;
create temp table ids (name text primary key, id bigint);
grant select, insert on ids to authenticated, service_role;

-- ---- katalog ----
select is(array(select private.general_age(k) from generate_series(20, 23) k), '{4, 4, 4, 4}'::integer[],
  'rodzaje 20..23 z epoki V');
select is(array(select private.general_is_shop(k) from generate_series(20, 23) k), '{f, f, t, t}'::boolean[],
  'Rotmistrz najemny i Obrońca bastionu ze sklepu');
select is(array(select private.general_is_unique(k) from generate_series(20, 23) k), '{f, f, f, f}'::boolean[],
  'żaden nie jest unikalny');
select is((select array_agg(p.perks[4] order by p.kind) from private.general_kind_perks() p where p.kind between 20 and 23),
  '{14, 13, 13, 14}'::integer[], 'czwarty perk (od epoki IV) generałów epoki V: oblężenie, rajd, rajd, obrona');

-- ---- zamek epoki IV i V ----
create temp table c114 on commit drop as select
  pg_temp.castle(16, '["O1", "G1", "A7", "G6", "A12"]', '{"roster": [{"kind": 20, "level": 1}]}') as age4,
  pg_temp.castle(21, '["O1", "G1", "A7", "G6", "A12", "O14"]', '{"roster": [{"kind": 20, "level": 1}]}') as age5;
select is(private.castle_age((select age5 from c114)), 4::smallint, 'zamek B w epoce V');
select is(private.castle_general((select age4 from c114), 20), null, 'Inżynier fortyfikacji nie dowodzi w epoce IV');
select is(private.castle_general((select age5 from c114), 20), '{"kind": 20, "level": 1, "perk": -1}'::jsonb,
  'Inżynier fortyfikacji dowodzi w epoce V');
select is(jsonb_array_length(private.checked_generals('00000000-0000-0000-0000-0000000114a1',
    '{"roster": [{"kind": 20, "level": 1}, {"kind": 21, "level": 1}], "attack": 21}', 3) -> 'roster'), 0,
  'zapis zamku epoki IV zdejmuje generałów epoki V');
select is(private.checked_generals('00000000-0000-0000-0000-0000000114b1',
    '{"roster": [{"kind": 21, "level": 1}], "attack": 21}', 4) -> 'attack', '21'::jsonb,
  'zapis zamku epoki V zostawia Pułkownika jazdy');
select is(jsonb_array_length(private.checked_generals('00000000-0000-0000-0000-0000000114b1',
    '{"roster": [{"kind": 22, "level": 1}, {"kind": 23, "level": 1}]}', 4) -> 'roster'), 0,
  'Rotmistrz i Obrońca bastionu bez zakupu odpadają');
select is(private.defense_problem('{"defense": {"commander": 23}}'), null, 'Obrońca bastionu jako komendant');

-- ---- oferty Rotmistrza i Obrońcy bastionu ----
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000114f1", "role": "authenticated",
  "app_metadata": {"role": "admin"}}', true);
set local role authenticated;
select lives_ok($$
  with g as (insert into public.shop_groups (name, sort_order, active) values ('Najemnicy', 1, true) returning id)
    insert into ids select 'g', id from g;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, general, price_gold, cooldown_minutes, active)
    values ((select id from ids where name = 'g'), 1, 'Rotmistrz najemny', 5, 22, 150, 60, true) returning id)
    insert into ids select 'captain', id from x;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, general, price_gold, cooldown_minutes, active)
    values ((select id from ids where name = 'g'), 2, 'Obrońca bastionu', 5, 23, 10, 60, true) returning id)
    insert into ids select 'defender', id from x$$, 'admin dodaje oferty Rotmistrza i Obrońcy bastionu');
reset role;

-- obcy gracz (bez roli admina) oferty nie doda
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000114a1", "role": "authenticated"}', true);
set local role authenticated;
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, general, price_gold, cooldown_minutes, active)
  values ((select id from ids where name = 'g'), 3, 'Rotmistrz najemny', 5, 22, 1, 60, true)$$, '42501', null,
  'gracz bez roli admina nie dodaje oferty generała');
reset role;

-- zamki wstawione bez wyzwalaczy zapisu: test sprawdza epokę zamku przy odbiorze, a nie budowę zamku epoki V
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000114a1', 1, 12,
    pg_temp.castle(16, '["O1", "G1", "A7", "G6", "A12"]', '{"roster": []}')),
  ('00000000-0000-0000-0000-0000000114b1', 2, 12,
    pg_temp.castle(21, '["O1", "G1", "A7", "G6", "A12", "O14"]', '{"roster": []}'));
set local session_replication_role = origin;

set local role service_role;
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000114a1', (select id from ids where name = 'captain'))$$,
  'P0001', 'age_locked', 'zamek epoki IV nie kupi Rotmistrza');
select is((select row(kind, general, price_gold)::text from public.claim_offer('00000000-0000-0000-0000-0000000114b1',
    (select id from ids where name = 'captain'))), '(5,22,150)', 'zamek epoki V kupuje Rotmistrza');
select is((select row(kind, general, price_gold)::text from public.claim_offer('00000000-0000-0000-0000-0000000114b1',
    (select id from ids where name = 'defender'))), '(5,23,10)', 'zamek epoki V kupuje też Obrońcę bastionu');
reset role;
select is(jsonb_array_length(private.checked_generals('00000000-0000-0000-0000-0000000114b1',
    '{"roster": [{"kind": 22, "level": 1}, {"kind": 23, "level": 1}]}', 4) -> 'roster'), 2,
  'obaj kupieni sklepowi zostają w zapisie');
select * from finish();
rollback;
