# ADR 0189: Cyrulik i Zielarnia: leczenie w bitwie

- **Status:** przyjęty
- **Data:** 2026-12-18
- **Issue:** #470

## Kontekst

Plan epoki III ma Cyrulika („leczy 3 HP/s jednostki w promieniu 2”) i Zielarnię, a technologia U13 była w drzewku bez
efektu (#461). Leczenie po bitwie ma już U2 ([[ADR/0058-ranni-po-bitwie-zielarstwo|ADR 0058]]). W bitwie leczyło dotąd
tylko kilka perków władcy. Ustalenia z właścicielką: 18.12.2026 w
[#470](https://github.com/shivetay/castle_defender/issues/470#issuecomment-7840309225).

## Decyzja

1. **Leczenie tylko w trakcie bitwy.** Co sekundę każdy Cyrulik leczy jedną jednostkę swojej strony w promieniu 2 kratek:
   najciężej ranną w procentach pełnej wytrzymałości, o 3, najwyżej do pełna. Jedną jednostkę leczy naraz najwyżej jeden
   Cyrulik, więc tłum Cyrulików nie daje jednej jednostce więcej niż 3 na sekundę. Powrót rannych po bitwie zostaje
   przy U2.
2. **Kogo nie leczy:** siebie, innych Cyrulików, machin, dział i wozów. Nie wskrzesza. Cyrulik w odwrocie nie leczy.
3. **Zachowanie:** działa w ataku i w obronie, nie atakuje. Idzie za najbliższym własnym walczącym oddziałem, a w nim
   najpierw do rannych. W ataku plan daje mu tylko chwilę startu, obrońca z zadaniem wykonuje zadanie. Wróg może go zabić.
   Nie liczy się jako walczący, więc gdy zostaną sami Cyrulicy, bitwa się kończy.
4. **Jednostka:** klasa specjalna, epoka III, 40 wytrzymałości, atak 0, zasięg 2, szybkość 3, udźwig 5, utrzymanie
   2 żywności na godzinę. Koszt 15 żywności, 2 zioła i 1 opatrunek, szkolenie 60 s.
5. **Kaplica szkoli, Kapliczka nie.** To jeden rodzaj budynku ([[ADR/0059-kapliczka-i-kaplica-morale-zalogi|ADR 0059]]),
   więc jednostka ma najniższy poziom budynku (`UnitTypes.MIN_BUILDING_LEVEL`): 6, czyli II.1.
6. **Zielarnia:** budynek 2×2 od poziomu 11 po U13, koszt bazowy 80/40/20 bez złota, czas bazowy 50 s, limit jak inni
   wytwórcy. Robi **Zioła** z 2 żywności i **Opatrunki** z 2 lnu, po 8/9/10/11/12 na godzinę na III.1–III.5, bez złota
   ([[ADR/0033-wytworcy-nie-zuzywaja-zlota|ADR 0033]]).
7. Wszystkie liczby są **tymczasowe** ([[Balans]]). Treść wchodzi bez flagi z panelu admina.

## Rozważane opcje

- **Jeden ranny na Cyrulika, jeden Cyrulik na rannego** (wybrana): efekt łatwo pokazać i ograniczyć.
- **Leczenie wszystkich w promieniu**: odrzucone, bo w ciasnej bitwie jeden Cyrulik dawałby kilkadziesiąt punktów
  na sekundę.
- **Sumowanie Cyrulików na jednej jednostce**: odrzucone, bo przy kilku ciężkich jednostkach obrażenia przestałyby
  wystarczać do ich zabicia.
- **Powrót rannych po bitwie od Cyrulika**: odrzucony, bo robi to U2, a dwa źródła dublowałyby rachunek strat serwera.
- **Osobny rodzaj budynku dla Kaplicy**: odrzucony, bo zmieniałby zapisy graczy z Kapliczką.

## Konsekwencje

- **Gra:** len ma drugiego odbiorcę obok liny i cięciw. Oddziały z Cyrulikiem dłużej trzymają pod słabym ostrzałem.
- **Kod:** `Unit.BARBER_SURGEON` (43), `Kind.HERBALIST` (57), towary `HERBS` (42) i `DRESSING` (43),
  `Battle._healers_act`. Leczenie liczy symulacja na liczbach całkowitych, w stałej kolejności jednostek i bez losowości.
- **Serwer:** migracja `20270309100000_barber_surgeon.sql` zna koszty, przepisy, wymagania i poziom Kaplicy. Musi wejść
  przed wydaniem gry, bo bez niej serwer odrzuca zapis z 44 towarami. Zapis starszego klienta z 42 towarami przechodzi.
- **Siła zamku:** Cyrulik nie ma ataku, więc nie dodaje siły obrony pokazywanej w PvP.
- **Bitwa:** nowy `sim_version` ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]); pack weryfikacji przed APK.
- **Dane graczy:** bez nowych pól; dochodzą dwie pozycje w zapasie towarów.
- **Epoka VI** (PR #1179) przy wciąganiu `main` musi przenumerować swoje jednostki, budynki i towary, bo te numery są
  już zajęte.

## Dotknięte notatki

- [[Jednostki]], [[Klasy jednostek i produkcja]], [[Budynki/Gospodarka]], [[Budynki/Załoga i administracja]],
  [[Drzewko technologiczne]]: Cyrulik, Zielarnia i efekt U13.
- [[Otwarte pytania]]: wpis w „Ustalone”.
