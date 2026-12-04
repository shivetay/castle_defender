# ADR 0088: Minimalny zasięg artylerii

- **Status:** przyjęty
- **Data:** 2026-12-04
- **Issue:** #751

## Kontekst

Artyleria miała tylko górną granicę zasięgu (`UnitTypes.attack_range`, a działo w baszcie
`BattleConfig.TOWER_GUN_RANGE`). Wybór celu w bitwie (`Battle.artillery_target`, `_hold`, `gun_target`, Wybicie
wyłomu) nie miał żadnego minimum, więc machiny strzelały „pod siebie”. Działa epoki IV opisuje
[[ADR/0078-dziala-epoki-iv|ADR 0078]], działa w basztach [[ADR/0081-dziala-obroncy-w-basztach|ADR 0081]], a artylerię
epok I–III [[ADR/0046-inzynieria-i-artyleria-epok-i-iii|ADR 0046]]. Zasięg z postoju Ostrzału rysuje plan ataku
(#730, [[ADR/0073-reczny-postoj-ostrzalu|ADR 0073]]). Ustalenia z grillowania są w komentarzu w #751.

## Decyzja

- Minimalny zasięg ma **cała artyleria** (`BattleConfig.ARTILLERY`) i działo w Baszcie artyleryjskiej. Każda nowa
  artyleria (epoki V–VI, #116) też musi go mieć: test wymaga `0 < min_range < attack_range` dla każdej jednostki
  z `BattleConfig.ARTILLERY`.
- **Liczby (TYMCZASOWE), min–max w kratkach:** Balista 2–8, Perriera 3–8, Mangonela 3–9, Trebusz 4–12, Taraśnica 2–9,
  Kolubryna 4–13, Bombarda 3–10, działo w baszcie 2–10 (od środka baszty). Dane: `UnitTypes.min_range(unit)`
  i `BattleConfig.TOWER_GUN_MIN_RANGE`.
- **Pomiar** jak zasięg maksymalny: od jednostki (albo środka baszty) do najbliższego punktu celu, czyli prostokąta
  budynku albo punktu jednostki. Cel jest w zasięgu, gdy `min ≤ dystans ≤ max`.
- **Cel za blisko:** machina wybiera inny cel w pierścieniu, a bez niego nie strzela i idzie dalej tak, jakby wroga nie
  było. Nie cofa się. Ten sam pierścień stosuje wybór budynku (`artillery_target`), strzał w jednostkę, strzał w budynek
  na drodze i Wybicie wyłomu (Kolubryna, Bombarda).
- **Postój Ostrzału z automatu** (`Battle.fire_hold_cell`) szuka kratki od pełnego zasięgu w dół tylko do minimum.
  Ręczny postój, z którego cel leży w martwej strefie, daje na planie „Cel poza zasięgiem”, ale planu nie blokuje.
- **Plan ataku** rysuje zasięg postoju artylerii jako pierścień: kratki od minimum do maksimum, bez środka.
- **Serwer:** bez migracji (zasięgów nie ma w tabelach serwera). Bitwę liczy ten sam kod w weryfikatorze, więc wydanie
  potrzebuje nowego `sim_version` (podbija je wersja projektu). Bez flagi w panelu admina.

## Rozważane opcje

- **Cała obecna i przyszła artyleria** (wybrane, decyzja właścicielki): jeden model dla wszystkich machin i strażnik
  w teście dla nowych.
- **Tylko działa z ticketu** (Taraśnica, Kolubryna, Bombarda, działo w baszcie): odrzucone, bo machiny I–III też
  strzelałyby „pod siebie”.
- **Odwrót działa, gdy wróg wejdzie w martwą strefę**: odrzucone. To nowa mechanika ruchu. Martwa strefa ma wymuszać
  osłonę dział, a nie ucieczkę.
- **Działo stoi, gdy wróg jest za blisko**: odrzucone, bo stałoby bezradne przy piechocie zamiast iść do celu.
- **Zasięg działa w baszcie na planie obrony**: poza zakresem. Plan obrony nie pokazuje dziś zasięgu działa, więc to
  nowy element (osobny ticket).

## Konsekwencje

- Piechota, która dojdzie do machiny, jest bezpieczna przed jej strzałem. Obrońca bije artylerię wypadem, a atakujący
  musi ją osłaniać. Działo w baszcie nie trafia wrogów tuż pod basztą, ale tych biją strzały baszty (ogień
  flankujący, #444).
- Bombarda albo Trebusz przy samym murze nie biją żadnego jego odcinka. Postój z automatu stawia je w pierścieniu.
- Liczby są TYMCZASOWE. Zmiana po pierwszych powtórkach wymaga nowego `sim_version`.
- Nowych danych o graczu nie ma.
- Testy: `tests/test_artillery_min_range.gd`.

## Dotknięte notatki

- [[Jednostki]]: zasięg artylerii jako min–max i reguła dla nowych machin.
- [[Budynki/Obrona]]: zasięg działa w baszcie 2–10.
- [[Balans]]: liczby minimalnego zasięgu.
- [[ADR/README|ADR]]: wiersz 0088.
