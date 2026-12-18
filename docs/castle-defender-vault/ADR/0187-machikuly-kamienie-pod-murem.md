# ADR 0187: O9 Machikuły: kamienie ranią każdego pod murem

- **Status:** przyjęty
- **Data:** 2026-12-18
- **Issue:** #445 (#103 PR 5 z 9)

## Kontekst

O9 Machikuły jest w drzewku od #442 (epoka III, po O5 i O6) z opisem „smoła i kamienie pod murem (efekt wkrótce)”,
ale bitwa go nie zna ([[ADR/0026-budynki-epoki-iii-kamien-od-poziomu-11|ADR 0026]], decyzja 1: efekt w osobnym PR).
Serwer zna O9 od migracji `defense_techs_age_three`. Wywiad z właścicielką: 18.12.2026 w #445, „tak, wszystkie”.

## Decyzja

1. **Efekt technologii, nie budynek.** Po zbadaniu O9 machikuły mają od razu wszystkie pasujące umocnienia, bez kosztu
   i budowy.
2. **Umocnienia:** Mur, baszty (także Basteja i Bastion) i Brama od poziomu 11 (`BattleConfig.MACHICOLATION_MIN_LEVEL`),
   dopóki stoją, także w epokach IV i V. Bez Wału, Hurdycji i donżonu (`BuildingTypes.has_machicolations`).
3. **Działanie:** co 2 s każdy atakujący na kratce, która styka się z takim umocnieniem bokiem albo po skosie, traci
   12 HP (tymczasowe). Raz, niezależnie od liczby umocnień obok. Strzelcy na murze nie są potrzebni.
4. **Kto jest bezpieczny:** jadący w Wieży oblężniczej i ci, którzy weszli na mur. Kot i Wóz wojenny osłaniają jak przed
   Wrzącą smołą. Machiny dostają normalnie.
5. **Bez smoły i podpalania.** Pułapka Wrząca smoła zostaje bez zmian, a obrażenia się sumują. Mistrz pułapek i Komes
   nie wzmacniają machikuł, bo to nie pułapka.
6. **Rysunek:** w bitwie z umocnienia leci kamień na trafionego (`Battle.FX_STONES`). Rysunki budynków bez zmian.

## Rozważane opcje

- **Efekt technologii** (wybrana): jak O5, O6 i O7, bez migracji; kto już zbadał O9, dostaje efekt od razu.
- **Kratka 1×1 na murze, jak Hurdycja**: odrzucona, bo wymaga nowego rodzaju budynku, kosztu i migracji.
- **Zużycie smoły ze Smolarni**: odrzucona, bo serwer musiałby rozliczać towar po każdej obronie.
- **Trafienie od każdego umocnienia osobno**: odrzucona, bo narożniki i grube mury mnożyłyby obrażenia.

## Konsekwencje

- **Gra:** długie stanie pod kamiennym murem kosztuje atakującego 6 HP/s na jednostkę. Zyskują ostrzał z dystansu, Kot
  i Wieża oblężnicza. Liczby są tymczasowe.
- **Kod:** `Battle._machicolations` w kroku bitwy, O9 w `battle_tech_codes`. Bez O9 przebieg bitwy się nie zmienia.
- **Serwer i dane graczy:** bez migracji i bez nowych pól o graczu. Zmiana bitwy wchodzi z nowym `sim_version`
  ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]), a pack weryfikacji musi być na serwerze przed APK.

## Dotknięte notatki

- [[Budynki/Obrona]], [[Drzewko technologiczne]]: efekt O9.
- [[Budynki/Gospodarka]], [[Klasy jednostek i produkcja]]: Smolarnia bez machikuł.
- [[Otwarte pytania]]: wpis w „Ustalone”.
