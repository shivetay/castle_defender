# ADR 0172: Atak do 4 fal

- **Status:** przyjęty
- **Data:** 2026-12-16
- **Issue:** #1147
- **Zastępuje częściowo:** [[ADR/0070-fale-ataku-i-rezerwy|ADR 0070]] (pułap 2 fal i to, że o falach mówi sam `front`)

## Kontekst

Obóz ataku zależy od fali: 1 i 3 z obozu 1, 2 i 4 z obozu 2 ([[ADR/0171-oboz-ataku-wedlug-fali|ADR 0171]]). Skład
wyprawy miał jednak najwyżej 2 fale. Właścicielka: „Dodaj fale 3 i 4”.

Serwer zapisywał tylko liczbę oddziałów 1. fali (`front`) i limit epoki. Przy dwóch falach to wystarcza, bo reszta armii
to 2. fala. Przy 3 i 4 nie wiadomo, gdzie kończy się 2. fala, a od tego zależy obóz.

## Decyzja

1. Skład ma najwyżej 4 fale (`BattleConfig.ATTACK_WAVES`), każda do limitu oddziałów epoki (5, 6, 7, 8, 8, 8).
2. Miejsca w armii, utrzymanie, opłacone machiny i oddział dziedzictwa liczą się dla wszystkich fal razem, jak dotąd.
3. Naraz walczy dalej najwyżej limit oddziałów epoki. Fale to jedna kolejka: następny oddział wchodzi od razu na wolne
   miejsce, a potem 6 s po zwolnieniu miejsca. Fala nie czeka na koniec poprzedniej. Bitwa trwa 180 s.
4. Gracz ustala wielkość każdej fali. Pusta fala w środku znika, a następne się przesuwają. Bez wyboru fale wypełniają
   się po kolei, a nowy oddział idzie do pierwszej fali od 2., w której się mieści.
5. Plan dotyczy tylko 1. fali. Następne biorą z niej rozkazy jak w ADR 0070, a parzyste z obozu 2 jak w ADR 0171.
6. Przy 3 i 4 falach gra wysyła też wielkości fal (`waves`). Serwer sprawdza, że każda ma 1..limit oddziałów, a razem dają
   całą armię, i zapisuje je w `attacks.attacker_waves`. Worker i powtórka dostają je z ataku. Atak z najwyżej dwiema
   falami wygląda jak dotąd.
7. Taki atak wymaga `sim_version` od 2101 (wydanie po 0.21.0). Starszy pack liczyłby go źle, więc serwer zwraca
   `unsupported_version`.

| Najwięcej oddziałów w ataku | I | II | III | IV | V |
| --- | --- | --- | --- | --- | --- |
| 2 fale | 10 | 12 | 14 | 16 | 16 |
| 4 fale | 20 | 24 | 28 | 32 | 32 |

W praktyce wcześniej zatrzymuje limit armii (w epoce I do 100 miejsc, czyli 10 pełnych oddziałów) i żywność.

## Pomiar

Symulacja headless na dwóch najsilniejszych zamkach-botach epoki I (po 2 seedy), każda fala pełna, bez limitu armii:
przy 2, 3 i 4 falach atak wygrał 4 z 4 bitew, a średnio weszło 10, 10,5 i 10,5 oddziału. Próba jest mała i nie mówi nic
o atakach na graczy.

## Rozważane opcje

- **Wielkości fal wysłane na serwer** (wybrana): gracz może wysłać np. 4 fale po 2 oddziały i równo podzielić obozy.
- **Fala 3 dopiero po pełnej fali 2, bez zmiany na serwerze poza limitem**: odrzucona. Przy limicie armii epoki I pełne
  dwie fale zużywają całą armię, więc fal 3 i 4 prawie nikt by nie użył.
- **Fala czeka na koniec poprzedniej**: odrzucona już w ADR 0070.
- **Osobny plan dla każdej fali**: poza zakresem.

## Konsekwencje

- Migracja `20270223100000_attack_four_waves.sql` i Edge Functions muszą być na produkcji przed wydaniem gry.
- Potrzebny jest nowy pack weryfikacji przy wydaniu
  ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]).
- Limit ataku przestaje hamować dużą armię, więc atak od epoki II może być liczniejszy. Do sprawdzenia przy pomiarze
  wygranych (#723).
- Bez wyboru gracza gra wysyła całą armię, która mieści się w 4 falach, a nie w 2.

## Dotknięte notatki

- [[Interfejs]]
- [[Manewry i zadania]]
- [[Balans]]
- [[Backend PvP]]
- [[Koncept gry]]
- [[Otwarte pytania]]
