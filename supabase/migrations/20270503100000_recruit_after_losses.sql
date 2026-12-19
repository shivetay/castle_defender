-- Szkolenie zaraz po bitwie ze stratami w bilansie zapisu zamku (#1228, docs/LEKCJE.md, L26).
--
-- Telefon wysyła zamek z poległymi, bo odejmuje ich dopiero `castles_army_losses` (#427, ADR 0019), a ten wyzwalacz
-- działa przed `castles_resources`. Koszt szkolenia liczony ze wzrostu armii wychodził więc za mały o poległych tego
-- samego rodzaju: uczciwy zapis dostawał `economy_hidden`, a zmieniony klient mógł odtworzyć poległych bez zapłaty.
-- Teraz wydatki liczą się z armii wysłanej przez telefon. `economy_hidden` zapisuje też szczegóły do logu serwera.

-- Zamek z poległymi odjętymi w tym zapisie (`army_applied`: [[atak, oddział, odjęci], ...]) z powrotem w oddziałach.
create function private.castle_with_fallen(p_castle jsonb, p_applied jsonb)
returns jsonb
language plpgsql
immutable
set search_path = ''
as $$
begin
  if coalesce(p_applied, '[]'::jsonb) = '[]'::jsonb
      or jsonb_typeof(p_castle -> 'recruitment' -> 'squads') is distinct from 'array'
      or jsonb_array_length(p_castle -> 'recruitment' -> 'squads') = 0 then
    return p_castle;
  end if;
  return jsonb_set(p_castle, '{recruitment,squads}', (
    select jsonb_agg(case when t.n > 0 then jsonb_set(s.e, '{2}', to_jsonb((s.e ->> 2)::bigint + t.n)) else s.e end
      order by s.ord)
    from jsonb_array_elements(p_castle -> 'recruitment' -> 'squads') with ordinality as s(e, ord)
    left join (
      select a ->> 1 as squad, sum((a ->> 2)::bigint) as n from jsonb_array_elements(p_applied) a group by 1
    ) t on t.squad = s.e ->> 0));
end;
$$;
comment on function private.castle_with_fallen(jsonb, jsonb) is
  'Zamek z armią wysłaną przez telefon, przed odjęciem poległych z army_applied (#1228).';
revoke all on function private.castle_with_fallen(jsonb, jsonb) from public, anon, authenticated;

-- Bilans zapisu: jak w `20270227100000_research_without_gold.sql`, z wydatkami liczonymi z armii sprzed odjęcia
-- poległych i z logiem przy `economy_hidden`.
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
  v_old_price bigint[] := array[0, 0, 0];
  v_old_food bigint := 0;
  v_refund bigint[] := array[0, 0, 0, 0];
  v_paid_gold bigint := 0;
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
  -- zamek z armią wysłaną przez telefon, przed odjęciem poległych (castles_army_losses działa wcześniej)
  v_sent jsonb;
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
      v_sent := private.castle_with_fallen(new.data, new.army_applied);
      if not (v_has_old and private.castle_parts_same(v_old, v_sent,
          array['research', 'recruitment', 'defense', 'scout', 'generals'])) then
        v_other := private.other_spend(v_old, v_sent);
        v_merge := private.merge_food_max(v_old, v_sent);
        if v_has_old and cardinality(private.research_queue(v_old)) > 0 then
          v_refund := private.research_refund(v_old, new.data);
        end if;
        -- ADR 0175: gra 0.24.0 i starsza płaci za badania po starych cenach (mniej żywności, więcej złota)
        if private.research_old_price_ok() then
          v_old_price := private.research_old_price_diff(v_old, new.data);
        end if;
      end if;
      if v_has_old and v_new_amounts[4] < v_old_amounts[4] then
        v_gold := private.refresh_gold_max(v_old, new.data)
          + private.quick_battle_gold_max(new.player_id, old.updated_at);
      end if;
      v_cap := private.castle_capacity(new.data);
      if tg_op = 'UPDATE' then
        v_paid_gold := 50 * greatest(new.ruler_perk_paid - old.ruler_perk_paid, 0)
          -- zmiana doktryny (#107) przyjęta w tym zapisie przez castles_check_doctrine
          + 100 * greatest(new.doctrine_paid - old.doctrine_paid, 0);
      end if;
      -- zamiana perka władcy (#39) przyjęta w tym zapisie przez castles_check_ruler_swap: SWAP_GOLD = 500
      if new.ruler_perk_swap = 2 and (tg_op = 'INSERT' or old.ruler_perk_swap < 2) then
        v_paid_gold := v_paid_gold + 500;
      end if;
      -- stara cena badań (ADR 0175): mniej żywności najwyżej o złoto, które ubyło ponad znane wydatki; różnica
      -- sum (zaokrąglenia i złoto technologii przejścia) dochodzi tylko do zapłaconej starej ceny
      if v_old_price[2] > 0 then
        v_spend := v_old_amounts[4] - v_new_amounts[4] + v_build_refund[4] - v_build_spend[4] - v_other[4] - v_paid_gold
          - v_old_price[3];
        v_old_food := case when v_spend >= v_old_price[2] then v_old_price[1]
          else least(greatest(v_spend, 0), v_old_price[1]) end;
      end if;
      for i in 1 .. 4 loop
        v_spend := v_build_spend[i] + v_other[i] + case when i = 4 then v_paid_gold else 0 end;
        -- przyrost: TOLERANCE = 5 minut produkcji plus ROUND_SLACK = 2 łącznie
        v_tol := v_prod[i] * 5 * 60 * 1000 / 3600000.0 + 2;
        v_slack := v_credit[i] + v_prod[i] * (v_elapsed + v_boost[i]) / 3600000.0 + v_build_refund[i]
          - (v_new_amounts[i] - v_old_amounts[i]) - v_spend
          + case i when 3 then v_old_food when 4 then -v_old_price[3] else 0 end;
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
            + case i when 3 then v_merge when 4 then v_gold + v_old_price[2] else 0 end
            -- zwrot za anulowane badanie ponad pojemność przepada w grze, więc nie jest ukrytym spadkiem
            + case when i < 4 then greatest(least(v_refund[i], v_base + v_refund[i] - v_cap), 0) else 0 end;
          if v_slack < -v_hide_tol then
            -- szczegóły tylko do logu serwera, jak przy economy_too_fast; dropped = spadek z telefonu
            raise log 'economy_hidden res=% slack=% tol=% elapsed_ms=% use_per_h=% hide=% dropped=% spend=% merge=% '
                'extra_gold=%',
              i - 1, round(v_slack, 2), round(v_hide_tol, 2), round(v_elapsed), v_use[i], v_hide[i],
              v_old_amounts[i] - v_new_amounts[i], v_spend, case when i = 3 then v_merge else 0 end,
              case when i = 4 then v_gold + v_old_price[2] else 0 end;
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
