-- #451: nazwy grup i ofert Targu po angielsku (ADR 0118). Grupa i oferta mają opcjonalną kolumnę `name_en`
-- (null albo 1–24 znaki, jak `name`). Nazwa polska zostaje wymagana. `shop_catalog()` i `ad_catalog()` zwracają obie nazwy,
-- a gra wybiera według języka gracza: EN, potem PL, potem nazwa domyślna z danych gry (ShopNet).
-- Istniejące grupy i oferty zostają z `name_en = null`, więc gracz EN widzi nazwę polską.
--
-- Uprawnienia: SELECT, INSERT i UPDATE kolumny `name_en` dostaje `authenticated` jak pozostałe kolumny sklepu;
-- zapis ogranicza się do admina przez istniejące polityki RLS (`public.is_admin()`). To nie są dane gracza.
-- pgTAP: `supabase/tests/database/shop_names_en_test.sql`.
--
-- KONTRAKT z panelem admina (`castle_defender_admin`): nowa kolumna `name_en` w `shop_groups` i `shop_offers`.
-- Migrację wgrywa się PRZED wydaniem panelu z polem „Nazwa EN”. Starszy klient pomija nowe kolumny katalogu.
-- ---------------------------------------------------------------------------------------------

alter table public.shop_groups add column name_en text
  constraint shop_groups_name_en check (name_en is null or char_length(name_en) between 1 and 24);
alter table public.shop_offers add column name_en text
  constraint shop_offers_name_en check (name_en is null or char_length(name_en) between 1 and 24);

comment on column public.shop_groups.name_en is
  'Nazwa grupy po angielsku (#451, ADR 0118); null: gra pokazuje graczowi EN nazwę polską.';
comment on column public.shop_offers.name_en is
  'Nazwa oferty po angielsku (#451, ADR 0118); null: gra pokazuje graczowi EN nazwę polską.';

grant select (name_en), insert (name_en), update (name_en) on public.shop_groups to authenticated;
grant select (name_en), insert (name_en), update (name_en) on public.shop_offers to authenticated;

drop function public.shop_catalog();

create function public.shop_catalog()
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
  name_en text
)
language sql
stable
security invoker
set search_path = ''
as $$
  select g.id, g.name, g.sort_order, o.id, o.slot, o.name, o.resource, o.amount, o.cooldown_minutes,
    case when c.last_at + make_interval(mins => o.cooldown_minutes) > now()
      then c.last_at + make_interval(mins => o.cooldown_minutes) end,
    now(), o.kind, o.bundle, o.build_minutes, g.icon, o.icon, o.general, o.price_gold, g.name_en, o.name_en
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
  'Sklep w Targu (#408, #577, #673, #33, #599, #451): widoczne grupy i zwykłe oferty (bez ofert za reklamę) z next_available_at gracza, czasem serwera, rodzajem i ceną generała ze sklepu oraz nazwami po angielsku.';
revoke all on function public.shop_catalog() from public, anon, authenticated;
grant execute on function public.shop_catalog() to authenticated;

-- Oferty za reklamę (#33) są w tych samych tabelach i w tym samym panelu Targu: ich katalog też podaje `name_en`.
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
  name_en text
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
    now(), g.name_en, o.name_en
  from public.shop_groups g
  join public.shop_offers o on o.group_id = g.id
  where g.active and g.archived_at is null and (g.starts_at is null or g.starts_at <= now())
    and (g.ends_at is null or g.ends_at > now())
    and o.ad and o.active and o.archived_at is null
  order by g.sort_order, g.id, o.slot
$$;

comment on function public.ad_catalog() is
  'Oferty za reklamę z nagrodą (#33): widoczne oferty z ad = true, liczniki doby gracza (oferta i łącznie), koniec doby Europe/Warsaw i nazwy po angielsku (#451).';
revoke all on function public.ad_catalog() from public, anon, authenticated;
grant execute on function public.ad_catalog() to authenticated;
