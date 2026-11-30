# ADR 0040: Pomost strzelecki: kratka wału z dwoma stanowiskami, bez przebudowy w Wieżę

- **Status:** przyjęty
- **Data:** 2026-11-30
- **Issue:** #389 (z #102)

## Kontekst

Notatka [[Budynki/Obrona]] miała Pomost strzelecki w epoce I („stanowisko 2 łuczników na wale”), a Wieżę drewnianą
w epoce II z poprzednią nazwą „pomost strzelecki”. W kodzie Wieża drewniana stoi od epoki I (MVP), a strzelcy
już stają na wale z premią +1 zasięgu, po jednym na kratkę (`Battle._wall_line`, [[ADR/0017-obrona-murow-strzelcy-i-piechota|ADR 0017]]).
Ustalenia #102 (pkt 4) zostawiły Pomost jako osobny budynek bez ścieżki Pomost → Wieża. Kratka siatki mieści jeden
budynek, więc „Pomost na wale” musi zastąpić kratkę wału, tak jak brama i wieża zastępują odcinki muru.
Grillowanie #389 z 30.11.2026, właścicielka: „wszystko tak”.

## Decyzja

- Pomost strzelecki (`BuildingTypes.Kind.PLATFORM` = 40, dopisany na końcu enuma) to kratka 1×1 epoki I, bez
  technologii, w Umocnieniach za Wieżą. Stawia się go tylko na gotowym (poziom ≥ 1) odcinku Wału ziemnego, nie na
  palisadzie, trawie ani placu budowy wału. Kratka wału staje się Pomostem, koszt wału nie wraca.
- Pomost jest odcinkiem linii muru (`BuildingTypes.is_wall_line`): blokuje drogę, łączy się z wałem, palisadą, bramą
  i wieżą (kotwica linii, `BuildGrid.is_fort_anchor`), liczy się do szczelności pierścienia, a jego zawalenie to wyłom.
  Do procentu zniszczeń w wyniku ataku nie wchodzi, jak wał i palisada. Nie buduje się go linią ani odcinkami (#371),
  więc nie jest `is_wall`.
- Rozbiórka albo zniszczenie zostawia lukę; wał nie wraca. Strzelcy zostają na gruzie jak na wale.
- Na kratce Pomostu stoi 2 strzelców (`BattleConfig.PLATFORM_SLOTS`), na wale i palisadzie 1. Mają +1 zasięgu jak
  z wału i 60% obrażeń od strzał. Pomost działa w Obronie odcinka i Obronie murów: leży w linii muru i można go
  wskazać jako miejsce. Piechota z Obroną murów na nim nie staje (stanowisko strzeleckie, jak wieża w ADR 0017) i idzie
  linią dalej. Pomost sam nie strzela. Na ekranie bitwy dwaj strzelcy rysują się obok siebie, a w symulacji obaj stoją
  w środku kratki.
- Poziom daje tylko wytrzymałość: 150% bazowej jak wał (`KIND_HP_PERCENT`). 2 stanowiska są na każdym poziomie.
  Pomost ulepsza się przez epoki II i III (6–15) jak wał.
- Rysunek z kodu: wał z maską sąsiadów i drewniany pomost na koronie, 5 poziomów epoki I i 4 stany; od poziomu 6
  rysunek poziomu 5. Zostaje drewniany (bez kamiennej wersji od 11), ale ma reguły wału: nie płonie, topór nie ma premii.
- Koszt i czas (tymczasowe): 30 Dr, 0 Ka, 10 Ży i 20 s na poziomie 1, dalej krzywa kosztu i czas umocnień (`FORT_KINDS`).
- Bez limitu liczby Pomostów.
- Siła celu PvP liczy Pomost jak wał (`Strength.FORTS`, serwer `private.defense_strength`). Boty PvE nie dostają Pomostów.
- Wieża drewniana zostaje w epoce I bez przebudowy Pomost → Wieża.

## Rozważane opcje

- **Zamiana kratki wału** (wybrana): jedno miejsce w siatce, linia muru zostaje ciągła, ta sama ścieżka co wieża
  i brama (`replaces_walls`).
- **Pomost przy wale, od środka**: odrzucona, bo zajmowałby osobną kratkę obok linii i nie byłby „na wale”.
- **Pomost jako `is_wall`**: odrzucona, bo `is_wall` steruje budową linią, odcinkami #371, domykaniem luk i kamiennym
  wyglądem; osobny `is_wall_line` obejmuje tylko bitwę, obronę i rysunek linii.
- **Pomost przebudowywany w Wieżę drewnianą**: odrzucona w #102; Wieża już stoi od epoki I.
- **Limit poziomu 5**: odrzucona, bo Pomost straciłby sens w epoce II.
- **Limit liczby Pomostów**: odrzucona; strzelców ogranicza armia i koszt, a Pomost sam nie strzela.

## Konsekwencje

- Gra: strzelcy mieszczą się gęściej na wale. Pomost w budowie (plac) zostawia lukę w linii, jak wieża stawiana na murze.
- Kod: `BuildingTypes` (`PLATFORM`, `is_wall_line`, `connects`, `has_mask`), `BuildGrid` (`_replaceable`,
  `on_rampart`, `replaces_walls`, `is_fort_anchor`), `BuildConfig`, `BattleConfig` (`PLATFORM_SLOTS`, wytrzymałość),
  `Battle` (`_station_slots`, `_wall_line`, `_wall_station`, `_breach_kind`), `DefensePlan` (`station_post`,
  `is_section`), `BattleResult`, `BattleView.platform_offset`, `Strength.FORTS`, `BuildingArt._draw_platform`.
- Serwer: migracja `20261201160000_archer_platform.sql` (koszt, czas, siła umocnień) i pgTAP `archer_platform_test.sql`.
  Położenia budynków serwer nie sprawdza (jak dotąd), więc spreparowany zapis z Pomostem bez wału daje najwyżej tyle,
  co uczciwy Pomost na wale. Wgranie na projekt po merge i za wyraźną zgodą właścicielki. Wydanie dostaje nowy
  `sim_version`, bo w bitwie stoi nowy rodzaj budynku.

## Dotknięte notatki

- [[Budynki/Obrona]]: wiersze Pomost strzelecki i Wieża drewniana.
- [[Balans]], [[Stan prac]]: Pomost z listy budynków #102.
