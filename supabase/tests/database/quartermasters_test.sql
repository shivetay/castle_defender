-- Testy Kwatermistrzostwa (#1253, ADR 0218, migracja `*_quartermasters.sql`), pgTAP.
-- Kryteria: U10 (epoka III, po U6) jest w drzewku; drugie badanie (`research.active2`) i dwa razy szybsze badania
-- przechodzą tylko z U10, a szybsze niż dwa naraz odpadają także z nim; koszt drugiego badania wchodzi do bilansu; kredyt
-- obejmuje oba badania w ciągu zapisów (LEKCJE, L1); obcy gracz nie zmienia zamku. Te same liczby:
-- `tests/test_second_research.gd`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(28);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000001253'),  -- gracz A
  ('00000000-0000-0000-0000-00000000125d');  -- gracz B (obcy)

-- Zamek z Dworem `p_manor`, technologiami przejścia do epoki III i `p_extra`, z polami badań `p_research`.
create function pg_temp.castle(p_manor integer, p_extra jsonb, p_research jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object('grid', jsonb_build_object('buildings', jsonb_build_array(jsonb_build_array(1, 5, p_manor, 30, 30, 4, 4))),
    'research', jsonb_build_object('done',
      '["O1", "G1", "A2", "G18", "G19", "A43", "A7", "G4", "G6", "U1", "U4", "U6"]'::jsonb || p_extra) || p_research)
$$;
-- Zamek z U10 i badaniami w toku A39 i A40.
create function pg_temp.two() returns jsonb language sql as $$
  select pg_temp.castle(11, '["U10"]', '{"active": {"code": "A39"}, "active2": {"code": "A40"}}')
$$;
grant execute on function pg_temp.castle(integer, jsonb, jsonb), pg_temp.two() to authenticated;

-- ---- drzewko i koszt ----
select is(private.tech_tree() -> 'U10', '[2, ["U6"]]'::jsonb, 'U10 w epoce III, wymaga U6');
select is(private.research_tech_cost('U10'), array[4100, 3075, 13335, 0]::bigint[], 'U10 ×3, bez złota');
select is(private.research_tech_ms('U10')::bigint, 48600000::bigint, 'U10 trwa 13,5 h');
select is(private.castle_research_problem(pg_temp.castle(11, '["U10"]')), null, 'U10 w epoce III przechodzi');
select is(private.castle_research_problem(pg_temp.castle(11, '["U10"]') #- '{research,done,11}'), 'research_locked', 'U10 bez U6 odrzucona');
select is(private.castle_research_problem(pg_temp.castle(10, '["U10"]')), 'research_age', 'U10 w epoce II odrzucona');

-- ---- drugie badanie ----
select is(private.castle_research_problem(pg_temp.two()), null, 'z U10 dwa badania z jednej gałęzi przechodzą');
select is(private.castle_research_problem(pg_temp.castle(11, '[]', '{"active": {"code": "A39"}, "active2": {"code": "A40"}}')),
  'bad_research_active', 'bez U10 drugie badanie odrzucone');
select is(private.castle_research_problem(pg_temp.castle(11, '["U10"]', '{"active": {"code": "A39"}, "active2": {"code": "A39"}}')),
  'bad_research_active', 'dwa razy ta sama technologia odrzucona');
select is(private.castle_research_problem(pg_temp.castle(11, '["U10"]', '{"active2": {"code": "A39"}}')),
  'bad_research_active', 'drugie bez pierwszego odrzucone');
select is(private.castle_research_problem(pg_temp.castle(11, '["U10"]', '{"active": {"code": "A39"}, "active2": {"code": 7}}')),
  'bad_research_active', 'zły kształt odrzucony');
select is(private.castle_research_problem(pg_temp.castle(11, '["U10"]', '{"active": {"code": "A60"}, "active2": {"code": "O23"}}')),
  'bad_research_active', 'dwa perki władcy naraz odrzucone');
select is(private.castle_research_problem(pg_temp.castle(11, '["U10"]', '{"active": {"code": "A39"}, "active2": {"code": "A41"}}')),
  'research_locked', 'drugie bez zbadanego wymagania odrzucone');
select is(private.castle_research_problem(pg_temp.castle(11, '["U10"]', '{"active": {"code": "A39"}, "active2": {"code": "G14"}}')),
  'research_locked', 'technologia epoki V bez wymagań odrzucona');
select is(private.castle_research_problem(pg_temp.castle(11, '["U10"]',
    '{"active": {"code": "A39"}, "active2": {"code": "A40"}, "queue": ["A42"]}')), null, 'jedno czekające, wspólne dla obu');
select is(private.castle_research_problem(pg_temp.castle(11, '["U10"]',
    '{"active": {"code": "A39"}, "active2": {"code": "A40"}, "queue": ["A42", "O2"]}')), 'research_queue_full',
  'drugie czekające bez zakupu odrzucone');
select is(private.castle_research_problem(pg_temp.castle(11, '["U10"]',
    '{"active": {"code": "A39"}, "active2": {"code": "A40"}, "queue": ["A40"]}')), 'bad_research_active', 'kod w toku i w kolejce odrzucony');
select ok(not has_function_privilege('authenticated', 'private.researchers(jsonb)', 'EXECUTE'), 'gracz nie woła funkcji');

-- ---- bilans ----
select is(private.research_spend(pg_temp.castle(11, '["U10"]', '{"active": {"code": "A39"}}'), pg_temp.two()),
  private.research_tech_cost('A40'), 'drugie badanie kosztuje jak pierwsze');
select is(private.research_spend(pg_temp.castle(11, '["U10"]',
    '{"active": {"code": "A39"}, "active2": {"code": "O2"}, "queue": ["A40"]}'),
    pg_temp.castle(11, '["U10", "O2"]', '{"active": {"code": "A39"}, "active2": {"code": "A40"}}')),
  array[0, 0, 0, 0]::bigint[], 'start z kolejki na drugim miejscu nic nie kosztuje i nic nie zwraca');
select is(private.research_head_ms(pg_temp.two()), (private.research_tech_ms('A39') + private.research_tech_ms('A40'))::bigint,
  'kredyt do czasu obu badań');

-- ---- limit czasu w zapisie ----
-- Ulga dla badań zaczętych przed kosztem z drzewka (3 dni od wgrania `*_research_tree_cost.sql`) minęła. Na świeżej bazie
-- CI okno jest jeszcze otwarte i skracałoby U5, więc zamykamy je w tej transakcji.
create or replace function private.research_legacy_until() returns timestamptz language sql immutable
set search_path = '' as $$ select '2000-01-01T00:00:00Z'::timestamptz $$;
-- tylko wyzwalacz badań i wojska: reszta reguł zapisu ma własne testy; ALTER cofa rollback na końcu
alter table public.castles disable trigger user;
insert into public.castles (player_id, map_seed, save_version, data)
values ('00000000-0000-0000-0000-000000001253', 1, 12, pg_temp.castle(11, '["U10"]'));
alter table public.castles enable trigger castles_check_army;

-- U5 i G5 mają różne czasy; `pg_temp.half` to połowa sumy, czyli najkrótszy czas przy idealnie równych dwóch miejscach.
create function pg_temp.half() returns numeric language sql as $$
  select (private.research_tech_ms('U5') + private.research_tech_ms('G5')) / 2.0
$$;
-- Cofa zegar poprzedniego zapisu o `p_percent`% tej połowy minus `p_less`. Bez `p_data` zostaje zapis i kredyt.
create function pg_temp.before(p_data jsonb, p_percent numeric, p_less interval) returns void language plpgsql as $$
begin
  perform set_config('session_replication_role', 'replica', true);
  update public.castles set data = coalesce(p_data, data),
    research_credit_ms = case when p_data is null then research_credit_ms else 0 end,
    updated_at = now() + p_less - make_interval(secs => (pg_temp.half() * p_percent / 100000)::double precision)
  where player_id = '00000000-0000-0000-0000-000000001253';
  perform set_config('session_replication_role', 'origin', true);
end;
$$;
create function pg_temp.save(p_data jsonb) returns void language sql as $$
  update public.castles set data = p_data where player_id = '00000000-0000-0000-0000-000000001253'
$$;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-000000001253", "role": "authenticated"}', true);

select pg_temp.before(pg_temp.castle(11, '["U3", "G2", "U10"]'), 100, '0');
select lives_ok($$select pg_temp.save(pg_temp.castle(11, '["U3", "G2", "U10", "U5", "G5"]'))$$, 'z U10 dwa badania w połowie sumy czasu');
select pg_temp.before(pg_temp.castle(11, '["U3", "G2", "U10"]'), 100, '6 minutes');
select throws_ok($$select pg_temp.save(pg_temp.castle(11, '["U3", "G2", "U10", "U5", "G5"]'))$$, 'PT422', 'research_too_fast',
  'szybciej niż dwa naraz odrzucone');
select pg_temp.before(pg_temp.castle(11, '["U3", "G2"]'), 100, '0');
select throws_ok($$select pg_temp.save(pg_temp.castle(11, '["U3", "G2", "U5", "G5"]'))$$, 'PT422', 'research_too_fast',
  'bez U10 dwa badania naraz odrzucone');

-- ---- ciąg dwóch zapisów z kredytem po pierwszym (LEKCJE, L1) ----
select pg_temp.before(pg_temp.castle(11, '["U3", "G2", "U10"]'), 60, '0');
select pg_temp.save(pg_temp.castle(11, '["U3", "G2", "U10"]', '{"active": {"code": "U5"}, "active2": {"code": "G5"}}'));
select is((select research_credit_ms from public.castles where player_id = '00000000-0000-0000-0000-000000001253'),
  round(pg_temp.half() * 1.2)::bigint, 'kredyt: po 60% z obu miejsc');
select pg_temp.before(null, 40, '6 minutes');
select throws_ok($$select pg_temp.save(pg_temp.castle(11, '["U3", "G2", "U10", "U5", "G5"]'))$$, 'PT422', 'research_too_fast',
  'dwa zapisy: razem za krótko');
select pg_temp.before(null, 40, '0');
select lives_ok($$select pg_temp.save(pg_temp.castle(11, '["U3", "G2", "U10", "U5", "G5"]'))$$, 'dwa zapisy: 60% i 40% przechodzi');

-- ---- obcy gracz ----
set local role authenticated;
select set_config('request.jwt.claims', '{"sub": "00000000-0000-0000-0000-00000000125d", "role": "authenticated"}', true);
select is_empty($$update public.castles set data = pg_temp.two()
    where player_id = '00000000-0000-0000-0000-000000001253' returning player_id$$, 'obcy nie zmienia zamku');

select * from finish();
rollback;
