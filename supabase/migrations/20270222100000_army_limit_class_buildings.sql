-- Większy limit armii z budynków wojska (ADR 0168). Liczby jak w grze (Recruitment.army_limit):
--   Dwór (rodzaj 5) bez zmian: ARMY_PER_MANOR_LEVEL_BY_AGE = [10, 8, 6, 5, 4] za każdy poziom epok I–V;
--   RecruitmentConfig.ARMY_PER_LEVEL za każdy poziom każdego budynku: Kwatery (18) 4 zamiast 2, a Masztalnia (17),
--   Dwór drużyny (19) i Plac łuczniczy (20) po 2. Plac budowy (poziom 0) nic nie daje.
-- Limit tylko rośnie, więc starsze wersje gry przechodzą jak dotąd. Uprawnienia bez zmian: funkcję woła `begin_attack`
-- jako service_role i wyzwalacz zapisu zamku (`army_over_limit`, gdy armia rośnie), a gracz nie.
create or replace function private.army_limit(p_castle jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  with b as materialized (select * from private.castle_buildings(p_castle))
  select coalesce((select 10 * least(greatest(b.level, 1), 5) + 8 * least(greatest(b.level - 5, 0), 5)
        + 6 * least(greatest(b.level - 10, 0), 5)
        + 5 * least(greatest(b.level - 15, 0), 5)
        + 4 * least(greatest(b.level - 20, 0), 5)
      from b where b.kind = 5 order by b.id limit 1), 10)
    + coalesce((select sum(b.level * case b.kind
        when 18 then 4
        when 19 then 2
        when 20 then 2
        when 17 then 2
        else 0 end) from b), 0)::integer
$$;
revoke all on function private.army_limit(jsonb) from public, anon, authenticated;
grant execute on function private.army_limit(jsonb) to service_role;
