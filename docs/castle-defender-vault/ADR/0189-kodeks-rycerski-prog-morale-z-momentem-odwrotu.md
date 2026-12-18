# ADR 0189: U5 Kodeks rycerski: próg morale załogi z momentem odwrotu

- **Status:** przyjęty
- **Data:** 2026-12-18
- **Issue:** #606 (z #38)

## Kontekst

[[Drzewko technologiczne]] daje U5 efekt „morale załogi nie spada poniżej 40”. Oddział wycofuje się sam dopiero przy morale
poniżej 30 (#98), więc twardy próg 40 usuwałby odwrót z powodu morale i każdy oddział załogi ginąłby do ostatniego
człowieka. Właścicielka chce progu 40, ale z momentem odwrotu: całe oddziały nie mają ginąć często (18.12.2026).

Oddział traci 80 morale rozłożone na cały skład. U5 wymaga U3 i U1, więc załoga startuje z 85 i bez U5 łamie się po
stracie ok. 70% ludzi.

## Decyzja

1. Morale oddziału załogi nie spada poniżej **40** (`BattleConfig.MORALE_U5_MIN`), **dopóki oddział nie straci 75% składu**
   (`MORALE_U5_LOSS_PERCENT`). Potem liczy się prawdziwe morale, więc resztka się wycofuje, gdy ma poniżej 30.
2. Prawdziwe morale liczy się przez całą bitwę bez progu. U5 nigdy nie skraca więc oporu: oddział z wysokim morale wycofuje
   się wtedy, kiedy wycofałby się bez niej.
3. U5 działa tylko dla załogi własnego zamku (fale PvE, obrona w PvP, podgląd bitwy), nie w ataku.
4. Z komendantem Kasztelanem (próg 50, [[ADR/0093-generalowie-epoki-iii-i-zwalnianie-generala|ADR 0093]]) liczy się wyższy
   próg, bez sumowania. Próg Kasztelana się nie zmienia, więc jego załoga dalej nie ucieka z powodu morale.
5. **G8 Trójpolówka:** +25% żywności, jeden poziom, dodawane do Żaren (G2) i Młyna.
6. Koszt i czas obu ze wzoru [[ADR/0125-koszt-i-czas-badan-z-miejsca-w-drzewku|ADR 0125]], bez złota i bez ★.

Liczba 75% jest tymczasowa (propozycja agenta, do sprawdzenia w grze).

## Rozważane opcje

- **Próg do straty 75% oddziału** (wybrana): zachowuje odwrót, a technologia wyrównuje kary na start (podatek, Starosta).
- **Twardy próg 40:** odrzucona, bo załoga nigdy by nie uciekła.
- **+10 morale na start zamiast progu:** odrzucona, bo powtarza U3 i przesuwa próg premii do obrażeń (80).

## Konsekwencje

- **Gra:** zysk z U5 jest mały przy pełnym morale (20 ludzi: odwrót po 15 zamiast po 14), a duży, gdy załoga ma kary
  (przy −20 na start odwrót po 15 zamiast po 9).
- **Kod:** `Battle.squad_morale` i `_code_holds`; `morale` trzyma prawdziwą wartość. Bez U5 przebieg bitwy się nie zmienia.
- **Serwer:** migracja `code_three_field`: drzewko, koszt, limit produkcji (`production_max`) i limit utrzymania armii
  (`food_production`) z G8. Wydanie dostaje nowy `sim_version` ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]),
  a pack weryfikacji musi być na serwerze przed APK. Bez nowych danych o graczu.
- G11, U7 i U8 (epoka IV) mają już swoje wymagania w grze.

## Dotknięte notatki

- [[Drzewko technologiczne]]: U5, G8 i G11.
- [[Otwarte pytania]]: wpis w „Ustalone”.
