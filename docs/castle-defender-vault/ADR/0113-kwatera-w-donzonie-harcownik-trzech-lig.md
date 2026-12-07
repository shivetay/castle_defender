# ADR 0113: Kwatera weteranów w Donżonie, Harcownik dla trzech lig

- **Status:** przyjęty
- **Data:** 2026-12-07
- **Issue:** #817 (epik #45)

## Kontekst

[[ADR/0097-harcownik-i-kwatera-weteranow|ADR 0097]] dał Kwaterę weteranów jako osobny budynek 2×2, a
[[ADR/0098-drabinka-nagrod-lig|ADR 0098]] dał Harcownika tylko Złotej i Cesarskiej. Przy tickecie właścicielka
dopisała, że Kwatera ma być częścią donżonu, a jednostkę mają dostać trzy ligi. Do tego reguła „omija wolne cele”
z ADR 0097 była niejasna, a zachowanie odskoku nie miało liczb.

Fakty z kodu:

- Donżon (`BuildingTypes.Kind.KEEP`) stoi od epoki I, jest unikalny, nie ma poziomów do ulepszania (poziom idzie
  z epoką) i jego karta ma tylko „Zamknij”.
- Jednostkę szkoli dokładnie jeden rodzaj budynku (`UnitTypes.building`, `Recruitment.buildings_for`).
- Nagrody za sezon są w `public.player_rewards` (ADR 0108), przyznaje je `private.grant_season_rewards`.
- Ustawienia sezonu (`seasons.settings`) mają zamkniętą listę kluczy, którą edytuje panel admina.

## Decyzja

**Kwatera weteranów w Donżonie**

- Nie ma osobnego budynku. Jednostki dziedzictwa szkoli Donżon.
- Karta Donżonu ma sekcję „Kwatera weteranów” z rekrutacją, widoczną tylko u gracza z co najmniej jedną
  odblokowaną jednostką dziedzictwa. Nic się nie buduje i nic nie kosztuje.
- Na mapie Kwaterę znaczy proporzec ligi Harcownika na Donżonie, tylko u gracza z odblokowaniem. Najpierw makieta.
- Jednostkę z późniejszej epoki Donżon szkoli dopiero w tej epoce (ADR 0052, bez zmian).

**Harcownik dla trzech lig**

- Harcownika z Sezonu 1 dostają Stalowa, Złota i Cesarska (z minimum udziału).
- Proporzec ma trzy warianty: stalowy, złoty i purpurowy, kolory z palety. Gracz zachowuje najlepszy.
- Jednostkę dziedzictwa sezonu i najniższą ligę, która ją dostaje, ustala serwer osobno dla każdego sezonu
  (`private.season_legacy_unit`), nową migracją, poza ustawieniami sezonu z panelu admina.

**Zachowanie Harcownika** (liczby TYMCZASOWE)

- Reguła „omija wolne cele” wypada. Harcownik wybiera cel jak strzelec: najbliższa jednostka, budynków nie atakuje.
- Rzuca oszczepem z zasięgu 3, także w ruchu.
- Gdy wróg z bronią do zwarcia podejdzie na 1 pole, Harcownik odskakuje o 2 pola od niego. Odskok ma odnowienie
  4 s w krokach symulacji, a w tym czasie Harcownik walczy normalnie.
- Gdy zostały same budynki, stoi w miejscu.
- Koszt jak Jeździec plus 2 oszczepy, czas szkolenia jak Jeździec, bez A7.

**Serwer**

- Odblokowanie to wiersz `legacy_unit` w `public.player_rewards` z jednostką i ligą wariantu. Pisze tylko serwer
  przy rozliczeniu sezonu, gracz czyta swoje wiersze.
- `bad_army`, gdy atak ma jednostkę bez odblokowania albo więcej niż 1 oddział dziedzictwa. Bramka `sim_version`.
  Ta sama kontrola przy zapisie zamku.

**Poza zakresem #817**

- Telemetria wygranych z Harcownikiem z ADR 0097: osobny ticket.
- Odblokowanie za kampanię botów (#556): dopisze własne przyznawanie do tej samej kolekcji.

## Rozważane opcje

- **Kwatera w Donżonie** (wybrana): bez nowego budynku w menu budowy, Donżon jest u każdego od epoki I.
- **Kwatera jako osobny budynek 2×2** (ADR 0097): odrzucona przez właścicielkę.
- **Wygląd: przybudówka przy Donżonie**: odrzucona, bo zmienia obrys budynku na siatce.
- **Wygląd: tylko sekcja na karcie**: odrzucona, bo atakujący i właściciel nie widzą weterana na mapie.
- **Harcownik tylko Złota i Cesarska** (ADR 0098): odrzucone, właścicielka chce trzech lig.
- **Jednostka i próg w ustawieniach sezonu z panelu admina**: odłożone, bo wymaga zmiany zamkniętej listy kluczy
  i panelu admina. Migracja na sezon wystarcza, bo jednostkę i tak dodaje nowe wydanie.
- **„Omija wolne cele”**: odrzucone jako niejasne i dziwne w grze.

## Konsekwencje

- Zmienia ADR 0097 (Kwatera jako budynek, „omija wolne cele”) i ADR 0098 (ligi Harcownika, warianty proporca).
- `public.player_rewards` dostaje kolumnę `unit` i rodzaj `legacy_unit`. Nowe dane gracza kasują się z kontem.
- Donżon dostaje rekrutację i drugi rysunek z proporcem. Nowy kolor proporca stalowego w palecie, jeśli go brak.
- Harcownik wchodzi trzema PR-ami: serwer (odblokowanie), jednostka z symulacją i `bad_army`, Donżon z wiki.

## Dotknięte notatki

- [[Jednostki]]: Harcownik od Stalowej, trzy proporce, zachowanie, szkoli Donżon.
- [[Załoga i administracja]]: Kwatera weteranów w Donżonie.
- [[Otwarte pytania]]: wygląd Kwatery i ligi Harcownika ustalone.
