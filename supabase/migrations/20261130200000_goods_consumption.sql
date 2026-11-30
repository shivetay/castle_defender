-- #493 (ADR 0034): serwer liczy zużycie towarów, czyli wejścia wytwórców i towary za rekrutację i pułapki.
--
-- Dotąd zapis zamku z tokenem gracza sprawdzał w zbrojowni tylko górną granicę przyrostu każdego towaru osobno
-- (`goods_too_fast`, `private.goods_plan`, migracje #281 i `*_armorer.sql`). Podrobiony klient mógł więc szkolić
-- jednostki bez towarów albo mieć broń bez zużycia żelaza. Teraz serwer liczy dla każdego towaru dolną granicę
-- tego, co musiało go przybyć (`private.goods_balance`):
--
--   potrzeba = przyrost zapasu + rekrutacja + pułapki + wejścia zużyte przez dalszych wytwórców
--
-- i sprawdza `potrzeba ≤ tempo × czas + kredyt` z tolerancją jak dotąd (−5 minut produkcji danego towaru łącznie,
-- kredyt `castles.goods_credit` z tym samym limitem). Bez nowych kolumn i bez jednorazowej poprawki zamków:
-- bilans liczy różnicę między zapisami, więc dotychczasowe zapasy zostają.
--
-- - Rekrutacja: jednostki wyszkolone, na zwiadzie i w szkoleniu ponad poprzedni zapis (`private.army_paid`, jak
--   wydatki surowców w `*_economy_growth.sql`), razy UnitTypes.goods_cost:
--   UNIT_GOODS_COST = [{"13": 1}, {"11": 2}, {"15": 1, "17": 20}, {"6": 1, "8": 1}, {"20": 2}, {"0": 2}, {"18": 1, "21": 1}, {"10": 1}, {"6": 1, "7": 1, "8": 1}, {"16": 1, "17": 20}, {"12": 1, "18": 1, "21": 1}, {"9": 2}, {}, {}, {"18": 1, "21": 1}, {"19": 1, "21": 1}]
-- - Pułapki: ponad poprzedni zapis każdego rodzaju (`private.trap_counts`), razy TrapConfig.GOODS_COST:
--   TRAP_GOODS_COST = [{}, {}, {}, {"17": 5, "20": 1}, {"20": 1}]
-- - Wejścia wytwórców: towary zużywane przez przepisy (GoodsConfig.RECIPES, kolumna wejść towarów, w kolejności
--   przepisów jak `private.goods_recipes`):
--   GOODS_RECIPE_INPUTS = [{}, {}, {"0": 2}, {"3": 2}, {"5": 2}, {}, {}, {}, {}, {"14": 1}, {"1": 1, "14": 1}, {"2": 1, "4": 2}, {"1": 2}, {"1": 1}, {"1": 1, "5": 2}, {"0": 2}, {"1": 2}, {"1": 1}, {}, {}, {}, {"22": 1}, {"23": 1}, {"23": 1}, {"1": 1, "23": 2}, {"1": 1, "23": 3}]
--   Przepis z wejściami towarów ma jedno wyjście; jego cykli było co najmniej `ceil(potrzeba wyjścia / ilość)`.
--   Serwer liczy od końca łańcucha (odwrotnie do GoodsConfig.PRODUCERS), więc potrzeba wyjścia zawiera już
--   zużycie przez dalszych wytwórców. Towar z kilku przepisów (cięciwa ze ścięgien albo z lnu) dostaje cykle
--   zachłannie: najpierw pierwszy przepis do wolnego zapasu jego wejść, reszta na ostatni.
--
-- Rachunek nie przekracza faktycznego zużycia: przepełniona zbrojownia ucina tylko wyjście, a wydatki, których
-- zapis nie pokazuje (jednostka wyszkolona i polegla między zapisami), tylko zmniejszają potrzebę. Uczciwy zapis
-- przechodzi więc w tej samej tolerancji co dotąd.
--
-- Kody (HTTP 422, SQLSTATE PT422): zapis dostaje kod pierwszego etapu, który przekracza limit w którymkolwiek
-- towarze (np. 8 mieczy zaraz po zapisie to goods_too_fast, choć brakuje też żelaza):
-- - goods_too_fast: sam przyrost zapasu ponad produkcję (jak dotąd);
-- - unit_no_goods: przyrost i towary za nowe jednostki;
-- - trap_no_goods: do tego towary za nowe pułapki;
-- - goods_no_inputs: do tego wejścia zużyte przez dalszych wytwórców (np. broń bez żelaza).
--
-- Migracja zmienia tylko serwer: starszy klient działa dalej (zapis z 22, 24 albo 26 towarami jak w `*_armorer.sql`).
-- Nowa jednostka albo pułapka na towarach dopisuje swój koszt tutaj (nowa wersja `private.unit_goods_cost`
-- albo `private.trap_goods_cost`); test gry `tests/test_goods_consumption.gd` pilnuje liczb po znacznikach,
-- a pgTAP `supabase/tests/database/goods_consumption_test.sql` zachowania. Nowych danych o graczu nie ma.

-- Towary za jedną jednostkę `p_unit` (UnitTypes.goods_cost) jako {towar: ilość}; spoza tablicy {}.
create function private.unit_goods_cost(p_unit integer)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select coalesce('[{"13": 1}, {"11": 2}, {"15": 1, "17": 20}, {"6": 1, "8": 1}, {"20": 2}, {"0": 2}, {"18": 1, "21": 1}, {"10": 1}, {"6": 1, "7": 1, "8": 1}, {"16": 1, "17": 20}, {"12": 1, "18": 1, "21": 1}, {"9": 2}, {}, {}, {"18": 1, "21": 1}, {"19": 1, "21": 1}]'::jsonb
    -> p_unit, '{}'::jsonb)
$$;

-- Towary za jedną pułapkę rodzaju `p_kind` (TrapConfig.GOODS_COST) jako {towar: ilość}; spoza tablicy {}.
create function private.trap_goods_cost(p_kind integer)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select coalesce('[{}, {}, {}, {"17": 5, "20": 1}, {"20": 1}]'::jsonb -> p_kind, '{}'::jsonb)
$$;

-- Wejścia towarów każdego przepisu (GoodsConfig.RECIPES[i][4]) w kolejności `private.goods_recipes`.
create function private.goods_recipe_inputs()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '[{}, {}, {"0": 2}, {"3": 2}, {"5": 2}, {}, {}, {}, {}, {"14": 1}, {"1": 1, "14": 1}, {"2": 1, "4": 2}, {"1": 2}, {"1": 1}, {"1": 1, "5": 2}, {"0": 2}, {"1": 2}, {"1": 1}, {}, {}, {}, {"22": 1}, {"23": 1}, {"23": 1}, {"1": 1, "23": 2}, {"1": 1, "23": 3}]'::jsonb
$$;

-- Bilans każdego z 28 towarów między zapisami `p_old` i `p_new` przy kredycie `p_credit` (castles.goods_credit)
-- i czasie `p_elapsed` ms: tempo, limit kredytu i dostępna produkcja (towar × ms) jak w `private.goods_plan`
-- oraz potrzeba (sztuki) narastająco: sam przyrost, z rekrutacją, z pułapkami i z wejściami wytwórców.
create function private.goods_balance(p_old jsonb, p_new jsonb, p_credit jsonb, p_elapsed numeric)
returns table (good integer, rate bigint, cap bigint, avail numeric, need_inc bigint, need_units bigint,
  need_traps bigint, need_all bigint)
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_n constant integer := 28;
  v_inc bigint[] := array_fill(0::bigint, array[v_n]);
  v_rate bigint[] := array_fill(0::bigint, array[v_n]);
  v_cap bigint[] := array_fill(0::bigint, array[v_n]);
  v_avail numeric[] := array_fill(0::numeric, array[v_n]);
  v_units bigint[] := array_fill(0::bigint, array[v_n]);
  v_traps bigint[] := array_fill(0::bigint, array[v_n]);
  v_need bigint[];
  v_old_army bigint[] := private.army_paid(p_old);
  v_new_army bigint[] := private.army_paid(p_new);
  v_old_traps bigint[] := private.trap_counts(p_old);
  v_new_traps bigint[] := private.trap_counts(p_new);
  v_recipes jsonb := private.goods_recipes();
  v_inputs jsonb := private.goods_recipe_inputs();
  v_out record;
  v_rec record;
  v_left bigint;
  v_cycles bigint;
  v_free bigint;
  i record;
  r record;
  d bigint;
begin
  for r in select * from private.goods_plan(p_old, p_new) loop
    v_inc[r.good + 1] := r.inc;
    v_rate[r.good + 1] := r.rate;
    v_cap[r.good + 1] := r.cap;
    v_avail[r.good + 1] := coalesce(case when jsonb_typeof(p_credit -> r.good) = 'number'
      then (p_credit ->> r.good)::numeric end, 0) + r.rate * p_elapsed;
  end loop;

  -- rekrutacja: jednostki ponad poprzedni zapis
  for u in 0 .. private.unit_count() - 1 loop
    d := v_new_army[u + 1] - v_old_army[u + 1];
    if d > 0 then
      for i in select e.key::integer as g, (e.value #>> '{}')::bigint as q from jsonb_each(private.unit_goods_cost(u)) e loop
        v_units[i.g + 1] := v_units[i.g + 1] + d * i.q;
      end loop;
    end if;
  end loop;
  -- pułapki: ponad poprzedni zapis każdego rodzaju
  for k in 0 .. 4 loop
    d := v_new_traps[k + 1] - v_old_traps[k + 1];
    if d > 0 then
      for i in select e.key::integer as g, (e.value #>> '{}')::bigint as q from jsonb_each(private.trap_goods_cost(k)) e loop
        v_traps[i.g + 1] := v_traps[i.g + 1] + d * i.q;
      end loop;
    end if;
  end loop;

  v_need := array(select v_inc[g] + v_units[g] + v_traps[g] from generate_series(1, v_n) g order by g);

  -- wejścia wytwórców: wyjścia przepisów z wejściami towarów, od końca łańcucha (najpóźniejszy przepis wyjścia)
  for v_out in
    select o.key::integer as g, max(e.ord) as last_ord
    from jsonb_array_elements(v_inputs) with ordinality as e(v, ord)
    cross join lateral jsonb_object_keys(v_recipes -> (e.ord::integer - 1) -> 3) as o(key)
    where e.v <> '{}'::jsonb
    group by o.key
    order by 2 desc
  loop
    v_left := greatest(v_need[v_out.g + 1], 0);
    -- przepisy tego wyjścia od pierwszego: każdy poza ostatnim bierze cykle do wolnego zapasu swoich wejść
    for v_rec in
      select e.ord, e.v as ins, ((v_recipes -> (e.ord::integer - 1) -> 3) ->> v_out.g::text)::bigint as q
      from jsonb_array_elements(v_inputs) with ordinality as e(v, ord)
      where e.v <> '{}'::jsonb and (v_recipes -> (e.ord::integer - 1) -> 3) ? v_out.g::text
      order by e.ord
    loop
      exit when v_left <= 0;
      v_cycles := (v_left + v_rec.q - 1) / v_rec.q;
      if v_rec.ord < v_out.last_ord then
        for i in select e.key::integer as g, (e.value #>> '{}')::bigint as q from jsonb_each(v_rec.ins) e loop
          -- wolny zapas wejścia: dostępna produkcja z tolerancją 5 minut minus jego dotychczasowa potrzeba
          v_free := greatest(floor((v_avail[i.g + 1] + v_rate[i.g + 1] * 5 * 60 * 1000) / 3600000)::bigint
            - v_need[i.g + 1], 0);
          v_cycles := least(v_cycles, v_free / i.q);
        end loop;
      end if;
      for i in select e.key::integer as g, (e.value #>> '{}')::bigint as q from jsonb_each(v_rec.ins) e loop
        v_need[i.g + 1] := v_need[i.g + 1] + v_cycles * i.q;
      end loop;
      v_left := v_left - v_cycles * v_rec.q;
    end loop;
  end loop;

  return query
  select g - 1, v_rate[g], v_cap[g], v_avail[g], greatest(v_inc[g], 0), greatest(v_inc[g] + v_units[g], 0),
    greatest(v_inc[g] + v_units[g] + v_traps[g], 0), greatest(v_need[g], 0)
  from generate_series(1, v_n) g
  order by g;
end;
$$;

-- Jak w `*_doctrine_levels.sql`, z bilansem zużycia towarów (#493) zamiast samego przyrostu.
create or replace function private.check_castle_army()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_problem text := coalesce(private.castle_research_problem(new.data), private.castle_army_problem(new.data),
    private.castle_goods_problem(new.data));
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  v_old jsonb;
  v_elapsed numeric;
  v_research_credit numeric := 0;
  v_train_credit jsonb := '{}';
  v_goods_credit jsonb := '[]';
  v_avail numeric;
  v_need numeric;
  v_tol numeric;
  v_stage integer := 5;
  v_train jsonb := '{}';
  v_goods jsonb := '[]';
  r record;
begin
  if v_problem is not null then
    raise exception '%', v_problem using errcode = 'PT422';
  end if;
  -- serwer (service_role, migracje) pisze stan zaufany; limity przyrostu dotyczą gracza
  if v_role not in ('authenticated', 'anon') then
    return new;
  end if;
  if tg_op = 'INSERT' then
    -- nowa gra: bez badań, wojska i towarów; INSERT_GRACE = 6 godzin
    v_old := '{}'::jsonb;
    select extract(epoch from now() - p.created_at) * 1000 + 6 * 3600 * 1000 into v_elapsed
    from public.players p where p.id = new.player_id;
    v_elapsed := coalesce(v_elapsed, 6 * 3600 * 1000);
  else
    v_old := old.data;
    v_elapsed := extract(epoch from now() - old.updated_at) * 1000;
    v_research_credit := old.research_credit_ms;
    v_train_credit := old.train_credit_ms;
    v_goods_credit := old.goods_credit;
  end if;

  -- badania: jeden badacz, także kolejne poziomy doktryn; TOLERANCE = 5 minut łącznie (kredyt najwyżej -5 minut)
  v_avail := v_elapsed + v_research_credit;
  v_need := private.research_need_ms(coalesce(private.research_codes(v_old), '{}'), private.research_codes(new.data))
    + private.research_level_need_ms(v_old, new.data);
  if v_avail - v_need < -5 * 60 * 1000 then
    raise exception 'research_too_fast' using errcode = 'PT422';
  end if;
  new.research_credit_ms := least(v_avail - v_need, private.research_head_ms(new.data))::bigint;

  -- wojsko: limit miejsc, gdy armia urosła, i czas szkolenia w każdym rodzaju budynku
  if private.army_total(new.data - 'scout') > private.army_limit(new.data)
      and private.army_total(new.data) > private.army_total(v_old) then
    raise exception 'army_over_limit' using errcode = 'PT422';
  end if;
  if private.castle_age(v_old) > 0 and private.era_i_units(new.data) > private.era_i_units(v_old) then
    raise exception 'unit_era_passed' using errcode = 'PT422';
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
    v_goods := v_goods || to_jsonb(least(r.avail - r.need_all * 3600000, r.cap)::bigint);
  end loop;
  if v_stage < 5 then
    raise exception '%', (array['goods_too_fast', 'unit_no_goods', 'trap_no_goods', 'goods_no_inputs'])[v_stage]
      using errcode = 'PT422';
  end if;
  new.goods_credit := v_goods;
  return new;
end;
$$;

revoke all on function private.unit_goods_cost(integer) from public, anon, authenticated;
revoke all on function private.trap_goods_cost(integer) from public, anon, authenticated;
revoke all on function private.goods_recipe_inputs() from public, anon, authenticated;
revoke all on function private.goods_balance(jsonb, jsonb, jsonb, numeric) from public, anon, authenticated;
revoke all on function private.check_castle_army() from public, anon, authenticated;
