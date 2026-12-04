-- #33: reklamy z nagrodą (AdMob rewarded) z weryfikacją po stronie serwera (SSV), ADR 0074.
--
-- Oferty za reklamę to wiersze `public.shop_offers` z `ad = true` i dziennym limitem `daily_limit` zamiast
-- odnowienia. Właścicielka układa je w panelu admina w grupach, tak jak zwykłe oferty (ADR 0014, 0053). Rodzaje
-- (`kind`, ShopNet.Kind):
-- - 0 surowiec (`resource`, `amount`), także złoto; 1 pakiet (`bundle`); 2 skrócenie budowy o `build_minutes`;
-- - 3 skrócenie budowy o `build_percent` procent pozostałego czasu zlecenia w toku, najmniej `build_minutes`
--   minut (tylko reklama);
-- - 4 podwójna produkcja surowca (×2) przez `boost_minutes` minut; `resource` 0..2 albo pusty, gdy surowiec
--   wybiera gracz (tylko reklama).
--
-- Bez górnych granic wartości (ADR 0074 zmienia ADR 0014 i 0053, także dla zwykłych ofert): zostają dolne
-- granice, procent 1..100 i skrócenie zwykłej oferty nie dłuższe niż jej odnowienie.
--
-- Przepływ (Edge Function `ad_reward`):
-- 1. Telefon (JWT gracza) prosi o nonce: `public.ad_start` sprawdza flagę `ads` (`public.feature_flags`), ofertę,
--    limity doby (oferta: `daily_limit`, łącznie AD_DAILY_TOTAL = 15), zamek i warunek rodzaju (budowa w toku,
--    miejsce w magazynie, wybór surowca) i zapisuje wiersz `public.ad_rewards` ze statusem `pending`.
-- 2. Telefon pokazuje reklamę z `user_id` = id gracza i `custom_data` = nonce.
-- 3. AdMob woła `ad_reward` (GET, podpis ECDSA kluczami Google). Po sprawdzeniu podpisu `public.ad_grant`
--    przyznaje nagrodę jeden raz (`transaction_id` jest unikalny, nonce należy do gracza i oferty, żyje
--    NONCE_TTL = 60 minut) albo zapisuje odmowę (`rejected` z powodem). Odmowa nie zużywa limitu.
-- 4. Telefon czyta własny wiersz `ad_rewards` po nonce (RLS) i dopiero wtedy pokazuje nagrodę.
--
-- Doba limitów to doba kalendarzowa Europe/Warsaw na zegarze serwera (`private.ad_day_start`).
-- Nagroda idzie tymi samymi drogami co sklep: surowce i złoto do `castle_loot_pending`, minuty do
-- `private.castle_build_bonus` (ADR 0053), a kopia nagrody do `public.shop_claims`, więc złoto z reklam wlicza się
-- do `private.ruler_gold_left` bez zmiany tej funkcji. Surowiec i pakiet przycina się do miejsca w magazynie;
-- gdy nic się nie mieści, odmowa `storage_full`.
-- Podwójna produkcja: okna w `public.castle_boosts` (surowiec, od, do). Kolejna reklama na ten sam surowiec
-- przedłuża okno od jego końca, bez kumulacji mnożnika. Wyzwalacz zapisu zamku (`private.check_castle_resources`)
-- dolicza w bilansie produkcję tego surowca jeszcze raz za część czasu od poprzedniego zapisu, która wypada w oknie
-- (BOOST_FACTOR = 2).
--
-- Zwykły sklep nie widzi ofert za reklamę: `shop_catalog` je pomija (starszy klient nie pokaże ich jako darmowych),
-- a `claim_offer` ich nie odbiera (`offer_unavailable`). Oferty za reklamę z licznikami doby zwraca
-- `public.ad_catalog`.
--
-- Dane gracza: wiersz `ad_rewards` (oferta, wybrany surowiec, czas, status, powód odmowy, `transaction_id` z AdMob)
-- i okna `castle_boosts`; oba kasują się z kontem (on delete cascade przez `public.players`). Wiersze bez nagrody
-- starsze niż doba kasuje kolejne `ad_start` gracza. pgTAP: `supabase/tests/database/ad_rewards_test.sql`.
--
-- KONTRAKT z panelem admina (`castle_defender_admin`): nowe kolumny `ad`, `daily_limit`, `build_percent`,
-- `boost_minutes`, rodzaje 3 i 4, `cooldown_minutes` puste dla reklam. Migrację wgrywa się PRZED panelem z #33.

-- ---------------------------------------------------------------------------------------------
-- Oferty: reklama, limit doby, nowe rodzaje, bez górnych granic
-- ---------------------------------------------------------------------------------------------

alter table public.shop_offers
  add column ad boolean not null default false,
  add column daily_limit integer,
  add column build_percent smallint,
  add column boost_minutes integer,
  alter column cooldown_minutes drop not null;

-- Stare CHECK-i ilości (GOLD_MAX, RES_MAX) i rodzaju (0..2) z nazwami nadanymi przez Postgresa: zdejmujemy je
-- po treści, żeby nie zależeć od tych nazw.
do $$
declare
  c record;
begin
  for c in select n.conname, n.conrelid::regclass as rel from pg_constraint n
    where n.contype = 'c' and n.conrelid in ('public.shop_offers'::regclass, 'public.shop_claims'::regclass)
      and n.conname not in ('shop_offers_reward', 'shop_claims_reward')
      and (pg_get_constraintdef(n.oid) like '%amount%2000%' or pg_get_constraintdef(n.oid) like '%kind >= 0%kind <= 2%')
  loop
    execute format('alter table %s drop constraint %I', c.rel, c.conname);
  end loop;
end;
$$;

alter table public.shop_offers add constraint shop_offers_amount_check check (amount > 0);
alter table public.shop_offers add constraint shop_offers_kind_check check (kind between 0 and 4);

-- reklama ma dzienny limit (od 1) i nie ma odnowienia; zwykła oferta odwrotnie
alter table public.shop_offers add constraint shop_offers_ad check (coalesce(
  (ad and daily_limit >= 1 and cooldown_minutes is null)
  or (not ad and daily_limit is null and cooldown_minutes is not null), false)
);

-- KIND: 0 surowiec, 1 pakiet (4 ilości >= 0, BUNDLE_MIN_PARTS = 2 większe od 0), 2 skrócenie o minuty
-- (BUILD_MIN = 5, zwykła oferta nie dłużej niż odnowienie), 3 skrócenie procentowe (PERCENT 1..100, minimum
-- BUILD_MIN = 5 minut, tylko reklama), 4 ×2 produkcji (BOOST_MIN = 5 minut, surowiec 0..2 albo wybór gracza,
-- tylko reklama).
-- coalesce: pole puste w porównaniu daje null, a CHECK przepuszcza null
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
    and boost_minutes >= 5 and (resource is null or resource between 0 and 2)), false)
);

comment on column public.shop_offers.ad is
  'Oferta za reklamę z nagrodą (#33, ADR 0074): odbiór tylko przez SSV (ad_reward), limit doby zamiast odnowienia.';
comment on column public.shop_offers.daily_limit is
  'Oferta za reklamę (#33): ile razy gracz odbierze ją w dobie Europe/Warsaw, od 1. Pusta dla zwykłych ofert.';
comment on column public.shop_offers.build_percent is
  'Skrócenie procentowe (kind 3, #33): procent pozostałego czasu zlecenia w toku, 1..100; minimum w build_minutes.';
comment on column public.shop_offers.boost_minutes is
  'Podwójna produkcja (kind 4, #33): długość okna ×2 w minutach, od 5; resource pusty, gdy surowiec wybiera gracz.';
comment on column public.shop_offers.cooldown_minutes is
  'Odnowienie zwykłej oferty w minutach (60..43200, #408); puste dla ofert za reklamę (#33).';

grant select (ad, daily_limit, build_percent, boost_minutes) on public.shop_offers to authenticated;
grant insert (ad, daily_limit, build_percent, boost_minutes), update (ad, daily_limit, build_percent, boost_minutes)
  on public.shop_offers to authenticated;

-- ---------------------------------------------------------------------------------------------
-- Odbiory: nowe rodzaje i okno ×2, bez górnych granic
-- ---------------------------------------------------------------------------------------------

alter table public.shop_claims add column boost_minutes integer;

alter table public.shop_claims add constraint shop_claims_amount_check check (amount > 0);
alter table public.shop_claims add constraint shop_claims_kind_check check (kind between 0 and 4);
alter table public.shop_claims drop constraint shop_claims_reward;
alter table public.shop_claims add constraint shop_claims_reward check (coalesce(
  (kind = 0 and resource is not null and amount is not null)
  or (kind = 1 and bundle is not null and cardinality(bundle) = 4)
  or (kind in (2, 3) and build_minutes >= 1)
  or (kind = 4 and resource between 0 and 2 and boost_minutes >= 1), false)
);
comment on column public.shop_claims.boost_minutes is
  'Podwójna produkcja (kind 4, #33): minuty okna ×2 przyznane tym odbiorem; resource to surowiec okna.';

-- ---------------------------------------------------------------------------------------------
-- Reklamy: nonce, status i transakcja AdMob
-- ---------------------------------------------------------------------------------------------

-- Tabela z migracji init nie miała dotąd żadnego zapisu (nic nie wołało ad_reward).
alter table public.ad_rewards
  add column nonce uuid not null default gen_random_uuid(),
  add column offer_id bigint references public.shop_offers (id) on delete restrict,
  add column resource smallint check (resource between 0 and 2),
  add column created_at timestamptz not null default now(),
  add column status text not null default 'pending' check (status in ('pending', 'granted', 'rejected')),
  add column reason text check (reason is null or char_length(reason) between 1 and 40),
  add column transaction_id text check (transaction_id is null or char_length(transaction_id) between 1 and 128),
  add column claim_id bigint references public.shop_claims (id) on delete set null,
  alter column reward drop not null,
  alter column granted_at drop not null,
  alter column granted_at drop default;

update public.ad_rewards set status = 'granted' where offer_id is null and granted_at is not null;

alter table public.ad_rewards add constraint ad_rewards_nonce_key unique (nonce);
alter table public.ad_rewards add constraint ad_rewards_transaction_key unique (transaction_id);
alter table public.ad_rewards add constraint ad_rewards_granted check (status <> 'granted' or granted_at is not null);

create index ad_rewards_player_created_idx on public.ad_rewards (player_id, created_at desc);
create index ad_rewards_offer_idx on public.ad_rewards (offer_id);
create index ad_rewards_claim_idx on public.ad_rewards (claim_id);

comment on table public.ad_rewards is
  'Reklamy z nagrodą (#33, ADR 0074): nonce z ad_start, nagroda albo odmowa z ad_grant po SSV. Pisze tylko serwer; gracz czyta własne.';
comment on column public.ad_rewards.reward is 'Nazwa rodzaju przyznanej nagrody (resource, bundle, build, boost).';
comment on column public.ad_rewards.transaction_id is 'Identyfikator transakcji AdMob z SSV; jedna nagroda na transakcję.';

-- ---------------------------------------------------------------------------------------------
-- Okna podwójnej produkcji
-- ---------------------------------------------------------------------------------------------

create table public.castle_boosts (
  id bigint generated always as identity primary key,
  player_id uuid not null references public.players (id) on delete cascade,
  -- EconomyConfig.Res: 0 drewno, 1 kamień, 2 żywność
  resource smallint not null check (resource between 0 and 2),
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  constraint castle_boosts_window check (ends_at > starts_at)
);
comment on table public.castle_boosts is
  'Okna ×2 produkcji surowca z reklam (#33, ADR 0074). Pisze tylko ad_grant; gracz czyta własne, zapis zamku liczy bilans.';
create index castle_boosts_player_idx on public.castle_boosts (player_id, resource, ends_at desc);

alter table public.castle_boosts enable row level security;
revoke all on public.castle_boosts from public, anon, authenticated;
grant select on public.castle_boosts to authenticated;
grant select, insert, update on public.castle_boosts to service_role;
create policy "castle_boosts: gracz czyta własne" on public.castle_boosts
  for select to authenticated
  using ((select auth.uid()) = player_id);

-- ad_grant (service_role) zmienia status nonce i dopisuje odbiór
grant update on public.ad_rewards to service_role;

-- ---------------------------------------------------------------------------------------------
-- Pomocnicze
-- ---------------------------------------------------------------------------------------------

-- Początek doby limitów: północ Europe/Warsaw (AD_DAY_ZONE) przed chwilą `p_at`.
create function private.ad_day_start(p_at timestamptz)
returns timestamptz
language sql
stable
set search_path = ''
as $$
  select date_trunc('day', p_at at time zone 'Europe/Warsaw') at time zone 'Europe/Warsaw'
$$;

-- Flaga `ads` z panelu admina: włączona i teraz w oknie (jak FeatureFlags.active_at w kliencie).
create function private.ads_enabled()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select f.enabled and (f.starts_at is null or f.starts_at <= now())
      and (f.ends_at is null or f.ends_at >= now())
    from public.feature_flags f where f.key = 'ads'), false)
$$;

-- Ile nagród za reklamę gracz dostał od początku doby: za ofertę `p_offer` albo łącznie (p_offer null).
create function private.ads_used_today(p_player uuid, p_offer bigint)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::integer from public.ad_rewards r
  where r.player_id = p_player and r.status = 'granted' and r.granted_at >= private.ad_day_start(now())
    and (p_offer is null or r.offer_id = p_offer)
$$;

-- Ile milisekund z przedziału [p_from, p_to] wypada w oknach ×2 surowca (okna jednego surowca się nie nakładają).
create function private.boost_overlap_ms(p_player uuid, p_resource integer, p_from timestamptz, p_to timestamptz)
returns numeric
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(sum(extract(epoch from least(b.ends_at, p_to) - greatest(b.starts_at, p_from)) * 1000), 0)
  from public.castle_boosts b
  where b.player_id = p_player and b.resource = p_resource and b.ends_at > p_from and b.starts_at < p_to
$$;

-- Miejsce w magazynie dla drewna, kamienia i żywności (złoto bez magazynu: bez granicy) z zapasów zapisanego zamku
-- razem z łupem czekającym.
create function private.castle_room(p_player uuid, p_castle jsonb)
returns bigint[]
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_castle jsonb := private.castle_with_pending(p_player, p_castle);
  v_cap bigint := private.castle_capacity(v_castle);
  v_room bigint[] := array[0, 0, 0, 2147483647]::bigint[];
begin
  for i in 1..3 loop
    v_room[i] := greatest(v_cap - coalesce(private.json_int(v_castle -> 'economy' -> 'amounts' -> (i - 1), 0, 10000000),
      v_cap), 0);
  end loop;
  return v_room;
end;
$$;

-- Ile minut skraca oferta rodzaju 3: `build_percent` procent pozostałego czasu zlecenia w toku, najmniej
-- `build_minutes`. Pozostały czas to czas zlecenia w toku (`private.queue_head_ms`) minus kredyt czasu budowy
-- z zapisu (`castles.build_credit_ms`) i czas od tego zapisu.
create function private.ad_build_minutes(p_player uuid, p_percent integer, p_min integer)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select greatest(p_min, ceil(greatest(private.queue_head_ms(c.data) - c.build_credit_ms
      - extract(epoch from now() - c.updated_at) * 1000, 0) * p_percent / 100.0 / 60000)::integer)
  from public.castles c where c.player_id = p_player
$$;

-- Czy zamek ma zlecenie budowy w kolejce.
create function private.castle_building_now(p_castle jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce(jsonb_typeof(p_castle -> 'queue' -> 'orders') = 'array'
    and jsonb_array_length(p_castle -> 'queue' -> 'orders') > 0, false)
$$;

-- Powód, dla którego oferta za reklamę nie da teraz nagrody (null: da): budowa dla skróceń, miejsce w magazynie
-- dla surowca i pakietu.
create function private.ad_offer_problem(p_player uuid, o public.shop_offers, p_castle jsonb)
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
  end if;
  return null;
end;
$$;

revoke all on function private.ad_day_start(timestamptz) from public, anon, authenticated;
revoke all on function private.ads_enabled() from public, anon, authenticated;
revoke all on function private.ads_used_today(uuid, bigint) from public, anon, authenticated;
revoke all on function private.boost_overlap_ms(uuid, integer, timestamptz, timestamptz) from public, anon, authenticated;
revoke all on function private.castle_room(uuid, jsonb) from public, anon, authenticated;
revoke all on function private.ad_build_minutes(uuid, integer, integer) from public, anon, authenticated;
revoke all on function private.castle_building_now(jsonb) from public, anon, authenticated;
revoke all on function private.ad_offer_problem(uuid, public.shop_offers, jsonb) from public, anon, authenticated;
grant execute on function private.ad_day_start(timestamptz), private.ads_enabled(), private.ads_used_today(uuid, bigint),
  private.castle_room(uuid, jsonb), private.ad_build_minutes(uuid, integer, integer),
  private.castle_building_now(jsonb), private.ad_offer_problem(uuid, public.shop_offers, jsonb) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Nonce przed reklamą (Edge Function ad_reward, POST z JWT gracza)
-- ---------------------------------------------------------------------------------------------

create function public.ad_start(p_player uuid, p_offer bigint, p_resource smallint)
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
  -- AD_DAILY_TOTAL = 15
  v_total := private.ads_used_today(p_player, null);
  if v_total >= 15 then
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

comment on function public.ad_start(uuid, bigint, smallint) is
  'Nonce przed reklamą z nagrodą (#33): flaga ads, oferta za reklamę, limity doby, zamek i warunek rodzaju. Tylko service_role (Edge Function ad_reward).';
revoke all on function public.ad_start(uuid, bigint, smallint) from public, anon, authenticated;
grant execute on function public.ad_start(uuid, bigint, smallint) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Nagroda po SSV (Edge Function ad_reward, GET od AdMob po sprawdzeniu podpisu)
-- ---------------------------------------------------------------------------------------------

-- Wynik: `granted`, `rejected` (z powodem: expired, daily_limit, total_limit, no_build, storage_full),
-- `duplicate` (ta transakcja albo ten nonce były już rozpatrzone) albo `unknown` (brak nonce tego gracza).
create function public.ad_grant(p_player uuid, p_nonce uuid, p_transaction text)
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
  -- AD_DAILY_TOTAL = 15
  elsif private.ads_used_today(p_player, null) >= 15 then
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

comment on function public.ad_grant(uuid, uuid, text) is
  'Nagroda za reklamę po SSV (#33): jeden raz na transakcję i nonce, limity doby, przycięcie do magazynu, minuty do castle_build_bonus, okna ×2 w castle_boosts. Tylko service_role (Edge Function ad_reward).';
revoke all on function public.ad_grant(uuid, uuid, text) from public, anon, authenticated;
grant execute on function public.ad_grant(uuid, uuid, text) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Katalog ofert za reklamę dla gracza (REST: POST /rest/v1/rpc/ad_catalog)
-- ---------------------------------------------------------------------------------------------

-- SECURITY INVOKER: RLS przepuszcza tylko widoczne oferty i własne nagrody. Liczniki doby liczy od północy
-- Europe/Warsaw; `day_ends_at` to następna północ.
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
  server_now timestamptz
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
    (select count(*)::integer from mine),
    -- AD_DAILY_TOTAL = 15
    15,
    ((select day.start_at from day) at time zone 'Europe/Warsaw' + interval '1 day') at time zone 'Europe/Warsaw',
    now()
  from public.shop_groups g
  join public.shop_offers o on o.group_id = g.id
  where g.active and g.archived_at is null and (g.starts_at is null or g.starts_at <= now())
    and (g.ends_at is null or g.ends_at > now())
    and o.ad and o.active and o.archived_at is null
  order by g.sort_order, g.id, o.slot
$$;

comment on function public.ad_catalog() is
  'Oferty za reklamę z nagrodą (#33): widoczne oferty z ad = true, liczniki doby gracza (oferta i łącznie) i koniec doby Europe/Warsaw.';
revoke all on function public.ad_catalog() from public, anon, authenticated;
grant execute on function public.ad_catalog() to authenticated;

-- ---------------------------------------------------------------------------------------------
-- Zwykły sklep bez ofert za reklamę (najnowsza wersja katalogu z `*_shop_icons.sql`)
-- ---------------------------------------------------------------------------------------------

create or replace function public.shop_catalog()
returns table (
  group_id bigint,
  group_name text,
  sort_order integer,
  offer_id bigint,
  slot smallint,
  name text,
  resource smallint,
  amount integer,
  cooldown_minutes integer,
  next_available_at timestamptz,
  server_now timestamptz,
  kind smallint,
  bundle integer[],
  build_minutes integer,
  group_icon text,
  icon text
)
language sql
stable
security invoker
set search_path = ''
as $$
  select g.id, g.name, g.sort_order, o.id, o.slot, o.name, o.resource, o.amount, o.cooldown_minutes,
    case when c.last_at + make_interval(mins => o.cooldown_minutes) > now()
      then c.last_at + make_interval(mins => o.cooldown_minutes) end,
    now(), o.kind, o.bundle, o.build_minutes, g.icon, o.icon
  from public.shop_groups g
  join public.shop_offers o on o.group_id = g.id
  left join lateral (select max(sc.claimed_at) as last_at from public.shop_claims sc
    where sc.offer_id = o.id and sc.player_id = (select auth.uid())) c on true
  where g.active and g.archived_at is null and (g.starts_at is null or g.starts_at <= now())
    and (g.ends_at is null or g.ends_at > now())
    and o.active and o.archived_at is null and not o.ad
  order by g.sort_order, g.id, o.slot
$$;

comment on function public.shop_catalog() is
  'Sklep w Targu (#408, #577, #673, #33): widoczne grupy i zwykłe oferty (bez ofert za reklamę) z next_available_at gracza i czasem serwera.';
revoke all on function public.shop_catalog() from public, anon, authenticated;
grant execute on function public.shop_catalog() to authenticated;

-- Odbiór zwykłej oferty (najnowsza wersja z `*_shop_bundles_speedup.sql`): oferta za reklamę jest
-- `offer_unavailable`, bo daje ją tylko ad_grant po SSV.
create or replace function public.claim_offer(p_player uuid, p_offer bigint)
returns table (
  offer_id bigint,
  resource smallint,
  amount integer,
  claimed_at timestamptz,
  next_available_at timestamptz,
  kind smallint,
  bundle integer[],
  build_minutes integer
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  o public.shop_offers%rowtype;
  v_last timestamptz;
  v_castle jsonb;
  v_cap bigint;
  v_delta bigint[] := array[0, 0, 0, 0];
  v_at timestamptz := now();
  i integer;
begin
  -- jeden odbiór naraz na gracza: blokada wiersza gracza (jak begin_wave)
  perform 1 from public.players p where p.id = p_player for update;
  if not found then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  select c.data into v_castle from public.castles c where c.player_id = p_player;
  if v_castle is null then
    raise exception 'no_castle' using errcode = 'P0001';
  end if;
  select t.* into o from public.shop_offers t
  join public.shop_groups g on g.id = t.group_id
  where t.id = p_offer and not t.ad and t.active and t.archived_at is null
    and g.active and g.archived_at is null and (g.starts_at is null or g.starts_at <= now())
    and (g.ends_at is null or g.ends_at > now());
  if not found then
    raise exception 'offer_unavailable' using errcode = 'P0001';
  end if;
  select max(sc.claimed_at) into v_last from public.shop_claims sc
  where sc.player_id = p_player and sc.offer_id = o.id;
  if v_last is not null and v_last + make_interval(mins => o.cooldown_minutes) > v_at then
    raise exception 'cooldown' using errcode = 'P0001';
  end if;
  if o.kind = 2 then
    -- skrócenie budowy: tylko gdy w zapisanym zamku coś się buduje
    if jsonb_typeof(v_castle -> 'queue' -> 'orders') is distinct from 'array'
        or jsonb_array_length(v_castle -> 'queue' -> 'orders') = 0 then
      raise exception 'no_build' using errcode = 'P0001';
    end if;
  else
    if o.kind = 0 then
      v_delta[o.resource + 1] := o.amount;
    else
      v_delta := array[o.bundle[1], o.bundle[2], o.bundle[3], o.bundle[4]]::bigint[];
    end if;
    -- magazyn: zapasy z zamku razem z łupem czekającym, wszystko albo nic; złoto (4. pozycja) nie ma magazynu
    v_castle := private.castle_with_pending(p_player, v_castle);
    v_cap := private.castle_capacity(v_castle);
    for i in 1..3 loop
      if v_delta[i] > 0 and coalesce(private.json_int(v_castle -> 'economy' -> 'amounts' -> (i - 1), 0, 10000000),
          v_cap + 1) + v_delta[i] > v_cap then
        raise exception 'storage_full' using errcode = 'P0001';
      end if;
    end loop;
  end if;
  insert into public.shop_claims (player_id, offer_id, claimed_at, resource, amount, kind, bundle, build_minutes)
  values (p_player, o.id, v_at, o.resource, o.amount, o.kind, o.bundle, o.build_minutes);
  if o.kind = 2 then
    perform private.add_build_bonus(p_player, o.build_minutes::bigint * 60 * 1000);
  else
    perform private.add_loot_pending(p_player, v_delta);
  end if;
  return query select o.id, o.resource, o.amount, v_at, v_at + make_interval(mins => o.cooldown_minutes),
    o.kind, o.bundle, o.build_minutes;
end;
$$;


comment on function public.claim_offer(uuid, bigint) is
  'Odbiór zwykłej oferty sklepu (#408, #577, #33): bez ofert za reklamę, odnowienie (cooldown), magazyn wszystko albo nic (storage_full), skrócenie tylko przy budowie (no_build). Tylko dla service_role (Edge Function shop_claim).';
revoke all on function public.claim_offer(uuid, bigint) from public, anon, authenticated;
grant execute on function public.claim_offer(uuid, bigint) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Bilans zapisu zamku z oknami ×2 (najnowsza wersja z `*_ruler_perks_age_three.sql`)
-- ---------------------------------------------------------------------------------------------

-- Jedyna zmiana: przyrost surowca dostaje produkcję jeszcze raz za część czasu od poprzedniego zapisu, która wypada
-- w oknach `castle_boosts` tego surowca. Tolerancja i limit chowania bez zmian.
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
  v_boost numeric[] := array[0, 0, 0, 0];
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
        select extract(epoch from now() - coalesce(p.castle_reset_at, p.created_at)) * 1000 + 6 * 3600 * 1000 into v_elapsed
        from public.players p where p.id = new.player_id;
        v_elapsed := coalesce(v_elapsed, 6 * 3600 * 1000);
      else
        v_has_old := true;
        v_old := old.data;
        v_elapsed := greatest(extract(epoch from now() - old.updated_at) * 1000, 0);
      end if;
      v_prod := private.production_max(v_old, new.data);
      -- #33: okna ×2 z reklam (BOOST_FACTOR = 2): produkcja jeszcze raz za czas w oknie od poprzedniego zapisu
      for i in 1 .. 3 loop
        v_boost[i] := private.boost_overlap_ms(new.player_id, i - 1, now() - make_interval(secs => v_elapsed / 1000.0), now());
      end loop;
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
          then 50 * greatest(new.ruler_perk_paid - old.ruler_perk_paid, 0)
            -- zmiana doktryny (#107) przyjęta w tym zapisie przez castles_check_doctrine
            + 100 * greatest(new.doctrine_paid - old.doctrine_paid, 0) else 0 end
          -- zamiana perka władcy (#39) przyjęta w tym zapisie przez castles_check_ruler_swap: SWAP_GOLD = 500
          + case when i = 4 and new.ruler_perk_swap = 2
              and (tg_op = 'INSERT' or old.ruler_perk_swap < 2) then 500 else 0 end;
        -- przyrost: TOLERANCE = 5 minut produkcji plus ROUND_SLACK = 2 łącznie
        v_tol := v_prod[i] * 5 * 60 * 1000 / 3600000.0 + 2;
        v_slack := v_credit[i] + v_prod[i] * (v_elapsed + v_boost[i]) / 3600000.0 + v_build_refund[i]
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

revoke all on function private.check_castle_resources() from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Startowe oferty i flaga
-- ---------------------------------------------------------------------------------------------

-- Grupa „Reklamy” z dwiema ofertami z ticketu (#33): skrócenie −25% (min. 15 min, 6 dziennie) i ×2 produkcji
-- surowca wybranego przez gracza na 60 minut (3 dziennie). Widoczność i tak zasłania flaga `ads`.
with g as (
  insert into public.shop_groups (name, sort_order, active) values ('Reklamy', 0, true) returning id
)
insert into public.shop_offers (group_id, slot, name, kind, ad, daily_limit, build_percent, build_minutes,
  boost_minutes, active)
select g.id, 1, 'Przyspieszenie budowy', 3, true, 6, 25, 15, null, true from g
union all
select g.id, 2, 'Podwójne zbiory', 4, true, 3, null, null, 60, true from g;

-- Flaga `ads` (rodzaj feature): wyłączona, dopóki właścicielka nie skonfiguruje AdMob. Klient bez wiersza też
-- traktuje ją jako wyłączoną (klucz bez przedrostka `feature.`).
insert into public.feature_flags (key, kind, label, description, enabled)
values ('ads', 'feature', 'Reklamy z nagrodą',
  'Sekcja Reklamy w Targu i nonce przed reklamą (#33). Wyłączona: gra nie pokazuje reklam, serwer nie wydaje nonce.',
  false)
on conflict (key) do nothing;
