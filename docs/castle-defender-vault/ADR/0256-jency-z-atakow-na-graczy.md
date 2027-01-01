# ADR 0256: Jeńcy z ataków na graczy pracują przy budowie

- **Status:** przyjęty
- **Data:** 2027-01-01
- **Issue:** #1424

## Kontekst

Złota ma być mniej ([[ADR/0255-balans-zlota-mniej-z-reklam-i-nowe-koszty|ADR 0255]]), więc atak na gracza potrzebuje
innej nagrody niż złoto. Ticket prosi o niewolników do pracy przy budowie. Serwer umie już skracać budowę w toku
o minuty policzone u siebie ([[ADR/0053-sklep-pakiety-i-skrocenie-budowy|ADR 0053]]).

## Decyzja

Liczby TYMCZASOWE.

1. Nazwa w grze to **Jeńcy** (EN **Captives**).
2. Jeńców daje tylko **wygrany atak na gracza**, także na nieaktywny zamek: 2 za gwiazdkę (2 / 4 / 6). Przegrana,
   zamki-boty, fale Oblężenia i Odwet nie dają nic.
3. Liczy ich serwer, gdy atak dostaje skutki, czyli po weryfikacji wyniku. Telefon nie podaje ich liczby.
4. Limity: 24 na dobę (Europe/Warsaw) i 30 w zamku. Nadmiar przepada.
5. Gracz za **15 zł za wysłanie**, bez względu na liczbę, wysyła jeńców w Kolejce do budowy w toku. Ta od razu skraca się o **5 minut × numer epoki zamku** za jeńca,
   także przebudowa Dworu. Koszt budowy się nie zmienia. Skrócenie odejmuje się od czasu, który został, po technologiach.
6. Wysłani jeńcy znikają. Nie jedzą i nie uciekają. Przepadają z resetem zamku i końcem sezonu.
7. Obrońca nic przez nich nie traci.
8. Liczbę jeńców widać w oknie wyniku, w Kolejce i przy wybranym celu Wyprawy („Za wygraną do 6 jeńców”).

## Rozważane opcje

- **Jeńcy jako zużywane skrócenie budowy** (wybrana): jasna nagroda za atak, prosta do policzenia na serwerze.
- **Stała premia do budowy za trzymanych jeńców**: odrzucona, faworyzuje graczy, którzy już wygrywają.
- **Opłata za każdego jeńca**: odrzucona, 10 jeńców za 150 zł to więcej, niż typowy gracz ma.
- **Kupno jeńców za złoto**: odrzucone, sprzedaje tempo budowy bez ataku.
- **Nazwa „Niewolnicy”**: odrzucona, „Jeńcy” pasują do epok i do sklepu z grami.
- **Jeńcy z botów i Odwetu**: odrzucone, boty dałyby zysk bez ryzyka, a Odwet zachęcałby do umawiania się na ataki.

## Konsekwencje

- Najwięcej na dobę to 24 jeńców: 2 h budowy w epoce I, 10 h w epoce V. Umówione ataki ogranicza limit doby.
- Nowa tabela `private.castle_captives` (bez dostępu gracza), funkcje `captives_status` i `captives_send` oraz Edge
  Function `captives`. Wysłanie ma klucz żądania, a gra sama ponawia je po utracie sieci, więc jeńcy i złoto nie schodzą drugi raz.
- Cenę zdejmuje serwer jak w sklepie (`castle_loot_pending`), a `private.gold_budget` odejmuje sumę opłat.
- Klucz żyje w pamięci gry. Gdy gra zgaśnie między wysłaniem a odpowiedzią, jeńcy i 15 zł są zużyte, a skrócenie nie
  wchodzi.
- Nowe dane o graczu: liczba jeńców, licznik doby, id ostatniego ataku, klucz ostatniego wysłania i suma opłat. Kasują się z zamkiem
  i kontem.
- Migracja i funkcja muszą być na produkcji przed wydaniem gry. Bez nich gra po prostu nie pokazuje jeńców.

## Dotknięte notatki

- [[Ekonomia i złoto]]: nagroda za atak poza złotem.
- [[Backend PvP]] i [[Serwer]]: kto liczy jeńców i gdzie leżą.
- [[Otwarte pytania]]: wpis w „Ustalone”.
