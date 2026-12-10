# ADR 0125: Koszt i czas badań z miejsca w drzewku

- **Status:** przyjęty
- **Data:** 2026-12-10
- **Issue:** #954

## Kontekst

Od migracji `20261126065622_research_fixed_cost.sql` koszt i czas technologii są stałe w epoce
(`ResearchConfig.BASE_COST`, `BASE_TIME_S`). Drożeją tylko doktryny (×1,6 za każdą wcześniejszą doktrynę
epoki), a S14 Kancelaria władcy kosztuje i trwa ×3 (`TechTree.COST_FACTOR`, [[ADR/0054-perki-wladcy-epoki-iii-i-zamiana|ADR 0054]]).
Przez to A1 (bez wymagań) kosztuje tyle co A7 Strzemię ★ na końcu łańcucha G18 → G19 → A43 → A7,
a w epoce III A51 Rycerstwo (10 technologii po drodze) tyle co A9. Każda gałąź płaci też tym samym
zestawem surowców. Właścicielka zgłosiła to jako błąd (#954).

## Decyzja

Koszt i czas technologii zależą od epoki, miejsca w drzewku i gałęzi. Liczby są TYMCZASOWE.

- `d`: najdłuższy łańcuch wymagań w tej samej epoce; wymaganie z wcześniejszej epoki liczy się jako 1. Najwyżej 3.
- `n`: liczba wszystkich technologii po drodze (przechodnio, także z wcześniejszych epok). Najwyżej 10.
- Suma kosztu = suma epoki × (100 + 30·d + 10·n) / 100. Sumy epok: 200, 900, 3600, 14400 (dotychczasowe sumy `BASE_COST`).
- Czas = czas epoki × (100 + 40·d + 15·n) / 100. Czasy epok: 1 min, 30 min, 2 h, 4 h (dotychczasowe `BASE_TIME_S`).
- Technologia kluczowa ★: koszt i czas ×1,5. S14: dalej ×3 ponad wzór.
- Koszt surowca = suma kosztu × udział gałęzi / 100, zaokrąglony w dół do 5. Udziały (drewno/kamień/żywność/złoto):
  Atak 45/15/30/10, Obrona 30/50/15/5, Gospodarka 50/25/25/0, Użyteczne 20/15/50/15, Specjalne 25/15/30/30.
  W epoce I udział złota przechodzi na żywność.
- Umiejętności władcy liczy ten sam wzór, bez wyjątków.
- Doktryny (A1, A2, G1, G2, O25) to korzenie drzewka, więc ich suma kosztu się nie zmienia; dostają skład swojej gałęzi.
  ×1,6 za każdą kolejną doktrynę lub poziom epoki zostaje.
- Serwer nie liczy wzoru sam: dostaje gotową tabelę `kod → koszt, czas` w migracji, wygenerowaną z gry.
  Test Godota pilnuje, że tabela w migracji zgadza się z `ResearchConfig`.
- Badanie, które w zapisie było aktywne przed zmianą, serwer przyjmuje z czasem z zapisu, ale nie krótszym
  niż dotychczasowy czas epoki. Nowe badania sprawdza według nowych czasów.

## Rozważane opcje

- **Wzór z głębokości i liczby wymagań** (wybrana): nowa technologia sama dostaje sensowny koszt, a liczby da się stroić kilkoma stałymi.
- **Sama głębokość w epoce**: odrzucona, bo w epoce II wszystkie technologie mają głębokość 1 i byłyby znowu równe.
- **Ręczna tabela dla każdej technologii**: odrzucona, bo każda nowa technologia wymagałaby ręcznego balansu, a 93 liczby łatwo rozjechać.
- **Wzór liczony w SQL**: odrzucony, bo przechodnie wymagania w SQL łatwo policzyć inaczej niż gra; gotowa tabela z testem zgodności jest pewniejsza.

## Konsekwencje

- Technologie bez wymagań kosztują tyle co dotąd, reszta drożeje i trwa dłużej (epoka III do 7,4 h, S14 13,5 h, epoka IV do 11,6 h).
- Obrona płaci głównie kamieniem, Użyteczne żywnością, Specjalne częściej złotem; od epoki II badania kosztują złoto.
- Serwer: `private.research_spend`, `private.research_need_ms` i `private.research_head_ms` biorą koszt i czas z nowej tabeli.
  Reguły `economy_too_fast` i `research_too_fast` stają się dokładniejsze.
- Nowa technologia w `TechTree.TECHS` wymaga wiersza w tabeli serwera (nowa migracja); test zgodności to wymusza.

## Dotknięte notatki

- [[Drzewko technologiczne]]: zasada kosztu i czasu badań, koszt umiejętności władcy.
- [[Balans]]: sekcja 1.4, koszty badań.
- [[Otwarte pytania]]: wpis w „Ustalone”.
