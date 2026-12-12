-- Skupienie produkcji (#981, ADR 0147): gracz rozdziela moc wytwórcy z kilkoma przepisami wagami 0–4 (GoodsConfig.FOCUS_MAX)
-- w statystykach. Budynek ma moc tylu pełnych temp, ile ma czynnych przepisów; równe wagi dają dawne tempo, a cała waga
-- na jednym przepisie daje mu tyle razy więcej, ile przepisów ma budynek (GoodsConfig.focused_cycles_per_hour).
--
-- Serwer nie czyta wag z zapisu (gracz zmienia je dowolnie między zapisami). Zamiast tego:
-- - górna granica przyrostu każdego towaru (`private.goods_plan`) to tempo przy pełnym skupieniu: tempo przepisu w budynku
--   razy liczba czynnych przepisów tego budynku (FOCUS_LINES). Wytwórca z jednym przepisem bez zmian;
-- - górna granica zużycia surowców (`private.consumption_max`) to w każdym budynku najdroższy przepis przy pełnym skupieniu
--   (tempo × FOCUS_LINES × wejście), bo skupienie na przepisie z większym wejściem (np. pika z 4 drewna) zjada więcej niż
--   dawne pełne tempo; maksimum, a nie suma, żeby nie poluzować ponad potrzebę limitu chowania surowców (`economy_hidden`);
-- - nowy limit mocy na rodzaj wytwórcy (`private.focus_need`, wyzwalacz `castles_check_army_focus`): suma czasu pracy,
--   jakiej wymagają towary z bilansu (`private.goods_balance`, potrzeba łącznie z rekrutacją, pułapkami i wejściami),
--   nie przekracza czasu od poprzedniego zapisu razy liczba budynków tego rodzaju. Cykl przepisu kosztuje 3600000 /
--   (najwyższe tempo pełnego skupienia tego przepisu w budynkach zamku) ms pracy, więc uczciwy podział zawsze się mieści,
--   a podrobiony klient nie zrobi naraz pełnego skupienia każdego przepisu. Tolerancja jak przy towarach: 5 minut pracy
--   każdego budynku łącznie, a kredyt (`castles.focus_credit`) najwyżej jeden cykl każdego przepisu (ułamki cykli).
--   Kod odmowy: focus_too_fast (HTTP 422, SQLSTATE PT422). Zamki sprzed migracji dostają na start pełny kredyt, bo telefon
--   niesie ułamki cykli z czasu przed migracją;
-- - wagi z zapisu (`goods.focus`) muszą być tablicą najwyżej FOCUS_RECIPES_MAX = 64 liczb 0–4, inaczej `bad_goods`.
--
-- Znane poluzowanie: budynki tego samego rodzaju na różnych poziomach liczą się jak najlepszy z nich (koszt cyklu z
-- najwyższego tempa). Przy budynkach na jednym poziomie limit jest dokładny.
--
-- Nowe dane: kolumna `castles.focus_credit` (stan zamku, nie dane osobowe), pisze ją tylko wyzwalacz; klient ma uprawnienia
-- zapisu wyłącznie do `save_version` i `data` (migracja init). Wagi w zapisie (`goods.focus`) to dane gry w `data`.
-- Migracja zmienia tylko serwer: starszy klient bez wag produkuje dawnym tempem i przechodzi. Migrację wgrywa się PRZED
-- wydaniem klienta z #981: bez niej skupiony klient dostanie goods_too_fast. Test pgTAP:
-- `supabase/tests/database/production_focus_test.sql`, test gry: `tests/test_production_focus.gd`.

alter table public.castles add column focus_credit jsonb not null default '{}'::jsonb;

comment on column public.castles.focus_credit is
  'Kredyt mocy wytwórców ze skupieniem produkcji (#981) dla każdego rodzaju budynku, w ms pracy budynku: najwyżej jeden cykl każdego przepisu, ujemny do -5 minut na budynek. Zmienia tylko wyzwalacz.';

-- Liczba czynnych przepisów rodzaju `p_kind` w budynku na poziomie `p_level` (FOCUS_LINES, moc budynku w pełnych tempach).
create function private.focus_lines(p_kind bigint, p_level bigint)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select count(*)
  from jsonb_array_elements(private.goods_recipes()) e
  where (e ->> 0)::bigint = p_kind and p_level >= (e ->> 1)::bigint
$$;
revoke all on function private.focus_lines(bigint, bigint) from public, anon, authenticated;

-- Górna granica przyrostu towarów: wyjście przepisów z mnożnikiem Odlewni przy pełnym skupieniu budynku.
create or replace function private.goods_plan(p_old jsonb, p_new jsonb)
returns table (good integer, inc bigint, rate bigint, cap bigint)
language sql
immutable
set search_path = ''
as $$
  with b as (
    select x.id, x.kind, max(x.level) as lvl
    from (select * from private.castle_levels(p_old) union all select * from private.castle_levels(p_new)) x
    where x.level >= 1
    group by x.id, x.kind
  ), r as (
    select e.ord, (e.v ->> 0)::bigint as kind, (e.v ->> 1)::bigint as min_level, (e.v ->> 2)::bigint as cph, e.v -> 3 as outs
    from jsonb_array_elements(private.goods_recipes_for(p_old, p_new)) with ordinality as e(v, ord)
  ), p as (
    select r.ord, r.outs, sum(r.cph * (array[100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250, 1350, 1450, 1550, 1650, 1750, 1850, 1950, 2050, 2150, 2250])[least(b.lvl, 25)] / 100
      * private.focus_lines(r.kind, b.lvl)) as per_hour
    from r join b on b.kind = r.kind and b.lvl >= r.min_level
    group by r.ord, r.outs
  ), g as (
    select o.key::integer as good, sum(p.per_hour * (o.value #>> '{}')::bigint) as rate,
      sum((o.value #>> '{}')::bigint) * 3600000 as cap
    from p cross join lateral jsonb_each(p.outs) o
    where p.per_hour > 0
    group by 1
  ), a as materialized (
    select private.goods_amounts(p_new) as n, private.goods_amounts(p_old) as o
  )
  select s.g, a.n[s.g + 1] - a.o[s.g + 1], coalesce(g.rate, 0)::bigint, coalesce(g.cap, 0)::bigint
  from generate_series(0, 41) s(g)
  cross join a
  left join g on g.good = s.g
  order by s.g
$$;
revoke all on function private.goods_plan(jsonb, jsonb) from public, anon, authenticated;

-- Górna granica zużycia surowców jak w `*_sharpshooter.sql`, przy pełnym skupieniu: w każdym budynku najdroższy przepis
-- razy FOCUS_LINES (każdy podział mocy zużywa najwyżej tyle), potem suma budynków.
create or replace function private.consumption_max(p_old jsonb, p_new jsonb)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  with b as (select * from private.buildings_max(p_old, p_new)),
  rec as (
    select (e ->> 0)::bigint as kind, (e ->> 1)::integer as min_level, (e ->> 2)::bigint as cph, e -> 3 as ins
    from jsonb_array_elements('[[9, 1, 3, {"0": 3, "1": 1}], [9, 1, 3, {"0": 2, "1": 1}], [9, 1, 2, {"0": 2, "1": 2}], [9, 1, 2, {"0": 5, "1": 1}], [11, 1, 2, {"0": 3}], [11, 3, 1, {"0": 4}], [12, 1, 3, {"0": 1}], [8, 1, 2, {"0": 1}], [8, 1, 2, {"0": 2}], [13, 1, 2, {"0": 1}], [14, 1, 3, {"0": 4}], [17, 1, 1, {"2": 10}], [34, 1, 2, {"0": 3}], [35, 1, 1, {"1": 2}], [36, 1, 1, {"0": 1}], [36, 1, 1, {"0": 3}], [38, 1, 1, {"0": 2}], [12, 11, 3, {"0": 1}], [12, 11, 3, {"0": 1}], [43, 1, 1, {"0": 1}], [36, 16, 1, {"0": 1}], [36, 16, 1, {"0": 4}], [12, 16, 3, {"0": 1}], [44, 1, 1, {"1": 1}], [36, 16, 1, {"0": 1}], [36, 21, 1, {"0": 4}], [43, 21, 1, {"0": 1}], [43, 21, 1, {"0": 1}]]'::jsonb) e
  )
  select array(
    select coalesce((select sum(m.top) from (
          select max(rec.cph * (array[100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250, 1350, 1450, 1550, 1650, 1750, 1850, 1950, 2050, 2150, 2250])[b.level] / 100
            * private.focus_lines(rec.kind, b.level) * (rec.ins ->> r::text)::bigint) as top
          from rec join b on b.kind = rec.kind and b.level >= rec.min_level
          where rec.ins ? r::text
          group by b.id) m), 0)
      + case when r = 2 then greatest(private.upkeep_all(p_old), private.upkeep_all(p_new)) else 0 end
    from generate_series(0, 3) r order by r)::bigint[]
$$;
revoke all on function private.consumption_max(jsonb, jsonb) from public, anon, authenticated;

-- Praca wytwórców z kilkoma przepisami, jakiej wymaga potrzeba towarów `p_need` (indeks = towar + 1, jak need_all z
-- goods_balance): dla każdego rodzaju budynku `need_ms` (ms pracy jednego budynku), `buildings` (liczba budynków)
-- i `cap_ms` (jeden cykl każdego przepisu). Cykl przepisu kosztuje 3600000 / tempo pełnego skupienia w najlepszym budynku;
-- towar z kilku przepisów rodzaju liczy się najtańszym.
create function private.focus_need(p_old jsonb, p_new jsonb, p_need bigint[])
returns table (kind bigint, buildings bigint, need_ms numeric, cap_ms numeric)
language sql
immutable
set search_path = ''
as $$
  with b as (
    select x.id, x.kind, max(x.level) as lvl
    from (select * from private.castle_levels(p_old) union all select * from private.castle_levels(p_new)) x
    where x.level >= 1
    group by x.id, x.kind
  ), r as (
    select e.ord, (e.v ->> 0)::bigint as kind, (e.v ->> 1)::bigint as min_level, (e.v ->> 2)::bigint as cph, e.v -> 3 as outs
    from jsonb_array_elements(private.goods_recipes_for(p_old, p_new)) with ordinality as e(v, ord)
  ), multi as (
    select r.kind from r group by r.kind having count(*) >= 2
  ), best as (
    -- najwyższe tempo pełnego skupienia przepisu w budynkach zamku (cykle na godzinę)
    select r.ord, r.kind, r.outs, max(r.cph * (array[100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250, 1350, 1450, 1550, 1650, 1750, 1850, 1950, 2050, 2150, 2250])[least(b.lvl, 25)] / 100
      * private.focus_lines(r.kind, b.lvl)) as per_hour
    from r join b on b.kind = r.kind and b.lvl >= r.min_level
    where r.kind in (select multi.kind from multi)
    group by r.ord, r.kind, r.outs
  ), per_good as (
    -- towar: najtańszy przepis rodzaju (najwyższe tempo na sztukę), cykle w górę do pełnych
    select distinct on (best.kind, o.key) best.kind, o.key::integer as good, (o.value #>> '{}')::bigint as q, best.per_hour
    from best cross join lateral jsonb_each(best.outs) o
    where best.per_hour > 0
    order by best.kind, o.key, best.per_hour * (o.value #>> '{}')::bigint desc
  ), need as (
    select pg.kind, sum(ceil(greatest(coalesce(p_need[pg.good + 1], 0), 0)::numeric / pg.q) * 3600000 / pg.per_hour) as ms
    from per_good pg
    group by pg.kind
  ), cap as (
    select best.kind, sum(3600000::numeric / best.per_hour) as ms
    from best where best.per_hour > 0
    group by best.kind
  )
  select cap.kind, (select count(*) from b where b.kind = cap.kind), coalesce(need.ms, 0), cap.ms
  from cap left join need on need.kind = cap.kind
  order by cap.kind
$$;
revoke all on function private.focus_need(jsonb, jsonb, bigint[]) from public, anon, authenticated;

-- Przed zapisem zamku: limit mocy wytwórców ze skupieniem. Nazwa sortuje się zaraz po `castles_check_army`, który już
-- odrzucił zapis z towarami ponad tempo pojedynczego towaru (`goods_too_fast` i dalsze kody). SECURITY DEFINER, bo funkcje
-- pomocnicze są w schemacie private; czyta tylko `players` właściciela zapisywanego zamku (new.player_id).
create function private.check_castle_army_focus()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  v_old jsonb;
  v_elapsed numeric;
  v_credit jsonb := '{}';
  v_goods_credit jsonb := '[]';
  v_need bigint[];
  v_avail numeric;
  v_out jsonb := '{}';
  v_focus jsonb := new.data -> 'goods' -> 'focus';
  r record;
begin
  -- wagi skupienia: tablica najwyżej FOCUS_RECIPES_MAX = 64 liczb 0..FOCUS_MAX (4); serwer ich nie liczy, ale trafiają
  -- do zamku, który widzą inni gracze
  if v_focus is not null and (jsonb_typeof(v_focus) <> 'array' or jsonb_array_length(v_focus) > 64
      or exists (select 1 from jsonb_array_elements(v_focus) e where private.json_int(e, 0, 4) is null)) then
    raise exception 'bad_goods' using errcode = 'PT422';
  end if;
  -- serwer (service_role, migracje) pisze stan zaufany; limit dotyczy gracza
  if v_role not in ('authenticated', 'anon') then
    return new;
  end if;
  if tg_op = 'INSERT' then
    -- nowa gra: INSERT_GRACE = 6 godzin, jak w check_castle_army
    v_old := '{}'::jsonb;
    select extract(epoch from now() - coalesce(p.castle_reset_at, p.created_at)) * 1000 + 6 * 3600 * 1000 into v_elapsed
    from public.players p where p.id = new.player_id;
    v_elapsed := coalesce(v_elapsed, 6 * 3600 * 1000);
  else
    v_old := old.data;
    v_elapsed := extract(epoch from now() - old.updated_at) * 1000;
    v_credit := case when jsonb_typeof(old.focus_credit) = 'object' then old.focus_credit else '{}'::jsonb end;
    v_goods_credit := old.goods_credit;
  end if;
  v_need := array(select g.need_all from private.goods_balance(v_old, new.data, v_goods_credit, v_elapsed) g
    order by g.good);
  for r in select * from private.focus_need(v_old, new.data, v_need) loop
    v_avail := coalesce(case when jsonb_typeof(v_credit -> r.kind::text) = 'number'
      then (v_credit ->> r.kind::text)::numeric end, 0) + v_elapsed * r.buildings;
    -- TOLERANCE = 5 minut pracy każdego budynku łącznie (kredyt najwyżej -5 minut na budynek)
    if v_avail - r.need_ms < -5 * 60 * 1000 * r.buildings then
      raise exception 'focus_too_fast' using errcode = 'PT422';
    end if;
    v_out := v_out || jsonb_build_object(r.kind::text, floor(least(v_avail - r.need_ms, r.cap_ms))::bigint);
  end loop;
  new.focus_credit := v_out;
  return new;
end;
$$;
revoke all on function private.check_castle_army_focus() from public, anon, authenticated;

create trigger castles_check_army_focus
  before insert or update of data on public.castles
  for each row execute function private.check_castle_army_focus();

-- Zamki sprzed migracji: pełny kredyt mocy (jeden cykl każdego przepisu), bo telefon niesie ułamki cykli z czasu przed
-- migracją, a pierwszy zapis bez kredytu mógłby je odrzucić. Bez bump_revision, żeby telefony nie dostały konfliktu rewizji.
alter table public.castles disable trigger castles_bump_revision;
update public.castles c
set focus_credit = coalesce((select jsonb_object_agg(f.kind::text, floor(f.cap_ms)::bigint)
  from private.focus_need(c.data, c.data, array_fill(0::bigint, array[42])) f), '{}'::jsonb);
alter table public.castles enable trigger castles_bump_revision;
