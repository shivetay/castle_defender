# ADR 0080: Wóz bojowy: ruchoma osłona dla 4 strzelców

- **Status:** przyjęty
- **Data:** 2026-12-05
- **Issue:** #627 (część #110)

## Kontekst

[[Jednostki]] daje epoce IV Wóz bojowy (350 HP, atak 6, zasięg 4, szybkość 1, „ruchoma osłona dla 4 strzelców”,
A25, Kuźnia), ale bez zachowania w bitwie, kosztów i utrzymania. A25 Tabor wozowy (wymaga A12) był tylko w notatce
[[Drzewko technologiczne]]. Najbliższy wzór to Kot ([[ADR/0046-inzynieria-i-artyleria-epok-i-iii|ADR 0046]]): jednostki
obok żywego Kota dostają mniej obrażeń od strzał i smoły, a manewr Osłona ([[ADR/0030-manewry-i-zadania-epok-ii-iii|ADR 0030]])
każe oddziałowi iść przy innym i przejmować wymierzone w niego strzały. Ustalenia z grillowania są w komentarzu w #627.

## Decyzja

- **Jednostka 36** (inżynieria, epoka IV, Kuźnia, A25): statystyki z notatki Jednostki. Strzela jak zwykły strzelec
  (najpierw jednostki w zasięgu), bez przeładowania. W obronie nie walczy (`NOT_IN_DEFENSE`), siła obrony 0.
- **Osłona strzelców** (pasywna aura, TYMCZASOWE): każdy żywy Wóz bojowy atakującego osłania najwyżej 4 najbliższe
  jednostki strzeleckie swojej strony (klasa strzelecka, więc też Hakownik) najdalej 1 kratkę od siebie; przy remisie
  odległości niższe id. Osłonięty dostaje 50% obrażeń od strzał i kul (strzelcy, wieże) i od smoły, a wręcz pełne.
  Osłony kilku wozów się nie sumują. Gdy jeden z czterech padnie, osłonę dostaje następny w kolejce.
- **Osłona w planie ataku:** wóz dostaje manewr Osłona po A25 zamiast A21 (jak Kot i Taran po A6). Idzie przy
  wskazanym oddziale tempem wolniejszego, ale **nie przejmuje strzałów** wymierzonych w innych; chroni tylko aurą.
  Bez Osłony działa jak strzelec, a aura działa i tak, gdy strzelcy stoją obok. Plan nie sprawdza, czy wskazany oddział
  to strzelcy: przy innym oddziale wóz po prostu nikogo nie osłania.
- **Koszt i utrzymanie** (TYMCZASOWE): 120 drewna, 20 żelaza, 1 koń i 1 uprząż; utrzymanie 4 żywności na godzinę,
  udźwig 0, szkolenie 90 s. W złocie (ADR 0045) to mała machina (1 złota na dobę); naliczanie wejdzie w #535.
- **Technologia:** A25 Tabor wozowy, epoka IV, gałąź Atak, wymaga A12, zwykły koszt epoki IV.
- **Serwer:** migracja `*_war_wagon.sql`: tabele jednostek (37 rodzajów), A25 w `private.tech_tree`, siła obrony 0
  i `private.plan_techs_problem` z Osłoną wozem po A25. Aurę liczy ten sam kod bitwy w weryfikatorze, więc wydanie
  potrzebuje nowego `sim_version`.
- Bez flagi w panelu admina.

## Rozważane opcje

- **Pasywna aura na 4 najbliższych strzelców** (wybrane): limit „4 strzelców” z notatki coś znaczy, a rachunek jest
  deterministyczny i tani (wozów w bitwie jest kilka).
- **Wóz przejmuje strzały jak Osłona Kota**: odrzucone. Przy promieniu Osłony (2 kratki) wóz zbierałby wszystkie
  strzały, a limit 4 strzelców nic by nie zmieniał.
- **Osłona bez limitu strzelców** (jak Kot dla machin): odrzucone, bo notatka mówi o czterech.
- **Wóz broni zamku** (osłona strzelców na dziedzińcu): odrzucone na teraz; w razie potrzeby osobny ticket.

## Konsekwencje

- Hetman taboru (generał epoki IV, +20% obrażeń strzelców za wozem, [[Władca i generałowie]]) może korzystać
  z `Battle.war_wagon_covers`, gdy wejdzie.
- Liczby są TYMCZASOWE. Zmiana promienia, limitu albo procentu wymaga nowego `sim_version`, a zmiana kosztów nowej
  migracji z tabelami jednostek.
- Testy: `tests/test_war_wagon.gd` i pgTAP `supabase/tests/database/war_wagon_test.sql`.

## Dotknięte notatki

- [[Jednostki]]: rola i koszt wozu, link do ADR.
- [[Drzewko technologiczne]]: A25 w drzewku od #627.
- [[Manewry i zadania]]: Osłona Wozem bojowym po A25.
- [[Balans]]: osłona, koszt i utrzymanie wozu.
- [[Otwarte pytania]]: ustalenie z #627 w sekcji „Ustalone”.
- [[ADR/README|ADR]]: wiersz 0079.
