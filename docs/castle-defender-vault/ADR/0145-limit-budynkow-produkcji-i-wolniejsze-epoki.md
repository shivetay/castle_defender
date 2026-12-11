# ADR 0145: Limit budynków produkcji na epokę, miejsca za złoto i wolniejsze epoki

- **Status:** przyjęty
- **Data:** 2026-12-11
- **Issue:** #1025

## Kontekst

Pierwszy tester, który doszedł do epoki II, zrobił to po 50,4 h od założenia konta (`progress_marks`). Zamiast ulepszać
budynki, rozbudował zamek wszerz: 21 Chat drwala, 13 Pól i spichlerzy i 13 Kamieniołomów na poziomach 1–4 oraz 24 Magazyny.
Dawało to ok. 3700 surowców na godzinę, czyli przebudowę Dworu na II (9000/7600/7600) w ok. 7 h produkcji.

Powody:

- `BuildConfig.count_limit` ograniczał tylko Bastion ([[ADR/0139-bastion-grot-i-szyja|ADR 0139]]).
- Nowy budynek poziomu 1 był 3–9 razy tańszy za +1 surowca na godzinę niż ulepszenie (koszt z `COST_PERCENT`, a produkcja
  z `EconomyConfig.BUILDING_PRODUCTION`). Chata L1 zwraca się w niecałe 2 h, więc produkcja rosła wykładniczo, aż zabrakło
  miejsca na mapie.
- Przebudowa Dworu na II trwała już tylko 8 h ([[ADR/0123-dwor-jeden-poziom-na-epoke|ADR 0123]], #947).
- Hamulec utrzymania armii był słaby: piechota zjada 1 Ży/h ([[Balans]], punkt 2.1).

## Decyzja

1. **Limit liczby budynków na rodzaj rośnie z epoką Dworu.** Chata drwala, Pole i spichlerz, Kamieniołom i Rybak:
   4 / 6 / 8 / 10 / 12 w epokach I–V. Magazyn: 5 / 6 / 7 / 8 / 9. Minimum 5 wynika z tego, że przebudowa Dworu ma się
   mieścić w magazynie (ADR 0123, `test_age_balance`). Do limitu liczą się place budowy i ruiny, a rozbiórka zwalnia
   miejsce. Inne budynki nie mają limitu.
2. **Miejsca ponad limit za złoto:** najwyżej +4 na rodzaj przez całą grę, a cena rośnie z każdym: **300 zł**, **800 zł**,
   **1500 zł** i **2500 zł** (razem 5100 zł na rodzaj).
   Kupione miejsce zostaje na stałe i dolicza się do limitu każdej epoki. Kupuje się je w BuildPanel, gdy rodzaj osiągnie
   limit, z oknem potwierdzenia. Zakup przyjmuje i zapisuje serwer, klient tylko prosi. Start sezonu zeruje kupione miejsca
   razem z zamkiem i złotem ([[ADR/0107-zerowanie-zamkow-na-start-sezonu|ADR 0107]]), a okno zakupu mówi „do końca sezonu”.
3. **Istniejące zamki ponad limitem zostają bez zmian.** Budynki stoją dalej, ale nowego ponad limit nie da się postawić.
4. **Przebudowa Dworu trwa o 2 h dłużej na każdym przejściu:** 10 h (I → II), 26 h (II → III), 50 h (III → IV),
   86 h (IV → V). Koszt zostaje bez zmian. Zastępuje to czasy z ADR 0123, punkt 3.
5. **Produkcja −10%** w tabelach Chaty drwala, Pola i spichlerza, Rybaka i Kamieniołomu, na wszystkich poziomach,
   zaokrąglona do całych jednostek. Bazowe 20/h grodu zostaje.
6. **Utrzymanie jednostek ×2 w żywności** (`UnitTypes.UPKEEP`). Limit utrzymania (najwyżej tyle, ile produkcji żywności)
   i głód działają jak dotąd. Istniejące armie nie dostają okresu ochronnego ani jednorazowego zapasu żywności: armia
   ponad nowym limitem traci po wydaniu jednostki z głodu jak zwykle (decyzja właścicielki po review PR #1027).
   Ostrzeżenie idzie w notatce do wydania.
7. Wszystkie liczby są **TYMCZASOWE** i liczy je też serwer (stawki, koszty, czasy, limit i miejsca).

## Rozważane opcje

- **Limit na epokę i miejsca za złoto** (wybrana): to najmniejsza zmiana, bo mechanizm `count_limit` i jego sprawdzanie
  na serwerze już istnieją przy Bastionie. Zatrzymuje wzrost wykładniczy, a ulepszanie znowu się opłaca.
- **Rosnący koszt każdej kolejnej kopii** (np. +25% za istniejący budynek): łagodniejsze, ale trudniejsze do pokazania
  w UI. Odrzucone.
- **Same czasy Dworu albo same stawki:** bez limitu tylko wydłużają czekanie i nie usuwają przewagi budowania wszerz.
  Weszły wyłącznie jako dodatek.
- **Utrzymanie w drewnie albo w złocie:** złoto łamie zasady z [[Ekonomia i złoto]] i kontrolę `gold_unbacked`, a nowy
  surowiec utrzymania wymaga nowego UI. Odrzucone na rzecz ×2 w żywności.
- **Ceny miejsc 100/200 zł i najwyżej 2 miejsca** (rekomendacja z grillingu): właścicielka wybrała najpierw 300/800 zł,
  a po review PR #1026 podniosła limit do 4 miejsc z rosnącą ceną 300/800/1500/2500 zł.
- **+2 miejsca w każdej epoce:** odrzucone, bo płacący gracz w późnych epokach znów budowałby wszerz.

## Konsekwencje

- Gra: epoka II ma przychodzić po kilku dniach, a nie po 2. Liczba producentów ogranicza armię mocniej, bo utrzymanie
  rośnie ×2, a produkcja żywności spada o 10%.
- Złoto: miejsca ponad limit to świadomy wyjątek od zasady 1 w [[Ekonomia i złoto]]. Płacący gracz kupuje tempo, a nie
  sufit: najwyżej +4 kopie na rodzaj i na poziomie, który każdy może zbudować.
- Serwer: `private.*` liczy limit z epoki Dworu i kupionych miejsc i odrzuca zapis ponad limit. Zakup miejsca zmniejsza
  bilans złota (`ruler_gold_left`). Stawki, czasy Dworu i utrzymanie wymagają migracji i podbicia `min_code`. Migracje
  na projekcie w chmurze wgrywa się tylko za zgodą właścicielki.
- Dane graczy: nowe pole z liczbą kupionych miejsc na rodzaj, przy zamku. Kasuje się z kontem i zeruje z sezonem.
- Wiki: reguła limitu, miejsca za złoto i nowe utrzymanie.
- Wykonanie w dwóch PR-ach: (1) limit i miejsca za złoto, (2) liczby, czyli Dwór, produkcja i utrzymanie.

## Dotknięte notatki

- [[Balans]]: nowa sekcja o limicie budynków produkcji, czasach Dworu, produkcji −10% i utrzymaniu ×2.
- [[Ekonomia i złoto]]: miejsca ponad limit jako wydatek złota i wyjątek od zasady 1.
- [[Otwarte pytania]]: wpis w „Ustalone”.
