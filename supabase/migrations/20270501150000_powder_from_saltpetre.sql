-- Proch z saletry (#643, ADR 0183), krok 2: 1 węgiel drzewny i 2 saletry na proch zamiast 2 węgla drzewnego i kamienia.
-- Tempo Prochowni się nie zmienia. Liczby TYMCZASOWE.
--
-- Wejście przepisu robią tylko wcześniejsze przepisy, więc saletra staje na pozycji 34, proch na 44, a granat na 45. Reszta
-- przepisów zostaje na swoich pozycjach. Ułamki cykli i wagi skupienia przenosi gra przy wczytaniu (GoodsConfig.RECIPE_ORDER).
--
-- Tabele zgodne z grą:
--   GOODS_RECIPES = [[6, 1, 6, {"0": 2, "2": 1, "3": 1, "4": 2}], [15, 1, 6, {"5": 3}], [7, 1, 4, {"1": 1}], [10, 1, 4, {"14": 1}], [10, 1, 4, {"14": 1}], [9, 1, 3, {"10": 1}], [9, 1, 3, {"11": 2}], [9, 1, 2, {"13": 1}], [9, 1, 2, {"12": 1}], [11, 1, 2, {"15": 1}], [11, 3, 1, {"16": 1}], [12, 1, 3, {"17": 10}], [8, 1, 2, {"6": 1}], [8, 1, 2, {"8": 1}], [8, 1, 1, {"7": 1}], [8, 1, 1, {"9": 1}], [13, 1, 2, {"18": 1}], [13, 1, 2, {"19": 1}], [14, 1, 3, {"20": 1}], [17, 1, 1, {"21": 1}], [34, 1, 2, {"22": 1}], [35, 1, 1, {"23": 1}], [36, 1, 1, {"24": 1}], [36, 1, 1, {"25": 1}], [37, 1, 1, {"26": 1}], [37, 1, 1, {"27": 1}], [38, 1, 1, {"28": 1}], [12, 11, 3, {"17": 10}], [12, 11, 3, {"29": 10}], [43, 1, 1, {"30": 1}], [36, 16, 1, {"31": 1}], [36, 16, 1, {"32": 1}], [37, 16, 1, {"33": 1}], [12, 16, 3, {"34": 10}], [62, 1, 2, {"46": 1}], [36, 16, 1, {"36": 1}], [49, 1, 2, {"37": 1}], [37, 21, 1, {"38": 1}], [36, 21, 1, {"39": 1}], [43, 21, 1, {"40": 1}], [43, 21, 1, {"41": 1}], [57, 1, 1, {"42": 1}], [57, 1, 1, {"43": 1}], [43, 26, 1, {"44": 1}], [44, 1, 1, {"35": 1}], [44, 26, 1, {"45": 1}]]
--   GOODS_INPUTS = [[9, 1, 3, {"0": 3, "1": 1}], [9, 1, 3, {"0": 2, "1": 1}], [9, 1, 2, {"0": 2, "1": 2}], [9, 1, 2, {"0": 5, "1": 1}], [11, 1, 2, {"0": 3}], [11, 3, 1, {"0": 4}], [12, 1, 3, {"0": 1}], [8, 1, 2, {"0": 1}], [8, 1, 2, {"0": 2}], [13, 1, 2, {"0": 1}], [14, 1, 3, {"0": 4}], [17, 1, 1, {"2": 10}], [34, 1, 2, {"0": 3}], [35, 1, 1, {"1": 2}], [36, 1, 1, {"0": 1}], [36, 1, 1, {"0": 3}], [38, 1, 1, {"0": 2}], [12, 11, 3, {"0": 1}], [12, 11, 3, {"0": 1}], [43, 1, 1, {"0": 1}], [36, 16, 1, {"0": 1}], [36, 16, 1, {"0": 4}], [12, 16, 3, {"0": 1}], [62, 1, 2, {"0": 1, "2": 2}], [36, 16, 1, {"0": 1}], [36, 21, 1, {"0": 4}], [43, 21, 1, {"0": 1}], [43, 21, 1, {"0": 1}], [57, 1, 1, {"2": 2}], [43, 26, 1, {"0": 1}]]
--   GOODS_RECIPE_INPUTS = [{}, {}, {"0": 2}, {"3": 2}, {"5": 2}, {}, {}, {}, {}, {"14": 1}, {"1": 1, "14": 1}, {"2": 1, "4": 2}, {"1": 2}, {"1": 1}, {"1": 1, "5": 2}, {"0": 2}, {"1": 2}, {"1": 1}, {}, {}, {}, {"22": 1}, {"23": 1}, {"23": 1}, {"1": 1, "23": 2}, {"1": 1, "23": 3}, {"14": 1, "23": 1}, {"4": 2, "23": 1}, {"4": 1, "23": 1}, {"23": 2}, {"23": 1}, {"23": 1}, {"1": 1, "23": 2}, {"23": 1}, {}, {"23": 2}, {"5": 3}, {"1": 1, "23": 3}, {"23": 2}, {"23": 3}, {"23": 4}, {}, {"5": 2}, {"23": 4}, {"22": 1, "46": 2}, {"23": 1, "35": 1}]
--
-- Przejście: starsza gra robi proch po staremu, a po aktualizacji gracz wysyła jeszcze proch zrobiony przed nią. Dopóki
-- `client_versions.min_code` jest niższe niż NEW_POWDER_CODE = 2700, i 2 dni dłużej, serwer przyjmuje oba przepisy: bilans
-- przypisuje cykle najpierw nowemu, a resztę dawnemu (jak cięciwy ze ścięgien i lnu, ADR 0156). Wersja 0.26.0
-- robi jeszcze proch po staremu, więc próg 2700 nie odcina jej za wcześnie. Ulga kończy się sama, bez kolejnej migracji.
-- Migrację wgrywa się PO `*_saltpetre_works.sql` i PRZED wydaniem klienta z tą zmianą.
--
-- Antycheat: w czasie ulgi wolno wybrać tańszy z dwóch przepisów, ale tempo prochu (`goods_too_fast`) i wejścia
-- (`goods_no_inputs`) dalej obowiązują. Po uldze proch bez saletry jest odrzucany. Nowych danych o graczu nie ma.
--
-- `goods_balance` i `consumption_max` to wersje z `*_saltpetre_works.sql` z dopisanym dawnym przepisem; czytają próg wersji,
-- więc są `stable`. Liczby pilnują testy zgodności tabel i `supabase/tests/database/powder_from_saltpetre_test.sql`.

-- Przepisy wytwórców: [budynek, od poziomu, cykle na godzinę, wyjścia], z saletrą przed prochem.
create or replace function private.goods_recipes()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '[[6, 1, 6, {"0": 2, "2": 1, "3": 1, "4": 2}], [15, 1, 6, {"5": 3}], [7, 1, 4, {"1": 1}], [10, 1, 4, {"14": 1}], [10, 1, 4, {"14": 1}], [9, 1, 3, {"10": 1}], [9, 1, 3, {"11": 2}], [9, 1, 2, {"13": 1}], [9, 1, 2, {"12": 1}], [11, 1, 2, {"15": 1}], [11, 3, 1, {"16": 1}], [12, 1, 3, {"17": 10}], [8, 1, 2, {"6": 1}], [8, 1, 2, {"8": 1}], [8, 1, 1, {"7": 1}], [8, 1, 1, {"9": 1}], [13, 1, 2, {"18": 1}], [13, 1, 2, {"19": 1}], [14, 1, 3, {"20": 1}], [17, 1, 1, {"21": 1}], [34, 1, 2, {"22": 1}], [35, 1, 1, {"23": 1}], [36, 1, 1, {"24": 1}], [36, 1, 1, {"25": 1}], [37, 1, 1, {"26": 1}], [37, 1, 1, {"27": 1}], [38, 1, 1, {"28": 1}], [12, 11, 3, {"17": 10}], [12, 11, 3, {"29": 10}], [43, 1, 1, {"30": 1}], [36, 16, 1, {"31": 1}], [36, 16, 1, {"32": 1}], [37, 16, 1, {"33": 1}], [12, 16, 3, {"34": 10}], [62, 1, 2, {"46": 1}], [36, 16, 1, {"36": 1}], [49, 1, 2, {"37": 1}], [37, 21, 1, {"38": 1}], [36, 21, 1, {"39": 1}], [43, 21, 1, {"40": 1}], [43, 21, 1, {"41": 1}], [57, 1, 1, {"42": 1}], [57, 1, 1, {"43": 1}], [43, 26, 1, {"44": 1}], [44, 1, 1, {"35": 1}], [44, 26, 1, {"45": 1}]]'::jsonb
$$;
revoke all on function private.goods_recipes() from public, anon, authenticated;

-- Wejścia towarów przepisów: proch z węgla drzewnego (22) i saletry (46).
create or replace function private.goods_recipe_inputs()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '[{}, {}, {"0": 2}, {"3": 2}, {"5": 2}, {}, {}, {}, {}, {"14": 1}, {"1": 1, "14": 1}, {"2": 1, "4": 2}, {"1": 2}, {"1": 1}, {"1": 1, "5": 2}, {"0": 2}, {"1": 2}, {"1": 1}, {}, {}, {}, {"22": 1}, {"23": 1}, {"23": 1}, {"1": 1, "23": 2}, {"1": 1, "23": 3}, {"14": 1, "23": 1}, {"4": 2, "23": 1}, {"4": 1, "23": 1}, {"23": 2}, {"23": 1}, {"23": 1}, {"1": 1, "23": 2}, {"23": 1}, {}, {"23": 2}, {"5": 3}, {"1": 1, "23": 3}, {"23": 2}, {"23": 3}, {"23": 4}, {}, {"5": 2}, {"23": 4}, {"22": 1, "46": 2}, {"23": 1, "35": 1}]'::jsonb
$$;
revoke all on function private.goods_recipe_inputs() from public, anon, authenticated;

-- Koniec ulgi: 2 dni od chwili, gdy `min_code` pierwszy raz odcina starą grę. Kolejne podniesienia jej nie wznawiają.
create function private.start_powder_recipe_grace()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into private.settings (key, value) values ('old_powder_recipe_until', (now() + interval '2 days')::text)
  on conflict (key) do update set value = excluded.value;
  return null;
end;
$$;
revoke all on function private.start_powder_recipe_grace() from public, anon, authenticated;

create trigger client_versions_powder_recipe_grace
  after update of min_code on public.client_versions
  for each row when (old.min_code < 2700 and new.min_code >= 2700)
  execute function private.start_powder_recipe_grace();

-- Czy serwer przyjmuje jeszcze dawny przepis prochu: dopóki `min_code` wpuszcza starą grę i 2 dni dłużej.
create function private.old_powder_recipe_ok()
returns boolean
language sql
stable
set search_path = ''
as $$
  select private.client_min_code() < 2700
    or now() < coalesce((select s.value::timestamptz from private.settings s where s.key = 'old_powder_recipe_until'),
      '-infinity'::timestamptz)
$$;
revoke all on function private.old_powder_recipe_ok() from public, anon, authenticated;

-- Górna granica zużycia surowców: proch nie bierze kamienia (dawny przepis tylko w czasie ulgi).
create or replace function private.consumption_max(p_old jsonb, p_new jsonb)
returns bigint[]
language sql
stable
set search_path = ''
as $$
  with b as (select * from private.buildings_max(p_old, p_new)),
  rec as (
    select (e ->> 0)::bigint as kind, (e ->> 1)::integer as min_level, (e ->> 2)::bigint as cph, e -> 3 as ins
    from jsonb_array_elements('[[9, 1, 3, {"0": 3, "1": 1}], [9, 1, 3, {"0": 2, "1": 1}], [9, 1, 2, {"0": 2, "1": 2}], [9, 1, 2, {"0": 5, "1": 1}], [11, 1, 2, {"0": 3}], [11, 3, 1, {"0": 4}], [12, 1, 3, {"0": 1}], [8, 1, 2, {"0": 1}], [8, 1, 2, {"0": 2}], [13, 1, 2, {"0": 1}], [14, 1, 3, {"0": 4}], [17, 1, 1, {"2": 10}], [34, 1, 2, {"0": 3}], [35, 1, 1, {"1": 2}], [36, 1, 1, {"0": 1}], [36, 1, 1, {"0": 3}], [38, 1, 1, {"0": 2}], [12, 11, 3, {"0": 1}], [12, 11, 3, {"0": 1}], [43, 1, 1, {"0": 1}], [36, 16, 1, {"0": 1}], [36, 16, 1, {"0": 4}], [12, 16, 3, {"0": 1}], [62, 1, 2, {"0": 1, "2": 2}], [36, 16, 1, {"0": 1}], [36, 21, 1, {"0": 4}], [43, 21, 1, {"0": 1}], [43, 21, 1, {"0": 1}], [57, 1, 1, {"2": 2}], [43, 26, 1, {"0": 1}]]'::jsonb) e
    -- dawny przepis prochu: 1 kamień na cykl
    union all
    select 44, 1, 1, '{"1": 1}'::jsonb where private.old_powder_recipe_ok()
  )
  select array(
    select coalesce((select sum(m.top) from (
          select max(rec.cph * (array[100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250, 1350, 1450, 1550, 1650, 1750, 1850, 1950, 2050, 2150, 2250, 2350, 2450, 2550, 2650, 2750])[b.level] / 100
            * private.focus_lines(rec.kind, b.level) * (rec.ins ->> r::text)::bigint) as top
          from rec join b on b.kind = rec.kind and b.level >= rec.min_level
          where rec.ins ? r::text
          group by b.id) m), 0)
      + case when r = 2 then greatest(private.upkeep_all(p_old), private.upkeep_all(p_new)) else 0 end
    from generate_series(0, 3) r order by r)::bigint[]
$$;
revoke all on function private.consumption_max(jsonb, jsonb) from public, anon, authenticated;

-- Bilans towarów: proch z nowego przepisu, a w czasie ulgi także z dawnego.
create or replace function private.goods_balance(p_old jsonb, p_new jsonb, p_credit jsonb, p_elapsed numeric)
returns table (good integer, rate bigint, cap bigint, avail numeric, need_inc bigint, need_units bigint,
  need_traps bigint, need_all bigint)
language plpgsql
stable
set search_path = ''
as $$
declare
  v_n constant integer := 47;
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
  -- dawny przepis prochu (2 węgla drzewnego) tuż za nowym (pozycja 44) i przed granatem, jako drugi przepis tego samego
  -- wyjścia. Tempo liczy `goods_plan` z jednego przepisu, więc dwa warianty nie dają więcej prochu.
  if private.old_powder_recipe_ok() then
    v_recipes := jsonb_insert(v_recipes, '{44}', '[44, 1, 1, {"35": 1}]', true);
    v_inputs := jsonb_insert(v_inputs, '{44}', '{"22": 2}', true);
  end if;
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
