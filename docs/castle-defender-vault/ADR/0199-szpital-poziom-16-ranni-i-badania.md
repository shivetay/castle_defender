# ADR 0199: Szpital od poziomu 16: 30% rannych i budynek badań Użytecznych

- **Status:** przyjęty
- **Data:** 2026-12-21
- **Issue:** #617

## Kontekst

[[ADR/0194-szpital-i-namiot-medyka|ADR 0194]] przeniósł Szpital (U7) do epoki III i dał mu namiot medyka, a 30% rannych
zostawił na epokę IV w #617. Dziś procent rannych daje tylko U2 Zielarstwo (10%,
[[ADR/0058-ranni-po-bitwie-zielarstwo|ADR 0058]]), a namiot po wygranej dodaje 15 punktów. Notatka
[[Drzewko technologiczne]] mówi, że gałąź Użyteczne od epoki IV bada Szpital, ale w `ResearchConfig.BRANCH_BUILDINGS`
tego wpisu nie było. Ustalenia z właścicielką: 21.12.2026 w
[#617](https://github.com/shivetay/castle_defender/issues/617#issuecomment-7905253223).

## Decyzja

1. **30% rannych** daje gotowy Szpital na poziomie budynku co najmniej 16 (epoka IV). Plac budowy (poziom 0) nie leczy,
   a rozbudowa podnosi poziom dopiero po zakończeniu. Sam poziom Dworu nie wystarcza.
2. Procent ze Szpitala liczy się jak technologia: **najwyższy** z U2 (10%) i Szpitala (30%), bez sumowania.
3. **Namiot medyka** po wygranej dalej dodaje 15 punktów: ze Szpitalem 16 wraca 45%.
4. Zakres jak U2: po ataku (liczy serwer) i po obronie przed falą (telefon). Obrońca w PvP bez zmian.
5. **Serwer** liczy procent w `private.wounded_percent` z kopii zamku na serwerze przy starcie ataku. Telefon procentu
   nie podaje. Symulacja się nie zmienia, więc `sim_version` i pack weryfikacji zostają.
6. **Szpital to budynek badań gałęzi Użyteczne od epoki IV.** Dziś w tej gałęzi nie ma technologii z epoki IV ani
   wyższej, więc wpis zadziała przy pierwszej takiej (np. U11). Brak Kaplicy od epoki II to osobne issue.
7. Bez nowej grafiki. Liczby są **tymczasowe** ([[Balans]]). Treść wchodzi bez flagi z panelu admina.

## Rozważane opcje

- **Poziom samego Szpitala ≥16** (wybrana): gracz widzi nagrodę za rozbudowę konkretnego budynku, a serwer ma ją
  w zapisie zamku.
- **Poziom Dworu ≥16 i dowolny Szpital**: odrzucone, bo Szpital poziomu 11 dawałby nagrodę epoki IV bez rozbudowy.
- **Sumowanie z U2 (40%)**: odrzucone, bo ADR 0058 mówi „najwyższy, bez sumowania”, a U11 ma dać 50%.
- **Namiot bez premii przy Szpitalu 16**: odrzucone, bo namiot w epoce IV straciłby sens.

## Konsekwencje

- **Gra:** w epoce IV opłaca się rozbudować Szpital. Po wygranym ataku z namiotem wraca do 45% poległych.
- **Kod:** `RecruitmentConfig.HOSPITAL_WOUNDED_LEVEL` (16) i `HOSPITAL_WOUNDED_PERCENT` (30). `Research.wounded_percent`
  i `attack_wounded_percent` biorą siatkę zamku. Wpis `[3, HOSPITAL]` w `ResearchConfig.BRANCH_BUILDINGS`.
- **Serwer:** migracja `*_hospital_wounded.sql` nadpisuje `private.wounded_percent`. Szpitala ponad poziomem Dworu zapis
  zamku nie przyjmie (`building_over_manor`). Starszy klient liczy bez Szpitala, ale straty rozlicza serwer.
- **Dane graczy:** bez nowych pól.

## Dotknięte notatki

- [[Budynki/Załoga i administracja]]: Szpital od poziomu 16 daje 30% rannych i bada Użyteczne od epoki IV.
- [[Drzewko technologiczne]]: opis U7.
- [[Otwarte pytania]]: wpis w „Ustalone”.
