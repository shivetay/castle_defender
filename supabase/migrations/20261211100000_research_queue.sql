-- #527: kolejka badań z miejscami dokupowanymi za złoto (ADR 0102).
--
-- Za trwającym badaniem (`research.active`) czekają badania z listy `research.queue` (kody w kolejności startu).
-- Bez zakupu czeka 1 (FREE_WAITING = 1), a gracz dokupuje najwyżej 4 miejsca (`research.extra_slots`), po cenach
-- miejsc kolejki budowy (`private.queue_slots_gold`, ADR 0042). Pula miejsc badań jest osobna od kolejki budowy.
-- Badacz jest jeden, więc kredyt czasu (`research_credit_ms`, `private.research_head_ms`) się nie zmienia:
-- czekające badania nie biegną, a `private.research_need_ms` liczy czas ukończonych. Serwer:
-- - sprawdza kolejkę w `private.castle_research_problem`: lista znanych kodów bez powtórek i bez kodu w toku,
--   kolejka tylko przy badaniu w toku, najwyżej 1 + `extra_slots` wpisów (`research_queue_full`), `extra_slots`
--   0..4, wymagania już zbadane (`research_locked`), epoka najwyżej epoki zamku (`research_age`), kolejny poziom
--   doktryny w limicie epoki (`bad_research_level`), bez perków władcy (RulerPerks.tech_codes); inne błędy to
--   `bad_research_queue`;
-- - liczy opłacony poziom technologii z kolejką (`private.research_paid_level`), więc koszt kolejki wchodzi do bilansu
--   zapisu jak koszt badania w toku;
-- - zwraca koszt anulowanego badania: kod, który zniknął z kolejki bez zbadania ani startu, po jednym kroku na kod.
--   Doktryna oddaje najwyższy opłacony krok swojej epoki, a nowe doktryny w tym samym zapisie płacą od kroku
--   po zwrocie (jak `Research.queued_cost`). Usunięcie zbadanej technologii z zapisu nie daje zwrotu;
-- - liczy cenę nowych miejsc badań jako wydatek złota w bilansie zapisu i odejmuje sumę cen kupionych miejsc
--   od górnej granicy złota, obok miejsc kolejki budowy (`private.castle_economy_problem`).
-- `private.research_spend` zwraca teraz wydatek netto (koszt minus zwrot plus miejsca), a bilans
-- (`private.other_spend`, `private.check_castle_resources`) przyjmuje ujemny wydatek jak zwrot.
-- Zapis bez pól to pusta kolejka i 0 miejsc, więc starszy klient działa dalej. Migrację wgrywa się PRZED wydaniem
-- klienta z #527: serwer bez niej przepuściłby kolejkę bez opłaty i miejsca bez złota.
-- Nowe dane o graczu: lista kodów i jedna liczba w zapisie zamku, kasowane z kontem.
-- Liczby pilnuje test gry `tests/test_research_queue.gd`, a pgTAP `supabase/tests/database/research_queue_test.sql`.

-- Kody czekające w kolejce badań z zapisu; pusta lista bez pola, null przy złym kształcie (kod spoza drzewka,
-- nie napis, powtórka).
create function private.research_queue(p_castle jsonb)
returns text[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_queue jsonb := p_castle -> 'research' -> 'queue';
  v_codes text[];
begin
  if v_queue is null then
    return '{}';
  end if;
  if jsonb_typeof(v_queue) <> 'array' then
    return null;
  end if;
  if exists (select 1 from jsonb_array_elements(v_queue) e
      where jsonb_typeof(e) <> 'string' or not private.tech_tree() ? (e #>> '{}')) then
    return null;
  end if;
  select coalesce(array_agg(e #>> '{}' order by o), '{}') into v_codes
  from jsonb_array_elements(v_queue) with ordinality q(e, o);
  if cardinality(v_codes) <> (select count(distinct c) from unnest(v_codes) c) then
    return null;
  end if;
  return v_codes;
end;
$$;

-- Liczba kupionych miejsc kolejki badań (0 bez pola albo przy złej wartości; złą odrzuca castle_research_problem).
create function private.research_extra_slots(p_castle jsonb)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select coalesce(private.json_int(p_castle -> 'research' -> 'extra_slots', 0, 4), 0)
$$;

-- Opłacone poziomy technologii (jak w `*_doctrine_levels.sql`): zbadane poziomy plus badanie w toku albo
-- w kolejce (#527). Kod stoi w toku i kolejce najwyżej raz (castle_research_problem).
create or replace function private.research_paid_level(p_castle jsonb, p_code text)
returns integer
language sql
immutable
set search_path = ''
as $$
  select private.tech_level(p_castle, p_code)
    + case when ((jsonb_typeof(p_castle -> 'research' -> 'active' -> 'code') = 'string'
          and (p_castle -> 'research' -> 'active' ->> 'code') = p_code)
        or p_code = any (coalesce(private.research_queue(p_castle), '{}')))
        and private.tech_tree() ? p_code
        and (private.tech_level(p_castle, p_code) = 0 or p_code = any (private.research_leveled()))
      then 1 else 0 end
$$;

-- Kod problemu z listą badań w zapisie albo null (jak w `*_doctrine_levels.sql`) z kolejką badań (#527).
create or replace function private.castle_research_problem(p_castle jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_done text[] := private.research_codes(p_castle);
  v_levels jsonb := p_castle -> 'research' -> 'levels';
  v_max integer := private.doctrine_max_level(private.castle_age(p_castle));
  v_active text;
  v_queue text[] := private.research_queue(p_castle);
begin
  if v_done is null then
    return 'bad_research';
  end if;
  if exists (select 1 from unnest(v_done) c
      cross join lateral jsonb_array_elements_text(private.tech_tree() -> c -> 1) r
      where r <> all (v_done)) then
    return 'research_locked';
  end if;
  if exists (select 1 from unnest(v_done) c
      where (private.tech_tree() -> c ->> 0)::integer > private.castle_age(p_castle)) then
    return 'research_age';
  end if;
  if v_levels is not null then
    if jsonb_typeof(v_levels) <> 'object' then
      return 'bad_research_level';
    end if;
    if exists (select 1 from jsonb_each(v_levels) l
        where l.key <> all (private.research_leveled()) or l.key <> all (v_done)
          or jsonb_typeof(l.value) <> 'number' or (l.value #>> '{}') !~ '^[0-9]+(\.0+)?$'
          or (l.value #>> '{}')::numeric < 2 or (l.value #>> '{}')::numeric > v_max) then
      return 'bad_research_level';
    end if;
  end if;
  if jsonb_typeof(p_castle -> 'research' -> 'active' -> 'code') = 'string' then
    v_active := p_castle -> 'research' -> 'active' ->> 'code';
    if v_active = any (private.research_leveled()) and private.tech_level(p_castle, v_active) >= v_max then
      return 'bad_research_level';
    end if;
  end if;
  -- kolejka badań (#527, ADR 0102): MAX_EXTRA_SLOTS = 4, FREE_WAITING = 1
  if p_castle -> 'research' ? 'extra_slots'
      and private.json_int(p_castle -> 'research' -> 'extra_slots', 0, 4) is null then
    return 'bad_research_queue';
  end if;
  if v_queue is null or (cardinality(v_queue) > 0 and v_active is null) or v_active = any (v_queue) then
    return 'bad_research_queue';
  end if;
  if cardinality(v_queue) > 1 + private.research_extra_slots(p_castle) then
    return 'research_queue_full';
  end if;
  -- perki władcy tylko od razu (RulerPerks.tech_codes: LINES i SWAP_CODES)
  if v_queue && array['A60', 'A61', 'A62', 'O23', 'O24', 'O28', 'G25', 'G26', 'G27', 'U14', 'U15', 'U16', 'A63', 'O29'] then
    return 'bad_research_queue';
  end if;
  if exists (select 1 from unnest(v_queue) c where c = any (v_done) and c <> all (private.research_leveled())) then
    return 'bad_research_queue';
  end if;
  -- wymagania już zbadane, nie w toku ani w kolejce
  if exists (select 1 from unnest(v_queue) c
      cross join lateral jsonb_array_elements_text(private.tech_tree() -> c -> 1) r
      where r <> all (v_done)) then
    return 'research_locked';
  end if;
  if exists (select 1 from unnest(v_queue) c
      where (private.tech_tree() -> c ->> 0)::integer > private.castle_age(p_castle)) then
    return 'research_age';
  end if;
  if exists (select 1 from unnest(v_queue) c
      where c = any (private.research_leveled()) and private.tech_level(p_castle, c) >= v_max) then
    return 'bad_research_level';
  end if;
  return null;
end;
$$;

-- Wydatek netto na badania między zapisami (jak w `*_ruler_perks_age_three.sql`): koszt nowych poziomów (w toku,
-- w kolejce albo zbadanych), minus zwrot za anulowane czekające badania, plus cena nowych miejsc kolejki badań.
-- Doktryny epoki: D anulowanych oddaje kroki [m - D, m), a k nowych płaci kroki [m - D, m - D + k), gdzie m to
-- opłacone poziomy doktryn epoki w poprzednim zapisie.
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
      coalesce(sum(greatest(now - was, 0)) filter (where doctrine), 0)::bigint as k,
      coalesce(sum(greatest(now - was, 0)) filter (where not doctrine), 0)::bigint as n,
      count(*) filter (where not doctrine and cancelled)::bigint as nd
    from t
    group by 1
  ), c as (
    select private.research_cost(a.age, s) as c, 1 as sign
    from a cross join lateral generate_series(a.m - a.d, a.m - a.d + a.k - 1) s
    union all
    select private.research_cost(a.age, s) as c, -1 as sign
    from a cross join lateral generate_series(a.m - a.d, a.m - 1) s
    union all
    select private.research_cost(a.age, 0) as c, 1 as sign
    from a cross join lateral generate_series(1, a.n) s
    union all
    select private.research_cost(a.age, 0) as c, -1 as sign
    from a cross join lateral generate_series(1, a.nd) s
    -- COST_FACTOR (#39): S14 kosztuje 3 razy więcej, więc dokładamy (albo oddajemy) jeszcze 2 zwykłe koszty epoki III
    union all
    select private.research_cost(2, 0) as c, 1 as sign
    from generate_series(1, 2) s
    where private.research_paid_level(p_new, 'S14') > private.research_paid_level(p_old, 'S14')
    union all
    select private.research_cost(2, 0) as c, -1 as sign
    from generate_series(1, 2) s
    where exists (select 1 from t where t.code = 'S14' and t.cancelled)
  )
  select array(select (coalesce((select sum(c.sign * c.c[i]) from c), 0)
      -- nowe miejsca kolejki badań (#527): cena miejsc ponad poprzedni zapis, bez zwrotu przy spadku
      + case when i = 4 then greatest(private.queue_slots_gold(private.research_extra_slots(p_new))
          - private.queue_slots_gold(private.research_extra_slots(p_old)), 0) else 0 end)::bigint
    from generate_series(1, 4) i order by i)
$$;

-- Zapasy (jak w `*_queue_slots.sql`): złoto z pokryciem pomniejszonym o kupione miejsca kolejki budowy i badań.
create or replace function private.castle_economy_problem(p_player uuid, p_castle jsonb, p_paid integer)
returns text
language plpgsql
stable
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
    if i = 3 and x > private.ruler_gold_left(p_player, p_castle -> 'generals', p_paid)
        - private.queue_slots_gold(private.queue_extra_slots(p_castle))
        - private.queue_slots_gold(private.research_extra_slots(p_castle)) then
      return 'gold_unbacked';
    end if;
  end loop;
  return null;
end;
$$;

revoke all on function private.research_queue(jsonb) from public, anon, authenticated;
revoke all on function private.research_extra_slots(jsonb) from public, anon, authenticated;
revoke all on function private.research_paid_level(jsonb, text) from public, anon, authenticated;
revoke all on function private.castle_research_problem(jsonb) from public, anon, authenticated;
revoke all on function private.research_spend(jsonb, jsonb) from public, anon, authenticated;
revoke all on function private.castle_economy_problem(uuid, jsonb, integer) from public, anon, authenticated;
-- begin_attack woła castle_research_problem jako service_role (jak w `*_doctrine_levels.sql`)
grant execute on function private.research_queue(jsonb) to service_role;
grant execute on function private.research_extra_slots(jsonb) to service_role;
grant execute on function private.research_paid_level(jsonb, text) to service_role;
grant execute on function private.castle_research_problem(jsonb) to service_role;
