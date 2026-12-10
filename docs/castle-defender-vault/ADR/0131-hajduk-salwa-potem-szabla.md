# ADR 0131: Hajduk strzela raz z rusznicy, potem walczy szablą, i jest następcą Puklerznika

- **Status:** przyjęty
- **Data:** 2026-12-10
- **Issue:** #961

## Kontekst

Epoka V dostaje lekką jednostkę z notatki [[Jednostki]]: Hajduka z Kwater (A56 Hajducy, wymaga A55), HP 75, atak 20,
zasięg 4, szybkość 4, „szabla i rusznica, strzela i dobija wręcz”. Symulacja zna dziś tylko jednostki dystansowe
(zasięg od `RANGED_MIN_RANGE`) albo do zwarcia, bez przełączania. Rusznicę robi Puszkarz (Hakownica), szablę Kuźnia
(Miecz), kule Strzałmistrz, a proch Prochownia. Kwatery mają już Puklerznika (lekka epoki III, miecz i puklerz).

## Decyzja

- **Salwa, potem szabla:** pierwsze uderzenie Hajduka w jednostkę albo budynek idzie z zasięgu 4 i jest strzałem
  (pocisk jak z hakownicy). Potem `Battle.range_of` daje `BattleConfig.VOLLEY_MELEE_RANGE` = 1 i Hajduk walczy
  wręcz jak lekka piechota (przewagi klasy lekkiej, ×1,5 przeciw strzelcom). Jedna salwa na jednostkę w bitwie.
  Znacznik to istniejące `Fighter.charged` (pierwsze uderzenie, jak szarża), więc suma kontrolna i powtórka się
  nie zmieniają, a lista `BattleConfig.VOLLEY_UNITS` mówi, kogo to dotyczy. TYMCZASOWE.
- **Bez Ostrzału:** manewr Ostrzał to stały ogień z dystansu, a Hajduk po salwie nie ma czym strzelać, więc
  `AttackPlan.unit_can` go nie daje. Drabiny, Osłona i reszta manewrów piechoty zostają.
- **Statystyki z notatki** (TYMCZASOWE): klasa lekka, HP 75, atak 20, zasięg 4, szybkość 4.
- **Koszt** (TYMCZASOWE): 19 żywności (jak Puklerznik), hakownica jako rusznica, miecz jako szabla, 5 kul i 1 proch.
  Bez nowego towaru. Utrzymanie 1 Ży/h, udźwig 5, szkolenie 35 s, 15 ludzi na miejsce jak lekka piechota.
- **Ewolucja:** Puklerznik → Hajduk od A56 (`UnitTypes.EVOLUTIONS`). Puklerznik zostaje do szkolenia
  ([[ADR/0062-starsze-jednostki-nadal-do-szkolenia|ADR 0062]]), Hajduk stoi zaraz za nim.
- **Rysunek:** ikona 5×5 z szablą skrzyżowaną z rusznicą, rękojeść i dłonie w fiolecie epoki V
  (`Palette.AGE_V_ACCENT`, znak `v` w `PixelIcons.LEGEND`).
- **Serwer:** migracja `20270112100000_hajduk.sql` zna 40 rodzajów jednostek (epoka V, A56, Kwatery, towary,
  udźwig, utrzymanie, czas, siła obrony 17, w garnizonie 19). Salwę liczy ten sam kod GDScript, więc wydanie dostaje
  nowy `sim_version`. Boty i fale PvE epoki V to #966.

## Rozważane opcje

- **Salwa, potem szabla** (wybrana): opis z notatki, mała zmiana w `Battle` na istniejącym znaczniku.
- **Strzela z przeładowaniem, szabla z bliska:** odrzucona. Więcej logiki, a Hajduk stałby z tyłu jak strzelec.
- **Tylko z dystansu** (jak Oszczepnik): odrzucona. Opis „dobija wręcz” byłby nieprawdziwy.
- **Nowy towar Rusznica:** odrzucony. Nowy przepis, ikona i tabela serwera bez wartości dla gracza.
- **Bez ewolucji:** odrzucona. Kolejny kafelek lekkiej piechoty bez związku na liście Kwater.

## Konsekwencje

- Serwer potrzebuje migracji przed klientem z #961. Starszy klient nie zna jednostki 39, więc jego zapisy przechodzą.
- Obrońca Hajduk na murze po salwie bije tylko wspinających się (zasięg 1). Do sprawdzenia w balansie.
- Kolejne jednostki z salwą dopisuje się do `BattleConfig.VOLLEY_UNITS`.

## Dotknięte notatki

- [[Jednostki]]: Hajduk w grze, następca Puklerznika.
- [[Klasy jednostek i produkcja]]: koszt Hajduka.
- [[Drzewko technologiczne]]: A56 odblokowuje Hajduka.
- [[ADR/README|ADR]]: wiersz 0131.
