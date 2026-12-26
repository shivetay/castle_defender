# ADR 0240: Mapa 72×72 z pasem 4 kratek bez zabudowy

- **Status:** przyjęty
- **Data:** 2026-12-24
- **Issue:** #1364

## Kontekst

Duży zamek dochodzi prawie do krawędzi mapy 64×64, a na krawędzi stoi obóz atakującego, więc zamek i obóz
stykają się ze sobą. Sama większa mapa nie pomaga: budować wolno do krawędzi, więc zamki urosłyby w nowe miejsce.

- Rozmiar mapy wchodzi do generatora terenu (wzgórze, rzeka, drogi). Zmiana `TerrainMap.SIZE` dałaby z tego samego
  seeda inny teren pod istniejącymi zamkami.
- Bitwa trwa najwyżej 180 s, a gospodarka przestaje być celem po 90 s ([[ADR/0197-donzon-przed-gospodarka-i-polowa-bitwy|ADR 0197]]).
  Dodatkowe 4 kratki to ok. 8 s marszu przy szybkości 2, 5 s przy 3 i 3 s przy 6.
- Kratka `[-1, -1]` w planie znaczy „brak”, więc pas nie może mieć ujemnych współrzędnych.
- Powtórkę obrony telefon liczy od nowa bieżącą wersją gry i nie sprawdza, w jakiej wersji był atak.

## Decyzja

**Mapa**
- Mapa ma 72×72 kratki: dzisiejszy teren 64×64 zostaje identyczny, a z każdej strony dochodzi pas 4 kratek.
  Rzeka i drogi ciągną się przez pas, a obozy stoją na nowej krawędzi.
- Budować wolno tylko na dawnym 64×64. Żaden zamek się nie przesuwa.
- Gracz widzi pas zawsze, także na własnym zamku, jako dziki teren bez wpływu na walkę. W trybie budowy siatka kończy
  się na granicy, którą obrysowuje linia z palety epoki. Próba budowy na pasie daje komunikat „Tu nie wolno
  budować: miejsce na obóz wroga”.

**Rozkazy**
- Trasa ataku i ręczny postój Ostrzału mogą leżeć na pasie.
- Posterunki, patrole i pułapki obrony mogą stać tylko na dawnym 64×64. W trakcie walki oddziały obrony mogą wejść na pas.
- Plan ataku ma kratki 0–71 w układzie całej mapy. Zamek i obrona zostają przy 0–63 w układzie dawnego terenu.
  Serwer wybiera zakres planu po wersji symulacji, a budynki, posterunki i pułapki na pasie odrzuca.
- Działa mogą strzelać z pasa, chyba że pomiar uruchomi regułę niżej.

**Balans**
- Najpierw powstaje narzędzie do pomiaru odsetka wygranych: te same zamki i seedy na mapie 64 i 72, epoki I–VI, zamek
  mały i duży, osobno ataki z artylerią. Posłuży też #723.
- Limit bitwy i próg gospodarki zmieniają się na 188 s i 98 s, gdy odsetek wygranych atakującego spadnie średnio o ponad
  3 punkty procentowe albo w jednej epoce o ponad 6. Inaczej zostaje 180 s i 90 s.
- Spadek liczy się tylko z zestawów (epoka, zamek, armia), w których atakujący wygrywa przed zmianą co najmniej 10%
  bitew. Pozostałe raport wypisuje jako „nie do oceny”. Epoka bez takiego zestawu nie wchodzi do średniej i ocenia
  się ją osobno, z prawdziwych bitew (dopisane 2026-12-24 po próbie narzędzia, uzasadnienie niżej).
- Gdy ataki z artylerią zyskają ponad 5 punktów, działa muszą zejść z pasa, zanim zaczną strzelać. Zasięgów nie zmieniamy.

**Wydanie**
- Zmiana wchodzi w pierwszym wydaniu po 0.30.0 (po epoce VI), z nową wersją symulacji, naraz dla PvP, botów i fal PvE.
- `min_code` rośnie od razu po publikacji w Play ([[ADR/0006-wymuszenie-aktualizacji-wersji-klienta|ADR 0006]]).
- Ataki trwające w chwili wydania serwer dolicza packiem ich wersji.
- Obrony sprzed zmiany tracą powtórkę: szara karta „Powtórka z poprzedniej wersji gry”. Wynik i łup zostają.

## Dopisek: zestawy nie do oceny (2026-12-24)

Próba narzędzia `tools/win_rate.gd` na mapie 64×64 (40 bitew na epokę, #1368) dała wygrane atakującego: epoki I–IV
55–73%, V 23%, VI 0%, choć w V i VI narzędzie zostawia w zamku tylko 50% i 25% załogi. W epoce V wygrywała wyłącznie
piechota na małym zamku. Zestaw z zerem wygranych nie może pokazać spadku, tylko zaniża średnią, więc próg 3 punktów
mógłby nie zadziałać. Zysk artylerii (próg 5 punktów) liczy się ze wszystkich jej bitew, bo wzrost widać także od zera.

Skutek: o limicie bitwy decydują epoki I–IV i część V, a epoka VI czeka na dane z prawdziwych bitew.

**Dopisek 24.12.2026: limit 188/98 s bez pełnego pomiaru**
- Właścicielka przerwała pomiar po 209 z 1080 par bitew i zdecydowała o zmianie na 188 s i 98 s od razu.
- Wynik częściowy: atakujący wygrał 142 bitwy przed zmianą mapy i 132 po niej (68% i 63%). To prawie same małe zamki,
  a artyleria tylko w epoce I. Reguła o artylerii (próg 5 punktów) zostaje niesprawdzona: działa dalej mogą strzelać z pasa.
- Plan ataku na gracza ma 6 minut zamiast 7. Serwer przyjmuje wynik do 10 minut od startu, a 7 minut planu i 188 s bitwy
  już się w nich nie mieszczą.

## Rozważane opcje

- **Pas 4 kratek** (wybrany): odsuwa obóz przy umiarkowanie dłuższym marszu.
- **Pas 8 kratek (80×80)**: odrzucony, marsz wolnych jednostek dłuższy o ok. 16 s.
- **`TerrainMap.SIZE` = 72**: odrzucone, zmienia teren pod istniejącymi zamkami.
- **Pas bez zabudowy na mapie 64×64**: odrzucony, nie pomaga zamkom, które już dochodzą do krawędzi.
- **Od razu 188/98 s**: odrzucone na rzecz pomiaru z progiem ustalonym z góry.
- **Średnia ze wszystkich zestawów**: odrzucona, zestawy bez wygranych zaniżają spadek.
- **Rozkazy obrony na pasie**: odrzucone, obrońca zastawiałby pułapki pod samym obozem.
- **Boty i fale PvE później niż PvP**: odrzucone, dwa rozmiary mapy naraz to różne zasady i podwójne testy.
- **Odtwarzanie starych powtórek na mapie 64×64**: odrzucone, powtórki i tak wygasają po 30 dniach
  ([[ADR/0039-retencja-danych-atakow|ADR 0039]]).
- **Wydanie razem z epoką VI**: odrzucone, nie byłoby wiadomo, co zmieniło balans: mapa czy nowe jednostki.

## Konsekwencje

- Potrzebna jest migracja z zakresem kratek planu zależnym od wersji symulacji i testy pgTAP. `attack_replay` albo historia
  obron musi podawać, że atak jest sprzed zmiany mapy.
- Klient nie zyska na starej wersji: po podniesieniu `min_code` nie zaatakuje już z krótszym marszem.
- Test porównuje środkowe 64×64 ze starym generatorem kratka po kratce i sprawdza dojście z obozu z każdej strony.
- Teren ma ok. 27% więcej pikseli. Płynność na telefonie sprawdza właścicielka.
- Bez nowych danych o graczu.

## Dotknięte notatki

- [[Widok zamku]]: planowany rozmiar mapy.
- [[Otwarte pytania]]: wpis w „Ustalone”.
