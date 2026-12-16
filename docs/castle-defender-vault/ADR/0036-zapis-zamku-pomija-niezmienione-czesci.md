# ADR 0036: Zapis zamku pomija sprawdzenia niezmienionych części

- **Status:** przyjęty
- **Data:** 2026-11-30
- **Issue:** #483

## Kontekst

Zapis zamku z telefonu (`UPDATE public.castles` przez PostgREST) był najdroższym zapytaniem w bazie: na stagingu średnio
162 ms (871 wywołań). Telefon wysyła zamek najwyżej co 15 s (`SupabaseClient.PUSH_INTERVAL_S`), więc przy 10 000 DAU
to ~40 zapisów na sekundę w szczycie i kilka rdzeni samych wyzwalaczy. Lokalny pomiar (`tools/bench_castle_push.sh`,
zamek 3,8 KB, ~100 budynków) dał ~196 ms na zwykły zapis. Czas zjadały wyzwalacze `check_castle_resources` (103 ms),
`check_castle_army` (62 ms) i `check_castle_buildings` (27 ms). Siatka (`private.castle_levels`) parsowała się
~66 razy na zapis, a stan zamku (zabudowa, badania, wojsko, towary) sprawdzał się trzy razy na tym samym `new.data`.
Zwykły zapis zmienia tylko `economy` i `goods`, a siatka, kolejka, badania i wojsko zmieniają się przy zdarzeniach.
Opis sprawdzeń: [[Serwer]], [[Backend PvP]].

## Decyzja

- Przy **UPDATE od gracza** (rola `authenticated`/`anon`) sprawdzenie pomija się, gdy wszystkie części `data`, które
  czyta, są równe w OLD i NEW:
  - stan zabudowy, nowe zablokowane budynki i czas budowy: `grid`, `queue`, `research`;
  - stan badań i czas badań: `grid`, `research`;
  - stan wojska, limit armii i jednostki epoki I: także `recruitment`, `scout`;
  - stan towarów: `goods`;
  - wydatek i zwrot budowy (`build_flow`): `grid`, `queue`;
  - pozostałe wydatki (`other_spend`): `research`, `recruitment`, `defense`, `scout`, `generals`.
- Wydatki i czasy z porównania OLD/NEW przy równych częściach są z definicji zerowe, więc ich pominięcie nie zmienia
  wyniku. Kredyty czasu (`build_credit_ms`, `research_credit_ms`, `train_credit_ms`, `goods_credit`, `economy_credit`)
  liczą się jak dotąd.
- Zawsze liczą się: bilans surowców (produkcja w czasie, pojemność, złoto z pokryciem), towary (przyrost i zużycie),
  czas szkolenia, rate limit, łup i nagrody (`castle_loot_pending`), straty armii, wersja klienta i rynek.
- INSERT, zapis serwera (`service_role`, migracje) i każda zmiana danej części idą pełnym sprawdzeniem.
- Część przyjęta wcześniej zostaje, dopóki gracz jej nie zmieni, także wtedy, gdy przyjęto ją według starszej reguły.
  Reguła, która ma objąć istniejące zamki wstecz, potrzebuje osobnej migracji (np. jednorazowego sprawdzenia zamków).
- `check_castle_resources` sprawdza tylko zapasy (`private.castle_economy_problem`). Stan zamku sprawdzają wcześniej
  `castles_check_army` i `castles_check_buildings` (wyzwalacze BEFORE idą w kolejności nazw), a łup zmienia tylko
  `economy`. `private.castle_resources_problem` (`begin_attack`) zostaje bez zmian.

Wynik na tym samym benchmarku: zwykły zapis 24,5 ms (było 196), zapis z budową 102 ms (było 229), zapis ze zmianą
wojska 63 ms (było 165). Kredyty po serii zapisów są identyczne jak przed zmianą.

## Rozważane opcje

- **Pomijanie niezmienionych części + jednorazowe parsowanie w `train_plan` i `goods_plan`** (wybrana): największy
  zysk przy najmniejszej zmianie. Każde sprawdzenie zostaje, zmienia się tylko jego koszt.
- **Szybsze funkcje pomocnicze** (`json_int` jako SQL do inline, `castle_levels` w plpgsql): odrzucone po pomiarze,
  bo dały 264 i 187 ms zamiast 196. Problemem była liczba przeliczeń, nie koszt pojedynczego.
- **Refaktor parsowania w całym łańcuchu sprawdzeń** (`castle_buildings_problem` woła `castle_levels` 8 razy):
  odłożony. Zapis z budową i tak jest szybszy niż wcześniej, a ryzyko zmiany semantyki byłoby duże.
- **Rzadsza wysyłka z telefonu**: już jest (15 s i wysyłka od razu przy pauzie, starcie ataku, zwiadzie, końcu fali
  i poczcie). Bez zmian. Od 16.12.2026 co 45 s: [[ADR/0173-zapis-zamku-co-45-s-bez-osobnej-obrony|ADR 0173]].
- **Większa instancja Supabase**: droższa i nie usuwa przyczyny.

## Uzupełnienie (2026-12-15)

Odrzucona wyżej opcja „szybsze funkcje pomocnicze” wróciła, bo zmieniły się dane: pomiar z #483 był na zamku ze ~100
budynkami, a największy zamek ma dziś ~520. Migracja `20270218110000_faster_castle_checks.sql` czyta siatkę bez `json_int`
na każdy budynek i liczy epokę oraz opłacone poziomy raz na sprawdzenie. Pomijanie niezmienionych części zostaje bez zmian.
Refaktor `castle_buildings_problem` dalej jest odłożony. Opis i strażnik: `docs/LEKCJE.md`, L13.

## Uzupełnienie (2026-12-16)

Pomiar na projekcie testowym (zamek z 5 budynkami, same funkcje sprawdzeń): 39 ms na rozgrzanym połączeniu, 89 ms na nowym.
Dwa kroki liczyły się podwójnie z tymi samymi danymi, więc migracja `20270225100000_cheaper_castle_save.sql` je usuwa:
bilans towarów (`goods_balance`, ~7 ms) dla wojska i dla skupienia liczy się raz w `check_castle_army`, a pierwsze
sprawdzenie zapasów (`castle_stock_problem`) nie liczy budżetu złota (~6 ms), którego wynik i tak był pomijany. Reguły
i kody odmowy się nie zmieniają. Strażnik: `faster_castle_checks_test.sql` liczy wywołania.

## Konsekwencje

- Mniej CPU bazy na zapis zamku, co daje mniejszy compute Supabase na produkcji przy tym samym ruchu.
- Gracz nie zyskuje nowych możliwości: oszustwo w dowolnej części uruchamia jej pełne sprawdzenie
  (`supabase/tests/database/castle_push_skip_test.sql`).
- Zaostrzenie reguły stanu nie obejmuje już samo starych zamków przy ich następnym zapisie. Trzeba to zaplanować
  w migracji takiej reguły.
- Nowe sprawdzenie w wyzwalaczu zapisu zamku musi podać części `data`, od których zależy, jeśli ma się pomijać.
- `check_castle_resources` polega na kolejności wyzwalaczy BEFORE. Pilnuje jej test w `castle_push_skip_test.sql`: oba
  wyzwalacze stanu muszą być włączone i mieć nazwy przed `castles_resources`.
- Po wgraniu (za zgodą właścicielki) trzeba zmierzyć `UPDATE castles` na stagingu (`pg_stat_statements`).

## Dotknięte notatki

- [[Serwer]]: zapis zamku pomija sprawdzenia niezmienionych części, benchmark `tools/bench_castle_push.sh`.
- [[Otwarte pytania]]: wpis w „Ustalone”.
