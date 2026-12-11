-- #1025 (ADR 0145, PR 1): limit liczby budynków produkcji i Magazynu na epokę Dworu oraz miejsca ponad limit za złoto.
--
-- Decyzje właścicielki (#1025, 11.12.2026), liczby TYMCZASOWE:
-- - limit na rodzaj (BuildConfig.COUNT_LIMITS) w epokach Dworu I–V, z placami budowy i ruinami:
--   Chata drwala (4), Rybak (16), Pole i spichlerz (28), Kamieniołom (30): PRODUCER_LIMIT = [4, 6, 8, 10, 12];
--   Magazyn (25): WAREHOUSE_LIMIT = [5, 6, 7, 8, 9]. Inne budynki bez limitu (Bastion ma swój z `*_bastion.sql`);
-- - miejsca ponad limit za złoto: najwyżej 4 na rodzaj (MAX_BUILDING_SLOTS = 4), cena rośnie z każdym:
--   BUILDING_SLOT_GOLD = [300, 800, 1500, 2500]. Kupione miejsce dolicza się
--   do limitu każdej epoki i zostaje do końca sezonu;
-- - zamek, który już ma więcej budynków rodzaju niż limit, zostaje bez zmian: odrzucany jest tylko zapis, w którym
--   liczba budynków rodzaju rośnie ponad limit (rozbiórka zwalnia miejsce, ponowna budowa ponad limit już nie).
--
-- Zakup przyjmuje serwer (wzór doktryny z `*_castle_doctrine.sql`):
-- - telefon prosi o miejsce w zapisie zamku (`data -> queue -> building_slots`, {rodzaj: liczba}) i odejmuje cenę
--   ze swojego złota. Wyzwalacz `castles_check_building_slots` (przed `castles_check_buildings` i `castles_resources`
--   w kolejności nazw) przyjmuje liczby 0..4 tylko dla rodzajów z limitem (inaczej `bad_queue`, PT422), nie pozwala
--   ich zmniejszyć (kupione zostaje) i zapisuje przyjęty stan w `castles.building_slots` oraz z powrotem w zapisie;
-- - cena nowych miejsc to wydatek złota w bilansie zapisu (`private.build_flow`, `check_castle_resources` woła ją
--   przy zmianie `queue`): zakup bez odjętego złota albo bez złota na niego to `economy_too_fast`, a złoto odjęte bez
--   zakupu `economy_hidden`. Suma cen kupionych miejsc zmniejsza budżet złota (`private.gold_budget`, `gold_unbacked`);
-- - `castles.building_slots` zmienia tylko wyzwalacz: gracz ma uprawnienia do zapisu wyłącznie `save_version` i `data`.
--
-- Limit sprawdza `private.building_limit_problem` w `check_castle_buildings` (najnowsza wersja z `*_too_fast_details.sql`
-- z dopisanym limitem), tylko przy zapisie gracza: serwer (service_role, migracje) i zamki-boty nie mają limitu.
--
-- Sezon i reset: start sezonu (ADR 0107, `*_season_castle_reset.sql`) i Zacznij od nowa (ADR 0050) usuwają wiersz
-- zamku, więc kupione miejsca znikają razem z nim; konto usuwa je kaskadą (castles → players → auth.users).
-- Nowe dane o graczu: liczba kupionych miejsc na rodzaj przy zamku (owner-only, RLS `castles`).
--
-- Zgodność: starszy klient nie zna limitu i jego zapis z nowym budynkiem ponad limit wraca z `building_limit` (PT422),
-- a telefon przywraca zamek z serwera. Migrację wgrywa się RAZEM z wydaniem klienta z #1025 i podbiciem `min_code`.
-- Liczby pilnuje test gry `tests/test_building_limit.gd` (po znacznikach wyżej), a pgTAP
-- `supabase/tests/database/building_limits_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Kolumna
-- ---------------------------------------------------------------------------------------------

alter table public.castles
  add column building_slots jsonb not null default '{}'::jsonb check (jsonb_typeof(building_slots) = 'object');

comment on column public.castles.building_slots is
  'Miejsca ponad limit budynków kupione za złoto (#1025, ADR 0145): {rodzaj: 1..2}. Zmienia tylko wyzwalacz; znika z wierszem zamku (sezon, reset, usunięcie konta).';

-- ---------------------------------------------------------------------------------------------
-- Funkcje pomocnicze
-- ---------------------------------------------------------------------------------------------

-- Rodzaje z limitem i miejscami ponad limit (BuildConfig.COUNT_LIMITS): Chata drwala, Rybak, Magazyn, Pole, Kamieniołom.
-- Jedno miejsce na listę rodzajów, liczbę miejsc i ceny: reszta migracji woła te funkcje.
create function private.building_slot_kinds()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['4', '16', '25', '28', '30']
$$;

-- Liczba kupionych miejsc rodzaju `p_kind` w `p_slots` ({rodzaj: liczba}), 0..MAX_BUILDING_SLOTS (4); null, gdy wartość
-- jest spoza zakresu albo nie jest liczbą całkowitą (wyzwalacz odrzuca to jako `bad_queue`).
create function private.building_slot_count(p_slots jsonb, p_kind text)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select private.json_int(p_slots -> p_kind, 0, 4)
$$;

-- Złoto za `p_n` miejsc jednego rodzaju: suma BUILDING_SLOT_GOLD narastająco (0 / 300 / 1100 / 2600 / 5100).
create function private.building_slot_gold_sum(p_n bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select (array[0, 300, 1100, 2600, 5100]::bigint[])[least(greatest(coalesce(p_n, 0), 0), 4) + 1]
$$;

-- Miejsca ponad limit z zapisu zamku (`queue.building_slots`) albo pusty obiekt.
create function private.queue_building_slots(p_castle jsonb)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select case when jsonb_typeof(p_castle -> 'queue' -> 'building_slots') = 'object'
    then p_castle -> 'queue' -> 'building_slots' else '{}'::jsonb end
$$;

-- Złoto wydane na miejsca ponad limit `p_slots` ({rodzaj: liczba}), tylko rodzaje z limitem.
create function private.building_slots_gold(p_slots jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce(sum(private.building_slot_gold_sum(coalesce(private.building_slot_count(p_slots, k), 0))), 0)::bigint
  from unnest(private.building_slot_kinds()) k
  where jsonb_typeof(p_slots) = 'object'
$$;

-- Limit rodzaju `p_kind` przy Dworze na poziomie `p_manor` (narastająco, 1..25) z kupionymi miejscami `p_slots`
-- (BuildConfig.count_limit) albo null dla rodzaju bez tego limitu.
create function private.building_count_limit(p_kind bigint, p_manor bigint, p_slots jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case
      when p_kind in (4, 16, 28, 30) then (array[4, 6, 8, 10, 12]::bigint[])[v.age + 1]
      when p_kind = 25 then (array[5, 6, 7, 8, 9]::bigint[])[v.age + 1]
    end + coalesce(private.building_slot_count(p_slots, p_kind::text), 0)
  from (select least(greatest((greatest(coalesce(p_manor, 1), 1) - 1) / 5, 0), 4)::integer as age) v
$$;

-- Czy zapis `p_new` stawia nowy budynek rodzaju z limitem ponad limit: liczba budynków rodzaju (z placami budowy
-- i ruinami) rośnie względem `p_old` i przekracza limit epoki Dworu z `p_new` z kupionymi miejscami `p_slots`.
-- Zamek, który już miał więcej, przechodzi, dopóki tej liczby nie zwiększa.
create function private.building_limit_problem(p_old jsonb, p_new jsonb, p_slots jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  with m as (
    select coalesce((select greatest(b.level, 1) from private.castle_levels(p_new) b where b.kind = 5
      order by b.id limit 1), 1) as lv
  )
  select exists (
    select 1 from m, unnest(private.building_slot_kinds()::bigint[]) k
    where (select count(*) from private.castle_levels(p_new) b where b.kind = k)
      > greatest((select count(*) from private.castle_levels(p_old) b where b.kind = k),
        private.building_count_limit(k, m.lv, p_slots))
  )
$$;

revoke all on function private.building_slot_kinds() from public, anon, authenticated;
revoke all on function private.building_slot_count(jsonb, text) from public, anon, authenticated;
revoke all on function private.building_slot_gold_sum(bigint) from public, anon, authenticated;
revoke all on function private.queue_building_slots(jsonb) from public, anon, authenticated;
revoke all on function private.building_slots_gold(jsonb) from public, anon, authenticated;
revoke all on function private.building_count_limit(bigint, bigint, jsonb) from public, anon, authenticated;
revoke all on function private.building_limit_problem(jsonb, jsonb, jsonb) from public, anon, authenticated;
grant execute on function private.building_slots_gold(jsonb) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Zakup miejsc przy zapisie zamku
-- ---------------------------------------------------------------------------------------------

-- Przed zapisem zamku: miejsca ponad limit z zapisu, tylko rodzaje z limitem i 0..4 (inaczej `bad_queue`), nigdy mniej
-- niż już kupione. Przyjęty stan trafia do `building_slots` i z powrotem do zapisu; cenę nowych pobiera bilans
-- (`private.build_flow`). SECURITY DEFINER, bo gracz zapisuje jako `authenticated` i nie woła funkcji `private`.
create function private.check_castle_building_slots()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_old jsonb := case when tg_op = 'UPDATE' then old.building_slots else '{}'::jsonb end;
  v_want jsonb := new.data -> 'queue' -> 'building_slots';
  v_out jsonb := '{}'::jsonb;
  v_n bigint;
  k text;
begin
  if v_want is not null and jsonb_typeof(v_want) <> 'object' then
    raise exception 'bad_queue' using errcode = 'PT422';
  end if;
  v_want := coalesce(v_want, '{}'::jsonb);
  for k in select jsonb_object_keys(v_want) loop
    if not (k = any (private.building_slot_kinds())) or private.building_slot_count(v_want, k) is null then
      raise exception 'bad_queue' using errcode = 'PT422';
    end if;
  end loop;
  foreach k in array private.building_slot_kinds() loop
    -- kupione miejsce zostaje do końca sezonu: zapis z mniejszą liczbą wraca do przyjętej
    v_n := greatest(coalesce(private.building_slot_count(v_old, k), 0), private.building_slot_count(v_want, k), 0);
    if v_n > 0 then
      v_out := v_out || jsonb_build_object(k, v_n);
    end if;
  end loop;
  new.building_slots := v_out;
  if jsonb_typeof(new.data -> 'queue') = 'object' and (new.data -> 'queue' ? 'building_slots' or v_out <> '{}'::jsonb) then
    new.data := jsonb_set(new.data, '{queue,building_slots}', v_out);
  end if;
  return new;
end;
$$;

revoke all on function private.check_castle_building_slots() from public, anon, authenticated;

create trigger castles_check_building_slots
  before insert or update of data on public.castles
  for each row execute function private.check_castle_building_slots();

-- ---------------------------------------------------------------------------------------------
-- Limit przy zapisie gracza (najnowsza wersja z `*_too_fast_details.sql` z dopisanym limitem)
-- ---------------------------------------------------------------------------------------------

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
  v_elapsed numeric;
  v_credit bigint;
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
  -- tylko do logu w check_castle_resources (ten sam zapis, ta sama transakcja)
  perform set_config('castle.shop_bonus_ms', coalesce(v_bonus, 0)::text, true);
  if tg_op = 'INSERT' then
    v_old := private.start_buildings(new.data);
    -- INSERT_GRACE = 6 godzin
    select extract(epoch from now() - coalesce(p.castle_reset_at, p.created_at)) * 1000 + 6 * 3600 * 1000 into v_avail
    from public.players p where p.id = new.player_id;
    v_avail := coalesce(v_avail, 6 * 3600 * 1000);
  else
    v_old := old.data;
    v_elapsed := extract(epoch from now() - old.updated_at) * 1000;
    v_credit := old.build_credit_ms;
    v_avail := v_elapsed + v_credit + coalesce(v_bonus, 0);
  end if;
  if not v_same then
    if private.locked_new_building(v_old, new.data) then
      raise exception 'building_locked' using errcode = 'PT422';
    end if;
    -- limit budynków produkcji i Magazynu (#1025): nowy budynek rodzaju ponad limit epoki Dworu z kupionymi miejscami
    if private.building_limit_problem(v_old, new.data, new.building_slots) then
      raise exception 'building_limit' using errcode = 'PT422';
    end if;
    -- BUILDER_TIME_PERCENT = 90; TOLERANCE = 5 minut łącznie (kredyt najwyżej -5 minut)
    v_need := private.build_need_ms(v_old, new.data) * 90 / 100;
    if v_avail - v_need < -5 * 60 * 1000 then
      -- szczegóły tylko do logu serwera (LOG nie idzie do klienta, a log zostaje mimo wycofania zapisu)
      raise log 'build_too_fast need_ms=% avail_ms=% elapsed_ms=% credit_ms=% shop_bonus_ms=% tolerance_ms=% op=%',
        v_need, round(v_avail), coalesce(round(v_elapsed)::text, '-'), coalesce(v_credit::text, '-'),
        coalesce(v_bonus, 0), 5 * 60 * 1000, lower(tg_op);
      raise exception 'build_too_fast' using errcode = 'PT422';
    end if;
  end if;
  new.build_credit_ms := least(v_avail - v_need, private.queue_head_ms(new.data))::bigint;
  return new;
end;
$$;

revoke all on function private.check_castle_buildings() from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Bilans zapisu (jak w `*_queue_slots.sql`) z ceną nowych miejsc ponad limit w złocie
-- ---------------------------------------------------------------------------------------------

create or replace function private.build_flow(p_old jsonb, p_new jsonb)
returns table (spend bigint[], refund bigint[])
language sql
immutable
set search_path = ''
as $$
  with n as (select distinct x.id, x.kind, x.level from private.build_paid(p_new) x),
  o as (select distinct x.id, x.kind, x.level from private.build_paid(p_old) x),
  oq as (select distinct x.id, x.kind, x.level from private.build_paid(p_old) x where x.queued
    and not exists (select 1 from private.build_paid(p_old) y
      where not y.queued and y.id = x.id and y.kind = x.kind and y.level = x.level)),
  s as (select private.build_cost(n.kind, n.level) c from n
    where not exists (select 1 from o where o.id = n.id and o.kind = n.kind and o.level = n.level)),
  r as (select private.build_cost(oq.kind, oq.level) c from oq
    where not exists (select 1 from n where n.id = oq.id and n.kind = oq.kind and n.level = oq.level)),
  ns as (select distinct x.id, x.level, x.gold from private.segment_orders(p_new) x where x.gold > 0),
  os as (select distinct x.id, x.level, x.gold from private.segment_orders(p_old) x where x.gold > 0),
  sg as (select coalesce(sum(ns.gold), 0) g from ns
    where not exists (select 1 from os where os.id = ns.id and os.level = ns.level and os.gold = ns.gold)),
  rg as (select coalesce(sum(os.gold), 0) g from os
    where not exists (select 1 from ns where ns.id = os.id and ns.level = os.level and ns.gold = os.gold)
      and not exists (select 1 from private.castle_levels(p_new) b where b.id = os.id and b.level >= os.level))
  select
    array(select (coalesce((select sum(s.c[i]) from s), 0) + case when i = 4 then (select sg.g from sg)
        -- nowe miejsca kolejki (#447): cena miejsc ponad poprzedni zapis, bez zwrotu przy spadku
        + greatest(private.queue_slots_gold(private.queue_extra_slots(p_new))
          - private.queue_slots_gold(private.queue_extra_slots(p_old)), 0)
        -- nowe miejsca ponad limit budynków (#1025): przyjęte przez `castles_check_building_slots`, bez zwrotu
        + greatest(private.building_slots_gold(private.queue_building_slots(p_new))
          - private.building_slots_gold(private.queue_building_slots(p_old)), 0) else 0 end)::bigint
      from generate_series(1, 4) i order by i),
    array(select (coalesce((select sum(r.c[i]) from r), 0) + case when i = 4 then (select rg.g from rg) else 0 end)::bigint
      from generate_series(1, 4) i order by i)
$$;

revoke all on function private.build_flow(jsonb, jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Budżet złota (jak w `*_generals_gold_budget.sql`) z kupionymi miejscami ponad limit
-- ---------------------------------------------------------------------------------------------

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
$$;

revoke all on function private.gold_budget(uuid, integer) from public, anon, authenticated;
grant execute on function private.gold_budget(uuid, integer) to service_role;
