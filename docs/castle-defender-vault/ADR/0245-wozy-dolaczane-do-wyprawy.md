# ADR 0245: Wozy taborowe dołączane do wyprawy

- **Status:** przyjęty
- **Data:** 2026-12-26
- **Issue:** #1377

## Kontekst

Wóz taborowy (#235) szedł do ataku jako oddział: zajmował miejsce w fali, wymagał trasy w planie i przez 20 s bitwy stał.
Trasa nie miała wpływu na łup, bo liczyło się tylko to, czy wóz przeżył. Po przegranej ocalałe wozy wracały, a ich liczby
w ataku nic nie ograniczało. Ustalenia z właścicielką: 26.12.2026 w
[#1377](https://github.com/shivetay/castle_defender/issues/1377).

## Decyzja

1. **Dołączanie.** Gracz ustawia liczbę wozów przyciskami - i + na Składzie wyprawy, od zera przy każdej wyprawie. Wóz nie
   zajmuje miejsca oddziału, nie ma go w bitwie, a manewr Tabor znika z planu.
2. **Limit na wyprawę:** 5 wozów w epoce I i o 1 więcej w każdej następnej, najwyżej 10. Osobnego limitu wozów w zamku nie ma.
3. **Bez zmian:** szkolenie w Masztalni, koszt, udźwig 50, miejsca w armii i utrzymanie.
4. **Wygrana:** wszystkie wozy wracają. **Przegrana**, także porzucona bitwa: przepadają wszystkie, które pojechały, a
   leczenie rannych ich nie dotyczy.
5. **Serwer rozstrzyga.** Telefon wysyła samą liczbę. Serwer sprawdza limit epoki i wolne wozy w swojej kopii zamku, dolicza
   udźwig do limitu łupu i sam odejmuje stratę. Wozy z ataku bez rozliczenia są zajęte.
6. Dotyczy tylko Wozu taborowego. Wóz wojenny ([[ADR/0080-woz-bojowy|ADR 0080]]) dalej walczy jako oddział.
7. Liczby są **tymczasowe** ([[Balans]]). Treść wchodzi bez flagi z panelu admina.

## Rozważane opcje

- **Liczba przy wyprawie, jak namiot medyka** ([[ADR/0194-szpital-i-namiot-medyka|ADR 0194]], wybrana): symulacja się nie
  zmienia, a rozliczenie strat jest gotowe.
- **Wozy przy każdym oddziale**, jak pomocnicy ([[ADR/0234-pomocnicy-oddzialow|ADR 0234]]): odrzucone, bo wóz niczego
  oddziałowi nie daje, a dochodzi wybór przy każdym kafelku.
- **Poprawiony Tabor na mapie**: odrzucony, bo zostawia zajęte miejsce oddziału i trasę bez znaczenia.

## Konsekwencje

- **Gra:** wozy to zakład: większy łup za ryzyko ich straty.
- **Kod:** `UnitTypes.ATTACHED`, `RecruitmentConfig.wagon_limit`, pole `wagons` w `start_attack`. Tabor zostaje w `Battle`
  i `AttackPlan` wyłącznie dla powtórek i weryfikacji ataków starszej gry.
- **Serwer:** migracja `*_expedition_wagons.sql` i funkcja `start_attack` muszą wejść przed wydaniem gry, bo starszy serwer
  odrzuca nieznane pole. Starsza gra dalej wysyła wozy jako oddział; od wersji symulacji 3100 (0.31.0) serwer to odrzuca.
- **Bezpieczeństwo:** kolumny wozów w `attacks` nie mają uprawnień dla klienta. Odmowy: `bad_wagons` i `wagons_not_owned`.
- **Dane graczy:** przy ataku dochodzi liczba wozów i ich oddziały; kasują się z atakiem.

## Dotknięte notatki

- [[Jednostki]], [[Balans]], [[Otwarte pytania]].
