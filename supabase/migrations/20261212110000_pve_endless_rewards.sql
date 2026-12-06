-- Nagrody za fale Oblężenia po samouczku (#843, ADR 0104).
--
-- Fale po samouczku (fala 6 i dalej, `wave` >= PveWaves.COUNT = 5) idą przez Edge Function `pve_wave` jak fale
-- samouczka i dają zasoby oraz towary do produkcji. Liczby pilnuje test gry (`tests/test_pve_endless_rewards.gd`)
-- po znacznikach w komentarzach:
-- - PveWaves.MAX_WAVE = 9999: najwyższy numer fali w `begin_wave` i w tabeli przebiegów;
-- - skład fali (PveWaves.endless_step): AGE_BASES = [[8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1]] (liczby
--   jednostek w składzie bazowym epok I–IV), GROWTH_PERCENT = 20, MAX_ENEMIES = 80; w epoce I krok od 1, dalej od 0;
-- - nagroda: ENDLESS_RES_PER_ENEMY = [10, 6, 10, 0] za wroga, razy numer epoki wroga (I = 1), bez złota;
-- - towary: GOODS_PER_ENEMIES = 5 (1 sztuka na 5 wrogów z każdego towaru epoki),
--   ENDLESS_GOODS = [[0, 2, 3, 4, 5], [0, 2, 3, 4, 5], [5, 0, 22, 23], [5, 0, 22, 23]] (GoodsConfig.Good);
-- - ENDLESS_DAILY_REWARDS = 5 nagrodzonych fal po samouczku w ostatnich 24 h (zegar serwera);
-- - ENDLESS_MIN_S = 30: wygrana najwcześniej 30 s po starcie (fala samouczka dalej 5 s).
--
-- Ochrona (ADR 0104, zastępuje punkt 5 ADR 0024 dla fal po samouczku): wynik `won` dalej przychodzi z telefonu,
-- ale nagrodę liczy serwer ze swojego licznika (`private.pve_endless_progress`): kolejna nagradzana fala to
-- 5 + liczba nagrodzonych fal po samouczku, nie wyżej niż numer fali z telefonu. Spreparowany klient, który
-- wyśle falę 9999, dostaje nagrodę za kolejną falę z licznika, a nie za 9999, i najwyżej 5 razy na dobę.
-- Licznik leży w osobnej tabeli w schemacie private, bo przebiegi fal znikają po 30 dniach (ADR 0039),
-- a zapis w `castles` uruchamiałby wyzwalacze zapisu zamku.
--
-- Towary czekają w `castle_loot_pending.goods` i wchodzą do zbrojowni przy najbliższym zapisie zamku
-- (`check_castle_resources`, po kontroli `goods_too_fast`); telefon dolicza je z `castles.goods_applied`.

-- ---------------------------------------------------------------------------------------------
-- Tabele
-- ---------------------------------------------------------------------------------------------

alter table public.pve_wave_runs drop constraint pve_wave_runs_wave_check;
alter table public.pve_wave_runs add constraint pve_wave_runs_wave_check check (wave between 0 and 9999);
alter table public.pve_wave_runs
  add column reward_wave smallint check (reward_wave is null or reward_wave between 5 and 9999),
  add column goods jsonb not null default '{}'::jsonb check (jsonb_typeof(goods) = 'object');
comment on column public.pve_wave_runs.reward_wave is
  'Fala po samouczku, z której serwer policzył nagrodę (licznik private.pve_endless_progress, #843); null bez nagrody.';
comment on column public.pve_wave_runs.goods is
  'Towary z nagrody fali po samouczku {towar: liczba} (#843). Pisze tylko end_wave.';

alter table public.castle_loot_pending
  add column goods jsonb not null default '{}'::jsonb check (jsonb_typeof(goods) = 'object');
comment on column public.castle_loot_pending.goods is
  'Towary z nagród fal {towar: liczba}, które telefon jeszcze nie scalił (#843). Scala wyzwalacz zapisu zamku.';

alter table public.castles
  add column goods_applied jsonb not null default '{}'::jsonb check (jsonb_typeof(goods_applied) = 'object');
comment on column public.castles.goods_applied is
  'Towary z nagród fal scalone z goods.amounts w ostatnim zapisie zamku (#843): telefon dolicza je u siebie. Zmienia tylko wyzwalacz.';

create table private.pve_endless_progress (
  player_id uuid primary key references public.players (id) on delete cascade,
  rewarded integer not null default 0 check (rewarded between 0 and 9994),
  updated_at timestamptz not null default now()
);
comment on table private.pve_endless_progress is
  'Licznik nagrodzonych fal Oblężenia po samouczku (#843, ADR 0104). Pisze tylko end_wave; klient nie ma dostępu.';
alter table private.pve_endless_progress enable row level security;
revoke all on private.pve_endless_progress from public, anon, authenticated;
grant select, insert, update, delete on private.pve_endless_progress to service_role;

-- ---------------------------------------------------------------------------------------------
-- Skład i nagroda fali po samouczku (PveWaves)
-- ---------------------------------------------------------------------------------------------

-- Liczba wrogów w składzie bazowym `p_base` po `p_k` krokach wzrostu: suma ceil(n × (100 + 20·k) / 100).
create function private.pve_endless_total(p_base jsonb, p_k integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce(sum((e.value::text::integer * (100 + 20 * p_k) + 99) / 100), 0)::integer
  from jsonb_array_elements(p_base) e
$$;

-- Epoka wroga i liczba wrogów fali `p_wave` (>= 5): {epoka (0 = I), wrogowie}.
create function private.pve_endless_wave(p_wave integer)
returns integer[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_bases jsonb := '[[8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1], [8, 3, 3, 1]]';
  v_ages integer := jsonb_array_length(v_bases);
  v_left integer := p_wave - 5;
  v_first integer;
  v_last integer;
  v_steps integer;
begin
  for a in 0 .. v_ages - 1 loop
    v_first := case when a = 0 then 1 else 0 end;
    v_last := v_first;
    while private.pve_endless_total(v_bases -> a, v_last + 1) <= 80 loop
      v_last := v_last + 1;
    end loop;
    v_steps := v_last - v_first + 1;
    if v_left < v_steps or a = v_ages - 1 then
      return array[a, private.pve_endless_total(v_bases -> a, v_first + least(v_left, v_steps - 1))];
    end if;
    v_left := v_left - v_steps;
  end loop;
  return null;
end;
$$;

-- Nagroda za falę `p_wave`: samouczek z PveWaves.REWARDS, po nim za wrogów razy epoka (bez złota).
create or replace function private.pve_wave_reward(p_wave integer)
returns integer[]
language sql
immutable
set search_path = ''
as $$
  select case when p_wave < 5 then array(select ((('[[100, 50, 100, 10], [150, 100, 150, 15], [200, 150, 200, 20], [300, 200, 300, 30], [500, 300, 500, 50]]'::jsonb
        -> p_wave) ->> r)::integer)
      from generate_series(0, 3) r order by r)
    else (select array[10 * w[2] * (w[1] + 1), 6 * w[2] * (w[1] + 1), 10 * w[2] * (w[1] + 1), 0]
      from (select private.pve_endless_wave(p_wave) as w) x) end
$$;

-- Towary za falę `p_wave` po samouczku {towar: liczba}; w samouczku pusto.
create function private.pve_wave_goods(p_wave integer)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select case when p_wave < 5 then '{}'::jsonb
    else (select coalesce(jsonb_object_agg(g.value::text, w[2] / 5), '{}'::jsonb)
      from (select private.pve_endless_wave(p_wave) as w) x,
        jsonb_array_elements('[[0, 2, 3, 4, 5], [0, 2, 3, 4, 5], [5, 0, 22, 23], [5, 0, 22, 23]]'::jsonb -> w[1]) g) end
$$;

-- Dopisuje towary do kolejki gracza (wołane z end_wave i z wyzwalacza zapisu zamku).
create function private.add_goods_pending(p_player uuid, p_goods jsonb)
returns void
language sql
volatile
set search_path = ''
as $$
  insert into public.castle_loot_pending as l (player_id, amounts, goods) values (p_player, '{0, 0, 0, 0}', p_goods)
  on conflict (player_id) do update set
    goods = (select coalesce(jsonb_object_agg(s.k, s.n), '{}'::jsonb)
      from (select e.key as k, sum(e.value::text::bigint) as n
        from (select * from jsonb_each(l.goods) union all select * from jsonb_each(excluded.goods)) e
        group by e.key) s),
    updated_at = now()
$$;

revoke all on function private.pve_endless_total(jsonb, integer) from public, anon, authenticated;
revoke all on function private.pve_endless_wave(integer) from public, anon, authenticated;
revoke all on function private.pve_wave_reward(integer) from public, anon, authenticated;
revoke all on function private.pve_wave_goods(integer) from public, anon, authenticated;
revoke all on function private.add_goods_pending(uuid, jsonb) from public, anon, authenticated;
grant execute on function private.pve_endless_total(jsonb, integer) to service_role;
grant execute on function private.pve_endless_wave(integer) to service_role;
grant execute on function private.pve_wave_reward(integer) to service_role;
grant execute on function private.pve_wave_goods(integer) to service_role;
grant execute on function private.add_goods_pending(uuid, jsonb) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Start i koniec fali
-- ---------------------------------------------------------------------------------------------

create or replace function public.begin_wave(p_player uuid, p_wave integer)
returns table (
  run_id uuid,
  wave smallint
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_id uuid;
begin
  -- jeden start naraz na gracza: blokada wiersza gracza
  perform 1 from public.players p where p.id = p_player for update;
  if not found then
    raise exception 'player_not_found' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.castles c where c.player_id = p_player) then
    raise exception 'no_castle' using errcode = 'P0001';
  end if;
  if p_wave is null or p_wave < 0 or p_wave > 9999 then
    raise exception 'bad_wave' using errcode = 'P0001';
  end if;
  if p_wave < private.pve_progress(p_player) then
    raise exception 'wave_done' using errcode = 'P0001';
  end if;
  -- ENDLESS_DAILY_REWARDS = 5 nagrodzonych fal po samouczku w ostatnich 24 h
  if p_wave >= 5 and (select count(*) from public.pve_wave_runs r
      where r.player_id = p_player and r.reward_wave is not null
        and r.finished_at > now() - interval '24 hours') >= 5 then
    raise exception 'wave_daily_limit' using errcode = 'P0001';
  end if;
  -- WAVE_START_LIMIT = 10 startów na 10 minut
  if (select count(*) from public.pve_wave_runs r
      where r.player_id = p_player and r.started_at > now() - interval '10 minutes') >= 10 then
    raise exception 'rate_limited' using errcode = 'P0001';
  end if;
  update public.pve_wave_runs r set status = 'abandoned', finished_at = now()
  where r.player_id = p_player and r.status = 'started';
  insert into public.pve_wave_runs (player_id, wave) values (p_player, p_wave::smallint)
  returning id into v_id;
  return query select v_id, p_wave::smallint;
end;
$$;

comment on function public.begin_wave(uuid, integer) is
  'Start fali PvE (#288, #843): fala od postępu serwera w górę (do 9999), jedna naraz, 10 startów na 10 minut, fale po samouczku najwyżej 5 nagrodzonych na dobę.';

-- Zwraca też towary i falę licznika, więc zmienia się typ wyniku: drop i create.
drop function public.end_wave(uuid, uuid, boolean);

create function public.end_wave(p_player uuid, p_run uuid, p_won boolean)
returns table (
  status text,
  wave smallint,
  reward integer[],
  goods jsonb,
  reward_wave smallint
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  r public.pve_wave_runs%rowtype;
  v_reward integer[] := array[0, 0, 0, 0];
  v_goods jsonb := '{}';
  v_reward_wave integer;
  v_min interval;
begin
  -- blokada gracza przed falą: ta sama kolejność co w begin_wave
  perform 1 from public.players p where p.id = p_player for update;
  select * into r from public.pve_wave_runs t
  where t.id = p_run and t.player_id = p_player
  for update;
  if not found then
    raise exception 'wave_not_found' using errcode = 'P0001';
  end if;
  -- ponowienie po błędzie sieci: zapisany wynik
  if r.status <> 'started' then
    return query select r.status, r.wave, r.reward, r.goods, r.reward_wave;
    return;
  end if;
  -- WAVE_DEADLINE_S = 600
  if now() - r.started_at > interval '600 seconds' then
    update public.pve_wave_runs t set status = 'abandoned', finished_at = now() where t.id = r.id;
    return query select 'abandoned'::text, r.wave, null::integer[], '{}'::jsonb, null::smallint;
    return;
  end if;
  if p_won is null then
    raise exception 'bad_result' using errcode = 'P0001';
  end if;
  if p_won then
    -- WAVE_MIN_S = 5; ENDLESS_MIN_S = 30 po samouczku
    v_min := case when r.wave >= 5 then interval '30 seconds' else interval '5 seconds' end;
    if now() - r.started_at < v_min then
      raise exception 'wave_too_fast' using errcode = 'P0001';
    end if;
    -- fala poniżej postępu (nagrodzona w międzyczasie) wygrywa bez nagrody
    if r.wave >= private.pve_progress(p_player) then
      if r.wave < 5 then
        v_reward := private.pve_wave_reward(r.wave);
        -- Kupiec (#39): MERCHANT_GOLD_PERCENT złota z nagrody (przed Kupiecką), z perkiem z zamku na serwerze
        if private.castle_ruler_perk((select c.data from public.castles c where c.player_id = p_player)) = 10 then
          v_reward[4] := v_reward[4] * 110 / 100;
        end if;
        -- Kupiecka (#107): MERCHANT_GOLD_PERCENT złota z nagrody, z doktryną z zamku na serwerze w chwili końca fali
        if private.castle_doctrine((select c.data from public.castles c where c.player_id = p_player)) = 2 then
          v_reward[4] := v_reward[4] * 110 / 100;
        end if;
        perform private.add_loot_pending(p_player, v_reward::bigint[]);
      elsif (select count(*) from public.pve_wave_runs t
          where t.player_id = p_player and t.reward_wave is not null
            and t.finished_at > now() - interval '24 hours') < 5 then
        -- licznik serwera (ADR 0104): kolejna nagradzana fala, nie wyżej niż fala z telefonu
        v_reward_wave := least(r.wave, 5 + coalesce((select e.rewarded from private.pve_endless_progress e
          where e.player_id = p_player), 0));
        v_reward := private.pve_wave_reward(v_reward_wave);
        v_goods := private.pve_wave_goods(v_reward_wave);
        perform private.add_loot_pending(p_player, v_reward::bigint[]);
        perform private.add_goods_pending(p_player, v_goods);
        insert into private.pve_endless_progress as e (player_id, rewarded) values (p_player, 1)
        on conflict (player_id) do update set rewarded = least(e.rewarded + 1, 9994), updated_at = now();
      end if;
    end if;
  end if;
  update public.pve_wave_runs t
  set status = case when p_won then 'won' else 'lost' end, reward = v_reward, goods = v_goods,
    reward_wave = v_reward_wave::smallint, finished_at = now()
  where t.id = r.id;
  return query select case when p_won then 'won' else 'lost' end::text, r.wave, v_reward, v_goods,
    v_reward_wave::smallint;
end;
$$;

comment on function public.end_wave(uuid, uuid, boolean) is
  'Koniec fali PvE (#288, #843): nagroda za wygraną falę raz na falę i konto, do castle_loot_pending; po samouczku zasoby i towary z licznika serwera, najwcześniej 30 s po starcie, najwyżej 5 na dobę; ponowienie zwraca zapisany wynik.';

revoke all on function public.begin_wave(uuid, integer) from public, anon, authenticated;
revoke all on function public.end_wave(uuid, uuid, boolean) from public, anon, authenticated;
grant execute on function public.begin_wave(uuid, integer) to service_role;
grant execute on function public.end_wave(uuid, uuid, boolean) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Wyzwalacz zapisu zamku: towary z kolejki (najnowsza wersja z `*_too_fast_details.sql`)
-- ---------------------------------------------------------------------------------------------

create or replace function private.check_castle_resources()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_problem text;
  v_pending bigint[];
  v_pending_goods jsonb;
  v_goods_applied jsonb := '{}';
  v_goods_amounts jsonb;
  v_cur bigint;
  v_add bigint;
  v_put bigint;
  g record;
  v_before jsonb;
  v_after jsonb;
  v_applied integer[] := array[0, 0, 0, 0];
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  v_old jsonb;
  v_elapsed numeric;
  v_new_amounts bigint[];
  v_old_amounts bigint[];
  v_credit numeric[] := array[0, 0, 0, 0];
  v_hide bigint[] := array[0, 0, 0, 0];
  v_prod bigint[];
  v_use bigint[];
  v_build_spend bigint[] := array[0, 0, 0, 0];
  v_build_refund bigint[] := array[0, 0, 0, 0];
  v_other bigint[] := array[0, 0, 0, 0];
  v_cap bigint;
  v_spend numeric;
  v_tol numeric;
  v_slack numeric;
  v_hide_tol numeric;
  v_base numeric;
  v_out_credit numeric[] := array[0, 0, 0, 0];
  v_out_hide bigint[] := array[0, 0, 0, 0];
  v_has_old boolean := false;
  v_boost numeric[] := array[0, 0, 0, 0];
begin
  -- PUSH_LIMIT = 90 zapisów w 10 minut; odrzucony zapis cofa też licznik
  if tg_op = 'UPDATE' then
    if old.push_window_at is null or old.push_window_at <= now() - interval '10 minutes' then
      new.push_window_at := now();
      new.push_count := 1;
    else
      new.push_window_at := old.push_window_at;
      new.push_count := old.push_count + 1;
      if new.push_count > 90 then
        raise exception 'castle_rate_limited' using errcode = 'PT429';
      end if;
    end if;
  end if;

  -- zapasy z telefonu: kształt i pojemność; złoto sprawdzamy dopiero po scaleniu łupu
  v_problem := private.castle_economy_problem(new.player_id, new.data, new.ruler_perk_paid);
  if v_problem in ('bad_economy', 'over_capacity') then
    raise exception '%', v_problem using errcode = 'PT422';
  end if;

  -- #282: bilans surowców od poprzedniego zapisu, tylko zapisy gracza (serwer pisze stan zaufany).
  -- #288: bez nagród fal PvE: nagrodę za wygraną falę dopisuje `end_wave` do `castle_loot_pending`,
  -- a ta wchodzi niżej, po bilansie, jak łup z ataku. `pve.cleared` z telefonu nic tu nie daje.
  if v_role in ('authenticated', 'anon') then
    v_new_amounts := private.economy_amounts(new.data);
    -- INSERT: kredyt z nowego wiersza, czyli domyślne 0 (klient wstawia tylko player_id, map_seed, save_version i data)
    v_credit := new.economy_credit;
    if tg_op = 'UPDATE' then
      v_old_amounts := private.economy_amounts(old.data);
      v_credit := old.economy_credit;
      v_hide := old.hide_credit;
    end if;
    -- gra zawsze zapisuje `economy`; zamek gracza, który traci zapasy w kolejnym zapisie, nie dałby łupu w PvP.
    -- Pierwszy zapis (INSERT) bez `economy` przechodzi bez bilansu: liczy się od pierwszego zapisu z zapasami.
    if v_new_amounts is null and tg_op = 'UPDATE' then
      raise exception 'economy_missing' using errcode = 'PT422';
    end if;
    if v_new_amounts is not null then
      if v_old_amounts is null then
        -- pierwszy zapis z zapasami: od nowej gry (EconomyConfig.START) i czasu od założenia konta; INSERT_GRACE = 6 godzin
        v_old := private.start_buildings(new.data);
        v_old_amounts := array[500, 300, 300, 50];
        select extract(epoch from now() - coalesce(p.castle_reset_at, p.created_at)) * 1000 + 6 * 3600 * 1000 into v_elapsed
        from public.players p where p.id = new.player_id;
        v_elapsed := coalesce(v_elapsed, 6 * 3600 * 1000);
      else
        v_has_old := true;
        v_old := old.data;
        v_elapsed := greatest(extract(epoch from now() - old.updated_at) * 1000, 0);
      end if;
      v_prod := private.production_max(v_old, new.data);
      -- #33: okna ×2 z reklam (BOOST_FACTOR = 2): produkcja jeszcze raz za czas w oknie od poprzedniego zapisu
      for i in 1 .. 3 loop
        v_boost[i] := private.boost_overlap_ms(new.player_id, i - 1, now() - make_interval(secs => v_elapsed / 1000.0), now());
      end loop;
      v_use := private.consumption_max(v_old, new.data);
      -- bez zmiany siatki i kolejki budowy wydatek i zwrot budowy są zerowe (#483)
      if not (v_has_old and private.castle_parts_same(v_old, new.data, array['grid', 'queue'])) then
        select f.spend, f.refund into v_build_spend, v_build_refund from private.build_flow(v_old, new.data) f;
      end if;
      -- bez zmiany badań, wojska, obrony, zwiadu i generałów pozostałe wydatki są zerowe (#483)
      if not (v_has_old and private.castle_parts_same(v_old, new.data,
          array['research', 'recruitment', 'defense', 'scout', 'generals'])) then
        v_other := private.other_spend(v_old, new.data);
      end if;
      v_cap := private.castle_capacity(new.data);
      for i in 1 .. 4 loop
        v_spend := v_build_spend[i] + v_other[i] + case when i = 4 and tg_op = 'UPDATE'
          then 50 * greatest(new.ruler_perk_paid - old.ruler_perk_paid, 0)
            -- zmiana doktryny (#107) przyjęta w tym zapisie przez castles_check_doctrine
            + 100 * greatest(new.doctrine_paid - old.doctrine_paid, 0) else 0 end
          -- zamiana perka władcy (#39) przyjęta w tym zapisie przez castles_check_ruler_swap: SWAP_GOLD = 500
          + case when i = 4 and new.ruler_perk_swap = 2
              and (tg_op = 'INSERT' or old.ruler_perk_swap < 2) then 500 else 0 end;
        -- przyrost: TOLERANCE = 5 minut produkcji plus ROUND_SLACK = 2 łącznie
        v_tol := v_prod[i] * 5 * 60 * 1000 / 3600000.0 + 2;
        v_slack := v_credit[i] + v_prod[i] * (v_elapsed + v_boost[i]) / 3600000.0 + v_build_refund[i]
          - (v_new_amounts[i] - v_old_amounts[i]) - v_spend;
        if v_slack < -v_tol then
          -- res: 0 drewno, 1 kamień, 2 żywność, 3 złoto (EconomyConfig.Res); gained = przyrost z telefonu
          -- szczegóły tylko do logu serwera (LOG nie idzie do klienta, a log zostaje mimo wycofania zapisu)
          raise log 'economy_too_fast res=% slack=% tol=% elapsed_ms=% prod_per_h=% boost_ms=% credit=% gained=% '
              'spend=% refund=% shop_bonus_ms=% op=%',
            i - 1, round(v_slack, 2), round(v_tol, 2), round(v_elapsed), v_prod[i], round(v_boost[i]),
            round(v_credit[i], 2), v_new_amounts[i] - v_old_amounts[i], v_spend, v_build_refund[i],
            coalesce(nullif(current_setting('castle.shop_bonus_ms', true), ''), '0'), lower(tg_op);
          raise exception 'economy_too_fast' using errcode = 'PT422';
        end if;
        -- #515: kredyt dokładnie, bez floor: telefon przenosi ułamki produkcji (economy.remainder), więc ucinanie
        -- ich co zapis zabierało ~0,5 sztuki na zapis, aż uczciwy zapis spadał poniżej -v_tol
        v_out_credit[i] := round(least(v_slack, v_tol), 6);
        -- spadek (bez pierwszego zapisu): HIDE_SLACK = [100, 100, 100, 20] plus 5 minut produkcji i zużycia,
        -- odnawiane w godzinę
        if v_has_old then
          v_hide_tol := (v_prod[i] + v_use[i]) * 5 * 60 * 1000 / 3600000.0 + (array[100, 100, 100, 20])[i];
          v_base := case when i < 4 then least(v_old_amounts[i], v_cap) else v_old_amounts[i] end;
          v_slack := v_hide[i] + least(v_hide_tol * v_elapsed / 3600000.0, v_hide_tol)
            + v_new_amounts[i] - (v_base - v_spend - v_use[i] * v_elapsed / 3600000.0);
          if v_slack < -v_hide_tol then
            raise exception 'economy_hidden' using errcode = 'PT422';
          end if;
          v_out_hide[i] := ceil(least(v_slack, 0))::bigint;
        end if;
      end loop;
      new.economy_credit := v_out_credit;
      new.hide_credit := v_out_hide;
    end if;
  end if;

  if new.data ? 'economy' then
    delete from public.castle_loot_pending l where l.player_id = new.player_id
    returning l.amounts, l.goods into v_pending, v_pending_goods;
    if v_pending is not null then
      v_before := new.data -> 'economy' -> 'amounts';
      v_after := private.amounts_with_delta(new.data, v_pending);
      new.data := jsonb_set(new.data, '{economy,amounts}', v_after);
      for i in 0 .. 3 loop
        v_applied[i + 1] := ((v_after ->> i)::numeric - (v_before ->> i)::numeric)::integer;
      end loop;
    end if;
    -- #843 (ADR 0104): towary z nagród fal po samouczku do zbrojowni; ARMORY_CAPACITY = 1000, nadmiar przepada.
    -- Po kontroli towarów (`castles_check_army` działa przed `castles_resources`), więc nie liczą się do
    -- `goods_too_fast`; następny zapis liczy przyrost od tej kopii. Zapis bez listy towarów oddaje je do kolejki.
    if v_pending_goods is not null and v_pending_goods <> '{}'::jsonb then
      v_goods_amounts := new.data -> 'goods' -> 'amounts';
      if jsonb_typeof(v_goods_amounts) = 'array' then
        for g in select e.key::integer as good, e.value::text::bigint as n from jsonb_each(v_pending_goods) e loop
          if g.good >= 0 and g.good < jsonb_array_length(v_goods_amounts) and g.n > 0 then
            v_cur := coalesce(private.json_int(v_goods_amounts -> g.good, 0, 10000000), 0);
            v_put := greatest(v_cur, least(v_cur + g.n, 1000));
            v_add := v_put - v_cur;
            if v_add > 0 then
              v_goods_amounts := jsonb_set(v_goods_amounts, array[g.good::text], to_jsonb(v_put));
              v_goods_applied := v_goods_applied || jsonb_build_object(g.good::text, v_add);
            end if;
          end if;
        end loop;
        new.data := jsonb_set(new.data, '{goods,amounts}', v_goods_amounts);
      else
        perform private.add_goods_pending(new.player_id, v_pending_goods);
      end if;
    end if;
    v_problem := private.castle_economy_problem(new.player_id, new.data, new.ruler_perk_paid);
    if v_problem is not null then
      raise exception '%', v_problem using errcode = 'PT422';
    end if;
  end if;
  new.loot_applied := v_applied;
  new.goods_applied := v_goods_applied;
  return new;
end;
$$;


revoke all on function private.check_castle_resources() from public, anon, authenticated;
