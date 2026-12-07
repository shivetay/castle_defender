-- Skrzynia na nowy sezon i skrzynia powitalna (#815, ADR 0095, ADR 0098, ustalenia w issue).
--
-- - Gracz, którego zamek należy do trwającego sezonu (`players.castle_season`), dostaje w `private.season_tick`
--   wiersz `public.season_perks`: liga z ostatniego rozliczonego sezonu (`season_results`, liga po spadku) albo
--   skrzynia powitalna (brak wyniku, brak minimum udziału, Sezon 1), mnożnik skrzyni, darmowy generał
--   (od `general_league`) i +1 miejsce w kolejce budowy do `begun_at + slot_days` (od `slot_league`). Start skrzyni
--   (`chest_from`) to chwila tego ticku: zaraz po zerowaniu zamku albo po założeniu konta w trakcie sezonu.
-- - Poczta: paczka 1 od razu, paczki 2 i 3 po 24 h i 48 h od `chest_from`, każda ważna `chest_days` dni. Paczka 1
--   to `chest_res` drewna, kamienia i żywności oraz `chest_gold` złota dla wszystkich; paczki 2 i 3 to samo razy
--   `chest_mult[liga]` % (w dół). Skrzynia powitalna ma mnożnik Drewnianej. Wypłaty zapisuje
--   `private.season_rewards` (`kind = 'chest'`, `slot` 1–3), więc paczka nie przychodzi dwa razy.
-- - Generała i miejsca w kolejce gra jeszcze nie używa (osobne tickety): tu serwer tylko je zapisuje, a gracz czyta
--   swój wiersz.
-- - Liczby są w ustawieniach sezonu (panel admina), czytane z sezonu, który się zaczyna. Migracja dopisuje je do
--   istniejących sezonów. Gdy sezon już trwa, gracze dostaną skrzynię w pierwszym ticku po migracji.
--
-- Dane gracza: wiersz uprawnień na sezon (liga, mnożnik, generał, miejsce w kolejce, start skrzyni), bez danych
-- osobowych, kasowany z kontem. pgTAP: `supabase/tests/database/season_chest_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Ustawienia
-- ---------------------------------------------------------------------------------------------

-- ADR 0095 i ADR 0098 (TYMCZASOWE). `chest_mult` to procent paczek 2 i 3 dla lig Drewniana..Cesarska,
-- `general_league` i `slot_league` to najniższa liga z nagrodą (6: nikt).
create or replace function private.season_default_settings()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"league_min": [900, 1050, 1150, 1250, 1400], "min_attacks": 10, "target_cap": 3,
    "activity_attacks": 3, "activity_days": 7, "top_league": 4, "top_count": 4, "elo_pair_cap": 3,
    "flag_wins": 5, "soft_reset": 0.3, "week_wins": 5, "week_crate_res": 300, "week_crate_gold": 20,
    "week_crate_days": 7, "league_gold": [0, 20, 30, 40, 50], "chest_res": 400, "chest_gold": 30,
    "chest_mult": [100, 120, 140, 160, 180, 200], "chest_days": 14, "general_league": 2, "slot_league": 3,
    "slot_days": 14}'::jsonb
$$;
revoke all on function private.season_default_settings() from public, anon, authenticated;

-- Jak w `20261215110000_season_rewards.sql`, plus klucze skrzyni. Paczka mieści się w limitach poczty:
-- 1000 × 500% = 5000 (MAIL_RES_MAX), 100 × 500% = 500 (MAIL_GOLD_MAX).
create or replace function private.season_settings_ok(p jsonb)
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
      array['activity_attacks', 'activity_days', 'chest_days', 'chest_gold', 'chest_mult', 'chest_res', 'elo_pair_cap',
        'flag_wins', 'general_league', 'league_gold', 'league_min', 'min_attacks', 'slot_days', 'slot_league',
        'soft_reset', 'target_cap', 'top_count', 'top_league', 'week_crate_days', 'week_crate_gold', 'week_crate_res',
        'week_wins'] then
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
  if jsonb_typeof(p -> 'league_gold') <> 'array' or jsonb_array_length(p -> 'league_gold') <> 5 then
    return false;
  end if;
  for e in select x.value from jsonb_array_elements(p -> 'league_gold') x loop
    if private.json_int(e, 0, 500) is null then
      return false;
    end if;
  end loop;
  if jsonb_typeof(p -> 'chest_mult') <> 'array' or jsonb_array_length(p -> 'chest_mult') <> 6 then
    return false;
  end if;
  for e in select x.value from jsonb_array_elements(p -> 'chest_mult') x loop
    if private.json_int(e, 0, 500) is null then
      return false;
    end if;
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
    and private.json_int(p -> 'flag_wins', 1, 1000) is not null
    and private.json_int(p -> 'week_wins', 0, 100) is not null
    and private.json_int(p -> 'week_crate_res', 0, 500) is not null
    and private.json_int(p -> 'week_crate_gold', 0, 500) is not null
    and private.json_int(p -> 'week_crate_days', 1, 30) is not null
    and private.json_int(p -> 'chest_res', 0, 1000) is not null
    and private.json_int(p -> 'chest_gold', 0, 100) is not null
    and private.json_int(p -> 'chest_days', 1, 30) is not null
    and private.json_int(p -> 'general_league', 0, 6) is not null
    and private.json_int(p -> 'slot_league', 0, 6) is not null
    and private.json_int(p -> 'slot_days', 0, 60) is not null;
end;
$$;
revoke all on function private.season_settings_ok(jsonb) from public, anon, authenticated;

-- istniejące sezony dostają liczby z ADR 0095 i ADR 0098 (serwer zmienia ustawienia bez reguł admina, wpis w logu)
update public.seasons s
set settings = s.settings || '{"chest_res": 400, "chest_gold": 30, "chest_mult": [100, 120, 140, 160, 180, 200],
  "chest_days": 14, "general_league": 2, "slot_league": 3, "slot_days": 14}'::jsonb
where not s.settings ? 'chest_mult';

-- ---------------------------------------------------------------------------------------------
-- Uprawnienia na sezon
-- ---------------------------------------------------------------------------------------------

create table public.season_perks (
  season integer not null references public.seasons (number),
  player_id uuid not null references public.players (id) on delete cascade,
  -- liga z poprzedniego sezonu (0 Drewniana..5 Cesarska); skrzynia powitalna: 0
  league smallint not null check (league between 0 and 5),
  welcome boolean not null,
  -- procent paczek 2 i 3
  chest_mult smallint not null check (chest_mult between 0 and 500),
  chest_from timestamptz not null,
  free_general boolean not null,
  extra_slot_until timestamptz,
  primary key (season, player_id),
  check (not welcome or (league = 0 and not free_general and extra_slot_until is null))
);
comment on table public.season_perks is
  'Skrzynia na nowy sezon i nagrody tempa (#815): liga z poprzedniego sezonu, mnożnik skrzyni, darmowy generał, +1 miejsce w kolejce do extra_slot_until. Pisze tylko serwer, gracz czyta swój wiersz.';
create index season_perks_player_idx on public.season_perks (player_id);

alter table public.season_perks enable row level security;
revoke all on public.season_perks from public, anon, authenticated;
grant select on public.season_perks to authenticated;
grant select, insert, update, delete on public.season_perks to service_role;

create policy "season_perks: odczyt własnych" on public.season_perks
  for select to authenticated using ((select auth.uid()) = player_id);
create policy "season_perks: odczyt admina" on public.season_perks
  for select to authenticated using ((select public.is_admin()));

alter table private.season_rewards drop constraint season_rewards_kind_check;
alter table private.season_rewards add constraint season_rewards_kind_check
  check (kind in ('week', 'league', 'chest'));
comment on table private.season_rewards is
  'Nagrody sezonu (#814, #815): skrzynka tygodnia, złoto za awans i paczki skrzyni na nowy sezon, raz na tydzień / ligę / paczkę. Pisze tylko serwer.';

-- ---------------------------------------------------------------------------------------------
-- Paczki
-- ---------------------------------------------------------------------------------------------

-- Wysyła paczki skrzyni gracza, których czas już minął (paczka n po n − 1 dobach od `chest_from`).
create function private.season_chest_send(p_season integer, p_player uuid)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  k public.season_perks;
  v_settings jsonb;
  v_res integer;
  v_gold integer;
  v_mult integer;
  v_days integer;
  v_name text;
  v_body text;
begin
  select * into k from public.season_perks x where x.season = p_season and x.player_id = p_player;
  if not found then
    return;
  end if;
  select s.settings into v_settings from public.seasons s where s.number = p_season;
  v_res := private.json_int(v_settings -> 'chest_res', 0, 1000)::integer;
  v_gold := private.json_int(v_settings -> 'chest_gold', 0, 100)::integer;
  v_days := private.json_int(v_settings -> 'chest_days', 1, 30)::integer;
  v_name := case when k.welcome then 'Skrzynia powitalna' else 'Skrzynia sezonu' end;
  for n in 1..3 loop
    exit when now() < k.chest_from + make_interval(days => n - 1);
    v_mult := case when n = 1 then 100 else k.chest_mult end;
    v_body := case
      when k.welcome then format('Na dobry start w %s. sezonie, paczka %s z 3.', p_season, n)
      else format('Za ligę %s z poprzedniego sezonu, paczka %s z 3%s.',
        (array['Drewnianą', 'Kamienną', 'Żelazną', 'Stalową', 'Złotą', 'Cesarską'])[k.league + 1], n,
        case when n = 1 then '' else format(' (×%s%%)', k.chest_mult) end)
    end || ' Odbierz, gdy zrobisz miejsce w magazynie.';
    perform private.season_send_reward(p_season, p_player, 'chest', n, format('%s %s/3', v_name, n), v_body,
      array[v_res * v_mult / 100, v_res * v_mult / 100, v_res * v_mult / 100, v_gold * v_mult / 100], v_days);
  end loop;
end;
$$;
revoke all on function private.season_chest_send(integer, uuid) from public, anon, authenticated;

-- Zapisuje uprawnienia gracza w sezonie `p_season` (raz) i wysyła paczkę 1.
create function private.season_chest_grant(p_season integer, p_player uuid)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  s public.seasons;
  r public.season_results;
  v_welcome boolean;
  v_league smallint := 0;
  v_slot_days integer;
begin
  select * into s from public.seasons x where x.number = p_season and x.status = 'open' and x.begun_at is not null;
  if not found then
    return;
  end if;
  -- ostatni rozliczony sezon przed tym (anulowane się nie liczą); brak: Sezon 1, wszyscy dostają skrzynię powitalną
  select * into r from public.season_results x
  where x.player_id = p_player
    and x.season = (select max(y.number) from public.seasons y where y.status = 'settled' and y.number < p_season);
  v_welcome := not found or not r.eligible;
  if not v_welcome then
    v_league := r.league;
  end if;
  v_slot_days := private.json_int(s.settings -> 'slot_days', 0, 60)::integer;
  insert into public.season_perks (season, player_id, league, welcome, chest_mult, chest_from, free_general,
    extra_slot_until)
  values (p_season, p_player, v_league, v_welcome,
    private.json_int(s.settings -> 'chest_mult' -> v_league, 0, 500), now(),
    not v_welcome and v_league >= private.json_int(s.settings -> 'general_league', 0, 6),
    case when not v_welcome and v_league >= private.json_int(s.settings -> 'slot_league', 0, 6) and v_slot_days > 0
      then s.begun_at + make_interval(days => v_slot_days) end)
  on conflict do nothing;
  if found then
    perform private.season_chest_send(p_season, p_player);
  end if;
end;
$$;
revoke all on function private.season_chest_grant(integer, uuid) from public, anon, authenticated;

-- Tick: uprawnienia dla graczy z zamkiem z tego sezonu (po zerowaniu albo nowe konto) i zaległe paczki 2 i 3.
create function private.season_chest_tick(p_season integer)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  perform private.season_chest_grant(p_season, p.id)
  from public.players p
  where p.castle_season = p_season
    and not exists (select 1 from public.season_perks k where k.season = p_season and k.player_id = p.id);
  perform private.season_chest_send(p_season, k.player_id)
  from public.season_perks k
  where k.season = p_season and k.chest_from <= now() - interval '1 day'
    and not exists (select 1 from private.season_rewards w
      where w.season = p_season and w.player_id = k.player_id and w.kind = 'chest' and w.slot = 3);
end;
$$;
revoke all on function private.season_chest_tick(integer) from public, anon, authenticated;

-- Jak w `20261214120000_season_castle_reset.sql`, plus skrzynia po zerowaniu zamków.
create or replace function private.season_tick()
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
  -- także gracze, którzy przy starcie mieli atak w toku
  perform private.season_reset_castles(s.number);
  perform private.season_chest_tick(s.number);
  if now() >= s.ends_at then
    perform private.settle_season(s.number);
  end if;
end;
$$;
revoke all on function private.season_tick() from public, anon, authenticated;
