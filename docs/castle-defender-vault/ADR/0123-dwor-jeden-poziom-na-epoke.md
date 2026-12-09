# ADR 0123: Dwór ma jeden poziom na epokę

- **Status:** przyjęty
- **Data:** 2026-12-09
- **Issue:** brak (prośba właścicielki w sesji; ustalenia w opisie PR)

## Kontekst

Budynek nie mógł przerosnąć Dworu, więc w każdej epoce gracz ulepszał Dwór poziom po poziomie (1–5, II.1–II.5 itd.),
zanim mógł ulepszyć inne budynki. Właścicielka chce, żeby budynki rosły w epoce do 5 bez Dworu, a Dwór blokował dopiero
poziom następnej epoki. Serwer liczy koszt i czas zabudowy sumą poziomów między starym a nowym zapisem i odrzuca budynek
wyżej niż Dwór (`building_over_manor`).

## Decyzja

1. **Dwór stoi zawsze na ostatnim poziomie swojej epoki** (5, 10, 15, 20, `Ages.age_end`). Nowy zamek dostaje Dwór 5,
   a przebudowa podnosi go od razu o 5 (`BuildConfig.next_level`). Reguła „budynek nie wyżej niż Dwór” zostaje bez
   zmian w grze i na serwerze, więc budynki rosną w epoce do 5, a poziom 1 następnej epoki wymaga przebudowy Dworu.
2. **Koszt przebudowy to suma dawnych poziomów nowej epoki** (drewno/kamień/żywność, bez złota): I → II 9000/7600/7600
   (dawne 6–10), II → III 27600/22900/22900 (11–15), III → IV 75500/62200/62200 (16–20). Dawne poziomy 2–5 epoki I
   przepadają.
3. **Czas przebudowy ma własną krzywą: I → II 8 h, II → III 24 h, III → IV 48 h** (#947, 09.12.2026). Pierwotnie była to
   suma dawnych poziomów, najwyżej 84 h, czyli 84 h na każde przejście; właścicielka uznała to za za długo. Koszt bez zmian.
   Przebudowy w toku zostają z czasem z chwili zlecenia; migracja `*_manor_upgrade_times.sql` zmienia tylko `private.build_time_ms`.
4. **Tabele Dworu zostają po 20 poziomach:** poziomy w środku epoki kosztują 0 i budują się w 0 ms, a ostatni poziom
   epoki niesie sumę. Dzięki temu `private.build_paid`, `private.build_need_ms` i `private.queue_head_ms` działają bez
   zmian; migracja `*_manor_per_age.sql` zmienia tylko `private.build_cost` i `private.build_time_ms`.
5. **Stare zapisy:** Dwór w środku epoki (np. 3 albo 7) podnosi się przy wczytaniu na koniec epoki (`BuildGrid.stored_level`),
   za darmo. Zlecenie Dworu, które nie prowadzi na następną epokę, przepada bez zwrotu (serwer liczy te poziomy jako darmowe,
   więc zwrot dałby niezgodny bilans).
6. **Premie z poziomu Dworu zostają** (limit armii, garnizon, limit pułapek, strefa obrony) i rosną skokami co epokę.
   Nowy gracz ma od startu premie Dworu 5.
7. **Rok na pasku** to pierwszy rok epoki (550, 1050, 1230, 1430). Cel samouczka „Ulepsz Dwór do poziomu 2” znika.

## Rozważane opcje

- **Dwór 5/10/15/20** (wybrana): reguła budynku i serwer bez zmian, najmniej ryzyka.
- **Dwór 1/2/3/4** (numer epoki): odrzucona. Wymaga przepisania każdego miejsca, które czyta poziom Dworu (limity, epoka
  zamku, progi 6/11/16 na serwerze, donżon, badania).
- **Koszt z poprzedniej epoki albo z doliczeniem poziomów 2–5:** odrzucone przez właścicielkę.
- **Premie liczone od pierwszego poziomu epoki:** odrzucone; wymagałyby zmian w limitach na serwerze.

## Konsekwencje

- Starszy klient po migracji przepłaca Dwór w środku epoki (serwer przyjmuje), ale jego przebudowa na 10/15/20 jest za tania
  i serwer ją odrzuca: migrację wgrywa się razem z wydaniem klienta.
- Zamki-boty (`BotCastle`) się nie zmieniają: wyrównanie Dworu dotyczy tylko zamku gracza (start gry i odczyt zapisu,
  także cudzego zamku do bitwy PvP), bo układ botów pilnują testy i weryfikacja bitew.
- Przebudowy Dworu nie mieszczą się w magazynie z jednym Magazynem: I → II potrzebuje 4 Magazynów poz. 5, a II → III
  i III → IV po 5 Magazynów na poziomie Dworu (`tests/test_age_balance.gd`).
