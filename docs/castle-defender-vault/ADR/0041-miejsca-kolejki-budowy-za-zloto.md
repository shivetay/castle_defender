# ADR 0041: Dodatkowe miejsca kolejki budowy za złoto, Dwór epoki III to Dom kasztelana

- **Status:** przyjęty
- **Data:** 2026-11-30
- **Issue:** #447

## Kontekst

Plan epoki III (#103, [[Budynki/Załoga i administracja]]) przewidywał budynek „Pałac / dom kasztelana” z opisem
„więcej slotów budowy”. Kolejka budowy ma jednego budowniczego i do 3 czekających zleceń
(`BuildConfig.BUILDERS`, `MAX_WAITING`). Serwer pilnuje czasu budowy kredytem (`build_credit_ms`,
`private.queue_head_ms`), który zakłada, że naraz buduje się jedno zlecenie. Złoto ma na serwerze górną
granicę `private.ruler_gold_left`: wszystkie wpływy minus znane wydatki, czyli generałów. Notatka
[[Progresja budowy]] mówi, że Dwór w epokach III–IV nazywa się Dom kasztelana. W [[Ekonomia i złoto]]
„druga kolejka budowy” była propozycją wydatku złota.

## Decyzja

- Pałac kasztelana nie jest osobnym budynkiem. Od poziomu 11 (epoka III) Dwór nazywa się „Dom kasztelana”.
  Zmienia się tylko nazwa, rysunek i reguły Dworu zostają.
- Gracz dokupuje za złoto dodatkowe **miejsca czekające** w kolejce budowy, już od epoki I. Pierwsze miejsce
  kosztuje 100 zł, a każde kolejne o 25% więcej (zaokrąglenie w dół od poprzedniej ceny): 100, 125, 156, 195.
  Najwyżej 4 miejsca, więc kolejka rośnie z 4 do 8 zleceń. Cała ścieżka kosztuje 576 zł. Liczby są TYMCZASOWE.
- Kupione miejsce zostaje na stałe. Przepada tylko z usunięciem konta, razem z zamkiem.
- Liczba kupionych miejsc jest w zapisie zamku (`queue.extra_slots`). Serwer przyjmuje tylko 0–4, odrzuca zapis
  z większą liczbą zleceń niż 4 + `extra_slots`. Cenę nowych miejsc liczy jako wydatek złota w bilansie zapisu
  (`private.build_flow`), a sumę cen kupionych miejsc odejmuje od górnej granicy złota (`private.castle_economy_problem`,
  obok kosztu generałów z `private.ruler_gold_left`). Klient nie może więc wpisać sobie miejsc bez wydania złota,
  które ma pokryte na serwerze.
- Drugi budowniczy, czyli dwie budowy naraz, to dalej technologia U6 Drugi plac budowy, w osobnym tickecie.
  Kolejka badań z miejscami za złoto to #527.

## Rozważane opcje

- **Miejsca czekające za złoto i zmiana nazwy Dworu** (wybrana): decyzja właścicielki. Kredyt czasu budowy
  na serwerze się nie zmienia, a złoto ma już mechanizm pokrycia.
- **Nowy budynek Pałac z drugim budowniczym**: odrzucony. Dubluje U6, wymaga przebudowy kredytu czasu
  na równoległe budowy, nowej grafiki i nowego `kind` na serwerze.
- **Zakup dopiero od epoki III**: odrzucony przez właścicielkę. Wygoda kolejki ma być dostępna od początku gry.
- **Miejsce na czas (np. 150 zł na 7 dni, [[Ekonomia i złoto]])**: odrzucone. Zakup jest jednorazowy i stały.

## Konsekwencje

- Gra: nowy wydatek złota z rosnącą ceną. Kolejka bez zakupu działa jak dotąd (1 + 3).
- Kod: limit kolejki liczy się z `BuildQueue.extra_slots`, a nie ze stałej. Panel kolejki ma przycisk zakupu.
  Zapis zamku dostaje pole `queue.extra_slots`.
- Serwer: migracja sprawdza `extra_slots` i limit zleceń oraz zmienia `ruler_gold_left`. Do tego testy pgTAP.
  Starsze zapisy bez pola mają 0 miejsc.
- Dane graczy: jedna liczba w zapisie zamku, kasowana z kontem.
- Dalej: U6 (równoległa budowa), #527 (kolejka badań).

## Dotknięte notatki

- [[Budynki/Załoga i administracja]]: Pałac zastąpiony nazwą Dworu w epoce III i miejscami za złoto.
- [[Ekonomia i złoto]]: wydatek „Dodatkowe miejsca kolejki budowy” z ceną i limitem.
- [[Otwarte pytania]]: ustalenie z #447.
