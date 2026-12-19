-- Sprzedaż władców wikingów za pieniądze (#1217, ADR 0192 pkt 11-13, ADR 0167): Jarl i Konung jako dwa trwałe produkty
-- Google Play, raz na konto gry.
--
-- - Oferta: kosmetyka (kind 8) z elementem `ruler`, `play_product_id` i bez ceny w złocie oraz bez limitu tygodnia.
--   Migracja nie dodaje żadnej oferty: władców widać dopiero po dodaniu oferty w panelu admina i włączeniu flagi
--   `purchases` (konta testowe bez flagi).
-- - Zgoda: posiadany władca, także od admina, to `already_owned`, a płatność w toku `purchase_pending`. Limity złota
--   (tydzień, sezon) władcy nie dotyczą i władca ich nie zajmuje.
-- - Przyznanie: odblokowanie ze źródłem `cash`, raz na token. Dekoracje dokłada wyzwalacz `entitlements_ruler_looks_*`.
--   Władca zdobyty już po zgodzie: `no_consent`, bez consume, więc Google oddaje pieniądze.
-- - Zwrot: zabiera tylko odblokowanie z zakupu. Wyzwalacze cofają dekoracje i ustawiają Kasztelana w obecnym zamku.
--   Trwający atak ma władcę zapisanego przy starcie (`attacks.attacker_ruler`, `defender_ruler`). Liczy się do blokady
--   po 3 zwrotach.
--
-- KONTRAKT z klientem (Edge Function `purchase`): oferta władcy w katalogu ma `gold` i `weekly_limit` null oraz pola
-- `ruler` (`jarl` | `konung`), `owned` i `pending`; zgoda i potwierdzenie mają `gold` 0. Starsza gra pomija ofertę bez
-- złota (`BillingNet.offer_from`).
-- KONTRAKT z panelem admina (`castle_defender_admin`): oferta władcy to `kind` 8, `cosmetic_kind` `ruler`,
-- `cosmetic_item` 0 | 1, `play_product_id` `ruler_jarl` | `ruler_konung`, `price_gold`, `weekly_limit`, `daily_limit`
-- i `cooldown_minutes` puste. Błędy: `cosmetic_not_for_sale`, `ruler_product`, `cosmetic_not_merchant`, CHECK 23514.
-- Katalog: nowa wartość `cash` w `obtained`. `purchases.ruler`: kupiony władca, wtedy `gold` 0.
--
-- Dane gracza: `ruler` przy zgodzie i zakupie (bez danych osobowych), retencja i kasowanie jak w `*_purchases.sql`.
-- Bez wpływu na symulację. pgTAP: `supabase/tests/database/viking_sales_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Katalog: władcy na sprzedaż za pieniądze
-- ---------------------------------------------------------------------------------------------

alter table public.cosmetic_items
  drop constraint cosmetic_items_obtained_check,
  add constraint cosmetic_items_obtained_check check (cardinality(obtained) >= 1
    and obtained <@ array['league', 'shop', 'admin', 'ruler', 'cash']);
comment on table public.cosmetic_items is
  'Katalog kosmetyki (#60, ADR 0158) i władców (#1211, #1212, #1217, ADR 0192) dla panelu admina: kind portrait_set | portrait_ornament | ruler, item = id (jak w entitlements), kategoria, podkategoria, nazwa PL/EN, obtained: league | shop (za złoto) | admin | ruler (tylko razem z władcą) | cash (za pieniądze). Admin tylko czyta; nowy element dodaje migracja razem z rysunkiem w kodzie.';
update public.cosmetic_items set obtained = '{admin,cash}' where kind = 'ruler' and item in (0, 1);

-- ---------------------------------------------------------------------------------------------
-- Oferty
-- ---------------------------------------------------------------------------------------------

-- Jak w `*_shop_cosmetics.sql`, a kosmetyka ma albo cenę w złocie, albo produkt Google Play.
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
    and build_percent is null and boost_minutes is null)
  or (kind = 8 and not ad and resource is null and amount is null and bundle is null and build_minutes is null
    and build_percent is null and boost_minutes is null
    and (price_gold >= 1 or (price_gold is null and play_product_id is not null))), false)
);

-- Jak w `*_purchases.sql`, a za pieniądze oprócz złota także władca: bez limitu tygodnia, bo kupuje się go raz.
alter table public.shop_offers drop constraint shop_offers_ad;
alter table public.shop_offers add constraint shop_offers_ad check (coalesce(
  (play_product_id is null and weekly_limit is null and (
    (ad and daily_limit >= 1 and cooldown_minutes is null)
    or (not ad and daily_limit is null and cooldown_minutes is not null)))
  or (play_product_id is not null and not ad and daily_limit is null and cooldown_minutes is null and price_gold is null
    and ((kind = 0 and resource = 3 and weekly_limit between 1 and 100 and play_product_id not like 'ruler\_%')
      or (kind = 8 and cosmetic_kind = 'ruler' and weekly_limit is null))), false)
);
comment on column public.shop_offers.play_product_id is
  'Produkt jednorazowy z Play Console: oferta za pieniądze, czyli złoto (#893, kind 0, resource 3) albo władca (#1217, kind 8, ruler_jarl | ruler_konung). Pusty dla zwykłych ofert.';
comment on column public.shop_offers.weekly_limit is
  'Złoto za pieniądze (#893): ile razy gracz kupi je w tygodniu (od poniedziałku, Europe/Warsaw), 1..100. Pusty przy władcy (#1217), bo kupuje się go raz.';

-- Jak w `*_shop_cosmetics.sql`, plus władca za pieniądze: element z `cash` i produkt tego właśnie władcy.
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
    if exists (select 1 from public.shop_groups g where g.id = new.group_id and g.merchant) then
      raise exception 'cosmetic_not_merchant' using errcode = 'P0001';
    end if;
  end if;
  return new;
end;
$$;
drop trigger shop_offers_cosmetic on public.shop_offers;
create trigger shop_offers_cosmetic
  before insert or update of group_id, kind, cosmetic_kind, cosmetic_item, play_product_id on public.shop_offers
  for each row execute function private.shop_offer_cosmetic_check();

-- ---------------------------------------------------------------------------------------------
-- Zgody i zakupy: złoto albo władca
-- ---------------------------------------------------------------------------------------------

alter table private.purchase_intents
  add column ruler smallint check (ruler >= 0),
  drop constraint purchase_intents_gold_check,
  add constraint purchase_intents_gold_check check ((ruler is null and gold > 0) or (ruler is not null and gold = 0));
alter table public.purchases
  add column ruler smallint check (ruler >= 0),
  drop constraint purchases_gold_check,
  add constraint purchases_gold_check check ((ruler is null and gold > 0) or (ruler is not null and gold = 0));
comment on column private.purchase_intents.ruler is 'Kupowany władca (#1217): item z cosmetic_items, kind ruler; pusty przy złocie.';
comment on column public.purchases.ruler is
  'Kupiony władca (#1217): item z cosmetic_items, kind ruler (0 Jarl, 1 Konung), wtedy gold = 0; pusty przy złocie.';
grant select (ruler) on public.purchases to authenticated;

-- Czy Google czeka na pieniądze za ten produkt (najdłużej 7 dni, jak w `private.purchase_count`).
create function private.purchase_pending(p_player uuid, p_product text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from private.purchase_intents i
    where i.player_id = p_player and i.product_id = p_product and i.status = 'pending'
      and i.updated_at > now() - interval '7 days')
$$;
revoke all on function private.purchase_pending(uuid, text) from public, anon, authenticated;
grant execute on function private.purchase_pending(uuid, text) to service_role;

-- ---------------------------------------------------------------------------------------------
-- RPC zakupów (`create or replace` zostawia uprawnienia)
-- ---------------------------------------------------------------------------------------------

-- Jak w `*_purchases.sql`, plus `ruler`, `owned` i `pending` przy ofercie władcy.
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
        'slot', o.slot, 'name', o.name, 'name_en', o.name_en, 'icon', o.icon, 'product_id', o.play_product_id,
        'gold', o.amount, 'weekly_limit', o.weekly_limit,
        'weekly_used', private.purchase_count(p_player, o.play_product_id, private.purchase_week_start(now())))
        || case when o.kind = 8 then jsonb_build_object(
          'ruler', (private.viking_ruler_ids())[o.cosmetic_item + 1],
          'owned', exists (select 1 from public.entitlements e
            where e.player_id = p_player and e.kind = 'ruler' and e.item = o.cosmetic_item),
          'pending', private.purchase_pending(p_player, o.play_product_id)) else '{}'::jsonb end
      order by g.sort_order, g.id, o.slot)
      from public.shop_offers o join public.shop_groups g on g.id = o.group_id
      where o.play_product_id is not null and o.active and o.archived_at is null
        and g.active and g.archived_at is null and (g.starts_at is null or g.starts_at <= now())
        and (g.ends_at is null or g.ends_at > now())), '[]'::jsonb)) end
$$;

-- Jak w `*_purchases.sql`, plus władca: raz na konto, bez limitów złota.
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
  if o.kind = 8 then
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
  insert into private.purchase_intents as i (player_id, offer_id, product_id, gold, ruler)
  values (p_player, o.id, o.play_product_id, coalesce(o.amount, 0), o.cosmetic_item)
  on conflict (player_id, product_id) where status = 'open'
    do update set offer_id = excluded.offer_id, gold = excluded.gold, ruler = excluded.ruler, updated_at = now()
  returning i.id into v_intent;
  return query select v_intent, o.play_product_id, private.purchase_account(p_player), coalesce(o.amount, 0);
end;
$$;

-- Jak w `*_purchases.sql`, plus władca: odblokowanie `cash` zamiast złota.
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
  -- czas po blokadzie gracza, nie z początku transakcji: reset, który ją wyprzedził, ma wcześniejszą epokę zamku,
  -- więc `gold_budget` liczy to złoto
  insert into public.purchases (player_id, offer_id, product_id, gold, ruler, purchase_token, order_id, test,
    purchased_at, granted_at)
  values (i.player_id, i.offer_id, i.product_id, i.gold, i.ruler, p_token, p_order, coalesce(p_test, false),
    coalesce(p_purchased_at, now()), clock_timestamp());
  update private.purchase_intents t set status = 'used', purchase_token = null, updated_at = now() where t.id = i.id;
  if i.ruler is null then
    perform private.add_loot_pending(i.player_id, array[0, 0, 0, i.gold]::bigint[]);
  end if;
  return query select 'granted'::text, i.gold, true;
end;
$$;

-- Jak w `*_purchases.sql`, plus zwrot władcy.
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
  v_from timestamptz;
begin
  select p.player_id into v_player from public.purchases p where p.purchase_token = p_token;
  if not found then
    return 'unknown';
  end if;
  perform 1 from public.players x where x.id = v_player for update;
  update public.purchases p set status = 'refunded', refunded_at = now()
  where p.purchase_token = p_token and p.status = 'granted'
  returning p.ruler into v_ruler;
  if not found then
    return 'already';
  end if;
  -- dekoracje i władcę obecnego zamku cofają wyzwalacze na `entitlements`; władca nadany przez admina zostaje
  if v_ruler is not null then
    delete from public.entitlements e
    where e.player_id = v_player and e.kind = 'ruler' and e.item = v_ruler and e.source = 'cash';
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
  'Zgoda na zakup przed zapłatą (#893, #1217): purchases_disabled, google_required, purchases_blocked, offer_unavailable, złoto: weekly_limit, season_limit, władca: already_owned, purchase_pending. Tylko service_role (Edge Function purchase).';
comment on function public.purchase_apply(text, text, text, uuid, text, text, boolean, timestamptz) is
  'Złoto albo władca (#1217) za zakup sprawdzony w Google, raz na token (#893). Tylko service_role (Edge Functions purchase i play_rtdn).';
comment on function public.purchase_refund(text) is
  'Zwrot zakupu i blokada po 3 zwrotach w sezonie (#893); złoto zostaje, kupiony władca znika (#1217). Tylko service_role (Edge Function play_rtdn).';
