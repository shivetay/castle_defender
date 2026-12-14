-- Towar z dwóch przepisów (cięciwy: ścięgna albo len, strzały: grot kościany albo żelazny) nie zjada już tolerancji
-- wejść pierwszego przepisu (ADR 0156, zmienia punkt „Cięciwa” z ADR 0035).
--
-- Błąd: `private.goods_balance` przypisywał cykle najpierw pierwszemu przepisowi, razem z 5-minutową tolerancją jego
-- wejść, a kredyt (`castles.goods_credit`) zapisywał ten ubytek. Gracz robiący cięciwy także z lnu miał kredyt ścięgien
-- pod zerem, więc jedno ścięgno z Chaty łowczego chwilę po zapisie dawało `goods_too_fast` i cały zapis odpadał.
--
-- Poprawka: po policzeniu potrzeb wszystkich towarów cykle, które sięgnęły w tolerancję, przechodzą na drugi przepis,
-- jeśli zamek ma dla niego budynek na wymaganym poziomie, a jego wejścia mają zapas albo sięgnęłyby w tolerancję
-- płycej niż wejścia pierwszego. Łączna liczba cykli i limit (produkcja plus tolerancja) bez zmian, więc ten sam zapis
-- przy tym samym kredycie jest przyjmowany albo odrzucany jak dotąd.
-- Zmiana tylko na serwerze, bez nowych tabel, kolumn i danych gracza. Test pgTAP:
-- `supabase/tests/database/goods_recipe_share_test.sql`.

create or replace function private.goods_balance(p_old jsonb, p_new jsonb, p_credit jsonb, p_elapsed numeric)
returns table (good integer, rate bigint, cap bigint, avail numeric, need_inc bigint, need_units bigint,
  need_traps bigint, need_all bigint)
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_n constant integer := 42;
  v_inc bigint[] := array_fill(0::bigint, array[v_n]);
  v_rate bigint[] := array_fill(0::bigint, array[v_n]);
  v_cap bigint[] := array_fill(0::bigint, array[v_n]);
  v_avail numeric[] := array_fill(0::numeric, array[v_n]);
  v_units bigint[] := array_fill(0::bigint, array[v_n]);
  v_traps bigint[] := array_fill(0::bigint, array[v_n]);
  v_need bigint[];
  v_old_army bigint[] := private.army_paid(p_old);
  v_new_army bigint[] := private.army_paid(p_new);
  v_old_age integer := private.castle_age(p_old);
  v_new_age integer := private.castle_age(p_new);
  v_old_traps bigint[] := private.trap_counts(p_old);
  v_new_traps bigint[] := private.trap_counts(p_new);
  v_recipes jsonb := private.goods_recipes_for(p_old, p_new);
  v_inputs jsonb := private.goods_recipe_inputs();
  v_out record;
  v_rec record;
  v_left bigint;
  v_cycles bigint;
  v_free bigint;
  -- cykle przypisane każdemu przepisowi (indeks = pozycja przepisu) i próbny bilans po przeniesieniu cyklu
  v_cyc bigint[];
  v_try bigint[];
  v_pair record;
  v_made record;
  -- najgłębszy dług wejść pierwszego przepisu jako czas produkcji w ms (tolerancja to 5 minut)
  v_debt numeric;
  i record;
  r record;
  d bigint;
begin
  v_cyc := array_fill(0::bigint, array[jsonb_array_length(v_inputs)]);
  for r in select * from private.goods_plan(p_old, p_new) loop
    v_inc[r.good + 1] := r.inc;
    v_rate[r.good + 1] := r.rate;
    v_cap[r.good + 1] := r.cap;
    v_avail[r.good + 1] := coalesce(case when jsonb_typeof(p_credit -> r.good) = 'number'
      then (p_credit ->> r.good)::numeric end, 0) + r.rate * p_elapsed;
  end loop;

  -- rekrutacja: jednostki ponad poprzedni zapis, w koszcie epoki zamku (w zapisie ze zmianą epoki część wspólna)
  for u in 0 .. private.unit_count() - 1 loop
    d := v_new_army[u + 1] - v_old_army[u + 1];
    if d > 0 then
      for i in select a.key::integer as g, least((a.value #>> '{}')::bigint, (b.value #>> '{}')::bigint) as q
          from jsonb_each(private.unit_goods_cost_at(u, v_old_age)) a
          join jsonb_each(private.unit_goods_cost_at(u, v_new_age)) b on b.key = a.key loop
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
      v_cyc[v_rec.ord::integer] := v_cycles;
      v_left := v_left - v_cycles * v_rec.q;
    end loop;
  end loop;

  -- towar z dwóch przepisów (cięciwy, strzały): wcześniejszy przepis bierze wyżej także tolerancję swoich wejść, więc
  -- oddaje po cyklu późniejszemu, gdy ten ma zapas albo płytszy dług (ADR 0156). Dopiero tutaj, gdy znane są potrzeby
  -- wszystkich towarów, żeby przeniesienie nie zabrało wejść nikomu innemu. Dla tego samego kredytu przyjmowane są te
  -- same zapisy.
  for v_pair in
    select a.ord::integer as src, b.ord::integer as dst, a.v as src_in, b.v as dst_in
    from jsonb_array_elements(v_inputs) with ordinality as a(v, ord)
    join jsonb_array_elements(v_inputs) with ordinality as b(v, ord) on b.ord > a.ord
    where a.v <> '{}'::jsonb and b.v <> '{}'::jsonb
      and v_recipes -> (a.ord::integer - 1) -> 3 = v_recipes -> (b.ord::integer - 1) -> 3
      -- drugi przepis tylko wtedy, gdy zamek może go używać (np. grot żelazny od Strzałmistrza 11)
      and exists (
        select 1 from (select * from private.castle_levels(p_old)
          union all select * from private.castle_levels(p_new)) x
        where x.kind = (v_recipes -> (b.ord::integer - 1) ->> 0)::bigint
          and x.level >= (v_recipes -> (b.ord::integer - 1) ->> 1)::bigint)
    order by a.ord, b.ord
  loop
    while v_cyc[v_pair.src] > 0 loop
      v_try := v_need;
      for i in select e.key::integer as g, (e.value #>> '{}')::bigint as q from jsonb_each(v_pair.src_in) e loop
        v_try[i.g + 1] := v_try[i.g + 1] - i.q;
      end loop;
      for i in select e.key::integer as g, (e.value #>> '{}')::bigint as q from jsonb_each(v_pair.dst_in) e loop
        v_try[i.g + 1] := v_try[i.g + 1] + i.q;
      end loop;
      -- wejście samo robione z towarów (żelazo z węgla): dodatkowe cykle jego wytwórcy
      for v_made in
        select e.v as ins, o.key::integer as g, (o.value #>> '{}')::bigint as q
        from jsonb_array_elements(v_inputs) with ordinality as e(v, ord)
        cross join lateral jsonb_each(v_recipes -> (e.ord::integer - 1) -> 3) as o
        where e.v <> '{}'::jsonb and v_pair.dst_in ? o.key
      loop
        d := (greatest(v_try[v_made.g + 1], 0) + v_made.q - 1) / v_made.q
          - (greatest(v_need[v_made.g + 1], 0) + v_made.q - 1) / v_made.q;
        if d > 0 then
          for i in select e.key::integer as g, (e.value #>> '{}')::bigint as q from jsonb_each(v_made.ins) e loop
            v_try[i.g + 1] := v_try[i.g + 1] + d * i.q;
          end loop;
        end if;
      end loop;
      -- przenosimy tylko, gdy wcześniejszy przepis sięgnął w tolerancję, a żaden towar, któremu potrzeba rośnie, nie
      -- wyjdzie poza swoją tolerancję ani nie będzie miał długu równie głębokiego
      select max((v_need[g] * 3600000 - v_avail[g]) / v_rate[g]) into v_debt
      from generate_series(1, v_n) g
      where v_try[g] < v_need[g] and v_rate[g] > 0 and v_need[g] * 3600000 > v_avail[g];
      exit when v_debt is null or exists (select 1 from generate_series(1, v_n) g
        where v_try[g] > v_need[g] and v_try[g] * 3600000 > v_avail[g]
          and case when v_rate[g] = 0 then true
            else (v_try[g] * 3600000 - v_avail[g]) / v_rate[g] >= least(v_debt, 5 * 60 * 1000 + 1) end);
      v_need := v_try;
      v_cyc[v_pair.src] := v_cyc[v_pair.src] - 1;
      v_cyc[v_pair.dst] := v_cyc[v_pair.dst] + 1;
    end loop;
  end loop;

  return query
  select g - 1, v_rate[g], v_cap[g], v_avail[g], greatest(v_inc[g], 0), greatest(v_inc[g] + v_units[g], 0),
    greatest(v_inc[g] + v_units[g] + v_traps[g], 0), greatest(v_need[g], 0)
  from generate_series(1, v_n) g
  order by g;
end;
$$;

revoke all on function private.goods_balance(jsonb, jsonb, jsonb, numeric) from public, anon, authenticated;
