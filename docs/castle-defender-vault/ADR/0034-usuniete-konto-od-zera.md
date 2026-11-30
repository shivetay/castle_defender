# ADR 0034: Usunięte konto na serwerze: telefon zaczyna od zera na nowym koncie gościa

- **Status:** przyjęty
- **Data:** 2026-11-30
- **Issue:** #501

## Kontekst

Konto gracza może zniknąć z serwera, choć telefon nadal trzyma jego sesję. Dzieje się tak po ręcznym
usunięciu w dashboardzie, po `purge_inactive_guests`, po usunięciu konta przez gracza i po banie.
Do tej pory klient traktował każdy 409 przy zakładaniu zamku jako konflikt z innym telefonem. Kiedy
brakowało wiersza w `players`, PostgREST zwracał 409 z kodem `23503` (klucz obcy), a gra w kółko
próbowała GET i INSERT. Logi produkcji z 30.11.2026 pokazały 135 takich prób w ciągu 13 minut.

Do tego Edge Functions odpowiadają na sesję usuniętego konta 401 `unauthorized`, tak samo jak na wygasły
token. Po usunięciu konta Auth kasuje też jego tokeny odświeżania, więc odświeżenie zwykle zwraca
`refresh_token_not_found`, a nie `user_not_found`.

## Decyzja

- Konto jest **martwe**, gdy zakładanie zamku zwraca 409 z kodem `23503` albo gdy odświeżenie sesji
  zwraca dowolny kod z `DEAD_REFRESH_CODES`. Przy 409 `23505` zostaje ścieżka konfliktu.
- Odpowiedź 401 `unauthorized` z Edge Function wymusza odświeżenie sesji. Jeśli konta już nie ma,
  odświeżenie pada i to ono wykrywa martwe konto. Zmiana dotyczy tylko klienta.
- Przy martwym koncie telefon **zaczyna od zera**. Kasuje sesję, zapis zamku, `sync.json`, czekający
  wynik ataku i weryfikację, a z profilu seed, tożsamość, samouczek i datę ostatnio widzianej obrony.
  Ustawienia urządzenia (dźwięk, push), flagi i polityka wersji zostają. Potem gra zakłada nowe konto
  gościa i przechodzi onboarding.
- Po przeładowaniu sceny gracz raz widzi okienko „Konto usunięte” z tekstem „Twoje konto zniknęło
  z serwera. Zaczynasz od nowa.”.

## Rozważane opcje

- **Start od zera przy każdym martwym koncie** (wybrana): ta sama reguła dla wszystkich przyczyn, więc
  nie trzeba rozpoznawać `user_banned`. Dane usuniętego konta (zamek, nick) nie wracają na serwer,
  co pasuje do RODO.
- **Przeniesienie lokalnego zamku na nowe konto gościa**: odrzucone, bo zamek zbanowanego albo
  usuniętego na prośbę konta wracałby na serwer.
- **Reset tylko przy `user_not_found`/`user_banned`**: odrzucone, bo usunięte konto przy odświeżaniu
  zwykle daje `refresh_token_not_found`, więc wariant w praktyce nie łapałby usunięcia.
- **Osobny kod `account_gone` w Edge Functions**: odrzucone na razie. Wymaga wdrożenia funkcji, a
  wymuszone odświeżenie wystarcza.

## Konsekwencje

- Gość, który z innego powodu straci token odświeżania, też zaczyna od zera. Jego konto i tak było
  nie do odzyskania, a zamek na serwerze nie miał już właściciela.
- Konto Google nie przepada: po ponownym zalogowaniu Google gra proponuje przejście na jego zamek
  (ADR 0032).
- Nowe pola profilu gracza trzeba przypisać albo do konta (kasowane przy resecie), albo do urządzenia.

## Dotknięte notatki

- [[Serwer]]: zasada martwego konta przy Auth.
- [[Backend PvP]]: wiersz „Logowanie”.
