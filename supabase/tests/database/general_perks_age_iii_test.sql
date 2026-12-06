-- Testy perków generałów epoki III (#790, migracja `*_general_perks_age_iii.sql`), uruchamiane przez `supabase test db`.
-- Kryteria: katalog ma perki 2..3 z epoki III, perk 4 jest nieznany; generał ataku z zamku epoki II idzie bez perka,
-- z zamku epoki III z perkiem. Zapis zamku (`checked_generals`) zdejmuje perk tym samym warunkiem `general_perk_age`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(5);

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000790a1');
update public.players set attack_rating = 63500, defense_rating = 63500, age = 0 where id = '00000000-0000-0000-0000-0000000790a1';

-- ---- katalog ----
select is(array(select private.general_perk_age(p) from generate_series(2, 3) p), '{2, 2}'::integer[],
  'Natchniony i Mistrz pułapek z epoki III');
select is(private.general_perk_max(), 3, 'zakres perka do 3');
select is(private.general_perk_age(4), 2147483647, 'perk 4 spoza katalogu');

-- ---- generał ataku ----
create temp table c790 on commit drop as select
  '{"grid": {"buildings": [[1, 5, 6, 0, 0, 4, 4]]}, "research": {"done": ["O1", "G1", "A7"]},
    "generals": {"roster": [{"kind": 1, "level": 3, "perk": 3}]}}'::jsonb as age2,
  '{"grid": {"buildings": [[1, 5, 11, 0, 0, 4, 4]]}, "research": {"done": ["O1", "G1", "A7", "G6"]},
    "generals": {"roster": [{"kind": 1, "level": 3, "perk": 3}]}}'::jsonb as age3;
select is(private.castle_general((select age2 from c790), 1), '{"kind": 1, "level": 3, "perk": -1}'::jsonb,
  'zamek epoki II: generał ataku bez Mistrza pułapek');
select is(private.castle_general((select age3 from c790), 1), '{"kind": 1, "level": 3, "perk": 3}'::jsonb,
  'zamek epoki III: generał ataku z Mistrzem pułapek');

select * from finish();
rollback;
