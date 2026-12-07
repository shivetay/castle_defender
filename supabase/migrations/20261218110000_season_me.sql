-- Liga i sezon w grze (#640, ustalenia w issue).
--
-- - `public.season_me(gracz)`: stan sezonu dla zakładki „Sezon” na Tablicy, odznaki ligi w panelu władcy i ekranu
--   „Nowy sezon”: zegar serwera, trwający albo zaplanowany sezon z ustawieniami, które gra pokazuje, własne Elo
--   i liga, zaliczone ataki, ataki z ostatnich dni sezonu, wygrane w tygodniu do skrzynki, wynik z ostatniego
--   rozliczonego sezonu i uprawnienia z `season_perks`. Woła ją tylko service_role z Edge Function `season`
--   (id gracza z tokenu): liczniki potrzebują wierszy `attacks`, których gracz nie czyta.
-- - Liczniki to te same reguły co `private.season_standing_rows` (minimum udziału, aktywność) i
--   `private.season_week_crate` (wygrane w tygodniu), liczone dla jednego gracza; test porównuje je z tabelą sezonu.
-- - `public.pvp_ranking` dostaje kolumnę `league`: liga bieżąca z `max(atak, obrona)` i progów trwającego sezonu,
--   bez spadku za aktywność (liczy go dopiero rozliczenie); poza trwającym sezonem null.
--
-- Bez nowych danych gracza, niczego nie zapisuje. pgTAP: `supabase/tests/database/season_me_test.sql`.

grant execute on function private.season_league(jsonb, integer) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Liczniki jednego gracza
-- ---------------------------------------------------------------------------------------------

-- Zaliczone ataki gracza w sezonie do `p_at` (limit na cel) i ataki z ostatnich `activity_days` dni (ten sam
-- limit); reguły jak w `private.season_standing_rows`.
create function private.season_player_attacks(p_season integer, p_player uuid, p_at timestamptz)
returns table (attacks integer, late_attacks integer)
language plpgsql
stable
set search_path = ''
as $$
declare
  s public.seasons;
  v_cap integer;
  v_days integer;
begin
  select * into s from public.seasons x where x.number = p_season;
  if not found then
    return query select 0, 0;
    return;
  end if;
  v_cap := private.json_int(s.settings -> 'target_cap', 1, 100);
  v_days := private.json_int(s.settings -> 'activity_days', 1, 60);

  return query
  with fair as (
    select a.started_at,
      row_number() over (partition by a.defender_id order by a.started_at, a.id) as k_all,
      count(*) filter (where a.started_at >= p_at - make_interval(days => v_days)) over (
        partition by a.defender_id order by a.started_at, a.id) as k_late
    from public.attacks a
    where a.attacker_id = p_player
      and a.defender_id is not null and a.status = 'finished'
      and a.verification is distinct from 'mismatch' and a.verification is distinct from 'failed'
      and a.started_at >= s.starts_at and a.started_at < p_at
  )
  select (count(*) filter (where f.k_all <= v_cap))::integer,
    (count(*) filter (where f.started_at >= p_at - make_interval(days => v_days) and f.k_late <= v_cap))::integer
  from fair f;
end;
$$;
revoke all on function private.season_player_attacks(integer, uuid, timestamptz) from public, anon, authenticated;
grant execute on function private.season_player_attacks(integer, uuid, timestamptz) to service_role;

-- Numer tygodnia sezonu w chwili `p_at` (od 1) i zaliczone wygrane gracza w tym tygodniu (różne cele); reguły jak
-- w `private.season_week_crate`.
create function private.season_player_week(p_season integer, p_player uuid, p_at timestamptz)
returns table (week integer, wins integer)
language plpgsql
stable
set search_path = ''
as $$
declare
  s public.seasons;
  v_week integer;
  v_from timestamptz;
begin
  select * into s from public.seasons x where x.number = p_season;
  if not found or p_at < s.starts_at then
    return query select 0, 0;
    return;
  end if;
  v_week := floor(extract(epoch from p_at - s.starts_at) / 604800)::integer + 1;
  v_from := s.starts_at + make_interval(days => 7 * (v_week - 1));
  return query
  select v_week, count(distinct a.defender_id)::integer
  from public.attacks a
  where a.attacker_id = p_player and a.defender_id is not null
    and a.started_at >= v_from and a.started_at < least(v_from + interval '7 days', s.ends_at)
    and a.status = 'finished' and a.outcome_applied_at is not null
    and (a.verification is null or a.verification = 'verified')
    and coalesce((a.result ->> 'won')::boolean, false);
end;
$$;
revoke all on function private.season_player_week(integer, uuid, timestamptz) from public, anon, authenticated;
grant execute on function private.season_player_week(integer, uuid, timestamptz) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Stan sezonu gracza
-- ---------------------------------------------------------------------------------------------

-- Czasy jako sekundy Unix (klient liczy odliczanie od `now` serwera, nie od zegara telefonu).
-- `season`: otwarty sezon (trwający albo zaplanowany) albo null; `running`: zaczęty i przed `ends_at`.
-- `me`: tylko w trwającym sezonie. `prev`: własny wynik z ostatniego rozliczonego sezonu (null bez wiersza).
-- `perks`: własne uprawnienia w otwartym sezonie (null przed tickiem albo bez zamku z tego sezonu).
create function public.season_me(p_player uuid)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  s public.seasons;
  v_now timestamptz := now();
  v_last integer;
  v_running boolean := false;
  v_season jsonb;
  v_me jsonb;
  v_prev jsonb;
  v_perks jsonb;
  v_rating integer;
  v_att integer;
  v_late integer;
  v_week integer;
  v_wins integer;
begin
  if p_player is null then
    raise exception 'bad_player' using errcode = 'P0001';
  end if;
  select max(x.number) into v_last from public.seasons x where x.status = 'settled';

  select * into s from public.seasons x where x.status = 'open';
  if found then
    v_running := s.begun_at is not null and v_now < s.ends_at;
    v_season := jsonb_build_object(
      'number', s.number,
      'starts_at', floor(extract(epoch from s.starts_at))::bigint,
      'ends_at', floor(extract(epoch from s.ends_at))::bigint,
      'running', v_running,
      'league_min', s.settings -> 'league_min',
      'min_attacks', private.json_int(s.settings -> 'min_attacks', 0, 1000),
      'activity_attacks', private.json_int(s.settings -> 'activity_attacks', 0, 100),
      'activity_days', private.json_int(s.settings -> 'activity_days', 1, 60),
      'week_wins', private.json_int(s.settings -> 'week_wins', 0, 100),
      'chest_mult', s.settings -> 'chest_mult',
      'general_league', private.json_int(s.settings -> 'general_league', 0, 6),
      'slot_league', private.json_int(s.settings -> 'slot_league', 0, 6),
      'slot_days', private.json_int(s.settings -> 'slot_days', 0, 60));

    select r.perk into v_perks from (
      select jsonb_build_object('welcome', k.welcome, 'league', k.league, 'chest_mult', k.chest_mult,
        'free_general', k.free_general,
        'extra_slot_until', floor(extract(epoch from k.extra_slot_until))::bigint) as perk
      from public.season_perks k where k.season = s.number and k.player_id = p_player
    ) r;
  end if;

  if v_running then
    select greatest(p.attack_rating, p.defense_rating) into v_rating from public.players p where p.id = p_player;
    if v_rating is not null then
      select a.attacks, a.late_attacks into v_att, v_late
      from private.season_player_attacks(s.number, p_player, v_now) a;
      select w.week, w.wins into v_week, v_wins from private.season_player_week(s.number, p_player, v_now) w;
      v_me := jsonb_build_object('rating', v_rating, 'league', private.season_league(s.settings, v_rating),
        'attacks', v_att, 'late_attacks', v_late, 'week', v_week, 'week_wins', v_wins);
    end if;
  end if;

  if v_last is not null then
    select jsonb_build_object('season', r.season, 'league', r.league, 'eligible', r.eligible, 'attacks', r.attacks,
      'demoted', r.demoted, 'top_place', r.top_place) into v_prev
    from public.season_results r where r.season = v_last and r.player_id = p_player;
  end if;

  return jsonb_build_object('now', floor(extract(epoch from v_now))::bigint, 'last_settled', coalesce(v_last, 0),
    'season', v_season, 'me', v_me, 'prev', v_prev, 'perks', v_perks);
end;
$$;
comment on function public.season_me(uuid) is
  'Liga i sezon w grze (#640): stan sezonu, własna liga, liczniki, wynik poprzedniego sezonu i uprawnienia p_player. Tylko dla service_role (Edge Function season).';
revoke all on function public.season_me(uuid) from public, anon, authenticated;
grant execute on function public.season_me(uuid) to service_role;

-- ---------------------------------------------------------------------------------------------
-- Liga w rankingu PvP (zwracane kolumny się zmieniają: drop + create)
-- ---------------------------------------------------------------------------------------------

drop function public.pvp_ranking(uuid, text);

create function public.pvp_ranking(p_player uuid, p_kind text)
returns table (
  place integer,
  nickname text,
  castle_name text,
  ruler text,
  points integer,
  is_me boolean,
  showcase jsonb,
  league smallint
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_age smallint;
  v_settings jsonb;
begin
  if p_player is null or p_kind is null or p_kind not in ('attack', 'defense') then
    raise exception 'bad_kind' using errcode = 'P0001';
  end if;
  select p.age into v_age from public.players p where p.id = p_player;
  if not found then
    return;
  end if;
  -- progi trwającego sezonu; poza nim bez ligi
  select s.settings into v_settings from public.seasons s
  where s.status = 'open' and s.begun_at is not null and now() < s.ends_at;

  return query
  with ranked as (
    select
      p.id,
      p.nickname,
      left(c.data -> 'profile' ->> 'castle_name', 16) as castle_name,
      left(coalesce(c.data -> 'profile' ->> 'ruler', ''), 20) as ruler,
      case when p_kind = 'attack' then p.attack_rating else p.defense_rating end as points,
      greatest(p.attack_rating, p.defense_rating) as rating,
      -- remis: to samo miejsce; kolejność w remisie stała (id), żeby lista nie skakała
      rank() over (order by case when p_kind = 'attack' then p.attack_rating else p.defense_rating end desc)::integer
        as place,
      row_number() over (order by case when p_kind = 'attack' then p.attack_rating else p.defense_rating end desc,
        p.id) as ord
    from public.players p
    join public.castles c on c.player_id = p.id
    where p.age = v_age
      and char_length(coalesce(c.data -> 'profile' ->> 'castle_name', '')) > 0
      and case when p_kind = 'attack' then p.attack_games else p.defense_games end > 0
  )
  -- RANKING_TOP = 20
  select r.place, r.nickname, r.castle_name, r.ruler, r.points, r.id = p_player, private.player_showcase(r.id),
    case when v_settings is not null then private.season_league(v_settings, r.rating) end
  from ranked r
  where r.ord <= 20 or r.id = p_player
  order by r.ord;
end;
$$;

comment on function public.pvp_ranking(uuid, text) is
  'Ranking PvP (#27): 20 najlepszych graczy z epoki p_player w ataku albo obronie i jego własny wiersz, z nagrodami za ligę (showcase, #641) i ligą bieżącą w trwającym sezonie (#640). Tylko dla service_role (Edge Function ranking).';
revoke all on function public.pvp_ranking(uuid, text) from public, anon, authenticated;
grant execute on function public.pvp_ranking(uuid, text) to service_role;
