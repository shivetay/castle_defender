-- Perki dodatkowe epoki V (#1265, ADR 0223): 15 Saper (tematy oblężenie i obrona) i 16 Taktyk (piechota, rajd, strzelcy,
-- morale). Zmienia się tylko katalog perków i lista perków rodzaju: `checked_generals` i `castle_general` biorą z nich
-- zakres, epokę i temat. Zamek z epoki niższej niż V nie zachowa tych perków ani nie wyśle z nimi generała.
--
-- KONTRAKT: Generals.PERK_AGE, KIND_THEME i THEME_PERKS w grze (test Godota `test_generals_catalog_matches_server`).
-- Bez nowych tabel, kolumn i uprawnień.
-- pgTAP: `supabase/tests/database/general_perks_age_v_test.sql`.

create or replace function private.general_perks_catalog()
returns table (perk integer, age integer)
language sql
immutable
set search_path = ''
as $$
  -- perk, epoka (0 = I); KONTRAKT: Generals.PERK_AGE
  values (0, 0), (1, 1), (2, 2), (3, 2), (4, 0), (5, 1), (6, 0), (7, 1), (8, 0), (9, 2), (10, 0), (11, 1), (12, 0), (13, 3), (14, 3), (15, 4), (16, 4)
$$;

create or replace function private.general_kind_perks()
returns table (kind integer, perks integer[])
language sql
immutable
set search_path = ''
as $$
  -- rodzaj, perki jego tematu; KONTRAKT: Generals.KIND_THEME i Generals.THEME_PERKS
  values (0, '{4, 1, 2, 13, 16}'::integer[]), (1, '{0, 5, 2, 13, 16}'::integer[]), (2, '{10, 11, 3, 14, 15}'::integer[]), (3, '{12, 1, 2, 13, 16}'::integer[]), (4, '{0, 5, 2, 13, 16}'::integer[]), (5, '{6, 7, 2, 14, 15}'::integer[]), (6, '{10, 11, 3, 14, 15}'::integer[]), (7, '{4, 1, 2, 13, 16}'::integer[]), (8, '{6, 7, 2, 14, 15}'::integer[]), (9, '{10, 11, 3, 14, 15}'::integer[]), (10, '{8, 1, 9, 13, 16}'::integer[]), (11, '{4, 1, 2, 13, 16}'::integer[]), (12, '{8, 1, 9, 13, 16}'::integer[]), (13, '{6, 7, 2, 14, 15}'::integer[]), (14, '{10, 11, 3, 14, 15}'::integer[]), (15, '{4, 1, 2, 13, 16}'::integer[]), (16, '{6, 7, 2, 14, 15}'::integer[]), (17, '{8, 1, 9, 13, 16}'::integer[]), (18, '{0, 5, 2, 13, 16}'::integer[]), (19, '{10, 11, 3, 14, 15}'::integer[]), (20, '{6, 7, 2, 14, 15}'::integer[]), (21, '{0, 5, 2, 13, 16}'::integer[]), (22, '{0, 5, 2, 13, 16}'::integer[]), (23, '{10, 11, 3, 14, 15}'::integer[])
$$;
