-- Łączny limit reklam z nagrodą na dobę ustawiany w panelu admina (ADR 0151, zmienia ADR 0149).
-- Jeden wiersz globalnych ustawień: gracz go czyta (ad_catalog to security invoker), admin
-- (app_metadata.role = admin) zmienia tylko liczbę, w zakresie 1–100. Wiersza nikt nie dodaje ani nie usuwa.
-- Dane gracza: żadne (`updated_by` to uuid admina, gracz go nie czyta). Testy: ad_settings_test.sql.
-- Limit doby oferty (`daily_limit`) oraz wyjątki (pieczęć, talon, ochrona) bez zmian.

create table public.ad_settings (
  id boolean primary key default true,
  daily_total_limit integer not null default 30,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  constraint ad_settings_one_row check (id),
  constraint ad_settings_total_range check (daily_total_limit between 1 and 100)
);

comment on table public.ad_settings is
  'Globalne ustawienia reklam z nagrodą (ADR 0151). Zmienia tylko admin, gracz czyta.';

insert into public.ad_settings default values;

create function private.ad_settings_touch()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  new.updated_by := auth.uid();
  return new;
end;
$$;

revoke all on function private.ad_settings_touch() from public, anon, authenticated;

create trigger ad_settings_touch before update on public.ad_settings
  for each row execute function private.ad_settings_touch();

alter table public.ad_settings enable row level security;

revoke all on public.ad_settings from public, anon, authenticated, service_role;
grant select (id, daily_total_limit, updated_at) on public.ad_settings to authenticated;
grant update (daily_total_limit) on public.ad_settings to authenticated;
grant select on public.ad_settings to service_role;

create policy "ad_settings: gracz czyta" on public.ad_settings
  for select to authenticated
  using (true);
create policy "ad_settings: admin zmienia" on public.ad_settings
  for update to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

-- `create or replace` z tą samą sygnaturą zostawia uprawnienia i komentarze funkcji.

-- Nonce przed reklamą: jak w `*_ad_daily_total_30.sql`, łączny limit z `ad_settings`.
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
  -- łączny limit z panelu (ADR 0151), bez ofert pieczęci (ADR 0128), talonu i ochrony (ADR 0144)
  v_total_limit := coalesce((select s.daily_total_limit from public.ad_settings s), 30);
  v_total := private.ads_used_today(p_player, null);
  if not o.seal and o.kind not in (6, 7) and v_total >= v_total_limit then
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

-- Nagroda po SSV: jak w `*_ad_seal_offer.sql`; talon i ochrona bez łącznego limitu doby i bez kopii w shop_claims:
-- stanem nagrody jest sam wiersz ad_rewards (talon do `used_at`, ochrona GUARD_HOURS = 8 od `granted_at`, ADR 0144).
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
  -- łączny limit z panelu (ADR 0151), bez ofert pieczęci (ADR 0128), talonu i ochrony (ADR 0144)
  elsif not o.seal and o.kind not in (6, 7) and private.ads_used_today(p_player, null)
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

-- Katalog reklam: jak w `*_ad_scout_and_guard.sql`, łączny limit z `ad_settings`.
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
      where not exists (select 1 from public.shop_offers s where s.id = m.offer_id and (s.seal or s.kind in (6, 7)))),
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
    and o.ad and o.active and o.archived_at is null
  order by g.sort_order, g.id, o.slot
$$;
