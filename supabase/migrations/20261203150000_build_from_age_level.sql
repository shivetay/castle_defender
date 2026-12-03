-- #664: nowy budynek od wybranej epoki zamku (ADR 0064). Gracz w epoce II, III albo IV może postawić nowy budynek
-- od razu na pierwszym poziomie dowolnej dostępnej epoki (BuildConfig.age_start_level: 1, 6, 11 albo 16), na przykład
-- Palisadę od razu jako Mur kurtynowy na poziomie 11. Płaci jednym zleceniem sumę kosztów i czasów poziomów od startu
-- rodzaju do poziomu zlecenia (BuildConfig.new_cost, BuildConfig.new_time_ms): Palisada na 11 to 2530 Dr i 630 Ży.
--
-- Postawiony budynek serwer liczył już dotąd jako wszystkie poziomy od startu rodzaju do jego poziomu
-- (`private.build_paid`, `private.build_need_ms`), czyli sumę. Luka była w zleceniu z kolejki: zlecenie budynku, który
-- w siatce stoi na poziomie 0 (plac budowy), liczyło tylko swój poziom (`q.level`, np. 11), a po ukończeniu budynek
-- liczy poziomy 1..11. Przy ukończeniu serwer uznałby, że wydano więcej, niż ubyło zapasów (`economy_too_fast`),
-- a limit czasu zlecenia w toku (`private.queue_head_ms`) był krótszy niż jego prawdziwy czas. Teraz:
-- - `private.build_paid`: zlecenie budynku z poziomem 0 w siatce (także kratki odcinka wału i palisady) to wszystkie
--   poziomy od startu rodzaju do poziomu zlecenia; START_LEVEL rodzaju jak w `build_need_ms`: 6 dla Młyna (32),
--   11 dla Węglarza, Kopalni rudy, Kuźni, Płatnerza, Warsztatu kuszniczego, Fosy wodnej i Baszty okrągłej
--   (34, 35, 36, 37, 38, 39, 41), inaczej 1. Zlecenie poniżej startu rodzaju liczy jak dotąd swój poziom;
-- - `private.queue_head_ms`: zlecenie nowego budynku w toku trwa sumę czasów tych poziomów (×kratki odcinka);
-- - `private.segment_orders`: dopłata w złocie SEGMENT_GOLD = [0, 2, 5] przy postawieniu odcinka, czyli gdy główna
--   kratka stoi w siatce na poziomie 0, a nie tylko przy zleceniu na poziom 1.
-- Ulepszenia (budynek na poziomie 1+) liczą się bez zmian: jeden poziom. Klient nie dostanie budynku taniej niż suma:
-- serwer liczy ten sam zakres poziomów w kolejce, po ukończeniu i przy zapisie samej siatki.
--
-- Zgodność: zlecenia starszego klienta (nowy budynek na poziomie startowym rodzaju) dają ten sam zakres co dotąd,
-- więc jego zapisy przechodzą jak przed migracją. Migrację wgrywa się przed wydaniem klienta z #664 albo razem z nim.
-- Nowych danych o graczu nie ma. Format zlecenia się nie zmienia.
--
-- Każda funkcja to najnowsza wersja z `*_age_four_balance.sql` z nowym zakresem poziomów. `create or replace`
-- zostawia uprawnienia; mimo to powtarzamy je jawnie (revoke dla wszystkich, bez grantu, jak w oryginałach).
-- Liczby pilnują `tests/test_build_age_choice.gd` i pgTAP `supabase/tests/database/build_from_age_level_test.sql`.

create or replace function private.queue_head_ms(p_castle jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce((
    select case
        -- nowy budynek (plac budowy): suma czasów od startu rodzaju do poziomu zlecenia (#664)
        when b.level <= 0 then (select sum(private.build_time_ms(b.kind, l))
          from generate_series(least(case when b.kind = 32 then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41) then 11 else 1 end,
            v.level), v.level) as l)
        else private.build_time_ms(b.kind, v.level) end
      * (1 + coalesce((select cardinality(s.extra_ids) from private.segment_orders(p_castle) s where s.pos = 0), 0))
    from (select p_castle -> 'queue' -> 'orders' -> 0 as o) q
    cross join lateral (select private.json_int(q.o -> 'level', 1, 20) as level) v
    join private.castle_levels(p_castle) b on b.id = private.json_int(q.o -> 'building_id', 1, 2147483647)
    where jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'), 0)
$$;
revoke all on function private.queue_head_ms(jsonb) from public, anon, authenticated;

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
    where q.level is not null and b.kind in (0, 1)
  )
  select s.pos, s.id, s.kind, s.level, s.extra_ids,
    -- SEGMENT_GOLD = [0, 2, 5], tylko przy postawieniu (plac budowy, także od wyższej epoki, #664)
    case when s.built <= 0 then (array[0, 2, 5])[cardinality(s.extra_ids) + 1] else 0 end::bigint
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
  cross join lateral generate_series(case when b.kind = 32 then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41) then 11 else 1 end, least(greatest(b.level, 0), 20)) as l
  -- donżon rośnie z epoką za darmo (ADR 0027): jego poziomy nie wchodzą do bilansu kosztu budowy
  where b.kind <> 21
  union
  -- zlecenie nowego budynku (plac budowy, poziom 0) płaci wszystkie poziomy od startu rodzaju do swojego (#664),
  -- ulepszenie tylko swój poziom
  select b.id, b.kind, l::bigint, true
  from (
    select private.json_int(o -> 'building_id', 1, 2147483647) as id, private.json_int(o -> 'level', 1, 20) as level
    from jsonb_array_elements(case when jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'
        then p_castle -> 'queue' -> 'orders' else '[]'::jsonb end) o
    where jsonb_typeof(o) = 'object'
  ) q
  join private.castle_levels(p_castle) b on b.id = q.id
  cross join lateral generate_series(case when b.level <= 0
      then least(case when b.kind = 32 then 6 when b.kind in (34, 35, 36, 37, 38, 39, 41) then 11 else 1 end, q.level)
      else q.level end, q.level) as l
  where q.level is not null
  union
  -- kratki odcinka wału i palisady (start rodzaju 1): na placu budowy poziomy 1..poziom zlecenia
  select x.id, s.kind, l::bigint, true
  from private.segment_orders(p_castle) s
  cross join lateral unnest(s.extra_ids) as x(id)
  join private.castle_levels(p_castle) xb on xb.id = x.id
  cross join lateral generate_series(case when xb.level <= 0 then 1 else s.level end, s.level) as l
$$;
revoke all on function private.build_paid(jsonb) from public, anon, authenticated;
