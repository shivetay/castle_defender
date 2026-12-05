# ADR 0099: Progi sezonu

- **Status:** przyjęty
- **Data:** 2026-12-05
- **Issue:** #639, #814, #440 (epik #45)

## Kontekst

[[ADR/0095-sezon-zeruje-zamki-nagrody-dziedzictwa|ADR 0095]] i [[ADR/0098-drabinka-nagrod-lig|ADR 0098]]
zostawiły liczby jako TYMCZASOWE: progi lig, minimum udziału, wymóg aktywności, cotygodniową skrzynkę
i złoto za awans. [[ADR/0096-wladcy-sezonu-1-draft-top-4|ADR 0096]] dawał władców top 4 bez dolnego progu.

Fakty z kodu:

- Elo: K = 32, start 1000. Wygrana z równym daje +16, więc do Żelaznej (1050) trzeba ok. 4 wygranych netto,
  a do Cesarskiej (1400) ok. 25–30 (`20261120072817_pvp_ranking.sql`).
- Nie ma dziennego limitu ataków. Ogranicza je odbudowa armii, tarcza obrońcy (8 h po ≥ 30% zniszczeń) i zasada
  „ten sam cel raz na 24 h” (`match_targets`).
- W Sezonie 1 każdy zaczyna z 1000 Elo, czyli w Kamiennej.
- Odbiór z poczty nie uda się przy pełnym magazynie ([[ADR/0025-poczta-wladcy|ADR 0025]]).
- Na starcie graczy będzie mało.

## Decyzja

Wszystkie liczby są TYMCZASOWE i ustawiane w panelu admina (#440).

**Progi lig** (Elo `max(attack_rating, defense_rating)`)

| Liga | Elo |
|---|---|
| Drewniana | < 900 |
| Kamienna | 900–1049 |
| Żelazna | 1050–1149 |
| Stalowa | 1150–1249 |
| Złota | 1250–1399 |
| Cesarska | ≥ 1400 |

**Minimum udziału:** 10 ataków PvP przeprowadzonych przez gracza i rozliczonych przez serwer. Obrony i ataki
porzucone się nie liczą. Na ten sam cel liczą się najwyżej 3 ataki w sezonie.

**Wymóg aktywności:** gracz bez 3 ataków PvP w ostatnich 7 dniach sezonu spada o jedną ligę, nigdy poniżej
Drewnianej.

**Cotygodniowa skrzynka:** za 5 wygranych PvP w tygodniu sezonu. Wygrana liczy się jak w Elo, a wygrana z tym
samym celem tylko raz na tydzień. Tygodnie liczy się od startu sezonu (dni 1–7, 8–14…). Zawartość: 300 drewna,
300 kamienia i 300 żywności razy numer epoki zamku oraz 20 zł, ważna 7 dni.

**Złoto za awans:** Żelazna 20 zł, Stalowa 30, Złota 40, Cesarska 50. Tylko za ligi powyżej tej, w której
gracz zaczął sezon, i za każdą raz w sezonie.

**Top 4 a władcy:** władcę w drafcie dostaje tylko gracz z top 4, który jest co najmniej w Złotej (≥ 1250).
Gdy takich graczy jest mniej niż 4, niewykorzystani władcy nie są przyznawani w tym sezonie
(zmienia ADR 0096).

**Ustawienia sezonu**

- Progi, minimum udziału, wymóg aktywności, skrzynki, mnożniki skrzyni na nowy sezon, złoto za awans,
  14 dni miejsca w kolejce i limit 3 Elo dla pary kont są zapisane w danych sezonu.
- Admin zmienia je do początku zamykania sezonu (godzina przed końcem). Potem są zamrożone. Każdy sezon ma
  swoją kopię, a zmiany trafiają do logu audytu.

## Rozważane opcje

- **Progi z #319** (wybrane): proste i czytelne. Rozkład sprawdzamy pod koniec Sezonu 1.
- **Ligi według percentyla**: odrzucone na start. Trudniej wyjaśnić graczowi, dlaczego spadł bez porażki.
- **Obrony w minimum udziału**: odrzucone, bo są bierne i łatwo je nabić drugim kontem.
- **Tygodnie kalendarzowe**: odrzucone, bo pierwszy i ostatni tydzień byłyby niepełne.
- **Złoto za każde wejście do ligi**: odrzucone, bo spadek i ponowny awans dawałyby drugą wypłatę.
- **Top 4 bez progu**: odrzucone, bo przy małej liczbie graczy władcę dostałby ktoś z Kamiennej.

## Konsekwencje

- Rozliczenie sezonu (#639) liczy ligę, aktywność, minimum udziału i top 4 z zamrożonych ustawień sezonu.
- Cotygodniowa skrzynka i złoto za awans (#814) liczy serwer, wysyła poczta.
- Panel admina (#440) edytuje ustawienia sezonu do zamykania i zapisuje zmiany w logu audytu.
- Władców może być w sezonie mniej niż 4.

## Dotknięte notatki

- [[Backend PvP]]: progi i ustawienia sezonu.
- [[Ekonomia i złoto]]: cotygodniowa skrzynka i złoto za awans.
- [[Władca i generałowie]]: top 4 od Złotej.
- [[Otwarte pytania]]: progi ustalone.
