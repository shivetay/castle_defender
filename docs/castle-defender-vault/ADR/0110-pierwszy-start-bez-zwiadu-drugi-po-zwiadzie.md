# ADR 0110: Pierwszy start ataku bez zwiadu, drugi start po zwiadzie

- **Status:** częściowo zastąpiony przez [[ADR/0127-pierwszy-start-zawsze-z-dolu|ADR 0127]] (pkt 1, przycisk pierwszego startu z pkt 10) i [[ADR/0171-oboz-ataku-wedlug-fali|ADR 0171]] (pkt 3, przycisk „Wejście” z pkt 10)
- **Data:** 2026-12-07
- **Issue:** #834

## Kontekst

Od [[ADR/0084-wybor-strony-startu-ataku-po-zwiadzie|ADR 0084]] (#601) atak startuje z jednej strony. Bez zwiadu to
tylko krawędź z drogą (`BotCastle.edge_road`), a zwiad dopuszcza inne strony, które odsłonił. Reguła właścicielki
(#834) jest inna: „gracz bez zwiadu może wybrać miejsce startu ataku, tylko gracz ze zwiadem może mieć dodatkowe
miejsce ataku”. Zwiad ma więc dawać **dodatkowy** start, a nie zastępować wybór podstawowego. Plan ataku jest na
serwerze tylko liczbami całkowitymi i z niego worker odtwarza bitwę
([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]), więc drugi start musi być częścią planu.

## Decyzja

**Pierwszy start**

1. Pierwszą stronę startu gracz wybiera na każdej krawędzi z lądem (N, E, S, W), także bez zwiadu. Punkt startu
   na krawędzi i strona domyślna bez wyboru zostają jak w ADR 0084 (pkt 3–5). `launch_attack` przestaje wymagać
   zwiadu dla pola `side`.

**Drugi start**

2. Zwiad daje drugi start: armia wchodzi z dwóch stron naraz. Drugi start stoi tylko na stronie odsłoniętej zwiadem
   (ta sama reguła trójkątów i doby co w ADR 0084, pkt 1–2) i innej niż pierwszy start.
3. Każdy oddział 1. fali ma w planie wybór „start 1 / start 2”. Rezerwy ([[ADR/0070-fale-ataku-i-rezerwy|ADR 0070]])
   wchodzą zawsze z pierwszego startu.
4. W bitwie oddziały ze startu 2 stają na wolnych kratkach przy kratce drugiej strony. Ich Oskrzydlenie i postój
   Ostrzału liczą się od niego, a wnętrze murów od obu startów. Losowanie bitwy się nie zmienia.
5. Na zamkach-botach (Wyprawa) jest tylko jeden start. Drugi daje wyłącznie zwiad, a botów się nie zwiaduje.

**Plan i serwer**

6. Plan dostaje pole `side2` (0–3, brak: bez drugiego startu), a rozkaz oddziału klucz `second: true`, wysyłany tylko
   przy drugim starcie. Plan bez `side2` liczy się jak dotąd, więc stare ataki i powtórki się nie zmieniają.
7. `launch_attack` przyjmuje `p_side2` (kolumna `attacks.attack_side2`). Odrzuca drugi start nieodsłonięty
   (`side_hidden`), równy pierwszej stronie, spoza 0–3 albo przy zamku-bocie (`bad_side`) i ze starszą wersją
   symulacji niż `1101` (`unsupported_version`). `second` bez `side2` albo inne niż `true` to `bad_plan`.
   `begin_bot_attack` nadal odrzuca `second` jako `bad_plan`.
8. Drugi start oddają `launch_attack`, `attack_replay` i job workera. Testy pgTAP w `second_attack_start_test.sql`.

**Wersja i wdrożenie**

9. Zmiana bitwy wymaga nowego `sim_version` i packa weryfikacji (ADR 0008). Migrację
   `20261218100000_second_attack_start.sql` wgrywa właścicielka po merge'u, przed wydaniem klienta.

**Interfejs**

10. Pod przyciskiem „Start: <strona> ▸” jest „Start 2: <strona>/brak ▸”. Bez odsłoniętej innej strony jest
    wyszarzony z notką („Drugi start: zwiad innej strony”, na bocie „Na zamku-bocie jeden start”). Przy drugim
    starcie i wybranym oddziale trzeci przycisk „Wejście: start 1/2 ▸” przełącza start oddziału. Na mapie widać
    znacznik „Start 2” ze strefą, a strzałki oddziałów biegną od ich startu.
11. Wiki ma hasło „Start ataku” w dziale Klasy, obok Odwetu.

**Zakres**

12. Bez flagi w panelu admina. Balans drugiego startu (np. limit oddziałów na start) idzie osobnym ticketem po testach.

## Rozważane opcje

- **Pierwszy start na dowolnej stronie, drugi jednocześnie po zwiadzie** (wybrana): to dosłownie reguła właścicielki.
  Zwiad daje realną przewagę (atak z dwóch stron), a gracz bez zwiadu nie jest przywiązany do drogi.
- **Bez zwiadu tylko strona z drogą, zwiad poszerza wybór jednego startu**: to stan z ADR 0084. Odrzucone, bo nie
  daje „dodatkowego” miejsca startu.
- **Drugi start także na botach**: odrzucone. Na botach nie ma zwiadu, a regułę „drugi start daje zwiad” łatwiej
  zrozumieć bez wyjątków.
- **Strona drugiego startu w każdym rozkazie zamiast `side2` w planie**: odrzucone, bo serwer musiałby sprawdzać
  odsłonięcie dla każdego oddziału, a gracz i tak wybiera jedną dodatkową stronę.

## Dotknięte notatki

- [[Zwiad i kontrwywiad]]
- [[Koncept gry]]
- [[Interfejs]]
- [[Backend PvP]]
- [[Otwarte pytania]]
