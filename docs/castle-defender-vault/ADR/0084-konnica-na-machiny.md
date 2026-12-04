# ADR 0084: Konnica na machiny po obu stronach

- **Status:** przyjęty
- **Data:** 2026-12-05
- **Issue:** #692

## Kontekst

Ticket #692 prosił o manewr konnicy, który atakuje maszyny oblężnicze przeciwnika, a bez maszyn zachowuje się jak
Szturm frontalny, z technologią od epoki II. Machiny (artyleria, Taran, Kot, Wieża oblężnicza, Wóz bojowy) wystawia
głównie atakujący, ale obrońca też może mieć w armii oddziały machin z rekrutacji. Działo w Baszcie artyleryjskiej
już celuje w machiny ([[ADR/0081-dziala-obroncy-w-basztach|ADR 0081]], `TOWER_GUN_PRIORITY`). Serwer sprawdza zakres
numeru manewru (`private.check_plan`), epokę i technologię manewru (`private.plan_techs_problem`) oraz zakres numeru
zadania obrony (`private.defense_order_ok`). Ustalenia z grillowania są w komentarzu w #692.

## Decyzja

- **Obie strony:** nowy manewr ataku `AttackPlan.Manoeuvre.HUNT` (12) i zadanie obrony `DefensePlan.Task.HUNT` (10),
  oba „Na machiny”, opis „Bije machiny wroga, bez nich szturm”.
- **Kto:** tylko konnica (klasa szybka). **Od epoki II**, atak z **A64 Łowcy machin** (wymaga A7 Strzemię), obrona
  z **O30 Wycieczki na machiny** (wymaga O1 Sypanie kopców). Koszt i czas badań z formuły epoki II.
- **Cel:** najbliższy żywy, niewycofany oddział machin strony przeciwnej (`BattleConfig.HUNT_TARGETS`): Balista,
  Perriera, Mangonela, Trebusz, Taraśnica, Kolubryna, Bombarda, Taran, Kot, Wóz bojowy. **Wieża oblężnicza nie jest
  celem** (konnica nie bije wieży), a jadący w niej są nie do trafienia. Pościg na całej mapie, bez zatrzymywania się
  na innych wrogach; po zniszczeniu machiny następna.
- **Bez machin:** najbliższy wróg, do którego konnica dojedzie (bez obrońców na murze poza załogą donżonu).
- **Bez budynków:** konnica bije tylko jednostki. Atakujący jedzie drogą, która omija żywe budynki (także trasą
  z planu), obrońca drogami konnicy przez własne bramy. Gdy atakujący nie ma do kogo dojechać (ani machin, ani
  obrońców poza murami), walczy jak Szturm frontalny. Obrońca bez celu wraca na swoją kratkę.
- **Wybór celu:** wspólny dla oddziału, od nowa co `REPATH_TICKS` albo po upadku celu; drogę sprawdza do
  `HUNT_PATH_CHECKS` = 6 najbliższych z grupy; remis odległości rozstrzyga niższe id (determinizm).
- **Obrona na planie:** zadanie stoi na kratce trawy jak Przed murami.
- **Serwer:** migracja `20261205140000_cavalry_hunt.sql`: `check_plan` manewry 0..12, `plan_techs_problem` z epoką II
  i A64 dla manewru 12, a przy znanej armii tylko dla oddziału konnicy (`unit_class` = 3); `defense_order_ok` zadania
  0..10; A64 i O30 w `private.tech_tree`. Epokę, O30 i klasę zadania obrony sprawdza jak dotąd symulacja. Bez flagi
  w panelu admina; wydanie dostaje nowy `sim_version`.
- **Bez punktów manewru:** koszty manewrów zostają w #683.

## Rozważane opcje

- **Obie strony** (wybrana): decyzja właścicielki; obrońca też może mieć oddziały machin.
- **Tylko obrona**: rekomendacja z grillowania (w ataku w epoce II obrońca rzadko ma machiny), odrzucona przez
  właścicielkę.
- **Bez machin jak Wypad konnicy** (czekanie za bramą): odrzucone, ma być zwykły szturm na najbliższego wroga.
- **Wieża oblężnicza jako cel** (jak w `TOWER_GUN_PRIORITY`): odrzucone, konnica nie bije wieży.
- **Serwer bez migracji**: niemożliwe, bo serwer sprawdza zakresy manewru i zadania.

## Konsekwencje

- Konnica dostaje kontrę na machiny po obu stronach; włócznicy (×2 przeciw konnicy) blokują polowanie.
- Wybór celu z A* kosztuje: ograniczony do 6 sprawdzeń na grupę, raz na `REPATH_TICKS` na oddział.
- Migrację trzeba wgrać na projekt w chmurze PRZED wydaniem klienta z #692, inaczej plan z manewrem 12 dostanie
  `bad_plan`, a zapis zamku z A64/O30 odpadnie jako nieznana technologia.
- Liczby (`HUNT_PATH_CHECKS`) są TYMCZASOWE; koszty manewrów w #683.

## Dotknięte notatki

- [[Manewry i zadania]]: wiersze „Na machiny” w manewrach ataku i zadaniach obrony.
- [[Drzewko technologiczne]]: A64 Łowcy machin i O30 Wycieczki na machiny.
- [[Otwarte pytania]]: decyzja w „Ustalone”.
