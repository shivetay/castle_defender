# ADR 0222: Poziomy generała 4 i 5, drugi perk na poziomie 5

- **Status:** przyjęty
- **Data:** 2026-12-22
- **Issue:** #1264

## Kontekst

Projekt zakłada poziomy generała 1–5, a gra miała 1–3. Od epoki IV gracze mają generałów na najwyższym poziomie, więc PD i złoto
z PvP niczego im już nie dawały.

## Decyzja

Liczby są TYMCZASOWE.

1. **Poziom 4:** 500 PD i 250 złota, od epoki zamku IV. **Poziom 5:** 800 PD i 400 złota, od epoki V. Liczy się epoka zamku,
   nie generała, więc awansuje też generał z epoki I.
2. PD i złoto tylko z PvP, z tej samej puli złota z łupów co poziom 3. Serwer sprawdza pokrycie przy zapisie zamku.
3. **Poziom 4 nic nie daje**, jest krokiem do poziomu 5.
4. **Poziom 5 daje drugi perk dodatkowy** z tematu generała ([[ADR/0178-perki-generalow-wedlug-tematu|ADR 0178]]), inny niż
   pierwszy. Pierwszy wybór jest darmowy, zmiana kosztuje 50 złota za miejsce. W bitwie działają oba.
5. Drugi perk jest w zapisie jako `perk2`, tylko gdy jest wybrany.

## Rozważane opcje

- **Poziomy bez bramki epoki:** odrzucone, dawałyby dwa perki aktywnym graczom PvP już w pierwszych epokach.
- **Drugi perk z dowolnego tematu:** odrzucone, perki przestałyby pasować do roli generała, a mocne pary trudniej wyważyć.
- **Osobny licznik zmian drugiego perka na serwerze:** zbędny, obie zmiany kosztują 50 złota i liczy je `generals_restored`.

## Konsekwencje

- Serwer liczy poziomy z tabeli `private.general_levels()`, więc następna zmiana kosztu to jeden wiersz.
- W panelu Generałowie przycisk wiersza dzieli się na „Perk” i „Wyszkol”, gdy generał może jedno i drugie.
- Gra sprzed tej zmiany przycina poziom do 3. Gracz, który po awansie na 4 otworzy zamek w starej wersji i go zapisze, straci
  poziomy ponad 3. Wydanie z tą zmianą powinno podnieść `client_versions.min_code`.

## Dotknięte notatki

- [[Władca i generałowie]]: poziomy i pula perków.
- [[Otwarte pytania]]: wpis w „Ustalone”.
