-- #392: zasięg zwiadu rośnie z poziomem Stanicy zwiadu (Domu zwiadowców), a budynki zwiadu stoją po jednym na zamek.
--
-- Decyzje właścicielki (18.12.2026, ADR 0186):
-- - LEVEL_PERCENT = 1: +1% zamku za każdy poziom budynku ponad pierwszy, razem najwyżej 80% (ScoutConfig.reveal_percent);
--   poziom czyta serwer z zapisu zamku (`begin_scout`), telefon go nie podaje;
-- - Stanica zwiadu (SCOUT_HOUSE = 22) i Wieża ogniowa (SIGNAL_TOWER = 31): po jednej na zamek, z placem budowy i ruiną
--   (BuildingTypes.one_per_castle), bez miejsc za złoto;
-- - zamek, który ma ich więcej, traci nadmiarowe, a pełny koszt wraca listem w poczcie.
--
-- Zgodność: starszy klient nie zna limitu; jego zapis z drugim budynkiem wraca z `building_limit` (PT422), a telefon
-- przywraca zamek z serwera, jak przy limitach z ADR 0145 i 0150.
-- Testy: gra `tests/test_scout_server.gd` (po znacznikach), pgTAP `supabase/tests/database/scout_range_by_level_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Limit: jeden budynek zwiadu każdego rodzaju
-- ---------------------------------------------------------------------------------------------

-- Jak w `*_producer_limits.sql`, z budynkami zwiadu.
create or replace function private.building_count_limit(p_kind bigint, p_manor bigint, p_slots jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case
      when p_kind in (4, 16, 28, 30) then (array[4, 6, 8, 10, 12]::bigint[])[v.age + 1]
      when p_kind = 25 then (array[5, 6, 7, 8, 9]::bigint[])[v.age + 1]
      when p_kind in (6, 7, 8, 9, 10, 11, 12, 13, 14, 34, 35, 36, 37, 38, 43, 44, 49)
        then (array[4, 4, 4, 4, 4]::bigint[])[v.age + 1]
      when p_kind in (22, 31) then 1
    end + coalesce(private.building_slot_count(p_slots, p_kind::text), 0)
  from (select least(greatest((greatest(coalesce(p_manor, 1), 1) - 1) / 5, 0), 4)::integer as age) v
$$;
revoke all on function private.building_count_limit(bigint, bigint, jsonb) from public, anon, authenticated;

-- Jak w `*_building_limits.sql`, ale sprawdza każdy rodzaj, który ma limit (także bez miejsc za złoto), a każdą siatkę
-- czyta raz (docs/LEKCJE.md, L13).
create or replace function private.building_limit_problem(p_old jsonb, p_new jsonb, p_slots jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  with b as materialized (select l.id, l.kind, l.level from private.castle_levels(p_new) l),
  n as (select b.kind, count(*) as c from b group by b.kind),
  o as materialized (select l.kind, count(*) as c from private.castle_levels(p_old) l group by l.kind),
  m as (select coalesce((select greatest(b.level, 1) from b where b.kind = 5 order by b.id limit 1), 1) as lv)
  select exists (
    select 1 from m cross join n left join o on o.kind = n.kind
    -- rodzaj bez limitu: null, czyli bez problemu
    where n.c > private.building_count_limit(n.kind, m.lv, p_slots) and n.c > coalesce(o.c, 0)
  )
$$;
revoke all on function private.building_limit_problem(jsonb, jsonb, jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Zwiad: zasięg z poziomu budynku. Reszta ciała jak w `*_scouted_target.sql`.
-- ---------------------------------------------------------------------------------------------

create or replace function public.begin_scout(p_attacker uuid, p_defender uuid, p_duration smallint, p_seed bigint)
returns table (
  mission_id uuid,
  ends_at timestamptz,
  trackers smallint,
  scouts smallint,
  voucher boolean
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_own jsonb;
  v_castle jsonb;
  v_defense jsonb;
  v_s3 boolean;
  v_level integer;
  v_trackers integer := 0;
  v_scouts integer := 0;
  v_sent integer;
  v_towers integer;
  c integer[] := array[60, 20, 10, 10];
  v_from integer;
  v_roll integer;
  v_outcome integer;
  v_returned integer;
  v_full integer;
  v_percent integer;
  v_region integer[];
  v_ends timestamptz;
  v_id uuid;
  v_voucher bigint;
  e jsonb;
  u bigint;
  n bigint;
begin
  if p_attacker is null or p_defender is null then
    raise exception 'bad_target' using errcode = 'P0001';
  end if;
  if p_defender = p_attacker then
    raise exception 'self_scout' using errcode = 'P0001';
  end if;
  if p_duration is null or p_duration < 0 or p_duration > 2 then
    raise exception 'bad_duration' using errcode = 'P0001';
  end if;
  if p_seed is null or p_seed < 0 or p_seed > 2147483647 then
    raise exception 'bad_seed' using errcode = 'P0001';
  end if;

  -- równoległe wysyłki tego samego gracza idą po kolei (naraz jedna misja)
  perform 1 from public.players p where p.id = p_attacker for update;
  if not found then
    raise exception 'attacker_not_found' using errcode = 'P0001';
  end if;
  select c.data into v_own from public.castles c where c.player_id = p_attacker;
  if not found then
    raise exception 'attacker_no_castle' using errcode = 'P0001';
  end if;
  select max(b.level) into v_level from private.castle_buildings(v_own) b where b.kind = 22 and b.level >= 1;
  if v_level is null then
    raise exception 'no_building' using errcode = 'P0001';
  end if;
  -- coalesce: zamek bez `research` daje NULL, a `if not NULL` nie rzuca wyjątku
  if not coalesce(jsonb_typeof(v_own -> 'research' -> 'done') = 'array'
      and (v_own -> 'research' -> 'done') @> '["S1"]'::jsonb, false) then
    raise exception 'no_tech' using errcode = 'P0001';
  end if;
  v_s3 := coalesce((v_own -> 'research' -> 'done') @> '["S3"]'::jsonb, false);
  if exists (select 1 from private.scout_missions m where m.attacker_id = p_attacker and m.ends_at > now()) then
    raise exception 'scout_busy' using errcode = 'P0001';
  end if;
  -- SCOUT_LIMIT = 30 misji na dobę
  if (select count(*) from private.scout_missions m
      where m.attacker_id = p_attacker and m.started_at > now() - interval '24 hours') >= 30 then
    raise exception 'rate_limited' using errcode = 'P0001';
  end if;

  -- zwiadowcy z oddziałów zamku [id, rodzaj, liczba]: najpierw Tropiciele, razem najwyżej 5
  for e in select x.value from jsonb_array_elements(
      case when jsonb_typeof(v_own -> 'recruitment' -> 'squads') = 'array'
        then v_own -> 'recruitment' -> 'squads' else '[]'::jsonb end) as x loop
    if jsonb_typeof(e) = 'array' and jsonb_array_length(e) >= 3 then
      u := private.json_int(e -> 1, 0, private.unit_count() - 1);
      n := private.json_int(e -> 2, 0, 10);
      if u = 5 and n is not null then
        v_trackers := v_trackers + n;
      elsif u = 14 and n is not null then
        v_scouts := v_scouts + n;
      end if;
    end if;
  end loop;
  v_trackers := least(v_trackers, 5);
  v_scouts := least(v_scouts, 5 - v_trackers);
  v_sent := v_trackers + v_scouts;
  if v_sent < 1 then
    raise exception 'no_scouts' using errcode = 'P0001';
  end if;

  -- cel: gracz z zamkiem z onboardingu, którego można teraz zaatakować (ADR 0162)
  select c.data into v_castle from public.castles c
  where c.player_id = p_defender and char_length(coalesce(c.data -> 'profile' ->> 'castle_name', '')) > 0;
  if v_castle is null then
    raise exception 'target_not_found' using errcode = 'P0001';
  end if;
  if not private.scout_target_open(p_attacker, p_defender) then
    raise exception 'target_out_of_range' using errcode = 'P0001';
  end if;
  select coalesce((select d.data from public.defense_layouts d where d.player_id = p_defender), '{}'::jsonb)
  into v_defense;
  select count(*) into v_towers from private.castle_buildings(v_castle) b where b.kind = 31 and b.level >= 1;
  -- talon na zwiad z reklamy (#636, ADR 0144): szukany po wszystkich warunkach, a wyjątek cofa całą wysyłkę, więc
  -- talon zużywa tylko zwiad, który wyruszył
  select r.id into v_voucher from public.ad_rewards r
  join public.shop_offers o on o.id = r.offer_id
  where r.player_id = p_attacker and r.status = 'granted' and r.used_at is null and o.kind = 6
  order by r.granted_at
  limit 1
  for update of r;

  -- szanse (ScoutConfig.chances): S3 zabiera po połowie z porażki i wykrycia, Wieża sygnałowa
  -- przenosi 20 punktów sukcesu na wykrycie
  if v_s3 then
    v_from := least(5, c[4]);
    c[4] := c[4] - v_from;
    c[1] := c[1] + v_from;
    v_from := least(10 - v_from, c[3]);
    c[3] := c[3] - v_from;
    c[1] := c[1] + v_from;
  end if;
  if v_towers > 0 then
    v_from := least(20, c[1]);
    c[1] := c[1] - v_from;
    c[3] := c[3] + v_from;
  end if;
  v_roll := (p_seed % 100)::integer;
  v_outcome := case when v_roll < c[1] then 0 when v_roll < c[1] + c[2] then 1
    when v_roll < c[1] + c[2] + c[3] then 2 else 3 end;
  -- talon: pewny sukces (bez strat, pełny raport)
  if v_voucher is not null then
    v_outcome := 0;
  end if;
  v_returned := case v_outcome when 0 then v_sent when 1 then (v_sent + 1) / 2 when 2 then v_sent else 0 end;
  v_full := least((array[20, 35, 50])[p_duration + 1] + 5 * least(v_sent - 1, 4) + case when v_s3 then 10 else 0 end
    -- LEVEL_PERCENT = 1 za każdy poziom budynku ponad pierwszy (#392)
    + (v_level - 1), 80);
  v_percent := case v_outcome when 0 then v_full when 1 then v_full / 2 else 0 end;
  v_region := private.scout_region(v_castle, v_percent, p_seed);
  v_ends := now() + make_interval(secs => (array[120, 600, 1800])[p_duration + 1]);

  -- na jeden cel jeden raport: starsze misje tego gracza na ten cel znikają
  delete from private.scout_missions m where m.attacker_id = p_attacker and m.defender_id = p_defender;
  insert into private.scout_missions (attacker_id, defender_id, duration, trackers, scouts, ends_at, outcome,
    percent, returned, intel)
  values (p_attacker, p_defender, p_duration, v_trackers, v_scouts, v_ends, v_outcome,
    case when v_region is null then 0 else v_percent end, v_returned,
    private.scout_intel(v_castle, v_defense, v_region))
  returning id into v_id;

  if v_voucher is not null then
    update public.ad_rewards r set used_at = now() where r.id = v_voucher;
    -- talon: zwrot kosztu zwiadu (SCOUT_COST = [0, 0, 10, 10] na zwiadowcę), który gra zdejmuje z zapasów przy
    -- wysyłce (bilans zapisu liczy go jak dotąd); zwrot wchodzi do zamku jak łup (castle_loot_pending)
    perform private.add_loot_pending(p_attacker, array[0, 0, 10 * v_sent, 10 * v_sent]::bigint[]);
  end if;

  return query select v_id, v_ends, v_trackers::smallint, v_scouts::smallint, v_voucher is not null;
end;
$$;

comment on function public.begin_scout(uuid, uuid, smallint, bigint) is
  'Zwiad na gracza (#28): Chata tropicieli, S1 i zwiadowcy z zamku atakującego na serwerze, cel tylko z private.scout_target_open (ADR 0162), naraz jedna misja, 30 na dobę; wynik z seeda serwera, zasięg rośnie z poziomem budynku (#392); talon z reklamy (ADR 0144) daje pewny sukces i zwrot kosztu. Tylko dla service_role (Edge Function scout).';
revoke all on function public.begin_scout(uuid, uuid, smallint, bigint) from public, anon, authenticated;
grant execute on function public.begin_scout(uuid, uuid, smallint, bigint) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Zamki z nadmiarowymi budynkami zwiadu: rozbiórka i zwrot kosztu
-- ---------------------------------------------------------------------------------------------

-- Z każdego rodzaju zostaje budynek o najwyższym poziomie (remis: najniższe id). Zlecenia budowy nadmiarowych znikają,
-- a szkolenie z nich przechodzi na koniec kolejki budynku, który zostaje. Zwrot to wszystko, co gracz za nie zapłacił
-- (`private.build_paid`, także zlecenia w toku), w listach ważnych rok, bo odbiór w liście nie przepada przy pełnym
-- magazynie; MAIL_RES_MAX = 5000 i MAIL_GOLD_MAX = 500 na list, więc większy zwrot idzie w kilku.
-- `updated_at` zostaje: od niego serwer liczy czas produkcji do następnego zapisu, a telefon liczy go od stanu w zapisie.
-- Nowa rewizja każe telefonowi pobrać zamek z serwera.
-- Woła się ją z wyłączonymi wyzwalaczami zamku (blok niżej); zwraca liczbę zmienionych zamków. Ponowne wołanie nic nie zmienia.
create function private.remove_extra_scout_buildings()
returns integer
language plpgsql
volatile
security invoker
set search_path = ''
as $$
declare
  r record;
  v jsonb;
  v_drop bigint[];
  v_house bigint;
  v_refund bigint[];
  v_part integer[];
  v_count integer := 0;
begin
  for r in select c.player_id, c.data from public.castles c
      where exists (select 1 from private.castle_levels(c.data) b where b.kind in (22, 31) group by b.kind having count(*) > 1)
      for update loop
    v := r.data;
    select array_agg(x.id) filter (where x.rn > 1), min(x.id) filter (where x.rn = 1 and x.kind = 22)
    into v_drop, v_house
    from (select b.id, b.kind, row_number() over (partition by b.kind order by b.level desc, b.id) as rn
      from private.castle_levels(v) b where b.kind in (22, 31)) x;
    select array[coalesce(sum(p.c[1]), 0), coalesce(sum(p.c[2]), 0), coalesce(sum(p.c[3]), 0), coalesce(sum(p.c[4]), 0)]::bigint[]
    into v_refund
    from (select private.build_cost(d.kind, d.level) as c
      from (select distinct q.id, q.kind, q.level from private.build_paid(v) q where q.id = any (v_drop)) d) p;

    v := jsonb_set(v, '{grid,buildings}', (
      select jsonb_agg(x.e order by x.ord)
      from jsonb_array_elements(v -> 'grid' -> 'buildings') with ordinality as x(e, ord)
      where case when jsonb_typeof(x.e) = 'array' then private.json_int(x.e -> 0, 1, 2147483647) end is null
        or private.json_int(x.e -> 0, 1, 2147483647) <> all (v_drop)));
    if jsonb_typeof(v -> 'queue' -> 'orders') = 'array' then
      v := jsonb_set(v, '{queue,orders}', coalesce((
        select jsonb_agg(x.e order by x.ord)
        from jsonb_array_elements(v -> 'queue' -> 'orders') with ordinality as x(e, ord)
        where coalesce(private.json_int(x.e -> 'building_id', 1, 2147483647), 0) <> all (v_drop)), '[]'::jsonb));
    end if;
    -- szkolą tylko Stanice zwiadu; start_ms = -1 to zlecenie, które czeka (Recruitment.save_data)
    if jsonb_typeof(v -> 'recruitment' -> 'orders') = 'array' and v_house is not null then
      v := jsonb_set(v, '{recruitment,orders}', coalesce((
        select jsonb_agg(case when x.moved then x.e || jsonb_build_object('building_id', v_house, 'start_ms', -1) else x.e end
          order by x.moved, x.ord)
        from (select o.e, o.ord,
            coalesce(private.json_int(o.e -> 'building_id', 1, 2147483647), 0) = any (v_drop) as moved
          from jsonb_array_elements(v -> 'recruitment' -> 'orders') with ordinality as o(e, ord)) x), '[]'::jsonb));
    end if;
    update public.castles c set data = v, revision = c.revision + 1 where c.player_id = r.player_id;

    while v_refund[1] + v_refund[2] + v_refund[3] + v_refund[4] > 0 loop
      v_part := array[least(v_refund[1], 5000), least(v_refund[2], 5000), least(v_refund[3], 5000), least(v_refund[4], 500)]::integer[];
      insert into public.mail_messages (recipient_id, batch_id, title, body, title_en, body_en, reward, expires_at)
      values (r.player_id, gen_random_uuid(), 'Zwrot za budynki zwiadu',
        'W zamku stoi odtąd najwyżej jedna Stanica zwiadu i jedna Wieża ogniowa. Nadmiarowe budynki rozebraliśmy, a ich koszt wraca w tym liście.',
        'Scout buildings refund',
        'A castle now holds at most one Scouts'' outpost and one Beacon tower. We took down the extra ones and return their cost in this letter.',
        v_part, now() + interval '365 days');
      for i in 1 .. 4 loop
        v_refund[i] := v_refund[i] - v_part[i];
      end loop;
    end loop;
    v_count := v_count + 1;
  end loop;
  return v_count;
end;
$$;
comment on function private.remove_extra_scout_buildings() is
  'Jednorazowo z migracji (#392): rozbiera nadmiarowe Stanice zwiadu i Wieże ogniowe, a koszt oddaje w poczcie. Nikt z zewnątrz jej nie woła.';
revoke all on function private.remove_extra_scout_buildings() from public, anon, authenticated, service_role;

-- Jeden blok to jedna transakcja: `alter table` trzyma blokadę, więc żaden zapis gracza nie wejdzie bez wyzwalaczy.
do $$
begin
  alter table public.castles disable trigger user;
  perform private.remove_extra_scout_buildings();
  alter table public.castles enable trigger user;
end;
$$;
