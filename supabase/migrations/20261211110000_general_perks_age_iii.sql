-- Perki generałów epoki III (#790): Natchniony (2) i Mistrz pułapek (3). Zmienia się tylko katalog perków: zakres
-- (`general_perk_max`) i epokę (`general_perk_age`) biorą z niego `checked_generals` i `castle_general` (migracje
-- `*_generals_catalog.sql`, `*_generals_reserve.sql`). Zapis zamku z epoki niższej niż III zdejmuje te perki
-- (generał zostaje bez perka), a generał ataku z takiego zamku idzie do bitwy bez perka.
--
-- KONTRAKT: Generals.PERK_AGE w grze (test Godota `test_generals_catalog_matches_server`).
-- pgTAP: `supabase/tests/database/general_perks_age_iii_test.sql`.

create or replace function private.general_perks_catalog()
returns table (perk integer, age integer)
language sql
immutable
set search_path = ''
as $$
  -- perk, epoka (0 = I); KONTRAKT: Generals.PERK_AGE
  values (0, 0), (1, 1), (2, 2), (3, 2)
$$;
