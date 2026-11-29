# ADR 0025: Budynki epoki III w 9 PR-ach, kamień od poziomu 11

- **Status:** przyjęty
- **Data:** 2026-11-29
- **Issue:** #103 (budynki epoki III), #38

## Kontekst

Szkielet epoki III (#104, [[ADR/0022-epoka-iii-szkielet-i-przejscie|ADR 0022]]) dał poziomy 11–15, przejście
II → III i paletę `AGE_III`. Od poziomu 11 Palisada, Wieża, Brama i Wieża grodowa miały zmienić nazwę i rysunek
(ta sama budowla, bez przebudowy), ale w kodzie zostały przy rysunku epoki II z proporcem epoki III.
Zakres #103 to kamienne rysunki, mechaniki O6–O10, trzy nowe budynki (Baszta okrągła, Fosa wodna, Machikuły),
Pałac kasztelana, Fałszywe stanowiska i efekt G7. To za dużo na jeden PR. W kodzie nie ma jeszcze żadnej
technologii epoki III, wież oblężniczych ani kuszników (#93, #105).

W [[Drzewko technologiczne|drzewku]] O6 Blanki „odblokowuje mur kurtynowy”, a ADR 0022 mówi, że Palisada
staje się Murem kurtynowym na poziomie 11 bez technologii. Bitwa liczy premię topora i ogień według
`BuildingTypes.is_wooden(kind)`, czyli tylko według rodzaju, bez poziomu. Wywiad z właścicielką: 29.11.2026 w #103.

## Decyzja

1. **#103 idzie w 9 PR-ach, w tej kolejności:**
   1. kamienny wygląd i nazwy od poziomu 11;
   2. technologie Obrony epoki III (O5–O10) w drzewku i efekt O6;
   3. O7 Brona;
   4. O8 Baszta okrągła;
   5. O9 Machikuły;
   6. O10 Fosa wodna;
   7. Pałac kasztelana;
   8. S6 Fałszywe stanowiska;
   9. G7 Prawo targowe.

   Issue zamyka dopiero ostatni PR. Pytania o mechanikę każdego z PR-ów 3–9 idą przed tym PR-em.
2. **Nazwa i rysunek zależą tylko od poziomu** (jak w ADR 0022). Od poziomu 11 Palisada to **Mur kurtynowy**
   („Mur”), Wieża to **Baszta czworoboczna** („Baszta”), Brama to **Brama z broną** („Brama”), a Wieża grodowa
   to **Donżon**. Wał ziemny i Fosa sucha zostają przy swoich nazwach. O6 Blanki nie odblokowuje Muru
   kurtynowego. Daje tylko strzelcom na murze −25% obrażeń (PR 2).
3. **Kamienne rysunki (PR 1)** z palety `AGE_III` (wapień, dachówka, ciemne drewno), na każdym z 5 poziomów
   11–15 inne, w 4 stanach zniszczeń, z gruzem z wapienia. Dotyczy Muru kurtynowego, Baszty czworobocznej,
   Bramy z broną, Donżonu, Wału i Fosy suchej. Mur kurtynowy jest gruby jak wał (4 px), a autotiling łączy
   go z wałem tak jak palisadę. Pozostałe budynki zostają przy rysunku epoki II z proporcem epoki III.
4. **Kamień nie jest drewnem.** Od poziomu 11 Mur kurtynowy, Baszta czworoboczna i Donżon są z kamienia
   (`BuildingTypes.is_wooden_at`), tak samo jak zawsze Wał i Fosa. Topór nie ma przeciw nim premii ×1,5
   ani premii A1, Podpalacz ich nie podpala, a ogień na nie nie przechodzi. **Brama z broną zostaje drewniana**,
   bo jej wrota są z drewna, i dalej da się ją podpalić.
5. **PR 1 nie ma migracji.** Serwer nie liczy drewna. Powtórka bitwy na serwerze to ten sam kod GDScript,
   więc zmianę przenosi nowy `sim_version` z wydania
   ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]). Przed APK trzeba wgrać pack weryfikacji i wpis
   w `private.sim_versions`, jak przy #104.

## Rozważane opcje

- **9 PR-ów po jednym budynku albo mechanice** (wybrana): każdy krok da się sprawdzić i wdrożyć osobno,
  a pytania o mechanikę padają, gdy jest już kod, na którym się opierają.
- **Jeden PR na cały #103**: odrzucona, zbyt duży zakres na jeden przegląd i jedno wdrożenie.
- **Mur kurtynowy dopiero po O6** (Palisada nie wejdzie na poziom 11 bez O6): odrzucona, bo łamie zasadę
  z ADR 0022 „nazwa i rysunek od poziomu” i blokuje rozbudowę murów technologią.
- **Siła kamienia tylko z `LEVEL_HP_PERCENT`, bez zmiany drewna**: odrzucona. Mur z kamienia, który płonie
  i pęka od topora, przeczy rysunkowi.
- **Brama z broną też z kamienia**: odrzucona. Wrota są drewniane i brama zostaje słabym punktem murów.

## Konsekwencje

- **Gra:** w epoce III Podpalenie i toporników przeciw murom zastępują inne środki (taran w bramę, później
  machiny z #105). Palisada, Wieża i Wieża grodowa do poziomu 10 płoną jak dotąd.
- **Kod:** `BuildingTypes.name_of` i `short_name_of` biorą poziom, a `is_wooden_at` zastępuje `is_wooden`
  w bitwie (`Battle.structure_damage`, ogień, Podpalenie). Nowy `AgeIiiBuildingArt` ma rysunki, a
  `BuildingTextures.art_level` ma teksturę na każdy poziom tych budowli.
- **Donżon gracza:** donżon gracza stoi na poziomie 1 i nie rośnie z Dworem, więc nazwę i rysunek Donżonu
  widać dziś tylko na zamkach z donżonem od poziomu 11 (boty epoki III, #433). To, czy donżon gracza ma
  rosnąć z Dworem, jest otwartym pytaniem (zapisanym w [[Otwarte pytania]]).
- **Serwer i dane graczy:** bez migracji, bez nowych pól o graczu. Nowy `sim_version` jak wyżej.
- **Dalej:** PR 2 (technologie O5–O10 i O6), potem kolejne PR-y z decyzji 1.

## Dotknięte notatki

- [[Budynki/Obrona]]: kamień od poziomu 11, Brama z broną drewniana, kolejność PR-ów #103.
- [[Drzewko technologiczne]]: O6 bez „odblokowuje mur kurtynowy”.
- [[Otwarte pytania]]: wpis w „Ustalone” i pytanie o poziom donżonu gracza.
