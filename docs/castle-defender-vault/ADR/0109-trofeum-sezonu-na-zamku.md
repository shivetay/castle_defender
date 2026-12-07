# ADR 0109: Trofeum sezonu na zamku

- **Status:** przyjęty
- **Data:** 2026-12-07
- **Issue:** #822 (epik #45)

## Kontekst

[[ADR/0098-drabinka-nagrod-lig|ADR 0098]] dał każdemu z minimum udziału trofeum sezonu: dekorację 1×1 na zamku,
z kształtem na sezon i wariantem według ligi, bez HP i bez premii, widoczną dla atakującego i zbieraną na stałe.
[[ADR/0108-nagrody-lig-na-serwerze-i-przy-nicku|ADR 0108]] zapisał nagrody w `player_rewards` i zapowiedział, że
trofea trafią do tej samej tabeli. Nie było ustalone, jak trofeum stoi w zapisie zamku, jak zachowuje się w bitwie,
jak gracz je stawia ani jak wygląda po Sezonie 1.

Fakty z kodu:

- Budynek w zapisie to `[id, rodzaj, poziom, x, y, szer., wys.]` (`BuildGrid.save_data`). Klient pomija wpis
  nieznanego rodzaju, a serwer czyta wpisy z co najmniej 7 polami (`private.castle_levels`).
- Rodzaju spoza tablic `private.build_cost` i `private.build_time_ms` serwer liczy jako darmowy i natychmiastowy.
- Targ i Tablica są w bitwie przeszkodą (`BuildingTypes.is_obstacle`): blokują drogę, ale nie są celem.
- Zapis zamku pilnują wyzwalacze na `castles`, które serwer (service_role) omija.

## Decyzja

**Kolekcja**

- `player_rewards` dostaje rodzaj `trophy` z ligą. Rozliczenie przyznaje go każdemu z minimum udziału, razem z herbem
  i odznaką. Kolekcja zostaje na stałe, a kasuje się z kontem.

**Zapis zamku**

- Nowy rodzaj budynku `TROPHY = 50`, 1×1, bez poziomów (poziom 1), bez kosztu, czasu budowy i technologii.
- Wpis ma dwa pola więcej: `[id, 50, 1, x, y, 1, 1, sezon, liga]`. Starszy klient taki wpis pomija.
- Wyzwalacz `castles_check_trophies` odrzuca zapis gracza z trofeum spoza kolekcji (`trophy_not_owned`), z dwoma
  trofeami tego samego sezonu albo ze złym wpisem (`bad_trophy`).

**Bitwa**

- Trofeum jest przechodnie i nie jest celem. Symulacja i weryfikator całkiem je pomijają, więc kilka trofeów nie
  zadziała jak darmowy mur. Atakujący widzi je na zamku.

**Stawianie** (klient)

- Kategoria „Trofea” na pasku budowy, widoczna, gdy kolekcja nie jest pusta. Trofeum staje od razu, bez kosztu
  i kolejki, najwyżej jedno z danego sezonu. Rozbiórka nic nie zwraca, a trofeum wraca do kolekcji.
- Reset sezonu i „Zacznij od nowa” zdejmują trofea z zamku, ale nie z kolekcji.

**Wygląd** (makieta przed kodem klienta)

- Na razie tylko kształt Sezonu 1: kamień z wyrytą cyfrą rzymską sezonu. Kolejne sezony dostaną własne kształty
  osobnymi ticketami. Liga barwi wyryty znak i lamówkę (`Palette.LEAGUES`).

**Podział:** dwa PR-y w stosie na #858 (nagrody lig). PR A to serwer, PR B to klient, który odbija od A. Wariant top 4
z numerem miejsca 1–4 ([[ADR/0100-nagroda-top-4-sala-chwaly|ADR 0100]]) dojdzie z #825.

## Rozważane opcje

- **Sezon i liga w dodatkowych polach wpisu** (wybrane): bez nowej wersji zapisu, a serwer sprawdza parę od razu.
  **Sezon w polu poziomu**: odrzucone, bo klient przycina poziom do 20, a liga i tak nie miałaby miejsca.
  **Osobny klucz `trophies` w siatce**: odrzucone, bo dwa miejsca do zgrania przy każdej zmianie budynku.
- **Przechodnie** (wybrane). **Przeszkoda jak Targ**: odrzucone, bo zmienia ścieżki, czyli daje premię.
- **Kategoria na pasku budowy** (wybrane). **Automatycznie przy Dworze**: odrzucone, gracz ma wybrać miejsce.
- **Jeden kształt teraz** (wybrane). **Tablica kształtów na zapas**: odrzucone, kształt każdego sezonu ustala się
  przed jego startem.

## Konsekwencje

- Nowe dane gracza: trofeum w kolekcji (sezon, liga) i jego miejsce na zamku. Kasują się z kontem, a z zamku znikają
  przy zerowaniu sezonu.
- Migrację wgrywa się przed wydaniem klienta z trofeami. Bez niej serwer przyjąłby trofeum bez sprawdzenia kolekcji.
- Klient dodaje rodzaj 50 do `BuildingTypes`, a bitwa i weryfikator muszą go pomijać.

## Dotknięte notatki

- [[Backend PvP]]: trofeum przy rozliczeniu i reguła zapisu zamku.
- [[Roadmapa do 1.0]]: trofeum sezonu w kodzie.
- [[Otwarte pytania]]: zapis, bitwa i stawianie trofeum.
