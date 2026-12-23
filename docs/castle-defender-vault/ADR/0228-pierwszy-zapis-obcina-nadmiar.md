# ADR 0228: Pierwszy zapis zamku obcina nadmiar surowców

- **Status:** przyjęty
- **Data:** 2026-12-23
- **Issue:** #1336

## Kontekst

Przy założeniu zamku serwer dopuszcza zapas startowy i produkcję od założenia konta plus 6 godzin. Zamek z większym
zapasem odrzucał w całości (`economy_too_fast`), więc nowy gracz zostawał bez zamku na serwerze: bez ataków, poczty
i nagród. W logach produkcji były cztery takie odmowy w dwa dni. Najpewniej to gra bez sieci przed pierwszym połączeniem.

## Decyzja

- **Tylko przy założeniu zamku (INSERT)** serwer obcina nadmiar drewna, kamienia, żywności i złota do limitu i przyjmuje
  resztę zamku. Limit się nie zmienia.
- **Różnica wraca w `loot_applied`** jako strata, więc telefon odejmuje ją z zapasów. Gra pisze „Nadmiar przepadł”.
- **Odmowa zostaje**, gdy nie wystarcza obciąć zapasów, bo zamek kosztował więcej, niż gracz mógł mieć.
- Każde obcięcie idzie do logu serwera (`first_save_trimmed`), bez id gracza.
- Kolejne zapisy i pozostałe kontrole pierwszego zapisu (budynki, armia, badania, towary) działają jak dotąd.

To świadomy wyjątek od zasady ze skilla `pvp-anti-cheat`, że nierealny stan się odrzuca, a nie naprawia: gracz nie dostaje
nic ponad to, co i tak mógł zgłosić, a zmiana jest w logu i w odpowiedzi dla gry.

## Rozważane opcje

- **Obcięcie na serwerze** (wybrane): działa też w wydanych wersjach gry, bo te już stosują ujemne `loot_applied`.
- **Większy limit czasu gry bez sieci:** odrzucone. Każdy mógłby zacząć z pełnym magazynem.
- **Obcięcie w grze przed zapisem:** odrzucone. Wymaga wydania, a telefon musiałby powtarzać bilans serwera.

## Konsekwencje

- Gracz, któremu serwer odmówił wcześniej, dostanie zamek przy następnym uruchomieniu gry, jeśli problemem były tylko
  surowce.
- Wydana gra (0.29.0) pokaże obcięcie jako „Straty z najazdu”. Właściwy tekst przyjdzie z następnym wydaniem.

## Dotknięte notatki

- [[Serwer]]: tabela pułapek.
- [[ADR/README|ADR]]: wiersz 0228.
