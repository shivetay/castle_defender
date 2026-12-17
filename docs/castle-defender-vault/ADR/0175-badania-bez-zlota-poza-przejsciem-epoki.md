# ADR 0175: Badania bez złota poza technologiami przejścia epoki

- **Status:** przyjęty
- **Data:** 2026-12-17
- **Issue:** brak

## Kontekst

Od [[ADR/0125-koszt-i-czas-badan-z-miejsca-w-drzewku|ADR 0125]] technologie od epoki II kosztują złoto według gałęzi
(Atak 10%, Obrona 5%, Użyteczne 15%, Specjalne 30% sumy), a technologie łańcucha złota mają dopłatę 20/50/100/200/400 zł
([[ADR/0148-zloto-z-budynkow-kopalnia-odlewnia-mennica-bankowosc-podatek|ADR 0148]]). Złoto trudno zdobyć, więc to blokuje
postęp. Obowiązkowa droga III → IV (A9, A12, G32) kosztowała 1665 zł, czyli ok. 46 dni z w pełni rozbudowanych budynków
złota, a IV → V (O11, O13, O14, G33) 5630 zł, ok. 131 dni. Przeczy to zasadzie z [[Ekonomia i złoto]], że przejście
epoki i technologie ★ da się zdobyć bez płacenia.

## Decyzja

- Zwykła technologia nie kosztuje złota w żadnej epoce. Jego udział przechodzi na żywność, jak dotąd tylko w epoce I.
  Udziały drewno/kamień/żywność: Atak 45/15/40, Obrona 30/50/20, Gospodarka 50/25/25, Użyteczne 20/15/65,
  Specjalne 25/15/60.
- Technologia wymagana do przejścia do następnej epoki (`Ages.TRANSITION_TECHS`) kosztuje 5 zł w epoce II i +5 za każdą
  kolejną: G6 i G31 po 5, A12 i G32 po 10, O14 i G33 po 15. W epoce I (O1, G1, A7, G30) 0 zł. Liczby TYMCZASOWE.
- Dopłata łańcucha złota znika. Poziomy budynków złota dalej kosztują złoto (ADR 0148).
- Technologie po drodze do wymaganej (A9, O11, O13) liczą się jak zwykłe i złota nie kosztują.
- Czasy, drewno, kamień, doktryny i opłata 500 zł za zamianę perka władcy zostają bez zmian.
- Serwer przyjmuje stare i nowe ceny, dopóki `client_versions.min_code` nie przekracza 2400 (0.24.0), i 2 dni po
  jego podniesieniu, bo gracz po wymuszonej aktualizacji wysyła badania opłacone po starych cenach. Potem tylko nowe.

## Rozważane opcje

- **Złoto tylko w technologiach przejścia, stała mała kwota** (wybrana): odblokowuje postęp, a złoto zostaje znakiem progu epoki.
- **Bez złota, z dopłatą 50/100/200 zł w łańcuchu złota**: odrzucona przez właścicielkę, dopłata dalej za wysoka.
- **Złoto zdjęte tylko z drogi do przejścia**: odrzucona, bo technologie poza drogą zostałyby za drogie.
- **Nowe ceny na serwerze bez przejścia**: odrzucone, bo uczciwy zapis starej gry dostałby `economy_too_fast` albo
  `economy_hidden` i telefon cofnąłby zamek.
- **Przejście na stałą liczbę dni**: odrzucone, bo nie wiadomo, kiedy gracze zaktualizują grę; `min_code` mówi to wprost.
- **Koniec przejścia razem z `min_code`, bez 2 dni**: odrzucony, bo niezapisany postęp gracza po aktualizacji by przepadał.

## Konsekwencje

- Obowiązkowe przejścia kosztują w badaniach 10, 20 i 30 zł. Badania przestają być głównym wydatkiem złota.
- Technologie zużywają więcej żywności, najbardziej Specjalne. S14 potrzebuje 12 310 żywności (było 6155), więc przy
  jednym Magazynie w epoce III wymaga jego poziomu 14.
- W czasie przejścia serwer uznaje starą, mniejszą ilość żywności tylko za złoto, które w tym zapisie ubyło. Wybór tańszej
  ceny osobno dla każdego surowca pozwalałby dodawać i anulować badanie, dopisując sobie różnicę.
- G6 kosztowała dotąd 0 zł, więc w czasie przejścia serwer nie wymaga jej 5 zł i nie uznaje zwrotu 5 zł za anulowaną
  czekającą G6: taki zapis dostaje odmowę i stan zamku z serwera.
- Zwrot za anulowane badanie serwer liczy tylko po nowej cenie, bo inaczej dało się dopisać złoto. Gracz starej wersji,
  który anuluje czekające badanie ze złotem w cenie, dostanie odmowę zapisu i stan zamku z serwera. Badanie opłacone
  po starej cenie i anulowane w nowej grze oddaje żywność zamiast złota.
- Kolejność: migracja na produkcji, potem wydanie gry, potem `min_code` (`docs/PO-WYDANIU.md`, krok 6).
- Zwrot za anulowane badanie ponad pojemność magazynu przepada w grze, a serwer już to uwzględnia (`private.research_refund`).
- Kto gra bez sieci i zaktualizuje grę później niż 2 dni po podniesieniu `min_code`, może stracić postęp z badaniem
  opłaconym po starej cenie.
- Złota wydanego już na badania nie zwracamy.

## Dotknięte notatki

- [[Drzewko technologiczne]]: zasada kosztu i złoto technologii G30–G33.
- [[Ekonomia i złoto]]: badania jako wydatek złota.
- [[Balans]]: koszty badań.
- [[Otwarte pytania]]: wpis w „Ustalone”.
