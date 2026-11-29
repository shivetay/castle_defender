-- #461: technologie produkcji żelaza epoki III (G22–G23, A48–A51, A8, U13) z wymaganiami U2 i U3.
--
-- Gra dostaje w drzewku (TechTree.TECHS) G22 Węglarstwo (epoka III, wymaga G1), G23 Górnictwo rudy (epoka III,
-- wymaga G4 i G22), A48 Kowalstwo (epoka III, wymaga G23), A49 Płatnerstwo i A50 Szermierka z puklerzem (epoka III,
-- wymagają A48), A51 Rycerstwo (epoka III, wymaga A49 i A22), A8 Kusza z korbą (epoka III, wymaga A2 i A48),
-- U13 Zielarnia (epoka III, wymaga U2 i U3), U2 Zielarstwo (epoka I, bez wymagań) i U3 Wiara (epoka II, wymaga U1).
-- Żadna z nich nie ma jeszcze efektu (budynki, jednostki, surowiec żelazo, ranni i morale wejdą w swoich ticketach),
-- nie jest doktryną (stały koszt epoki, jeden poziom) ani technologią kluczową, więc `private.research_doctrines`,
-- `private.research_leveled`, `private.doctrine_max_level`, `private.castle_age`, koszt i czas badań się nie zmieniają.
-- Serwer musi znać tylko nowe drzewko `private.tech_tree` (jak w `*_defense_techs_age_three.sql`, z nowymi kodami):
--   TECH_TREE = {"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A60": [0, []], "A61": [1, ["A60"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O5": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G25": [0, []], "G26": [1, ["G25"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]]}
--   Technologię z epoki wyższej niż epoka zamku odrzuca jak dotąd `private.castle_research_problem` (kod `research_age`),
--   a technologię bez wymagań kod `research_locked`; koszt (1600/1200/800/0) i czas (2 h) epoki III liczą
--   `private.research_cost`, `private.research_need_ms` i `private.research_head_ms` z `*_defense_techs_age_three.sql`
--   na podstawie drzewka, więc nowe kody dostają je same.
-- Starszy klient nie zna nowych kodów (jego drzewko ich nie ma), więc jego zapisy przechodzą jak dotąd.
-- Nowych danych o graczu nie ma. Migrację wgrywa właścicielka razem z wydaniem klienta z #461.
--
-- `create or replace` zostawia uprawnienia; mimo to powtarzamy je jawnie: revoke dla wszystkich, a grant dla
-- service_role jak we wcześniejszych migracjach. Drzewko pilnuje test gry `tests/test_army_research_goods_sanity.gd`
-- (najnowsza migracja z `private.tech_tree`) po znaczniku w komentarzu, a pgTAP
-- `supabase/tests/database/iron_techs_age_three_test.sql`.

-- Drzewko technologii: {kod: [epoka, [wymagane]]} (TechTree.TECHS), z technologiami żelaza epoki III, U2 i U3.
create or replace function private.tech_tree()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A60": [0, []], "A61": [1, ["A60"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O5": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G25": [0, []], "G26": [1, ["G25"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]]}'::jsonb
$$;

revoke all on function private.tech_tree() from public, anon, authenticated;
grant execute on function private.tech_tree() to service_role;
