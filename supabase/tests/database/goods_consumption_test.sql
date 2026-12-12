-- Testy zużycia towarów w zapisie zamku (#493, ADR 0035), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: jednostki bez towarów dostają `unit_no_goods`, towar bez zużycia wejść `goods_no_inputs`, pułapki
-- liczą swoje towary (`trap_no_goods`); zwykła gra, także po długiej nieobecności i z towarami z zapasu,
-- przechodzi; cięciwy biorą najpierw ścięgna, potem len; gracz nie woła nowych funkcji serwera.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(22);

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

-- Zamek epoki I: Dwór 3, Koszary 1, Drzewcarz 1 (2 topory na godzinę, do 8 przy pełnym skupieniu, #981), Chata myśliwego 1 (na godzinę 12 surowych
-- skór, 6 kości, 6 ścięgien, 12 piór) i Strzałmistrz 1 (3 cykle na godzinę: 30 strzał z 3 kości i 6 piór);
-- `p_axemen` toporników w oddziałach po 10 i zbrojownia `p_goods`.
create function pg_temp.castle(p_axemen integer, p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 3, 0, 0, 4, 4], [2, 18, 1, 10, 10, 3, 3], [3, 9, 1, 20, 20, 2, 2], [4, 6, 1, 30, 30, 2, 2], [5, 12, 1, 40, 40, 2, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', '[0, 0, 0, 0]'::jsonb),
    'research', jsonb_build_object('done', '["A1"]'::jsonb),
    'recruitment', jsonb_build_object('squads', (select jsonb_agg(jsonb_build_array(s, 0, least(10, p_axemen - 10 * (s - 1))) order by s)
      from generate_series(1, greatest((p_axemen + 9) / 10, 1)) s), 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts', pg_temp.goods(p_goods)))
$$;
grant execute on function pg_temp.castle(integer, jsonb) to authenticated;

-- Zapis jak z telefonu (PATCH).
create function pg_temp.push(p_axemen integer, p_goods jsonb) returns void language sql as $$
  update public.castles set data = pg_temp.castle(p_axemen, p_goods) where player_id = '00000000-0000-0000-0000-0000000493a1'
$$;
grant execute on function pg_temp.push(integer, jsonb) to authenticated;

-- Poprzedni zapis zamku sprzed `p_ago` (zegar serwera): bump_revision ustawia updated_at na teraz.
create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000493a1';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (stan zaufany).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = jsonb_set(data, '{goods,amounts}', pg_temp.goods(p_goods))
  where player_id = '00000000-0000-0000-0000-0000000493a1';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000493a1');
update public.players set attack_rating = 64930, defense_rating = 64930, age = 0 where id = '00000000-0000-0000-0000-0000000493a1';
-- zamek z serwera (stan zaufany): 5 toporników i pusta zbrojownia
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000493a1', 493, 12, pg_temp.castle(5, '{}'));

-- ---- funkcje bilansu ----

select is(private.unit_goods_cost(2), '{"15": 1, "17": 30}'::jsonb, 'Łucznik: łuk i 30 strzał (skala armii, #862)');
select is(private.unit_goods_cost(99), '{}'::jsonb, 'jednostka spoza tablicy nie kosztuje towarów');
select is(private.trap_goods_cost(3), '{"17": 5, "20": 1}'::jsonb, 'pułapka 3: smoła i 5 strzał');

-- pułapka 3 ponad poprzedni zapis: smoła i 5 strzał, bez Smolarni i Strzałmistrza
select is((select array[need_inc, need_units, need_traps, need_all] from private.goods_balance('{}',
    '{"defense": {"traps": [[3, 5, 5]]}}', '[]', 3600000) where good = 20),
  array[0, 0, 1, 1]::bigint[], 'pułapka: smoła na etapie pułapek');
select is((select need_traps from private.goods_balance('{}', '{"defense": {"traps": [[3, 5, 5]]}}', '[]', 3600000)
    where good = 17), 5::bigint, 'pułapka: 5 strzał');
select is((select need_traps from private.goods_balance('{"defense": {"traps": [[3, 5, 5]]}}',
    '{"defense": {"traps": [[3, 6, 6]]}}', '[]', 3600000) where good = 20), 0::bigint,
  'przestawiona pułapka (tyle samo) nie kosztuje');

-- cięciwy (Chata myśliwego, Pole lnu i Cięciwiarz na poziomie 1, godzina): 7 cięciw biorą 6 ścięgien (3 cykle),
-- a resztę (4 cykle) z lnu; zapas lnu 10 z 18 wyprodukowanych
select is((select array_agg(need_all order by good) from private.goods_balance('{}',
    jsonb_build_object('grid', '{"buildings": [[6, 6, 1, 0, 0, 2, 2], [7, 15, 1, 10, 10, 2, 2], [8, 10, 1, 20, 20, 2, 2]]}'::jsonb,
      'goods', jsonb_build_object('amounts', pg_temp.goods('{"5": 10, "14": 7}'))), '[]', 3600000)
    where good in (3, 5, 14)), array[6, 18, 7]::bigint[], 'cięciwy: najpierw ścięgna, reszta z lnu');
-- broń bez żelaza: miecz potrzebuje żelaza, żelazo węgla
select is((select array_agg(need_all order by good) from private.goods_balance('{}',
    '{"goods": {"amounts": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 4, 0, 0, 0]}}', '[]', 0)
    where good in (22, 23, 24)), array[4, 4, 4]::bigint[], '4 miecze: 4 żelaza i 4 węgla od końca łańcucha');

-- ---- zapisy gracza ----

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000493a1", "role": "authenticated"}', true);

reset role;
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$select pg_temp.push(14, '{}')$$, 'PT422', 'unit_no_goods',
  '9 nowych toporników z najwyżej 8 toporów z godziny (pełne skupienie Drzewcarza, #981) odrzucone');
select throws_ok($$select pg_temp.push(5, '{"13": 9}')$$, 'PT422', 'goods_too_fast',
  '9 toporów w zbrojowni z najwyżej 8 z godziny odrzucone');
select lives_ok($$select pg_temp.push(7, '{}')$$, '2 nowych toporników z 2 toporów z godziny przechodzi');

reset role;
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select lives_ok($$select pg_temp.push(7, '{"0": 12, "2": 3, "3": 6, "4": 6, "17": 30}')$$,
  'zwykła gra: 30 strzał z 3 kości i 6 piór przechodzi');

reset role;
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$select pg_temp.push(7, '{"0": 24, "2": 9, "3": 12, "4": 18, "17": 60}')$$, 'PT422', 'goods_no_inputs',
  '30 strzał bez zużycia kości i piór odrzucone');
select lives_ok($$select pg_temp.push(7, '{"0": 24, "2": 6, "3": 12, "4": 12, "17": 60}')$$,
  'kolejna godzina z zużyciem kości i piór przechodzi');

-- długa nieobecność: 10 godzin łańcucha naraz (300 strzał z 30 kości i 60 piór) i 20 toporów na 20 toporników
reset role;
select pg_temp.age_castle(interval '10 hours');
set local role authenticated;
select lives_ok($$select pg_temp.push(27, '{"0": 144, "2": 36, "3": 72, "4": 72, "17": 360}')$$,
  '10 godzin nieobecności: łańcuch i rekrutacja przechodzą');
select is((select (goods_credit ->> 17)::bigint from public.castles where player_id = '00000000-0000-0000-0000-0000000493a1'),
  36000000::bigint, 'kredyt strzał zostaje na limicie jednego cyklu (10 strzał) z pierwszej godziny');

-- jednostki z towarów z zapasu: 3 topory zapisane przez serwer, 3 nowych toporników zaraz potem
reset role;
select pg_temp.server_goods('{"0": 144, "2": 36, "3": 72, "4": 72, "13": 3, "17": 360}');
select pg_temp.age_castle(interval '5 minutes');
set local role authenticated;
select lives_ok($$select pg_temp.push(30, '{"0": 144, "2": 36, "3": 72, "4": 72, "17": 360}')$$,
  '3 toporników z 3 toporów z zapasu przechodzi');
select throws_ok($$select pg_temp.push(32, '{"0": 144, "2": 36, "3": 72, "4": 72, "17": 360}')$$, 'PT422', 'unit_no_goods',
  'kolejni toporniki bez toporów odrzuceni');

-- gracz nie woła funkcji serwera
select throws_ok($$select private.goods_balance('{}', '{}', '[]', 0)$$, '42501', null, 'gracz nie wywoła goods_balance');
select throws_ok($$select private.unit_goods_cost(0)$$, '42501', null, 'gracz nie wywoła unit_goods_cost');
select throws_ok($$select private.trap_goods_cost(0)$$, '42501', null, 'gracz nie wywoła trap_goods_cost');
select throws_ok($$select private.goods_recipe_inputs()$$, '42501', null, 'gracz nie wywoła goods_recipe_inputs');

select * from finish();
rollback;
