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
4. Gracz ustala wielkość każdej fali. Skład z pustą falą w środku nie przechodzi: „Dalej” mówi,
   która fala jest pusta, bo przesunięta fala weszłaby z innego obozu, niż pokazuje zakładka. Gdy fala z zapisu straci
   wszystkie oddziały, znika, a następne się przesuwają. Bez wyboru wypełnia się
   tylko fala 1, a resztę gracz przydziela sam (zmiana właścicielki z 16.12.2026 po teście na 0.22.0: wcześniej
   wypełniały się wszystkie po kolei i do pełnej fali 3 nie dało się nic dodać). Nowy oddział idzie do pierwszej
   fali od 2., w której się mieści.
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

Symulacja headless: po dwa silne zamki-boty z epok I–III, po 2 seedy, każda fala pełna, bez limitu armii i żywności, plan
z domyślnymi manewrami. Próba jest mała (4 bitwy na wiersz) i nie mówi nic o atakach na graczy.

| Epoka | Fale | Wygrane | Zniszczenia | Weszło oddziałów |
| --- | --- | --- | --- | --- |
| I | 2 | 4/4 | 24% | 10,0 z 10 |
| I | 3 | 4/4 | 24% | 10,5 z 15 |
| I | 4 | 4/4 | 21% | 10,5 z 20 |
| II | 2 | 4/4 | 24% | 12,0 z 12 |
| II | 3 | 4/4 | 26% | 12,8 z 18 |
| II | 4 | 4/4 | 24% | 12,8 z 24 |
| III | 2 | 2/4 | 15% | 13,5 z 14 |
| III | 3 | 3/4 | 12% | 13,5 z 21 |
| III | 4 | 2/4 | 15% | 14,0 z 28 |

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
- Kto od razu kliknie „Dalej”, wysyła tylko falę 1, a nie całą armię.

## Dotknięte notatki

- [[Interfejs]]
- [[Manewry i zadania]]
- [[Balans]]
- [[Backend PvP]]
- [[Koncept gry]]
- [[Otwarte pytania]]
