-- Płatności Google Play na serwerze (#893, ADR 0116, ADR 0167): zgoda przed zapłatą, zakup raz na token, limity,
-- zwroty i blokada. Wszystko idzie przez Edge Functions `purchase` (gracz) i `play_rtdn` (powiadomienia Google).
--
-- Dane gracza (nowe):
-- - `private.purchase_intents`: zgoda serwera na zakup (gracz, produkt, ilość złota); tylko serwer, kasowana z kontem
--   i najpóźniej 30 dni po ostatniej zmianie;
-- - `public.purchases`: zakup (produkt, złoto, token i numer zamówienia Google, daty, status). Gracz czyta własne,
--   bez tokenu. Po usunięciu konta wiersz zostaje bez id gracza (dowód księgowy) i znika 5 lat po końcu roku zakupu;
-- - `public.purchase_blocks`: blokada zakupów po 3 zwrotach; `public.purchase_testers`: konta testowe; oba czyta tylko
--   admin, kasują się z kontem;
-- - `private.purchase_calls`: licznik żądań (limit), kasowany z kontem.
-- Bez ceny, waluty, e-maila i kraju.
--
-- KONTRAKT z panelem admina (`castle_defender_admin`, #895): `shop_offers.play_product_id` i `weekly_limit`,
-- `purchase_settings.season_gold_limit`, `purchases`, `purchase_blocks.lifted_at` (zdjęcie blokady), `purchase_testers`.

-- ---------------------------------------------------------------------------------------------
-- Oferty za pieniądze
-- ---------------------------------------------------------------------------------------------

alter table public.shop_offers
  add column play_product_id text,
  add column weekly_limit smallint,
  add constraint shop_offers_play_product check (play_product_id ~ '^[a-z0-9][a-z0-9_.]{0,63}$');
comment on column public.shop_offers.play_product_id is
  'Produkt jednorazowy z Play Console (#893): oferta za pieniądze, tylko złoto (kind 0, resource 3). Pusty dla zwykłych ofert.';
comment on column public.shop_offers.weekly_limit is
  'Oferta za pieniądze (#893): ile razy gracz kupi ją w tygodniu (od poniedziałku, Europe/Warsaw), 1..100.';

-- zwykła oferta ma odnowienie, reklama limit doby, oferta za pieniądze produkt i limit tygodnia
alter table public.shop_offers drop constraint shop_offers_ad;
alter table public.shop_offers add constraint shop_offers_ad check (coalesce(
  (play_product_id is null and weekly_limit is null and (
    (ad and daily_limit >= 1 and cooldown_minutes is null)
    or (not ad and daily_limit is null and cooldown_minutes is not null)))
  or (play_product_id is not null and weekly_limit between 1 and 100 and not ad and daily_limit is null
    and cooldown_minutes is null and price_gold is null and kind = 0 and resource = 3), false)
);
-- jeden produkt to jedna żywa oferta: limit tygodnia liczy się po produkcie
create unique index shop_offers_live_product on public.shop_offers (play_product_id) where archived_at is null;

grant select (play_product_id, weekly_limit), insert (play_product_id, weekly_limit),
  update (play_product_id, weekly_limit) on public.shop_offers to authenticated;

-- ---------------------------------------------------------------------------------------------
-- Sklep bez płatnych ofert (`create or replace` zostawia uprawnienia i komentarze)
-- ---------------------------------------------------------------------------------------------

-- Jak w `*_merchant_ads.sql` (ADR 0174), plus: oferta za pieniądze nie stoi w grupie wozu kupca.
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
  if coalesce(v_merchant, false) and new.play_product_id is not null then
    raise exception 'merchant_no_purchases' using errcode = 'P0001';
  end if;
  if not coalesce(v_merchant, false) and new.kind not in (5, 8) and new.price_gold is not null then
    raise exception 'price_merchant_only' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

drop trigger shop_offers_merchant on public.shop_offers;
create trigger shop_offers_merchant before insert or update of group_id, ad, seal, kind, price_gold, play_product_id
  on public.shop_offers for each row execute function private.shop_offer_merchant_check();

-- Jak w `*_shop_cosmetics.sql`, bez ofert za pieniądze: starsza gra pokazałaby przy nich „Odbierz”.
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
  icon text,
  general smallint,
  price_gold integer,
  group_name_en text,
  name_en text,
  cosmetic_kind text,
  cosmetic_item smallint,
  owned boolean
)
language sql
stable
security invoker
set search_path = ''
as $$
  select g.id, g.name, g.sort_order, o.id, o.slot, o.name, o.resource, o.amount, o.cooldown_minutes,
    case when o.kind <> 8 and c.last_at + make_interval(mins => o.cooldown_minutes) > now()
      then c.last_at + make_interval(mins => o.cooldown_minutes) end,
    now(), o.kind, o.bundle, o.build_minutes, g.icon, o.icon, o.general, o.price_gold, g.name_en, o.name_en,
    o.cosmetic_kind, o.cosmetic_item,
    case when o.kind = 8 then exists (select 1 from public.entitlements e
      where e.player_id = (select auth.uid()) and e.kind = o.cosmetic_kind and e.item = o.cosmetic_item) end
  from public.shop_groups g
  join public.shop_offers o on o.group_id = g.id
  left join lateral (select max(sc.claimed_at) as last_at from public.shop_claims sc
    where sc.offer_id = o.id and sc.player_id = (select auth.uid())) c on true
  where g.active and g.archived_at is null and not g.merchant and (g.starts_at is null or g.starts_at <= now())
    and (g.ends_at is null or g.ends_at > now())
    and o.active and o.archived_at is null and not o.ad and o.play_product_id is null
  order by g.sort_order, g.id, o.slot
$$;

-- Jak w `*_shop_cosmetics.sql`; oferta za pieniądze daje `offer_unavailable`.
-- Zamek gracza czeka na zerowanie: sezon się zaczął, a atak w toku odłożył reset. Liczy od `starts_at`, więc obejmuje
-- też minutę przed pierwszym `season_tick`.
create function private.season_reset_waiting(p_player uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.seasons s join public.players p on p.id = p_player
    where s.status = 'open' and s.starts_at <= now() and p.castle_season is distinct from s.number)
$$;
revoke all on function private.season_reset_waiting(uuid) from public, anon, authenticated;
grant execute on function private.season_reset_waiting(uuid) to service_role;

create or replace function public.claim_offer(p_player uuid, p_offer bigint)
returns table (
  offer_id bigint,
  resource smallint,
  amount integer,
  claimed_at timestamptz,
  next_available_at timestamptz,
  kind smallint,
  bundle integer[],
  build_minutes integer,
  general smallint,
  price_gold integer
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  o public.shop_offers%rowtype;
  v_merchant boolean;
  v_visit_start timestamptz;
  v_visit_end timestamptz;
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
  where t.id = p_offer and not t.ad and t.play_product_id is null and t.active and t.archived_at is null
    and g.active and g.archived_at is null
    and (g.merchant or ((g.starts_at is null or g.starts_at <= now()) and (g.ends_at is null or g.ends_at > now())));
  if not found then
    raise exception 'offer_unavailable' using errcode = 'P0001';
  end if;
  -- cena zdjęta ze starego zamku obciążyłaby budżet złota nowego i żaden jego zapis by nie przeszedł (`gold_unbacked`)
  if o.price_gold is not null and private.season_reset_waiting(p_player) then
    raise exception 'season_reset_pending' using errcode = 'P0001';
  end if;
  select g.merchant into v_merchant from public.shop_groups g where g.id = o.group_id;
  if v_merchant then
    -- wóz kupca (#268): tylko w czasie wizyty, każda oferta raz na wizytę
    select v.starts_at, v.ends_at into v_visit_start, v_visit_end from private.merchant_visit() v;
    if v_visit_start is null then
      raise exception 'offer_unavailable' using errcode = 'P0001';
    end if;
    if exists (select 1 from public.shop_claims sc where sc.player_id = p_player and sc.offer_id = o.id
        and sc.claimed_at >= v_visit_start) then
      raise exception 'bought' using errcode = 'P0001';
    end if;
  end if;
  select max(sc.claimed_at) into v_last from public.shop_claims sc
  where sc.player_id = p_player and sc.offer_id = o.id;
  if o.kind = 5 then
    -- generał ze sklepu (#599): raz na zamek (od początku liczenia), bez odnowienia
    if not private.general_is_shop(o.general) then
      raise exception 'offer_unavailable' using errcode = 'P0001';
    end if;
    if private.general_age(o.general) > private.castle_age(v_castle) then
      raise exception 'age_locked' using errcode = 'P0001';
    end if;
    if exists (select 1 from public.shop_claims sc where sc.player_id = p_player and sc.kind = 5
          and sc.general = o.general and sc.claimed_at >= private.castle_epoch(p_player))
        or exists (select 1 from jsonb_array_elements(case when jsonb_typeof(v_castle -> 'generals' -> 'roster') = 'array'
          then v_castle -> 'generals' -> 'roster' else '[]'::jsonb end) e
          where jsonb_typeof(e) = 'object' and private.json_int(e -> 'kind', 0, private.general_max()) = o.general) then
      raise exception 'already_owned' using errcode = 'P0001';
    end if;
    if jsonb_typeof(v_castle -> 'generals' -> 'roster') = 'array'
        and jsonb_array_length(v_castle -> 'generals' -> 'roster') >= 3 then
      raise exception 'roster_full' using errcode = 'P0001';
    end if;
  elsif o.kind = 8 then
    -- kosmetyka (#1069): element dalej w katalogu i na sprzedaż; raz na zawsze, z każdego źródła odblokowania
    if not exists (select 1 from public.cosmetic_items ci
        where ci.kind = o.cosmetic_kind and ci.item = o.cosmetic_item and 'shop' = any (ci.obtained)) then
      raise exception 'offer_unavailable' using errcode = 'P0001';
    end if;
    if exists (select 1 from public.entitlements e
        where e.player_id = p_player and e.kind = o.cosmetic_kind and e.item = o.cosmetic_item) then
      raise exception 'already_owned' using errcode = 'P0001';
    end if;
  elsif not v_merchant and v_last is not null and v_last + make_interval(mins => o.cooldown_minutes) > v_at then
    raise exception 'cooldown' using errcode = 'P0001';
  end if;
  if o.kind = 2 then
    -- skrócenie budowy: tylko gdy w zapisanym zamku coś się buduje
    if jsonb_typeof(v_castle -> 'queue' -> 'orders') is distinct from 'array'
        or jsonb_array_length(v_castle -> 'queue' -> 'orders') = 0 then
      raise exception 'no_build' using errcode = 'P0001';
    end if;
  elsif o.kind not in (5, 8) then
    if o.kind = 0 then
      v_delta[o.resource + 1] := o.amount;
    else
      v_delta := array[o.bundle[1], o.bundle[2], o.bundle[3], o.bundle[4]]::bigint[];
    end if;
    -- magazyn: zapasy z zamku razem z łupem czekającym, wszystko albo nic; złoto (4. pozycja) nie ma magazynu
    v_cap := private.castle_capacity(private.castle_with_pending(p_player, v_castle));
    for i in 1..3 loop
      if v_delta[i] > 0 and coalesce(private.json_int(private.castle_with_pending(p_player, v_castle)
          -> 'economy' -> 'amounts' -> (i - 1), 0, 10000000), v_cap + 1) + v_delta[i] > v_cap then
        raise exception 'storage_full' using errcode = 'P0001';
      end if;
    end loop;
  end if;
  -- cena w złocie (generał #599, oferta wozu #268, kosmetyka #1069): złoto z ostatniego zapisu zamku razem z łupem
  -- czekającym; gra zapisuje zamek tuż przed zakupem
  if o.price_gold is not null and coalesce(private.json_int(private.castle_with_pending(p_player, v_castle)
      -> 'economy' -> 'amounts' -> 3, 0, 10000000), 0) < o.price_gold then
    raise exception 'no_gold' using errcode = 'P0001';
  end if;
  insert into public.shop_claims (player_id, offer_id, claimed_at, resource, amount, kind, bundle, build_minutes,
    general, price_gold, cosmetic_kind, cosmetic_item)
  values (p_player, o.id, v_at, o.resource, o.amount, o.kind, o.bundle, o.build_minutes, o.general, o.price_gold,
    o.cosmetic_kind, o.cosmetic_item);
  if o.kind = 2 then
    perform private.add_build_bonus(p_player, o.build_minutes::bigint * 60 * 1000);
  elsif o.kind = 8 then
    -- odblokowanie na stałe; nadanie przez admina w tej samej chwili (bez blokady gracza) kończy się already_owned
    -- i cofa cały odbiór
    insert into public.entitlements (player_id, kind, item, source)
    values (p_player, o.cosmetic_kind, o.cosmetic_item, 'gold')
    on conflict do nothing;
    if not found then
      raise exception 'already_owned' using errcode = 'P0001';
    end if;
  end if;
  -- cenę zdejmuje serwer, jak łup ujemny; gra dostaje ją przy najbliższym zapisie (loot_applied)
  v_delta[4] := v_delta[4] - coalesce(o.price_gold, 0);
  if v_delta <> array[0, 0, 0, 0]::bigint[] then
    perform private.add_loot_pending(p_player, v_delta);
  end if;
  return query select o.id, o.resource, o.amount, v_at,
    case when v_merchant then v_visit_end when o.kind in (5, 8) then null
      else v_at + make_interval(mins => o.cooldown_minutes) end,
    o.kind, o.bundle, o.build_minutes, o.general, o.price_gold;
end;
$$;

-- ---------------------------------------------------------------------------------------------
-- Tabele
-- ---------------------------------------------------------------------------------------------

-- Jeden wiersz ustawień (wzór: `ad_settings`): admin zmienia liczbę, gracz dostaje ją w katalogu z Edge Function.
create table public.purchase_settings (
  id boolean primary key default true,
  season_gold_limit integer not null default 1000,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  constraint purchase_settings_one_row check (id),
  constraint purchase_settings_gold_range check (season_gold_limit between 1 and 100000)
);
comment on table public.purchase_settings is
  'Ustawienia zakupów za pieniądze (#893, ADR 0167): najwyżej tyle kupionego złota na gracza w sezonie. Tylko admin.';
insert into public.purchase_settings default values;

create function private.purchase_settings_touch()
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
revoke all on function private.purchase_settings_touch() from public, anon, authenticated;
create trigger purchase_settings_touch before update on public.purchase_settings
  for each row execute function private.purchase_settings_touch();

alter table public.purchase_settings enable row level security;
revoke all on public.purchase_settings from public, anon, authenticated, service_role;
grant select, update (season_gold_limit) on public.purchase_settings to authenticated;
grant select on public.purchase_settings to service_role;
create policy "purchase_settings: admin czyta" on public.purchase_settings
  for select to authenticated using ((select public.is_admin()));
create policy "purchase_settings: admin zmienia" on public.purchase_settings
  for update to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));

-- Zgoda serwera na zakup. Jej id idzie do Google jako `obfuscatedProfileId`, więc po zapłacie wiadomo, komu i ile dać.
-- status: open (czeka na zapłatę), pending (Google czeka na pieniądze, zna token), used, canceled
create table private.purchase_intents (
  id uuid primary key default gen_random_uuid(),
  player_id uuid not null references public.players (id) on delete cascade,
  offer_id bigint not null references public.shop_offers (id) on delete cascade,
  product_id text not null,
  gold integer not null check (gold > 0),
  status text not null default 'open' check (status in ('open', 'pending', 'used', 'canceled')),
  purchase_token text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint purchase_intents_token check (status <> 'pending' or purchase_token is not null)
);
comment on table private.purchase_intents is
  'Zgody serwera na zakup za pieniądze (#893, ADR 0167). Opłacony zakup ze zgodą zawsze daje złoto. Tylko serwer.';
-- najwyżej jedna otwarta zgoda na produkt: ponowne „Kup” oddaje tę samą
create unique index purchase_intents_open on private.purchase_intents (player_id, product_id) where status = 'open';
create index purchase_intents_player_idx on private.purchase_intents (player_id);
create index purchase_intents_offer_idx on private.purchase_intents (offer_id);

alter table private.purchase_intents enable row level security;
revoke all on private.purchase_intents from public, anon, authenticated;
grant select, insert, update on private.purchase_intents to service_role;

create table public.purchases (
  id bigint generated always as identity primary key,
  -- null po usunięciu konta: wiersz zostaje jako dowód księgowy bez danych gracza (ADR 0167)
  player_id uuid references public.players (id) on delete set null,
  offer_id bigint references public.shop_offers (id) on delete set null,
  product_id text not null,
  gold integer not null check (gold > 0),
  purchase_token text not null unique,
  order_id text,
  status text not null default 'granted' check (status in ('granted', 'refunded')),
  test boolean not null default false,
  purchased_at timestamptz not null,
  granted_at timestamptz not null default now(),
  consumed_at timestamptz,
  refunded_at timestamptz,
  constraint purchases_refund check ((status = 'refunded') = (refunded_at is not null))
);
comment on table public.purchases is
  'Zakupy za pieniądze (#893, ADR 0167): jeden wiersz na token Google. Pisze tylko serwer, gracz czyta własne bez tokenu.';
comment on column public.purchases.test is 'Zakup testowy Google (tester licencji): bez prawdziwych pieniędzy.';
comment on column public.purchases.consumed_at is
  'Kiedy serwer potwierdził zakup w Google (consume); bez tego Google po 3 dniach zwraca pieniądze.';
create index purchases_player_idx on public.purchases (player_id, granted_at desc);
create index purchases_offer_idx on public.purchases (offer_id);

alter table public.purchases enable row level security;
revoke all on public.purchases from public, anon, authenticated, service_role;
grant select (id, player_id, offer_id, product_id, gold, order_id, status, test, purchased_at, granted_at, consumed_at,
  refunded_at) on public.purchases to authenticated;
grant select, insert, update on public.purchases to service_role;
create policy "purchases: gracz czyta własne, admin wszystkie" on public.purchases
  for select to authenticated using ((select auth.uid()) = player_id or (select public.is_admin()));

create table public.purchase_blocks (
  player_id uuid primary key references public.players (id) on delete cascade,
  blocked_at timestamptz not null default now(),
  lifted_at timestamptz,
  lifted_by uuid references auth.users (id) on delete set null
);
comment on table public.purchase_blocks is
  'Blokada zakupów po 3 zwrotach w sezonie (#893): trwa, aż admin ustawi lifted_at. Zakłada ją serwer.';
create index purchase_blocks_lifted_by_idx on public.purchase_blocks (lifted_by);

-- Zdjęcie blokady: czas i admin z serwera, nie z żądania; serwer (nowa blokada) pisze wprost.
create function private.purchase_blocks_lift()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if auth.uid() is not null then
    new.lifted_at := now();
    new.lifted_by := auth.uid();
  end if;
  return new;
end;
$$;
revoke all on function private.purchase_blocks_lift() from public, anon, authenticated;
create trigger purchase_blocks_lift before update of lifted_at on public.purchase_blocks
  for each row execute function private.purchase_blocks_lift();

alter table public.purchase_blocks enable row level security;
revoke all on public.purchase_blocks from public, anon, authenticated, service_role;
grant select, update (lifted_at) on public.purchase_blocks to authenticated;
grant select, insert, update on public.purchase_blocks to service_role;
create policy "purchase_blocks: admin czyta" on public.purchase_blocks
  for select to authenticated using ((select public.is_admin()));
create policy "purchase_blocks: admin zdejmuje" on public.purchase_blocks
  for update to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));

create table public.purchase_testers (
  player_id uuid primary key references public.players (id) on delete cascade,
  added_at timestamptz not null default now()
);
comment on table public.purchase_testers is
  'Konta, które mogą kupować przy wyłączonej fladze `purchases` (#893). Widzi i zmienia tylko admin.';

alter table public.purchase_testers enable row level security;
revoke all on public.purchase_testers from public, anon, authenticated, service_role;
grant select, insert (player_id), delete on public.purchase_testers to authenticated;
create policy "purchase_testers: admin czyta" on public.purchase_testers
  for select to authenticated using ((select public.is_admin()));
create policy "purchase_testers: admin dodaje" on public.purchase_testers
  for insert to authenticated with check ((select public.is_admin()));
create policy "purchase_testers: admin usuwa" on public.purchase_testers
  for delete to authenticated using ((select public.is_admin()));

create table private.purchase_calls (
  player_id uuid primary key references public.players (id) on delete cascade,
  window_start timestamptz not null default now(),
  calls integer not null default 0 check (calls >= 0)
);
comment on table private.purchase_calls is
  'Limit żądań funkcji `purchase`, które pytają Google (#893): 30 na 10 minut na konto.';
alter table private.purchase_calls enable row level security;
revoke all on private.purchase_calls from public, anon, authenticated;
grant select, insert, update on private.purchase_calls to service_role;

insert into public.feature_flags (key, kind, label, description, enabled)
values ('purchases', 'feature', 'Zakupy za pieniądze',
  'Płatne oferty w Targu (#893). Wyłączona: gra ich nie pokazuje, serwer nie przyjmuje nowych zakupów (poza kontami testowymi).',
  false)
on conflict (key) do nothing;

-- ---------------------------------------------------------------------------------------------
-- Reguły: kto może kupować i ile
-- ---------------------------------------------------------------------------------------------

-- Flaga `purchases` włączona i w oknie (jak `private.ads_enabled`) albo konto testowe.
create function private.purchases_open(p_player uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.feature_flags f where f.key = 'purchases' and f.enabled
      and (f.starts_at is null or f.starts_at <= now()) and (f.ends_at is null or f.ends_at >= now()))
    or exists (select 1 from public.purchase_testers t where t.player_id = p_player)
$$;

-- Czy konto ma podpięte logowanie Google (dane Supabase Auth, gracz ich nie zmieni).
create function private.google_linked(p_player uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from auth.identities i join auth.users u on u.id = i.user_id
    where i.user_id = p_player and i.provider = 'google' and not u.is_anonymous)
$$;

-- Skrót konta, który gra podaje Google (`obfuscatedAccountId`): SHA-256 z id gracza, szesnastkowo.
create function private.purchase_account(p_player uuid)
returns text
language sql
immutable
set search_path = ''
as $$
  select encode(sha256(convert_to(p_player::text, 'UTF8')), 'hex')
$$;

-- Początek tygodnia limitu: poniedziałek 00:00 Europe/Warsaw.
create function private.purchase_week_start(p_at timestamptz)
returns timestamptz
language sql
stable
set search_path = ''
as $$
  select date_trunc('week', p_at at time zone 'Europe/Warsaw') at time zone 'Europe/Warsaw'
$$;

-- Początek liczenia limitu sezonu: koniec ostatniego zakończonego sezonu, więc zakupy między sezonami liczą się do
-- następnego. Odwołany sezon nie zaczyna liczenia od nowa.
create function private.purchase_season_start()
returns timestamptz
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(max(s.ends_at), '-infinity'::timestamptz) from public.seasons s
  where s.status <> 'cancelled' and s.ends_at <= now()
$$;

-- Ile razy gracz kupił produkt od `p_from`, razem z płatnościami w toku z ostatnich 7 dni. Zwrot nie oddaje limitu.
create function private.purchase_count(p_player uuid, p_product text, p_from timestamptz)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select (select count(*) from public.purchases p
      where p.player_id = p_player and p.product_id = p_product and p.granted_at >= p_from)::integer
    + (select count(*) from private.purchase_intents i
      where i.player_id = p_player and i.product_id = p_product and i.status = 'pending'
        and i.updated_at > now() - interval '7 days')::integer
$$;

-- Ile złota gracz kupił od `p_from`, razem z płatnościami w toku. `p_opening`: produkt, który gracz właśnie otwiera;
-- wtedy liczą się też zgody na inne produkty z ostatnich 10 minut (RESERVE = 10 minut).
create function private.purchase_gold(p_player uuid, p_from timestamptz, p_opening text)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select sum(p.gold) from public.purchases p
      where p.player_id = p_player and p.granted_at >= p_from), 0)::bigint
    + coalesce((select sum(i.gold) from private.purchase_intents i
      where i.player_id = p_player and (
        (i.status = 'pending' and i.updated_at > now() - interval '7 days')
        or (i.status = 'open' and i.product_id <> p_opening and i.updated_at > now() - interval '10 minutes'))), 0)::bigint
$$;

create function private.purchases_blocked(p_player uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.purchase_blocks b where b.player_id = p_player and b.lifted_at is null)
$$;

revoke all on function private.purchases_open(uuid), private.google_linked(uuid), private.purchase_account(uuid),
  private.purchase_week_start(timestamptz), private.purchase_season_start(),
  private.purchase_count(uuid, text, timestamptz), private.purchase_gold(uuid, timestamptz, text),
  private.purchases_blocked(uuid) from public, anon, authenticated;
grant execute on function private.purchases_open(uuid), private.google_linked(uuid), private.purchase_account(uuid),
  private.purchase_week_start(timestamptz), private.purchase_season_start(),
  private.purchase_count(uuid, text, timestamptz), private.purchase_gold(uuid, timestamptz, text),
  private.purchases_blocked(uuid) to service_role;

-- ---------------------------------------------------------------------------------------------
-- RPC dla Edge Functions (tylko service_role)
-- ---------------------------------------------------------------------------------------------

-- Limit żądań, po których serwer pyta Google: CALLS = 30 na 10 minut.
create function public.purchase_call(p_player uuid)
returns void
language plpgsql
volatile
security invoker
set search_path = ''
as $$
declare
  v_calls integer;
begin
  insert into private.purchase_calls as c (player_id, window_start, calls) values (p_player, now(), 1)
  on conflict (player_id) do update set
    window_start = case when c.window_start < now() - interval '10 minutes' then now() else c.window_start end,
    calls = case when c.window_start < now() - interval '10 minutes' then 1 else c.calls + 1 end
  returning c.calls into v_calls;
  if v_calls > 30 then
    raise exception 'rate_limited' using errcode = 'P0001';
  end if;
end;
$$;

-- Płatne oferty dla gracza. Osobno od `shop_catalog`, bo starsza gra pokazałaby je jako darmowe. Bez flagi (i poza
-- kontami testowymi) lista jest pusta.
create function public.purchase_catalog(p_player uuid)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select case when not private.purchases_open(p_player) then jsonb_build_object('open', false, 'offers', '[]'::jsonb)
  else jsonb_build_object(
    'open', true,
    'google', private.google_linked(p_player),
    'blocked', private.purchases_blocked(p_player),
    'season_used', private.purchase_gold(p_player, private.purchase_season_start(), null),
    'season_limit', (select s.season_gold_limit from public.purchase_settings s),
    'week_ends_in', ceil(extract(epoch from
      private.purchase_week_start(private.purchase_week_start(now()) + interval '8 days') - now()))::integer,
    'offers', coalesce((select jsonb_agg(jsonb_build_object(
        'offer_id', o.id, 'group_id', g.id, 'group_name', g.name, 'group_name_en', g.name_en, 'group_icon', g.icon,
        'slot', o.slot, 'name', o.name, 'name_en', o.name_en, 'icon', o.icon, 'product_id', o.play_product_id,
        'gold', o.amount, 'weekly_limit', o.weekly_limit,
        'weekly_used', private.purchase_count(p_player, o.play_product_id, private.purchase_week_start(now())))
      order by g.sort_order, g.id, o.slot)
      from public.shop_offers o join public.shop_groups g on g.id = o.group_id
      where o.play_product_id is not null and o.active and o.archived_at is null
        and g.active and g.archived_at is null and (g.starts_at is null or g.starts_at <= now())
        and (g.ends_at is null or g.ends_at > now())), '[]'::jsonb)) end
$$;

-- Zgoda przed zapłatą: sprawdza wszystko, zanim gracz zapłaci. Ponowne wywołanie oddaje tę samą otwartą zgodę.
create function public.purchase_start(p_player uuid, p_offer bigint)
returns table (intent_id uuid, product_id text, account_id text, gold integer)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  o public.shop_offers%rowtype;
  v_intent uuid;
begin
  -- jedno żądanie naraz na gracza (jak claim_offer)
  perform 1 from public.players p where p.id = p_player for update;
  if not found then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  if not private.purchases_open(p_player) then
    raise exception 'purchases_disabled' using errcode = 'P0001';
  end if;
  if not private.google_linked(p_player) then
    raise exception 'google_required' using errcode = 'P0001';
  end if;
  if private.purchases_blocked(p_player) then
    raise exception 'purchases_blocked' using errcode = 'P0001';
  end if;
  select t.* into o from public.shop_offers t join public.shop_groups g on g.id = t.group_id
  where t.id = p_offer and t.play_product_id is not null and t.active and t.archived_at is null
    and g.active and g.archived_at is null and (g.starts_at is null or g.starts_at <= now())
    and (g.ends_at is null or g.ends_at > now());
  if not found then
    raise exception 'offer_unavailable' using errcode = 'P0001';
  end if;
  if private.purchase_count(p_player, o.play_product_id, private.purchase_week_start(now())) >= o.weekly_limit then
    raise exception 'weekly_limit' using errcode = 'P0001';
  end if;
  if private.purchase_gold(p_player, private.purchase_season_start(), o.play_product_id) + o.amount
      > (select s.season_gold_limit from public.purchase_settings s) then
    raise exception 'season_limit' using errcode = 'P0001';
  end if;
  insert into private.purchase_intents as i (player_id, offer_id, product_id, gold)
  values (p_player, o.id, o.play_product_id, o.amount)
  on conflict (player_id, product_id) where status = 'open'
    do update set offer_id = excluded.offer_id, gold = excluded.gold, updated_at = now()
  returning i.id into v_intent;
  return query select v_intent, o.play_product_id, private.purchase_account(p_player), o.amount;
end;
$$;

-- Stan zakupu odczytany z Google (telefon z tokenem albo powiadomienie, co pierwsze). Flagi i limitów już nie
-- sprawdza: opłacony zakup ze zgodą zawsze daje złoto, raz na token. Wynik: granted, already, refunded, pending,
-- canceled albo no_consent (bez złota i bez consume, więc Google sam zwraca pieniądze).
create function public.purchase_apply(
  p_product text,
  p_token text,
  p_order text,
  p_intent uuid,
  p_account text,
  p_state text,
  p_test boolean,
  p_purchased_at timestamptz
)
returns table (status text, gold integer, consume boolean)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  i private.purchase_intents%rowtype;
  p public.purchases%rowtype;
begin
  if p_state is null or p_state not in ('purchased', 'pending', 'canceled') or p_token is null or p_token = '' then
    raise exception 'bad_state' using errcode = 'P0001';
  end if;
  select t.* into i from private.purchase_intents t where t.id = p_intent;
  if i.id is not null then
    -- telefon i powiadomienie naraz idą po kolei; po blokadzie stan zgody czytamy jeszcze raz
    perform 1 from public.players x where x.id = i.player_id for update;
    select t.* into i from private.purchase_intents t where t.id = p_intent;
  end if;
  select t.* into p from public.purchases t where t.purchase_token = p_token;
  if found then
    return query select case p.status when 'granted' then 'already' else p.status end, p.gold,
      p.status = 'granted' and p.consumed_at is null and p_state = 'purchased';
    return;
  end if;
  if i.id is null or i.product_id is distinct from p_product
      or private.purchase_account(i.player_id) is distinct from p_account
      or not (i.status = 'open' or (i.status = 'pending' and i.purchase_token = p_token)) then
    return query select case when p_state = 'canceled' then 'canceled' else 'no_consent' end, 0, false;
    return;
  end if;
  if p_state <> 'purchased' then
    -- odwołana płatność przy otwartej zgodzie niczego nie zmienia: gracz może zapłacić jeszcze raz
    if p_state = 'pending' or i.status = 'pending' then
      update private.purchase_intents t set status = p_state, purchase_token = p_token,
        updated_at = case when t.status = 'open' then now() else t.updated_at end
      where t.id = i.id;
    end if;
    return query select p_state, 0, false;
    return;
  end if;
  -- czas po blokadzie gracza, nie z początku transakcji: reset, który ją wyprzedził, ma wcześniejszą epokę zamku,
  -- więc `gold_budget` liczy to złoto
  insert into public.purchases (player_id, offer_id, product_id, gold, purchase_token, order_id, test, purchased_at,
    granted_at)
  values (i.player_id, i.offer_id, i.product_id, i.gold, p_token, p_order, coalesce(p_test, false),
    coalesce(p_purchased_at, now()), clock_timestamp());
  update private.purchase_intents t set status = 'used', purchase_token = null, updated_at = now() where t.id = i.id;
  perform private.add_loot_pending(i.player_id, array[0, 0, 0, i.gold]::bigint[]);
  return query select 'granted'::text, i.gold, true;
end;
$$;

-- Google potwierdził consume.
create function public.purchase_consumed(p_token text)
returns void
language sql
volatile
security invoker
set search_path = ''
as $$
  update public.purchases set consumed_at = now() where purchase_token = p_token and consumed_at is null
$$;

-- Zwrot z powiadomienia Google. Złota nie zabiera. REFUND_LIMIT = 3 zwroty w sezonie (od zdjęcia poprzedniej blokady)
-- blokują zakupy. Zwrot zakupu, którego serwer nie zdążył potwierdzić (consume), to zwrot od Google, nie gracza.
create function public.purchase_refund(p_token text)
returns text
language plpgsql
volatile
security invoker
set search_path = ''
as $$
declare
  v_player uuid;
  v_from timestamptz;
begin
  select p.player_id into v_player from public.purchases p where p.purchase_token = p_token;
  if not found then
    return 'unknown';
  end if;
  perform 1 from public.players x where x.id = v_player for update;
  update public.purchases p set status = 'refunded', refunded_at = now()
  where p.purchase_token = p_token and p.status = 'granted';
  if not found then
    return 'already';
  end if;
  select greatest(private.purchase_season_start(), coalesce((select b.lifted_at from public.purchase_blocks b
    where b.player_id = v_player), '-infinity'::timestamptz)) into v_from;
  if (select count(*) from public.purchases p where p.player_id = v_player and p.status = 'refunded'
      and p.consumed_at is not null and p.refunded_at > v_from) >= 3 then
    insert into public.purchase_blocks as b (player_id) values (v_player)
    on conflict (player_id) do update set blocked_at = now(), lifted_at = null, lifted_by = null
    where b.lifted_at is not null;
  end if;
  return 'refunded';
end;
$$;

comment on function public.purchase_call(uuid) is 'Limit żądań o zakup (#893): 30 na 10 minut. Tylko service_role.';
comment on function public.purchase_catalog(uuid) is
  'Płatne oferty, limity i blokada gracza (#893). Tylko service_role (Edge Function purchase).';
comment on function public.purchase_start(uuid, bigint) is
  'Zgoda na zakup przed zapłatą (#893): purchases_disabled, google_required, purchases_blocked, offer_unavailable, weekly_limit, season_limit. Tylko service_role (Edge Function purchase).';
comment on function public.purchase_apply(text, text, text, uuid, text, text, boolean, timestamptz) is
  'Złoto za zakup sprawdzony w Google, raz na token (#893). Tylko service_role (Edge Functions purchase i play_rtdn).';
comment on function public.purchase_consumed(text) is 'Zapisuje consume zakupu (#893). Tylko service_role.';
comment on function public.purchase_refund(text) is
  'Zwrot zakupu i blokada po 3 zwrotach w sezonie (#893). Tylko service_role (Edge Function play_rtdn).';

revoke all on function public.purchase_call(uuid), public.purchase_catalog(uuid), public.purchase_start(uuid, bigint),
  public.purchase_apply(text, text, text, uuid, text, text, boolean, timestamptz), public.purchase_consumed(text),
  public.purchase_refund(text) from public, anon, authenticated;
grant execute on function public.purchase_call(uuid), public.purchase_catalog(uuid), public.purchase_start(uuid, bigint),
  public.purchase_apply(text, text, text, uuid, text, text, boolean, timestamptz), public.purchase_consumed(text),
  public.purchase_refund(text) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Złoto z zakupu a zamek
-- ---------------------------------------------------------------------------------------------

-- Start sezonu kasuje łup czekający. Gracz z atakiem w toku jest zerowany później (`season_reset_castles`), więc złoto
-- kupione już w nowym sezonie wraca do łupu czekającego i czeka na nowy zamek. Do zerowania gracz nie wyda go w Targu
-- (`season_reset_waiting`). „Zacznij od nowa” złoto zabiera.
create function private.players_keep_season_purchases()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_gold bigint;
begin
  select sum(p.gold) into v_gold from public.purchases p
  where p.player_id = new.id and p.status = 'granted' and p.granted_at >= new.castle_reset_at;
  if v_gold > 0 then
    perform private.add_loot_pending(new.id, array[0, 0, 0, v_gold]);
  end if;
  return null;
end;
$$;
revoke all on function private.players_keep_season_purchases() from public, anon, authenticated, service_role;
create trigger players_keep_season_purchases
  after update of castle_season on public.players
  for each row
  when (new.castle_season is distinct from old.castle_season)
  execute function private.players_keep_season_purchases();

-- Jak w `*_siege_upkeep.sql`, plus złoto z zakupów: bez tego zapis zamku z kupionym złotem odpadałby (`gold_unbacked`).
create or replace function private.gold_budget(p_player uuid, p_paid integer)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select 50 + 125
    -- Kupiecka (#107): dodatek do złota z fal PvE ponad PveWaves.REWARDS, tyle, ile naprawdę dał end_wave
    + coalesce((select sum(greatest(coalesce(r.reward[4], 0) - (private.pve_wave_reward(r.wave))[4], 0))
        from public.pve_wave_runs r where r.player_id = p_player and r.status = 'won'
          and r.finished_at >= private.castle_epoch(p_player)), 0)
    + coalesce((select sum(coalesce(a.loot[4], 0)) from public.attacks a
        where a.attacker_id = p_player and a.status = 'finished' and a.finished_at >= private.castle_epoch(p_player)), 0)
    -- sklep: oferta złota (kind 0, resource 3) i złoto z pakietu (kind 1, bundle[4]), #577
    + coalesce((select sum(case when c.kind = 1 then coalesce(c.bundle[4], 0)
          when c.resource = 3 then c.amount else 0 end) from public.shop_claims c
        where c.player_id = p_player and c.claimed_at >= private.castle_epoch(p_player)), 0)
    + coalesce((select sum(m.reward[4]) from public.mail_messages m
        where m.recipient_id = p_player and m.claimed_at >= private.castle_epoch(p_player)), 0)
    -- Poborca podatkowy (#372): złoto wypłacone ze skrzyni przez claim_tax; reset zamku kasuje wiersz
    -- zamku razem z sumą, więc liczy się od nowa
    + coalesce((select t.paid from public.castle_tax t where t.player_id = p_player), 0)
    -- Dar władcy (#49): złoto z odbiorów od początku liczenia zamku
    + coalesce((select sum(l.reward[4]) from public.login_reward_claims l
        where l.player_id = p_player and l.claimed_at >= private.castle_epoch(p_player)), 0)
    -- zakupy za pieniądze (#893) od początku liczenia; zwrot złota nie zabiera, więc liczy się każdy status
    + coalesce((select sum(p.gold) from public.purchases p
        where p.player_id = p_player and p.granted_at >= private.castle_epoch(p_player)), 0)
    - 50 * coalesce(p_paid, 0)
    -- cena w złocie z odbioru oferty od początku liczenia: generał ze sklepu (#599) i oferta wozu kupca (#268)
    - coalesce((select sum(c.price_gold) from public.shop_claims c
        where c.player_id = p_player and c.price_gold is not null
          and c.claimed_at >= private.castle_epoch(p_player)), 0)
    -- płatne zmiany doktryny (#107): CHANGE_GOLD = 100 za każdą, liczba zapisana przez wyzwalacz
    - 100 * coalesce((select c.doctrine_paid from public.castles c where c.player_id = p_player), 0)
    -- miejsca ponad limit budynków (#1025): BUILDING_SLOT_GOLD narastająco, zapisane przez wyzwalacz. Przy zapisie,
    -- który kupuje miejsce, wiersz zamku ma jeszcze stare `building_slots`, więc ten zapis budżet liczy bez nowego
    -- zakupu; cenę i tak wymusza bilans (`private.build_flow`: złoto musi zejść o cenę), a kolejny zapis widzi pełny koszt
    - coalesce((select private.building_slots_gold(c.building_slots) from public.castles c where c.player_id = p_player), 0)
    -- zamiana perka władcy (#39): SWAP_GOLD = 500 raz, stan zapisany przez wyzwalacz
    - 500 * coalesce((select case when c.ruler_perk_swap = 2 then 1 else 0 end from public.castles c
        where c.player_id = p_player), 0)
    -- szybka bitwa (#260): QUICK_BATTLE_GOLD = 5 za każdy szybki atak (PvP i zamek-bot) i każdą szybką falę PvE
    -- od początku liczenia; po resecie zamku liczy się od nowa
    - 5 * (select count(*) from public.attacks a
        where a.attacker_id = p_player and a.quick and a.started_at >= private.castle_epoch(p_player))
    - 5 * (select count(*) from public.pve_wave_runs r
        where r.player_id = p_player and r.quick and r.started_at >= private.castle_epoch(p_player))
    -- utrzymanie machin (#535): suma opłat zapisana przez wyzwalacz castles_siege_upkeep
    - coalesce((select c.siege_upkeep_paid from public.castles c where c.player_id = p_player), 0)
$$;

-- ---------------------------------------------------------------------------------------------
-- Retencja
-- ---------------------------------------------------------------------------------------------

-- Zakupy: 5 lat po końcu roku zakupu. Zgody: 30 dni od ostatniej zmiany.
create function private.purge_purchases()
returns void
language sql
volatile
security definer
set search_path = ''
as $$
  delete from public.purchases p where p.purchased_at
    < (date_trunc('year', now() at time zone 'Europe/Warsaw') - interval '5 years') at time zone 'Europe/Warsaw';
  delete from private.purchase_intents i where i.updated_at < now() - interval '30 days';
$$;
revoke all on function private.purge_purchases() from public, anon, authenticated, service_role;
select cron.unschedule(jobid) from cron.job where jobname = 'purge_purchases';
select cron.schedule('purge_purchases', '37 3 * * *', 'select private.purge_purchases()');

-- ---------------------------------------------------------------------------------------------
-- Oferty startowe (ADR 0116 pkt 3, ADR 0167): widać je dopiero po włączeniu flagi `purchases`
-- ---------------------------------------------------------------------------------------------

with g as (
  insert into public.shop_groups (name, name_en, sort_order, active, icon)
  values ('Złoto', 'Gold', 100, true, 'coins') returning id
)
insert into public.shop_offers (group_id, slot, name, name_en, kind, resource, amount, play_product_id, weekly_limit, active)
select g.id, 1, 'Garść złota', 'Handful of gold', 0, 3, 50, 'gold_50', 6, true from g
union all
select g.id, 2, 'Sakwa złota', 'Purse of gold', 0, 3, 150, 'gold_150', 6, true from g
union all
select g.id, 3, 'Kufer złota', 'Chest of gold', 0, 3, 400, 'gold_400', 6, true from g;
