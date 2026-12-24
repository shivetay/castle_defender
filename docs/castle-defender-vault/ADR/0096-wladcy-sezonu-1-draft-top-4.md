# ADR 0096: Władcy Sezonu 1: draft top 4, unikalna nagroda top 4 co sezon

- **Status:** przyjęty
- **Zmieniony przez:** [[ADR/0099-progi-sezonu|ADR 0099]] (władca tylko dla top 4 co najmniej w Złotej), [[ADR/0100-nagroda-top-4-sala-chwaly|ADR 0100]] (draft dla każdej nagrody głównej, gracz z kompletem odpada, wydanie po 48 h), [[ADR/0238-wladcy-mieszko-i-jan-iii|ADR 0238]] (imię może mieć władca będący postacią historyczną)
- **Data:** 2026-12-05
- **Issue:** #816 (epik #45)

## Kontekst

[[ADR/0095-sezon-zeruje-zamki-nagrody-dziedzictwa|ADR 0095]] dał władców z perkiem wrodzonym jako nagrodę
za ligę: wyższa liga daje więcej władców do wyboru. Lista władców była otwarta.

Fakty z kodu i vaultu:

- Jest jeden władca, Kasztelan, bez perka (`scripts/world/rulers.gd`). `Rulers` ma już miejsca na nowych
  (`INNATE`, `ROSTER`, 5 slotów w onboardingu), a panel władcy pokazuje perk wrodzony, gdy władca go ma.
- Perki z technologii to 4 linie: atak (obrażenia, łup), obrona (wytrzymałość budynków), gospodarka
  (produkcja, czas budowy) i morale załogi ([[ADR/0002-perki-wladcy-z-technologii|ADR 0002]],
  [[ADR/0054-perki-wladcy-epoki-iii-i-zamiana|ADR 0054]]). Perk wrodzony działa obok perka z linii.
- Władców odblokowuje koniec sezonu, więc w Sezonie 1 jest tylko Kasztelan, a nowi władcy grają od Sezonu 2.
  Każdy sezon zaczyna się od epoki I.
- Perk działający w bitwie zmienia symulację (nowa `sim_version` i pack weryfikacji). Perk ekonomiczny nie.

## Decyzja

**Kto dostaje władcę**

- Władców dostaje tylko **top 4 rankingu** na koniec sezonu: `max(attack_rating, defense_rating)` w całej
  puli graczy, nie w osobnych epokach. Obowiązuje minimum udziału z ADR 0095.
- **Draft:** 1. miejsce wybiera z 4 władców, 2. z pozostałych 3, 3. z 2, a 4. dostaje tego, który został.
  W jednym sezonie każdy władca trafia do jednej osoby. Gracz, który ma już władcę z wcześniejszego sezonu,
  wybiera spośród tych, których nie ma.
- Draft rozlicza serwer.
- Pozostałe ligi nie dostają władców. Skrzynia, odznaki i jednostka dziedzictwa od Żelaznej z ADR 0095
  zostają. Nowe nagrody dla lig: osobna runda.

**Kolejne sezony**

- Władca nie jest nagrodą w każdym sezonie. Top 4 w każdym sezonie dostaje **coś unikalnego**, ale rodzaj
  nagrody się zmienia. Nagrodę top 4 ustala się przed startem sezonu.

**Władcy Sezonu 1** (liczby TYMCZASOWE)

| Władca | Plus | Minus | Zmienia symulację |
|---|---|---|---|
| Wojewoda | szkolenie wojska −20% czasu | utrzymanie armii +15% żywności | nie |
| Starosta | +15% produkcji drewna i kamienia | −10 morale załogi w obronie | tak |
| Komes | pułapki +20% obrażeń | budowa budynków gospodarczych +10% czasu | tak |
| Wódz | oddziały ataku +10 morale na start | łup z PvP −10% | tak |

- Perk wrodzony działa na **inny parametr** niż linie z technologii, więc te same bonusy się nie sumują.
- Władcy mają same tytuły, bez imion (imiona mają generałowie) i bez wariantów płci.
- Każdy ma portret rysowany w kodzie, w formacie Kasztelana. Przed kodem makieta.
- Kasztelan bez perka jest zawsze dostępny. Władcę wybiera się na starcie sezonu i nie zmienia do końca.
- Zmiana liczb wchodzi z nową `sim_version`. Władcę wybieranego bardzo często dostraja się przed kolejnym
  sezonem.

**Serwer**

- Odblokowania władców i wybór władcy na sezon trzyma serwer. Zapis zamku albo atak z władcą spoza
  odblokowanych to odmowa `ruler_locked`. Perk do symulacji serwer bierze ze swojego wyboru, nie z klienta.
- Admin widzi rozkład wyborów władców bez nicków.

## Rozważane opcje

- **Draft top 4** (wybrana): władca jest najrzadszą nagrodą prestiżową, a kolejność rankingu decyduje
  o pierwszeństwie.
- **Liga daje więcej władców do wyboru** (ADR 0095): odrzucone. Władcy byliby powszechni, a ich pula
  szybko by się wyczerpała.
- **Każda liga ma swojego władcę**: odrzucone z tego samego powodu.
- **Stała pula dla miejsc 2–4 zamiast draftu**: odrzucone, bo draft daje każdemu z top 4 innego władcę.
- **Perk wrodzony na ten sam parametr co linia z technologii**: odrzucone, bo tworzy jedno najlepsze
  połączenie (np. +20% obrażeń z obu źródeł).
- **Warianty płci władców**: odrzucone przez właścicielkę.
- **Władca jako nagroda w każdym sezonie**: odrzucone. Pula się wyczerpie, a nagrody top 4 mają być
  zróżnicowane.

## Konsekwencje

- Zmienia punkt „Nowy władca z perkiem wrodzonym” z ADR 0095. Reszta ADR 0095 bez zmian.
- Gra potrzebuje 4 nowych władców w `Rulers`, portretów i perków. Trzy z nich zmieniają symulację,
  więc wchodzą z nową `sim_version` i packiem weryfikacji.
- Serwer potrzebuje odblokowań władców, wyboru na sezon i rozliczenia draftu (#816).
- Draft wymaga, żeby top 4 wybrali władcę. Sposób wyboru (ekran „Nowy sezon”, termin) ustala #816.
- Otwarte: nagrody dla pozostałych lig i nagroda top 4 kolejnych sezonów.

## Dotknięte notatki

- [[Władca i generałowie]]: sekcja „Władcy z perkiem wrodzonym (sezony)”.
- [[Otwarte pytania]]: władcy Sezonu 1 ustaleni; nowe otwarte nagrody dla lig i top 4.
