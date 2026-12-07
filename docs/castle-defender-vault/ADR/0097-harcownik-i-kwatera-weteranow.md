# ADR 0097: Harcownik, jednostka dziedzictwa Sezonu 1, i Kwatera weteranów

- **Status:** przyjęty
- **Zmieniony przez:** [[ADR/0098-drabinka-nagrod-lig|ADR 0098]] (Harcownik tylko od Złotej, proporzec złoty i purpurowy), [[ADR/0113-kwatera-w-donzonie-harcownik-trzech-lig|ADR 0113]] (Kwatera w Donżonie, Harcownik od Stalowej, bez „omija wolne cele”)
- **Data:** 2026-12-05
- **Issue:** #817 (epik #45, powiązane #556)

## Kontekst

[[ADR/0095-sezon-zeruje-zamki-nagrody-dziedzictwa|ADR 0095]] dał jednostki dziedzictwa: odblokowanie na stałe
za sezon (każdy od Żelaznej) albo za kampanię botów (#556), budżet siły zwykłej jednostki swojej epoki z cechą
i minusem, najwyżej 1 oddział w ataku i 1 w obronie, szkolenie w Kwaterze weteranów i `bad_army` na serwerze.
Jednostka Sezonu 1 i zasady Kwatery były otwarte.

Fakty z kodu i vaultu:

- Jednostkę Sezonu 1 dostaje się na koniec sezonu, więc gra się nią od Sezonu 2, który zaczyna się od epoki I.
- Epoka I ma w klasie szybkiej tylko Jeźdźca (90 HP, atak 12, szybkość 6, A7, Stajnia). Przewagi klas
  (`UnitTypes.ADVANTAGE`): szybka bije strzelców, ciężka bije szybką.
- Limit oddziałów w ataku to 3 w epoce I, dalej 4–8 (`AttackPlan.MAX_SQUADS_BY_AGE`).
- Treść z wyższej epoki jest niedostępna niżej ([[ADR/0052-widocznosc-tresci-do-epoki-gracza|ADR 0052]]).
- Nowa jednostka zmienia symulację: nowa `sim_version` i pack weryfikacji.

## Decyzja

**Harcownik** (liczby TYMCZASOWE)

- Jednostka dziedzictwa Sezonu 1: konny oszczepnik z epoki I, klasa szybka, statystyki stałe (nie rosną z epoką).
- Rzuca oszczepami z zasięgu 3 w biegu i odskakuje, zanim dojdzie do zwarcia. Odskok ma odnowienie ok. 4 s.
  Omija wolne cele.
- Minus: 60 HP zamiast 90 Jeźdźca i nie atakuje budynków. Przewagi klas bez zmian (ciężka go bije).
- Zajmuje jedno ze zwykłych miejsc w limicie ataku. Najwyżej 1 oddział dziedzictwa w ataku i 1 w obronie.
- Koszt jak Jeździec plus oszczepy, bez złota. Nie wymaga A7: zastępuje ją odblokowanie.
- W obronie dostaje zadania konnicy i podlega zasadom widoczności z
  [[ADR/0061-jednostki-specjalne-tylko-we-wlasciwym-kontekscie|ADR 0061]].
- Dostaje go każdy, kto skończy Sezon 1 co najmniej w Żelaznej (z minimum udziału).
- **Proporzec oddziału według ligi:** Żelazna i Stalowa żelazny, Złota złoty, Cesarska purpurowy, kolory
  z palety. Statystyki są te same. Serwer zapisuje ligę wariantu z odblokowaniem, a gracz zachowuje najlepszy.

**Kwatera weteranów** (wygląd w osobnej rundzie, najpierw makieta)

- Budynek 2×2, 1 na zamek, bez poziomów i bez badań, koszt jak Koszary (TYMCZASOWE).
- Widać ją w menu budowy tylko u gracza z co najmniej jedną odblokowaną jednostką dziedzictwa. Stawia się ją
  od epoki najwcześniejszej z jego jednostek.
- Jednostkę dziedzictwa z późniejszej epoki (np. III albo V w kolejnych sezonach) szkoli się dopiero, gdy zamek
  dojdzie do tej epoki, zgodnie z ADR 0052.

**Serwer, symulacja, balans**

- Armia z nieodblokowaną jednostką dziedzictwa albo z więcej niż 1 oddziałem dziedzictwa to `bad_army`.
- Harcownik wchodzi z nową `sim_version`, packiem weryfikacji i testem determinizmu.
- Serwer zbiera procent wygranych ataków z Harcownikiem i bez niego (telemetria wyników bitew z roadmapy).
  Liczby poprawia nowa `sim_version` przed kolejnym sezonem.

**Wiki**

- Hasło Harcownika generuje się z `UnitTypes`. Ręcznie dochodzi reguła odskoku i dział „Jednostki
  dziedzictwa” w `WikiText` (skąd się je zdobywa), bez liczb w haśle jednostki.

## Rozważane opcje

- **Harcownik** (wybrany): nowa taktyka „uderz i odskocz” w epoce I, przewagi klas bez zmian.
- **Psiarz z psami bojowymi**: odrzucony, bo wymaga nowego rodzaju sprite'a.
- **Gwardia grodowa**: odrzucona, bo jest za blisko Tarczownika.
- **Statystyki rosnące z epoką zamku**: odrzucone, bo to dodatkowa logika w symulacji. Jednostki późniejszych
  epok przyjdą jako nagrody kolejnych sezonów.
- **Oddział dziedzictwa ponad limit ataku**: odrzucony, bo to czysta przewaga siły.
- **Kwatera widoczna dla każdego**: odrzucona, bo pusty budynek tylko zaśmieca menu budowy.

## Konsekwencje

- Nowa jednostka, nowy budynek, nowe towary w koszcie (oszczepy) i nowe kolory proporców w palecie.
- Nowa `sim_version` i pack weryfikacji. Powtórki starszych ataków liczą się starszym packiem (ADR 0008).
- Serwer zapisuje odblokowanie jednostki z wariantem ligi i sprawdza je przy ataku i zapisie zamku.
- Telemetria wygranych z Harcownikiem: agregaty bez nicków.
- Kampania botów (#556) korzysta z tej samej Kwatery i tych samych zasad.

## Dotknięte notatki

- [[Jednostki]]: sekcja „Jednostki dziedzictwa”, Harcownik.
- [[Załoga i administracja]]: Kwatera weteranów.
- [[Otwarte pytania]]: jednostka Sezonu 1 ustalona.
