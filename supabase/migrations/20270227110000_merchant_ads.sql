-- Wóz kupca: oferty za reklamę (ADR 0174, zmienia ADR 0120).
--
-- Oferta w grupie wozu może mieć `ad = true` zamiast ceny w złocie (panel admina, zakładka Wóz). Nagrodę daje ta sama
-- droga co w Targu: nonce z `ad_start`, SSV AdMob, `ad_grant`. Różnice wobec reklam Targu:
--  * nonce tylko w czasie wizyty, a nagroda raz na wizytę (odbiór w `shop_claims`, wspólny z zakupem za złoto);
--  * bez limitu doby oferty i poza łącznym limitem doby (jak pieczęć, ADR 0128);
--  * `ad_catalog` ich nie podaje, więc Targ (także w starszej grze) ich nie pokazuje;
--  * `merchant_catalog` podaje je tylko z `p_ads = true`: starsza gra woła bez argumentu i nie zobaczy oferty,
--    którą wzięłaby za darmową.
--
-- Uprawnienia: bez nowych tabel i kolumn. `ad_start` i `ad_grant` dalej tylko dla service_role, `merchant_catalog`
-- dla authenticated (security invoker, RLS gracza).
--
-- KONTRAKT z panelem admina: oferta wozu za reklamę to `ad = true`, `daily_limit = 1` (wymaga go CHECK, w wozie się
-- nie liczy), `cooldown_minutes = null`, `price_gold = null`, rodzaj 0, 1 albo 2. Błędy: `merchant_ad_kind`,
-- `merchant_no_seal`. Panel zmienia się po tej migracji, a oferty przełącza się po wydaniu gry.

-- Jak w `*_shop_cosmetics.sql`, ale wóz przyjmuje reklamy: surowiec, pakiet i skrócenie budowy, bez pieczęci.
create or replace function private.shop_offer_merchant_check()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_merchant boolean;
begin
  select g.merchant into v_merchant from public.shop_groups g where g.id = new.group_id;
  if coalesce(v_merchant, false) and new.ad and new.kind not in (0, 1, 2) then
    raise exception 'merchant_ad_kind' using errcode = 'P0001';
  end if;
  if coalesce(v_merchant, false) and new.seal then
    raise exception 'merchant_no_seal' using errcode = 'P0001';
  end if;
  if not coalesce(v_merchant, false) and new.kind not in (5, 8) and new.price_gold is not null then
    raise exception 'price_merchant_only' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

drop trigger shop_offers_merchant on public.shop_offers;
create trigger shop_offers_merchant before insert or update of group_id, ad, seal, kind, price_gold on public.shop_offers
  for each row execute function private.shop_offer_merchant_check();

-- Jak w `*_ad_scout_and_guard.sql`; łącznie (p_offer null) nie liczą się też reklamy z wozu kupca.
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
      and not exists (select 1 from public.shop_offers s join public.shop_groups g on g.id = s.group_id
        where s.id = r.offer_id and (s.seal or s.kind in (6, 7) or g.merchant))))
$$;

-- Nonce: jak w `*_ad_settings.sql`, plus oferta wozu.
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
  v_total_limit integer;
  v_nonce uuid;
  v_resource smallint;
  v_merchant boolean;
  v_visit_start timestamptz;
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
    and g.active and g.archived_at is null
    and (g.merchant or ((g.starts_at is null or g.starts_at <= now()) and (g.ends_at is null or g.ends_at > now())));
  if not found then
    raise exception 'offer_unavailable' using errcode = 'P0001';
  end if;
  select g.merchant into v_merchant from public.shop_groups g where g.id = o.group_id;
  if v_merchant then
    -- wóz kupca (ADR 0174): tylko w czasie wizyty i raz na wizytę, jak w claim_offer; bez limitów doby
    select v.starts_at into v_visit_start from private.merchant_visit() v;
    if v_visit_start is null then
      raise exception 'offer_unavailable' using errcode = 'P0001';
    end if;
    if exists (select 1 from public.shop_claims sc where sc.player_id = p_player and sc.offer_id = o.id
        and sc.claimed_at >= v_visit_start) then
      raise exception 'bought' using errcode = 'P0001';
    end if;
  end if;
  v_used := private.ads_used_today(p_player, o.id);
  if not v_merchant and v_used >= o.daily_limit then
    raise exception 'daily_limit' using errcode = 'P0001';
  end if;
  -- łączny limit z panelu (ADR 0151), bez ofert pieczęci (ADR 0128), talonu i ochrony (ADR 0144) i wozu (ADR 0174)
  v_total_limit := coalesce((select s.daily_total_limit from public.ad_settings s), 30);
  v_total := private.ads_used_today(p_player, null);
  if not v_merchant and not o.seal and o.kind not in (6, 7) and v_total >= v_total_limit then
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
  return query select v_nonce, now() + interval '60 minutes', v_used, o.daily_limit, v_total, v_total_limit;
end;
$$;

-- Nagroda po SSV: jak w `*_ad_settings.sql`, plus oferta wozu.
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
  v_merchant boolean;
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
  select g.merchant into v_merchant from public.shop_groups g where g.id = o.group_id;
  select c.data into v_castle from public.castles c where c.player_id = p_player;
  -- NONCE_TTL = 60 minut
  if r.created_at < v_at - interval '60 minutes' then
    v_reason := 'expired';
  elsif v_castle is null then
    v_reason := 'no_castle';
  -- wóz kupca (ADR 0174): raz na wizytę, od jej początku. Reklama obejrzana po odjeździe wozu (nonce z wizyty) nagrodę
  -- dostaje, ale tylko jedną: wtedy liczą się odbiory od nonce, bo wcześniejsze sprawdził ad_start.
  elsif v_merchant and exists (select 1 from public.shop_claims sc where sc.player_id = p_player and sc.offer_id = o.id
      and sc.claimed_at >= least(r.created_at, (select v.starts_at from private.merchant_visit() v))) then
    v_reason := 'bought';
  elsif not v_merchant and private.ads_used_today(p_player, o.id) >= o.daily_limit then
    v_reason := 'daily_limit';
  -- łączny limit z panelu (ADR 0151), bez ofert pieczęci (ADR 0128), talonu i ochrony (ADR 0144) i wozu (ADR 0174)
  elsif not v_merchant and not o.seal and o.kind not in (6, 7) and private.ads_used_today(p_player, null)
      >= coalesce((select s.daily_total_limit from public.ad_settings s), 30) then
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
  elsif o.kind = 4 then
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
  -- kind 6 (talon) i 7 (ochrona): nic więcej, warunek sprawdził private.ad_offer_problem

  update public.ad_rewards x set status = 'granted', granted_at = v_at, transaction_id = p_transaction,
    claim_id = v_claim, resource = coalesce(v_resource, x.resource),
    reward = (array['resource', 'bundle', 'build', 'build', 'boost', null, 'voucher', 'guard'])[o.kind + 1]
  where x.id = r.id;
  return query select 'granted'::text, null::text;
end;
$$;

-- Katalog reklam Targu: jak w `*_ad_settings.sql`, bez grupy wozu (także w łącznym liczniku doby).
create or replace function public.ad_catalog()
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
  seal boolean,
  voucher_ready boolean,
  guard_ends_at timestamptz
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
      where not exists (select 1 from public.shop_offers s where s.id = m.offer_id and (s.seal or s.kind in (6, 7)
        or exists (select 1 from public.shop_groups w where w.id = s.group_id and w.merchant)))),
    coalesce((select s.daily_total_limit from public.ad_settings s), 30),
    ((select day.start_at from day) at time zone 'Europe/Warsaw' + interval '1 day') at time zone 'Europe/Warsaw',
    now(), g.name_en, o.name_en, o.seal,
    -- niezużyty talon na zwiad (kind 6) i koniec trwającej ochrony magazynu (kind 7, GUARD_HOURS = 8)
    exists (select 1 from public.ad_rewards r join public.shop_offers s on s.id = r.offer_id
      where r.player_id = (select auth.uid()) and r.status = 'granted' and r.used_at is null and s.kind = 6),
    (select max(r.granted_at) + interval '8 hours' from public.ad_rewards r join public.shop_offers s on s.id = r.offer_id
      where r.player_id = (select auth.uid()) and r.status = 'granted' and s.kind = 7
        and r.granted_at > now() - interval '8 hours')
  from public.shop_groups g
  join public.shop_offers o on o.group_id = g.id
  where g.active and g.archived_at is null and (g.starts_at is null or g.starts_at <= now())
    and (g.ends_at is null or g.ends_at > now())
    and not g.merchant and o.ad and o.active and o.archived_at is null
  order by g.sort_order, g.id, o.slot
$$;

-- Katalog wozu: jak w `*_merchant_wagon.sql`, plus `ad` i argument `p_ads`.
drop function public.merchant_catalog();

create function public.merchant_catalog(p_ads boolean default false)
returns table (
  group_id bigint,
  group_name text,
  offer_id bigint,
  slot smallint,
  name text,
  resource smallint,
  amount integer,
  kind smallint,
  bundle integer[],
  build_minutes integer,
  group_icon text,
  icon text,
  general smallint,
  price_gold integer,
  group_name_en text,
  name_en text,
  bought boolean,
  visit_ends_at timestamptz,
  server_now timestamptz,
  ad boolean
)
language sql
stable
security invoker
set search_path = ''
as $$
  with visit as (
    select f.starts_at, f.ends_at from public.feature_flags f
    where f.key = 'offer.merchant_wagon' and f.enabled and f.starts_at is not null and f.ends_at is not null
      and f.starts_at <= now() and f.ends_at >= now()
  )
  select g.id, g.name, o.id, o.slot, o.name, o.resource, o.amount, o.kind, o.bundle, o.build_minutes, g.icon, o.icon,
    o.general, o.price_gold, g.name_en, o.name_en,
    exists (select 1 from public.shop_claims sc where sc.offer_id = o.id and sc.player_id = (select auth.uid())
      and sc.claimed_at >= v.starts_at),
    v.ends_at, now(), o.ad
  from visit v
  cross join public.shop_groups g
  join public.shop_offers o on o.group_id = g.id
  where g.merchant and g.active and g.archived_at is null and o.active and o.archived_at is null
    and (p_ads or not o.ad)
  order by o.slot
$$;

comment on function public.merchant_catalog(boolean) is
  'Wóz kupca (#268, ADR 0120, 0174): oferty grupy wozu tylko w czasie wizyty (flaga offer.merchant_wagon z oknem od–do), z ceną w złocie albo za reklamę (ad, tylko przy p_ads = true), znacznikiem odbioru w tej wizycie, końcem wizyty i czasem serwera.';
revoke all on function public.merchant_catalog(boolean) from public, anon, authenticated;
grant execute on function public.merchant_catalog(boolean) to authenticated;
