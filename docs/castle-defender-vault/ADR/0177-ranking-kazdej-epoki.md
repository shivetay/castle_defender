# ADR 0177: Ranking każdej epoki do obejrzenia

- **Status:** przyjęty
- **Data:** 2026-12-17
- **Issue:** brak

## Kontekst

Ranking ataku, obrony (#27) i PvE (#242) pokazywał tylko graczy z epoki oglądającego, a epokę wybierał serwer.
[[ADR/0052-widocznosc-tresci-do-epoki-gracza|ADR 0052]] (pkt 6) zostawił ranking bez zmian. Gracz nie mógł zobaczyć,
kto prowadzi w innych epokach.

## Decyzja

- Atak, Obrona i PvE mają podzakładki epok w kolumnie po lewej: I, II, III, IV, czyli wszystkie epoki otwarte dla
  graczy (`Ages.OPEN_COUNT`). Epoka V dojdzie sama po otwarciu.
- Widzi je każdy gracz, także epoki wyższe niż jego. To wyjątek od reguły z ADR 0052.
- Na start otwiera się epoka gracza, a wybrana zostaje przy zmianie Atak / Obrona / PvE. Gdy gracz ogląda inną epokę,
  jego własną oznacza złoty znacznik, a dolny pasek mówi „Jesteś w rankingu epoki II”.
- Epok się nie miesza: nie ma wspólnej tabeli wszystkich epok.
- W tabeli epoki są gracze, którzy są w niej teraz. Po przejściu gracz przechodzi do tabeli następnej epoki.
- Sala chwały nie ma podzakładek, bo jest wspólna.
- Edge Function `ranking` przyjmuje opcjonalne `age` (0–4), a `pvp_ranking` i `pve_ranking` opcjonalne `p_age`. Bez nich
  liczy się epoka gracza, więc starsze wersje gry działają bez zmian.

## Rozważane opcje

- **Kolumna epok po lewej** (wybrana po makietach): zostają 4 wiersze na ekranie, a epoki we „Wytwórcach” w Buduj stoją
  tak samo.
- **Rząd epok pod tytułem**: odrzucony, zabiera jeden wiersz z czterech.
- **Wspólna tabela wszystkich epok**: odrzucona, bo gracze walczą tylko w swojej epoce
  ([[ADR/0010-dobor-pvp-tylko-w-tej-samej-epoce|ADR 0010]]) i punktów z różnych epok nie da się porównać.
- **Tylko epoki osiągnięte przez gracza**: odrzucone, podgląd wyższych epok jest celem zmiany.
- **Historia graczy w poprzednich epokach**: odrzucona, wymaga nowych danych (serwer ma jeden ranking na gracza).

## Konsekwencje

- Każdy zalogowany gracz może pobrać 20 najlepszych z dowolnej epoki: te same jawne pola co dotąd, bez id graczy.
- Migracja `20270302100000_ranking_by_age.sql` i funkcja `ranking` muszą być na produkcji przed wydaniem gry, bo stara
  funkcja odrzuca żądanie z `age`.
- Przy zmianie `Ages.COUNT` trzeba podnieść `MAX_AGE` w `ranking/index.ts` (pilnuje tego `test_ranking_board.gd`).

## Dotknięte notatki

- [[Przebudowa UI]]: kolumna epok w Rankingu.
- [[Otwarte pytania]]: wpis w „Ustalone”.
