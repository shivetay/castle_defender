-- #1025: wolniejsze epoki, część liczbowa (ADR 0145, punkty 4–6). Limit budynków produkcji i miejsca za złoto
-- (punkty 1–3) są w osobnej migracji PR-a 1 (`feat/balans-tempo-epok`); ta niczego z nich nie zmienia.
--
-- Decyzje właścicielki (#1025, 11.12.2026), wszystkie TYMCZASOWE:
-- - przebudowa Dworu trwa o 2 h dłużej na każdym przejściu: 10 h (I → II), 26 h (II → III), 50 h (III → IV)
--   i 86 h (IV → V), koszt bez zmian (`private.build_time_ms`, BuildConfig.MANOR_TIME_S):
--   MANOR_TIME_S = [0, 0, 0, 0, 0, 0, 0, 0, 0, 36000, 0, 0, 0, 0, 93600, 0, 0, 0, 0, 180000, 0, 0, 0, 0, 309600]
--   Czasy innych budynków bez zmian: BASE_TIME_S = [5, 10, 30, 60, 45, 0, 40, 50, 60, 50, 40, 60, 50, 60, 45, 30, 40, 60, 60, 75, 70, 90, 70, 0, 60, 45, 5, 60, 40, 30, 50, 50, 50, 0, 45, 50, 55, 60, 55, 10, 20, 60, 40, 65, 65, 0, 60, 60, 10, 40, 0, 65, 60], FORT_KINDS = [0, 1, 26, 2, 39, 40, 48];
-- - produkcja Chaty drwala (4), Rybaka (16), Pola i spichlerza (28) i Kamieniołomu (30) −10% na każdym poziomie,
--   zaokrąglona do całych jednostek; gród dalej 20/h (`private.production_max`, `private.food_production`,
--   EconomyConfig.BUILDING_PRODUCTION):
--   PRODUCTION = {"4": [0, [54, 81, 108, 144, 180, 216, 252, 297, 342, 396, 450, 513, 576, 648, 720, 801, 882, 972, 1062, 1161, 1260, 1368, 1476, 1593, 1710]], "16": [2, [36, 54, 72, 99, 126, 153, 180, 207, 243, 279, 315, 360, 405, 459, 513, 567, 630, 693, 765, 837, 909, 990, 1071, 1161, 1251]], "28": [2, [54, 81, 108, 144, 180, 216, 252, 297, 342, 396, 450, 513, 576, 648, 720, 801, 882, 972, 1062, 1161, 1260, 1368, 1476, 1593, 1710]], "30": [1, [36, 54, 72, 99, 126, 153, 180, 207, 243, 279, 315, 360, 405, 459, 513, 567, 630, 693, 765, 837, 909, 990, 1071, 1161, 1251]]}
--   limit utrzymania z żywności FOOD_BASE = 20 plus FISHER_FOOD = [36, 54, 72, 99, 126, 153, 180, 207, 243, 279, 315, 360, 405, 459, 513, 567, 630, 693, 765, 837, 909, 990, 1071, 1161, 1251]
--   i FARM_FOOD = [54, 81, 108, 144, 180, 216, 252, 297, 342, 396, 450, 513, 576, 648, 720, 801, 882, 972, 1062, 1161, 1260, 1368, 1476, 1593, 1710];
--   premie technologii bez zmian: PRODUCTION_BONUS = {"G1": [0, 20], "G12": [1, 25], "G2": [2, 15]}, HUNTER_FOOD = 2 na cykl;
-- - utrzymanie jednostek ×2 w żywności (`private.unit_upkeep`, UnitTypes.UPKEEP, indeks = UnitTypes.Unit):
--   UPKEEP = [2, 2, 2, 2, 2, 2, 4, 2, 2, 2, 4, 10, 2, 2, 4, 4, 2, 2, 6, 2, 2, 2, 8, 6, 10, 12, 16, 20, 2, 2, 6, 2, 2, 8, 12, 16, 8, 4, 4, 2, 2, 2, 2]
--   Limit utrzymania (najwyżej tyle, ile produkcji żywności) i głód działają jak dotąd.
--
-- Antycheat: serwer dalej liczy sam czasy budowy (`build_too_fast`), produkcję i zużycie (`economy_too_fast`) oraz limit
-- utrzymania przy ataku, teraz z nowymi liczbami. Klient nie może ich podać. Nowych danych o graczu nie ma.
--
-- Zgodność: starszy klient liczy szybszą produkcję, krótszą przebudowę Dworu i mniejsze utrzymanie, więc po tej migracji
-- jego zapisy mogą być odrzucane (`economy_too_fast`, `build_too_fast`), a armia ponad nowy limit utrzymania nie wyruszy.
-- Migrację wgrywa się na produkcję RAZEM z wydaniem klienta z #1025 i podbiciem `min_code`, tylko za zgodą
-- właścicielki (na projekt testowy wgrywa ją CI po merge'u, ADR 0124).
--
-- Funkcje niżej to najnowsze wersje z `20270116100000_bastion.sql` (`private.build_time_ms`),
-- `20270107100000_age_five_balance.sql` (`private.food_production`, `private.production_max`) i
-- `20270115100000_sharpshooter.sql` (`private.unit_upkeep`), zmienione tylko w tabelach liczb. `create or replace`
-- zostawia uprawnienia; mimo to powtarzamy je jawnie (revoke dla wszystkich, grant dla service_role tam, gdzie był).
-- Liczby pilnują testy gry (`tests/test_slower_ages.gd` i testy zgodności z serwerem) po znacznikach w komentarzu,
-- a pgTAP `supabase/tests/database/slower_ages_test.sql`.

-- Czas poziomu (BuildConfig.time_ms): Dwór +2 h na każdym przejściu epoki.
create or replace function private.build_time_ms(p_kind bigint, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case
    when p_level < 1 or p_level > 25 then 0::bigint
    when p_kind = 5 then (array[0, 0, 0, 0, 0, 0, 0, 0, 0, 36000, 0, 0, 0, 0, 93600, 0, 0, 0, 0, 180000, 0, 0, 0, 0, 309600])[p_level]::bigint * 1000
    else coalesce((array[5, 10, 30, 60, 45, 0, 40, 50, 60, 50, 40, 60, 50, 60, 45, 30, 40, 60, 60, 75, 70, 90, 70, 0, 60, 45, 5, 60, 40, 30, 50, 50, 50, 0, 45, 50, 55, 60, 55, 10, 20, 60, 40, 65, 65, 0, 60, 60, 10, 40, 0, 65, 60])[p_kind + 1], 0)::bigint
      * case when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 20
          then 1795 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700])[p_level] - 3500) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 15
          then 720 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700])[p_level] - 1350) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 10
          then 255 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700])[p_level] - 420) * 50 / 100
        when p_kind in (0, 1, 26, 2, 39, 40, 48) and p_level > 5
          then 90 + ((array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700])[p_level] - 90) * 50 / 100
          else (array[1, 3, 10, 30, 90, 130, 180, 240, 320, 420, 550, 700, 880, 1100, 1350, 1650, 2000, 2400, 2900, 3500, 4200, 5050, 6050, 7250, 8700])[p_level] end * 1000
  end
$$;
revoke all on function private.build_time_ms(bigint, bigint) from public, anon, authenticated;

-- Produkcja żywności do limitu utrzymania (Recruitment.upkeep_limit): Rybak i Pole −10%.
create or replace function private.food_production(p_castle jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select ((20 + coalesce((select sum(case b.kind
          when 16 then (array[36, 54, 72, 99, 126, 153, 180, 207, 243, 279, 315, 360, 405, 459, 513, 567, 630, 693, 765, 837, 909, 990, 1071, 1161, 1251])[b.level]
          when 28 then (array[54, 81, 108, 144, 180, 216, 252, 297, 342, 396, 450, 513, 576, 648, 720, 801, 882, 972, 1062, 1161, 1260, 1368, 1476, 1593, 1710])[b.level]
          else 0 end)
        from private.castle_buildings(p_castle) b where b.kind in (16, 28) and b.level >= 1), 0))
      * (100 + case when private.tech_level(p_castle, 'G2') >= 1
          then 15 + 5 * (private.tech_level(p_castle, 'G2') - 1) else 0 end
        + case when private.castle_ruler_perk(p_castle) in (3, 4, 10) then 10 else 0 end
        + private.mill_food_percent((select max(b.level) from private.castle_buildings(p_castle) b where b.kind = 32)))
      / 100)::integer
$$;
revoke all on function private.food_production(jsonb) from public, anon, authenticated;
grant execute on function private.food_production(jsonb) to service_role;

-- Górna granica produkcji między zapisami (Economy.rates): budynki produkcji −10%.
create or replace function private.production_max(p_old jsonb, p_new jsonb)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  with b as (select * from private.buildings_max(p_old, p_new)),
  raw as (
    select r, (array[20, 20, 20, 0])[r + 1] + coalesce((select sum((p.v -> 1 ->> (b.level - 1))::bigint)
        from b join jsonb_each('{"4": [0, [54, 81, 108, 144, 180, 216, 252, 297, 342, 396, 450, 513, 576, 648, 720, 801, 882, 972, 1062, 1161, 1260, 1368, 1476, 1593, 1710]], "16": [2, [36, 54, 72, 99, 126, 153, 180, 207, 243, 279, 315, 360, 405, 459, 513, 567, 630, 693, 765, 837, 909, 990, 1071, 1161, 1251]], "28": [2, [54, 81, 108, 144, 180, 216, 252, 297, 342, 396, 450, 513, 576, 648, 720, 801, 882, 972, 1062, 1161, 1260, 1368, 1476, 1593, 1710]], "30": [1, [36, 54, 72, 99, 126, 153, 180, 207, 243, 279, 315, 360, 405, 459, 513, 567, 630, 693, 765, 837, 909, 990, 1071, 1161, 1251]]}'::jsonb) p(k, v)
          on p.k = b.kind::text and (p.v ->> 0)::integer = r), 0) as amount
    from generate_series(0, 3) r
  ), bonus as (
    select r, coalesce((select sum((t.v ->> 1)::integer
          + 5 * (greatest(private.tech_level(p_old, t.k), private.tech_level(p_new, t.k)) - 1))
        from jsonb_each('{"G1": [0, 20], "G12": [1, 25], "G2": [2, 15]}'::jsonb) t(k, v)
        where (t.v ->> 0)::integer = r
          and greatest(private.tech_level(p_old, t.k), private.tech_level(p_new, t.k)) >= 1), 0)
      + case when private.castle_ruler_perk(p_old) in (3, 4, 10) or private.castle_ruler_perk(p_new) in (3, 4, 10)
          then 10 else 0 end
      -- Starosta (#872): STAROSTA_PRODUCTION_BONUS = 15 do drewna i kamienia, z władcy w nowym zapisie (ruler_locked
      -- odrzuca zapis z władcą innym niż wybór na sezon)
      + case when r in (0, 1) and private.castle_ruler(p_new) = 'starosta' then 15 else 0 end
      + case when r = 2 then private.mill_food_percent((select max(b.level) from b where b.kind = 32)) else 0 end as percent
    from generate_series(0, 3) r
  )
  select array(
    select raw.amount * (100 + bonus.percent) / 100
      -- HUNTER_FOOD = 2 na cykl, 6 cykli na godzinę na poziomie 1 razy LEVEL_PERCENT
      + case when raw.r = 2 then coalesce((select sum(2 * (6 * (array[100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250, 1350, 1450, 1550, 1650, 1750, 1850, 1950, 2050, 2150, 2250])[b.level] / 100))
          from b where b.kind = 6), 0) else 0 end
    from raw join bonus on bonus.r = raw.r
    order by raw.r)::bigint[]
$$;
revoke all on function private.production_max(jsonb, jsonb) from public, anon, authenticated;

-- Utrzymanie jednej jednostki w żywności na godzinę (UnitTypes.UPKEEP), ×2.
create or replace function private.unit_upkeep(unit integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce((array[2, 2, 2, 2, 2, 2, 4, 2, 2, 2, 4, 10, 2, 2, 4, 4, 2, 2, 6, 2, 2, 2, 8, 6, 10, 12, 16, 20, 2, 2, 6, 2, 2, 8, 12, 16, 8, 4, 4, 2, 2, 2, 2])[unit + 1], 0)
$$;
revoke all on function private.unit_upkeep(integer) from public, anon, authenticated;
grant execute on function private.unit_upkeep(integer) to service_role;
