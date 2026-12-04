-- #665: odcinki Fosy suchej (26) i Fosy wodnej (39) z 2–3 kratek, jak odcinki wału i palisady (#371). Klient zleca
-- odcinek fosy jednym zleceniem z `extra_ids`, więc serwer musi liczyć jego dodatkowe kratki i dopłatę w złocie
-- SEGMENT_GOLD = [0, 2, 5] tak samo jak u murów. Bez tej zmiany dopłata z odcinka fosy wyglądałaby na ubytek złota
-- bez powodu, a czas zlecenia w toku (`private.queue_head_ms`) byłby czasem jednej kratki.
--
-- Zmienia się tylko `private.segment_orders`: rodzaje odcinków to teraz 0, 1, 26 i 39 (BuildingTypes.has_segments).
-- Reszta (kratki tego samego rodzaju co główna, najwyżej 2 dodatkowe, złoto tylko przy postawieniu) jak w
-- `*_build_from_age_level.sql`, z którego jest ta wersja funkcji. Mieszany odcinek (fosa sucha z wodną albo fosa z
-- wałem) się nie liczy, bo dodatkowa kratka musi mieć rodzaj głównej.
--
-- Zgodność: starszy klient nie wysyła `extra_ids` przy fosie, więc jego zapisy liczą się jak dotąd. Migrację wgrywa
-- się przed wydaniem klienta z #665. Nowych danych o graczu nie ma, format zlecenia się nie zmienia. `create or
-- replace` zostawia uprawnienia; mimo to powtarzamy je jawnie (revoke dla wszystkich, bez grantu, jak w oryginale).
-- Liczby pilnują `tests/test_moat_segments.gd` i pgTAP `supabase/tests/database/moat_segments_test.sql`.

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
    -- SEGMENT_GOLD = [0, 2, 5], tylko przy postawieniu (plac budowy, także od wyższej epoki, #664)
    case when s.built <= 0 then (array[0, 2, 5])[cardinality(s.extra_ids) + 1] else 0 end::bigint
  from s
$$;
revoke all on function private.segment_orders(jsonb) from public, anon, authenticated;
