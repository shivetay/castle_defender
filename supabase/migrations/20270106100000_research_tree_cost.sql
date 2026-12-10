-- Koszt i czas badań z miejsca w drzewku (#954, ADR 0125).
--
-- Do tej pory zwykła technologia kosztowała stały koszt epoki (`private.research_cost(age, 0)`) i trwała stały czas
-- epoki. Teraz gra liczy koszt i czas z miejsca w drzewku i gałęzi (ResearchConfig.tech_cost, tech_time_ms), a serwer
-- dostaje gotową tabelę `kod → [drewno, kamień, żywność, złoto, czas w ms]` wygenerowaną z gry. Test gry
-- (`tests/test_research_tree_cost.gd`) pilnuje, że tabela w tej migracji zgadza się z ResearchConfig.
-- Mnożnik S14 (×3, COST_FACTOR) jest już w tabeli, więc znika osobny dopisek w `private.research_spend`
-- i `private.research_need_ms`.
--
-- Doktryny (`private.research_doctrines`) płacą dalej wspólny koszt epoki ×1,6 za krok (`private.research_cost`),
-- bo serwer nie wie, która doktryna opłaciła który krok. Ich koszt w tabeli jest nieużywany; czas jest używany.
--
-- Przejście: badanie, które w poprzednim zapisie trwało, mogło wystartować ze starym, krótszym czasem. Przez 3 dni
-- od wgrania tej migracji (`private.research_legacy_until`) serwer przyjmuje dla niego dotychczasowy czas epoki
-- (`private.research_legacy_ms`). Najdłuższe stare badanie trwało 6 h (S14), więc 3 dni wystarczą; później
-- wszystkie badania sprawdza według nowych czasów.

-- Tabela badań z gry (ResearchConfig.tech_cost i tech_time_ms dla każdego kodu z TechTree.TECHS).
create function private.research_tech()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [100, 50, 50, 0, 60000], "A2": [100, 50, 50, 0, 60000], "A3": [160, 50, 140, 0, 126000], "A4": [125, 40, 110, 0, 93000], "A7": [310, 100, 275, 0, 252000], "A21": [195, 65, 175, 0, 159000], "A38": [160, 50, 140, 0, 126000], "A39": [90, 30, 80, 0, 60000], "A40": [125, 40, 110, 0, 93000], "A41": [160, 50, 140, 0, 126000], "A42": [125, 40, 110, 0, 93000], "A43": [160, 50, 140, 0, 126000], "A44": [195, 65, 175, 0, 159000], "A45": [195, 65, 175, 0, 159000], "A35": [125, 40, 110, 0, 93000], "A5": [605, 200, 405, 135, 3060000], "A6": [565, 185, 375, 125, 2790000], "A22": [725, 240, 485, 160, 3870000], "A46": [685, 225, 455, 150, 3600000], "A47": [565, 185, 375, 125, 2790000], "A36": [605, 200, 405, 135, 3060000], "A64": [725, 240, 485, 160, 3870000], "A48": [3725, 1240, 2480, 825, 20160000], "A49": [3885, 1295, 2590, 860, 21240000], "A50": [3885, 1295, 2590, 860, 21240000], "A51": [4695, 1565, 3130, 1040, 26640000], "A8": [4050, 1350, 2700, 900, 22320000], "A23": [4210, 1400, 2805, 935, 23400000], "A11": [2915, 970, 1940, 645, 15480000], "A9": [2430, 810, 1620, 540, 12240000], "A12": [4615, 1535, 3075, 1025, 24264000], "A10": [2590, 860, 1725, 575, 13320000], "A30": [2430, 810, 1620, 540, 12240000], "A24": [13605, 4535, 9070, 3020, 37440000], "A52": [11660, 3885, 7775, 2590, 30960000], "A53": [14900, 4965, 9935, 3310, 41760000], "A54": [12960, 4320, 8640, 2880, 35280000], "A55": [14255, 4750, 9500, 3165, 39600000], "A13": [11015, 3670, 7340, 2445, 28800000], "A14": [13605, 4535, 9070, 3020, 36720000], "A25": [11015, 3670, 7340, 2445, 28800000], "A60": [90, 30, 80, 0, 60000], "A61": [565, 185, 375, 125, 2790000], "A62": [2430, 810, 1620, 540, 12240000], "A63": [3725, 1240, 2480, 825, 20160000], "O1": [90, 150, 60, 0, 90000], "O2": [60, 100, 40, 0, 60000], "O3": [80, 140, 55, 0, 93000], "O25": [100, 50, 50, 0, 60000], "O23": [60, 100, 40, 0, 60000], "O24": [375, 630, 185, 60, 2790000], "O28": [1620, 2700, 810, 270, 12240000], "O29": [2480, 4140, 1240, 410, 20160000], "O4": [405, 675, 200, 65, 3060000], "O5": [375, 630, 185, 60, 2790000], "O30": [375, 630, 185, 60, 2790000], "O6": [1725, 2880, 860, 285, 13320000], "O7": [2160, 3600, 1080, 360, 17280000], "O8": [2160, 3600, 1080, 360, 17280000], "O9": [2375, 3960, 1185, 395, 19440000], "O10": [2375, 3960, 1185, 395, 19440000], "O26": [2160, 3600, 1080, 360, 17280000], "O27": [2590, 4320, 1295, 430, 21240000], "O11": [7340, 12240, 3670, 1220, 28800000], "O12": [7775, 12960, 3885, 1295, 30960000], "O13": [9070, 15120, 4535, 1510, 36720000], "G1": [100, 50, 50, 0, 90000], "G2": [100, 50, 50, 0, 60000], "G18": [100, 50, 50, 0, 60000], "G19": [140, 70, 70, 0, 93000], "G20": [140, 70, 70, 0, 93000], "G21": [100, 50, 50, 0, 60000], "G24": [140, 70, 70, 0, 93000], "G4": [140, 70, 70, 0, 93000], "G28": [100, 50, 50, 0, 60000], "G5": [630, 315, 315, 0, 2790000], "G6": [1010, 505, 505, 0, 4590000], "G29": [675, 335, 335, 0, 3060000], "G22": [2520, 1260, 1260, 0, 11160000], "G23": [3420, 1710, 1710, 0, 16200000], "G10": [12240, 6120, 6120, 0, 28800000], "G12": [10800, 5400, 5400, 0, 24480000], "G25": [100, 50, 50, 0, 60000], "G26": [630, 315, 315, 0, 2790000], "G27": [2700, 1350, 1350, 0, 12240000], "U1": [40, 30, 130, 0, 60000], "U2": [40, 30, 130, 0, 60000], "U3": [250, 185, 630, 185, 2790000], "U13": [1150, 860, 2880, 860, 13320000], "U14": [40, 30, 130, 0, 60000], "U15": [250, 185, 630, 185, 2790000], "U16": [1080, 810, 2700, 810, 12240000], "S1": [50, 30, 120, 0, 60000], "S2": [50, 30, 120, 0, 60000], "S3": [315, 185, 375, 375, 2790000], "S5": [1350, 810, 1620, 1620, 12240000], "S14": [5130, 3075, 6155, 6155, 48600000], "S8": [5760, 3455, 6910, 6910, 26640000]}'::jsonb
$$;

-- Koszt technologii z tabeli (bez kroku doktryn); nieznany kod kosztuje 0.
create function private.research_tech_cost(p_code text)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  select array(select coalesce((private.research_tech() -> p_code ->> i)::bigint, 0) from generate_series(0, 3) i order by i)
$$;

-- Czas technologii z tabeli w ms; nieznany kod trwa 0.
create function private.research_tech_ms(p_code text)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce((private.research_tech() -> p_code ->> 4)::bigint, 0)
$$;

-- Dotychczasowy czas technologii (stały czas epoki, S14 ×3), tylko na czas przejścia.
create function private.research_legacy_ms(p_code text)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select (array[60000, 1800000, 7200000, 14400000])[(private.tech_tree() -> p_code ->> 0)::integer + 1]
    * case when p_code = 'S14' then 3 else 1 end
$$;

-- Koniec przejścia: 3 dni od wgrania migracji (data wpisana na stałe przy wgraniu).
do $do$
begin
  execute format($f$
    create function private.research_legacy_until()
    returns timestamptz
    language sql
    immutable
    set search_path = ''
    as $$ select %L::timestamptz $$$f$, now() + interval '3 days');
end;
$do$;

-- Ulga przejścia: badanie trwające w poprzednim zapisie, które w nowym się skończyło, potrzebuje najwyżej
-- dotychczasowego czasu epoki. Poza oknem przejścia 0.
create function private.research_legacy_discount_ms(p_old jsonb, p_new jsonb)
returns bigint
language sql
stable
set search_path = ''
as $$
  select case when now() >= private.research_legacy_until() or not private.tech_tree() ? c then 0
    else greatest(private.research_tech_ms(c) - private.research_legacy_ms(c), 0) end
  from (select p_old -> 'research' -> 'active' ->> 'code' as c) a
  where jsonb_typeof(p_old -> 'research' -> 'active' -> 'code') = 'string'
    and private.tech_level(p_new, c) > private.tech_level(p_old, c)
  union all select 0
  order by 1 desc
  limit 1
$$;

-- Czas nowych technologii: suma czasów z tabeli (S14 już ×3).
create or replace function private.research_need_ms(p_old text[], p_new text[])
returns numeric
language sql
immutable
set search_path = ''
as $$
  select coalesce(sum(private.research_tech_ms(c)), 0)
  from unnest(p_new) c
  where c <> all (p_old)
$$;

-- Czas kolejnych poziomów doktryn z tabeli, minus ulga przejścia dla badania trwającego w poprzednim zapisie.
-- Funkcję woła wyzwalacz badań razem z `private.research_need_ms`, więc ulga trafia do sumy czasu.
create or replace function private.research_level_need_ms(p_old jsonb, p_new jsonb)
returns numeric
language sql
stable
set search_path = ''
as $$
  select coalesce(sum(private.research_tech_ms(c)
      * greatest(private.tech_level(p_new, c) - greatest(private.tech_level(p_old, c), 1), 0)), 0)
    - private.research_legacy_discount_ms(p_old, p_new)
  from unnest(private.research_leveled()) c
$$;

-- Kredyt badania w toku: pełny czas trwającej technologii z tabeli.
create or replace function private.research_head_ms(p_castle jsonb)
returns bigint
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_done text[] := coalesce(private.research_codes(p_castle), '{}');
  v_code text;
begin
  if jsonb_typeof(p_castle -> 'research' -> 'active' -> 'code') is distinct from 'string' then
    return 0;
  end if;
  v_code := p_castle -> 'research' -> 'active' ->> 'code';
  if not private.tech_tree() ? v_code
      or (v_code = any (v_done) and v_code <> all (private.research_leveled()))
      or exists (select 1 from jsonb_array_elements_text(private.tech_tree() -> v_code -> 1) r where r <> all (v_done)) then
    return 0;
  end if;
  return private.research_tech_ms(v_code);
end;
$$;

-- Wydatek netto na badania (jak w `*_research_queue.sql`): doktryny bez zmian (kroki wspólnego kosztu epoki),
-- zwykłe technologie po koszcie z tabeli za każdy nowy opłacony poziom, minus zwrot za anulowane czekające,
-- plus cena nowych miejsc kolejki badań.
create or replace function private.research_spend(p_old jsonb, p_new jsonb)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  with q as (select coalesce(private.research_queue(p_old), '{}') as old_queue,
      coalesce(private.research_queue(p_new), '{}') as new_queue,
      p_new -> 'research' -> 'active' ->> 'code' as new_active),
  t as (
    select t.key as code, (t.value ->> 0)::integer as age,
      t.key = any (private.research_doctrines()) as doctrine,
      private.research_paid_level(p_old, t.key) as was,
      private.research_paid_level(p_new, t.key) as now,
      -- anulowane: było w kolejce, nie ma go w kolejce ani w toku, a opłacony poziom spadł
      (t.key = any (q.old_queue) and t.key <> all (q.new_queue) and t.key is distinct from q.new_active
        and private.research_paid_level(p_new, t.key) < private.research_paid_level(p_old, t.key)) as cancelled
    from jsonb_each(private.tech_tree()) t cross join q
  ), a as (
    select age,
      coalesce(sum(was) filter (where doctrine), 0)::bigint as m,
      count(*) filter (where doctrine and cancelled)::bigint as d,
      coalesce(sum(greatest(now - was, 0)) filter (where doctrine), 0)::bigint as k
    from t
    group by 1
  ), c as (
    select private.research_cost(a.age, s) as c, 1 as sign
    from a cross join lateral generate_series(a.m - a.d, a.m - a.d + a.k - 1) s
    union all
    select private.research_cost(a.age, s) as c, -1 as sign
    from a cross join lateral generate_series(a.m - a.d, a.m - 1) s
    union all
    select private.research_tech_cost(t.code) as c, 1 as sign
    from t cross join lateral generate_series(1, greatest(t.now - t.was, 0)) s
    where not t.doctrine
    union all
    select private.research_tech_cost(t.code) as c, -1 as sign
    from t
    where not t.doctrine and t.cancelled
  )
  select array(select (coalesce((select sum(c.sign * c.c[i]) from c), 0)
      -- nowe miejsca kolejki badań (#527): cena miejsc ponad poprzedni zapis, bez zwrotu przy spadku
      + case when i = 4 then greatest(private.queue_slots_gold(private.research_extra_slots(p_new))
          - private.queue_slots_gold(private.research_extra_slots(p_old)), 0) else 0 end)::bigint
    from generate_series(1, 4) i order by i)
$$;

revoke all on function private.research_tech() from public, anon, authenticated;
revoke all on function private.research_tech_cost(text) from public, anon, authenticated;
revoke all on function private.research_tech_ms(text) from public, anon, authenticated;
revoke all on function private.research_legacy_ms(text) from public, anon, authenticated;
revoke all on function private.research_legacy_until() from public, anon, authenticated;
revoke all on function private.research_legacy_discount_ms(jsonb, jsonb) from public, anon, authenticated;
revoke all on function private.research_need_ms(text[], text[]) from public, anon, authenticated;
revoke all on function private.research_level_need_ms(jsonb, jsonb) from public, anon, authenticated;
revoke all on function private.research_head_ms(jsonb) from public, anon, authenticated;
revoke all on function private.research_spend(jsonb, jsonb) from public, anon, authenticated;
