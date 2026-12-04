# ADR 0079: Sprzęt jednostki według epoki zamku (puklerz żelazny Puklerznika)

- **Status:** przyjęty
- **Data:** 2026-12-04
- **Issue:** #534 (część #94)

## Kontekst

Puklerznik (#468, [[ADR/0044-puklerznik-lekka-epoki-iii|ADR 0044]]) płaci mieczem z Kuźni i drewnianą Tarczą od
Wytwórcy zbroi skórzanych. Notatka [[Jednostki]] zapowiada, że w późniejszej epoce puklerz ma być metalowy, z Kuźni.
Dotąd koszt jednostki w towarach był stały (`UnitTypes.UNITS`, na serwerze `private.unit_goods_cost`), a bilans
zbrojowni na serwerze ([[ADR/0035-serwer-liczy-dolna-granice-zuzycia-towarow|ADR 0035]]) liczy za każdą nową jednostkę ten jeden
koszt. Kuźnia od poziomu 16 (IV.1) robi już topory żelazne i piki (#621). Ustalenia z grillowania są w komentarzu w #534.

## Decyzja

- **Koszt według epoki zamku:** jednostka może mieć nowszy sprzęt od danej epoki zamku (`UnitTypes.AGE_GOODS_COST`:
  jednostka → [od epoki, koszt w towarach]). Ten koszt zastępuje koszt z tabeli w zamku tej epoki i późniejszej.
  Nie ma nowej technologii ani wyboru: jeden koszt naraz. Pierwszy przypadek: Puklerznik od epoki IV płaci mieczem
  i puklerzem żelaznym zamiast miecza i Tarczy.
- **Statystyki bez zmian:** sprzęt z nowszej epoki nie zmienia HP ani ataku, więc bitwa i `sim_version` zostają.
  Statystyki po zmianie sprzętu to osobna decyzja: #748.
- **Puklerz żelazny** (towar 36, „Puklerz żelazny”, TYMCZASOWE): Kuźnia od poziomu 16 z 2 żelaza i 1 drewna, 1 cykl
  na godzinę na poziom (13–17 na godzinę na IV.1–IV.5, jak topór i pika). Z mieczem to 3 żelaza na Puklerznika
  w epoce IV. Przepis jest na końcu listy, więc przy braku żelaza bierze je ostatni. Ikona 5×5 w zbrojowni; sylwetka
  Puklerznika w bitwie bez zmian.
- **Serwer:** migracja `*_iron_buckler.sql`: 37 towarów (zapis starszego klienta z 36 przechodzi), przepis, wejścia
  i zużycie drewna, nowa `private.unit_goods_cost_at(jednostka, epoka)` i `private.goods_balance` liczący koszt epoki
  zamku (`private.castle_age`). Gdy zamek zmienił epokę między dwoma zapisami, bilans liczy za każdą nową jednostkę
  tylko towary wspólne obu kosztów (dla Puklerznika sam miecz), bo serwer nie wie, czy jednostkę zwerbowano przed
  przejściem, czy po nim. Ta luka to jeden zapis na przejście epoki i najwyżej jedna tarcza na jednostkę.
- Starszy klient po migracji w zamku epoki IV płaci za Puklerznika Tarczą, więc jego nowy Puklerznik dostaje
  `unit_no_goods` (jak Hakownik po migracji Prochowni).
- Bez flagi w panelu admina.

## Odrzucone opcje

- **Nowa technologia epoki IV** (np. „Puklerz żelazny”) przełączająca koszt: więcej drzewka i migracji, a gracz
  i tak dostaje sprzęt razem z epoką.
- **Żelazny albo Tarcza** (zapasowy przepis): dwa koszty w bilansie serwera i niejasne dla gracza, co zejdzie.
- **Wyższe HP w epoce IV:** zmiana symulacji, weryfikatora i `sim_version`; przeniesione do #748.

## Konsekwencje

- Koszt jednostki w towarach zależy teraz od epoki zamku. Panel Wojska, komunikaty o brakach i rekrutacja biorą
  epokę zamku (`grid.age()`), a lista towarów jednostkowych i powiązania technologii (`TechLinks`) biorą wszystkie
  towary jednostki ze wszystkich epok (`UnitTypes.all_goods`).
- Kolejna jednostka z nowszym sprzętem to nowy wiersz w `AGE_GOODS_COST` i w `private.unit_goods_cost_at` (test
  pilnuje zgodności).
- Migrację wgrywa się przed wydaniem klienta z #534 (nowy klient zapisuje 37 towarów).
