-- Sprzedaż Mieszka I i Jana III za pieniądze (#1357, ADR 0238 pkt 10): cztery oferty, po jednej na portret.
--
-- - Oferta: kosmetyka (kind 8) z elementem `ruler_portrait`, `play_product_id` i bez ceny w złocie oraz bez limitu tygodnia,
--   jak u wikingów (#1217). Migracja nie dodaje żadnej oferty: widać je dopiero z ofertą z panelu admina i flagą
--   `purchases` (konta testowe bez flagi).
-- - Dwie ceny: każdy portret ma w Play Console produkt pełny (`ruler_<władca>_<a|b>`: władca, dekoracje i portret) i tańszy
--   (`portrait_<władca>_<a|b>`: sam portret). Oferta zna tylko pełny, a produkt dla gracza wybiera serwer: tańszy dostaje
--   ten, kto ma już władcę, także od admina. Telefon nie podaje produktu przy zgodzie.
-- - Zgoda: posiadany portret to `already_owned`, a płatność w toku za którykolwiek portret tego władcy `purchase_pending`.
-- - Przyznanie: odblokowanie portretu ze źródłem `cash`, raz na token; władcę i dekoracje dokładają wyzwalacze (#1352).
--   Produkt inny niż ten, który należy się w chwili zapłaty (tańszy bez władcy albo pełny, gdy władca już jest):
--   `no_consent`, bez consume, więc Google oddaje pieniądze i nikt nie płaci dwa razy pełnej ceny.
-- - Zwrot zabiera kupiony portret, a władcę dopiero z ostatnim portretem. Znane i przyjęte: kto kupi oba portrety i zwróci
--   droższy, zostaje z władcą za niższą cenę. Zwrot liczy się do blokady po 3 zwrotach.
--
-- KONTRAKT z klientem (Edge Function `purchase`): oferta portretu w katalogu ma `gold` i `weekly_limit` null oraz pola
-- `ruler` (`mieszko` | `jan`), `portrait` (0 | 1), `owned` i `pending`; `product_id` to produkt tego gracza.
-- Starsza gra pomija ofertę z nieznanym produktem (`BillingNet.offer_from`).
-- KONTRAKT z panelem admina (`castle_defender_admin`): `kind` 8, `cosmetic_kind` `ruler_portrait`, `cosmetic_item` 4..7,
-- `play_product_id` `ruler_mieszko_a` | `ruler_mieszko_b` | `ruler_jan_a` | `ruler_jan_b`, reszta jak przy wikingach.
-- Błędy te same: `cosmetic_not_for_sale`, `ruler_product`, `cosmetic_not_merchant`, CHECK 23514.
-- `purchases.ruler_portrait`: kupiony portret, wtedy `gold` 0 i `ruler` puste.
--
-- Funkcje jak w `20270504110000_viking_sales.sql`, a `shop_offers_ad` jak w `20270512100000_ad_weekly_build.sql`;
-- `create or replace` zostawia uprawnienia. Bez nowych tabel. Dane gracza: `ruler_portrait` przy zgodzie i zakupie (bez
-- danych osobowych), retencja i kasowanie jak w `*_purchases.sql`. Bez wpływu na symulację.
-- pgTAP: `supabase/tests/database/polish_sales_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Katalog i pomocnicze funkcje
-- ---------------------------------------------------------------------------------------------

update public.cosmetic_items set obtained = '{admin,cash}' where kind = 'ruler_portrait' and item between 4 and 7;

-- Produkt Google Play portretu `p_item` (id władcy * 2 + wygląd): pełny albo tańszy, dla posiadacza władcy.
create function private.portrait_product(p_item integer, p_second boolean)
returns text
language sql
immutable
set search_path = ''
as $$
  select case when p_second then 'portrait_' else 'ruler_' end
    || (private.castle_ruler_ids())[p_item / 2 + 1] || case p_item % 2 when 0 then '_a' else '_b' end
$$;

create function private.owns_item(p_player uuid, p_kind text, p_item integer)
returns boolean
language sql
stable
set search_path = ''
as $$
  select exists (select 1 from public.entitlements e
    where e.player_id = p_player and e.kind = p_kind and e.item = p_item)
$$;

-- Produkt, za który ten gracz płaci w ofercie: przy portrecie tańszy, gdy ma już władcę.
create function private.offer_product(p_player uuid, p_kind text, p_item integer, p_product text)
returns text
language sql
stable
set search_path = ''
as $$
  select case when p_kind = 'ruler_portrait'
    then private.portrait_product(p_item, private.owns_item(p_player, 'ruler', p_item / 2)) else p_product end
$$;

-- ---------------------------------------------------------------------------------------------
-- Zgody i zakupy
-- ---------------------------------------------------------------------------------------------

alter table private.purchase_intents
  add column ruler_portrait smallint check (ruler_portrait between 4 and 7),
  drop constraint purchase_intents_gold_check,
  add constraint purchase_intents_gold_check check (num_nonnulls(ruler, ruler_portrait) <= 1
    and case when num_nonnulls(ruler, ruler_portrait) = 0 then gold > 0 else gold = 0 end);
alter table public.purchases
  add column ruler_portrait smallint check (ruler_portrait between 4 and 7),
  drop constraint purchases_gold_check,
  add constraint purchases_gold_check check (num_nonnulls(ruler, ruler_portrait) <= 1
    and case when num_nonnulls(ruler, ruler_portrait) = 0 then gold > 0 else gold = 0 end);
comment on column private.purchase_intents.ruler_portrait is
  'Kupowany portret władcy (#1357): item z cosmetic_items, kind ruler_portrait; pusty przy złocie i wikingach.';
comment on column public.purchases.ruler_portrait is
  'Kupiony portret władcy (#1357): item z cosmetic_items, kind ruler_portrait (4 i 5 Mieszko, 6 i 7 Jan), wtedy gold = 0; pusty przy złocie i wikingach.';
grant select (ruler_portrait) on public.purchases to authenticated;

-- Czy Google czeka na pieniądze za którykolwiek portret władcy `p_ruler` (najdłużej 7 dni, jak w `private.purchase_pending`).
create function private.portrait_pending(p_player uuid, p_ruler integer)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from private.purchase_intents i
    where i.player_id = p_player and i.ruler_portrait / 2 = p_ruler and i.status = 'pending'
      and i.updated_at > now() - interval '7 days')
$$;

revoke all on function private.portrait_product(integer, boolean), private.owns_item(uuid, text, integer),
  private.offer_product(uuid, text, integer, text), private.portrait_pending(uuid, integer) from public, anon, authenticated;
grant execute on function private.portrait_product(integer, boolean), private.owns_item(uuid, text, integer),
  private.offer_product(uuid, text, integer, text), private.portrait_pending(uuid, integer) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Oferty
-- ---------------------------------------------------------------------------------------------

-- Jak w `*_ad_weekly_build.sql`, plus portret władcy za pieniądze; złoto nie z produktem władcy ani portretu.
alter table public.shop_offers drop constraint shop_offers_ad;
alter table public.shop_offers add constraint shop_offers_ad check (coalesce(
  (play_product_id is null and weekly_limit is null and (
    (ad and daily_limit >= 1 and (cooldown_minutes is null or (not seal and kind not in (6, 7))))
    or (not ad and daily_limit is null and cooldown_minutes is not null)))
  or (play_product_id is not null and not ad and daily_limit is null and cooldown_minutes is null and price_gold is null
    and ((kind = 0 and resource = 3 and weekly_limit between 1 and 100 and play_product_id not like 'ruler\_%'
        and play_product_id not like 'portrait\_%')
      or (kind = 8 and cosmetic_kind in ('ruler', 'ruler_portrait') and weekly_limit is null))), false)
);
comment on column public.shop_offers.play_product_id is
  'Produkt jednorazowy z Play Console: oferta za pieniądze, czyli złoto (#893, kind 0, resource 3), władca (#1217, kind 8, ruler_jarl | ruler_konung) albo portret władcy (#1357, kind 8, ruler_<władca>_<a|b>; tańszy portrait_<władca>_<a|b> wybiera serwer). Pusty dla zwykłych ofert.';

-- Jak w `*_viking_sales.sql`, plus portret: tylko z pełnym produktem tego portretu.
create or replace function private.shop_offer_cosmetic_check()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.kind = 8 and new.cosmetic_kind is not null and new.cosmetic_item is not null then
    if not exists (select 1 from public.cosmetic_items ci
        where ci.kind = new.cosmetic_kind and ci.item = new.cosmetic_item
          and case when new.play_product_id is null then 'shop' else 'cash' end = any (ci.obtained)) then
      raise exception 'cosmetic_not_for_sale' using errcode = 'P0001';
    end if;
    if new.cosmetic_kind = 'ruler'
        and new.play_product_id is distinct from 'ruler_' || (private.viking_ruler_ids())[new.cosmetic_item + 1] then
      raise exception 'ruler_product' using errcode = 'P0001';
    end if;
    if new.cosmetic_kind = 'ruler_portrait'
        and new.play_product_id is distinct from private.portrait_product(new.cosmetic_item, false) then
      raise exception 'ruler_product' using errcode = 'P0001';
    end if;
    if exists (select 1 from public.shop_groups g where g.id = new.group_id and g.merchant) then
      raise exception 'cosmetic_not_merchant' using errcode = 'P0001';
    end if;
  end if;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------------------------
-- RPC zakupów: jak w `*_viking_sales.sql`, plus portret władcy
-- ---------------------------------------------------------------------------------------------

create or replace function public.purchase_catalog(p_player uuid)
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
        'slot', o.slot, 'name', o.name, 'name_en', o.name_en, 'icon', o.icon,
        'product_id', private.offer_product(p_player, o.cosmetic_kind, o.cosmetic_item, o.play_product_id),
        'gold', o.amount, 'weekly_limit', o.weekly_limit,
        'weekly_used', private.purchase_count(p_player, o.play_product_id, private.purchase_week_start(now())))
        || case when o.cosmetic_kind = 'ruler' then jsonb_build_object(
          'ruler', (private.viking_ruler_ids())[o.cosmetic_item + 1],
          'owned', exists (select 1 from public.entitlements e
            where e.player_id = p_player and e.kind = 'ruler' and e.item = o.cosmetic_item),
          'pending', private.purchase_pending(p_player, o.play_product_id))
        when o.cosmetic_kind = 'ruler_portrait' then jsonb_build_object(
          'ruler', (private.castle_ruler_ids())[o.cosmetic_item / 2 + 1],
          'portrait', o.cosmetic_item % 2,
          'owned', private.owns_item(p_player, 'ruler_portrait', o.cosmetic_item),
          'pending', private.portrait_pending(p_player, o.cosmetic_item / 2)) else '{}'::jsonb end
      order by g.sort_order, g.id, o.slot)
      from public.shop_offers o join public.shop_groups g on g.id = o.group_id
      where o.play_product_id is not null and o.active and o.archived_at is null
        and g.active and g.archived_at is null and (g.starts_at is null or g.starts_at <= now())
        and (g.ends_at is null or g.ends_at > now())), '[]'::jsonb)) end
$$;

create or replace function public.purchase_start(p_player uuid, p_offer bigint)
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
  v_product text;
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
  v_product := private.offer_product(p_player, o.cosmetic_kind, o.cosmetic_item, o.play_product_id);
  if o.cosmetic_kind = 'ruler_portrait' then
    -- portret: raz na konto; płatność w toku za drugi portret też wstrzymuje, bo po niej ten będzie tańszy
    if private.owns_item(p_player, 'ruler_portrait', o.cosmetic_item) then
      raise exception 'already_owned' using errcode = 'P0001';
    end if;
    if private.portrait_pending(p_player, o.cosmetic_item / 2) then
      raise exception 'purchase_pending' using errcode = 'P0001';
    end if;
  elsif o.kind = 8 then
    -- władca: raz na konto, bez limitów złota
    if exists (select 1 from public.entitlements e
        where e.player_id = p_player and e.kind = 'ruler' and e.item = o.cosmetic_item) then
      raise exception 'already_owned' using errcode = 'P0001';
    end if;
    if private.purchase_pending(p_player, o.play_product_id) then
      raise exception 'purchase_pending' using errcode = 'P0001';
    end if;
  else
    if private.purchase_count(p_player, o.play_product_id, private.purchase_week_start(now())) >= o.weekly_limit then
      raise exception 'weekly_limit' using errcode = 'P0001';
    end if;
    if private.purchase_gold(p_player, private.purchase_season_start(), o.play_product_id) + o.amount
        > (select s.season_gold_limit from public.purchase_settings s) then
      raise exception 'season_limit' using errcode = 'P0001';
    end if;
  end if;
  insert into private.purchase_intents as i (player_id, offer_id, product_id, gold, ruler, ruler_portrait)
  values (p_player, o.id, v_product, coalesce(o.amount, 0),
    case when o.cosmetic_kind = 'ruler' then o.cosmetic_item end,
    case when o.cosmetic_kind = 'ruler_portrait' then o.cosmetic_item end)
  on conflict (player_id, product_id) where status = 'open'
    do update set offer_id = excluded.offer_id, gold = excluded.gold, ruler = excluded.ruler,
      ruler_portrait = excluded.ruler_portrait, updated_at = now()
  returning i.id into v_intent;
  return query select v_intent, v_product, private.purchase_account(p_player), coalesce(o.amount, 0);
end;
$$;

create or replace function public.purchase_apply(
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
  if i.ruler is not null then
    insert into public.entitlements (player_id, kind, item, source)
    values (i.player_id, 'ruler', i.ruler, 'cash')
    on conflict do nothing;
    if not found then
      -- gracz dostał władcę już po zgodzie (np. od admina): bez consume Google sam odda pieniądze
      return query select 'no_consent'::text, 0, false;
      return;
    end if;
  end if;
  if i.ruler_portrait is not null then
    -- produkt musi być ten, który należy się teraz: tańszy nie po zwrocie władcy, a pełny nie po zakupie drugiego
    -- portretu (dwie zgody naraz); pieniądze oddaje Google, a gracz może kupić jeszcze raz we właściwej cenie
    if i.product_id is distinct from private.offer_product(i.player_id, 'ruler_portrait', i.ruler_portrait, null) then
      return query select 'no_consent'::text, 0, false;
      return;
    end if;
    insert into public.entitlements (player_id, kind, item, source)
    values (i.player_id, 'ruler_portrait', i.ruler_portrait, 'cash')
    on conflict do nothing;
    if not found then
      return query select 'no_consent'::text, 0, false;
      return;
    end if;
  end if;
  -- czas po blokadzie gracza, nie z początku transakcji: reset, który ją wyprzedził, ma wcześniejszą epokę zamku,
  -- więc `gold_budget` liczy to złoto
  insert into public.purchases (player_id, offer_id, product_id, gold, ruler, ruler_portrait, purchase_token,
    order_id, test, purchased_at, granted_at)
  values (i.player_id, i.offer_id, i.product_id, i.gold, i.ruler, i.ruler_portrait, p_token, p_order, coalesce(p_test, false),
    coalesce(p_purchased_at, now()), clock_timestamp());
  update private.purchase_intents t set status = 'used', purchase_token = null, updated_at = now() where t.id = i.id;
  if i.ruler is null and i.ruler_portrait is null then
    perform private.add_loot_pending(i.player_id, array[0, 0, 0, i.gold]::bigint[]);
  end if;
  return query select 'granted'::text, i.gold, true;
end;
$$;

create or replace function public.purchase_refund(p_token text)
returns text
language plpgsql
volatile
security invoker
set search_path = ''
as $$
declare
  v_player uuid;
  v_ruler smallint;
  v_portrait smallint;
  v_from timestamptz;
begin
  select p.player_id into v_player from public.purchases p where p.purchase_token = p_token;
  if not found then
    return 'unknown';
  end if;
  perform 1 from public.players x where x.id = v_player for update;
  update public.purchases p set status = 'refunded', refunded_at = now()
  where p.purchase_token = p_token and p.status = 'granted'
  returning p.ruler, p.ruler_portrait into v_ruler, v_portrait;
  if not found then
    return 'already';
  end if;
  -- dekoracje i władcę obecnego zamku cofają wyzwalacze na `entitlements`; władca nadany przez admina zostaje
  if v_ruler is not null then
    delete from public.entitlements e
    where e.player_id = v_player and e.kind = 'ruler' and e.item = v_ruler and e.source = 'cash';
  end if;
  -- władcę zabiera wyzwalacz na `entitlements`, gdy to był ostatni portret
  if v_portrait is not null then
    delete from public.entitlements e
    where e.player_id = v_player and e.kind = 'ruler_portrait' and e.item = v_portrait and e.source = 'cash';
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

comment on function public.purchase_start(uuid, bigint) is
  'Zgoda na zakup przed zapłatą (#893, #1217, #1357): purchases_disabled, google_required, purchases_blocked, offer_unavailable, złoto: weekly_limit, season_limit, władca i portret: already_owned, purchase_pending. Produkt portretu zależy od tego, czy gracz ma władcę. Tylko service_role (Edge Function purchase).';
comment on function public.purchase_apply(text, text, text, uuid, text, text, boolean, timestamptz) is
  'Złoto, władca (#1217) albo portret władcy (#1357) za zakup sprawdzony w Google, raz na token (#893). Tylko service_role (Edge Functions purchase i play_rtdn).';
comment on function public.purchase_refund(text) is
  'Zwrot zakupu i blokada po 3 zwrotach w sezonie (#893); złoto zostaje, kupiony władca (#1217) i portret (#1357) znikają, a z ostatnim portretem jego władca. Tylko service_role (Edge Function play_rtdn).';
