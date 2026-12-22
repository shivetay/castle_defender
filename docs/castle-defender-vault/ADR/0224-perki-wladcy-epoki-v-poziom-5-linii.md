# ADR 0224: Perki władcy epoki V: poziom 5 linii

- **Status:** przyjęty
- **Data:** 2026-12-22
- **Issue:** #47

## Kontekst

Ticket #47 opisywał 3. miejsce na perk władcy w epoce V i pełną listę 19 perków, z trzema działającymi naraz.
[[ADR/0054-perki-wladcy-epoki-iii-i-zamiana|ADR 0054]] zostawił jednak jedno miejsce na stałe, a
[[ADR/0203-perki-wladcy-epoki-iv-poziom-4-linii|ADR 0203]] dał liniom poziom 4 w epoce IV. Notatka
[[Władca i generałowie]] miała na epokę V trzy nazwane perki: Strateg (+1 oddział), Mistrz fortyfikacji (szybsza naprawa
murów) i Żelazna dyscyplina (odwrót poniżej 20 morale). Linia Gospodarnego nie miała żadnego.

## Decyzja

1. Każda linia dostaje **poziom 5 w epoce V** (wymaga poziomu 4). Poziom 5 zachowuje efekty poziomu 4 i dokłada nowy perk.
   Miejsce na perk zostaje jedno.

| Linia | Poziom 5 (epoka V) | Efekt |
| --- | --- | --- |
| Zdobywca | A66 Strateg | Pogromca murów i +10% obrażeń oddziałów z fal 2–4 |
| Gospodarz grodu | O32 Mistrz fortyfikacji | Niezłomny, a linia muru, bramy, baszty i dzieła przed murem jeszcze +10% wytrzymałości (1,2 × 1,1 = +32%) |
| Gospodarny | G35 Szafarz | Uczony i pojemność Dworu i Magazynów +20% |
| Ukochany władca | U18 Żelazna dyscyplina | Charyzma, a oddziały wycofują się poniżej 20 morale zamiast 30, w ataku i w obronie |

2. Perki zamiany (A63 Wódz-uzdrowiciel, O29 Pan na zamku) zostają bez zmian. Zastępują linię także na poziomie 5, a po
   zamianie Szafarza zapas ponad zwykłą pojemność przepada.
3. Koszt i czas to zwykła technologia epoki V, bez złota i bez flagi z panelu admina.
4. Serwer jest źródłem prawdy: poziom 5 liczy od epoki V zamku, a pojemność z Szafarzem sprawdza w zapisie zamku.
5. Liczby są TYMCZASOWE, do [[Balans]].

## Rozważane opcje

- **Poziom 5 linii** (wybrana): zgodna z ADR 0054 i 0203, każdy gracz z linią coś dostaje.
- **3. miejsce i trzy perki naraz** (ticket #47): odrzucone, sprzeczne z jednym miejscem na perk.
- **Strateg jako +1 oddział**: odrzucone, bo zmienia limit oddziałów, od którego zależą fale, udźwig i sprawdzenia serwera.
- **Mistrz fortyfikacji jako szybsza naprawa**: odrzucone na rzecz efektu widocznego w bitwie.
- **Wzrost perków zamiany w epoce V**: odłożone do Balansu.

## Konsekwencje

- Klient: `TechTree` zna A66, O32, G35 i U18, `RulerPerks` ma linie po 5 poziomów i stany `STRATEGIST`, `FORTIFIER`,
  `STOREKEEPER` i `DISCIPLINE`. `Economy.capacities_for` liczy premię Szafarza, a odczyt zapisu ustala perk przed zapasami,
  żeby ich nie uciąć.
- Serwer: drzewko i koszt, `castle_ruler_perk` z poziomem 5, `castle_capacity` z Szafarzem, efekty poziomu 4 dla nowych stanów,
  zakres `attacker_ruler_perk` do 21.
- Bitwa liczy się inaczej, więc wydanie to nowa `sim_version` i nowy pack weryfikacji
  ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]). Migrację wgrywa CI przed wydaniem klienta.
- Różnica między linią na poziomie 5 a perkiem zamiany rośnie. Do sprawdzenia w [[Balans]].
- Dane gracza: bez nowych pól.

## Dotknięte notatki

- [[Władca i generałowie]]: sekcja „Perki władcy”, poziom 5.
- [[Drzewko technologiczne]]: technologie A66, O32, G35, U18.
- [[Balans]]: liczby perków epoki V.
- [[Otwarte pytania]]: ustalenie z 22.12.2026.
