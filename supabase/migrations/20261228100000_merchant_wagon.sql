-- #268: wóz kupca ze specjalnymi ofertami (ADR 0120). Wóz przyjeżdża do zamku, gdy właścicielka ustawi wizytę
-- w zakładce Wóz panelu admina: flaga `offer.merchant_wagon` (ADR 0021) włączona i z OBOMA końcami okna
-- (`starts_at`, `ends_at`), czas serwera w oknie (oba końce włącznie). Bez końca okna to nie wizyta.
--
-- Oferty wozu to zwykła grupa sklepu z `shop_groups.merchant = true` (najwyżej jedna żywa, miejsca 1–3, te same
-- rodzaje co w Targu, bez ofert za reklamę). Targ (`shop_catalog`) jej nie pokazuje; gra czyta ją przez
-- `public.merchant_catalog()` tylko w czasie wizyty. Odbiór idzie tą samą drogą co Targ (Edge Function `shop_claim`
-- → `public.claim_offer`):
-- - oferta wozu tylko w czasie wizyty (`offer_unavailable`), okno samej grupy się nie liczy;
-- - raz na wizytę: odbiór tej oferty od `starts_at` wizyty kończy się `bought` (odnowienie oferty się nie liczy);
-- - opcjonalna cena w złocie z gry (`price_gold`, od 1) przy każdym rodzaju: serwer sprawdza złoto z zamku razem
--   z łupem czekającym (`no_gold`) i zdejmuje cenę przez łup czekający, jak przy generale ze sklepu (#599).
-- Cena w złocie poza generałem jest tylko w grupie wozu (`price_merchant_only`), więc Targ działa jak dotąd.
-- Górna granica złota (`private.ruler_gold_left`, jak w `*_login_reward.sql`) odejmuje każdą zapłaconą cenę,
-- a nie tylko cenę generała, żeby zapis zamku nie mógł oddać złota wydanego u kupca (`gold_unbacked`).
--
-- Uprawnienia: `merchant` czyta `authenticated`, ustawia tylko admin przy dodaniu grupy (RLS `public.is_admin()`),
-- bez UPDATE: grupa nie przechodzi między wozem a Targiem. Katalog wozu jest `security invoker` (polityki gracza
-- jak w Targu, flaga z `public.feature_flags`). Odbiór tylko `service_role`.
-- Dane gracza: bez nowych pól; zakup zapisuje się w `shop_claims` jak w Targu (kasuje się z kontem).
-- pgTAP: `supabase/tests/database/merchant_wagon_test.sql`.
--
-- KONTRAKT z panelem admina (`castle_defender_admin`, zakładka Wóz): kolumna `merchant` przy dodaniu grupy,
-- `price_gold` przy ofertach wozu (null albo od 1), `cooldown_minutes` ofert wozu bez znaczenia (panel wpisuje
-- 43200). Migrację wgrywa się PRZED wydaniem panelu z zakładką Wóz. Starszy klient nie zna wozu i pokazuje Targ
-- jak dotąd.
-- ---------------------------------------------------------------------------------------------

-- ---------------------------------------------------------------------------------------------
-- Grupa wozu
-- ---------------------------------------------------------------------------------------------

alter table public.shop_groups add column merchant boolean not null default false;
comment on column public.shop_groups.merchant is
  'Grupa wozu kupca (#268, ADR 0120): oferty tylko w czasie wizyty (flaga offer.merchant_wagon), raz na wizytę; Targ jej nie pokazuje.';
create unique index shop_groups_one_merchant on public.shop_groups ((true)) where merchant and archived_at is null;

grant select (merchant), insert (merchant) on public.shop_groups to authenticated;

-- ---------------------------------------------------------------------------------------------
-- Cena w złocie przy każdym rodzaju (tylko w wozie)
-- ---------------------------------------------------------------------------------------------

-- generał zawsze z rodzajem i ceną; inny rodzaj bez generała, z ceną albo bez (nie przy reklamie)
alter table public.shop_offers drop constraint shop_offers_general;
alter table public.shop_offers add constraint shop_offers_general check (coalesce(
  (kind = 5 and general is not null and price_gold is not null)
  or (kind <> 5 and general is null and (price_gold is null or (not ad and price_gold >= 1))), false));
comment on column public.shop_offers.price_gold is
  'Cena w złocie z gry, od 1 (#599, #268): generał ze sklepu zawsze, inne rodzaje tylko w grupie wozu kupca; ustawia właścicielka w panelu admina.';

-- Oferta w grupie wozu: bez reklamy; cena poza generałem tylko w grupie wozu (także po przeniesieniu oferty).
create function private.shop_offer_merchant_check()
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
  if not coalesce(v_merchant, false) and new.kind <> 5 and new.price_gold is not null then
    raise exception 'price_merchant_only' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
revoke all on function private.shop_offer_merchant_check() from public, anon, authenticated;

create trigger shop_offers_merchant before insert or update of group_id, ad, kind, price_gold on public.shop_offers
  for each row execute function private.shop_offer_merchant_check();

alter table public.shop_claims drop constraint shop_claims_reward;
alter table public.shop_claims add constraint shop_claims_reward check (coalesce(
  ((kind = 0 and resource is not null and amount is not null)
  or (kind = 1 and bundle is not null and cardinality(bundle) = 4)
  or (kind in (2, 3) and build_minutes >= 1)
  or (kind = 4 and resource between 0 and 2 and boost_minutes >= 1)
  or (kind = 5 and general >= 0 and price_gold >= 1))
  and (price_gold is null or price_gold >= 1), false)
);
comment on column public.shop_claims.price_gold is
  'Zapłacona cena w złocie (#599 generał ze sklepu, #268 oferta wozu kupca); null: bez ceny.';

-- ---------------------------------------------------------------------------------------------
-- Wizyta
-- ---------------------------------------------------------------------------------------------

-- Okno trwającej wizyty wozu (zegar serwera) albo brak wiersza. Warunek jest też wpisany wprost
-- w `public.merchant_catalog()`, bo gracz nie ma dostępu do schematu private.
create function private.merchant_visit()
returns table (starts_at timestamptz, ends_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select f.starts_at, f.ends_at from public.feature_flags f
  where f.key = 'offer.merchant_wagon' and f.enabled and f.starts_at is not null and f.ends_at is not null
    and f.starts_at <= now() and f.ends_at >= now()
$$;
revoke all on function private.merchant_visit() from public, anon, authenticated;
grant execute on function private.merchant_visit() to service_role;

-- ---------------------------------------------------------------------------------------------
-- Katalogi
-- ---------------------------------------------------------------------------------------------

-- Targ jak w `*_shop_names_en.sql`, bez grupy wozu.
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
  where g.active and g.archived_at is null and not g.merchant and (g.starts_at is null or g.starts_at <= now())
    and (g.ends_at is null or g.ends_at > now())
    and o.active and o.archived_at is null and not o.ad
  order by g.sort_order, g.id, o.slot
$$;

comment on function public.shop_catalog() is
  'Sklep w Targu (#408, #577, #673, #33, #599, #451): widoczne grupy i zwykłe oferty (bez ofert za reklamę i bez wozu kupca #268) z next_available_at gracza, czasem serwera, rodzajem i ceną generała ze sklepu oraz nazwami po angielsku.';

-- Wóz kupca: oferty grupy wozu tylko w czasie wizyty, z ceną, znacznikiem „kupione w tej wizycie” i końcem wizyty.
create function public.merchant_catalog()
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
  server_now timestamptz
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
    v.ends_at, now()
  from visit v
  cross join public.shop_groups g
  join public.shop_offers o on o.group_id = g.id
  where g.merchant and g.active and g.archived_at is null and o.active and o.archived_at is null and not o.ad
  order by o.slot
$$;

comment on function public.merchant_catalog() is
  'Wóz kupca (#268, ADR 0120): oferty grupy wozu tylko w czasie wizyty (flaga offer.merchant_wagon z oknem od–do), z ceną w złocie, znacznikiem zakupu w tej wizycie, końcem wizyty i czasem serwera.';
revoke all on function public.merchant_catalog() from public, anon, authenticated;
grant execute on function public.merchant_catalog() to authenticated;

-- ---------------------------------------------------------------------------------------------
-- Odbiór
-- ---------------------------------------------------------------------------------------------

-- Jak w `*_shop_general_gold.sql`, a do tego wóz (wizyta, raz na wizytę) i cena w złocie przy każdym rodzaju.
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
  elsif not v_merchant and v_last is not null and v_last + make_interval(mins => o.cooldown_minutes) > v_at then
    raise exception 'cooldown' using errcode = 'P0001';
  end if;
  if o.kind = 2 then
    -- skrócenie budowy: tylko gdy w zapisanym zamku coś się buduje
    if jsonb_typeof(v_castle -> 'queue' -> 'orders') is distinct from 'array'
        or jsonb_array_length(v_castle -> 'queue' -> 'orders') = 0 then
      raise exception 'no_build' using errcode = 'P0001';
    end if;
  elsif o.kind <> 5 then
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
  -- cena w złocie (generał #599, oferta wozu #268): złoto z ostatniego zapisu zamku razem z łupem czekającym;
  -- gra zapisuje zamek tuż przed zakupem
  if o.price_gold is not null and coalesce(private.json_int(private.castle_with_pending(p_player, v_castle)
      -> 'economy' -> 'amounts' -> 3, 0, 10000000), 0) < o.price_gold then
    raise exception 'no_gold' using errcode = 'P0001';
  end if;
  insert into public.shop_claims (player_id, offer_id, claimed_at, resource, amount, kind, bundle, build_minutes,
    general, price_gold)
  values (p_player, o.id, v_at, o.resource, o.amount, o.kind, o.bundle, o.build_minutes, o.general, o.price_gold);
  if o.kind = 2 then
    perform private.add_build_bonus(p_player, o.build_minutes::bigint * 60 * 1000);
  end if;
  -- cenę zdejmuje serwer, jak łup ujemny; gra dostaje ją przy najbliższym zapisie (loot_applied)
  v_delta[4] := v_delta[4] - coalesce(o.price_gold, 0);
  if v_delta <> array[0, 0, 0, 0]::bigint[] then
    perform private.add_loot_pending(p_player, v_delta);
  end if;
  return query select o.id, o.resource, o.amount, v_at,
    case when v_merchant then v_visit_end when o.kind = 5 then null
      else v_at + make_interval(mins => o.cooldown_minutes) end,
    o.kind, o.bundle, o.build_minutes, o.general, o.price_gold;
end;
$$;

comment on function public.claim_offer(uuid, bigint) is
  'Odbiór zwykłej oferty sklepu (#408, #577, #33, #599, #268): bez ofert za reklamę, odnowienie (cooldown), magazyn wszystko albo nic (storage_full), skrócenie tylko przy budowie (no_build), generał ze sklepu raz na zamek (age_locked, already_owned, roster_full), cena w złocie zdjęta przez łup czekający (no_gold), oferta wozu kupca tylko w wizycie i raz na wizytę (bought). Tylko dla service_role (Edge Function shop_claim).';
revoke all on function public.claim_offer(uuid, bigint) from public, anon, authenticated;
grant execute on function public.claim_offer(uuid, bigint) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Górna granica złota: cena z wozu kupca
-- ---------------------------------------------------------------------------------------------

-- Jak w `*_login_reward.sql` (Dar władcy, #49), z ceną każdej zapłaconej oferty (generał i wóz kupca) zamiast tylko generała.
create or replace function private.ruler_gold_left(p_player uuid, p_generals jsonb, p_paid integer)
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
    -- generałowie w składzie i w rezerwie (#788, kupieni z zamku na serwerze zostają): rekrutacja 50 tylko
    -- zwykłego, sklepowy jest opłacony ceną z odbioru
    - coalesce((select sum((private.general_spend(e.kind, e.level, e.xp))[1])
        from private.general_entries(private.generals_kept(
          (select c.data -> 'generals' from public.castles c where c.player_id = p_player), p_generals)) e), 0)
    -- zwolnieni i przywróceni z rezerwy (#788): zapisani przez wyzwalacz i zmiana w tym zapisie, RESTORE_GOLD = 50
    - coalesce((select c.generals_dropped[1] + 50 * c.generals_restored + ch.dropped[1] + 50 * ch.restored
        from public.castles c cross join private.generals_change(c.data -> 'generals',
          private.generals_kept(c.data -> 'generals', p_generals)) ch
        where c.player_id = p_player), 0)
    - 50 * coalesce(p_paid, 0)
    -- cena w złocie z odbioru oferty od początku liczenia: generał ze sklepu (#599) i oferta wozu kupca (#268)
    - coalesce((select sum(c.price_gold) from public.shop_claims c
        where c.player_id = p_player and c.price_gold is not null
          and c.claimed_at >= private.castle_epoch(p_player)), 0)
    -- płatne zmiany doktryny (#107): CHANGE_GOLD = 100 za każdą, liczba zapisana przez wyzwalacz
    - 100 * coalesce((select c.doctrine_paid from public.castles c where c.player_id = p_player), 0)
    -- zamiana perka władcy (#39): SWAP_GOLD = 500 raz, stan zapisany przez wyzwalacz
    - 500 * coalesce((select case when c.ruler_perk_swap = 2 then 1 else 0 end from public.castles c
        where c.player_id = p_player), 0)
    -- szybka bitwa (#260): QUICK_BATTLE_GOLD = 5 za każdy szybki atak (PvP i zamek-bot) i każdą szybką falę PvE
    -- od początku liczenia; po resecie zamku liczy się od nowa
    - 5 * (select count(*) from public.attacks a
        where a.attacker_id = p_player and a.quick and a.started_at >= private.castle_epoch(p_player))
    - 5 * (select count(*) from public.pve_wave_runs r
        where r.player_id = p_player and r.quick and r.started_at >= private.castle_epoch(p_player))
$$;

revoke all on function private.ruler_gold_left(uuid, jsonb, integer) from public, anon, authenticated;
grant execute on function private.ruler_gold_left(uuid, jsonb, integer) to service_role;
