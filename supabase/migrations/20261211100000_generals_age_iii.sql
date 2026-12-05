-- Generałowie epoki III (#789, ADR 0055): Mistrz oblężniczy (8), Kasztelan (9), Mistrz kuszników (10) i sklepowy
-- Komtur (11). Zmienia się tylko katalog: zakresy (`general_max`), epokę (`general_age`) i sklep (`general_is_shop`)
-- biorą z niego `checked_generals`, `castle_general`, `launch_attack`, `defense_problem` i `claim_offer` (migracje
-- `*_generals_catalog.sql`, `*_shop_general.sql`, `*_generals_reserve.sql`). Zamek z epoki niższej niż III nie zachowa
-- tych generałów, a ofertę Komtura `claim_offer` odrzuci z `age_locked`.
--
-- KONTRAKT: Generals.KIND_AGE i Generals.SHOP w grze (test Godota `test_generals_catalog_matches_server`)
-- i MAX_GENERAL w `supabase/functions/_shared/generals.ts`. Oferty Komtura migracja nie dodaje (panel admina).
-- pgTAP: `supabase/tests/database/generals_age_iii_test.sql`.

create or replace function private.generals_catalog()
returns table (kind integer, age integer, shop boolean)
language sql
immutable
set search_path = ''
as $$
  -- rodzaj, epoka (0 = I), ze sklepu; KONTRAKT: Generals.KIND_AGE, Generals.SHOP
  values (0, 0, false), (1, 0, false), (2, 0, false), (3, 0, true), (4, 1, false), (5, 1, false), (6, 1, false), (7, 1, true), (8, 2, false), (9, 2, false), (10, 2, false), (11, 2, true)
$$;
