# ADR 0072: Pikinier i Hakownik to ewolucje Halabardnika i Kusznika, a szarża łamie się na Pikinierze

- **Status:** przyjęty
- **Data:** 2026-12-04
- **Issue:** #622

## Kontekst

Epoka IV dostaje ciężką i strzelecką jednostkę z notatki [[Jednostki]]: Pikiniera (A24 Pika, Dom drużyny) i Hakownika
(A55 Rusznikarstwo, Strzelnica). Towary już są: pika (Kuźnia), napierśnik (Płatnerz) i kule (Strzałmistrz) z #621,
a hakownica (Rusznikarnia) z #620. Prochu jeszcze nie ma, bo Prochownia (#616) nie powstała. Vault podawał ścieżkę
Włócznik → Pikinier, ale Włócznik to lekka jednostka z Koszar, a Pikinier to ciężka z Domu drużyny. Notatka mówi,
że Pikinier „zatrzymuje szarże konnicy”, a w bitwie szarżę miał tylko Kopijnik (×2 w pierwszym uderzeniu).

## Decyzja

- **Ewolucje w obrębie budynku i klasy:** Halabardnik → Pikinier (A24 wymaga A23) i Kusznik → Hakownik (A55).
  Wpisy w `UnitTypes.EVOLUTIONS`. Zgodnie z [[ADR/0062-starsze-jednostki-nadal-do-szkolenia|ADR 0062]] starsi zostają
  do szkolenia, więc Dom drużyny ma 5 kafelków, a Strzelnica 4.
- **Statystyki z notatki** (TYMCZASOWE). Pikinier: klasa ciężka, HP 90, atak 12, zasięg 2, szybkość 2. Hakownik: klasa
  strzelecka, HP 45, atak 24, zasięg 5, szybkość 2.
- **Koszty** (TYMCZASOWE). Pikinier: 20 żywności + pika + napierśnik (3 żelaza pośrednio), utrzymanie 1/h, udźwig 5,
  szkolenie 70 s. Hakownik: 15 żywności + hakownica + 10 kul (3 żelaza pośrednio), utrzymanie 2/h, udźwig 5,
  szkolenie 75 s.
- **Proch później:** Hakownik wchodzi bez prochu w koszcie. Proch do kosztu (klient i serwer) dopisze #616 i przejmie
  kryterium „brak prochu blokuje rekrutację”. Brak towaru z kosztu i tak blokuje rekrutację.
- **Pikinier łamie szarżę:** ma ×2 przeciw konnicy jak drzewce (`UnitTypes.ANTI_CAVALRY`), a pierwsze uderzenie
  Kopijnika w Pikiniera nie dostaje ×2 szarży (`BattleConfig.CHARGE_STOPPERS`). Szarża przepada, bo to było pierwsze
  uderzenie. Kolejne jednostki z szarżą (Rycerz konny, Husarz) dostaną tę samą regułę.
- **Hakownik jest wolny:** przeładowuje jak Kusznik (`BattleConfig.SLOW_RELOAD_UNITS`). Pocisk rysuje się jak bełt.
  Kule ze zbrojowni w obronie (jak bełty, #504) to osobny ticket.
- **Serwer:** migracja `20261204150000_pikeman_arquebusier.sql` zna 31 rodzajów jednostek (epoka IV, A24 i A55, koszty,
  udźwig, utrzymanie, czas, siła obrony). Zachowanie w bitwie liczy ten sam kod GDScript, więc wydanie dostaje nowy
  `sim_version`. Boty i fale PvE nowych jednostek nie dostają.

## Rozważane opcje

- **Halabardnik → Pikinier, Kusznik → Hakownik** (wybrana): ten sam budynek i klasa, ta sama rola w nowszej epoce.
- **Włócznik → Pikinier** (z vaultu): odrzucona. Zmieniałaby budynek i klasę, a Koszary nie szkolą ciężkiej piechoty.
- **Najpierw Prochownia (#616), potem Pikinier i Hakownik:** odrzucona. Blokowałaby obie jednostki na ticket
  z osobną mechaniką (wybuch).
- **Towar Proch bez producenta:** odrzucona. Hakownika nie dałoby się wyszkolić aż do #616.
- **Tylko ×2 przeciw konnicy, bez łamania szarży:** odrzucona. Halabardnik ma to samo, a notatka daje Pikinierowi
  wyraźną rolę przeciw szarży.

## Konsekwencje

- Serwer potrzebuje migracji przed klientem z #622. Starszy klient działa dalej.
- Dom drużyny ma 5 kafelków, Strzelnica 4. Przy kolejnych ewolucjach trzeba pilnować miejsca na ekranie Wojsko
  (wytyczne w #519).
- #616 dopisze proch do kosztu Hakownika w kliencie i w nowej wersji `private.unit_goods_cost`.

## Dotknięte notatki

- [[Jednostki]]: Pikinier i Hakownik jako następcy Halabardnika i Kusznika.
- [[Klasy jednostek i produkcja]]: zasada ewolucji i koszty jednostek epoki IV.
- [[Drzewko technologiczne]]: A24 i A55 odblokowują jednostki.
- [[Otwarte pytania]]: ustalenie z #622 w sekcji „Ustalone”.
- [[ADR/README|ADR]]: wiersz 0072.
