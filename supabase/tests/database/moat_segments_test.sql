-- Testy odcinków Fosy suchej i Fosy wodnej (#665, migracja `*_moat_segments.sql`), uruchamiane przez `supabase test db`
-- (pgTAP). Kryteria: kratki z `extra_ids` przy fosie są opłacone jak zlecenie z kolejki, odcinek 3 kratek Fosy suchej
-- kosztuje materiały ×3 i 3 zł, zapis bez tego kosztu jest odrzucony, zlecenie w toku trwa czas ×3, Fosa wodna też
-- tworzy odcinek i płaci każdą kratkę od poziomu 11 (L22), a mieszany odcinek (fosa sucha z wodną albo z wałem) się nie liczy. Te same liczby liczy
-- `tests/test_moat_segments.gd`. Gracz nie woła funkcji serwera.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(17);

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
  select '[{"building_id": 10, "extra_ids": [11, 12], "kind": 26, "level": 1, "cost": [15, 0, 45, 3],
    "duration_ms": 15000, "start_ms": 0}]'::jsonb
$$;
grant execute on function pg_temp.sites() to authenticated;
grant execute on function pg_temp.segment() to authenticated;

-- ---- funkcje ----
select is((select array[cardinality(s.extra_ids), s.gold] from private.segment_orders(
    pg_temp.castle('[0, 0, 0, 0]', pg_temp.sites(), pg_temp.segment())) s), '{2, 3}'::bigint[],
  'fosa sucha: odcinek 3 kratek i 3 zł');
select is((select count(*) from private.build_paid(pg_temp.castle('[0, 0, 0, 0]', pg_temp.sites(), pg_temp.segment())) p
    where p.queued), 3::bigint, 'trzy kratki opłacone jak zlecenie');
select is(private.queue_head_ms(pg_temp.castle('[0, 0, 0, 0]', pg_temp.sites(), pg_temp.segment())), 15000::bigint,
  'zlecenie w toku: 5 s × 3 kratki');
select is((select f.spend from private.build_flow(pg_temp.castle('[0, 0, 0, 0]'),
    pg_temp.castle('[0, 0, 0, 0]', pg_temp.sites(), pg_temp.segment())) f), '{15, 0, 45, 3}'::bigint[],
  'wydatek odcinka fosy: materiały ×3 i 3 zł');
select is((select array[cardinality(s.extra_ids), s.gold] from private.segment_orders(pg_temp.castle('[0, 0, 0, 0]',
    '[[10, 39, 0, 20, 20, 1, 1], [11, 39, 0, 21, 20, 1, 1]]'::jsonb,
    '[{"building_id": 10, "extra_ids": [11], "level": 11}]'::jsonb)) s), '{1, 1}'::bigint[],
  'fosa wodna: odcinek 2 kratek i 1 zł');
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
select lives_ok($$select pg_temp.push(pg_temp.castle('[485, 300, 255, 47]', pg_temp.sites(), pg_temp.segment()))$$,
  'odcinek fosy 3 kratek: materiały ×3 i 3 zł');
select lives_ok($$select pg_temp.push(pg_temp.castle('[500, 300, 300, 50]'))$$,
  'anulowanie: pełny zwrot ze złotem');
reset role;
select is((select c.data -> 'economy' -> 'amounts' from public.castles c
    where c.player_id = '00000000-0000-0000-0000-0000000665a1'), '[500, 300, 300, 50]'::jsonb, 'zapasy po zwrocie');

-- ---- Fosa wodna (od poziomu 11): każda kratka odcinka płaci od startu rodzaju (docs/LEKCJE.md, L22) ----
-- Zamek epoki III z Magazynem, O10, zapasami `p_amounts` i odcinkiem z `p_n` kratek w kolejce (0: bez odcinka).
create function pg_temp.wet(p_amounts jsonb, p_n integer, p_level integer default 11) returns jsonb language sql as $$
  select jsonb_set(jsonb_set(pg_temp.castle(p_amounts, '[[5, 25, 1, 20, 50, 2, 2]]'::jsonb ||
      coalesce((select jsonb_agg(jsonb_build_array(9 + i, 39, 0, 19 + i, 20, 1, 1)) from generate_series(1, p_n) i), '[]'::jsonb),
      case when p_n = 0 then '[]'::jsonb else jsonb_build_array(jsonb_build_object('building_id', 10, 'kind', 39,
        'level', p_level, 'start_ms', 0,
        'extra_ids', coalesce((select jsonb_agg(9 + i) from generate_series(2, p_n) i), '[]'::jsonb))) end),
    '{grid,buildings,0,2}', '15'), '{research,done}',
    '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "G22", "G23", "A48", "A8", "O2", "O3", "O6", "O10", "G30", "G31"]')
$$;
grant execute on function pg_temp.wet(jsonb, integer, integer) to authenticated;
select is((select f.spend from private.build_flow(pg_temp.wet('[0, 0, 0, 0]', 0), pg_temp.wet('[0, 0, 0, 0]', 3)) f),
  '{960, 1920, 1440, 3}'::bigint[], 'odcinek 3 kratek Fosy wodnej: poziom 11 ×3 i 3 zł');
select is((select f.spend from private.build_flow(pg_temp.wet('[0, 0, 0, 0]', 0), pg_temp.wet('[0, 0, 0, 0]', 2, 12)) f),
  '{1440, 2880, 2160, 1}'::bigint[], 'odcinek 2 kratek od razu na III.2: poziomy 11 i 12 ×2');

-- stan początkowy bez wyzwalaczy i z czystym kredytem
set local session_replication_role = replica;
delete from public.castles where player_id = '00000000-0000-0000-0000-0000000665a1';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000665a1', 6651, 12, pg_temp.wet('[1400, 1400, 1400, 50]', 0));
set local session_replication_role = origin;
set local role authenticated;
select pg_temp.as_a();
select throws_ok($$select pg_temp.push(pg_temp.wet('[1080, 760, 920, 49]', 2))$$, 'PT422', 'economy_too_fast',
  'odcinek 2 kratek Fosy wodnej z kosztem jednej odrzucony');
select lives_ok($$select pg_temp.push(pg_temp.wet('[760, 120, 440, 49]', 2))$$,
  'uczciwy odcinek 2 kratek Fosy wodnej przechodzi');
select lives_ok($$select pg_temp.push(pg_temp.wet('[760, 120, 440, 49]', 2))$$, 'kolejny zapis z odcinkiem w kolejce też');
select lives_ok($$select pg_temp.push(pg_temp.wet('[1400, 1400, 1400, 50]', 0))$$, 'anulowanie: pełny zwrot');
reset role;

select * from finish();
rollback;
