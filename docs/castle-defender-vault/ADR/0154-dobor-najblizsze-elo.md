# ADR 0154: Dobór przeciwnika dokłada najbliższe Elo, gdy w ±100 jest mniej niż 3 celów

- **Status:** przyjęty
- **Zmieniony przez:** [[ADR/0162-zwiad-tylko-na-dostepny-cel|ADR 0162]] (zwiad sprawdza zasięg Elo, zwiadowany ma pierwszą kartę), [[ADR/0181-slabe-zamki-i-ochrona-do-gotowosci|ADR 0181]] (najbliższa siła zamiast Elo, próg 10%)
- **Data:** 2026-12-14
- **Issue:** brak (zgłoszenie z produkcji po wydaniu 0.16.0)

## Kontekst

[[ADR/0095-sezon-zeruje-zamki-nagrody-dziedzictwa|ADR 0095]] (punkt 9, #811) ustalił, że dobór przeciwnika
(`match_targets`) i start ataku (`begin_attack`) biorą tylko cele z Elo obrony ±100 od Elo ataku atakującego.
Po resecie zamków w 0.16.0 (`docs/wdrozenia/0.16.0.md`) zamek ma 4 z 23 kont, a Elo zostało. Gracz z Elo ataku 1110
miał cele z Elo obrony 1000, 1000 i 984, czyli żadnego w przedziale, więc widział same boty.

Klient sam podaje id celu w `start_attack`, więc start ataku nie może przyjąć szerszego zbioru niż ten, który dobór
może pokazać. Zwiad (`begin_scout`) i zatwierdzenie ataku (`launch_attack`) nie sprawdzają Elo, a klient
(`TargetSearch`) nie filtruje celów po Elo.

## Decyzja

1. Dostępny cel to gracz z tej samej epoki, z nazwanym zamkiem, bez tarczy, bez ataku w weryfikacji i bez ataku
   od tego atakującego w ostatnich 24 h (warunki bez zmian). Różnica to |Elo obrony celu − Elo ataku atakującego|.
2. Dobór pokazuje do 3 celów. Cele z różnicą do 100 (włącznie) są losowane i mają pierwszeństwo. Gdy jest ich
   mniej niż 3, brakujące miejsca zajmują dostępne cele o najmniejszej różnicy (remis losowo). Resztę kart, jak
   dotąd, uzupełniają zamki-boty w kliencie.
3. Start ataku na gracza przyjmuje cel z różnicą do 100 albo cel, dla którego dostępnych celów z mniejszą różnicą
   (w tym wszystkich z przedziału) jest mniej niż 3. Równoważnie: różnica nie większa niż zasięg
   `greatest(100, trzecia najmniejsza różnica wśród dostępnych celów)`, bez limitu przy mniej niż 3 dostępnych celach.
   To dokładnie zbiór celów, które dobór może w tej chwili pokazać.
4. Dobór i start ataku liczą to jedną listą i jednym zasięgiem w schemacie `private`: `private.match_candidates`
   i `private.match_reach` (tylko `service_role`). Liczby: przedział 100, 3 cele.
5. Odwet (#41, [[ADR/0105-odwet|ADR 0105]]) bez zmian: omija tarczę i Elo, nie omija epoki.
6. Limit 20 szukań na 10 minut i 10 startów na 10 minut bez zmian.

Zmienia punkt 9 [[ADR/0095-sezon-zeruje-zamki-nagrody-dziedzictwa|ADR 0095]] („tylko ±100”).

## Rozważane opcje

- **Dobór najbliższego Elo z regułą „mniej niż 3 celów z mniejszą różnicą” przy starcie** (wybrana): przy małej
  liczbie graczy każdy ma kogo atakować, a przy wielu graczach w przedziale nic się nie zmienia. Start ataku przyjmuje
  dokładnie to, co dobór może pokazać, więc podanie cudzego id nie otwiera całej epoki.
- **Przy mniej niż 3 celach w ±100 start przyjmuje każdy cel z epoki**: odrzucone. Klient sam podaje id celu, więc
  mocny gracz mógłby wybrać najsłabszy zamek epoki, którego dobór nigdy by mu nie pokazał.
- **Szerszy stały przedział (np. ±200)**: odrzucone. Po resecie różnice bywają większe niż jakikolwiek stały próg,
  a przy wielu graczach szerszy przedział psuje dopasowanie.
- **Zostawić ±100 i czekać na graczy**: odrzucone. Gracz z wyższym Elo zostaje z samymi botami.

## Konsekwencje

- Gra: gdy brakuje graczy o podobnym rankingu, karty pokazują najbliższych w epoce. Wynik Elo z takiej bitwy
  liczy się jak dotąd (K = 32), więc wygrana z dużo słabszym daje mało, a przegrana kosztuje dużo.
- Kod: migracja `20270206100000_match_nearest_elo.sql` (nowe `private.match_candidates`, `private.match_reach`,
  `match_targets` i `begin_attack` z nowym warunkiem), testy pgTAP `elo_matching_test.sql`. Migrację wgrywa CI.
- Bezpieczeństwo: klient dalej nie woła doboru ani funkcji w `private`; zasięg liczy serwer w transakcji startu.
  Między doborem a startem zbiór dostępnych celów może się zmienić (tarcza, cudzy atak w weryfikacji); start sprawdza
  stan z chwili startu, jak przy pozostałych warunkach.
- Dane graczy: bez nowych pól.

## Dotknięte notatki

- [[Backend PvP]]: wiersz „Dobór przeciwnika” opisuje dobieranie najbliższego Elo i regułę startu.
- [[Otwarte pytania]]: wpis w „Ustalone”.
- [[ADR/0095-sezon-zeruje-zamki-nagrody-dziedzictwa|ADR 0095]]: linia „Zmieniony przez”.
