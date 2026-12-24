-- Testy generałów epoki VI i perka Sztab (#117, ADR 0239, migracja `*_generals_age_vi.sql`), uruchamiane przez
-- `supabase test db` (pgTAP).
-- Kryteria: katalog ma rodzaje 24..27 z epoki VI, Generał artylerii (26) i Pułkownik gwardii (27) są ze sklepu, a nie
-- unikalni; tematy perków z ADR 0239; perk Sztab (17) od epoki VI w każdym temacie; zamek epoki V nie zachowa ich w zapisie
-- ani nie wyśle do bitwy, zamek epoki VI tak; sklepowych bez zakupu zapis zdejmuje; ofert zamek epoki V nie kupi
-- (age_locked), a zamek epoki VI tak; gracz bez roli admina nie dodaje oferty.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(23);

delete from public.shop_offers;
delete from public.shop_groups;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000117f1'),  -- admin
  ('00000000-0000-0000-0000-0000000117a1'),  -- gracz A: zamek epoki V
  ('00000000-0000-0000-0000-0000000117b1');  -- gracz B: zamek epoki VI
update public.players set attack_rating = 63500, defense_rating = 63500, age = 0
where id::text like '00000000-0000-0000-0000-0000000117%';

-- Zamek: Dwór na poziomie `p_manor` (21 i badania do O14: epoka V; 26 i O19: epoka VI), 170 złota.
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
select is(array(select private.general_age(k) from generate_series(24, 27) k), '{5, 5, 5, 5}'::integer[],
  'rodzaje 24..27 z epoki VI');
select is(array(select private.general_is_shop(k) from generate_series(24, 27) k), '{f, f, t, t}'::boolean[],
  'Generał artylerii i Pułkownik gwardii ze sklepu');
select is(array(select private.general_is_unique(k) from generate_series(24, 27) k), '{f, f, f, f}'::boolean[],
  'żaden nie jest unikalny');
select is((select array_agg(p.perks[4] order by p.kind) from private.general_kind_perks() p where p.kind between 24 and 27),
  '{13, 14, 14, 13}'::integer[], 'czwarty perk (od epoki IV) generałów epoki VI: piechota, obrona, oblężenie, piechota');

select is(private.general_perk_age(17), 5, 'perk Sztab z epoki VI');
select ok(not exists (select 1 from private.general_kind_perks() k where not (17 = any (k.perks))), 'Sztab w każdym temacie');

-- ---- zamek epoki V i VI ----
create temp table c117 on commit drop as select
  pg_temp.castle(21, '["O1", "G1", "A7", "G6", "A12", "O14"]', '{"roster": [{"kind": 24, "level": 1}]}') as age5,
  pg_temp.castle(26, '["O1", "G1", "A7", "G6", "A12", "O14", "O19"]', '{"roster": [{"kind": 24, "level": 1}]}') as age6;
select is(private.castle_age((select age6 from c117)), 5::smallint, 'zamek B w epoce VI');
select is(private.castle_general((select age5 from c117), 24), null, 'Marszałek nie dowodzi w epoce V');
select is(private.castle_general((select age6 from c117), 24), '{"kind": 24, "level": 1, "perk": -1}'::jsonb,
  'Marszałek dowodzi w epoce VI');
select is(jsonb_array_length(private.checked_generals('00000000-0000-0000-0000-0000000117a1',
    '{"roster": [{"kind": 24, "level": 1}, {"kind": 25, "level": 1}], "attack": 25}', 4) -> 'roster'), 0,
  'zapis zamku epoki V zdejmuje generałów epoki VI');
select is(private.checked_generals('00000000-0000-0000-0000-0000000117b1',
    '{"roster": [{"kind": 25, "level": 1}], "attack": 25}', 5) -> 'attack', '25'::jsonb,
  'zapis zamku epoki VI zostawia Komendanta twierdzy');
select is(jsonb_array_length(private.checked_generals('00000000-0000-0000-0000-0000000117b1',
    '{"roster": [{"kind": 26, "level": 1}, {"kind": 27, "level": 1}]}', 5) -> 'roster'), 0,
  'Generał artylerii i Pułkownik gwardii bez zakupu odpadają');
select is(private.defense_problem('{"defense": {"commander": 25}}'), null, 'Komendant twierdzy jako komendant');

-- Sztab: Wódz z perkiem 17 w zamku epoki V i VI
create temp table p117 on commit drop as select
  pg_temp.castle(21, '["O1", "G1", "A7", "G6", "A12", "O14"]', '{"roster": [{"kind": 0, "level": 3, "perk": 17}]}') as age5,
  pg_temp.castle(26, '["O1", "G1", "A7", "G6", "A12", "O14", "O19"]', '{"roster": [{"kind": 0, "level": 3, "perk": 17}]}') as age6;
select is(private.castle_general((select age5 from p117), 0) -> 'perk', '-1'::jsonb, 'epoka V: Wódz bez Sztabu');
select is(private.castle_general((select age6 from p117), 0) -> 'perk', '17'::jsonb, 'epoka VI: Wódz ze Sztabem');
select is(private.castle_age((select age5 from c117)), 4::smallint, 'zamek A w epoce V');

-- ---- oferty Generała artylerii i Pułkownika gwardii ----
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000117f1", "role": "authenticated",
  "app_metadata": {"role": "admin"}}', true);
set local role authenticated;
select lives_ok($$
  with g as (insert into public.shop_groups (name, sort_order, active) values ('Najemnicy', 1, true) returning id)
    insert into ids select 'g', id from g;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, general, price_gold, cooldown_minutes, active)
    values ((select id from ids where name = 'g'), 1, 'Generał artylerii', 5, 26, 150, 60, true) returning id)
    insert into ids select 'artillery', id from x;
  with x as (insert into public.shop_offers (group_id, slot, name, kind, general, price_gold, cooldown_minutes, active)
    values ((select id from ids where name = 'g'), 2, 'Pułkownik gwardii', 5, 27, 10, 60, true) returning id)
    insert into ids select 'guard', id from x$$, 'admin dodaje oferty Generała artylerii i Pułkownika gwardii');
reset role;

-- obcy gracz (bez roli admina) oferty nie doda
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000117a1", "role": "authenticated"}', true);
set local role authenticated;
select throws_ok($$insert into public.shop_offers (group_id, slot, name, kind, general, price_gold, cooldown_minutes, active)
  values ((select id from ids where name = 'g'), 3, 'Generał artylerii', 5, 26, 1, 60, true)$$, '42501', null,
  'gracz bez roli admina nie dodaje oferty generała');
reset role;

-- zamki wstawione bez wyzwalaczy zapisu: test sprawdza epokę zamku przy odbiorze, a nie budowę zamku epoki VI
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000117a1', 1, 12,
    pg_temp.castle(21, '["O1", "G1", "A7", "G6", "A12", "O14"]', '{"roster": []}')),
  ('00000000-0000-0000-0000-0000000117b1', 2, 12,
    pg_temp.castle(26, '["O1", "G1", "A7", "G6", "A12", "O14", "O19"]', '{"roster": []}'));
set local session_replication_role = origin;

set local role service_role;
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000117a1', (select id from ids where name = 'artillery'))$$,
  'P0001', 'age_locked', 'zamek epoki V nie kupi Generała artylerii');
select throws_ok($$select * from public.claim_offer('00000000-0000-0000-0000-0000000117a1', (select id from ids where name = 'guard'))$$,
  'P0001', 'age_locked', 'zamek epoki V nie kupi Pułkownika gwardii');
select is((select row(kind, general, price_gold)::text from public.claim_offer('00000000-0000-0000-0000-0000000117b1',
    (select id from ids where name = 'artillery'))), '(5,26,150)', 'zamek epoki VI kupuje Generała artylerii');
select is((select row(kind, general, price_gold)::text from public.claim_offer('00000000-0000-0000-0000-0000000117b1',
    (select id from ids where name = 'guard'))), '(5,27,10)', 'zamek epoki VI kupuje też Pułkownika gwardii');
reset role;
select is(jsonb_array_length(private.checked_generals('00000000-0000-0000-0000-0000000117b1',
    '{"roster": [{"kind": 26, "level": 1}, {"kind": 27, "level": 1}]}', 5) -> 'roster'), 2,
  'obaj kupieni sklepowi zostają w zapisie');
select * from finish();
rollback;
