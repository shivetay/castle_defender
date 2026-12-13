-- Testy limitu wytwórców (ADR 0150, migracja `*_producer_limits.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: wytwórcy mają limit 4 w każdej epoce Dworu plus kupione miejsca (najwyżej 4: 300, 800, 1500 i 2500 zł);
-- Odlewnia dział nie ma miejsc za złoto (stoi jedna na zamek); limity gospodarki zostają; nowy wytwórca ponad limit
-- odrzucony, zamek już ponad limitem przechodzi, dopóki liczby nie zwiększa; zakup miejsca wytwórcy przyjmuje wyzwalacz
-- i liczy w bilansie złota. Te same liczby liczy `tests/test_building_limit.gd`. Testy biegną też na projekcie w chmurze,
-- w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(17);

-- ---- limit z epoki Dworu i kupionych miejsc ----
select is(private.building_count_limit(6, 1, '{}'), 4::bigint, 'Chata łowczego, Dwór I.1: 4');
select is(private.building_count_limit(36, 11, '{}'), 4::bigint, 'Kuźnia, Dwór III.1: dalej 4');
select is(private.building_count_limit(44, 25, '{}'), 4::bigint, 'Prochownia, Dwór V.5: dalej 4');
select is(private.building_count_limit(49, 6, '{"49": 4}'), 8::bigint, 'Powroźnik z czterema miejscami: 4 + 4');
select is(private.building_count_limit(51, 21, '{}'), null::bigint, 'Odlewnia dział bez tego limitu');
select is(private.building_count_limit(4, 6, '{}'), 6::bigint, 'Chata drwala dalej 6 w epoce II');
select is(private.building_count_limit(25, 25, '{}'), 9::bigint, 'Magazyn dalej 9 w epoce V');
select ok('6' = any (private.building_slot_kinds()) and '49' = any (private.building_slot_kinds())
  and not ('51' = any (private.building_slot_kinds())), 'rodzaje z miejscami: wytwórcy bez Odlewni dział');
select is(private.building_slots_gold('{"6": 1, "36": 4}'), 5400::bigint, 'ceny wytwórców: 300 + 5100');
select is(private.building_slots_gold('{"51": 2}'), 0::bigint, 'Odlewnia dział nic nie kosztuje');

-- ---- nowy wytwórca ponad limit ----
-- Zamek z Dworem `p_manor` i `p_n` budynkami `p_kind` (ostatni na poziomie `p_last`, 0 = plac budowy).
create function pg_temp.grid(p_manor integer, p_kind integer, p_n integer, p_last integer default 1)
returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2))
    || coalesce((select jsonb_agg(jsonb_build_array(10 + i, p_kind, case when i = p_n then p_last else 1 end, i * 3, 0, 2, 2)
      order by i) from generate_series(1, p_n) i), '[]'::jsonb)))
$$;

select ok(private.building_limit_problem(pg_temp.grid(1, 6, 4), pg_temp.grid(1, 6, 5, 0), '{}'),
  'piąta Chata łowczego odrzucona');
select ok(private.building_limit_problem(pg_temp.grid(21, 36, 4), pg_temp.grid(21, 36, 5, 0), '{}'),
  'piąta Kuźnia odrzucona też w epoce V');
select ok(not private.building_limit_problem(pg_temp.grid(1, 6, 4), pg_temp.grid(1, 6, 5, 0), '{"6": 1}'),
  'z kupionym miejscem przechodzi');
select ok(not private.building_limit_problem(pg_temp.grid(11, 37, 7), pg_temp.grid(11, 37, 7), '{}'),
  'zamek ponad limitem bez nowego wytwórcy przechodzi');
select ok(private.building_limit_problem(pg_temp.grid(11, 37, 6), pg_temp.grid(11, 37, 7, 0), '{}'),
  'ponowna budowa ponad limit odrzucona');

-- ---- zakup miejsca wytwórcy przy zapisie gracza ----
insert into auth.users (id) values ('00000000-0000-0000-0000-000000150a01');

create function pg_temp.castle(p_slots jsonb, p_gold integer) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, 1, 30, 30, 2, 2))),
    'queue', jsonb_build_object('orders', '[]'::jsonb, 'building_slots', p_slots),
    'economy', jsonb_build_object('amounts', jsonb_build_array(0, 0, 0, p_gold)))
$$;
grant execute on function pg_temp.castle(jsonb, integer) to authenticated;

-- Stan wpisany wprost (bez wyzwalaczy); złoto ma pokrycie z Poborcy (2000 zł).
set local session_replication_role = replica;
insert into public.castles (player_id, map_seed, save_version, data, economy_credit) values
  ('00000000-0000-0000-0000-000000150a01', 150, 12, pg_temp.castle('{}', 1000), '{0, 0, 0, 0}');
insert into public.castle_tax (player_id, paid) values ('00000000-0000-0000-0000-000000150a01', 2000);
set local session_replication_role = origin;

select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000000150a01", "role": "authenticated"}', true);
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle('{"36": 1}', 700)
  where player_id = '00000000-0000-0000-0000-000000150a01'$$, 'miejsce Kuźni za 300 zł');
reset role;
select is((select c.building_slots from public.castles c where c.player_id = '00000000-0000-0000-0000-000000150a01'),
  '{"36": 1}'::jsonb, 'serwer zapisał kupione miejsce Kuźni');

select * from finish();
rollback;
