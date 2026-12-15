-- Wydatki gry, których bilans zapisu zamku nie znał (docs/LEKCJE.md, L5): łączenie oddziałów (Połącz, #1080),
-- odświeżenie celów (Nowe, #313) i szybka bitwa (#260).
--
-- Łączenie oddziałów:
-- Gra bierze 250 żywności za każdy wchłonięty oddział (RecruitmentConfig.MERGE_FOOD), a bilans o tym nie wiedział:
-- spadek żywności bez widocznego wydatku dawał `economy_hidden` (PT422) i telefon przywracał zamek z serwera.
--
-- `private.merge_food_max` liczy najwięcej żywności, jaką mogło kosztować łączenie od poprzedniego zapisu: o ile ubyło
-- oddziałów rodzaju, razem z założonymi w tym czasie (gra bez sieci wysyła wiele działań jednym zapisem). Nowych
-- oddziałów jest najwyżej tyle, ile nowych id (`next_squad`) i ile jednostek tego rodzaju mogło do nich trafić
-- (nowo opłacone i wracające ze zwiadu, Scouting._return_units), więc sam `next_squad` z telefonu ani przenumerowanie
-- oddziałów nic nie daje.
--
-- Oddział znika też bez łączenia (wyjście na zwiad, polegli, rozbiórka koszar), dlatego kwota tylko tłumaczy spadek
-- żywności (`economy_hidden`). Do przyrostu (`economy_too_fast`) się nie liczy: uczciwy zapis ze zwiadem dostałby
-- wydatek, którego nie było. Kto pominie opłatę, nic nie zyska: podział na oddziały nie zmienia liczby jednostek.
--
-- Odświeżenie celów i szybka bitwa mieściły się tylko w zapasie na niewidoczne wydatki (20 złota na godzinę), więc
-- kilka pod rząd dawało to samo co łączenie. Też tylko tłumaczą spadek:
-- - `private.refresh_gold_max`: cena odświeżeń, o które urósł licznik dnia w zapisie (`refresh`), najwyżej 20 na zapis
--   i tylko do jutrzejszego dnia według serwera (strefy czasowe do UTC+14); licznik cofnięty o dzień nic nie daje,
-- - `private.quick_battle_gold_max`: 5 złota za każdy atak i każdą falę, które trwały od poprzedniego zapisu. Znacznika
--   `quick` jeszcze nie ma, bo gra zapisuje zamek przed końcem bitwy. Bitwa bez końca liczy się 10 minut, jak w
--   `end_attack`. Górną granicę złota dalej obniża znacznik (`private.ruler_gold_left`).
-- Złoto, które tak ubyło, nie wraca, bo kontrola przyrostu jest bez zmian.

create function private.merge_food_max(p_old jsonb, p_new jsonb)
returns bigint
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_old_paid bigint[] := private.army_paid(p_old);
  v_new_paid bigint[] := private.army_paid(p_new);
  v_ids bigint := greatest(coalesce(private.json_int(p_new -> 'recruitment' -> 'next_squad', 1, 2147483647)
    - private.json_int(p_old -> 'recruitment' -> 'next_squad', 1, 2147483647), 0), 0);
  v_out bigint := 0;
  r record;
begin
  for r in
    select private.json_int(s.e -> 1, 0, private.unit_count() - 1) as unit,
      count(*) filter (where s.was) as was, count(*) filter (where not s.was) as now
    from (
      select x as e, true as was from jsonb_array_elements(case when jsonb_typeof(p_old -> 'recruitment' -> 'squads') = 'array'
        then p_old -> 'recruitment' -> 'squads' else '[]' end) x
      union all
      select x, false from jsonb_array_elements(case when jsonb_typeof(p_new -> 'recruitment' -> 'squads') = 'array'
        then p_new -> 'recruitment' -> 'squads' else '[]' end) x
    ) s
    group by 1
  loop
    if r.unit is not null then
      -- MERGE_FOOD = 250 za wchłonięty oddział
      v_out := v_out + 250 * greatest(r.was
        + least(v_ids, greatest(v_new_paid[r.unit + 1] - v_old_paid[r.unit + 1], 0)
          + (select coalesce(sum(private.json_int(u -> 1, 0, 10000)), 0)
            from jsonb_array_elements(case when jsonb_typeof(p_old -> 'scout' -> 'mission' -> 'units') = 'array'
              then p_old -> 'scout' -> 'mission' -> 'units' else '[]' end) u
            where private.json_int(u -> 0, 0, 1000) = r.unit)) - r.now, 0);
    end if;
  end loop;
  return v_out;
end;
$$;

comment on function private.merge_food_max(jsonb, jsonb) is
  'Najwięcej żywności, jaką mogło kosztować łączenie oddziałów między zapisami (#1080): 250 za każdy ubyły oddział rodzaju.';
revoke all on function private.merge_food_max(jsonb, jsonb) from public, anon, authenticated;

create function private.refresh_gold_max(p_old jsonb, p_new jsonb)
returns bigint
language plpgsql
stable
set search_path = ''
as $$
declare
  v_old_day bigint := private.json_int(p_old -> 'refresh' -> 'day', 0, 1000000);
  v_day bigint := private.json_int(p_new -> 'refresh' -> 'day', 0, 1000000);
  v_count bigint := private.json_int(p_new -> 'refresh' -> 'count', 0, 1000);
  v_from bigint := 0;
begin
  if v_day is null or v_count is null or v_day < coalesce(v_old_day, 0)
      or v_day > floor(extract(epoch from now()) / 86400) + 1 then
    return 0;
  end if;
  if v_day = v_old_day then
    v_from := coalesce(private.json_int(p_old -> 'refresh' -> 'count', 0, 1000), 0);
  end if;
  -- TargetRefresh.cost_for: BASE_COST = 5, STEP = 2, FLAT_COUNT = 2 (5, 5, 7, 9, 11...)
  return (select coalesce(sum(5 + 2 * greatest(n - 1, 0)), 0)
    from generate_series(v_from, least(v_count, v_from + 20) - 1) n)::bigint;
end;
$$;

comment on function private.refresh_gold_max(jsonb, jsonb) is
  'Złoto za odświeżenia celów (#313) między zapisami, z licznika dnia w zapisie zamku; najwyżej 20 odświeżeń na zapis.';
revoke all on function private.refresh_gold_max(jsonb, jsonb) from public, anon, authenticated;

create function private.quick_battle_gold_max(p_player uuid, p_since timestamptz)
returns bigint
language sql
stable
set search_path = ''
as $$
  -- QUICK_BATTLE_GOLD = 5
  select 5 * ((select count(*) from public.attacks a
      where a.attacker_id = p_player and a.started_at > p_since - interval '1 hour'
        and coalesce(a.finished_at, a.started_at + interval '10 minutes') >= p_since)
    + (select count(*) from public.pve_wave_runs w
      where w.player_id = p_player and w.started_at > p_since - interval '1 hour'
        and coalesce(w.finished_at, w.started_at + interval '10 minutes') >= p_since))
$$;

comment on function private.quick_battle_gold_max(uuid, timestamptz) is
  'Najwięcej złota, jakie mogły kosztować szybkie bitwy (#260) od p_since: 5 za każdy atak i każdą falę gracza w tym czasie.';
revoke all on function private.quick_battle_gold_max(uuid, timestamptz) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Bilans zapisu: jak w `*_pve_endless_rewards.sql`, z `v_merge` przy spadku żywności i `v_gold` przy spadku złota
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
