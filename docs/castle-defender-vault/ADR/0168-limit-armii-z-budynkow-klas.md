# ADR 0168: Limit armii rośnie z Kwater i pozostałych budynków klas

- **Status:** przyjęty
- **Data:** 2026-12-16
- **Issue:** brak (prośba w sesji). Numer 0167 zajmują płatności w otwartym PR #1128.

## Kontekst

Ulepszenie Kwater dawało tylko 2 miejsca w armii za poziom, a Dwór drużyny, Plac łuczniczy i Masztalnia żadnego.
Dwór rośnie raz na epokę ([[ADR/0123-dwor-jeden-poziom-na-epoke|ADR 0123]]), więc w obrębie epoki gracz prawie nie
miał jak powiększyć armii.

## Decyzja

1. Kwatery dają 4 miejsca za poziom (było 2).
2. Dwór drużyny, Plac łuczniczy i Masztalnia dają po 2 miejsca za poziom.
3. Liczy się każdy gotowy budynek, także kolejny tego samego rodzaju. Plac budowy nic nie daje.
4. Miejsca z Dworu i garnizon zostają bez zmian. Liczby są tymczasowe.
5. Ten sam limit liczy serwer (`private.army_limit`).

| Zamek z jednym budynkiem każdego rodzaju | Było | Jest |
| --- | --- | --- |
| Epoka I, wszystko na poziomie 5 | 60 | 100 |
| Epoka V, wszystko na poziomie 25 | 215 | 415 |

## Rozważane opcje

- **Kwatery 3 albo 5 za poziom**: 3 za mało widać, 5 zbliża jedne Kwatery do całego Dworu (125 do 165).
- **Także Warsztat machin i Chata tropicieli**: odrzucone, Warsztat podnosi już limit pułapek
  ([[ADR/0165-limit-pulapek-z-warsztatu-oblezniczego|ADR 0165]]).
- **Tylko najlepszy budynek danego rodzaju**: odrzucone, inna reguła niż w Kwaterach.

## Konsekwencje

- Migracja musi być na produkcji przed wydaniem gry: bez niej serwer odrzuci zapis zamku z większą armią
  i większy atak (`army_over_limit`).
- Atak dalej ogranicza liczba oddziałów epoki w dwóch falach (60 miejsc w epoce I, 140 w epoce V), więc większa armia
  wzmacnia głównie obronę. Do sprawdzenia przy pomiarze wygranych (#723).
- Pełną armię ogranicza też utrzymanie w żywności, które się nie zmienia.
- Budynki wojska nie mają limitu liczby, więc hamulcem są miejsce na mapie, koszt i żywność.

## Dotknięte notatki

- [[Balans]], [[Budynki/Załoga i administracja|Załoga i administracja]], [[Otwarte pytania]].
