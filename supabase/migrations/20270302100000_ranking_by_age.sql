-- Ranking każdej epoki (ADR 0177): `pvp_ranking` i `pve_ranking` dostają opcjonalne `p_age`, czyli epokę z zakładki
-- w oknie Rankingu. Bez niej liczy się epoka gracza, więc starsza gra i dotychczasowa Edge Function działają bez zmian.
-- Własny wiersz jest tylko w tabeli epoki gracza (liczą się gracze, którzy są w tej epoce teraz). Zwracane kolumny,
-- limit 20 wierszy i uprawnienia (tylko service_role) zostają. Nowa sygnatura: drop + create, bez drugiego przeciążenia,
-- bo wywołanie z dwoma argumentami byłoby niejednoznaczne.

drop function public.pvp_ranking(uuid, text);

create function public.pvp_ranking(p_player uuid, p_kind text, p_age smallint default null)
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
  if p_age is not null and p_age not between 0 and 9 then
    raise exception 'bad_age' using errcode = 'P0001';
  end if;
  select p.age into v_age from public.players p where p.id = p_player;
  if not found then
    return;
  end if;
  -- epoka z zakładki (ADR 0177); bez niej epoka gracza, jak dla starszych wersji gry
  v_age := coalesce(p_age, v_age);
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

comment on function public.pvp_ranking(uuid, text, smallint) is
  'Ranking PvP (#27): 20 najlepszych graczy z epoki p_age (null: epoka p_player, ADR 0177) w ataku albo obronie i własny wiersz p_player, gdy jest w tej epoce, z nagrodami za ligę (showcase, #641) i ligą bieżącą w trwającym sezonie (#640). Tylko dla service_role (Edge Function ranking).';
revoke all on function public.pvp_ranking(uuid, text, smallint) from public, anon, authenticated;
grant execute on function public.pvp_ranking(uuid, text, smallint) to service_role;

drop function public.pve_ranking(uuid);

create function public.pve_ranking(p_player uuid, p_age smallint default null)
returns table (
  place integer,
  nickname text,
  castle_name text,
  ruler text,
  points integer,
  is_me boolean,
  showcase jsonb
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_age smallint;
begin
  if p_player is null then
    return;
  end if;
  if p_age is not null and p_age not between 0 and 9 then
    raise exception 'bad_age' using errcode = 'P0001';
  end if;
  select p.age into v_age from public.players p where p.id = p_player;
  if not found then
    return;
  end if;
  -- epoka z zakładki (ADR 0177); bez niej epoka gracza, jak dla starszych wersji gry
  v_age := coalesce(p_age, v_age);

  return query
  with ranked as (
    select
      p.id,
      p.nickname,
      left(c.data -> 'profile' ->> 'castle_name', 16) as castle_name,
      left(coalesce(c.data -> 'profile' ->> 'ruler', ''), 20) as ruler,
      p.pve_points as points,
      -- remis: to samo miejsce; kolejność w remisie stała (id), żeby lista nie skakała
      rank() over (order by p.pve_points desc)::integer as place,
      row_number() over (order by p.pve_points desc, p.id) as ord
    from public.players p
    join public.castles c on c.player_id = p.id
    where p.age = v_age
      and char_length(coalesce(c.data -> 'profile' ->> 'castle_name', '')) > 0
      and p.pve_wins > 0
  )
  -- RANKING_TOP = 20
  select r.place, r.nickname, r.castle_name, r.ruler, r.points, r.id = p_player, private.player_showcase(r.id)
  from ranked r
  where r.ord <= 20 or r.id = p_player
  order by r.ord;
end;
$$;

comment on function public.pve_ranking(uuid, smallint) is
  'Ranking PvE (#242): 20 najlepszych graczy z epoki p_age (null: epoka p_player, ADR 0177) według punktów za zamki-boty i własny wiersz p_player, gdy jest w tej epoce, z nagrodami za ligę (showcase, #641). Tylko dla service_role (Edge Function ranking).';
revoke all on function public.pve_ranking(uuid, smallint) from public, anon, authenticated;
grant execute on function public.pve_ranking(uuid, smallint) to service_role;
