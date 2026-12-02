# ADR 0041: Kusznik przebija pancerz, a Łucznik ewoluuje w Strzelca z łukiem refleksyjnym

- **Status:** przyjęty; blokadę Łucznika po A47 zastępuje [[ADR/0062-starsze-jednostki-nadal-do-szkolenia|ADR 0062]]
- **Data:** 2026-11-30
- **Issue:** #467

## Kontekst

Epoka III potrzebuje jednostki strzeleckiej na żelazie ([[Klasy jednostek i produkcja]]). Notatka [[Jednostki]] daje
Kusznikowi HP 45, atak 16, zasięg 7, szybkość 2 i rolę „przebija pancerz, wolno przeładowuje”. W bitwie nie było
ani pancerza, ani wolniejszego tempa strzału: każda jednostka uderzała co `ATTACK_COOLDOWN_TICKS` (1 s).
Kusze robi Warsztat kuszniczy, a bełty Strzałmistrz od poziomu 11 (#465).

Strzelnica szkoliła Łucznika (I) i Strzelca z łukiem refleksyjnym (II) obok siebie. Gdyby doszedł Kusznik, miałaby
w epoce III trzy kafelki, a [[ADR/0038-ewolucja-jednostek-zastepuje-starsza-w-rekrutacji|ADR 0038]] właśnie
ograniczył takie listy.

## Decyzja

- **Kusznik to nowa jednostka** (klasa strzelecka, epoka III, A8, Strzelnica). Nikogo nie zastępuje.
- **Łucznik → Strzelec z łukiem refleksyjnym** dopisuje się do `UnitTypes.EVOLUTIONS`. Łucznika zastępuje A47
  (Strz. refl.), już od epoki II. W epoce III Strzelnica ma 2 kafelki: Strz. refl. i Kusznik. Wyszkoleni Łucznicy
  zostają w armii, a serwer zastąpienia nie egzekwuje (jak w ADR 0038).
- **Wolne przeładowanie:** Kusznik strzela co 2 × `ATTACK_COOLDOWN_TICKS` (`BattleConfig.SLOW_RELOAD_UNITS`), czyli
  8 obrażeń/s przy 7 u Łucznika i 9 u Strz. refl.
- **Przebija pancerz:** bełt bije klasę ciężką z przewagą ×1,5 zamiast zwykłych dla strzelców ×1,25
  (`UnitTypes.ARMOR_PIERCING`). Ściana tarcz (−40%) i redukcja na stanowisku (mur, wieża) działają na bełty
  normalnie, bo pawęż i mur chronią właśnie przed nimi.
- Osłona kuszników przez Pawężnika nie dostaje nowej mechaniki. Wystarcza ściana tarcz do 1 kratki.
- Na murze Kusznik stoi obok innych strzelców, jak każdy strzelec obrońcy.
- Liczby (TYMCZASOWE): 1 kusza + 10 bełtów + 15 żywności (2 żelaza pośrednio), utrzymanie 2/h, udźwig 5,
  szkolenie 45 s na poziomie 1.

## Rozważane opcje

- **Ewolucja w Strzelnicy:** Strz. refl. → Kusznik (rekomendacja agenta) i Łucznik → Kusznik zostały odrzucone
  przez właścicielkę. Kusznik ma inną rolę (wolny, mocny strzał w ciężkich), a łuk refleksyjny to naturalny
  następca łuku. Wariant bez ewolucji (3 kafelki) też odpadł.
- **Przebicie pancerza:** bełt ignorujący ścianę tarcz odrzucono, bo pawęż ma chronić przed bełtami. Bełt omijający
  redukcję na murze też odrzucono, bo za mocno osłabiłby obronę murów.
- **Zużycie bełtów co strzał:** odrzucone. Model strzał z #88 zużywa towar przy rekrutacji, więc bełty też.

## Konsekwencje

- Serwer zna 19 rodzajów jednostek (migracja `*_crossbowman.sql`). Bez niej zapis zamku z Kusznikiem odpada, więc
  migracja musi wejść na projekt przed klientem z #467. Starszy klient działa dalej.
- Gracz z A47 nie wyszkoli już Łucznika. To zmiana dla graczy w epoce II.
- Boty i fale PvE nie dostają Kusznika w tym tickecie.
- Kolejne jednostki z wolnym strzałem albo przebiciem dopisują się do `SLOW_RELOAD_UNITS` / `ARMOR_PIERCING`.

## Dotknięte notatki

- [[Jednostki]]: Kusznik w grze, Łucznik ewoluuje w Strz. refl.
- [[Klasy jednostek i produkcja]]: koszt Kusznika i ewolucja w Strzelnicy.
- [[Drzewko technologiczne]]: A8 odblokowuje Kusznika, A47 zastępuje Łucznika.
- [[Otwarte pytania]]: ustalenie z #467 w sekcji „Ustalone”.
- [[ADR/README|ADR]]: wiersz 0039.
