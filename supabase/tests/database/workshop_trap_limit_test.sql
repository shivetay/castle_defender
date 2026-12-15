-- Limit pułapek z Warsztatu oblężniczego (#1120, ADR 0165), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: +1 za poziom Warsztatu, najwyżej +5, plac budowy bez premii; obrona w nowym limicie przechodzi, ponad
-- limit i bez Warsztatu to `bad_defense`; gracz nie woła funkcji sam.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(11);

-- zamek: Dwór `manor`, Warsztat `workshop` (null: bez Warsztatu) i `traps` pułapek
create function pg_temp.castle(manor int, workshop int, traps int) returns jsonb language sql as $$
  select jsonb_build_object(
    'grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, manor, 30, 30, 4, 4))
      || case when workshop is null then '[]'::jsonb
        else jsonb_build_array(jsonb_build_array(2, 46, workshop, 40, 30, 2, 2)) end),
    'research', '{"done": ["G18"]}'::jsonb,
    'defense', jsonb_build_object('traps',
      (select coalesce(jsonb_agg(jsonb_build_array(0, 10 + i, 20, 0)), '[]'::jsonb) from generate_series(1, traps) i)))
$$;

select is(private.trap_limit(pg_temp.castle(5, null, 0)), 10::bigint, 'bez Warsztatu: sam Dwór');
select is(private.trap_limit(pg_temp.castle(5, 0, 0)), 10::bigint, 'plac budowy Warsztatu bez premii');
select is(private.trap_limit(pg_temp.castle(5, 1, 0)), 11::bigint, 'Warsztat 1: +1');
select is(private.trap_limit(pg_temp.castle(5, 5, 0)), 15::bigint, 'Warsztat 5: +5');
select is(private.trap_limit(pg_temp.castle(20, 20, 0)), 45::bigint, 'Warsztat IV.5: najwyżej +5');
select is(private.trap_limit(pg_temp.castle(5, -3, 0)), 10::bigint, 'ujemny poziom nie obniża limitu');

select is(private.defense_problem(pg_temp.castle(5, 5, 15)), null, '15 pułapek z Warsztatem 5 przechodzi');
select is(private.defense_problem(pg_temp.castle(5, 5, 16)), 'bad_defense', 'szesnasta pułapka ponad limit');
select is(private.defense_problem(pg_temp.castle(5, null, 11)), 'bad_defense', 'jedenasta pułapka bez Warsztatu');

set local role authenticated;
select throws_ok($$select private.trap_limit('{}'::jsonb)$$, '42501', null, 'gracz nie wywoła trap_limit');
reset role;
set local role anon;
select throws_ok($$select private.trap_limit('{}'::jsonb)$$, '42501', null, 'anon nie wywoła trap_limit');
reset role;

select * from finish();
rollback;
