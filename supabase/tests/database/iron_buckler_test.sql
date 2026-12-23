-- Testy puklerza żelaznego (#534, ADR 0079, migracja `*_iron_buckler.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: puklerz żelazny (36) jest towarem zbrojowni (37 towarów, zapis starszego klienta z 36 dalej przechodzi);
-- Kuźnia (36) robi go od poziomu 16 z 2 żelaza (23) i 1 drewna, 13–17 na godzinę na IV.1–IV.5; w zamku epoki IV
-- Puklerznik (19) płaci mieczem (24) i puklerzem żelaznym, w epoce III mieczem i Tarczą (8), a w zapisie ze zmianą
-- epoki bilans liczy tylko miecz. Te same liczby liczy `tests/test_iron_buckler.gd`. Właściciel zamku epoki IV zapisuje
-- puklerze z żelaza, bez żelaza nie, obcy gracz cudzego zamku nie zmieni, a gracz nie woła funkcji serwera.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(30);

-- ---- przepis ----
select is(jsonb_array_length(private.goods_recipes()), 48, '48 przepisów (od #643 z saletrą, od #965 z pistoletem)');
select is(private.goods_recipes() -> 35, '[36, 16, 1, {"36": 1}]'::jsonb, 'Kuźnia od 16: 1 cykl po 1 puklerzu żelaznym');
select is(private.goods_recipe_inputs() -> 35, '{"23": 2}'::jsonb, 'puklerz żelazny: 2 żelaza');
select is(private.goods_recipes() -> 44, '[44, 1, 1, {"35": 1}]'::jsonb, 'proch w tym samym tempie (#643)');
select is((select array[min(rate) filter (where good = 36), count(*)]
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 36, 16, 0, 0, 2, 2]]}}')),
  '{65, 49}'::bigint[], 'Kuźnia IV.1: 13 puklerzy na godzinę, ×5 przy pełnym skupieniu (#981), plan wszystkich 49 towarów (od #1091)');
select is((select min(rate) filter (where good = 36)
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 36, 20, 0, 0, 2, 2]]}}')),
  85::bigint, 'Kuźnia IV.5: 17 puklerzy na godzinę, ×5 przy pełnym skupieniu (#981)');
select is((select min(rate) filter (where good = 36)
    from private.goods_plan('{}', '{"grid": {"buildings": [[6, 36, 15, 0, 0, 2, 2]]}}')),
  0::bigint, 'Kuźnia III.5: bez puklerzy');
select is(private.consumption_max('{}', '{"grid": {"buildings": [[6, 36, 16, 0, 0, 2, 2]]}}'), '{260, 0, 0, 0}'::bigint[],
  'Kuźnia IV.1: piki (4 drewna) × 13 × 5 przepisów przy pełnym skupieniu (#981), bez złota (ADR 0033)');
select is((select b.need_all from private.goods_balance('{"grid": {"buildings": [[6, 36, 16, 0, 0, 2, 2]]}}',
      jsonb_build_object('grid', '{"buildings": [[6, 36, 16, 0, 0, 2, 2]]}'::jsonb, 'goods',
        jsonb_build_object('amounts', to_jsonb(array_fill(0, array[36]) || 5))), '[]', 3600000) b where b.good = 23),
  10::bigint, '5 puklerzy: zużyte 10 żelaza');

-- ---- zbrojownia ----
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[37]))))), null::text, '37 towarów przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[36]))))), null::text, 'starszy klient z 36 towarami przechodzi');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[39]))))), 'bad_goods', '39 towarów odrzucone (od #819 jest 38)');
select is(private.castle_goods_problem(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(0, array[36]) || 1001)))), 'goods_over_capacity', 'puklerze ponad zbrojownię odrzucone');
select is(cardinality(private.goods_amounts(jsonb_build_object('goods', jsonb_build_object('amounts',
    to_jsonb(array_fill(3, array[36])))))), 49, 'zapas starszego klienta: wszystkie 49 towarów (od #1091)');

-- ---- koszt Puklerznika według epoki zamku (epoka z Dworu i badań, `private.castle_age`) ----
select is(private.unit_goods_cost(19), '{"8": 1, "24": 1}'::jsonb, 'Puklerznik z tabeli: miecz i Tarcza');
select is(private.unit_goods_cost_at(19, 2), '{"8": 1, "24": 1}'::jsonb, 'epoka III: miecz i Tarcza');
select is(private.unit_goods_cost_at(19, 3), '{"24": 1, "36": 1}'::jsonb, 'epoka IV: miecz i puklerz żelazny');
select is(private.unit_goods_cost_at(17, 3), private.unit_goods_cost(17), 'Halabardnik w epoce IV bez zmian');
select is(private.unit_goods_cost_at(99, 3), '{}'::jsonb, 'spoza tablicy: bez towarów');
select is((select array_agg(b.need_units order by b.good) filter (where b.good in (8, 24, 36))
    from private.goods_balance('{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G32"]}}',
      '{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G32"]},
        "recruitment": {"squads": [[1, 19, 5]]}}', '[]', 0) b),
  '{0, 5, 5}'::bigint[], '5 Puklerzników w epoce IV: 5 mieczy i 5 puklerzy żelaznych, bez Tarcz');
select is((select array_agg(b.need_units order by b.good) filter (where b.good in (8, 24, 36))
    from private.goods_balance('{"grid": {"buildings": [[1, 5, 15, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}',
      '{"grid": {"buildings": [[1, 5, 15, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]},
        "recruitment": {"squads": [[1, 19, 5]]}}', '[]', 0) b),
  '{5, 5, 0}'::bigint[], '5 Puklerzników w epoce III: 5 mieczy i 5 Tarcz');
select is((select array_agg(b.need_units order by b.good) filter (where b.good in (8, 24, 36))
    from private.goods_balance('{"grid": {"buildings": [[1, 5, 15, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "G4", "G30", "G31"]}}',
      '{"grid": {"buildings": [[1, 5, 16, 30, 30, 2, 2]]}, "research": {"done": ["O1", "G1", "A7", "G6", "A12", "G4", "G30", "G31", "G32"]},
        "recruitment": {"squads": [[1, 19, 5]]}}', '[]', 0) b),
  '{0, 5, 0}'::bigint[], 'zapis z przejściem III → IV: tylko 5 mieczy');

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

-- Zamek epoki IV (Dwór IV.1) z Kuźnią IV.1 i zapasem `p_goods`.
create function pg_temp.castle(p_goods jsonb) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, 16, 30, 30, 2, 2), jsonb_build_array(2, 36, 16, 10, 10, 2, 2))),
    'research', jsonb_build_object('done',
      '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "G22", "G23", "A48", "G30", "G31", "G32"]'::jsonb),
    'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb, 'goods', jsonb_build_object('amounts', p_goods))
$$;
grant execute on function pg_temp.castle(jsonb) to authenticated;

-- Zapas 37 towarów z `p_bucklers` puklerzami żelaznymi (36).
create function pg_temp.goods(p_bucklers integer) returns jsonb language sql as $$
  select to_jsonb(array_fill(0, array[36]) || p_bucklers)
$$;
grant execute on function pg_temp.goods(integer) to authenticated;

-- Serwer ustawia zapas towarów zamku bez wyzwalaczy (jak stan zaufany), np. żelazo z poprzedniej gry (#493).
create function pg_temp.server_goods(p_goods jsonb) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = jsonb_set(data, '{goods,amounts}', p_goods) where player_id = '00000000-0000-0000-0000-0000000b5341';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000b5341';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000b5341'),
  ('00000000-0000-0000-0000-0000000b5342');
-- konto sprzed 60 dni: zabudowa do Dworu IV.1 i badania z czasu gry
update public.players set created_at = now() - interval '60 days' where id = '00000000-0000-0000-0000-0000000b5341';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000b5342', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000b5341", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000b5341', 77, 8, pg_temp.castle(pg_temp.goods(0)))$$,
  'właściciel zakłada zamek epoki IV z Kuźnią i 37 towarami');
reset role;
select pg_temp.age_castle(interval '1 hour');
set local role authenticated;
select throws_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(5))
  where player_id = '00000000-0000-0000-0000-0000000b5341'$$, 'PT422', 'goods_no_inputs',
  '5 puklerzy bez żelaza odrzucone (#493)');
reset role;
-- 10 żelaza (23): puklerz to 2 żelaza
select pg_temp.server_goods(to_jsonb(array_fill(0, array[23]) || 10 || array_fill(0, array[13])));
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(pg_temp.goods(5))
  where player_id = '00000000-0000-0000-0000-0000000b5341'$$, '5 puklerzy po godzinie z 10 żelaza przechodzi');
select ok((select (data -> 'goods' -> 'amounts' ->> 36)::integer = 5 from public.castles
    where player_id = '00000000-0000-0000-0000-0000000b5341'), '5 puklerzy w zbrojowni właściciela');
select is_empty($$update public.castles set data = pg_temp.castle(pg_temp.goods(0))
  where player_id = '00000000-0000-0000-0000-0000000b5342' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.unit_goods_cost_at(19, 3)$$, '42501', null, 'gracz nie wywoła unit_goods_cost_at');
reset role;
select is((select data -> 'grid' -> 'buildings' from public.castles where player_id = '00000000-0000-0000-0000-0000000b5342'),
  '[[1, 5, 1, 30, 30, 2, 2]]'::jsonb, 'cudzy zamek bez zmian');
set local role anon;
select throws_ok($$select private.goods_balance('{}', '{}', '[]', 0)$$, '42501', null, 'anon nie wywoła goods_balance');
reset role;

select * from finish();
rollback;
