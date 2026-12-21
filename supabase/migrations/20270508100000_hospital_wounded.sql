-- #617 (ADR 0199): Szpital od poziomu 16 zwraca 30% poległych. Liczby TYMCZASOWE.
--
-- - `private.wounded_percent(zamek)`: do tabeli technologia → procent (U2 10%, `*_wounded_return.sql`) dochodzi gotowy
--   Szpital (HOSPITAL = 63) na poziomie budynku co najmniej 16: 30%. Liczy się najwyższy procent, bez sumowania, jak
--   Research.wounded_percent w grze (RecruitmentConfig.HOSPITAL_WOUNDED_LEVEL i HOSPITAL_WOUNDED_PERCENT). Plac budowy
--   ma poziom 0, a rozbudowa podnosi poziom dopiero po zakończeniu, więc liczy się tylko gotowy Szpital.
-- - Poziom bierze się z kopii zamku na serwerze w chwili startu ataku (wyzwalacz `attacks_attacker_wounded` bez zmian),
--   więc telefon go nie poda. Zapis zamku sprawdza poziomy budynków przy każdym zapisie (castle_buildings_problem,
--   build_flow), więc Szpitala 16 nie da się wpisać bez opłaconej rozbudowy.
-- - Namiot medyka (#642) dalej dodaje 15 punktów po wygranej (`attacks_army_losses` bez zmian): 30% → 45%.
--
-- Symulacja bitwy się nie zmienia: `sim_version` i pack weryfikacji zostają. Nowych danych o graczu nie ma.
-- Starszy klient liczy bez Szpitala, a straty i tak rozlicza serwer (`castle_army_pending`), więc po rozliczeniu
-- zamek gracza zgadza się z serwerem. Liczby pilnują `tests/test_hospital_wounded.gd`
-- i `supabase/tests/database/hospital_wounded_test.sql`.

create or replace function private.wounded_percent(p_castle jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select greatest(
    coalesce((
      select max(w.pct)
      from (values ('U2', 10)) as w(code, pct)
      where w.code = any (coalesce(private.research_codes(p_castle), '{}'::text[]))), 0),
    coalesce((
      select max(case when b.kind = 63 and b.level >= 16 then 30 else 0 end)
      from private.castle_buildings(p_castle) b), 0))::integer;
$$;
comment on function private.wounded_percent(jsonb) is
  'Procent poległych, którzy po bitwie wracają do oddziału (#108, #617): najwyższy ze zbadanych technologii i Szpitala od poziomu 16.';
revoke all on function private.wounded_percent(jsonb) from public, anon, authenticated;
grant execute on function private.wounded_percent(jsonb) to service_role;
