-- Zwiad, plan ataku i karta celu widzą cały zamek, także powyżej 400 budynków (docs/LEKCJE.md, L14).
--
-- `castle_rects`, `scout_intel` i `target_card` czytały tylko pierwsze 400 wpisów siatki, a największy zamek ma ich
-- ~520 (mury i fosy po jednej kratce). Nowszych budynków nie było w zarysie celu ani w raporcie zwiadu, a obszar
-- zwiadu i strony zabudowy liczyły się z niepełnego prostokąta.
--
-- Zmiany:
-- 1. Limit to 4096 wpisów, czyli liczba kratek mapy 64×64: budynki na siebie nie zachodzą, więc uczciwy zamek nie ma
--    ich więcej.
-- 2. Raport zwiadu ma limit rozmiaru taki jak zapis zamku (262144 B, było 65536 B). Przy starym limicie raport z ponad
--    ~800 budynków nie dałby się zapisać i zwiad kończyłby się błędem.
--
-- Bez zmian: uprawnienia (`create or replace` ich nie rusza), limity zwiadu, procent odsłonięcia i wynik bitwy
-- (bitwa liczy się z pełnej kopii zamku). Trwające i zakończone zwiady zachowują swój obszar.
-- Test: `supabase/tests/database/scout_large_castle_test.sql`.

alter table private.scout_missions drop constraint scout_missions_intel_check;
alter table private.scout_missions add constraint scout_missions_intel_check
  check (jsonb_typeof(intel) = 'object' and pg_column_size(intel) <= 262144);

-- Prostokąty zabudowy: zarys w planie ataku, obszar zwiadu i strony zabudowy.
create or replace function private.castle_rects(p_castle jsonb)
returns table(x integer, y integer, w integer, h integer, kind integer, level integer)
language sql
immutable
set search_path = ''
as $$
  select r.x, r.y, r.w, r.h, r.kind, r.level
  from (
    select private.json_int(e.v -> 3, 0, 63)::integer as x,
      private.json_int(e.v -> 4, 0, 63)::integer as y,
      private.json_int(e.v -> 5, 1, 64)::integer as w,
      private.json_int(e.v -> 6, 1, 64)::integer as h,
      private.json_int(e.v -> 1, 0, 255)::integer as kind,
      least(greatest(private.json_int(e.v -> 2, -1000, 1000), 0), 5)::integer as level,
      e.ord
    from jsonb_array_elements(
        case when jsonb_typeof(p_castle -> 'grid' -> 'buildings') = 'array'
          then p_castle -> 'grid' -> 'buildings' else '[]'::jsonb end) with ordinality as e(v, ord)
    -- CASE, bo SQL nie gwarantuje kolejności warunków w AND (długość skalara rzuca błąd)
    where e.ord <= 4096
      and case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 7 else false end
  ) r
  where r.x is not null and r.y is not null and r.w is not null and r.h is not null
    and r.kind is not null and r.level is not null
  order by r.ord
$$;

-- Dane ze zwiadu: budynki w odsłoniętym obszarze.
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
      select jsonb_agg(case when b.kind = 52 and b.facing is not null
          then jsonb_build_array(b.x, b.y, b.w, b.h, b.kind, b.level, b.facing)
          else jsonb_build_array(b.x, b.y, b.w, b.h, b.kind, b.level) end order by b.ord)
      from (
        select private.json_int(e.v -> 3, 0, 63)::integer as x,
          private.json_int(e.v -> 4, 0, 63)::integer as y,
          private.json_int(e.v -> 5, 1, 64)::integer as w,
          private.json_int(e.v -> 6, 1, 64)::integer as h,
          private.json_int(e.v -> 1, 0, 255)::integer as kind,
          least(greatest(private.json_int(e.v -> 2, -1000, 1000), 0), 5)::integer as level,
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
    -- zadania obrony [id oddziału, zadanie, x, y, trasa]; klasa z oddziału w zamku [id, rodzaj, liczba]
    'squads', coalesce((
      select jsonb_agg(jsonb_build_array(private.unit_class(s.unit), o.x, o.y) order by o.ord)
      from (
        select private.json_int(e.v -> 0, 1, 2147483647) as id,
          private.json_int(e.v -> 2, 0, 63) as x, private.json_int(e.v -> 3, 0, 63) as y, e.ord
        from jsonb_array_elements(case when jsonb_typeof(p_defense -> 'orders') = 'array'
            then p_defense -> 'orders' else '[]'::jsonb end) with ordinality as e(v, ord)
        where e.ord <= 64
          and case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 4 else false end
      ) o
      join lateral (
        select private.json_int(q.v -> 1, 0, 15)::integer as unit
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
          and jsonb_typeof(e.v -> 4) = 'array' and jsonb_array_length(e.v -> 4) > 0
          and private.json_int(e.v -> 2, 0, 63) is not null and private.json_int(e.v -> 3, 0, 63) is not null
      ) p
      where exists (
        select 1 from jsonb_array_elements(p.points) as c(v)
        where private.in_rect(p_region, (c.v ->> 0)::bigint, (c.v ->> 1)::bigint))), '[]'::jsonb),
    'traps', coalesce((
      select jsonb_agg(jsonb_build_array(t.kind, t.x, t.y) order by t.ord)
      from (
        select private.json_int(e.v -> 0, 0, 31) as kind,
          private.json_int(e.v -> 1, 0, 63) as x, private.json_int(e.v -> 2, 0, 63) as y, e.ord
        from jsonb_array_elements(case when jsonb_typeof(p_defense -> 'traps') = 'array'
            then p_defense -> 'traps' else '[]'::jsonb end) with ordinality as e(v, ord)
        where e.ord <= 64
          and case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 3 else false end
      ) t
      where t.kind is not null and private.in_rect(p_region, t.x, t.y)), '[]'::jsonb)
  ) end
$$;

-- Karta celu: zarys budynków.
create or replace function private.target_card(p_id uuid)
returns table(player_id uuid, nickname text, castle_name text, ruler text, age smallint, rating integer, map_seed bigint, footprint jsonb, loot integer[], strength integer, showcase jsonb)
language sql
stable
set search_path = ''
as $$
  select
    p.id,
    p.nickname,
    left(c.data -> 'profile' ->> 'castle_name', 16),
    left(coalesce(c.data -> 'profile' ->> 'ruler', ''), 20),
    p.age,
    -- karta celu pokazuje ranking obrony (#27): atakujący mierzy się z obroną celu
    p.defense_rating,
    c.map_seed,
    -- zarys budynków: wpis zapisu [id, rodzaj, poziom, x, y, szer., wys.] → [x, y, szer., wys.]
    coalesce((
      select jsonb_agg(jsonb_build_array(e.v -> 3, e.v -> 4, e.v -> 5, e.v -> 6) order by e.ord)
      from jsonb_array_elements(
        case when jsonb_typeof(c.data -> 'grid' -> 'buildings') = 'array'
          then c.data -> 'grid' -> 'buildings' else '[]'::jsonb end
      ) with ordinality as e(v, ord)
      -- CASE, bo SQL nie gwarantuje kolejności warunków w AND (długość skalara rzuca błąd)
      where e.ord <= 4096
        and case when jsonb_typeof(e.v) = 'array' then jsonb_array_length(e.v) >= 7 else false end
    ), '[]'::jsonb),
    -- szacowany łup: LOOT_ESTIMATE_PERCENT = 5 procent zapasów (połowa chroniona × 20 procent łupu
    -- × co najmniej 50 procent zniszczeń po wygranej, jak BattleResult), w dół do pełnych dziesiątek,
    -- żeby karta nie zdradzała dokładnego stanu magazynu
    array(
      select (greatest(0, least(coalesce(
        case when jsonb_typeof(c.data -> 'economy' -> 'amounts' -> i) = 'number'
          then floor((c.data -> 'economy' -> 'amounts' ->> i)::numeric) end, 0), 10000000))::integer
        * 5 / 100 / 10 * 10)
      from generate_series(0, 3) as i
      order by i
    ),
    -- #293: siła obrony z kopii zamku i obrony na serwerze, tylko jako dolna granica przedziału
    private.strength_range_low(private.defense_strength(c.data,
      (select d.data from public.defense_layouts d where d.player_id = p.id))),
    -- #641: nagrody za ligę (herb, odznaka, tytuł, proporzec na Dworze)
    private.player_showcase(p.id)
  from public.players p
  join public.castles c on c.player_id = p.id
  where p.id = p_id
    and char_length(coalesce(c.data -> 'profile' ->> 'castle_name', '')) > 0
$$;
