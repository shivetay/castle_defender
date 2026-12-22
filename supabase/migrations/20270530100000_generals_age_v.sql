-- Generałowie epoki V (#114, ADR 0221): zwykli Inżynier fortyfikacji (20) i Pułkownik jazdy (21), sklepowi Rotmistrz
-- najemny (22) i Obrońca bastionu (23). Zmienia się tylko katalog i lista perków rodzaju, jak w `*_generals_age_iv.sql`:
-- resztę (zakresy, epokę, sklep, perki) biorą z nich `checked_generals`, `castle_general`, `launch_attack`,
-- `defense_problem` i `claim_offer`. Zamek z epoki niższej niż V nie zachowa tych generałów, a oferty sklepowych
-- `claim_offer` odrzuci z `age_locked`.
--
-- KONTRAKT: Generals.KIND_AGE, Generals.SHOP, Generals.KIND_THEME i THEME_PERKS w grze (test Godota
-- `test_generals_catalog_matches_server`) i MAX_GENERAL w `supabase/functions/_shared/generals.ts`. Ofert migracja
-- nie dodaje (panel admina). Bez nowych tabel, kolumn i uprawnień.
-- pgTAP: `supabase/tests/database/generals_age_v_test.sql`.

create or replace function private.generals_catalog()
returns table (kind integer, age integer, shop boolean)
language sql
immutable
set search_path = ''
as $$
  -- rodzaj, epoka (0 = I), ze sklepu; KONTRAKT: Generals.KIND_AGE, Generals.SHOP
  values (0, 0, false), (1, 0, false), (2, 0, false), (3, 0, true), (4, 1, false), (5, 1, false), (6, 1, false), (7, 1, true), (8, 2, false), (9, 2, false), (10, 2, false), (11, 2, true), (12, 0, false), (13, 0, false), (14, 0, false), (15, 0, false), (16, 3, false), (17, 3, false), (18, 3, true), (19, 3, true), (20, 4, false), (21, 4, false), (22, 4, true), (23, 4, true)
$$;

create or replace function private.general_kind_perks()
returns table (kind integer, perks integer[])
language sql
immutable
set search_path = ''
as $$
  -- rodzaj, perki jego tematu; KONTRAKT: Generals.KIND_THEME i Generals.THEME_PERKS
  values (0, '{4, 1, 2, 13}'::integer[]), (1, '{0, 5, 2, 13}'::integer[]), (2, '{10, 11, 3, 14}'::integer[]), (3, '{12, 1, 2, 13}'::integer[]), (4, '{0, 5, 2, 13}'::integer[]), (5, '{6, 7, 2, 14}'::integer[]), (6, '{10, 11, 3, 14}'::integer[]), (7, '{4, 1, 2, 13}'::integer[]), (8, '{6, 7, 2, 14}'::integer[]), (9, '{10, 11, 3, 14}'::integer[]), (10, '{8, 1, 9, 13}'::integer[]), (11, '{4, 1, 2, 13}'::integer[]), (12, '{8, 1, 9, 13}'::integer[]), (13, '{6, 7, 2, 14}'::integer[]), (14, '{10, 11, 3, 14}'::integer[]), (15, '{4, 1, 2, 13}'::integer[]), (16, '{6, 7, 2, 14}'::integer[]), (17, '{8, 1, 9, 13}'::integer[]), (18, '{0, 5, 2, 13}'::integer[]), (19, '{10, 11, 3, 14}'::integer[]), (20, '{6, 7, 2, 14}'::integer[]), (21, '{0, 5, 2, 13}'::integer[]), (22, '{0, 5, 2, 13}'::integer[]), (23, '{10, 11, 3, 14}'::integer[])
$$;
