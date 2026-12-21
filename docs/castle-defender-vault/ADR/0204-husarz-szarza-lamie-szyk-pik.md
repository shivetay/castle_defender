# ADR 0204: Husarz to ewolucja Rycerza, a jego szarży nie łamie Pikinier

- **Status:** przyjęty
- **Data:** 2026-12-21
- **Issue:** #1254

## Kontekst

[[Jednostki]] podają Husarza z epoki V: konnica, HP 200, atak 34, zasięg 2, szybkość 5, „najsilniejsza szarża, łamie
szyk pikinierów”, A26, Masztalnia. [[Drzewko technologiczne]] ma A26 Kopia husarska (epoka V, wymaga A22).

W grze szarża (`BattleConfig.CHARGE_UNITS`: Kopijnik i Rycerz) daje ×2 w pierwszym uderzeniu. Na Pikinierze się łamie
([[ADR/0072-pikinier-i-hakownik-ewolucje-epoki-iv|ADR 0072]]). Gwardzista z partyzaną szarży nie łamie, ale jako drzewce
bije konnicę ×2 ([[ADR/0134-gwardzista-z-partyzana-nastepca-pikiniera|ADR 0134]]), a ADR 0134 zostawił „łamanie
szarży” do balansu epoki V. Zasięg 2 to w symulacji dalej walka wręcz (`RANGED_MIN_RANGE` = 3), jak u Pikiniera.

## Decyzja

- **Jednostka:** Husarz (`UnitTypes.Unit.HUSSAR`, jednostka 53), klasa szybka, epoka V, po A26, szkolony w Stajni
  (Masztalni). HP 200, atak 34, zasięg 2 (kopia, wręcz), szybkość 5.
- **Ewolucja:** Rycerz konny → Husarz (`UnitTypes.EVOLUTIONS`), więc Kopijnik → Rycerz → Husarz to łańcuch. Rycerza
  da się dalej szkolić ([[ADR/0062-starsze-jednostki-nadal-do-szkolenia|ADR 0062]]). A26 wymaga tylko A22, jak w notatce.
- **Szarża:** ×2 w pierwszym uderzeniu, jak u Rycerza. Pikinier jej nie łamie (`BattleConfig.CHARGE_UNBREAKABLE`).
  Pikinier dalej bije Husarza ×2 jako drzewce. W pojedynku Husarz zabija Pikiniera w 3 uderzeniach (50 + 25 + 25)
  i przeżywa (108 z 200 HP straty). Rycerz i Kopijnik dalej łamią się na Pikinierze.
- **Kontra:** Gwardzista z partyzaną bez zmian. Bije Husarza ×3 (ciężka ×1,5 i drzewce ×2) i zabija go w 3 uderzeniach,
  a Husarz potrzebuje 5. W epoce V kontrą na husarię jest Gwardzista, nie Pikinier.
- **Koszt:** 25 żywności, koń (Masztalnia), siodło (Rymarz), napierśnik (Płatnerz), kopia (Drzewcarz) i miecz (Kuźnia)
  jako szabla. Napierśnik zamiast zbroi płytowej Rycerza, bo husaria nosiła lżejszą zbroję.
- **Utrzymanie 6 żywności na godzinę i udźwig 15** (decyzja właścicielki), więcej niż reszta konnicy (4 i 10).
  Szkolenie 90 s. Liczby TYMCZASOWE.
- **Wersja symulacji:** pierwsza z Husarzem to 0.29.0 (`HUSSAR_SIM_VERSION = 2900`, jak Strzelec konny). Serwer
  odrzuca atak z jednostką 53 z wcześniejszej wersji (`unsupported_version`).

## Rozważane opcje

- **Pikinier nie łamie szarży Husarza, szarża ×2** (wybrana): spełnia „łamie szyk pikinierów” jedną listą, bez nowej
  liczby. „Najsilniejsza szarża” wynika z ataku 34: pierwsze uderzenie 68, u Rycerza 60.
- **Mocniejsza szarża (×2,5) i zwolnienie z łamania:** odrzucona. Przeciw Pikinierowi nic nie zmienia (dalej
  3 uderzenia), a dokłada liczbę do balansu.
- **Gwardzista łamie szarżę:** odrzucona. Gwardzista i tak wygrywa z Husarzem dzięki drzewcu, a łamanie szarży
  zostaje rolą Pikiniera wobec starszej konnicy.
- **Osobny kafelek w Stajni zamiast ewolucji:** odrzucona. Rycerz i Husarz to ta sama rola (ciężka jazda z szarżą).

## Konsekwencje

- Gra: nowa jednostka w Stajni od epoki V po A26, zaraz za Rycerzem. Wiki dostaje hasło „Szarża” i linię szarży
  w hasłach konnicy z kopią i Pikiniera.
- Kod: nowa jednostka na końcu `UnitTypes.Unit` (indeks 53), więc rosną tablice jednostek w kliencie i na serwerze.
  A26 dochodzi do drzewka i kosztów badań serwera (migracja `*_hussar.sql`, test pgTAP `hussar_test.sql`).
  Symulacja się zmienia, więc trzeba nowego packa weryfikacji.
- Bezpieczeństwo: serwer sprawdza epokę zamku i A22 przy badaniu A26 (`castle_research_problem`), epokę, A26, Stajnię
  i towary przy szkoleniu (`unit_rules`), a wersję symulacji przy ataku. Nowych danych gracza nie ma.
- Dalej: generał Pułkownik jazdy (+15% szarży husarzy, epoka V), boty i fale PvE z Husarzem oraz A28 (Kirasjer
  i Ułan, epoka VI) idą w swoich ticketach.

## Dotknięte notatki

- [[Jednostki]]: wiersz Husarza opisuje szarżę, ewolucję i koszt.
- [[Klasy jednostek i produkcja]]: zasada dla Husarza w sekcji „Zasady”.
- [[Drzewko technologiczne]]: A26 linkuje do ADR.
