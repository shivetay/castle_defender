-- Sklep z kosmetyką za złoto z gry, krok „serwer” (#1069, ADR 0159; wzór: generał ze sklepu, ADR 0055).
--
-- - Katalog `public.cosmetic_items` dostaje 10 zestawów portretu ze sklepu (id 6..15, podkategoria „Sklepowe”,
--   zdobycie `shop` i `admin`): 5 kształtów z postrzępionym dołem tarczy w 2 wariantach barw. A (6..10): pole
--   w jednej barwie; B (11..15): pole dzielone w słup z bielą. Kształty po kolei: Jaskółczy ogon (czerwień), Trzy
--   szpice (błękit), Drobne zęby (zieleń), Rozdarta płachta (czerń), Trzy języki (piaskowa). Ozdoby 0..2 mają już
--   `shop` i `admin` (`20270210100000_portrait_ornaments.sql`), zestawy ligowe 0..5 nie są na sprzedaż.
-- - Oferta kosmetyki to `shop_offers.kind = 8` z kolumnami `cosmetic_kind`, `cosmetic_item` (element katalogu, klucz
--   obcy do `cosmetic_items`) i `price_gold` (od 1), bez reklamy i bez pól innych nagród. Wyzwalacz
--   `shop_offers_cosmetic` przepuszcza tylko element z `shop` w sposobie zdobycia (`cosmetic_not_for_sale`) i nie
--   wpuszcza oferty do wozu kupca (`cosmetic_not_merchant`). Odbiór zapisuje te same pola w `shop_claims`.
-- - `public.claim_offer` (z `*_merchant_wagon.sql`) dla kind 8: oferta widoczna jak każda zwykła (`offer_unavailable`),
--   element dalej w katalogu z `shop` (`offer_unavailable`), już posiadany z dowolnego źródła (`already_owned`),
--   złoto z zamku razem z łupem czekającym (`no_gold`). Zapisuje odblokowanie w `entitlements` (źródło `gold`) i odbiór;
--   cenę zdejmuje przez łup czekający jak przy generale. Bez odnowienia (`next_available_at` puste), bez blokady epoki
--   (od epoki I), nic się nie zakłada samo. Kształt wyniku bez zmian.
-- - `private.ruler_gold_left` bez zmian: `private.gold_budget` (`20270124100000_siege_upkeep.sql`) odejmuje już
--   `price_gold` każdego odbioru od początku liczenia zamku, więc cena kosmetyki wchodzi do górnej granicy złota sama.
-- - `public.shop_catalog` (z `*_merchant_wagon.sql`) oddaje `cosmetic_kind`, `cosmetic_item` i `owned` (gracz z tokenu
--   ma element; przy innych rodzajach null); przy kind 8 bez `next_available_at`. Starszy klient pomija wiersz
--   z nieznanym `kind` (ShopNet._reward_into).
-- - Odblokowanie zostaje po zmianie sezonu i po „Zacznij od nowa” (`entitlements` nie kasuje ani rozliczenie, ani reset
--   zamku); złoto przepada jak zwykle. Konto gościa z odblokowaniem nie znika (`purge_inactive_guests`, bez zmian).
--
-- KONTRAKT z panelem admina (`castle_defender_admin`): rodzaj oferty 8 (kosmetyka) z polami `cosmetic_kind`
-- (`portrait_set` albo `portrait_ornament`), `cosmetic_item` (id z `cosmetic_items`, tylko z `shop` w `obtained`)
-- i `price_gold` (od 1), bez reklamy, tylko w zwykłej grupie Targu (nie w wozie); `cooldown_minutes` wymagane jak przy
-- każdej zwykłej ofercie (60..43200), ale element kupuje się raz. Błędy zapisu: `cosmetic_not_for_sale`,
-- `cosmetic_not_merchant` (P0001), CHECK 23514. Migrację wgrywa się PRZED panelem z formularzem kosmetyki.
-- KONTRAKT z klientem (ShopNet.Kind): 8 = kosmetyka; katalog `cosmetic_kind`, `cosmetic_item`, `price_gold`, `owned`;
-- odbiór (Edge Function `shop_claim`, bez zmian) zwraca `kind` 8 i `price_gold`, błędy `already_owned`, `no_gold`,
-- `offer_unavailable` jak przy generale.
--
-- Funkcje w najnowszych wersjach: `claim_offer`, `shop_catalog` i `shop_offer_merchant_check`
-- z `20261228100000_merchant_wagon.sql`. Ograniczenia `shop_offers_kind_check` i `shop_offers_reward`
-- z `20270121100000_ad_scout_and_guard.sql`, `shop_claims_kind_check` z `20261207110000_shop_general.sql`,
-- `shop_claims_reward` z `20261228100000_merchant_wagon.sql`.
-- Dane gracza: bez nowych pól poza odbiorem w `shop_claims` i odblokowaniem w `entitlements` (bez danych osobowych),
-- kasują się z kontem. Bez wpływu na symulację. pgTAP: `supabase/tests/database/shop_cosmetics_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Katalog: zestawy ze sklepu
-- ---------------------------------------------------------------------------------------------

insert into public.cosmetic_items (kind, item, category, subcategory, name_pl, name_en, obtained) values
  ('portrait_set', 6, 'Zestawy portretu', 'Sklepowe', 'Jaskółczy ogon, czerwień', 'Swallowtail, red', '{shop,admin}'),
  ('portrait_set', 7, 'Zestawy portretu', 'Sklepowe', 'Trzy szpice, błękit', 'Three spikes, blue', '{shop,admin}'),
  ('portrait_set', 8, 'Zestawy portretu', 'Sklepowe', 'Drobne zęby, zieleń', 'Fine teeth, green', '{shop,admin}'),
  ('portrait_set', 9, 'Zestawy portretu', 'Sklepowe', 'Rozdarta płachta, czerń', 'Torn cloth, black', '{shop,admin}'),
  ('portrait_set', 10, 'Zestawy portretu', 'Sklepowe', 'Trzy języki, piaskowa', 'Three tongues, sand', '{shop,admin}'),
  ('portrait_set', 11, 'Zestawy portretu', 'Sklepowe', 'Jaskółczy ogon, czerwień i biel', 'Swallowtail, red and white',
    '{shop,admin}'),
  ('portrait_set', 12, 'Zestawy portretu', 'Sklepowe', 'Trzy szpice, błękit i biel', 'Three spikes, blue and white',
    '{shop,admin}'),
  ('portrait_set', 13, 'Zestawy portretu', 'Sklepowe', 'Drobne zęby, zieleń i biel', 'Fine teeth, green and white',
    '{shop,admin}'),
  ('portrait_set', 14, 'Zestawy portretu', 'Sklepowe', 'Rozdarta płachta, czerń i biel', 'Torn cloth, black and white',
    '{shop,admin}'),
  ('portrait_set', 15, 'Zestawy portretu', 'Sklepowe', 'Trzy języki, piaskowa i biel', 'Three tongues, sand and white',
    '{shop,admin}');

-- ---------------------------------------------------------------------------------------------
-- Oferty: rodzaj 8 (kosmetyka)
-- ---------------------------------------------------------------------------------------------

alter table public.shop_offers
  add column cosmetic_kind text,
  add column cosmetic_item smallint,
  add constraint shop_offers_cosmetic_fkey foreign key (cosmetic_kind, cosmetic_item)
    references public.cosmetic_items (kind, item);
-- indeks pod klucz obcy (kontrola przy zmianie katalogu)
create index shop_offers_cosmetic_idx on public.shop_offers (cosmetic_kind, cosmetic_item);

alter table public.shop_offers drop constraint shop_offers_kind_check;
alter table public.shop_offers add constraint shop_offers_kind_check check (kind between 0 and 8);

-- KIND 8 kosmetyka: zwykła oferta (bez reklamy), tylko element i cena; pozostałe rodzaje jak
-- w `*_ad_scout_and_guard.sql`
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
    and build_percent is null and boost_minutes is null and price_gold >= 1), false)
);
-- element tylko przy kosmetyce; inne rodzaje ofert mają oba pola puste
alter table public.shop_offers add constraint shop_offers_cosmetic check (coalesce(
  (kind = 8 and cosmetic_kind is not null and cosmetic_item is not null)
  or (kind <> 8 and cosmetic_kind is null and cosmetic_item is null), false));

comment on column public.shop_offers.cosmetic_kind is
  'Kosmetyka (kind 8, #1069, ADR 0159): rodzaj elementu z public.cosmetic_items (portrait_set | portrait_ornament).';
comment on column public.shop_offers.cosmetic_item is
  'Kosmetyka (kind 8, #1069, ADR 0159): id elementu z public.cosmetic_items, tylko z shop w obtained.';
comment on column public.shop_offers.price_gold is
  'Cena w złocie z gry, od 1 (#599, #268, #1069): generał ze sklepu i kosmetyka zawsze, inne rodzaje tylko w grupie wozu kupca; ustawia właścicielka w panelu admina.';

grant select (cosmetic_kind, cosmetic_item) on public.shop_offers to authenticated;
grant insert (cosmetic_kind, cosmetic_item), update (cosmetic_kind, cosmetic_item) on public.shop_offers to authenticated;

-- Oferta kosmetyki: element z `shop` w sposobie zdobycia, tylko w zwykłej grupie (wóz kupca nie zna rodzaju 8).
-- Sprawdzenie przy zapisie oferty; `claim_offer` sprawdza katalog jeszcze raz przy zakupie.
create function private.shop_offer_cosmetic_check()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.kind = 8 and new.cosmetic_kind is not null and new.cosmetic_item is not null then
    if not exists (select 1 from public.cosmetic_items ci
        where ci.kind = new.cosmetic_kind and ci.item = new.cosmetic_item and 'shop' = any (ci.obtained)) then
      raise exception 'cosmetic_not_for_sale' using errcode = 'P0001';
    end if;
    if exists (select 1 from public.shop_groups g where g.id = new.group_id and g.merchant) then
      raise exception 'cosmetic_not_merchant' using errcode = 'P0001';
    end if;
  end if;
  return new;
end;
$$;
revoke all on function private.shop_offer_cosmetic_check() from public, anon, authenticated;

create trigger shop_offers_cosmetic
  before insert or update of group_id, kind, cosmetic_kind, cosmetic_item on public.shop_offers
  for each row execute function private.shop_offer_cosmetic_check();

-- Jak w `*_merchant_wagon.sql`, z ceną także przy kosmetyce (kind 8) poza wozem.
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
  if coalesce(v_merchant, false) and new.ad then
    raise exception 'merchant_no_ads' using errcode = 'P0001';
  end if;
  if not coalesce(v_merchant, false) and new.kind not in (5, 8) and new.price_gold is not null then
    raise exception 'price_merchant_only' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
revoke all on function private.shop_offer_merchant_check() from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Odbiory: rodzaj 8
-- ---------------------------------------------------------------------------------------------

alter table public.shop_claims
  add column cosmetic_kind text,
  add column cosmetic_item smallint,
  add constraint shop_claims_cosmetic_fkey foreign key (cosmetic_kind, cosmetic_item)
    references public.cosmetic_items (kind, item);
create index shop_claims_cosmetic_idx on public.shop_claims (cosmetic_kind, cosmetic_item);

alter table public.shop_claims drop constraint shop_claims_kind_check;
alter table public.shop_claims add constraint shop_claims_kind_check check (kind between 0 and 8);
alter table public.shop_claims drop constraint shop_claims_reward;
alter table public.shop_claims add constraint shop_claims_reward check (coalesce(
  ((kind = 0 and resource is not null and amount is not null)
  or (kind = 1 and bundle is not null and cardinality(bundle) = 4)
  or (kind in (2, 3) and build_minutes >= 1)
  or (kind = 4 and resource between 0 and 2 and boost_minutes >= 1)
  or (kind = 5 and general >= 0 and price_gold >= 1)
  or (kind = 8 and price_gold >= 1))
  and (price_gold is null or price_gold >= 1), false)
);
alter table public.shop_claims add constraint shop_claims_cosmetic check (coalesce(
  (kind = 8 and cosmetic_kind is not null and cosmetic_item is not null)
  or (kind <> 8 and cosmetic_kind is null and cosmetic_item is null), false));
comment on column public.shop_claims.cosmetic_kind is 'Kosmetyka (kind 8, #1069): rodzaj kupionego elementu.';
comment on column public.shop_claims.cosmetic_item is 'Kosmetyka (kind 8, #1069): id kupionego elementu.';

-- ---------------------------------------------------------------------------------------------
-- Katalog Targu (nowe kolumny wyniku: drop + create)
-- ---------------------------------------------------------------------------------------------

drop function public.shop_catalog();

-- Jak w `*_merchant_wagon.sql`, plus element kosmetyki i `owned` (gracz z tokenu ma element, przez RLS
-- `entitlements`: tylko własne wiersze). Przy kosmetyce bez `next_available_at`: kupuje się raz, stan daje `owned`.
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
    and o.active and o.archived_at is null and not o.ad
  order by g.sort_order, g.id, o.slot
$$;

comment on function public.shop_catalog() is
  'Sklep w Targu (#408, #577, #673, #33, #599, #451, #1069): widoczne grupy i zwykłe oferty (bez ofert za reklamę i bez wozu kupca #268) z next_available_at gracza, czasem serwera, rodzajem i ceną generała ze sklepu, elementem kosmetyki z owned (gracz ma element) oraz nazwami po angielsku.';
revoke all on function public.shop_catalog() from public, anon, authenticated;
grant execute on function public.shop_catalog() to authenticated;

-- ---------------------------------------------------------------------------------------------
-- Odbiór
-- ---------------------------------------------------------------------------------------------

-- Jak w `*_merchant_wagon.sql`, plus kosmetyka (kind 8): element z katalogu z `shop`, raz na zawsze (każde źródło
-- odblokowania), bez odnowienia i bez blokady epoki; odblokowanie w `entitlements` ze źródłem `gold`.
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
  where t.id = p_offer and not t.ad and t.active and t.archived_at is null
    and g.active and g.archived_at is null
    and (g.merchant or ((g.starts_at is null or g.starts_at <= now()) and (g.ends_at is null or g.ends_at > now())));
  if not found then
    raise exception 'offer_unavailable' using errcode = 'P0001';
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

comment on function public.claim_offer(uuid, bigint) is
  'Odbiór zwykłej oferty sklepu (#408, #577, #33, #599, #268, #1069): bez ofert za reklamę, odnowienie (cooldown), magazyn wszystko albo nic (storage_full), skrócenie tylko przy budowie (no_build), generał ze sklepu raz na zamek (age_locked, already_owned, roster_full), kosmetyka raz na zawsze do entitlements ze źródłem gold (already_owned), cena w złocie zdjęta przez łup czekający (no_gold), oferta wozu kupca tylko w wizycie i raz na wizytę (bought). Tylko dla service_role (Edge Function shop_claim).';
revoke all on function public.claim_offer(uuid, bigint) from public, anon, authenticated;
grant execute on function public.claim_offer(uuid, bigint) to service_role;
