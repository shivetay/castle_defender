# ADR 0234: Pomocnicy idą w ataku po jednym przy oddziale, zamiast tworzyć własne oddziały

- **Status:** przyjęty
- **Data:** 2026-12-23
- **Issue:** #1343

## Kontekst

Dobosz ([[ADR/0230-dobosz-aura-bebna-i-przydzial-do-oddzialu|ADR 0230]]) idzie przy wskazanym oddziale, daje mu premię i nie zajmuje
miejsca w limicie oddziałów fali. Drabiniarz, Cyrulik, Cieśla, Kopacz i Kot też tylko pomagają innym, a zajmowały w fali
całe miejsce oddziału i miały własne rozkazy. Kopacz według vaultu zasypywał fosę, ale w bitwie tego nie robił.

Zasada właścicielki: dodatkiem jest jednostka, która wpływa na oddział albo mu pomaga. Kto sam zadaje obrażenia, jak
Żagwiarz, zostaje zwykłym oddziałem.

## Decyzja

- **Pomocnicy** (`BattleConfig.HELPERS`): Drabiniarz, Cyrulik, Cieśla, Kopacz, Kot i Dobosz. Zwykłymi oddziałami zostają Żagwiarz,
  Ogniomistrz, Strzelec wyborowy, Górnik, Saper, Petardier, wozy, Taran, Wieża oblężnicza i artyleria. Mogą mieć pomocnika.
- **Przydział:** na Składzie wyprawy kwadrat z prawej strony kafelka otwiera listę pasujących pomocników. Jeden na oddział, 4 na falę,
  w tym najwyżej 2 Doboszów. Pomocnik nie zajmuje miejsca oddziału, ale liczy się do miejsc i żywności armii.
- **Kto komu:** Drabiniarz piechocie lekkiej i ciężkiej, Kot Taranowi i inżynierom (`MANTLET_UNITS`), reszta ludziom, nie machinom.
- **Skąd się biorą:** w zamku i w obronie dalej stoją oddziały do 10. Do ataku schodzą z nich pojedyncze jednostki, a kilku
  pomocników może zejść z jednego oddziału. Polegli odchodzą z tego samego oddziału. Nikt nie traci jednostek.
- **Działanie:** premia obejmuje wszystkich swoich w dotychczasowym zasięgu, nie tylko oddział pomocnika.
  - Cieśla i Kopacz wychodzą przed oddział do fosy na jego drodze, pracują 10 s i wracają. Oddział na nich nie czeka.
  - Kopacz zasypuje kratkę suchej fosy, która przestaje spowalniać także machiny. Kładka Cieśli pomaga na suchej i wodnej
    fosie, ale tylko ludziom.
  - Kot przejmuje strzały w pobliżu jak Osłona, a oddział idzie jego tempem. Manewru Osłona Kot już nie ma; piechota i Taran mają.
  - Cyrulik leczy 10 HP na sekundę, jeden na oddział.
- **Zachowanie:** jak Dobosz: idzie kratkę za oddziałem, nie walczy, nie ma rozkazu, po stracie oddziału dołącza do najbliższego
  walczącego i sam nie przedłuża bitwy. Obrona bez zmian.
- **Zapis:** pomocnik stoi w armii jako `[rodzaj, 1]` zaraz za swoim oddziałem. Stary zapamiętany skład z tymi jednostkami jako
  oddziałami traci je, a gracz przydziela je od nowa.
- **Wersja symulacji:** od 0.30.0 (`HELPERS_SIM_VERSION = 3000`). Starsza gra dalej wysyła je jako zwykłe oddziały.

Liczby są TYMCZASOWE.

## Rozważane opcje

- **Miejsce w armii za oddziałem** (wybrana): ten sam kształt danych co Dobosz, czytany przez bitwę, powtórkę, workera i serwer.
- **Premia tylko dla własnego oddziału:** odrzucona. Zmieniłaby działanie znanych jednostek i osłabiła je.
- **Oddział czeka przy fosie na Cieślę albo Kopacza:** odrzucona. Stojący oddział traciłby ludzi pod ostrzałem.
- **Pomocnicy także w obronie:** odrzucona. Zadania obrony działają na oddziałach i nie potrzebują zmiany.

## Konsekwencje

- Balans: fala może mieć 8 pełnych oddziałów i 4 pomocników, więc atak jest mocniejszy. Taran nie korzysta już z kładki Cieśli na
  suchej fosie; tę rolę ma Kopacz.
- Fosa: oddział często mija ją przed końcem pracy, więc kładka i zasypanie pomagają głównie następnym oddziałom i falom.
- Serwer: migracja `*_squad_helpers.sql` i test `squad_helpers_test.sql`. `begin_attack` nie zna wersji gry, więc przyjmuje oba układy,
  a wyzwalacz `attacks_check_helpers` żąda właściwego przy zapisie `sim_version` (`bad_army`). Fala ma do 12 wpisów, cała armia do 48.
- Bezpieczeństwo: klient wysyła tylko skład. Układ, własność jednostek, limity, straty i łup liczy serwer. Nowych danych gracza nie ma.

## Dotknięte notatki

- [[Jednostki]], [[Klasy jednostek i produkcja]], [[Manewry i zadania]], [[Interfejs]], [[Otwarte pytania]].
