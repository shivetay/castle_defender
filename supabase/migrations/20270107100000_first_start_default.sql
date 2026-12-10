-- ADR 0126: pierwszy start ataku zawsze domyślny (droga u dołu mapy), bez wyboru strony.
--
-- Od #834 (ADR 0110) gracz wybierał pierwszą stronę startu (`attacks.attack_side`) na każdej krawędzi, także bez
-- zwiadu. Teraz pierwszy start jest zawsze domyślny, a inną stronę daje tylko udany zwiad, jako drugi start
-- (`attacks.attack_side2`, bez zmian: `side_hidden` dla strony nieodsłoniętej).
--
-- - Nowy atak nie dostaje `attack_side`: `launch_attack` (także przez `begin_bot_attack`) z `p_side` innym niż null
--   kończy się `bad_side`. Sprawdza to wyzwalacz na `public.attacks`, więc działa na każdej drodze zapisu, a funkcje
--   startu ataku zostają bez zmian (kod błędu `bad_side` znają już Edge Functions i gra).
-- - Stare ataki z zapisaną stroną zostają jak są: wyzwalacz odrzuca tylko zmianę strony na inną niż null, więc
--   powtórka (`attack_replay`) i job workera nadal oddają ich stronę, a ponowienie `launch_attack` bez strony działa.
-- - Drugi start po stronie domyślnej serwer przyjmuje jak dotąd; jeśli trafi w kratkę pierwszego startu, bitwa
--   wpuszcza wszystkich z pierwszego (AttackSide.second_cell), a gra takiej strony nie proponuje.
--
-- Testy pgTAP: poprawione `attack_side_test.sql` (pierwsza strona zawsze `bad_side`, stare ataki ze stroną w powtórce
-- i jobie workera) i `second_attack_start_test.sql` (drugi start przy pierwszym domyślnym).

create function private.attack_side_default()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.attack_side is not null
      and (tg_op = 'INSERT' or new.attack_side is distinct from old.attack_side) then
    raise exception 'bad_side' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
revoke all on function private.attack_side_default() from public, anon, authenticated;

comment on function private.attack_side_default() is
  'ADR 0126: nowy atak bez pierwszej strony startu (attack_side zawsze null, start z drogi). Stare ataki ze stroną bez zmian. Wyzwalacz attacks_side_default.';

create trigger attacks_side_default before insert or update of attack_side on public.attacks
  for each row execute function private.attack_side_default();

comment on column public.attacks.attack_side is
  'Strona startu ataku (#601): 0 północ, 1 wschód, 2 południe, 3 zachód; null to strona domyślna (droga). Od ADR 0126 nowe ataki mają zawsze null (wyzwalacz attacks_side_default), a stronę mają tylko stare ataki.';
