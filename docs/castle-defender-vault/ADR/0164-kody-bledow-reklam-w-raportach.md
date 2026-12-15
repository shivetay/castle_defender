# ADR 0164: Numery błędów zgód Google i AdMob w komunikacie i w raportach błędów

- **Status:** przyjęty
- **Data:** 2026-12-15
- **Issue:** brak

## Kontekst

Gracz w Polsce widział przy pieczęci reklamy „Brak zgody na reklamy”, choć w AdMob komunikat zgód jest opublikowany,
a innym graczom reklamy działały. Gra pokazywała ten tekst także wtedy, gdy pytanie Google UMP w ogóle się nie wczytało
(sieć, bloker, błąd formularza). Numer błędu UMP i AdMob zostawał tylko w logu telefonu, więc przyczyny nie dało się
ustalić zdalnie. [[ADR/0048-raporty-bledow-z-gry|ADR 0048]] zbiera błędy z loggera Godota bez osobnych zdarzeń z kodu
sieciowego, a wtyczka Androida loguje poza nim.

## Decyzja

1. Wtyczka oddaje w `consent_finished` także etap i numer błędu UMP (`consent_update:2`, `consent_form:4`).
2. Błąd UMP bez zapisanej zgody daje komunikat „Nie wczytano zgody: sieć lub bloker”. „Brak zgody na reklamy”
   zostaje, gdy UMP nie zgłosił błędu, ale nie pozwala prosić o reklamy.
3. Komunikat o zgodzie, „Brak reklamy” i „Formularz zgód niedostępny” w Ustawieniach kończą się numerem błędu w nawiasie, żeby gracz mógł go podać.
4. Etap i numer (`DunholdAds load:3`) idą do raportów błędów jako rodzaj `error`. To wyjątek od ADR 0048. Obowiązują te same
   reguły: wyłącznik „Raporty błędów”, licznik zamiast powtórek, retencja 30 dni, kasowanie z kontem.
5. Raport nie ma nonce, id reklamy ani wyboru zgody gracza. `no_consent` znaczy tylko, że UMP nie pozwala prosić o reklamy.

## Rozważane opcje

- **Raporty błędów, które już są** (wybrana): bez migracji i nowej tabeli.
- **`push_error` w grze**: odrzucona, bo dokłada stos bez wartości i błąd w logu przy zwykłym braku reklamy.
- **Osobna tabela zdarzeń reklam**: odrzucona, za dużo danych i pracy jak na jeden numer.

## Konsekwencje

- W panelu błędów pojawią się wpisy `DunholdAds …`, także zwykły brak reklamy (`load:3`).
- Wtyczkę i grę trzeba wydać razem (AAR buduje CI przy każdym APK i AAB).
- Do ręcznego testu na telefonie: pierwsza reklama z prywatnym DNS blokującym Google i bez niego.

## Dotknięte notatki

- [[Backend PvP]], [[Serwer]].
