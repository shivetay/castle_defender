-- Testy generałów epoki IV (#111, ADR 0201, migracja `*_generals_age_iv.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: katalog ma rodzaje 16..19 z epoki IV, Kondotier (18) i Starosta barbakanu (19) są ze sklepu, a nie unikalni;
-- tematy perków z ADR 0201; zamek epoki III nie zachowa ich w zapisie ani nie wyśle do bitwy, zamek epoki IV tak;
-- sklepowych bez zakupu zapis zdejmuje; ofert zamek epoki III nie kupi (age_locked), a zamek epoki IV tak; gracz bez
-- roli admina nie dodaje oferty; drugi zakup odrzuca `already_owned` (shop_general_test.sql); Starosta jako komendant obrony jest
-- w zakresie; zamek epoki IV kupuje obu sklepowych (Starosta za 10 zł, żeby oba zakupy zmieściły się w 170 zł).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(19);

delete from public.shop_offers;
delete from public.shop_groups;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000111f1'),  -- admin
  ('00000000-0000-0000-0000-0000000111a1'),  -- gracz A: zamek epoki III
  ('00000000-0000-0000-0000-0000000111b1');  -- gracz B: zamek epoki IV
update public.players set attack_rating = 63500, defense_rating = 63500, age = 0
where id::text like '00000000-0000-0000-0000-0000000111%';

-- Zamek: Dwór na poziomie `p_manor` (11 i badania O1, G1, A7, G6: epoka III; 16 i A12: epoka IV), 170 złota.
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
select is(array(select private.general_age(k) from generate_series(16, 19) k), '{3, 3, 3, 3}'::integer[],
  'rodzaje 16..19 z epoki IV');
select is(array(select private.general_is_shop(k) from generate_series(16, 19) k), '{f, f, t, t}'::boolean[],
  'Kondotier i Starosta barbakanu ze sklepu');
select is(array(select private.general_is_unique(k) from generate_series(16, 19) k), '{f, f, f, f}'::boolean[],
  'żaden nie jest unikalny');
select is((select array_agg(p.perks[4] order by p.kind) from private.general_kind_perks() p where p.kind between 16 and 19),
  '{14, 13, 13, 14}'::integer[], 'perki epoki IV: oblężenie, strzelcy, rajd, obrona');

-- ---- zamek epoki III i IV ----
create temp table c111 on commit drop as select
  pg_temp.castle(11, '["O1", "G1", "A7", "G6"]', '{"roster": [{"kind": 16, "level": 1}]}') as age3,
  pg_temp.castle(16, '["O1", "G1", "A7", "G6", "A12"]', '{"roster": [{"kind": 16, "level": 1}]}') as age4;
select is(private.castle_age((select age4 from c111)), 3::smallint, 'zamek B w epoce IV');
select is(private.castle_general((select age3 from c111), 16), null, 'Działomistrz nie dowodzi w epoce III');
select is(private.castle_general((select age4 from c111), 16), '{"kind": 16, "level": 1, "perk": -1}'::jsonb,
  'Działomistrz dowodzi w epoce IV');
select is(jsonb_array_length(private.checked_generals('00000000-0000-0000-0000-0000000111a1',
    '{"roster": [{"kind": 16, "level": 1}, {"kind": 17, "level": 1}], "attack": 17}', 2) -> 'roster'), 0,
  'zapis zamku epoki III zdejmuje generałów epoki IV');
select is(private.checked_generals('00000000-0000-0000-0000-0000000111b1',
    '{"roster": [{"kind": 17, "level": 1}], "attack": 17}', 3) -> 'attack', '17'::jsonb,
  'zapis zamku epoki IV zostawia Hetmana taboru');
select is(jsonb_array_length(private.checked_generals('00000000-0000-0000-0000-0000000111b1',
    '{"roster": [{"kind": 18, "level": 1}, {"kind": 19, "level": 1}]}', 3) -> 'roster'), 0,
  'Kondotier i Starosta bez zakupu odpadają');
select is(private.defense_problem('{"defense": {"commander": 19}}'), null, 'Starosta barbakanu jako komendant');

-- ---- oferty Kondotiera i Starosty ----
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000111f1", "role": "authenticated",
  "app_metadata": {"role": "admin"}}', true);
set local role authenticated;
select lives_ok($$
  with g as (insert into public.shop_groups (name, sort_order, active) values ('Najemnicy', 1, true) returning id)
    insert into ids select 'g', id from g;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, general, price_gold, cooldown_minutes, active)
    values ((select id from ids where name = 'g'), 1, 'Kondotier', 5, 18, 150, 60, true) returning id)
    insert into ids select 'condottiero', id from x;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, general, price_gold, cooldown_minutes, active)
    values ((select id from ids where name = 'g'), 2, 'Starosta barbakanu', 5, 19, 10, 60, true) returning id)
    insert into ids select 'warden', id from x$$, 'admin dodaje oferty Kondotiera i Starosty');
reset role;

-- obcy gracz (bez roli admina) oferty nie doda
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000111a1", "role": "authenticated"}', true);
set local role authenticated;
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, general, price_gold, cooldown_minutes, active)
  values ((select id from ids where name = 'g'), 3, 'Kondotier', 5, 18, 1, 60, true)$$, '42501', null,
  'gracz bez roli admina nie dodaje oferty generała');
reset role;

-- zamki wstawione bez wyzwalaczy zapisu: test sprawdza epokę zamku przy odbiorze, a nie budowę zamku epoki IV
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000111a1', 1, 12, pg_temp.castle(11, '["O1", "G1", "A7", "G6"]', '{"roster": []}')),
  ('00000000-0000-0000-0000-0000000111b1', 2, 12, pg_temp.castle(16, '["O1", "G1", "A7", "G6", "A12"]', '{"roster": []}'));
set local session_replication_role = origin;

set local role service_role;
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000111a1', (select id from ids where name = 'condottiero'))$$,
  'P0001', 'age_locked', 'zamek epoki III nie kupi Kondotiera');
select is((select row(kind, general, price_gold)::text from public.claim_offer('00000000-0000-0000-0000-0000000111b1',
    (select id from ids where name = 'condottiero'))), '(5,18,150)', 'zamek epoki IV kupuje Kondotiera');
reset role;
select is(jsonb_array_length(private.checked_generals('00000000-0000-0000-0000-0000000111b1',
    '{"roster": [{"kind": 18, "level": 1}, {"kind": 19, "level": 1}]}', 3) -> 'roster'), 1,
  'kupiony Kondotier zostaje, niekupiony Starosta odpada');
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000111b1', '{"roster": [{"kind": 18, "level": 1}]}', 3),
  private.ruler_gold_left('00000000-0000-0000-0000-0000000111b1', '{"roster": []}', 3),
  'cena Kondotiera w wydatkach, bez opłaty rekrutacji');
set local role service_role;
select is((select row(kind, general, price_gold)::text from public.claim_offer('00000000-0000-0000-0000-0000000111b1',
    (select id from ids where name = 'warden'))), '(5,19,10)', 'zamek epoki IV kupuje też Starostę barbakanu');
reset role;
select is(jsonb_array_length(private.checked_generals('00000000-0000-0000-0000-0000000111b1',
    '{"roster": [{"kind": 18, "level": 1}, {"kind": 19, "level": 1}]}', 3) -> 'roster'), 2,
  'obaj kupieni sklepowi zostają w zapisie');
select * from finish();
rollback;
