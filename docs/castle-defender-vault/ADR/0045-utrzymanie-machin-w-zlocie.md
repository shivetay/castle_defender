# ADR 0045: Utrzymanie machin oblężniczych w złocie

- **Status:** zastąpiony przez [[ADR/0145-utrzymanie-machin-odejmuje-serwer|ADR 0145]]
- **Data:** 2026-12-01
- **Issue:** #535 (z grillowania #105)

## Kontekst

Machiny oblężnicze (#105, [[ADR/0046-inzynieria-i-artyleria-epok-i-iii|ADR 0046]]) mają liczną obsługę. Właścicielka
chce, żeby oprócz żywności kosztowały złoto za każdy dzień. Dziś złoto nie ma stałych kosztów: żołnierze go nie
kosztują, a serwer pilnuje pokrycia salda (`private.ruler_gold_left`, odmowa `gold_unbacked`,
[[Ekonomia i złoto]]). Klient nie jest zaufany, więc koszt liczony tylko w kliencie oszust by pominął.

## Decyzja

- **Stawki:** małe machiny 1 złota na dobę (Taran, Kot, Balista, Perriera), duże 3 złota na dobę (Mangonela, Trebusz,
  Wieża oblężnicza). Cieśla, Drabiniarz i Górnik to ludzie i nie płacą złota.
- **Naliczanie liczy serwer:** przy każdym zapisie zamku nalicza pełne doby od ostatniego naliczenia według machin
  z poprzedniego zapisu i dolicza je do wydatków w pokryciu złota. Klient liczy to samo, żeby saldo na ekranie się
  zgadzało.
- **Brak złota:** saldo nie schodzi poniżej 0 i nie ma długu. Machina nieopłacona za daną dobę stoi: nie można jej
  wziąć do planu ataku. Po opłaceniu kolejnej doby znów jest dostępna. Nie dezerteruje i nie przepada.
- **Kolejność opłat przy niepełnym saldzie:** najpierw małe, potem duże, w każdej grupie w stałej kolejności jednostek.
  Wynik jest deterministyczny w kliencie i na serwerze.

## Rozważane opcje

- **Doba po dobie przy zapisie zamku** (wybrana): koszt jest naprawdę „na dzień”, a serwer liczy go z danych, które
  już ma.
- **Opłata przy każdym ataku z machinami:** prostsza, ale nie jest kosztem dziennym. Odrzucona.
- **Dług albo dezercja przy braku złota:** odrzucone. Gracz bez złota nie traci armii, bo złoto nie może kupować
  zwycięstwa ([[Ekonomia i złoto]]).

## Konsekwencje

- Złoto dostaje pierwszy stały wydatek. Gracz bez płacenia utrzyma machiny złotem z gry (boty, fale, Targ, łup).
- Serwer musi pamiętać czas ostatniego naliczenia. Nowe pole dotyczy zamku, a nie danych osobowych, i kasuje się
  razem z kontem.
- Plan ataku na serwerze odrzuca nieopłacone machiny tak samo jak klient.
- Robota: #535, po artylerii z #105.

## Dotknięte notatki

- [[Ekonomia i złoto]]: utrzymanie machin w tabeli wydatków.
- [[Otwarte pytania]]: ustalenie w sekcji „Ustalone”.
- [[ADR/README|ADR]]: wiersz 0045.
