# ADR 0247: Władcy testerów: Żelazny Strażnik, Zegarmistrz i Alchemik

- **Status:** przyjęty
- **Data:** 2026-12-28

## Kontekst

Sezon 1 zeruje zamki wszystkim, którzy grali w testach (#1390). Właścicielka chce dać im za to darmowego władcę w lekko
technicznej fantastyce, z małym bonusem, który nie psuje gry. Z trzech makiet wybrała wszystkie i chce, żeby gracz sam
zdecydował, którego użyje.

## Decyzja

1. **Trzej władcy na jeden zamek**, wybierani jak Jarl, Konung, Mieszko i Jan
   ([[ADR/0192-wladcy-wikingowie-jarl-i-konung|ADR 0192]], [[ADR/0238-wladcy-mieszko-i-jan-iii|ADR 0238]]): tylko do nowego
   zamku, do jego końca, bez zużycia wyboru na sezon. Inaczej niż tamtych, testerzy wybierają ich także na ekranie „Nowy
   sezon”, bo prezent przychodzi razem z zerowaniem zamku. „Dalej” czeka tam na odpowiedź serwera o władcach.
2. **Kto dostaje:** każde konto, które ma zamek w chwili zerowania na start Sezonu 1. Dostaje wszystkich trzech, ich
   dekoracje i tytuł Wielki Tester. Nadaje serwer (`private.season_reset_castles`), raz, bez udziału klienta. Gracz z atakiem
   w toku dostaje je razem z zerowaniem swojego zamku. Kolejne sezony nic nie dają. Liczy się
   pierwszy nieanulowany sezon, a nie numer 1: na produkcji numer 1 zużył anulowany sezon próbny z 8.12.2026.
3. **Nigdy na sprzedaż:** w katalogu są tylko „od admina” (`{admin}`), a dekoracje „z władcą” (`{ruler}`).
4. **Perki tylko w zamku** (TYMCZASOWE), bez wpływu na bitwę:

| Władca | Plus | Minus |
|---|---|---|
| Żelazny Strażnik | czas budowy −5% | czas szkolenia +5% |
| Zegarmistrz | czas badań −5% | czas szkolenia +5% |
| Alchemik | żywność +5 pkt proc. | czas budowy budynków gospodarczych +5% |

5. **Wygląd:** jeden portret na władcę, własna tarcza z ramką i ozdoba. Budynki zostają zwykłe, tylko okna i proporce świecą
   na błękitno, a trzy budynki (`TesterLooks.GEAR_KINDS`) mają mosiężną zębatkę. Nazwy jednostek i budynków bez zmian,
   ostrokół zostaje.

## Skutki

- Serwer liczy to, co przyspiesza: `private.build_time_cut`, `private.research_cut`, `private.production_max`
  i `private.food_production`. Wolniejszych czasów nie sprawdza, jak u Komesa.
- `attacks` zapisuje także tych władców, bo wygląd zamku obrońcy zależy od władcy.
- Starszy klient nie zna tych identyfikatorów: pokazuje zwykły zamek i ich nie proponuje.
- Admin może ich dać i cofnąć pojedynczemu graczowi. Po cofnięciu zamkiem rządzi Kasztelan.
- Id zestawów (46–48) i ozdób (33–35) stoją za płatnymi, więc zestaw władcy to `PortraitSets.RULER`, a nie liczba od
  pierwszego wikinga.
