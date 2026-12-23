# ADR 0229: Jazda epoki VI: Kirasjer to ewolucja Husarza, Ułan ściga strzelców

- **Status:** przyjęty
- **Data:** 2026-12-23
- **Issue:** #1088

## Kontekst

[[Jednostki]] podają dla epoki VI Ułana (HP 140, atak 30, zasięg 2, szybkość 6, „lanca, pościg za strzelcami”)
i Kirasjera (HP 220, atak 36, zasięg 1, szybkość 5, „ciężka szarża w kirysie”), oboje po A28 Kirys i lanca z Masztalni.
[[Drzewko technologiczne]] ma A28 (epoka VI, wymaga A26).

Szarżę daje `BattleConfig.CHARGE_UNITS`: ×2 w pierwszym uderzeniu. Pikinier ją łamie, poza szarżą Husarza
([[ADR/0204-husarz-szarza-lamie-szyk-pik|ADR 0204]]). Strzelców najpierw wybiera już Strzelec konny, ale razem ze
strzałem w ruchu ([[ADR/0198-strzelec-konny-strzal-w-ruchu|ADR 0198]]). Pułkownik jazdy wzmacnia Husarza, Rajtara
i Dragona, a Rotmistrz najemny lekką jazdę ([[ADR/0221-generalowie-epoki-v|ADR 0221]]).

## Decyzja

- **Kirasjer** (`UnitTypes.Unit.CUIRASSIER`, 61): następca Husarza, więc Kopijnik → Rycerz → Husarz → Kirasjer to
  łańcuch, a Husarza da się dalej szkolić. Szarża ×2, której Pikinier nie łamie. Kirys nie daje osobnej odporności: jest
  w 220 HP.
- **Ułan** (`UnitTypes.Unit.UHLAN`, 60): osobny kafelek w Stajni, nie ewolucja. Z wrogów w polu widzenia bierze najpierw
  strzelców, potem najbliższego, w ataku i w obronie (`BattleConfig.SHOOTER_HUNTERS`, wspólne ze Strzelcem konnym).
  Nie strzela w ruchu. Szarża ×2, ale Pikinier ją łamie.
- **Kontra:** drzewce biją obu ×2. Gwardzista zabija Kirasjera w 4 uderzeniach, a Kirasjer potrzebuje 5.
- **Koszt, bez nowych towarów i bez złota:** Ułan 22 żywności, koń, siodło, kopia i miecz, utrzymanie 4/h, udźwig 10.
  Kirasjer 25 żywności, koń, siodło, kirys i miecz, utrzymanie 6/h, udźwig 15. Szkolenie po 100 s. Liczby TYMCZASOWE.
- **A28:** epoka VI, wymaga A26, bez złota, koszt i czas ze wzoru [[ADR/0125-koszt-i-czas-badan-z-miejsca-w-drzewku|ADR 0125]].
- **Generałowie:** Pułkownik jazdy (+15% obrażeń) działa też na obu, więc jego perk nazywa się „Jazda epok V i VI”.
  Rotmistrz najemny (+20% szybkości) liczy do lekkiej jazdy Ułana, a Kirasjera nie.
- **Wersja symulacji:** pierwsza z tą jazdą to 0.30.0 (`AGE_SIX_CAVALRY_SIM_VERSION = 3000`). Serwer odrzuca atak
  z jednostką 60 albo 61 z wcześniejszej wersji (`unsupported_version`).

## Rozważane opcje

- **Kirasjer jako ewolucja Husarza, Ułan osobno** (wybrana): Kirasjer ma tę samą rolę co Husarz, a Ułan nową.
- **Ułan jako następca Rajtara:** odrzucona. Rajtar strzela i odjeżdża, Ułan walczy wręcz.
- **Kirys z odpornością na strzały albo ciosy:** odrzucona. Dokłada liczbę do balansu, a HP 220 już ją niesie.
- **Szarża Ułana, której Pikinier nie łamie:** odrzucona. Pikinier straciłby kontrę na całą jazdę epoki VI.

## Konsekwencje

- Gra: dwie jednostki w Stajni od epoki VI po A28. Wiki dostaje hasło „Pościg za strzelcami”.
- Kod: dwie jednostki na końcu `UnitTypes.Unit`, więc rosną tablice w kliencie i na serwerze (migracja
  `*_uhlan_cuirassier.sql`, test pgTAP `uhlan_cuirassier_test.sql`). Symulacja się zmienia, więc trzeba nowego packa.
- Bezpieczeństwo: serwer sprawdza epokę zamku i A26 przy badaniu A28, epokę, A28, Stajnię i towary przy szkoleniu,
  a wersję symulacji przy ataku. Nowych danych gracza nie ma.
- Dalej: boty i fale PvE z tą jazdą (#1092) i otwarcie epoki VI dla graczy (#1093).

## Dotknięte notatki

- [[Jednostki]]: wiersze Ułana i Kirasjera.
- [[Klasy jednostek i produkcja]]: zasada w sekcji „Zasady”.
- [[Drzewko technologiczne]]: A28 linkuje do ADR.
- [[Władca i generałowie]]: Pułkownik jazdy i Rotmistrz najemny.
