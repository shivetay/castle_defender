-- #447: dodatkowe miejsca kolejki budowy za złoto (ADR 0041).
--
-- Gracz kupuje za złoto miejsca czekające w kolejce budowy (BuildQueue.extra_slots, w zapisie `queue.extra_slots`).
-- Pierwsze kosztuje 100 zł, każde kolejne 125% poprzedniej ceny w dół, najwyżej 4 miejsca:
--   SLOT_GOLD = [100, 125, 156, 195]
-- Zakup zmienia tylko długość kolejki: nadal pracuje jeden budowniczy (BUILDERS = 1, MAX_WAITING = 3), więc kredyt
-- czasu budowy (`build_credit_ms`, `private.queue_head_ms`) się nie zmienia. Serwer:
-- - przyjmuje `queue.extra_slots` tylko 0..4 (`bad_queue`) i najwyżej 4 + `extra_slots` zleceń (`queue_full`),
--   w `private.castle_buildings_problem` (najnowsza wersja z `*_water_moat.sql`);
-- - liczy cenę nowych miejsc jako wydatek złota w bilansie zapisu (`private.build_flow`, najnowsza wersja
--   z `*_wall_segments.sql`); `check_castle_resources` woła ją, gdy zmienia się `grid` albo `queue` (#483),
--   a `extra_slots` jest w `queue`;
-- - odejmuje sumę cen kupionych miejsc od górnej granicy złota (`private.castle_economy_problem`, najnowsza wersja
--   z `*_castle_push_speed.sql`), jak koszt generałów w `private.ruler_gold_left`.
-- Zapis bez pola to 0 miejsc, więc starszy klient działa dalej. Migrację wgrywa się PRZED wydaniem klienta z #447:
-- serwer bez niej przepuściłby miejsca bez opłaty. Nowe dane o graczu: jedna liczba w zapisie zamku, kasowana z kontem.
-- Liczby pilnuje test gry `tests/test_queue_slots.gd` (po znaczniku SLOT_GOLD), a pgTAP
-- `supabase/tests/database/queue_slots_test.sql`.

-- Liczba kupionych miejsc kolejki z zapisu (0 bez pola albo przy złej wartości; złą wartość odrzuca
-- `castle_buildings_problem`).
create function private.queue_extra_slots(p_castle jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce(private.json_int(p_castle -> 'queue' -> 'extra_slots', 0, 4), 0)
$$;

-- Złoto wydane na `p_count` miejsc kolejki: suma SLOT_GOLD od pierwszego (BuildConfig.slots_gold_total).
create function private.queue_slots_gold(p_count bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select (array[0, 100, 225, 381, 576]::bigint[])[least(greatest(coalesce(p_count, 0), 0), 4) + 1]
$$;

-- Kod problemu z poziomami budynków albo null (jak w `*_water_moat.sql`) i z kolejką budowy (#447).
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
  -- Węglarz, Kopalnia rudy, Kuźnia, Płatnerz, Warsztat kuszniczy i Fosa wodna (CHARCOAL_BURNER = 34, ORE_MINE = 35,
  -- FORGE = 36, ARMORER = 37, CROSSBOW_WORKSHOP = 38, WATER_MOAT = 39) stoją od poziomu 11
  if exists (select 1 from private.castle_levels(p_castle) b where b.kind in (34, 35, 36, 37, 38, 39) and b.level between 1 and 10) then
    return 'bad_building';
  end if;
  -- donżon (KEEP = 21) stoi tylko na pierwszym poziomie epoki: 1, 6 albo 11 (ADR 0027)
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
  -- miejsca kolejki za złoto (#447, ADR 0041): 0..MAX_EXTRA_SLOTS, a zleceń najwyżej BUILDERS + MAX_WAITING + miejsca
  if p_castle -> 'queue' ? 'extra_slots'
      and private.json_int(p_castle -> 'queue' -> 'extra_slots', 0, 4) is null then
    return 'bad_queue';
  end if;
  if jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'
      and jsonb_array_length(p_castle -> 'queue' -> 'orders') > 4 + private.queue_extra_slots(p_castle) then
    return 'queue_full';
  end if;
  return null;
end;
$$;

-- Wydatek i zwrot budowy między zapisami (jak w `*_wall_segments.sql`) z ceną nowych miejsc kolejki w złocie.
create or replace function private.build_flow(p_old jsonb, p_new jsonb)
returns table (spend bigint[], refund bigint[])
language sql
immutable
set search_path = ''
as $$
  with n as (select distinct x.id, x.kind, x.level from private.build_paid(p_new) x),
  o as (select distinct x.id, x.kind, x.level from private.build_paid(p_old) x),
  oq as (select distinct x.id, x.kind, x.level from private.build_paid(p_old) x where x.queued
    and not exists (select 1 from private.build_paid(p_old) y
      where not y.queued and y.id = x.id and y.kind = x.kind and y.level = x.level)),
  s as (select private.build_cost(n.kind, n.level) c from n
    where not exists (select 1 from o where o.id = n.id and o.kind = n.kind and o.level = n.level)),
  r as (select private.build_cost(oq.kind, oq.level) c from oq
    where not exists (select 1 from n where n.id = oq.id and n.kind = oq.kind and n.level = oq.level)),
  ns as (select distinct x.id, x.level, x.gold from private.segment_orders(p_new) x where x.gold > 0),
  os as (select distinct x.id, x.level, x.gold from private.segment_orders(p_old) x where x.gold > 0),
  sg as (select coalesce(sum(ns.gold), 0) g from ns
    where not exists (select 1 from os where os.id = ns.id and os.level = ns.level and os.gold = ns.gold)),
  rg as (select coalesce(sum(os.gold), 0) g from os
    where not exists (select 1 from ns where ns.id = os.id and ns.level = os.level and ns.gold = os.gold)
      and not exists (select 1 from private.castle_levels(p_new) b where b.id = os.id and b.level >= os.level))
  select
    array(select (coalesce((select sum(s.c[i]) from s), 0) + case when i = 4 then (select sg.g from sg)
        -- nowe miejsca kolejki (#447): cena miejsc ponad poprzedni zapis, bez zwrotu przy spadku
        + greatest(private.queue_slots_gold(private.queue_extra_slots(p_new))
          - private.queue_slots_gold(private.queue_extra_slots(p_old)), 0) else 0 end)::bigint
      from generate_series(1, 4) i order by i),
    array(select (coalesce((select sum(r.c[i]) from r), 0) + case when i = 4 then (select rg.g from rg) else 0 end)::bigint
      from generate_series(1, 4) i order by i)
$$;

-- Zapasy (jak w `*_castle_push_speed.sql`): złoto z pokryciem pomniejszonym o kupione miejsca kolejki.
create or replace function private.castle_economy_problem(p_player uuid, p_castle jsonb, p_paid integer)
returns text
language plpgsql
stable
set search_path = ''
as $$
declare
  v_economy jsonb := p_castle -> 'economy';
  v_amounts jsonb;
  v_cap integer;
  x bigint;
begin
  if v_economy is null then
    return null;
  end if;
  v_amounts := v_economy -> 'amounts';
  if jsonb_typeof(v_economy) <> 'object' or jsonb_typeof(v_amounts) is distinct from 'array'
      or jsonb_array_length(v_amounts) <> 4 then
    return 'bad_economy';
  end if;
  v_cap := private.castle_capacity(p_castle);
  for i in 0 .. 3 loop
    x := private.json_int(v_amounts -> i, 0, 10000000);
    if x is null then
      return 'bad_economy';
    end if;
    if i < 3 and x > v_cap then
      return 'over_capacity';
    end if;
    if i = 3 and x > private.ruler_gold_left(p_player, p_castle -> 'generals', p_paid)
        - private.queue_slots_gold(private.queue_extra_slots(p_castle)) then
      return 'gold_unbacked';
    end if;
  end loop;
  return null;
end;
$$;

revoke all on function private.queue_extra_slots(jsonb) from public, anon, authenticated;
revoke all on function private.queue_slots_gold(bigint) from public, anon, authenticated;
revoke all on function private.castle_buildings_problem(jsonb) from public, anon, authenticated;
revoke all on function private.build_flow(jsonb, jsonb) from public, anon, authenticated;
revoke all on function private.castle_economy_problem(uuid, jsonb, integer) from public, anon, authenticated;
-- begin_attack woła castle_buildings_problem jako service_role (jak w `*_water_moat.sql`)
grant execute on function private.queue_extra_slots(jsonb) to service_role;
grant execute on function private.castle_buildings_problem(jsonb) to service_role;
