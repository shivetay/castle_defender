-- Testy prochu z saletry (#643, ADR 0183, krok 2, migracja `*_powder_from_saltpetre.sql`), uruchamiane przez `supabase test db`.
-- Kryteria: proch (35) to 1 węgiel drzewny (22) i 2 saletry (46) w tym samym tempie, bez kamienia. Dopóki `min_code` wpuszcza
-- starą grę (poniżej 2700), i 2 dni dłużej, przechodzą też ciągi zapisów z dawnym przepisem (2 węgla) i z aktualizacją w środku.
-- Proch bez zużytych wejść nie przechodzi nigdy, a po uldze dawny przepis też nie. Właściciel tak, obcy nie, a gracz nie woła
-- funkcji serwera. Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(32);

update public.client_versions set min_code = 0, recommended_code = 0;
delete from private.settings where key = 'old_powder_recipe_until';

-- ---- przepisy ----
select is(private.goods_recipes() -> 34, '[62, 1, 2, {"46": 1}]'::jsonb, 'saletra przed prochem');
select is(private.goods_recipes() -> 44, '[44, 1, 1, {"35": 1}]'::jsonb, 'proch w tym samym tempie');
select is(private.goods_recipes() -> 45, '[44, 26, 1, {"45": 1}]'::jsonb, 'granat za prochem');
select is(private.goods_recipe_inputs() -> 44, '{"22": 1, "46": 2}'::jsonb, 'proch: węgiel drzewny i 2 saletry');

-- Zużycie węgla i saletry na 8 prochu bez saletry w produkcji: zamek z samą Prochownią IV.1.
create function pg_temp.need(p_stock integer) returns bigint[] language sql as $$
  select array_agg(b.need_all order by b.good) from private.goods_balance(
    jsonb_build_object('grid', '{"buildings": [[6, 44, 16, 0, 0, 2, 2]]}'::jsonb,
      'goods', jsonb_build_object('amounts', to_jsonb(array_fill(0, array[46]) || p_stock))),
    jsonb_build_object('grid', '{"buildings": [[6, 44, 16, 0, 0, 2, 2]]}'::jsonb,
      'goods', jsonb_build_object('amounts', to_jsonb(array_fill(0, array[35]) || 8 || array_fill(0, array[11])))),
    '[]', 3600000) b where b.good in (22, 46)
$$;
select is(pg_temp.need(0), '{16, 0}'::bigint[], 'ulga, bez saletry: dawny przepis, 16 węgla');

-- ---- zapisy zamku ----
-- Bilans surowców ma własny test (`economy_growth_test.sql`); kamień dawnego przepisu sprawdza `consumption_max` niżej.
alter table public.castles disable trigger castles_resources;

-- Zamek IV.1 z Prochownią, Węglarzem i Saletrzarnią (po 13, 27 i 27 na godzinę).
create function pg_temp.castle(p_charcoal integer, p_powder integer, p_saltpetre integer) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', '[[1, 5, 16, 30, 30, 2, 2], [2, 44, 16, 10, 10, 2, 2],
      [3, 34, 16, 14, 10, 2, 2], [4, 62, 16, 18, 10, 2, 2]]'::jsonb),
    'research', '{"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "G10", "G30", "G31", "G32"]}'::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb,
    'recruitment', '{"squads": [], "orders": []}'::jsonb,
    'goods', jsonb_build_object('amounts', to_jsonb(array_fill(0, array[22]) || p_charcoal || array_fill(0, array[12])
      || p_powder || array_fill(0, array[10]) || p_saltpetre)))
$$;
-- Uczciwy zapas po `p_min` minutach od pustej zbrojowni, gdy pierwsze `p_old_min` minut liczyła stara gra.
create function pg_temp.played(p_min integer, p_old_min integer) returns jsonb language sql as $$
  select pg_temp.castle(27 * p_min / 60 - p.n - p.old, p.n, 27 * p_min / 60 - 2 * (p.n - p.old))
  from (select 13 * p_min / 60 as n, 13 * least(p_min, p_old_min) / 60 as old) p
$$;
create function pg_temp.start(p_castle jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  delete from public.castles where player_id = '00000000-0000-0000-0000-0000000a6433';
  insert into public.castles (player_id, map_seed, save_version, data)
    values ('00000000-0000-0000-0000-0000000a6433', 643, 12, p_castle);
  perform set_config('session_replication_role', 'origin', true);
end;
$$;
-- Zapis właściciela po `p_min` minutach od poprzedniego: 'ok' albo powód odmowy.
create function pg_temp.push(p_castle jsonb, p_min integer) returns text language plpgsql as $$
declare
  v_error text;
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set updated_at = now() - p_min * interval '1 minute'
    where player_id = '00000000-0000-0000-0000-0000000a6433';
  perform set_config('session_replication_role', 'origin', true);
  set local role authenticated;
  begin
    update public.castles set data = p_castle where player_id = '00000000-0000-0000-0000-0000000a6433';
  exception when others then
    v_error := sqlerrm;
  end;
  reset role;
  return coalesce(v_error, 'ok');
end;
$$;
-- Ciąg zapisów od pustej zbrojowni w długich i krótkich odstępach: 'ok' albo pierwsza odmowa z minutą.
create function pg_temp.play(p_old_min integer) returns text language plpgsql as $$
declare
  v_min integer;
  v_was integer := 0;
  v_result text;
begin
  perform pg_temp.start(pg_temp.castle(0, 0, 0));
  foreach v_min in array array[60, 61, 62, 67, 127, 128, 133, 373, 374, 379, 380, 440] loop
    v_result := pg_temp.push(pg_temp.played(v_min, p_old_min), v_min - v_was);
    if v_result <> 'ok' then
      return v_result || ' w minucie ' || v_min;
    end if;
    v_was := v_min;
  end loop;
  return 'ok';
end;
$$;

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000a6433'), ('00000000-0000-0000-0000-0000000a6434');
update public.players set created_at = now() - interval '600 days' where id = '00000000-0000-0000-0000-0000000a6433';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a6434', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a6433", "role": "authenticated"}', true);

-- ---- ulga: oba przepisy ----
select ok(private.old_powder_recipe_ok(), 'stara gra wpuszczona: dawny przepis przyjmowany');
select is(private.consumption_max('{}', '{"grid": {"buildings": [[6, 44, 16, 0, 0, 2, 2]]}}'), '{0, 13, 0, 0}'::bigint[],
  'ulga: do 13 kamienia na godzinę z dawnego przepisu');
select is(pg_temp.play(100000), 'ok', 'stara gra: cały ciąg zapisów przechodzi');
select is(pg_temp.play(0), 'ok', 'nowa gra: cały ciąg zapisów przechodzi');
select is(pg_temp.play(62), 'ok', 'aktualizacja między zapisami przechodzi');
select is(pg_temp.play(100), 'ok', 'aktualizacja w środku przerwy przechodzi');
select pg_temp.start(pg_temp.castle(0, 0, 0));
select is(pg_temp.push(pg_temp.castle(27, 13, 27), 60), 'goods_no_inputs', 'ulga: proch bez zużytych wejść odrzucony');
select is(pg_temp.push(pg_temp.castle(0, 40, 0), 60), 'goods_too_fast', 'ulga: dwa przepisy nie dają więcej prochu');

-- ---- koniec ulgi ----
-- od teraz zapisy wysyła gra nowsza niż każdy próg niżej
select set_config('request.headers', '{"x-client-version": "9999"}', true);
update public.client_versions set min_code = 2500, recommended_code = 2500;
select ok(private.old_powder_recipe_ok(), 'min_code 2500 nie kończy ulgi');
select is((select count(*) from private.settings where key = 'old_powder_recipe_until'), 0::bigint, 'i nie zaczyna odliczania');
update public.client_versions set min_code = 2700, recommended_code = 2700;
select ok(private.old_powder_recipe_ok(), 'po podniesieniu min_code jeszcze 2 dni ulgi');
select is((select value::timestamptz from private.settings where key = 'old_powder_recipe_until'), now() + interval '2 days', 'koniec za 2 dni');
update private.settings set value = (now() - interval '1 minute')::text where key = 'old_powder_recipe_until';
select ok(not private.old_powder_recipe_ok(), 'po 2 dniach koniec ulgi');
update public.client_versions set min_code = 2700, recommended_code = 2700;
select ok(not private.old_powder_recipe_ok(), 'kolejne podniesienie nie wznawia ulgi');

select is(pg_temp.need(16), '{8, 0}'::bigint[], 'po uldze 8 prochu: 8 węgla i 16 saletry z zapasu');
select is(pg_temp.need(0), '{8, 16}'::bigint[], 'po uldze bez saletry: brakuje 16 saletry');
select is(private.consumption_max('{}', '{"grid": {"buildings": [[6, 44, 16, 0, 0, 2, 2]]}}'), '{0, 0, 0, 0}'::bigint[],
  'po uldze proch nie bierze surowców');
select is(pg_temp.play(0), 'ok', 'po uldze nowa gra: cały ciąg zapisów przechodzi');
select is(pg_temp.play(100000), 'goods_no_inputs w minucie 60', 'po uldze dawny przepis odrzucony');
select pg_temp.start(pg_temp.castle(16, 0, 0));
select is(pg_temp.push(pg_temp.castle(0, 13, 27), 60), 'goods_no_inputs', 'po uldze proch bez saletry odrzucony');

-- ---- uprawnienia ----
set local role authenticated;
select is_empty($$update public.castles set data = pg_temp.castle(0, 0, 0)
  where player_id = '00000000-0000-0000-0000-0000000a6434' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.old_powder_recipe_ok()$$, '42501', null, 'gracz nie wywoła old_powder_recipe_ok');
select throws_ok($$select private.start_powder_recipe_grace()$$, '42501', null, 'gracz nie wywoła start_powder_recipe_grace');
select throws_ok($$select private.goods_balance('{}', '{}', '[]', 0)$$, '42501', null, 'gracz nie wywoła goods_balance');
select throws_ok($$select private.consumption_max('{}', '{}')$$, '42501', null, 'gracz nie wywoła consumption_max');
reset role;
set local role anon;
select throws_ok($$select private.old_powder_recipe_ok()$$, '42501', null, 'anon nie wywoła old_powder_recipe_ok');
reset role;
select is((select data -> 'grid' -> 'buildings' from public.castles where player_id = '00000000-0000-0000-0000-0000000a6434'),
  '[[1, 5, 1, 30, 30, 2, 2]]'::jsonb, 'cudzy zamek bez zmian');

select * from finish();
rollback;
