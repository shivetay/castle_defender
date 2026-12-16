# ADR 0147: Skupienie produkcji przelewa moc budynku między jego wyrobami

- **Status:** przyjęty
- **Data:** 2026-12-12
- **Issue:** #981

## Kontekst

Wytwórca z kilkoma przepisami (np. Płatnerz: kolczugi, zbroje płytowe, napierśniki, kirysy) robi wszystkie naraz,
każdy w pełnym tempie (`Goods.advance`, `GoodsConfig.RECIPES`). Gracz nie ma wpływu na to, co budynek robi. Przy braku
wejścia (np. żelaza) wejście bierze przepis, który stoi wcześniej w `RECIPES`. Takich wytwórców jest dziewięć:
Drzewcarz, Cięciwiarz, Łukmistrz, Strzałmistrz, Skórnik, Rymarz, Kuźnia, Płatnerz i Puszkarz.

Serwer przy zapisie zamku sprawdzał każdy towar osobno: przyrost i zużycie najwyżej w pełnym tempie jego przepisów
(`private.goods_plan`, `goods_too_fast`, [[ADR/0035-serwer-liczy-dolna-granice-zuzycia-towarow|ADR 0035]]).

Właścicielka chce móc wskazać, na czym produkcja ma się skupić, i to w ekranie statystyk, nie w panelu budynku.

## Decyzja

- **Przelewanie mocy.** Budynek ma moc tylu pełnych temp, ile ma czynnych przepisów na swoim poziomie. Każdy przepis
  ma wagę 0–4 (`GoodsConfig.FOCUS_MAX`), domyślnie 2. Przepis dostaje udział waga / suma wag czynnych przepisów
  budynku, czyli `tempo przepisu × liczba czynnych przepisów × waga / suma wag` (liczby całkowite, w dół).
  Równe wagi dają dokładnie dawne tempo. Cała waga na jednym przepisie daje mu tyle razy więcej, ile przepisów budynek
  ma czynnych, a pozostałe stoją. Wagi zero wszędzie zatrzymują budynek.
- **Wszyscy wytwórcy z co najmniej dwoma przepisami**, jedna reguła. Wytwórca z jednym przepisem (np. Chata łowczego)
  nie ma skupienia. Wejścia za cykl się nie zmieniają, więc skupienie na droższym wyrobie zjada więcej wejść.
- **Wagi są wspólne dla wszystkich budynków jednego wytwórcy** i zapisane w zamku (`goods.focus`, indeks = przepis).
  Zapis sprzed #981 nie ma wag, więc wczytuje się z równymi.
- **Brak wejść i pełna zbrojownia bez nowych reguł:** przepis bez wejścia albo z pełnym towarem stoi jak dotąd,
  jego udział mocy przepada w tej chwili.
- **Interfejs:** Statystyki Dworu dostają czwartą zakładkę Produkcja z podzakładkami Ogólne (każdy wytwórca w linii
  z podziałem i przyciskiem „Równo”), Broń (Drzewcarz, Kuźnia), Pancerze (Skórnik, Płatnerz, Rymarz) i Strzelectwo
  (Cięciwiarz, Łukmistrz, Strzałmistrz, Puszkarz). Waga zmienia się przyciskami −/+ (cel 12×12). Panel budynku bez zmian.
  Przepisy z za niskiego poziomu i wytwórcy z jednym czynnym przepisem są ukryci.
- **Zmiana wagi** najpierw nalicza produkcję do teraz według starych wag, potem ustawia nową i zapisuje zamek.
- **Serwer nie ufa wagom i ich nie czyta.** Górna granica każdego towaru i zużycia surowców rośnie do pełnego
  skupienia (razy liczba czynnych przepisów budynku). Nowy limit mocy na rodzaj wytwórcy: suma czasu pracy potrzebnego
  na towary z bilansu (koszt cyklu: 3600000 ms / najwyższe tempo pełnego skupienia tego przepisu w zamku) najwyżej czas
  od poprzedniego zapisu razy liczba budynków tego rodzaju. Tolerancja 5 minut pracy na budynek, kredyt
  `castles.focus_credit` najwyżej jeden cykl każdego przepisu i ujemny najwyżej do tolerancji. Odmowa: `focus_too_fast`.
  Zamki sprzed migracji dostają na start pełny kredyt (telefon niesie ułamki cykli). Górna granica zużycia surowców
  to w każdym budynku najdroższy przepis przy pełnym skupieniu (maksimum, nie suma), żeby nie poluzować ponad
  potrzebę limitu chowania surowców. Wagi z zapisu muszą być tablicą najwyżej 64 liczb 0–4, inaczej `bad_goods`.
- Bez flagi z panelu admina.

## Rozważane opcje

- **Przelewanie mocy z limitem budynku na serwerze** (wybrana): daje to, o co prosi właścicielka (więcej wybranego
  wyrobu), a serwer dalej odrzuca produkcję ponad moc budynku.
- **Dławienie (0–100% tempa przepisu, bez przelewania):** bez zmian na serwerze, ale skupienie oszczędzałoby tylko
  wejścia, a wybrany wyrób nie szedłby szybciej. Odrzucone przez właścicielkę.
- **Suwak 0–100 między dwoma wyrobami:** większość wytwórców ma więcej niż dwa przepisy (Kuźnia do sześciu).
- **Serwer czyta wagi z zapisu:** gracz zmienia wagi między zapisami, więc serwer nie wie, jak długo trwał każdy
  podział. Granica z wag starego i nowego zapisu pozwalałaby podrobionemu klientowi naprzemiennie podwajać moc.
- **Suwak przeciągany w liście:** gryzłby się z przewijaniem listy przeciąganiem.

## Konsekwencje

- Gra: wytwórca może dać do 6× wybranego wyrobu (Kuźnia od V.1), kosztem pozostałych. Balans tempa wyrobów zależy
  teraz od wyboru gracza; łańcuch żelaza ogranicza to jak dotąd.
- Kod: `GoodsConfig.focused_cycles_per_hour`, `Goods.focus` (zapis), `StatsPanel` (zakładka Produkcja), tempo z wagami
  w statystykach i w panelu rekrutacji. Wiki: zdanie o skupieniu w hasłach wytwórców z kilkoma wyrobami.
- Serwer: migracja `20270125100000_production_focus.sql` (nowa kolumna, `private.focus_lines`, `private.focus_need`,
  nowe `goods_plan` i `consumption_max`, wyzwalacz `castles_check_army_focus`; od `20270225100000_cheaper_castle_save.sql` to samo sprawdza
  `check_castle_army`, ADR 0036). Wgrać PRZED wydaniem klienta z #981.
- Bezpieczeństwo: pojedynczy towar może urosnąć szybciej niż dotąd, ale suma pracy budynku nie. Znane poluzowanie:
  budynki jednego rodzaju na różnych poziomach liczą się jak najlepszy z nich (koszt cyklu z najwyższego tempa).
  Przy budynkach na jednym poziomie limit jest dokładny.
- Dane gracza: tylko wagi w `data` i kredyt w kolumnie zamku; bez danych osobowych, kasowane z zamkiem.

## Dotknięte notatki

- [[Klasy jednostek i produkcja]]: zasada skupienia produkcji w „Zasadach”.
