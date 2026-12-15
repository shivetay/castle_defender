-- Odświeżenie celów (#313) i szybka bitwa (#260) w bilansie zapisu zamku (docs/LEKCJE.md, L5), uruchamiane przez
-- `supabase test db` (pgTAP). Kryteria: spadek złota o cenę odświeżeń z licznika dnia i o 5 za trwającą bitwę
-- przechodzi ponad zapas 20, a bez nich daje `economy_hidden`; powtórzony, cofnięty i przyszły licznik nic nie daje.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(18);

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000313a1');
update public.players set attack_rating = 103130, defense_rating = 103130, age = 0 where id = '00000000-0000-0000-0000-0000000313a1';

-- Dzień serwera (numer od 1970-01-01) przesunięty o `p_shift`.
create function pg_temp.today(p_shift integer default 0) returns integer language sql stable as $$
  select floor(extract(epoch from now()) / 86400)::integer + p_shift
$$;
-- Licznik odświeżeń jak TargetRefresh.save_data().
create function pg_temp.refresh(p_day integer, p_count integer) returns jsonb language sql immutable as $$
  select jsonb_build_object('refresh', jsonb_build_object('day', p_day, 'count', p_count))
$$;
create function pg_temp.castle(p_gold integer, p_refresh jsonb) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings',
      '[[1, 5, 1, 30, 30, 4, 4], [2, 21, 1, 40, 40, 2, 2], [3, 4, 1, 10, 10, 2, 2], [4, 18, 1, 50, 50, 3, 3]]'::jsonb),
    'economy', jsonb_build_object('amounts', jsonb_build_array(300, 300, 300, p_gold)),
    'research', jsonb_build_object('done', '["A1"]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[[1, 13, 4]]'::jsonb, 'orders', '[]'::jsonb)) || p_refresh
$$;
create function pg_temp.push(p_gold integer, p_refresh jsonb) returns void language sql as $$
  update public.castles set data = pg_temp.castle(p_gold, p_refresh)
  where player_id = '00000000-0000-0000-0000-0000000313a1'
$$;
grant execute on function pg_temp.today(integer), pg_temp.refresh(integer, integer), pg_temp.castle(integer, jsonb),
  pg_temp.push(integer, jsonb) to authenticated;

-- ---- private.refresh_gold_max ----
select is(private.refresh_gold_max('{}', pg_temp.refresh(pg_temp.today(), 4)), 26::bigint, 'cztery odświeżenia: 5 + 5 + 7 + 9');
select is(private.refresh_gold_max(pg_temp.refresh(pg_temp.today(), 1), pg_temp.refresh(pg_temp.today(), 3)), 12::bigint,
  'drugie i trzecie odświeżenie dnia: 5 + 7');
select is(private.refresh_gold_max(pg_temp.refresh(pg_temp.today(-1), 6), pg_temp.refresh(pg_temp.today(), 2)), 10::bigint,
  'nowy dzień liczy od zera');
select is(private.refresh_gold_max(pg_temp.refresh(pg_temp.today(), 4), pg_temp.refresh(pg_temp.today(), 4)), 0::bigint,
  'ten sam licznik: zero');
select is(private.refresh_gold_max(pg_temp.refresh(pg_temp.today(), 4), pg_temp.refresh(pg_temp.today(-1), 9)), 0::bigint,
  'licznik cofnięty o dzień: zero');
select is(private.refresh_gold_max('{}', pg_temp.refresh(pg_temp.today(2), 4)), 0::bigint, 'dzień z przyszłości: zero');
select is(private.refresh_gold_max('{}', pg_temp.refresh(pg_temp.today(), 1000)),
  private.refresh_gold_max('{}', pg_temp.refresh(pg_temp.today(), 20)), 'najwyżej 20 odświeżeń na zapis');
select is(private.refresh_gold_max('{}', '{"refresh": {"day": "x", "count": []}}'), 0::bigint, 'zły kształt: zero bez błędu');
select ok(not has_function_privilege('authenticated', 'private.refresh_gold_max(jsonb, jsonb)', 'execute')
  and not has_function_privilege('authenticated', 'private.quick_battle_gold_max(uuid, timestamptz)', 'execute'),
  'gracz nie wywoła funkcji wydatków');

-- ---- zapis zamku: odświeżenie celów ----
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-0000000313a1', 3131, 12, pg_temp.castle(150, '{}'));
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000313a1", "role": "authenticated"}', true);
set local role authenticated;
select throws_ok($$select pg_temp.push(124, '{}')$$, 'PT422', 'economy_hidden', 'spadek o 26 złota bez wydatku odrzucony');
select lives_ok($$select pg_temp.push(124, pg_temp.refresh(pg_temp.today(), 4))$$, 'cztery odświeżenia za 26 złota przechodzą');
select throws_ok($$select pg_temp.push(98, pg_temp.refresh(pg_temp.today(), 4))$$, 'PT422', 'economy_hidden',
  'ten sam licznik nie tłumaczy spadku drugi raz');

-- ---- zapis zamku: szybka bitwa ----
select throws_ok($$select pg_temp.push(99, pg_temp.refresh(pg_temp.today(), 4))$$, 'PT422', 'economy_hidden',
  'spadek o 25 złota bez bitwy odrzucony');
reset role;
select is(private.quick_battle_gold_max('00000000-0000-0000-0000-0000000313a1', now()), 0::bigint, 'bez bitwy: zero');
set local role service_role;
select lives_ok($$select * from public.begin_wave('00000000-0000-0000-0000-0000000313a1', 0)$$, 'fala zaczęta');
reset role;
select is(private.quick_battle_gold_max('00000000-0000-0000-0000-0000000313a1', now()), 5::bigint, 'trwająca fala: 5 złota');
select is(private.quick_battle_gold_max('00000000-0000-0000-0000-0000000313a1', now() + interval '11 minutes'), 0::bigint,
  'fala bez końca liczy się 10 minut');
set local role authenticated;
select lives_ok($$select pg_temp.push(99, pg_temp.refresh(pg_temp.today(), 4))$$,
  'spadek o 25 złota: 5 za szybką bitwę i zapas 20');
reset role;

select * from finish();
rollback;
