# ADR 0243: Zaopatrzenie armii z nadwyżek zbrojowni

- **Status:** przyjęty
- **Data:** 2026-12-26
- **Issue:** #1376 (spis towarów: #1221)

## Kontekst

Spis z #1221 pokazał, że broń, pancerze i amunicja schodzą głównie przy szkoleniu. Gdy armia jest pełna, wytwórcy
produkują dalej, a towary stoją w zbrojowni przy limicie 1000 sztuk. Właścicielka chce, żeby wojsko zużywało je samo,
ale bez kary dla graczy: chodzi o ruch towarów, których nikt inaczej nie użyje.

Jednostki płacą już żywność, a machiny także złoto ([[ADR/0146-utrzymanie-machin-odejmuje-serwer|ADR 0146]]). Serwer
bilansuje towary przy każdym zapisie zamku, więc odjęcie, o którym telefon nie wie, kończy się odmową
`goods_too_fast` i cofnięciem zamku.

## Decyzja

Wszystkie liczby są TYMCZASOWE.

- **Co schodzi:** towary z kosztu szkolenia jednostek, czyli broń, pancerze i amunicja. Bez koni.
- **Ile:** na dobę 50% kosztu szkolenia całej wyszkolonej armii, także garnizonu, zaokrąglone w dół. Kolejka szkolenia
  się nie liczy. Machiny z utrzymaniem w złocie i jednostki bez kosztu w towarach niczego nie zużywają.
- **Zapas:** 300 sztuk każdego towaru jest nietykalne. Schodzi tylko nadwyżka.
- **Brak nadwyżek** niczego nie blokuje i nie osłabia. Gracz nie dostaje tylko premii.
- **Premia:** szkolenie trwa o 10% krócej przez następne 24 godziny, gdy armia dostała co najmniej połowę potrzebnych
  towarów. Liczy się średnie pokrycie rodzajów towarów, a nie suma sztuk: strzał schodzi dużo więcej niż broni, więc
  przy sumie duża armia łuczników nigdy nie miałaby premii.
- **Kiedy:** od epoki II, przy zapisie zamku, raz na 24 godziny zegara serwera. Najwyżej jedna doba naraz, starsze
  przepadają. Bez naliczeń wstecz.
- **Kto liczy:** serwer odejmuje towary i odsyła je w `castles.supply_applied`, a resztę premii w
  `castles.supply_left_ms`. Telefon stosuje odpowiedź i sam niczego nie nalicza.
- **Zgoda gry:** serwer nalicza tylko wtedy, gdy zapis ma `goods.supply` = `true`. Starsza gra nie zna tego pola i nic
  nie traci.
- **Przełącznik** „Zaopatrzenie armii” stoi w Statystykach Dworu, w zakładce Zbrojownia. Domyślnie włączony; wyłączony
  zatrzymuje zużycie i premię.
- Bitwa się nie zmienia, więc `sim_version` zostaje. Bez flagi z panelu admina.

## Rozważane opcje

- **Broń, pancerze i amunicja z nadwyżek, z premią** (wybrana): zużywa to, co i tak leży, i nikogo nie karze.
- **Tylko amunicja:** odrzucona, bo pancerze i broń dalej by stały.
- **Utrzymanie z blokadą ataku przy braku towarów**, jak machiny: odrzucone jako zbyt karzące.
- **10% kosztu na dobę:** odrzucone. Jedna Kuźnia III.1 robi ponad 200 sztuk na dobę, więc zużycie byłoby niewidoczne.
- **Telefon liczy sam:** odrzucone. Dwa zegary dają odmowy na granicy doby, jak w ADR 0146.

## Konsekwencje

- Nowe kolumny zamku `supply_at`, `supplied_until`, `supply_applied` i `supply_left_ms` pisze tylko wyzwalacz. To dane
  zamku, nie osobowe, i kasują się razem z kontem.
- `private.check_castle_army` liczy czas szkolenia po 90%, gdy premia trwa, i jeszcze godzinę po niej, bo telefon ustala
  czas zlecenia w chwili jego złożenia.
- Migracja musi trafić na projekt przed wydaniem gry, bo nowa gra pyta w odpowiedzi o nowe kolumny.
- Zmiana kosztu jednostki w towarach zmienia też jej zużycie.

## Dotknięte notatki

- [[Klasy jednostek i produkcja]]: zużycie towarów przez armię.
- [[Jednostki]]: zdanie o utrzymaniu w towarach.
- [[Balans]]: liczby tymczasowe.
- [[Otwarte pytania]]: wpis w „Ustalone”.
