# ADR 0073: Ręczny postój Ostrzału z dystansu w planie ataku

- **Status:** przyjęty
- **Data:** 2026-12-04
- **Issue:** #730

## Kontekst

Ostrzał z dystansu (#314) ma postój liczony przez bitwę: `Battle.fire_hold_cell` wybiera kratkę od strony
wejścia, na pełnym zasięgu od celu. Plan pokazuje go jako obszar 3×3, ale gracz nie może go przesunąć, np. z boku
muru albo poza zasięgiem wieży. Rozkaz ataku (`AttackPlan.Order`) nie ma pola na postój, a serwer
(`private.check_plan`) odrzuca rozkaz z nieznanym kluczem (`bad_plan`). Plan to same liczby całkowite, z których
worker weryfikacji odtwarza bitwę ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]), więc zmiana znaczenia
istniejącego pola zmieniłaby przebieg starych powtórek.

## Decyzja

- Rozkaz ataku ma nowe, opcjonalne pole `hold`: kratkę [x, y] (0..63), z której strzelcy strzelają. Ma je tylko
  Ostrzał z dystansu. Bez pola postój liczy bitwa jak w #314, więc stare plany i powtórki dają ten sam przebieg.
- Klient wysyła `hold` tylko wtedy, gdy jest ustawione (jak `escort`). Zmiana manewru na inny niż Ostrzał
  i przycisk Wyczyść zdejmują postój ręczny.
- Bitwa: oddział z `hold` idzie najpierw na tę kratkę (najbliższą wolną, gdy na niej stoi budynek albo woda:
  `Battle.manual_hold_cell`). Wroga w zasięgu bije po drodze, a cel ostrzeliwuje dopiero z postoju. Dalej jak
  w #314: bez niczego w zasięgu rusza linią marszu, a potem na cel. Rezerwa (ADR 0070), która bierze rozkaz od
  oddziału 1. fali, bierze też jego `hold`.
- Plan: gracz przeciąga obszar postoju 3×3, a puszczenie ustawia `hold`. Wolno tylko na lądzie, poza budynkiem,
  w granicach mapy. Cel poza zasięgiem z postoju daje komunikat „Cel poza zasięgiem”, ale planu nie blokuje.
  Pasek pokazuje „Ostrzał: postój ręczny”, a Wyczyść wraca do postoju z automatu.
- Mgła (#1323): „poza budynkiem” dotyczy tylko budynków odsłoniętych przez zwiad. Na ukrytym budynku postój staje bez
  odmowy i bez ostrzeżenia, a bitwa przesuwa go na najbliższą wolną kratkę, więc podgląd może się od niej różnić.
- Serwer: migracja `20261204160000_fire_hold.sql` przyjmuje w `check_plan` klucz `hold` tylko przy manewrze 1
  i tylko z kratką 0..63. Test pgTAP `fire_hold_test.sql`, a w grze `tests/test_fire_hold.gd`.
- Bez flagi w panelu admina.

## Rozważane opcje

- **Nowe opcjonalne pole `hold`** (wybrana): stare plany bez zmian, jawne sprawdzenie na serwerze.
- **Pierwszy punkt trasy jako postój**: odrzucone, bo zmienia znaczenie istniejącego pola i przebieg starych
  powtórek oraz ataków w weryfikacji.
- **Postój tylko w kliencie (bez serwera)**: odrzucone, bo worker odtwarza bitwę z planu z serwera. Bez pola
  w planie wynik weryfikacji różniłby się od bitwy atakującego.

## Konsekwencje

- Migrację wgrywa się na projekt w chmurze PRZED wydaniem klienta z ręcznym postojem, za zgodą właścicielki.
  Serwer bez niej odrzuci plan z `hold` (`bad_plan`). Starszy klient po migracji działa dalej.
- Wydanie z tą zmianą ma nowy pack `verify_<sim_version>.pck` jak każde wydanie (ADR 0008). Starszy pack nie zna
  `hold` i odrzuca taki plan (`AttackPlan.from_server`), więc oszust z `hold` i starą wersją dostaje błąd
  weryfikacji, a nie przewagę. Serwer nie sprawdza, czy na kratce da się stanąć: symulacja przesuwa postój na
  wolną kratkę, a postój nie zmienia zasięgu ani obrażeń.
- Nowych danych o graczu nie ma.
- Zasięg na planie (PR z #730) liczy `Battle.reach_cells`, więc plan pokazuje zasięg z ręcznego postoju tak samo
  jak z automatycznego.

## Dotknięte notatki

- [[Manewry i zadania]]: Ostrzał z dystansu z ręcznym postojem.
