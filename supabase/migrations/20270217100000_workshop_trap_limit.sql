-- Limit pułapek z Warsztatu oblężniczego (#1120, ADR 0165). Liczby jak w grze (TrapConfig.limit):
--   LIMIT_PER_MANOR_LEVEL = 2 na poziom Dworu (rodzaj 5, najwyżej 25) i WORKSHOP_LIMIT_MAX = 5: +1 za poziom
--   Warsztatu oblężniczego (rodzaj 46), najwyżej +5. Plac budowy (poziom 0) nie daje premii.
-- Limit tylko rośnie, więc zapisy starszych wersji gry przechodzą jak dotąd. Uprawnienia bez zmian: funkcję woła
-- `private.defense_problem` (wyzwalacz zamku i `begin_attack` jako service_role), a gracz nie.
create or replace function private.trap_limit(p_castle jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select 2 * least(greatest(coalesce((select b.level from private.castle_levels(p_castle) b
      where b.kind = 5 order by b.id limit 1), 1), 1), 25)
    + least(greatest(coalesce((select max(b.level) from private.castle_levels(p_castle) b
      where b.kind = 46), 0), 0), 5)
$$;
revoke all on function private.trap_limit(jsonb) from public, anon, authenticated;
grant execute on function private.trap_limit(jsonb) to service_role;
