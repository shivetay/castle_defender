-- #1082: otwarcie epoki V dla graczy. Epoka VI zostaje zamknięta (#1093).
--
-- `private.open_ages` = OPEN_COUNT = 5 (ADR 0182): serwer przyjmuje przebudowę Dworu na V (poziom 25) z O14 i G33, a Dwór VI
-- (poziom 30), w zabudowie albo w kolejce, dalej odrzuca jako `building_locked`. Ta sama liczba przesuwa pułap fal po samouczku
-- (`private.pve_endless_wave`) do epoki V, razem z prochem w nagrodzie. Nowych danych o graczu nie ma.
-- Migrację wgrywa CI po merge'u, PRZED wydaniem klienta z OPEN_COUNT = 5: bez niej serwer cofa przebudowę Dworu.
create or replace function private.open_ages()
returns integer
language sql
immutable
set search_path = ''
as $$
  select 5
$$;
revoke all on function private.open_ages() from public, anon, authenticated;
grant execute on function private.open_ages() to service_role;
