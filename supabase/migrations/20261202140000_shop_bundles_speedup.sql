-- #577: pakiety zasobów („wóz”) i skrócenie budowy w sklepie w Targu (ADR 0052, rozszerza ADR 0014).
--
-- Oferta ma typ (`shop_offers.kind`, ShopNet.Kind): 0 jeden surowiec (jak dotąd: `resource`, `amount`), 1 pakiet
-- (`bundle`: ilości drewna, kamienia, żywności i złota w kolejności EconomyConfig.Res), 2 skrócenie budowy
-- (`build_minutes`). Dla pakietu i skrócenia `resource` i `amount` są puste; CHECK pilnuje, że każdy typ ma tylko
-- swoje pola. Istniejące oferty dostają `kind = 0` i działają jak dotąd. Starszy klient pomija wiersz katalogu
-- bez `resource` (ShopNet.offer_from), więc nie trzeba podnosić `min_code`.
--
-- Granice (liczby pilnuje `tests/test_shop.gd` po znacznikach):
-- - pakiet: BUNDLE_MIN_PARTS = 2 surowce większe od 0, każdy w granicach oferty jednego surowca (złoto do 100,
--   inne do 2000); magazyn „wszystko albo nic”: gdy choć jeden surowiec się nie zmieści, odbiór to `storage_full`;
-- - skrócenie: BUILD_MIN = 5 .. BUILD_MAX = 240 minut i nie dłużej niż odnowienie oferty
--   (`build_minutes <= cooldown_minutes`), więc jedna oferta nie daje więcej czasu budowy, niż mija do jej
--   kolejnego odbioru.
--
-- Skrócenie budowy przyznaje serwer: `claim_offer` dopisuje minuty do `private.castle_build_bonus`, a wyzwalacz
-- zapisu zamku (`private.check_castle_buildings`, najnowsza wersja z `*_castle_reset.sql`) dolicza je do czasu
-- dostępnego dla budowy przy najbliższym zapisie gracza i kasuje wiersz. Kredyt i tak jest przycinany do czasu
-- zlecenia w toku (`private.queue_head_ms`), więc nadmiar przepada. Zapis `castles` z serwera podbiłby
-- `updated_at` (`private.bump_revision`) i zabrał graczowi upływ czasu, dlatego premia czeka w osobnej tabeli.
-- Odbiór wymaga zlecenia w kolejce zapisanego zamku (`no_build`). Pierwszy zapis po resecie zamku (INSERT) kasuje
-- premię bez doliczania.
--
-- Złoto z pakietów wlicza się do `private.ruler_gold_left` (najnowsza wersja z `*_castle_reset.sql`).
-- Dane gracza: odbiór zapisuje typ i kopię nagrody (pakiet albo minuty) w `shop_claims`; premia w toku to jedna
-- liczba na gracza. Oba kasują się z kontem (on delete cascade przez `public.players`). pgTAP:
-- `supabase/tests/database/shop_bundles_speedup_test.sql`.
--
-- KONTRAKT z panelem admina (`castle_defender_admin`): nowe kolumny `kind`, `bundle`, `build_minutes`. Migrację
-- wgrywa się PRZED wydaniem panelu z #577.

-- ---------------------------------------------------------------------------------------------
-- Oferty: typ i pola typu
-- ---------------------------------------------------------------------------------------------

alter table public.shop_offers
  add column kind smallint not null default 0 check (kind between 0 and 2),
  add column bundle integer[],
  add column build_minutes integer,
  alter column resource drop not null,
  alter column amount drop not null;

-- KIND: 0 surowiec, 1 pakiet, 2 skrócenie budowy. Pakiet: 4 ilości bez null, złoto do 100, inne do 2000,
-- BUNDLE_MIN_PARTS = 2 większe od 0. Skrócenie: BUILD_MIN = 5, BUILD_MAX = 240, nie dłużej niż odnowienie.
alter table public.shop_offers add constraint shop_offers_reward check (
  (kind = 0 and resource is not null and amount is not null and bundle is null and build_minutes is null)
  or (kind = 1 and resource is null and amount is null and build_minutes is null and bundle is not null
    and array_ndims(bundle) = 1 and cardinality(bundle) = 4 and array_position(bundle, null) is null
    and bundle[1] between 0 and 2000 and bundle[2] between 0 and 2000 and bundle[3] between 0 and 2000
    and bundle[4] between 0 and 100
    and (bundle[1] > 0)::integer + (bundle[2] > 0)::integer + (bundle[3] > 0)::integer + (bundle[4] > 0)::integer >= 2)
  or (kind = 2 and resource is null and amount is null and bundle is null
    and build_minutes between 5 and 240 and build_minutes <= cooldown_minutes)
);

comment on column public.shop_offers.kind is
  'Typ oferty (#577, ShopNet.Kind): 0 jeden surowiec (resource, amount), 1 pakiet (bundle), 2 skrócenie budowy (build_minutes).';
comment on column public.shop_offers.bundle is
  'Pakiet (#577): ilości [drewno, kamień, żywność, złoto], co najmniej 2 większe od 0; złoto do 100, inne do 2000.';
comment on column public.shop_offers.build_minutes is
  'Skrócenie budowy (#577): 5..240 minut zlecenia w toku, nie dłużej niż odnowienie oferty.';

grant select (kind, bundle, build_minutes) on public.shop_offers to authenticated;
grant insert (kind, bundle, build_minutes), update (kind, bundle, build_minutes) on public.shop_offers to authenticated;

-- ---------------------------------------------------------------------------------------------
-- Odbiory: typ i kopia nagrody
-- ---------------------------------------------------------------------------------------------

alter table public.shop_claims
  add column kind smallint not null default 0 check (kind between 0 and 2),
  add column bundle integer[],
  add column build_minutes integer,
  alter column resource drop not null,
  alter column amount drop not null;

alter table public.shop_claims add constraint shop_claims_reward check (
  (kind = 0 and resource is not null and amount is not null)
  or (kind = 1 and bundle is not null and cardinality(bundle) = 4)
  or (kind = 2 and build_minutes between 5 and 240)
);

-- ---------------------------------------------------------------------------------------------
-- Premia czasu budowy czekająca na zapis zamku
-- ---------------------------------------------------------------------------------------------

create table private.castle_build_bonus (
  player_id uuid primary key references public.players (id) on delete cascade,
  ms bigint not null check (ms > 0),
  updated_at timestamptz not null default now()
);
comment on table private.castle_build_bonus is
  'Skrócenie budowy ze sklepu (#577), które doliczy najbliższy zapis zamku gracza. Pisze claim_offer, kasuje wyzwalacz.';
alter table private.castle_build_bonus enable row level security;
revoke all on private.castle_build_bonus from public, anon, authenticated, service_role;

-- Dopisuje `p_ms` do premii gracza (najwyżej BONUS_MAX = 30 dni, jak najdłuższe odnowienie).
create function private.add_build_bonus(p_player uuid, p_ms bigint)
returns void
language sql
volatile
security definer
set search_path = ''
as $$
  insert into private.castle_build_bonus as b (player_id, ms) values (p_player, least(p_ms, 43200::bigint * 60 * 1000))
  on conflict (player_id) do update set
    ms = least(b.ms + excluded.ms, 43200::bigint * 60 * 1000),
    updated_at = now()
$$;

revoke all on function private.add_build_bonus(uuid, bigint) from public, anon, authenticated;
grant execute on function private.add_build_bonus(uuid, bigint) to service_role;

-- Najnowsza wersja z `*_castle_reset.sql` z premią ze sklepu: zapis gracza dolicza ją do czasu dostępnego
-- (UPDATE) albo tylko kasuje (INSERT, nowy zamek po resecie).
create or replace function private.check_castle_buildings()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_problem text;
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  v_player boolean := v_role in ('authenticated', 'anon');
  v_same boolean := tg_op = 'UPDATE' and v_role in ('authenticated', 'anon')
    and private.castle_parts_same(old.data, new.data, array['grid', 'queue', 'research']);
  v_old jsonb;
  v_avail numeric;
  v_need bigint := 0;
  v_bonus bigint;
begin
  if not v_same then
    v_problem := private.castle_buildings_problem(new.data);
    if v_problem is not null then
      raise exception '%', v_problem using errcode = 'PT422';
    end if;
  end if;
  -- serwer (service_role, migracje) pisze stan zaufany; limit czasu dotyczy gracza
  if not v_player then
    return new;
  end if;
  -- skrócenie budowy ze sklepu (#577); błąd zapisu cofa też skasowanie
  delete from private.castle_build_bonus b where b.player_id = new.player_id returning b.ms into v_bonus;
  if tg_op = 'INSERT' then
    v_old := private.start_buildings(new.data);
    -- INSERT_GRACE = 6 godzin
    select extract(epoch from now() - coalesce(p.castle_reset_at, p.created_at)) * 1000 + 6 * 3600 * 1000 into v_avail
    from public.players p where p.id = new.player_id;
    v_avail := coalesce(v_avail, 6 * 3600 * 1000);
  else
    v_old := old.data;
    v_avail := extract(epoch from now() - old.updated_at) * 1000 + old.build_credit_ms + coalesce(v_bonus, 0);
  end if;
  if not v_same then
    if private.locked_new_building(v_old, new.data) then
      raise exception 'building_locked' using errcode = 'PT422';
    end if;
    -- BUILDER_TIME_PERCENT = 90; TOLERANCE = 5 minut łącznie (kredyt najwyżej -5 minut)
    v_need := private.build_need_ms(v_old, new.data) * 90 / 100;
    if v_avail - v_need < -5 * 60 * 1000 then
      raise exception 'build_too_fast' using errcode = 'PT422';
    end if;
  end if;
  new.build_credit_ms := least(v_avail - v_need, private.queue_head_ms(new.data))::bigint;
  return new;
end;
$$;

revoke all on function private.check_castle_buildings() from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Katalog (nowe kolumny na końcu; zmiana typu wyniku wymaga drop)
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
  build_minutes integer
)
language sql
stable
security invoker
set search_path = ''
as $$
  select g.id, g.name, g.sort_order, o.id, o.slot, o.name, o.resource, o.amount, o.cooldown_minutes,
    case when c.last_at + make_interval(mins => o.cooldown_minutes) > now()
      then c.last_at + make_interval(mins => o.cooldown_minutes) end,
    now(), o.kind, o.bundle, o.build_minutes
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
  'Sklep w Targu (#408, #577): widoczne grupy i oferty (typ, pakiet, minuty) z next_available_at gracza i czasem serwera.';
revoke all on function public.shop_catalog() from public, anon, authenticated;
grant execute on function public.shop_catalog() to authenticated;

-- ---------------------------------------------------------------------------------------------
-- Odbiór
-- ---------------------------------------------------------------------------------------------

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
  where t.id = p_offer and t.active and t.archived_at is null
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
  'Odbiór oferty sklepu (#408, #577): widoczna oferta, odnowienie (cooldown), magazyn wszystko albo nic (storage_full), skrócenie tylko przy budowie (no_build); surowce do castle_loot_pending, minuty do private.castle_build_bonus. Tylko dla service_role (Edge Function shop_claim).';
revoke all on function public.claim_offer(uuid, bigint) from public, anon, authenticated;
grant execute on function public.claim_offer(uuid, bigint) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Złoto z pakietów w budżecie złota (najnowsza wersja z `*_castle_reset.sql`)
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
    - coalesce((select sum(50
          + case when private.json_int(g -> 'level', 1, 3) >= 2 then 80 else 0 end
          + case when private.json_int(g -> 'level', 1, 3) >= 3 then 150 else 0 end)
        from jsonb_array_elements(case when jsonb_typeof(p_generals -> 'roster') = 'array'
          then p_generals -> 'roster' else '[]'::jsonb end) g), 0)
    - 50 * coalesce(p_paid, 0)
    -- płatne zmiany doktryny (#107): CHANGE_GOLD = 100 za każdą, liczba zapisana przez wyzwalacz
    - 100 * coalesce((select c.doctrine_paid from public.castles c where c.player_id = p_player), 0)
$$;

revoke all on function private.ruler_gold_left(uuid, jsonb, integer) from public, anon, authenticated;
grant execute on function private.ruler_gold_left(uuid, jsonb, integer) to service_role;
