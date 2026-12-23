# ADR 0232: Po zwiadzie stronę startu wybierają obie grupy fal

- **Status:** przyjęty
- **Data:** 2026-12-23
- **Issue:** brak
- **Zastępuje częściowo:** [[ADR/0127-pierwszy-start-zawsze-z-dolu|ADR 0127]] (pkt 1, 3 i 4)

## Kontekst

Od [[ADR/0127-pierwszy-start-zawsze-z-dolu|ADR 0127]] fale 1 i 3 szły zawsze z dołu mapy, a przycisk „Obóz 2” ustawiał
tylko fale 2 i 4 ([[ADR/0171-oboz-ataku-wedlug-fali|ADR 0171]]). Po zwiadzie 80% pierwsza fala nadal nie miała wyboru,
co w teście wyglądało na błąd. Decyzja właścicielki po makiecie: osobny przycisk dla każdej grupy fal.

## Decyzja

1. Pod kartą generała są dwa przyciski: „Fale 1 i 3: <strona> ▸” i „Fale 2 i 4: <strona> ▸”. Przy mniejszej liczbie fal
   napis się skraca („Fala 1”, „Fala 2”).
2. Fale 1 i 3 wybierają stronę domyślną (droga u dołu mapy) albo stronę odsłoniętą udanym zwiadem z ostatniej doby.
   Bez wyboru idą z domyślnej.
3. Fale 2 i 4 wybierają stronę odsłoniętą zwiadem albo „jak 1 i 3”, wtedy wchodzi z jednego obozu cała armia.
4. Dwie grupy nie mogą stać na tej samej stronie: przycisk pomija stronę zajętą przez drugą grupę.
5. Bez zwiadu innej strony i na zamku-bocie oba przyciski są wyszarzone z notką, a wszyscy idą z drogi.
6. Gra wysyła `side` tylko, gdy gracz wybrał stronę inną niż domyślna. Serwer przyjmuje je na stronie odsłoniętej zwiadem
   zapisanym na serwerze (inaczej `side_hidden`), a na zamku-bocie nigdy (`bad_side`). Pilnuje tego wyzwalacz
   `attacks_side_check` w miejsce `attacks_side_default`.
7. Bitwa zna stronę startu od [[ADR/0084-wybor-strony-startu-ataku-po-zwiadzie|ADR 0084]], więc nie ma nowego
   `sim_version` ani packa weryfikacji.

## Rozważane opcje

- **Osobny przycisk dla każdej grupy fal** (wybrana): od razu widać, które fale skąd idą.
- **Tylko obóz 2 jak dotąd** (ADR 0127): odrzucona, bo mimo zwiadu pierwsza fala nie ma wyboru.
- **Obie grupy na tej samej stronie przez dwa przyciski**: niepotrzebna, robi to „jak 1 i 3”.

## Konsekwencje

- Migracja `20270612100000_first_start_scouted.sql` musi być na produkcji przed wydaniem gry. Bez niej serwer odrzuca
  atak z wybraną stroną fal 1 i 3 jako `bad_side`.
- Serwer nie zna strony domyślnej, więc fale 2 i 4 wejdą z drogi u dołu mapy tylko wtedy, gdy zwiad odsłonił tę stronę.
- Atakujący po zwiadzie może ominąć mocną stronę całą armią. Do sprawdzenia przy pomiarze wygranych.

## Dotknięte notatki

- [[Interfejs]]
- [[Zwiad i kontrwywiad]]
- [[Koncept gry]]
- [[Manewry i zadania]]
- [[Backend PvP]]
- [[Otwarte pytania]]
