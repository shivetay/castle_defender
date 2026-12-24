-- Generałowie epoki VI (#117, ADR 0238): zwykli Marszałek (24) i Komendant twierdzy (25), sklepowi Generał artylerii (26)
-- i Pułkownik gwardii (27), oraz perk epoki VI Sztab (17) we wszystkich tematach. Zmieniają się tylko katalogi i lista perków
-- rodzaju, jak w `*_generals_age_v.sql` i `*_general_perks_age_v.sql`: resztę (zakresy, epokę, sklep, perki) biorą z nich
-- `checked_generals`, `castle_general`, `launch_attack`, `defense_problem` i `claim_offer`. Zamek z epoki niższej niż VI nie
-- zachowa tych generałów ani perka, a oferty sklepowych `claim_offer` odrzuci z `age_locked`.
--
-- KONTRAKT: Generals.KIND_AGE, SHOP, PERK_AGE, KIND_THEME i THEME_PERKS w grze (test Godota
-- `test_generals_catalog_matches_server`) i MAX_GENERAL w `supabase/functions/_shared/generals.ts`. Ofert migracja
-- nie dodaje (panel admina). Bez nowych tabel, kolumn i uprawnień.
-- pgTAP: `supabase/tests/database/generals_age_vi_test.sql`.

create or replace function private.generals_catalog()
returns table (kind integer, age integer, shop boolean)
language sql
immutable
set search_path = ''
as $$
  -- rodzaj, epoka (0 = I), ze sklepu; KONTRAKT: Generals.KIND_AGE, Generals.SHOP
  values (0, 0, false), (1, 0, false), (2, 0, false), (3, 0, true), (4, 1, false), (5, 1, false), (6, 1, false), (7, 1, true), (8, 2, false), (9, 2, false), (10, 2, false), (11, 2, true), (12, 0, false), (13, 0, false), (14, 0, false), (15, 0, false), (16, 3, false), (17, 3, false), (18, 3, true), (19, 3, true), (20, 4, false), (21, 4, false), (22, 4, true), (23, 4, true), (24, 5, false), (25, 5, false), (26, 5, true), (27, 5, true)
$$;

create or replace function private.general_perks_catalog()
returns table (perk integer, age integer)
language sql
immutable
set search_path = ''
as $$
  -- perk, epoka (0 = I); KONTRAKT: Generals.PERK_AGE
  values (0, 0), (1, 1), (2, 2), (3, 2), (4, 0), (5, 1), (6, 0), (7, 1), (8, 0), (9, 2), (10, 0), (11, 1), (12, 0), (13, 3), (14, 3), (15, 4), (16, 4), (17, 5)
$$;

create or replace function private.general_kind_perks()
returns table (kind integer, perks integer[])
language sql
immutable
set search_path = ''
as $$
  -- rodzaj, perki jego tematu; KONTRAKT: Generals.KIND_THEME i Generals.THEME_PERKS
  values (0, '{4, 1, 2, 13, 16, 17}'::integer[]), (1, '{0, 5, 2, 13, 16, 17}'::integer[]), (2, '{10, 11, 3, 14, 15, 17}'::integer[]), (3, '{12, 1, 2, 13, 16, 17}'::integer[]), (4, '{0, 5, 2, 13, 16, 17}'::integer[]), (5, '{6, 7, 2, 14, 15, 17}'::integer[]), (6, '{10, 11, 3, 14, 15, 17}'::integer[]), (7, '{4, 1, 2, 13, 16, 17}'::integer[]), (8, '{6, 7, 2, 14, 15, 17}'::integer[]), (9, '{10, 11, 3, 14, 15, 17}'::integer[]), (10, '{8, 1, 9, 13, 16, 17}'::integer[]), (11, '{4, 1, 2, 13, 16, 17}'::integer[]), (12, '{8, 1, 9, 13, 16, 17}'::integer[]), (13, '{6, 7, 2, 14, 15, 17}'::integer[]), (14, '{10, 11, 3, 14, 15, 17}'::integer[]), (15, '{4, 1, 2, 13, 16, 17}'::integer[]), (16, '{6, 7, 2, 14, 15, 17}'::integer[]), (17, '{8, 1, 9, 13, 16, 17}'::integer[]), (18, '{0, 5, 2, 13, 16, 17}'::integer[]), (19, '{10, 11, 3, 14, 15, 17}'::integer[]), (20, '{6, 7, 2, 14, 15, 17}'::integer[]), (21, '{0, 5, 2, 13, 16, 17}'::integer[]), (22, '{0, 5, 2, 13, 16, 17}'::integer[]), (23, '{10, 11, 3, 14, 15, 17}'::integer[]), (24, '{4, 1, 2, 13, 16, 17}'::integer[]), (25, '{10, 11, 3, 14, 15, 17}'::integer[]), (26, '{6, 7, 2, 14, 15, 17}'::integer[]), (27, '{4, 1, 2, 13, 16, 17}'::integer[])
$$;
