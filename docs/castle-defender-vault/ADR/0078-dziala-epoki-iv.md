# ADR 0078: Działa epoki IV: Taraśnica, Kolubryna i Bombarda

- **Status:** przyjęty
- **Data:** 2026-12-04
- **Issue:** #626 (część #110)

## Kontekst

[[Jednostki]] daje epoce IV trzy działa z Prochowni: Taraśnicę (lekkie działo polowe), Kolubrynę (daleki ostrzał)
i Bombardę (kruszy wysokie mury), ze statystykami, ale bez zachowania w bitwie, kosztów i utrzymania. Tabela obrażeń
kul według materiału ([[ADR/0076-tabela-obrazen-kul|ADR 0076]]) czekała na te jednostki (`BattleConfig.BALL_UNITS`
było puste), a A14 Kule żeliwne działało w bitwie, ale nie było go w drzewku. Prochownia i proch weszły w #616
([[ADR/0077-prochownia-i-ogniomistrz|ADR 0077]]). Artyleria epok I–III działa według
[[ADR/0046-inzynieria-i-artyleria-epok-i-iii|ADR 0046]], a Wybicie wyłomu według
[[ADR/0049-manewry-oblezenia-epoki-iii|ADR 0049]]. Ustalenia z grillowania są w komentarzu w #626.

## Decyzja

- **Jednostki 33–35** (inżynieria, epoka IV, Prochownia): Taraśnica (90 HP, 30 obrażeń, zasięg 9, szybkość 2, A13),
  Kolubryna (120, 45, 13, 2, A14), Bombarda (200, 120, 10, 1, A13). Statystyki z notatki Jednostki.
- **Zachowanie w bitwie** (TYMCZASOWE):
  - Taraśnica strzela jak zwykły strzelec (jak Balista): najpierw jednostki w zasięgu, po drodze to, co zagradza drogę.
    Przeładowanie 3 s.
  - Kolubryna sama wybiera cele: najbliższy budynek w zasięgu (każdego rodzaju), a bez niego wroga w zasięgu.
    Przeładowanie 5 s.
  - Bombarda bije tylko mury, palisady i bramy, jak Trebusz, i nie strzela w jednostki. Przeładowanie 7 s.
  - Wszystkie trzy strzelają kulami: obrażenia budynkom liczy tabela materiałów z ADR 0076 (z A14 i O13).
  - Wybicie wyłomu wykonują też Kolubryna i Bombarda (Taraśnica nie). Fałszywy atak, jak cała artyleria, nie.
  - W obronie działa nie walczą (`NOT_IN_DEFENSE`), siła obrony 0, jak artyleria I–III.
- **Koszty i utrzymanie** (TYMCZASOWE): Taraśnica 60 drewna, 15 żelaza i 2 prochu; Kolubryna 80, 25 i 3; Bombarda 150,
  40 i 5. Utrzymanie 4, 6 i 8 żywności na godzinę, udźwig 0, szkolenie 120 s (jak Trebusz).
- **Utrzymanie w złocie** (ADR 0045): Taraśnica to mała machina (1 złota na dobę), Kolubryna i Bombarda duże (3).
  Naliczanie złota za machiny jeszcze nie działa; wejdzie dla wszystkich machin w #535.
- **Technologie:** A13 Bombardy (epoka IV, wymaga A12) daje Taraśnicę i Bombardę, A14 Kule żeliwne (epoka IV, wymaga
  A13) daje Kolubrynę i +30% kul przeciw kamieniowi (bitwa od ADR 0076). Koszt badań jak inne technologie epoki IV.
- **Serwer:** migracja `*_artillery_age_four.sql`: tabele jednostek (36 rodzajów), A13 i A14 w `private.tech_tree`,
  siła obrony 0. `private.plan_techs_problem` bez zmian, bo nie ma nowego manewru, a to, kto wykonuje Wybicie wyłomu,
  rozstrzyga symulacja. Bitwę liczy ten sam kod w weryfikatorze, więc wydanie potrzebuje nowego `sim_version`.
- Bez flagi w panelu admina.

## Rozważane opcje

- **Najpierw Prochownia (#616), działa na gałęzi od niej** (wybrane): działa od razu kosztują proch i szkolą się
  w Prochowni, bez tymczasowego budynku.
- **Działa bez Prochowni** (tymczasowo w Kuźni, bez prochu): odrzucone, bo #616 i tak przeniosłoby je i zmieniło koszt,
  a zapisy graczy z działami z Kuźni wymagałyby migracji.
- **Taraśnica tylko w jednostki** (jak Balista z przebiciem tarcz): odrzucone. Lekkie działo polowe bije też budynki
  na drodze, ale nie wybiera ich samo.
- **Kolubryna tylko w budynki**: odrzucone. „Daleki ostrzał” ma bić też jednostki, gdy nie ma budynku w zasięgu.

## Konsekwencje

- Pre-mortem z ADR 0076 (działa unieważniają obronę) zostaje: mitygacją jest O13 (mur obniżony, test z Bombardą
  w `tests/test_artillery_age_four.gd`) i działa obrońcy w basztach (#629).
- Liczby są TYMCZASOWE. Zmiana obrażeń, zasięgu albo przeładowania po pierwszych powtórkach wymaga nowego
  `sim_version`, a zmiana kosztów nowej migracji z tabelami jednostek.
- Testy: `tests/test_artillery_age_four.gd` i pgTAP `supabase/tests/database/artillery_age_four_test.sql`.

## Dotknięte notatki

- [[Jednostki]]: role i koszty dział, link do ADR.
- [[Drzewko technologiczne]]: A13 i A14 w drzewku od #626.
- [[Manewry i zadania]]: Wybicie wyłomu także dla Kolubryny i Bombardy.
- [[Balans]]: przeładowanie, koszty i utrzymanie dział.
- [[Otwarte pytania]]: ustalenie z #626 w sekcji „Ustalone”.
- [[ADR/README|ADR]]: wiersz 0078.
