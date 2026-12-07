-- Tabela sezonu dla panelu admina (#440, ustalenia w issue).
--
-- - `private.season_standing_rows(sezon, chwila)`: wynik każdego gracza z bitwą PvP liczony na daną chwilę
--   (Elo `max(atak, obrona)`, liga z progów sezonu po spadku za brak aktywności, zaliczone ataki, minimum udziału,
--   miejsce w top 4). Jedno źródło reguł: rozliczenie (`private.settle_season`, chwila = `ends_at`) i podgląd
--   trwającego sezonu (chwila = teraz) liczą to samo.
-- - `public.admin_season_standings(sezon, limit)`: tabela dla panelu. Sezon rozliczony z `season_results`, trwający
--   na bieżąco. Woła ją tylko service_role z Edge Function `admin_seasons`, która sprawdza `app_metadata.role`
--   (jak `admin_mail`): tabela potrzebuje cudzych wierszy `players`, `attacks` i `private.season_elo_at`.
--
-- Bez nowych danych gracza. pgTAP: `supabase/tests/database/season_standings_test.sql`.

create function private.season_standing_rows(p_season integer, p_at timestamptz)
returns table (
  player_id uuid,
  rating integer,
  attack_rating integer,
  defense_rating integer,
  league smallint,
  demoted boolean,
  attacks smallint,
  eligible boolean,
  top_place smallint,
  ord bigint
)
language plpgsql
stable
set search_path = ''
as $$
#variable_conflict use_column
declare
  s public.seasons;
  v_cap integer;
  v_days integer;
  v_act integer;
  v_min integer;
  v_top_league integer;
  v_top_count integer;
begin
  select * into s from public.seasons x where x.number = p_season;
  if not found then
    return;
  end if;
  v_cap := private.json_int(s.settings -> 'target_cap', 1, 100);
  v_days := private.json_int(s.settings -> 'activity_days', 1, 60);
  v_act := private.json_int(s.settings -> 'activity_attacks', 0, 100);
  v_min := private.json_int(s.settings -> 'min_attacks', 0, 1000);
  v_top_league := private.json_int(s.settings -> 'top_league', 0, 5);
  v_top_count := private.json_int(s.settings -> 'top_count', 0, 100);

  return query
  with fair as (
    -- ataki na gracza zakończone w sezonie do `p_at`, bez porzuconych i bez niezgodnej weryfikacji
    select a.attacker_id, a.defender_id, a.started_at,
      row_number() over (partition by a.attacker_id, a.defender_id order by a.started_at, a.id) as k_all,
      count(*) filter (where a.started_at >= p_at - make_interval(days => v_days)) over (
        partition by a.attacker_id, a.defender_id order by a.started_at, a.id) as k_late
    from public.attacks a
    where a.defender_id is not null and a.status = 'finished'
      and a.verification is distinct from 'mismatch' and a.verification is distinct from 'failed'
      and a.started_at >= s.starts_at and a.started_at < p_at
  ), counts as (
    select f.attacker_id as player_id,
      count(*) filter (where f.k_all <= v_cap) as n_all,
      count(*) filter (where f.started_at >= p_at - make_interval(days => v_days) and f.k_late <= v_cap) as n_late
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
  ), res as (
    select l.id, l.rating, l.attack_rating, l.defense_rating,
      l.league0 - case when l.n_late < v_act and l.league0 > 0 then 1 else 0 end as league,
      l.n_late < v_act and l.league0 > 0 as demoted,
      least(l.n_all, 32767) as n_all,
      l.n_all >= v_min as eligible,
      e.at
    from leagues l
    left join private.season_elo_at e on e.season = p_season and e.player_id = l.id
  ), ranked as (
    -- kolejność tabeli i top 4: Elo, przy remisie wcześniejsza ostatnia zmiana Elo w sezonie, potem id
    select r.*,
      row_number() over (order by r.rating desc, r.at asc nulls last, r.id) as ord,
      case when r.eligible and r.league >= v_top_league then
        row_number() over (partition by (r.eligible and r.league >= v_top_league)
          order by r.rating desc, r.at asc nulls last, r.id)
      end as top
    from res r
  )
  select r.id, r.rating, r.attack_rating, r.defense_rating, r.league::smallint, r.demoted, r.n_all::smallint,
    r.eligible, case when r.top <= v_top_count then r.top::smallint end, r.ord
  from ranked r;
end;
$$;

comment on function private.season_standing_rows(integer, timestamptz) is
  'Sezony (#639, #440): wynik gracza w sezonie na chwilę p_at (liga po spadku, ataki, minimum udziału, top 4). Wspólne dla rozliczenia i panelu.';
revoke all on function private.season_standing_rows(integer, timestamptz) from public, anon, authenticated;
grant execute on function private.season_standing_rows(integer, timestamptz) to service_role;

-- Rozliczenie jak w `20261214100000_seasons.sql`, ale wyniki z `private.season_standing_rows` na chwilę `ends_at`.
create or replace function private.settle_season(p_season integer)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.seasons;
  v_keep numeric;
begin
  select * into s from public.seasons x where x.number = p_season and x.status = 'open' for update;
  if not found or now() < s.ends_at then
    return;
  end if;
  v_keep := (s.settings ->> 'soft_reset')::numeric;

  insert into public.season_results (season, player_id, rating, attack_rating, defense_rating, league, demoted,
    attacks, eligible, top_place)
  select p_season, r.player_id, r.rating, r.attack_rating, r.defense_rating, r.league, r.demoted, r.attacks,
    r.eligible, r.top_place
  from private.season_standing_rows(p_season, s.ends_at) r;

  update public.players p
  set attack_rating = round(1000 + v_keep * (p.attack_rating - 1000))::integer,
    defense_rating = round(1000 + v_keep * (p.defense_rating - 1000))::integer,
    attack_games = 0, defense_games = 0
  where p.attack_rating <> 1000 or p.defense_rating <> 1000 or p.attack_games > 0 or p.defense_games > 0;

  update public.seasons x set status = 'settled', settled_at = now() where x.number = p_season;
end;
$$;
revoke all on function private.settle_season(integer) from public, anon, authenticated;

-- Tabela sezonu dla panelu: `p_limit` pierwszych miejsc (1..500). Rozliczony z `season_results`, otwarty po starcie
-- na bieżąco (chwila = teraz, najpóźniej `ends_at`), zaplanowany i anulowany: pusto.
create function public.admin_season_standings(p_season integer, p_limit integer default 100)
returns table (
  place integer,
  player_id uuid,
  nickname text,
  rating integer,
  attack_rating integer,
  defense_rating integer,
  league smallint,
  demoted boolean,
  attacks smallint,
  eligible boolean,
  top_place smallint
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  s public.seasons;
begin
  if p_season is null or p_limit is null or p_limit not between 1 and 500 then
    raise exception 'bad_args' using errcode = 'P0001';
  end if;
  select * into s from public.seasons x where x.number = p_season;
  if not found then
    raise exception 'season_not_found' using errcode = 'P0001';
  end if;

  if s.status = 'settled' then
    return query
    select t.place::integer, t.player_id, p.nickname, t.rating, t.attack_rating, t.defense_rating, t.league,
      t.demoted, t.attacks, t.eligible, t.top_place
    from (
      select r.*, row_number() over (order by r.rating desc, e.at asc nulls last, r.player_id) as place
      from public.season_results r
      left join private.season_elo_at e on e.season = r.season and e.player_id = r.player_id
      where r.season = p_season
    ) t
    join public.players p on p.id = t.player_id
    where t.place <= p_limit
    order by t.place;
  elsif s.status = 'open' and s.begun_at is not null then
    return query
    select r.ord::integer, r.player_id, p.nickname, r.rating, r.attack_rating, r.defense_rating, r.league,
      r.demoted, r.attacks, r.eligible, r.top_place
    from private.season_standing_rows(p_season, least(now(), s.ends_at)) r
    join public.players p on p.id = r.player_id
    where r.ord <= p_limit
    order by r.ord;
  end if;
end;
$$;

comment on function public.admin_season_standings(integer, integer) is
  'Sezony (#440): tabela sezonu dla panelu (miejsce, nick, Elo, liga, ataki, minimum udziału, top 4). Tylko service_role (Edge Function admin_seasons).';
revoke all on function public.admin_season_standings(integer, integer) from public, anon, authenticated;
grant execute on function public.admin_season_standings(integer, integer) to service_role;
