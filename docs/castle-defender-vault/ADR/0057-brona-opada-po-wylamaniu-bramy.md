# ADR 0057: O7 Brona: po wyłamaniu Bramy z broną opada brona

- **Status:** przyjęty
- **Data:** 2026-12-02
- **Issue:** #443 (#103 PR 3 z 9)

## Kontekst

O7 Brona i most zwodzony jest w drzewku od #442 (epoka III, po O6) z opisem „nowa brama, zamyka się podczas ataku
(efekt wkrótce)”, ale bitwa go nie zna ([[ADR/0026-budynki-epoki-iii-kamien-od-poziomu-11|ADR 0026]], decyzja 1: efekt
w osobnym PR). W bitwie brama i tak jest zawsze zamknięta dla atakujących: Taran bije tylko bramy, a przez własną bramę
przejeżdża tylko konnica obrońcy (Wypad, Konnica w polu). Brama z broną (Brama od poziomu 11) jest drewniana, więc
płonie, i da się ją naprawiać. Wywiad z właścicielką: 2.12.2026 w #443.

## Decyzja

1. **Brona opada raz.** Gdy Brama z broną obrońcy z O7 pierwszy raz w bitwie spada do 0 HP (od ciosu, ognia albo
   machiny), nie pada, tylko opada brona i brama wraca z **50%** swojego max HP
   (`BattleConfig.O7_PORTCULLIS_HP_PERCENT`, tymczasowe). Drugi upadek burzy bramę jak dotąd.
2. **Tylko od poziomu 11** (`BattleConfig.O7_MIN_GATE_LEVEL`). Niższa brama nie ma brony, więc pada od razu.
3. **Ogień gaśnie**, gdy brona opada. Bramę można potem podpalić znowu.
4. **Konnica obrońcy dalej wyjeżdża** przez bramę z opuszczoną broną. Samo opadnięcie brony nie wyzwala Wypadu
   (rusza on, gdy brama naprawdę padnie albo wróg podejdzie pod bramę).
5. **Naprawa** podnosi HP bramy z opuszczoną broną do pełnego max HP, bez wyjątku.
6. **Rysunek:** w bitwie brama z opuszczoną broną ma w przejeździe żelazną kratę (`BattleView.draw_portcullis`,
   w każdym stanie zniszczeń). Most zwodzony zostaje ozdobą rysunku bramy od poziomu 13, bez mechaniki.

## Rozważane opcje

- **Brona opada po wyłamaniu** (wybrana): zdarzenie w bitwie, które widać, i drugi etap dla taranu.
- **Stała premia HP bramy, jak O2 dla palisady**: odrzucona, bo nic się nie dzieje w bitwie i nie ma czego narysować.
- **Most podniesiony przez N sekund od podejścia wroga** (taran nie bije bramy): odrzucona, bo wymaga nowego stanu
  drogi taranu i licznika czasu, a efekt jest podobny.

## Konsekwencje

- **Gra:** w epoce III wyłamanie bramy kosztuje atakującego półtora raza więcej HP bramy. Liczby są tymczasowe.
- **Kod:** `Battle.Structure.portcullis`, `Battle._drop_portcullis` wołane z `_destroy`, O7 w `battle_tech_codes`.
  Suma kontrolna miesza stan brony tylko po jej opadnięciu, więc stare sumy się nie zmieniają.
- **Serwer i dane graczy:** bez migracji (serwer zna O7 od `defense_techs_age_three`) i bez nowych pól o graczu.
  Zmiana bitwy wchodzi z nowym `sim_version` ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]), a pack
  weryfikacji musi być na serwerze przed APK.

## Dotknięte notatki

- [[Budynki/Obrona]]: efekt Bramy z broną.
- [[Drzewko technologiczne]]: opis O7.
- [[Otwarte pytania]]: wpis w „Ustalone”.
