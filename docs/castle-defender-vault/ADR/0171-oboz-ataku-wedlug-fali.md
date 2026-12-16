# ADR 0171: Obóz ataku zależy od fali, nie od oddziału

- **Status:** przyjęty
- **Data:** 2026-12-16
- **Issue:** #1145
- **Zastępuje częściowo:** [[ADR/0110-pierwszy-start-bez-zwiadu-drugi-po-zwiadzie|ADR 0110]] (pkt 3 i przycisk „Wejście” z pkt 10)

## Kontekst

Od [[ADR/0110-pierwszy-start-bez-zwiadu-drugi-po-zwiadzie|ADR 0110]] obóz wybierał każdy oddział 1. fali, a rezerwy wchodziły
zawsze z pierwszego. #1140 dzieliło oddziały 1. fali na dwa obozy samo. Właścicielka doprecyzowała, że chodziło jej
o fale: „fala pierwsza obóz 1, ale fala druga obóz 2”, a kolejne „1 i 3 razem, 2 i 4 razem”. Gdy fal nie da się
przypisać, „domyślnie wszystkie startują z jednego miejsca”.

## Decyzja

1. Nieparzyste fale wchodzą z obozu 1, parzyste z obozu 2. Atak miał wtedy najwyżej 2 fale
   ([[ADR/0070-fale-ataku-i-rezerwy|ADR 0070]]); fale 3 i 4 dodał [[ADR/0172-cztery-fale-ataku|ADR 0172]].
2. Obóz 2 gracz wybiera w planie po udanym zwiadzie, jak dotąd. Bez wyboru, bez zwiadu, bez fali 2 i na zamku-bocie
   wszystkie fale wchodzą z obozu 1.
3. Kiedy wchodzi fala 2, się nie zmienia: od razu na wolne miejsca limitu epoki, a dalej 6 s po zwolnieniu miejsca.
4. Rezerwa z obozu 2 dziedziczy rozkaz z fali 1 bez punktów trasy, ręcznego postoju i partnera z obozu 1, bo
   prowadziłyby ją dookoła zamku. Wóz zachowuje ostatni punkt trasy, na którym staje. Cel zostaje.
5. Znikają przycisk „Wejście: obóz 1/2” i podział oddziałów 1. fali z #1140.
6. Plan wysyła samo `side2`. Serwer przyjmuje to już dziś, więc nie ma migracji. Klucz `second` zostaje w odczycie planu,
   bo mają go stare ataki: wtedy o obozie decyduje oddział, a rezerwy wchodzą z pierwszego.
7. Zmienia się bitwa, więc potrzebne są nowy `sim_version` i pack weryfikacji przy wydaniu
   ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]).

## Rozważane opcje

- **Obóz według fali** (wybrana): dosłownie reguła właścicielki, jeden przycisk zamiast ustawiania każdego oddziału.
- **Obóz według oddziału** (ADR 0110, #1140): odrzucone przez właścicielkę.
- **Osobne rozkazy dla fali 2**: poza zakresem; wymagałyby zmiany planu na serwerze.

## Dotknięte notatki

- [[Interfejs]]
- [[Manewry i zadania]]
- [[Backend PvP]]
- [[Koncept gry]]
- [[Otwarte pytania]]
