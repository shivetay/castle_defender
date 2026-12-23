-- ADR 0232: pierwszy start ataku (fale 1 i 3) na stronie odsłoniętej zwiadem.
--
-- Od ADR 0127 wyzwalacz `attacks_side_default` odrzucał każdą pierwszą stronę (`attacks.attack_side`), więc zwiad dawał
-- wybór tylko falom 2 i 4 (`attack_side2`). Teraz obie grupy fal wybierają stronę według tej samej reguły:
--
-- - null: strona domyślna (droga u dołu mapy), jak dotąd, bez zwiadu.
-- - 0..3 przy ataku na gracza: tylko strona odsłonięta zwiadem atakującego zapisanym na serwerze
--   (`private.attack_side_scouted`, jak drugi start), inaczej `side_hidden`.
-- - 0..3 na zamku-bocie: `bad_side`, bez zmian (jeden start z drogi).
--
-- Zakres 0..3, równe strony i wersję symulacji sprawdza jak dotąd `launch_attack`. Sprawdzenie zwiadu zostaje
-- w wyzwalaczu na `public.attacks`, więc działa na każdej drodze zapisu, a funkcje startu ataku się nie zmieniają.
-- Edge Functions i gra znają już oba kody błędów. Bitwa zna stronę startu od #601, więc nie ma nowego `sim_version`.
-- Migrację wgrywa się PRZED wydaniem gry z wyborem strony: stary serwer odrzuca ją jako `bad_side`.
--
-- Testy pgTAP: `attack_side_test.sql`, `second_attack_start_test.sql`.

drop trigger attacks_side_default on public.attacks;
drop function private.attack_side_default();

create function private.attack_side_check()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.attack_side is null or (tg_op = 'UPDATE' and new.attack_side is not distinct from old.attack_side) then
    return new;
  end if;
  if new.bot_idx is not null then
    raise exception 'bad_side' using errcode = 'P0001';
  end if;
  if not private.attack_side_scouted(new, new.attack_side) then
    raise exception 'side_hidden' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
revoke all on function private.attack_side_check() from public, anon, authenticated;

comment on function private.attack_side_check() is
  'ADR 0232: pierwsza strona startu (attack_side) tylko odsłonięta zwiadem atakującego (side_hidden), na zamku-bocie żadna (bad_side); null to droga. Stare ataki ze stroną bez zmian. Wyzwalacz attacks_side_check.';

create trigger attacks_side_check before insert or update of attack_side on public.attacks
  for each row execute function private.attack_side_check();

comment on column public.attacks.attack_side is
  'Strona startu fal 1 i 3 (#601, ADR 0232): 0 północ, 1 wschód, 2 południe, 3 zachód; tylko po zwiadzie tej strony; null to strona domyślna (droga). Tylko dla serwera.';
