-- Testy Warsztatu kuszniczego (#465, migracja `*_crossbow_workshop.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: warsztat (rodzaj 38, A8) kosztuje i buduje się od poziomu 11 z krzywej gry, poziomów 1–10 nie ma,
-- wymaga A8; kusza (28) i bełty (29) są towarami zbrojowni (30 towarów, zapis starszego klienta z 22, 24, 26 albo 28
-- dalej przechodzi), ich przyrost ogranicza tempo przepisów, a bilans zużycia (#493) liczy ich wejścia. Strzałmistrz (12) robi strzały z żelaznym grotem
-- i bełty dopiero od poziomu 11 (III.1). Te same liczby liczy `tests/test_crossbow_workshop.gd`. Właściciel zapisuje
-- swój zamek z warsztatem i kuszami, obcy gracz cudzego nie zmieni, a gracz nie woła funkcji serwera. Testy biegną
-- też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(38);

-- ---- koszt i czas od poziomu 11 ----
select is(private.build_cost(38, 11), '{3200, 1920, 960, 0}'::bigint[], 'warsztat III.1: 3200 procent kosztu bazowego');
select is(private.build_cost(38, 15), '{7600, 4560, 2280, 0}'::bigint[], 'warsztat III.5: 7600 procent');
select is(private.build_cost(37, 11), '{3520, 2240, 960, 0}'::bigint[], 'Płatnerz bez zmian');
select is(private.build_time_ms(38, 11), 30250000::bigint, 'warsztat III.1: 55 s × 550');
select is(private.build_time_ms(38, 12), 38500000::bigint, 'warsztat III.2: 55 s × 700');
select is((select count(*) from private.build_paid('{"grid": {"buildings": [[7, 38, 11, 0, 0, 2, 2]]}}') p),
  1::bigint, 'opłacony tylko poziom 11, bez poziomów 1–10');
select is(private.build_need_ms('{}', '{"grid": {"buildings": [[7, 38, 11, 0, 0, 2, 2]]}}'), 30250000::bigint,
  'nowy warsztat: czas samego poziomu 11');

-- ---- technologia ----
select ok(private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 38, 11, 0, 0, 2, 2]]}, "research": {"done": ["G1", "G4", "G22", "G23", "A2", "A48"]}}'),
  'nowy warsztat bez A8 odrzucony');
select ok(not private.locked_new_building('{}',
    '{"grid": {"buildings": [[7, 38, 11, 0, 0, 2, 2]]}, "research": {"done": ["G1", "G4", "G22", "G23", "A2", "A48", "A8"]}}'),
  'z A8 przechodzi');

-- ---- poziomy 1–10 nie istnieją ----
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 11, 0, 0, 4, 4], [7, 38, 5, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'), 'bad_building', 'warsztat na poziomie 5 odrzucony');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 11, 0, 0, 4, 4], [7, 38, 11, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}'), null::text, 'warsztat III.1 przy Dworze III.1 przechodzi');
select is(private.castle_buildings_problem('{"grid": {"buildings": [[1, 5, 10, 0, 0, 4, 4], [7, 38, 11, 0, 0, 2, 2]]},
    "research": {"done": ["O1", "G1", "A7", "G4", "G30"]}}'), 'building_over_manor', 'warsztat III.1 przy Dworze II.5 odrzucony');

-- ---- towary ----
select is(private.goods_recipes() -> 26, '[38, 1, 1, {"28": 1}]'::jsonb, 'warsztat: 1 cykl po 1 kuszy');
select is(private.goods_recipes() -> 27, '[12, 11, 3, {"17": 10}]'::jsonb, 'Strzałmistrz od 11: strzały z żelaznym grotem');
select is(private.goods_recipes() -> 28, '[12, 11, 3, {"29": 10}]'::jsonb, 'Strzałmistrz od 11: bełty');
select is(private.goods_recipes() -> 11, '[12, 1, 3, {"17": 10}]'::jsonb, 'kościane strzały bez zmian');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[30]))))), null::text, '30 towarów przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[28]))))), null::text, 'starszy klient z 28 towarami przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[29]))))), 'bad_goods', '29 towarów odrzucone');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[29]) || 1001)))), 'goods_over_capacity', 'bełty ponad zbrojownię odrzucone');
select is(cardinality(private.goods_amounts(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(3, array[28])))))), 49, 'zapas starszego klienta: wszystkie 49 towarów (od #1091)');
select is((select min(rate) filter (where good = 28)
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 38, 13, 0, 0, 2, 2]]}}')),
  10::bigint, 'tempo warsztatu III.3: 10 kusz na godzinę');
select is((select array[min(rate) filter (where good = 17), min(rate) filter (where good = 29)]
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 12, 10, 0, 0, 2, 2]]}}')),
  '{220, 0}'::bigint[], 'Strzałmistrz II.5: tylko kościane strzały, bez bełtów');
select is((select array[min(rate) filter (where good = 17), min(rate) filter (where good = 29)]
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 12, 11, 0, 0, 2, 2]]}}')),
  '{1500, 750}'::bigint[], 'Strzałmistrz III.1 przy pełnym skupieniu (#981, ×3): kościane i żelazne strzały oraz bełty');
select is(private.consumption_max('{}', '{"grid": {"buildings": [[6, 38, 15, 0, 0, 2, 2]]}}'),
  '{24, 0, 0, 0}'::bigint[], 'warsztat III.5: 12 cykli × 2 drewna, bez złota (ADR 0033)');
select is(private.consumption_max('{}', '{"grid": {"buildings": [[6, 12, 11, 0, 0, 2, 2]]}}'),
  '{75, 0, 0, 0}'::bigint[], 'Strzałmistrz III.1: najdroższy przepis (1 drewno) × 25 cykli × 3 przy pełnym skupieniu (#981)');

-- ---- bilans zużycia towarów (#493, `private.goods_balance`) z nowymi przepisami ----
select is((select array_agg(b.need_all order by b.good) filter (where b.good in (14, 23))
    from private.goods_balance('{"grid": {"buildings": [[6, 38, 11, 0, 0, 2, 2]]}}',
      jsonb_build_object('grid', '{"buildings": [[6, 38, 11, 0, 0, 2, 2]]}'::jsonb, 'goods',
        jsonb_build_object('amounts', to_jsonb(array_fill(0, array[28]) || array[8, 0]))), '[]', 3600000) b),
  '{8, 8}'::bigint[], '8 kusz: zużyte 8 cięciw i 8 żelaza');
select is((select b.need_all from private.goods_balance('{"grid": {"buildings": [[6, 12, 11, 0, 0, 2, 2]]}}',
      jsonb_build_object('grid', '{"buildings": [[6, 12, 11, 0, 0, 2, 2]]}'::jsonb, 'goods',
        jsonb_build_object('amounts', to_jsonb(array_fill(0, array[29]) || 100))), '[]', 3600000) b where b.good = 23),
  10::bigint, '100 bełtów: 10 cykli, 10 żelaza');
select is((select array_agg(b.need_all order by b.good) filter (where b.good in (4, 23))
    from private.goods_balance('{"grid": {"buildings": [[6, 12, 11, 0, 0, 2, 2]]}}',
      jsonb_build_object('grid', '{"buildings": [[6, 12, 11, 0, 0, 2, 2]]}'::jsonb, 'goods',
        jsonb_build_object('amounts', to_jsonb(array_fill(0, array[17]) || 20 || array_fill(0, array[12])))), '[]', 3600000) b),
  '{4, 2}'::bigint[], '20 strzał bez kości: 2 cykle żelaznych, 4 pióra i 2 żelaza');

-- ---- zapis zamku przez gracza: właściciel tak, obcy nie ----
-- Bilans surowców ma własny test (`economy_growth_test.sql`); tu każdy zapis dostaje kredyt bez limitu.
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

-- Zamek epoki III z Warsztatem kuszniczym III.1 i zapasem `p_goods` towarów (28 albo 30 liczb).
create function pg_temp.castle(p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', '{"buildings": [[1, 5, 11, 30, 30, 2, 2], [2, 38, 11, 10, 10, 2, 2]]}'::jsonb,
    'research', '{"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "G22", "G23", "A48", "A8", "G30", "G31"]}'::jsonb,
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb, 'goods', jsonb_build_object('amounts', p_goods))
$$;
grant execute on function pg_temp.castle(jsonb) to authenticated;

-- Zapas: `n` towarów, na miejscu 28 (kusza) `p_crossbow`, na 29 (bełty) `p_bolt`.
create function pg_temp.goods(p_crossbow integer, p_bolt integer, n integer default 30) returns jsonb language sql as $$
  select to_jsonb(array_fill(0, array[least(n, 28)])
    || case when n > 28 then array[p_crossbow, p_bolt] else '{}'::integer[] end)
$$;
grant execute on function pg_temp.goods(integer, integer, integer) to authenticated;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (jak stan zaufany), np. żelazo z poprzedniej gry (#493).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = jsonb_set(data, '{goods,amounts}', p_goods) where player_id = '00000000-0000-0000-0000-0000000a4651';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a4651';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a4651'),
  ('00000000-0000-0000-0000-0000000a4652');
-- konto sprzed 20 dni: zabudowa do Dworu III.1 i badania z czasu gry
update public.players set created_at = now() - interval '20 days' where id = '00000000-0000-0000-0000-0000000a4651';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a4652', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a4651", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a4651', 77, 8, pg_temp.castle(pg_temp.goods(0, 0)))$$,
  'gracz zakłada zamek epoki III z Warsztatem kuszniczym i 30 towarami');
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(8, 0))
  where player_id = '00000000-0000-0000-0000-0000000a4651'$$, 'PT422', 'goods_too_fast',
  '8 kusz zaraz po zapisie odrzucone');
reset role;
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(8, 0))
  where player_id = '00000000-0000-0000-0000-0000000a4651'$$, 'PT422', 'goods_no_inputs',
  '8 kusz bez żelaza i cięciw odrzucone (#493)');
reset role;
-- 8 cięciw (14) i 8 żelaza (23): kusza to 1 żelazo i 1 cięciwa
select pg_temp.server_goods(to_jsonb(array_fill(0, array[14]) || 8 || array_fill(0, array[8]) || 8 || array_fill(0, array[6])));
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(8, 0))
  where player_id = '00000000-0000-0000-0000-0000000a4651'$$, '8 kusz po godzinie z żelaza i cięciw przechodzi');
select lives_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(0, 0, 28))
  where player_id = '00000000-0000-0000-0000-0000000a4651'$$, 'zapis starszego klienta (28 towarów) przechodzi');
select throws_ok($$update public.castles set data = jsonb_set(pg_temp.castle(pg_temp.goods(0, 0)), '{grid,buildings,1,2}', '3')
  where player_id = '00000000-0000-0000-0000-0000000a4651'$$, 'PT422', 'bad_building', 'warsztat na poziomie 3 odrzucony');
select is_empty($$update public.castles set data = pg_temp.castle(pg_temp.goods(0, 0))
  where player_id = '00000000-0000-0000-0000-0000000a4652' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.goods_recipes()$$, '42501', null, 'gracz nie wywoła goods_recipes');
select throws_ok($$select private.castle_goods_problem('{}')$$, '42501', null, 'gracz nie wywoła castle_goods_problem');
reset role;

select * from finish();
rollback;
