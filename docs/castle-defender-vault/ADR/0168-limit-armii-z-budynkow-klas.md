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
6. Każda fala ataku ma o 2 oddziały więcej, najwyżej 8: `AttackPlan.MAX_SQUADS_BY_AGE` = 5, 6, 7, 8, 8 w epokach I–V
   (było 3, 4, 5, 6, 7). Epoka VI, której jeszcze nie ma, zostaje przy 8. Fale dalej są dwie
   ([[ADR/0070-fale-ataku-i-rezerwy|ADR 0070]]). Ten sam limit sprawdza serwer (`begin_attack`).

| Zamek z jednym budynkiem każdego rodzaju | Było | Jest |
| --- | --- | --- |
| Epoka I, wszystko na poziomie 5 | 60 | 100 |
| Epoka V, wszystko na poziomie 25 | 215 | 415 |

| Najwięcej miejsc w ataku (2 fale) | I | II | III | IV | V |
| --- | --- | --- | --- | --- | --- |
| Było | 60 | 80 | 100 | 120 | 140 |
| Jest | 100 | 120 | 140 | 160 | 160 |

## Rozważane opcje

- **Kwatery 3 albo 5 za poziom**: 3 za mało widać, 5 zbliża jedne Kwatery do całego Dworu (125 do 165).
- **Także Warsztat machin i Chata tropicieli**: odrzucone, Warsztat podnosi już limit pułapek
  ([[ADR/0165-limit-pulapek-z-warsztatu-oblezniczego|ADR 0165]]).
- **Tylko najlepszy budynek danego rodzaju**: odrzucone, inna reguła niż w Kwaterach.
- **O 1 oddział na falę więcej**: odrzucone, w symulacji epoki I atak wygrał 0 z 10 bitew, a przy +2 oddziałach 4 z 10.
- **Atak proporcjonalny do obrony (ok. 5–13 oddziałów na falę)**: nie mieści się na ekranie planu (najwięcej 8).

## Konsekwencje

- Migracja musi być na produkcji przed wydaniem gry: bez niej serwer odrzuci zapis zamku z większą armią
  i większy atak (`army_over_limit`).
- Limit ataku rośnie wolniej niż limit armii (w epoce V 160 miejsc przy armii 415), więc większa armia
  wzmacnia głównie obronę. Do sprawdzenia przy pomiarze wygranych (#723).
- Kafelki oddziałów na ekranie planu są węższe od 6 oddziałów w 1. fali, żeby zmieściło się ich 8.
- Pełną armię ogranicza też utrzymanie w żywności, które się nie zmienia.
- Większe bitwy liczyły się za wolno, bo każda jednostka co krok przeglądała wszystkie inne. Szukanie wroga idzie
  teraz po siatce pól (`Battle._enemy_for`) i daje te same cele, więc przebieg bitew się nie zmienił.
- Budynki wojska nie mają limitu liczby, więc hamulcem są miejsce na mapie, koszt i żywność.

## Dotknięte notatki

- [[Balans]], [[Budynki/Załoga i administracja|Załoga i administracja]], [[Otwarte pytania]].
