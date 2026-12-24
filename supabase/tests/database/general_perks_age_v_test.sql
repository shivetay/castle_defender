-- Testy perków epoki V (#1265, ADR 0223, migracja `*_general_perks_age_v.sql`), uruchamiane przez `supabase test db`.
-- Kryteria: Saper (15) w tematach oblężenie i obrona, Taktyk (16) w pozostałych; zamek epoki IV nie wyśle z nimi generała,
-- zamek epoki V tak; perk innego tematu odpada.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(8);

create function pg_temp.castle(p_manor integer, p_done jsonb) returns jsonb language sql as $$
  select jsonb_build_object(
    'grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 4, 4))),
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb, 'research', jsonb_build_object('done', p_done),
    'generals', '{"roster": [{"kind": 0, "level": 3, "perk": 16}, {"kind": 5, "level": 5, "perk": 6, "perk2": 15},
      {"kind": 2, "level": 3, "perk": 16}]}'::jsonb)
$$;
create temp table c1265 on commit drop as select
  pg_temp.castle(16, '["O1", "G1", "A7", "G6", "A12"]') as age4,
  pg_temp.castle(21, '["O1", "G1", "A7", "G6", "A12", "O14"]') as age5;

select is(array(select private.general_perk_age(p) from generate_series(15, 16) p), '{4, 4}'::integer[], 'oba perki z epoki V');
select cmp_ok(private.general_perk_max(), '>=', 16, 'zakres perka co najmniej do 16');
select ok(not exists (select 1 from private.general_kind_perks() k where (15 = any (k.perks)) = (16 = any (k.perks))),
  'każdy rodzaj ma dokładnie jeden z nich');
select ok(not exists (select 1 from private.general_kind_perks() k where (15 = any (k.perks)) <> (14 = any (k.perks))),
  'Saper tam, gdzie Artylerzysta: oblężenie i obrona');
select is(private.castle_general((select age4 from c1265), 0) -> 'perk', '-1'::jsonb, 'epoka IV: Wódz bez Taktyka');
select is(private.castle_general((select age5 from c1265), 0) -> 'perk', '16'::jsonb, 'epoka V: Wódz z Taktykiem');
select is(private.castle_general((select age5 from c1265), 5), '{"kind": 5, "level": 5, "perk": 6, "perk2": 15}'::jsonb,
  'Mistrz tarana z Saperem na drugim miejscu');
select is(private.castle_general((select age5 from c1265), 2) -> 'perk', '-1'::jsonb, 'Budowniczy kopców bez Taktyka');

select * from finish();
rollback;
