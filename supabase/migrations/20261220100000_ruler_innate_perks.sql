-- #872 (ADR 0096, 0112): perki wrodzone władców sezonowych w grze. Liczby jak w `Rulers` (scripts/world/rulers.gd):
-- - Wojewoda: szkolenie jednostek 80% czasu (`private.train_plan`), utrzymanie armii w ataku 115% w górę (wyzwalacz
--   `attacks_rulers` przy starcie ataku, po sprawdzeniu w begin_attack).
-- - Starosta: +15 punktów procentowych do drewna i kamienia w limicie produkcji (`private.production_max`), -10 morale
--   załogi w bitwie (liczy bitwa).
-- - Komes: pułapki 120% w bitwie i budowa Gospodarki 110% czasu (wolniej, więc serwer tego nie sprawdza).
-- - Wódz: +10 morale ataku w bitwie, łup z PvP 90% po Łupieżcy (`public.end_attack`, `private.attack_loot`).
-- Władców ataku serwer zapisuje przy starcie (`attacks.attacker_ruler`, `attacks.defender_ruler`) z wyboru na sezon
-- zamku (`private.player_ruler`), a oddaje je w start_attack, launch_attack, attack_replay (Edge Functions czytają kolumny)
-- i w jobie workera (`private.claim_verification`). Atak sprzed migracji ma null i liczy się jak dotąd. Władcę zamku
-- w limitach zapisu (produkcja, szkolenie) serwer czyta z `profile.ruler` nowego zapisu: wyzwalacz `castles_check_ruler`
-- (`*_season_rulers.sql`) odrzuca zapis gracza z władcą innym niż jego wybór na sezon.
-- Nowych danych o graczu nie ma (władca to wybór w grze, nie dana osobowa); kolumny ataku kasują się z atakiem.
-- Gracz nie czyta nowych kolumn (attacks ma uprawnienia na kolumnach). Każda funkcja niżej to najnowsza wersja.
-- Migrację wgrywa się PRZED wydaniem klienta z #872: starszy klient po migracji gra dalej, a jego bitwy liczą się bez
-- perków wrodzonych w starszym packu weryfikacji (ADR 0008).
-- pgTAP: `supabase/tests/database/ruler_innate_test.sql`.

-- Władca sezonowy z perkiem z zapisu zamku (`profile.ruler`) albo null (Kasztelan, brak, nieznany).
create function private.castle_ruler(p_data jsonb)
returns text
language sql
immutable
set search_path = ''
as $$
  select case when jsonb_typeof(p_data -> 'profile') = 'object'
      and (p_data -> 'profile' ->> 'ruler') = any (array['wojewoda', 'starosta', 'komes', 'wodz'])
    then p_data -> 'profile' ->> 'ruler' end
$$;
revoke all on function private.castle_ruler(jsonb) from public, anon, authenticated;
grant execute on function private.castle_ruler(jsonb) to service_role;

-- Władca sezonowy gracza z perkiem na sezon jego zamku albo null.
create function private.season_ruler_of(p_player uuid)
returns text
language sql
stable
set search_path = ''
as $$
  select nullif(private.player_ruler(p.id, p.castle_season), 'kasztelan')
  from public.players p where p.id = p_player and p.castle_season is not null
$$;
revoke all on function private.season_ruler_of(uuid) from public, anon, authenticated;
grant execute on function private.season_ruler_of(uuid) to service_role;

alter table public.attacks
  add column attacker_ruler text check (attacker_ruler in ('wojewoda', 'starosta', 'komes', 'wodz')),
  add column defender_ruler text check (defender_ruler in ('wojewoda', 'starosta', 'komes', 'wodz'));
comment on column public.attacks.attacker_ruler is
  'Władca sezonowy atakującego z chwili startu (#872); null: Kasztelan albo atak sprzed #872.';
comment on column public.attacks.defender_ruler is
  'Władca sezonowy obrońcy-gracza z chwili startu (#872); null: Kasztelan, zamek-bot albo atak sprzed #872.';

-- Przy starcie ataku: władcy z wyboru na sezon i utrzymanie armii z Wojewodą (UPKEEP_PERCENT = 115, w górę, jak
-- Rulers.upkeep). begin_attack sprawdził już zwykłe utrzymanie, więc tu tylko surowsze.
create function private.attacks_rulers()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_upkeep bigint := 0;
  e jsonb;
begin
  new.attacker_ruler := private.season_ruler_of(new.attacker_id);
  new.defender_ruler := case when new.defender_id is not null then private.season_ruler_of(new.defender_id) end;
  if new.attacker_ruler = 'wojewoda' and jsonb_typeof(new.attacker_army) = 'array' then
    for e in select x.value from jsonb_array_elements(new.attacker_army) as x loop
      v_upkeep := v_upkeep + coalesce(private.json_int(e -> 1, 0, 10), 0)
        * private.unit_upkeep(coalesce(private.json_int(e -> 0, 0, private.unit_count() - 1), 0)::integer);
    end loop;
    if (v_upkeep * 115 + 99) / 100 > private.food_production(
        (select c.data from public.castles c where c.player_id = new.attacker_id)) then
      raise exception 'army_over_upkeep' using errcode = 'P0001';
    end if;
  end if;
  return new;
end;
$$;
comment on function private.attacks_rulers() is
  'Władcy (#872): zapisuje w ataku władców sezonowych obu stron i sprawdza utrzymanie armii z Wojewodą.';
revoke all on function private.attacks_rulers() from public, anon, authenticated;

create trigger attacks_rulers
  before insert on public.attacks
  for each row execute function private.attacks_rulers();

-- Limit łupu z PvP z Wodzem (#872). Reszta jak w `*_attack_waves.sql`.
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
    -- Wódz (#872): WODZ_LOOT_PERCENT = 90 tylko przy ataku na gracza (po Łupieżcy, przed Kupiecką), z władcą zapisanym
    -- przy starcie (attacks.attacker_ruler); dzielenie całkowite jak Rulers.pvp_loot
    if a.defender_id is not null and a.attacker_ruler = 'wodz' then
      v_cap := v_cap * 90 / 100;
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

revoke all on function public.end_attack(uuid, uuid, jsonb, jsonb, jsonb) from public, anon, authenticated;
grant execute on function public.end_attack(uuid, uuid, jsonb, jsonb, jsonb) to service_role;

-- Łup z wyniku workera z Wodzem (#872). Reszta jak w `*_attack_waves.sql`.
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
    -- Wódz (#872): jak w end_attack
    if a.defender_id is not null and a.attacker_ruler = 'wodz' then
      v_loot[i + 1] := v_loot[i + 1] * 90 / 100;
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

-- Job workera z władcami (#872). Reszta jak w `*_second_attack_start.sql`.
create or replace function private.claim_verification(p_worker text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  q private.attack_verifications%rowtype;
  a public.attacks%rowtype;
begin
  if p_worker is null or p_worker !~ '^[A-Za-z0-9_.-]{1,64}$' then
    raise exception 'bad_worker' using errcode = 'P0001';
  end if;

  -- #425: wygasłe ataki w toku (jak w begin_attack); te z planem trafiają przy tym do kolejki
  update public.attacks t set status = 'abandoned'
  where t.status = 'started' and t.started_at < now() - interval '10 minutes';

  with dead as (
    select v.attack_id from private.attack_verifications v
    where v.attempts >= 3 and v.leased_until <= now()
    for update skip locked
  ), gone as (
    delete from private.attack_verifications v using dead where v.attack_id = dead.attack_id
    returning v.attack_id
  )
  update public.attacks t set verification = 'failed', verified_at = now()
  from gone where t.id = gone.attack_id and t.verification = 'pending';

  -- #413 (ADR 0016): najpierw PvP (w enforce atak blokuje cel), potem zamki-boty; w każdej grupie FIFO
  select v.* into q from private.attack_verifications v
  join public.attacks t on t.id = v.attack_id
  where v.attempts < 3 and (v.leased_until is null or v.leased_until <= now()) and v.not_before <= now()
  order by (t.defender_id is null), v.created_at, v.attack_id
  limit 1
  for update of v skip locked;
  if not found then
    return null;
  end if;

  update private.attack_verifications v set
    attempts = v.attempts + 1,
    leased_until = now() + interval '5 minutes',
    leased_by = p_worker,
    -- poprzedni lease wygasł bez wyniku (timeout, crash albo błąd Godota po stronie workera)
    last_error = case when v.attempts > 0 then 'lease_expired' else v.last_error end
  where v.attack_id = q.attack_id;

  select * into a from public.attacks t where t.id = q.attack_id;
  return jsonb_build_object(
    'attack_id', a.id, 'id', a.id, 'sim_version', a.sim_version, 'bot_idx', a.bot_idx,
    'map_seed', a.map_seed, 'battle_seed', a.battle_seed,
    'castle', coalesce(a.castle_snapshot - 'scout', '{}'::jsonb), 'defense', coalesce(a.defense_snapshot, '{}'::jsonb),
    'army', a.attacker_army, 'plan', a.orders, 'techs', to_jsonb(coalesce(a.attacker_techs, '{}')),
    'general', a.attacker_general, 'ruler_perk', coalesce(a.attacker_ruler_perk, -1::smallint),
    'doctrine', coalesce(a.attacker_doctrine, -1::smallint),
    -- #691: fale ataku (null bez rezerw: bitwa jak dotąd)
    'front', a.attacker_front, 'squad_limit', a.attacker_squad_limit,
    -- #601: strona startu (null: strona domyślna, bitwa jak dotąd)
    'side', a.attack_side,
    -- #834: drugi start (null: bez drugiego startu, bitwa jak dotąd)
    'side2', a.attack_side2,
    -- #872: władcy sezonowi z chwili startu (null: Kasztelan albo atak sprzed migracji, bitwa jak dotąd)
    'attacker_ruler', a.attacker_ruler, 'defender_ruler', a.defender_ruler);
end;
$$;

revoke all on function private.claim_verification(text) from public, anon, authenticated;
grant execute on function private.claim_verification(text) to verifier;

-- Limit produkcji ze Starostą (#872). Reszta jak w `*_mines_spy_network.sql`.
create or replace function private.production_max(p_old jsonb, p_new jsonb)
returns bigint[]
language sql
immutable
set search_path = ''
as $$
  with b as (select * from private.buildings_max(p_old, p_new)),
  raw as (
    select r, (array[20, 20, 20, 0])[r + 1] + coalesce((select sum((p.v -> 1 ->> (b.level - 1))::bigint)
        from b join jsonb_each('{"4": [0, [60, 90, 120, 160, 200, 240, 280, 330, 380, 440, 500, 570, 640, 720, 800, 890, 980, 1080, 1180, 1290]], "16": [2, [40, 60, 80, 110, 140, 170, 200, 230, 270, 310, 350, 400, 450, 510, 570, 630, 700, 770, 850, 930]], "28": [2, [60, 90, 120, 160, 200, 240, 280, 330, 380, 440, 500, 570, 640, 720, 800, 890, 980, 1080, 1180, 1290]], "30": [1, [40, 60, 80, 110, 140, 170, 200, 230, 270, 310, 350, 400, 450, 510, 570, 630, 700, 770, 850, 930]]}'::jsonb) p(k, v)
          on p.k = b.kind::text and (p.v ->> 0)::integer = r), 0) as amount
    from generate_series(0, 3) r
  ), bonus as (
    select r, coalesce((select sum((t.v ->> 1)::integer
          + 5 * (greatest(private.tech_level(p_old, t.k), private.tech_level(p_new, t.k)) - 1))
        from jsonb_each('{"G1": [0, 20], "G12": [1, 25], "G2": [2, 15]}'::jsonb) t(k, v)
        where (t.v ->> 0)::integer = r
          and greatest(private.tech_level(p_old, t.k), private.tech_level(p_new, t.k)) >= 1), 0)
      + case when private.castle_ruler_perk(p_old) in (3, 4, 10) or private.castle_ruler_perk(p_new) in (3, 4, 10)
          then 10 else 0 end
      -- Starosta (#872): STAROSTA_PRODUCTION_BONUS = 15 do drewna i kamienia, z władcy w nowym zapisie (ruler_locked
      -- odrzuca zapis z władcą innym niż wybór na sezon)
      + case when r in (0, 1) and private.castle_ruler(p_new) = 'starosta' then 15 else 0 end
      + case when r = 2 then private.mill_food_percent((select max(b.level) from b where b.kind = 32)) else 0 end as percent
    from generate_series(0, 3) r
  )
  select array(
    select raw.amount * (100 + bonus.percent) / 100
      -- HUNTER_FOOD = 2 na cykl, 6 cykli na godzinę na poziomie 1 razy LEVEL_PERCENT
      + case when raw.r = 2 then coalesce((select sum(2 * (6 * (array[100, 150, 200, 275, 350, 425, 500, 575, 650, 750, 850, 950, 1050, 1150, 1250, 1350, 1450, 1550, 1650, 1750])[b.level] / 100))
          from b where b.kind = 6), 0) else 0 end
    from raw join bonus on bonus.r = raw.r
    order by raw.r)::bigint[]
$$;

revoke all on function private.production_max(jsonb, jsonb) from public, anon, authenticated;

-- Szkolenie z Wojewodą (#872). Reszta jak w `*_castle_push_speed.sql`.
create or replace function private.train_plan(p_old jsonb, p_new jsonb)
returns table(kind bigint, need_ms numeric, head_ms numeric, missing boolean)
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_rules jsonb := private.unit_rules();
  v_old bigint[] := private.army_owned(p_old);
  v_new bigint[] := private.army_owned(p_new);
  v_n bigint;
  v_best bigint;
  v_head numeric;
  k bigint;
  -- budynki obu zapisów (id, rodzaj, poziom) i pierwsze zlecenie szkolenia w każdym budynku nowego zapisu
  v_new_id bigint[];
  v_new_kind bigint[];
  v_new_level bigint[];
  v_old_kind bigint[];
  v_old_level bigint[];
  v_order_bid bigint[];
  v_order_unit bigint[];
  -- Wojewoda (#872): WOJEWODA_TRAIN_PERCENT = 80 czasu szkolenia jednostek (Rulers.train_ms)
  v_pct integer := case when private.castle_ruler(p_new) = 'wojewoda' then 80 else 100 end;
begin
  select coalesce(array_agg(b.id), '{}'), coalesce(array_agg(b.kind), '{}'), coalesce(array_agg(b.level), '{}')
    into v_new_id, v_new_kind, v_new_level
  from private.castle_levels(p_new) b;
  select coalesce(array_agg(b.kind), '{}'), coalesce(array_agg(b.level), '{}')
    into v_old_kind, v_old_level
  from private.castle_levels(p_old) b;
  select coalesce(array_agg(f.bid), '{}'), coalesce(array_agg(f.unit), '{}') into v_order_bid, v_order_unit
  from (
    select distinct on (o.bid) o.bid, o.unit
    from (
      select private.json_int(x.e -> 'building_id', 1, 2147483647) as bid,
        private.json_int(x.e -> 'unit', 0, private.unit_count() - 1) as unit, x.ord
      from jsonb_array_elements(case when jsonb_typeof(p_new -> 'recruitment' -> 'orders') = 'array'
          then p_new -> 'recruitment' -> 'orders' else '[]' end) with ordinality as x(e, ord)
      where jsonb_typeof(x.e) = 'object'
    ) o
    where o.bid is not null
    order by o.bid, o.ord
  ) f
  where f.unit is not null;

  for k in select distinct (r ->> 2)::bigint from jsonb_array_elements(v_rules) r order by 1 loop
    select greatest(
        (select count(*) from unnest(v_new_kind, v_new_level) b(kind, level) where b.kind = k and b.level >= 1),
        (select count(*) from unnest(v_old_kind, v_old_level) b(kind, level) where b.kind = k and b.level >= 1)),
      coalesce((select max(b.level) from (select * from unnest(v_new_kind, v_new_level)
          union all select * from unnest(v_old_kind, v_old_level)) b(kind, level) where b.kind = k), 1)
    into v_n, v_best;
    need_ms := 0;
    missing := false;
    for i in 0 .. private.unit_count() - 1 loop
      if (v_rules -> i ->> 2)::bigint = k and v_new[i + 1] > v_old[i + 1] then
        missing := missing or v_n = 0;
        need_ms := need_ms + (v_new[i + 1] - v_old[i + 1]) * private.train_ms(i, v_best);
      end if;
    end loop;
    select coalesce(sum(private.train_ms(f.unit::integer, v_best)), 0) into v_head
    from unnest(v_order_bid, v_order_unit) f(bid, unit)
    join unnest(v_new_id, v_new_kind, v_new_level) b(id, kind, level) on b.id = f.bid and b.kind = k and b.level >= 1
    where (v_rules -> f.unit::integer ->> 2)::bigint = k;
    if v_n > 0 then
      need_ms := need_ms * v_pct / 100 / v_n;
      head_ms := v_head * v_pct / 100 / v_n;
    else
      head_ms := 0;
    end if;
    kind := k;
    return next;
  end loop;
end;
$$;

revoke all on function private.train_plan(jsonb, jsonb) from public, anon, authenticated;
