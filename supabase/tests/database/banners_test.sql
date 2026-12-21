-- Testy U8 Chorągwie (#609, migracja `*_banners.sql`), uruchamiane przez `supabase test db` (pgTAP). Kryteria: serwer
-- zna U8 z epoką IV i wymaganiem U5 (te same liczby co TechTree.TECHS i ResearchConfig, testy gry
-- `tests/test_army_research_goods_sanity.gd` i `tests/test_banners.gd`), U8 nie jest doktryną, kosztuje bez złota,
-- w zamku epoki III jest odrzucona (`research_age`), bez U5 też (`research_locked`). Właściciel zamku epoki IV zapisze
-- U8 po czasie badania (wcześniej `research_too_fast`), obcy gracz cudzego zamku nie zmieni, a gracz nie woła funkcji
-- serwera. Premię morale liczy tylko bitwa (powtórka), więc baza jej nie zna. Testy biegną też na projekcie w chmurze,
-- w transakcji, która się cofa: liczą tylko swoje konta.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(15);

-- ---- drzewko i koszt ----
select is(private.tech_tree() -> 'U8', '[3, ["U5"]]'::jsonb, 'U8 Chorągwie: epoka IV, wymaga U5');
select is(private.tech_tree() -> 'U7', '[2, ["U2", "U13"]]'::jsonb, 'U7 z poprzedniej wersji drzewka zostaje');
select is(private.research_tech_cost('U8'), array[4605, 3455, 14975, 0]::bigint[], 'koszt U8, bez złota');
select ok(not ('U8' = any (private.research_doctrines()) or 'U8' = any (private.research_leveled())),
  'U8 nie jest doktryną');

-- ---- epoka i wymagania ----
-- Dwór (rodzaj 5) na poziomie `p_manor` z badaniami epok I–III (z A12, G32 i U1–U3) oraz `p_extra`.
create function pg_temp.castle(p_manor integer, p_extra text) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 2, 2))),
    'research', jsonb_build_object('done', '["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A1", "A6", "A9", "A12", "U1", "U3", "G30", "G31", "G22", "G23", "G32"]'::jsonb
      || p_extra::jsonb), 'economy', '{"amounts": [0, 0, 0, 0]}'::jsonb)
$$;
select is(private.castle_research_problem(pg_temp.castle(15, '["U5", "U8"]')), 'research_age', 'U8 w epoce III odrzucona');
select is(private.castle_research_problem(pg_temp.castle(16, '["U8"]')), 'research_locked', 'U8 bez U5 odrzucona');
select is(private.castle_research_problem(pg_temp.castle(16, '["U5", "U8"]')), null, 'U8 w epoce IV z U5 przechodzi');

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

create function pg_temp.age_castle(p_ago interval) returns void language plpgsql as $$
begin
  alter table public.castles disable trigger castles_bump_revision;
  update public.castles set updated_at = now() - p_ago where player_id = '00000000-0000-0000-0000-0000000a6095';
  alter table public.castles enable trigger castles_bump_revision;
end;
$$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000a6095'),
  ('00000000-0000-0000-0000-0000000a6096');
-- konto sprzed 60 dni: zabudowa do Dworu IV.1 i badania z czasu gry
update public.players set created_at = now() - interval '60 days' where id = '00000000-0000-0000-0000-0000000a6095';
insert into public.castles (player_id, map_seed, save_version, data)
  values ('00000000-0000-0000-0000-0000000a6096', 79, 8, '{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]}}');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-0000000a6095", "role": "authenticated"}', true);
select lives_ok($$insert into public.castles (player_id, map_seed, save_version, data) values
  ('00000000-0000-0000-0000-0000000a6095', 77, 8,
   pg_temp.castle(15, '["U5"]') || '{"queue": {"orders": [{"building_id": 1, "level": 16}]}}'::jsonb)$$,
  'gracz zakłada zamek z Dworem III.5 i U5');
select throws_ok($$update public.castles set data = pg_temp.castle(15, '["U5", "U8"]')
  where player_id = '00000000-0000-0000-0000-0000000a6095'$$, 'PT422', 'research_age', 'U8 w zamku epoki III odrzucona');
select lives_ok($$update public.castles set data = pg_temp.castle(16, '["U5"]')
  where player_id = '00000000-0000-0000-0000-0000000a6095'$$, 'gracz zapisuje zamek po przebudowie Dworu na IV.1');
select throws_ok($$update public.castles set data = pg_temp.castle(16, '["U5", "U8"]')
  where player_id = '00000000-0000-0000-0000-0000000a6095'$$, 'PT422', 'research_too_fast',
  'U8 zaraz po poprzednim zapisie odrzucona: badanie trwa 7,4 h');
reset role;
-- U8 trwa 7,4 h (ADR 0125)
select pg_temp.age_castle(interval '8 hours');
set local role authenticated;
select lives_ok($$update public.castles set data = pg_temp.castle(16, '["U5", "U8"]')
  where player_id = '00000000-0000-0000-0000-0000000a6095'$$, 'właściciel zamku epoki IV zapisuje U8 po 8 h');
select is_empty($$update public.castles set data = pg_temp.castle(16, '["U5", "U8"]')
  where player_id = '00000000-0000-0000-0000-0000000a6096' returning player_id$$, 'cudzy zamek: 0 wierszy');
select throws_ok($$select private.research_tech()$$, '42501', null, 'gracz nie wywoła research_tech');
reset role;
set local role anon;
select throws_ok($$select private.tech_tree()$$, '42501', null, 'anon nie wywoła tech_tree');
reset role;

select * from finish();
rollback;
