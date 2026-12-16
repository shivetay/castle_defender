-- Tańszy zapis zamku: bez powtórzonych sprawdzeń (ADR 0036, uzupełnienie z 16.12.2026). Reguły się nie zmieniają.
--
-- 1. Bilans towarów (`private.goods_balance`) liczył się dwa razy z tymi samymi danymi: w `castles_check_army` i zaraz
--    potem w `castles_check_army_focus`. Sprawdzenie skupienia (#981) idzie teraz w `check_castle_army` z wynikiem
--    jednego bilansu, a drugi wyzwalacz znika. Kody odmowy i kredyty zostają te same.
-- 2. Pierwsze sprawdzenie zapasów w `check_castle_resources` liczyło też budżet złota (`private.ruler_gold_left`), po czym
--    odrzucało wynik `gold_unbacked`, bo złoto sprawdza się dopiero po scaleniu łupu. Teraz woła samo
--    `private.castle_stock_problem` (kształt i pojemność). Sprawdzenie złota po scaleniu łupu zostaje.
-- Liczby wywołań pilnuje `supabase/tests/database/faster_castle_checks_test.sql`.

-- Kształt i pojemność zapasów, bez złota: pierwsza część `castle_economy_problem`.
create function private.castle_stock_problem(p_castle jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_economy jsonb := p_castle -> 'economy';
  v_amounts jsonb;
  v_cap integer;
  x bigint;
begin
  if v_economy is null then
    return null;
  end if;
  v_amounts := v_economy -> 'amounts';
  if jsonb_typeof(v_economy) <> 'object' or jsonb_typeof(v_amounts) is distinct from 'array'
      or jsonb_array_length(v_amounts) <> 4 then
    return 'bad_economy';
  end if;
  v_cap := private.castle_capacity(p_castle);
  for i in 0 .. 3 loop
    x := private.json_int(v_amounts -> i, 0, 10000000);
    if x is null then
      return 'bad_economy';
    end if;
    if i < 3 and x > v_cap then
      return 'over_capacity';
    end if;
  end loop;
  return null;
end;
$$;

-- Zapasy z pokryciem złota: budżet pomniejszony o kupione miejsca kolejki budowy i badań (jak w `*_research_queue.sql`).
create or replace function private.castle_economy_problem(p_player uuid, p_castle jsonb, p_paid integer)
returns text
language plpgsql
stable
set search_path = ''
as $$
declare
  v_problem text := private.castle_stock_problem(p_castle);
begin
  if v_problem is not null or p_castle -> 'economy' is null then
    return v_problem;
  end if;
  if private.json_int(p_castle -> 'economy' -> 'amounts' -> 3, 0, 10000000)
      > private.ruler_gold_left(p_player, p_castle -> 'generals', p_paid)
        - private.queue_slots_gold(private.queue_extra_slots(p_castle))
        - private.queue_slots_gold(private.research_extra_slots(p_castle)) then
    return 'gold_unbacked';
  end if;
  return null;
end;
$$;

-- Wojsko, badania i towary: jak w `*_castle_reset.sql`, ze skupieniem produkcji z `*_production_focus.sql`.
create or replace function private.check_castle_army()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_problem text;
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  v_update boolean := tg_op = 'UPDATE' and v_role in ('authenticated', 'anon');
  v_same_research boolean := v_update and private.castle_parts_same(old.data, new.data, array['grid', 'research']);
  v_same_army boolean := v_same_research
    and private.castle_parts_same(old.data, new.data, array['recruitment', 'scout']);
  v_same_goods boolean := v_update and private.castle_parts_same(old.data, new.data, array['goods']);
  v_old jsonb;
  v_elapsed numeric;
  v_research_credit numeric := 0;
  v_train_credit jsonb := '{}';
  v_goods_credit jsonb := '[]';
  v_avail numeric;
  v_need numeric := 0;
  v_tol numeric;
  v_stage integer := 5;
  v_train jsonb := '{}';
  v_goods jsonb := '[]';
  -- skupienie produkcji (#981): potrzeba każdego towaru z tego samego bilansu i kredyt mocy rodzajów wytwórców
  v_focus jsonb := new.data -> 'goods' -> 'focus';
  v_focus_credit jsonb := '{}';
  v_focus_out jsonb := '{}';
  v_goods_need bigint[] := '{}';
  r record;
begin
  v_problem := coalesce(case when not v_same_research then private.castle_research_problem(new.data) end,
    case when not v_same_army then private.castle_army_problem(new.data) end,
    case when not v_same_goods then private.castle_goods_problem(new.data) end);
  if v_problem is not null then
    raise exception '%', v_problem using errcode = 'PT422';
  end if;
  -- wagi skupienia: tablica najwyżej FOCUS_RECIPES_MAX = 64 liczb 0..FOCUS_MAX (4); serwer ich nie liczy, ale trafiają
  -- do zamku, który widzą inni gracze
  if v_focus is not null and (jsonb_typeof(v_focus) <> 'array' or jsonb_array_length(v_focus) > 64
      or exists (select 1 from jsonb_array_elements(v_focus) e where private.json_int(e, 0, 4) is null)) then
    raise exception 'bad_goods' using errcode = 'PT422';
  end if;
  -- serwer (service_role, migracje) pisze stan zaufany; limity przyrostu dotyczą gracza
  if v_role not in ('authenticated', 'anon') then
    return new;
  end if;
  if tg_op = 'INSERT' then
    -- nowa gra: bez badań, wojska i towarów; INSERT_GRACE = 6 godzin
    v_old := '{}'::jsonb;
    select extract(epoch from now() - coalesce(p.castle_reset_at, p.created_at)) * 1000 + 6 * 3600 * 1000 into v_elapsed
    from public.players p where p.id = new.player_id;
    v_elapsed := coalesce(v_elapsed, 6 * 3600 * 1000);
  else
    v_old := old.data;
    v_elapsed := extract(epoch from now() - old.updated_at) * 1000;
    v_research_credit := old.research_credit_ms;
    v_train_credit := old.train_credit_ms;
    v_goods_credit := old.goods_credit;
    v_focus_credit := case when jsonb_typeof(old.focus_credit) = 'object' then old.focus_credit else '{}'::jsonb end;
  end if;

  -- badania: jeden badacz, także kolejne poziomy doktryn; TOLERANCE = 5 minut łącznie (kredyt najwyżej -5 minut)
  v_avail := v_elapsed + v_research_credit;
  if not v_same_research then
    v_need := private.research_need_ms(coalesce(private.research_codes(v_old), '{}'), private.research_codes(new.data))
      + private.research_level_need_ms(v_old, new.data);
    if v_avail - v_need < -5 * 60 * 1000 then
      raise exception 'research_too_fast' using errcode = 'PT422';
    end if;
  end if;
  new.research_credit_ms := least(v_avail - v_need, private.research_head_ms(new.data))::bigint;

  -- wojsko: limit miejsc, gdy armia urosła, i czas szkolenia w każdym rodzaju budynku
  if not v_same_army then
    if private.army_total(new.data - 'scout') > private.army_limit(new.data)
        and private.army_total(new.data) > private.army_total(v_old) then
      raise exception 'army_over_limit' using errcode = 'PT422';
    end if;
    if private.castle_age(v_old) > 0 and private.era_i_units(new.data) > private.era_i_units(v_old) then
      raise exception 'unit_era_passed' using errcode = 'PT422';
    end if;
  end if;
  for r in select * from private.train_plan(v_old, new.data) loop
    if r.missing then
      raise exception 'unit_no_building' using errcode = 'PT422';
    end if;
    v_avail := v_elapsed + coalesce((v_train_credit ->> r.kind::text)::numeric, 0);
    if v_avail - r.need_ms < -5 * 60 * 1000 then
      raise exception 'train_too_fast' using errcode = 'PT422';
    end if;
    v_train := v_train || jsonb_build_object(r.kind::text, least(v_avail - r.need_ms, r.head_ms)::bigint);
  end loop;
  new.train_credit_ms := v_train;

  -- towary (#493): przyrost plus zużycie najwyżej z produkcji wytwórców; tolerancja 5 minut produkcji łącznie
  -- kod: pierwszy etap (przyrost, jednostki, pułapki, wejścia), który przekracza limit w którymkolwiek towarze
  for r in select * from private.goods_balance(v_old, new.data, v_goods_credit, v_elapsed) loop
    v_tol := -r.rate * 5 * 60 * 1000;
    if r.avail - r.need_all * 3600000 < v_tol then
      v_stage := least(v_stage, case when r.avail - r.need_inc * 3600000 < v_tol then 1
        when r.avail - r.need_units * 3600000 < v_tol then 2
        when r.avail - r.need_traps * 3600000 < v_tol then 3 else 4 end);
    end if;
    v_goods_need := v_goods_need || r.need_all;
    v_goods := v_goods || to_jsonb(least(r.avail - r.need_all * 3600000, r.cap)::bigint);
  end loop;
  if v_stage < 5 then
    raise exception '%', (array['goods_too_fast', 'unit_no_goods', 'trap_no_goods', 'goods_no_inputs'])[v_stage]
      using errcode = 'PT422';
  end if;
  new.goods_credit := v_goods;

  -- moc wytwórców ze skupieniem (#981, ADR 0147), po limicie tempa pojedynczego towaru
  for r in select * from private.focus_need(v_old, new.data, v_goods_need) loop
    v_avail := coalesce(case when jsonb_typeof(v_focus_credit -> r.kind::text) = 'number'
      then (v_focus_credit ->> r.kind::text)::numeric end, 0) + v_elapsed * r.buildings;
    -- TOLERANCE = 5 minut pracy każdego budynku łącznie (kredyt najwyżej -5 minut na budynek)
    if v_avail - r.need_ms < -5 * 60 * 1000 * r.buildings then
      raise exception 'focus_too_fast' using errcode = 'PT422';
    end if;
    v_focus_out := v_focus_out || jsonb_build_object(r.kind::text, floor(least(v_avail - r.need_ms, r.cap_ms))::bigint);
  end loop;
  new.focus_credit := v_focus_out;
  return new;
end;
$$;

drop trigger castles_check_army_focus on public.castles;
drop function private.check_castle_army_focus();

-- Bilans zapisu: jak w `*_unseen_spend.sql`, z tańszym pierwszym sprawdzeniem zapasów.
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
  v_merge bigint := 0;
  v_gold bigint := 0;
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
  v_problem := private.castle_stock_problem(new.data);
  if v_problem is not null then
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
        v_merge := private.merge_food_max(v_old, new.data);
      end if;
      if v_has_old and v_new_amounts[4] < v_old_amounts[4] then
        v_gold := private.refresh_gold_max(v_old, new.data)
          + private.quick_battle_gold_max(new.player_id, old.updated_at);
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
            + v_new_amounts[i] - (v_base - v_spend - v_use[i] * v_elapsed / 3600000.0)
            -- łączenie oddziałów, odświeżenie celów i szybka bitwa tylko tłumaczą spadek; przy przyroście nie są
            -- wymaganym wydatkiem
            + case i when 3 then v_merge when 4 then v_gold else 0 end;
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

revoke all on function private.castle_stock_problem(jsonb) from public, anon, authenticated;
revoke all on function private.castle_economy_problem(uuid, jsonb, integer) from public, anon, authenticated;
revoke all on function private.check_castle_army() from public, anon, authenticated;
revoke all on function private.check_castle_resources() from public, anon, authenticated;
