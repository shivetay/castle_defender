# ADR 0203: Perki władcy epoki IV: poziom 4 linii

- **Status:** przyjęty
- **Data:** 2026-12-21
- **Issue:** #644

## Kontekst

[[ADR/0054-perki-wladcy-epoki-iii-i-zamiana|ADR 0054]] zostawił władcy jedno miejsce na perk z technologii: 4 linie
po 3 poziomy (epoki I–III), każdy poziom dokłada efekt do poprzedniego, oraz dwa perki zamiany z S14. Notatka
[[Władca i generałowie]] zapowiadała na epokę IV perki Niezłomny (tarcza po przegranej obronie +4 h), Uczony
(badania −15% czasu) i Mistrz intryg (sabotaż). Ticket #644 pytał, czy linie dostają poziom 4.

Fakty z kodu: tarcza po przegranej obronie (strata ≥30%) trwa 8 h i daje ją tylko serwer (`end_attack`). Czas badań
sprawdza serwer (`private.research_tech_ms`). Sabotażu w grze jeszcze nie ma (S8 „efekt wkrótce”, #637).

Właścicielka przy grillowaniu: gracz ma w każdej epoce jeden nowy perk w linii, tak jak dziś (Zdobywca, potem
Łupieżca), więc w epoce IV każda linia dostaje nowy, nazwany perk, a nie tylko większą liczbę.

## Decyzja

1. Każda linia dostaje **poziom 4 w epoce IV** (wymaga poziomu 3). Poziom 4 dokłada nowy perk do efektów
   poziomu 3. Miejsce na perk zostaje jedno.

| Linia | Poziom 4 (epoka IV) | Efekt |
| --- | --- | --- |
| Zdobywca | A65 Pogromca murów | Oblegający i +15% obrażeń oddziałów ataku zadawanych budynkom |
| Gospodarz grodu | O31 Niezłomny | budynki +20% wytrzymałości i tarcza po przegranej obronie (strata ≥30%) 12 h zamiast 8 h |
| Gospodarny | G34 Uczony | Kupiec i badania −15% czasu |
| Ukochany władca | U17 Charyzma | +20 morale załogi i +10 morale oddziałów w ataku |

2. Uczony skraca badania zaczęte z perkiem, w dół do pełnych sekund; trwające badania się nie zmieniają.
3. Perki zamiany (A63 Wódz-uzdrowiciel, O29 Pan na zamku) zostają bez zmian w epoce IV.
4. Mistrz intryg wypada z #644 i czeka na sabotaż (#637). Nie trafi do linii (poziom 4 jest zajęty), więc przy #637
   trzeba ustalić, czy to perk zamiany, czy wrodzony.
5. Serwer jest źródłem prawdy: poziom 4 liczy od epoki IV zamku, tarczę Niezłomnego daje `end_attack`, czas
   Uczonego sprawdza bilans badań. Bez flagi z panelu admina. Liczby są TYMCZASOWE, do [[Balans]].

## Rozważane opcje

- **Poziom 4 linii z nowym perkiem** (wybrana): każdy gracz z linią coś dostaje, a perk w każdej epoce jest nazwany,
  jak dotychczas.
- **Poziom 4 z samymi liczbami** (np. Zdobywca +15%, Ukochany +25 morale): odrzucone przez właścicielkę, bo każda
  epoka ma dokładać perk.
- **Niezłomny i Uczony jako nowe perki zamiany z S14**: odrzucone, bo gracz po zamianie w epoce III nic by nie dostał.
- **Strateg (+1 oddział) dla Zdobywcy**: zostaje na epokę V, na epokę IV jest za mocny.
- **Wzrost perków zamiany w epoce IV**: odłożone do Balansu.

## Konsekwencje

- Klient: `TechTree` zna A65, O31, G34 i U17 (epoka IV), `RulerPerks` ma linie po 4 poziomy i stany `BREAKER`,
  `STALWART`, `SCHOLAR` i `CHARISMA`; `Battle` liczy obrażenia w budynki i morale ataku, a `Research` skraca czas.
- Serwer: drzewko, `castle_ruler_perk` z poziomem 4, Gospodarny i Kupiec na poziomie 4 w produkcji i złocie,
  Łupieżca na poziomie 4 w łupie, tarcza 12 h w `end_attack`, czas badań z Uczonym, zakres `attacker_ruler_perk`.
- Bitwa liczy się inaczej, więc wydanie to nowa `sim_version` i nowy pack weryfikacji
  ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]). Migrację wgrywa CI przed wydaniem klienta.
- Dane gracza: bez nowych pól.

## Dotknięte notatki

- [[Władca i generałowie]]: sekcja „Perki władcy”, poziom 4.
- [[Drzewko technologiczne]]: technologie A65, O31, G34, U17.
- [[Balans]]: liczby perków epoki IV.
