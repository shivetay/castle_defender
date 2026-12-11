-- #44: nagrody za reklamy w PvP, na razie dwie (ADR 0142): talon na zwiad (#636) i ochrona magazynu (#638).
--
-- Obie to oferty za reklamę z nowym rodzajem (`shop_offers.kind`, ShopNet.Kind) i tą samą drogą co reszta reklam
-- (Edge Function `ad_reward`: `ad_start` → reklama → SSV → `ad_grant`, ADR 0074):
-- - kind 6 talon na zwiad: następny zwiad na gracza wysłany zwykłą drogą (Edge Function `scout` →
--   `public.begin_scout`) zużywa talon na serwerze: pewny sukces (bez strat, pełny raport) i zwrot kosztu
--   (SCOUT_COST = [0, 0, 10, 10] na zwiadowcę) przez `castle_loot_pending`. Warunki zwiadu (Stanica, S1, zwiadowcy,
--   cel w zasięgu, jedna misja naraz) zostają. Talon szuka się po wszystkich warunkach, a odrzucona wysyłka cofa się
--   razem z nim, więc zostaje. Najwyżej jeden niezużyty talon naraz (`voucher_waiting`).
-- - kind 7 ochrona magazynu: przez GUARD_HOURS = 8 od przyznania magazyn chroni GUARD_PROTECTED_PERCENT = 60 zapasów
--   zamiast PROTECTED_PERCENT = 50. Stan ochrony obrońcy zapisuje się w ataku przy jego starcie
--   (`attacks.defender_guarded`, wyzwalacz `attacks_guard`), a łup z PvP liczą `end_attack` (łup z telefonu sprawdzony
--   z 50 i przycięty do limitu z 60) i `private.attack_loot` (wynik workera). Atakujący ochrony nie widzi: kolumny
--   nie czyta, a szacowany łup na karcie celu (`match_targets`) się nie zmienia. W trakcie ochrony nowa próba to
--   `protection_active`.
-- Stanem obu nagród jest sam wiersz `ad_rewards` (bez kopii w `shop_claims`): talon do zużycia (`used_at`), ochrona
-- od `granted_at`. Obie mają własny limit doby (`daily_limit`: talon 3, ochrona 1) i NIE liczą się do łącznego limitu
-- AD_DAILY_TOTAL = 15 (jak pieczęć, ADR 0128). Targ ich nie pokazuje: klient bierze je z `ad_catalog` po rodzaju,
-- a starszy klient pomija wiersz nieznanego rodzaju (ShopNet._reward_into). Całość zasłania flaga `ads`.
--
-- Uprawnienia: gracz czyta własne wiersze `ad_rewards` (RLS jak dotąd, nowa kolumna `used_at` to jego dane), nic nie
-- zapisuje; talon i ochronę ustawia tylko serwer po SSV. `attacks.defender_guarded` bez uprawnień dla gracza.
-- Dane gracza: tylko czas zużycia talonu w jego wierszu `ad_rewards` (kasuje się z kontem, on delete cascade).
-- pgTAP: `supabase/tests/database/ad_scout_guard_test.sql`.
--
-- KONTRAKT z panelem admina (`castle_defender_admin`): rodzaje 6 i 7 tylko przy `ad = true`, bez pól nagrody
-- (resource, amount, bundle, build_minutes, build_percent, boost_minutes puste), bez `seal`; panel pokazuje je jako
-- „Talon na zwiad” i „Ochrona magazynu” z samym limitem doby. Migracja wstawia obie oferty w grupie „Nagrody PvP”.
-- Migrację wgrywa się PRZED wydaniem klienta z #636/#638: starszy klient pomija nowe rodzaje.

-- ---------------------------------------------------------------------------------------------
-- Oferty: rodzaje 6 i 7
-- ---------------------------------------------------------------------------------------------

alter table public.shop_offers drop constraint shop_offers_kind_check;
alter table public.shop_offers add constraint shop_offers_kind_check check (kind between 0 and 7);

-- KIND 6 talon na zwiad i 7 ochrona magazynu: tylko reklama, bez pól nagrody (stała nagroda z ADR 0142);
-- pozostałe rodzaje jak w `*_shop_general.sql`
alter table public.shop_offers drop constraint shop_offers_reward;
alter table public.shop_offers add constraint shop_offers_reward check (coalesce(
  (kind = 0 and resource is not null and amount is not null and bundle is null and build_minutes is null
    and build_percent is null and boost_minutes is null)
  or (kind = 1 and resource is null and amount is null and build_minutes is null and build_percent is null
    and boost_minutes is null and bundle is not null
    and array_ndims(bundle) = 1 and cardinality(bundle) = 4 and array_position(bundle, null) is null
    and 0 <= all (bundle)
    and (bundle[1] > 0)::integer + (bundle[2] > 0)::integer + (bundle[3] > 0)::integer + (bundle[4] > 0)::integer >= 2)
  or (kind = 2 and resource is null and amount is null and bundle is null and build_percent is null
    and boost_minutes is null and build_minutes >= 5 and (ad or build_minutes <= cooldown_minutes))
  or (kind = 3 and ad and resource is null and amount is null and bundle is null and boost_minutes is null
    and build_percent between 1 and 100 and build_minutes >= 5)
  or (kind = 4 and ad and amount is null and bundle is null and build_minutes is null and build_percent is null
    and boost_minutes >= 5 and (resource is null or resource between 0 and 2))
  or (kind = 5 and not ad and resource is null and amount is null and bundle is null and build_minutes is null
    and build_percent is null and boost_minutes is null and general >= 0 and price_gold >= 1)
  or (kind in (6, 7) and ad and resource is null and amount is null and bundle is null and build_minutes is null
    and build_percent is null and boost_minutes is null), false)
);
-- pieczęć daje nagrodę od razu, a talon i ochrona mają własne miejsca w grze (Wyprawa, Magazyn)
alter table public.shop_offers add constraint shop_offers_pvp_not_seal check (kind not in (6, 7) or not seal);

-- ---------------------------------------------------------------------------------------------
-- Talon: czas zużycia; ochrona: stan obrońcy w ataku
-- ---------------------------------------------------------------------------------------------

alter table public.ad_rewards add column used_at timestamptz;
alter table public.ad_rewards add constraint ad_rewards_used check (used_at is null or status = 'granted');
comment on column public.ad_rewards.used_at is
  'Talon na zwiad (kind 6, #636, ADR 0142): kiedy zwiad go zużył; null: talon czeka. Ustawia tylko begin_scout.';
comment on column public.ad_rewards.reward is
  'Nazwa rodzaju przyznanej nagrody (resource, bundle, build, boost, voucher, guard).';
create index ad_rewards_voucher_idx on public.ad_rewards (player_id) where status = 'granted' and used_at is null;

alter table public.attacks add column defender_guarded boolean not null default false;
comment on column public.attacks.defender_guarded is
  'Ochrona magazynu obrońcy przy starcie ataku (#638, ADR 0142): łup z GUARD_PROTECTED_PERCENT = 60 zamiast 50. Gracz nie czyta.';

-- ---------------------------------------------------------------------------------------------
-- Limity doby i warunki nagrody
-- ---------------------------------------------------------------------------------------------

-- Ile nagród za reklamę gracz dostał od początku doby: za ofertę `p_offer` albo łącznie (p_offer null). Łącznie
-- liczą się tylko oferty Targu: pieczęć (seal), talon na zwiad (kind 6) i ochrona magazynu (kind 7) mają własny
-- limit poza AD_DAILY_TOTAL (ADR 0128, 0142).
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
      and not exists (select 1 from public.shop_offers s where s.id = r.offer_id and (s.seal or s.kind in (6, 7)))))
$$;

-- Koniec trwającej ochrony magazynu gracza (GUARD_HOURS = 8 od przyznania) albo null.
create function private.ad_guard_until(p_player uuid)
returns timestamptz
language sql
stable
security definer
set search_path = ''
as $$
  select max(r.granted_at) + interval '8 hours' from public.ad_rewards r
  join public.shop_offers o on o.id = r.offer_id
  where r.player_id = p_player and r.status = 'granted' and o.kind = 7 and r.granted_at > now() - interval '8 hours'
$$;

-- Czy gracz ma niezużyty talon na zwiad.
create function private.ad_voucher_waiting(p_player uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.ad_rewards r
    join public.shop_offers o on o.id = r.offer_id
    where r.player_id = p_player and r.status = 'granted' and r.used_at is null and o.kind = 6)
$$;

revoke all on function private.ad_guard_until(uuid) from public, anon, authenticated;
revoke all on function private.ad_voucher_waiting(uuid) from public, anon, authenticated;
grant execute on function private.ad_guard_until(uuid), private.ad_voucher_waiting(uuid) to service_role;

-- Powód, dla którego oferta za reklamę nie da teraz nagrody (null: da): budowa dla skróceń, miejsce w magazynie
-- dla surowca i pakietu, niezużyty talon na zwiad i trwająca ochrona magazynu (ADR 0142).
create or replace function private.ad_offer_problem(p_player uuid, o public.shop_offers, p_castle jsonb)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_room bigint[];
begin
  if o.kind in (2, 3) then
    if not private.castle_building_now(p_castle) then
      return 'no_build';
    end if;
  elsif o.kind in (0, 1) then
    v_room := private.castle_room(p_player, p_castle);
    if o.kind = 0 and v_room[o.resource + 1] <= 0 then
      return 'storage_full';
    end if;
    if o.kind = 1 and not exists (select 1 from generate_series(1, 4) i where o.bundle[i] > 0 and v_room[i] > 0) then
      return 'storage_full';
    end if;
  elsif o.kind = 6 then
    -- najwyżej jeden niezużyty talon naraz
    if private.ad_voucher_waiting(p_player) then
      return 'voucher_waiting';
    end if;
  elsif o.kind = 7 then
    if private.ad_guard_until(p_player) is not null then
      return 'protection_active';
    end if;
  end if;
  return null;
end;
$$;

-- Nonce przed reklamą: jak w `*_ad_seal_offer.sql`; talon i ochrona też bez łącznego limitu doby (ADR 0142).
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
  -- AD_DAILY_TOTAL = 15, bez ofert pieczęci (ADR 0128), talonu i ochrony (ADR 0142)
  v_total := private.ads_used_today(p_player, null);
  if not o.seal and o.kind not in (6, 7) and v_total >= 15 then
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

-- Nagroda po SSV: jak w `*_ad_seal_offer.sql`; talon i ochrona bez łącznego limitu doby i bez kopii w shop_claims:
-- stanem nagrody jest sam wiersz ad_rewards (talon do `used_at`, ochrona GUARD_HOURS = 8 od `granted_at`, ADR 0142).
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
  -- AD_DAILY_TOTAL = 15, bez ofert pieczęci (ADR 0128), talonu i ochrony (ADR 0142)
  elsif not o.seal and o.kind not in (6, 7) and private.ads_used_today(p_player, null) >= 15 then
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

-- Katalog reklam: stan nagród PvP gracza (`voucher_ready`, `guard_ends_at`), a `total_today` bez talonu i ochrony
-- (jak ads_used_today). Reszta jak w `*_ad_seal_offer.sql`.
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
    -- AD_DAILY_TOTAL = 15
    15,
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

comment on function public.ad_catalog() is
  'Oferty za reklamę z nagrodą (#33): widoczne oferty z ad = true, liczniki doby gracza (oferta i łącznie bez pieczęci), koniec doby Europe/Warsaw, nazwy po angielsku (#451), znacznik pieczęci (ADR 0128), talon na zwiad i koniec ochrony magazynu (ADR 0142).';
revoke all on function public.ad_catalog() from public, anon, authenticated;
grant execute on function public.ad_catalog() to authenticated;

-- ---------------------------------------------------------------------------------------------
-- Zwiad z talonem (#636). Typ wyniku się zmienia, więc funkcja powstaje od nowa (jak w `*_same_age_matching.sql`,
-- plus talon).
-- ---------------------------------------------------------------------------------------------

drop function public.begin_scout(uuid, uuid, smallint, bigint);

create function public.begin_scout(p_attacker uuid, p_defender uuid, p_duration smallint, p_seed bigint)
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
  v_age smallint;
  d_age smallint;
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
  select p.age into v_age from public.players p where p.id = p_attacker for update;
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

  -- cel: gracz z zamkiem z onboardingu, ta sama epoka (jak dobór przeciwnika, #383)
  select p.age into d_age from public.players p where p.id = p_defender;
  select c.data into v_castle from public.castles c
  where c.player_id = p_defender and char_length(coalesce(c.data -> 'profile' ->> 'castle_name', '')) > 0;
  if d_age is null or v_castle is null then
    raise exception 'target_not_found' using errcode = 'P0001';
  end if;
  if d_age <> v_age then
    raise exception 'target_out_of_range' using errcode = 'P0001';
  end if;
  select coalesce((select d.data from public.defense_layouts d where d.player_id = p_defender), '{}'::jsonb)
  into v_defense;
  select count(*) into v_towers from private.castle_buildings(v_castle) b where b.kind = 31 and b.level >= 1;
  -- talon na zwiad z reklamy (#636, ADR 0142): szukany po wszystkich warunkach, a wyjątek cofa całą wysyłkę, więc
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
  'Zwiad na gracza (#28): Chata tropicieli, S1 i zwiadowcy z zamku atakującego na serwerze, naraz jedna misja, 30 na dobę; wynik z seeda serwera; talon z reklamy (ADR 0142) daje pewny sukces i zwrot kosztu. Tylko dla service_role (Edge Function scout).';
revoke all on function public.begin_scout(uuid, uuid, smallint, bigint) from public, anon, authenticated;
grant execute on function public.begin_scout(uuid, uuid, smallint, bigint) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Łup z ochroną magazynu (#638). Reszta jak w `*_ruler_innate_perks.sql`.
-- ---------------------------------------------------------------------------------------------

create or replace function public.end_attack(p_attacker uuid, p_attack uuid, p_result jsonb, p_loot jsonb,
  p_survivors jsonb)
returns table (
  status text,
  result jsonb,
  loot integer[],
  shield_until timestamptz
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  a public.attacks%rowtype;
  v_won boolean;
  v_percent bigint;
  v_stars jsonb;
  v_loot_pct bigint;
  v_loot integer[] := array[0, 0, 0, 0];
  v_capacity bigint := 0;
  v_sum bigint := 0;
  v_field_cap bigint;
  v_stash bigint;
  v_cap bigint;
  v_protected integer;
  v_squad jsonb;
  v_alive bigint;
  v_count bigint;
  v_shield timestamptz;
  v_mode text := 'off';
  x bigint;
begin
  select * into a from public.attacks t
  where t.id = p_attack and t.attacker_id = p_attacker
  for update;
  if not found then
    raise exception 'attack_not_found' using errcode = 'P0001';
  end if;

  if a.status = 'finished' then
    -- #284: atak w weryfikacji (enforce) nie ma jeszcze skutków ani łupu
    -- #417 (ADR 0022): job po 3 nieudanych próbach (verification = 'failed') bez skutków już nic nie da
    return query select case
        when a.outcome_applied_at is null and a.verification = 'failed' then 'failed'::text
        when a.outcome_applied_at is null then 'verifying'::text
        else a.status end,
      a.result, case when a.outcome_applied_at is null then null::integer[] else a.loot end,
      (select s.until from public.shields s where s.player_id = a.defender_id);
    return;
  end if;
  -- wygasły atak: zapis porzucenia bez wyjątku, żeby się nie cofnął
  if a.status = 'started' and a.started_at < now() - interval '10 minutes' then
    update public.attacks t set status = 'abandoned' where t.id = a.id;
    a.status := 'abandoned';
  end if;
  if a.status <> 'started' then
    return query select a.status, null::jsonb, null::integer[], null::timestamptz;
    return;
  end if;

  -- wynik: dokładnie {won, percent, stars}; STAR_PERCENT = 50
  if p_result is null or jsonb_typeof(p_result) <> 'object'
      or (select count(*) from jsonb_object_keys(p_result)) <> 3
      or jsonb_typeof(p_result -> 'won') is distinct from 'boolean'
      or jsonb_typeof(p_result -> 'stars') is distinct from 'array' then
    raise exception 'bad_result' using errcode = 'P0001';
  end if;
  v_won := (p_result ->> 'won')::boolean;
  v_percent := private.json_int(p_result -> 'percent', 0, 100);
  v_stars := p_result -> 'stars';
  if v_percent is null or jsonb_array_length(v_stars) <> 3
      or jsonb_typeof(v_stars -> 0) <> 'boolean' or jsonb_typeof(v_stars -> 1) <> 'boolean'
      or jsonb_typeof(v_stars -> 2) <> 'boolean'
      or (v_stars ->> 1)::boolean <> (v_percent >= 50)
      or (v_stars ->> 2)::boolean <> v_won then
    raise exception 'bad_result' using errcode = 'P0001';
  end if;

  -- ocaleli: liczba na każdy oddział z armii zapisanej przy starcie
  if p_survivors is null or jsonb_typeof(p_survivors) <> 'array'
      or jsonb_array_length(p_survivors) <> jsonb_array_length(a.attacker_army) then
    raise exception 'bad_survivors' using errcode = 'P0001';
  end if;
  for i in 0 .. jsonb_array_length(a.attacker_army) - 1 loop
    v_squad := a.attacker_army -> i;
    v_count := private.json_int(v_squad -> 1, 0, 10);
    v_alive := private.json_int(p_survivors -> i, 0, coalesce(v_count, 0));
    if v_alive is null then
      raise exception 'bad_survivors' using errcode = 'P0001';
    end if;
    v_capacity := v_capacity + v_alive * private.unit_carry(private.json_int(v_squad -> 0, 0, 1000)::integer);
  end loop;

  -- łup: 4 liczby w kolejności EconomyConfig.Res (drewno, kamień, żywność, złoto)
  if p_loot is null or jsonb_typeof(p_loot) <> 'array' or jsonb_array_length(p_loot) <> 4 then
    raise exception 'bad_loot' using errcode = 'P0001';
  end if;
  -- WIN_LOOT_PERCENT = 50: wygrana liczy łup co najmniej jak przy połowie zniszczeń
  v_loot_pct := case when v_won then greatest(v_percent, 50) else 0 end;
  for i in 0 .. 3 loop
    x := private.json_int(p_loot -> i, 0, 10000000);
    if x is null then
      raise exception 'bad_loot' using errcode = 'P0001';
    end if;
    if a.defender_id is not null then
      v_stash := coalesce(private.json_int(a.castle_snapshot -> 'economy' -> 'amounts' -> i, 0, 10000000), 0);
    elsif i = 3 then
      -- skarbiec zamku-bota (BotRoster): GOLD_BASE = 20, GOLD_STEP = 10
      v_stash := 20 + 10 * a.bot_idx;
    else
      -- STASH_BASE = 1000, STASH_STEP = 500
      v_stash := 1000 + 500 * a.bot_idx;
    end if;
    -- limit z PROTECTED_PERCENT = 50 sprawdza łup z telefonu; ochrona magazynu obrońcy (#638, ADR 0142,
    -- attacks.defender_guarded) liczy go jeszcze raz z GUARD_PROTECTED_PERCENT = 60 i przycina
    foreach v_protected in array (case when a.defender_guarded then array[50, 60] else array[50] end) loop
      -- PROTECTED_PERCENT = 50, LOOT_PERCENT = 20; dzielenie całkowite jak BattleResult.compute_loot
      v_cap := v_stash * (100 - v_protected) / 100 * 20 / 100 * v_loot_pct / 100;
      -- Łupieżca (#32): LOOTER_LOOT_PERCENT = 115 tylko przy ataku na gracza, z perkiem zapisanym przy
      -- zatwierdzeniu planu (attacks.attacker_ruler_perk); dzielenie całkowite jak RulerPerks.pvp_loot
      if a.defender_id is not null and a.attacker_ruler_perk in (1, 8) then
        v_cap := v_cap * 115 / 100;
      end if;
      -- Wódz (#872): WODZ_LOOT_PERCENT = 90 tylko przy ataku na gracza (po Łupieżcy, przed Kupiecką), z władcą zapisanym
      -- przy starcie (attacks.attacker_ruler); dzielenie całkowite jak Rulers.pvp_loot
      if a.defender_id is not null and a.attacker_ruler = 'wodz' then
        v_cap := v_cap * 90 / 100;
      end if;
      -- Kupiec (#39): MERCHANT = 10, MERCHANT_GOLD_PERCENT = 110 złota z zamku-bota (przed Kupiecką); jak RulerPerks.reward_gold
      if a.defender_id is null and i = 3 and a.attacker_ruler_perk = 10 then
        v_cap := v_cap * 110 / 100;
      end if;
      -- Kupiecka (#107): MERCHANT_LOOT_PERCENT z ataku na gracza (po Łupieżcy) i MERCHANT_GOLD_PERCENT złota z zamku-bota,
      -- z doktryną zapisaną przy zatwierdzeniu planu (attacks.attacker_doctrine); dzielenie całkowite jak CastleDoctrine
      if a.attacker_doctrine = 2 and a.defender_id is not null then
        v_cap := v_cap * 115 / 100;
      elsif a.attacker_doctrine = 2 and i = 3 then
        v_cap := v_cap * 110 / 100;
      end if;
      if v_protected = 50 and x > v_cap then
        raise exception 'loot_too_high' using errcode = 'P0001';
      elsif v_protected = 60 then
        -- atakujący nie widzi ochrony, więc łup z telefonu (liczony z 50) serwer przycina, a nie odrzuca
        x := least(x, v_cap);
      end if;
    end loop;
    v_loot[i + 1] := x::integer;
    v_sum := v_sum + x;
  end loop;
  if v_sum > v_capacity then
    raise exception 'loot_too_high' using errcode = 'P0001';
  end if;

  -- #284, #413: atak na gracza i na zamek-bota idzie do weryfikacji na serwerze (worker z tym samym GDScript). Wynik telefonu zostaje
  -- w claimed_result tylko do porównania.
  if a.defender_id is not null then
    v_mode := private.verification_mode();
  else
    -- #413 (ADR 0016): atak na zamek-bota ma własny przełącznik
    v_mode := private.bot_verification_mode();
  end if;
  if v_mode = 'enforce' and a.defender_id is null and a.sim_version is null then
    -- bez planu zatwierdzonego na serwerze (stary klient) worker nie policzy bitwy: wynik bez łupu, punktów
    -- PvE i postępu kampanii (wyzwalacze pomijają verification = 'failed')
    update public.attacks t set status = 'finished', result = p_result, loot = array[0, 0, 0, 0],
      finished_at = now(), outcome_applied_at = now(), verification = 'failed', verified_at = now(),
      claimed_result = jsonb_build_object('won', v_won, 'percent', v_percent, 'stars', v_stars,
        'loot', to_jsonb(v_loot), 'survivors', p_survivors)
    where t.id = a.id;
    return query select 'finished'::text, p_result, array[0, 0, 0, 0]::integer[], null::timestamptz;
    return;
  end if;
  if v_mode = 'enforce' then
    -- bez łupu, rankingu, tarczy i ruin: wszystko policzy apply_attack_outcome z wyniku workera. Cel zostaje
    -- zablokowany (begin_attack, match_targets), więc nikt nie złupi tych samych zapasów drugi raz.
    update public.attacks t set status = 'finished', result = p_result, loot = null, finished_at = now(),
      claimed_result = jsonb_build_object('won', v_won, 'percent', v_percent, 'stars', v_stars,
        'loot', to_jsonb(v_loot), 'survivors', p_survivors),
      verification = 'pending'
    where t.id = a.id;
    perform private.enqueue_verification(a.id);
    if a.defender_id is null then
      perform private.verification_ready(a.id);  -- zamek-bot nie ma ruin, job od razu (#413)
    end if;
    return query select 'verifying'::text, p_result, null::integer[],
      (select s.until from public.shields s where s.player_id = a.defender_id);
    return;
  end if;

  -- #691 (ADR 0070): survivors od klienta mają pełny stan rezerw, które nie weszły, więc sama suma pozwoliłaby
  -- zmienionemu klientowi unieść łup rezerwami spoza pola. Naraz na polu jest najwyżej limit epoki oddziałów, a uczciwy
  -- oddział 1. fali, który zginął, ma 0, więc capacity liczy limit oddziałów o największym udźwigu
  -- (`private.attack_field_capacity`), czyli najwyżej tyle, ile atak bez rezerw. Łup ponad to serwer przycina
  -- (jak `private.attack_loot`), a nie odrzuca: oddział wycofany z pola żyje i jego miejsce zajmuje rezerwa, więc
  -- uczciwy klient rzadko może policzyć więcej. Atak bez fal (attacker_front is null) bez zmian.
  if a.attacker_front is not null then
    v_field_cap := private.attack_field_capacity(a, p_survivors);
    if v_sum > v_field_cap then
      for i in 1 .. 4 loop
        v_loot[i] := (v_loot[i]::bigint * v_field_cap / v_sum)::integer;
      end loop;
      v_sum := v_loot[1]::bigint + v_loot[2] + v_loot[3] + v_loot[4];
    end if;
  end if;

  update public.attacks t set status = 'finished', result = p_result, loot = v_loot, finished_at = now(),
    outcome_applied_at = now(),
    claimed_result = case when v_mode = 'shadow' then jsonb_build_object('won', v_won, 'percent', v_percent,
      'stars', v_stars, 'loot', to_jsonb(v_loot), 'survivors', p_survivors) end,
    verification = case when v_mode = 'shadow' and a.sim_version is not null then 'pending' end
  where t.id = a.id;
  -- tryb shadow: skutki już weszły z wyniku telefonu, worker tylko porówna (attacks.verification)
  if v_mode = 'shadow' and a.sim_version is not null then
    perform private.enqueue_verification(a.id);
    if a.defender_id is null then
      perform private.verification_ready(a.id);
    end if;
  end if;

  -- #274: łup przenosi serwer w tej samej transakcji: atakujący zyskuje, a obrońca-gracz traci. Od #282 także
  -- łup z zamku-bota (bez obrońcy). Zmiana czeka w castle_loot_pending i wchodzi do `castles.data` przy
  -- najbliższym zapisie zamku każdego z nich (wyzwalacz castles_resources, po bilansie surowców). Ponowienie
  -- wraca wyżej (status 'finished'), więc łup liczy się raz.
  if v_sum > 0 then
    perform private.add_loot_pending(a.attacker_id,
      array[v_loot[1], v_loot[2], v_loot[3], v_loot[4]]::bigint[]);
  end if;
  if a.defender_id is not null and v_sum > 0 then
    perform private.add_loot_pending(a.defender_id,
      array[-v_loot[1], -v_loot[2], -v_loot[3], -v_loot[4]]::bigint[]);
  end if;

  -- SHIELD_PERCENT = 30, SHIELD_HOURS = 8
  if a.defender_id is not null and v_percent >= 30 then
    insert into public.shields as s (player_id, until) values (a.defender_id, now() + interval '8 hours')
    on conflict (player_id) do update set until = greatest(s.until, excluded.until);
  end if;
  if a.defender_id is not null then
    select s.until into v_shield from public.shields s where s.player_id = a.defender_id;
  end if;

  return query select 'finished'::text, p_result, v_loot, v_shield;
end;
$$;

revoke all on function public.end_attack(uuid, uuid, jsonb, jsonb, jsonb) from public, anon, authenticated;
grant execute on function public.end_attack(uuid, uuid, jsonb, jsonb, jsonb) to service_role;

-- Łup z wyniku workera z ochroną magazynu (#638). Reszta jak w `*_ruler_innate_perks.sql`.
create or replace function private.attack_loot(a public.attacks, p_won boolean, p_percent bigint, p_survivors jsonb)
returns integer[]
language plpgsql
stable
set search_path = ''
as $$
declare
  v_loot bigint[] := array[0, 0, 0, 0];
  v_pct bigint := case when p_won then greatest(p_percent, 50) else 0 end;
  v_capacity bigint := 0;
  v_total bigint := 0;
  v_stash bigint;
  v_squad jsonb;
  v_alive bigint;
  -- REPEAT_PERCENT = 50: zamek-bot zdobyty już wcześniej (BattleResult.compute_loot, BotRoster.is_beaten)
  v_repeat boolean := a.defender_id is null
    and coalesce((select p.bots_beaten from public.players p where p.id = a.attacker_id), 0) > a.bot_idx;
begin
  for i in 0 .. 3 loop
    if a.defender_id is not null then
      v_stash := coalesce(private.json_int(a.castle_snapshot -> 'economy' -> 'amounts' -> i, 0, 10000000), 0);
    elsif i = 3 then
      -- skarbiec zamku-bota (BattleResult.stash): GOLD_BASE = 20, GOLD_STEP = 10
      v_stash := 20 + 10 * a.bot_idx;
    else
      -- STASH_BASE = 1000, STASH_STEP = 500
      v_stash := 1000 + 500 * a.bot_idx;
    end if;
    -- PROTECTED_PERCENT = 50, a z ochroną magazynu obrońcy (#638, ADR 0142) GUARD_PROTECTED_PERCENT = 60
    v_loot[i + 1] := v_stash * (100 - case when a.defender_guarded then 60 else 50 end) / 100 * 20 / 100 * v_pct / 100;
    if v_repeat then
      v_loot[i + 1] := v_loot[i + 1] * 50 / 100;
    end if;
    -- Łupieżca (#32) tylko przy ataku na gracza
    if a.defender_id is not null and a.attacker_ruler_perk in (1, 8) then
      v_loot[i + 1] := v_loot[i + 1] * 115 / 100;
    end if;
    -- Wódz (#872): jak w end_attack
    if a.defender_id is not null and a.attacker_ruler = 'wodz' then
      v_loot[i + 1] := v_loot[i + 1] * 90 / 100;
    end if;
    -- Kupiec (#39): jak w end_attack
    if a.defender_id is null and i = 3 and a.attacker_ruler_perk = 10 then
      v_loot[i + 1] := v_loot[i + 1] * 110 / 100;
    end if;
    -- Kupiecka (#107): jak w end_attack
    if a.attacker_doctrine = 2 and a.defender_id is not null then
      v_loot[i + 1] := v_loot[i + 1] * 115 / 100;
    elsif a.attacker_doctrine = 2 and i = 3 then
      v_loot[i + 1] := v_loot[i + 1] * 110 / 100;
    end if;
    v_total := v_total + v_loot[i + 1];
  end loop;
  -- #691 (ADR 0070): łup unoszą tylko oddziały, które weszły do bitwy (`fielded` z wyniku workera); rezerwa, która
  -- nie weszła, ma pełny stan w survivors (bez strat), ale nie dokłada capacity. Atak z falami bez `fielded` (wynik
  -- starszego packa) liczy najwyżej limit epoki oddziałów jak end_attack, a nie całą armię (review PR #722).
  if a.attacker_front is not null and private.json_int(a.verified_result -> 'fielded', 0, 2147483647) is null then
    v_capacity := private.attack_field_capacity(a, p_survivors);
  else
    for i in 0 .. least(jsonb_array_length(a.attacker_army),
        coalesce(private.json_int(a.verified_result -> 'fielded', 0, 2147483647),
          jsonb_array_length(a.attacker_army))) - 1 loop
      v_squad := a.attacker_army -> i;
      v_alive := least(greatest(coalesce(private.json_int(p_survivors -> i, 0, 2147483647), 0), 0),
        coalesce(private.json_int(v_squad -> 1, 0, 10), 0));
      v_capacity := v_capacity + v_alive * private.unit_carry(private.json_int(v_squad -> 0, 0, 1000)::integer);
    end loop;
  end if;
  if v_total > v_capacity then
    for i in 1 .. 4 loop
      v_loot[i] := v_loot[i] * v_capacity / v_total;
    end loop;
  end if;
  return v_loot::integer[];
end;
$$;

revoke all on function private.attack_loot(public.attacks, boolean, bigint, jsonb) from public, anon, authenticated;

-- Ochrona obrońcy zapisana przy starcie ataku: ten sam stan dla end_attack, workera i ponowień.
create function private.attacks_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.defender_guarded := new.defender_id is not null and private.ad_guard_until(new.defender_id) is not null;
  return new;
end;
$$;
comment on function private.attacks_guard() is
  'Ochrona magazynu (#638, ADR 0142): zapisuje w ataku, czy obrońca miał ochronę przy starcie.';
revoke all on function private.attacks_guard() from public, anon, authenticated;

create trigger attacks_guard
  before insert on public.attacks
  for each row execute function private.attacks_guard();

-- ---------------------------------------------------------------------------------------------
-- Oferty startowe
-- ---------------------------------------------------------------------------------------------

-- Talon na zwiad 3 razy na dobę, ochrona magazynu raz na dobę (decyzja właścicielki w #44).
with g as (
  insert into public.shop_groups (name, sort_order, active) values ('Nagrody PvP', 0, true) returning id
)
insert into public.shop_offers (group_id, slot, name, kind, ad, daily_limit, active)
select g.id, 1, 'Talon na zwiad', 6, true, 3, true from g
union all
select g.id, 2, 'Ochrona magazynu', 7, true, 1, true from g;
