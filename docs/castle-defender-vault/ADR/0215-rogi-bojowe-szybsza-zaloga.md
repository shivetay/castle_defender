# ADR 0215: Rogi bojowe (U4): szybszy ruch załogi zamiast krótszej reakcji

- **Status:** przyjęty
- **Data:** 2026-12-22
- **Issue:** #1250

## Kontekst

[[Drzewko technologiczne]] opisywało U4 jako „zadania obrony reagują 20% szybciej”. W bitwie nie ma opóźnienia reakcji:
Rezerwa rusza w tym samym kroku, w którym pojawia się zagrożenie, a Wypad od razu, gdy wróg stanie pod bramą. Nie było
więc czego skracać.

## Decyzja

1. U4 (Użyteczne, epoka II, wymaga U1) daje załodze **+20% szybkości** (TYMCZASOWE), gdy wykonuje Rezerwę, Wypad konnicy,
   Na machiny, Odwrót do donżonu albo Gaszenie pożarów.
2. Odwrót przyspiesza dopiero od sygnału do odwrotu, a Gaszenie, gdy przy Studni płonie budynek. Wcześniej oddział trzyma
   posterunek i chodzi zwykłym krokiem. Wycofany oddział nie jest szybszy.
3. Pozostałe zadania, zasięg i obrażenia się nie zmieniają. W ataku U4 nie działa.
4. Koszt i czas ze wzoru ([[ADR/0125-koszt-i-czas-badan-z-miejsca-w-drzewku|ADR 0125]]), bez złota i bez ★.

## Rozważane opcje

- **Szybszy ruch przy pięciu zadaniach** (wybrana): działa od epoki II i nikogo nie osłabia.
- **Tylko Rezerwa i Odwrót**: odrzucone, oba zadania są dopiero od epoki III.
- **Opóźnienie reakcji dla wszystkich, które U4 skraca**: odrzucone, osłabiałoby obronę graczy bez U4.

## Konsekwencje

- Bitwa się zmienia, więc wydanie potrzebuje nowego `sim_version` i packa weryfikacji.
- Serwer dostaje tylko wpis w drzewku i koszt: migracja `*_battle_horns.sql`, przed wydaniem gry.
- Od U4 zależy U6 Drugi plac budowy (osobny PR).

## Dotknięte notatki

- [[Drzewko technologiczne]]: U4.
- [[Manewry i zadania]]: zdanie pod tabelą zadań obrony.
