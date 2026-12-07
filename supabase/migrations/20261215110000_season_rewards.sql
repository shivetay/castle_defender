-- Nagrody w trakcie sezonu (#814, ADR 0099, ustalenia w issue): cotygodniowa skrzynka i złoto za awans do ligi.
--
-- - Skrzynka tygodnia: przy 5. (`week_wins`) zaliczonej wygranej PvP w tygodniu sezonu serwer wysyła pocztą
--   `week_crate_res` drewna, kamienia i żywności razy numer epoki zamku oraz `week_crate_gold` złota, ważne
--   `week_crate_days` dni. Zaliczona wygrana: atak na gracza `finished` ze skutkami i wygraną, weryfikacja
--   `verified` albo brak (tryb off); ten sam cel raz na tydzień. Tydzień według startu ataku, od `starts_at`
--   (dni 1–7, 8–14…). Wyzwalacz `attacks_season_week_crate`.
-- - Złoto za awans: `private.apply_pvp_rating` zapisuje ligę startową przy pierwszej zmianie Elo gracza w sezonie
--   (`private.season_elo_at.start_league`). Gdy Elo podnosi ligę (`max(atak, obrona)` według progów sezonu) ponad
--   startową, za każdą jeszcze niewypłaconą ligę idzie `league_gold` złota pocztą, ważne 30 dni. Liga z kwotą 0 też
--   liczy się jako wypłacona.
-- - Liczby są w ustawieniach sezonu (panel admina), zamrażane i logowane jak reszta. Migracja dopisuje je do
--   istniejących sezonów.
-- - Każda wypłata ma wiersz w `private.season_rewards` (raz na tydzień / ligę). Klient go nie widzi; nagrodę widzi
--   w swojej poczcie i odbiera przez `mail_claim` jak każdą inną.
--
-- Dane gracza: dziennik wypłat (sezon, rodzaj, tydzień/liga, czas) i liga startowa, kasowane z kontem.
-- pgTAP: `supabase/tests/database/season_rewards_test.sql`.

-- ---------------------------------------------------------------------------------------------
-- Ustawienia
-- ---------------------------------------------------------------------------------------------

-- ADR 0099 (TYMCZASOWE). `league_gold` to złoto za ligi Kamienna..Cesarska (jak `league_min`).
create or replace function private.season_default_settings()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"league_min": [900, 1050, 1150, 1250, 1400], "min_attacks": 10, "target_cap": 3,
    "activity_attacks": 3, "activity_days": 7, "top_league": 4, "top_count": 4, "elo_pair_cap": 3,
    "flag_wins": 5, "soft_reset": 0.3, "week_wins": 5, "week_crate_res": 300, "week_crate_gold": 20,
    "week_crate_days": 7, "league_gold": [0, 20, 30, 40, 50]}'::jsonb
$$;
revoke all on function private.season_default_settings() from public, anon, authenticated;

-- Jak w `20261214100000_seasons.sql`, plus klucze nagród. Zakresy mieszczą się w limitach poczty
-- (MAIL_RES_MAX = 5000 przy epoce 10, MAIL_GOLD_MAX = 500).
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
      array['activity_attacks', 'activity_days', 'elo_pair_cap', 'flag_wins', 'league_gold', 'league_min',
        'min_attacks', 'soft_reset', 'target_cap', 'top_count', 'top_league', 'week_crate_days', 'week_crate_gold',
        'week_crate_res', 'week_wins'] then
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
    and private.json_int(p -> 'week_crate_days', 1, 30) is not null;
end;
$$;
revoke all on function private.season_settings_ok(jsonb) from public, anon, authenticated;

-- istniejące sezony dostają liczby z ADR 0099 (serwer zmienia ustawienia bez reguł admina, wpis w logu)
update public.seasons s
set settings = s.settings || '{"week_wins": 5, "week_crate_res": 300, "week_crate_gold": 20, "week_crate_days": 7,
  "league_gold": [0, 20, 30, 40, 50]}'::jsonb
where not s.settings ? 'league_gold';

-- Liga z Elo według progów sezonu: 0 Drewniana..5 Cesarska.
create function private.season_league(p_settings jsonb, p_rating integer)
returns smallint
language sql
immutable
set search_path = ''
as $$
  select count(*)::smallint from jsonb_array_elements(p_settings -> 'league_min') t
  where p_rating >= (t.value #>> '{}')::integer
$$;
revoke all on function private.season_league(jsonb, integer) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Dziennik wypłat i liga startowa
-- ---------------------------------------------------------------------------------------------

create table private.season_rewards (
  season integer not null references public.seasons (number),
  player_id uuid not null references public.players (id) on delete cascade,
  kind text not null check (kind in ('week', 'league')),
  -- numer tygodnia sezonu (od 1) albo liga (1 Kamienna..5 Cesarska)
  slot smallint not null check (slot >= 1),
  at timestamptz not null default now(),
  primary key (season, player_id, kind, slot)
);
comment on table private.season_rewards is
  'Nagrody w trakcie sezonu (#814): skrzynka tygodnia i złoto za awans, raz na tydzień / ligę. Pisze tylko serwer.';
create index season_rewards_player_idx on private.season_rewards (player_id);

alter table private.season_rewards enable row level security;
revoke all on private.season_rewards from public, anon, authenticated;
grant select, insert, update, delete on private.season_rewards to service_role;

alter table private.season_elo_at add column start_league smallint check (start_league between 0 and 5);
-- trwający sezon: pierwszy sezon zaczynał od 1000 Elo, późniejszy od ligi z chwili migracji
update private.season_elo_at e
set start_league = private.season_league(s.settings, case
  when not exists (select 1 from public.seasons x where x.status = 'settled' and x.number < e.season) then 1000
  else (select greatest(p.attack_rating, p.defense_rating) from public.players p where p.id = e.player_id) end)
from public.seasons s
where s.number = e.season;
alter table private.season_elo_at alter column start_league set not null;
comment on column private.season_elo_at.start_league is
  'Liga gracza przed pierwszą zmianą Elo w sezonie (#814): złoto za awans tylko za ligi powyżej niej.';

-- Zapis wypłaty i wiadomość w poczcie; nagroda bez niczego (same zera) tylko zapisuje wypłatę.
-- Zwraca false, gdy ta wypłata już była.
create function private.season_send_reward(p_season integer, p_player uuid, p_kind text, p_slot integer,
  p_title text, p_body text, p_reward integer[], p_days integer)
returns boolean
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  insert into private.season_rewards (season, player_id, kind, slot)
  values (p_season, p_player, p_kind, p_slot)
  on conflict do nothing;
  if not found then
    return false;
  end if;
  if p_reward[1] + p_reward[2] + p_reward[3] + p_reward[4] > 0 then
    insert into public.mail_messages (recipient_id, batch_id, title, body, reward, expires_at)
    values (p_player, gen_random_uuid(), p_title, p_body, p_reward, now() + make_interval(days => p_days));
  end if;
  return true;
end;
$$;
revoke all on function private.season_send_reward(integer, uuid, text, integer, text, text, integer[], integer)
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Złoto za awans
-- ---------------------------------------------------------------------------------------------

-- Wypłaca złoto za ligi powyżej startowej, do bieżącej, których gracz jeszcze nie dostał w sezonie.
create function private.season_league_rewards(p_season integer, p_player uuid)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_settings jsonb;
  v_start smallint;
  v_now smallint;
  v_gold integer;
  v_name text;
begin
  select s.settings into v_settings from public.seasons s where s.number = p_season;
  select e.start_league into v_start from private.season_elo_at e where e.season = p_season and e.player_id = p_player;
  select private.season_league(v_settings, greatest(p.attack_rating, p.defense_rating)) into v_now
  from public.players p where p.id = p_player;
  if v_settings is null or v_start is null or v_now is null then
    return;
  end if;
  for l in (v_start + 1)..v_now loop
    v_gold := private.json_int(v_settings -> 'league_gold' -> (l - 1), 0, 500);
    v_name := (array['Kamienna', 'Żelazna', 'Stalowa', 'Złota', 'Cesarska'])[l];
    perform private.season_send_reward(p_season, p_player, 'league', l, 'Awans: liga ' || v_name,
      format('Pierwszy awans do ligi %s w %s. sezonie. Nagroda: %s zł.',
        (array['Kamiennej', 'Żelaznej', 'Stalowej', 'Złotej', 'Cesarskiej'])[l], p_season, v_gold),
      array[0, 0, 0, coalesce(v_gold, 0)], 30);
  end loop;
end;
$$;
revoke all on function private.season_league_rewards(integer, uuid) from public, anon, authenticated;

-- Jak w `20261214100000_seasons.sql`, plus liga startowa przy pierwszej zmianie Elo w sezonie i złoto za awans.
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
  v_settings jsonb;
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
    select s.settings into v_settings from public.seasons s where s.number = v_season;
    v_cap := private.json_int(v_settings -> 'elo_pair_cap', 0, 100);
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
    -- liga startowa tylko przy pierwszej zmianie Elo gracza w sezonie
    insert into private.season_elo_at (season, player_id, at, start_league)
    select v_season, p.id, now(), private.season_league(v_settings, greatest(p.attack_rating, p.defense_rating))
    from public.players p
    where p.id = new.attacker_id or p.id = new.defender_id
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
  if v_season > 0 then
    perform private.season_league_rewards(v_season, new.attacker_id);
    perform private.season_league_rewards(v_season, new.defender_id);
  end if;
  return null;
end;
$$;

comment on function private.apply_pvp_rating() is
  'Ranking PvP (#27, #639, #814): po zakończeniu albo porzuceniu ataku na gracza zmienia Elo (K = 32); od sezonów tylko w trwającym sezonie, najwyżej elo_pair_cap razy na parę kont, ze złotem za awans do ligi.';
revoke all on function private.apply_pvp_rating() from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Skrzynka tygodnia
-- ---------------------------------------------------------------------------------------------

-- Atak stał się zaliczoną wygraną (wyzwalacz pilnuje warunku). Liczy zaliczone wygrane atakującego w tygodniu
-- sezonu, w którym atak się zaczął (różne cele), i przy `week_wins` wysyła skrzynkę.
create function private.season_week_crate()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.seasons;
  v_week integer;
  v_from timestamptz;
  v_wins integer;
  v_need integer;
  v_res integer;
  v_mult integer;
begin
  select * into s from public.seasons x
  where x.status = 'open' and x.begun_at is not null and new.started_at >= x.starts_at and new.started_at < x.ends_at;
  if not found then
    return null;
  end if;
  v_need := private.json_int(s.settings -> 'week_wins', 0, 100);
  if v_need is null or v_need = 0 then
    return null;
  end if;
  v_week := floor(extract(epoch from new.started_at - s.starts_at) / 604800)::integer + 1;
  v_from := s.starts_at + make_interval(days => 7 * (v_week - 1));
  -- dwie wygrane zaliczane naraz nie mogą się nawzajem przegapić: blokada wiersza atakującego
  perform 1 from public.players p where p.id = new.attacker_id for update;
  select count(distinct a.defender_id) into v_wins from public.attacks a
  where a.attacker_id = new.attacker_id and a.defender_id is not null
    and a.started_at >= v_from and a.started_at < least(v_from + interval '7 days', s.ends_at)
    and a.status = 'finished' and a.outcome_applied_at is not null
    and (a.verification is null or a.verification = 'verified')
    and coalesce((a.result ->> 'won')::boolean, false);
  if v_wins < v_need then
    return null;
  end if;
  select p.age + 1 into v_mult from public.players p where p.id = new.attacker_id;
  v_res := private.json_int(s.settings -> 'week_crate_res', 0, 500)::integer * v_mult;
  perform private.season_send_reward(s.number, new.attacker_id, 'week', v_week, 'Skrzynka tygodnia',
    format('Za %s wygranych PvP w %s. tygodniu %s. sezonu.', v_need, v_week, s.number),
    array[v_res, v_res, v_res, private.json_int(s.settings -> 'week_crate_gold', 0, 500)::integer],
    private.json_int(s.settings -> 'week_crate_days', 1, 30)::integer);
  return null;
end;
$$;
revoke all on function private.season_week_crate() from public, anon, authenticated;

create trigger attacks_season_week_crate
  after update of status, outcome_applied_at, verification on public.attacks
  for each row
  when (new.defender_id is not null and new.status = 'finished' and new.outcome_applied_at is not null
    and (new.verification is null or new.verification = 'verified')
    and coalesce((new.result ->> 'won')::boolean, false)
    and not (old.status = 'finished' and old.outcome_applied_at is not null
      and (old.verification is null or old.verification = 'verified')))
  execute function private.season_week_crate();
