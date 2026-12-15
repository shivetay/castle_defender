-- Zwiadowany gracz zostaje w celach Wyprawy, a zwiad idzie tylko na gracza, którego można zaatakować (ADR 0162).
--
-- - `private.scout_target_open`: cel zwiadu to cel, którego start ataku teraz przyjmie: z `private.match_candidates`
--   i w zasięgu `private.match_reach` (ADR 0154) albo napastnik z otwartym Odwetem (#41, ADR 0105).
-- - `begin_scout` odrzuca inny cel jako `target_out_of_range` (starsze wersje gry znają ten kod), zanim powstanie misja
--   i zużyje się talon. Reszta ciała jak w `20270121100000_ad_scout_and_guard.sql`.
-- - `match_targets` daje pierwszą kartę graczowi z ostatniej misji zwiadu, ale tylko gdy i tak jest wśród dostępnych
--   celów z zasięgu: zwiad nie omija tarczy, 24 h od ataku, epoki ani Elo. Reszta ciała jak w
--   `20270206100000_match_nearest_elo.sql`. Misje znikają po 7 dniach (ADR 0039), więc najdłużej tyle trwa pierwsza karta.
-- pgTAP: `supabase/tests/database/scouted_target_test.sql`.

create function private.scout_target_open(p_attacker uuid, p_defender uuid)
returns boolean
language sql
stable
set search_path = ''
as $$
  select exists (
      select 1 from private.match_candidates(p_attacker) c
      where c.id = p_defender and c.gap <= private.match_reach(p_attacker)
    )
    -- Odwet (jak private.revenge_target): omija tarczę i Elo, każdy atak raz, jeden Odwet na 24 h
    or (private.revenge_wait_s(p_attacker) = 0 and exists (
      select 1 from public.attacks a
      where a.defender_id = p_attacker and a.attacker_id = p_defender
        and private.revenge_open(a, p_attacker)
        and not exists (select 1 from public.attacks r where r.revenge_of = a.id)
    ))
$$;

comment on function private.scout_target_open(uuid, uuid) is
  'Czy p_attacker może teraz wysłać zwiad na p_defender (ADR 0162): cel doboru w zasięgu Elo (ADR 0154) albo napastnik z otwartym Odwetem (#41). Tylko dla service_role.';
revoke all on function private.scout_target_open(uuid, uuid) from public, anon, authenticated;
grant execute on function private.scout_target_open(uuid, uuid) to service_role;

create or replace function public.match_targets(p_attacker uuid)
returns table (
  player_id uuid,
  nickname text,
  castle_name text,
  ruler text,
  age smallint,
  rating integer,
  map_seed bigint,
  footprint jsonb,
  loot integer[],
  strength integer,
  showcase jsonb
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  w timestamptz;
  n integer;
  v_scouted uuid;
begin
  if p_attacker is null then
    return;
  end if;
  -- limit sprawdzany przed zapisem: odrzucone szukanie niczego nie zmienia, więc nie zależy od tego,
  -- czy wyjątek cofnie transakcję (licznik zostaje na 20 do końca okna)
  select t.window_start, t.searches into w, n
  from private.target_searches t where t.player_id = p_attacker for update;
  if found and w >= now() - interval '10 minutes' and n >= 20 then
    raise exception 'rate_limited' using errcode = 'P0001';
  end if;
  insert into private.target_searches as t (player_id, window_start, searches)
  values (p_attacker, now(), 1)
  on conflict (player_id) do update set
    window_start = case when t.window_start < now() - interval '10 minutes' then now() else t.window_start end,
    searches = case when t.window_start < now() - interval '10 minutes' then 1 else t.searches + 1 end;

  -- ADR 0162: ostatnio zwiadowany gracz ma pierwszą kartę; następny zwiad na gracza go zastępuje
  select m.defender_id into v_scouted from private.scout_missions m
  where m.attacker_id = p_attacker
  order by m.started_at desc
  limit 1;

  return query
  with picked as (
    -- ADR 0154: cele z ±100 losowo i pierwsze, potem najbliższe Elo (remis losowo), tylko z zasięgu
    select c.id, row_number() over (
      order by case when c.id = v_scouted then 0 else 1 end, case when c.gap <= 100 then 0 else c.gap end, random()) as ord
    from private.match_candidates(p_attacker) c
    where c.gap <= private.match_reach(p_attacker)
    order by ord
    limit 3
  )
  select k.* from picked x cross join lateral private.target_card(x.id) k order by x.ord;
end;
$$;

comment on function public.match_targets(uuid) is
  'Dobór przeciwnika (#24): do 3 graczy z private.match_candidates w zasięgu private.match_reach; pierwszy jest ostatnio zwiadowany gracz (ADR 0162), potem losowo z Elo obrony ±100 od Elo ataku (#811), reszta o najbliższym Elo (ADR 0154); najwyżej 20 wywołań na 10 minut; karta: private.target_card. Tylko dla service_role (Edge Function find_targets).';
revoke all on function public.match_targets(uuid) from public, anon, authenticated;
grant execute on function public.match_targets(uuid) to service_role;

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
  if not exists (select 1 from private.castle_buildings(v_own) b where b.kind = 22 and b.level >= 1) then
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
  v_full := least((array[20, 35, 50])[p_duration + 1] + 5 * least(v_sent - 1, 4) + case when v_s3 then 10 else 0 end, 80);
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
  'Zwiad na gracza (#28): Chata tropicieli, S1 i zwiadowcy z zamku atakującego na serwerze, cel tylko z private.scout_target_open (ADR 0162), naraz jedna misja, 30 na dobę; wynik z seeda serwera; talon z reklamy (ADR 0144) daje pewny sukces i zwrot kosztu. Tylko dla service_role (Edge Function scout).';
revoke all on function public.begin_scout(uuid, uuid, smallint, bigint) from public, anon, authenticated;
grant execute on function public.begin_scout(uuid, uuid, smallint, bigint) to service_role;
