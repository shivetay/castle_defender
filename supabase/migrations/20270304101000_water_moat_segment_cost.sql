-- Odcinek Fosy wodnej: serwer zakładał za duży wydatek (docs/LEKCJE.md, L22).
--
-- Fosa wodna (WATER_MOAT = 39) stoi od poziomu 11 (III.1) i gra liczy każdą kratkę nowego odcinka od tego poziomu. Serwer liczył
-- tak tylko pierwszą kratkę, a dodatkowe (`extra_ids`) od poziomu 1, czyli o 945 drewna, 1890 kamienia i 1417 żywności za
-- dużo na kratkę. Uczciwy zapis z odcinkiem 2 albo 3 kratek mógł dostać `economy_too_fast`.
--
-- `private.build_paid` to wersja z `*_exchange.sql` ze zmienionym ostatnim członem. Ceny się nie zmieniają. Zlecenia
-- w toku liczą się w obu zapisach tą samą funkcją, więc wgranie migracji nikomu niczego nie zabiera ani nie zwraca.
-- Grze nie trzeba nowego wydania. Nowych danych o graczu nie ma.

create or replace function private.build_paid(p_castle jsonb)
returns table (id bigint, kind bigint, level bigint, queued boolean)
language sql
immutable
set search_path = ''
as $$
  select b.id, b.kind, l::bigint, false
  from private.castle_levels(p_castle) b
  cross join lateral generate_series(case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41) then 11 when b.kind in (43, 44) then 16 when b.kind in (51, 52) then 21 when b.kind = 54 then 4 when b.kind = 55 then 10 else 1 end, least(greatest(b.level, 0), 25)) as l
  -- donżon rośnie z epoką za darmo (ADR 0027): jego poziomy nie wchodzą do bilansu kosztu budowy
  where b.kind <> 21
  union
  -- zlecenie nowego budynku (plac budowy, poziom 0) płaci wszystkie poziomy od startu rodzaju do swojego (#664),
  -- ulepszenie tylko swój poziom
  select b.id, b.kind, l::bigint, true
  from (
    select private.json_int(o -> 'building_id', 1, 2147483647) as id, private.json_int(o -> 'level', 1, 25) as level
    from jsonb_array_elements(case when jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'
        then p_castle -> 'queue' -> 'orders' else '[]'::jsonb end) o
    where jsonb_typeof(o) = 'object'
  ) q
  join private.castle_levels(p_castle) b on b.id = q.id
  cross join lateral generate_series(case when b.level <= 0
      then least(case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41) then 11 when b.kind in (43, 44) then 16 when b.kind in (51, 52) then 21 when b.kind = 54 then 4 when b.kind = 55 then 10 else 1 end, q.level)
      else q.level end, q.level) as l
  where q.level is not null
  union
  -- dodatkowe kratki odcinka: na placu budowy poziomy od startu rodzaju (wał, palisada i Fosa sucha 1, Fosa wodna 11)
  -- do poziomu zlecenia
  select x.id, s.kind, l::bigint, true
  from private.segment_orders(p_castle) s
  cross join lateral unnest(s.extra_ids) as x(id)
  join private.castle_levels(p_castle) xb on xb.id = x.id
  cross join lateral generate_series(case when xb.level <= 0
      then least(case s.kind when 39 then 11 else 1 end, s.level) else s.level end, s.level) as l
$$;
revoke all on function private.build_paid(jsonb) from public, anon, authenticated;
