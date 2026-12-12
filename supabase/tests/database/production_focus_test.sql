-- Testy skupienia produkcji (#981, ADR 0147), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: wytwórca może przelać całą moc na jeden przepis (tyle razy więcej, ile ma czynnych przepisów); równy podział
-- i każdy podział w mocy budynku przechodzą; pełne skupienie na kilku przepisach naraz dostaje `focus_too_fast`;
-- wytwórca z jednym przepisem bez zmian; kredyt mocy pisze tylko wyzwalacz; gracz nie woła nowych funkcji serwera.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(20);

-- bilans surowców ma własny test (`economy_growth_test.sql`); tu każdy zapis dostaje kredyt surowców bez limitu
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

-- Zapas 42 towarów z {towar: ilość}, reszta 0.
create function pg_temp.goods(p jsonb) returns jsonb language sql as $$
  select to_jsonb(array(select coalesce((p ->> g::text)::integer, 0) from generate_series(0, 41) g order by g))
$$;
grant execute on function pg_temp.goods(jsonb) to authenticated;

-- Zamek epoki I: Dwór 3 i Drzewcarz 1 (rodzaj 9, cztery przepisy na poziomie 1: włócznie 3, oszczepy 3 cykle po 2,
-- topory kamienne 2 i kopie 2 na godzinę). Pełne skupienie: ×4, czyli 12 włóczni, 24 oszczepy, 8 toporów albo 8 kopii.
create function pg_temp.castle(p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object(
    'profile', jsonb_build_object('castle_name', 'Gród'),
    'grid', jsonb_build_object('buildings', '[[1, 5, 3, 0, 0, 4, 4], [3, 9, 1, 20, 20, 2, 2]]'::jsonb),
    'economy', jsonb_build_object('amounts', '[0, 0, 0, 0]'::jsonb),
    'research', jsonb_build_object('done', '["A1"]'::jsonb),
    'recruitment', jsonb_build_object('squads', '[]'::jsonb, 'orders', '[]'::jsonb),
    'goods', jsonb_build_object('amounts', pg_temp.goods(p_goods)))
$$;
grant execute on function pg_temp.castle(jsonb) to authenticated;

-- Zapis jak z telefonu (PATCH).
create function pg_temp.push(p_goods jsonb) returns void language sql as $$
  update public.castles set data = pg_temp.castle(p_goods) where player_id = '00000000-0000-0000-0000-0000000981a1'
$$;
grant execute on function pg_temp.push(jsonb) to authenticated;

-- Poprzedni zapis zamku sprzed `p_ago` (zegar serwera), z zapasem `p_goods` zapisanym przez serwer.
create function pg_temp.reset_castle(p_ago interval, p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = pg_temp.castle(p_goods), goods_credit = '[]', focus_credit = '{}',
    updated_at = now() - p_ago
  where player_id = '00000000-0000-0000-0000-0000000981a1';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000981a1');
update public.players set attack_rating = 98100, defense_rating = 98100, age = 0 where id = '00000000-0000-0000-0000-0000000981a1';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000981a1', 981, 12, pg_temp.castle('{}'));

-- ---- funkcje ----

select is(private.focus_lines(9, 1), 4::bigint, 'Drzewcarz 1: cztery czynne przepisy');
select is(private.focus_lines(6, 25), 1::bigint, 'Chata myśliwego: jeden przepis');
select is((select rate from private.goods_plan('{}', pg_temp.castle('{}')) where good = 13), 8::bigint,
  'topory kamienne: 2 na godzinę razy cztery przepisy');
select is((select rate from private.goods_plan('{}', pg_temp.castle('{}')) where good = 0), 0::bigint,
  'bez Chaty myśliwego bez skór');
select is((select array[buildings, need_ms::bigint, cap_ms::bigint] from private.focus_need('{}', pg_temp.castle('{}'),
    array(select (case when g = 13 then 8 else 0 end)::bigint from generate_series(0, 41) g order by g))),
  array[1, 3600000, 1500000]::bigint[], '8 toporów to godzina pracy Drzewcarza; kredyt najwyżej jeden cykl każdego przepisu');

-- ---- zapisy gracza ----

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000981a1", "role": "authenticated"}', true);

reset role;
select pg_temp.reset_castle(interval '1 hour', '{}');
set local role authenticated;
select lives_ok($$select pg_temp.push('{"13": 8}')$$, 'pełne skupienie: 8 toporów z godziny przechodzi');
select is((select (focus_credit ->> '9')::bigint < 0 from public.castles
    where player_id = '00000000-0000-0000-0000-0000000981a1'), false, 'kredyt mocy po zapisie nie jest ujemny');

reset role;
select pg_temp.reset_castle(interval '1 hour', '{}');
set local role authenticated;
select lives_ok($$select pg_temp.push('{"10": 3, "11": 6, "12": 2, "13": 2}')$$, 'równy podział jak dawniej przechodzi');

reset role;
select pg_temp.reset_castle(interval '1 hour', '{}');
set local role authenticated;
select lives_ok($$select pg_temp.push('{"10": 6, "13": 4}')$$, 'pół na włócznie, pół na topory przechodzi');

reset role;
select pg_temp.reset_castle(interval '1 hour', '{}');
set local role authenticated;
select throws_ok($$select pg_temp.push('{"10": 12, "13": 8}')$$, 'PT422', 'focus_too_fast',
  'pełne skupienie na dwóch przepisach naraz odrzucone');
select throws_ok($$select pg_temp.push('{"13": 9}')$$, 'PT422', 'goods_too_fast', '9 toporów z godziny odrzucone');

-- długa nieobecność: 10 godzin pełnego skupienia na kopiach
reset role;
select pg_temp.reset_castle(interval '10 hours', '{}');
set local role authenticated;
select lives_ok($$select pg_temp.push('{"12": 80}')$$, '10 godzin: 80 kopii przechodzi');

-- seria krótkich zapisów nie zbiera tolerancji: kredyt niesie niedobór
reset role;
select pg_temp.reset_castle(interval '1 hour', '{}');
set local role authenticated;
select lives_ok($$select pg_temp.push('{"10": 12}')$$, 'godzina: 12 włóczni');
reset role;
alter table public.castles disable trigger castles_bump_revision;
update public.castles set updated_at = now() - interval '4 minutes' where player_id = '00000000-0000-0000-0000-0000000981a1';
alter table public.castles enable trigger castles_bump_revision;
set local role authenticated;
select throws_ok($$select pg_temp.push('{"10": 12, "13": 2}')$$, 'PT422', 'focus_too_fast',
  'po 4 minutach 2 topory (15 minut pracy) ponad tolerancję odrzucone');

-- wagi z zapisu: tablica liczb 0–4, najwyżej 64
reset role;
select pg_temp.reset_castle(interval '1 hour', '{}');
set local role authenticated;
select lives_ok($$update public.castles set data = jsonb_set(pg_temp.castle('{}'), '{goods,focus}', '[0, 4, 2, 2]')
    where player_id = '00000000-0000-0000-0000-0000000981a1'$$, 'wagi 0–4 przechodzą');
select throws_ok($$update public.castles set data = jsonb_set(pg_temp.castle('{}'), '{goods,focus}', '[5]')
    where player_id = '00000000-0000-0000-0000-0000000981a1'$$, 'PT422', 'bad_goods', 'waga 5 odrzucona');
select throws_ok($$update public.castles set data = jsonb_set(pg_temp.castle('{}'), '{goods,focus}', '{"0": 1}')
    where player_id = '00000000-0000-0000-0000-0000000981a1'$$, 'PT422', 'bad_goods', 'wagi nie w tablicy odrzucone');
select throws_ok($$update public.castles set data = jsonb_set(pg_temp.castle('{}'), '{goods,focus}',
    to_jsonb(array_fill(2, array[65])))
    where player_id = '00000000-0000-0000-0000-0000000981a1'$$, 'PT422', 'bad_goods', 'ponad 64 wagi odrzucone');

-- gracz nie ustawi kredytu i nie woła funkcji serwera
select throws_ok($$update public.castles set focus_credit = '{"9": 999999999}'
    where player_id = '00000000-0000-0000-0000-0000000981a1'$$, '42501', null, 'gracz nie zapisze focus_credit');
select throws_ok($$select private.focus_need('{}', '{}', '{}')$$, '42501', null, 'gracz nie wywoła focus_need');

select * from finish();
rollback;
