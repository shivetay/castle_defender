# ADR 0156: Towar z dwóch przepisów nie zjada tolerancji wejść pierwszego przepisu

- **Status:** przyjęty
- **Data:** 2026-12-14
- **Issue:** brak (zgłoszenie z logów: `goods_too_fast` przy uczciwej grze)

## Kontekst

[[ADR/0035-serwer-liczy-dolna-granice-zuzycia-towarow|ADR 0035]] przypisywał cykle cięciw najpierw ścięgnom, do ich
wolnego zapasu **razem z 5-minutową tolerancją**, a resztę lnu. Ubytek zapisywał kredyt (`castles.goods_credit`).
Gracz, który robił część cięciw z lnu, miał więc kredyt ścięgien pod zerem, choć tyle nie zużył. Jedno ścięgno
z Chaty łowczego chwilę po poprzednim zapisie przekraczało wtedy limit i cały zapis odpadał jako `goods_too_fast`,
aż minęło dość czasu. Tak samo działały strzały od Strzałmistrza 11 (grot kościany albo żelazny).

## Decyzja

`private.goods_balance` po policzeniu potrzeb wszystkich towarów przenosi cykle z pierwszego przepisu na drugi, po
jednym, dopóki pierwszy sięga w tolerancję. Warunki: zamek ma budynek dla drugiego przepisu na wymaganym poziomie,
a jego wejścia (także węgiel pod dodatkowe żelazo) mają zapas albo sięgnęłyby w tolerancję płycej (liczone czasem
produkcji) niż wejścia pierwszego. Łączna liczba cykli się nie zmienia.

## Rozważane opcje

- **Przeniesienie po wszystkich towarach** (wybrana): łączna liczba cykli i limit (produkcja plus tolerancja) są bez
  zmian, ten sam zapis przy tym samym kredycie jest przyjmowany albo odrzucany jak dotąd, a inne towary nie tracą
  wejść. Kolejny zapis startuje z inaczej rozłożonego kredytu.
- **Przenoszenie tylko do pełnego zapasu drugiego wejścia**: gdy brakowało go o ułamek, cykl zostawał na pierwszym
  i błąd wracał.
- **Bez tolerancji dla pierwszego przepisu już w głównej pętli**: przy strzałach żelazo brałyby najpierw groty,
  zanim serwer policzy miecze i resztę, więc dzisiaj przyjmowany zapis mógłby odpaść.
- **Większa tolerancja albo większy limit kredytu**: poluzowuje kontrolę dla wszystkich towarów.

## Konsekwencje

- Zmiana tylko na serwerze (migracja `20270208100000_goods_recipe_share.sql`), bez nowego APK.
- Zamki z kredytem pod zerem odrabiają go same: kolejne zapisy przypisują cykle drugiemu przepisowi.
- Gdy drugiego wejścia brakuje (zamek bez lnu albo bez żelaza), rachunek jest taki jak w ADR 0035.
- Test pgTAP: `supabase/tests/database/goods_recipe_share_test.sql`.

## Dotknięte notatki

- [[Otwarte pytania]]: ustalenie z #493 wskazuje ADR 0156.
- [[ADR/README|ADR]]: wiersz 0156.
