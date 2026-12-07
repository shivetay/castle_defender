-- Sezony i ligi na serwerze (#639, ADR 0095, ADR 0098, ADR 0099, ADR 0106).
--
-- - `public.seasons`: sezon z numerem, datami, statusem i ustawieniami (progi lig, minimum udziału, aktywność,
--   top 4, limit Elo pary, próg oznaczenia pary, miękki reset). Tworzy go admin (panel #440) przez RPC `admin_season_*`;
--   reguły akcji pilnuje wyzwalacz `seasons_guard`, więc obowiązują też przy zapisie przez REST. Każda zmiana
--   trafia do `public.season_audit`.
-- - Elo (`private.apply_pvp_rating`): przed pierwszym sezonem jak dotąd; od startu pierwszego sezonu tylko w trwającym
--   sezonie, a para kont {A, B} zmienia Elo najwyżej `elo_pair_cap` razy w sezonie (`public.season_pairs`).
-- - Od `ends_at − 1 h` do rozliczenia start ataku na gracza (także Odwetu) kończy się `season_closing`.
-- - pg_cron co minutę (`private.season_tick`): start sezonu (pierwszy ustawia wszystkim 1000 Elo) i rozliczenie po
--   `ends_at` w jednej transakcji: `public.season_results`, miękki reset Elo, zerowanie liczników bitew, status `settled`.
--
-- Dane gracza: wynik sezonu (Elo, liga, liczba ataków, top 4) i pary kont z liczbą wygranych; bez danych osobowych,
-- kasowane z kontem. pgTAP: `supabase/tests/database/seasons_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Ustawienia sezonu
-- ---------------------------------------------------------------------------------------------

-- Wartości z ADR 0099 (TYMCZASOWE). `league_min` to progi Elo lig Kamienna..Cesarska (Drewniana poniżej pierwszego),
-- `top_league` to indeks ligi (4 = Złota), `soft_reset` to część odchylenia od 1000, która zostaje po sezonie.
create function private.season_default_settings()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"league_min": [900, 1050, 1150, 1250, 1400], "min_attacks": 10, "target_cap": 3,
    "activity_attacks": 3, "activity_days": 7, "top_league": 4, "top_count": 4, "elo_pair_cap": 3,
    "flag_wins": 5, "soft_reset": 0.3}'::jsonb
$$;
revoke all on function private.season_default_settings() from public, anon, authenticated;

-- Dokładnie te klucze, liczby całkowite w zakresach, progi lig rosnące, `soft_reset` w 0..1.
create function private.season_settings_ok(p jsonb)
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_prev bigint := -1;
  v bigint;
  e jsonb;
begin
  if p is null or jsonb_typeof(p) <> 'object' then
    return false;
  end if;
  if (select array_agg(k order by k) from jsonb_object_keys(p) k) is distinct from
      array['activity_attacks', 'activity_days', 'elo_pair_cap', 'flag_wins', 'league_min', 'min_attacks',
        'soft_reset', 'target_cap', 'top_count', 'top_league'] then
    return false;
  end if;
  if jsonb_typeof(p -> 'league_min') <> 'array' or jsonb_array_length(p -> 'league_min') <> 5 then
    return false;
  end if;
  for e in select x.value from jsonb_array_elements(p -> 'league_min') x loop
    v := private.json_int(e, 0, 5000);
    if v is null or v <= v_prev then
      return false;
    end if;
    v_prev := v;
  end loop;
  if jsonb_typeof(p -> 'soft_reset') <> 'number' or (p ->> 'soft_reset')::numeric not between 0 and 1 then
    return false;
  end if;
  return private.json_int(p -> 'min_attacks', 0, 1000) is not null
    and private.json_int(p -> 'target_cap', 1, 100) is not null
    and private.json_int(p -> 'activity_attacks', 0, 100) is not null
    and private.json_int(p -> 'activity_days', 1, 60) is not null
    and private.json_int(p -> 'top_league', 0, 5) is not null
    and private.json_int(p -> 'top_count', 0, 100) is not null
    and private.json_int(p -> 'elo_pair_cap', 0, 100) is not null
    and private.json_int(p -> 'flag_wins', 1, 1000) is not null;
end;
$$;
revoke all on function private.season_settings_ok(jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Tabele
-- ---------------------------------------------------------------------------------------------

create table public.seasons (
  number integer primary key check (number >= 1),
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  status text not null default 'open' check (status in ('open', 'settled', 'cancelled')),
  settings jsonb not null,
  begun_at timestamptz,
  settled_at timestamptz,
  created_at timestamptz not null default now(),
  check (ends_at >= starts_at + interval '1 day'),
  check ((status = 'settled') = (settled_at is not null))
);
comment on table public.seasons is
  'Sezony (#639, ADR 0106): daty, status i ustawienia. Zmienia tylko admin (RLS, reguły w seasons_guard) i serwer (pg_cron).';
comment on column public.seasons.begun_at is 'Chwila, w której serwer przetworzył start sezonu (season_tick); od niej liczy się Elo sezonu.';

-- naraz najwyżej jeden sezon otwarty (zaplanowany albo trwający)
create unique index seasons_one_open on public.seasons ((true)) where status = 'open';

create table public.season_results (
  season integer not null references public.seasons (number),
  player_id uuid not null references public.players (id) on delete cascade,
  rating integer not null,
  attack_rating integer not null,
  defense_rating integer not null,
  league smallint not null check (league between 0 and 5),
  demoted boolean not null,
  attacks smallint not null check (attacks >= 0),
  eligible boolean not null,
  top_place smallint check (top_place >= 1),
  primary key (season, player_id)
);
comment on table public.season_results is
  'Wynik gracza po zamknięciu sezonu (#639): Elo, liga po spadku (0 Drewniana..5 Cesarska), zaliczone ataki, minimum udziału, top 4. Pisze tylko serwer.';
create index season_results_player_idx on public.season_results (player_id);

create table public.season_pairs (
  season integer not null references public.seasons (number),
  low uuid not null references public.players (id) on delete cascade,
  high uuid not null references public.players (id) on delete cascade,
  elo_count smallint not null default 0 check (elo_count >= 0),
  low_wins smallint not null default 0 check (low_wins >= 0),
  high_wins smallint not null default 0 check (high_wins >= 0),
  primary key (season, low, high),
  check (low < high)
);
comment on table public.season_pairs is
  'Para kont {low, high} w sezonie (#639, ADR 0098): ile razy zmieniła Elo i ile wygrała każda strona. Pisze tylko serwer, czyta admin.';
create index season_pairs_high_idx on public.season_pairs (high);

create table public.season_audit (
  id bigint generated always as identity primary key,
  season integer not null references public.seasons (number),
  actor uuid,
  action text not null check (action in ('create', 'set_end', 'end_now', 'settings', 'cancel', 'begin', 'settle')),
  before jsonb,
  after jsonb not null,
  at timestamptz not null default now()
);
comment on table public.season_audit is
  'Log zmian sezonu (#639): admin (actor = auth.uid()) albo serwer (actor null). Czyta tylko admin.';

-- ostatnia zmiana Elo gracza w sezonie: rozstrzyga remis w top 4
create table private.season_elo_at (
  season integer not null references public.seasons (number),
  player_id uuid not null references public.players (id) on delete cascade,
  at timestamptz not null,
  primary key (season, player_id)
);
create index season_elo_at_player_idx on private.season_elo_at (player_id);

-- ---------------------------------------------------------------------------------------------
-- Uprawnienia i RLS
-- ---------------------------------------------------------------------------------------------

alter table public.seasons enable row level security;
alter table public.season_results enable row level security;
alter table public.season_pairs enable row level security;
alter table public.season_audit enable row level security;
alter table private.season_elo_at enable row level security;

revoke all on public.seasons, public.season_results, public.season_pairs, public.season_audit
  from public, anon, authenticated;
revoke all on private.season_elo_at from public, anon, authenticated;
grant select on public.seasons to authenticated;
grant insert (starts_at, ends_at, settings), update (ends_at, status, settings) on public.seasons to authenticated;
grant select on public.season_results, public.season_pairs, public.season_audit to authenticated;
grant select, insert, update, delete on public.seasons, public.season_results, public.season_pairs,
  public.season_audit, private.season_elo_at to service_role;

create policy "seasons: odczyt" on public.seasons
  for select to authenticated using (true);
create policy "seasons: admin tworzy" on public.seasons
  for insert to authenticated with check ((select public.is_admin()));
create policy "seasons: admin zmienia" on public.seasons
  for update to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));
create policy "season_results: odczyt własnych" on public.season_results
  for select to authenticated using ((select auth.uid()) = player_id);
create policy "season_results: odczyt admina" on public.season_results
  for select to authenticated using ((select public.is_admin()));
create policy "season_pairs: odczyt admina" on public.season_pairs
  for select to authenticated using ((select public.is_admin()));
create policy "season_audit: odczyt admina" on public.season_audit
  for select to authenticated using ((select public.is_admin()));

-- ---------------------------------------------------------------------------------------------
-- Reguły zmian sezonu i log
-- ---------------------------------------------------------------------------------------------

-- Zapis z tokenem gracza albo admina (rola z JWT, jak w `private.require_client_version`) przechodzi przez reguły
-- akcji admina; serwer (pg_cron, migracje, service_role) zmienia sezon bez nich. Numer, status startowy
-- i ustawienia domyślne nadaje serwer zawsze.
create function private.season_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_client boolean := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '')
    in ('anon', 'authenticated');
  v_last timestamptz;
begin
  if tg_op = 'INSERT' then
    -- numer max + 1 bez wyścigu dwóch równoległych utworzeń
    perform pg_advisory_xact_lock(hashtext('public.seasons'));
    new.number := coalesce((select max(s.number) from public.seasons s), 0) + 1;
    new.status := 'open';
    new.begun_at := null;
    new.settled_at := null;
    new.created_at := now();
    if new.settings is null then
      new.settings := coalesce((select s.settings from public.seasons s order by s.number desc limit 1),
        private.season_default_settings());
    end if;
    if not private.season_settings_ok(new.settings) then
      raise exception 'bad_settings' using errcode = 'P0001';
    end if;
    if new.starts_at is null or new.ends_at is null or new.ends_at < new.starts_at + interval '1 day' then
      raise exception 'bad_dates' using errcode = 'P0001';
    end if;
    if v_client then
      if exists (select 1 from public.seasons s where s.status = 'open') then
        raise exception 'season_open' using errcode = 'P0001';
      end if;
      if new.starts_at < now() then
        raise exception 'bad_dates' using errcode = 'P0001';
      end if;
      -- przerwa co najmniej 7 dni po końcu poprzedniego nieanulowanego sezonu
      select max(s.ends_at) into v_last from public.seasons s where s.status <> 'cancelled';
      if v_last is not null and new.starts_at < v_last + interval '7 days' then
        raise exception 'break_too_short' using errcode = 'P0001';
      end if;
    end if;
    return new;
  end if;

  if not v_client then
    return new;
  end if;
  if old.status <> 'open' then
    raise exception 'season_closed' using errcode = 'P0001';
  end if;
  if new.status <> old.status then
    if new.status <> 'cancelled' or new.ends_at <> old.ends_at or new.settings is distinct from old.settings then
      raise exception 'bad_status' using errcode = 'P0001';
    end if;
    return new;
  end if;
  if new.ends_at <> old.ends_at then
    if new.ends_at = now() + interval '1 hour' then
      -- „zakończ teraz”: tylko trwający sezon przed zamykaniem
      if old.starts_at > now() or now() >= old.ends_at - interval '1 hour' then
        raise exception 'too_late' using errcode = 'P0001';
      end if;
    else
      -- przesunięcie: najpóźniej 24 h przed obecnym końcem, nowy koniec co najmniej 25 h od teraz
      if now() >= old.ends_at - interval '24 hours' then
        raise exception 'too_late' using errcode = 'P0001';
      end if;
      if new.ends_at < now() + interval '25 hours' or new.ends_at < old.starts_at + interval '1 day' then
        raise exception 'bad_dates' using errcode = 'P0001';
      end if;
    end if;
  end if;
  if new.settings is distinct from old.settings then
    if now() >= old.ends_at - interval '1 hour' then
      raise exception 'settings_frozen' using errcode = 'P0001';
    end if;
    if not private.season_settings_ok(new.settings) then
      raise exception 'bad_settings' using errcode = 'P0001';
    end if;
  end if;
  return new;
end;
$$;
revoke all on function private.season_guard() from public, anon, authenticated;

create trigger seasons_guard
  before insert or update on public.seasons
  for each row execute function private.season_guard();

create function private.season_log()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_action text;
begin
  if tg_op = 'INSERT' then
    v_action := 'create';
  elsif new.status <> old.status then
    v_action := case new.status when 'cancelled' then 'cancel' else 'settle' end;
  elsif new.begun_at is distinct from old.begun_at then
    v_action := 'begin';
  elsif new.ends_at <> old.ends_at then
    v_action := case when new.ends_at = now() + interval '1 hour' then 'end_now' else 'set_end' end;
  elsif new.settings is distinct from old.settings then
    v_action := 'settings';
  else
    return null;
  end if;
  insert into public.season_audit (season, actor, action, before, after)
  values (new.number, auth.uid(), v_action, case when tg_op = 'UPDATE' then to_jsonb(old) end, to_jsonb(new));
  return null;
end;
$$;
revoke all on function private.season_log() from public, anon, authenticated;

create trigger seasons_log
  after insert or update on public.seasons
  for each row execute function private.season_log();

-- ---------------------------------------------------------------------------------------------
-- Stan sezonu
-- ---------------------------------------------------------------------------------------------

-- Numer sezonu, w którym Elo się teraz zmienia; 0 = żaden sezon się jeszcze nie zaczął (Elo jak przed sezonami);
-- null = przerwa albo zamykanie po `ends_at` (Elo stoi).
create function private.elo_season()
returns integer
language sql
stable
set search_path = ''
as $$
  select case
    when not exists (select 1 from public.seasons s where s.begun_at is not null and s.status <> 'cancelled') then 0
    else (select s.number from public.seasons s
      where s.status = 'open' and s.begun_at is not null and now() < s.ends_at)
  end
$$;
revoke all on function private.elo_season() from public, anon, authenticated;

-- Od godziny przed końcem do rozliczenia nie zaczyna się atak na gracza (także Odwet). Boty i PvE bez zmian.
create function private.attacks_season_closing()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if exists (select 1 from public.seasons s where s.status = 'open' and now() >= s.ends_at - interval '1 hour') then
    raise exception 'season_closing' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
revoke all on function private.attacks_season_closing() from public, anon, authenticated;

create trigger attacks_season_closing
  before insert on public.attacks
  for each row
  when (new.defender_id is not null)
  execute function private.attacks_season_closing();

-- ---------------------------------------------------------------------------------------------
-- Elo z sezonem i limitem pary
-- ---------------------------------------------------------------------------------------------

-- Jak w `20261120072817_pvp_ranking.sql`, plus sezon (ADR 0106): w przerwie nic się nie zmienia, a w sezonie para
-- {A, B} zmienia Elo najwyżej `elo_pair_cap` razy i liczy wygrane każdej strony. SECURITY DEFINER, bo atak kończy
-- service_role albo worker, a tabele sezonu pisze tylko serwer.
create or replace function private.apply_pvp_rating()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  ra integer;
  rd integer;
  d integer;
  v_season integer;
  v_won boolean := new.status = 'finished' and coalesce((new.result ->> 'won')::boolean, false);
  v_low uuid := least(new.attacker_id, new.defender_id);
  v_high uuid := greatest(new.attacker_id, new.defender_id);
  v_cap integer;
begin
  -- blokada w stałej kolejności (jak w begin_attack), żeby wzajemne ataki się nie zakleszczyły
  perform 1 from public.players p
  where p.id = new.attacker_id or p.id = new.defender_id
  order by p.id
  for update;
  v_season := private.elo_season();
  if v_season is null then
    return null;
  end if;
  select p.attack_rating into ra from public.players p where p.id = new.attacker_id;
  select p.defense_rating into rd from public.players p where p.id = new.defender_id;
  if ra is null or rd is null then
    return null;
  end if;
  if v_season > 0 then
    select private.json_int(s.settings -> 'elo_pair_cap', 0, 100) into v_cap from public.seasons s where s.number = v_season;
    insert into public.season_pairs as sp (season, low, high, low_wins, high_wins)
    values (v_season, v_low, v_high,
      case when v_won and new.attacker_id = v_low then 1 else 0 end,
      case when v_won and new.attacker_id = v_high then 1 else 0 end)
    on conflict (season, low, high) do update
    set low_wins = sp.low_wins + excluded.low_wins, high_wins = sp.high_wins + excluded.high_wins;
    update public.season_pairs sp set elo_count = sp.elo_count + 1
    where sp.season = v_season and sp.low = v_low and sp.high = v_high and sp.elo_count < v_cap;
    if not found then
      return null;
    end if;
    insert into private.season_elo_at (season, player_id, at)
    values (v_season, new.attacker_id, now()), (v_season, new.defender_id, now())
    on conflict (season, player_id) do update set at = excluded.at;
  end if;
  d := private.elo_delta(ra, rd, v_won);
  -- podłoga 0 bez punktów „z powietrza”: nikt nie traci więcej, niż ma
  d := least(greatest(d, -ra), rd);
  update public.players p
  set attack_rating = p.attack_rating + d, attack_games = p.attack_games + 1
  where p.id = new.attacker_id;
  update public.players p
  set defense_rating = p.defense_rating - d, defense_games = p.defense_games + 1
  where p.id = new.defender_id;
  return null;
end;
$$;

comment on function private.apply_pvp_rating() is
  'Ranking PvP (#27, #639): po zakończeniu albo porzuceniu ataku na gracza zmienia Elo (K = 32); od sezonów tylko w trwającym sezonie i najwyżej elo_pair_cap razy na parę kont.';
revoke all on function private.apply_pvp_rating() from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Start i rozliczenie (pg_cron)
-- ---------------------------------------------------------------------------------------------

-- Rozliczenie sezonu `p_season` po `ends_at` (ADR 0099, ADR 0106). Wszystko w transakcji wywołującego.
create function private.settle_season(p_season integer)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.seasons;
  v_cap integer;
  v_days integer;
  v_act integer;
  v_min integer;
  v_top_league integer;
  v_top_count integer;
  v_keep numeric;
begin
  select * into s from public.seasons x where x.number = p_season and x.status = 'open' for update;
  if not found or now() < s.ends_at then
    return;
  end if;
  v_cap := private.json_int(s.settings -> 'target_cap', 1, 100);
  v_days := private.json_int(s.settings -> 'activity_days', 1, 60);
  v_act := private.json_int(s.settings -> 'activity_attacks', 0, 100);
  v_min := private.json_int(s.settings -> 'min_attacks', 0, 1000);
  v_top_league := private.json_int(s.settings -> 'top_league', 0, 5);
  v_top_count := private.json_int(s.settings -> 'top_count', 0, 100);
  v_keep := (s.settings ->> 'soft_reset')::numeric;

  insert into public.season_results (season, player_id, rating, attack_rating, defense_rating, league, demoted,
    attacks, eligible)
  with fair as (
    -- ataki na gracza zakończone w sezonie, bez porzuconych i bez niezgodnej weryfikacji
    select a.attacker_id, a.defender_id, a.started_at,
      row_number() over (partition by a.attacker_id, a.defender_id order by a.started_at, a.id) as k_all,
      count(*) filter (where a.started_at >= s.ends_at - make_interval(days => v_days)) over (
        partition by a.attacker_id, a.defender_id order by a.started_at, a.id) as k_late
    from public.attacks a
    where a.defender_id is not null and a.status = 'finished'
      and a.verification is distinct from 'mismatch' and a.verification is distinct from 'failed'
      and a.started_at >= s.starts_at and a.started_at < s.ends_at
  ), counts as (
    select f.attacker_id as player_id,
      count(*) filter (where f.k_all <= v_cap) as n_all,
      count(*) filter (where f.started_at >= s.ends_at - make_interval(days => v_days) and f.k_late <= v_cap) as n_late
    from fair f
    group by f.attacker_id
  ), base as (
    select p.id, greatest(p.attack_rating, p.defense_rating) as rating, p.attack_rating, p.defense_rating,
      coalesce(c.n_all, 0) as n_all, coalesce(c.n_late, 0) as n_late
    from public.players p
    left join counts c on c.player_id = p.id
    where p.attack_games > 0 or p.defense_games > 0 or c.player_id is not null
  ), leagues as (
    select b.*, (select count(*) from jsonb_array_elements(s.settings -> 'league_min') t
        where b.rating >= (t.value #>> '{}')::integer)::integer as league0
    from base b
  )
  select p_season, l.id, l.rating, l.attack_rating, l.defense_rating,
    (l.league0 - case when l.n_late < v_act and l.league0 > 0 then 1 else 0 end)::smallint,
    l.n_late < v_act and l.league0 > 0,
    least(l.n_all, 32767)::smallint,
    l.n_all >= v_min
  from leagues l;

  update public.season_results r set top_place = t.place
  from (
    select x.player_id, row_number() over (order by x.rating desc, e.at asc nulls last, x.player_id) as place
    from public.season_results x
    left join private.season_elo_at e on e.season = x.season and e.player_id = x.player_id
    where x.season = p_season and x.eligible and x.league >= v_top_league
  ) t
  where r.season = p_season and r.player_id = t.player_id and t.place <= v_top_count;

  update public.players p
  set attack_rating = round(1000 + v_keep * (p.attack_rating - 1000))::integer,
    defense_rating = round(1000 + v_keep * (p.defense_rating - 1000))::integer,
    attack_games = 0, defense_games = 0
  where p.attack_rating <> 1000 or p.defense_rating <> 1000 or p.attack_games > 0 or p.defense_games > 0;

  update public.seasons x set status = 'settled', settled_at = now() where x.number = p_season;
end;
$$;
revoke all on function private.settle_season(integer) from public, anon, authenticated;

-- Co minutę: start otwartego sezonu po `starts_at` (pierwszy sezon po żadnym rozliczonym ustawia wszystkim 1000 Elo
-- i zeruje liczniki bitew) i rozliczenie po `ends_at`.
create function private.season_tick()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.seasons;
begin
  select * into s from public.seasons x where x.status = 'open' for update;
  if not found or now() < s.starts_at then
    return;
  end if;
  if s.begun_at is null then
    if not exists (select 1 from public.seasons x where x.status = 'settled') then
      update public.players p set attack_rating = 1000, defense_rating = 1000, attack_games = 0, defense_games = 0
      where p.attack_rating <> 1000 or p.defense_rating <> 1000 or p.attack_games > 0 or p.defense_games > 0;
    end if;
    update public.seasons x set begun_at = now() where x.number = s.number;
  end if;
  if now() >= s.ends_at then
    perform private.settle_season(s.number);
  end if;
end;
$$;
revoke all on function private.season_tick() from public, anon, authenticated;

select cron.schedule('season_tick', '* * * * *', 'select private.season_tick()');

-- ---------------------------------------------------------------------------------------------
-- Panel admina (#440)
-- ---------------------------------------------------------------------------------------------

-- Nowy sezon; `p_settings` null = kopia ustawień poprzedniego (pierwszy: ADR 0099). Zwraca numer.
create function public.admin_season_create(p_starts_at timestamptz, p_ends_at timestamptz, p_settings jsonb default null)
returns integer
language plpgsql
volatile
security invoker
set search_path = ''
as $$
declare
  v_number integer;
begin
  if not (select public.is_admin()) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  insert into public.seasons (starts_at, ends_at, settings) values (p_starts_at, p_ends_at, p_settings)
  returning number into v_number;
  return v_number;
end;
$$;

-- Przesunięcie końca (do 24 h przed obecnym końcem, nowy koniec co najmniej 25 h od teraz).
create function public.admin_season_set_end(p_season integer, p_ends_at timestamptz)
returns void
language plpgsql
volatile
security invoker
set search_path = ''
as $$
begin
  if not (select public.is_admin()) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if p_ends_at is null or p_ends_at = now() + interval '1 hour' then
    raise exception 'bad_dates' using errcode = 'P0001';
  end if;
  update public.seasons set ends_at = p_ends_at where number = p_season;
  if not found then
    raise exception 'season_not_found' using errcode = 'P0001';
  end if;
end;
$$;

-- „Zakończ teraz”: koniec za godzinę, od razu zamykanie; rozliczenie z nagrodami jak po dacie końca.
create function public.admin_season_end_now(p_season integer)
returns void
language plpgsql
volatile
security invoker
set search_path = ''
as $$
begin
  if not (select public.is_admin()) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  update public.seasons set ends_at = now() + interval '1 hour' where number = p_season;
  if not found then
    raise exception 'season_not_found' using errcode = 'P0001';
  end if;
end;
$$;

-- Anulowanie: bez wyników, bez miękkiego resetu.
create function public.admin_season_cancel(p_season integer)
returns void
language plpgsql
volatile
security invoker
set search_path = ''
as $$
begin
  if not (select public.is_admin()) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  update public.seasons set status = 'cancelled' where number = p_season;
  if not found then
    raise exception 'season_not_found' using errcode = 'P0001';
  end if;
end;
$$;

-- Ustawienia sezonu (cały obiekt) do godziny przed końcem.
create function public.admin_season_set_settings(p_season integer, p_settings jsonb)
returns void
language plpgsql
volatile
security invoker
set search_path = ''
as $$
begin
  if not (select public.is_admin()) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  update public.seasons set settings = p_settings where number = p_season;
  if not found then
    raise exception 'season_not_found' using errcode = 'P0001';
  end if;
end;
$$;

-- Pary kont, w których jedna strona wygrała co najmniej `flag_wins` razy w sezonie (ADR 0098), bez nicków.
create function public.admin_season_flags(p_season integer)
returns table (
  winner uuid,
  loser uuid,
  wins smallint,
  elo_count smallint
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
begin
  if not (select public.is_admin()) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  return query
  with cfg as (
    select (s.settings ->> 'flag_wins')::integer as flag_wins from public.seasons s where s.number = p_season
  )
  select x.winner, x.loser, x.wins, x.elo_count
  from (
    select p.low as winner, p.high as loser, p.low_wins as wins, p.elo_count from public.season_pairs p
    where p.season = p_season
    union all
    select p.high, p.low, p.high_wins, p.elo_count from public.season_pairs p where p.season = p_season
  ) x, cfg
  where x.wins >= cfg.flag_wins
  order by x.wins desc, x.winner, x.loser;
end;
$$;

comment on function public.admin_season_create(timestamptz, timestamptz, jsonb) is
  'Sezony (#639): nowy sezon; start najwcześniej teraz i 7 dni po końcu poprzedniego, co najmniej doba. Tylko admin.';
comment on function public.admin_season_set_end(integer, timestamptz) is
  'Sezony (#639): przesunięcie końca do 24 h przed obecnym końcem, nowy koniec co najmniej 25 h od teraz. Tylko admin.';
comment on function public.admin_season_end_now(integer) is
  'Sezony (#639): koniec za godzinę (zamykanie od razu), potem rozliczenie z nagrodami. Tylko admin.';
comment on function public.admin_season_cancel(integer) is
  'Sezony (#639): anulowanie otwartego sezonu bez wyników i bez miękkiego resetu. Tylko admin.';
comment on function public.admin_season_set_settings(integer, jsonb) is
  'Sezony (#639, ADR 0099): ustawienia sezonu do godziny przed końcem. Tylko admin.';
comment on function public.admin_season_flags(integer) is
  'Sezony (#639, ADR 0098): pary kont z co najmniej flag_wins wygranymi jednej strony, id bez nicków. Tylko admin.';

revoke all on function public.admin_season_create(timestamptz, timestamptz, jsonb) from public, anon, authenticated;
revoke all on function public.admin_season_set_end(integer, timestamptz) from public, anon, authenticated;
revoke all on function public.admin_season_end_now(integer) from public, anon, authenticated;
revoke all on function public.admin_season_cancel(integer) from public, anon, authenticated;
revoke all on function public.admin_season_set_settings(integer, jsonb) from public, anon, authenticated;
revoke all on function public.admin_season_flags(integer) from public, anon, authenticated;
grant execute on function public.admin_season_create(timestamptz, timestamptz, jsonb) to authenticated;
grant execute on function public.admin_season_set_end(integer, timestamptz) to authenticated;
grant execute on function public.admin_season_end_now(integer) to authenticated;
grant execute on function public.admin_season_cancel(integer) to authenticated;
grant execute on function public.admin_season_set_settings(integer, jsonb) to authenticated;
grant execute on function public.admin_season_flags(integer) to authenticated;
