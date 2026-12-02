# ADR 0059: Kapliczka w epoce I, Kaplica od poziomu 6 i morale załogi z wiary

- **Status:** przyjęty
- **Data:** 2026-12-02
- **Issue:** #391 (z #102; uzupełnia [[ADR/0011-budynki-epoki-ii-od-poziomu-6|ADR 0011]])

## Kontekst

Ustalenia z #102 i [[ADR/0011-budynki-epoki-ii-od-poziomu-6|ADR 0011]] dawały Kaplicy (U3 Wiara, epoka II) start
od poziomu 6 i +2/4/6/8/10 morale na II.1–II.5. W tickecie #391 właścicielka dopisała, że budynki wiary powinny być
już w epoce I. Kod nie ma limitu poziomu dla rodzaju budynku: budynek z epoki I ulepsza się dalej przez kolejne
epoki ([[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]]). U3 była w drzewku od #461 bez efektu.

## Decyzja

1. **Jeden rodzaj budynku z ewolucją** (`BuildingTypes.Kind.CHAPEL`, rodzaj 42): w epoce I (poziomy 1–5) to
   **Kapliczka**, od poziomu 6 (II.1) murowana **Kaplica**. Rozmiar **1×1** w obu epokach, w zakładce Wojsko.
2. Kapliczkę odblokowuje **U1 Wiec grodowy**. Przebudowa na poziom 6 wymaga **U3 Wiara**
   (`BuildConfig.level_techs`) i, jak każdy budynek, Dworu w epoce II.
3. **Morale załogi na start bitwy:** budynek +1 za poziom narastająco (Kapliczka +1…+5, Kaplica +6…+10, najwyżej
   +10, także w epoce III). U3 daje osobno +10, U1 jak dotąd +5. Liczy się **jedna** Kapliczka albo Kaplica,
   na najwyższym ukończonym poziomie (plac budowy nic nie daje). Liczby zastępują +2/4/6/8/10 z #102.
4. Premia działa **tylko dla załogi**, raz na start bitwy: obrona przed falą PvE i obrona w PvP (także podgląd bitwy).
   Zniszczenie budynku w trakcie bitwy nie zabiera morale. Nie działa przy ataku na cudzy zamek. Ruiny po ataku PvP
   (`Ruins`) nie zmieniają premii, bo bitwa na serwerze idzie na kopii zamku bez ruin.
5. Koszt poziomu 1: **60 Dr, 40 Ka, 10 Ży**, czas **40 s**; dalej krzywa
   [[ADR/0009-model-balansu-epok-ciagla-krzywa|ADR 0009]] (Kaplica II.1: 510 / 340 / 85, 40 s × 130 ≈ 1 h 27 min).
   Czas jak budynki, nie jak umocnienia.
6. Grafika z kodu (`AgeIiBuildingArt`): Kapliczka to drewniany słup z daszkiem i figurką, Kaplica murowana nawa
   z krzyżem i drzwiami w ścianie szczytowej; po 5 wariantów poziomu i 4 stany zniszczeń (Kaplica w gruzie z kamienia).
7. Serwer (migracja `20261202180000_chapel.sql`): koszt, czas, U1 dla nowej Kapliczki i U3 dla nowego poziomu 6+
   (w zabudowie albo w kolejce) w `private.locked_new_building` (kod `building_locked`). Morale liczy powtórka bitwy
   z zamku i badań obrońcy, jak U1. Bez flagi w panelu admina.

Liczby (morale, koszt, czas) są tymczasowe.

## Rozważane opcje

- **Jeden budynek z ewolucją** (wybrana): bez nowego limitu poziomów, morale rośnie płynnie z poziomem.
- **Dwa osobne budynki** (Kapliczka tylko I.1–I.5 i Kaplica II.1–II.5, premie sumowane): odrzucona. Wymaga limitu
  poziomu dla rodzaju i daje dwa budynki robiące to samo.
- **Brak budynku w epoce I** (jak w ADR 0011): odrzucona, bo właścicielka chce wiary już w epoce I.

## Konsekwencje

- Kaplica nie startuje od poziomu 6 (zmiana względem ADR 0011, pkt 1 dla Kaplicy): stoi od poziomu 1 jako Kapliczka.
- Morale załogi z badań i budynku może dojść do +25 (U1 + U3 + Kaplica II.5), z Ukochanym władcą więcej; start 70
  daje wtedy ponad próg 80 (+10% obrażeń). Balans do sprawdzenia w grze.
- Wydanie dostaje nowy `sim_version` ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]), bo zmienia się morale na start
  bitwy. Migrację wgrywa się przed wydaniem klienta, za zgodą właścicielki.
- Bez nowych danych o graczu; nowy rodzaj budynku w zapisie zamku.
- Poza zakresem: Cyrulik (III), perk Pobożny, Kaplica jako budynek badań gałęzi Użyteczne.

## Dotknięte notatki

- [[Budynki/Załoga i administracja]]: wiersz Kapliczka / Kaplica.
- [[Drzewko technologiczne]]: U1 i U3 z efektem i linkiem do ADR.
- [[Stan prac]]: wpis z 02.12.2026.
