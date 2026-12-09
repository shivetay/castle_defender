-- #950: nowy budynek postawiony od razu w późniejszej epoce (#664, ADR 0064) budował się sumę czasów wszystkich poziomów
-- od startu rodzaju do poziomu wejścia, czyli w epoce IV kilka dni (Wieża od IV.1: 127,6 h). Teraz buduje się tyle,
-- co sam poziom wejścia razy
--   NEW_BUILDING_TIME_PERCENT = 200
-- (decyzja właścicielki, wariant A: Wieża od IV.1 55 h), tak jak `BuildConfig.new_time_ms` w kliencie. Nowy budynek
-- na poziomie startowym rodzaju (1, a Młyn 6 itd.) buduje się jak dotąd. Koszt bez zmian (suma, `private.build_paid`).
--
-- - `private.new_building_ms(kind, level)` (nowa): najkrótszy czas, w jakim nowy budynek dojdzie do poziomu `level`:
--   wejście na poziomie startowym rodzaju albo na pierwszym poziomie późniejszej epoki (6, 11, 16), ×200% poza startem,
--   plus ulepszenia od wejścia do `level`. Serwer nie wie, od której epoki gracz postawił budynek, więc bierze
--   minimum; to dolna granica legalnej drogi, więc nie daje oszustowi nic ponad grę.
-- - `private.build_need_ms`: budynek nowy (brak w starym zapisie albo plac budowy z poziomem 0) liczy
--   `private.new_building_ms`; ulepszenie stojącego budynku jak dotąd. Reszta jak w `*_ropemaker.sql`.
-- - `private.queue_head_ms`: zlecenie nowego budynku w toku (plac budowy) to czas poziomu zlecenia, ×200% ponad
--   poziom startowy rodzaju. Reszta jak w `*_ropemaker.sql` (odcinki ×długość).
--
-- Zgodność: starszy klient po migracji czeka sumę poziomów, czyli dłużej, niż serwer wymaga (przechodzi). Nowy klient
-- bez migracji kończy budowę wcześniej, niż serwer pozwala, więc migrację wgrywa się przed wydaniem klienta z #950.
-- Zlecenia w toku zostają z czasem z chwili zlecenia (klient trzyma `duration_ms`). Nowych danych o graczu nie ma.
-- Liczby pilnuje `tests/test_build_age_choice.gd`, a pgTAP `supabase/tests/database/new_building_time_test.sql`.

create or replace function private.new_building_ms(p_kind bigint, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce(min(case when e.lvl = s.start then private.build_time_ms(p_kind, e.lvl)
        else private.build_time_ms(p_kind, e.lvl) * 200 / 100 end
      + coalesce((select sum(private.build_time_ms(p_kind, l)) from generate_series(e.lvl + 1, least(p_level, 20)) as l), 0)),
    0)::bigint
  from (select case when p_kind in (32, 48, 49) then 6 when p_kind in (34, 35, 36, 37, 38, 39, 41) then 11
      when p_kind in (43, 44) then 16 else 1 end as start) s
  cross join lateral (select s.start as lvl union select a from unnest(array[6, 11, 16]) a where a > s.start) e
  where e.lvl <= least(p_level, 20)
$$;

create or replace function private.build_need_ms(p_old jsonb, p_new jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce(sum(case
      -- nowy budynek albo plac budowy: wejście od wybranej epoki (#950)
      when coalesce(o.level, 0) <= 0 then private.new_building_ms(n.kind, n.level)
      else (select coalesce(sum(private.build_time_ms(n.kind, l)), 0)
        -- donżon rośnie z epoką za darmo i od razu (ADR 0027): jego poziomy nie mają czasu budowy
        from generate_series(greatest(o.level + 1,
          case when n.kind in (32, 48, 49) then 6 when n.kind in (34, 35, 36, 37, 38, 39, 41) then 11 when n.kind in (43, 44) then 16 else 1 end),
          least(n.level, 20)) as l) end), 0)::bigint
  from private.castle_levels(p_new) n
  left join private.castle_levels(p_old) o on o.id = n.id and o.kind = n.kind
  where n.kind <> 21
$$;

create or replace function private.queue_head_ms(p_castle jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce((
    select case
        -- nowy budynek (plac budowy): czas poziomu zlecenia, ×200% ponad poziom startowy rodzaju (#664, #950)
        when b.level <= 0 then private.build_time_ms(b.kind, v.level)
          * case when v.level > case when b.kind in (32, 48, 49) then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41) then 11
            when b.kind in (43, 44) then 16 else 1 end then 200 else 100 end / 100
        else private.build_time_ms(b.kind, v.level) end
      * (1 + coalesce((select cardinality(s.extra_ids) from private.segment_orders(p_castle) s where s.pos = 0), 0))
    from (select p_castle -> 'queue' -> 'orders' -> 0 as o) q
    cross join lateral (select private.json_int(q.o -> 'level', 1, 20) as level) v
    join private.castle_levels(p_castle) b on b.id = private.json_int(q.o -> 'building_id', 1, 2147483647)
    where jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'), 0)
$$;

revoke all on function private.new_building_ms(bigint, bigint) from public, anon, authenticated;
revoke all on function private.build_need_ms(jsonb, jsonb) from public, anon, authenticated;
revoke all on function private.queue_head_ms(jsonb) from public, anon, authenticated;
