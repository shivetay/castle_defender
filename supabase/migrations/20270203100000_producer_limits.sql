-- ADR 0150: limit wytwórców jak limit budynków gospodarki (#1025, ADR 0145, `*_building_limits.sql`).
--
-- Decyzje właścicielki (13.12.2026), liczby TYMCZASOWE:
-- - wytwórcy (zakładka „Wytwórcy” w panelu budowy, BuildConfig.COUNT_LIMITS): Chata łowczego (6), Garbarnia (7),
--   Skórnik (8), Drzewcarz (9), Cięciwiarz (10), Łukmistrz (11), Grotnik (12), Rymarz (13), Smolarnia (14), Mielerz (34),
--   Kopalnia rudy (35), Kuźnia (36), Płatnerz (37), Warsztat samostrzałów (38), Puszkarz (43), Prochownia (44)
--   i Powroźnik (49): CRAFT_LIMIT = [4, 4, 4, 4, 4], czyli 4 w każdej epoce Dworu, z placami budowy i ruinami;
-- - Odlewnia dział (51) zostaje jedna na zamek (`private.castle_buildings_problem`), bez miejsc za złoto;
-- - miejsca ponad limit za złoto jak w gospodarce: najwyżej 4 na rodzaj, 300 / 800 / 1500 / 2500 zł, do końca sezonu;
-- - zamek, który już ma więcej wytwórców rodzaju, zostaje bez zmian (`private.building_limit_problem` odrzuca tylko
--   zapis, w którym liczba rośnie ponad limit).
--
-- Zmieniają się tylko dwie funkcje z `*_building_limits.sql`: lista rodzajów z miejscami (`building_slot_kinds`, z niej
-- korzystają wyzwalacz zakupu, bilans, budżet złota i sprawdzenie limitu) i sam limit (`building_count_limit`).
-- Nowych kolumn ani danych o graczu nie ma: kupione miejsca wytwórców trafiają do tej samej `castles.building_slots`.
--
-- Zgodność: starszy klient nie zna limitu wytwórców; jego zapis z piątym wytwórcą rodzaju wraca z `building_limit`
-- (PT422), a telefon przywraca zamek z serwera. Migrację wgrywa CI po merge'u, razem z wydaniem klienta.
-- Liczby pilnuje `tests/test_building_limit.gd` (po znacznikach wyżej), a pgTAP `supabase/tests/database/producer_limits_test.sql`.

create or replace function private.building_slot_kinds()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['4', '16', '25', '28', '30',
    '6', '7', '8', '9', '10', '11', '12', '13', '14', '34', '35', '36', '37', '38', '43', '44', '49']
$$;

create or replace function private.building_count_limit(p_kind bigint, p_manor bigint, p_slots jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case
      when p_kind in (4, 16, 28, 30) then (array[4, 6, 8, 10, 12]::bigint[])[v.age + 1]
      when p_kind = 25 then (array[5, 6, 7, 8, 9]::bigint[])[v.age + 1]
      when p_kind in (6, 7, 8, 9, 10, 11, 12, 13, 14, 34, 35, 36, 37, 38, 43, 44, 49)
        then (array[4, 4, 4, 4, 4]::bigint[])[v.age + 1]
    end + coalesce(private.building_slot_count(p_slots, p_kind::text), 0)
  from (select least(greatest((greatest(coalesce(p_manor, 1), 1) - 1) / 5, 0), 4)::integer as age) v
$$;

revoke all on function private.building_slot_kinds() from public, anon, authenticated;
revoke all on function private.building_count_limit(bigint, bigint, jsonb) from public, anon, authenticated;
