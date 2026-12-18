-- Raport zwiadu pokazuje oddziały każdego rodzaju jednostki (docs/LEKCJE.md, L24), uruchamiane przez `supabase test db`
-- (pgTAP). Wcześniej `private.scout_intel` brał rodzaje 0..15, więc Halabardnik, Muszkieter i inne nowsze jednostki
-- wypadały z raportu bez śladu.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(6);

-- raport z całej mapy dla jednego oddziału (id 1) rodzaju `p_unit` z rozkazem na 20,21
create function pg_temp.squads(p_unit integer, p_defense jsonb default '{"orders": [[1, 0, 20, 21, []]]}',
    p_region integer[] default array[0, 0, 64, 64])
returns jsonb language sql as $$
  select private.scout_intel(jsonb_build_object('recruitment', jsonb_build_object('squads',
    jsonb_build_array(jsonb_build_array(1, p_unit, 5)))), p_defense, p_region) -> 'squads'
$$;

select is(pg_temp.squads(15), '[[4, 20, 21]]'::jsonb, 'Wóz (15): ostatni rodzaj sprzed poprawki');
select is(pg_temp.squads(17), '[[1, 20, 21]]'::jsonb, 'Halabardnik (17): oddział ciężki');
select is(pg_temp.squads(41), '[[2, 20, 21]]'::jsonb, 'Muszkieter (41): oddział strzelecki');
select is(pg_temp.squads(17, '{"orders": [[1, 0, 20, 21, []]], "trace": [1, 40, 41]}'), '[[1, 40, 41]]'::jsonb,
  'fałszywy ślad Halabardnika: tylko kratka śladu');
select is(pg_temp.squads(17, p_region => array[0, 0, 10, 10]), '[]'::jsonb, 'oddział poza obszarem zwiadu dalej ukryty');

-- 64 oddziały (limit rozkazów), każdy innego rodzaju: żaden nie wypada, klasa z private.unit_class
select is(
  private.scout_intel(
    jsonb_build_object('recruitment', jsonb_build_object('squads',
      (select jsonb_agg(jsonb_build_array(u + 1, u, 1) order by u) from generate_series(0, 63) u))),
    jsonb_build_object('orders', (select jsonb_agg(jsonb_build_array(u + 1, 0, u, 0, '[]'::jsonb) order by u)
      from generate_series(0, 63) u)),
    array[0, 0, 64, 64]) -> 'squads',
  (select jsonb_agg(jsonb_build_array(private.unit_class(u), u, 0) order by u) from generate_series(0, 63) u),
  'rodzaje 0..63: każdy oddział w raporcie');

select * from finish();
rollback;
