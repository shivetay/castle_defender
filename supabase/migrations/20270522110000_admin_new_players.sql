-- Nowi gracze w panelu admina (zakładka „Gracze”, podzakładka „Nowi (24 h)”).
--
-- `public.admin_new_players(p_page)`: konta założone w ostatnich 24 godzinach (`players.created_at`), od najnowszego,
-- po 50 na stronę (strony od 1). Obejmuje też konta bez zamku, bo to też rejestracja; mówi o tym `has_castle`.
-- `total` to liczba wszystkich takich kont, ta sama w każdym wierszu. Ostatnia aktywność jest pusta, gdy gracz nie ma
-- ani zamku, ani sesji.
--
-- SECURITY DEFINER jak `admin_active_players`: admin nie czyta cudzych wierszy, a grant dla `authenticated` odsłoniłby
-- je graczom. Funkcja sprawdza `public.is_admin()` przed odczytem; `anon` nie ma EXECUTE. Bez nowej tabeli i bez nowych
-- danych o graczu; wynik nie zawiera e-maila, IP ani urządzenia. Konto znika z listy razem z usunięciem (kaskada).
-- Testy: `supabase/tests/database/admin_new_players_test.sql`.

create function public.admin_new_players(p_page integer default 1)
returns table (
  player_id uuid,
  nickname text,
  age smallint,
  attack_rating integer,
  defense_rating integer,
  has_castle boolean,
  last_active_at timestamptz,
  created_at timestamptz,
  total integer
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not coalesce((select public.is_admin()), false) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if p_page is null or p_page < 1 or p_page > 10000 then
    raise exception 'invalid_page' using errcode = '22023';
  end if;
  return query
  select p.id, p.nickname, p.age, p.attack_rating, p.defense_rating,
    exists (select 1 from public.castles c where c.player_id = p.id),
    a.last_active_at, p.created_at, (count(*) over ())::integer
  from public.players p
  left join private.player_last_active() a on a.player_id = p.id
  where p.created_at > now() - interval '24 hours'
  order by p.created_at desc, p.id
  limit 50 offset (p_page - 1) * 50;
end;
$$;
comment on function public.admin_new_players(integer) is
  'Konta założone w ostatnich 24 h dla panelu admina, także bez zamku, po 50 na stronę. Tylko admin.';
revoke all on function public.admin_new_players(integer) from public, anon, authenticated;
grant execute on function public.admin_new_players(integer) to authenticated;

-- Komentarz z migracji `admin_active_players` nie obejmował nowej funkcji.
comment on function private.player_last_active() is
  'Ostatnia aktywność gracza: nowszy z czasów zapisu zamku i odświeżenia sesji. Tylko dla funkcji admin_active_players* i admin_new_players.';
