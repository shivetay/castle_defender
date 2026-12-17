-- Zwiad i zarys zamku z ponad 400 budynkami (docs/LEKCJE.md, L14), uruchamiane przez `supabase test db` (pgTAP).
-- Wcześniej serwer brał pierwsze 400 wpisów siatki, więc ostatnich budynków nie było w zarysie ani w raporcie.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(13);

-- donżon [1] na 2,0 i `n` odcinków muru po jednej kratce w rzędach po 40 od 2,2
create function pg_temp.big(n integer) returns jsonb language sql as $$
  select jsonb_build_object('profile', '{"castle_name": "Wielki"}'::jsonb,
    'grid', jsonb_build_object('buildings', '[[1, 21, 1, 2, 0, 2, 2]]'::jsonb
      || (select jsonb_agg(jsonb_build_array(i + 2, 1, 1, 2 + i % 40, 2 + i / 40, 1, 1) order by i) from generate_series(0, n - 1) i)))
$$;

-- ---- 560 budynków: 559 odcinków zajmuje rzędy 2..15 ----
select is((select count(*) from private.castle_rects(pg_temp.big(559))), 560::bigint, 'castle_rects: wszystkie budynki');
select is(private.castle_box(pg_temp.big(559)), array[2, 0, 40, 16], 'castle_box: prostokąt całego zamku');
select is(private.scout_region(pg_temp.big(559), 100, 0), array[2, 0, 40, 16], 'scout_region: 100 procent to cały zamek');
select is(jsonb_array_length(private.scout_intel(pg_temp.big(559), '{}', array[2, 0, 40, 16]) -> 'buildings'), 560,
  'scout_intel: wszystkie budynki w obszarze');
select is(private.scout_intel(pg_temp.big(559), '{}', array[40, 15, 1, 1]) -> 'buildings', '[[40, 15, 1, 1, 1, 1]]'::jsonb,
  'scout_intel: ostatni budynek widać w jego kratce');
-- zwiad na południową połowę odsłania stronę południową (2), a na północną połowę nie
select ok(private.side_revealed(private.castle_box(pg_temp.big(559)), '[2, 12, 40, 4]', 2), 'strona południowa odsłonięta');
select ok(not private.side_revealed(private.castle_box(pg_temp.big(559)), '[2, 0, 40, 7]', 2),
  'strona południowa ukryta, gdy zwiad widzi tylko północ');

-- ---- górna granica: liczba kratek mapy ----
select is((select count(*) from private.castle_rects(jsonb_build_object('grid', jsonb_build_object('buildings',
    (select jsonb_agg(jsonb_build_array(i, 1, 1, i % 64, i % 64, 1, 1)) from generate_series(1, 5000) i))))),
  4096::bigint, 'castle_rects: najwyżej 4096 wpisów');

-- ---- cały zwiad i karta celu na prawdziwych wierszach ----
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000014a1'), ('00000000-0000-0000-0000-0000000014b1');
insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000014a1', 141, 12, '{"profile": {"castle_name": "Zwiad"},
    "grid": {"buildings": [[1, 5, 6, 30, 30, 2, 2], [2, 22, 1, 34, 30, 2, 2]]},
    "research": {"done": ["S1", "S3", "O1", "G1", "G18", "G19", "A2", "A43", "A7"]},
    "recruitment": {"squads": [[1, 5, 3], [2, 14, 2]]}}'),
  ('00000000-0000-0000-0000-0000000014b1', 142, 12, pg_temp.big(1500));
update public.players set age = 1, attack_rating = 90000, defense_rating = 90000
where id in ('00000000-0000-0000-0000-0000000014a1', '00000000-0000-0000-0000-0000000014b1');

select is(jsonb_array_length((select c.footprint from private.target_card('00000000-0000-0000-0000-0000000014b1') c)), 1501,
  'karta celu: zarys z wszystkimi budynkami');
select lives_ok($$select * from public.begin_scout('00000000-0000-0000-0000-0000000014a1',
  '00000000-0000-0000-0000-0000000014b1', 2::smallint, 0)$$, 'zwiad na zamek z 1501 budynkami wychodzi');
select is((select m.intel -> 'region' from private.scout_missions m where m.attacker_id = '00000000-0000-0000-0000-0000000014a1'),
  (select to_jsonb(private.scout_region(pg_temp.big(1500), m.percent, 0)) from private.scout_missions m
    where m.attacker_id = '00000000-0000-0000-0000-0000000014a1'), 'obszar zwiadu liczony z całego zamku');
-- raport z całym zamkiem (100 procent) musi się zmieścić w limicie rozmiaru
select lives_ok($$update private.scout_missions set intel = private.scout_intel(pg_temp.big(1500), '{}', array[2, 0, 40, 40])
  where attacker_id = '00000000-0000-0000-0000-0000000014a1'$$, 'raport z 1501 budynkami mieści się w limicie');
select throws_ok($$update private.scout_missions set intel = jsonb_build_object('x', repeat(md5('x'), 9000))
  where attacker_id = '00000000-0000-0000-0000-0000000014a1'$$, '23514', null, 'raport ponad 256 KB odrzucony');

select * from finish();
rollback;
