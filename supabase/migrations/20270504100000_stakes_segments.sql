-- Odcinki Zasieków (ADR 0193): Zasieki (STAKES = 48) stawia się odcinkami 1, 2 albo 3 kratek jednym zleceniem, jak wał,
-- palisadę, fosy i Stok. Bez tej zmiany serwer nie znałby dodatkowych kratek (`extra_ids`) ani dopłaty w złocie, więc
-- uczciwy zapis z odcinkiem mógłby zostać odrzucony.
--
-- `private.segment_orders` to wersja z `*_age_six_defense.sql` z rodzajem 48 na liście. `private.build_paid` to wersja
-- z `*_saltpetre_works.sql`: dodatkowa kratka nowego odcinka Zasieków płaci od poziomu 6, startu rodzaju (docs/LEKCJE.md, L22).
-- Ceny, czasy i dopłata SEGMENT_GOLD = [0, 1, 3] się nie zmieniają.
--
-- Zgodność: migrację wgrywa się przed wydaniem klienta z odcinkami Zasieków. Starszy klient stawia je pojedynczo, bez
-- `extra_ids`, i liczy się jak dotąd. Nowych danych o graczu nie ma, format zlecenia się nie zmienia. Liczby pilnują
-- `tests/test_stakes.gd`, `tests/test_moat_segments.gd` i `supabase/tests/database/stakes_segments_test.sql`.

create or replace function private.segment_orders(p_castle jsonb)
returns table (pos bigint, id bigint, kind bigint, level bigint, extra_ids bigint[], gold bigint)
language sql
immutable
set search_path = ''
as $$
  with q as (
    select o.ord - 1 as pos, o.e, private.json_int(o.e -> 'building_id', 1, 2147483647) as id,
      private.json_int(o.e -> 'level', 1, 30) as level
    from jsonb_array_elements(case when jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'
        then p_castle -> 'queue' -> 'orders' else '[]'::jsonb end) with ordinality as o(e, ord)
    where jsonb_typeof(o.e) = 'object'
  ),
  s as (
    select q.pos, b.id, b.kind, q.level, b.level as built,
      coalesce((
        select array_agg(x.id order by x.first)
        from (
          select xb.id, min(x.ord) as first
          from jsonb_array_elements(case when jsonb_typeof(q.e -> 'extra_ids') = 'array'
              then q.e -> 'extra_ids' else '[]'::jsonb end) with ordinality as x(v, ord)
          join private.castle_levels(p_castle) xb on xb.id = private.json_int(x.v, 1, 2147483647)
          where xb.kind = b.kind and xb.id <> b.id
          group by xb.id
          order by min(x.ord)
          limit 2
        ) x), '{}'::bigint[]) as extra_ids
    from q
    join private.castle_levels(p_castle) b on b.id = q.id
    where q.level is not null and b.kind in (0, 1, 26, 39, 48, 58)
  )
  select s.pos, s.id, s.kind, s.level, s.extra_ids,
    -- SEGMENT_GOLD = [0, 1, 3], tylko przy postawieniu (plac budowy, także od wyższej epoki, #664)
    case when s.built <= 0 then (array[0, 1, 3])[cardinality(s.extra_ids) + 1] else 0 end::bigint
  from s
$$;
revoke all on function private.segment_orders(jsonb) from public, anon, authenticated;

create or replace function private.build_paid(p_castle jsonb)
returns table (id bigint, kind bigint, level bigint, queued boolean)
language sql
immutable
set search_path = ''
as $$
  select b.id, b.kind, l::bigint, false
  from private.castle_levels(p_castle) b
  cross join lateral generate_series(case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41, 56, 57) then 11 when b.kind in (43, 44, 62) then 16 when b.kind in (51, 52) then 21 when b.kind in (58, 59, 60, 61) then 26 when b.kind = 54 then 4 when b.kind = 55 then 10 else 1 end, least(greatest(b.level, 0), 30)) as l
  -- donżon rośnie z epoką za darmo (ADR 0027): jego poziomy nie wchodzą do bilansu kosztu budowy
  where b.kind <> 21
  union
  -- zlecenie nowego budynku (plac budowy, poziom 0) płaci wszystkie poziomy od startu rodzaju do swojego (#664),
  -- ulepszenie tylko swój poziom
  select b.id, b.kind, l::bigint, true
  from (
    select private.json_int(o -> 'building_id', 1, 2147483647) as id, private.json_int(o -> 'level', 1, 30) as level
    from jsonb_array_elements(case when jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'
        then p_castle -> 'queue' -> 'orders' else '[]'::jsonb end) o
    where jsonb_typeof(o) = 'object'
  ) q
  join private.castle_levels(p_castle) b on b.id = q.id
  cross join lateral generate_series(case when b.level <= 0
      then least(case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41, 56, 57) then 11 when b.kind in (43, 44, 62) then 16 when b.kind in (51, 52) then 21 when b.kind in (58, 59, 60, 61) then 26 when b.kind = 54 then 4 when b.kind = 55 then 10 else 1 end, q.level)
      else q.level end, q.level) as l
  where q.level is not null
  union
  -- kratki odcinka umocnień: na placu budowy poziomy od startu rodzaju (wał, palisada i Fosa sucha 1, Fosa wodna 11,
  -- Zasieki 6, Stok 26) do poziomu zlecenia
  select x.id, s.kind, l::bigint, true
  from private.segment_orders(p_castle) s
  cross join lateral unnest(s.extra_ids) as x(id)
  join private.castle_levels(p_castle) xb on xb.id = x.id
  cross join lateral generate_series(case when xb.level <= 0
      then least(case s.kind when 39 then 11 when 48 then 6 when 58 then 26 else 1 end, s.level) else s.level end, s.level) as l
$$;
revoke all on function private.build_paid(jsonb) from public, anon, authenticated;
