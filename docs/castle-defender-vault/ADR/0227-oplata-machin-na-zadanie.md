# ADR 0227: Nieopłacone machiny można opłacić od razu

- **Status:** przyjęty
- **Data:** 2026-12-23
- **Issue:** #1327

## Kontekst

[[ADR/0146-utrzymanie-machin-odejmuje-serwer|ADR 0146]] nalicza utrzymanie machin raz na dobę, przy zapisie zamku.
Machina nieopłacona w ostatniej dobie stoi do opłacenia następnej. Gracz, który zdobył złoto po naliczeniu, dalej nie
mógł jej wysłać do ataku nawet przez 24 h, a gra pisała „brak złota”.

## Decyzja

- **Przycisk „Opłać”** z kosztem i ikoną złota stoi na Składzie wyprawy, pod listą oddziałów, tylko gdy są nieopłacone
  machiny. Jedno dotknięcie opłaca wszystkie.
- **Koszt:** jedna doba za nieopłacone sztuki, które zamek jeszcze ma (małe 1, duże 3), bez kary i bez starszych dób.
  W całości albo wcale.
- **Licznik doby się nie przesuwa.** Opłata dotyczy zaległej doby, więc następne naliczenie przychodzi o zwykłej porze.
- **Prośba idzie z zapisem zamku:** kolumna `castles.siege_pay` w tym samym UPDATE. Wyzwalacz `castles_siege_upkeep`
  sam liczy kwotę, odejmuje złoto drogą z ADR 0146 (`loot_applied`, `siege_upkeep_charged`, `siege_upkeep_paid`), czyści
  `siege_unpaid` i zawsze zeruje prośbę.
- Nieudany zapis kończy prośbę. Gra nie ponawia jej sama, więc złoto nie schodzi później bez wiedzy gracza.

## Rozważane opcje

- **Kolumna z prośbą w zapisie zamku** (wybrana): złoto i odblokowanie w jednej transakcji, z kontrolą rewizji.
- **Osobna funkcja RPC:** odrzucona. Zmiana wiersza zamku podbija rewizję, więc telefon dostałby konflikt przy następnym
  zapisie, a złoto na serwerze może być starsze niż na telefonie.
- **Samo odblokowanie, gdy gracz ma złoto:** odrzucone. Złoto schodziłoby bez decyzji gracza.

## Konsekwencje

- Gracz może zapisać kolumnę `siege_pay` tylko we własnym zamku. Nie podaje kwoty ani listy machin.
- Migracja musi być na serwerze przed wydaniem gry. Bez niej zapis z prośbą się nie udaje, a zwykłe zapisy działają.
- Symulacja bitwy się nie zmienia.

## Dotknięte notatki

- [[Ekonomia i złoto]]: wiersz „Utrzymanie machin”.
- [[ADR/0146-utrzymanie-machin-odejmuje-serwer|ADR 0146]]: uzupełnienie.
- [[ADR/README|ADR]]: wiersz 0227.
