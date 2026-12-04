-- Generał ze sklepu za złoto z gry (#599, ADR 0055): pierwszy jest Wieszcz (Dain, rodzaj 3, epoka I).
--
-- - Katalog generałów (#596) dostaje Wieszcza: (3, 0, true). KONTRAKT z `Generals.KIND_AGE` i `Generals.SHOP`.
-- - Oferta generała to `shop_offers.kind = 5` z kolumnami `general` (rodzaj ze sklepu z katalogu) i `price_gold`
--   (cena w złocie, od 1). Odbiór zapisuje te same pola w `shop_claims`.
-- - `public.claim_offer` (z `*_ad_rewards.sql`) dla kind 5: generał ze sklepu z katalogu (`offer_unavailable`),
--   epoka zamku (`age_locked`), raz na zamek od początku liczenia i nie w składzie (`already_owned`), wolne
--   miejsce z 3 (`roster_full`) i złoto w ostatnim zapisie zamku z łupem czekającym (`no_gold`). Bez odnowienia
--   (`next_available_at` puste). Generała dopisuje gra i zapisuje zamek.
-- - `private.checked_generals` (z `*_generals_catalog.sql`): generał ze sklepu tylko z odbiorem od początku liczenia;
--   jego cena jest wydatkiem, a opłaty rekrutacji 50 nie płaci.
-- - `private.ruler_gold_left` (z `*_quick_battle.sql`): odejmuje ceny odbiorów kind 5, a 50 za rekrutację tylko
--   dla zwykłych generałów.
-- - `public.shop_catalog` oddaje `general` i `price_gold`. Starszy klient pomija wiersz z nieznanym `kind`.
--
-- KONTRAKT z panelem admina (`castle_defender_admin`): rodzaj oferty 5 (generał) z polami `general` i `price_gold`,
-- bez reklamy; `cooldown_minutes` wymagane jak przy każdej zwykłej ofercie, ale generała i tak kupuje się raz.
-- Migrację wgrywa się PRZED panelem z formularzem generała. pgTAP: `supabase/tests/database/shop_general_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Katalog: Wieszcz
-- ---------------------------------------------------------------------------------------------

create or replace function private.generals_catalog()
returns table (kind integer, age integer, shop boolean)
language sql
immutable
set search_path = ''
as $$
  -- rodzaj, epoka (0 = I), ze sklepu; KONTRAKT: Generals.KIND_AGE, Generals.SHOP
  values (0, 0, false), (1, 0, false), (2, 0, false), (3, 0, true)
$$;

-- Czy rodzaj `p_kind` jest generałem ze sklepu (spoza katalogu: nie).
create function private.general_is_shop(p_kind integer)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce((select c.shop from private.generals_catalog() c where c.kind = p_kind), false)
$$;

revoke all on function private.general_is_shop(integer) from public, anon, authenticated;
grant execute on function private.general_is_shop(integer) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Oferty i odbiory: generał
-- ---------------------------------------------------------------------------------------------

alter table public.shop_offers
  add column general smallint,
  add column price_gold integer;

alter table public.shop_offers drop constraint shop_offers_kind_check;
alter table public.shop_offers add constraint shop_offers_kind_check check (kind between 0 and 5);
-- KIND 5: generał ze sklepu, zwykła oferta (bez reklamy), tylko rodzaj i cena; pozostałe rodzaje bez tych pól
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
    and build_percent is null and boost_minutes is null and general >= 0 and price_gold >= 1), false)
);
-- rodzaj i cena tylko przy generale; inne rodzaje ofert mają oba pola puste
alter table public.shop_offers add constraint shop_offers_general check (coalesce(
  (kind = 5 and general is not null and price_gold is not null)
  or (kind <> 5 and general is null and price_gold is null), false));

comment on column public.shop_offers.general is
  'Generał ze sklepu (kind 5, #599): rodzaj z katalogu generałów (private.generals_catalog, shop = true).';
comment on column public.shop_offers.price_gold is
  'Generał ze sklepu (kind 5, #599): cena w złocie z gry, od 1; ustawia właścicielka w panelu admina.';

grant select (general, price_gold) on public.shop_offers to authenticated;
grant insert (general, price_gold), update (general, price_gold) on public.shop_offers to authenticated;

alter table public.shop_claims
  add column general smallint,
  add column price_gold integer;

alter table public.shop_claims drop constraint shop_claims_kind_check;
alter table public.shop_claims add constraint shop_claims_kind_check check (kind between 0 and 5);
alter table public.shop_claims drop constraint shop_claims_reward;
alter table public.shop_claims add constraint shop_claims_reward check (coalesce(
  (kind = 0 and resource is not null and amount is not null)
  or (kind = 1 and bundle is not null and cardinality(bundle) = 4)
  or (kind in (2, 3) and build_minutes >= 1)
  or (kind = 4 and resource between 0 and 2 and boost_minutes >= 1)
  or (kind = 5 and general >= 0 and price_gold >= 1), false)
);
comment on column public.shop_claims.general is 'Generał ze sklepu (kind 5, #599): kupiony rodzaj.';
comment on column public.shop_claims.price_gold is 'Generał ze sklepu (kind 5, #599): zapłacona cena w złocie.';

create index shop_claims_general_idx on public.shop_claims (player_id, general) where kind = 5;

-- ---------------------------------------------------------------------------------------------
-- Katalog sklepu i odbiór
-- ---------------------------------------------------------------------------------------------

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
  price_gold integer
)
language sql
stable
security invoker
set search_path = ''
as $$
  select g.id, g.name, g.sort_order, o.id, o.slot, o.name, o.resource, o.amount, o.cooldown_minutes,
    case when c.last_at + make_interval(mins => o.cooldown_minutes) > now()
      then c.last_at + make_interval(mins => o.cooldown_minutes) end,
    now(), o.kind, o.bundle, o.build_minutes, g.icon, o.icon, o.general, o.price_gold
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
  'Sklep w Targu (#408, #577, #673, #33, #599): widoczne grupy i zwykłe oferty (bez ofert za reklamę) z next_available_at gracza, czasem serwera oraz rodzajem i ceną generała ze sklepu.';
revoke all on function public.shop_catalog() from public, anon, authenticated;
grant execute on function public.shop_catalog() to authenticated;

drop function public.claim_offer(uuid, bigint);

create function public.claim_offer(p_player uuid, p_offer bigint)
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
    -- złoto z ostatniego zapisu zamku razem z łupem czekającym; gra zapisuje zamek tuż przed zakupem
    if coalesce(private.json_int(private.castle_with_pending(p_player, v_castle) -> 'economy' -> 'amounts' -> 3,
        0, 10000000), 0) < o.price_gold then
      raise exception 'no_gold' using errcode = 'P0001';
    end if;
  elsif v_last is not null and v_last + make_interval(mins => o.cooldown_minutes) > v_at then
    raise exception 'cooldown' using errcode = 'P0001';
  end if;
  if o.kind = 5 then
    null;  -- generała dopisuje gra, a zapis zamku przepuszcza go tylko z tym odbiorem (checked_generals)
  elsif o.kind = 2 then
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
  insert into public.shop_claims (player_id, offer_id, claimed_at, resource, amount, kind, bundle, build_minutes,
    general, price_gold)
  values (p_player, o.id, v_at, o.resource, o.amount, o.kind, o.bundle, o.build_minutes, o.general, o.price_gold);
  if o.kind = 2 then
    perform private.add_build_bonus(p_player, o.build_minutes::bigint * 60 * 1000);
  elsif o.kind <> 5 then
    perform private.add_loot_pending(p_player, v_delta);
  end if;
  return query select o.id, o.resource, o.amount, v_at,
    case when o.kind = 5 then null else v_at + make_interval(mins => o.cooldown_minutes) end,
    o.kind, o.bundle, o.build_minutes, o.general, o.price_gold;
end;
$$;

comment on function public.claim_offer(uuid, bigint) is
  'Odbiór zwykłej oferty sklepu (#408, #577, #33, #599): bez ofert za reklamę, odnowienie (cooldown), magazyn wszystko albo nic (storage_full), skrócenie tylko przy budowie (no_build), generał ze sklepu raz na zamek za złoto (age_locked, already_owned, roster_full, no_gold). Tylko dla service_role (Edge Function shop_claim).';
revoke all on function public.claim_offer(uuid, bigint) from public, anon, authenticated;
grant execute on function public.claim_offer(uuid, bigint) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Złoto: cena generała ze sklepu
-- ---------------------------------------------------------------------------------------------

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
    -- rekrutacja 50 tylko zwykłego generała: sklepowy jest opłacony ceną z odbioru (#599)
    - coalesce((select sum(case when private.general_is_shop(private.json_int(g -> 'kind', 0, private.general_max())::integer)
          then 0 else 50 end
          + case when private.json_int(g -> 'level', 1, 3) >= 2 then 80 else 0 end
          + case when private.json_int(g -> 'level', 1, 3) >= 3 then 150 else 0 end)
        from jsonb_array_elements(case when jsonb_typeof(p_generals -> 'roster') = 'array'
          then p_generals -> 'roster' else '[]'::jsonb end) g), 0)
    - 50 * coalesce(p_paid, 0)
    -- generał ze sklepu (#599): cena w złocie z odbioru oferty (kind 5) od początku liczenia
    - coalesce((select sum(c.price_gold) from public.shop_claims c
        where c.player_id = p_player and c.kind = 5 and c.claimed_at >= private.castle_epoch(p_player)), 0)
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

-- Generałowie przy zapisie zamku (jak w `*_generals_catalog.sql`) z generałem ze sklepu.
create or replace function private.checked_generals(p_player uuid, p_generals jsonb, p_age integer)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_gold bigint;
  v_pvp_gold bigint;
  v_battles bigint;
  v_pvp_battles bigint;
  v_xp_cap bigint;
  v_pvp_xp_cap bigint;
  v_spent bigint := 0;
  v_pvp_spent bigint := 0;
  v_out jsonb := '[]'::jsonb;
  v_seen integer[] := '{}';
  e jsonb;
  v_kind integer;
  v_level integer;
  v_xp bigint;
  v_perk integer;
  v_attack integer;
  v_cost bigint;
begin
  if p_generals is null or jsonb_typeof(p_generals) <> 'object' then
    return jsonb_build_object('roster', '[]'::jsonb, 'attack', -1);
  end if;
  select coalesce(sum(coalesce(a.loot[4], 0)), 0),
    coalesce(sum(coalesce(a.loot[4], 0)) filter (where a.defender_id is not null), 0),
    count(*), count(*) filter (where a.defender_id is not null)
  into v_gold, v_pvp_gold, v_battles, v_pvp_battles
  from public.attacks a
  where a.attacker_id = p_player and a.status = 'finished' and a.finished_at >= private.castle_epoch(p_player);
  v_gold := v_gold + 50 + 125;
  -- płatne zmiany perka władcy (#32) zużyły już złoto z tej samej górnej granicy
  v_spent := 50 * coalesce((select c.ruler_perk_paid from public.castles c where c.player_id = p_player), 0)
    -- płatne zmiany doktryny (#107) i dodatek Kupieckiej z fal PvE: ta sama górna granica co ruler_gold_left
    + 100 * coalesce((select c.doctrine_paid from public.castles c where c.player_id = p_player), 0)
    -- zamiana perka władcy (#39): SWAP_GOLD = 500, ta sama górna granica co ruler_gold_left
    + 500 * coalesce((select case when c.ruler_perk_swap = 2 then 1 else 0 end from public.castles c
        where c.player_id = p_player), 0)
    - coalesce((select sum(greatest(coalesce(r.reward[4], 0) - (private.pve_wave_reward(r.wave))[4], 0))
        from public.pve_wave_runs r where r.player_id = p_player and r.status = 'won'
          and r.finished_at >= private.castle_epoch(p_player)), 0)
    -- generał ze sklepu (#599): cena w złocie z odbioru, ta sama górna granica co ruler_gold_left
    + coalesce((select sum(c.price_gold) from public.shop_claims c
        where c.player_id = p_player and c.kind = 5 and c.claimed_at >= private.castle_epoch(p_player)), 0);
  v_xp_cap := (v_battles + 5) * 40;
  v_pvp_xp_cap := v_pvp_battles * 40;

  for e in
    select x.v from jsonb_array_elements(case when jsonb_typeof(p_generals -> 'roster') = 'array'
        then p_generals -> 'roster' else '[]'::jsonb end) with ordinality as x(v, ord)
    order by x.ord
  loop
    exit when jsonb_array_length(v_out) >= 3;
    if jsonb_typeof(e) <> 'object' then
      continue;
    end if;
    -- #596: rodzaj z katalogu i z epoki nie wyższej niż epoka zamku, inaczej wpis odpada jak zły wpis
    v_kind := private.json_int(e -> 'kind', 0, private.general_max())::integer;
    if v_kind is null or v_kind = any (v_seen) or private.general_age(v_kind) > p_age then
      continue;
    end if;
    -- #599: generał ze sklepu tylko z odbiorem oferty od początku liczenia; jego rekrutacja to cena z odbioru
    -- (już w v_spent), więc nie płaci 50
    if private.general_is_shop(v_kind) and not exists (select 1 from public.shop_claims c
        where c.player_id = p_player and c.kind = 5 and c.general = v_kind
          and c.claimed_at >= private.castle_epoch(p_player)) then
      continue;
    end if;
    v_cost := case when private.general_is_shop(v_kind) then 0 else 50 end;
    -- rekrutacja: bez złota na nią ten i kolejni generałowie odpadają
    exit when v_spent + v_cost > v_gold;
    v_level := coalesce(private.json_int(e -> 'level', 1, 3), 1)::integer;
    -- v_xp_cap i v_pvp_xp_cap to PD jeszcze nieprzydzielone: każdy przyjęty generał je zmniejsza (review #273),
    -- bo PD z jednej bitwy dostaje jeden generał. PD z PvP liczą się w obu pulach.
    -- poziom 2: złoto ogółem i 100 PD z dowolnych bitew
    if v_level >= 2 and (v_spent + v_cost + 80 > v_gold or v_xp_cap < 100) then
      v_level := 1;
    elsif v_level >= 2 then
      v_cost := v_cost + 80;
    end if;
    -- poziom 3: 150 złota z PvP (też w złocie ogółem) i 300 PD z PvP (też w PD ogółem, po poziomie 2)
    if v_level >= 3 and (v_spent + v_cost + 150 > v_gold or v_pvp_spent + 150 > v_pvp_gold
        or v_pvp_xp_cap < 300 or v_xp_cap - 100 < 300) then
      v_level := 2;
    elsif v_level >= 3 then
      v_cost := v_cost + 150;
      v_pvp_spent := v_pvp_spent + 150;
    end if;
    v_xp_cap := v_xp_cap - case when v_level >= 2 then 100 else 0 end - case when v_level >= 3 then 300 else 0 end;
    v_pvp_xp_cap := v_pvp_xp_cap - case when v_level >= 3 then 300 else 0 end;
    -- niewydane PD: na poziomie 1 z dowolnych bitew, wyżej boty już ich nie dają (tylko PvP)
    v_xp := coalesce(private.json_int(e -> 'xp', 0, 300), 0);
    if v_level = 1 then
      v_xp := least(v_xp, v_xp_cap);
    else
      v_xp := least(v_xp, v_pvp_xp_cap, v_xp_cap);
      v_pvp_xp_cap := v_pvp_xp_cap - v_xp;
    end if;
    v_xp_cap := v_xp_cap - v_xp;
    -- #596: perk z katalogu i z epoki nie wyższej niż epoka zamku, inaczej generał zostaje bez perka
    v_perk := case when v_level >= 3 then coalesce(private.json_int(e -> 'perk', 0, private.general_perk_max()), -1)::integer
      else -1 end;
    if v_perk >= 0 and private.general_perk_age(v_perk) > p_age then
      v_perk := -1;
    end if;
    v_spent := v_spent + v_cost;
    v_seen := v_seen || v_kind;
    v_out := v_out || jsonb_build_array(jsonb_build_object('kind', v_kind, 'level', v_level, 'xp', v_xp,
      'perk', v_perk));
  end loop;

  v_attack := private.json_int(p_generals -> 'attack', 0, private.general_max())::integer;
  if v_attack is null or not (v_attack = any (v_seen)) then
    v_attack := -1;
  end if;
  return jsonb_build_object('roster', v_out, 'attack', v_attack, 'pvp_gold',
    least(coalesce(private.json_int(p_generals -> 'pvp_gold', 0, 10000000), 0), greatest(0, v_pvp_gold - v_pvp_spent)));
end;
$$;

revoke all on function private.checked_generals(uuid, jsonb, integer) from public, anon, authenticated;
