# ADR 0037: Fosa wodna zatrzymuje Taran, piechota idzie wpław

- **Status:** przyjęty
- **Data:** 2026-11-30
- **Issue:** #446 (PR 6 z 9 w #103, [[ADR/0026-budynki-epoki-iii-kamien-od-poziomu-11|ADR 0026]])

## Kontekst

O10 Fosa wodna jest w drzewku od #442, ale nie miała budynku ani efektu. Według [[Budynki/Obrona]] Fosa wodna
„zatrzymuje wieże oblężnicze”, a tych jeszcze nie ma (#105). Fosa sucha (#35) to odcinek 1×1, przechodni,
nie do zburzenia, który spowalnia atakujących do 50% i z O3 rani kolcami
([[ADR/0013-premie-szkolenia-fosy-i-kopca-w-epoce-ii|ADR 0013]]). Taran jeździ osobną siatką dróg tylko do bram,
a konnica obrońcy (wypad i konnica w polu) korzysta z tej samej siatki, żeby własne bramy były dla niej
przejściem. Woda w terenie jest w bitwie nieprzechodnia. Wywiad z właścicielką: 30.11.2026 w #446.

## Decyzja

1. **Fosa wodna to nowy rodzaj** `WATER_MOAT` (39), odcinek 1×1 w Umocnieniach. Stawia się ją od razu na poziomie 11
   (III.1, `BuildConfig.FIRST_AGE`), ulepsza do 15 i wymaga O10. Stoi wszędzie, bez warunku „przy wodzie”.
   Nie zastępuje Fosy suchej: gracz rozbiera suchą i stawia wodną.
2. **Taran atakującego nie przejedzie fosy wodnej.** Jej kratka jest nieprzechodnia na jego siatce dróg. Gdy fosa
   odcina wszystkie bramy, Taran stoi, tak jak bez bram. Wieże oblężnicze z #105 dostaną tę samą regułę.
3. **Pozostali atakujący idą po fosie wodnej wpław**, z prędkością 25% (`BattleConfig.WATER_MOAT_SPEED_PERCENT`).
   Fosa sucha dalej daje 50%. Fosa wodna nie rani, a kolce O3 działają tylko w suchej.
4. **Obrońca przechodzi własną fosę wodną bez spowolnienia**, także konnica w wypadzie i w polu (osobna siatka dróg
   konnicy obrońcy z kratką fosy wolną).
5. **Poziom zmienia tylko rysunek i koszt** (od #1271 także premię strzał i kul, [[ADR/0195-premia-fosy-zalewowej-za-poziom|ADR 0195]]). Spowolnienie jest stałe. Rysunek z palety (woda i wapień), z kamienną
   skarpą od strony, z której nie ma sąsiedniej fosy (maska N/E/S/W jak u murów; łączy się z fosą wodną i suchą),
   inny na każdym z 5 poziomów i w 4 stanach.
6. **Koszt bazowy** (tymczasowy) to 10 drewna, 20 kamienia i 15 żywności, czas 10 s. Fosa wodna liczy czas jak
   umocnienia (`FORT_KINDS`). III.1 = 320/640/480.
7. **Jak Fosa sucha:** nie da się jej zburzyć, jest z kamienia, nie przyklejają się do niej budynki
   i nie rzuca cienia. Nie liczy się do Siły celu PvP ani do szczelności pierścienia.
8. **Serwer:** migracja `*_water_moat.sql` dopisuje rodzaj 39 do `build_cost`, `build_time_ms`, `locked_new_building`,
   `build_paid` i `build_need_ms` (od poziomu 11) i odrzuca go na poziomach 1–10 (`bad_building`).
   Wydanie ma nowy `sim_version` ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]). Bez flagi.

## Rozważane opcje

- **Blokuje Taran, reszta wpław** (wybrana): fosa wodna od razu robi to, co ma robić z machinami, a wieże
  oblężnicze z #105 dziedziczą regułę bez nowej decyzji.
- **Tylko mocniejsze spowolnienie**: odrzucona, bo fosa wodna byłaby droższą fosą suchą bez własnej roli.
- **Rani (jak kolce)**: odrzucona, bo rani już sucha fosa z O3, a woda nie tnie.
- **Tylko przy wodzie albo rzece** (jak Rybak i Młyn): odrzucona, bo pierścienia odcinków 1×1 nie da się wtedy
  zbudować na większości map.
- **„Zalej wodą” na Fosie suchej**: odrzucona. Wymaga nowej akcji w UI, a osobny rodzaj działa z istniejącą budową.
- **Fosa blokuje też konnicę obrońcy**: odrzucona, bo zamknęłaby Wypad za własną bramą.

## Konsekwencje

- **Gra:** zamek epoki III opasany fosą wodną odcina Taran od bram. Bramę trzeba zdobyć piechotą (wpław, 4× wolniej
  na fosie) albo drabinami. O7 Brona z mostem zwodzonym (#443) zdecyduje, czy most daje Taranowi przejazd.
- **Kod:** `BuildingTypes.is_passable` obejmuje obie fosy, a `has_mask` mury i fosę wodną. Bitwa ma osobną siatkę dróg konnicy
  obrońcy, bo siatka Taranu blokuje fosę wodną.
- **Serwer i dane graczy:** bez nowych pól o graczu. Migrację wgrywa się przed wydaniem klienta (nowy klient zapisuje
  rodzaj 39, który stary serwer odrzuca: `bad_building`). Starszy klient po migracji działa dalej.
- **Dalej:** liczba spowolnienia dla poziomu może przyjść przy balansie epoki III.

## Dotknięte notatki

- [[Budynki/Obrona]]: Fosa wodna w tabeli.
- [[Drzewko technologiczne]]: O10 z efektem.
