-- Nicki graczy dla panelu admina (#895): zakładka „Zakupy” czyta zakupy, blokady i konta testowe z tabel, w których
-- jest samo id gracza.
--
-- `public.admin_player_names(p_ids)`: id i nick podanych graczy, najwyżej NAMES_MAX = 200 id naraz. SECURITY DEFINER
-- jak `admin_active_players`: admin nie czyta cudzych wierszy `players`, a grant dla `authenticated` odsłoniłby je
-- graczom. Funkcja sprawdza `public.is_admin()` przed odczytem; `anon` nie ma EXECUTE. Bez nowych danych o graczu.
-- Testy: `supabase/tests/database/admin_player_names_test.sql`.

create function public.admin_player_names(p_ids uuid[])
returns table (player_id uuid, nickname text)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not coalesce((select public.is_admin()), false) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if p_ids is null or cardinality(p_ids) > 200 then
    raise exception 'invalid_ids' using errcode = '22023';
  end if;
  return query select p.id, p.nickname from public.players p where p.id = any (p_ids);
end;
$$;
comment on function public.admin_player_names(uuid[]) is
  'Nicki graczy po id dla panelu admina (#895), najwyżej 200 id naraz. Tylko admin.';
revoke all on function public.admin_player_names(uuid[]) from public, anon, authenticated;
grant execute on function public.admin_player_names(uuid[]) to authenticated;
