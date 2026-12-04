# ADR 0090: Rycerz konny to ewolucja Kopijnika z szarżą i pięcioma towarami

- **Status:** przyjęty
- **Data:** 2026-12-04
- **Issue:** #469

## Kontekst

Epoka III nie miała jednostki szybkiej, choć notatka [[Klasy jednostek i produkcja]] daje jej Rycerza konnego, a
[[Jednostki]] podają statystyki: HP 240, atak 30, zasięg 1, szybkość 5, „ciężka szarża w zbroi płytowej”, Stajnia,
koszt: koń, siodło i zbroja. A51 Rycerstwo (po A49 i A22) stało w drzewku z efektem „wkrótce”. Ticket pytał, ile
żelaza ma kosztować Rycerz względem Halabardnika (3 żelaza) i czy bierze broń z Kuźni. Szarża ×2 Kopijnika łamie się
na Pikinierze ([[ADR/0072-pikinier-i-hakownik-ewolucje-epoki-iv|ADR 0072]]), a ADR 0072 zapowiadał tę samą regułę
dla kolejnych jednostek z szarżą.

## Decyzja

- **Ewolucja:** Kopijnik → Rycerz konny od A51 (`UnitTypes.EVOLUTIONS`). Ta sama rola (ciężka jazda z szarżą) i ten sam
  budynek. Kopijnik zostaje do szkolenia ([[ADR/0062-starsze-jednostki-nadal-do-szkolenia|ADR 0062]]), Rycerz stoi
  w Stajni zaraz za nim.
- **Statystyki z notatki** (TYMCZASOWE): klasa szybka, HP 240, atak 30, zasięg 1, szybkość 5.
- **Koszt** (decyzja właścicielki): koń (Stajnia), siodło (Rymarz), zbroja płytowa (Płatnerz), kopia (Drzewcarz)
  i miecz (Kuźnia), czyli 4 żelaza pośrednio, o jedno więcej niż Halabardnik. Do tego 25 żywności (TYMCZASOWE).
- **Liczby pomocnicze** (TYMCZASOWE): utrzymanie 2 Ży/h i udźwig 10 jak reszta konnicy, szkolenie 75 s.
- **Szarża:** pierwsze uderzenie ×2 jak u Kopijnika, łamane przez Pikiniera, z premią Mistrza konnicy
  (`BattleConfig.CHARGE_UNITS`). Opis perku Mistrza konnicy mówi teraz o szarży konnicy.
- **Braki w panelu rekrutacji:** pięć towarów z pięciu budynków nie mieściło się w dwóch liniach przy 240 px, więc
  `RecruitPanel.missing_text` pisze liczbę tylko powyżej 1 („Brak: Koń (Stajnia), …, 20 Strzały (Strzałmistrz)”).
- **Powrót konia do magazynu** to jedna reguła dla całej konnicy, więc wydzielono ją do #795.
- **Serwer:** migracja `20261208100000_knight.sql` zna 38 rodzajów jednostek (epoka III, A51, Stajnia, towary, udźwig,
  utrzymanie, czas, siła obrony). A51 już był w drzewku serwera. Szarżę liczy ten sam kod GDScript, więc wydanie
  dostaje nowy `sim_version`. Boty i fale PvE Rycerza nie dostają.

## Rozważane opcje

- **Kopijnik → Rycerz** (wybrana): A51 wymaga A22, a obie jednostki to ciężka jazda z szarżą w Stajni.
- **Osobny kafelek bez ewolucji:** odrzucona. Dwie jednostki z szarżą bez związku na liście Stajni.
- **Jeździec → Rycerz** (przykład z [[ADR/0038-ewolucja-jednostek-zastepuje-starsza-w-rekrutacji|ADR 0038]]):
  odrzucona. Jeździec to lekka jazda na strzelców, a Kopijnik zostałby bez następcy.
- **Sama zbroja bez broni** (koń, siodło, zbroja; 3 żelaza jak Halabardnik): odrzucona przez właścicielkę.
- **Kopia albo sam miecz:** odrzucone. Właścicielka wybrała oba.

## Konsekwencje

- Serwer potrzebuje migracji przed klientem z #469. Starszy klient działa dalej.
- Stajnia ma 4 kafelki (Jeździec, Kopijnik, Rycerz konny, Wóz). Epoka III ma jednostki we wszystkich 5 klasach
  z wyjątkiem specjalnej (Cyrulik).
- Rycerz zużywa miecze z Kuźni i kopie z Drzewcarza razem z Puklerznikiem i Kopijnikiem.

## Dotknięte notatki

- [[Jednostki]]: Rycerz konny jako następca Kopijnika, z kosztem.
- [[Klasy jednostek i produkcja]]: ewolucja i koszt Rycerza.
- [[Drzewko technologiczne]]: A51 odblokowuje Rycerza.
- [[Otwarte pytania]]: ustalenie z #469 w sekcji „Ustalone”.
- [[ADR/README|ADR]]: wiersz 0090.
