-- Jedna Kasztelania na zamek (decyzja właścicielki, 1.01.2027).
--
-- Kasztelania (SEAL_HOUSE = 24) stoi jedna na zamek, z placem budowy i ruiną (BuildingTypes.one_per_castle), bez miejsc za
-- złoto. Druga nic nie dawała: Sprawdź, Domknij i Zniszczenia działają dla całego zamku z jednej.
--
-- Zamek, który ma ich więcej, zostaje bez zmian (jak w ADR 0145): `private.building_limit_problem` odrzuca tylko zapis, w
-- którym ich przybywa. Dlatego limit jest tutaj, a nie w `private.castle_buildings_problem`: tam `bad_building`
-- zablokowałby każdy zapis takiego zamku.
--
-- Zgodność: starszy klient nie zna limitu; jego zapis z drugą Kasztelanią wraca z `building_limit` (PT422), a telefon
-- przywraca zamek z serwera, jak przy limitach z ADR 0145 i 0150.
--
-- Tabele zgodne z grą:
--   PRODUCER_LIMIT = [4, 6, 8, 10, 12, 14], WAREHOUSE_LIMIT = [5, 6, 7, 8, 9, 10], CRAFT_LIMIT = [4, 4, 4, 4, 4, 4]
--
-- Funkcja to najnowsza wersja z `*_saltpetre_works.sql` z Kasztelanią. Bez nowych danych gracza, tabel i uprawnień.
-- Testy: `tests/test_building_limit.gd`, pgTAP `supabase/tests/database/building_limits_test.sql`.

create or replace function private.building_count_limit(p_kind bigint, p_manor bigint, p_slots jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case
      when p_kind in (4, 16, 28, 30) then (array[4, 6, 8, 10, 12, 14]::bigint[])[v.age + 1]
      when p_kind = 25 then (array[5, 6, 7, 8, 9, 10]::bigint[])[v.age + 1]
      when p_kind in (6, 7, 8, 9, 10, 11, 12, 13, 14, 34, 35, 36, 37, 38, 43, 44, 49, 57, 62)
        then (array[4, 4, 4, 4, 4, 4]::bigint[])[v.age + 1]
      when p_kind in (22, 24, 31) then 1
      when p_kind = 56 then (array[0, 0, 2, 2, 2, 2]::bigint[])[v.age + 1]
    end + coalesce(private.building_slot_count(p_slots, p_kind::text), 0)
  from (select least(greatest((greatest(coalesce(p_manor, 1), 1) - 1) / 5, 0), 5)::integer as age) v
$$;
revoke all on function private.building_count_limit(bigint, bigint, jsonb) from public, anon, authenticated;
