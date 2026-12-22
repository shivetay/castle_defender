# ADR 0211: Boty epoki V z Drogą krytą i Rawelinem

- **Status:** przyjęty
- **Data:** 2026-12-22
- **Issue:** #1306 (uzupełnia [[ADR/0141-boty-epoki-v-z-bastionami-i-fale-z-prochem|ADR 0141]])

## Kontekst

Epoka V dostała Rawelin ([[ADR/0207-rawelin-oslona-kurtyny|ADR 0207]]) i Drogę krytą
([[ADR/0210-droga-kryta-strzelcy-przed-fosa|ADR 0210]]), ale zamki-boty ich nie miały, więc gracz bez celów PvP nie
spotykał tych dzieł. Żaden bot nie miał też dotąd zadań dla załogi: wszyscy bronili donżonu.

## Decyzja

Decyzje właścicielki (grillowanie w #1306). Numery zamków jak na liście w grze, progi TYMCZASOWE.

- **Droga kryta w zamkach 85–100** (epoka V od rangi 4, czyli V.2): 3 kratki tuż przed fosą bota na wprost bramy, także na
  drodze. Na wodzie i poza mapą kratki nie ma. Fosa się nie wydłuża.
- **Do 6 Muszkieterów na niej**, po dwóch na kratce, wydzielonych z dotychczasowej załogi. Liczebność załogi się nie zmienia.
  Zamek 85 ma tylko 5 Muszkieterów, więc stoi ich 5.
- **Zadanie: Odwrót do donżonu.** To pierwsze zadanie w załodze bota; reszta broni donżonu jak dotąd. Wydzielony oddział jest
  pierwszy na liście załogi, bo załoga ma 150–200 ludzi i bez tego rozlewałaby się na kratki strzelców.
- **Rawelin w zamkach 89–100** (od rangi 8, czyli V.3): jeden, tuż przed zewnętrznym wałem na boku bez bramy (lewy, prawy,
  dalszy od bramy), 3 kratki od kurtyny, czyli w zasięgu jego osłony.
- **Oba dzieła stają przed wieżami i gospodarstwami**, które szukają potem innego miejsca.
- **Zamki 1–84, nazwy, seedy i łup bez zmian**, więc nie ma migracji.

## Rozważane opcje

- **Dłuższa fosa z dłuższą Drogą krytą:** odrzucona; zmienia układ zamku bardziej niż samo dzieło.
- **Dodatkowi Muszkieterzy zamiast wydzielonych:** odrzucona; podniosłaby trudność.
- **Badania obrony dla botów:** poza zakresem.

## Konsekwencje

- Bitwa na zamkach 85–100 ma inny przebieg, więc wydanie potrzebuje nowego `sim_version` i packa weryfikacji przed APK.
  Zadania niesie `BotCastle.orders`, a biorą je telefon i worker z `BotBattle.create`.
- Pomiar przy stałym seedzie, bez machin i planu: pełna armia epoki V z Dworu i po jednym budynku każdej klasy
  (373–415 miejsc) zdobywa każdy zamek 85–100. Armia z samego Dworu (153–165) wygrywa z częścią z nich, tak jak przed zmianą.
- Boty epoki VI nie są objęte tą decyzją.

## Dotknięte notatki

- [[Stan prac]], [[Otwarte pytania]].
