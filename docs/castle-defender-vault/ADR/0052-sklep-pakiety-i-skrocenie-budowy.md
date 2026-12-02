# ADR 0052: Sklep: pakiet „wóz” i skrócenie budowy, rozszerzenie ADR 0014

- **Status:** przyjęty
- **Data:** 2026-12-02
- **Issue:** #577 (część #174; ustalenia w komentarzu „Ustalenia” w #577)

## Kontekst

[[ADR/0014-sklep-darmowe-oferty-z-odnowieniem|ADR 0014]] ustalił darmowe oferty w Targu, z których każda daje jeden
surowiec albo złoto. Ticket #577 dokłada dwa kolejne rodzaje oferty, bo właścicielka chce, żeby sklep dawał coś
więcej niż ilość jednego surowca. Klient nie jest zaufany ([[Serwer]]): kredyt czasu budowy i zasoby w pakiecie
przyznaje serwer, tak samo jak nagrodę z ADR 0014. Złoto z pakietu wlicza się do `private.ruler_gold_left`
(`gold_unbacked`), jak zwykłe złoto z oferty.

## Decyzja

1. **Skrócenie budowy** (`kind = 2`): oferta „Skróć budowę o N min” skraca zlecenie w toku, czyli pierwsze w kolejce
   budowy. Serwer zapisuje N min w `private.castle_build_bonus`, a wyzwalacz zapisu zamku dolicza je do czasu
   dostępnego dla budowy przy najbliższym zapisie gracza (kredyt `build_credit_ms`) i kasuje wiersz. Gra od razu
   przesuwa koniec zlecenia, najwcześniej na teraz. Nadmiar czasu przepada (kredyt jest przycinany do czasu
   zlecenia w toku). Zapis wiersza `castles` z serwera podbiłby `updated_at` i zabrał graczowi upływ czasu,
   dlatego premia czeka w osobnej tabeli. Pierwszy zapis nowego zamku (po resecie) premię tylko kasuje. Gdy kolejka w zapisanym zamku jest pusta, odbiór kończy się odmową `no_build`
   („Nic się nie buduje”).
2. **Tylko budowa**: skrócenie działa na budowę. Badania i rekrutacja są poza zakresem.
3. **Limity skrócenia**: `build_minutes` od 5 do 240 (CHECK w bazie) i `build_minutes <= cooldown_minutes`, więc oferta
   nie daje więcej czasu, niż trwa jej odnowienie.
4. **Pakiet „wóz”** (`kind = 1`): zawiera ilości drewna, kamienia, żywności i złota; co najmniej dwie z nich muszą być
   większe od zera. Limity jak w ADR 0014: złoto do 100, pozostałe surowce do 2000. Magazyn przyjmuje wszystko
   albo nic: gdy któregoś surowca nie ma miejsca, odbiór kończy się `storage_full` i nic się nie dopisuje.
   Złoto z pakietu wlicza się do `ruler_gold_left`.
5. **Schemat**: `shop_offers.kind` (0 surowiec, 1 pakiet, 2 skrócenie budowy), `bundle integer[4]` i `build_minutes`.
   Dla pakietu i skrócenia pola `resource` i `amount` są puste, a CHECK pilnuje pól zgodnych z typem.
   Stare oferty mają `kind = 0`. Stary klient pomija wiersze bez `resource`, więc `min_code` się nie podnosi.
6. **Panel admina**: w ramach #577 osobny PR w `castle_defender_admin` (wybór typu, pola pakietu i minut,
   walidacja tak jak CHECK). Migracja wchodzi przed wydaniem panelu.
7. **UI**: pakiet ma ikonę wozu (`PixelIcons`) i ilości, np. „300 Dr 200 Ka 200 Ży”. Skrócenie ma ikonę klepsydry
   i opis „-30 min budowy”. Domyślne nazwy: „Wóz z zapasami” i „Skrócenie budowy”.
8. **Bez flagi** z panelu admina: oferty włącza i wyłącza sam panel admina, zgodnie z zasadą z ADR 0021 (flagi
   tylko na wyraźną prośbę).
9. **Poza zakresem**: płatne oferty, reklamy ([[ADR/0014-sklep-darmowe-oferty-z-odnowieniem|ADR 0014]] i #33),
   wóz sprzedawcy (#268).

## Rozważane opcje

- **Pakiet z kilkoma surowcami i skrócenie tylko budowy** (wybrana): jeden rodzaj oferty na jedną nagrodę, a
  skrócenie działa tam, gdzie gracz czeka najdłużej. Dwa nowe rodzaje oferty łatwo rozdzielić po `kind` i stare
  wiersze zostają bez zmian.
- **Osobna tabela na pakiety**: odrzucona. Oferty już mają grupy, odnowienie, archiwum i odbiór przez serwer, więc
  nowy rodzaj w tym samym modelu jest prostszy i nie dubluje logiki odbioru.
- **Skrócenie także badań i rekrutacji**: odrzucone (ustalenie 2). Kolejki badań i rekrutacji mają własne
  zasady i to osobne decyzje balansu.
- **Skrócenie ponad odnowienie**: odrzucone (ustalenie 3). Oferta nie może dać więcej czasu, niż trwa jej
  odnowienie.
- **Nadmiar skrócenia przechodzi na następne zlecenia**: odrzucone (ustalenie 1). Skrócenie dotyczy tylko
  zlecenia w toku, więc jest proste do sprawdzenia na serwerze.
- **Częściowy odbiór pakietu, gdy magazyn się zapełni**: odrzucony. Gracz dostaje wszystko albo nic, bez
  dziur w bilansie.

## Konsekwencje

- Serwer sprawdza pakiet i skrócenie przy odbiorze w `claim_offer`: surowce idą do `castle_loot_pending`
  (jak w ADR 0014), minuty do `private.castle_build_bonus`. Gra stosuje skrócenie od razu, a serwer przyjmuje
  szybszą budowę dopiero przy zapisie zamku z doliczoną premią.
- Schemat i CHECK-i są w migracji `*_shop_bundles_speedup.sql` z testami pgTAP dla każdego typu oferty. Migracja
  wchodzi przed panelem admina, bo panel pisze pola `bundle` i `build_minutes`.
- Stary klient widzi tylko oferty surowców i pomija pakiety i skrócenia, więc wydanie nie podnosi `min_code`.
- Nowe dane o graczu: odbiór zapisuje typ i kopię nagrody (pakiet albo minuty), a premia w toku to jedna liczba
  na gracza. Oba kasują się z kontem.
- Płatne oferty, reklamy (#33) i wóz sprzedawcy (#268) zostają na później, każde z własną decyzją.

## Dotknięte notatki

- [[Balans]]: wiersz Sklep dla pakietu „wóz” i skrócenia budowy, z limitami i ustaleniami z #577.
- [[Otwarte pytania]]: wpis w „Ustalone” z datą 02.12.2026 i #577; pytanie o oferty przeniesione z „Pytania otwarte”.
- [[ADR/0014-sklep-darmowe-oferty-z-odnowieniem|ADR 0014]]: zestawy wielu surowców są w tym ADR-ze.
