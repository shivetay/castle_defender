-- Testy generałów epoki III (#789, migracja `*_generals_age_iii.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: katalog ma rodzaje 8..11 z epoki III, Komtur (11) jest ze sklepu; zamek epoki II nie zachowa ich w zapisie
-- ani nie wyśle do bitwy, zamek epoki III tak; Komtura bez zakupu zapis zdejmuje; oferty Komtura zamek epoki II nie kupi
-- (age_locked), a zamek epoki III tak; Kasztelan jako komendant obrony jest w zakresie, rodzaj spoza katalogu (16) już nie.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(16);

delete from public.shop_offers;
delete from public.shop_groups;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000789f1'),  -- admin
  ('00000000-0000-0000-0000-0000000789a1'),  -- gracz A: zamek epoki II
  ('00000000-0000-0000-0000-0000000789b1');  -- gracz B: zamek epoki III
update public.players set attack_rating = 63500, defense_rating = 63500, age = 0
where id::text like '00000000-0000-0000-0000-0000000789%';

-- Zamek: Dwór na poziomie `p_manor` (6 i badania O1, G1, A7: epoka II; 11 i G6: epoka III), 170 złota
-- (pokrytych startowym złotem).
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
select is(array(select private.general_age(k) from generate_series(8, 11) k), '{2, 2, 2, 2}'::integer[],
  'rodzaje 8..11 z epoki III');
select is(array(select private.general_is_shop(k) from generate_series(8, 11) k), '{f, f, f, t}'::boolean[],
  'tylko Komtur ze sklepu');
select cmp_ok(private.general_max(), '>=', 15, 'zakres rodzaju co najmniej do 15 (unikalni #826)');

-- ---- zamek epoki II i III ----
create temp table c789 on commit drop as select
  pg_temp.castle(6, '["O1", "G1", "A7"]', '{"roster": [{"kind": 8, "level": 1}]}') as age2,
  pg_temp.castle(11, '["O1", "G1", "A7", "G6"]', '{"roster": [{"kind": 8, "level": 1}]}') as age3;
select is(private.castle_age((select age3 from c789)), 2::smallint, 'zamek B w epoce III');
select is(private.castle_general((select age2 from c789), 8), null, 'Mistrz oblężniczy nie dowodzi w epoce II');
select is(private.castle_general((select age3 from c789), 8), '{"kind": 8, "level": 1, "perk": -1}'::jsonb,
  'Mistrz oblężniczy dowodzi w epoce III');
select is(jsonb_array_length(private.checked_generals('00000000-0000-0000-0000-0000000789a1',
    '{"roster": [{"kind": 9, "level": 1}, {"kind": 10, "level": 1}], "attack": 10}', 1) -> 'roster'), 0,
  'zapis zamku epoki II zdejmuje generałów epoki III');
select is(private.checked_generals('00000000-0000-0000-0000-0000000789b1',
    '{"roster": [{"kind": 10, "level": 1}], "attack": 10}', 2) -> 'attack', '10'::jsonb,
  'zapis zamku epoki III zostawia Mistrza kuszników');
select is(jsonb_array_length(private.checked_generals('00000000-0000-0000-0000-0000000789b1',
    '{"roster": [{"kind": 11, "level": 1}]}', 2) -> 'roster'), 0, 'Komtur bez zakupu odpada');
select is(private.defense_problem('{"defense": {"commander": 9}}'), null, 'Kasztelan jako komendant');
select is(private.defense_problem('{"defense": {"commander": 99}}'), 'bad_defense', 'rodzaj 99 poza katalogiem');

-- ---- oferta Komtura ----
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000789f1", "role": "authenticated",
  "app_metadata": {"role": "admin"}}', true);
set local role authenticated;
select lives_ok($$
  with g as (insert into public.shop_groups (name, sort_order, active) values ('Zakony', 1, true) returning id)
    insert into ids select 'g', id from g;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, general, price_gold, cooldown_minutes, active)
    values ((select id from ids where name = 'g'), 1, 'Komtur', 5, 11, 150, 60, true) returning id)
    insert into ids select 'commander', id from x$$, 'admin dodaje ofertę Komtura');
reset role;

-- zamki wstawione bez wyzwalaczy zapisu: test sprawdza epokę zamku przy odbiorze, a nie budowę zamku epoki III
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000789a1', 1, 12, pg_temp.castle(6, '["O1", "G1", "A7"]', '{"roster": []}')),
  ('00000000-0000-0000-0000-0000000789b1', 2, 12, pg_temp.castle(11, '["O1", "G1", "A7", "G6"]', '{"roster": []}'));
set local session_replication_role = origin;

set local role service_role;
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000789a1', (select id from ids where name = 'commander'))$$,
  'P0001', 'age_locked', 'zamek epoki II nie kupi Komtura');
select is((select row(kind, general, price_gold)::text from public.claim_offer('00000000-0000-0000-0000-0000000789b1',
    (select id from ids where name = 'commander'))), '(5,11,150)', 'zamek epoki III kupuje Komtura');
reset role;
select is(jsonb_array_length(private.checked_generals('00000000-0000-0000-0000-0000000789b1',
    '{"roster": [{"kind": 11, "level": 1}]}', 2) -> 'roster'), 1, 'kupiony Komtur zostaje w zapisie');
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000789b1', '{"roster": [{"kind": 11, "level": 1}]}', 2),
  private.ruler_gold_left('00000000-0000-0000-0000-0000000789b1', '{"roster": []}', 2),
  'cena Komtura w wydatkach, bez opłaty rekrutacji');

select * from finish();
rollback;
