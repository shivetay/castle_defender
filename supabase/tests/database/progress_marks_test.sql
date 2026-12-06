-- Testy znaczników progresji (#812, ADR 0095 pkt 10), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: znaczniki zapisuje tylko serwer (wyzwalacz po zapisie zamku), z czasem od startu gracza
-- (`coalesce(castle_reset_at, created_at)`), także dla progów przeskoczonych w jednym zapisie; pierwszy czas się
-- nie zmienia; gracz czyta tylko swoje i niczego nie zmieni; admin widzi percentyle bez nicków i id (grupa < 5
-- bez percentyli, czas nieznany pominięty, filtr `p_since`), nie-admin dostaje `forbidden`; usunięcie zamku
-- i konta kasuje znaczniki.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(22);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000812a1'), ('00000000-0000-0000-0000-0000000812b1'),
  ('00000000-0000-0000-0000-0000000812f1'),
  ('00000000-0000-0000-0000-0000000812c1'), ('00000000-0000-0000-0000-0000000812c2'),
  ('00000000-0000-0000-0000-0000000812c3'), ('00000000-0000-0000-0000-0000000812c4'),
  ('00000000-0000-0000-0000-0000000812c5'), ('00000000-0000-0000-0000-0000000812c6');
-- A gra od 2 godzin, B zaczął od nowa godzinę temu (konto starsze)
update public.players set created_at = now() - interval '2 hours' where id = '00000000-0000-0000-0000-0000000812a1';
update public.players set created_at = now() - interval '30 days', castle_reset_at = now() - interval '1 hour'
where id = '00000000-0000-0000-0000-0000000812b1';

-- Zamek z Dworem na poziomie `p_manor`, donżonem i badaniami `p_done`.
create function pg_temp.castle(p_manor integer, p_keep integer, p_done jsonb) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, p_manor, 30, 30, 4, 4), jsonb_build_array(2, 21, p_keep, 40, 40, 2, 2))),
    'economy', jsonb_build_object('amounts', '[500, 300, 300, 50]'::jsonb),
    'research', jsonb_build_object('done', p_done),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb))
$$;

create function pg_temp.as_player(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_id, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.as_admin() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000812f1", "role": "authenticated",
    "app_metadata": {"role": "admin"}}', true)
$$;

-- zapis serwera: zamek startowy nie zostawia znaczników
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000812a1', 812, 12, pg_temp.castle(1, 1, '[]'));
select is((select count(*) from public.progress_marks where player_id = '00000000-0000-0000-0000-0000000812a1'),
  0::bigint, 'Dwór 1 bez znaczników');

-- Dwór 1 → 3 w jednym zapisie: poziomy 2 i 3 z tym samym czasem od założenia konta
update public.castles set data = pg_temp.castle(3, 1, '[]') where player_id = '00000000-0000-0000-0000-0000000812a1';
select results_eq($$select kind, value, elapsed_s from public.progress_marks
    where player_id = '00000000-0000-0000-0000-0000000812a1' order by kind, value$$,
  $$values ('manor'::text, 2::smallint, 7200), ('manor', 3::smallint, 7200)$$,
  'przeskok kilku poziomów: wszystkie z czasem od startu (2 h)');

-- epoka II: Dwór 6 z technologiami przejścia daje znacznik epoki 1 i poziomy 4–6
update public.progress_marks set elapsed_s = 1 where player_id = '00000000-0000-0000-0000-0000000812a1';
update public.castles set data = pg_temp.castle(6, 6, '["O1", "G1", "A2", "G18", "G19", "A43", "A7"]')
where player_id = '00000000-0000-0000-0000-0000000812a1';
select results_eq($$select kind, value, elapsed_s from public.progress_marks
    where player_id = '00000000-0000-0000-0000-0000000812a1' order by kind, value$$,
  $$values ('age'::text, 1::smallint, 7200), ('manor', 2::smallint, 1), ('manor', 3::smallint, 1),
    ('manor', 4::smallint, 7200), ('manor', 5::smallint, 7200), ('manor', 6::smallint, 7200)$$,
  'epoka II i nowe poziomy dopisane, pierwszy czas poziomów 2–3 bez zmian');
select is(private.castle_manor_level(pg_temp.castle(6, 6, '[]')), 6::smallint, 'poziom Dworu z zapisu');
select is(private.castle_manor_level('{}'::jsonb), 0::smallint, 'zapis bez Dworu to poziom 0');

-- B po resecie: czas od castle_reset_at, nie od założenia konta
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000812b1', 813, 12, pg_temp.castle(2, 1, '[]'));
select is((select elapsed_s from public.progress_marks
    where player_id = '00000000-0000-0000-0000-0000000812b1' and kind = 'manor' and value = 2),
  3600, 'po resecie czas liczy się od castle_reset_at');

-- gracz: tylko odczyt własnych
select pg_temp.as_player('00000000-0000-0000-0000-0000000812a1');
set local role authenticated;
select is((select count(*) from public.progress_marks), 6::bigint, 'gracz widzi tylko swoje znaczniki');
select is((select count(*) from public.progress_marks where player_id = '00000000-0000-0000-0000-0000000812b1'),
  0::bigint, 'gracz nie widzi cudzych znaczników');
select throws_ok($$insert into public.progress_marks (player_id, kind, value, elapsed_s)
    values ('00000000-0000-0000-0000-0000000812a1', 'manor', 7, 0)$$, '42501', null, 'gracz nie dopisze znacznika');
select throws_ok($$update public.progress_marks set elapsed_s = 0
    where player_id = '00000000-0000-0000-0000-0000000812a1'$$, '42501', null, 'gracz nie zmieni czasu');
select throws_ok($$delete from public.progress_marks where player_id = '00000000-0000-0000-0000-0000000812a1'$$,
  '42501', null, 'gracz nie usunie znaczników');
select throws_ok($$select * from public.admin_progress_stats()$$, '42501', 'forbidden',
  'gracz nie woła statystyk admina');
select throws_ok($$select private.record_progress_marks()$$, '42501', null, 'gracz nie woła funkcji wyzwalacza');
reset role;
set local role anon;
select throws_ok($$select count(*) from public.progress_marks$$, '42501', null, 'anon nie czyta znaczników');
select throws_ok($$select * from public.admin_progress_stats()$$, '42501', null, 'anon nie woła statystyk admina');
reset role;

-- grupa poziomu 2: sześciu graczy ze znanym czasem 100..600 s, jeden z czasem nieznanym (sprzed migracji)
insert into public.progress_marks (player_id, kind, value, elapsed_s, reached_at)
select ('00000000-0000-0000-0000-0000000812c' || i)::uuid, 'manor', 2, i * 100, now() - interval '10 days'
from generate_series(1, 6) i;
update public.progress_marks set elapsed_s = null
where player_id = '00000000-0000-0000-0000-0000000812a1' and kind = 'manor' and value = 2;
update public.progress_marks set elapsed_s = 100
where player_id = '00000000-0000-0000-0000-0000000812b1' and kind = 'manor' and value = 2;

select pg_temp.as_admin();
set local role authenticated;
select results_eq($$select players, p10_s, p25_s, p50_s, p75_s, p90_s from public.admin_progress_stats()
    where kind = 'manor' and value = 2$$,
  $$values (7::bigint, 100, 100, 300, 500, 600)$$,
  'admin widzi liczbę graczy i percentyle, czas nieznany pominięty');
select results_eq($$select players, p50_s from public.admin_progress_stats() where kind = 'age' and value = 1$$,
  $$values (1::bigint, null::integer)$$, 'grupa poniżej 5 graczy bez percentyli');
select results_eq($$select players, p50_s from public.admin_progress_stats(now() - interval '5 days')
    where kind = 'manor' and value = 2$$,
  $$values (1::bigint, null::integer)$$, 'p_since bierze tylko graczy ze startem od tej chwili');
select is((select count(*) from public.progress_marks), 13::bigint, 'admin czyta wszystkie znaczniki');
reset role;

-- usunięcie zamku (reset) kasuje znaczniki, usunięcie konta też
delete from public.castles where player_id = '00000000-0000-0000-0000-0000000812a1';
select is((select count(*) from public.progress_marks where player_id = '00000000-0000-0000-0000-0000000812a1'),
  0::bigint, 'usunięcie zamku kasuje znaczniki');
delete from auth.users where id = '00000000-0000-0000-0000-0000000812b1';
select is((select count(*) from public.progress_marks where player_id = '00000000-0000-0000-0000-0000000812b1'),
  0::bigint, 'usunięcie konta kasuje znaczniki');
select is((select count(*) from public.progress_marks), 6::bigint, 'znaczniki innych graczy zostają');

select * from finish();
rollback;
