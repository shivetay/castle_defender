-- Poprawka generała ze sklepu (#599): zapis zamku po zakupie był odrzucany (`economy_hidden`).
--
-- Gra zdejmowała cenę ze złota sama, a bilans zapisu (`private.check_castle_resources`, `private.other_spend`)
-- liczył kupionego generała jak zwykłą rekrutację za 50 zł, więc brakujące 100 zł wyglądało na schowane złoto.
-- Teraz cenę zdejmuje serwer, tak jak dopisuje surowce z innych ofert:
-- - `public.claim_offer` (z `*_shop_general.sql`) przy kind 5 dopisuje -price_gold złota do łupu czekającego
--   (`castle_loot_pending`). Najbliższy zapis zamku scala je z zapasami, a gra dostaje zmianę w `loot_applied`.
--   Drugi zakup sprawdza złoto razem z łupem czekającym, więc widzi już cenę pierwszego.
-- - `private.generals_gold` (z `*_economy_growth.sql`) nie liczy rekrutacji 50 zł generałowi ze sklepu: jego cenę
--   bilans dostaje z łupu czekającego, a nie z wydatku na generałów.
-- pgTAP: `supabase/tests/database/shop_general_gold_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Wydatek na generałów w bilansie zapisu
-- ---------------------------------------------------------------------------------------------

-- Złoto wydane na generałów w zapisie (jak w `*_economy_growth.sql`): rekrutacja 50 zł tylko zwykłego generała,
-- awanse 80 i 150 zł każdego.
create or replace function private.generals_gold(p_castle jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce(sum(case when private.general_is_shop(private.json_int(g -> 'kind', 0, private.general_max())::integer)
        then 0 else 50 end
      + case when private.json_int(g -> 'level', 1, 3) >= 2 then 80 else 0 end
      + case when private.json_int(g -> 'level', 1, 3) >= 3 then 150 else 0 end), 0)::bigint
  from jsonb_array_elements(case when jsonb_typeof(p_castle -> 'generals' -> 'roster') = 'array'
    then p_castle -> 'generals' -> 'roster' else '[]'::jsonb end) g
$$;

revoke all on function private.generals_gold(jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Odbiór oferty
-- ---------------------------------------------------------------------------------------------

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
  elsif o.kind = 5 then
    -- #599 (poprawka): cenę zdejmuje serwer, jak łup ujemny; gra dostaje ją przy najbliższym zapisie (loot_applied)
    perform private.add_loot_pending(p_player, array[0, 0, 0, -o.price_gold]::bigint[]);
  else
    perform private.add_loot_pending(p_player, v_delta);
  end if;
  return query select o.id, o.resource, o.amount, v_at,
    case when o.kind = 5 then null else v_at + make_interval(mins => o.cooldown_minutes) end,
    o.kind, o.bundle, o.build_minutes, o.general, o.price_gold;
end;
$$;

comment on function public.claim_offer(uuid, bigint) is
  'Odbiór zwykłej oferty sklepu (#408, #577, #33, #599): bez ofert za reklamę, odnowienie (cooldown), magazyn wszystko albo nic (storage_full), skrócenie tylko przy budowie (no_build), generał ze sklepu raz na zamek za złoto zdjęte przez łup czekający (age_locked, already_owned, roster_full, no_gold). Tylko dla service_role (Edge Function shop_claim).';
revoke all on function public.claim_offer(uuid, bigint) from public, anon, authenticated;
grant execute on function public.claim_offer(uuid, bigint) to service_role;
