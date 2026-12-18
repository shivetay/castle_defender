-- Raport zwiadu gubił oddziały nowszych jednostek (docs/LEKCJE.md, L24). `private.scout_intel` czytał rodzaj jednostki
-- w zakresie 0..15 z czasu, gdy jednostek było 16, a wpis spoza zakresu odrzucał. Halabardnik, Kusznik, Muszkieter
-- i każda inna jednostka od numeru 16 znikały więc z załogi w raporcie, także te z fałszywym śladem (#448).
--
-- Zmienia się tylko zakres rodzaju (0..255, jak rodzaj budynku); reszta funkcji jest taka sama jak
-- w 20270308100000_false_positions.sql. Raporty zapisane przed tą migracją zostają bez zmian.
create or replace function private.scout_intel(p_castle jsonb, p_defense jsonb, p_region integer[])
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select case when p_region is null then '{}'::jsonb else jsonb_build_object(
    'region', to_jsonb(p_region),
    -- Bastion (#959, ADR 0139) z grotem 0..7 z ósmego pola wpisu jako siódme pole; reszta bez zmian (castle_rects)
    'buildings', coalesce((
      select jsonb_agg(case
          when b.kind = 52 and b.facing is not null
            then jsonb_build_array(b.x, b.y, b.w, b.h, b.kind, b.level, b.facing)
          -- Fałszywe stanowisko (56, #448) idzie do raportu jako baszta (3), gotowe na poziomie `private.disguise_level`
          when b.kind = 56 then jsonb_build_array(b.x, b.y, b.w, b.h, 3,
            case when b.level >= 1 then private.disguise_level(p_castle) else b.level end)
          else jsonb_build_array(b.x, b.y, b.w, b.h, b.kind, b.level) end order by b.ord)
      from (
        select private.json_int(e.v -> 3, 0, 63)::integer as x,
          private.json_int(e.v -> 4, 0, 63)::integer as y,
          private.json_int(e.v -> 5, 1, 64)::integer as w,
          private.json_int(e.v -> 6, 1, 64)::integer as h,
          private.json_int(e.v -> 1, 0, 255)::integer as kind,
          least(greatest(private.json_int(e.v -> 2, -1000, 1000), 0), 25)::integer as level,
          -- zagnieżdżony case: długość tylko dla tablicy (kolejność warunków w AND nie jest pewna)
          case when jsonb_typeof(e.v) = 'array' then
            case when jsonb_array_length(e.v) = 8 then private.json_int(e.v -> 7, 0, 7)::integer end end as facing,
          e.ord
        from jsonb_array_elements(
            case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
              then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end) with ordinality as e(v, ord)
        -- CASE, bo SQL nie gwarantuje kolejności warunków w AND (długość skalara rzuca błąd)
        where e.ord <= 4096
          and case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 7 else false end
      ) b
      where b.x is not null and b.y is not null and b.w is not null and b.h is not null
        and b.kind is not null and b.level is not null
        and b.x < p_region[1] + p_region[3] and b.x + b.w > p_region[1]
        and b.y < p_region[2] + p_region[4] and b.y + b.h > p_region[2]), '[]'::jsonb),
    -- zadania obrony [id oddziału, zadanie, x, y, trasa]; klasa z oddziału w zamku [id, rodzaj, liczba].
    -- Oddział z fałszywym śladem (`trace` = [id, x, y], #448) stoi w raporcie tylko na kratce śladu, w kolejności id
    -- jak zadania w zapisie (DefensePlan.to_dict)
    'squads', coalesce((
      select jsonb_agg(jsonb_build_array(private.unit_class(s.unit), o.x, o.y) order by o.ord)
      from (
        select private.json_int(e.v -> 0, 1, 2147483647) as id,
          private.json_int(e.v -> 2, 0, 63) as x, private.json_int(e.v -> 3, 0, 63) as y, e.ord
        from jsonb_array_elements(case when jsonb_typeof(p_defense -> 'orders') = 'array'
            then p_defense -> 'orders' else '[]'::jsonb end) with ordinality as e(v, ord)
        where e.ord <= 64
          and case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 4 else false end
          and private.json_int(e.v -> 0, 1, 2147483647) is distinct from private.trace_squad(p_defense)
        union all
        select private.trace_squad(p_defense), private.json_int(p_defense -> 'trace' -> 1, 0, 63),
          private.json_int(p_defense -> 'trace' -> 2, 0, 63),
          0.5 + (select count(*) from jsonb_array_elements(case when jsonb_typeof(p_defense -> 'orders') = 'array'
              then p_defense -> 'orders' else '[]'::jsonb end) as f(v)
            where private.json_int(f.v -> 0, 1, 2147483647) < private.trace_squad(p_defense))
        where private.trace_squad(p_defense) is not null
      ) o
      join lateral (
        -- każdy rodzaj jednostki, jak `kind` budynków; klasę nieznanego daje `private.unit_class` (-1)
        select private.json_int(q.v -> 1, 0, 255)::integer as unit
        from jsonb_array_elements(case when jsonb_typeof(p_castle -> 'recruitment' -> 'squads') = 'array'
            then p_castle -> 'recruitment' -> 'squads' else '[]'::jsonb end) as q(v)
        where case when jsonb_typeof(q.v) = 'array' then jsonb_array_length(q.v) >= 3 else false end
          and private.json_int(q.v -> 0, 1, 2147483647) = o.id
          and coalesce(private.json_int(q.v -> 2, 1, 10), 0) > 0
        limit 1
      ) s on s.unit is not null
      where private.in_rect(p_region, o.x, o.y)), '[]'::jsonb),
    -- patrol (zadanie 1) z trasą (DefensePlan.MAX_ROUTE = 2 punkty): miejsce startu i trasa, gdy choć jeden punkt jest w obszarze
    'patrols', coalesce((
      select jsonb_agg(p.points order by p.ord)
      from (
        select e.ord,
          jsonb_build_array(jsonb_build_array(e.v -> 2, e.v -> 3)) || coalesce((
            select jsonb_agg(jsonb_build_array(w.v -> 0, w.v -> 1) order by w.ord)
            from jsonb_array_elements(e.v -> 4) with ordinality as w(v, ord)
            where w.ord <= 2
              and case when jsonb_typeof(w.v) = 'array' then jsonb_array_length(w.v) >= 2 else false end
              and private.json_int(w.v -> 0, 0, 63) is not null and private.json_int(w.v -> 1, 0, 63) is not null
          ), '[]'::jsonb) as points
        from jsonb_array_elements(case when jsonb_typeof(p_defense -> 'orders') = 'array'
            then p_defense -> 'orders' else '[]'::jsonb end) with ordinality as e(v, ord)
        where e.ord <= 64
          and case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 5 else false end
          and private.json_int(e.v -> 1, 0, 10) = 1
          -- trasa oddziału z fałszywym śladem zdradziłaby jego prawdziwe miejsce (#448)
          and private.json_int(e.v -> 0, 1, 2147483647) is distinct from private.trace_squad(p_defense)
          and jsonb_typeof(e.v -> 4) = 'array' and jsonb_array_length(e.v -> 4) > 0
          and private.json_int(e.v -> 2, 0, 63) is not null and private.json_int(e.v -> 3, 0, 63) is not null
      ) p
      where exists (
        select 1 from jsonb_array_elements(p.points) as c(v)
        where private.in_rect(p_region, (c.v ->> 0)::bigint, (c.v ->> 1)::bigint))), '[]'::jsonb),
    -- prawdziwe i fałszywe pułapki (`decoy_traps`, #448) razem, po kratkach, żeby kolejność ich nie rozróżniała
    'traps', coalesce((
      select jsonb_agg(jsonb_build_array(t.kind, t.x, t.y) order by t.y, t.x)
      from (
        select private.json_int(e.v -> 0, 0, 31) as kind,
          private.json_int(e.v -> 1, 0, 63) as x, private.json_int(e.v -> 2, 0, 63) as y
        from (
          select a.v, a.ord from jsonb_array_elements(case when jsonb_typeof(p_defense -> 'traps') = 'array'
              then p_defense -> 'traps' else '[]'::jsonb end) with ordinality as a(v, ord)
          union all
          select a.v, a.ord from jsonb_array_elements(case when jsonb_typeof(p_defense -> 'decoy_traps') = 'array'
              then p_defense -> 'decoy_traps' else '[]'::jsonb end) with ordinality as a(v, ord)
        ) as e
        where e.ord <= 64
          and case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 3 else false end
      ) t
      where t.kind is not null and private.in_rect(p_region, t.x, t.y)), '[]'::jsonb)
  ) end
$$;
revoke all on function private.scout_intel(jsonb, jsonb, integer[]) from public, anon, authenticated;
