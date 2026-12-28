# ADR 0248: Szturm epok V i VI: mocniej w budynki, słabsze działa obrońcy

- **Status:** przyjęty
- **Data:** 2026-12-28
- **Issue:** brak (prośba właścicielki przed otwarciem epoki V, #1082, i VI, #1093)

## Kontekst

Zamków epok V i VI nie dało się zdobyć. Przy pełnej załodze i dzisiejszych zasadach atakujący wygrywał 33% bitew
w epoce IV, a w epokach V i VI żadnej (po 36 bitew, zamki-boty, armie 120–220% załogi). Prawie każdy atak kończył limit
czasu: wytrzymałość rośnie z epoką szybciej niż obrażenia. W epoce VI dochodzi ogień dział: mały zamek z O11 i Prochownią
ma ich 21, a w epoce V 4.

## Decyzja

1. **Budynki:** jednostki epok V i VI zadają budynkom na poziomach 21–30 obrażenia ×3, a ich artyleria ×5
   (`BattleConfig.siege_percent`).
2. **Działa obrońcy:** w zamku z Dworem epoki V kula zadaje 30, a z Dworem epoki VI 15, zamiast 40. W epokach I–IV zostaje 40. Liczy się
   Dwór, a nie baszta, żeby ulepszenie baszty nie osłabiało jej działa.
3. **Petarda i mina** ([[ADR/0217-petardier-petarda-na-brame|ADR 0217]], [[ADR/0235-minier-i-pontonier-mina-i-most|ADR 0235]])
   mają stałe obrażenia i premii nie dostają. Mina ×3 burzyłaby mur jednym wybuchem.
4. **Epoki I–IV bez zmian:** ich zamki dostają tyle co dotąd od każdego, a ich jednostki biją tyle co dotąd.
   Jednostka epoki I–IV, która atakuje zamek z Dworem epoki V albo VI (np. w fali PvE), też trafia na słabsze działa.
   Wspólne zasady (188 s, limit oddziałów, morale) też zostają.

Liczby są TYMCZASOWE.

## Rozważane opcje

- **Mnożnik obrażeń w budynki** (wybrana): nie rusza HP, które widzi gracz i zna serwer.
- **Mniej HP budynków epok V i VI**: odrzucona. Mur epoki VI mógłby być słabszy niż mur epoki IV, a krzywa HP jest też
  w sile zamku i w migracjach.
- **Dłuższa bitwa albo więcej oddziałów**: odrzucona, bo zmienia też epokę IV.
- **Tylko słabsze działa**: odrzucona, bo bez szybszego burzenia ataki dalej kończył limit czasu.

## Konsekwencje

- **Pomiar jest niepełny** (przerwany na prośbę właścicielki, głównie małe zamki i piechota). Zamek bez O11 i Prochowni:
  epoka V 11 wygranych z 21, epoka VI 9 z 19. Zamek z O11 i Prochownią, przy działach 40 w V i 20 w VI: epoka V 2 z 16, epoka VI 1 z 14; epoka IV z tym
  samym zestawem 11 z 22. Dlatego działa zeszły do 30 i 15; tych dwóch liczb nikt jeszcze nie zmierzył.
- Dużego zamku-bota nie zdobywa w pomiarze nikt, także w epoce IV. To skutek wspólnych zasad, poza tą zmianą.
- Zmiana bitwy wchodzi z nowym `sim_version` z wydania
  ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]). Bez migracji i bez nowych danych gracza.

## Dotknięte notatki

- [[Balans]]: liczby szturmu epok V i VI oraz działa w zamkach tych epok.
