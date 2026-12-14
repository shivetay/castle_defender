-- Podział towaru z dwóch przepisów na wejścia (ADR 0156), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: cięciwy zrobione z lnu nie zjadają tolerancji ścięgien (zapis chwilę później przechodzi), grot żelazny
-- nie zjada tolerancji kości, a bez lnu albo bez żelaza wszystko idzie na pierwszy przepis jak dotąd.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(11);

-- #282: bilans surowców ma własny test (`economy_growth_test.sql`); tu każdy zapis dostaje kredyt surowców bez limitu.
create function pg_temp.economy_free() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' and tg_when = 'BEFORE' then
    new.economy_credit := '{1000000000, 1000000000, 1000000000, 1000000000}';
    return new;
  end if;
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set economy_credit = '{1000000000, 1000000000, 1000000000, 1000000000}',
    hide_credit = '{1000000000, 1000000000, 1000000000, 1000000000}' where player_id = new.player_id;
  perform set_config('session_replication_role', 'origin', true);
  return null;
end;
$$;
create trigger castles_economy_free before insert on public.castles
  for each row execute function pg_temp.economy_free();
create trigger castles_economy_free_after after insert or update of data on public.castles
  for each row execute function pg_temp.economy_free();

-- Zapas 28 towarów z {towar: ilość}, reszta 0.
create function pg_temp.goods(p jsonb) returns jsonb language sql as $$
  select to_jsonb(array(select coalesce((p ->> g::text)::integer, 0) from generate_series(0, 27) g order by g))
$$;
grant execute on function pg_temp.goods(jsonb) to authenticated;

-- Zamek epoki I: Dwór 5, Chata łowczego 5 (21 ścięgien na godzinę, tolerancja 1,75), Pole lnu 5 (63 lnu) i
-- Cięciwiarz 5 (po 14 cięciw z każdego przepisu).
create function pg_temp.castle(p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings',
      '[[1, 5, 5, 0, 0, 4, 4], [2, 6, 5, 10, 10, 2, 2], [3, 15, 5, 20, 20, 2, 2], [4, 10, 5, 30, 30, 2, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', '[0, 0, 0, 0]'::jsonb),
    'research', jsonb_build_object('done', '[]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts', pg_temp.goods(p_goods)))
$$;
grant execute on function pg_temp.castle(jsonb) to authenticated;

create function pg_temp.push(p_goods jsonb) returns void language sql as $$
  update public.castles set data = pg_temp.castle(p_goods) where player_id = '00000000-0000-0000-0000-0000000156a1'
$$;
grant execute on function pg_temp.push(jsonb) to authenticated;

-- Poprzedni zapis zamku sprzed `p_ago` (zegar serwera): bump_revision ustawia updated_at na teraz.
create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000156a1';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000156a1');
update public.players set attack_rating = 64930, defense_rating = 64930, age = 0 where id = '00000000-0000-0000-0000-0000000156a1';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000156a1', 156, 12, pg_temp.castle('{}'));

-- ---- funkcja bilansu ----

-- 7 cięciw przy 8 ścięgnach przyrostu: potrzeba ścięgien 20 (8 + 6 cykli po 2) mieści się w 21 z godziny, 1 cykl z lnu
select is((select array_agg(need_all order by good) from private.goods_balance('{}',
    pg_temp.castle('{"3": 8, "14": 7}'), '[]', 3600000) where good in (3, 5, 14)),
  array[20, 2, 7]::bigint[], 'cięciwy: nadwyżka ponad zapas ścięgien idzie na len');
-- bez Pola lnu wszystko na ścięgna, z tolerancją, jak dotąd
select is((select array_agg(need_all order by good) from private.goods_balance('{}',
    jsonb_set(pg_temp.castle('{"3": 8, "14": 7}'), '{grid,buildings}',
      '[[2, 6, 5, 10, 10, 2, 2], [4, 10, 5, 30, 30, 2, 2]]'::jsonb), '[]', 3600000) where good in (3, 5, 14)),
  array[22, 0, 7]::bigint[], 'bez lnu cięciwy zostają na ścięgnach');
-- groty: 140 strzał przy 8 kościach przyrostu; jeden cykl ponad zapas kości idzie na grot żelazny (i jego węgiel)
select is((select array_agg(need_all order by good) from private.goods_balance('{}',
    jsonb_build_object('grid', '{"buildings": [[2, 6, 5, 0, 0, 2, 2], [3, 12, 11, 10, 10, 2, 2], [4, 34, 11, 20, 20, 2, 2], [5, 35, 11, 30, 30, 2, 2]]}'::jsonb,
      'goods', jsonb_build_object('amounts', pg_temp.goods('{"2": 8, "17": 140}'))), '[]', 3600000)
    where good in (2, 22, 23)), array[21, 1, 1]::bigint[], 'strzały: nadwyżka ponad zapas kości idzie na żelazo');
-- bez Kopalni rudy strzały zostają na kościach
select is((select array_agg(need_all order by good) from private.goods_balance('{}',
    jsonb_build_object('grid', '{"buildings": [[2, 6, 5, 0, 0, 2, 2], [3, 12, 11, 10, 10, 2, 2]]}'::jsonb,
      'goods', jsonb_build_object('amounts', pg_temp.goods('{"2": 8, "17": 140}'))), '[]', 3600000)
    where good in (2, 22, 23)), array[22, 0, 0]::bigint[], 'bez żelaza strzały zostają na kościach');

-- Strzałmistrz 6 nie robi grotów żelaznych, więc nadwyżka zostaje na kościach mimo żelaza i węgla
select is((select array_agg(need_all order by good) from private.goods_balance('{}',
    jsonb_build_object('grid', '{"buildings": [[2, 6, 5, 0, 0, 2, 2], [3, 12, 6, 10, 10, 2, 2], [4, 34, 11, 20, 20, 2, 2], [5, 35, 11, 30, 30, 2, 2]]}'::jsonb,
      'goods', jsonb_build_object('amounts', pg_temp.goods('{"2": 8, "17": 140}'))), '[]', 3600000)
    where good in (2, 22, 23)), array[22, 0, 0]::bigint[], 'bez grotów żelaznych strzały zostają na kościach');
-- żelazo z Kopalni bez węgla z Mielerza: dodatkowego cyklu nie ma z czego zrobić
select is((select array_agg(need_all order by good) from private.goods_balance('{}',
    jsonb_build_object('grid', '{"buildings": [[2, 6, 5, 0, 0, 2, 2], [3, 12, 11, 10, 10, 2, 2], [5, 35, 11, 30, 30, 2, 2]]}'::jsonb,
      'goods', jsonb_build_object('amounts', pg_temp.goods('{"2": 8, "17": 140}'))), '[]', 3600000)
    where good in (2, 22, 23)), array[22, 0, 0]::bigint[], 'bez węgla strzały zostają na kościach');
-- lnu brakuje o włos (kredyt 1,9 z 2), ścięgien o 1,4: cykl idzie na len, bo jego dług jest dużo płytszy
select is((select array_agg(need_all order by good) from private.goods_balance('{}',
    pg_temp.castle('{"14": 1}'), '[0, 0, 0, 2160000, 0, 6840000]', 0) where good in (3, 5, 14)),
  array[0, 2, 1]::bigint[], 'cięciwa z lnu przy lekkim niedoborze lnu nie obciąża ścięgien');

-- ---- zapisy gracza ----

select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000156a1", "role": "authenticated"}', true);
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select lives_ok($$select pg_temp.push('{"3": 8, "14": 7}')$$, 'godzina produkcji z cięciwami przechodzi');

reset role;
select is((select (goods_credit ->> 3)::bigint from public.castles
    where player_id = '00000000-0000-0000-0000-0000000156a1'), 3600000::bigint,
  'kredyt ścięgien nie schodzi pod zero przez cięciwy z lnu');
select pg_temp.age_castle(interval '6 seconds');
set local role authenticated;
select lives_ok($$select pg_temp.push('{"3": 9, "14": 7}')$$, 'ścięgno z Chaty łowczego 6 s po zapisie przechodzi');
select throws_ok($$select pg_temp.push('{"3": 11, "14": 7}')$$, 'PT422', 'goods_too_fast',
  'ścięgna ponad produkcję dalej odrzucone');

select * from finish();
rollback;
