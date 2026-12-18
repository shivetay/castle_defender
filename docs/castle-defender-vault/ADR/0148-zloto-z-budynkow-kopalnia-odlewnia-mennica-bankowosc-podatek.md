# ADR 0148: Złoto z budynków: kopalnia, odlewnia, mennica, bankowość i podatek Poborcy

- **Status:** przyjęty
- **Data:** 2026-12-12
- **Issue:** #1035 (spec), #1036–#1041 (podzadania), #449 (Prawo targowe)

## Kontekst

Złoto ma jedno stałe źródło w zamku: Poborcę podatkowego (G28, [[ADR/0090-poborca-podatkowy-zloto-ze-skrzyni|ADR 0090]],
1 zł na dobę × numer epoki). Reszta złota idzie z PvP, fal PvE, poczty i sklepu. Właścicielka chce, żeby złoto rosło
też z budynków, jako łańcuch technologii ★ przez epoki I–V, i żeby gracz mógł podbić podatek kosztem morale załogi.
Złoto jest walutą sklepu i pokrycia (`gold_unbacked`), więc klient nie może go sobie dopisać.

## Decyzja

**Wspólne zasady (#1035)**
- Złoto z budynków liczy i wypłaca **serwer** swoim zegarem, jak Poborcę. Skrzynia jest jedna: ikona przy portrecie
  władcy, a jeden odbiór (`public.claim_tax`, Edge Function `tax_claim`) zbiera złoto Poborcy i budynków złota.
  Stan w tabeli `public.castle_tax` (kolumny `mine_*`), nie w `castles`, żeby odbiór nie podbijał `castles.revision`.
  Odebrane złoto idzie do `castle_loot_pending` i do sumy `castle_tax.paid`, którą `private.gold_budget` dolicza
  do pokrycia złota.
- Skrzynia mieści **7 dób**; Kantor (G33) podnosi ją do 10 dób dla Kopalni i Poborcy.
- **Budynki złota mają 3 poziomy na epokę** Dworu (I: 1–3, II: 4–6, III: 7–9, IV: 10–12, V: 13–15), jeden na zamek,
  i rosną dalej w kolejnych epokach. Klient: `BuildConfig.GOLD_LEVELS_PER_AGE`, `is_gold_building`, `level_age`,
  `level_local`, `short_level`, `level_status`; serwer: `private.castle_buildings_problem`
  (`3 * ((v_manor - 1) / 5 + 1)`).
- **Każdy poziom budynku złota i każda technologia złota kosztują też złoto.** Technologie: dopłata
  20 / 50 / 100 / 200 / 400 zł wg epoki technologii (`ResearchConfig.GOLD_TECH_SURCHARGE`, `GOLD_TECHS`), także
  w epoce I; serwer ma ją w tabeli `private.research_tech`. Budynki: złoto poziomów 1–3 epoki I
  (`BuildConfig.GOLD_LEVEL_GOLD`, Kopalnia 10 / 20 / 30), w każdej kolejnej epoce ×2,5 w dół (`GOLD_AGE_PERCENT`);
  serwer dolicza tę tabelę w `private.build_cost`, a bilans budowy (`private.build_flow`) wymusza spadek złota.
- Każda technologia złota wymaga poprzedniej technologii złota i innej technologii swojej epoki.
- **Gracz po przejściu epoki nic nie traci.** Nowy wymóg ★ sprawdza się tylko przy przejściu, którego zamek jeszcze
  nie zrobił: serwer w `private.locked_new_building` odrzuca nowy poziom Dworu tej epoki bez technologii
  (`building_locked`), a stara lista w `age_locked` zostaje bez zmian. Technologię można dobadać później.

**Łańcuch technologii (Gospodarka)**

| Kod | Nazwa | Epoka | ★ | Wymaga | Efekt |
|---|---|---|---|---|---|
| G30 | Kopalnia złota | I | I → II | G4 | budynek Kopalnia złota (#1036) |
| G31 | Złotnictwo | II | II → III | G30, G6 | budynek Odlewnia złota (od poz. 4): Kopalnia 3 zł na cykl (#1038) |
| G32 | Mennica | III | III → IV | G31, G23 | Odlewnia złota staje się Mennicą (poz. 7–9): 4 zł na cykl (#1039) |
| G33 | Bankowość | IV | IV → V | G32, G12 | budynek Kantor: skrzynia na 10 dób (#1040) |
| G15 | Bank i weksle | V | — | G33, G13, G7 (od #449) | Kantor staje się Bankiem: +20% złota Kopalni i Poborcy, łup złota z zamku −10% (#1041) |

**Kopalnia złota (#1036)**
- Cykl na poziomie 1: 24 h, na 2: 16 h, od 3: 8 h; 2 zł na cykl, od poziomu 4 +1 zł na każdy poziom ponad 3
  (`GoldMine`, serwer `private.mine_cycle_s`, `private.mine_gold`). Premie Odlewni, Mennicy i Banku dojdą do tego.
- Zegar rusza, gdy gotowa Kopalnia (także ruina) pojawi się w zapisie zamku. Zmiana poziomu albo wyburzenie zamyka
  okres: pełne cykle po starej stawce idą do skrzyni (w granicy 7 dób), niepełny przepada, zegar rusza od nowa.
  Odbiór przesuwa zegar o wszystkie pełne cykle (ponad limit przepadają).
- `public.tax_status` zostaje z dawnymi kolumnami Poborcy (starszy klient czyta je jak dotąd) i dostaje `mine_gold`,
  `mine_rate`, `mine_next_in_s`.

**Odlewnia złota (#1038)**
- Rodzaj `GOLD_FOUNDRY` = 54 (to nie Odlewnia dział, 51), 2×2, jedna na zamek, G31. Wchodzi na poziomie 4 (II.1)
  i na razie rośnie do 6 (`BuildConfig.LAST_LEVEL`); Mennica (#1039) to ten sam budynek na poziomach 7–9 z technologią
  poziomu G32 (jak Kapliczka → Kaplica), więc #1039 zdejmie granicę i doda `level_techs`.
- Gotowa Odlewnia (poziom 1+, także ruina) dokłada `GoldMine.FOUNDRY_GOLD` = 1 zł do cyklu Kopalni. Serwer trzyma premię
  okresu w `castle_tax.mine_bonus` (z zapisu zamku przez `private.mine_bonus`), a jej zmiana zamyka okres Kopalni jak
  zmiana poziomu. Mennica zmieni `private.mine_bonus` i `GoldMine.bonus_of` (2 zł ponad stawkę, czyli 4 zł na cykl)
  i poszerzy ograniczenie kolumny.
- G31 jest drugim warunkiem przejścia II → III, sprawdzanym jak G30 tylko dla przejścia, którego zamek jeszcze nie
  zrobił (`private.locked_new_building`, także przy pierwszym zapisie); `age_locked` zostaje przy samej G6.

**Mennica (#1039)**
- Mennica to Odlewnia złota (`GOLD_FOUNDRY` = 54) od poziomu `BuildingTypes.MINT_LEVEL` = 7 (III.1 budynku złota), jak
  Kapliczka → Kaplica: przebudowa na poziom 7 wymaga G32 (`BuildConfig.MINT_LEVEL_TECHS`, `level_techs`; serwer:
  `private.locked_new_building`, także zlecenie w kolejce). Granica poziomu 6 zniknęła (`BuildConfig.LAST_LEVEL`,
  `private.castle_buildings_problem`): Mennica rośnie dalej jak każdy budynek złota, 3 poziomy na epokę Dworu, a złoto
  za poziom to złoto Odlewni ×2,5 na epokę (125 / 250 / 375 zł w epoce III).
- Gotowa Mennica dokłada `GoldMine.MINT_GOLD` = 2 zł do cyklu Kopalni zamiast 1 zł Odlewni (4 zł na cykl na poziomach
  1–3). `private.mine_bonus` i `GoldMine.bonus_of` liczą premię z poziomu Odlewni (`GoldMine.foundry_bonus`),
  `castle_tax.mine_bonus` przyjmuje 0..2, a przebudowa na Mennicę zamyka okres Kopalni jak każda zmiana premii.
- G32 jest drugim warunkiem przejścia III → IV (`Ages.TRANSITION_TECHS` III → IV = A12, G32), sprawdzanym jak G30 i G31
  tylko dla przejścia, którego zamek jeszcze nie zrobił; `age_locked` zostaje przy samej A12. Kantor (#1040) dołączy
  G33 tak samo do przejścia IV → V.

**Kantor (#1040)**
- Rodzaj `EXCHANGE` = 55, 2×2, jeden na zamek, G33 Bankowość (★, epoka IV, wymaga G32 i G12, 200 zł dopłaty).
  Wchodzi na poziomie 10 (IV.1); od poziomu 13 (V.1) to Bank (#1041, niżej), więc granicy poziomu 12 już nie ma. Złoto za poziom 30/60/90 w skali epoki I ×2,5 na epokę
  (467 / 937 / 1405 zł w epoce IV), koszt surowców 100/80/40 bazowo (TYMCZASOWE).
- Gotowy Kantor (poziom 1+, także ruina) powiększa wspólną skrzynię Poborcy i Kopalni z `TaxCollector.CAP_DAYS` = 7 do
  `EXCHANGE_CAP_DAYS` = 10 dób (Kopalnia: 604800 → 864000 s). Serwer trzyma pojemność okresu w `castle_tax.chest_days`
  (7 albo 10, z zapisu zamku przez `private.chest_days`), `tax_status.cap_days` ją podaje, a `tax_status`, `claim_tax`
  i `set_tax_percent` liczą nią doby i cykle.
- Zmiana pojemności (postawienie albo rozbiórka Kantora) zamyka okres Poborcy i Kopalni po starej pojemności: pełne
  doby i cykle idą do skrzyni, niepełne przepadają, zegary ruszają od nowa. Po utracie Kantora złoto i czas zamknięte
  ponad 7 dób zostają do odbioru, tylko nic nowego nie dochodzi, dlatego ograniczenia kolumn to 10 dób
  (`banked_days` ≤ 10, `mine_banked_s` ≤ 864000). Gracz nie zyska na przełączaniu: Kantor nie dodaje złota, tylko
  miejsce, a każde przełączenie kosztuje niepełną dobę i cykl.
- G33 jest drugim warunkiem przejścia IV → V (`Ages.TRANSITION_TECHS` IV → V = O14, G33), sprawdzanym jak G30–G32
  tylko dla przejścia, którego zamek jeszcze nie zrobił (`private.locked_new_building`, także zlecenie w kolejce
  i pierwszy zapis); `age_locked` zostaje przy samej O14.
- Nowa funkcja `private.gold_building` zbiera rodzaje budynków złota (53, 54, 55) dla czasu nowego budynku i limitu poziomu na Dworze,
  więc kolejny budynek złota dopisuje się w jednym miejscu (koszt złota za poziom zostaje w `private.build_cost`).

**Bank (#1041)**
- Bank to Kantor od poziomu `BuildingTypes.BANK_LEVEL` = 13 (V.1), jak Odlewnia złota → Mennica: przebudowa na
  poziom 13 wymaga G15 Bank i weksle (Gospodarka, epoka V, bez ★, wymaga G33, G13 i od #449 G7, 400 zł dopłaty;
  `BuildConfig.BANK_LEVEL_TECHS`, serwer: `private.locked_new_building`, także zlecenie w kolejce i pierwszy zapis).
  Granica poziomu 12 zniknęła (`BuildConfig.LAST_LEVEL` bez Kantora); Bank rośnie jak każdy budynek złota, 3 poziomy na
  epokę Dworu, złoto za poziom 1167 / 2342 / 3512 zł (TYMCZASOWE).
- Gotowy Bank (także ruina) daje `TaxCollector.BANK_PERCENT` = 20% więcej złota Poborcy i Kopalni. Z podatkiem premia
  się dodaje: Poborca liczy doby × stawka epoki × (100 + podatek + 20) setnych (+10% podatku i Bank to +30%), Kopalnia
  cykle × złoto cyklu × (100 + 20) setnych; obie wypłacają całe złote w dół, a resztę setnych przenoszą dalej
  (`castle_tax.tax_cents` i nowa `castle_tax.mine_cents`). Premię okresu serwer trzyma w `castle_tax.bank_percent`
  (0 albo 20, z zapisu zamku przez `private.bank_percent`); przebudowa na Bank i jego utrata zamykają okres Poborcy
  i Kopalni po starej premii, jak zmiana pojemności Kantora. `tax_status.rate` i `mine_rate` zostają stawkami bez Banku.
- Łup złota z zamku z gotowym Bankiem to `BattleResult.BANK_GOLD_LOOT_PERCENT` = 90% zwykłego, liczone z kopii zamku
  obrońcy z chwili startu ataku, przed perkami i doktryną atakującego (dzielenie całkowite). `public.end_attack` sprawdza
  łup z telefonu bez Banku (starszy klient go nie zna) i przycina złoto do limitu z Bankiem, jak ochronę magazynu
  (ADR 0144); `private.attack_loot` (wynik workera) liczy Bank wprost. Szacunek łupu na karcie celu (`match_targets`)
  zostaje bez Banku, jak przy ochronie magazynu. Bank nie zmienia bitwy, więc sam nie wymaga nowego `sim_version`.

**Podatek Poborcy (#1037)**
- Suwak w panelu Poborcy: 0 / +5 / +10% złota Poborcy (nie Kopalni). Każdy punkt procentowy to −1 punkt morale załogi
  na start bitwy obrony. Stawkę trzyma serwer, zmiana zamyka okres (jak zmiana epoki), kolejna zmiana po 24 h, a obrona
  bierze stawkę z kopii zamku na serwerze (nowy `sim_version`).
- Wykonanie (#1037): stawka w `castle_tax.tax_percent`, zmiana przez Edge Function `tax_set` (`public.set_tax_percent`,
  tylko `service_role`). Złoto Poborcy liczy się w setnych złotego (doby × stawka epoki × (100 + podatek)), wypłata
  bierze całe złote w dół, a resztę setnych (`castle_tax.tax_cents`) przenosi do następnego rachunku, żeby codzienny
  odbiór nie zjadał podatku. Wyzwalacz `attacks_tax` wpisuje stawkę obrońcy (0 bez gotowego Poborcy) do kopii zamku
  przy starcie ataku (`castle_snapshot.tax_percent`); bitwa czyta ją jako `BuildGrid.tax_percent`
  (`BattleConfig.tax_morale`), także w falach PvE własnego zamku (stawka z `tax_status`). Starszy klient i pack
  weryfikacji klucza nie znają i liczą bez kary (zgodnie ze sobą, na korzyść obrońcy).

**Prawo targowe (#449, dopisek z 18.12.2026)**
- G7 Prawo targowe (Gospodarka, epoka III, wymaga G5, bez ★ i bez poziomów, koszt ze wzoru drzewka bez złota) daje
  `TaxCollector.MARKET_PERCENT` = 2% więcej złota Poborcy i Kopalni. Łupy i fale PvE się nie zmieniają. To nie budynek
  i nie dotyczy Targu.
- Premia dodaje się do podatku i Banku: Poborca z +10% podatku, Bankiem i G7 ma +32%, Kopalnia z Bankiem i G7 +22%.
  Serwer trzyma sumę Banku i G7 w `castle_tax.bank_percent` (0, 2, 20 albo 22), z `private.bank_percent`
  i `private.market_percent`. Łup z zamku zależy dalej tylko od Banku.
- Zbadanie G7 zamyka pełne doby i cykle po starej premii, a rozpoczęte liczą się dalej. Przy zerowaniu zegarów, jak
  przy budynkach, gracz straciłby więcej, niż 2% daje w około 10 dni.
- G15 wymaga też G7. Epoka V jest zamknięta dla graczy do 6.01.2027, więc żaden zamek gracza nie ma G15 bez G7; gra
  z G7 musi wyjść przed jej otwarciem. G9 Cechy rzemieślnicze dostaną osobny ticket.

Wszystkie liczby są TYMCZASOWE (balans po playteście) i stoją w jednym miejscu: konfiguracja klienta i tabela serwera.

## Konsekwencje

- Kolejne podzadania korzystają z tych samych mechanizmów: tabela `BuildConfig.GOLD_LEVEL_GOLD` (nowy budynek złota
  to nowy wpis), `ResearchConfig.GOLD_TECHS`, kolumny `castle_tax` i rachunek w `tax_status`/`claim_tax`,
  `TaxNet.Status.total()` w HUD.
- Przejście I → II wymaga teraz G30 dla zamków, które go jeszcze nie zrobiły (`Ages.TRANSITION_TECHS`).
- Złoto rośnie szybciej (ryzyko inflacji wobec sklepu), dlatego liczby są tymczasowe i w jednym miejscu.
- Klient nie dopisuje złota z budynków sam; zapis z większym złotem dalej kończy się `gold_unbacked`.
- Kopalnia jest w bitwie zwykłym budynkiem do zburzenia, więc wydanie z nią dostaje nowy `sim_version` (ADR 0008).

## Rozważone opcje

- **Złoto liczone w telefonie z czasu zapisu:** odrzucone, klient niezaufany, a serwer i tak musiałby to powtórzyć.
- **Osobna skrzynia i osobny odbiór dla Kopalni:** odrzucone, dwie ikony przy portrecie i dwa wywołania; jedna skrzynia
  jest prostsza dla gracza.
- **Nowa tabela na stan Kopalni:** odrzucone na rzecz kolumn w `castle_tax` (ten sam wyzwalacz, ta sama blokada
  i to samo pokrycie `paid`).
- **5 poziomów na epokę jak inne budynki:** odrzucone przez właścicielkę, budynki złota mają rosnąć wolniej (3 na epokę).
