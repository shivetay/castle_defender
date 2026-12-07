-- Unikalni generałowie w katalogu (#826, ADR 0115): rodzaje 12 Mistrz łuku, 13 Mistrz ognia, 14 Strażnik bramy,
-- 15 Mistrz tarcz, epoka I (0), nie ze sklepu. Wchodzi PO `*_unique_generals.sql` (własność `player_generals`, draft
-- `general`, odmowy) i razem z klientem, który zna te rodzaje (Generals, perki w symulacji, portrety).
--
-- Zmienia się tylko katalog: zakres (`general_max`) i epokę (`general_age`) biorą z niego `checked_generals`,
-- `castle_general`, `launch_attack`, `defense_problem` i `claim_offer`. Od teraz zapis zamku przyjmuje zdobytego
-- unikalnego generała (w składzie i w rezerwie, bez opłaty rekrutacji), atak nim dowodzi, a obrona może mieć go za
-- komendanta. `private.general_is_shop` (sklep albo unikalny) i `shop_offers_general_not_unique` są z poprzedniej migracji.
--
-- KONTRAKT: Generals.KIND_AGE, Generals.SHOP i Generals.UNIQUE w grze (`test_generals_catalog_matches_server`)
-- i MAX_GENERAL w `supabase/functions/_shared/generals.ts`.
-- pgTAP: `supabase/tests/database/unique_generals_catalog_test.sql`.

create or replace function private.generals_catalog()
returns table (kind integer, age integer, shop boolean)
language sql
immutable
set search_path = ''
as $$
  -- rodzaj, epoka (0 = I), ze sklepu; KONTRAKT: Generals.KIND_AGE, Generals.SHOP
  values (0, 0, false), (1, 0, false), (2, 0, false), (3, 0, true), (4, 1, false), (5, 1, false), (6, 1, false), (7, 1, true), (8, 2, false), (9, 2, false), (10, 2, false), (11, 2, true), (12, 0, false), (13, 0, false), (14, 0, false), (15, 0, false)
$$;
