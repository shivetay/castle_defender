-- Testy technologii produkcji żelaza epoki III (#461, migracja `*_iron_techs_age_three.sql`), uruchamiane przez
-- `supabase test db` (pgTAP). Kryteria: serwer zna G22, G23, A48–A51, A8, U13, U2 i U3 z epoką i wymaganiami (te same
-- liczby co TechTree.TECHS, test gry `tests/test_army_research_goods_sanity.gd`), nie są doktrynami, mają koszt i czas
-- swojej epoki, G22, A48 i U13 w epoce II są odrzucone (`research_age`), w epoce III przechodzą, A8 bez A48 jest
-- odrzucona (`research_locked`), U2 przechodzi w epoce I, a gracz nie woła funkcji serwera.
-- Tabel ani uprawnień do nich ta migracja nie zmienia; zapis zamku przez właściciela i obcego sprawdza
-- `defense_techs_age_three_test.sql` na tej samej regule `private.castle_research_problem`.
-- Testy biegną też na projekcie w chmurze, w transakcji, która się cofa: nie tworzą kont ani wierszy.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(28);

-- ---- drzewko ----
select is(private.tech_tree() -> 'G22', '[2, ["G1"]]'::jsonb, 'G22 Węglarstwo: epoka III, wymaga G1');
select is(private.tech_tree() -> 'G23', '[2, ["G4", "G22"]]'::jsonb, 'G23 Górnictwo rudy: epoka III, wymaga G4 i G22');
select is(private.tech_tree() -> 'A48', '[2, ["G23"]]'::jsonb, 'A48 Kowalstwo: epoka III, wymaga G23');
select is(private.tech_tree() -> 'A49', '[2, ["A48"]]'::jsonb, 'A49 Płatnerstwo: epoka III, wymaga A48');
select is(private.tech_tree() -> 'A50', '[2, ["A48"]]'::jsonb, 'A50 Szermierka z puklerzem: epoka III, wymaga A48');
select is(private.tech_tree() -> 'A51', '[2, ["A49", "A22"]]'::jsonb, 'A51 Rycerstwo: epoka III, wymaga A49 i A22');
select is(private.tech_tree() -> 'A8', '[2, ["A2", "A48"]]'::jsonb, 'A8 Kusza z korbą: epoka III, wymaga A2 i A48');
select is(private.tech_tree() -> 'U13', '[2, ["U2", "U3"]]'::jsonb, 'U13 Zielarnia: epoka III, wymaga U2 i U3');
select is(private.tech_tree() -> 'U2', '[0, []]'::jsonb, 'U2 Zielarstwo: epoka I, bez wymagań');
select is(private.tech_tree() -> 'U3', '[1, ["U1"]]'::jsonb, 'U3 Wiara: epoka II, wymaga U1');
select is(private.tech_tree() -> 'O10', '[2, ["O3", "O6"]]'::jsonb, 'O10 z poprzedniej wersji drzewka zostaje');
select ok(not exists (select 1 from unnest(array['G22', 'G23', 'A48', 'A49', 'A50', 'A51', 'A8', 'U13', 'U2', 'U3']) c
    where c = any (private.research_doctrines()) or c = any (private.research_leveled())),
  'nowe technologie nie są doktrynami');

-- ---- koszt i czas epoki ----
select is(private.research_need_ms('{}', '{A48}'), 20160000::numeric, 'A48 trwa 5,6 h (ADR 0125)');
select is(private.research_need_ms('{}', '{U2, U3, U13}'), (60000 + 2790000 + 13320000)::numeric,
  'U2 minuta, U3 46,5 min, U13 3,7 h');
select is(private.research_spend(
    '{"research": {"done": ["O1", "G1", "A7", "G4", "G6"]}}',
    '{"research": {"done": ["O1", "G1", "A7", "G4", "G6", "G22"], "active": {"code": "G23"}}}'),
  '{5940, 2970, 2970, 0}'::bigint[], 'G22 zbadana i G23 w toku: koszty z drzewka (ADR 0125)');
select is(private.research_head_ms('{"research": {"done": ["G1", "G4", "G22"], "active": {"code": "G23"}}}'),
  16200000::bigint, 'G23 w toku: kredyt najwyżej 4,5 h');

-- ---- epoka technologii w zapisie ----
-- Dwór (rodzaj 5) na poziomie 10 z O1, G1 i A7 to epoka II, na poziomie 11 z G6 epoka III, na poziomie 1 epoka I.
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 10, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "G22"]}}'), 'research_age',
  'G22 w epoce II odrzucona');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 10, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "G22", "G23", "A48"]}}'), 'research_age',
  'A48 w epoce II odrzucona');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 10, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "U1", "U2", "U3", "U13"]}}'), 'research_age',
  'U13 w epoce II odrzucona');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 10, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "U1", "U2", "U3"]}}'), null,
  'U3 w epoce II przechodzi');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 11, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "G22"]}}'), null,
  'G22 w epoce III przechodzi');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 11, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "G22", "G23", "A48", "A8"]}}'), null,
  'A48 i A8 w epoce III przechodzą');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 11, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "U1", "U2", "U3", "U13"]}}'), null,
  'U13 w epoce III przechodzi');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 11, 30, 30, 2, 2]]},
    "research": {"done": ["O1", "G1", "G18", "G19", "A2", "A43", "A7", "G4", "G6", "A8"]}}'), 'research_locked',
  'A8 z A2, ale bez A48 odrzucona');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]},
    "research": {"done": ["U2"]}}'), null, 'U2 w epoce I przechodzi');
select is(private.castle_research_problem('{"grid": {"buildings": [[1, 5, 1, 30, 30, 2, 2]]},
    "research": {"done": ["U1", "U3"]}}'), 'research_age', 'U3 w epoce I odrzucona');

-- ---- gracz nie woła funkcji serwera ----
set local role authenticated;
select throws_ok($$select private.tech_tree()$$, '42501', null, 'gracz nie wywoła tech_tree');
reset role;
set local role anon;
select throws_ok($$select private.tech_tree()$$, '42501', null, 'anon nie wywoła tech_tree');
reset role;

select * from finish();
rollback;
