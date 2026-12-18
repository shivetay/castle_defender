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
4. **Krok 1:** budynek i towar, proch po staremu.
5. **Krok 2:** proch z 1 węgla drzewnego i 2 saletr, w tym samym tempie. Zapas prochu zostaje. Serwer przyjmuje oba przepisy,
   dopóki dopuszcza wersję gry ze starym (`min_code` poniżej 2700), i 2 dni dłużej.
   **Zmiana z 18.12.2026 (decyzja właścicielki):** krok 2 nie czeka na otwarcie epoki V (06.01.2027, #1082), tylko idzie zaraz
   za krokiem 1 na tej samej gałęzi.
6. **Serwer:** migracja `20270501130000_saltpetre_works.sql` zna 63 rodzaje budynków, 47 towarów i 46 przepisów. Zapis starszej gry
   z 46 towarami dalej przechodzi. Krok 2 ma własną migrację `20270501150000_powder_from_saltpetre.sql`.
7. **Kolejność przepisów:** saletra na pozycji 34, proch na 44, granat na 45, reszta bez zmian. Zapis zbrojowni ma numer kolejności
   (`recipe_order`), a gra przenosi ułamki cykli i wagi skupienia ze starszego zapisu.

## Rozważane opcje

- **Saletra jako piąty surowiec** (treść ticketu) — odrzucone: nowe pole w HUD, łupie, ochronie Magazynu i każdym koszcie na serwerze
  dla jednego przepisu.
- **Osobno siarka** — odrzucone: drugi budynek bez nowej decyzji dla gracza.
- **Nowy przepis od razu** — najpierw odrzucone, bo zamki z Prochownią i bez Saletrzarni zostają bez prochu, dopóki jej nie
  zbudują (IV.1: 20 h 37 min). 18.12.2026 przyjęte mimo to: ratuje je zapas prochu, a epoka V i tak otwiera się w styczniu.
- **Oba przepisy na stałe w Prochowni** — odrzucone: saletra nie byłaby nikomu potrzebna.

## Skutki

- Zapas 1000 saletr to 500 prochu. Jedna Saletrzarnia wystarcza jednej Prochowni tego samego poziomu.
- Po aktualizacji Prochownia bez Saletrzarni stoi. Mówią o tym Wiki i opisy budynków; warto napisać o tym w ogłoszeniu.
- W czasie ulgi serwer przypisuje cykle najpierw nowemu przepisowi, a resztę dawnemu, jak cięciwom ze ścięgien i lnu
  ([[ADR/0156-towar-z-dwoch-przepisow-nie-zjada-tolerancji|ADR 0156]]).
- Boty i nagrody za fale saletry nie znają.

## Dotknięte notatki

- [[Budynki/Gospodarka]], [[Klasy jednostek i produkcja]], [[Drzewko technologiczne]], [[Balans]], [[Otwarte pytania]]
