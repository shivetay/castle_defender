-- #103: donżon rośnie z epoką (ADR 0026). Do tej pory donżon (KEEP = 21) stał zawsze na poziomie 1, a zapis
-- z wyższym był odrzucany (`building_over_manor`). Teraz (decyzje właścicielki, #103):
-- - donżon stoi na pierwszym poziomie epoki zamku: 1 (epoka I), 6 (II) albo 11 (III); na karcie gracz widzi
--   „poziom 1 / 2 / 3”. Gra podnosi go sama, gdy Dwór kończy przebudowę na nową epokę, i przy wczytaniu zapisu
--   (BuildGrid.keep_level_for_age, BuildGrid.sync_keep_level);
-- - `private.castle_buildings_problem`: donżon wyższy niż pierwszy poziom epoki zamku (`private.castle_age`)
--   to `building_over_manor`, a poziom spoza 1 / 6 / 11 to `bad_building`. Niższy donżon przechodzi, więc zapis
--   starszego klienta (donżon 1 także w epoce II) dalej jest przyjmowany;
-- - skok donżonu jest darmowy i od razu: `private.build_need_ms` (czas budowy) i `private.build_paid` (bilans
--   kosztu) pomijają donżon. Nie da się go ulepszyć z kolejki (gra nie zleca donżonu), więc nic poza epoką nie
--   podnosi jego poziomu.
-- Wytrzymałość donżonu w bitwie liczy gra z poziomu (BattleConfig.building_hp), tym samym kodem u atakującego
-- i na workerze. Nowych danych o graczu nie ma. Migrację wgrywa się PRZED wydaniem klienta z tym PR: nowy klient
-- zapisuje donżon 6 albo 11, a serwer bez migracji odrzuci taki zapis (`building_over_manor`).
--
-- Każda funkcja to najnowsza wersja z `20261128200000_age_three_balance.sql` ze zmianą opisaną wyżej.

-- Kod problemu z poziomami budynków w zapisie albo null (jak w `*_age_three_balance.sql`), z donżonem epoki.
create or replace function private.castle_buildings_problem(p_castle jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_manor_id bigint;
  v_manor bigint;
  -- najwyższy poziom donżonu: pierwszy poziom epoki zamku liczonej przez serwer (1 / 6 / 11)
  v_keep bigint := (array[1, 6, 11])[private.castle_age(p_castle) + 1];
begin
  if exists (select 1 from private.castle_levels(p_castle) b where b.level < 0 or b.level > 15) then
    return 'bad_building';
  end if;
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 32 and b.level between 1 and 5) then
    return 'bad_building';
  end if;
  -- donżon (KEEP = 21) stoi tylko na pierwszym poziomie epoki: 1, 6 albo 11 (ADR 0026)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 21 and b.level not in (1, 6, 11)) then
    return 'bad_building';
  end if;
  -- Targ: jeden, poziom 1 (bez placu budowy, bez poziomów)
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind = 33 and b.level <> 1)
      or (select count(*) from private.castle_levels(p_castle) b where b.kind = 33) > 1 then
    return 'bad_building';
  end if;
  select b.id, greatest(b.level, 1) into v_manor_id, v_manor
  from private.castle_levels(p_castle) b where b.kind = 5 order by b.id limit 1;
  v_manor := coalesce(v_manor, 1);
  if exists (select 1 from private.castle_levels(p_castle) b
      where b.id is distinct from v_manor_id
        and b.level > case when b.kind in (23, 33) then 1 when b.kind = 21 then v_keep else v_manor end) then
    return 'building_over_manor';
  end if;
  if v_manor >= 6 and not (jsonb_typeof(p_castle -> 'research' -> 'done') = 'array'
      and (p_castle -> 'research' -> 'done') @> '["O1", "G1", "A7"]'::jsonb) then
    return 'age_locked';
  end if;
  -- TRANSITION_TECHS II → III = ["G6"]
  if v_manor >= 11 and not (jsonb_typeof(p_castle -> 'research' -> 'done') = 'array'
      and (p_castle -> 'research' -> 'done') @> '["G6"]'::jsonb) then
    return 'age_locked';
  end if;
  return null;
end;
$$;

-- Czas budowy (ms) poziomów, które przybyły w `p_new` względem `p_old`, bez donżonu.
create or replace function private.build_need_ms(p_old jsonb, p_new jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce(sum(private.build_time_ms(n.kind, l)), 0)::bigint
  from private.castle_levels(p_new) n
  left join private.castle_levels(p_old) o on o.id = n.id and o.kind = n.kind
  -- donżon rośnie z epoką za darmo i od razu (ADR 0026): jego poziomy nie mają czasu budowy
  cross join lateral generate_series(greatest(greatest(coalesce(o.level, 0), 0) + 1,
    case when n.kind = 32 then 6 else 1 end), least(n.level, 15)) as l
  where n.kind <> 21
$$;

-- Poziomy opłacone w zapisie, bez poziomów donżonu.
create or replace function private.build_paid(p_castle jsonb)
returns table (id bigint, kind bigint, level bigint, queued boolean)
language sql
immutable
set search_path = ''
as $$
  select b.id, b.kind, l::bigint, false
  from private.castle_levels(p_castle) b
  cross join lateral generate_series(case when b.kind = 32 then 6 else 1 end, least(greatest(b.level, 0), 15)) as l
  -- donżon rośnie z epoką za darmo (ADR 0026): jego poziomy nie wchodzą do bilansu kosztu budowy
  where b.kind <> 21
  union
  select b.id, b.kind, q.level, true
  from (
    select private.json_int(o -> 'building_id', 1, 2147483647) as id, private.json_int(o -> 'level', 1, 15) as level
    from jsonb_array_elements(case when jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'
        then p_castle -> 'queue' -> 'orders' else '[]'::jsonb end) o
    where jsonb_typeof(o) = 'object'
  ) q
  join private.castle_levels(p_castle) b on b.id = q.id
  where q.level is not null
  union
  select x.id, s.kind, s.level, true
  from private.segment_orders(p_castle) s
  cross join lateral unnest(s.extra_ids) as x(id)
$$;

-- Uprawnienia jak przed tą migracją: revoke dla wszystkich, a grant dla service_role tam, gdzie był wcześniej.
revoke all on function private.castle_buildings_problem(jsonb) from public, anon, authenticated;
revoke all on function private.build_need_ms(jsonb, jsonb) from public, anon, authenticated;
revoke all on function private.build_paid(jsonb) from public, anon, authenticated;
grant execute on function private.castle_buildings_problem(jsonb) to service_role;
