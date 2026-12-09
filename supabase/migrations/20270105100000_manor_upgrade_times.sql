-- #947: krótsza przebudowa Dworu na kolejną epokę. Od ADR 0123 czas przebudowy był sumą dawnych pięciu poziomów, ale
-- najwyżej 84 h, więc każde przejście (I → II, II → III, III → IV) trwało 84 h. Teraz Dwór ma własną krzywą
-- (decyzja właścicielki): 8 h na epokę II, 24 h na III i 48 h na IV. Koszt surowców bez zmian (`private.build_cost`
-- jak w `*_manor_per_age.sql`):
-- - czas Dworu (`private.build_time_ms`): MANOR_TIME_S = [0, 0, 0, 0, 0, 0, 0, 0, 0, 28800, 0, 0, 0, 0, 86400, 0, 0, 0, 0, 172800]
--
-- Zmienia się tylko tablica Dworu w `private.build_time_ms`; czasy innych budynków jak w `*_manor_per_age.sql`.
-- Przebudowy w toku zostają z czasem z chwili zlecenia (decyzja właścicielki), migracja nie rusza danych graczy.
-- Zgodność: starszy klient po migracji czeka 84 h, czyli dłużej, niż serwer wymaga (przechodzi). Nowy klient bez migracji
-- kończy przebudowę wcześniej, niż serwer pozwala, więc migrację wgrywa się przed wydaniem klienta z #947.
-- Nowych danych o graczu nie ma. Liczby pilnuje `tests/test_building_sanity.gd` po znacznikach w komentarzu,
-- a pgTAP `age_two_balance_test.sql`, `age_three_balance_test.sql` i `age_four_balance_test.sql`.

-- Czas budowy poziomu `p_level` (narastająco) w ms jak BuildConfig.time_ms, z Powroźnikiem (40 s jak Cięciwiarz).
create or replace function private.build_time_ms(p_kind bigint, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case
    when p_level < 1 or p_level > 20 then 0::bigint
    when p_kind = 5 then (array[0, 0, 0, 0, 0, 0, 0, 0, 0, 28800, 0, 0, 0, 0, 86400, 0, 0, 0, 0, 172800])[p_level]::bigint * 1000
    else coalesce((array[5, 10, 30, 60, 45, 0, 40, 50, 60, 50, 40, 60, 50, 60, 45, 30, 40, 60, 60, 75, 70, 90, 70, 0, 60, 45, 5, 60, 40, 30, 50, 50, 50, 0, 45, 50, 55, 60, 55, 10, 20, 60, 40, 65, 65, 0, 60, 60, 10, 40])[p_kind + 1], 0)::bigint
      * case when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 15
          then 720 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500])[p_level] - 1350) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 10
          then 255 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500])[p_level] - 420) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 5
          then 90 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500])[p_level] - 90) * 50 / 100
          else (array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500])[p_level] end * 1000
  end
$$;

revoke all on function private.build_time_ms(bigint, bigint) from public, anon, authenticated;
