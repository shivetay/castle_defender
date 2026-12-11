# ADR 0137: Bastion: pięciokąt 2×2 z grotem w 8 stron, kurtyna tylko od szyi

- **Status:** przyjęty
- **Data:** 2026-12-11
- **Issue:** #959

## Kontekst

Epoka V ([[ADR/0126-epoka-v-szkielet-i-przejscie|ADR 0126]]) ma w drzewku O14 Szkoła włoska („bastiony w epoce V”) i O17 Krzyżowy ogień
(„bastiony +25% obrażeń, brak martwych pól”, dotąd „efekt wkrótce”), a w [[Budynki/Obrona|Obronie]] wiersz Bastion bez
budynku w grze. Kurtyna ziemna z okładziną ([[ADR/0129-kurtyna-ziemna-w-tabeli-kul|ADR 0129]]) jest już murem epoki V.
Bastion historycznie to pięciokątne dzieło wysunięte z narożnika kurtyny: czoła i barki na zewnątrz, otwarta szyja do środka
twierdzy. Budynki w grze są prostokątami kratek, a obrót znał dotąd tylko 3×2 → 2×3 (#368, PR #1003). Właścicielka
zatwierdziła makietę (11.12.2026).

## Decyzja

- **Budynek.** Bastion (`BuildingTypes.Kind.BASTION = 52`, na końcu rodzajów) zajmuje 2×2 kratki, stoi od poziomu 21
  (V.1, `FIRST_AGE = 4`) po O14 i ulepsza się do 25. Jest basztą w linii muru (`is_tower`): strzela strzałami, kotwiczy
  pierścień, zastępuje odcinki muru pod sobą. Baszta okrągła zostaje na pasku budowy; rondel nie przebudowuje się w Bastion.
- **Grot.** Bastion ma kierunek grotu: jedną z 8 stron, zgodnie z ruchem wskazówek zegara od północy
  (`BuildingTypes.Facing`: N=0, NE=1, E=2, SE=3, S=4, SW=5, W=6, NW=7). Przy stawianiu ten sam przycisk orientacji co
  przy 3×2 (#368) obraca grot o 45°; przed pierwszym obrotem grot patrzy od Dworu (najbliższa z 8 stron od środka Dworu do
  środka Bastionu, bez Dworu na Pd). Podgląd pokazuje półprzezroczysty Bastion z grotem. Grot trafia do zapisu jako ósme
  pole wpisu budynku `[id, rodzaj, poziom, x, y, 2, 2, grot]` i do układu na serwerze; ulepszenie go zachowuje.
- **Szyja.** Kurtyna (i każdy odcinek, który łączy się z basztą) łączy się z Bastionem tylko przez boki kratek szyi:
  kratek po przeciwnej stronie środka niż grot, i tylko przez boki, które nie patrzą w stronę grotu
  (`BuildingTypes.gorge_joins`). Grot na Pd: górny rząd od Zach, Pn i Wsch; grot narożny na Pd-Wsch: lewa górna kratka od Pn
  i Zach. To samo dotyczy maski muru (autotiling), wpustów i domykania pierścienia.
- **Limit.** `BuildConfig.count_limit`: 2 Bastiony przy Dworze V.1 i o jeden więcej na każdy kolejny poziom Dworu
  (6 przy V.5), z placami budowy i ruinami; przed epoką V żadnego. Ponad limit kolejka zwraca `LIMIT`, serwer `bad_building`.
  TYMCZASOWE.
- **Bitwa.** Wytrzymałość 350% (`KIND_HP_PERCENT`), z O11 dwa działa (`BASTION_GUN_SLOTS = 2`) jak Baszta artyleryjska
  ([[ADR/0081-dziala-obroncy-w-basztach|ADR 0081]]): strzelają przy żywej Prochowni. O17 Krzyżowy ogień: strzały i kule
  Bastionu (z odpryskiem) zadają 125% (`CROSSFIRE_PERCENT`), a Bastion bez celu z priorytetu bije najpierw wroga pod murem
  (jak Basteja, #444). Symulacja zostaje deterministyczna w stałym kroku.
- **Koszt i czas.** Baza Baszty okrągłej ×2 ([260, 120, 80, 0]) z drewnem przyciętym do 150, bo 260 drewna ×23800%
  (61880) nie mieści się w zamku z jednym Magazynem V.1 (36000, [[ADR/0022-epoka-iii-szkielet-i-przejscie|ADR 0022]]):
  [150, 120, 80, 10] płacona od poziomu 21 (V.1 = 35700/28560/19040 i 2380 złota), czas bazowy 60 s. Bastion ma być
  droższy, a drewna nie da się podnieść, więc właścicielka dodała 10 złota bazowo (jak Stanica zwiadu); złoto nie ma
  limitu pojemności. TYMCZASOWE.
- **Wygląd.** Rysunek w kodzie (`AgeVBuildingArt.draw_bastion`), paleta AGE_V: wał z darnią, ceglana okładzina czół
  i barków, goły stok ziemny od szyi, 2 px lica skarpy pod krawędziami od południa, krótki cień. V.2 piaskowcowy gzyms,
  pomost z desek i działo przy grocie, V.3 strzelnice, V.4 piaskowcowe narożniki i dwa działa na barkach wzdłuż kurtyny,
  V.5 strażnica na grocie i proporzec epoki V. Wyłom (BREACHED) jest w grocie.

## Rozważane opcje

- **Grot w 8 stron wybierany przyciskiem orientacji** (wybrana): ta sama kontrolka co obrót 3×2, narożne bastiony na
  rogach pierścienia i środkowe na bokach.
- **Tylko 4 strony**: odrzucona, bo bastion w narożniku kurtyny patrzy po skosie.
- **Grot liczony automatycznie z sąsiednich murów**: odrzucona, bo zmieniałby się przy każdej przebudowie muru, a zapis
  i serwer potrzebują stałej wartości.
- **Kurtyna łączy się z każdym bokiem (jak z basztą)**: odrzucona, bo mur wchodziłby w czoła bastionu.
- **Przebudowa rondla w Bastion**: odrzucona, Basteja zostaje osobnym budynkiem.

## Konsekwencje

- Zapis zamku: wpis Bastionu ma 8 pól; wczytanie odrzuca Bastion bez grotu, z grotem spoza 0..7 albo innego rozmiaru niż
  2×2. Wersja zapisu się nie zmienia (starsze zapisy nie mają Bastionu).
- Serwer: migracja `20270116100000_bastion.sql` (koszt, czas, O14, poziomy od 21, kształt, grot 0..7, limit). Wgrywa się
  ją przed wydaniem klienta z #959. Testy pgTAP: `bastion_test.sql`.
- Dwór od ADR 0123 rośnie od razu na ostatni poziom epoki, więc w praktyce limit przy Dworze epoki V wynosi 6. Jeśli
  limit ma rosnąć stopniowo, trzeba go związać z czymś innym niż poziom Dworu (osobna decyzja).
- Siła obrony (`Strength.FORTS`, serwerowe `defense_strength`) jeszcze nie liczy Bastionu: osobny ticket.
- Zarys zwiadowanego Bastionu w planie ataku nie zna grotu (rysuje grot od Dworu).

## Dotknięte notatki

- [[Budynki/Obrona]]: wiersz Bastion z mechaniką, grotem, szyją, limitem i O17.
- [[Drzewko technologiczne]]: O17 bez „efekt wkrótce”.
