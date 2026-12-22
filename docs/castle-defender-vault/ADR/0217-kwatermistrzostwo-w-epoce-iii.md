# ADR 0217: Kwatermistrzostwo (U10) w epoce III: dwa badania naraz

- **Status:** przyjęty
- **Data:** 2026-12-22
- **Issue:** #1253

## Kontekst

[[ADR/0102-kolejka-badan-z-miejscami-za-zloto|ADR 0102]] zostawił drugie badanie naraz technologii U10 w epoce V. Właścicielka chce ją
od epoki III, razem z drugim placem budowy ([[ADR/0216-drugi-plac-budowy|ADR 0216]]).

## Decyzja

1. U10 (Użyteczne) przechodzi z epoki V do **epoki III** i nadal wymaga U6. Daje **dwa badania naraz**.
2. Koszt i czas **×3** (`TechTree.COST_FACTOR`): 4100 drewna, 3075 kamienia, 13 335 żywności, 13,5 h, bez złota. TYMCZASOWE.
3. Badania mogą być z tej samej gałęzi, także dwie doktryny. Wymagania muszą być już zbadane, jak dotąd.
4. Kolejka jest wspólna: 1 miejsce czekające za darmo i do 4 za złoto. Zwolnione miejsce bierze następne badanie, także
   offline, a drugie miejsce działa od chwili końca U10.
5. Perk władcy nadal nie czeka w kolejce, a naraz bada się najwyżej jeden. Dwa perki naraz mogłyby wybrać dwie linie.
6. Zapis zamku: drugie badanie w `research.active2`, w tym samym kształcie co `research.active`. Serwer przyjmuje je tylko
   z U10 (`bad_research_active`), liczy jego koszt i podwaja czas od poprzedniego zapisu. Zapis, w którym U10 dopiero się
   skończyło, liczy cały odstęp podwójnie.
7. Ekran badań i Kolejka pokazują oba badania w osobnych wierszach z czasem i paskiem. Bez U10 ekran się nie zmienia.

## Rozważane opcje

- **Epoka III po U6, wspólna kolejka** (wybrana): decyzja właścicielki.
- **Epoka V**: odrzucona, drugie badanie przychodziłoby, gdy większość drzewka jest już zbadana.
- **Tylko różne gałęzie albo jedna doktryna**: odrzucone, dodatkowa reguła, a koszt doktryn i tak rośnie z każdą.
- **Osobna kolejka dla każdego badania**: odrzucona, wymagałaby nowych miejsc i nowych cen.

## Konsekwencje

- Serwer zna tylko łączny czas badań. Spreparowany klient z U10 może skończyć jedno badanie dwa razy szybciej, ale łącznie
  nie zbada więcej niż uczciwy gracz.
- Gdy trwają dwa badania, ich wiersze zajmują w szczegółach technologii miejsce powiązań. Brakujące wymagania zostają widoczne.
- Dane graczy: jeden obiekt więcej w zapisie zamku, kasowany z kontem.
- Migracja `*_quartermasters.sql` idzie przed wydaniem gry.

## Dotknięte notatki

- [[Drzewko technologiczne]]: U10 i zasada liczby badań.
- [[Otwarte pytania]]: wpis w „Ustalone”.
