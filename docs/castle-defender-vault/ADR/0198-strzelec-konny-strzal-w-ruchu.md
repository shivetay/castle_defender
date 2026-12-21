# ADR 0198: Strzelec konny strzela w ruchu i nęka strzelców

- **Status:** przyjęty
- **Data:** 2026-12-21
- **Issue:** #624

## Kontekst

Epoka IV ma w klasie szybkiej Strzelca konnego ([[Klasy jednostek i produkcja]], [[Jednostki]]): HP 100, atak 15,
zasięg 6, szybkość 5, „strzela z kuszy w ruchu, nęka strzelców”, Masztalnia, koń, kusza i bełty. Technologia A53
Strzelcy konni (wymaga A8 i A7) jest w drzewku od #619 z efektem „wkrótce”.

W symulacji zwykły strzelec staje, gdy cel jest w zasięgu. W biegu rzuca tylko Harcownik, i to tylko w czasie
odskoku przed zwarciem ([[ADR/0097-harcownik-i-kwatera-weteranow|ADR 0097]]). Kusznik strzela co 2 s i przebija
pancerz ([[ADR/0041-kusznik-i-ewolucja-lucznika|ADR 0041]]).

## Decyzja

- Strzelec konny (`UnitTypes.Unit.MOUNTED_CROSSBOWMAN`, jednostka 52) to osobna jednostka klasy szybkiej epoki IV
  po A53, szkolona w Stajni (Masztalni), na końcu jej listy jak każda nowa jednostka bez poprzednika. Nie jest
  ewolucją. HP 100, atak 15, zasięg 6, szybkość 5.
- **Strzał w ruchu:** w każdym kroku symulacji, gdy kusza jest gotowa i wróg jest w zasięgu, strzela, a ruch tego
  kroku i tak wykonuje. Jedzie do swojego celu i staje dopiero na odległość strzału od niego
  (`BattleConfig.MOUNTED_SHOOTERS`).
- **Cel:** w polu widzenia najpierw wrogi strzelec (klasa strzelecka), potem najbliższa wroga jednostka. Gdy
  wrogów nie widać, zachowuje się jak zwykła konnica: rozkaz z planu, cel bitwy, budynki na drodze z dystansu.
- Nie odskakuje przed zwarciem (to cecha Harcownika). Kontrują go drzewcowi (×2 przeciw konnicy).
- Przeładowanie co 2 s jak u Kusznika (`SLOW_RELOAD_UNITS`), bez przebicia pancerza. Mistrz kuszników wzmacnia go
  o 15% jak Kusznika.
- Koszt: 20 żywności, koń, siodło, kusza, 10 bełtów. Utrzymanie 4 żywności na godzinę, łup 10, szkolenie 60 s.
  Liczby TYMCZASOWE.
- Broni zamku jak inna konnica; w obronie też strzela w ruchu.
- Pierwsza wersja symulacji z jednostką to 0.29.0 (`MOUNTED_CROSSBOWMAN_SIM_VERSION = 2900`). Serwer odrzuca atak
  z jednostką 52 z wcześniejszej wersji (`unsupported_version`).

## Rozważane opcje

- **Strzał w każdym kroku bez utraty ruchu** (wybrana): daje jednostce własny charakter, prosty i deterministyczny.
- **Kopia Harcownika** (staje do strzału, w biegu tylko przy odskoku): odrzucona, bo odskok ma zostać wyjątkową
  cechą jednostki dziedzictwa, a „strzał w ruchu” byłby tylko z nazwy.
- **Ewolucja Jeźdźca:** odrzucona. Jeździec zostaje szarżującą konnicą, a Strzelec konny jest nową rolą.
- **Przebicie pancerza jak u Kusznika:** odrzucone, bo kusza z konia jest lżejsza, a klasa szybka ma już przewagę
  nad strzelcami.

## Konsekwencje

- Gra: nowa jednostka w Stajni od epoki IV po A53. Wiki i opis roli liczą się z danych, a reguła strzału w ruchu
  trafia do tekstu wiki.
- Kod: nowa jednostka na końcu `UnitTypes.Unit` (indeks 52), więc rosną wszystkie tablice jednostek w kliencie
  i na serwerze (migracja `*_mounted_crossbowman.sql`, test pgTAP). Symulacja się zmienia, więc trzeba nowego packa
  weryfikacji; starszy pack nie zna jednostki 52, stąd bramka wersji.
- Bezpieczeństwo: serwer sprawdza epokę zamku, A53, Stajnię i towary przy szkoleniu (`unit_rules`), a wersję
  symulacji przy ataku. Nowych danych gracza nie ma.
- Dalej: boty i fale PvE z Strzelcem konnym w osobnym tickecie.

## Dotknięte notatki

- [[Jednostki]]: wiersz Strzelca konnego opisuje strzał w ruchu, cel, przeładowanie i koszt.
- [[Klasy jednostek i produkcja]]: zasada dla Strzelca konnego w sekcji „Zasady”.
- [[Drzewko technologiczne]]: A53 linkuje do ADR.
