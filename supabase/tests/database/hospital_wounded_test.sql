-- Testy Szpitala od poziomu 16 (#617, ADR 0199), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: gotowy Szpital (HOSPITAL = 63) na poziomie 16 i wyżej daje 30% rannych, najwyższy procent bez sumowania z U2;
-- Szpital 15 i plac budowy nie leczą; zły zapis budynków nie podnosi procentu; Szpitala ponad poziomem Dworu (treść
-- z wyższej epoki niż zamek) zapis zamku nie przyjmie; klient nie woła funkcji procentu.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(11);

create function pg_temp.castle(manor int, hospital int, done text) returns jsonb language sql as $$
  select jsonb_build_object(
    'grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, manor, 30, 30, 2, 2),
      jsonb_build_array(2, 63, hospital, 40, 40, 2, 2))),
    'research', jsonb_build_object('done', done::jsonb));
$$;

select is(private.wounded_percent(pg_temp.castle(16, 16, '["U2"]')), 30, 'Szpital 16: 30%');
select is(private.wounded_percent(pg_temp.castle(20, 20, '["U2"]')), 30, 'Szpital 20: dalej 30%, bez sumowania');
select is(private.wounded_percent(pg_temp.castle(16, 15, '["U2"]')), 10, 'Szpital 15: samo U2');
select is(private.wounded_percent(pg_temp.castle(16, 0, '["U2"]')), 10, 'plac budowy nie leczy');
select is(private.wounded_percent(pg_temp.castle(16, 16, '[]')), 30, 'Szpital nie potrzebuje U2');
select is(private.wounded_percent(pg_temp.castle(16, 15, '[]')), 0, 'bez U2 i bez Szpitala 16: 0');
select is(private.wounded_percent(
  '{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2], [2, 63, "16", 40, 40, 2, 2]]}, "research": {"done": ["U2"]}}'),
  10, 'poziom jako tekst się nie liczy');
select is(private.wounded_percent('{"grid": {"buildings": 63}, "research": {"done": ["U2"]}}'), 10,
  'zły zapis budynków: samo U2');

-- Szpital 16 przy Dworze 11 to treść z epoki wyższej niż zamek: zapis zamku go nie przyjmie
select is(private.castle_buildings_problem(pg_temp.castle(11, 16, '["U2"]')), 'building_over_manor',
  'Szpital ponad poziomem Dworu odrzucony');

select ok(not has_function_privilege('authenticated', 'private.wounded_percent(jsonb)', 'execute'),
  'zalogowany gracz nie woła procentu rannych');
select ok(not has_function_privilege('anon', 'private.wounded_percent(jsonb)', 'execute'),
  'anonim nie woła procentu rannych');

select * from finish();
rollback;
