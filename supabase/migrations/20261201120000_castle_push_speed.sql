-- #483: szybszy zapis zamku (`UPDATE public.castles` z telefonu), bez osłabiania sprawdzeń (ADR 0036).
--
-- Pomiar (lokalny Postgres 16, zamek 3,8 KB, ~100 budynków, zapis zmienia tylko zapasy): ~188 ms na zapis, z czego
-- `check_castle_resources` 103 ms, `check_castle_army` 62 ms, `check_castle_buildings` 27 ms. Przyczyna:
-- `private.castle_levels` (parsowanie siatki) ~66 razy na zapis, w tym 5 razy na rodzaj budynku w `train_plan`,
-- i trzykrotne sprawdzenie stanu zamku (`castle_buildings_problem` i reszta) na tym samym `new.data`.
--
-- Zmiany:
-- 1. Sprawdzenia porównujące OLD i NEW nie liczą się, gdy ich wejścia z `data` są równe w OLD i NEW, bo wynik
--    jest wtedy z definicji zerowy: wydatek na budowę (`build_flow`: `grid`, `queue`), wydatek na badania, wojsko,
--    pułapki, zwiad i generałów (`other_spend`: `research`, `recruitment`, `defense`, `scout`, `generals`), czas
--    budowy i nowe zablokowane budynki (`grid`, `queue`, `research`), czas badań i przyrost armii (`research`,
--    `recruitment`, `scout`, `grid`). Kredyty czasu (`build_credit_ms`, `research_credit_ms`, `train_credit_ms`)
--    liczą się jak dotąd.
-- 2. Sprawdzenie stanu zamku (zabudowa, badania, wojsko, towary) pomija się tylko przy UPDATE od gracza, gdy dana
--    część `data` się nie zmieniła: była już sprawdzona przy zapisie, który ją wprowadził. INSERT, zapis serwera
--    i każda zmiana części idą pełnym sprawdzeniem. Reguła, która ma działać wstecz na stare zamki, wymaga
--    osobnej migracji (ADR 0036).
-- 3. `check_castle_resources` sprawdza już tylko zapasy (`castle_economy_problem`). Stan zamku sprawdzają wcześniej
--    `castles_check_army` i `castles_check_buildings` (wyzwalacze BEFORE idą w kolejności nazw), a łup zmienia
--    tylko `economy`, więc wynik byłby ten sam. `castle_resources_problem` (begin_attack) zostaje bez zmian.
-- 4. `train_plan` parsuje siatkę i zlecenia szkolenia raz, a nie przy każdym rodzaju budynku, a `goods_plan` liczy
--    zapasy towarów raz, a nie przy każdym z 30 towarów; wynik bez zmian.
--
-- Bez zmian: rate limit, łup (`castle_loot_pending`), straty armii, wersja klienta, kody błędów, uprawnienia,
-- kolumny i dane graczy. Klient bez zmian. Test: `supabase/tests/database/castle_push_skip_test.sql`,
-- benchmark: `tools/bench_castle_push.sh`.

-- ---------------------------------------------------------------------------------------------
-- Pomocnicze
-- ---------------------------------------------------------------------------------------------

-- Czy części zapisu `p_keys` są takie same w obu zapisach (brak klucza = null, równy tylko brakowi).
create or replace function private.castle_parts_same(p_old jsonb, p_new jsonb, p_keys text[])
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
  k text;
begin
  if p_old is null or p_new is null then
    return false;
  end if;
  foreach k in array p_keys loop
    if (p_old -> k) is distinct from (p_new -> k) then
      return false;
    end if;
  end loop;
  return true;
end;
$$;

revoke all on function private.castle_parts_same(jsonb, jsonb, text[]) from public, anon, authenticated;

-- Zapasy z `castle_resources_problem` bez sprawdzenia stanu zamku: kształt, pojemność i złoto z pokryciem.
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
    if i = 3 and x > private.ruler_gold_left(p_player, p_castle -> 'generals', p_paid) then
      return 'gold_unbacked';
    end if;
  end loop;
  return null;
end;
$$;

revoke all on function private.castle_economy_problem(uuid, jsonb, integer) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Szkolenie: siatka i zlecenia parsowane raz (wynik jak w `*_army_research_goods_sanity.sql`)
-- ---------------------------------------------------------------------------------------------

create or replace function private.train_plan(p_old jsonb, p_new jsonb)
returns table(kind bigint, need_ms numeric, head_ms numeric, missing boolean)
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_rules jsonb := private.unit_rules();
  v_old bigint[] := private.army_owned(p_old);
  v_new bigint[] := private.army_owned(p_new);
  v_n bigint;
  v_best bigint;
  v_head numeric;
  k bigint;
  -- budynki obu zapisów (id, rodzaj, poziom) i pierwsze zlecenie szkolenia w każdym budynku nowego zapisu
  v_new_id bigint[];
  v_new_kind bigint[];
  v_new_level bigint[];
  v_old_kind bigint[];
  v_old_level bigint[];
  v_order_bid bigint[];
  v_order_unit bigint[];
begin
  select coalesce(array_agg(b.id), '{}'), coalesce(array_agg(b.kind), '{}'), coalesce(array_agg(b.level), '{}')
    into v_new_id, v_new_kind, v_new_level
  from private.castle_levels(p_new) b;
  select coalesce(array_agg(b.kind), '{}'), coalesce(array_agg(b.level), '{}')
    into v_old_kind, v_old_level
  from private.castle_levels(p_old) b;
  select coalesce(array_agg(f.bid), '{}'), coalesce(array_agg(f.unit), '{}') into v_order_bid, v_order_unit
  from (
    select distinct on (o.bid) o.bid, o.unit
    from (
      select private.json_int(x.e -> 'building_id', 1, 2147483647) as bid,
        private.json_int(x.e -> 'unit', 0, private.unit_count() - 1) as unit, x.ord
      from jsonb_array_elements(case when jsonb_typeof(p_new -> 'recruitment' -> 'orders') = 'array'
          then p_new -> 'recruitment' -> 'orders' else '[]' end) with ordinality as x(e, ord)
      where jsonb_typeof(x.e) = 'object'
    ) o
    where o.bid is not null
    order by o.bid, o.ord
  ) f
  where f.unit is not null;

  for k in select distinct (r ->> 2)::bigint from jsonb_array_elements(v_rules) r order by 1 loop
    select greatest(
        (select count(*) from unnest(v_new_kind, v_new_level) b(kind, level) where b.kind = k and b.level >= 1),
        (select count(*) from unnest(v_old_kind, v_old_level) b(kind, level) where b.kind = k and b.level >= 1)),
      coalesce((select max(b.level) from (select * from unnest(v_new_kind, v_new_level)
          union all select * from unnest(v_old_kind, v_old_level)) b(kind, level) where b.kind = k), 1)
    into v_n, v_best;
    need_ms := 0;
    missing := false;
    for i in 0 .. private.unit_count() - 1 loop
      if (v_rules -> i ->> 2)::bigint = k and v_new[i + 1] > v_old[i + 1] then
        missing := missing or v_n = 0;
        need_ms := need_ms + (v_new[i + 1] - v_old[i + 1]) * private.train_ms(i, v_best);
      end if;
    end loop;
    select coalesce(sum(private.train_ms(f.unit::integer, v_best)), 0) into v_head
    from unnest(v_order_bid, v_order_unit) f(bid, unit)
    join unnest(v_new_id, v_new_kind, v_new_level) b(id, kind, level) on b.id = f.bid and b.kind = k and b.level >= 1
    where (v_rules -> f.unit::integer ->> 2)::bigint = k;
    if v_n > 0 then
      need_ms := need_ms / v_n;
      head_ms := v_head / v_n;
    else
      head_ms := 0;
    end if;
    kind := k;
    return next;
  end loop;
end;
$$;

-- Jak w `*_crossbow_workshop.sql`; zapasy towarów obu zapisów liczone raz, a nie przy każdym z 30 towarów.
create or replace function private.goods_plan(p_old jsonb, p_new jsonb)
returns table (good integer, inc bigint, rate bigint, cap bigint)
language sql
immutable
set search_path = ''
as $$
  with b as (
    select x.id, x.kind, max(x.level) as lvl
    from (select * from private.castle_levels(p_old) union all select * from private.castle_levels(p_new)) x
    where x.level >= 1
    group by x.id, x.kind
  ), r as (
    select e.ord, (e.v ->> 0)::bigint as kind, (e.v ->> 1)::bigint as min_level, (e.v ->> 2)::bigint as cph, e.v -> 3 as outs
    from jsonb_array_elements(private.goods_recipes()) with ordinality as e(v, ord)
  ), p as (
    select r.ord, r.outs, sum(r.cph * (array[100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250])[least(b.lvl, 15)] / 100) as per_hour
    from r join b on b.kind = r.kind and b.lvl >= r.min_level
    group by r.ord, r.outs
  ), g as (
    select o.key::integer as good, sum(p.per_hour * (o.value #>> '{}')::bigint) as rate,
      sum((o.value #>> '{}')::bigint) * 3600000 as cap
    from p cross join lateral jsonb_each(p.outs) o
    where p.per_hour > 0
    group by 1
  ), a as materialized (
    select private.goods_amounts(p_new) as n, private.goods_amounts(p_old) as o
  )
  select s.g, a.n[s.g + 1] - a.o[s.g + 1], coalesce(g.rate, 0)::bigint, coalesce(g.cap, 0)::bigint
  from generate_series(0, 29) s(g)
  cross join a
  left join g on g.good = s.g
  order by s.g
$$;

-- ---------------------------------------------------------------------------------------------
-- Wyzwalacze zapisu zamku
-- ---------------------------------------------------------------------------------------------

-- Jak w `*_building_sanity.sql`; przy UPDATE gracza bez zmiany `grid`, `queue` i `research` nie ma nowych
-- poziomów ani budynków, więc liczy się tylko kredyt czasu budowy.
create or replace function private.check_castle_buildings()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_problem text;
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  v_player boolean := v_role in ('authenticated', 'anon');
  v_same boolean := tg_op = 'UPDATE' and v_role in ('authenticated', 'anon')
    and private.castle_parts_same(old.data, new.data, array['grid', 'queue', 'research']);
  v_old jsonb;
  v_avail numeric;
  v_need bigint := 0;
begin
  if not v_same then
    v_problem := private.castle_buildings_problem(new.data);
    if v_problem is not null then
      raise exception '%', v_problem using errcode = 'PT422';
    end if;
  end if;
  -- serwer (service_role, migracje) pisze stan zaufany; limit czasu dotyczy gracza
  if not v_player then
    return new;
  end if;
  if tg_op = 'INSERT' then
    v_old := private.start_buildings(new.data);
    -- INSERT_GRACE = 6 godzin
    select extract(epoch from now() - p.created_at) * 1000 + 6 * 3600 * 1000 into v_avail
    from public.players p where p.id = new.player_id;
    v_avail := coalesce(v_avail, 6 * 3600 * 1000);
  else
    v_old := old.data;
    v_avail := extract(epoch from now() - old.updated_at) * 1000 + old.build_credit_ms;
  end if;
  if not v_same then
    if private.locked_new_building(v_old, new.data) then
      raise exception 'building_locked' using errcode = 'PT422';
    end if;
    -- BUILDER_TIME_PERCENT = 90; TOLERANCE = 5 minut łącznie (kredyt najwyżej -5 minut)
    v_need := private.build_need_ms(v_old, new.data) * 90 / 100;
    if v_avail - v_need < -5 * 60 * 1000 then
      raise exception 'build_too_fast' using errcode = 'PT422';
    end if;
  end if;
  new.build_credit_ms := least(v_avail - v_need, private.queue_head_ms(new.data))::bigint;
  return new;
end;
$$;

-- Jak w `*_goods_consumption.sql`; przy UPDATE gracza bez zmiany `research` (i siatki) badania nie liczą się od
-- nowa, a bez zmiany `recruitment`, `scout`, `research` i `grid` także stan wojska i limity armii.
-- Towary (`goods` zmienia się w prawie każdym zapisie) i czas szkolenia liczą się zawsze.
create or replace function private.check_castle_army()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_problem text;
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  v_update boolean := tg_op = 'UPDATE' and v_role in ('authenticated', 'anon');
  v_same_research boolean := v_update and private.castle_parts_same(old.data, new.data, array['grid', 'research']);
  v_same_army boolean := v_same_research
    and private.castle_parts_same(old.data, new.data, array['recruitment', 'scout']);
  v_same_goods boolean := v_update and private.castle_parts_same(old.data, new.data, array['goods']);
  v_old jsonb;
  v_elapsed numeric;
  v_research_credit numeric := 0;
  v_train_credit jsonb := '{}';
  v_goods_credit jsonb := '[]';
  v_avail numeric;
  v_need numeric := 0;
  v_tol numeric;
  v_stage integer := 5;
  v_train jsonb := '{}';
  v_goods jsonb := '[]';
  r record;
begin
  v_problem := coalesce(case when not v_same_research then private.castle_research_problem(new.data) end,
    case when not v_same_army then private.castle_army_problem(new.data) end,
    case when not v_same_goods then private.castle_goods_problem(new.data) end);
  if v_problem is not null then
    raise exception '%', v_problem using errcode = 'PT422';
  end if;
  -- serwer (service_role, migracje) pisze stan zaufany; limity przyrostu dotyczą gracza
  if v_role not in ('authenticated', 'anon') then
    return new;
  end if;
  if tg_op = 'INSERT' then
    -- nowa gra: bez badań, wojska i towarów; INSERT_GRACE = 6 godzin
    v_old := '{}'::jsonb;
    select extract(epoch from now() - p.created_at) * 1000 + 6 * 3600 * 1000 into v_elapsed
    from public.players p where p.id = new.player_id;
    v_elapsed := coalesce(v_elapsed, 6 * 3600 * 1000);
  else
    v_old := old.data;
    v_elapsed := extract(epoch from now() - old.updated_at) * 1000;
    v_research_credit := old.research_credit_ms;
    v_train_credit := old.train_credit_ms;
    v_goods_credit := old.goods_credit;
  end if;

  -- badania: jeden badacz, także kolejne poziomy doktryn; TOLERANCE = 5 minut łącznie (kredyt najwyżej -5 minut)
  v_avail := v_elapsed + v_research_credit;
  if not v_same_research then
    v_need := private.research_need_ms(coalesce(private.research_codes(v_old), '{}'), private.research_codes(new.data))
      + private.research_level_need_ms(v_old, new.data);
    if v_avail - v_need < -5 * 60 * 1000 then
      raise exception 'research_too_fast' using errcode = 'PT422';
    end if;
  end if;
  new.research_credit_ms := least(v_avail - v_need, private.research_head_ms(new.data))::bigint;

  -- wojsko: limit miejsc, gdy armia urosła, i czas szkolenia w każdym rodzaju budynku
  if not v_same_army then
    if private.army_total(new.data - 'scout') > private.army_limit(new.data)
        and private.army_total(new.data) > private.army_total(v_old) then
      raise exception 'army_over_limit' using errcode = 'PT422';
    end if;
    if private.castle_age(v_old) > 0 and private.era_i_units(new.data) > private.era_i_units(v_old) then
      raise exception 'unit_era_passed' using errcode = 'PT422';
    end if;
  end if;
  for r in select * from private.train_plan(v_old, new.data) loop
    if r.missing then
      raise exception 'unit_no_building' using errcode = 'PT422';
    end if;
    v_avail := v_elapsed + coalesce((v_train_credit ->> r.kind::text)::numeric, 0);
    if v_avail - r.need_ms < -5 * 60 * 1000 then
      raise exception 'train_too_fast' using errcode = 'PT422';
    end if;
    v_train := v_train || jsonb_build_object(r.kind::text, least(v_avail - r.need_ms, r.head_ms)::bigint);
  end loop;
  new.train_credit_ms := v_train;

  -- towary (#493): przyrost plus zużycie najwyżej z produkcji wytwórców; tolerancja 5 minut produkcji łącznie
  -- kod: pierwszy etap (przyrost, jednostki, pułapki, wejścia), który przekracza limit w którymkolwiek towarze
  for r in select * from private.goods_balance(v_old, new.data, v_goods_credit, v_elapsed) loop
    v_tol := -r.rate * 5 * 60 * 1000;
    if r.avail - r.need_all * 3600000 < v_tol then
      v_stage := least(v_stage, case when r.avail - r.need_inc * 3600000 < v_tol then 1
        when r.avail - r.need_units * 3600000 < v_tol then 2
        when r.avail - r.need_traps * 3600000 < v_tol then 3 else 4 end);
    end if;
    v_goods := v_goods || to_jsonb(least(r.avail - r.need_all * 3600000, r.cap)::bigint);
  end loop;
  if v_stage < 5 then
    raise exception '%', (array['goods_too_fast', 'unit_no_goods', 'trap_no_goods', 'goods_no_inputs'])[v_stage]
      using errcode = 'PT422';
  end if;
  new.goods_credit := v_goods;
  return new;
end;
$$;

-- Jak w `*_economy_credit_exact.sql`; wydatki z `build_flow` i `other_spend` liczą się tylko przy zmianie ich
-- części zapisu (inaczej są zerowe), a zapasy sprawdza `castle_economy_problem` (stan zamku sprawdziły już
-- `castles_check_army` i `castles_check_buildings`).
create or replace function private.check_castle_resources()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_problem text;
  v_pending bigint[];
  v_before jsonb;
  v_after jsonb;
  v_applied integer[] := array[0, 0, 0, 0];
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  v_old jsonb;
  v_elapsed numeric;
  v_new_amounts bigint[];
  v_old_amounts bigint[];
  v_credit numeric[] := array[0, 0, 0, 0];
  v_hide bigint[] := array[0, 0, 0, 0];
  v_prod bigint[];
  v_use bigint[];
  v_build_spend bigint[] := array[0, 0, 0, 0];
  v_build_refund bigint[] := array[0, 0, 0, 0];
  v_other bigint[] := array[0, 0, 0, 0];
  v_cap bigint;
  v_spend numeric;
  v_tol numeric;
  v_slack numeric;
  v_hide_tol numeric;
  v_base numeric;
  v_out_credit numeric[] := array[0, 0, 0, 0];
  v_out_hide bigint[] := array[0, 0, 0, 0];
  v_has_old boolean := false;
begin
  -- PUSH_LIMIT = 90 zapisów w 10 minut; odrzucony zapis cofa też licznik
  if tg_op = 'UPDATE' then
    if old.push_window_at is null or old.push_window_at <= now() - interval '10 minutes' then
      new.push_window_at := now();
      new.push_count := 1;
    else
      new.push_window_at := old.push_window_at;
      new.push_count := old.push_count + 1;
      if new.push_count > 90 then
        raise exception 'castle_rate_limited' using errcode = 'PT429';
      end if;
    end if;
  end if;

  -- zapasy z telefonu: kształt i pojemność; złoto sprawdzamy dopiero po scaleniu łupu
  v_problem := private.castle_economy_problem(new.player_id, new.data, new.ruler_perk_paid);
  if v_problem in ('bad_economy', 'over_capacity') then
    raise exception '%', v_problem using errcode = 'PT422';
  end if;

  -- #282: bilans surowców od poprzedniego zapisu, tylko zapisy gracza (serwer pisze stan zaufany).
  -- #288: bez nagród fal PvE: nagrodę za wygraną falę dopisuje `end_wave` do `castle_loot_pending`,
  -- a ta wchodzi niżej, po bilansie, jak łup z ataku. `pve.cleared` z telefonu nic tu nie daje.
  if v_role in ('authenticated', 'anon') then
    v_new_amounts := private.economy_amounts(new.data);
    -- INSERT: kredyt z nowego wiersza, czyli domyślne 0 (klient wstawia tylko player_id, map_seed, save_version i data)
    v_credit := new.economy_credit;
    if tg_op = 'UPDATE' then
      v_old_amounts := private.economy_amounts(old.data);
      v_credit := old.economy_credit;
      v_hide := old.hide_credit;
    end if;
    -- gra zawsze zapisuje `economy`; zamek gracza, który traci zapasy w kolejnym zapisie, nie dałby łupu w PvP.
    -- Pierwszy zapis (INSERT) bez `economy` przechodzi bez bilansu: liczy się od pierwszego zapisu z zapasami.
    if v_new_amounts is null and tg_op = 'UPDATE' then
      raise exception 'economy_missing' using errcode = 'PT422';
    end if;
    if v_new_amounts is not null then
      if v_old_amounts is null then
        -- pierwszy zapis z zapasami: od nowej gry (EconomyConfig.START) i czasu od założenia konta; INSERT_GRACE = 6 godzin
        v_old := private.start_buildings(new.data);
        v_old_amounts := array[500, 300, 300, 50];
        select extract(epoch from now() - p.created_at) * 1000 + 6 * 3600 * 1000 into v_elapsed
        from public.players p where p.id = new.player_id;
        v_elapsed := coalesce(v_elapsed, 6 * 3600 * 1000);
      else
        v_has_old := true;
        v_old := old.data;
        v_elapsed := greatest(extract(epoch from now() - old.updated_at) * 1000, 0);
      end if;
      v_prod := private.production_max(v_old, new.data);
      v_use := private.consumption_max(v_old, new.data);
      -- bez zmiany siatki i kolejki budowy wydatek i zwrot budowy są zerowe (#483)
      if not (v_has_old and private.castle_parts_same(v_old, new.data, array['grid', 'queue'])) then
        select f.spend, f.refund into v_build_spend, v_build_refund from private.build_flow(v_old, new.data) f;
      end if;
      -- bez zmiany badań, wojska, obrony, zwiadu i generałów pozostałe wydatki są zerowe (#483)
      if not (v_has_old and private.castle_parts_same(v_old, new.data,
          array['research', 'recruitment', 'defense', 'scout', 'generals'])) then
        v_other := private.other_spend(v_old, new.data);
      end if;
      v_cap := private.castle_capacity(new.data);
      for i in 1 .. 4 loop
        v_spend := v_build_spend[i] + v_other[i] + case when i = 4 and tg_op = 'UPDATE'
          then 50 * greatest(new.ruler_perk_paid - old.ruler_perk_paid, 0) else 0 end;
        -- przyrost: TOLERANCE = 5 minut produkcji plus ROUND_SLACK = 2 łącznie
        v_tol := v_prod[i] * 5 * 60 * 1000 / 3600000.0 + 2;
        v_slack := v_credit[i] + v_prod[i] * v_elapsed / 3600000.0 + v_build_refund[i]
          - (v_new_amounts[i] - v_old_amounts[i]) - v_spend;
        if v_slack < -v_tol then
          raise exception 'economy_too_fast' using errcode = 'PT422';
        end if;
        -- #515: kredyt dokładnie, bez floor: telefon przenosi ułamki produkcji (economy.remainder), więc ucinanie
        -- ich co zapis zabierało ~0,5 sztuki na zapis, aż uczciwy zapis spadał poniżej -v_tol
        v_out_credit[i] := round(least(v_slack, v_tol), 6);
        -- spadek (bez pierwszego zapisu): HIDE_SLACK = [100, 100, 100, 20] plus 5 minut produkcji i zużycia,
        -- odnawiane w godzinę
        if v_has_old then
          v_hide_tol := (v_prod[i] + v_use[i]) * 5 * 60 * 1000 / 3600000.0 + (array[100, 100, 100, 20])[i];
          v_base := case when i < 4 then least(v_old_amounts[i], v_cap) else v_old_amounts[i] end;
          v_slack := v_hide[i] + least(v_hide_tol * v_elapsed / 3600000.0, v_hide_tol)
            + v_new_amounts[i] - (v_base - v_spend - v_use[i] * v_elapsed / 3600000.0);
          if v_slack < -v_hide_tol then
            raise exception 'economy_hidden' using errcode = 'PT422';
          end if;
          v_out_hide[i] := ceil(least(v_slack, 0))::bigint;
        end if;
      end loop;
      new.economy_credit := v_out_credit;
      new.hide_credit := v_out_hide;
    end if;
  end if;

  if new.data ? 'economy' then
    delete from public.castle_loot_pending l where l.player_id = new.player_id returning l.amounts into v_pending;
    if v_pending is not null then
      v_before := new.data -> 'economy' -> 'amounts';
      v_after := private.amounts_with_delta(new.data, v_pending);
      new.data := jsonb_set(new.data, '{economy,amounts}', v_after);
      for i in 0 .. 3 loop
        v_applied[i + 1] := ((v_after ->> i)::numeric - (v_before ->> i)::numeric)::integer;
      end loop;
    end if;
    v_problem := private.castle_economy_problem(new.player_id, new.data, new.ruler_perk_paid);
    if v_problem is not null then
      raise exception '%', v_problem using errcode = 'PT422';
    end if;
  end if;
  new.loot_applied := v_applied;
  return new;
end;
$$;

revoke all on function private.check_castle_buildings() from public, anon, authenticated;
revoke all on function private.check_castle_army() from public, anon, authenticated;
revoke all on function private.check_castle_resources() from public, anon, authenticated;
