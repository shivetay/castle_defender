# ADR 0136: Strzelec wyborowy to jednostka specjalna epoki V z Puszkarza, która w swoim zasięgu celuje najpierw w machiny, potem w strzelców, a gwintówka jest nowym towarem Puszkarza

- **Status:** przyjęty
- **Data:** 2026-12-11
- **Issue:** #964

## Kontekst

Notatka [[Jednostki]] podaje Strzelca wyborowego epoki V: klasa specjalna, HP 45, atak 45, zasięg 10, szybkość 2,
„gwintówka, celuje w komendanta, kanonierów i obsługę dział”, A58 Gwintówka (wymaga A15), budynek Arsenał. Arsenału
w grze nie ma, a komendanta w bitwie też nie ma. Każdy wojownik bierze dziś na cel najbliższego wroga
(`Battle._enemy_for`). Jednostki specjalne mają własne budynki: Ogniomistrza szkoli Prochownia, która robi jego
towar. Gwintówkę robi według notatki Puszkarz, który od #963 robi też muszkiety.

## Decyzja

- **Jednostka specjalna z Puszkarza:** klasa specjalna, epoka V, nie jest ewolucją. Szkoli ją Puszkarz (`K.GUNSMITH`),
  jak Ogniomistrza Prochownia, zamiast Arsenału z notatki.
- **Statystyki z notatki** (TYMCZASOWE): HP 45, atak 45, zasięg 10, szybkość 2. Wolne przeładowanie jak Hakownik
  i Muszkieter (`BattleConfig.SLOW_RELOAD_UNITS`), pocisk jak bełt w efektach. Bez salwy.
- **Wyborowy strzał** (`BattleConfig.SNIPER_UNITS`, `Battle._enemy_for`, `Battle._sniper_rank`): wśród żywych wrogów
  w swoim zasięgu (nie we wzroku) Strzelec wyborowy bierze najpierw machinę oblężniczą albo działo
  (`BattleConfig.SNIPER_PRIORITY_MACHINES`: cała artyleria z `BattleConfig.ARTILLERY` oraz Taran, Kot, Wieża
  oblężnicza i Wóz wojenny), potem wroga klasy strzeleckiej, a bez nich najbliższego wroga jak dotąd. Pomocnicy
  z klasy inżynieryjnej (Kopacz, Cieśla, Drabiniarz, Górnik) to ludzie, nie machiny, więc pierwszeństwa nie mają
  (decyzja właścicielki w review #1004). Remis rozstrzyga bliższy, a potem wcześniejszy na
  liście wojowników, więc wybór jest deterministyczny. Jednostki w wieży oblężniczej się nie liczą (jak dotąd). Działa
  w ataku i w obronie. Komendanta nie celuje, bo w bitwie go nie ma. W osłonie taranu (Taranowanie bramy) bije wroga
  przy taranie: gdy cel z pierwszeństwa stoi dalej od taranu niż `ESCORT_RADIUS`, bierze najbliższego wroga jak reszta
  osłony (`Battle._enemy_for(f, false)`).
- **A58 Gwintówka:** gałąź Atak, epoka V, wymaga A15; koszt i czas ze wzoru drzewka
  ([[ADR/0125-koszt-i-czas-badan-z-miejsca-w-drzewku|ADR 0125]]): d = 2, n = 6, czyli 57020 drewna, 19005 kamienia,
  38015 żywności, 12670 złota i 13 h 30 min.
- **Nowy towar od poziomu 21 (V.1):** gwintówka (`RIFLE` = 41) z Puszkarza z 4 żelaza i 1 drewna, 18–22 na godzinę na
  V.1–V.5 jak muszkiet, bez złota ([[ADR/0033-wytworcy-nie-zuzywaja-zlota|ADR 0033]]). Towar i przepis stoją na
  końcu list, bo zapis indeksuje je pozycją. TYMCZASOWE.
- **Koszt:** 20 żywności, gwintówka, 10 kul i 2 prochu (ustalenia #964). Utrzymanie 1 Ży/h, udźwig 5 jak Muszkieter,
  szkolenie 80 s, ludzie na miejsce jak klasa specjalna (TYMCZASOWE, liczby dobrane w implementacji).
- **Rysunek:** ikona jednostki z celownikiem i ikona gwintówki z lunetą w zbrojowni, z fioletem epoki V
  (`Palette.AGE_V_ACCENT`). Hasło „Wyborowy strzał” w wiki i dopisek w haśle jednostki.
- **Serwer:** migracja `20270115100000_sharpshooter.sql` zna 43 rodzaje jednostek (epoka V, A58, Puszkarz, towary,
  udźwig, utrzymanie, czas, siła obrony 27, w garnizonie 27), 42 towary (przepisy, wejścia, zapas, plan, bilans,
  drewno gwintówki w zużyciu surowców) oraz A58 w `private.tech_tree` i `private.research_tech`. Zapis starszego
  klienta z 41 towarami dalej przechodzi. Wyborowy strzał liczy weryfikator tym samym kodem GDScript, więc kod
  weryfikatora się nie zmienia, a wydanie dostaje nowy `sim_version` (z wersji gry, jak przy #961).

## Rozważane opcje

- **Cała klasa inżynieryjna jako machiny:** odrzucona w review #1004. Strzelec tracił strzał na Cieślę czy Kopacza,
  a miał zdejmować machiny i działa.

- **Puszkarz** (wybrana): bez nowego budynku, broń i jednostka w jednym miejscu, jak Ogniomistrz w Prochowni.
- **Arsenał z notatki:** odrzucony na teraz. Nowy budynek tylko dla jednej jednostki.
- **Cel w zasięgu wzroku zamiast zasięgu strzału:** odrzucony. Strzelec szedłby po machinę przez cały front i ginął,
  a pierwszeństwo ma działać tam, gdzie może od razu strzelić.
- **Komendant jako cel:** odrzucony, bo w bitwie nie ma komendanta. Wraca, gdy go dodamy.

## Konsekwencje

- Serwer potrzebuje migracji po `*_musketeer.sql` i przed klientem z #964: nowy klient zapisuje 42 towary i może badać
  A58, a serwer bez migracji odrzuci zapis (`bad_goods`). Starszy klient nie zna jednostki 42, towaru 41 ani A58, więc
  jego zapisy przechodzą.
- Ta sama bitwa z nowym klientem ma inny przebieg niż ze starym tylko wtedy, gdy walczy Strzelec wyborowy; nowy
  `sim_version` rozdziela powtórki.
- W obronie zamku atakujący ma machiny i strzelców, więc Strzelec wyborowy na murze najpierw bije taran i działa.
  Do sprawdzenia w balansie epoki V.

## Dotknięte notatki

- [[Jednostki]]: Strzelec wyborowy w grze, Puszkarz, wyborowy strzał.
- [[Klasy jednostek i produkcja]]: gwintówka z Puszkarza od V.1, Strzelec wyborowy u Puszkarza.
- [[Drzewko technologiczne]]: A58 odblokowuje Strzelca wyborowego.
- [[ADR/README|ADR]]: wiersz 0136.
