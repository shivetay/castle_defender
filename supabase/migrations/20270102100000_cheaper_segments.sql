-- #936: tańsze odcinki wału, palisady i obu fos. Dopłata w złocie za postawienie odcinka 1, 2, 3 kratek spada
-- z [0, 2, 5] do
--   SEGMENT_GOLD = [0, 1, 3]
-- tak samo jak `BuildConfig.SEGMENT_GOLD` w kliencie. Bez tej zmiany serwer oczekiwałby od nowego klienta wydatku
-- 2 i 5 zł i odrzucał postawienie odcinka (economy_too_fast), bo klient pobiera 1 i 3 zł.
--
-- Zmienia się tylko liczba w `private.segment_orders`; reszta funkcji jak w `*_moat_segments.sql` (rodzaje 0, 1,
-- 26 i 39, najwyżej 2 dodatkowe kratki tego samego rodzaju, złoto tylko przy postawieniu).
--
-- Zgodność: migrację wgrywa się przed wydaniem klienta z #936. Starszy klient po migracji pobiera za odcinek
-- więcej złota (to przechodzi), ale przy anulowaniu odcinka zwraca 2 albo 5 zł zamiast 1 albo 3 zł, więc taki
-- zapis może zostać odrzucony do czasu aktualizacji. Nowych danych o graczu nie ma, format zlecenia się nie
-- zmienia. `create or replace` zostawia uprawnienia; powtarzamy je jawnie (revoke dla wszystkich, bez grantu).
-- Liczby pilnują `tests/test_wall_segments.gd`, `tests/test_moat_segments.gd` i pgTAP.

create or replace function private.segment_orders(p_castle jsonb)
returns table (pos bigint, id bigint, kind bigint, level bigint, extra_ids bigint[], gold bigint)
language sql
immutable
set search_path = ''
as $$
  with q as (
    select o.ord - 1 as pos, o.e, private.json_int(o.e -> 'building_id', 1, 2147483647) as id,
      private.json_int(o.e -> 'level', 1, 20) as level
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
    where q.level is not null and b.kind in (0, 1, 26, 39)
  )
  select s.pos, s.id, s.kind, s.level, s.extra_ids,
    -- SEGMENT_GOLD = [0, 1, 3], tylko przy postawieniu (plac budowy, także od wyższej epoki, #664)
    case when s.built <= 0 then (array[0, 1, 3])[cardinality(s.extra_ids) + 1] else 0 end::bigint
  from s
$$;
revoke all on function private.segment_orders(jsonb) from public, anon, authenticated;
