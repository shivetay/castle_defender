-- Badania bez złota poza technologiami wymaganymi do przejścia epoki (ADR 0175).
--
-- Zwykła technologia nie kosztuje złota: jego udział przechodzi na żywność, jak dotąd tylko w epoce I. Znika też
-- dopłata łańcucha złota (ADR 0148). Złoto zostaje w technologiach przejścia (Ages.TRANSITION_TECHS): 5 zł w epoce II
-- (G6, G31), 10 w III (A12, G32), 15 w IV (O14, G33). Czasy, drewno i kamień bez zmian.
--
-- Przejście: gra 0.24.0 i starsza dalej płaci stare ceny. Bez ulgi jej uczciwy zapis dostałby `economy_too_fast`
-- (żywność) albo `economy_hidden` (złoto) i telefon cofnąłby zamek. Dopóki `client_versions.min_code` wpuszcza taką grę
-- (OLD_PRICE_CODE = 2400), bilans przyjmuje też starą cenę nowej technologii, ale mniejszą ilość żywności tylko za złoto,
-- które w tym zapisie naprawdę ubyło ponad znane wydatki. Bez tego warunku zmodyfikowana gra brałaby badanie za starą
-- żywność i nowe złoto, a anulowaniem po nowej cenie dopisywałaby sobie różnicę. Ulga kończy się 2 dni po
-- podniesieniu `min_code` ponad 2400, bez kolejnej migracji: gracz po wymuszonej aktualizacji wysyła zamek z badaniami
-- opłaconymi jeszcze po starych cenach. G6 była tańsza o 5 zł: w czasie ulgi wolno jej nie zapłacić, ale zwrotu złota
-- za jej anulowanie serwer wtedy nie uznaje.

-- Tabela badań z gry (ResearchConfig.tech_cost i tech_time_ms dla każdego kodu z TechTree.TECHS).
create or replace function private.research_tech()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [100, 50, 50, 0, 60000], "A2": [100, 50, 50, 0, 60000], "A3": [160, 50, 140, 0, 126000], "A4": [125, 40, 110, 0, 93000], "A7": [310, 100, 275, 0, 252000], "A21": [195, 65, 175, 0, 159000], "A38": [160, 50, 140, 0, 126000], "A39": [90, 30, 80, 0, 60000], "A40": [125, 40, 110, 0, 93000], "A41": [160, 50, 140, 0, 126000], "A42": [125, 40, 110, 0, 93000], "A43": [160, 50, 140, 0, 126000], "A44": [195, 65, 175, 0, 159000], "A45": [195, 65, 175, 0, 159000], "A35": [125, 40, 110, 0, 93000], "A5": [605, 200, 540, 0, 3060000], "A6": [565, 185, 500, 0, 2790000], "A22": [725, 240, 645, 0, 3870000], "A46": [685, 225, 610, 0, 3600000], "A47": [565, 185, 500, 0, 2790000], "A36": [605, 200, 540, 0, 3060000], "A64": [725, 240, 645, 0, 3870000], "A48": [3725, 1240, 3310, 0, 20160000], "A49": [3885, 1295, 3455, 0, 21240000], "A50": [3885, 1295, 3455, 0, 21240000], "A51": [4695, 1565, 4175, 0, 26640000], "A8": [4050, 1350, 3600, 0, 22320000], "A23": [4210, 1400, 3740, 0, 23400000], "A11": [2915, 970, 2590, 0, 15480000], "A9": [2430, 810, 2160, 0, 12240000], "A12": [4615, 1535, 4100, 10, 24264000], "A10": [2590, 860, 2300, 0, 13320000], "A30": [2430, 810, 2160, 0, 12240000], "A24": [13605, 4535, 12095, 0, 37440000], "A52": [11660, 3885, 10365, 0, 30960000], "A53": [14900, 4965, 13245, 0, 41760000], "A54": [12960, 4320, 11520, 0, 35280000], "A55": [14255, 4750, 12670, 0, 39600000], "A13": [11015, 3670, 9790, 0, 28800000], "A14": [13605, 4535, 12095, 0, 36720000], "A25": [11015, 3670, 9790, 0, 28800000], "A56": [59615, 19870, 52990, 0, 52200000], "A57": [59615, 19870, 52990, 0, 52200000], "A15": [46655, 15550, 41470, 0, 38700000], "A58": [57020, 19005, 50685, 0, 48600000], "A60": [90, 30, 80, 0, 60000], "A61": [565, 185, 500, 0, 2790000], "A62": [2430, 810, 2160, 0, 12240000], "A63": [3725, 1240, 3310, 0, 20160000], "O1": [90, 150, 60, 0, 90000], "O2": [60, 100, 40, 0, 60000], "O3": [80, 140, 55, 0, 93000], "O25": [100, 50, 50, 0, 60000], "O23": [60, 100, 40, 0, 60000], "O24": [375, 630, 250, 0, 2790000], "O28": [1620, 2700, 1080, 0, 12240000], "O29": [2480, 4140, 1655, 0, 20160000], "O4": [405, 675, 270, 0, 3060000], "O5": [375, 630, 250, 0, 2790000], "O30": [375, 630, 250, 0, 2790000], "O6": [1725, 2880, 1150, 0, 13320000], "O7": [2160, 3600, 1440, 0, 17280000], "O8": [2160, 3600, 1440, 0, 17280000], "O9": [2375, 3960, 1580, 0, 19440000], "O10": [2375, 3960, 1580, 0, 19440000], "O26": [2160, 3600, 1440, 0, 17280000], "O27": [2590, 4320, 1725, 0, 21240000], "O11": [7340, 12240, 4895, 0, 28800000], "O12": [7775, 12960, 5180, 0, 30960000], "O13": [9070, 15120, 6045, 0, 36720000], "O14": [16200, 27000, 10800, 15, 66960000], "O15": [34560, 57600, 23040, 0, 44100000], "O17": [34560, 57600, 23040, 0, 44100000], "G1": [100, 50, 50, 0, 90000], "G2": [100, 50, 50, 0, 60000], "G18": [100, 50, 50, 0, 60000], "G19": [140, 70, 70, 0, 93000], "G20": [140, 70, 70, 0, 93000], "G21": [100, 50, 50, 0, 60000], "G24": [140, 70, 70, 0, 93000], "G4": [140, 70, 70, 0, 93000], "G28": [100, 50, 50, 0, 60000], "G30": [270, 135, 135, 0, 189000], "G5": [630, 315, 315, 0, 2790000], "G6": [1010, 505, 505, 5, 4590000], "G29": [675, 335, 335, 0, 3060000], "G31": [1350, 675, 675, 5, 6480000], "G22": [2520, 1260, 1260, 0, 11160000], "G23": [3420, 1710, 1710, 0, 16200000], "G32": [7020, 3510, 3510, 10, 35064000], "G10": [12240, 6120, 6120, 0, 28800000], "G12": [10800, 5400, 5400, 0, 24480000], "G33": [27000, 13500, 13500, 15, 67968000], "G13": [63360, 31680, 31680, 0, 49500000], "G15": [74880, 37440, 37440, 0, 59400000], "G25": [100, 50, 50, 0, 60000], "G26": [630, 315, 315, 0, 2790000], "G27": [2700, 1350, 1350, 0, 12240000], "U1": [40, 30, 130, 0, 60000], "U2": [40, 30, 130, 0, 60000], "U3": [250, 185, 815, 0, 2790000], "U13": [1150, 860, 3740, 0, 13320000], "U14": [40, 30, 130, 0, 60000], "U15": [250, 185, 815, 0, 2790000], "U16": [1080, 810, 3510, 0, 12240000], "S1": [50, 30, 120, 0, 60000], "S2": [50, 30, 120, 0, 60000], "S3": [315, 185, 755, 0, 2790000], "S5": [1350, 810, 3240, 0, 12240000], "S14": [5130, 3075, 12310, 0, 48600000], "S8": [5760, 3455, 13820, 0, 26640000]}'::jsonb
$$;

-- Stara cena minus nowa: kod → [żywność, złoto], tylko technologie ze zmienioną ceną.
create function private.research_old_price()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A5": [-135, 135], "A6": [-125, 125], "A22": [-160, 160], "A46": [-155, 150], "A47": [-125, 125], "A36": [-135, 135], "A64": [-160, 160], "A48": [-830, 825], "A49": [-865, 860], "A50": [-865, 860], "A51": [-1045, 1040], "A8": [-900, 900], "A23": [-935, 935], "A11": [-650, 645], "A9": [-540, 540], "A12": [-1025, 1015], "A10": [-575, 575], "A30": [-540, 540], "A24": [-3025, 3020], "A52": [-2590, 2590], "A53": [-3310, 3310], "A54": [-2880, 2880], "A55": [-3170, 3165], "A13": [-2450, 2445], "A14": [-3025, 3020], "A25": [-2450, 2445], "A56": [-13250, 13245], "A57": [-13250, 13245], "A15": [-10370, 10365], "A58": [-12670, 12670], "A61": [-125, 125], "A62": [-540, 540], "A63": [-830, 825], "O24": [-65, 60], "O28": [-270, 270], "O29": [-415, 410], "O4": [-70, 65], "O5": [-65, 60], "O30": [-65, 60], "O6": [-290, 285], "O7": [-360, 360], "O8": [-360, 360], "O9": [-395, 395], "O10": [-395, 395], "O26": [-360, 360], "O27": [-430, 430], "O11": [-1225, 1220], "O12": [-1295, 1295], "O13": [-1510, 1510], "O14": [-2700, 2685], "O15": [-5760, 5760], "O17": [-5760, 5760], "G30": [0, 20], "G6": [0, -5], "G31": [0, 45], "G32": [0, 90], "G33": [0, 185], "G15": [0, 400], "U3": [-185, 185], "U13": [-860, 860], "U15": [-185, 185], "U16": [-810, 810], "S3": [-380, 375], "S5": [-1620, 1620], "S14": [-6155, 6155], "S8": [-6910, 6910]}'::jsonb
$$;

-- Koniec ulgi: 2 dni od chwili, gdy `min_code` pierwszy raz odcina starą grę. Kolejne podniesienia jej nie wznawiają.
create function private.start_research_price_grace()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into private.settings (key, value) values ('research_old_price_until', (now() + interval '2 days')::text)
  on conflict (key) do update set value = excluded.value;
  return null;
end;
$$;

create trigger client_versions_research_price_grace
  after update of min_code on public.client_versions
  for each row when (old.min_code <= 2400 and new.min_code > 2400)
  execute function private.start_research_price_grace();

-- Czy serwer przyjmuje jeszcze stare ceny: dopóki `min_code` wpuszcza starą grę i 2 dni dłużej.
create function private.research_old_price_ok()
returns boolean
language sql
stable
set search_path = ''
as $$
  select private.client_min_code() <= 2400
    or now() < coalesce((select s.value::timestamptz from private.settings s where s.key = 'research_old_price_until'),
      '-infinity'::timestamptz)
$$;

-- Różnica starej i nowej ceny badań między zapisami: [o ile mniej żywności, o ile więcej złota, korekta złota].
-- Dwie pierwsze liczą nowo opłacone technologie. Korekta dotyczy technologii, które były tańsze w złocie (G6): minus
-- za nowo opłaconą, plus za anulowaną.
create function private.research_old_price_diff(p_old jsonb, p_new jsonb)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  select array[
    coalesce(sum(-d.food) filter (where d.now > d.was), 0),
    coalesce(sum(greatest(d.gold, 0)) filter (where d.now > d.was), 0),
    coalesce(sum(least(d.gold, 0) * sign(d.now - d.was)), 0)]::bigint[]
  from (select (p.value ->> 0)::bigint as food, (p.value ->> 1)::bigint as gold,
      private.research_paid_level(p_old, p.key) as was, private.research_paid_level(p_new, p.key) as now
    from jsonb_each(private.research_old_price()) p) d
$$;

-- Zwrot za badania anulowane między zapisami (jak `Research.cancel`): wydatek na przejście od starego zapisu do tego
-- samego zapisu bez anulowanych w kolejce, ze zmienionym znakiem.
create function private.research_refund(p_old jsonb, p_new jsonb)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  with kept as (
    select coalesce(jsonb_agg(q.code order by q.o), '[]'::jsonb) as queue
    from unnest(private.research_queue(p_old)) with ordinality q(code, o)
    where private.research_paid_level(p_new, q.code) >= private.research_paid_level(p_old, q.code)
  )
  select array(select greatest(-s.n, 0)
    from unnest(private.research_spend(p_old, jsonb_set(p_old, '{research,queue}', kept.queue))) with ordinality s(n, i)
    order by s.i)::bigint[]
  from kept
$$;

-- Bilans zapisu: jak w `*_cheaper_castle_save.sql`, ze starą ceną badań w czasie przejścia i ze zwrotem za anulowane
-- badanie uciętym do pojemności, jak w grze (`Economy.add`).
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

revoke all on function private.research_tech() from public, anon, authenticated;
revoke all on function private.research_old_price() from public, anon, authenticated;
revoke all on function private.start_research_price_grace() from public, anon, authenticated;
revoke all on function private.research_refund(jsonb, jsonb) from public, anon, authenticated;
revoke all on function private.research_old_price_ok() from public, anon, authenticated;
revoke all on function private.research_old_price_diff(jsonb, jsonb) from public, anon, authenticated;
revoke all on function private.check_castle_resources() from public, anon, authenticated;
