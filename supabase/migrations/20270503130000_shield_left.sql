-- Tarcza przy portrecie władcy (#1234): gra pokazuje, ile jeszcze trwa tarcza po obronie (`public.shields`, 8 h).
-- Czas liczy serwer swoim zegarem, jak `newcomer_protection_left`, więc data w telefonie nie ma znaczenia.
-- SECURITY INVOKER: wiersz wołającego przepuszcza istniejąca polityka „shields: odczyt własnej tarczy”.

create function public.shield_left()
returns integer
language sql
stable
security invoker
set search_path = ''
as $$
  select coalesce(
    (select greatest(0, ceil(extract(epoch from s.until - now())))::integer
      from public.shields s where s.player_id = (select auth.uid())), 0)
$$;
comment on function public.shield_left() is
  'Ile sekund tarczy po obronie zostało wołającemu (#1234); 0: nie ma tarczy albo już minęła.';
revoke all on function public.shield_left() from public, anon, authenticated, service_role;
grant execute on function public.shield_left() to authenticated;
