# ADR 0255: Balans złota: mniej z reklam i trzy nowe koszty

- **Status:** przyjęty
- **Data:** 2027-01-01
- **Issue:** #1424
- **Zmienia:** [[ADR/0175-badania-bez-zlota-poza-przejsciem-epoki|ADR 0175]] (wysokość opłaty za technologie przejścia epoki)

## Kontekst

Właścicielka: „teraz go za dużo”. Pomiar na produkcji z 1.01.2027 (33 zamki aktywne w ostatnich 7 dniach, same sumy,
złoto z 14 dni): oferty za reklamy ok. 4270 zł (ok. 59%), poczta władcy 1550, darmowe oferty Targu ok. 690, Dar władcy
550, łup PvP 125. Poborca i Kopalnia dały od początku tych zamków 435 zł. Mediana zapasu to 62 zł, a co najmniej 300 zł
ma 5 zamków. Nadmiar robią więc reklamy (do 240 zł na dobę), a nie budynki.

## Decyzja

Liczby TYMCZASOWE.

1. **Złoto z reklam** spada z 240 do 125 zł na dobę: Złota szkatuła 50 → 25, Królewski skarb 40 → 20, Mieszek 20 → 10,
   Sakwa 30 → 15, Sakiewka 10 → 4, Skrzynia kupiecka 15 → 10. Liczba reklam, surowce pakietów i Pieczęć bez zmian.
2. **Dwór** kosztuje złoto przy przejściu do nowej epoki: 20 / 40 / 60 / 80 / 100 zł (epoki II–VI).
3. **„Odbuduj od razu”**: gracz może od razu odbudować wszystkie ruiny po ataku za 3 zł × numer epoki zamku. Bez opłaty
   ruiny odbudowują się same, jak dotąd.
4. **Technologie przejścia epoki** kosztują dwa razy więcej: 10 / 20 / 30 zł w epokach II / III / IV. Epoka V zostaje przy 20 zł.
5. Nowe ceny dotyczą nowych zleceń. Serwer przyjmuje też stare ceny, dopóki gra w starej wersji może wysłać zapis
   (i 2 dni po podniesieniu `min_code` do 3400). Anulowane zlecenie oddaje tyle, ile za nie zapłacono.
6. Poborca, Kopalnia złota, darmowe oferty, Dar władcy i łup PvP zostają bez zmian.

## Rozważane opcje

- **Cięcie reklam i małe koszty** (wybrana): trafia w główne źródło, a koszty są drobne przy medianie 62 zł.
- **Cięcie Poborcy i Kopalni**: odrzucone, to ok. 4% złota, a uderza w graczy bez reklam.
- **Mniej reklam na dobę zamiast mniejszych nagród**: odrzucone, zmniejsza przychód z reklam.
- **Złoto za ostatni poziom każdego budynku w epoce**: odłożone o 2 tygodnie, uderza w graczy bez zapasu.
- **Przyspieszenie badań za złoto**: odłożone, sprzedaje tempo i wymaga limitu dobowego.
- **Złoto za zwiad, leczenie albo jeńców**: odrzucone, zniechęca do PvP.

## Konsekwencje

- Punkt 1 to migracja danych `*_less_ad_gold.sql`, bez nowego wydania gry. Oferty dalej zmienia panel admina.
- Punkty 2–4 wymagają migracji bilansu zapisu (`docs/LEKCJE.md`, L5 i L19) i nowego wydania gry, osobny PR.
- Po 2 tygodniach ten sam pomiar pokaże, czy potrzebne są dalsze koszty.

## Dotknięte notatki

- [[Ekonomia i złoto]]: złoto z reklam i nowe wydatki.
- [[Balans]]: koszt przebudowy Dworu i technologii przejścia.
- [[Otwarte pytania]]: wpis w „Ustalone”.
