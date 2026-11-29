# ADR 0027: Donżon rośnie z epoką

- **Status:** przyjęty
- **Data:** 2026-11-29
- **Issue:** #103

## Kontekst

Donżon (Wieża grodowa, #120) jest celem każdego ataku. Gra stawia go na poziomie 1 i nie da się go
ulepszyć (karta ma tylko „Zamknij”). Serwer pilnuje tego wprost: `private.castle_buildings_problem` odrzucał
donżon (rodzaj 21) wyższy niż 1. Po [[ADR/0026-budynki-epoki-iii-kamien-od-poziomu-11|ADR 0026]] nazwa i rysunek
Donżonu epoki III zależą od poziomu 11+, więc na zamku gracza nie było ich widać. Wytrzymałość donżonu w bitwie
liczy się z poziomu (`BattleConfig.building_hp`, `LEVEL_HP_PERCENT`), więc w epoce III donżon na poziomie 1
był najsłabszym budynkiem zamku. [[Progresja budowy]] mówi: Wieża grodowa (I) → Wieża na kopcu (II) → Donżon (III).
Wywiad z właścicielką: 29.11.2026 w #103.

## Decyzja

1. Donżon rośnie poziomem (nazwa, rysunek, wytrzymałość). Obrys zostaje 2×2.
2. Poziom zmienia się tylko przy zmianie epoki: w chwili, gdy Dwór kończy przebudowę na nową epokę. Skok jest
   darmowy i natychmiastowy, bez kosztu i bez kolejki.
3. W danych (zapis, serwer) donżon trzyma **pierwszy poziom swojej epoki: 1, 6 albo 11**. Gracz widzi na karcie
   numer epoki: „poziom 1 / 2 / 3”.
4. Wytrzymałość w bitwie liczy się z poziomu tak jak u innych budynków (`LEVEL_HP_PERCENT`): epoka II ×4,6
   (poziom 6), epoka III ×12,6 (poziom 11) względem dzisiejszego donżonu. Liczby są tymczasowe.
5. Nazwy: **Wieża grodowa** (epoka I), **Wieża na kopcu** (II), **Donżon** (III). Rysunek epoki II zostaje
   (Wieża grodowa z proporcem epoki II), a epoki III to kamienny Donżon z ADR 0026.
6. Stare zamki dostają przy wczytaniu donżon swojej epoki. Serwer przyjmuje donżon nie wyższy niż pierwszy
   poziom epoki zamku (`private.castle_age`) i tylko na poziomie 1, 6 albo 11. Skok donżonu nie liczy się w czasie
   budowy (`private.build_need_ms`) ani w bilansie kosztu (`private.build_paid`).

## Rozważane opcje

- **W danych 1 / 6 / 11, na karcie numer epoki** (wybrana): nazwa, rysunek, wytrzymałość i tabele serwera biorą
  się z gotowej krzywej poziomów narastająco, bez osobnego liczenia donżonu.
- **W danych 1 / 2 / 3**: odrzucona. Poziom 2 to w grze I.2, więc rysunek, nazwa, wytrzymałość, siła zamku
  i SQL musiałyby przeliczać donżon osobno. Więcej miejsc na błąd, a efekt dla gracza ten sam.
- **Donżon rośnie z każdym poziomem Dworu**: odrzucona, właścicielka chce skoku tylko przy zmianie epoki.
- **Większy obrys donżonu**: odrzucona. Zmieniłby siatkę, zapisy i walidację na serwerze.
- **Tylko nazwa i rysunek, wytrzymałość bez zmian**: odrzucona, bo donżon w epoce III byłby najsłabszym budynkiem.

## Konsekwencje

- **Gra i balans:** atak na zamek epoki II i III jest trudniejszy, bo donżon ma ×4,6 i ×12,6 wytrzymałości.
  Liczby idą do playtestu. Boty (#433) dalej stawiają donżon na poziomie swojego zamku (bez zmian w tym PR).
- **Kod:** `BuildGrid.keep_level_for_age` i `BuildGrid.sync_keep_level` (po ukończeniu Dworu w `BuildQueue.update`
  i po wczytaniu w `SaveGame.from_dict`), `BuildingTypes.name_of` z nazwą epoki II i karta donżonu
  (`keep_status`).
- **Serwer:** migracja `20261129100000_keep_by_age.sql` (`castle_buildings_problem`, `build_need_ms`, `build_paid`)
  z testem pgTAP `keep_by_age_test.sql`. Migracja musi wejść **przed** wydaniem klienta, bo nowy klient zapisuje
  donżon 6 albo 11. Zmiana bitwy wchodzi z nowym `sim_version`
  ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]).
- **Bezpieczeństwo:** klient nie podniesie donżonu ponad epokę liczoną przez serwer i nie ustawi poziomu spoza
  1 / 6 / 11. Darmowy skok nie daje surowców ani czasu, bo donżon nie ma innych poziomów.
- **Dane graczy:** bez nowych pól.

## Dotknięte notatki

- [[Progresja budowy]]: donżon na pierwszym poziomie epoki, skok przy zmianie epoki.
- [[Budynki/Obrona]]: Wieża grodowa, Wieża na kopcu i Donżon jako jedna budowla rosnąca z epoką.
- [[Otwarte pytania]]: pytanie o poziom donżonu gracza przeniesione do „Ustalone”.
