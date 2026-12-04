# ADR 0090: Poborca podatkowy, złoto ze skrzyni wypłaca serwer

- **Status:** przyjęty
- **Data:** 2026-12-04
- **Issue:** #372

## Kontekst

Złoto przychodzi dziś tylko z jednorazowych albo ograniczonych źródeł: start, boty, fale PvE, Targ, poczta i łup
([[Ekonomia i złoto]]). Właścicielka chce stałego, pasywnego źródła: budynku Poborca podatkowy. Złoto nie ma limitu
magazynu (`EconomyConfig.CAPACITY`). Serwer pilnuje pokrycia salda (`private.ruler_gold_left`) i odrzuca zapis zamku
z większą ilością złota (`gold_unbacked`), więc źródło liczone tylko w telefonie jest niemożliwe. Liczenie w telefonie
z zapasem na serwerze też się nie sprawdza: serwer widzi budynek dopiero w zapisie zamku, który może przyjść godziny
albo dni po ukończeniu budowy, a zegar telefonu bywa przestawiony.

## Decyzja

- **Technologia G28 Podatki:** Gospodarka, epoka I, bez wymagań, bez ★, koszt jak inne technologie epoki I
  (TYMCZASOWY). Odblokowuje budynek.
- **Budynek Poborca podatkowy:** 1 na zamek, 2×2, od epoki I, bez poziomów, koszt i czas budowy jak Koszary
  (TYMCZASOWE). Grafika powstaje w kodzie.
- **Stawka:** 1 zł za każdą pełną dobę (24 h) × numer epoki zamku: I: 1, II: 2, III: 3, IV: 4, docelowo VI: 6
  (TYMCZASOWE).
- **Skrzynia:** złoto nie wpada do salda samo. Zbiera się w skrzyni, najwyżej **7 dób** (TYMCZASOWE). Po 7 dobach
  przestaje przybywać, dopóki gracz go nie odbierze. Gracz odbiera je ikoną skrzyni obok portretu władcy w HUD-zie,
  widoczną, gdy czeka co najmniej 1 zł.
- **Serwer liczy i wypłaca:** zegar startuje, gdy gotowy Poborca pierwszy raz pojawia się w zapisie zamku. Stan
  skrzyni (zegar, epoka stawki, doby i złoto zamknięte po dawnej stawce, suma wypłat) trzyma osobna tabela
  `public.castle_tax`, a nie kolumny `castles`: zapis serwera w `castles` podbiłby `revision` i zepsuł następny zapis
  telefonu. Tabelę wypełnia wyzwalacz na zapisie zamku, a klient ma tylko odczyt własnego wiersza. Stan skrzyni
  podaje funkcja `tax_status`, a odbiór robi Edge Function `tax_claim` (funkcja `claim_tax`, tylko `service_role`):
  liczy pełne doby zegarem serwera, przesuwa zegar o wypłacone doby (reszta doby zostaje), dolicza wypłatę do
  `castle_tax.paid` i wpisuje złoto do `castle_loot_pending`, skąd telefon dopisuje je przy następnym zapisie.
  `ruler_gold_left` dolicza `castle_tax.paid`.
- **Zmiana epoki:** pełne doby sprzed zmiany zostają w skrzyni po starej stawce, a niepełna doba przepada. Od zmiany
  zegar liczy po nowej stawce. Limit 7 dób obejmuje wszystkie doby razem.
- **Wyburzenie:** zegar staje, a pełne doby zostają w skrzyni. Reset zamku zeruje skrzynię i zegar.
- **Bez internetu** skrzynia się nie pokazuje. Złoto w granicy limitu nie przepada.
- Bez flagi z panelu admina.

## Rozważane opcje

- **Serwer wypłaca, a gracz odbiera skrzynią** (wybrana): saldo liczy serwer (zasada 7 z [[Ekonomia i złoto]]). Klient
  nigdy nie ma więcej złota, niż pokrywa serwer, a skrzynia z limitem zachęca do regularnych powrotów do gry.
- **Telefon nalicza sam, serwer daje zapas:** ryzyko odrzuceń zapisu przy przestawionym zegarze i długim offline.
  Odrzucona.
- **Wypłata automatyczna, bez skrzyni:** pierwsza propozycja z grillowania. Właścicielka wybrała skrzynię.
- **Bez limitu nagromadzenia:** gracz po pół roku dostałby setki złota naraz. Odrzucona.
- **Stawka zależna od poziomu budynku:** odrzucona, bo stawkę podnosi epoka zamku.
- **Efekt dla G7 Prawo targowe zamiast nowej technologii:** budynek byłby dostępny dopiero od epoki III. Odrzucona.

## Konsekwencje

- Pierwsze stałe źródło złota. Nowa tabela `castle_tax` (zegar, epoka stawki, doby w skrzyni, suma wypłat) dotyczy
  zamku, a nie danych osobowych. Kasuje się kaskadą razem z zamkiem, więc też z resetem zamku i z kontem.
- Złoto z Poborcy wchodzi do pokrycia salda (`ruler_gold_left`), ale nie do puli złota na generałów
  (`checked_generals`), tak samo jak dziś złoto z Targu i z poczty.
- Serwer musi znać G28 i budynek: koszt, limit 1 na zamek i wymaganą technologię.
- Robota: #372.

## Dotknięte notatki

- [[Ekonomia i złoto]]: Poborca w tabeli źródeł złota i w „Jak jest dziś w kodzie”.
- [[Budynki/Gospodarka]]: wiersz Poborcy podatkowego.
- [[Drzewko technologiczne]]: G28 Podatki.
- [[Otwarte pytania]]: ustalenie w sekcji „Ustalone”.
- [[ADR/README|ADR]]: wiersz 0090.
