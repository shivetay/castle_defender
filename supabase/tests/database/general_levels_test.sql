-- Testy poziomów generała 4 i 5 i drugiego perka (#1264, ADR 0222, migracja `*_general_levels_4_5.sql`), uruchamiane przez
-- `supabase test db`.
-- Kryteria: poziom 4 od epoki IV, poziom 5 od epoki V, oba tylko z pokryciem w PD i złocie z PvP; drugi perk od poziomu 5,
-- z tematu rodzaju, inny niż pierwszy; zmiana kosztuje 50 złota, a wybranego perka nie da się zdjąć za darmo.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(25);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000001264a1'),  -- A: pokrycie poziomu 5
  ('00000000-0000-0000-0000-0000001264b1'),  -- B: o jedną bitwę PvP za mało PD
  ('00000000-0000-0000-0000-0000001264c1'),  -- C: za mało złota z PvP
  ('00000000-0000-0000-0000-0000001264d1');  -- D: obrońca
update public.players set attack_rating = 63840, defense_rating = 63840, age = 0
where id::text like '00000000-0000-0000-0000-0000001264%';

create function pg_temp.change(p_old text, p_new text) returns text language sql as $$
  select row(c.dropped, c.gold, c.restored)::text from private.generals_change(p_old::jsonb, p_new::jsonb) c
$$;
-- pierwszy generał, który zostaje w zapisie gracza `p_who` (a1, b1, c1) z zamku epoki `p_age`
create function pg_temp.kept(p_who text, p_general text, p_age integer) returns jsonb language sql as $$
  select private.checked_generals(('00000000-0000-0000-0000-0000001264' || p_who)::uuid,
    jsonb_build_object('roster', jsonb_build_array(p_general::jsonb)), p_age) -> 'roster' -> 0
$$;

-- Poziom 5 to 1600 PD z PvP (40 bitew po 40) i 800 złota z PvP.
insert into public.attacks (attacker_id, defender_id, battle_seed, status, result, loot, finished_at, castle_snapshot,
  defense_snapshot)
select ('00000000-0000-0000-0000-0000001264' || w.who)::uuid, '00000000-0000-0000-0000-0000001264d1', 100 + g, 'finished',
  '{"won": true, "percent": 60, "stars": [false, true, true]}', array[0, 0, 0, w.gold], now(), '{}', '{}'
from (values ('a1', 40, 40), ('b1', 39, 40), ('c1', 60, 13)) as w(who, battles, gold)
cross join lateral generate_series(1, w.battles) g;

-- ---- poziomy ----
select is(private.general_spend(0, 5, 10), '{930, 800, 1710, 1610}'::bigint[], 'wydatek na zwykłego generała poziomu 5');
select is(private.general_spend(0, 3, 0), '{280, 150, 400, 300}'::bigint[], 'poziom 3 jak dotąd');
select is(private.general_spend(0, 1, 40), '{50, 0, 40, 0}'::bigint[], 'poziom 1 jak dotąd');
select is(pg_temp.kept('a1', '{"kind": 0, "level": 5, "perk": 4, "perk2": 1}', 4),
  '{"kind": 0, "level": 5, "xp": 0, "perk": 4, "perk2": 1}'::jsonb, 'epoka V: poziom 5 z dwoma perkami');
select is(pg_temp.kept('a1', '{"kind": 0, "level": 5, "perk": 4, "perk2": 1}', 3),
  '{"kind": 0, "level": 4, "xp": 0, "perk": 4}'::jsonb, 'epoka IV: najwyżej poziom 4, bez drugiego perka');
select is(pg_temp.kept('a1', '{"kind": 0, "level": 5, "perk": 4}', 2) -> 'level', '3'::jsonb, 'epoka III: najwyżej poziom 3');
select is(pg_temp.kept('b1', '{"kind": 0, "level": 5, "perk": 4}', 4) -> 'level', '4'::jsonb, 'bez PD z PvP zostaje poziom 4');
select is(pg_temp.kept('c1', '{"kind": 0, "level": 5, "perk": 4}', 4) -> 'level', '4'::jsonb,
  'bez złota z PvP zostaje poziom 4');
select is(pg_temp.kept('a1', '{"kind": 0, "level": 6, "perk": 4}', 4) -> 'level', '1'::jsonb, 'poziomu 6 nie ma');
select is(pg_temp.kept('b1', '{"kind": 0, "level": 4, "xp": 800, "perk": 4}', 4) -> 'xp', '760'::jsonb,
  'niewydane PD najwyżej tyle, ile zostało z PvP');

-- ---- drugi perk ----
select is(pg_temp.kept('a1', '{"kind": 0, "level": 5, "perk": 4, "perk2": 4}', 4) -> 'perk2', null, 'dwa razy ten sam odpada');
select is(pg_temp.kept('a1', '{"kind": 0, "level": 5, "perk": 4, "perk2": 5}', 4) -> 'perk2', null, 'perk innego tematu odpada');
select is(pg_temp.kept('a1', '{"kind": 0, "level": 4, "perk": 4, "perk2": 1}', 4) -> 'perk2', null, 'poziom 4 bez drugiego perka');
create temp table c1264 on commit drop as select jsonb_build_object(
  'grid', '{"buildings": [[1, 5, 21, 30, 30, 4, 4]]}'::jsonb, 'research', '{"done": ["O1", "G1", "A7", "G6", "A12", "O14"]}'::jsonb,
  'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
  'generals', '{"roster": [{"kind": 0, "level": 5, "xp": 0, "perk": 4, "perk2": 1}, {"kind": 1, "level": 5, "perk": 5, "perk2": 5},
    {"kind": 2, "level": 4, "perk": 10, "perk2": 11}]}'::jsonb) as data;
select is(private.castle_general((select data from c1264), 0), '{"kind": 0, "level": 5, "perk": 4, "perk2": 1}'::jsonb,
  'generał ataku idzie z dwoma perkami');
select is(private.castle_general((select data from c1264), 1), '{"kind": 1, "level": 5, "perk": 5}'::jsonb,
  'powtórzony perk nie idzie do bitwy');
select is(private.castle_general((select data from c1264), 2), '{"kind": 2, "level": 4, "perk": 10}'::jsonb,
  'poziom 4 idzie z jednym');

-- ---- różnica zapisów ----
select is(pg_temp.change('{"roster": [{"kind": 0, "level": 3, "perk": 4}]}', '{"roster": [{"kind": 0, "level": 5, "perk": 4}]}'),
  '("{0,0,0,0}",650,0)', 'awans z 3 na 5 kosztuje 650 złota');
select is(pg_temp.change('{"roster": [{"kind": 0, "level": 5, "perk": 4}]}', '{"roster": [{"kind": 0, "level": 5, "perk": 4, "perk2": 1}]}'),
  '("{0,0,0,0}",0,0)', 'pierwszy wybór drugiego perka za darmo');
select is(pg_temp.change('{"roster": [{"kind": 0, "level": 5, "perk": 4, "perk2": 1}]}',
    '{"roster": [{"kind": 0, "level": 5, "perk": 4, "perk2": 2}]}'), '("{0,0,0,0}",0,1)', 'zmiana drugiego: jedna opłata');
select is(pg_temp.change('{"roster": [{"kind": 0, "level": 5, "perk": 4, "perk2": 1}]}',
    '{"roster": [{"kind": 0, "level": 5, "perk": 1, "perk2": 4}]}'), '("{0,0,0,0}",0,2)', 'zmiana obu: dwie opłaty');
select is(pg_temp.change('{"roster": [{"kind": 0, "level": 5, "perk": 4}]}', '{"roster": []}'),
  '("{930,800,1700,1600}",0,0)', 'zwolniony generał poziomu 5 zwraca do bilansu cały wydatek');
select is(private.generals_kept('{"roster": [{"kind": 3, "level": 5, "xp": 0, "perk": 12, "perk2": 1}]}', '{"roster": []}') -> 'reserve',
  '[{"kind": 3, "level": 5, "xp": 0, "perk": 12, "perk2": 1}]'::jsonb, 'kupiony wraca do rezerwy z oboma perkami');

-- ---- zamek na serwerze ----
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data)
select '00000000-0000-0000-0000-0000001264a1', 91, 12,
  jsonb_set(data, '{generals}', '{"roster": [{"kind": 0, "level": 5, "xp": 0, "perk": 4, "perk2": 1}]}') from c1264;
set local session_replication_role = origin;
select is(pg_temp.kept('a1', '{"kind": 0, "level": 5, "xp": 0, "perk": 4}', 4) -> 'perk2', '1'::jsonb,
  'zapis bez drugiego perka zostawia wybrany');
select is(pg_temp.kept('a1', '{"kind": 0, "level": 5, "xp": 0, "perk": 4, "perk2": 5}', 4) -> 'perk2', '1'::jsonb,
  'zapis ze złym drugim perkiem też');
select ok(not has_function_privilege('authenticated', 'private.general_levels()', 'execute'), 'gracz nie woła general_levels');

select * from finish();
rollback;
