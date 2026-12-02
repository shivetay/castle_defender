-- #39 (ADR 0054): perki władcy epoki III i zamiana perka.
--
-- Gra (RulerPerks, TechTree) dostaje:
-- - poziom 3 każdej linii perków w epoce III, wymagający poziomu 2: A62 Oblegający (Łupieżca i machiny atakującego
--   +15% HP), O28 Gospodarz grodu III (budynki +20%), G27 Kupiec (Budowniczy i +10% złota z zamku-bota i fal PvE),
--   U16 Ukochany władca III (+20 morale załogi):
--   LINES = [["A60", "A61", "A62"], ["O23", "O24", "O28"], ["G25", "G26", "G27"], ["U14", "U15", "U16"]]
--   LINE_PERKS = [[0, 1, 8], [2, 6, 9], [3, 4, 10], [5, 7, 11]]
--   (SIEGER = 8, STEWARD_3 = 9, MERCHANT = 10, BELOVED_3 = 11; stany 0–7 jak w `*_ruler_perk_research.sql`);
-- - S14 Kancelaria władcy (epoka III, wymaga S5): koszt i czas 3 razy większy niż zwykła technologia epoki III,
--   COST_FACTOR = {"S14": 3} (`private.research_spend`, `private.research_need_ms`, `private.research_head_ms`);
-- - perki zamiany (epoka III, wymagają S14, jeden poziom): A63 Wódz-uzdrowiciel (+10% obrażeń i leczenie atakującego)
--   i O29 Pan na zamku (budynki +15% i +15 morale załogi):
--   SWAP_CODES = ["A63", "O29"], SWAP_PERKS = [12, 13] (HEALER = 12, LORD = 13).
--   Perk zamiany zastępuje perk z linii na stałe (badania linii zostają, ale nie działają); dwa perki zamiany to brak
--   perka. Zamiana perka z linii kosztuje SWAP_GOLD = 500 złota (wyzwalacz `castles_check_ruler_swap`, kolumna
--   `castles.ruler_perk_swap`, wydatek w bilansie zapisu i w budżecie złota, jak zmiana doktryny z `*_castle_doctrine.sql`).
--
-- Serwer liczy perk z badań (`private.castle_ruler_perk`) jak RulerPerks.from_done: poziom 3 i perk zamiany od epoki III
-- zamku. Efekty, które liczy serwer:
-- - Gospodarny w produkcji i limicie żywności na wszystkich poziomach (stany 3, 4 i 10);
-- - Łupieżca w łupie z PvP na poziomach 2 i 3 (stany 1 i 8, `end_attack`, `attack_loot`);
-- - Kupiec: MERCHANT = 10, MERCHANT_GOLD_PERCENT = 110 złota z zamku-bota (`end_attack`, `attack_loot`) i z nagrody za
--   falę PvE (`end_wave`), przed doktryną Kupiecką. Dodatek z fal wchodzi do budżetu złota jak dodatek Kupieckiej
--   (`ruler_gold_left` liczy go z `pve_wave_runs.reward`).
-- Oblegający, Wódz-uzdrowiciel, Gospodarz grodu III, Ukochany władca III i Pan na zamku działają w bitwie, którą liczy
-- worker weryfikacji packiem nowego `sim_version` (ADR 0008); serwer tylko podaje perk atakującego
-- (`attacks.attacker_ruler_perk`, zakres rośnie do 13), a perk obrońcy bitwa bierze z kopii jego zamku.
--
-- Funkcje to najnowsze wersje z wcześniejszych migracji z dopisanymi perkami: `private.tech_tree` i `public.end_attack`,
-- `private.attack_loot`, `public.end_wave` z `*_castle_doctrine.sql`, `private.research_spend` z `*_doctrine_levels.sql`,
-- `private.research_need_ms` i `private.research_head_ms` z `*_defense_techs_age_three.sql`, `private.food_production`
-- i `private.production_max` z `*_age_three_balance.sql`, `private.check_castle_resources`
-- i `private.checked_generals` z `*_castle_reset.sql`, `private.ruler_gold_left` z `*_shop_bundles_speedup.sql`. Migrację wgrywa się PRZED wydaniem klienta z #39. Nowe dane
-- o graczu: stan zamiany perka (0–2) w `castles`; kasuje się z kontem i przy resecie zamku (wiersz `castles`).
-- Liczby pilnuje test gry `tests/test_ruler_perks_age_three.gd` (po znacznikach), drzewko
-- `tests/test_army_research_goods_sanity.gd`, a pgTAP `supabase/tests/database/ruler_perks_age_three_test.sql`.
--
--   TECH_TREE = {"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O5": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]]}

-- ---------------------------------------------------------------------------------------------
-- Kolumny
-- ---------------------------------------------------------------------------------------------

alter table public.castles
  add column ruler_perk_swap smallint not null default 0 check (ruler_perk_swap between 0 and 2);

comment on column public.castles.ruler_perk_swap is
  'Zamiana perka władcy (#39, ADR 0054): 0 bez perka z linii, 1 perk z linii, 2 zamiana na perk z S14 opłacona (500 złota). Zmienia tylko wyzwalacz.';

alter table public.attacks drop constraint attacks_attacker_ruler_perk_check;
alter table public.attacks add constraint attacks_attacker_ruler_perk_check
  check (attacker_ruler_perk between -1 and 13);

-- ---------------------------------------------------------------------------------------------
-- Drzewko, koszt i czas badań
-- ---------------------------------------------------------------------------------------------

-- Drzewko technologii: {kod: [epoka, [wymagane]]} (TechTree.TECHS), z perkami epoki III i S14 (#39).
create or replace function private.tech_tree()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"A1": [0, []], "A2": [0, []], "A3": [0, ["G24"]], "A4": [0, ["A1"]], "A7": [0, ["A2", "A43"]], "A21": [0, ["A38"]], "A38": [0, ["G19"]], "A39": [0, []], "A40": [0, ["G18"]], "A41": [0, ["A40"]], "A42": [0, ["G18"]], "A43": [0, ["G19"]], "A44": [0, ["A41"]], "A45": [0, ["A38"]], "A35": [0, ["A2"]], "A5": [1, ["A4"]], "A6": [1, ["A1"]], "A22": [1, ["A7"]], "A46": [1, ["A45"]], "A47": [1, ["A2"]], "A36": [1, ["A35"]], "A48": [2, ["G23"]], "A49": [2, ["A48"]], "A50": [2, ["A48"]], "A51": [2, ["A49", "A22"]], "A8": [2, ["A2", "A48"]], "A23": [2, ["A8"]], "A11": [2, ["A7"]], "A9": [2, ["A6"]], "A10": [2, ["A5"]], "A30": [2, ["A6"]], "A60": [0, []], "A61": [1, ["A60"]], "A62": [2, ["A61"]], "A63": [2, ["S14"]], "O1": [0, []], "O2": [0, []], "O3": [0, ["O2"]], "O25": [0, []], "O23": [0, []], "O24": [1, ["O23"]], "O28": [2, ["O24"]], "O29": [2, ["S14"]], "O5": [1, ["O1"]], "O6": [2, ["G6"]], "O7": [2, ["O6"]], "O8": [2, ["O6"]], "O9": [2, ["O5", "O6"]], "O10": [2, ["O3", "O6"]], "O26": [2, ["O6"]], "O27": [2, ["O26"]], "G1": [0, []], "G2": [0, []], "G18": [0, []], "G19": [0, ["G18"]], "G20": [0, ["G2"]], "G21": [0, []], "G24": [0, ["G1"]], "G4": [0, ["G1"]], "G5": [1, ["G2"]], "G6": [1, ["G4"]], "G22": [2, ["G1"]], "G23": [2, ["G4", "G22"]], "G25": [0, []], "G26": [1, ["G25"]], "G27": [2, ["G26"]], "U1": [0, []], "U2": [0, []], "U3": [1, ["U1"]], "U13": [2, ["U2", "U3"]], "U14": [0, []], "U15": [1, ["U14"]], "U16": [2, ["U15"]], "S1": [0, []], "S2": [0, []], "S3": [1, ["S1"]], "S5": [2, ["S3"]], "S14": [2, ["S5"]]}'::jsonb
$$;

-- Koszt badań między zapisami (jak w `*_doctrine_levels.sql`) z S14 za 3 zwykłe koszty epoki III.
create or replace function private.research_spend(p_old jsonb, p_new jsonb)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  with t as (
    select (t.value ->> 0)::integer as age,
      t.key = any (private.research_doctrines()) as doctrine,
      private.research_paid_level(p_old, t.key) as was,
      private.research_paid_level(p_new, t.key) as now
    from jsonb_each(private.tech_tree()) t
  ), a as (
    select age,
      coalesce(sum(was) filter (where doctrine), 0)::bigint as m,
      coalesce(sum(greatest(now - was, 0)) filter (where doctrine), 0)::bigint as k,
      coalesce(sum(greatest(now - was, 0)) filter (where not doctrine), 0)::bigint as n
    from t
    group by 1
  ), c as (
    select private.research_cost(a.age, s) as c
    from a cross join lateral generate_series(a.m, a.m + a.k - 1) s
    union all
    select private.research_cost(a.age, 0) as c
    from a cross join lateral generate_series(1, a.n) s
    -- COST_FACTOR (#39): S14 kosztuje 3 razy więcej, więc dokładamy jeszcze 2 zwykłe koszty epoki III
    union all
    select private.research_cost(2, 0) as c
    from generate_series(1, 2) s
    where private.research_paid_level(p_new, 'S14') > private.research_paid_level(p_old, 'S14')
  )
  select array(select coalesce((select sum(c.c[i]) from c), 0)::bigint from generate_series(1, 4) i order by i)
$$;

-- Czas badań między zapisami (jak w `*_defense_techs_age_three.sql`) z S14 3 razy dłuższym.
create or replace function private.research_need_ms(p_old text[], p_new text[])
returns numeric
language sql
immutable
set search_path = ''
as $$
  select coalesce(sum((array[60000, 1800000, 7200000])[a.age + 1] * a.k), 0)
    -- COST_FACTOR (#39): S14 trwa 3 razy dłużej niż zwykła technologia epoki III
    + case when 'S14' = any (p_new) and 'S14' <> all (p_old) then 2 * 7200000 else 0 end
  from (
    select (t.value ->> 0)::integer as age,
      count(*) filter (where t.key = any (p_new) and t.key <> all (p_old)) as k
    from jsonb_each(private.tech_tree()) t
    group by 1
  ) a
$$;

-- Kredyt badania w toku (jak w `*_defense_techs_age_three.sql`) z S14 3 razy dłuższym.
create or replace function private.research_head_ms(p_castle jsonb)
returns bigint
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_done text[] := coalesce(private.research_codes(p_castle), '{}');
  v_code text;
  v_age integer;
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
  v_age := (private.tech_tree() -> v_code ->> 0)::integer;
  -- COST_FACTOR (#39): S14 trwa 3 razy dłużej
  return (array[60000, 1800000, 7200000])[v_age + 1] * case when v_code = 'S14' then 3 else 1 end;
end;
$$;

-- ---------------------------------------------------------------------------------------------
-- Perk z badań i jego efekty
-- ---------------------------------------------------------------------------------------------

-- Perk władcy z badań (RulerPerks.from_done): perk zamiany od epoki III albo najwyższy poziom jednej linii, nie wyższy
-- niż epoka zamku.
create or replace function private.castle_ruler_perk(p_data jsonb)
returns smallint
language sql
immutable
set search_path = ''
as $$
  with d as (
    select case when jsonb_typeof(p_data -> 'research' -> 'done') = 'array'
      then p_data -> 'research' -> 'done' else '[]'::jsonb end as done
  ),
  l as (
    select v.perk1, v.perk2, v.perk3,
      d.done @> jsonb_build_array(v.code1) as has1,
      d.done @> jsonb_build_array(v.code2) as has2,
      d.done @> jsonb_build_array(v.code3) as has3
    from d, (values ('A60', 'A61', 'A62', 0, 1, 8), ('O23', 'O24', 'O28', 2, 6, 9), ('G25', 'G26', 'G27', 3, 4, 10), ('U14', 'U15', 'U16', 5, 7, 11))
      as v(code1, code2, code3, perk1, perk2, perk3)
  ),
  s as (
    select v.perk from d, (values ('A63', 12), ('O29', 13)) as v(code, perk)
    where d.done @> jsonb_build_array(v.code)
  )
  select case
    -- perk zamiany zastępuje linię; dwa perki zamiany to brak perka
    when (select count(*) from s) > 1 then -1
    when (select count(*) from s) = 1 then
      case when private.castle_age(p_data) >= 2 then (select s.perk from s) else -1 end
    when (select count(*) from l where l.has1 or l.has2 or l.has3) <> 1 then -1
    else (select case
        when l.has1 and l.has2 and l.has3 and private.castle_age(p_data) >= 2 then l.perk3
        when l.has1 and l.has2 and private.castle_age(p_data) >= 1 then l.perk2
        when l.has1 then l.perk1
        else -1 end
      from l where l.has1 or l.has2 or l.has3)
  end::smallint
$$;

-- Limit żywności armii (jak w `*_age_three_balance.sql`) z Gospodarnym także na poziomie 3 (Kupiec).
create or replace function private.food_production(p_castle jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select ((20 + coalesce((select sum(case b.kind
          when 16 then (array[40, 60, 80, 110, 140, 170, 200, 230, 270, 310, 350, 400, 450, 510, 570])[b.level]
          when 28 then (array[60, 90, 120, 160, 200, 240, 280, 330, 380, 440, 500, 570, 640, 720, 800])[b.level]
          else 0 end)
        from private.castle_buildings(p_castle) b where b.kind in (16, 28) and b.level >= 1), 0))
      * (100 + case when private.tech_level(p_castle, 'G2') >= 1
          then 15 + 5 * (private.tech_level(p_castle, 'G2') - 1) else 0 end
        + case when private.castle_ruler_perk(p_castle) in (3, 4, 10) then 10 else 0 end
        + private.mill_food_percent((select max(b.level) from private.castle_buildings(p_castle) b where b.kind = 32)))
      / 100)::integer
$$;

-- Górna granica produkcji (jak w `*_age_three_balance.sql`) z Gospodarnym także na poziomie 3 (Kupiec).
create or replace function private.production_max(p_old jsonb, p_new jsonb)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  with b as (select * from private.buildings_max(p_old, p_new)),
  raw as (
    select r, (array[20, 20, 20, 0])[r + 1] + coalesce((select sum((p.v -> 1 ->> (b.level - 1))::bigint)
        from b join jsonb_each('{"4": [0, [60, 90, 120, 160, 200, 240, 280, 330, 380, 440, 500, 570, 640, 720, 800]], "16": [2, [40, 60, 80, 110, 140, 170, 200, 230, 270, 310, 350, 400, 450, 510, 570]], "28": [2, [60, 90, 120, 160, 200, 240, 280, 330, 380, 440, 500, 570, 640, 720, 800]], "30": [1, [40, 60, 80, 110, 140, 170, 200, 230, 270, 310, 350, 400, 450, 510, 570]]}'::jsonb) p(k, v)
          on p.k = b.kind::text and (p.v ->> 0)::integer = r), 0) as amount
    from generate_series(0, 3) r
  ), bonus as (
    select r, coalesce((select sum((t.v ->> 1)::integer
          + 5 * (greatest(private.tech_level(p_old, t.k), private.tech_level(p_new, t.k)) - 1))
        from jsonb_each('{"G1": [0, 20], "G2": [2, 15]}'::jsonb) t(k, v)
        where (t.v ->> 0)::integer = r
          and greatest(private.tech_level(p_old, t.k), private.tech_level(p_new, t.k)) >= 1), 0)
      + case when private.castle_ruler_perk(p_old) in (3, 4, 10) or private.castle_ruler_perk(p_new) in (3, 4, 10)
          then 10 else 0 end
      + case when r = 2 then private.mill_food_percent((select max(b.level) from b where b.kind = 32)) else 0 end as percent
    from generate_series(0, 3) r
  )
  select array(
    select raw.amount * (100 + bonus.percent) / 100
      -- HUNTER_FOOD = 2 na cykl, 6 cykli na godzinę na poziomie 1 razy LEVEL_PERCENT
      + case when raw.r = 2 then coalesce((select sum(2 * (6 * (array[100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250])[b.level] / 100))
          from b where b.kind = 6), 0) else 0 end
    from raw join bonus on bonus.r = raw.r
    order by raw.r)::bigint[]
$$;

-- Łup z ataku (jak w `*_castle_doctrine.sql`) z Łupieżcą na poziomie 3 (Oblegający) i Kupcem w złocie zamku-bota.
create or replace function public.end_attack(p_attacker uuid, p_attack uuid, p_result jsonb, p_loot jsonb,
  p_survivors jsonb)
returns table (
  status text,
  result jsonb,
  loot integer[],
  shield_until timestamptz
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  a public.attacks%rowtype;
  v_won boolean;
  v_percent bigint;
  v_stars jsonb;
  v_loot_pct bigint;
  v_loot integer[] := array[0, 0, 0, 0];
  v_capacity bigint := 0;
  v_sum bigint := 0;
  v_stash bigint;
  v_cap bigint;
  v_squad jsonb;
  v_alive bigint;
  v_count bigint;
  v_shield timestamptz;
  v_mode text := 'off';
  x bigint;
begin
  select * into a from public.attacks t
  where t.id = p_attack and t.attacker_id = p_attacker
  for update;
  if not found then
    raise exception 'attack_not_found' using errcode = 'P0001';
  end if;

  if a.status = 'finished' then
    -- #284: atak w weryfikacji (enforce) nie ma jeszcze skutków ani łupu
    -- #417 (ADR 0022): job po 3 nieudanych próbach (verification = 'failed') bez skutków już nic nie da
    return query select case
        when a.outcome_applied_at is null and a.verification = 'failed' then 'failed'::text
        when a.outcome_applied_at is null then 'verifying'::text
        else a.status end,
      a.result, case when a.outcome_applied_at is null then null::integer[] else a.loot end,
      (select s.until from public.shields s where s.player_id = a.defender_id);
    return;
  end if;
  -- wygasły atak: zapis porzucenia bez wyjątku, żeby się nie cofnął
  if a.status = 'started' and a.started_at < now() - interval '10 minutes' then
    update public.attacks t set status = 'abandoned' where t.id = a.id;
    a.status := 'abandoned';
  end if;
  if a.status <> 'started' then
    return query select a.status, null::jsonb, null::integer[], null::timestamptz;
    return;
  end if;

  -- wynik: dokładnie {won, percent, stars}; STAR_PERCENT = 50
  if p_result is null or jsonb_typeof(p_result) <> 'object'
      or (select count(*) from jsonb_object_keys(p_result)) <> 3
      or jsonb_typeof(p_result -> 'won') is distinct from 'boolean'
      or jsonb_typeof(p_result -> 'stars') is distinct from 'array' then
    raise exception 'bad_result' using errcode = 'P0001';
  end if;
  v_won := (p_result ->> 'won')::boolean;
  v_percent := private.json_int(p_result -> 'percent', 0, 100);
  v_stars := p_result -> 'stars';
  if v_percent is null or jsonb_array_length(v_stars) <> 3
      or jsonb_typeof(v_stars -> 0) <> 'boolean' or jsonb_typeof(v_stars -> 1) <> 'boolean'
      or jsonb_typeof(v_stars -> 2) <> 'boolean'
      or (v_stars ->> 1)::boolean <> (v_percent >= 50)
      or (v_stars ->> 2)::boolean <> v_won then
    raise exception 'bad_result' using errcode = 'P0001';
  end if;

  -- ocaleli: liczba na każdy oddział z armii zapisanej przy starcie
  if p_survivors is null or jsonb_typeof(p_survivors) <> 'array'
      or jsonb_array_length(p_survivors) <> jsonb_array_length(a.attacker_army) then
    raise exception 'bad_survivors' using errcode = 'P0001';
  end if;
  for i in 0 .. jsonb_array_length(a.attacker_army) - 1 loop
    v_squad := a.attacker_army -> i;
    v_count := private.json_int(v_squad -> 1, 0, 10);
    v_alive := private.json_int(p_survivors -> i, 0, coalesce(v_count, 0));
    if v_alive is null then
      raise exception 'bad_survivors' using errcode = 'P0001';
    end if;
    v_capacity := v_capacity + v_alive * private.unit_carry(private.json_int(v_squad -> 0, 0, 1000)::integer);
  end loop;

  -- łup: 4 liczby w kolejności EconomyConfig.Res (drewno, kamień, żywność, złoto)
  if p_loot is null or jsonb_typeof(p_loot) <> 'array' or jsonb_array_length(p_loot) <> 4 then
    raise exception 'bad_loot' using errcode = 'P0001';
  end if;
  -- WIN_LOOT_PERCENT = 50: wygrana liczy łup co najmniej jak przy połowie zniszczeń
  v_loot_pct := case when v_won then greatest(v_percent, 50) else 0 end;
  for i in 0 .. 3 loop
    x := private.json_int(p_loot -> i, 0, 10000000);
    if x is null then
      raise exception 'bad_loot' using errcode = 'P0001';
    end if;
    if a.defender_id is not null then
      v_stash := coalesce(private.json_int(a.castle_snapshot -> 'economy' -> 'amounts' -> i, 0, 10000000), 0);
    elsif i = 3 then
      -- skarbiec zamku-bota (BotRoster): GOLD_BASE = 20, GOLD_STEP = 10
      v_stash := 20 + 10 * a.bot_idx;
    else
      -- STASH_BASE = 1000, STASH_STEP = 500
      v_stash := 1000 + 500 * a.bot_idx;
    end if;
    -- PROTECTED_PERCENT = 50, LOOT_PERCENT = 20; dzielenie całkowite jak BattleResult.compute_loot
    v_cap := v_stash * (100 - 50) / 100 * 20 / 100 * v_loot_pct / 100;
    -- Łupieżca (#32): LOOTER_LOOT_PERCENT = 115 tylko przy ataku na gracza, z perkiem zapisanym przy
    -- zatwierdzeniu planu (attacks.attacker_ruler_perk); dzielenie całkowite jak RulerPerks.pvp_loot
    if a.defender_id is not null and a.attacker_ruler_perk in (1, 8) then
      v_cap := v_cap * 115 / 100;
    end if;
    -- Kupiec (#39): MERCHANT = 10, MERCHANT_GOLD_PERCENT = 110 złota z zamku-bota (przed Kupiecką); jak RulerPerks.reward_gold
    if a.defender_id is null and i = 3 and a.attacker_ruler_perk = 10 then
      v_cap := v_cap * 110 / 100;
    end if;
    -- Kupiecka (#107): MERCHANT_LOOT_PERCENT z ataku na gracza (po Łupieżcy) i MERCHANT_GOLD_PERCENT złota z zamku-bota,
    -- z doktryną zapisaną przy zatwierdzeniu planu (attacks.attacker_doctrine); dzielenie całkowite jak CastleDoctrine
    if a.attacker_doctrine = 2 and a.defender_id is not null then
      v_cap := v_cap * 115 / 100;
    elsif a.attacker_doctrine = 2 and i = 3 then
      v_cap := v_cap * 110 / 100;
    end if;
    if x > v_cap then
      raise exception 'loot_too_high' using errcode = 'P0001';
    end if;
    v_loot[i + 1] := x::integer;
    v_sum := v_sum + x;
  end loop;
  if v_sum > v_capacity then
    raise exception 'loot_too_high' using errcode = 'P0001';
  end if;

  -- #284, #413: atak na gracza i na zamek-bota idzie do weryfikacji na serwerze (worker z tym samym GDScript). Wynik telefonu zostaje
  -- w claimed_result tylko do porównania.
  if a.defender_id is not null then
    v_mode := private.verification_mode();
  else
    -- #413 (ADR 0016): atak na zamek-bota ma własny przełącznik
    v_mode := private.bot_verification_mode();
  end if;
  if v_mode = 'enforce' and a.defender_id is null and a.sim_version is null then
    -- bez planu zatwierdzonego na serwerze (stary klient) worker nie policzy bitwy: wynik bez łupu, punktów
    -- PvE i postępu kampanii (wyzwalacze pomijają verification = 'failed')
    update public.attacks t set status = 'finished', result = p_result, loot = array[0, 0, 0, 0],
      finished_at = now(), outcome_applied_at = now(), verification = 'failed', verified_at = now(),
      claimed_result = jsonb_build_object('won', v_won, 'percent', v_percent, 'stars', v_stars,
        'loot', to_jsonb(v_loot), 'survivors', p_survivors)
    where t.id = a.id;
    return query select 'finished'::text, p_result, array[0, 0, 0, 0]::integer[], null::timestamptz;
    return;
  end if;
  if v_mode = 'enforce' then
    -- bez łupu, rankingu, tarczy i ruin: wszystko policzy apply_attack_outcome z wyniku workera. Cel zostaje
    -- zablokowany (begin_attack, match_targets), więc nikt nie złupi tych samych zapasów drugi raz.
    update public.attacks t set status = 'finished', result = p_result, loot = null, finished_at = now(),
      claimed_result = jsonb_build_object('won', v_won, 'percent', v_percent, 'stars', v_stars,
        'loot', to_jsonb(v_loot), 'survivors', p_survivors),
      verification = 'pending'
    where t.id = a.id;
    perform private.enqueue_verification(a.id);
    if a.defender_id is null then
      perform private.verification_ready(a.id);  -- zamek-bot nie ma ruin, job od razu (#413)
    end if;
    return query select 'verifying'::text, p_result, null::integer[],
      (select s.until from public.shields s where s.player_id = a.defender_id);
    return;
  end if;

  update public.attacks t set status = 'finished', result = p_result, loot = v_loot, finished_at = now(),
    outcome_applied_at = now(),
    claimed_result = case when v_mode = 'shadow' then jsonb_build_object('won', v_won, 'percent', v_percent,
      'stars', v_stars, 'loot', to_jsonb(v_loot), 'survivors', p_survivors) end,
    verification = case when v_mode = 'shadow' and a.sim_version is not null then 'pending' end
  where t.id = a.id;
  -- tryb shadow: skutki już weszły z wyniku telefonu, worker tylko porówna (attacks.verification)
  if v_mode = 'shadow' and a.sim_version is not null then
    perform private.enqueue_verification(a.id);
    if a.defender_id is null then
      perform private.verification_ready(a.id);
    end if;
  end if;

  -- #274: łup przenosi serwer w tej samej transakcji: atakujący zyskuje, a obrońca-gracz traci. Od #282 także
  -- łup z zamku-bota (bez obrońcy). Zmiana czeka w castle_loot_pending i wchodzi do `castles.data` przy
  -- najbliższym zapisie zamku każdego z nich (wyzwalacz castles_resources, po bilansie surowców). Ponowienie
  -- wraca wyżej (status 'finished'), więc łup liczy się raz.
  if v_sum > 0 then
    perform private.add_loot_pending(a.attacker_id,
      array[v_loot[1], v_loot[2], v_loot[3], v_loot[4]]::bigint[]);
  end if;
  if a.defender_id is not null and v_sum > 0 then
    perform private.add_loot_pending(a.defender_id,
      array[-v_loot[1], -v_loot[2], -v_loot[3], -v_loot[4]]::bigint[]);
  end if;

  -- SHIELD_PERCENT = 30, SHIELD_HOURS = 8
  if a.defender_id is not null and v_percent >= 30 then
    insert into public.shields as s (player_id, until) values (a.defender_id, now() + interval '8 hours')
    on conflict (player_id) do update set until = greatest(s.until, excluded.until);
  end if;
  if a.defender_id is not null then
    select s.until into v_shield from public.shields s where s.player_id = a.defender_id;
  end if;

  return query select 'finished'::text, p_result, v_loot, v_shield;
end;
$$;

-- Łup liczony przez serwer (jak w `*_castle_doctrine.sql`) z tymi samymi zmianami co end_attack.
create or replace function private.attack_loot(a public.attacks, p_won boolean, p_percent bigint, p_survivors jsonb)
returns integer[]
language plpgsql
stable
set search_path = ''
as $$
declare
  v_loot bigint[] := array[0, 0, 0, 0];
  v_pct bigint := case when p_won then greatest(p_percent, 50) else 0 end;
  v_capacity bigint := 0;
  v_total bigint := 0;
  v_stash bigint;
  v_squad jsonb;
  v_alive bigint;
  -- REPEAT_PERCENT = 50: zamek-bot zdobyty już wcześniej (BattleResult.compute_loot, BotRoster.is_beaten)
  v_repeat boolean := a.defender_id is null
    and coalesce((select p.bots_beaten from public.players p where p.id = a.attacker_id), 0) > a.bot_idx;
begin
  for i in 0 .. 3 loop
    if a.defender_id is not null then
      v_stash := coalesce(private.json_int(a.castle_snapshot -> 'economy' -> 'amounts' -> i, 0, 10000000), 0);
    elsif i = 3 then
      -- skarbiec zamku-bota (BattleResult.stash): GOLD_BASE = 20, GOLD_STEP = 10
      v_stash := 20 + 10 * a.bot_idx;
    else
      -- STASH_BASE = 1000, STASH_STEP = 500
      v_stash := 1000 + 500 * a.bot_idx;
    end if;
    v_loot[i + 1] := v_stash * (100 - 50) / 100 * 20 / 100 * v_pct / 100;
    if v_repeat then
      v_loot[i + 1] := v_loot[i + 1] * 50 / 100;
    end if;
    -- Łupieżca (#32) tylko przy ataku na gracza
    if a.defender_id is not null and a.attacker_ruler_perk in (1, 8) then
      v_loot[i + 1] := v_loot[i + 1] * 115 / 100;
    end if;
    -- Kupiec (#39): jak w end_attack
    if a.defender_id is null and i = 3 and a.attacker_ruler_perk = 10 then
      v_loot[i + 1] := v_loot[i + 1] * 110 / 100;
    end if;
    -- Kupiecka (#107): jak w end_attack
    if a.attacker_doctrine = 2 and a.defender_id is not null then
      v_loot[i + 1] := v_loot[i + 1] * 115 / 100;
    elsif a.attacker_doctrine = 2 and i = 3 then
      v_loot[i + 1] := v_loot[i + 1] * 110 / 100;
    end if;
    v_total := v_total + v_loot[i + 1];
  end loop;
  for i in 0 .. jsonb_array_length(a.attacker_army) - 1 loop
    v_squad := a.attacker_army -> i;
    v_alive := least(greatest(coalesce(private.json_int(p_survivors -> i, 0, 2147483647), 0), 0),
      coalesce(private.json_int(v_squad -> 1, 0, 10), 0));
    v_capacity := v_capacity + v_alive * private.unit_carry(private.json_int(v_squad -> 0, 0, 1000)::integer);
  end loop;
  if v_total > v_capacity then
    for i in 1 .. 4 loop
      v_loot[i] := v_loot[i] * v_capacity / v_total;
    end loop;
  end if;
  return v_loot::integer[];
end;
$$;

-- Koniec fali PvE (jak w `*_castle_doctrine.sql`) z Kupcem w złocie nagrody.
create or replace function public.end_wave(p_player uuid, p_run uuid, p_won boolean)
returns table (
  status text,
  wave smallint,
  reward integer[]
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  r public.pve_wave_runs%rowtype;
  v_reward integer[] := array[0, 0, 0, 0];
begin
  -- blokada gracza przed falą: ta sama kolejność co w begin_wave
  perform 1 from public.players p where p.id = p_player for update;
  select * into r from public.pve_wave_runs t
  where t.id = p_run and t.player_id = p_player
  for update;
  if not found then
    raise exception 'wave_not_found' using errcode = 'P0001';
  end if;
  -- ponowienie po błędzie sieci: zapisany wynik
  if r.status <> 'started' then
    return query select r.status, r.wave, r.reward;
    return;
  end if;
  -- WAVE_DEADLINE_S = 600
  if now() - r.started_at > interval '600 seconds' then
    update public.pve_wave_runs t set status = 'abandoned', finished_at = now() where t.id = r.id;
    return query select 'abandoned'::text, r.wave, null::integer[];
    return;
  end if;
  if p_won is null then
    raise exception 'bad_result' using errcode = 'P0001';
  end if;
  if p_won then
    -- WAVE_MIN_S = 5
    if now() - r.started_at < interval '5 seconds' then
      raise exception 'wave_too_fast' using errcode = 'P0001';
    end if;
    -- fala poniżej postępu (nagrodzona w międzyczasie) wygrywa bez nagrody
    if r.wave >= private.pve_progress(p_player) then
      v_reward := private.pve_wave_reward(r.wave);
      -- Kupiec (#39): MERCHANT_GOLD_PERCENT złota z nagrody (przed Kupiecką), z perkiem z zamku na serwerze
      if private.castle_ruler_perk((select c.data from public.castles c where c.player_id = p_player)) = 10 then
        v_reward[4] := v_reward[4] * 110 / 100;
      end if;
      -- Kupiecka (#107): MERCHANT_GOLD_PERCENT złota z nagrody, z doktryną z zamku na serwerze w chwili końca fali
      if private.castle_doctrine((select c.data from public.castles c where c.player_id = p_player)) = 2 then
        v_reward[4] := v_reward[4] * 110 / 100;
      end if;
      perform private.add_loot_pending(p_player, v_reward::bigint[]);
    end if;
  end if;
  update public.pve_wave_runs t
  set status = case when p_won then 'won' else 'lost' end, reward = v_reward, finished_at = now()
  where t.id = r.id;
  return query select case when p_won then 'won' else 'lost' end::text, r.wave, v_reward;
end;
$$;

-- ---------------------------------------------------------------------------------------------
-- Zamiana perka: opłata i budżet złota
-- ---------------------------------------------------------------------------------------------

-- Zamiana perka władcy (#39): stan w `castles.ruler_perk_swap` (0 bez perka z linii, 1 perk z linii, 2 zamiana
-- opłacona). Przejście do 2 (perk zamiany A63/O29 zbadany albo badany przy perku z linii z tego albo wcześniejszego
-- zapisu) wymaga SWAP_GOLD = 500 złota w budżecie złota (`ruler_gold_left` minus kupione miejsca kolejki, jak zmiana
-- doktryny); bez pokrycia zapis wraca z `ruler_swap_unbacked`. Stan nie maleje, więc usunięcie badań linii z zapisu
-- nie omija opłaty. Kolumnę zmienia tylko ten wyzwalacz.
create function private.check_castle_ruler_swap()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_state smallint := 0;
  v_new text[] := private.research_paid(new.data);
  v_line text[] := array['A60', 'A61', 'A62', 'O23', 'O24', 'O28', 'G25', 'G26', 'G27', 'U14', 'U15', 'U16'];
  v_has_line boolean;
begin
  if tg_op = 'UPDATE' then
    v_state := old.ruler_perk_swap;
  end if;
  v_has_line := v_state >= 1 or v_new && v_line
    or (tg_op = 'UPDATE' and private.research_paid(old.data) && v_line);
  if v_state < 2 and v_has_line and v_new && array['A63', 'O29'] then
    if private.ruler_gold_left(new.player_id, new.data -> 'generals', new.ruler_perk_paid)
        - private.queue_slots_gold(private.queue_extra_slots(new.data)) < 500 then
      raise exception 'ruler_swap_unbacked' using errcode = 'PT422';
    end if;
    v_state := 2;
  elsif v_state = 0 and v_has_line then
    v_state := 1;
  end if;
  new.ruler_perk_swap := v_state;
  return new;
end;
$$;
revoke all on function private.check_castle_ruler_swap() from public, anon, authenticated;

create trigger castles_check_ruler_swap
  before insert or update of data on public.castles
  for each row execute function private.check_castle_ruler_swap();

-- Górna granica złota (jak w `*_shop_bundles_speedup.sql`, ze złotem ze sklepu) z opłaconą zamianą perka.
create or replace function private.ruler_gold_left(p_player uuid, p_generals jsonb, p_paid integer)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select 50 + 125
    -- Kupiecka (#107): dodatek do złota z fal PvE ponad PveWaves.REWARDS, tyle, ile naprawdę dał end_wave
    + coalesce((select sum(greatest(coalesce(r.reward[4], 0) - (private.pve_wave_reward(r.wave))[4], 0))
        from public.pve_wave_runs r where r.player_id = p_player and r.status = 'won'
          and r.finished_at >= private.castle_epoch(p_player)), 0)
    + coalesce((select sum(coalesce(a.loot[4], 0)) from public.attacks a
        where a.attacker_id = p_player and a.status = 'finished' and a.finished_at >= private.castle_epoch(p_player)), 0)
    -- sklep: oferta złota (kind 0, resource 3) i złoto z pakietu (kind 1, bundle[4]), #577
    + coalesce((select sum(case when c.kind = 1 then coalesce(c.bundle[4], 0)
          when c.resource = 3 then c.amount else 0 end) from public.shop_claims c
        where c.player_id = p_player and c.claimed_at >= private.castle_epoch(p_player)), 0)
    + coalesce((select sum(m.reward[4]) from public.mail_messages m
        where m.recipient_id = p_player and m.claimed_at >= private.castle_epoch(p_player)), 0)
    - coalesce((select sum(50
          + case when private.json_int(g -> 'level', 1, 3) >= 2 then 80 else 0 end
          + case when private.json_int(g -> 'level', 1, 3) >= 3 then 150 else 0 end)
        from jsonb_array_elements(case when jsonb_typeof(p_generals -> 'roster') = 'array'
          then p_generals -> 'roster' else '[]'::jsonb end) g), 0)
    - 50 * coalesce(p_paid, 0)
    -- płatne zmiany doktryny (#107): CHANGE_GOLD = 100 za każdą, liczba zapisana przez wyzwalacz
    - 100 * coalesce((select c.doctrine_paid from public.castles c where c.player_id = p_player), 0)
    -- zamiana perka władcy (#39): SWAP_GOLD = 500 raz, stan zapisany przez wyzwalacz
    - 500 * coalesce((select case when c.ruler_perk_swap = 2 then 1 else 0 end from public.castles c
        where c.player_id = p_player), 0)
$$;

-- Generałowie (jak w `*_castle_reset.sql`) z opłaconą zamianą perka w wydanym złocie.
create or replace function private.checked_generals(p_player uuid, p_generals jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_gold bigint;
  v_pvp_gold bigint;
  v_battles bigint;
  v_pvp_battles bigint;
  v_xp_cap bigint;
  v_pvp_xp_cap bigint;
  v_spent bigint := 0;
  v_pvp_spent bigint := 0;
  v_out jsonb := '[]'::jsonb;
  v_seen integer[] := '{}';
  e jsonb;
  v_kind integer;
  v_level integer;
  v_xp bigint;
  v_perk integer;
  v_attack integer;
  v_cost bigint;
begin
  if p_generals is null or jsonb_typeof(p_generals) <> 'object' then
    return jsonb_build_object('roster', '[]'::jsonb, 'attack', -1);
  end if;
  select coalesce(sum(coalesce(a.loot[4], 0)), 0),
    coalesce(sum(coalesce(a.loot[4], 0)) filter (where a.defender_id is not null), 0),
    count(*), count(*) filter (where a.defender_id is not null)
  into v_gold, v_pvp_gold, v_battles, v_pvp_battles
  from public.attacks a
  where a.attacker_id = p_player and a.status = 'finished' and a.finished_at >= private.castle_epoch(p_player);
  v_gold := v_gold + 50 + 125;
  -- płatne zmiany perka władcy (#32) zużyły już złoto z tej samej górnej granicy
  v_spent := 50 * coalesce((select c.ruler_perk_paid from public.castles c where c.player_id = p_player), 0)
    -- płatne zmiany doktryny (#107) i dodatek Kupieckiej z fal PvE: ta sama górna granica co ruler_gold_left
    + 100 * coalesce((select c.doctrine_paid from public.castles c where c.player_id = p_player), 0)
    -- zamiana perka władcy (#39): SWAP_GOLD = 500, ta sama górna granica co ruler_gold_left
    + 500 * coalesce((select case when c.ruler_perk_swap = 2 then 1 else 0 end from public.castles c
        where c.player_id = p_player), 0)
    - coalesce((select sum(greatest(coalesce(r.reward[4], 0) - (private.pve_wave_reward(r.wave))[4], 0))
        from public.pve_wave_runs r where r.player_id = p_player and r.status = 'won'
          and r.finished_at >= private.castle_epoch(p_player)), 0);
  v_xp_cap := (v_battles + 5) * 40;
  v_pvp_xp_cap := v_pvp_battles * 40;

  for e in
    select x.v from jsonb_array_elements(case when jsonb_typeof(p_generals -> 'roster') = 'array'
        then p_generals -> 'roster' else '[]'::jsonb end) with ordinality as x(v, ord)
    order by x.ord
  loop
    exit when jsonb_array_length(v_out) >= 3;
    if jsonb_typeof(e) <> 'object' then
      continue;
    end if;
    v_kind := private.json_int(e -> 'kind', 0, 2)::integer;
    if v_kind is null or v_kind = any (v_seen) then
      continue;
    end if;
    -- rekrutacja: bez złota na nią ten i kolejni generałowie odpadają
    exit when v_spent + 50 > v_gold;
    v_cost := 50;
    v_level := coalesce(private.json_int(e -> 'level', 1, 3), 1)::integer;
    -- v_xp_cap i v_pvp_xp_cap to PD jeszcze nieprzydzielone: każdy przyjęty generał je zmniejsza (review #273),
    -- bo PD z jednej bitwy dostaje jeden generał. PD z PvP liczą się w obu pulach.
    -- poziom 2: złoto ogółem i 100 PD z dowolnych bitew
    if v_level >= 2 and (v_spent + v_cost + 80 > v_gold or v_xp_cap < 100) then
      v_level := 1;
    elsif v_level >= 2 then
      v_cost := v_cost + 80;
    end if;
    -- poziom 3: 150 złota z PvP (też w złocie ogółem) i 300 PD z PvP (też w PD ogółem, po poziomie 2)
    if v_level >= 3 and (v_spent + v_cost + 150 > v_gold or v_pvp_spent + 150 > v_pvp_gold
        or v_pvp_xp_cap < 300 or v_xp_cap - 100 < 300) then
      v_level := 2;
    elsif v_level >= 3 then
      v_cost := v_cost + 150;
      v_pvp_spent := v_pvp_spent + 150;
    end if;
    v_xp_cap := v_xp_cap - case when v_level >= 2 then 100 else 0 end - case when v_level >= 3 then 300 else 0 end;
    v_pvp_xp_cap := v_pvp_xp_cap - case when v_level >= 3 then 300 else 0 end;
    -- niewydane PD: na poziomie 1 z dowolnych bitew, wyżej boty już ich nie dają (tylko PvP)
    v_xp := coalesce(private.json_int(e -> 'xp', 0, 300), 0);
    if v_level = 1 then
      v_xp := least(v_xp, v_xp_cap);
    else
      v_xp := least(v_xp, v_pvp_xp_cap, v_xp_cap);
      v_pvp_xp_cap := v_pvp_xp_cap - v_xp;
    end if;
    v_xp_cap := v_xp_cap - v_xp;
    v_perk := case when v_level >= 3 then coalesce(private.json_int(e -> 'perk', 0, 1), -1)::integer else -1 end;
    v_spent := v_spent + v_cost;
    v_seen := v_seen || v_kind;
    v_out := v_out || jsonb_build_array(jsonb_build_object('kind', v_kind, 'level', v_level, 'xp', v_xp,
      'perk', v_perk));
  end loop;

  v_attack := private.json_int(p_generals -> 'attack', 0, 2)::integer;
  if v_attack is null or not (v_attack = any (v_seen)) then
    v_attack := -1;
  end if;
  return jsonb_build_object('roster', v_out, 'attack', v_attack, 'pvp_gold',
    least(coalesce(private.json_int(p_generals -> 'pvp_gold', 0, 10000000), 0), greatest(0, v_pvp_gold - v_pvp_spent)));
end;
$$;

-- Bilans zapisu (jak w `*_castle_reset.sql`) z opłatą za zamianę perka jako wydatkiem złota. Wyzwalacz
-- `castles_check_ruler_swap` biegnie przed `castles_resources` (kolejność nazw), więc `new.ruler_perk_swap` jest już
-- policzone. Zamiana bez odjętych 500 zł daje `economy_too_fast`.
create or replace function private.check_castle_resources()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_problem text;
  v_pending bigint[];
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
  v_cap bigint;
  v_spend numeric;
  v_tol numeric;
  v_slack numeric;
  v_hide_tol numeric;
  v_base numeric;
  v_out_credit numeric[] := array[0, 0, 0, 0];
  v_out_hide bigint[] := array[0, 0, 0, 0];
  v_has_old boolean := false;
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
      v_use := private.consumption_max(v_old, new.data);
      -- bez zmiany siatki i kolejki budowy wydatek i zwrot budowy są zerowe (#483)
      if not (v_has_old and private.castle_parts_same(v_old, new.data, array['grid', 'queue'])) then
        select f.spend, f.refund into v_build_spend, v_build_refund from private.build_flow(v_old, new.data) f;
      end if;
      -- bez zmiany badań, wojska, obrony, zwiadu i generałów pozostałe wydatki są zerowe (#483)
      if not (v_has_old and private.castle_parts_same(v_old, new.data,
          array['research', 'recruitment', 'defense', 'scout', 'generals'])) then
        v_other := private.other_spend(v_old, new.data);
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
        v_slack := v_credit[i] + v_prod[i] * v_elapsed / 3600000.0 + v_build_refund[i]
          - (v_new_amounts[i] - v_old_amounts[i]) - v_spend;
        if v_slack < -v_tol then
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
            + v_new_amounts[i] - (v_base - v_spend - v_use[i] * v_elapsed / 3600000.0);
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
    delete from public.castle_loot_pending l where l.player_id = new.player_id returning l.amounts into v_pending;
    if v_pending is not null then
      v_before := new.data -> 'economy' -> 'amounts';
      v_after := private.amounts_with_delta(new.data, v_pending);
      new.data := jsonb_set(new.data, '{economy,amounts}', v_after);
      for i in 0 .. 3 loop
        v_applied[i + 1] := ((v_after ->> i)::numeric - (v_before ->> i)::numeric)::integer;
      end loop;
    end if;
    v_problem := private.castle_economy_problem(new.player_id, new.data, new.ruler_perk_paid);
    if v_problem is not null then
      raise exception '%', v_problem using errcode = 'PT422';
    end if;
  end if;
  new.loot_applied := v_applied;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------------------------
-- Uprawnienia
-- ---------------------------------------------------------------------------------------------

-- Jak w poprzednich wersjach: revoke dla wszystkich, grant tylko dla service_role tam, gdzie był.
revoke all on function private.tech_tree() from public, anon, authenticated;
grant execute on function private.tech_tree() to service_role;
revoke all on function private.research_spend(jsonb, jsonb) from public, anon, authenticated;
revoke all on function private.research_need_ms(text[], text[]) from public, anon, authenticated;
revoke all on function private.research_head_ms(jsonb) from public, anon, authenticated;
revoke all on function private.castle_ruler_perk(jsonb) from public, anon, authenticated;
grant execute on function private.castle_ruler_perk(jsonb) to service_role;
revoke all on function private.food_production(jsonb) from public, anon, authenticated;
grant execute on function private.food_production(jsonb) to service_role;
revoke all on function private.production_max(jsonb, jsonb) from public, anon, authenticated;
revoke all on function public.end_attack(uuid, uuid, jsonb, jsonb, jsonb) from public, anon, authenticated;
grant execute on function public.end_attack(uuid, uuid, jsonb, jsonb, jsonb) to service_role;
revoke all on function private.attack_loot(public.attacks, boolean, bigint, jsonb) from public, anon, authenticated;
revoke all on function public.end_wave(uuid, uuid, boolean) from public, anon, authenticated;
grant execute on function public.end_wave(uuid, uuid, boolean) to service_role;
revoke all on function private.ruler_gold_left(uuid, jsonb, integer) from public, anon, authenticated;
grant execute on function private.ruler_gold_left(uuid, jsonb, integer) to service_role;
revoke all on function private.checked_generals(uuid, jsonb) from public, anon, authenticated;
revoke all on function private.check_castle_resources() from public, anon, authenticated;
