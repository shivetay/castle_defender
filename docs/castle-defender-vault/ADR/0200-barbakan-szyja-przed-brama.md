# ADR 0200: Barbakan i szyja przed bramą

- **Status:** przyjęty
- **Data:** 2026-12-21
- **Issue:** #615 (technologia O12 z #611, brona z [[ADR/0057-brona-opada-po-wylamaniu-bramy|ADR 0057]])

## Kontekst

O12 Barbakan jest w drzewku od #611 z opisem „budynek Barbakan (wkrótce)”. Vault opisuje go jako „przedbramie, pułapka
dla wroga”, ale nie mówi, jak działa pułapka. Brama się nie otwiera: brona po pierwszym wyłamaniu przywraca jej 50% HP
(ADR 0057). Pola przechodnie (fosa, Częstokół, stok) spowalniają i ranią wroga, ale nie mają HP. Żaden budynek nie był
dotąd najpierw przeszkodą, a potem przechodnim polem.

## Decyzja

- Barbakan to nowy budynek obrony epoki IV (rodzaj 65), od poziomu 16, wymaga O12, jeden na zamek.
- Ma rozmiar 3×2 i musi stykać się dłuższym bokiem z Bramą od zewnątrz. Rysunek zwraca się ku bramie.
- Póki stoi, jest przeszkodą z HP rodzaju 250% (Brama ma 200%). Dla tarana i jeźdźca nie jest twardy, jak Brama:
  taran rozbija najpierw barbakan.
- Po zburzeniu jego pola stają się **szyją**: przechodnim przesmykiem, w którym wróg idzie z prędkością 50% i co sekundę
  traci 2% maksymalnego HP od obrońców bramy. Szyja działa, dopóki brama przy barbakanie stoi.
- Koszt na poziomie 16: `[80, 150, 40, 0]` (drewno, kamień, żywność, złoto), czas 60 s. Kamień 150, a nie 160, żeby koszt
  poziomów 20–30 mieścił się w magazynie z jednym Magazynem (ADR 0022). Liczby są tymczasowe, do strojenia.
- Bitwa się zmienia, więc wydanie z Barbakanem dostaje nowy `sim_version`. Pole sumy kontrolnej miesza się dopiero wtedy,
  gdy barbakan zostanie zburzony i powstanie szyja (stare sumy bez zmian).
- Bez flagi w panelu admina. Generał „Starosta barbakanu” i Rawelin (#112) są poza tą decyzją.

## Rozważane opcje

- **Szyja po zburzeniu** (wybrana): oddaje przedbramie — wróg przebija zewnętrzną furtę i wpada w ciasny przesmyk pod
  ostrzałem. Nie powtarza machikułów (kamienie pod murem, ADR 0187) ani jednorazowych pułapek.
- **Sama przeszkoda z dużym HP**: odrzucona, bo to nie jest pułapka, tylko gruby mur przed bramą.
- **Stała strefa śmierci przed barbakanem**: odrzucona, bo dubluje machikuły i działa także, gdy wróg nic nie przebił.

## Konsekwencje

- Nowy rodzaj budynku: dane, grafika z kodu (5 poziomów epoki IV, 4 stany zniszczeń), wiki i opis w panelu budowy.
- Bitwa dostaje pierwszy budynek, który po zburzeniu staje się przechodnim polem z efektem.
- Serwer: migracja dopisuje rodzaj 65 do kosztów, czasu, startu od poziomu 16, limitu jednego na zamek i blokady O12;
  testy pgTAP. Migrację wgrywa CI po merge'u.
- Dalej: generał „Starosta barbakanu” (osobny ticket), Rawelin jako następca w epoce V (#112).

## Dotknięte notatki

- [[Budynki/Obrona]]: opis Barbakanu.
- [[Drzewko technologiczne]]: O12 daje budynek Barbakan.
