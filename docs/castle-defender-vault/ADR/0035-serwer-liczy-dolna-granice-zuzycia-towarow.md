# ADR 0035: Serwer liczy dolną granicę zużycia towarów

- **Status:** przyjęty, punkt „Cięciwa” zmieniony przez [[ADR/0156-towar-z-dwoch-przepisow-nie-zjada-tolerancji|ADR 0156]]
- **Data:** 2026-11-30
- **Issue:** #493

## Kontekst

Zbrojownia (`goods.amounts`) jest częścią zapisu zamku na serwerze (#281). Serwer sprawdzał w niej kształt, limit
1000 na towar i górną granicę przyrostu każdego towaru osobno (`goods_too_fast`, `private.goods_plan`). Nie liczył
zużycia: towarów za rekrutację (Łucznik = łuk + 20 strzał), towarów za pułapki (smoła, strzały) ani wejść wytwórców
(żelazo w Kuźni i u Płatnerza, skóra, cięciwy, kość i pióra). Podrobiony klient mógł więc szkolić jednostki bez
towarów albo mieć broń bez żelaza, w tempie przepisu. Surowce mają bilans od #282 ([[Serwer]]), towary nie. Luka jest
od epoki I i rośnie z ciężkimi jednostkami epoki III (#466–#469). Uwaga 🟡 z review PR #486.

## Decyzja

Przy każdym zapisie zamku z tokenem gracza serwer liczy dla każdego z 28 towarów dolną granicę tego, co musiało go
przybyć od poprzedniego zapisu:

    potrzeba = przyrost zapasu + rekrutacja + pułapki + wejścia zużyte przez dalszych wytwórców

i sprawdza `potrzeba ≤ tempo × czas + kredyt` (`private.goods_balance` w wyzwalaczu `check_castle_army`).

- **Rekrutacja**: jednostki wyszkolone, na zwiadzie i w szkoleniu ponad poprzedni zapis (`private.army_paid`), razy
  `UnitTypes.goods_cost`.
- **Pułapki**: ponad poprzedni zapis każdego rodzaju, razy `TrapConfig.GOODS_COST`.
- **Wejścia wytwórców**: przepis z wejściami towarów ma jedno wyjście, a jego cykli było co najmniej
  `ceil(potrzeba wyjścia / ilość wyjścia)`. Serwer liczy od końca łańcucha (odwrotnie do `GoodsConfig.PRODUCERS`),
  więc potrzeba wyjścia zawiera już zużycie przez dalszych wytwórców.
- **Cięciwa** (jedyny towar z dwóch przepisów): cykle idą najpierw na ścięgna, do ich wolnego zapasu, a reszta na len.
  Wynik jest taki sam jak przy wspólnym bilansie pary ścięgna + len.
- **Tolerancja i kredyt** bez zmian: −5 minut produkcji danego towaru łącznie, `castles.goods_credit` z dotychczasowym
  limitem. Bez nowej kolumny i bez zapasu na ukryte wydatki.
- **Kody** (HTTP 422, SQLSTATE PT422): zapis dostaje kod pierwszego etapu, który przekracza limit w którymkolwiek
  towarze, w kolejności `goods_too_fast` (sam przyrost), `unit_no_goods` (do tego jednostki), `trap_no_goods`
  (do tego pułapki), `goods_no_inputs` (do tego wejścia wytwórców).
- **Zamki z niezgodnym stanem**: bez jednorazowej poprawki. Bilans liczy różnicę zapisów, więc dotychczasowe zapasy
  zostają.

## Rozważane opcje

- **Dolna granica zużycia z widocznych wyjść** (wybrana): rachunek nigdy nie przekracza faktycznego zużycia.
  Przepełniona zbrojownia ucina tylko wyjście, a wydatki niewidoczne w zapisie (jednostka wyszkolona i polegla między
  zapisami) tylko zmniejszają potrzebę. Uczciwa gra mieści się więc w tej samej tolerancji co dotąd, a jednostka bez
  towarów i broń bez żelaza nie przejdą.
- **Sama górna granica, jak surowce w #282**: niczego nie zmienia, bo zużycie tylko zmniejsza to, co gracz może mieć.
  Luka zostaje.
- **Pełne odtworzenie łańcucha (symulacja `Goods.advance` na serwerze)**: wymaga kolejności zdarzeń w czasie (kiedy
  zbudowano, kiedy rekrutowano), której zapis nie ma. Przy rozjeździe zegarów dałoby fałszywe odrzucenia.
- **Cięciwa na wspólny bilans albo bez przypisania wejścia**: wspólny bilans to osobny warunek w kodzie, a przydział
  zachłanny daje ten sam wynik. Brak przypisania zostawiłby lukę dla cięciw (i łuków).

## Konsekwencje

- Zmiana jest tylko na serwerze (migracja `*_goods_consumption.sql`), bez zmian w kliencie: telefon przy odrzuceniu
  przywraca zamek z serwera, jak przy innych kodach PT422. Starszy klient działa dalej.
- Nowa jednostka albo pułapka na towarach (Halabardnik #466, Puklerznik #468, kolejne) dopisuje swój koszt w nowej
  wersji `private.unit_goods_cost` albo `private.trap_goods_cost`. Test gry `tests/test_goods_consumption.gd` pilnuje
  liczb po znacznikach.
- Rachunek zakłada, że przepis z wejściami towarów ma jedno wyjście i że jego wejścia robią tylko wcześniejsze
  przepisy. Pilnuje tego test gry. Przepis, który to łamie, wymaga zmiany `private.goods_balance`.
- Gdyby gra kiedyś oddawała towary do zbrojowni (np. konie ocalałych jeźdźców, z notatki [[Klasy jednostek
  i produkcja]]), zwrot musi wejść do bilansu. Bez tego taki zapis dostanie `goods_too_fast`.
- Testy pgTAP, które stawiają jednostki bez towarów, wyłączają koszt towarów jednostek na czas transakcji. Zużycie
  ma własny test `supabase/tests/database/goods_consumption_test.sql`.
- Migracja jest na projekcie `castle_defender` od 30.11.2026 (za zgodą właścicielki). W jej komentarzach zostaje
  „ADR 0034”, bo numer zmienił się po wgraniu.

## Dotknięte notatki

- [[Klasy jednostek i produkcja]]: serwer liczy zużycie towarów przy rekrutacji, pułapkach i u wytwórców.
- [[Otwarte pytania]]: ustalenie z #493 w sekcji „Ustalone”.
- [[ADR/README|ADR]]: wiersz 0035.
