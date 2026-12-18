-- Testy Prawa targowego (#449, ADR 0148, migracja `*_market_law.sql`), uruchamiane przez `supabase test db` (pgTAP).
-- Kryteria: G7 jest w drzewku w epoce III po G5, a G15 jej wymaga; zbadana G7 daje +2% złota Poborcy i Kopalni, dodawane do
-- podatku i Banku; zbadanie zamyka pełne doby i cykle po starej premii, a rozpoczęte liczą się dalej; Bank pojawiający się
-- później zamyka okresy jak dotąd; premii nie ustawi gracz. Te same liczby pilnuje `tests/test_market_law.gd`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(24);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000000449'),  -- gracz A (Poborca i Kopalnia)
  ('00000000-0000-0000-0000-0000000044b9');  -- gracz B (obcy)

create function pg_temp.login(p_id text) returns void language sql as $$
  select set_config('request.jwt.claims', format('{"sub": "%s", "role": "authenticated"}', p_id), true)
$$;

-- Zamek epoki V (5 zł na dobę): Dwór 21, Poborca, Kopalnia 3 (2 zł co 8 h), Kantor na poziomie `p_exchange`, badania
-- `p_done` i technologie przejścia, bez których `private.castle_age` nie uznaje epoki.
create function pg_temp.castle(p_exchange integer, p_done jsonb) returns jsonb language sql as $$
  select jsonb_build_object(
    'grid', jsonb_build_object('buildings', jsonb_build_array(
      jsonb_build_array(1, 5, 21, 30, 30, 4, 4), jsonb_build_array(3, 53, 3, 10, 10, 2, 2),
      jsonb_build_array(5, 47, 1, 14, 10, 2, 2), jsonb_build_array(4, 55, p_exchange, 22, 20, 2, 2))),
    'research', jsonb_build_object('done', p_done || '["O1", "G1", "A7", "G6", "A12", "O14"]'::jsonb))
$$;
create function pg_temp.rewind(p_ago interval) returns void language sql as $$
  update public.castle_tax set since = now() - p_ago, mine_since = now() - p_ago
  where player_id = '00000000-0000-0000-0000-000000000449'
$$;

-- Zamek z Dworem `p_manor` i G7 ze wszystkimi wymaganiami oraz technologiami przejścia do epoki III (O1, G1, A7, G6).
create function pg_temp.researched(p_manor integer) returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 4, 4))),
    'research', '{"done": ["O1", "G1", "A2", "G18", "G19", "A43", "A7", "G4", "G6", "G2", "G5", "G7"]}'::jsonb)
$$;

-- ---- drzewko i koszt ----
select is(private.tech_tree() -> 'G7', '[2, ["G5"]]'::jsonb, 'G7 w epoce III, wymaga G5');
select is(private.tech_tree() -> 'G15', '[4, ["G33", "G13", "G7"]]'::jsonb, 'G15 wymaga też G7');
select is(private.research_tech_cost('G7'), array[2700, 1350, 1350, 0]::bigint[], 'G7 bez złota (ADR 0175)');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 11, 30, 30, 4, 4]]}, "research": {"done": ["G2", "G7"]}}'),
  'research_locked', 'G7 bez G5 odrzucona');
select is(private.castle_research_problem(pg_temp.researched(10)),
  'research_age', 'G7 w epoce II odrzucona');
select is(private.castle_research_problem(pg_temp.researched(11)),
  null::text, 'G7 po G5 w epoce III przechodzi');

-- ---- premia ----
select is(private.market_percent(pg_temp.castle(12, '["G7"]')), 2::smallint, 'G7: +2%');
select is(private.market_percent(pg_temp.castle(12, '["G5"]')), 0::smallint, 'bez G7: 0');
select is(private.market_percent('{"research": {"active": {"code": "G7"}}}'), 0::smallint, 'G7 w trakcie badania: 0');
select ok(not has_function_privilege('authenticated', 'private.market_percent(jsonb)', 'EXECUTE'), 'gracz nie woła premii');

-- ---- skrzynia ----
-- tylko wyzwalacz skrzyni: reguły zapisu zamku mają własne testy; ALTER cofa rollback na końcu
alter table public.castles disable trigger user;
alter table public.castles enable trigger castles_tax;
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-000000000449', 1, 12, pg_temp.castle(12, '["G5"]'));

-- 2 doby i 5 h: Poborca 2 × 5 = 10 zł, Kopalnia 6 cykli × 2 = 12 zł; 5 h biegnie dalej
select pg_temp.rewind('2 days 5 hours');
update public.castles set data = pg_temp.castle(12, '["G5", "G7"]') where player_id = '00000000-0000-0000-0000-000000000449';
select results_eq($$select t.bank_percent, t.banked_days, t.banked_gold, t.mine_banked_s, t.mine_banked_gold
    from public.castle_tax t where t.player_id = '00000000-0000-0000-0000-000000000449'$$,
  $$values (2::smallint, 2::smallint, 10, 172800, 12)$$, 'G7: pełne doby i cykle zamknięte po starej premii');
select results_eq($$select t.since, t.mine_since from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-000000000449'$$,
  $$values (now() - interval '5 hours', now() - interval '5 hours')$$, 'rozpoczęta doba i cykl liczą się dalej');
update public.castles set data = pg_temp.castle(12, '["G5", "G7"]') || '{"profile": {}}'
where player_id = '00000000-0000-0000-0000-000000000449';
select is((select since from public.castle_tax where player_id = '00000000-0000-0000-0000-000000000449'),
  now() - interval '5 hours', 'kolejny zapis nie rusza zegara');

-- 5 dób: Poborca 5 × 5 × 102% = 25,50 zł (+10), Kopalnia 15 cykli × 2 × 102% = 30,60 zł (+12)
select pg_temp.rewind('5 days 1 hour');
select pg_temp.login('00000000-0000-0000-0000-000000000449');
set local role authenticated;
select results_eq('select gold, days, mine_gold, rate, mine_rate from public.tax_status()', $$values (35, 7, 42, 5, 2)$$,
  'G7: +2% złota Poborcy i Kopalni, stawki bez premii');
select is((select bank_percent from public.castle_tax), 2::smallint, 'właściciel widzi premię');
select throws_ok($$update public.castle_tax set bank_percent = 22$$, '42501', null, 'gracz nie ustawia premii');
reset role;
select pg_temp.login('00000000-0000-0000-0000-0000000044b9');
set local role authenticated;
select is((select count(*) from public.castle_tax), 0::bigint, 'obcy gracz nie widzi cudzej skrzyni');
reset role;
select results_eq($$select gold, days from public.claim_tax('00000000-0000-0000-0000-000000000449')$$,
  $$values (77, 7)$$, 'odbiór: 35 + 42 zł');
select results_eq($$select t.tax_cents, t.mine_cents from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-000000000449'$$,
  $$values (50::smallint, 60::smallint)$$, 'reszty setnych przechodzą dalej');

-- Bank z G7: zmiana budynku zamyka okres jak dotąd (zegary od nowa), premie się dodają
select pg_temp.rewind('1 hour');
update public.castles set data = pg_temp.castle(13, '["G5", "G7", "G15"]')
where player_id = '00000000-0000-0000-0000-000000000449';
select results_eq($$select t.bank_percent, t.since, t.mine_since from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-000000000449'$$,
  $$values (22::smallint, now(), now())$$, 'Bank i G7: 22, zegary od nowa');
-- 2 doby z podatkiem 10%: Poborca 2 × 5 × 132% + 0,50 = 13,70 zł, Kopalnia 6 × 2 × 122% + 0,60 = 15,24 zł
update public.castle_tax set tax_percent = 10 where player_id = '00000000-0000-0000-0000-000000000449';
select pg_temp.rewind('2 days 1 hour');
select results_eq($$select gold from public.claim_tax('00000000-0000-0000-0000-000000000449')$$, $$values (28)$$,
  'podatek, Bank i G7 się sumują: 13 + 15 zł');
select results_eq($$select t.tax_cents, t.mine_cents from public.castle_tax t
    where t.player_id = '00000000-0000-0000-0000-000000000449'$$,
  $$values (70::smallint, 24::smallint)$$, 'reszty po sumie premii');

-- łup z zamku zależy tylko od Banku
select is(private.bank_percent(pg_temp.castle(12, '["G5", "G7"]')), 0::smallint, 'G7 bez Banku nie zmniejsza łupu');

select throws_ok($$update public.castle_tax set bank_percent = 10 where player_id = '00000000-0000-0000-0000-000000000449'$$,
  '23514', null, 'premia spoza 0, 2, 20 i 22 łamie ograniczenie kolumny');

select * from finish();
rollback;
