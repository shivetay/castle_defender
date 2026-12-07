-- Testy generałów epoki II (#600, migracja `*_generals_age_ii.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: katalog ma rodzaje 4..7 z epoki II, Rycerz najemny (7) jest ze sklepu; zamek epoki I nie zachowa ich
-- w zapisie ani nie wyśle do bitwy, zamek epoki II tak; Rycerza bez zakupu zapis zdejmuje; oferty Rycerza zamek epoki I
-- nie kupi (age_locked), a zamek epoki II tak; komendant obrony z epoki II jest w zakresie.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(16);

delete from public.shop_offers;
delete from public.shop_groups;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000600f1'),  -- admin
  ('00000000-0000-0000-0000-0000000600a1'),  -- gracz A: zamek epoki I
  ('00000000-0000-0000-0000-0000000600b1');  -- gracz B: zamek epoki II
update public.players set attack_rating = 63500, defense_rating = 63500, age = 0
where id::text like '00000000-0000-0000-0000-0000000600%';

-- Zamek: Dwór na poziomie `p_manor` (6 i badania O1, G1, A7: epoka II), 170 złota (pokrytych startowym złotem).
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
select is(array(select private.general_age(k) from generate_series(4, 7) k), '{1, 1, 1, 1}'::integer[],
  'rodzaje 4..7 z epoki II');
select is(array(select private.general_is_shop(k) from generate_series(4, 7) k), '{f, f, f, t}'::boolean[],
  'tylko Rycerz najemny ze sklepu');
select cmp_ok(private.general_max(), '>=', 7, 'zakres rodzaju co najmniej do 7');

-- ---- zamek epoki I i II ----
create temp table c600 on commit drop as select
  pg_temp.castle(3, '[]', '{"roster": [{"kind": 4, "level": 1}]}') as age1,
  pg_temp.castle(6, '["O1", "G1", "A7"]', '{"roster": [{"kind": 4, "level": 1}]}') as age2;
select is(private.castle_age((select age2 from c600)), 1::smallint, 'zamek B w epoce II');
select is(private.castle_general((select age1 from c600), 4), null, 'Mistrz konnicy nie dowodzi w epoce I');
select is(private.castle_general((select age2 from c600), 4), '{"kind": 4, "level": 1, "perk": -1}'::jsonb,
  'Mistrz konnicy dowodzi w epoce II');
select is(jsonb_array_length(private.checked_generals('00000000-0000-0000-0000-0000000600a1',
    '{"roster": [{"kind": 4, "level": 1}, {"kind": 6, "level": 1}], "attack": 4}', 0) -> 'roster'), 0,
  'zapis zamku epoki I zdejmuje generałów epoki II');
select is(private.checked_generals('00000000-0000-0000-0000-0000000600b1',
    '{"roster": [{"kind": 5, "level": 1}], "attack": 5}', 1) -> 'attack', '5'::jsonb,
  'zapis zamku epoki II zostawia Mistrza taranów');
select is(jsonb_array_length(private.checked_generals('00000000-0000-0000-0000-0000000600b1',
    '{"roster": [{"kind": 7, "level": 1}]}', 1) -> 'roster'), 0, 'Rycerz najemny bez zakupu odpada');
select is(private.defense_problem('{"defense": {"commander": 6}}'), null, 'Strażnik motte jako komendant');
select is(private.defense_problem('{"defense": {"commander": 16}}'), 'bad_defense', 'rodzaj 16 poza katalogiem');

-- ---- oferta Rycerza najemnego ----
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000600f1", "role": "authenticated",
  "app_metadata": {"role": "admin"}}', true);
set local role authenticated;
select lives_ok($$
  with g as (insert into public.shop_groups (name, sort_order, active) values ('Najemnicy', 1, true) returning id)
    insert into ids select 'g', id from g;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, general, price_gold, cooldown_minutes, active)
    values ((select id from ids where name = 'g'), 1, 'Rycerz', 5, 7, 150, 60, true) returning id)
    insert into ids select 'knight', id from x$$, 'admin dodaje ofertę Rycerza najemnego');
reset role;

-- zamki wstawione bez wyzwalaczy zapisu: test sprawdza epokę zamku przy odbiorze, a nie budowę zamku epoki II
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000600a1', 1, 12, pg_temp.castle(3, '[]', '{"roster": []}')),
  ('00000000-0000-0000-0000-0000000600b1', 2, 12, pg_temp.castle(6, '["O1", "G1", "A7"]', '{"roster": []}'));
set local session_replication_role = origin;

set local role service_role;
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000600a1', (select id from ids where name = 'knight'))$$,
  'P0001', 'age_locked', 'zamek epoki I nie kupi Rycerza');
select is((select row(kind, general, price_gold)::text from public.claim_offer('00000000-0000-0000-0000-0000000600b1',
    (select id from ids where name = 'knight'))), '(5,7,150)', 'zamek epoki II kupuje Rycerza');
reset role;
select is(jsonb_array_length(private.checked_generals('00000000-0000-0000-0000-0000000600b1',
    '{"roster": [{"kind": 7, "level": 1}]}', 1) -> 'roster'), 1, 'kupiony Rycerz zostaje w zapisie');
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000600b1', '{"roster": [{"kind": 7, "level": 1}]}', 1),
  private.ruler_gold_left('00000000-0000-0000-0000-0000000600b1', '{"roster": []}', 1),
  'cena Rycerza w wydatkach, bez opłaty rekrutacji');

select * from finish();
rollback;
