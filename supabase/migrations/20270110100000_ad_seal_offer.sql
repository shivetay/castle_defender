-- Własna oferta pieczęci reklamy (#33, ADR 0128).
-- Pieczęć pod portretem władcy („wesprzyj twórcę”) brała pierwszą wolną ofertę z katalogu reklam, więc każde jej
-- obejrzenie zużywało limit doby oferty z Targu (np. złota). Od tej migracji pieczęć ma własne oferty: wiersze
-- `shop_offers` z `ad = true` i `seal = true`. Targ ich nie pokazuje (klient filtruje po `seal` z `ad_catalog`),
-- a pieczęć bierze tylko je. Mają własny `daily_limit` i NIE liczą się do łącznego limitu doby AD_DAILY_TOTAL = 15
-- (decyzja właścicielki: osobny limit); oferty Targu też nie liczą reklam z pieczęci.
--
-- KONTRAKT z panelem admina (`castle_defender_admin`): nowa kolumna `seal` (boolean, domyślnie false, tylko przy
-- `ad = true`); panel pokazuje przełącznik „Pieczęć” przy ofercie za reklamę. Zapis jak przy `ad` (RLS admina).

alter table public.shop_offers add column seal boolean not null default false;
alter table public.shop_offers add constraint shop_offers_seal_ad check (not seal or ad);

comment on column public.shop_offers.seal is
  'Oferta pieczęci reklamy pod portretem (#33, ADR 0128): tylko przy ad = true, ukryta w Targu, własny limit doby, '
  'poza łącznym limitem 15 reklam na dobę.';

grant select (seal) on public.shop_offers to authenticated;
grant insert (seal), update (seal) on public.shop_offers to authenticated;

-- Ile nagród za reklamę gracz dostał od początku doby: za ofertę `p_offer` albo łącznie (p_offer null). Łącznie
-- liczą się tylko oferty Targu: reklamy z pieczęci (seal) mają własny limit poza AD_DAILY_TOTAL.
create or replace function private.ads_used_today(p_player uuid, p_offer bigint)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::integer from public.ad_rewards r
  where r.player_id = p_player and r.status = 'granted' and r.granted_at >= private.ad_day_start(now())
    and (r.offer_id = p_offer or (p_offer is null
      and not exists (select 1 from public.shop_offers s where s.id = r.offer_id and s.seal)))
$$;

-- Nonce przed reklamą: jak w `*_ad_rewards.sql`, ale oferta pieczęci nie sprawdza łącznego limitu doby.
create or replace function public.ad_start(p_player uuid, p_offer bigint, p_resource smallint)
returns table (
  nonce uuid,
  expires_at timestamptz,
  used_today integer,
  daily_limit integer,
  total_today integer,
  total_limit integer
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  o public.shop_offers%rowtype;
  v_castle jsonb;
  v_problem text;
  v_used integer;
  v_total integer;
  v_nonce uuid;
  v_resource smallint;
begin
  -- jedno żądanie naraz na gracza (jak claim_offer)
  perform 1 from public.players p where p.id = p_player for update;
  if not found then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  if not private.ads_enabled() then
    raise exception 'ads_disabled' using errcode = 'P0001';
  end if;
  -- sprzątanie: nonce bez nagrody starsze niż doba
  delete from public.ad_rewards r where r.player_id = p_player and r.status <> 'granted'
    and r.created_at < now() - interval '1 day';
  -- PENDING_MAX = 10 nonce bez rozstrzygnięcia z ostatnich 10 minut
  if (select count(*) from public.ad_rewards r where r.player_id = p_player and r.status = 'pending'
      and r.created_at > now() - interval '10 minutes') >= 10 then
    raise exception 'too_many_pending' using errcode = 'P0001';
  end if;
  select c.data into v_castle from public.castles c where c.player_id = p_player;
  if v_castle is null then
    raise exception 'no_castle' using errcode = 'P0001';
  end if;
  select t.* into o from public.shop_offers t
  join public.shop_groups g on g.id = t.group_id
  where t.id = p_offer and t.ad and t.active and t.archived_at is null
    and g.active and g.archived_at is null and (g.starts_at is null or g.starts_at <= now())
    and (g.ends_at is null or g.ends_at > now());
  if not found then
    raise exception 'offer_unavailable' using errcode = 'P0001';
  end if;
  v_used := private.ads_used_today(p_player, o.id);
  if v_used >= o.daily_limit then
    raise exception 'daily_limit' using errcode = 'P0001';
  end if;
  -- AD_DAILY_TOTAL = 15, bez ofert pieczęci (ADR 0128)
  v_total := private.ads_used_today(p_player, null);
  if not o.seal and v_total >= 15 then
    raise exception 'total_limit' using errcode = 'P0001';
  end if;
  -- ×2: surowiec z oferty albo wybór gracza (0..2)
  if o.kind = 4 then
    v_resource := coalesce(o.resource, p_resource);
    if v_resource is null or v_resource not between 0 and 2 then
      raise exception 'bad_resource' using errcode = 'P0001';
    end if;
  end if;
  v_problem := private.ad_offer_problem(p_player, o, v_castle);
  if v_problem is not null then
    raise exception '%', v_problem using errcode = 'P0001';
  end if;
  insert into public.ad_rewards (player_id, offer_id, resource) values (p_player, o.id, v_resource)
  returning ad_rewards.nonce into v_nonce;
  -- NONCE_TTL = 60 minut
  return query select v_nonce, now() + interval '60 minutes', v_used, o.daily_limit, v_total, 15;
end;
$$;

-- Nagroda po SSV: jak w `*_ad_rewards.sql`, ale oferta pieczęci nie sprawdza łącznego limitu doby.
create or replace function public.ad_grant(p_player uuid, p_nonce uuid, p_transaction text)
returns table (status text, reason text)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  r public.ad_rewards%rowtype;
  o public.shop_offers%rowtype;
  v_castle jsonb;
  v_reason text;
  v_room bigint[];
  v_delta bigint[] := array[0, 0, 0, 0];
  v_amount integer;
  v_bundle integer[];
  v_minutes integer;
  v_resource smallint;
  v_end timestamptz;
  v_claim bigint;
  v_at timestamptz := now();
begin
  if p_transaction is null or char_length(p_transaction) not between 1 and 128 then
    return query select 'unknown'::text, 'bad_transaction'::text;
    return;
  end if;
  if exists (select 1 from public.ad_rewards x where x.transaction_id = p_transaction) then
    return query select 'duplicate'::text, null::text;
    return;
  end if;
  perform 1 from public.players p where p.id = p_player for update;
  if not found then
    return query select 'unknown'::text, 'player_not_found'::text;
    return;
  end if;
  select x.* into r from public.ad_rewards x where x.nonce = p_nonce and x.player_id = p_player for update;
  if not found then
    return query select 'unknown'::text, 'nonce_not_found'::text;
    return;
  end if;
  if r.status <> 'pending' then
    return query select 'duplicate'::text, null::text;
    return;
  end if;
  select t.* into o from public.shop_offers t where t.id = r.offer_id;
  select c.data into v_castle from public.castles c where c.player_id = p_player;
  -- NONCE_TTL = 60 minut
  if r.created_at < v_at - interval '60 minutes' then
    v_reason := 'expired';
  elsif v_castle is null then
    v_reason := 'no_castle';
  elsif private.ads_used_today(p_player, o.id) >= o.daily_limit then
    v_reason := 'daily_limit';
  -- AD_DAILY_TOTAL = 15, bez ofert pieczęci (ADR 0128)
  elsif not o.seal and private.ads_used_today(p_player, null) >= 15 then
    v_reason := 'total_limit';
  else
    v_reason := private.ad_offer_problem(p_player, o, v_castle);
  end if;
  if v_reason is not null then
    update public.ad_rewards x set status = 'rejected', reason = v_reason, transaction_id = p_transaction
    where x.id = r.id;
    return query select 'rejected'::text, v_reason;
    return;
  end if;

  v_room := private.castle_room(p_player, v_castle);
  if o.kind = 0 then
    -- surowiec przycięty do miejsca w magazynie (złoto bez granicy)
    v_amount := least(o.amount::bigint, v_room[o.resource + 1])::integer;
    v_delta[o.resource + 1] := v_amount;
    insert into public.shop_claims (player_id, offer_id, claimed_at, resource, amount, kind)
    values (p_player, o.id, v_at, o.resource, v_amount, 0) returning id into v_claim;
    perform private.add_loot_pending(p_player, v_delta);
  elsif o.kind = 1 then
    v_bundle := array[least(o.bundle[1], v_room[1]), least(o.bundle[2], v_room[2]), least(o.bundle[3], v_room[3]),
      o.bundle[4]]::integer[];
    v_delta := v_bundle::bigint[];
    insert into public.shop_claims (player_id, offer_id, claimed_at, kind, bundle)
    values (p_player, o.id, v_at, 1, v_bundle) returning id into v_claim;
    perform private.add_loot_pending(p_player, v_delta);
  elsif o.kind in (2, 3) then
    v_minutes := case when o.kind = 2 then o.build_minutes
      else private.ad_build_minutes(p_player, o.build_percent, o.build_minutes) end;
    insert into public.shop_claims (player_id, offer_id, claimed_at, kind, build_minutes)
    values (p_player, o.id, v_at, o.kind, v_minutes) returning id into v_claim;
    perform private.add_build_bonus(p_player, v_minutes::bigint * 60 * 1000);
  else
    v_resource := coalesce(o.resource, r.resource);
    -- okno w toku przedłuża się od końca, inaczej nowe okno od teraz
    update public.castle_boosts b set ends_at = b.ends_at + make_interval(mins => o.boost_minutes)
    where b.id = (select b2.id from public.castle_boosts b2 where b2.player_id = p_player
      and b2.resource = v_resource and b2.ends_at > v_at order by b2.ends_at desc limit 1)
    returning b.ends_at into v_end;
    if v_end is null then
      insert into public.castle_boosts (player_id, resource, starts_at, ends_at)
      values (p_player, v_resource, v_at, v_at + make_interval(mins => o.boost_minutes));
    end if;
    insert into public.shop_claims (player_id, offer_id, claimed_at, kind, resource, boost_minutes)
    values (p_player, o.id, v_at, 4, v_resource, o.boost_minutes) returning id into v_claim;
  end if;

  update public.ad_rewards x set status = 'granted', granted_at = v_at, transaction_id = p_transaction,
    claim_id = v_claim, resource = coalesce(v_resource, x.resource),
    reward = (array['resource', 'bundle', 'build', 'build', 'boost'])[o.kind + 1]
  where x.id = r.id;
  return query select 'granted'::text, null::text;
end;
$$;

-- Katalog reklam: nowa kolumna `seal`, a `total_today` liczy tylko reklamy Targu (jak ads_used_today).
drop function public.ad_catalog();

create function public.ad_catalog()
returns table (
  group_id bigint,
  group_name text,
  sort_order integer,
  group_icon text,
  offer_id bigint,
  slot smallint,
  name text,
  icon text,
  kind smallint,
  resource smallint,
  amount integer,
  bundle integer[],
  build_minutes integer,
  build_percent smallint,
  boost_minutes integer,
  daily_limit integer,
  used_today integer,
  total_today integer,
  total_limit integer,
  day_ends_at timestamptz,
  server_now timestamptz,
  group_name_en text,
  name_en text,
  seal boolean
)
language sql
stable
security invoker
set search_path = ''
as $$
  with day as (
    select date_trunc('day', now() at time zone 'Europe/Warsaw') at time zone 'Europe/Warsaw' as start_at
  ), mine as (
    select r.offer_id from public.ad_rewards r, day
    where r.player_id = (select auth.uid()) and r.status = 'granted' and r.granted_at >= day.start_at
  )
  select g.id, g.name, g.sort_order, g.icon, o.id, o.slot, o.name, o.icon, o.kind, o.resource, o.amount, o.bundle,
    o.build_minutes, o.build_percent, o.boost_minutes, o.daily_limit,
    (select count(*)::integer from mine m where m.offer_id = o.id),
    (select count(*)::integer from mine m
      where not exists (select 1 from public.shop_offers s where s.id = m.offer_id and s.seal)),
    -- AD_DAILY_TOTAL = 15
    15,
    ((select day.start_at from day) at time zone 'Europe/Warsaw' + interval '1 day') at time zone 'Europe/Warsaw',
    now(), g.name_en, o.name_en, o.seal
  from public.shop_groups g
  join public.shop_offers o on o.group_id = g.id
  where g.active and g.archived_at is null and (g.starts_at is null or g.starts_at <= now())
    and (g.ends_at is null or g.ends_at > now())
    and o.ad and o.active and o.archived_at is null
  order by g.sort_order, g.id, o.slot
$$;

comment on function public.ad_catalog() is
  'Oferty za reklamę z nagrodą (#33): widoczne oferty z ad = true, liczniki doby gracza (oferta i łącznie bez pieczęci), koniec doby Europe/Warsaw, nazwy po angielsku (#451) i znacznik pieczęci (ADR 0128).';
revoke all on function public.ad_catalog() from public, anon, authenticated;
grant execute on function public.ad_catalog() to authenticated;
