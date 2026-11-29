-- #442: technologie Obrony O5–O10 i trzecia epoka badań (#103, PR 2 z 9, ADR 0026).
--
-- Gra dostaje w drzewku (TechTree.TECHS, gałąź Obrona, bada Dwór) O5 Hurdycje (epoka II, wymaga O1),
-- O6 Blanki i krenelaż (epoka III, wymaga G6), O7 Brona i most zwodzony, O8 Baszta okrągła (epoka III, wymagają O6),
-- O9 Machikuły (epoka III, wymaga O5 i O6) i O10 Fosa wodna (epoka III, wymaga O3 i O6). O5 i O6 działają w bitwie
-- (obrońca na stanowisku dostaje mniej obrażeń od strzał); bitwę liczy worker weryfikacji packiem nowego
-- `sim_version` (ADR 0008), więc tu nie ma nic z bitwy. O5 i O6 nie są doktrynami (stały koszt epoki, jeden poziom),
-- więc `private.research_doctrines`, `private.research_leveled` i `private.doctrine_max_level` się nie zmieniają.
-- Serwer musi znać:
-- - drzewko `private.tech_tree` jak w `*_mill.sql`, z O5–O10:
--   TECH_TREE = {"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A60": [0, []], "A61": [1, ["A60"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O5": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G25": [0, []], "G26": [1, ["G25"]], "U1": [0, []], "U14": [0, []], "U15": [1, ["U14"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]]}
--   Technologię z epoki wyższej niż epoka zamku odrzuca jak dotąd `private.castle_research_problem` (kod `research_age`),
--   więc O6–O10 przechodzą tylko w epoce III (Dwór 11+ i G6, `private.castle_age`);
-- - koszt badań epoki III (`private.research_cost`, ResearchConfig.cost):
--   RESEARCH_BASE_COST = [[100, 50, 50, 0], [400, 300, 200, 0], [1600, 1200, 800, 0]], COST_STEP_PERCENT = 160.
--   Do tej pory epoka III brała koszt epoki II (`p_age >= 1`);
-- - czas badań epoki III (ResearchConfig.time_ms): BASE_TIME_S = [60, 1800, 7200] sekund w `private.research_need_ms`
--   (reguła `research_too_fast`), `private.research_head_ms` (kredyt badania w toku) i `private.research_level_need_ms`
--   (kolejne poziomy doktryn). Do tej pory tablica `array[60000, 1800000]` dawała dla epoki III null: `sum` go pomijał,
--   a `least` ignorował, więc serwer przyjąłby badanie epoki III od ręki. Teraz to 7200000 ms (2 h).
-- Starszy klient nie zna O5–O10 i nie bada technologii epoki III (jego drzewko ich nie ma), więc jego zapisy przechodzą
-- jak dotąd. Nowych danych o graczu nie ma. Migrację wgrywa właścicielka razem z wydaniem klienta z #442.
--
-- Każda funkcja to najnowsza wersja z wcześniejszych migracji z nowym drzewkiem albo trzecią epoką. `create or replace`
-- zostawia uprawnienia; mimo to powtarzamy je jawnie: revoke dla wszystkich, a grant dla service_role tylko tam,
-- gdzie miały go wcześniejsze migracje. Liczby pilnują testy gry (`tests/test_army_research_goods_sanity.gd`,
-- `tests/test_research_fixed_cost.gd`, `tests/test_economy_growth.gd`, `tests/test_doctrine_levels_server.gd`,
-- `tests/test_defense_techs_age_three.gd`) po znacznikach w komentarzach, a pgTAP
-- `supabase/tests/database/defense_techs_age_three_test.sql`.

-- Drzewko technologii: {kod: [epoka, [wymagane]]} (TechTree.TECHS), z O5–O10.
create or replace function private.tech_tree()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A60": [0, []], "A61": [1, ["A60"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O5": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G25": [0, []], "G26": [1, ["G25"]], "U1": [0, []], "U14": [0, []], "U15": [1, ["U14"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]]}'::jsonb
$$;

-- Koszt technologii epoki `p_age`, gdy rozpoczęto już `p_step` doktryn tej epoki (ResearchConfig.cost), z epoką III.
create or replace function private.research_cost(p_age integer, p_step bigint)
returns bigint[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_out bigint[] := case when p_age >= 2 then array[1600, 1200, 800, 0] when p_age >= 1 then array[400, 300, 200, 0] else array[100, 50, 50, 0] end;
begin
  for s in 1 .. greatest(p_step, 0) loop
    for i in 1 .. 4 loop
      v_out[i] := v_out[i] * 160 / 100;
    end loop;
  end loop;
  return v_out;
end;
$$;

-- Czas (ms) badania technologii z `p_new`, których nie ma w `p_old`: stały czas epoki razy ich liczba (z epoką III).
create or replace function private.research_need_ms(p_old text[], p_new text[])
returns numeric
language sql
immutable
set search_path = ''
as $$
  select coalesce(sum((array[60000, 1800000, 7200000])[a.age + 1] * a.k), 0)
  from (
    select (t.value ->> 0)::integer as age,
      count(*) filter (where t.key = any (p_new) and t.key <> all (p_old)) as k
    from jsonb_each(private.tech_tree()) t
    group by 1
  ) a
$$;

-- Czas (ms) kolejnych poziomów doktryn w `p_new` ponad `p_old` (pierwszy poziom liczy research_need_ms):
-- stały czas epoki za każdy nowy poziom ponad pierwszy (jak w `*_doctrine_levels.sql`, z epoką III).
create or replace function private.research_level_need_ms(p_old jsonb, p_new jsonb)
returns numeric
language sql
immutable
set search_path = ''
as $$
  select coalesce(sum((array[60000, 1800000, 7200000])[(private.tech_tree() -> c ->> 0)::integer + 1]
      * greatest(private.tech_level(p_new, c) - greatest(private.tech_level(p_old, c), 1), 0)), 0)
  from unnest(private.research_leveled()) c
$$;

-- Pełny czas (ms) badania w toku w zapisie według drzewka, gdy da się je zacząć: niezbadana technologia
-- z wymaganiami albo kolejny poziom doktryny z poziomami (jak w `*_doctrine_levels.sql`, z epoką III).
create or replace function private.research_head_ms(p_castle jsonb)
returns bigint
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_done text[] := coalesce(private.research_codes(p_castle), '{}');
  v_code text;
  v_age integer;
begin
  if jsonb_typeof(p_castle -> 'research' -> 'active' -> 'code') is distinct from 'string' then
    return 0;
  end if;
  v_code := p_castle -> 'research' -> 'active' ->> 'code';
  if not private.tech_tree() ? v_code
      or (v_code = any (v_done) and v_code <> all (private.research_leveled()))
      or exists (select 1 from jsonb_array_elements_text(private.tech_tree() -> v_code -> 1) r where r <> all (v_done)) then
    return 0;
  end if;
  v_age := (private.tech_tree() -> v_code ->> 0)::integer;
  return (array[60000, 1800000, 7200000])[v_age + 1];
end;
$$;

revoke all on function private.tech_tree() from public, anon, authenticated;
revoke all on function private.research_cost(integer, bigint) from public, anon, authenticated;
revoke all on function private.research_need_ms(text[], text[]) from public, anon, authenticated;
revoke all on function private.research_level_need_ms(jsonb, jsonb) from public, anon, authenticated;
revoke all on function private.research_head_ms(jsonb) from public, anon, authenticated;
grant execute on function private.tech_tree() to service_role;
