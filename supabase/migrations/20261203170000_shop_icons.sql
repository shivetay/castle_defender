-- #673: ikony sklepu w Targu (ADR 0066). Grupa i oferta mogą mieć ikonę z zestawu PixelIcons.SHOP_ICONS
-- (12×12, rysowane w kodzie gry). Kolumna `icon` jest opcjonalna: null to ikona domyślna (surowiec, wóz,
-- klepsydra), więc istniejące grupy i oferty wyglądają jak dotąd.
--
-- Klucze (kolejność i nazwy jak PixelIcons.SHOP_ICON_KEYS; zgodność pilnuje `tests/test_shop_icons.gd` po
-- znaczniku SHOP_ICON_KEYS niżej): coins, purse, grain_sack, treasure_chest, crate, jug, flask, bundle, log,
-- stone_block. CHECK odrzuca inny tekst. Gra pomija nieznany klucz (ShopNet), więc nowy klucz dodany najpierw
-- na serwerze nie psuje starszego klienta.
--
-- Uprawnienia: SELECT, INSERT i UPDATE kolumny `icon` dostaje `authenticated` jak pozostałe kolumny sklepu;
-- zapis ogranicza się do admina przez istniejące polityki RLS (`public.is_admin()`). `shop_catalog()` zwraca
-- `group_icon` i `icon`. To nie są dane gracza. pgTAP: `supabase/tests/database/shop_icons_test.sql`.
--
-- KONTRAKT z panelem admina (`castle_defender_admin`): nowa kolumna `icon` w `shop_groups` i `shop_offers`.
-- Migrację wgrywa się PRZED wydaniem panelu z wyborem ikony. `min_code` bez zmian.
-- ---------------------------------------------------------------------------------------------

-- SHOP_ICON_KEYS
alter table public.shop_groups add column icon text
  constraint shop_groups_icon check (icon is null or icon in ('coins', 'purse', 'grain_sack', 'treasure_chest',
    'crate', 'jug', 'flask', 'bundle', 'log', 'stone_block'));
alter table public.shop_offers add column icon text
  constraint shop_offers_icon check (icon is null or icon in ('coins', 'purse', 'grain_sack', 'treasure_chest',
    'crate', 'jug', 'flask', 'bundle', 'log', 'stone_block'));

grant select (icon), insert (icon), update (icon) on public.shop_groups to authenticated;
grant select (icon), insert (icon), update (icon) on public.shop_offers to authenticated;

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
    and o.active and o.archived_at is null
  order by g.sort_order, g.id, o.slot
$$;

comment on function public.shop_catalog() is
  'Sklep w Targu (#408, #577, #673): widoczne grupy i oferty (typ, pakiet, minuty, ikony) z next_available_at gracza i czasem serwera.';
revoke all on function public.shop_catalog() from public, anon, authenticated;
grant execute on function public.shop_catalog() to authenticated;
