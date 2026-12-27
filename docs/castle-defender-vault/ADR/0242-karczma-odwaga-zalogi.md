# ADR 0242: Karczma: odwaga załogi po załamaniu morale

- **Status:** przyjęty
- **Data:** 2026-12-26
- **Issue:** #525

## Kontekst

Oddział z morale poniżej 30 wycofuje się od razu i już nie walczy. Morale załogi podnoszą badania i Kapliczka
([[ADR/0059-kapliczka-i-kaplica-morale-zalogi|ADR 0059]]), a od epoki III Kodeks rycerski trzyma je na co najmniej 40
([[ADR/0189-kodeks-rycerski-prog-morale-z-momentem-odwrotu|ADR 0189]]). Issue #525 prosi o budynek od epoki I („Tawerna / Zamtuz”), po którym
wojsko mniej się boi, ale nie mówi, jak ma to działać.

## Decyzja

- Nowy budynek **Karczma** (EN **Tavern**, `BuildingTypes.Kind.TAVERN`, 70): 2×2, jedna na zamek, od epoki I i poziomu 1, bez
  technologii, w zakładce Wojsko. Opis mówi o miodzie i odwadze.
- **Odwaga:** oddział załogi, którego morale pierwszy raz spadnie poniżej progu wycofania, walczy jeszcze przez chwilę
  i dalej broni celu. Gdy czas minie, a morale nadal jest poniżej progu, wycofuje się od razu.
- **Czas:** 5 s i 1 s za każdy poziom, najwyżej 15 s (od poziomu 10).
- **Raz na oddział w bitwie**, bez losowości. Morale, próg 30 i Kodeks rycerski się nie zmieniają.
- **Tylko obrona:** fale PvE i PvP na zamek gracza. W ataku Karczma nic nie daje.
- **Liczy się stan z początku bitwy.** Zburzenie Karczmy w trakcie nie zabiera odwagi, a plac budowy jej nie daje.
- **Koszt poziomu 1:** 80 drewna, 20 kamienia i 40 żywności, 45 s, dalej zwykła krzywa. Liczby TYMCZASOWE.
- Bez flagi z panelu admina.

## Rozważane opcje

- **Opóźnione wycofanie** (wybrana): gracz widzi je w bitwie, a budynek nie powtarza Kapliczki.
- **Więcej morale na start:** odrzucona. To rola Kapliczki, a morale powyżej 80 daje też obrażenia.
- **Niższy próg wycofania:** odrzucona. Tak działa perk Żelazna dyscyplina, a oba razem usunęłyby wycofanie z gry.
- **Odwaga także w ataku:** odrzucona. Kopia zamku obrońcy jest na serwerze, a armia ataku nie niesie poziomów budynków.
- **Nazwa Zamtuz:** odrzucona. Podniosłaby ocenę wiekową w Google Play.

## Konsekwencje

- Gra: przegrana załoga trzyma się dłużej, więc atakujący ma mniej czasu na donżon. Nad odznaką oddziału z odwagą jest
  mały kufel.
- Kod: `Battle.courage_ticks`, `Battle.emboldened` i `BattleConfig.tavern_courage_ticks`. Suma kontrolna bitwy zmienia się
  tylko wtedy, gdy odwaga się zaczęła. Symulacja się zmienia, więc wydanie dostaje nowy `sim_version`
  ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]), a paczka weryfikatora idzie na serwer przed APK.
- Serwer: migracja `*_tavern.sql` zna koszt, czas i limit jednej Karczmy. Wgrywa ją CI przed wydaniem klienta. Odwagę liczy
  powtórka bitwy z kopii zamku, a nie telefon atakującego. Nowych danych gracza nie ma.
- Boty nie mają Karczmy.
- Wpływu na wygrane atakującego nie zmierzono (decyzja właścicielki, 26.12.2026). Czas odwagi stroi się po danych z gry.

## Dotknięte notatki

- [[Załoga i administracja]]: wiersz Karczmy.
- [[Balans]]: koszt i czas.
- [[Drzewko technologiczne]]: zdanie o wycofaniu.
- [[Otwarte pytania]]: wpis w „Ustalone”.
