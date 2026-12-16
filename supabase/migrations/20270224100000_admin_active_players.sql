-- Aktywni gracze w panelu admina (zakładka „Gracze”).
--
-- - `private.player_last_active()`: gracz z ostatnią aktywnością i tym, czy ma zamek. Aktywność to nowszy z dwóch
--   czasów serwera: zapis zamku (`castles.updated_at`, w trakcie gry pisze go tylko klient) i odświeżenie sesji
--   (`auth.sessions`, mniej więcej co godzinę gry). Gość bez zamku i bez sesji nie ma aktywności i wypada z wyniku.
-- - `public.admin_active_players_summary()`: liczba graczy z zamkiem aktywnych w ostatnich 15 minutach, 24 h,
--   7 i 30 dniach oraz osobno konta bez zamku aktywne w 30 dniach (np. goście po reinstalacji).
-- - `public.admin_active_players(p_days, p_page)`: lista graczy z zamkiem w oknie 1, 7 albo 30 dni, od ostatnio
--   aktywnego, po 50 na stronę (strony od 1).
--
-- `public.admin_*` są SECURITY DEFINER jak `admin_suspicious_players` (ADR 0122): admin nie ma dostępu do
-- `auth.sessions` ani cudzych zamków, a grant dla `authenticated` odsłoniłby je graczom. Sprawdzają
-- `public.is_admin()` przed odczytem i rzucają `forbidden` (42501) każdemu innemu; `anon` nie ma EXECUTE.
--
-- Bez nowej tabeli i bez nowych danych o graczu; wynik nie zawiera e-maila, IP ani urządzenia z sesji. Konto
-- znika z listy razem z usunięciem (kaskada).
-- Testy: `supabase/tests/database/admin_active_players_test.sql`.

create function private.player_last_active()
returns table (
  player_id uuid,
  last_active_at timestamptz,
  has_castle boolean
)
language sql
stable
set search_path = ''
as $$
  select a.id, a.at, a.has_castle
  from (
    select p.id, c.player_id is not null as has_castle, greatest(c.updated_at, s.at) as at
    from public.players p
    left join public.castles c on c.player_id = p.id
    left join (
      -- refreshed_at to timestamp bez strefy, w UTC
      select t.user_id, max(greatest(t.created_at, t.updated_at, t.refreshed_at at time zone 'UTC')) as at
      from auth.sessions t
      group by t.user_id
    ) s on s.user_id = p.id
  ) a
  where a.at is not null
$$;
comment on function private.player_last_active() is
  'Ostatnia aktywność gracza: nowszy z czasów zapisu zamku i odświeżenia sesji. Tylko dla funkcji admin_active_players*.';
revoke all on function private.player_last_active() from public, anon, authenticated, service_role;

create function public.admin_active_players_summary()
returns table (
  active_now integer,
  active_day integer,
  active_week integer,
  active_month integer,
  no_castle_month integer
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not (select public.is_admin()) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  return query
  select
    count(*) filter (where a.has_castle and a.last_active_at > now() - interval '15 minutes')::integer,
    count(*) filter (where a.has_castle and a.last_active_at > now() - interval '1 day')::integer,
    count(*) filter (where a.has_castle and a.last_active_at > now() - interval '7 days')::integer,
    count(*) filter (where a.has_castle)::integer,
    count(*) filter (where not a.has_castle)::integer
  from private.player_last_active() a
  where a.last_active_at > now() - interval '30 days';
end;
$$;
comment on function public.admin_active_players_summary() is
  'Liczniki aktywnych graczy dla panelu admina: 15 minut, 24 h, 7 i 30 dni oraz konta bez zamku. Tylko admin.';
revoke all on function public.admin_active_players_summary() from public, anon, authenticated;
grant execute on function public.admin_active_players_summary() to authenticated;

create function public.admin_active_players(p_days integer default 1, p_page integer default 1)
returns table (
  player_id uuid,
  nickname text,
  age smallint,
  attack_rating integer,
  defense_rating integer,
  last_active_at timestamptz,
  created_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not (select public.is_admin()) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if p_days is null or p_days not in (1, 7, 30) then
    raise exception 'invalid_window' using errcode = '22023';
  end if;
  if p_page is null or p_page < 1 or p_page > 10000 then
    raise exception 'invalid_page' using errcode = '22023';
  end if;
  return query
  select p.id, p.nickname, p.age, p.attack_rating, p.defense_rating, a.last_active_at, p.created_at
  from private.player_last_active() a
  join public.players p on p.id = a.player_id
  where a.has_castle and a.last_active_at > now() - make_interval(days => p_days)
  order by a.last_active_at desc, p.id
  limit 50 offset (p_page - 1) * 50;
end;
$$;
comment on function public.admin_active_players(integer, integer) is
  'Aktywni gracze z zamkiem dla panelu admina: okno 1, 7 albo 30 dni, po 50 na stronę. Tylko admin.';
revoke all on function public.admin_active_players(integer, integer) from public, anon, authenticated;
grant execute on function public.admin_active_players(integer, integer) to authenticated;
