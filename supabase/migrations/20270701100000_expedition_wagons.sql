-- Wozy taborowe dołączane do wyprawy (#1377, ADR 0245). Wóz (WAGON = 15) przestaje być oddziałem w bitwie: gracz podaje
-- tylko, ile wozów jedzie, a serwer sprawdza limit epoki i wolne wozy w swojej kopii zamku, dolicza ich udźwig do łupu,
-- a po przegranej sam odejmuje wszystkie. Wzór to namiot medyka (#642, ADR 0194). Starsza gra dalej wysyła wozy w armii.

-- Bez nowych uprawnień: `attacks` ma grant na kolumnach, a nowych kolumn na tej liście nie ma.
alter table public.attacks
  add column attacker_wagons smallint not null default 0 check (attacker_wagons between 0 and 10),
  add column attacker_wagon_squads jsonb,
  add constraint attacks_wagon_squads_check
    check ((attacker_wagons = 0) = (attacker_wagon_squads is null));
comment on column public.attacks.attacker_wagons is
  'Ile wozów taborowych jedzie z atakiem (#1377, ADR 0245): sprawdzone w kopii zamku na serwerze przy starcie.';
comment on column public.attacks.attacker_wagon_squads is
  'Oddziały zamku, z których są wozy: [[id oddziału, liczba], ...] (#1377); po przegranej serwer odejmuje z nich tyle samo.';

-- Wolne wozy w kopii zamku: wszystkie minus zajęte przez ataki bez rozliczenia i minus stracone, które czekają na zapis.
-- Wozy bierze się z oddziałów w kolejności zamku, jak w grze (Recruitment.lose_wagons): bez tych, które gra już odjęła,
-- czyli czekających strat i nierozliczonych ataków bez zgłoszonej wygranej.
create function private.attacks_attacker_wagons()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_squads jsonb;
  v_owned bigint := 0;
  v_busy bigint;
  v_gone bigint;
  v_rest integer := new.attacker_wagons;
  v_take integer;
  v_from jsonb := '[]'::jsonb;
  s record;
begin
  new.attacker_wagon_squads := null;
  if new.attacker_wagons = 0 then
    return new;
  end if;
  select case when jsonb_typeof(c.data -> 'recruitment' -> 'squads') = 'array'
    then c.data -> 'recruitment' -> 'squads' else '[]'::jsonb end into v_squads
  from public.castles c where c.player_id = new.attacker_id;
  for s in
    select t.id, t.n from (
      select private.json_int(x.e -> 0, 1, 2147483647)::integer as id, private.json_int(x.e -> 2, 1, 10)::integer as n, x.ord
      from jsonb_array_elements(v_squads) with ordinality as x(e, ord)
      where jsonb_typeof(x.e) = 'array' and private.json_int(x.e -> 1, 0, 1000) = 15
    ) t
    where t.id is not null and t.n is not null
    order by t.ord
  loop
    v_owned := v_owned + s.n;
    select (select coalesce(sum(p.fallen), 0) from private.castle_army_pending p
        where p.player_id = new.attacker_id and p.squad_id = s.id)
      + (select coalesce(sum((w.value ->> 1)::integer), 0) from public.attacks a
        cross join lateral jsonb_array_elements(a.attacker_wagon_squads) as w
        where a.attacker_id = new.attacker_id and a.attacker_wagons > 0 and a.outcome_applied_at is null
          and (a.status = 'started' or (a.server_losses and a.verification = 'pending'))
          and (w.value ->> 0)::integer = s.id
          and coalesce(a.claimed_result -> 'won' = 'true'::jsonb, false) = false)
    into v_gone;
    v_take := least(v_rest, greatest(s.n - v_gone, 0))::integer;
    if v_take > 0 then
      v_from := v_from || jsonb_build_array(jsonb_build_array(s.id, v_take));
      v_rest := v_rest - v_take;
    end if;
  end loop;
  -- zajęte do rozliczenia, jak namiot: bitwa w toku albo wynik czeka na workera, także zgłoszona wygrana
  select (select coalesce(sum(a.attacker_wagons), 0) from public.attacks a
      where a.attacker_id = new.attacker_id and a.attacker_wagons > 0 and a.outcome_applied_at is null
        and (a.status = 'started' or (a.server_losses and a.verification = 'pending')))
    + (select coalesce(sum(p.fallen), 0) from private.castle_army_pending p
      join public.attacks a on a.id = p.attack_id
      cross join lateral jsonb_array_elements(a.attacker_wagon_squads) as w
      where p.player_id = new.attacker_id and (w.value ->> 0)::integer = p.squad_id)
  into v_busy;
  if v_rest > 0 or v_owned - v_busy < new.attacker_wagons then
    raise exception 'wagons_not_owned' using errcode = 'P0001';
  end if;
  new.attacker_wagon_squads := v_from;
  return new;
end;
$$;
comment on function private.attacks_attacker_wagons() is
  'Wozy ataku z kopii zamku na serwerze (#1377, ADR 0245): klient mówi tylko, ile jedzie.';
revoke all on function private.attacks_attacker_wagons() from public, anon, authenticated, service_role;
create trigger attacks_attacker_wagons
  before insert on public.attacks
  for each row execute function private.attacks_attacker_wagons();

-- Od wersji 0.30.0 (3000) wozów w armii nie ma: zmieniony klient nie obejdzie limitu ani straty wszystkich wozów.
create function private.attacks_check_wagons()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.sim_version >= 3000 and jsonb_typeof(new.attacker_army) = 'array' and exists (
      select 1 from jsonb_array_elements(new.attacker_army) as x
      where jsonb_typeof(x.value) = 'array' and private.json_int(x.value -> 0, 0, 1000) = 15) then
    raise exception 'bad_army' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
comment on function private.attacks_check_wagons() is
  'Wóz taborowy jako oddział ataku od wersji symulacji 3000 to bad_army (#1377).';
revoke all on function private.attacks_check_wagons() from public, anon, authenticated, service_role;
create trigger attacks_check_wagons
  before insert or update of attacker_army, sim_version on public.attacks
  for each row execute function private.attacks_check_wagons();

-- Polegli z ataku po leczeniu, los namiotu i wozów.
create or replace function private.attacks_army_losses()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_alive jsonb;
  v_won boolean;
  v_pct integer;
begin
  if new.outcome_applied_at is not null and new.verified_result is not null
      and new.verification in ('verified', 'mismatch') then
    v_alive := new.verified_result -> 'survivors';
    v_won := coalesce(new.verified_result -> 'won' = 'true'::jsonb, false);
  else
    -- shadow (skutki z wyniku telefonu) albo failed w enforce; porzucony atak bez wyniku telefonu: wszyscy polegli
    v_alive := new.claimed_result -> 'survivors';
    v_won := coalesce(new.claimed_result -> 'won' = 'true'::jsonb, false);
  end if;
  -- #642 (ADR 0194): namiot medyka po wygranej dodaje 15 punktów (RecruitmentConfig.TENT_WOUNDED_PERCENT)
  v_pct := least(100, new.attacker_wounded_pct + case when new.attacker_tent and v_won then 15 else 0 end);
  -- #1343: pomocnicy z jednego oddziału to osobne wpisy armii, więc polegli sumują się w oddziale zamku. Jedno polecenie,
  -- bo `on conflict do nothing` pilnuje, żeby ten sam atak nie odjął strat dwa razy.
  -- #108: ranni wracają, w dół, osobno w każdym oddziale (jak Recruitment.wounded_back)
  insert into private.castle_army_pending (attack_id, player_id, squad_id, fallen)
  select new.id, new.attacker_id, q.squad_id, q.fallen - (q.fallen * v_pct) / 100
  from (
    select x.squad_id, least(sum(x.sent - x.back), 10)::integer as fallen
    from (
      select s.squad_id, c.sent,
        case when jsonb_typeof(v_alive) = 'array'
          then least(greatest(coalesce(private.json_int(v_alive -> (s.i - 1)::integer, 0, 10), 0), 0), c.sent) else 0 end as back
      from unnest(new.attacker_squads) with ordinality as s(squad_id, i)
      cross join lateral (select coalesce(private.json_int(new.attacker_army -> (s.i - 1)::integer -> 1, 0, 10), 0) as sent) c
      where s.squad_id is not null and s.i <= coalesce(jsonb_array_length(new.attacker_army), 0)
    ) x
    group by x.squad_id
  ) q
  on conflict (attack_id, squad_id) do nothing;
  -- przegrana niszczy namiot; wpis powstaje też po wygranej (0), żeby telefon wiedział, że namiot wrócił
  if new.attacker_tent and new.attacker_tent_squad is not null then
    insert into private.castle_army_pending (attack_id, player_id, squad_id, fallen)
    values (new.id, new.attacker_id, new.attacker_tent_squad, case when v_won then 0 else 1 end)
    on conflict (attack_id, squad_id) do nothing;
  end if;
  -- #1377 (ADR 0245): tak samo wozy: po przegranej wszystkie, po wygranej 0. Ranni ich nie dotyczą
  if new.attacker_wagons > 0 then
    insert into private.castle_army_pending (attack_id, player_id, squad_id, fallen)
    select new.id, new.attacker_id, (w.value ->> 0)::integer, case when v_won then 0 else (w.value ->> 1)::integer end
    from jsonb_array_elements(new.attacker_wagon_squads) as w
    on conflict (attack_id, squad_id) do nothing;
  end if;
  return null;
end;
$$;
revoke all on function private.attacks_army_losses() from public, anon, authenticated, service_role;

-- Straty przy zapisie zamku: wozy tylko z oddziałów wozów.
create or replace function private.castle_army_losses()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_squads jsonb;
  v_garrison bigint[];
  v_attack text[] := '{}';
  v_squad integer[] := '{}';
  v_taken integer[] := '{}';
  r record;
  v_kind bigint;
  v_rest integer;
  v_count integer;
  v_take integer;
  v_at integer;
  v_id integer;
  v_k integer;
  v_pass boolean;
  v_applied jsonb := '[]'::jsonb;
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
begin
  -- tylko zapis z telefonu (token gracza, jak bilans surowców #282): rozliczenie wraca w odpowiedzi na ten zapis
  if v_role in ('authenticated', 'anon')
      and jsonb_typeof(new.data -> 'recruitment' -> 'squads') = 'array'
      and exists (select 1 from private.castle_army_pending p where p.player_id = new.player_id) then
    v_squads := new.data -> 'recruitment' -> 'squads';
    -- garnizon Dworu jak w private.attacks_attacker_squads: reszta poległych schodzi z niego na końcu
    select coalesce(array_agg(private.json_int(o.value -> 0, 1, 2147483647)), '{}'::bigint[]) into v_garrison
    from jsonb_array_elements(
        case when jsonb_typeof(new.data -> 'defense' -> 'orders') = 'array'
          then new.data -> 'defense' -> 'orders' else '[]'::jsonb end) as o
    where case when jsonb_typeof(o.value) <> 'array' then false
        when jsonb_array_length(o.value) < 4 then false
        else private.json_int(o.value -> 1, 0, 100) = 6
          and private.json_int(o.value -> 0, 1, 2147483647) is not null end;
    for r in
      with gone as (
        delete from private.castle_army_pending p where p.player_id = new.player_id
        returning p.attack_id, p.squad_id, p.fallen, p.created_at
      )
      select g.*, a.attacker_army, a.attacker_tent_squad, a.attacker_wagon_squads,
        array_position(a.attacker_squads, g.squad_id) as pos
      from gone g left join public.attacks a on a.id = g.attack_id
      order by g.created_at, g.attack_id, g.squad_id
    loop
      v_kind := case when r.pos is not null and jsonb_typeof(r.attacker_army -> (r.pos - 1)) = 'array'
        then private.json_int(r.attacker_army -> (r.pos - 1) -> 0, 0, private.unit_count() - 1)
        -- #642: oddział namiotu medyka (MEDIC_TENT = 51) nie stoi w armii ataku
        when r.squad_id = r.attacker_tent_squad then 51
        -- #1377: ani oddziały wozów (WAGON = 15)
        when exists (select 1 from jsonb_array_elements(r.attacker_wagon_squads) as w
          where (w.value ->> 0)::integer = r.squad_id) then 15 end;
      v_rest := r.fallen;
      -- najpierw oddział o id z kolejki (wpis zawsze, także z zerem), potem ten sam rodzaj: spoza garnizonu i garnizon
      foreach v_pass in array array[null, false, true]::boolean[] loop
        for j in 0 .. jsonb_array_length(v_squads) - 1 loop
          exit when v_rest <= 0 and v_pass is not null;
          if jsonb_typeof(v_squads -> j) <> 'array' or jsonb_array_length(v_squads -> j) < 3 then
            continue;
          end if;
          v_id := private.json_int(v_squads -> j -> 0, 1, 2147483647)::integer;
          if v_id is null then
            continue;
          end if;
          if v_pass is null then
            -- #642, #1377: strata namiotu schodzi tylko z namiotów, a wozów z wozów, także gdy zapis dał to id innemu oddziałowi
            if v_id <> r.squad_id
                or (v_kind in (15, 51) and private.json_int(v_squads -> j -> 1, 0, 1000) is distinct from v_kind) then
              continue;
            end if;
          -- bez wykluczenia po id: oddział z kolejki ma już tylko to, co zostało, a zapis z powtórzonym id
          -- odrzuca potem castles_check_army (castle_army_problem)
          elsif v_kind is null
              or private.json_int(v_squads -> j -> 1, 0, 1000) is distinct from v_kind
              or (v_id = any (v_garrison)) <> v_pass then
            continue;
          end if;
          v_count := coalesce(private.json_int(v_squads -> j -> 2, 0, 10), 0)::integer;
          v_take := least(v_count, greatest(v_rest, 0));
          if v_take > 0 then
            v_squads := jsonb_set(v_squads, array[j::text, '2'], to_jsonb(v_count - v_take));
            v_rest := v_rest - v_take;
          end if;
          if v_take > 0 or v_pass is null then
            v_at := null;
            for v_k in 1 .. coalesce(array_length(v_squad, 1), 0) loop
              if v_attack[v_k] = r.attack_id::text and v_squad[v_k] = v_id then
                v_at := v_k;
                exit;
              end if;
            end loop;
            if v_at is null then
              v_attack := v_attack || r.attack_id::text;
              v_squad := v_squad || v_id;
              v_taken := v_taken || v_take;
            else
              v_taken[v_at] := v_taken[v_at] + v_take;
            end if;
          end if;
          exit when v_pass is null;
        end loop;
        -- oddziału o id nie ma: wpis z zerem, żeby telefon wyczyścił swoich czekających poległych
        if v_pass is null and not exists (select 1 from unnest(v_attack, v_squad) x(a, s)
            where x.a = r.attack_id::text and x.s = r.squad_id) then
          v_attack := v_attack || r.attack_id::text;
          v_squad := v_squad || r.squad_id;
          v_taken := v_taken || 0;
        end if;
      end loop;
    end loop;
    for v_k in 1 .. coalesce(array_length(v_squad, 1), 0) loop
      v_applied := v_applied || jsonb_build_array(jsonb_build_array(v_attack[v_k], v_squad[v_k], v_taken[v_k]));
    end loop;
    new.data := jsonb_set(new.data, '{recruitment,squads}', v_squads);
  end if;
  new.army_applied := v_applied;
  return new;
end;
$$;
revoke all on function private.castle_army_losses() from public, anon, authenticated, service_role;

-- Udźwig dołączonych wozów w łupie: z falami, przy zgłoszeniu wyniku i z wyniku workera.
create or replace function private.attack_field_capacity(a public.attacks, p_survivors jsonb)
returns bigint
language sql
stable
set search_path = ''
as $$
  -- #1377: dołączone wozy stoją poza polem i limitem oddziałów
  select coalesce(sum(q.c), 0)::bigint + coalesce(a.attacker_wagons, 0) * private.unit_carry(15) from (
    select s.c, s.helper, row_number() over (partition by s.helper order by s.c desc) as n from (
      select least(greatest(coalesce(private.json_int(p_survivors -> (x.i - 1)::integer, 0, 2147483647), 0), 0),
          coalesce(private.json_int(x.squad -> 1, 0, 10), 0))
        * private.unit_carry(coalesce(private.json_int(x.squad -> 0, 0, 1000), -1)::integer) as c,
        coalesce(private.json_int(x.squad -> 0, 0, 1000) = any (private.helper_units())
          and coalesce(a.sim_version, 3000) >= 3000 and private.json_int(x.squad -> 1, 1, 1) is not null, false) as helper
      from jsonb_array_elements(a.attacker_army) with ordinality as x(squad, i)
    ) s
  ) q
  where q.helper or q.n <= coalesce(a.attacker_squad_limit, jsonb_array_length(a.attacker_army))
$$;
revoke all on function private.attack_field_capacity(public.attacks, jsonb) from public, anon, authenticated;
grant execute on function private.attack_field_capacity(public.attacks, jsonb) to service_role;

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
  v_field_cap bigint;
  v_stash bigint;
  v_cap bigint;
  v_protected integer;
  -- Bank obrońcy (#1041): z kopii zamku przy starcie ataku
  v_bank boolean := false;
  -- ochrona zapasów obrońcy w % (#609, #1086, ADR 0233)
  v_guard integer := 50;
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

  -- #1377: dołączone wozy; łup jest tylko po wygranej, a wtedy wracają wszystkie
  v_capacity := v_capacity + a.attacker_wagons * private.unit_carry(15);

  -- łup: 4 liczby w kolejności EconomyConfig.Res (drewno, kamień, żywność, złoto)
  if p_loot is null or jsonb_typeof(p_loot) <> 'array' or jsonb_array_length(p_loot) <> 4 then
    raise exception 'bad_loot' using errcode = 'P0001';
  end if;
  -- WIN_LOOT_PERCENT = 50: wygrana liczy łup co najmniej jak przy połowie zniszczeń
  v_loot_pct := case when v_won then greatest(v_percent, 50) else 0 end;
  -- Bank obrońcy (#1041, ADR 0148): gotowy Kantor na poziomie 13+ w kopii zamku z chwili startu (`private.bank_percent`)
  v_bank := a.defender_id is not null and jsonb_typeof(a.castle_snapshot) = 'object'
    and private.bank_percent(a.castle_snapshot) > 0;
  v_guard := private.attack_protected_percent(a);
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
    -- przebieg 1: limit z PROTECTED_PERCENT = 50 bez Banku sprawdza łup z telefonu (starszy klient nie zna ochrony z G11
    -- i Magazynu kazamatowego ani Banku, a ochrony za reklamę atakujący nie widzi); przebieg 2: ochrona zapasów obrońcy
    -- (`private.attack_protected_percent`) i Bank obrońcy (#1041, złoto BANK_GOLD_LOOT_PERCENT = 90) liczą go jeszcze raz
    -- i przycinają
    for v_pass in 1 .. (case when v_guard > 50 or (i = 3 and v_bank) then 2 else 1 end) loop
      v_protected := case when v_pass = 2 then v_guard else 50 end;
      -- PROTECTED_PERCENT = 50, LOOT_PERCENT = 20; dzielenie całkowite jak BattleResult.compute_loot
      v_cap := v_stash * (100 - v_protected) / 100 * 20 / 100 * v_loot_pct / 100;
      -- Bank obrońcy (#1041): złoto ×90% przed perkami i doktryną atakującego; dzielenie całkowite jak
      -- BattleResult.compute_player_loot
      if v_pass = 2 and i = 3 and v_bank then
        v_cap := v_cap * 90 / 100;
      end if;
      -- Łupieżca (#32): LOOTER_LOOT_PERCENT = 115 tylko przy ataku na gracza, z perkiem zapisanym przy
      -- zatwierdzeniu planu (attacks.attacker_ruler_perk); dzielenie całkowite jak RulerPerks.pvp_loot
      if a.defender_id is not null and a.attacker_ruler_perk in (1, 8, 14, 18) then
        v_cap := v_cap * 115 / 100;
      end if;
      -- Wódz (#872): WODZ_LOOT_PERCENT = 90 tylko przy ataku na gracza (po Łupieżcy, przed Kupiecką), z władcą zapisanym
      -- przy starcie (attacks.attacker_ruler); dzielenie całkowite jak Rulers.pvp_loot
      if a.defender_id is not null and a.attacker_ruler = 'wodz' then
        v_cap := v_cap * 90 / 100;
      end if;
      -- Kupiec (#39): MERCHANT = 10, MERCHANT_GOLD_PERCENT = 110 złota z zamku-bota (przed Kupiecką); jak RulerPerks.reward_gold
      if a.defender_id is null and i = 3 and a.attacker_ruler_perk in (10, 16, 20) then
        v_cap := v_cap * 110 / 100;
      end if;
      -- Kupiecka (#107): MERCHANT_LOOT_PERCENT z ataku na gracza (po Łupieżcy) i MERCHANT_GOLD_PERCENT złota z zamku-bota,
      -- z doktryną zapisaną przy zatwierdzeniu planu (attacks.attacker_doctrine); dzielenie całkowite jak CastleDoctrine
      if a.attacker_doctrine = 2 and a.defender_id is not null then
        v_cap := v_cap * 115 / 100;
      elsif a.attacker_doctrine = 2 and i = 3 then
        v_cap := v_cap * 110 / 100;
      end if;
      if v_pass = 1 and x > v_cap then
        raise exception 'loot_too_high' using errcode = 'P0001';
      elsif v_pass = 2 then
        -- atakujący nie widzi ochrony, a starszy klient nie zna Banku, więc łup z telefonu serwer przycina, a nie odrzuca
        x := least(x, v_cap);
      end if;
    end loop;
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

  -- #691 (ADR 0070): survivors od klienta mają pełny stan rezerw, które nie weszły, więc sama suma pozwoliłaby
  -- zmienionemu klientowi unieść łup rezerwami spoza pola. Naraz na polu jest najwyżej limit epoki oddziałów, a uczciwy
  -- oddział 1. fali, który zginął, ma 0, więc capacity liczy limit oddziałów o największym udźwigu
  -- (`private.attack_field_capacity`), czyli najwyżej tyle, ile atak bez rezerw. Łup ponad to serwer przycina
  -- (jak `private.attack_loot`), a nie odrzuca: oddział wycofany z pola żyje i jego miejsce zajmuje rezerwa, więc
  -- uczciwy klient rzadko może policzyć więcej. Atak bez fal (attacker_front is null) bez zmian.
  if a.attacker_front is not null then
    v_field_cap := private.attack_field_capacity(a, p_survivors);
    if v_sum > v_field_cap then
      for i in 1 .. 4 loop
        v_loot[i] := (v_loot[i]::bigint * v_field_cap / v_sum)::integer;
      end loop;
      v_sum := v_loot[1]::bigint + v_loot[2] + v_loot[3] + v_loot[4];
    end if;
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

  -- SHIELD_PERCENT = 30, SHIELD_HOURS = 8, z Niezłomnym obrońcy 12 h (`private.defense_shield_hours`)
  if a.defender_id is not null and v_percent >= 30 then
    insert into public.shields as s (player_id, until)
    values (a.defender_id, now() + make_interval(hours => private.defense_shield_hours(a.defender_id)))
    on conflict (player_id) do update set until = greatest(s.until, excluded.until);
  end if;
  if a.defender_id is not null then
    select s.until into v_shield from public.shields s where s.player_id = a.defender_id;
  end if;

  return query select 'finished'::text, p_result, v_loot, v_shield;
end;
$$;
revoke all on function public.end_attack(uuid, uuid, jsonb, jsonb, jsonb) from public, anon, authenticated;
grant execute on function public.end_attack(uuid, uuid, jsonb, jsonb, jsonb) to service_role;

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
  -- ochrona zapasów obrońcy w % (#609, #1086, ADR 0233), jak w end_attack
  v_guard integer := private.attack_protected_percent(a);
  v_stash bigint;
  v_squad jsonb;
  v_alive bigint;
  -- REPEAT_PERCENT = 50: zamek-bot zdobyty już wcześniej (BattleResult.compute_loot, BotRoster.is_beaten)
  v_repeat boolean := a.defender_id is null
    and coalesce((select p.bots_beaten from public.players p where p.id = a.attacker_id), 0) > a.bot_idx;
  -- Bank obrońcy (#1041, ADR 0148): gotowy Kantor na poziomie 13+ w kopii zamku z chwili startu, jak w end_attack
  v_bank boolean := a.defender_id is not null and jsonb_typeof(a.castle_snapshot) = 'object'
    and private.bank_percent(a.castle_snapshot) > 0;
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
    -- PROTECTED_PERCENT = 50 albo większa ochrona zapasów obrońcy (`private.attack_protected_percent`)
    v_loot[i + 1] := v_stash * (100 - v_guard) / 100 * 20 / 100 * v_pct / 100;
    if v_repeat then
      v_loot[i + 1] := v_loot[i + 1] * 50 / 100;
    end if;
    -- Bank obrońcy (#1041): BANK_GOLD_LOOT_PERCENT = 90 złota, przed perkami i doktryną atakującego (jak w end_attack)
    if i = 3 and v_bank then
      v_loot[i + 1] := v_loot[i + 1] * 90 / 100;
    end if;
    -- Łupieżca (#32) tylko przy ataku na gracza
    if a.defender_id is not null and a.attacker_ruler_perk in (1, 8, 14, 18) then
      v_loot[i + 1] := v_loot[i + 1] * 115 / 100;
    end if;
    -- Wódz (#872): jak w end_attack
    if a.defender_id is not null and a.attacker_ruler = 'wodz' then
      v_loot[i + 1] := v_loot[i + 1] * 90 / 100;
    end if;
    -- Kupiec (#39): jak w end_attack
    if a.defender_id is null and i = 3 and a.attacker_ruler_perk in (10, 16, 20) then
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
  -- #691 (ADR 0070): łup unoszą tylko oddziały, które weszły do bitwy (`fielded` z wyniku workera); rezerwa, która
  -- nie weszła, ma pełny stan w survivors (bez strat), ale nie dokłada capacity. Atak z falami bez `fielded` (wynik
  -- starszego packa) liczy najwyżej limit epoki oddziałów jak end_attack, a nie całą armię (review PR #722).
  if a.attacker_front is not null and private.json_int(a.verified_result -> 'fielded', 0, 2147483647) is null then
    v_capacity := private.attack_field_capacity(a, p_survivors);
  else
    for i in 0 .. least(jsonb_array_length(a.attacker_army),
        coalesce(private.json_int(a.verified_result -> 'fielded', 0, 2147483647),
          jsonb_array_length(a.attacker_army))) - 1 loop
      v_squad := a.attacker_army -> i;
      v_alive := least(greatest(coalesce(private.json_int(p_survivors -> i, 0, 2147483647), 0), 0),
        coalesce(private.json_int(v_squad -> 1, 0, 10), 0));
      v_capacity := v_capacity + v_alive * private.unit_carry(private.json_int(v_squad -> 0, 0, 1000)::integer);
    end loop;
    -- #1377: dołączone wozy (w gałęzi wyżej liczy je attack_field_capacity)
    v_capacity := v_capacity + coalesce(a.attacker_wagons, 0) * private.unit_carry(15);
  end if;
  if v_total > v_capacity then
    for i in 1 .. 4 loop
      v_loot[i] := v_loot[i] * v_capacity / v_total;
    end loop;
  end if;
  return v_loot::integer[];
end;
$$;
revoke all on function private.attack_loot(public.attacks, boolean, bigint, jsonb) from public, anon, authenticated;

-- Start ataku z wozami. Nowy parametr to nowa sygnatura, więc stare funkcje znikają.
drop function public.begin_bot_attack(uuid, smallint, jsonb, bigint, jsonb, integer, integer, smallint, smallint, smallint[], boolean);
drop function public.begin_attack(uuid, uuid, smallint, jsonb, bigint, smallint, uuid, smallint[], boolean);
create function public.begin_attack(p_attacker uuid, p_defender uuid, p_bot smallint, p_army jsonb,
  p_battle_seed bigint, p_front smallint default null, p_revenge uuid default null,
  p_waves smallint[] default null, p_tent boolean default false, p_wagons smallint default 0)
returns table (
  attack_id uuid,
  map_seed bigint,
  battle_seed bigint,
  castle jsonb,
  defense jsonb,
  front smallint,
  squad_limit smallint,
  waves smallint[]
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_age smallint;
  v_beaten smallint;
  v_bot_age smallint;
  v_own jsonb;
  d_age smallint;
  v_seed bigint;
  v_castle jsonb;
  v_defense jsonb;
  v_id uuid;
  e jsonb;
  u bigint;
  n bigint;
  want integer[];
  have integer[];
  v_units integer;
  v_upkeep integer;
  v_garrison bigint[];
  v_paid integer;
  d_paid integer;
  v_limit smallint;
  v_squads integer;
begin
  if p_attacker is null or (p_defender is null) = (p_bot is null) then
    raise exception 'bad_target' using errcode = 'P0001';
  end if;
  if p_defender = p_attacker then
    raise exception 'self_attack' using errcode = 'P0001';
  end if;
  -- #41 (ADR 0105): Odwet tylko na gracza
  if p_revenge is not null and p_defender is null then
    raise exception 'bad_target' using errcode = 'P0001';
  end if;
  if p_battle_seed is null or p_battle_seed < 0 or p_battle_seed > 2147483647 then
    raise exception 'bad_seed' using errcode = 'P0001';
  end if;

  -- blokada wierszy graczy w stałej kolejności: równoległe starty tego samego atakującego albo na
  -- tego samego obrońcę idą po kolei, a wzajemny atak dwóch graczy się nie zakleszczy
  perform 1 from public.players p
  where p.id = p_attacker or p.id = p_defender
  order by p.id
  for update;

  select p.age, p.bots_beaten into v_age, v_beaten from public.players p where p.id = p_attacker;
  if not found then
    raise exception 'attacker_not_found' using errcode = 'P0001';
  end if;
  -- #1377 (ADR 0245): najwyżej 5 wozów w epoce I i o 1 więcej w każdej następnej (RecruitmentConfig.wagon_limit)
  if coalesce(p_wagons, 0) not between 0 and least(5 + greatest(v_age, 0), 10) then
    raise exception 'bad_wagons' using errcode = 'P0001';
  end if;
  -- #41 (ADR 0105): Odwet na napastnika z ataku p_revenge; po blokadzie wiersza atakującego, więc dwa równoległe
  -- starty Odwetu tego samego gracza nie przejdą obok limitu raz na 24 h
  if p_revenge is not null and private.revenge_target(p_attacker, p_revenge) is distinct from p_defender then
    raise exception 'bad_target' using errcode = 'P0001';
  end if;
  select c.data, c.ruler_perk_paid into v_own, v_paid from public.castles c where c.player_id = p_attacker;
  if not found then
    raise exception 'attacker_no_castle' using errcode = 'P0001';
  end if;
  -- #274: zamek z surowcami spoza limitów (zapis sprzed tej migracji) nie wchodzi do PvP. Nic nie przycinamy:
  -- gracz poprawia zamek zwykłym zapisem z gry, który przechodzi przez wyzwalacz castles_resources.
  if private.castle_resources_problem(p_attacker, v_own, v_paid) is not null then
    raise exception 'castle_invalid' using errcode = 'P0001';
  end if;

  -- limit sprawdzany przed zapisem; START_LIMIT = 10
  if (select count(*) from public.attacks a
      where a.attacker_id = p_attacker and a.started_at > now() - interval '10 minutes') >= 10 then
    raise exception 'rate_limited' using errcode = 'P0001';
  end if;

  -- armia: [[rodzaj, liczba], ...] w kolejności wejścia; limit oddziałów fali z epoki i U12 (#794), SQUAD_SIZE = 10.
  -- #691 (ADR 0070): z samym `p_front` armia ma najwyżej 2 fale, 1. fala to `p_front` pierwszych oddziałów
  -- (1..limit epoki), a 2. fala reszta (do limitu epoki). Bez `p_front` (starszy klient) cała armia w limicie epoki.
  -- #1147 (ADR 0172): przy 3 i ATTACK_WAVES = 4 falach `p_waves` to liczby oddziałów w falach: każda 1..limit epoki,
  -- pierwsza równa `p_front`, a razem cała armia.
  if p_army is null or jsonb_typeof(p_army) <> 'array' then
    raise exception 'bad_army' using errcode = 'P0001';
  end if;
  v_limit := private.attack_squad_limit(v_age, v_own);
  v_squads := jsonb_array_length(p_army);
  -- #1343 (ADR 0234): w każdej fali do limitu epoki dochodzi najwyżej 4 pomocników (MAX_WAVE_HELPERS), każdy zaraz za
  -- swoim oddziałem; dokładnie sprawdza to niżej private.army_layout_ok
  if v_squads < 1 or (p_front is null and v_squads > v_limit + 4)
      or (p_front is not null and (p_front < 1 or p_front > v_limit + 4 or p_front > v_squads
        or (p_waves is null and v_squads - p_front > v_limit + 4))) then
    raise exception 'bad_army' using errcode = 'P0001';
  end if;
  if p_waves is not null and (p_front is null or array_ndims(p_waves) is distinct from 1
      or array_length(p_waves, 1) not between 3 and 4 or p_waves[1] is distinct from p_front
      or exists (select 1 from unnest(p_waves) as w(size) where w.size is null or w.size < 1 or w.size > v_limit + 4)
      or (select sum(w.size) from unnest(p_waves) as w(size)) is distinct from v_squads::bigint) then
    raise exception 'bad_army' using errcode = 'P0001';
  end if;
  -- wersji symulacji jeszcze nie ma, więc przechodzi układ nowy albo starszej gry; właściwy sprawdza attacks_check_helpers
  if not private.army_layout_ok(p_army, private.army_wave_sizes(v_squads, p_front, p_waves), v_limit, null) then
    raise exception 'bad_army' using errcode = 'P0001';
  end if;
  want := array_fill(0, array[private.unit_count()]);
  have := array_fill(0, array[private.unit_count()]);
  for e in select x.value from jsonb_array_elements(p_army) as x loop
    if jsonb_typeof(e) <> 'array' or jsonb_array_length(e) <> 2 then
      raise exception 'bad_army' using errcode = 'P0001';
    end if;
    u := private.json_int(e -> 0, 0, private.unit_count() - 1);
    n := private.json_int(e -> 1, 1, 10);
    -- #642: namiot medyka (MEDIC_TENT = 51) nie wchodzi do armii, jedzie przez `p_tent`
    -- #1377: wozy (WAGON = 15) jadą przez `p_wagons`; jako oddział wysyła je tylko starsza gra, nigdy razem
    if u is null or n is null or u = 51 or (u = 15 and coalesce(p_wagons, 0) > 0) then
      raise exception 'bad_army' using errcode = 'P0001';
    end if;
    want[u + 1] := want[u + 1] + n;
  end loop;
  -- #1377: dołączone wozy muszą stać w zamku, zajmują miejsca w armii i jedzą jak oddział
  want[16] := want[16] + coalesce(p_wagons, 0);
  -- #81: garnizon Dworu nie idzie do ataku. Oddziały z zadaniem obrony GARRISON = 6 w zapisie zamku
  -- (`defense.orders` = [[id oddziału, zadanie, x, y, trasa], ...], DefensePlan.to_dict) nie liczą się
  -- do wojska, którym atakujący może zaatakować. Zły wpis to brak garnizonu (jak w DefensePlan.from_dict).
  select coalesce(array_agg(private.json_int(o.value -> 0, 1, 2147483647)), '{}'::bigint[]) into v_garrison
  from jsonb_array_elements(
      case when jsonb_typeof(v_own -> 'defense' -> 'orders') = 'array'
        then v_own -> 'defense' -> 'orders' else '[]'::jsonb end) as o
  -- `case`, bo `and` w SQL nie gwarantuje kolejności, a jsonb_array_length na skalarze rzuca błąd
  where case when jsonb_typeof(o.value) <> 'array' then false
      when jsonb_array_length(o.value) < 4 then false
      else private.json_int(o.value -> 1, 0, 100) = 6
        and private.json_int(o.value -> 0, 1, 2147483647) is not null end;
  -- oddziały w zapisie zamku: [id, rodzaj, liczba]; złe wpisy się nie liczą, garnizon też nie
  for e in select x.value from jsonb_array_elements(
      case when jsonb_typeof(v_own -> 'recruitment' -> 'squads') = 'array'
        then v_own -> 'recruitment' -> 'squads' else '[]'::jsonb end) as x loop
    if jsonb_typeof(e) = 'array' and jsonb_array_length(e) >= 3
        and coalesce(private.json_int(e -> 0, 1, 2147483647) <> all (v_garrison), true) then
      u := private.json_int(e -> 1, 0, private.unit_count() - 1);
      n := private.json_int(e -> 2, 0, 10);
      if u is not null and n is not null then
        have[u + 1] := have[u + 1] + n;
      end if;
    end if;
  end loop;
  for i in 1 .. private.unit_count() loop
    if want[i] > have[i] then
      raise exception 'army_not_owned' using errcode = 'P0001';
    end if;
  end loop;

  -- #249: limit miejsc i utrzymania z kopii zamku atakującego na serwerze (#691: suma wszystkich fal) (Recruitment.army_limit,
  -- Recruitment.upkeep_limit). Liczy się armia z żądania, nie cały zamek: po rozbiórce Koszar albo
  -- Rybaka zamek może chwilowo mieć więcej wojska, niż utrzyma, a do ataku idzie tylko tyle, ile się mieści.
  v_units := 0;
  v_upkeep := 0;
  for i in 1 .. private.unit_count() loop
    v_units := v_units + want[i];
    v_upkeep := v_upkeep + want[i] * private.unit_upkeep(i - 1);
  end loop;
  if v_units > private.army_limit(v_own) then
    raise exception 'army_over_limit' using errcode = 'P0001';
  end if;
  if v_upkeep > private.food_production(v_own) then
    raise exception 'army_over_upkeep' using errcode = 'P0001';
  end if;

  -- wygasłe ataki w toku zwalniają cele (ATTACK_TIMEOUT = 10 minut), a nowy start atakującego
  -- porzuca jego poprzedni atak
  update public.attacks a set status = 'abandoned'
  where a.status = 'started'
    and (a.started_at < now() - interval '10 minutes' or a.attacker_id = p_attacker);

  if p_bot is not null then
    -- #386: zamki-boty po kolei (BotRoster.is_unlocked); postęp tylko z serwera (ADR 0015)
    -- #608 (ADR 0082): i nie z epoki wyższej niż gracza (BotRoster.last_visible), także przez API
    select b.map_seed, b.age into v_seed, v_bot_age from public.bot_castles b where b.idx = p_bot;
    if p_bot > v_beaten or v_bot_age > v_age then
      raise exception 'bot_locked' using errcode = 'P0001';
    end if;
    if v_seed is null then
      raise exception 'target_not_found' using errcode = 'P0001';
    end if;
  else
    select p.age into d_age from public.players p where p.id = p_defender;
    select c.map_seed, c.data, c.ruler_perk_paid into v_seed, v_castle, d_paid from public.castles c
    where c.player_id = p_defender
      and char_length(coalesce(c.data -> 'profile' ->> 'castle_name', '')) > 0;
    if d_age is null or v_seed is null then
      raise exception 'target_not_found' using errcode = 'P0001';
    end if;
    -- #274: obrońca z nierealnym zapisem nie jest celem, a kopia zamku do bitwy ma już łup z wcześniejszych
    -- ataków, którego telefon obrońcy jeszcze nie scalił (castle_loot_pending): nie da się złupić dwa razy
    -- tych samych zapasów
    if private.castle_resources_problem(p_defender, v_castle, d_paid) is not null then
      raise exception 'target_not_found' using errcode = 'P0001';
    end if;
    v_castle := private.castle_with_pending(p_defender, v_castle);
    -- #41 (ADR 0105): Odwet omija tarczę i zasięg Elo, ale nie epokę; złota nie daje, więc kopia zamku do bitwy
    -- ma 0 złota (łup liczony z kopii w end_attack, attack_loot i na telefonie daje wtedy 0 złota)
    if p_revenge is null
        and exists (select 1 from public.shields s where s.player_id = p_defender and s.until > now()) then
      raise exception 'target_shielded' using errcode = 'P0001';
    end if;
    -- #383: tylko ta sama epoka (ADR 0010)
    -- #1185 (ADR 0181): cel nie za słaby i w zasięgu doboru (private.match_open), ta sama reguła co w match_targets
    if d_age <> v_age or (p_revenge is null and not private.match_open(p_attacker, p_defender)) then
      raise exception 'target_out_of_range' using errcode = 'P0001';
    end if;
    if p_revenge is not null and jsonb_typeof(v_castle -> 'economy' -> 'amounts') = 'array'
        and jsonb_array_length(v_castle -> 'economy' -> 'amounts') >= 4 then
      v_castle := jsonb_set(v_castle, '{economy,amounts,3}', '0'::jsonb);
    end if;
    if exists (select 1 from public.attacks a
        where a.attacker_id = p_attacker and a.defender_id = p_defender
          and a.started_at > now() - interval '24 hours') then
      raise exception 'target_recent' using errcode = 'P0001';
    end if;
    -- #284: atak w weryfikacji (enforce) blokuje cel jak atak w toku, aż wejdą jego skutki
    if exists (select 1 from public.attacks a where a.defender_id = p_defender
        and (a.status = 'started' or (a.verification = 'pending' and a.outcome_applied_at is null))) then
      raise exception 'target_busy' using errcode = 'P0001';
    end if;
    select coalesce((select d.data from public.defense_layouts d where d.player_id = p_defender),
      '{}'::jsonb) into v_defense;
    -- #421 (ADR 0020): do ataku tylko obrona taka jak w zamku i w regułach kształtu; bez cichej podmiany
    if v_defense is distinct from coalesce(v_castle -> 'defense', '{}'::jsonb)
        or private.defense_problem(v_castle) is not null then
      raise exception 'defense_invalid' using errcode = 'P0001';
    end if;
  end if;

  -- #691: fale ataku zostają przy ataku (bitwa, powtórka i worker liczą z nich rezerwy)
  insert into public.attacks (attacker_id, defender_id, bot_idx, map_seed, battle_seed, attacker_army,
    defense_snapshot, castle_snapshot, attacker_front, attacker_squad_limit, revenge_of,
    attacker_waves, attacker_tent, attacker_wagons)
  values (p_attacker, p_defender, p_bot, v_seed, p_battle_seed, p_army, v_defense, v_castle, p_front,
    case when p_front is not null then v_limit end, p_revenge, p_waves,
    -- #642: wolny namiot w zamku sprawdza i zapisuje wyzwalacz attacks_attacker_tent
    coalesce(p_tent, false),
    -- #1377: wolne wozy i ich oddziały zapisuje wyzwalacz attacks_attacker_wagons
    coalesce(p_wagons, 0))
  returning id into v_id;

  return query select v_id, v_seed, p_battle_seed, v_castle, v_defense, p_front,
    case when p_front is not null then v_limit end, p_waves;
end;
$$;
comment on function public.begin_attack(uuid, uuid, smallint, jsonb, bigint, smallint, uuid, smallint[], boolean, smallint) is
  'Start ataku (#25, #249, #81, #274, #383, #386, #691, #608, #811, #41): zamek-bot tylko odblokowany (bot_idx <= players.bots_beaten) i nie z epoki wyższej niż atakujący (ADR 0082), cel-gracz z tej samej epoki i w zasięgu doboru (private.match_open: co najmniej 10% siły atakującego, Elo ±100, a gdy takich celów jest mniej niż 3, do trzeciego o najbliższej sile, jak match_targets, ADR 0181), limit 10 startów na 10 minut, zamek atakującego i obrońcy w limitach surowców (#274), obrona celu równa obronie z zamku (#421), armia z zamku atakującego bez garnizonu Dworu w limicie miejsc i utrzymania żywności, w limicie oddziałów z private.attack_squad_limit (epoka i Ordre de bataille U12, #794) albo w dwóch falach po ten limit (p_front, #691), a z p_waves w 3 albo 4 (#1147), pomocnicy poza limitem oddziałów, najwyżej 4 na falę (w tym 2 Doboszów) i każdy zaraz za swoim oddziałem (#1091, #1343), cel bez tarczy (Odwet p_revenge: mimo tarczy i Elo, kopia zamku z 0 złota, #41), bez innego ataku w toku i bez ataku w weryfikacji (#284); zwraca seedy, kopię zamku z czekającym łupem, obronę i fale. Z p_tent z atakiem jedzie wolny namiot medyka z zamku (#642). Z p_wagons z atakiem jadą wozy taborowe z zamku, najwyżej 5 w epoce I i 10 w VI (#1377). Tylko dla service_role (Edge Function start_attack).';
revoke all on function public.begin_attack(uuid, uuid, smallint, jsonb, bigint, smallint, uuid, smallint[], boolean, smallint) from public, anon, authenticated;
grant execute on function public.begin_attack(uuid, uuid, smallint, jsonb, bigint, smallint, uuid, smallint[], boolean, smallint) to service_role;

create function public.begin_bot_attack(p_attacker uuid, p_bot smallint, p_army jsonb, p_battle_seed bigint,
  p_plan jsonb, p_general integer, p_sim_version integer, p_front smallint default null, p_side smallint default null,
  p_waves smallint[] default null, p_tent boolean default false, p_wagons smallint default 0)
returns table (
  attack_id uuid,
  map_seed bigint,
  battle_seed bigint,
  plan jsonb,
  techs text[],
  general jsonb,
  ruler_perk smallint,
  server_losses boolean,
  doctrine smallint,
  front smallint,
  squad_limit smallint,
  side smallint,
  waves smallint[]
)
language plpgsql
volatile
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_id uuid;
  v_seed bigint;
  v_battle bigint;
  v_front smallint;
  v_limit smallint;
begin
  if p_bot is null then
    raise exception 'bad_target' using errcode = 'P0001';
  end if;
  -- zakres strony przed startem: zła strona niczego nie zapisuje
  if p_side is not null and (p_side < 0 or p_side > 3) then
    raise exception 'bad_side' using errcode = 'P0001';
  end if;
  select b.attack_id, b.map_seed, b.battle_seed, b.front, b.squad_limit into v_id, v_seed, v_battle, v_front, v_limit
  from public.begin_attack(p_attacker, null, p_bot, p_army, p_battle_seed, p_front, null, p_waves, p_tent,
    p_wagons) b;
  return query select v_id, v_seed, v_battle, l.plan, l.techs, l.general, l.ruler_perk, l.server_losses,
    l.doctrine, v_front, v_limit, l.side, p_waves
  from public.launch_attack(p_attacker, v_id, p_plan, p_general, p_sim_version, p_side) l;
end;
$$;
comment on function public.begin_bot_attack(uuid, smallint, jsonb, bigint, jsonb, integer, integer, smallint, smallint, smallint[], boolean, smallint) is
  'Start ataku na zamek-bota z zatwierdzonym planem (#413, ADR 0016): begin_attack (z falami, #691) i launch_attack w jednej transakcji; zwraca seedy oraz plan, badania, generała, perk, server_losses (#427), doktrynę (#107), fale (z p_waves 3 albo 4, #1147) i stronę startu (#601, na bocie każda) z serwera do bitwy i weryfikacji. Z p_tent z atakiem jedzie wolny namiot medyka z zamku (#642). Z p_wagons z atakiem jadą wozy taborowe z zamku, najwyżej 5 w epoce I i 10 w VI (#1377). Tylko dla service_role (Edge Function start_attack).';
revoke all on function public.begin_bot_attack(uuid, smallint, jsonb, bigint, jsonb, integer, integer, smallint, smallint, smallint[], boolean, smallint) from public, anon, authenticated;
grant execute on function public.begin_bot_attack(uuid, smallint, jsonb, bigint, jsonb, integer, integer, smallint, smallint, smallint[], boolean, smallint) to service_role;
