# ADR 0064: Nowy budynek od wybranej epoki zamku

- **Status:** przyjęty
- **Data:** 2026-12-03
- **Issue:** #664

## Kontekst

Nowy budynek stawiał się zawsze na poziomie startowym swojego rodzaju (`BuildConfig.start_level`: 1, a dla
rodzajów nowej epoki 6 albo 11, [[ADR/0011-budynki-epoki-ii-od-poziomu-6|ADR 0011]]). Gracz w epoce III, który
stawiał nową Palisadę, Bramę albo Wieżę, dostawał drewnianą budowlę na poziomie 1. Nazwy i kamień epoki III
(Mur kurtynowy, Baszta czworoboczna, Brama z broną, `BuildingTypes.AGE_III_NAMES` i `AGE_III_STONE`) są od
poziomu 11, więc gracz musiał przejść całą drogę ulepszeń 1 → 11 osobnymi zleceniami (#664).

[[Progresja budowy]] mówiła, że nowy budynek starszego rodzaju płaci całą drogę od poziomu 1. Serwer
(`private.build_paid`, `private.build_need_ms`) liczył postawiony budynek jako wszystkie poziomy od startu rodzaju,
ale zlecenie w kolejce na placu budowy tylko jako swój poziom.

## Decyzja

1. **Przełącznik epoki:** każdy nowy budynek z poziomami (`BuildingTypes.has_levels`) ma na karcie budowy
   (`BuildPanel`, dolny rząd z przyciskami I–IV) i w trybie budowy z podglądem
   ([[ADR/0040-budowa-przez-podglad-i-potwierdzenie|ADR 0040]], przycisk „Epoka N” w kolumnie) wybór epoki: od epoki rodzaju
   (`FIRST_AGE`) do epoki Dworu (`Ages.of_level(manor_level)`). Domyślnie epoka zamku. Nazwa, krótka nazwa na
   kafelku, koszt i czas idą za wybraną epoką. Jeden schemat dla wszystkich budynków. Przy jednej dostępnej epoce
   przełącznika nie ma.
2. **Poziom startowy** to pierwszy poziom wybranej epoki: `BuildConfig.age_start_level` = 1 / 6 / 11 / 16, nie niżej
   niż `start_level` rodzaju i nie wyżej niż Dwór (`max_level`).
3. **Koszt** nowego budynku na poziomie L to suma kosztów poziomów od `start_level` do L (`BuildConfig.new_cost`),
   płacona jednym zleceniem, które zajmuje jedno miejsce w kolejce. **Czas** to czas samego poziomu L ×2
   (`new_time_ms`, `NEW_BUILDING_TIME_PERCENT`, #950, 09.12.2026), a na `start_level` czas tego poziomu; pierwotnie
   była to suma czasów, przez co Wieża od IV.1 budowała się 127,6 h (teraz 55 h). Serwer: `*_new_building_time.sql`.
   Palisada na 11 kosztuje 2530 Dr i 630 Ży. Odcinek wału albo palisady z 2–3 kratek to suma ×długość plus
   dopłata w złocie jak dotąd. Perk Budowniczy skraca cały czas. Anulowanie oddaje cały koszt.
4. **Wcześniejszej epoki nie blokujemy:** w epoce III dalej można postawić drewnianą Palisadę na poziomie 1.
5. **Bez nowych technologii:** epoka pojawia się w przełączniku tylko wtedy, gdy są zbadane technologie wszystkich
   poziomów po drodze (`BuildConfig.level_techs`), np. Kaplica od II.1 tylko po U3 Wiara.
6. **Zlecenie trzyma swój poziom:** przebudowa Dworu niczego w kolejce nie przelicza.
7. **Zapis bez zmiany formatu:** zlecenie ma `level`, `cost` i `duration_ms` jak dotąd. To, że jest nowym budynkiem,
   gra odtwarza z poziomu 0 w siatce (plac budowy), więc stare zapisy działają bez zmian.
8. **Serwer liczy to samo** (migracja `20261203150000_build_from_age_level.sql`): zlecenie budynku z poziomem 0
   w siatce liczy w `private.build_paid` i `private.queue_head_ms` wszystkie poziomy od startu rodzaju do poziomu
   zlecenia, także dla kratek odcinka. Dopłata w złocie za odcinek (`private.segment_orders`) liczy się przy
   postawieniu, czyli na placu budowy, a nie tylko przy zleceniu na poziom 1. Klient nie postawi budynku taniej niż
   suma, a ukończenie nie daje `economy_too_fast`.
9. Symulacja bitwy bez zmian: budynek na poziomie 11 już dziś jest kamienny i ma nazwę epoki III.

## Rozważane opcje

- **Jeden przełącznik epoki dla wszystkich budynków** (wybrana): jeden schemat, mało nowego UI.
- **Osobne kafelki dla wariantów epoki** (np. „Mur kurtynowy” obok „Palisady”): odrzucona, mnoży kafelki
  i rozjeżdża się z zasadą, że to ta sama budowla na wyższym poziomie.
- **Koszt samego poziomu startowego:** odrzucona przez właścicielkę na rzecz sumy. Koszt jednego poziomu
  dawałby budynek epoki III taniej niż ulepszanie istniejącego od 1 i zachęcał do burzenia.
- **Blokada wcześniejszej epoki** (w epoce III tylko kamienne): odrzucona, gracz może chcieć taniej drewnianej
  palisady na tyłach.

## Konsekwencje

- Uzupełnia [[ADR/0011-budynki-epoki-ii-od-poziomu-6|ADR 0011]]: rodzaj nowej epoki dalej startuje najniżej od
  swojego `start_level`, ale gracz może go postawić od wyższej epoki za sumę poziomów od tego startu.
- Zmienia zasadę z [[Progresja budowy]]: nowy budynek starszego rodzaju płaci całą drogę naraz, jednym zleceniem,
  i może startować od pierwszego poziomu każdej dostępnej epoki.
- Migracja musi trafić na projekt przed klientem z tą wersją albo razem z nim. Bez niej ukończenie nowego budynku
  od wyższej epoki serwer odrzuci jako `economy_too_fast`. Zlecenia starszego klienta liczą się jak dotąd.
- Bez nowych danych o graczu i bez flagi w panelu admina.

## Dotknięte notatki

- [[Progresja budowy]]: nowy budynek od wybranej epoki, koszt sumy jednym zleceniem.
- [[Otwarte pytania]]: wpis w „Ustalone”.
