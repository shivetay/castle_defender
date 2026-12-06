-- Testy zwalniania generała i rezerwy kupionych (#788, ADR 0093, migracja `*_generals_reserve.sql`), uruchamiane
-- przez `supabase test db`.
-- Kryteria: różnica generałów między zapisami (zwolnienie, rekrutacja od nowa, awans, rezerwa, przywrócenie);
-- zwolnienie nie podnosi górnej granicy złota, ponowna rekrutacja płaci od nowa; rezerwa tylko dla kupionych
-- i nie dowodzi; przywrócenie kosztuje 50 zł w bilansie zapisu; licznikami steruje tylko serwer.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(23);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000788a1'),  -- gracz A: Wódz drużyny na poziomie 2, 40 złota
  ('00000000-0000-0000-0000-0000000788b1');  -- gracz B: kupuje Wieszcza za 100 złota
update public.players set attack_rating = 63420, defense_rating = 63420 where id::text like '00000000-0000-0000-0000-0000000788%';

create function pg_temp.castle(p_gold integer, p_generals jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 1, 30, 30, 2, 2]]}'::jsonb,
    'research', '{"done": []}'::jsonb,
    'economy', jsonb_build_object('amounts', jsonb_build_array(0, 0, 0, p_gold)), 'generals', p_generals)
$$;
grant execute on function pg_temp.castle(integer, jsonb) to authenticated;
create function pg_temp.change(p_old text, p_new text) returns text language sql as $$
  select row(c.dropped, c.gold, c.restored)::text from private.generals_change(p_old::jsonb, p_new::jsonb) c
$$;
create function pg_temp.as_player(p_id text) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create temp table ids (name text primary key, id bigint);
grant select on ids to service_role;

-- ---- różnica generałów ----
select is(pg_temp.change('{"roster": [{"kind": 0, "level": 2, "xp": 0}, {"kind": 1, "level": 1, "xp": 20}]}',
    '{"roster": [{"kind": 1, "level": 1, "xp": 20}]}'), '("{130,0,100,0}",0,0)',
  'zwolnienie: złoto i PD Wodza przepadają, nic nie wraca');
select is(pg_temp.change('{"roster": [{"kind": 0, "level": 2, "xp": 0}]}', '{"roster": [{"kind": 0, "level": 1, "xp": 0}]}'),
  '("{130,0,100,0}",50,0)', 'ten sam rodzaj od poziomu 1: zwolniony i zwerbowany od nowa za 50');
select is(pg_temp.change('{"roster": [{"kind": 0, "level": 1, "xp": 100}]}', '{"roster": [{"kind": 0, "level": 2, "xp": 0}]}'),
  '("{0,0,0,0}",80,0)', 'awans: 80 zł, PD zostają w generale');
select is(pg_temp.change('{"roster": [{"kind": 3, "level": 2, "xp": 30}]}', '{"roster": [], "reserve": [{"kind": 3, "level": 2, "xp": 30}]}'),
  '("{0,0,0,0}",0,0)', 'zdjęcie do rezerwy darmowe i niczego nie zwalnia');
select is(pg_temp.change('{"roster": [], "reserve": [{"kind": 3, "level": 2, "xp": 30}]}', '{"roster": [{"kind": 3, "level": 2, "xp": 30}], "reserve": []}'),
  '("{0,0,0,0}",0,1)', 'przywrócenie z rezerwy liczone raz');
select is(pg_temp.change('{"roster": [{"kind": 0, "level": 1}]}', '{"roster": [{"kind": 0, "level": 1}, {"kind": 1, "level": 1}]}'),
  '("{0,0,0,0}",50,0)', 'rekrutacja nowego rodzaju 50 zł');

-- stan zaufany wpisany wprost: Wódz na poziomie 2 kosztował 130 z 175 złota górnej granicy
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data, economy_credit) values
  ('00000000-0000-0000-0000-0000000788a1', 81, 12,
    pg_temp.castle(40, '{"roster": [{"kind": 0, "level": 2, "xp": 0, "perk": -1}], "attack": 0}'), '{0, 0, 0, 0}'),
  ('00000000-0000-0000-0000-0000000788b1', 82, 12, pg_temp.castle(170, '{"roster": []}'), '{0, 0, 0, 0}');
set local session_replication_role = origin;

-- ---- zwolnienie zwykłego generała ----
select is(private.checked_generals('00000000-0000-0000-0000-0000000788a1',
    '{"roster": [{"kind": 1, "level": 1}], "attack": 1}', 0) -> 'roster', '[]'::jsonb,
  'zwolnienie i rekrutacja w jednym zapisie: Łowczy nie mieści się w złocie (130 + 50 > 175)');
select pg_temp.as_player('00000000-0000-0000-0000-0000000788a1');
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(40, '{"roster": [], "attack": 0}')
  where player_id = '00000000-0000-0000-0000-0000000788a1'$$, 'A zwalnia Wodza');
reset role;
select is((select row(generals_dropped, generals_restored, data -> 'generals' -> 'attack')::text from public.castles
    where player_id = '00000000-0000-0000-0000-0000000788a1'), '("{130,0,100,0}",0,-1)',
  'serwer zapisał wydatek zwolnionego i zdjął go z ataku');
select is(private.ruler_gold_left('00000000-0000-0000-0000-0000000788a1', '{"roster": []}', 0), 45::bigint,
  'zwolnienie nie podnosi limitu złota (175 - 130)');
select is(private.checked_generals('00000000-0000-0000-0000-0000000788a1',
    '{"roster": [{"kind": 0, "level": 2}]}', 0) -> 'roster', '[]'::jsonb,
  'ponowna rekrutacja płaci od nowa: 130 + 130 > 175');

-- ---- zakup, rezerwa i przywrócenie ----
with g as (insert into public.shop_groups (name, sort_order, active) values ('Dwór', 1, true) returning id)
  insert into ids select 'g', id from g;
with x as (insert into public.shop_offers (group_id, slot, name, kind, general, price_gold, cooldown_minutes, active)
  values ((select id from ids where name = 'g'), 1, 'Wieszcz', 5, 3, 100, 60, true) returning id)
  insert into ids select 'seer', id from x;
set local role service_role;
select is((select general from public.claim_offer('00000000-0000-0000-0000-0000000788b1', (select id from ids where name = 'seer'))),
  3::smallint, 'B kupuje Wieszcza');
reset role;
select pg_temp.as_player('00000000-0000-0000-0000-0000000788b1');
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(170, '{"roster": [{"kind": 3, "level": 1}], "attack": 3}')
  where player_id = '00000000-0000-0000-0000-0000000788b1'$$, 'zapis po zakupie (serwer zdejmuje 100 zł)');
select lives_ok($$update public.castles set data = pg_temp.castle(70, '{"roster": [], "reserve": [{"kind": 3, "level": 1}], "attack": 3}')
  where player_id = '00000000-0000-0000-0000-0000000788b1'$$, 'zdjęcie Wieszcza do rezerwy za darmo');
reset role;
select is((select row(data -> 'generals' -> 'reserve', data -> 'generals' -> 'attack', generals_restored)::text
    from public.castles where player_id = '00000000-0000-0000-0000-0000000788b1'),
  '("[{""xp"": 0, ""kind"": 3, ""perk"": -1, ""level"": 1}]",-1,0)', 'Wieszcz w rezerwie, nie dowodzi atakiem');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle(70, '{"roster": [{"kind": 3, "level": 1}]}')
  where player_id = '00000000-0000-0000-0000-0000000788b1'$$, 'PT422', 'economy_too_fast', 'przywrócenie bez 50 zł odrzucone');
select lives_ok($$update public.castles set data = pg_temp.castle(20, '{"roster": [{"kind": 3, "level": 1}]}')
  where player_id = '00000000-0000-0000-0000-0000000788b1'$$, 'przywrócenie za 50 zł');
reset role;
select is((select row(generals_restored, data -> 'generals' ? 'reserve')::text from public.castles
    where player_id = '00000000-0000-0000-0000-0000000788b1'), '(1,f)', 'serwer policzył przywrócenie, rezerwa pusta');
select pg_temp.as_player('00000000-0000-0000-0000-0000000788b1');
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(20, '{"roster": []}')
  where player_id = '00000000-0000-0000-0000-0000000788b1'$$, 'zapis bez kupionego');
reset role;
select is((select row(data -> 'generals' -> 'reserve' -> 0 ->> 'kind', generals_dropped)::text from public.castles
    where player_id = '00000000-0000-0000-0000-0000000788b1'), '(3,"{0,0,0,0}")',
  'kupiony nie znika: serwer zostawia go w rezerwie, więc powrót płaci za przywrócenie');
select is(private.checked_generals('00000000-0000-0000-0000-0000000788b1',
    '{"roster": [], "reserve": [{"kind": 0, "level": 1}, {"kind": 7, "level": 1}]}', 1) -> 'reserve',
  '[{"kind": 3, "level": 1, "xp": 0, "perk": -1}]'::jsonb,
  'w rezerwie tylko kupiony generał ze sklepu (Wieszcz z zamku zostaje)');

-- ---- uprawnienia ----
select pg_temp.as_player('00000000-0000-0000-0000-0000000788b1');
set local role authenticated;
select throws_ok($$update public.castles set generals_dropped = '{0, 0, 0, 0}'
  where player_id = '00000000-0000-0000-0000-0000000788a1'$$, '42501', null, 'obcy gracz nie zmienia cudzego licznika');
select throws_ok($$update public.castles set generals_restored = 0
  where player_id = '00000000-0000-0000-0000-0000000788b1'$$, '42501', null, 'gracz nie zmienia własnego licznika');
reset role;

select * from finish();
rollback;
