# ADR 0183: Saletra i Saletrzarnia: towar i przepis prochu w dwóch krokach

- **Status:** przyjęty
- **Data:** 2026-12-17
- **Issue:** #643

## Kontekst

[[ADR/0077-prochownia-i-ogniomistrz|ADR 0077]] uruchomił Prochownię na prosto: 2 węgla drzewnego i 1 kamień na proch. Ticket #643 chciał
saletry jako surowca z własnym budynkiem i nowego przepisu prochu. Gracze epoki IV mają już Prochownie i wojsko na proch,
a od epoki V proch idzie w coraz więcej jednostek. Nagła zmiana przepisu zatrzymałaby im produkcję.

## Decyzja

Wszystkie liczby są TYMCZASOWE.

1. **Saletra to towar** w zbrojowni z limitem 1000, jak węgiel drzewny. Nie ma jej w HUD ani w łupie.
2. **Saletrzarnia** to kamienny wytwórca 2×2 od epoki IV (poziom 16), po G10 Saletra, jak Prochownia. Koszt bazowy 100/60/30,
   czas bazowy 45 s, limit 4 jak inni wytwórcy. Nie wybucha. Własny rysunek na IV.1–IV.5.
3. **Przepis:** 2 żywności i 1 drewno → 1 saletra, 2 cykle na godzinę na poziomie 1 (27/29/31/33/35 na IV.1–IV.5), bez złota.
4. **Krok 1 (teraz):** gracze stawiają Saletrzarnię i zbierają zapas. Proch robi się po staremu, a opis budynku uprzedza, że
   z otwarciem epoki V proch będzie potrzebował saletry.
5. **Krok 2 (z otwarciem epoki V, 06.01.2027, #1082):** proch z 1 węgla drzewnego i 2 saletr, w tym samym tempie. Zapas prochu
   zostaje. Serwer przyjmuje oba przepisy, dopóki dopuszcza wersję gry ze starym.
6. **Serwer:** migracja `20270501130000_saltpetre_works.sql` zna 61 budynków, 45 towarów i 44 przepisy. Zapis starszej gry
   z 44 towarami dalej przechodzi.

## Rozważane opcje

- **Saletra jako piąty surowiec** (treść ticketu) — odrzucone: nowe pole w HUD, łupie, ochronie Magazynu i każdym koszcie na serwerze
  dla jednego przepisu.
- **Osobno siarka** — odrzucone: drugi budynek bez nowej decyzji dla gracza.
- **Nowy przepis od razu** — odrzucone: zamki z Prochownią i bez Saletrzarni zostałyby bez prochu z dnia na dzień.
- **Oba przepisy na stałe w Prochowni** — odrzucone: saletra nie byłaby nikomu potrzebna.

## Skutki

- Do kroku 2 saletra nie ma zastosowania, tylko zapas. Zapas 1000 saletr to 500 prochu.
- Przepis saletry stoi w `GoodsConfig.RECIPES` za prochem, a przepisy liczą się w kolejności tabeli. Wejście przepisu
  muszą robić wcześniejsze przepisy (`test_chain_fits_server_rules`), więc w kroku 2 nowy przepis prochu, a za nim granat, stanie
  za saletrą. To wymaga przeniesienia ułamków cykli i skupienia w zapisie oraz zgodnej zmiany na serwerze.
- Boty i nagrody za fale saletry nie znają.

## Dotknięte notatki

- [[Budynki/Gospodarka]], [[Klasy jednostek i produkcja]], [[Drzewko technologiczne]], [[Balans]], [[Otwarte pytania]]
