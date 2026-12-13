# ADR 0150: Limit wytwórców jak limit budynków gospodarki

- **Status:** przyjęty
- **Data:** 2026-12-13
- **Rozszerza:** [[ADR/0145-limit-budynkow-produkcji-i-wolniejsze-epoki|ADR 0145]] (punkty 1–3)

## Kontekst

[[ADR/0145-limit-budynkow-produkcji-i-wolniejsze-epoki|ADR 0145]] ograniczył liczbę Chat drwala, Pól, Kamieniołomów,
Rybaków i Magazynów na epokę Dworu, z miejscami ponad limit za złoto. Wytwórcy (zakładka „Wytwórcy” w panelu budowy)
dalej nie mieli limitu, więc towary do rekrutacji dało się zwiększać budowaniem wszerz tak samo, jak przed ADR 0145
surowce.

## Decyzja

1. **Wytwórcy mają limit 4 na rodzaj w każdej epoce Dworu** (CRAFT_LIMIT = 4/4/4/4/4; decyzja właścicielki: limit nie
   rośnie z epoką). Dotyczy 17 rodzajów z zakładki „Wytwórcy”. Do limitu liczą się place budowy i ruiny, a rozbiórka
   zwalnia miejsce.
2. **Odlewnia dział zostaje jedna na zamek** ([[ADR/0130-odlewnia-podwaja-zelazo|ADR 0130]]) i nie ma miejsc za złoto.
3. **Miejsca ponad limit za złoto jak w gospodarce:** najwyżej +4 na rodzaj, 300 / 800 / 1500 / 2500 zł, na stałe do
   końca sezonu. Ten sam przycisk i to samo okno w BuildPanel.
4. **Zamki, które już mają więcej wytwórców rodzaju, zostają bez zmian.** Nowego ponad limit nie postawią.
5. Liczby są **TYMCZASOWE** i liczy je też serwer.

## Rozważane opcje

- **Stałe 4 w każdej epoce** (wybrana): tak chciała właścicielka. Wytwórcy rosną ulepszaniem, a nie liczbą.
- **Limit rosnący jak gospodarka (4/6/8/10/12):** odrzucony przez właścicielkę.

## Konsekwencje

- Gra: płacący gracz kupuje najwyżej 8 kopii wytwórcy rodzaju. Towary rosną głównie z poziomów budynków.
- Serwer: migracja `20270203100000_producer_limits.sql` przepisuje `private.building_slot_kinds` i
  `private.building_count_limit`. Wyzwalacz zakupu, bilans złota i budżet złota korzystają z nich bez zmian.
  Nowych kolumn ani danych gracza nie ma.
- Starszy klient z piątym wytwórcą rodzaju dostaje `building_limit` i wczytuje zamek z serwera.
- Wiki: hasło wytwórcy mówi o stałym limicie i miejscach za złoto.

## Dotknięte notatki

- [[Balans]]: limit wytwórców w sekcji o limicie budynków.
- [[Ekonomia i złoto]]: miejsca ponad limit także dla wytwórców.
