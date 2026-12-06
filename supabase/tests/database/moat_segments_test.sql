-- Testy odcinków Fosy suchej i Fosy wodnej (#665, migracja `*_moat_segments.sql`), uruchamiane przez `supabase test db`
-- (pgTAP). Kryteria: kratki z `extra_ids` przy fosie są opłacone jak zlecenie z kolejki, odcinek 3 kratek Fosy suchej
-- kosztuje materiały ×3 i 5 zł, zapis bez tego kosztu jest odrzucony, zlecenie w toku trwa czas ×3, Fosa wodna też
-- tworzy odcinek, a mieszany odcinek (fosa sucha z wodną albo z wałem) się nie liczy. Te same liczby liczy
-- `tests/test_moat_segments.gd`. Gracz nie woła funkcji serwera.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(11);

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000665a1');
update public.players set attack_rating = 66510, defense_rating = 66510, age = 0 where id = '00000000-0000-0000-0000-0000000665a1';

-- Zamek jak w `wall_segments_test.sql` (Dwór 1, donżon, Chata drwala 1, Koszary 1) z budynkami `p_more`,
-- zapasami `p_amounts` i kolejką `p_queue`.
create function pg_temp.castle(p_amounts jsonb, p_more jsonb default '[]', p_queue jsonb default '[]') returns jsonb
language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings',
      '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2], [3, 4, 1, 10, 10, 2, 2], [4, 18, 1, 50, 50, 3, 3]]'::jsonb
        || p_more),
    'economy', jsonb_build_object('amounts', p_amounts),
    'queue', jsonb_build_object('orders', p_queue),
    'research', jsonb_build_object('done', '[]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb))
$$;
grant execute on function pg_temp.castle(jsonb, jsonb, jsonb) to authenticated;

create function pg_temp.push(p_castle jsonb) returns void language sql as $$
  update public.castles set data = p_castle where player_id = '00000000-0000-0000-0000-0000000665a1'
$$;
grant execute on function pg_temp.push(jsonb) to authenticated;

create function pg_temp.as_a() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000665a1", "role": "authenticated"}', true)
$$;

-- Trzy place budowy Fosy suchej (rodzaj 26) i zlecenie odcinka: główna kratka 10, dodatkowe 11 i 12.
create function pg_temp.sites() returns jsonb language sql as $$
  select '[[10, 26, 0, 20, 20, 1, 1], [11, 26, 0, 21, 20, 1, 1], [12, 26, 0, 22, 20, 1, 1]]'::jsonb
$$;
create function pg_temp.segment() returns jsonb language sql as $$
  select '[{"building_id": 10, "extra_ids": [11, 12], "kind": 26, "level": 1, "cost": [15, 0, 45, 5],
    "duration_ms": 15000, "start_ms": 0}]'::jsonb
$$;
grant execute on function pg_temp.sites() to authenticated;
grant execute on function pg_temp.segment() to authenticated;

-- ---- funkcje ----
select is((select array[cardinality(s.extra_ids), s.gold] from private.segment_orders(
    pg_temp.castle('[0, 0, 0, 0]', pg_temp.sites(), pg_temp.segment())) s), '{2, 5}'::bigint[],
  'fosa sucha: odcinek 3 kratek i 5 zł');
select is((select count(*) from private.build_paid(pg_temp.castle('[0, 0, 0, 0]', pg_temp.sites(), pg_temp.segment())) p
    where p.queued), 3::bigint, 'trzy kratki opłacone jak zlecenie');
select is(private.queue_head_ms(pg_temp.castle('[0, 0, 0, 0]', pg_temp.sites(), pg_temp.segment())), 15000::bigint,
  'zlecenie w toku: 5 s × 3 kratki');
select is((select f.spend from private.build_flow(pg_temp.castle('[0, 0, 0, 0]'),
    pg_temp.castle('[0, 0, 0, 0]', pg_temp.sites(), pg_temp.segment())) f), '{15, 0, 45, 5}'::bigint[],
  'wydatek odcinka fosy: materiały ×3 i 5 zł');
select is((select array[cardinality(s.extra_ids), s.gold] from private.segment_orders(pg_temp.castle('[0, 0, 0, 0]',
    '[[10, 39, 0, 20, 20, 1, 1], [11, 39, 0, 21, 20, 1, 1]]'::jsonb,
    '[{"building_id": 10, "extra_ids": [11], "level": 11}]'::jsonb)) s), '{1, 2}'::bigint[],
  'fosa wodna: odcinek 2 kratek i 2 zł');
select is((select s.extra_ids from private.segment_orders(pg_temp.castle('[0, 0, 0, 0]',
    pg_temp.sites() || '[[13, 39, 0, 23, 20, 1, 1], [14, 0, 0, 24, 20, 1, 1]]'::jsonb,
    '[{"building_id": 10, "extra_ids": [13, 14], "level": 1}]'::jsonb)) s), '{}'::bigint[],
  'mieszany odcinek: fosa wodna i wał przy suchej się nie liczą');

-- ---- zapis gracza ----
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000665a1', 6651, 12, pg_temp.castle('[500, 300, 300, 50]'));

set local role authenticated;
select pg_temp.as_a();
select throws_ok($$select pg_temp.push(pg_temp.castle('[495, 300, 285, 50]', pg_temp.sites(), pg_temp.segment()))$$,
  'PT422', 'economy_too_fast', 'odcinek fosy z kosztem jednej kratki odrzucony');
select throws_ok($$select pg_temp.push(pg_temp.castle('[485, 300, 255, 50]', pg_temp.sites(), pg_temp.segment()))$$,
  'PT422', 'economy_too_fast', 'odcinek fosy bez dopłaty w złocie odrzucony');
select lives_ok($$select pg_temp.push(pg_temp.castle('[485, 300, 255, 45]', pg_temp.sites(), pg_temp.segment()))$$,
  'odcinek fosy 3 kratek: materiały ×3 i 5 zł');
select lives_ok($$select pg_temp.push(pg_temp.castle('[500, 300, 300, 50]'))$$,
  'anulowanie: pełny zwrot ze złotem');
reset role;
select is((select c.data -> 'economy' -> 'amounts' from public.castles c
    where c.player_id = '00000000-0000-0000-0000-0000000665a1'), '[500, 300, 300, 50]'::jsonb, 'zapasy po zwrocie');

select * from finish();
rollback;
