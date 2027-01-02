# Castle Defender

Mobilna gra 2D pixelart (Android) z asynchronicznym PvP. Gracze rozbudowują zamki od wałów ziemnych do twierdzy z końca wojen napoleońskich i atakują zamki innych graczy. Cała grafika jest rysowana kodem, bez zewnętrznych assetów.

**Stack:** Godot 4.7 (GDScript), renderer GL Compatibility, eksport na Androida. Backend PvP: Supabase (etap 9, #131; schemat w `supabase/`).

## Stan: etap 9 z planu MVP

Numeracja etapów i zadań idzie za issues na GitHubie (ticket zbiorczy etapu ma etykietę `etap`).
Etapy 1 (szkielet, viewport 320×180, testowy APK) i 2 (teren 64×64 z seeda, siatka budowy, kamera
z gestami) są zamknięte. Etap 3 (#125: paleta epoki I w 16 kolorach #5, autotiling umocnień #6, pięć
budynków z poziomami 1–5 #7, 4 stany zniszczeń #8) jest zrobiony; z #5 zostaje pomiar startu na telefonie.
Etap 4 (#126): HUD z trybami oglądania i budowy (#9), ekonomia (#10), progresja z kolejką budowy
i Dworem jako poziomem zamku (#11), zapis lokalny (#13) i losowy seed mapy dla każdego gracza (#97,
część kliencka). Ostatni z etapu 4 jest Dwór zmieniający się z epokami i garnizon (#81, opis niżej).
Etap 5 (#127) zaczyna badania z #12: 34 technologie z notatki Drzewko technologiczne z epokami,
zależnościami, efektami i ekranem drzewka. Działają premie G1 i G2 oraz w bitwie A1, A2, A7 (konnica
+25% szybkości), O2 i O3, a manewry wymagają A3–A6. Jednostki i budynki MVP mają swoje technologie.
S1 i S3 działają w zwiadzie (#28), O1, G1, A7 i G30 (G30 tylko dla zamku, który jeszcze nie przeszedł, #1036) są warunkami przejścia do epoki II (#34), a G6 i G31 (G31 tylko dla zamku, który jeszcze nie przeszedł, #1038) do epoki III (#104), a A12 i G32 (G32 tylko dla zamku, który jeszcze nie przeszedł, #1039) do epoki IV (#607), a O14 i G33 (G33 tylko dla zamku, który jeszcze nie przeszedł, #1040) do epoki V, a O19 i G15 (G15 tak samo, #1084) do epoki VI. Bazowe koszty badań są tymczasowe (notatka ich nie podaje).
Do tego mechanizm towarów i łańcuchów produkcji z #88 (zbrojownia, przepisy wytwórców według notatki
Klasy jednostek i produkcja) oraz 9 budynków wytwórców z #90, które produkują towary
i wymagają zbadania swojej technologii. Doszły też budynki gospodarcze z #122: Pole lnu i Rybak,
oraz Stajnia z #91 i budynki rekrutacji z #119 (Koszary, Dom drużyny, Strzelnica). Klasy jednostek
z #87: 13 jednostek MVP z klasą, statystykami i kosztem w towarach oraz tabela przewag klas.
Rekrutacja z #89: kolejki szkolenia w budynkach klas, koszt w żywności i towarach, armia z limitem
miejsc i limitem utrzymania z produkcji żywności (#214)
i ekran Wojsko (globalny z HUD albo z karty budynku rekrutacji).
Etap 6 (#128) zaczyna deterministyczna symulacja bitwy z #14 (logika bez renderu) i donżon jako cel
ataku z #120 (Wieża grodowa obok Dworu; wygrana po jej upadku albo zdobyciu).
Etap 7 (#129) to plan ataku z manewrami (#18) i ekranem planu (#17), a etap 8 (#130) ustawienia obrony
z #19 (posterunki załogi wokół donżonu), zadania obrony (#20) i pułapki (#100). Trwa etap 9 (#131): backend
Supabase i PvP, czyli schemat bazy z RLS (#21), anonimowe konto gracza (#22), synchronizacja zamku
z obroną (#23), dobór przeciwnika z ekranem 3 celów (#24) oraz start i koniec ataku z łupem i tarczami (#25), atak na gracza w kliencie (#240), ranking PvP ataku i obrony (#27), osobny ranking PvE za zamki-boty (#242) oraz odbudowa zamku obrońcy po ataku (#99). Z etapu 10 (#132) jest
zwiad (#28), raport i powtórka obrony (#29) oraz historia obron z powiadomieniem o ataku (#328). Z etapu 13 (#135) są już pozostałe budynki MVP (#35):
Fosa sucha, Kopiec, Pole i spichlerz, Studnia, Kamieniołom i Wieża sygnałowa, oraz życie w zamku (#36):
mieszkańcy, straż na murach, łopoczące proporce i pora dnia. Stan i kolejne kroki są
w sekcji „Następny etap”.

- Budynki jednego rodzaju (#1224, `scripts/gfx/kind_highlight.gd`, `KindHighlight`): Pokaż wszystkie na karcie budynku i Pokaż
  w panelu Buduj podświetlają je na przyciemnionej mapie. Sam widok, bez zmian w zapisie.
- Statystyki Dworu (#564, `scripts/ui/stats_panel.gd`, `StatsPanel`): na karcie Dworu wąski przycisk z ikoną
  wykresu (nazwa w dymku) otwiera panel z zakładkami Gospodarka (zapas, pojemność i produkcja netto na godzinę
  z utrzymaniem armii, oknami ×2 i bilansem wytwórców), Zbrojownia (towary z wytwórcą albo w zapasie, tempo netto,
  „brak: …”, gdy każdy przepis towaru stoi bez wejścia) i Wojsko (żołnierze i limit, utrzymanie, siła armii
  i obrony z przyrostem po kolejce szkolenia i budowy umocnień, morale załogi na start obrony z rozbiciem na źródła,
  jednostki). Stan liczy się do bieżącej chwili przy otwarciu i co sekundę, bez sieci i bez nowych pól w zapisie.
- Generałowie (#31, etap 11 #133, `scripts/world/generals.gd`, `Generals`): Wódz drużyny, Łowczy i Budowniczy
  kopców, wszyscy od epoki I, najwyżej 3, każdy innego rodzaju. Werbuje się ich za złoto w Dworze (karta Dworu →
  Generał.), doświadczenie dostają z bitew (20 PD, za wygraną +20), a kolejny poziom (2 i 3) zdobywają
  w Dworze przyciskiem Wyszkol, który zużywa PD i złoto z zamku (rekrutacja 50 zł, poziom 2: 100 PD i 80 zł,
  poziom 3: 300 PD i 150 zł). Głównym źródłem jest PvP: boty i fale PvE dają PD i złoto najwyżej na poziom 2,
  a poziom 3 wymaga PD z bitew PvP i złota z łupów PvP (`Generals.pvp_gold`). Na poziomie 3 gracz wybiera jeden perk dodatkowy z tematu generała
  (`Generals.KIND_THEME`, #1184, ADR 0178): po jednym na epokę zamku I–IV, zmiana za 50 zł. Generał nie stoi na siatce: dowodzi całym atakiem (przycisk w lewym górnym rogu
  planu ataku) albo całą obroną jako komendant (przycisk Komend. na ekranie Obrona, `DefensePlan.commander`).
  Jeden generał nie może dowodzić obiema stronami. Perki działają na całą stronę (`Battle.set_general`):
  Wódz daje piechocie +10% obrażeń i oddziałom +10 morale, Łowczy przyspiesza Oskrzydlenie o 20%, a Budowniczy
  jako komendant wzmacnia wał, palisadę i Kopiec o 15%. W ataku na gracza serwer bierze poziom i perk generała
  z zamku atakującego na serwerze (migracja `attack_general`, Edge Function `launch_attack`), a powtórka u obrońcy
  dostaje tego samego generała. Komendant jedzie w kopii obrony. Przed każdym zapisem zamku serwer sprawdza
  pokrycie (migracja `general_budget`): złoto na rekrutację i awanse najwyżej ze złota startowego, nagród
  fal PvE i łupów z zakończonych ataków, a PD najwyżej 40 za bitwę zapisaną na serwerze i fale PvE oraz PD przyznane za obrony
  (`defense_xp`); poziom 3 tylko ze złota z ataków na graczy i PD z PvP. Generał bez pokrycia traci poziomy albo znika. Koszty i progi PD są tymczasowe.
  Z puli notatki odpadły Weteran i Twardy (bez postaci na siatce nic nie robią), a Okrutny czeka na łup
  z generałem liczony na serwerze.
  Generała można zwolnić z panelu Generałowie (#788, ADR 0093, po potwierdzeniu): zwykły znika na dobre
  (złoto i PD nie wracają), a kupiony w sklepie trafia do rezerwy (`Generals.reserve`) z poziomem, PD i perkiem
  i wraca na wolne miejsce za 50 zł. Rezerwa nie dowodzi. Serwer liczy wydatki zwolnionych i przywrócenia
  z różnicy zapisów zamku (migracja `generals_reserve`, kolumny `generals_dropped` i `generals_restored`),
  więc zwolnienie nie podnosi górnej granicy złota i PD. Migracja jest na projekcie `castle_defender`.
  W ataku generał woła w dymku pod swoim portretem (`BattleShout`, sam tekst, 3 s, raz na bitwę każdy okrzyk): na start, w 98. sekundzie, gdy
  wojsko idzie prosto na donżon, i na odwrót: w ostatnich 10 s albo gdy wycofuje się większość oddziałów na polu i nie ma
  już rezerw. Podczas zdobywania donżonu nie woła do odwrotu. W falach i powtórkach obrony milczy.

- Perki władcy (#32, etap 11 #133, `scripts/world/ruler_perks.gd`, `RulerPerks`, panel `scripts/ui/ruler_panel.gd`):
  1 miejsce na perk i 6 perków MVP z notatki, wybieranych po dotknięciu portretu władcy w HUD-zie. Zdobywca
  (+10% obrażeń wszystkich oddziałów w ataku, w jednostki i budynki), Łupieżca (od epoki II, +15% łupu z ataków
  na graczy), Gospodarz grodu (budynki obrońcy +10% wytrzymałości), Gospodarny (+10 punktów procentowych do
  produkcji każdego surowca, także w limicie utrzymania armii), Budowniczy (od epoki II, budowa −10% czasu,
  liczone przy zleceniu) i Ukochany władca (+10 morale załogi). Perk działa na cały zamek: perki obrony bitwa
  bierze z siatki zamku (`BuildGrid.ruler_perk`), więc działają też w falach PvE i w kopii zamku przy ataku na
  gracza, a perki ataku działają u atakującego (`Battle.set_ruler_perk`). Zmiana perka jest darmowa raz na 24 h,
  a każda kolejna w tym czasie kosztuje 50 zł (kwota tymczasowa). Serwer przy każdym zapisie zamku sprawdza
  perk swoim zegarem (migracja `ruler_perk`): perk spoza gry albo z wyższej epoki odpada, płatna zmiana musi
  mieć pokrycie w złocie (ta sama górna granica co u generałów, które płatne zmiany zmniejszają), a bez pokrycia
  wraca poprzedni perk. W ataku na gracza serwer bierze perk z zamku atakującego (`launch_attack`, kolumna
  `attacks.attacker_ruler_perk`), powtórka obrońcy dostaje ten sam, `end_attack` z Łupieżcą przyjmuje łup do
  115% zwykłego limitu, a `private.food_production` liczy Gospodarnego. Zapis gry ma wersję 12.

- Wskaźniki siły armii i obrony (#263, `scripts/world/strength.gd`, `Strength`): podpowiedź na własnym
  zamku, nie ranking. Ekran Wojsko pokazuje „Siła N” armii: suma po wyszkolonych jednostkach, a jednostka
  ma (HP + 5 × atak) / 10, Tropiciel i Wóz 0. Ekran Obrona pokazuje „Siła obrony N”: cała załoga (garnizon
  Dworu z premią wytrzymałości jak w bitwie), pułapki (stała waga każdego rodzaju) i umocnienia (wał,
  palisada, brama, wieża: wytrzymałość na poziomie / 50, wieża +3 × atak). Wszystkie wagi są TYMCZASOWE;
  perki, technologie i generałowie jeszcze nie zmieniają wskaźnika, a siła celu na karcie ataku czeka
  na osobną decyzję (dane z serwera i mgła wojny).

- Surowce bez zaufanej edycji lokalnej (#274, etapy 1 i 2, migracja `resource_sanity`): serwer przy każdym
  zapisie zamku odrzuca (HTTP 422, bez przycinania) zapasy spoza gry: zły kształt, drewno, kamień albo żywność
  ponad pojemność Dworu i Magazynów z tego samego zapisu oraz złoto bez pokrycia (decyzja właścicielki: wymóg
  źródła, czyli start, fale PvE i łupy z ataków zapisanych na serwerze minus generałowie i płatne zmiany perka).
  Telefon przywraca wtedy zamek z serwera. Zapisów zamku jest najwyżej 90 na 10 minut (HTTP 429, ponowienie po
  przerwie). Łup z ataku na gracza przenosi serwer w `end_attack`: obrońca traci, atakujący zyskuje, a zmiana
  wchodzi do zamku przy najbliższym zapisie z telefonu i wraca w odpowiedzi (`castles.loot_applied`), którą
  gra dolicza z komunikatem („Łup z ataku”, „Straty z najazdu”). Kopia obrońcy do bitwy ma już ten łup, więc
  tych samych zapasów nie da się złupić dwa razy. Łup z wyprawy na bota przychodzi tą samą drogą (#282).
  Zamek spoza limitów nie wchodzi do PvP (`castle_invalid`).
  Sanity zabudowy (etap 4, migracja `building_sanity`): zapis z budynkiem wyżej niż Dwór (donżon i strażnica
  tylko poziom 1), z poziomem spoza 0–15, z Dworem epoki II bez O1, G1 i A7 (a przy przejściu I → II także bez G30, #1036), z Dworem epoki III bez G6 (a przy przejściu II → III także bez G31, #1038), z Dworem epoki IV bez A12 (a przy przejściu III → IV także bez G32, #1039), z Dworem epoki V bez O14 (a przy przejściu IV → V także bez G33, #1040) albo z nowym budynkiem bez
  wymaganej technologii jest odrzucany, a zabudowa może urosnąć najwyżej o tyle, ile zbuduje jeden budowniczy
  (z U6 dwóch) na zegarze serwera. Czas sprzed zapisu na zlecenie w toku przechodzi jako kredyt (`castles.build_credit_ms`,
  najwyżej czas zleceń w toku), a tolerancja to 5 minut łącznie; pierwszy zapis liczy od założenia konta
  z zapasem 6 h. Limity z poziomu Dworu (armia, pułapki, garnizon, magazyn) biorą się więc tylko z przyjętej zabudowy.
  Badania, wojsko i towary (#281, migracja `army_research_goods_sanity`): zapis z technologią bez wymagań albo
  z późniejszej epoki, z jednostką bez technologii albo z późniejszej epoki i z towarem ponad zbrojownię jest
  odrzucany. Technologii może przybyć najwyżej tyle, ile zbada jeden badacz (z U10 dwóch), jednostek tyle, ile wyszkolą
  budynki rekrutacji (każdy rodzaj budynku osobno, równolegle), a towarów tyle, ile dadzą wytwórcy, na zegarze
  serwera od poprzedniego zapisu. Czas na badanie, szkolenie i cykl w toku przechodzi jako kredyt (tolerancja
  5 minut łącznie, jak przy budowie). Armia ponad limit miejsc jest odrzucana tylko wtedy, gdy urosła (powrót
  zwiadu i rozbiórka Koszar przechodzą), a w epoce II nie przybywa Chłopów.
  Bilans surowców (#282, etap 3, migracja `economy_growth`): każdy zapis zamku z telefonu przechodzi przez bilans
  drewna, kamienia, żywności i złota od poprzedniego zapisu na zegarze serwera. Przyrost plus wydatki widoczne
  w zapisie (budowa i zlecenia w kolejce, badania, rekrutacja, pułapki, zwiad, generałowie, płatne zmiany perka)
  nie może przekroczyć produkcji w tym czasie (górna granica z budynków obu zapisów, premii G1/G2 i Gospodarnego,
  żywność z Chaty myśliwego) i zwrotów za anulowane zlecenia (`economy_too_fast`). Przy założeniu zamku nadmiar jest obcinany do limitu, a nie odrzucany (#1336, ADR 0228). Zapas nie może też spaść bardziej, niż wyjaśniają te wydatki, utrzymanie
  wojska, wejścia wytwórców i mniejszy magazyn (`economy_hidden`), więc obrońca nie schowa łupu; na wydatki,
  których zapis nie pokazuje (np. pułapka postawiona i zdjęta), jest łączny zapas 100 sztuk (20 złota) plus
  5 minut produkcji, odnawiany w godzinę. Zapis gracza bez `economy` jest odrzucany (`economy_missing`).
  Tolerancja to 5 minut produkcji łącznie, jak przy budowie (decyzja właścicielki), a odrzucony zapis wraca
  z serwera (HTTP 422, bez przycinania). Łup z wyprawy na bota (wszystkie surowce) dopisuje serwer po przyjęciu
  wyniku i przychodzi w `loot_applied` z najbliższego zapisu (decyzja właścicielki); wyprawa bez sieci nie daje
  łupu („Bez sieci: wyprawa bez łupu”). Złoto ma ten sam bilans, więc po najeździe nie wraca z telefonu.
  Fale PvE na serwerze (#288, migracja `pve_wave_results`, Edge Function `pve_wave`): nagrodę za falę daje
  tylko serwer, nie licznik `pve.cleared` z zapisu. Gdy gra jest połączona, fala startuje i kończy się na serwerze
  (`WaveReport`), a nagroda za wygraną dochodzi jak łup z bota, w `loot_applied` („Nagroda za falę: …”). Każda
  fala daje nagrodę raz na zamek (Zacznij od nowa i start sezonu zaczynają od fali 1, ADR 0152); serwer odrzuca
  start fali, którą już nagrodził, wygraną szybszą niż 5 s, wynik
  po 10 minutach i ponad 10 startów na 10 minut. Fala bez sieci odblokowuje następną, ale nie daje nagrody
  („Fala 1 obroniona poza serwerem: bez nagrody”), a serwer już jej później nie nagrodzi (do potwierdzenia
  przez właścicielkę).

- Dwór z epokami i garnizon (#81, `DefensePlan.Task.GARRISON`, decyzje właścicielki 23.11.2026): Dwór ma
  własny rysunek na każdym z 5 poziomów epoki I (strzecha) i epoki II (gont na kamiennej podmurówce:
  1 mniejszy, 2 dłuższy, 3 daszek nad wejściem i tarcze, 4 drugi proporzec i kamienne narożniki,
  5 wieżyczka w rogu i drugi komin), każdy w 4 stanach zniszczeń. Przejście I → II zostawia poziom (#34).
  Garnizon to zadanie Garnizon Dworu na ekranie Obrona (przycisk Zadanie, przed Przy donżonie). Dwór
  mieści 4 jednostki za poziom (4–40, poziomy epoki II dokładają dalej, #262, `RecruitmentConfig.garrison_capacity`),
  liczą się też szkolone do oddziału. Gdy oddział się nie mieści, przycisk przeskakuje na Przy donżonie
  z komunikatem „Garnizon pełny 4/4”. W bitwie garnizon stoi przy donżonie (strzelcy na nim) i ma +20%
  wytrzymałości (`BattleConfig.GARRISON_HP_PERCENT`); oddziały ponad pojemność z kopii zamku (w kolejności
  armii) stoją przy donżonie bez premii (`DefensePlan.battle_garrison`), tak samo u atakującego i w powtórce.
  Garnizon nie idzie do ataku: klient go nie wysyła, a serwer (`begin_attack`, migracja `garrison`) nie
  liczy jego oddziałów do wojska atakującego (`army_not_owned`). Utrzymanie bez zmian: garnizon to ta sama
  armia, więc liczy się do limitu miejsc i żywności. Format zapisu bez zmian (nowy numer zadania).

- `scripts/gfx/palette.gd` (`Palette`): 16 kolorów epoki I w `AGE_I`. Rampy `GRASS`, `WOOD`, `EARTH`,
  `THATCH`, `WATER` to widoki na nią (ziemia i drewno dzielą ciemne brązy). Kolory UI są osobno w `UI`.
  Epoka II (#34) ma własne 16 kolorów w `AGE_II`: trawa, drewno, ziemia i cień jak w epoce I, a do tego
  gont (`SHINGLE`), kamień podmurówki (`STONE`) i błękitny sztandar (`AGE_II_ACCENT`).
- Epoka II i przejście I → II (#34, `scripts/world/ages.gd`, `Ages`): poziomy budynków liczą się
  narastająco, 1–5 to epoka I, a 6–10 to poziomy 1–5 epoki II (karta: „poziom 1/5, epoka II”, kolejka:
  „poz. 5→II.1”). Epoka zamku to epoka Dworu (`BuildGrid.age`). Przejście to przebudowa Dworu z poziomu 5
  na poziom 1 epoki II: wymaga trzech zbadanych technologii kluczowych ★, po jednej z Obrony, Gospodarki
  i Ataku: O1 Sypanie kopców, G1 Karczowanie lasu i A7 Strzemię, oraz G30 Kopalnia złota (G30 tylko dla zamku, który jeszcze nie przeszedł, #1036) (`Ages.TRANSITION_TECHS`), kosztuje 1000 Dr 1000 Ka
  1000 Ży i trwa 14 h. Po przebudowie gra pokazuje komunikat i animację pyłu wokół Dworu, a ekrany badań
  i wojska przechodzą na epokę II. Inny budynek wchodzi w epokę II tylko ze swojego poziomu 5 i dopiero po
  przebudowie Dworu (nie może przerosnąć zamku); w nowej epoce zaczyna od poziomu 1. Koszt i czas to jedna
  ciągła krzywa przez 10 poziomów (#262, ADR 0009, `BuildConfig.COST_PERCENT` i `TIME_MULT`): II.1 kosztuje
  850% i trwa ×130 poziomu 1, II.5 2500% i ×420, więc na przejściu nic nie tanieje; umocnienia w epoce II
  biorą połowę przyrostu krzywej ponad poziom 5 (×110 … ×255), więc ich czas też nie spada. Dwór II.2–II.5 kosztuje od 1300/1100/1100 (18 h) do 2800/2300/2300 (40 h).
  Nic nie ginie: zamek, budynki i ich poziomy zostają, a premie rosną dalej do poziomu 10 (`Ages.bonus_level`):
  produkcja, tempo wytwórców, Magazyn, wytrzymałość w bitwie, limit armii (Dwór +8 za poziom epoki II, do 90),
  garnizon i pułapki; strefa obrony zostaje jak przy Dworze 5. Technologie epoki II są dostępne dopiero w epoce II i po swoich wymaganiach. Dwór epoki II ma dach
  z gontu na kamiennej podmurówce i błękitne proporce (każdy poziom inaczej, #81), inne budynki z poziomów epoki II kamienną podmurówkę,
  a wieża i donżon błękitny proporzec. Liczby epoki II są tymczasowe.
- Szkielet epoki III (#104, ADR 0022): poziomy 11–15 to III.1–III.5 (karta: „poziom 1/5, epoka III”, kolejka:
  „poz. II.5→III.1”, pasek: 1230–1400 r.). Przejście II → III to przebudowa Dworu z II.5 na III.1 z technologią
  G6 Zaprawa wapienna (48 h, 3500/2900/2900); Dwór III.2–III.5 kosztuje do 8000/6600/6600 i trwa do 84 h.
  Krzywa idzie dalej (koszt 3200–7600%, czas ×550–×1350), umocnienia biorą mnożnik poziomu 10 (×255) i połowę
  przyrostu krzywej (×320 … ×720). Premie 11–15 rosną w tempie poziomów 6–10, limit armii dostaje 6 za poziom
  Dworu w epoce III (do 120), strefa obrony zostaje jak przy Dworze 5. Paleta `AGE_III`: trawa, ciemne brązy
  i cień jak w I–II, wapień (`LIMESTONE`), ciemnoczerwona dachówka (`ROOF_TILE_RED`) i ciemnoczerwony proporzec
  (`AGE_III_ACCENT`). Dwór ma własny murowany rysunek na każdym poziomie epoki III, inne budynki na razie
  rysunek epoki II z proporcem epoki III (nowe nazwy, rysunki i budynki: #103). Technologii epoki III jeszcze
  nie ma; epoka II zostaje dostępna w III. Migracja `age_three_balance` powtarza liczby na serwerze. Liczby
  epoki III są tymczasowe.
- Szkielet epoki IV (#607, ADR 0060): poziomy 16–20 to IV.1–IV.5 (karta: „poziom 1/5, epoka IV”, kolejka:
  „poz. III.5→IV.1”, pasek: 1430–1550 r.). Przejście III → IV to przebudowa Dworu z III.5 na IV.1 z technologią
  A12 ★ Proch strzelniczy (nowa technologia epoki III po A9; 84 h, 9800/8100/8100); Dwór IV.2–IV.5 kosztuje
  do 21400/17600/17600 i każdy poziom trwa 84 h. Krzywa idzie dalej (koszt 9300–19800%, czas ×1650–×3500),
  umocnienia biorą mnożnik poziomu 15 (×720) i połowę przyrostu (×870 … ×1795). Premie 16–20 rosną w tempie
  11–15, limit armii dostaje 5 za poziom Dworu w epoce IV (do 145), badania epoki IV kosztują 6400/4800/3200
  i trwają 4 h, doktryny zostają do poziomu 5, a donżon skacze na poziom 16. Paleta `AGE_IV`: szary kamień
  (`GREY_STONE`), łupek (`SLATE`) i ceglany proporzec (`AGE_IV_ACCENT`). Dwór ma własny rysunek na każdym
  poziomie epoki IV, inne budynki od poziomu 16 wyglądają jak na III.5 (rysunki: #610). Migracja
  `age_four_balance` powtarza liczby na serwerze (wgrywa właścicielka). Boty epoki IV (#608): 20 zamków
  na poziomach 16–20 do Wyprawy i doboru. Liczby epoki IV są tymczasowe.
- Szkielet epoki V (#956, ADR 0126): poziomy 21–25 to V.1–V.5 (karta: „poziom 1/5, epoka V”, pasek: 1580 r.).
  Przejście IV → V to przebudowa Dworu z IV.5 na V (poziom 25) z technologią O14 ★ Szkoła włoska (nowa technologia
  epoki IV w Obronie, po O11 i O13; 84 h, 148000/122000/122000), od #1040 także z G33 Bankowość (tylko dla zamku,
  który jeszcze nie przeszedł). Krzywa idzie dalej (koszt 23800–49400%, czas
  ×4200–×8700), umocnienia biorą mnożnik poziomu 20 (×1795) i połowę przyrostu (×2145 … ×4395). Premie 21–25
  rosną w tempie 16–20, limit armii dostaje 4 za poziom Dworu w epoce V (do 165), baza badań epoki V to
  25600/19200/12800 i 5 h (ADR 0125), doktryny zostają do poziomu 5, a donżon skacze na poziom 21. Paleta `AGE_V`:
  darń (`TURF`), cegła kurtyn (`BRICK_RED`), piaskowiec (`SANDSTONE`) i fioletowy proporzec (`AGE_V_ACCENT`).
  Dwór ma własny rysunek na każdym poziomie epoki V, inne budynki na 21–25 wyglądają jak na IV.5. Fale po
  samouczku idą tylko przez epoki otwarte (`Ages.OPEN_COUNT`), więc od otwarcia epoki V (#1082) pułap stoi w epoce V.
  Od #966 (ADR 0141) fala epoki V ma Hajduków, Muszkieterów, Gwardzistów i Rycerza (do Rajtara, #965) i daje też
  proch, a Wyprawa ma 20 botów epoki V na poziomach 21–25 z Bastionami; jedno i drugie gracz zobaczy dopiero w epoce V.
  Migracja `age_five_balance` powtarza liczby na serwerze (wgrywa właścicielka). Liczby epoki V są tymczasowe.
- Mapa 72×72 z pasem bez zabudowy (#1364, ADR 0240, pierwsze wydanie po 0.30.0, wersja symulacji 3100): teren zamku 64×64 zostaje
  co do kratki, a dookoła dochodzi pas 4 kratek dzikiego terenu, przez który biegną rzeka i drogi i na którego krawędzi stoją
  obozy. Na pasie nie stanie budynek, posterunek, patrol ani pułapka, a trasa ataku i postój Ostrzału tak. Zapis zamku, obrona
  i dane na serwerze zostają w kratkach 0..63, plan ataku ma 0..71 (migracja `map_strip`: wyżej niż 63 tylko od wersji 3100).
  Obrony sprzed zmiany tracą powtórkę („Powtórka z poprzedniej wersji gry”), a wynik i łup zostają.
  Bitwa trwa do 188 s, Gospodarka jest celem do 98 s (o 8 s dłużej, na marsz przez pas; od tej chwili także bez baszt
  i pościgu, prosto na donżon, ADR 0257), a plan ataku na gracza ma 6 minut.
- Szkielet epoki VI (#1084, ADR 0182): poziomy 26–30 to VI.1–VI.5 (pasek: 1730 r.), a Dwór nazywa się Cytadela i ma własny
  rysunek na każdym poziomie. Epoka V jest otwarta od #1082 (`Ages.OPEN_COUNT` = 5, migracja `open_age_five`), a VI zamknięta i pilnuje
  tego też serwer (`private.open_ages`): zapis z Dworem zamkniętej epoki to `building_locked`. Otwarcie epoki podnosi obie
  liczby razem. Przejście V → VI to Dwór 25, O19 ★ System fortów zewnętrznych (po nowej O16 Rawelin i O17) i G15 ★, po 40 zł (ADR 0255),
  368000/303000/303000 i 140 h. Krzywa 59300–123000% kosztu i ×9000–×15000 czasu, premie w tempie 21–25, armia 3 za poziom
  Dworu (do 180), badania od 102400/76800/51200 i 6 h. Paleta `AGE_VI`: ciepły wapień, darń, łupek i granatowy proporzec.
  Inne budynki na 26–30 wyglądają jak na V.5, a fala epoki VI (#1092) ma własne jednostki,
  Działo 12-funtowe i Haubicę, a w nagrodzie saletrę. Liczby są tymczasowe.
- Piechota epoki VI (#1087, ADR 0179): Fizylier (A17, Plac łuczniczy), Woltyżer (A29, Kwatery) i Grenadier (A19, Dwór drużyny),
  następcy Muszkietera, Hajduka i Gwardzisty, którzy zostają do szkolenia. A17 Bagnet jest w epoce V: Muszkieter i Fizylier
  biją wroga o 1 kratkę +20% bez wolnego przeładowania. Woltyżer dostaje 30% mniej od artylerii i dział w basztach, granat
  Grenadiera trafia obszar 3×3 (sąsiedzi celu połowę), a A19 daje +15 morale oddziałom ataku z samej lekkiej i ciężkiej
  piechoty. Nowe towary od VI.1: karabin (Puszkarz) i granat (Prochownia, która wchodzi do skupienia produkcji). Migracja
  `age_six_infantry` uczy serwer 47 jednostek, 46 towarów i trzech technologii. Liczby są tymczasowe, epoka dalej zamknięta.
- Wojsko epoki VI (#794, ADR 0237): U11 Chirurgia polowa (po U7) zwraca 50% rannych, bez sumowania ze Szpitalem, U12 Ordre
  de bataille (po U9) daje +1 oddział w każdej fali, a G17 Intendentura (po G14) skraca szkolenie o 30%. Pasek oddziałów
  na planie ataku i na Obronie przewija mała strzałka. Migracja `age_six_army` (wgrywa CI po merge'u). Liczby tymczasowe.
- Generałowie epoki VI (#117, ADR 0239): do werbunku Stanimir, Marszałek (marsz i praca ataku +10%, +10 morale), i Bogusz,
  Komendant twierdzy (ogień Bastionu, Kazamaty, Reduty i Fortu +15%), a w Targu za złoto Arnulf, Generał artylerii (działa
  polowe i Haubica +15%), i Gerard, Pułkownik gwardii (Muszkieter, Fizylier, Grenadier +10%, morale min. 40). Perk Sztab daje
  jednostkom strony +5% obrażeń. Oferty dodaje się w panelu admina. Migracja `generals_age_vi` (wgrywa CI po merge'u), przed
  wydaniem gry. Liczby tymczasowe.
- Jazda epoki VI (#1088, ADR 0229) ze Stajni po A28 Kirys i lanca (wymaga A26). Kirasjer to następca Husarza: szarża ×2,
  której Pikinier nie łamie (25 żywności, koń, siodło, kirys, miecz; utrzymanie 6/h, udźwig 15). Ułan to osobny kafelek:
  z wrogów w polu widzenia bierze najpierw strzelców, a jego szarżę ×2 Pikinier łamie (22 żywności, koń, siodło, kopia,
  miecz; utrzymanie 4/h, udźwig 10). Pułkownik jazdy wzmacnia obu, Rotmistrz najemny tylko Ułana. Wiki ma hasło „Pościg
  za strzelcami”. Migracja `uhlan_cuirassier` uczy serwer A28 i jednostek 60 i 61 i odrzuca atak z nimi z wersji symulacji
  starszej niż 0.30.0 (wgrywa CI po merge'u). Liczby tymczasowe.
- Inżynieria epoki VI (#1090, ADR 0235) ze Sztabu. Minier (A33 Miny prochowe, po A32; 20 żywności, 5 żelaza, 10 prochu) w 5 s
  zakłada minę pod najbliższą dostępną Kazamatą albo Bastionem, a bez nich pod murem: 2000 obrażeń, raz, i ginie bez straty
  morale. Podkop wskazuje mu budynek, a Kontrminy niszczą minę jak podkop. Pontonier (A34 Mosty pontonowe, po A16; 20 żywności,
  40 drewna, 2 liny) to pomocnik ludzi i machin: w 20 s stawia na kratce Fosy zalewowej most, po którym przejedzie także Taran.
  Oba tylko w ataku. Migracja `powder_miner_pontoneer` uczy serwer A33, A34 i jednostek 63 i 64 i odrzuca atak z nimi z wersji
  symulacji starszej niż 0.30.0 (wgrywa CI po merge'u, przed wydaniem). Liczby tymczasowe, epoka dalej zamknięta.
- Pomocnicy oddziałów (#1343, ADR 0234): Drabiniarz, Cyrulik, Cieśla, Kopacz i Kot idą w ataku jak Dobosz, po jednym przy oddziale,
  który wskazuje się na Składzie wyprawy. Najwyżej 4 na falę (w tym 2 Doboszów), poza limitem oddziałów, bez rozkazu i bez walki.
  Kopacz zasypuje suchą fosę także dla Tarana, Cieśla stawia kładkę dla ludzi, Kot przejmuje strzały, Cyrulik leczy 10 HP/s.
  Obrona bez zmian. Migracja `squad_helpers` sprawdza przydział od wersji symulacji 0.30.0, a starszej grze zostawia zwykłe oddziały
  (wgrywa CI po merge'u, przed wydaniem). Liczby tymczasowe.
- Ochrona zapasów przed łupem PvP (#609, #1086, ADR 0233): technologia G11 Spichlerz chroniony (epoka IV, po G8) chroni 65%
  zapasów zamiast 50%, a Magazyn kazamatowy (epoka VI, po G16, jeden na zamek, bez pojemności) 70–78%. Liczy się najwyższa
  ochrona, także ta za reklamę (60%), którą karta Magazynu chowa, gdy nic by nie dała. Migracja `casemate_store` liczy ochronę
  z kopii zamku ze startu ataku i przycina łup starszej gry (wgrywa CI po merge'u, przed wydaniem). Liczby tymczasowe.
- Sztab (#1086, ADR 0231): budynek 2×2 od VI.1, jeden na zamek i bez technologii, z własnym rysunkiem VI.1–VI.5. Szkoli Dobosza
  zamiast Kwater i bada Specjalne od epoki VI (pierwsze takie badania dojdą z S11 i S13). Koszt bazowy 150/140/100/12 i 70 s.
  Migracja `headquarters` uczy serwer budynku i przenosi Dobosza (wgrywa CI po merge'u). Liczby tymczasowe, epoka dalej zamknięta.
- Dobosz i bęben (#1091, ADR 0230): jednostka specjalna ze Sztabu po A59 Bębny wojskowe (wymaga U8), 15 żywności i 1 bęben,
  a bęben robi Rymarz od poziomu VI.1 (2 skóra i 2 drewno, 2/h). W Składzie wyprawy bęben na kafelku oddziału przydziela mu Dobosza:
  najwyżej jednego na oddział i dwóch na falę, poza limitem oddziałów fali. Dobosz idzie za swoim oddziałem, nie walczy i daje swoim
  do 3 kratek +20% szybkości ataku i morale (bez machin, dział i wozów, dwa bębny się nie sumują). Tylko atak. Migracja `drummer`
  uczy serwer jednostki 62, towaru 48 i A59, sprawdza przydział i odrzuca Dobosza z wersji symulacji starszej niż 0.30.0 (wgrywa CI
  po merge'u). Liczby tymczasowe.
- Artyleria epoki VI (#1089, ADR 0184), szkoli ją Prochownia: Działo 12-funtowe (A14, z bliska kartacze 3×3), Haubica (A18,
  granaty za mury), Artyleria konna (A20) i Rakiety (A37, rozrzut z seeda bitwy, podpalają drewno). Działa epoki VI rozstawiają
  się 4 s po każdym ruchu, z A20 2 s. Manewr Bombardowanie: Haubica bije wskazany budynek za murami, aż padnie. W donżon Haubica
  i Rakiety nie celują. A16 Szkoła saperów (epoka V) daje Sapera (#1261). Okienko odbiorców
  wytwórcy z ponad 12 wierszami ma dwie kolumny. Migracja `age_six_artillery` uczy serwer 51 jednostek, czterech technologii
  i manewru 13. Liczby są tymczasowe, epoka dalej zamknięta.
- Saletra i Saletrzarnia (#643, ADR 0183): kamienny wytwórca 2×2 od IV.1 po G10, koszt bazowy 100/60/30, z własnym
  rysunkiem IV.1–IV.5. Robi saletrę (47. towar) z 2 żywności i 1 drewna, 27–35 na godzinę. Prochownia robi z niej
  proch: 1 węgiel drzewny i 2 saletry zamiast 2 węgla i kamienia, w tym samym tempie; bez saletry stoi, a zapas prochu zostaje.
  Gra przenosi postęp i wagi produkcji ze starych zapisów na nowe pozycje przepisów. Migracja `saltpetre_works` uczy serwer
  budynku i towaru, a `powder_from_saltpetre` nowego przepisu; dawny serwer przyjmuje do 2 dni po `min_code` 2700. Liczby są
  tymczasowe.
- Obrona epoki VI (#1085, ADR 0180): cztery nowe budynki od VI.1. Stok (O20) to odcinki 1×1 jak fosa: kule nad nim zadają
  budynkom 75%, a atakujący na nim dostaje od strzał i kul 15–35% więcej. Kazamata (O21) stoi w linii muru, ma strzały i 3 działa,
  a mangonela zadaje jej 40%. Reduta i Fort zewnętrzny (O22) stoją przed murami: Reduta ma działo bez Prochowni, Fort
  strzały i działo o zasięgu 12 z grotem od Dworu. Granaty biją Kazamatę i Redutę za 150%. Limity rosną z Dworem do 6, 3 i 3.
  Migracja `age_six_defense` uczy serwer budynków, technologii i limitów. Liczby są tymczasowe, epoka dalej zamknięta.
- Technologie epoki V w drzewku (#957): O15 Okładziny ziemne i O17 Krzyżowy ogień (po O14), G13 Wielki piec
  (po G10 i G23), A56 Hajducy (po A55) i A57 Gwardia (po A49 i A24), w podzakładce V każdej gałęzi. Efekty są
  „wkrótce”, dopóki nie podepną ich zadania budynków i jednostek z #46. Migracja `age_five_techs` dopisuje je
  do drzewka i tabeli kosztów serwera, więc zamek epoki IV dostaje `research_age` (wgrywa właścicielka).
- Odlewnia dział (#960, G13, ADR 0130): budynek 3×2 w Wytwórcach, od V.1, jeden na zamek, koszt jak Prochownia
  (tymczasowy). Gotowa podwaja żelazo z każdej Kopalni rudy: cykl daje 2 żelaza z tych samych 2 kamieni i węgla,
  na każdym poziomie Odlewni. Własny rysunek V.1–V.5 (piec z ceglanej czerwieni, hala z piaskowca, lufy na podwórzu).
  Działa przyjdą osobno. Migracja `foundry` uczy serwer kosztu, poziomów od 21 i ×2 żelaza (wgrywa właścicielka).
- Hajduk (#961, A56, ADR 0131): lekka piechota epoki V z Kwater, następca Puklerznika (ten zostaje do szkolenia).
  Pierwszy raz strzela z rusznicy z 4 kratek (salwa), potem walczy szablą wręcz jak lekka piechota; Ostrzału nie umie.
  Koszt (tymczasowy): 19 żywności, hakownica, miecz, 5 kul i proch. Ikona z szablą i rusznicą w fiolecie epoki V, hasło
  „Salwa” w wiki. Migracja `hajduk` uczy serwer jednostki 39 (epoka V, A56, towary, siła obrony; wgrywa właścicielka).
- Gwardzista z partyzaną (#962, A57, ADR 0134): ciężka piechota epoki V z Dworu drużyny, następca Pikiniera (ten
  zostaje do szkolenia). Partyzana to drzewce (×2 przeciw konnicy), szarży nie łamie. Koszt (tymczasowy): 20 żywności,
  kirys i partyzana, szkolenie 80 s. Nowe towary od V.1: kirys z Płatnerza (3 żelaza i skóra) i partyzana z Kuźni
  (2 żelaza i 4 drewna). Migracja `guardsman` uczy serwer jednostki 40 i 40 towarów (wgrywa właścicielka).
- Muszkieter (#963, A15, ADR 0135): strzelec epoki V z Placu łuczniczego, następca Hakownika (ten zostaje do
  szkolenia). Muszkiet z 6 kratek, wolne przeładowanie jak Hakownik. Koszt (tymczasowy):
  24 żywności, muszkiet, 15 kul i 3 prochu, szkolenie 80 s. Nowy towar od V.1: muszkiet z Puszkarza (3 żelaza i drewno).
  Migracja `musketeer` uczy serwer jednostki 41, 41 towarów i A15 (wgrywa właścicielka).
- Salwa oddziału (#1001, ADR 0225): Muszkieterzy i Fizylierzy jednego oddziału strzelają do jednostek naraz. Nabity czeka
  na resztę najwyżej 1 s, a od 4 luf strzał bije o 15% mocniej, w ataku i w obronie. Bez premii i czekania: budynki, bagnet,
  mokry proch i mniejsza grupa. Zmienia bitwę, więc wydanie dostaje nowy `sim_version`. Liczby tymczasowe.
- Kasztelania (#711, ADR 0226): przycisk Zniszczenia pokazuje ruiny po ataku z czasem odbudowy, a po badaniu Kontrminy
  Sprawdź zaznacza na złoto odcinki, pod którymi nikt z załogi nie usłyszy podkopu. Sam podgląd, bez kosztów i zmian na serwerze.
- Strzelec wyborowy (#964, A58, ADR 0136): jednostka specjalna epoki V z Puszkarza. Gwintówka z 10 kratek, wolne
  przeładowanie; wśród wrogów w zasięgu celuje najpierw w machiny oblężnicze i działa (bez pomocników inżynierii),
  potem w strzelców, a bez nich w najbliższego, w ataku i w obronie (hasło „Wyborowy strzał” w wiki). Koszt
  (tymczasowy): 20 żywności, gwintówka, 10 kul i 2 prochu, szkolenie 80 s. Nowy towar od V.1: gwintówka z Puszkarza (4 żelaza i drewno). Migracja `sharpshooter` uczy serwer
  jednostki 42, 42 towarów i A58 (wgrywa właścicielka).
- Bastion (#959, O14, O17, ADR 0139): pięciokątny budynek 2×2 w Obronie, od V.1, za Basztą okrągłą na pasku. Grot
  w jedną z 8 stron obraca przycisk orientacji (na początku grot patrzy od Dworu), a kurtyna łączy się z nim tylko od
  szyi. Limit: 2 przy Dworze V.1, +1 na każdy kolejny poziom Dworu. W bitwie strzela jak baszta (×350% wytrzymałości),
  z O11 ma dwa działa, a z O17 Krzyżowy ogień strzały i kule bije o 25% mocniej i najpierw wrogów pod murem. Koszt
  i liczby tymczasowe. Własny rysunek V.1–V.5. Migracja `bastion` uczy serwer kosztu, poziomów od 21, grotu 0..7
  i limitu (wgrywa właścicielka).
- Husarz (#1254, ADR 0204): szybka jednostka epoki V ze Stajni po A26 Kopia husarska (wymaga A22), następca Rycerza
  konnego (25 żywności, koń, siodło, napierśnik, kopia, miecz; utrzymanie 6/h, udźwig 15). Kopia z 2 kratek to walka
  wręcz. Szarża ×2 w pierwszym uderzeniu, której Pikinier nie łamie; drzewce dalej biją go ×2, więc kontrą zostaje
  Gwardzista. Wiki ma hasło „Szarża”. Migracja `hussar` uczy serwer A26 i jednostki 53 i odrzuca atak z nią z wersji
  symulacji starszej niż 0.29.0 (wgrywa CI po merge'u). Liczby tymczasowe.
- Rajtar (#965, ADR 0205): szybka jednostka epoki V ze Stajni po A27 Pistolet kołowy (wymaga A15), następca Strzelca
  konnego (22 żywności, koń, siodło, 2 pistolety, 10 kul, 2 prochu; utrzymanie 4/h, udźwig 10). Strzela z pistoletu
  z 2 kratek, a po każdym strzale w jednostkę odjeżdża i po chwili wraca (karakol); drzewce biją go jak konnicę,
  w zalanej fosie moknie mu proch. Nowy towar Pistolet robi Puszkarz od V.1 z 2 żelaza i drewna. Wiki ma hasło
  „Karakol”. Migracja `reiter` uczy serwer A27, jednostki 54 i pistoletu i odrzuca atak z nią z wersji symulacji
  starszej niż 0.29.0 (wgrywa CI po merge'u). Liczby tymczasowe.
- Dragon (#1255, ADR 0206): szybka jednostka epoki V ze Stajni po A27, osobna (nie ewolucja); 22 żywności, koń, siodło,
  muszkiet, 10 kul, 2 prochu; utrzymanie 4/h, udźwig 10. Dojeżdża konno (szybkość 5), a przy pierwszym strzale zsiada
  na stałe: pieszo idzie z szybkością 2, bez premii A7, drzewce nie biją go ×2, a Częstokół, kolczatka, doktryna Rycerska i wieża z priorytetem konnicy nie działają na
  niego jak na konnicę. Odznaka oddziału pokazuje wtedy pieszego. Wiki ma hasło „Zsiadanie”. Migracja `dragoon` uczy
  serwer jednostki 55 i odrzuca atak z nią z wersji symulacji starszej niż 0.29.0 (wgrywa CI po merge'u). Liczby
  tymczasowe.
- Artyleria epoki V (#1260, ADR 0212), szkoli ją Prochownia po A14: Moździerz (100 drewna, 30 żelaza, 5 prochu; granaty
  z 4–11 kratek co 6 s w budynki za murami, obszar 3×3, nigdy w Donżon) i Kartauna (180 drewna, 50 żelaza, 7 prochu; kula
  140 z 4–11 kratek co 8 s w mury, bramy, baszty, Bastion i dzieła zewnętrzne, jednostek nie bije, ma Wybicie wyłomu).
  Strzelają od razu, bez rozstawiania. Migracja `age_five_artillery` uczy serwer 58 jednostek i odrzuca atak z nimi
  z wersji symulacji starszej niż 0.29.0 (wgrywa CI po merge'u). Liczby tymczasowe.
- Saper (#1261, ADR 0214): inżynier epoki V z Kuźni po A16 (20 żywności, 5 żelaza). Podkopuje mury 2× szybciej niż Górnik
  i jako jedyny Bastion (60 sapero-sekund); manewr Podkop dalej wymaga A30. Od razu rozbraja pułapki do 2 kratek od siebie.
  Migracja `sapper` uczy serwer jednostki 58 i odrzuca atak z nią z wersji symulacji starszej niż 0.29.0 (wgrywa CI po
  merge'u). Liczby tymczasowe.
- Kontrminy (#1263, ADR 0220): technologia O18 (epoka V, po O15) daje Górnikowi i Saperowi zadanie obrony. Oddział stoi na
  swojej kratce, słyszy podkop do 5 kratek i niszczy go w 20 górniko-sekund (Saper 2× szybciej). Kopiący dostają 40 obrażeń,
  a tego odcinka nie da się już podkopać. Migracja `countermines` uczy serwer O18 i zadania 11 (wgrywa CI po merge'u).
  Liczby tymczasowe.
- Petardier (#1262, ADR 0217): nowa technologia A32 Petarda (epoka V, po A16) i jednostka z Kuźni (15 żywności, 5 żelaza,
  4 prochu). Idzie do bramy, raz zadaje jej albo Barbakanowi 600 obrażeń i ginie, bez straty morale oddziału. Brony nie omija,
  a po fosie zamku ze Śluzą czeka, aż proch wyschnie. Migracja `petardier` uczy serwer A32 i jednostki 59 i odrzuca atak z nią
  z wersji symulacji starszej niż 0.29.0 (wgrywa CI po merge'u). Liczby tymczasowe.
- Strzelec konny (#624, ADR 0198): szybka jednostka epoki IV ze Stajni po A53 (20 żywności, koń, siodło, kusza,
  10 bełtów). Strzela z kuszy w ruchu: strzał nie zatrzymuje jazdy, staje dopiero na odległość strzału od swojego celu,
  a z wrogów w polu widzenia bierze najpierw strzelców. Przeładowuje co 2 s jak Kusznik, bez przebicia pancerza, nie
  odskakuje. Migracja `mounted_crossbowman` uczy serwer jednostki 52 i odrzuca atak z nią z wersji symulacji
  starszej niż 0.29.0 (wgrywa CI po merge'u). Liczby tymczasowe.
- Technologie jednostek epoki IV (#619): w gałęzi Atak są A24 Pika (po A23), A52 Zaciąg drabów (po A48),
  A53 Strzelcy konni (po A8 i A7), A54 Ogniomistrzostwo (po A12 i A3) i A55 Rusznikarstwo (po A12 i A48),
  ze zwykłym kosztem i czasem epoki IV. A55 stawia Rusznikarnię (#620), A24 i A55 dają Pikiniera i Hakownika (#622),
  A52 Draba (#623), A54 Ogniomistrza (#625), A53 Strzelca konnego (#624). Migracja `age_four_unit_techs`
  podmienia drzewko na serwerze (wgrywa właścicielka). Drzewko badań ma od epoki II podzakładki epok jak
  ekran budowy: kolumna I … epoka gracza na lewo od kafelków, a gałąź pokazuje technologie wybranej epoki
  (pusta: „Brak technologii tej epoki”); otwiera się na epoce gracza.
- Technologie Obrony epoki IV (#611): w gałęzi Obrona są O11 Otwory strzelnicze (po A12), O12 Barbakan (po O7)
  i O13 Mury obniżone i pogrubione (po O11), ze zwykłym kosztem i czasem epoki IV. O11 daje Baszcie artyleryjskiej
  działo (#614, #629), O13 odporność Muru obniżonego na kule (#612, #613), a O12 budynek
  Barbakan (#615). O14 Szkoła włoska
  przyjdzie z epoką V (#46). Migracja `defense_techs_age_four` podmienia drzewko na serwerze (na projekcie od 4.12.2026).
- Baszta artyleryjska (#614, rondel): Baszta okrągła od poziomu 16 nazywa się Baszta artyleryjska (kafelek „Rondel”)
  i ma własny rysunek IV.1–IV.5: gruby obwód z otworami strzelniczymi, platforma z działem, ceglany pas, łupkowy daszek
  i proporzec. Z O11 obrońcy ma w bitwie jedno miejsce na działo (`Battle.gun_slots`, tymczasowo).
- Działa obrońcy w basztach (#629, ADR 0081): działo Baszty artyleryjskiej strzela obok strzał, gdy obrońca ma żywą
  Prochownię (prochu nie zużywa). Najpierw bije najbliższą machinę atakującego w zasięgu (artyleria, Taran, Kot, Wieża
  oblężnicza, Wóz bojowy), bez niej najbliższego atakującego: kula 40 obrażeń, zasięg 10 kratek, przeładowanie 5 s,
  inni w obszarze 3×3 dostają 50% (tymczasowo). Kot i Wóz bojowy osłaniają przed kulą. Bitwa się zmienia, więc wydanie
  podbija `sim_version`; migracji serwera nie trzeba.
- Rusznikarnia (#620, A55): pierwszy wytwórca epoki IV, 2×2 z kamienia, stawiana od razu na poziomie 16 (IV.1)
  i ulepszana do 20. Robi hakownice (nowy towar w zbrojowni, ikona 5×5) z 2 żelaza i 1 drewna, bez złota
  (ADR 0033), 13–17 sztuk na godzinę na IV.1–IV.5; bez żelaza stoi. Koszt bazowy 120/80/30 (IV.1 =
  11160/7440/2790) i 65 s, liczby tymczasowe. Hakownice widać w zapasie zbrojowni, zanim zużyje je Hakownik (#622).
  Rysunek w `scripts/gfx/age_iv_building_art.gd` (szary kamień, łupek, komin kuźni, stojak z lufami) jest inny na
  każdym poziomie 16–20 i w 4 stanach. Migracja `gunsmith` uczy serwer rodzaju 43 i 31 towarów (wgrywa właścicielka).
- Wytwórcy w epoce IV (#621): od poziomu 16 (IV.1), obok przepisów epoki III, Kuźnia robi topory żelazne (1 żelazo
  + 1 drewno) i piki (1 żelazo + 4 drewna), Płatnerz napierśniki (2 żelaza + 1 skóra), a Strzałmistrz kule (1 żelazo
  + 1 drewno → 10). Topory, piki i napierśniki po 13–17 na godzinę, kule 40–52 cykle po 10 na IV.1–IV.5, bez złota
  (ADR 0033), liczby tymczasowe. Nowe przepisy są na końcu, więc przy braku żelaza biorą je ostatnie. Cztery nowe
  towary (35 w zbrojowni, ikony 5×5) widać w zapasie, zanim zużyją je Drab (#623), Pikinier i Hakownik (#622) oraz
  działa (#626). Migracja `forge_age_four` uczy serwer nowych przepisów i 35 towarów (wgrana na projekt 4.12.2026).
- Pikinier i Hakownik (#622, ADR 0072): ciężka i strzelecka jednostka epoki IV, następcy Halabardnika (A24, Dom
  drużyny) i Kusznika (A55, Strzelnica); starsi zostają do szkolenia (ADR 0062). Pikinier: HP 90, atak 12, zasięg 2,
  20 żywności + pika + napierśnik, ×2 przeciw konnicy, a szarża Kopijnika łamie się na nim (bez ×2). Hakownik: HP 45,
  atak 24, zasięg 5, 15 żywności + hakownica + 10 kul, przeładowuje 2 s jak Kusznik. Liczby tymczasowe. Proch do
  kosztu Hakownika dopisze Prochownia (#616). Migracja `pikeman_arquebusier` uczy serwer 31 rodzajów jednostek
  (wgrana na projekt 4.12.2026).
- Drab (#623, ADR 0075): lekka jednostka epoki IV, następca Wojownika z toporem (A52, Koszary); Topornik zostaje do
  szkolenia. HP 70, atak 14, szybkość 4, 10 żywności + topór żelazny. Wspina się po drabinie w 70% czasu (2,1 s,
  a obok Drabiniarza 1,4 s) i bije drewno toporem jak Topornik (×1,5, premia A1). Liczby tymczasowe. Migracja
  `mercenary` uczy serwer 32 rodzajów jednostek (wgrana na projekt 4.12.2026).
- Prochownia (#616, ADR 0077, G10 Saletra po A12): wytwórca epoki IV, 2×2 z kamienia, od poziomu 16 (IV.1). Robi proch
  (towar 36. w zbrojowni, ikona 5×5) z węgla drzewnego i saletry (od #643), 13–17 na godzinę na IV.1–IV.5; bez nich stoi.
  Koszt bazowy 120/80/30 i 65 s. Hakownik zużywa teraz 2 prochu. Zburzona w bitwie Prochownia wybucha raz: 60 obrażeń
  każdemu budynkowi i każdej jednostce obu stron o kratkę wokół; sąsiednia Prochownia wybucha łańcuchem, każda raz.
  Rysunek w `age_iv_building_art.gd` (kamienna komora, beczki, znak ostrzegawczy) jest inny na każdym poziomie.
  Liczby tymczasowe. Migracja `powder_house` uczy serwer rodzaju 44, G10, 36 towarów i prochu Hakownika (wgrana
  na projekt 4.12.2026).
- Puklerz żelazny (#534, ADR 0079): Kuźnia od poziomu 16 (IV.1) robi go z 2 żelaza i 1 drewna, 13–17 na godzinę
  na IV.1–IV.5 (towar 37. w zbrojowni, ikona 5×5). W zamku epoki IV Puklerznik płaci mieczem i puklerzem żelaznym
  zamiast miecza i drewnianej Tarczy (3 żelaza pośrednio); statystyki bez zmian (#748). Liczby tymczasowe. Migracja
  `iron_buckler` uczy serwer 37 towarów i kosztu według epoki zamku (wgrana na projekt 4.12.2026).
- Ogniomistrz (#625, ADR 0077): jednostka specjalna epoki IV z Prochowni (A54), tylko do ataku. HP 50, atak 20,
  zasięg 4, 15 żywności + 2 prochu + 2 smoły. Garnek bije obszar 3×3 jak machiny (jednostki połowę), drewno ×2,
  i podpala drewniane budynki w obszarze; kamienia nie podpala. Liczby tymczasowe. Migracja `fire_master` uczy serwer
  33 rodzajów jednostek (wgrana na projekt 4.12.2026).
- Działa epoki IV (#626, ADR 0078): Taraśnica i Bombarda po A13 Bombardy, Kolubryna po A14 Kule żeliwne, wszystkie
  z Prochowni za drewno, żelazo i proch (60/15/2, 80/25/3, 150/40/5), utrzymanie 4/6/8 żywności, szkolenie 120 s.
  Kule biją budynki według tabeli materiałów (ADR 0076). Taraśnica strzela jak zwykły strzelec co 3 s, Kolubryna bije
  najbliższy budynek, a bez niego wroga, co 5 s, Bombarda tylko mury, palisady i bramy co 7 s; Kolubryna i Bombarda
  wykonują Wybicie wyłomu. W obronie nie walczą. A13 i A14 są w drzewku. Liczby tymczasowe. Migracja
  `artillery_age_four` uczy serwer 36 rodzajów jednostek oraz A13 i A14 (na projekcie `castle_defender` od 4.12.2026).
- Wóz bojowy (#627, ADR 0080, A25 Tabor wozowy po A12): inżynieria epoki IV z Kuźni za 120 drewna, 20 żelaza, konia
  i uprząż, utrzymanie 4 żywności, szkolenie 90 s. HP 350, atak 6, zasięg 4, szybkość 1; strzela jak strzelec.
  Ruchoma osłona: 4 najbliżsi strzelcy atakującego o kratkę od wozu dostają −50% obrażeń od strzał, kul i smoły
  (wręcz pełne), osłony kilku wozów się nie sumują. W planie ataku wóz ma Osłonę po A25 (idzie przy oddziale, ale
  strzałów nie przejmuje). W obronie nie walczy. Liczby tymczasowe. Migracja `war_wagon` uczy serwer 37 rodzajów
  jednostek, A25 i Osłony wozem (wgrana na projekt 4.12.2026).
- Rycerz konny (#469, ADR 0091): szybka jednostka epoki III, następca Kopijnika (A51 Rycerstwo, Stajnia); Kopijnik
  zostaje do szkolenia. HP 240, atak 30, szybkość 5, 25 żywności + koń, siodło, zbroja płytowa, kopia i miecz
  (4 żelaza pośrednio), utrzymanie 2 żywności, szkolenie 75 s. Szarża ×2 w pierwszym uderzeniu jak u Kopijnika, łamie
  się na Pikinierze, Mistrz konnicy ją podnosi. Braki towarów w panelu rekrutacji pokazują liczbę tylko powyżej 1.
  Liczby tymczasowe. Powrót konia do magazynu: #795. Migracja `knight` uczy serwer 38 rodzajów jednostek (wgrana na
  projekt 4.12.2026).
- Kamienne budowle epoki III (#103, PR 1 z 9, ADR 0026, `scripts/gfx/age_iii_building_art.gd`): od poziomu 11
  Palisada to Mur kurtynowy, Wieża to Baszta czworoboczna, Brama to Brama z broną, a Wieża grodowa to Donżon
  (`BuildingTypes.name_of` / `short_name_of` z poziomem). Te budowle oraz Wał i Fosa sucha mają kamienny rysunek
  z wapienia i dachówki na każdym poziomie 11–15 i w 4 stanach zniszczeń; Mur kurtynowy jest gruby jak wał.
  Od poziomu 11 mur, baszta i donżon są z kamienia (`BuildingTypes.is_wooden_at`): topór nie ma przeciw nim
  premii, a Podpalacz i ogień ich nie biorą. Brama z broną zostaje drewniana.
- Donżon rośnie z epoką (#103, ADR 0027): stoi na pierwszym poziomie epoki zamku (1 / 6 / 11, na karcie „poziom
  1 / 2 / 3”) i podnosi się sam, za darmo, gdy Dwór kończy przebudowę na nową epokę (`BuildGrid.sync_keep_level`,
  także przy wczytaniu starego zapisu). Nazwy: Wieża grodowa, Wieża na kopcu, Donżon. Wytrzymałość w bitwie liczy
  się z poziomu (epoka II ×4,6, III ×12,6, tymczasowe). Migracja `keep_by_age` przyjmuje donżon nie wyższy niż
  epoka zamku i bez kosztu ani czasu budowy.
- Technologie Obrony epoki II i III (#442, #103 PR 2 z 9, ADR 0026): w drzewku O5 Hurdycje (epoka II, po O1),
  O6 Blanki i krenelaż (III, po G6), O7 Brona i most zwodzony, O8 Baszta okrągła (III, po O6), O9 Machikuły
  (III, po O5 i O6) i O10 Fosa wodna (III, po O3 i O6); bada je Dwór. Działają O5 i O6: obrońca na stanowisku
  (mur, wieża, Kopiec, donżon) dostaje od strzał 60% obrażeń, z O5 54%, z O6 45%, z obiema 40%
  (`Battle.station_arrow_damage`, `BattleConfig.O5_WALL_ARROW_PERCENT` / `O6_WALL_ARROW_PERCENT`, tymczasowe).
  O9 (#445, ADR 0187): Mur, baszty i Brama od poziomu 11 co 2 s zadają 12 HP każdemu atakującemu pod murem
  (`Battle._machicolations`, tymczasowe). O7, O8 i O10 niżej. Badania epoki III kosztują 1600/1200/800/0 i trwają 2 h (tymczasowe).
  Migracja `defense_techs_age_three` powtarza drzewko, koszt i czas epoki III na serwerze.
- **Brona** (#443, #103 PR 3 z 9, ADR 0057, liczby tymczasowe): Brama z broną (Brama od poziomu 11) obrońcy z O7 przy
  pierwszym wyłamaniu w bitwie (cios, ogień, machina) nie pada, tylko opada brona i brama wraca z 50% max HP
  (`BattleConfig.O7_PORTCULLIS_HP_PERCENT`); ogień na niej gaśnie, a drugi upadek ją burzy. Konnica obrońcy dalej
  przez nią wyjeżdża, naprawa podnosi ją do pełna. W bitwie w przejeździe widać opuszczoną kratę
  (`BattleView.draw_portcullis`). Bez migracji, zmiana bitwy wchodzi z nowym `sim_version`.
- **Fosa wodna** (#446, #103 PR 6 z 9, ADR 0037, liczby tymczasowe): odcinek 1×1 w Umocnieniach (za Fosą suchą),
  od III.1 po O10, ulepszany do III.5, stoi wszędzie. Taran atakującego jej nie przejedzie (jego siatka dróg ma
  kratkę fosy zamkniętą, więc fosa przed bramą odcina go od bramy), a pozostali atakujący idą po niej wpław z 25%
  szybkości (`BattleConfig.WATER_MOAT_SPEED_PERCENT`). Obrońca, także konnica w Wypadzie i w polu, przechodzi ją bez
  spowolnienia (osobna siatka dróg konnicy obrońcy). Atakujący w wodzie dostaje od strzał i kul obrońcy o 10% (III.1)
  do 29% (VI.5) więcej, poza kładką Cieśli (#1271, ADR 0195). Nie rani (kolce O3 są tylko w suchej), nie da się jej zburzyć,
  nie płonie i nie liczy się do Siły celu PvP. Koszt III.1 320/640/480 (Dr/Ka/Ży), 10 s poziomu bazowego, czas
  jak umocnienia (III.1 ok. 53 min). Rysunek z wody i wapienia ma skarpę od strony bez sąsiedniej fosy (maska
  N/E/S/W, łączy się z fosą wodną i suchą), inny na każdym poziomie i w 4 stanach. Migracja `water_moat` uczy serwer
  rodzaju 39.
- **Baszta okrągła** (#444, #103 PR 4 z 9, liczby tymczasowe): baszta 2×2 w Umocnieniach (za Wieżą), od III.1 po O8,
  ulepszana do III.5. Stoi w linii muru jak Baszta czworoboczna (`BuildingTypes.is_tower`: zastępuje odcinki muru,
  łączy się z nimi, stanowiska strzelców +2 zasięgu, Kopiec, doktryna Murów), jest z kamienia i ma wytrzymałość ×300%
  (czworoboczna ×250%). Strzela jak czworoboczna (6 obrażeń, zasięg 6), ale bez martwego pola: bez celu z priorytetu
  gracza bierze najpierw najbliższego wroga pod murem, czyli na kratce stykającej się bokiem albo po skosie z żywym
  murem, bramą albo basztą (`Battle.under_wall`: górnicy, piechota przy drabinie i Wieży oblężniczej, Taran). Koszt
  III.1 4160/1920/1280 (Dr/Ka/Ży), czas jak Baszta (III.1 9 h 10 min, III.5 22,5 h). Liczy się do Siły celu PvP.
  Rysunek z wapienia na planie koła, z pomostem, blankami i stożkowym dachem, inny na każdym poziomie i w 4 stanach.
  Migracja `round_tower` uczy serwer rodzaju 41 (koszt, czas, O8, poziomy od 11, siła umocnień).
- **Miejsca kolejki budowy za złoto i Dom kasztelana** (#447, #103 PR 7 z 9, ADR 0042, liczby tymczasowe): przycisk
  z ceną w ekranie Kolejka (zakładka Budynki) kupuje od razu jedno miejsce czekające. Pierwsze kosztuje 100 zł,
  każde kolejne 25% więcej (100, 125, 156, 195), najwyżej 4, czyli kolejka rośnie z 4 do 8 zleceń. Działa od epoki I,
  a miejsca zostają na stałe. Dwie budowy naraz daje U6 (ADR 0216). Pałacu nie ma jako osobnego
  budynku: Dwór od poziomu 11 nazywa się Dom kasztelana. Powiadomienia o budowie obejmują całą kolejkę (z U6 do 9 zleceń). Migracja
  `queue_slots` pilnuje na serwerze liczby miejsc i zleceń oraz liczy cenę miejsc w bilansie i pokryciu złota.
- Technologie produkcji żelaza epoki III (#461): w drzewku G22 Węglarstwo (III, po G1), G23 Górnictwo rudy
  (III, po G4 i G22), A48 Kowalstwo (III, po G23), A49 Płatnerstwo i A50 Szermierka z puklerzem (III, po A48),
  A51 Rycerstwo (III, po A49 i A22), A8 Kusza z korbą (III, po A2 i A48) i U13 Zielarnia (III, po U2 i U3),
  a także U2 Zielarstwo (I) i U3 Wiara (II, po U1). Efekty (budynki, jednostki, żelazo, morale) wejdą
  w osobnych ticketach. U2 działa od #108 (niżej), U13 od #470. Ekran drzewka ma 9 kolumn kafelków, żeby 26 technologii Ataku zmieściło się w 3 rzędach.
  Migracja `iron_techs_age_three` powtarza drzewko na serwerze.
- **Ranni po bitwie** (#108, ADR 0058): z U2 Zielarstwo po ataku (bot, PvP) i obronie przed falą 10% poległych
  wraca do swojego oddziału, zaokrąglone w dół osobno w każdym oddziale (4 polegli → 0, 10 → 1). Zwiad nie leczy.
  Okno wyniku ataku pokazuje „Ranni wrócili: N”. Przy stratach od serwera (#427) leczenie liczy serwer z procentu
  zapisanego przy starcie ataku (`attacks.attacker_wounded_pct`, migracja `wounded_return`, jeszcze niewgrana).
- **Kapliczka i Kaplica** (#391, ADR 0059, liczby tymczasowe): kratka 1×1 w zakładce Wojsko po U1 Wiec grodowy
  (60 Dr, 40 Ka, 10 Ży, 40 s). Od poziomu 6 (II.1) to murowana Kaplica; przebudowa wymaga U3 Wiara i Dworu w epoce
  II (karta: „Wymaga: U3 Wiara”). Załoga dostaje na start bitwy +1 morale za poziom (najwyżej +10, liczy się jedna,
  najwyższa), a U3 osobno +10 (`BattleConfig.defender_morale_bonus`); obrona przed falą i w PvP, nie przy ataku.
  Rysunki w `scripts/gfx/age_ii_building_art.gd`. Migracja `chapel` (wgrana na `castle_defender` 2.12.2026) uczy serwer rodzaju 42
  (koszt, czas, U1, U3 dla poziomu 6+).
- **Karczma** (#525, ADR 0242, liczby tymczasowe): 2×2 w zakładce Wojsko, jedna na zamek, bez technologii (80 Dr, 20 Ka, 40 Ży,
  45 s). Oddział załogi, którego morale spadło poniżej progu, walczy jeszcze 5 s i 1 s za poziom (najwyżej 15 s), raz w bitwie
  i tylko w obronie (`Battle.emboldened`, kufel nad odznaką). Migracja `tavern` uczy serwer rodzaju 70.
- **Częstokół** (#390, ADR 0092, liczby tymczasowe): kratka 1×1 w zakładce Umocnienia po O4 Częstokół (Obrona,
  epoka II, wymaga O3), stawiana od razu na II.1 (170 Dr, 85 Ży, 10 s × 110 jak umocnienia) i ulepszana tylko
  do II.5 (`BuildConfig.LAST_LEVEL`). W bitwie przechodnia jak Fosa sucha i nie do zburzenia: konnica atakującego
  traci na niej 6/8/10/12/14 HP/s i idzie 2× wolniej (z kolczatkami 4×), piechoty i obrońcy nie rusza. Rysunki
  w `scripts/gfx/age_ii_building_art.gd`. Migracja `stakes` (wgrana 04.12.2026) uczy serwer rodzaju 48 i O4.
  Stawia się go odcinkami 1–3 kratek jak fosy (ADR 0193); migrację `stakes_segments` wgrywa CI po merge'u, przed wydaniem klienta.
- **Powroźnik i lina** (#819, ADR 0101, liczby tymczasowe): pierwszy wytwórca epoki II (zakładka Wytwórcy, 2×2, za
  Cięciwiarzem) po G29 Powroźnictwo (Gospodarka, epoka II, wymaga G20), stawiany od razu na II.1 (680 Dr, 170 Ży,
  czas jak Cięciwiarz). Robi linę z 3 lnu z Pola lnu, 8–15 na godzinę na II.1–II.5, bez surowców i złota. Linę
  zużywa przy szkoleniu Taran (1, obok 2 mokrych skór) i Perriera (2). Rysunek to długa szopa z liną między słupkami
  i zwojem (`BuildingArt`, kształt `LONG`), ikona towaru w `PixelIcons.GOODS`. Migracja `ropemaker` jest na projekcie
  `castle_defender` (5.12.2026, za zgodą właścicielki), więc serwer przyjmie zapis z 38 towarami i budynkiem 49.
- **Nowy budynek od wybranej epoki zamku** (#664, ADR 0064): karta budowy ma w dolnym rzędzie przełącznik
  „Od epoki” (I–IV, od epoki rodzaju do epoki Dworu, domyślnie epoka zamku), a tryb budowy przycisk „Epoka N”
  w kolumnie. Nowy budynek staje od razu na pierwszym poziomie wybranej epoki (np. Palisada jako Mur kurtynowy na 11)
  za sumę kosztów i czasów poziomów od startu rodzaju (Palisada na 11: 2530 Dr, 630 Ży), jednym zleceniem;
  anulowanie oddaje całość. Wcześniejszej epoki nie blokujemy, Kaplica od II.1 tylko po U3. Migracja
  `build_from_age_level` (wgrana na projekt 3.12.2026) liczy na serwerze to samo dla zlecenia na placu budowy.
- **Węglarz i Kopalnia rudy** (#462, liczby tymczasowe): pierwsi wytwórcy epoki III (zakładka Wytwórcy, 2×2).
  Węglarz (po G22) robi węgiel drzewny z drewna (3 Dr → 1 węgiel, 17–25 na godzinę na III.1–III.5), a Kopalnia
  rudy (po G23, bez wymagań terenu) żelazo z kamienia i węgla (2 Ka + 1 węgiel → 1 żelazo, 8–12 na godzinę).
  Węgiel i żelazo to towary w zbrojowni (limit 1000, nie ma ich na pasku surowców i nie da się ich złupić);
  brak wejścia albo pełna zbrojownia zatrzymuje produkcję, także offline. Oba stawia się od razu na poziomie
  1/5 epoki III (narastająco 11, jak Młyn w epoce II): Węglarz za 2560/640/640, Kopalnia za 3200/1280/960
  (Dr/Ka/Ży). Opis budynku podaje zużycie („Zużywa: 51 Dr/h”), a kolejka pisze „nowy” zamiast „poz. II.5→III.1”
  (także przy Młynie). Węglarz jest z drewna, Kopalnia z kamienia. Rysunki w `scripts/gfx/age_iii_building_art.gd`,
  inny na każdym poziomie i w 4 stanach. Żelazo zużywają Kuźnia (#463), Płatnerz (#464), Warsztat kuszniczy
  i Strzałmistrz od III.1 (#465). Migracja `iron_producers` uczy serwer nowych budynków, towarów i zużycia.
- **Kuźnia** (#463, liczby tymczasowe): wytwórca epoki III po A48 Kowalstwo (zakładka Wytwórcy, 2×2, z kamienia,
  bez wymagań terenu). Robi tylko broń z żelaza: miecz (1 żelazo + 1 Dr) i halabardę (1 żelazo + 3 Dr), każdy
  8–12 sztuk na godzinę na III.1–III.5; poziom tylko przyspiesza, oba przepisy działają od III.1. Bez żelaza albo
  drewna produkcja stoi, pełna zbrojownia też ją zatrzymuje. Na pełnym tempie Kuźnia zjada 16–24 żelaza na godzinę,
  więcej, niż daje jedna Kopalnia. Stawia się ją od razu na III.1 za 3200/1920/960 (Dr/Ka/Ży), 55 s poziomu bazowego.
  Miecze i halabardy leżą w zbrojowni (z ikonami) do czasu Puklerznika (#468) i Halabardnika (#466); pancerze robi
  Płatnerz (#464). Rysunek w `scripts/gfx/age_iii_building_art.gd`: palenisko z żarem i kowadło, inny na każdym
  poziomie i w 4 stanach. Migracja `forge` uczy serwer Kuźni i 26 towarów.
- **Płatnerz** (#464, ADR 0033, liczby tymczasowe): wytwórca epoki III po A49 Płatnerstwo (zakładka Wytwórcy, 2×2,
  z kamienia, bez wymagań terenu). Robi pancerze z żelaza i skóry, bez złota: kolczugę (2 żelaza + 1 skóra) i zbroję
  płytową (3 żelaza + 1 skóra), każdą 8–12 sztuk na godzinę na III.1–III.5; oba przepisy działają od III.1. Bez żelaza
  albo skóry produkcja stoi, pełna zbrojownia też ją zatrzymuje. Na pełnym tempie Płatnerz zjada 40–60 żelaza na godzinę.
  Stawia się go od razu na III.1 za 3520/2240/960 (Dr/Ka/Ży), 60 s poziomu bazowego. Kolczugi (dla Pawężnika
  i Halabardnika, #466) i zbroje płytowe (dla Rycerza konnego, #469) leżą w zbrojowni z ikonami. Rysunek
  w `scripts/gfx/age_iii_building_art.gd`: stojaki z kolczugą i zbroją, inny na każdym poziomie i w 4 stanach.
  Zakładka Wytwórcy ma podzakładki epok I, II i III (kolumna przycisków po lewej): kafelki pokazują tylko wytwórców
  wybranej epoki, a epoka II, która nie ma jeszcze własnych wytwórców, pisze „Brak wytwórców tej epoki”. Migracja
  `armorer` uczy serwer Płatnerza i 28 towarów.
- **Warsztat kuszniczy** (#465, liczby tymczasowe): wytwórca epoki III po A8 Kusza z korbą (zakładka Wytwórcy,
  podzakładka III za Płatnerzem, 2×2, z kamienia, bez wymagań terenu). Robi kuszę z 2 Dr, 1 żelaza i 1 cięciwy,
  8–12 sztuk na godzinę na III.1–III.5. Bez żelaza albo cięciwy produkcja stoi, pełna zbrojownia też ją zatrzymuje.
  Stawia się go od razu na III.1 za 3200/1920/960 (Dr/Ka/Ży), 55 s poziomu bazowego. Strzałmistrz od III.1 dostaje
  dwa przepisy obok kościanego: strzały z żelaznym grotem (1 Dr + 1 żelazo + 2 pióra → 10 strzał) i bełty
  (1 Dr + 1 żelazo + 1 pióro → 10 bełtów), oba po ok. 25 cykli na godzinę, czyli ok. 25 żelaza na godzinę na przepis
  (więcej, niż daje jedna Kopalnia). Kusze i bełty leżą w zbrojowni z ikonami; Kusznik ich jeszcze nie zużywa (#467),
  a wieże dalej strzelają strzałami (kara bez bełtów: #504). Rysunek w `scripts/gfx/age_iii_building_art.gd`: ława
  z kuszą i szpula cięciwy, inny na każdym poziomie i w 4 stanach. Migracja `crossbow_workshop` uczy serwer warsztatu,
  nowych przepisów Strzałmistrza i 30 towarów.
- **Pawężnik i Halabardnik** (#466, ADR 0038, liczby tymczasowe): ciężkie jednostki epoki III z Domu drużyny.
  Pawężnik (A8) kosztuje 20 Ży, tarczę i kolczugę, ma HP 110, atak 4 i ścianę tarcz Tarczownika (−40% strzał dla
  siebie i sąsiadów). Halabardnik (nowa technologia A23 Halabarda, wymaga A8) kosztuje 20 Ży, halabardę i kolczugę,
  ma HP 85, atak 15, zasięg 2 i drzewce (×2 przeciw konnicy). Kolczuga to 2 żelaza, halabarda 1, więc ciężkie III
  zużywają 2–3 żelaza. Bez towaru nie ma rekrutacji. To ewolucje: następca stoi na liście za Tarczownikiem
  i Drużynnikiem, których da się dalej szkolić (#663, ADR 0062), więc Dom drużyny w epoce III ma 4 kafelki. Ikony 5×5: pawęż
  i halabarda. Ekran Badań ma 10 kolumn (Atak: 28 technologii), a pasek zapasu w Wojsku mieści 18 towarów.
  Wytyczne kolejnych ścieżek ewolucji: #519. Migracja `halberdier_pavisier` uczy serwer 18 jednostek i A23.
- **Kusznik** (#467, ADR 0041, liczby tymczasowe): strzelec epoki III ze Strzelnicy po A8. Kosztuje 15 Ży, kuszę
  i 10 bełtów (2 żelaza pośrednio), ma HP 45, atak 16, zasięg 7, utrzymanie 2/h. Strzela co 2 s (wolne
  przeładowanie), a bełt bije ciężkich ×1,5 zamiast ×1,25. Ściana tarcz i mury chronią przed bełtami normalnie.
  Bez kuszy i bełtów nie ma rekrutacji. Po A47 Strzelec z łukiem refleksyjnym staje obok Łucznika (Łucznika da się
  dalej szkolić, ADR 0062), więc Strzelnica w epoce III ma 3 kafelki: Łucznik, Strz. refl. i Kusznik. Ikona 5×5 to kusza, a w bitwie leci krótszy bełt. Pasek zapasu
  w Wojsku (18 komórek) przy 20 towarach jednostek pokazuje najpierw brakujące i leżące w zbrojowni.
  Migracja `crossbowman` uczy serwer 19 jednostek.
- **Puklerznik** (#468, ADR 0044, liczby tymczasowe): lekka piechota epoki III z Koszar po A50. Kosztuje 15 Ży,
  miecz z Kuźni i drewnianą tarczę od Wytwórcy zbroi skórzanych (1 żelazo pośrednio), ma HP 60, atak 13, szybkość 4
  (najszybsza piechota), utrzymanie 1/h. Bez własnej mechaniki: przeciw strzelcom bije ×1,5 jak cała klasa lekka.
  Nikogo nie zastępuje, więc epoka III ma już jednostkę lekką. Ikona 5×5 to puklerz z umbem i miecz. W zamku
  epoki IV płaci puklerzem żelaznym z Kuźni zamiast Tarczy (#534, ADR 0079). Migracja `buckler_swordsman` uczy serwer
  20 jednostek.
- **Cieśla, Drabiniarz i Kot** (#105 PR (a), ADR 0046, liczby tymczasowe): inżynieria z Koszar. Cieśla (epoka I,
  10 Ży, HP 45, atak 3) w ataku stawia w 10 s kładkę na kratce fosy suchej albo wodnej: tam atakujący już nie zwalniają,
  a kolce O3 nie ranią (Taran dalej nie przejedzie fosy wodnej). W obronie sam, bez zadania, naprawia najbliższą
  uszkodzoną palisadę albo bramę do 6 kratek, 2 HP/s, najwyżej do pełnej wytrzymałości. Drabiniarz (epoka II, A5,
  10 Ży i 15 Dr, HP 50, atak 4) do 2 kratek od wspinającego się skraca wspinanie po drabinie z 3 s do 2 s i sam umie
  Szturm z drabinami, więc idzie ze wspinającymi się. Kot
  (epoka II, A6, 50 Dr i 2 mokre skóry, HP 250) nie walczy: Taran, Kopacz i Cieśla do 1 kratki od niego dostają
  −60% obrażeń od strzał, wież i smoły. Osłonę mogą wykonać także Kot i Taran, już po A6 (piechota dalej po A21).
  Utrzymanie: Cieśla i Drabiniarz 1, Kot 4, Taran 5 Ży/h (było 0). Widok wszystkich jednostek w Wojsku ma zakładki
  osiągniętych epok I, II i III (domyślnie bieżąca), każda z jednostkami swojej epoki. Migracja `siege_engineering`
  uczy serwer 23 jednostek, a `cover_engines` Osłony Kota i Tarana po A6.
- **Artyleria** (#105 PR (b), ADR 0046, liczby tymczasowe): Balista (epoka I, A35, Koszary, 40 Dr i cięciwa) strzela
  bełtem z 8 kratek co 2 s i przebija ścianę tarcz. Perriera (epoka II, A36, Koszary, 60 Dr) bije najpierw palisady
  i drewno, obszar 3×3 (jednostki 50%), co 3 s. Mangonela (epoka III, A9, Kuźnia, 80 Dr i 10 żelaza) bije budynki
  wewnątrz murów, obszar 3×3, co 4 s. Trebusz (epoka III, A9, Kuźnia, 120 Dr i 20 żelaza) bije tylko mury, palisady
  i bramy (80) co 6 s, nigdy jednostek. W obronie artyleria nie walczy (siła 0). Utrzymanie 3, 5, 6 i 8 Ży/h, łup 0.
  Nowe technologie A35 Balista, A36 Machina naciągowa i A9 Machiny przeciwwagowe; ekran Badań ma 11 kolumn (Atak:
  31 technologii). Ikony 5×5 i kamień w locie z palety. Migracja `artillery` uczy serwer 27 jednostek i 3 technologii.
- **Wieża oblężnicza i Górnik** (#105 PR (c), ADR 0046, liczby tymczasowe), ostatnia część #105, z Kuźni w epoce III.
  Wieża oblężnicza (A10 Wieże oblężnicze, 150 Dr i 2 mokre skóry, HP 400, utrzymanie 10) nie walczy: jedzie pod
  najbliższy odcinek muru (albo wskazany w rozkazie), staje przy nim i przyjmuje ostrzał; w obronie stoi (siła 0).
  Wprowadzanie piechoty na mur to manewr z #458. Górnik (A30 Sztuka minierska, 15 Ży, HP 60, atak 6, utrzymanie 1)
  bije wręcz, broni zamku i jest osłaniany przez Kota; Podkop to #460. Ekran Badań: Atak ma 33 technologie (11 × 3).
  Migracja `siege_tower_miner` uczy serwer 29 jednostek oraz A10 i A30.
- **Doktryny zamku** (#107, ADR 0047, liczby tymczasowe): S5 Doktryna (epoka III, Specjalne, wymaga S3, bada Dom
  zwiadowców) daje jedną aktywną doktrynę. Rycerska: konnica atakującego +20% szybkości (razem z A7) i obrażeń.
  Murów: wał, mur, pomost, baszta i strażnica obrońcy +15% wytrzymałości (razem z Gospodarzem grodu, brama bez
  premii), w PvP i falach PvE. Kupiecka: +15% łupu z gracza (razem z Łupieżcą) i +10% złota z zamków-botów i fal.
  Zbadany kafelek S5 ma skrót aktywnej doktryny i otwiera okno 3 doktryn: pierwszy wybór darmowy, każda zmiana
  100 zł i blokada 8 h. Wszystko pilnuje serwer (migracja `castle_doctrine`, kolumny `doctrine_changed_at`
  i `doctrine_paid`). Symulacja się zmienia, więc wydanie potrzebuje nowego packa weryfikacji. Druga doktryna
  z S13: #538.
- **Wybicie wyłomu** (#459, część #106, ADR 0049): manewr 9 epoki III po A9 dla Perriery, Mangoneli i Trebusza (bez
  Balisty), z obowiązkowym celem. Machiny podchodzą na pełny zasięg od wskazanego odcinka wału, palisady, Pomostu albo
  bramy i biją tylko go (także Mangonela, obszar 3×3 zostaje). Upadek odcinka to wykonane zadanie („start po oddziale”),
  potem machiny same wybierają cele. Inna jednostka albo cel bez odcinka muru: Szturm frontalny. Migracja `breach`
  uczy serwer manewrów 0..9 (epoka III, A9).
- **Wieża oblężnicza** (#458, część #106, ADR 0049): manewr 10 epoki III po A10 dla piechoty lekkiej i ciężkiej,
  która wskazuje oddział z Wieżą (`escort`, jak Osłona; ekran planu przełącza Wieże ponownym wyborem). Do 6 piechurów
  jedzie w Wieży i nikt ich nie trafi, reszta idzie obok. Gdy Wieża dotknie muru, co sekundę jeden piechur schodzi za
  mur (najpierw jadący, potem idący obok) i zadanie jest wykonane. Rozbita Wieża wysadza jadących na swojej kratce,
  a dalej idą jak w Szturmie z drabinami (tak samo oddział bez żywej Wieży). Wieża jeździ drogami Tarana, więc fosa
  wodna ją zatrzymuje. Inna jednostka: Szturm frontalny. Liczby TYMCZASOWE. Migracja `siege_tower_manoeuvre` uczy
  serwer manewrów 0..10 (epoka III, A10).
- **Podkop** (#460, ostatnia część #106, ADR 0049): manewr 11 epoki III po A30 tylko dla Górnika, z obowiązkowym celem.
  Górnicy idą pod wskazany odcinek wału, palisady albo Pomostu (bez bramy) od zewnątrz murów i kopią, stojąc przy nim,
  bez walki (chroni ich tylko Kot). Po 60 górniko-sekundach (3 Górników: 20 s, TYMCZASOWE) odcinek wali się w wyłom,
  co budzi Rezerwę i Odwrót do donżonu i jest wykonanym zadaniem; potem Górnicy walczą jak bez rozkazu. Naprawy Cieśli
  nie cofają podkopu, fosa wodna go nie blokuje, a pod kopanym odcinkiem rośnie kupka ziemi. Inna jednostka, brama
  albo cel bez muru: Szturm frontalny. Migracja `mining` uczy serwer manewrów 0..11 (epoka III, A30). Tym #106 jest
  skończone: są wszystkie manewry i zadania do epoki III.
- Wytwórcy pracują także po wyłączeniu gry (#508): naliczanie liczy przepisy w kolejności `GoodsConfig.RECIPES`,
  więc po nieobecności żelazo z Kopalni od razu trafia do Strzałmistrza (żelazne strzały i bełty), a cały łańcuch
  zużywa nie mniej niż przy grze włączonej. Gdy żelaza brakuje, Kuźnia, Płatnerz i Warsztat kuszniczy biorą je
  przed Strzałmistrzem. Serwer liczy w tej samej kolejności przepisów, więc bez migracji.
- Manewry i zadania obrony epok II–III (#106, ADR 0030, część): manewr Osłona (epoka II, A21 Ściana tarcz,
  piechota) idzie przy wskazanym oddziale tempem wolniejszego i bierze strzały wież i strzelców celujących do 2 kratek
  od niej; Fałszywy atak (epoka III, nowa A11 Pozorowany odwrót) walczy 15 s pod wskazanym odcinkiem i wraca na start,
  co liczy się jako wykonanie zadania. Zadania obrony Rezerwa (epoka III, nowa O26 Odwody: czeka przy donżonie, idzie
  do wyłomu albo wroga na murze lub pod murem i wraca) i Odwrót do donżonu (epoka III, nowa O27 Ostatnia linia: po
  pierwszym wyłomie albo wrogu w środku strzelcy na donżon, reszta pod niego). Liczby w `BattleConfig` (`COVER_*`,
  `FEINT_S`, `THREAT_TICKS`) są tymczasowe. Wieża oblężnicza (#458), Wybicie wyłomu (#459) i Podkop (#460)
  mają już jednostki z #105 (Wieża oblężnicza, Trebusz, Górnik) i mogą ruszyć.

- `scripts/gfx/pixel_canvas.gd` (`PixelCanvas`): prymitywy rysowania w rzucie z góry: dach dwuspadowy,
  jednospadowy, namiotowy i czterospadowy (stóg), pomost z desek, stos bali, komin, proporzec, obwódka
  i dithering 2×2.
  Faktura idzie przez `hash2`, a światło pada z lewej góry (połacie od północy i zachodu są jasne).
- `scripts/gfx/building_art.gd` (`BuildingArt`): budynki w rzucie z góry, każdy z 5 poziomami o różnym
  wyglądzie, i 4 stany zniszczeń: cały, pęknięcia, wyrwa, gruz. Obraz ma dokładnie rozmiar kratek
  budynku, więc nic nie zasłania sąsiadów, a wysokość oddaje cień na południowy wschód (dłuższy
  za wieżą, donżonem i Strażnicą, krótki za murem i polem lnu).
  - **Dachy:** chaty, Dwór i warsztaty wytwórców mają strzechę z kalenicą wzdłuż dłuższego boku, warsztaty
    wojska płaski pomost z desek w ramie z belek, a rybak stóg czterospadowy. Wieża i donżon mają dach
    namiotowy, wieża niżej pomost z desek. Rodzaj warsztatu rozpoznaje się po rekwizycie z prawej (kadź,
    tarcza, rama ze skórą, koń przy żłobie...).
  - **Umocnienia:** korona wału (z darnią, fosą, palikami albo płotem) i wierzchy pali palisady z jasną
    stroną od północy. Wał i palisada mają autotiling: odcinek 1×1 to środek plus ramię do każdego sąsiada
    z maski N/E/S/W (16 wariantów), a ramiona dochodzą do krawędzi kratki, więc dowolny kształt łączy się
    bez dziur. Wyrwa wybija bloki 2×2, a gruz leży na kształcie odcinka.
  - **Przybudówki (`Lean`):** chata i warsztaty przy murze dochodzą do niego korpusem i mają dach
    jednospadowy z kalenicą przy murze (wariant wschodni to lustro zachodniego z poprawionym światłem).
    Dwór, wieża, brama, mury i pole lnu zostają bez zmian.
- `scripts/gfx/terrain_renderer.gd` (`TerrainRenderer`, ożywiony w #150): trawa w 4 odcieniach wysokości
  z ziarnem i źdźbłami. Na styku wysokości odcień liczy się z interpolacji środków kratek z szumem,
  więc wzgórze ma miękkie, poszarpane zbocza zamiast schodków. Na trawie są ozdoby z seeda: kępki,
  kwiatki (czerwone, żółte), kamienie i krzaki (`decor_at`). Przy wodzie rośnie trzcina, a ścieżki
  i rzeka mają poszarpane brzegi i zaokrąglone narożniki. Cała mapa liczy się raz, ok. 40 ms (komputer).
- `scripts/gfx/ambient_view.gd` (`AmbientView`, #150, #36): dym z kominów (Dwór i smolarnia zawsze, chaty
  i warsztaty co drugi) i błyski na wodzie. Życie w zamku (#36): mieszkańcy (do 10, dwa na trzy gotowe domy
  i warsztaty z hasha pozycji) chodzą tam i z powrotem po wolnych kratkach pod budynkiem, a nocą (21:30–5:00)
  siedzą w domach. Straż z włócznią (do 4) maszeruje po każdej linii gotowego wału i palisady z co najmniej
  3 odcinkami, od końca linii, najdalej 16 odcinków. Proporce łopoczą w 4 klatkach; ich położenie gra
  wykrywa raz na teksturze (`BuildingTextures.flags`), więc zburzony budynek flagi nie ma. Pora dnia to
  `CanvasModulate` świata z zegara telefonu (noc, świt 5:00–8:00, dzień, zmierzch 18:30–21:30, kolory
  `Palette.DAYLIGHT`), HUD zostaje bez tintu; w wersji debug `godot --path . -- --hour=22` wymusza godzinę.
  Mieszkańcy i straż znikają na czas bitwy. Trasy liczą się z siatki przy zmianie zabudowy, a całość
  rysuje się 8 razy na sekundę (kilkadziesiąt prostokątów), nie co klatkę, i nie wpływa na symulację.
- Budynki (#150) mają ciemny obrys i światło z lewej góry (bez umocnień, bramy i wieży, które łączą się
  z murem), a pod nimi półprzezroczysty cień na trawie (`BuildingTextures.shadow`).
- `scripts/gfx/building_textures.gd` (`BuildingTextures`): `draw_building(rodzaj, poziom, stan, maska,
  pionowo)` zwraca `ImageTexture` z cache. `warm_up()` rysuje przy starcie 222 całe warianty i place budowy
  (ok. 19 ms na komputerze, headless). Rysunki epoki II (#34) powstają przy pierwszym użyciu.
- `scripts/world/building_types.gd` (`BuildingTypes`): Wał ziemny i Palisada (1×1), Brama drewniana (3×1),
  Wieża drewniana, Chata drwala i Dwór (2×2), Koszary (3×3) oraz Dom drużyny, Strzelnica, Stajnia, Magazyn,
  Pole lnu, Pole i spichlerz i Kamieniołom (3×2, poziomo; #340, ADR 0005). Budynek ze starszego zapisu
  zostaje w zapisanym prostokącie (`BuildGrid.cells_of`) i tak się rysuje. Wał i palisada łączą się ze sobą nawzajem
  oraz z bramą i wieżą, więc mieszana linia nie ma szpar. Przy wybranym wale lub palisadzie dotknięcie
  kratki obok luki w linii (np. nad nią, gdzie widać wierzch palisady) albo sąsiedniego odcinka do 3 px od
  krawędzi luki stawia odcinek w luce zamiast zaznaczać sąsiada.
  Brama może też stanąć na ciągłej linii wału albo palisady: zastępuje odcinki pod sobą (bez zwrotu
  kosztu), a linia łączy się z nią po obu stronach. Luka w linii ma pierwszeństwo, a odcinki w budowie
  i inne budynki zostają.
  Wieża drewniana też może stanąć na linii wału albo palisady (po teście na telefonie): dotknięty odcinek
  wybiera położenie wieży, które przykrywa najwięcej odcinków, i zastępuje je tak samo jak brama.
  Dwór stoi od startu na środku mapy, jest jeden, nie ma go na pasku budowy i nie da się go rozebrać.
  `state_for_hp(hp, max_hp)` wybiera stan z procentu wytrzymałości: od 76% cały, od 41% pęknięcia,
  od 1% wyrwa, 0 to gruz.
- `scripts/world/build_grid.gd` (`BuildGrid`): rodzaj i poziom budynku (0 = plac budowy), poziom Dworu,
  maski sąsiadów i stała kolejność rysowania (od tyłu do przodu).
  Budynki stoją na trawie. Wyjątkiem jest brama (3 kratki): może stać nad drogą, ale tylko w poprzek niej
  i z drogą pośrodku (pozioma na drodze północ–południe, pionowa na drodze wschód–zachód).
  Budynek stawiany przez gracza do 1 kratki od wału lub palisady dosuwa się do linii bokiem
  (`placement_candidates(..., stick)`, najwięcej kratek styku, potem najbliżej palca). Generator zamku
  bota i wieża tego nie robią. Rysunek budynku leży zawsze na jego kratkach (`CastleView.draw_origin`),
  bez dosuwania do muru, więc palisada postawiona obok nie przesuwa stojącego budynku (#511).
- `scripts/world/build_config.gd` (`BuildConfig`): koszty i czasy budowy w jednym pliku. Poziom 1:
  Wał 10 Dr 10 Ży 5 s, Palisada 20 Dr 5 Ży 10 s, Brama 60 Dr 20 Ka 20 Ży 30 s, Wieża 120 Dr 40 Ka 40 Ży 60 s,
  Chata 80 Dr 30 Ży 45 s. Poziomy 1–5 mnożą koszt ×1/×1,5/×2,5/×4/×6, a czas ×1/×3/×10/×30/×90.
  Dwór 2–5: 300/200/200 10 min, 500/350/350 1 h, 750/550/550 4 h, 1000/800/800 12 h. Budynek nie może
  mieć wyższego poziomu niż Dwór.
- `scripts/world/build_queue.gd` (`BuildQueue`): jeden budowniczy (z U6 dwa place) i do 3 czekających zleceń. Koszt schodzi
  przy zleceniu, nowy budynek od razu zajmuje kratki jako plac budowy, anulowanie oddaje cały koszt
  (do pojemności magazynu), a rozbiórka gotowego budynku nic nie zwraca. Zlecenia kończą się po kolei
  według zegara, także w tle, a ekonomia liczy się odcinkami między ukończeniami.
- `scripts/world/world_seed.gd` (`WorldSeed`), `scripts/world/player_profile.gd` (`PlayerProfile`): seed
  zamku na stałe przypisany do gracza. Seed gracza losuje się raz z `Crypto` (31 bitów, nie z czasu)
  i zostaje w `user://player.json`, osobno od zapisu zamku, więc nowa gra po utracie zapisu daje ten sam
  zamek. Seed zamku wynika z seeda gracza i jest też w `world_seed` zapisu; stare zapisy przekazują swój
  seed do profilu. Od etapu 8 seed gracza przejdzie na konto. Mapa z seeda przechodzi
  walidację: Dwór mieści się do 6 kratek od środka wzgórza, a od Dworu biegnie droga do krawędzi mapy
  z miejscem na bramę. Gdy nie, kolejne seedy wynikają deterministycznie z pierwszego (do 32 prób,
  potem seed zapasowy 1337). W wersji debug seed wymusza `godot --path . -- --seed=42`; wymuszony seed omija walidację,
  więc da się nim odtworzyć także mapę niegrywalną.
- Onboarding (#228, `scripts/ui/onboarding_panel.gd`, `OnboardingPanel`): przy pierwszym uruchomieniu
  zamek przykrywa najpierw ekran Wybierz władcę: 5 portretów w rzędzie (`Rulers.SLOTS`), z których na razie
  tylko pierwszy to władca (Kasztelan), a 4 to szare, puste miejsca na postacie z #31 i #32. Dotknięcie
  portretu pokazuje pod nim nazwę i premie (Kasztelan: Brak premii, puste: Wkrótce), a Wybierz (wyszarzone
  przed dotknięciem i na pustym miejscu) przechodzi do ekranu z polami Imię i Zamek. Linia „Władca: … · zmień”
  wraca do wyboru. Tekst wpisuje się klawiaturą systemową (ukryty `LineEdit`
  odbiera klawiaturę ekranową, tekst rysuje `PixelFont`), Enter przechodzi do następnego pola, a Zacznij
  sprawdza nazwy: imię 3–12 znaków, nazwa zamku 3–16, tylko litery z fontu (także polskie), cyfry,
  spacja i łącznik. Tożsamość (imię, nazwa zamku i władca) leży w profilu `user://player.json` (wersja 2)
  obok seeda gracza; Zacznij od nowa jej nie kasuje. Władca to na razie tylko domyślny Kasztelan bez
  premii (`scripts/world/rulers.gd`, `Rulers`); perk władcy (#32) wybiera się osobno (`RulerPerks`), a generałowie (#31) są osobno (`Generals`).
  Po onboardingu w lewym górnym rogu HUD-u (pod paskiem celu) stoi portret władcy w okręgu 22×22 px
  (`scripts/gfx/portrait_art.gd`, `PortraitArt`: wzór w kodzie, złoty pierścień, tekstura w cache).
  Dotknięcie portretu otwiera panel władcy z graczem, zamkiem i perkiem władcy (#32). Skóra portretu to
  `Palette.SKIN` w kolorach UI.
  Bez tożsamości zamek nie idzie na serwer. Z synchronizacją (#23) imię trafia do `players.nickname`,
  a cała tożsamość do `castles.data.profile`, więc wraca razem z zamkiem.
- `scripts/world/tech_tree.gd` (`TechTree`): 34 technologie MVP z notatki Drzewko technologiczne
  (`docs/castle-defender-vault/`) w gałęziach Atak (19), Obrona (3), Gospodarka (9), Użyteczne (1)
  i Specjalne (2). Każda ma epokę, efekt, znacznik technologii kluczowej ★ (O1, G1, A7 i G30 dla I → II, G6 i G31 dla II → III, A12 i G32 dla III → IV, O14 i G33 dla IV → V)
  i zależności z notatki. Epoka II: A5, A6, A22, A46, A47, G4, G6. Działają premie G1 +20% drewna
  i G2 +15% żywności (`PRODUCTION_BONUS`). W bitwie (`Battle.apply_research`, osobno dla każdej strony)
  działają A1 (wojownik z toporem +15% w drewno), A2 (łuki +20% zasięgu: łucznik 6 → 7, łuk refleksyjny
  7 → 8), O2 (palisady obrońcy +20% wytrzymałości) i O3 (kolce w Fosie suchej, #35). Manewry wymagają technologii: Podpalenie A3,
  Oskrzydlenie A4, Drabiny A5, Taranowanie A6 (na liście Manewr są wyszarzone z tym, czego brakuje).
  Jednostki i budynki wymagają swoich technologii już wcześniej, także O1 Kopiec, G4 Kamieniołom
  i S2 Wieża sygnałowa (#35). O1, G1, A7 i G30 (G30 tylko dla zamku, który jeszcze nie przeszedł, #1036) są warunkami przejścia do epoki II (#34), a G6 i G31 (G31 tylko dla zamku, który jeszcze nie przeszedł, #1038) do epoki III (#104), a A12 i G32 (G32 tylko dla zamku, który jeszcze nie przeszedł, #1039) do epoki IV (#607), a O14 i G33 (G33 tylko dla zamku, który jeszcze nie przeszedł, #1040) do epoki V, a O19 i G15 (G15 tak samo, #1084) do epoki VI.
- `scripts/world/research_config.gd` (`ResearchConfig`): koszt i czas badań. Koszt jest stały w epoce,
  drożeją tylko doktryny (`TechTree.DOCTRINES`: A1, A2, G1, G2, technologie z samą procentową premią),
  ×1,6 za każdą wcześniejszą doktrynę epoki. Czas badania też jest stały w epoce. Doktryny gospodarcze
  G1 i G2 oraz doktryny ataku A1 i A2 (`TechTree.LEVELED_DOCTRINES`) bada się ponownie na kolejne poziomy: +5 punktów procentowych
  premii za poziom, najwyżej 3 poziomy w epoce I i 5 w epoce II; każdy poziom kosztuje jak kolejna
  doktryna epoki. Doktryny ataku A1 i A2 też mają poziomy: +5 punktów do premii w bitwie za poziom
  (`Battle.doctrine_percent`), a poziom atakującego przychodzi z serwera w `techs` jako „A1:3”. Bazowe liczby
  (epoka I: 100 Dr 50 Ka 50 Ży, 1 min) są tymczasowe. Serwer liczy wydatki tym samym wzorem
  (`supabase/migrations/20261126065622_research_fixed_cost.sql`).
- `scripts/world/research.gd` (`Research`): zbadane technologie i jedno badanie naraz (z U10 dwa). Badanie wymaga
  epoki i zbadanych zależności, koszt schodzi przy starcie, a koniec liczy się z zegara, także w tle.
  Kolejka budowy kończy budowy i badanie w porządku czasu, więc premia liczy się od chwili zbadania.
  Badanie wymaga też gotowego budynku badań swojej gałęzi (#165, `ResearchConfig.BRANCH_BUILDINGS`):
  Atak bada się w Koszarach, Obronę i Gospodarkę w Dworze, Użyteczne w Dworze, a od epoki IV w Szpitalu, Specjalne
  w Wieży sygnałowej, od epoki II w Domu zwiadowców, a od VI w Sztabie (#1086). Budynek nie bada technologii,
  która go odblokowuje. Ekran badań pokazuje brakujący budynek na czerwono.
- `scripts/world/goods_config.gd` (`GoodsConfig`): 22 towary epok I–II (skóry, kość, ścięgna, pióra, len,
  zbroje, przeszywanice, tarcze, mokre skóry na Taran, broń drzewcowa, cięciwy, łuki, strzały, siodła,
  uprząż, smoła, konie) i przepisy 11 wytwórców według notatki Klasy jednostek i produkcja. Bez metalu.
  Zbrojownia ma limit jak magazyn surowców (1000). Ilości w przepisach i tempa są tymczasowe (notatka
  zostawia je balansowi); budynki przypisze do wytwórców #90 (`PRODUCER_KINDS`).
- `scripts/world/goods.gd` (`Goods`): zbrojownia i produkcja w czasie, także offline. Cykl przepisu
  zużywa surowce i towary; brak wejścia albo pełna zbrojownia go zatrzymuje. Wyższy poziom budynku
  przyspiesza i odblokowuje lepszy towar (Łukmistrz 3 → łuk refleksyjny). Pusta zbrojownia strzał
  to −50% tempa strzelania (dla bitwy, #14).
- Wytwórcy (#90): Chata myśliwego, Garbarnia, Wytwórca zbroi skórzanych, Drzewcarz, Cięciwiarz, Łukmistrz,
  Strzałmistrz, Rymarz i Smolarnia (2×2, za Dworem w `BuildingTypes.Kind`, żeby numery w zapisach się nie
  zmieniły). Na pasku budowy (`BUILD_BAR`) są wyszarzone, dopóki nie zbadasz technologii z
  `BuildConfig.REQUIRED_TECH` (G18, G19, A38–A43, G24). Grafika: wspólny warsztat (wiata na poziomie 1,
  potem izba z bali albo desek, szersza od poziomu 4, z flagą na 5) i rekwizyt rozpoznawczy z prawej:
  skóra na ramie, kadź, tarcza, drzewca, sznury cięciw, łuk, beczka strzał, siodło, mielerz.
  Koszty i czasy są tymczasowe, w skali Chaty drwala.
- Budynki gospodarcze (#122): Pole lnu (G20) daje len do zbrojowni dla Cięciwiarza i przeszywanic;
  Rybak (G21) daje żywność i staje tylko tak, żeby bokiem stykał się z rzeką (`BuildGrid.touches_water`).
  Pole to płaska grządka: siewki, rzędy, kwitnący len, snopki, strach na wróble. Rybak to warsztat z siecią,
  rybami i łódką. Stawki są tymczasowe.
- Stajnia (#91): od początku epoki I (bez technologii), z żywności hoduje konie do zbrojowni; z siodłem
  od Rymarza to wyposażenie klasy szybkiej. Rekrutacja konnicy dojdzie w #89. Grafika: warsztat z koniem
  przy żłobie, od poziomu 4 dwa konie. Koszt i tempo tymczasowe.
- Budynki rekrutacji (#119): Koszary (klasa lekka, od początku epoki I), Dom drużyny (ciężka, A45)
  i Strzelnica (strzelecka, A44); szybką szkoli Stajnia. `RecruitmentConfig` trzyma klasę każdego budynku
  oraz limit i tempo szkolenia od poziomu (tymczasowe); Dwór nie rekrutuje. Samo szkolenie dojdzie w #89.
  Grafika: warsztat z manekinem do ćwiczeń, tarczami drużyny albo słomianą tarczą strzelniczą.
- Dom zwiadowców (#92): budynek epoki II w zakładce Wojsko, odblokowuje go S3 (po S1 Tropiciele).
  Szkoli tylko Zwiadowcę. Grafika: warsztat z czatownią (żerdź z pomostem i rogiem sygnałowym),
  a od poziomu 4 z proporcem. Koszt i czas są tymczasowe.
- `scripts/world/unit_types.gd` (`UnitTypes`): 16 jednostek, czyli 13 jednostek MVP oraz Chłop, Zwiadowca i Wóz
  (opisani niżej), z notatek Jednostki oraz Klasy jednostek
  i produkcja: klasa (lekka, ciężka, strzelecka, szybka, specjalna; Taran i Kopacz to inżynieria), HP, atak,
  zasięg, szybkość, technologia, budynek rekrutacji i koszt w towarach (np. Łucznik: łuk i 20 strzał).
  Tabela przewag klas (`ADVANTAGE`, procenty) i ×2 drzewca przeciw konnicy; `duel()` to pojedynek w turach
  na liczbach całkowitych do testów, pełna bitwa to #14. Ikony klas 5×5 w `PixelIcons.CLASSES`.
  Do tego Chłop (pospolite ruszenie, jednostka poziomu 0): lekka piechota z Koszar bez technologii
  i bez towarów, za 5 żywności, tylko w epoce I (`ERA_I_ONLY`); stoi pierwszy na ekranie Wojsko.
  Statystyki tymczasowe.
  Do tego Zwiadowca (#92): konny zwiad epoki II, klasa specjalna, 35 HP, atak 2, szybkość 5, wymaga S3.
  Kosztuje konia ze Stajni, siodło od Rymarza i 15 żywności (ilość żywności tymczasowa). Sam zwiad przed
  atakiem dojdzie w #28.
  Do tego Wóz (#235): wóz na łup z epoki I, szkoli się w Stajni bez badań za 40 drewna, konia i uprząż
  od Rymarza. Ma 120 HP, nie walczy, szybkość 2, utrzymanie 2 Ży/h i unosi 50 surowców łupu (piechota 5,
  konnica 10). Od #1377 (ADR 0245) nie jest oddziałem: gracz dołącza wozy do wyprawy licznikiem na Składzie
  wyprawy, najwyżej 5 w epoce I i o 1 więcej w każdej następnej (do 10). Po wygranej wracają, po przegranej
  przepadają wszystkie, a limit, udźwig i stratę liczy serwer. Skład wyprawy i ekran planu pokazują szacowany
  łup z udziałem wozów, a serwer zna Wóz z migracji `wagon_carry` (`private.unit_carry`).
  Widok globalny Wojska ma przy 16 jednostkach 4 kolumny kafelków. Liczby tymczasowe. To nie Wóz bojowy
  z epoki IV.
  Każda jednostka ma krótki opis roli (`ROLES`) i linię przewag liczoną z tabeli klas
  (`counters_text`: przeciw komu jest silna i kto ją kontruje); na ekranie Wojsko pokazuje je przycisk Opis.
- `scripts/world/recruitment.gd` (`Recruitment`): armia w oddziałach i kolejki szkolenia (#89). Oddział ma
  jeden rodzaj jednostek i najwyżej 10 jednostek (tymczasowe); nowa jednostka idzie do wskazanego oddziału
  tego rodzaju albo do nowego. Globalny limit armii to tyle, ile zamek może teraz utrzymać: 10 za poziom
  Dworu w epoce I, 8 za poziom Dworu w epoce II i w dalszych epokach mniej, 4 za poziom Kwater oraz 2 za poziom Dworu drużyny,
  Placu łuczniczego i Masztalni (`RecruitmentConfig.ARMY_PER_LEVEL`, ADR 0168, tymczasowe); limit i miejsca w oddziale liczą też szkolonych. Niezależnie
  od miejsc działa limit utrzymania (#214): każda jednostka zajmuje `UnitTypes.UPKEEP` Ży/h (piechota 1,
  konnica 2, Taran 0, tymczasowe), a suma armii i szkolonych (także garnizonu) nie może przekroczyć
  produkcji żywności z `Economy.rates`. Wyszkolona armia je: `Economy.net_rates` odejmuje jej utrzymanie
  od produkcji Ży. Gdy produkcja spadnie poniżej utrzymania (np. rozbiórka Rybaka), szkolenie zwraca
  `NO_UPKEEP`, zapas żywności maleje, a po jego końcu co `RecruitmentConfig.DESERT_MS` głodu (1 h,
  tymczasowe) odchodzi jedna jedząca jednostka z najmłodszego oddziału, aż armia zmieści się
  w produkcji (`Recruitment.starve`, głód w `Economy.starved_ms` trafia do zapisu). Każdy budynek
  szkoli po kolei jednostki ze swojej kolejki (długość i tempo rosną z poziomem), także offline. Koszt
  w surowcach i towarach schodzi przy zleceniu; bez towaru szkolenie nie rusza. Jednostka szkoli się
  tylko w budynku swojej klasy. `start_any()` dla widoku globalnego wybiera budynek z najkrótszą kolejką.
  Do ataku idzie tylko tyle oddziałów (od początku listy), ile mieści się w obu limitach
  (`Recruitment.fit_attack`, #249); te same limity z kopii zamku sprawdza serwer w `begin_attack`.
- `scripts/ui/recruit_panel.gd` (`RecruitPanel`): ekran Wojsko. Przycisk Wojsko w HUD (obok Oblężenia)
  pokazuje wszystkie jednostki; Szkol na karcie budynku rekrutacji tylko jednostki tego budynku.
  Nagłówek: zajęte miejsca i limit armii oraz utrzymanie względem produkcji Ży („Wojsko 12/22 Ży 14/60 (?)”);
  w szczegółach jednostki jest jej utrzymanie. Kafelki z ikoną jednostki (#309), liczbą w armii
  i w szkoleniu; zablokowane przygaszone z powodem (technologia, epoka, brak budynku); brakujące towary
  na czerwono z budynkiem, który je robi. Długie teksty (nazwa, koszt, braki) zawijają się po słowach
  (`PixelFont.wrap`) w 4 liniach szczegółów; braki towarów, pogrupowane według budynku, który je robi,
  mają do 2 linii. Przycisk Opis przełącza szczegóły: koszt → opis jednostki (rola, przewagi) →
  produkcja cywilna postawionych wytwórców (np. Chata drwala +Dr/h, Drzewcarz z tempem towarów z
  `EconomyConfig` / `GoodsConfig`) → zapas zbrojowni (towary używane przez jednostki, ilości z
  `goods.amounts`) → z powrotem koszt. Pod nimi rząd wyboru oddziału na całej szerokości treści:
  Nowy albo oddziały tego rodzaju („2: 7/10”), pełne przygaszone; domyślnie pierwszy oddział
  z wolnym miejscem.
- `scripts/battle/battle.gd` (`Battle`): deterministyczna symulacja bitwy (#14). Stały krok 30 Hz, pozycje
  w podjednostkach kratki (256 na kratkę), tylko liczby całkowite, własny RNG (`BattleRng`, xorshift32)
  i ścieżki z AStarGrid2D, w którym budynki są drogie, ale przechodnie: atakujący burzą najsłabsze miejsce
  linii umocnień. Atakujący idą do celu i walczą z obrońcami po drodze, obrońcy trzymają pozycję przy celu,
  wieże strzelają (wolniej bez strzał w zbrojowni). Koniec: cel zniszczony, atakujący wybici albo limit
  188 s. `checksum()` daje sumę kontrolną stanu do testów i przyszłej weryfikacji na serwerze. Liczby
  w `BattleConfig` (poza palisadą) tymczasowe.
- Donżon (#120): Wieża grodowa stoi od startu obok Dworu (starsze zapisy dostają ją przy wczytaniu), nie ma
  jej na pasku, nie da się jej rozebrać ani ulepszyć (#232; karta ma sam przycisk Zamknij, a donżon
  ulepszony w starszym zapisie zostaje na swoim poziomie). Z załogą strzelców strzela w bitwie jak wieża
  drewniana (#232). Strzelcy oddziału przy donżonie (bez zadania albo z zadaniem Przy donżonie) stają
  na nim, tylu, ile ma kratek, reszta pod nim. Dopóki choć jeden żyje i się nie wycofuje, donżon ma ten
  sam zasięg, obrażenia, priorytet celów i wolniejsze tempo bez strzał w zbrojowni co wieża. Sama
  piechota go nie obsadza, więc fale samouczka na Chłopach się nie zmieniają.
- Stanowiska na wieży i donżonie (#232): strzelcy na wieży drewnianej (Obrona odcinka, dotknięcie wieży
  w panelu Obrona) i na donżonie mają +2 kratki zasięgu (z muru +1), nie schodzą ścigać wroga i dostają
  −40% obrażeń od strzał. Na wieży wręcz dosięgnie ich tylko atakujący po drabinie, a na donżonie także
  piechota spod donżonu (balans: 2 łuczników na donżonie odpiera 4 Toporników, ale nie 12 Toporników
  ani 6 tarczowników). Liczby tymczasowe. `Battle.for_castle()` bierze ją
  za cel: atakujący wygrywa po jej upadku albo zdobyciu (piechota lekka lub ciężka trzyma się przy niej
  10 s bez obrońców w pobliżu). Zniszczenie Dworu bitwy nie kończy. Walidacja seeda mapy (#97) sprawdza
  też miejsce na donżon. Grafika: wieża z bali na ziemnej podmurówce, z gankiem od poziomu 3.
- Jednostki w bitwie (#15, #92): bitwa przyjmuje oddziały z rekrutacji (`Battle.create_squads`,
  `Recruitment.battle_squads()`); symulacja liczy każdą jednostkę osobno, ale zna jej oddział. Cechy
  z notatki Jednostki: Tarczownik (−40% od strzał dla siebie i sąsiadów), Drużynnik w przeszywanicy
  (−25% wręcz), Kopijnik (szarża ×2 w pierwszym uderzeniu), Wojownik z toporem (×1,5 w drewno),
  Taran (bije tylko bramy, jedzie do najbliższej), Jeździec (omija wolne cele), Oszczepnik (rzut
  z 3 kratek), Podpalacz (podpala drewniane budynki na 10 s). Wartości w `BattleConfig`, część
  tymczasowa. `BattleView`: jednostki nie są ludzikami, oddział to ikona jednostki (#309) w ramce koloru strony,
  liczba żywych i pasek zdrowia; odznaka stoi na jednej z jednostek oddziału (nie w jego średniej), a każda
  jednostka ma kropkę 2×2 w kolorze strony. Odznaki nie nachodzą na siebie, a zepchnięta niżej trzyma wiersz
  (bez skakania co klatkę). Mapa w bitwie rysuje stan zniszczeń budynków (pęknięcia, wyłomy, gruz). Podgląd w wersji debug:
  `godot --path . -- --battle-preview`; w grze bitwę uruchamia samouczek (#16) i Wyprawa (#26).
- Samouczek PvE (#16, `scripts/battle/pve_waves.gd`): Oblężenie startuje kolejną z 5 fal o rosnącej
  trudności (od 3 Chłopów do armii z konnicą). Fala idzie z drogi przy krawędzi mapy na
  donżon, a bronią go wyszkolone oddziały (`Battle.for_castle_squads`, premia U1). Bez wojska fala nie
  rusza. W trakcie fali kolumna ma tylko Tempo (×1, ×2, ×4), a górny pasek pokazuje czas do limitu. Wygrana
  daje surowce i odblokowuje następną falę; postęp jest w zapisie (wersja 5). Polegli obrońcy
  znikają z armii razem z wyposażeniem (Jeździec z koniem), a ocalali, także wycofani, wracają do swoich
  oddziałów (#164). Budynki nie niszczą się na stałe. Skład fal i nagrody są tymczasowe.
- Prowadzenie do 5 fal (#185, `scripts/world/tutorial_goals.gd`): pod górnym paskiem HUD-u pasek „Cel:”
  z kolejnym krokiem, liczonym z gry (bez zapisu). Pierwsze 10 minut (#57, ADR 0142): Kwatery, 90 żołnierzy,
  A39, Drzewcarz, 60 Toporników i zadanie obrony na ekranie Obrona (fala 1), a zaraz po fali 1 pierwsza Wyprawa
  („Zdobądź 1. zamek”, licznik zdobytych botów z serwera). Gracza po fali 1 nowe cele nie cofają: łańcuch
  Drzewcarza obowiązuje go przed falą 3, a zadania obrony nie ma. Dalej 150 żołnierzy (fala 2), łańcuch łuczników (G18,
  Chata myśliwego, A40, Cięciwiarz, A41, Łukmistrz, A42, Strzałmistrz, A44, Strzelnica), brama na drodze i 4 odcinki
  palisady (fala 4) i armia 10 toporników, 6 łuczników, 6 oszczepników (fala 5). Gdy kroki danej fali są zrobione,
  celem jest Oblężenie. Cele tylko podpowiadają, Oblężenia ani Wyprawy nie blokują. Po 5. fali komunikat sukcesu
  z nagrodą i koniec prowadzenia. Testy sprawdzają, że obrona z tej ścieżki z bramą, palisadą i zadaniami domyślnymi
  wygrywa każdą falę na kilku mapach, obrona z pierwszych 10 minut odpiera falę 1, a jej wojsko zdobywa 1. zamek-bota.
- Mini-samouczek UI (#251, `scripts/ui/tutorial_hints.gd`, `TutorialHints`): przy dwóch pierwszych
  celach pulsująca ramka wskazuje kolejne dotknięcie: Buduj → zakładka Wojsko → Koszary → Postaw, potem
  podpowiedź „Dotknij wolnego pola na mapie” i Gotowe; dalej Wojsko (albo Szkol na karcie Koszar) →
  Chłop → Szkol, póki z kolejką brakuje do 6 żołnierzy. Krok liczy się z celu i stanu interfejsu (bez
  zapisu), więc po spełnieniu celu wskazanie samo przechodzi dalej. Przy pierwszej Wyprawie (#57) ramka prowadzi
  przez Stróżę na mapie („Dotknij Stróży na mapie”) → Wyprawa na jej karcie → karta 1. zamku (bez niej Kampania
  i jego kafelek) → Planuj → Dalej → Atakuj. Pozostałe cele mają tylko tekst. Po
  onboardingu okno `TutorialPrompt` pyta, czy wyłączyć samouczek; wybór (i ukończenie 5 fal) trzyma profil
  gracza (`tutorial` w `user://player.json`), więc Zacznij od nowa nie pokazuje samouczka komuś, kto go już
  przeszedł. W Ustawieniach jest przełącznik Samouczek: wł./wył. (wyłączenie z potwierdzeniem); ukończony
  samouczek pokazuje „wył.”, a włączenie go tam to świadoma decyzja: po Zacznij od nowa znowu prowadzi.
- Morale (#98): każdy oddział ma morale 0–100 (liczby całkowite, start 70). Poległy zabiera
  oddziałowi 80 / początkowa liczebność, więc oddział łamie się po stracie ponad połowy ludzi.
  Poniżej 30 oddział sam się wycofuje na swoją kratkę startową i już nie walczy; gdy wycofają się
  wszyscy atakujący, bitwa kończy się wygraną obrońcy (`ATTACKERS_ROUTED`). Powyżej 80 oddział
  zadaje +10% obrażeń (co najmniej +1). Wycofani omijają żywe budynki. U1 Wiec grodowy daje załodze +5,
  U3 Wiara +10, a Kapliczka / Kaplica +1 za poziom (#391; `Battle.for_castle(..., research)` dolicza to samo),
  a `add_squad_morale` jest gotowe na śmierć generała (−20, #31/#32). W widoku bitwy nad ikoną
  oddziału jest złoty pasek morale (czerwony poniżej progu). Start i strata za poległego są tymczasowe.
- Plan ataku i manewry (#18, `scripts/battle/attack_plan.gd`, notatka Manewry i zadania): każdy oddział
  atakującego dostaje przed bitwą rozkaz i wykonuje go sam.
  - **Manewry:** Szturm frontalny, Ostrzał z dystansu, Podpalenie, Oskrzydlenie, Szturm z drabinami
    i Taranowanie bramy (dwa ostatnie od epoki II).
  - **Jednostki:** manewr musi pasować do jednostek oddziału (`AttackPlan.unit_can`): Ostrzał tylko
    z zasięgiem 3+ kratek, Podpalenie tylko Podpalacze, Drabiny piechota lekka i ciężka, Taranowanie
    Taran i piechota w osłonie, Oskrzydlenie wszyscy poza Taranem. Zmiana składu armii cofa niepasujący
    rozkaz do Szturmu, a Atakuj odrzuca plan z takim rozkazem.
  - **Ostrzał (#314):** na mapie planu widać tylko obszar postoju łuczników (3×3, jasna zieleń, ta sama
    kratka co w bitwie). Punkty trasy to linia marszu od postoju: oddział rusza nią, gdy w zasięgu
    nie ma celu ani wroga; bez trasy po zburzeniu celu stoi na postoju.
  - **Parametry:** cel (kratka budynku), trasa (0–3 punkty), start (od razu, po X s, po zadaniu innego
    oddziału) i odwrót (przy X% strat).
  - **Limit:** fala mieści 5 oddziałów w epoce I, do 8 od epoki IV, a z Ordre de bataille (U12, #794) 9.
  - `Battle.set_plan()` przyjmuje plan; bez planu wszyscy idą jak dotąd, czyli Szturmem frontalnym
    na donżon. Plan to liczby całkowite z zapisem do słownika, więc przebieg jest powtarzalny.
  - Czas wspinaczki po drabinie, odsunięcie obejścia i promień osłony taranu są tymczasowe.
- Ekran planowania ataku (#17, `scripts/ui/attack_planner.gd` i `attack_panel.gd`): Wyprawa na karcie
  Strażnicy otwiera wybór zamku-bota (najpierw zwarta lista, Planuj rozwija, kolejne Planuj
  otwiera mapę zamku-celu).
  - **20 zamków-botów na epokę (#26, #230, #433, #608, #966, #1092, `scripts/battle/bot_roster.gd`):** lista wspólna dla wszystkich
    graczy (seed z numeru zamku, w bazie `bot_castles`), z nazwami. Epoki I–VI mają po 20 zamków (numery 0–19,
    20–39, 40–59, 60–79, 80–99 i 100–119), odblokowywanych po kolei, więc epoka II zaczyna się po 20 zamkach epoki I, epoka III
    po 40, epoka IV po 60, epoka V po 80, a epoka VI po 100.
    Zamki epoki III (#433, migracja `bot_castles_age_three`) mają pełną konstrukcję z kamienia na poziomach 11–15
    (11 + ranga/4), od rangi 10 Fosę wodną przed bramą, a ich załoga to tło z epoki II plus Puklerznicy,
    Kusznicy, Halabardnicy i Pawężnicy (88–137 obrońców, liczby TYMCZASOWE). Zamki epoki IV (#608, migracja
    `bot_castles_age_four`) stoją na poziomach 16–20 (16 + ranga/4), każdy z Fosą wodną przed bramą, bez Baszt
    artyleryjskich (boty nie mają badań obrony), a ich załoga to tło z epoki III rangi 10 plus Drabi, Hakownicy
    i Pikinierzy (122–162 obrońców, TYMCZASOWE). Serwer odrzuca bota z epoki wyższej niż gracza (ADR 0083).
    Zamki epoki V (#966, ADR 0141, migracja `age_five_bots_and_waves`, numery 80–99) stoją na poziomach 21–25
    z Kurtyną ziemną i Fosą wodną, mają tyle Bastionów, ile limit gracza (2–6: najpierw narożniki, potem boki bez
    bramy), a ich załoga to tło z epoki IV rangi 10 plus Hajducy, Muszkieterowie, Gwardziści i od rangi 10 Strzelcy
    wyborowi (TYMCZASOWE).
    Zamki epoki VI (#1092, ADR 0236, migracja `age_six_bots_and_waves`, numery 100–119) stoją na poziomach 26–30 i od
    pierwszego mają 6 Bastionów, Fosę wodną, Drogę krytą, Rawelin i Stok, a do tego 2–4 Kazamaty oraz po 1–3 Forty
    zewnętrzne i Reduty. Załoga ma O11, ale bez Prochowni strzelają tylko Reduty. Garnizon to tło z epoki V rangi 10 plus
    Woltyżerowie, Fizylierzy, Grenadierzy i Kirasjerzy (TYMCZASOWE).
    Kolejności pilnuje
    serwer (#386, ADR 0015, migracja `bot_campaign`): licznik `players.bots_beaten` podbija tylko wygrana
    z kolejnym zamkiem, `start_attack` odrzuca zamek powyżej niego (`bot_locked`), a gra przyjmuje wtedy
    licznik z serwera. Bitwę z botem online liczy też worker weryfikacji (#413, ADR 0016, migracja
    `bot_verification`): `start_attack` przyjmuje plan i zatwierdza go od razu, bitwa czeka na odpowiedź
    i idzie z seeda, planu, badań, generała i perku z serwera (`BotBattle`). Bez odpowiedzi w 5 s bitwa
    idzie bez serwera. Przełącznik `bot_verification_mode` (domyślnie shadow); w enforce łup, punkty PvE
    i postęp kampanii dopiero z wyniku workera, a klient ze stanem „weryfikacja” to #417. Migrację
    i nową `start_attack` wdraża właścicielka przed wydaniem klienta. Porzucony atak z zatwierdzonym planem
    (bot i PvP) rozstrzyga worker (#425, ADR 0018, migracja `abandoned_attack_verification`): skutki wchodzą
    z jego wyniku, więc porzucanie po poznaniu seeda nic nie daje, a wynik wyprawy czeka w `PendingFinish`.
    Straty armii atakującego odejmuje serwer przy zapisie zamku (#427, ADR 0019, migracja `army_losses`);
    włącza je próg `army_losses_min_sim` po wdrożeniu serwera (`docs/PO-WYDANIU.md`, krok 3.3). Do ataku idzie
    tylko obrona z zamku na serwerze (#421, ADR 0020, migracja `defense_sanity`): `defense_layouts` równe
    `castles.data.defense`, kształt obrony sprawdza zapis zamku, a rozjechany układ daje `defense_invalid`. Wiersz `defense_layouts` zapisuje serwer razem z zamkiem
    (ADR 0051, migracja `defense_layout_from_castle`), więc zejście telefonu do tła przed drugim żądaniem nie zdejmuje gracza z celów. Karty Wyprawy pokazują tylko odblokowane boty. W epoce I trudność
    rośnie z rangą: poziom budynków 1–5 (co 4 zamki), do 4 wież, budynki rekrutacji (Koszary od 4.,
    Strzelnica od 7., Dom drużyny od 10., Stajnia od 13.), gród na wale zamiast palisady w zamkach 2, 4, 6,
    8 i 10, zewnętrzny wał od 11. i załoga z coraz większej liczby klas (od 4 Chłopów do 74 obrońców). Epoka II
    zaczyna od połowy krzywej (budynki jak zamek epoki I nr 12, poziom 3→5, zawsze zewnętrzny wał), a jej
    załoga to piechota epoki I jako tło i dokładani z rangą Włócznicy, Drużynnicy, Strzelcy z łukiem
    refleksyjnym i Kopijnicy (do 103 obrońców). Siatka Wyprawy pokazuje jedną epokę, zakładki I / II
    obok tytułu ją zmieniają. Liczby tymczasowe.
  - **Trzy cele (#24, `scripts/ui/target_picker.gd`):** Wyprawa otwiera najpierw 3 karty celów. Karta ma
    tylko portret władcy, imię gracza, nazwę zamku i siłę obrony (#310): u bota liczoną w kliencie
    (załoga i umocnienia, `Strength.bot_defense`), u gracza „Siła ?”, dopóki serwer jej nie poda (#293).
    Szacowanego łupu karta już nie pokazuje. Graczy dobiera serwer; brakujące karty, a bez sieci wszystkie,
    zajmują boty: bieżący cel kampanii, potem zdobyte zamki, a nowy gracz dostaje kolejne z listy.
    Kampania (dawniej Boty) otwiera pełną listę zamków epoki (niżej), Planuj plan ataku na bocie. Planuj na karcie gracza
    (#240, `scripts/battle/player_castle.gd`) zaczyna atak na serwerze (`start_attack`) i otwiera plan
    na kopii jego zamku i obrony z chwili startu; bitwa idzie z seedem z serwera, a łup trafia do magazynu
    dopiero z odpowiedzi `finish_attack` (przy odrzuceniu albo braku sieci po 4 próbach wynik jest bez łupu).
    Zajęty cel, tarcza, limit startów i brak sieci kończą się komunikatem, a armia zostaje nietknięta.
    Plan ma 7 minut od startu (serwer przyjmuje wynik do 10 minut), a armia musi być ta sama co przy starcie.
  - **Lista botów (`scripts/ui/bot_picker.gd`):** od razu siatka 5×4 z numerami (zdobyte na zielono,
    epoka II z czerwonym znacznikiem) i opisem; Planuj otwiera plan ataku (#312). Zamek odblokowuje
    się po zdobyciu poprzedniego. Zdobyte można atakować znowu, bo po ataku zamek wraca do pełnego
    stanu, więc gracz zawsze ma cel. Wybrany cel jest w zapisie (`attack.target`).
  - **Zamek-cel:** `BotCastle` buduje zamek z listy: Dwór i donżon w palisadzie (albo wale) z bramą
    od strony drogi, chaty, wieże i budynki rekrutacji poza pierścieniem oraz załogę. Pierścień jest
    szczelny: tam, gdzie przecina go droga, stoi odcinek muru (bez drugiej bramy).
  - **Ekran:** strefa rozstawienia przy wejściu, strzałki planu i pasek oddziałów (w ataku pierwsze
    5 oddziałów armii, limit epoki I). Przyciski: Manewr, Start (od razu, po 10/20/30 s, po oddziale),
    Odwrót (nigdy, 30/50/70% strat), Wyczyść, Atakuj i Wróć. Manewr otwiera listę 6 manewrów:
    dostępne z krótkim opisem, niedostępne wyszarzone z tym, czego brakuje (jednostka, epoka, badanie).
  - **Dotyk mapy:** budynek to cel, trawa to punkt trasy (do 3). Pod mgłą każda kratka działa jak trawa, a cel
    w ciemno wskazuje się przeciągnięciem końca strzałki (#1323).
  - **Zapis:** plan jest w save'ie (wersja 6 z migracją). Po ataku polegli znikają z armii.
  - **Łup:** wygrany atak daje łup z zamku-bota (#99, opis w „Wynik ataku” niżej). Strefa rozstawienia
    jest jedna, przy drodze.
- Ustawienia obrony (#19, `scripts/battle/defense_plan.gd` i `scripts/ui/defense_panel.gd`): przycisk
  Obrona w kolumnie otwiera własny zamek w trybie edycji.
  - **Posterunki:** oddział załogi z rekrutacji dostaje kratkę w strefie wokół donżonu (na trawie,
    nie w wodzie i nie na budynku). Promień to 10 kratek przy Dworze 1, +2 na każdy kolejny poziom Dworu
    (w epoce II jak przy Dworze 5) i +1 na poziom technologii O25 Wysunięte straże (#342, ADR 0007). W bitwie staje wokół niej i wraca tam, gdy nie ma wroga w zasięgu
    wzroku. Oddział bez posterunku stoi jak dotąd przy donżonie. Złamany oddział (#98) wycofuje się
    pod donżon, także z wysuniętego posterunku. Liczby promienia są tymczasowe.
  - **Ekran:** strefa obrony na mapie, znaczniki posterunków z ikoną klasy, pasek oddziałów (mała strzałka
    przewija, gdy oddziałów jest więcej niż 6) i opis wybranego oddziału. Dotknięcie trawy ustawia
    posterunek wybranego oddziału, dotknięcie cudzego posterunku wybiera jego oddział. Przyciski: Zdejmij
    (oddział wraca pod donżon) i Gotowe.
  - **Bitwa:** posterunki działają w falach samouczka i w podglądzie bitwy (`Battle.create_squads(...,
    defender_orders)`). Bez posterunków przebieg jest identyczny jak przed #19.
  - **Zapis:** układ jest w save'ie (wersja 7 z migracją), przypisany do id oddziału, więc nowy oddział
    nie przejmuje cudzego posterunku, a posterunek rozwiązanego oddziału znika.
- Zadania obrony (#20, krok A planu zatwierdzonego przez właściciela; notatka Manewry i zadania):
  przycisk Zadanie na ekranie Obrona daje oddziałowi zadanie z listy predefiniowanej, jak manewry ataku.
  - **Obrona odcinka:** oddział stoi na swoim miejscu (trawa albo kratka tuż przy dotkniętym odcinku wału,
    palisady, bramy czy wieży, od strony donżonu). Bije wrogów w zasięgu, ściga tylko tych, którzy podeszli
    na 4 kratki (`BattleConfig.HOLD_RADIUS`, tymczasowe), i wraca na miejsce. Posterunki z #19 to właśnie
    to zadanie.
  - **Patrol:** oddział krąży między 2–3 punktami (kolejne dotknięcia mapy; czwarte zaczyna trasę od
    nowa), bije wroga w zasięgu wzroku i wraca na trasę. Trasa jest na mapie jako pętla.
  - **Priorytet celów wież:** przycisk Wieże (najbliższy, taran, strzelcy, konnica). Wieża bije
    najbliższego z wybranej grupy, a bez takiego w zasięgu najbliższego.
  - **Zapis:** wersja 8 z migracją; posterunki z wersji 7 stają się Obroną odcinka.
  - **Na murze:** strzelec z Obroną odcinka na wale albo palisadzie (dotknięcie muru) stoi na samym
    murze, a kolejni z oddziału na sąsiednich odcinkach tej linii (reszta pod murem). Ma +1 kratkę zasięgu
    i 60% obrażeń od strzał, a wręcz dosięgnie go tylko atakujący po drabinie. Gdy odcinek padnie, zostaje
    na gruzie i walczy z ziemi; złamany schodzi z muru i wycofuje się pod donżon. Liczby tymczasowe.
  - **Obrona murów** (#399, ADR 0017): jawne zadanie stanowiska na murze, od epoki I. Strzelcy stają na
    wale, palisadzie, wieży albo Kopcu jak z Obroną odcinka na murze (to też ich zadanie domyślne). Piechota
    lekka i ciężka staje tylko na wale i palisadzie: nie strzela, bije wręcz tylko wroga, który wszedł po
    drabinie, nie ma premii zasięgu, a od strzał dostaje 60% obrażeń. Konnica i specjalni tego zadania nie mają.
  - **Wypad konnicy** (od epoki II, jak w notatce): konnica czeka tuż za wskazaną bramą. Gdy atakujący
    podejdzie na 2 kratki do bramy albo brama padnie, wychodzi przez nią (własna brama to dla niej
    przejście), bije wrogów do 6 kratek od bramy i wraca. Liczby tymczasowe.
  - **Przed murami** (konnica, od epoki I, prośba właściciela): oddział stoi na wskazanej trawie, także
    na zewnątrz murów, bije wrogów do 6 kratek od miejsca i wraca; przez własne bramy przejeżdża, przez
    mury nie. Liczba tymczasowa.
  - **Przy donżonie:** jawne zadanie dla oddziału, który ma stać jak przed #19.
  - **Zadania domyślne** (oddział bez ustawionego zadania, plan zatwierdzony przez właściciela):
    strzelcy na odcinek muru najbliżej bramy, piechota lekka i ciężka przy bramie od środka, konnica na
    wypad (w epoce I trzyma bramę jak piechota), specjalni przy donżonie. Bez bramy i murów w strefie
    wszyscy stoją przy donżonie, więc wczesne fale samouczka się nie zmieniają. Ekran Obrona pokazuje
    zadanie domyślne w opisie i miejsce na mapie w przygaszonej ramce; Zdejmij wraca do domyślnego.
    Zamki-cele (`BotCastle`) nie dostają jeszcze zadań domyślnych.
  - **Gaszenie pożarów** (#35, piechota lekka, gdy zamek ma Studnię): oddział wskazuje się Studnią
    i czeka przy niej. Gdy do 8 kratek od Studni płonie budynek, idzie do niego, a każdy gaszący obok
    co sekundę skraca ogień o 3 s (bez walki). Bez Studni, albo gdy padnie, broni tylko swojego miejsca.
  - **Dalej:** komendant do generałów (#31).
- Pułapki (#100, `scripts/battle/trap_config.gd`, lista w notatce Budynki/Obrona, zatwierdzona przez
  właściciela): Wilczy dół, Kolczatka, Zrzucane kłody, Płonące strzały i Wrząca smoła (epoka II). Każda
  wymaga technologii, a większość budynku (np. Wilczy dół: G18 i Chata myśliwego). Przycisk Pułapki na
  ekranie Obrona przełącza pasek na rodzaje: dotknięcie kratki stawia wybraną (koszt w surowcach i towarach
  schodzi od razu), dotknięcie pułapki ją usuwa (bez zwrotu), Załoga wraca do oddziałów. Miejsce zależy od
  rodzaju (trawa, przed murem, przy murze albo wieży, przed bramą), a limit to 2 na poziom Dworu. W bitwie
  (`Battle.arm_traps`) każda działa raz, a po bitwie odnawia się za darmo, bo układ się nie zmienia.
  Atakujący jej nie widzi; pole `revealed` czeka na zwiad (#28). Zamki-cele nie mają jeszcze pułapek.
  Liczby tymczasowe.
- Baza PvP (#21, `supabase/migrations`): Supabase (Postgres) z RLS na każdej tabeli i jawnymi uprawnieniami.
  - **Tabele:** `players` (konto, także anonimowe; ranking i epoka), `castles` (stan gry w JSON z wersją formatu,
    licznikiem zmian i stałym `map_seed`), `defense_layouts`, `bot_castles` (20 zamków-botów na epokę I–IV z seedem z
    `BotRoster`, #26, #230, #433, #608), `attacks` (seed terenu obrońcy `map_seed`, seed bitwy, rozkazy, wynik, łup oraz kopie
    obrony i zamku obrońcy i armii atakującego z chwili startu; z nich liczy się bitwa), `shields`, `ad_rewards`.
  - **Dostęp gracza:** czyta i zapisuje tylko swój zamek, obronę i nick. Nie zmieni seedu terenu, licznika
    zmian, rankingu ani epoki i nie usunie zamku. Ataki, tarcze i nagrody tylko czyta (swoje); zapisuje je
    serwer (Edge Functions, #25, #33). Kopii obrony i zamku z ataku klient nie czyta (pułapki obrońcy
    są ukryte do zwiadu, #28). Listę zamków-botów czyta każdy, także bez logowania.
  - **Wyzwalacze:** konto Auth zakłada wiersz gracza; zapis zamku albo obrony podbija `revision`.
  - **Testy:** `supabase/tests/database/rls_test.sql` (50 testów pgTAP), np. obcy gracz nie zmieni cudzego zamku,
    `anon` nie czyta danych graczy, a serwer zapisuje ataki, tarcze i nagrody.
- Klient Supabase (#22, `scripts/net/`): przy starcie gra zakłada anonimowe konto gracza
  (`/auth/v1/signup`), trzyma sesję w `user://session.json` i odświeża token przed wygaśnięciem.
  Sesja zapisuje się atomowo (plik tymczasowy i podmiana), więc gra ubita w trakcie zapisu nie gubi konta.
  - **Offline:** bez sieci gra działa jak dotąd, a klient ponawia próby co 5 s, 15 s, 30 s… do 5 min.
    Nowe konto powstaje tylko wtedy, gdy Auth odrzuci token odświeżania kodem na stałe
    (`refresh_token_not_found`, `invalid_grant` itp., `SupabaseClient.refresh_token_dead`); inna odmowa
    to ponowienie z zachowaniem sesji.
  - **Czyszczenie gości (migracja `purge_inactive_guests`):** pg_cron raz na dobę (03:23 UTC) usuwa
    anonimowe konta „Gracz” bez zamku, ataków, fal PvE, zwiadu i nagród po 7 dniach bez aktywności
    (założenie, logowanie, odświeżenie tokenu). Kaskada kasuje wiersz gracza; zapis na telefonie zostaje.
    „Zacznij od nowa” zostawia konto (ten sam gracz): serwer usuwa stary zamek, a gra zakłada nowy (niżej).
  - **Reset zamku (#560, ADR 0050, migracja `castle_reset`, Edge Function `castle_reset`):** „Zacznij od nowa”
    na koncie z sesją najpierw woła `public.reset_castle` (usuwa zamek, obronę, łup czekający i zwiad gracza,
    zeruje epokę i kampanię botów, ranking zostaje; najwyżej raz na 10 minut, nie w trakcie ataku ani jego
    weryfikacji). Zapis na telefonie znika dopiero po zgodzie serwera, a nowy zamek idzie przez INSERT z tym samym
    seedem. Pokrycie złota, budżet generałów i czas pierwszego zapisu liczą się od resetu. Bez sieci „od nowa”
    na koncie nie ruszy. Kolejność wdrożenia: migracja i funkcja na projekcie przed wydaniem klienta.
  - **Retencja ataków (#484, ADR 0039, migracja `attack_retention`):** pg_cron co godzinę (:41) w paczkach
    po 5000 wierszy czyści kopie zamku i obrony oraz plan ataku 30 dni po ataku (`mismatch`/`failed`
    po 90 dniach), usuwa ataki po 365 dniach, zwiad po 7 dniach i zakończone fale PvE po 30 dniach.
    Ataków w trakcie, w weryfikacji i z nierozliczonymi stratami nie rusza. Powtórka bez kopii to
    „Powtórka tej obrony wygasła”.
  - **Seed mapy (#166):** pierwszy zapis zakłada `castles` z `map_seed` (INSERT); kolejne zmieniają
    tylko `save_version` i `data`. Edge Function `start_attack` zwraca `map_seed`
    obrońcy osobno od `battle_seed`; atakujący buduje teren z `AttackStart.terrain_map`.
  - **Synchronizacja zamku (#23, `CastleSync`):** zamek (budynki, ekonomia, kolejka, badania, towary,
    armia, plan ataku, tożsamość w `profile`) i układ obrony idą do `castles.data`. Obronę do
    `defense_layouts`, z którego `start_attack` robi kopię, przepisuje serwer przy zapisie zamku (ADR 0051).
    Przy połączeniu klient raz czyta swój zamek, potem zapisuje najwyżej co 45 s (ADR 0173; przy wyjściu
    z gry, ataku i zakupach od razu) z filtrem
    `revision=eq.<znana rewizja>`; rewizję zna telefon z `user://sync.json`. Serwer przy zapisie gracza
    pomija sprawdzenia części, które się nie zmieniły (#483, ADR 0036), więc zwykły zapis kosztuje
    bazę ~25 ms zamiast ~190 ms (benchmark `tools/bench_castle_push.sh`).
  - **Konflikty:** zapis, który nie trafił w wiersz (ktoś zapisał w międzyczasie), czyta zamek od nowa.
    Serwer wygrywa, gdy ma nowszą rewizję niż ta, od której zaczął stan na telefonie (kopia zapasowa,
    drugi telefon); wtedy zamek wraca na telefon i scena wczytuje się od nowa. Start bez zapisu
    (reinstalacja, to samo konto) przywraca zamek, seed terenu i tożsamość z serwera. Wyjątki: „Zacznij
    od nowa” nadpisuje zamek na serwerze, gra sprzed #23 z postępem wysyła swój zamek, a zamku
    zapisanego nowszą wersją gry (`save_version` wyższa niż nasza) klient nie rusza.
  - **Dobór przeciwnika (#24, `TargetSearch`):** Edge Function `find_targets` bierze id gracza z tokenu
    i woła `match_targets`: do 3 graczy bez aktywnej tarczy, z tej samej epoki (#383, ADR 0010) i z Elo obrony ±100 od Elo ataku gracza (#811), a gdy takich jest
    mniej niż 3, resztę o najbliższej sile (start ataku przyjmuje tylko takie cele), z co najmniej 10% siły obrony
    atakującego i bez ochrony nowego gracza (ADR 0181), z zamkiem
    po onboardingu, których gracz nie atakował w ostatnich 24 h, w losowej kolejności. Funkcję SQL
    może wykonać tylko serwer (`service_role`), najwyżej 20 razy na 10 minut na gracza (potem 429
    i same boty z napisem „Za często”). Odpowiedź ma nick, nazwę zamku, władcę, epokę, ranking,
    seed terenu, zarys budynków i łup szacowany jako 5% zapasów (w dół do dziesiątek). Klient czyści
    nazwy jak w onboardingu i przycina liczby oraz zarys, bo to dane od innych graczy.
    Siłę obrony celu (#293, ADR 0004) liczy serwer (`private.defense_strength`, wzór jak `Strength.defense`)
    z kopii zamku i układu obrony, a odpowiedź ma tylko dolną granicę przedziału o stałych granicach
    (krok 50 do 500, 100 do 2000, wyżej 500). Karta pokazuje np. „Siła 200-250”, także u botów i po zwiadzie.
  - **Ranking PvP (#27, `RankingBoard`, ekran `scripts/ui/ranking_panel.gd`):** dwa osobne rankingi,
    ataku i obrony, w puli tej samej epoki. Punkty to Elo (start 1000, K = 32): bitwa to pojedynek
    rankingu ataku atakującego z rankingiem obrony obrońcy, atakujący dostaje +d, obrońca -d. Odparty
    atak podnosi więc ranking obrony, a porzucony atak (wygasły albo przerwany nowym startem) liczy się
    jak odparty. Ataki na boty rankingu nie zmieniają. Punkty zmienia tylko wyzwalacz w bazie przy
    zakończeniu ataku (`attacks` ze `started` do `finished`/`abandoned`), raz na bitwę; klient nie ma
    prawa do tych kolumn. Edge Function `ranking` (id z tokenu) zwraca 20 najlepszych z epoki wybranej
    w kolumnie otwartych epok (I–V) po lewej (ADR 0177, na start epoka gracza) i własny wiersz gracza w jego epoce:
    miejsce, nick, nazwę zamku, władcę i punkty, bez id innych graczy. W tabeli
    są tylko gracze z co najmniej jedną bitwą PvP w danej roli. Ranking otwiera przycisk na karcie
    Strażnicy: przełącznik Atak / Obrona, wiersz z portretem, przewijanie przeciąganiem o całe wiersze.
    Karta celu na ekranie 3 celów pokazuje ranking obrony celu (z nim mierzy się Twój atak). Punkty
    nie spadają poniżej 0, a zmianę przycina się do punktów tego, kto traci, więc suma zostaje zerowa.
  - **Ranking PvE (#242, `RankingBoard.Kind.PVE`, `PveReport`):** osobna tabela od PvP, trzeci przycisk
    „PvE” w tym samym ekranie, z tą samą kolumną epok i z tym samym wierszem (miejsce, portret, imię,
    nazwa zamku, punkty). Punkty (`players.pve_points`) daje wygrany atak na zamek-bota: 10 + 5 × numer
    bota (od 10 za Gródek do 105 za Gród Pięciu Wież), ten sam bot najwyżej raz na 24 h (licznik
    `private.pve_awards`). Przegrana i porzucony atak nic nie zmieniają, ranking PvP też nie. Punkty
    dodaje tylko wyzwalacz w bazie przy zakończeniu ataku na bota (`finish_attack`), raz na bitwę.
    Bitwa z botem dalej liczy się w grze i działa bez sieci; gdy gra jest połączona, ta sama wyprawa
    idzie na serwer (`start_attack` z `bot_idx` przy starcie bitwy, `finish_attack` z wynikiem po niej).
    Bez sieci albo po odmowie serwera łup jest jak dotąd, a okno wyniku mówi „Wyprawa poza rankingiem
    PvE”. Boty nie są w tabeli, są tylko celem. Fale PvE ze Strażnicy nie dają punktów.
  - **Konfiguracja:** adres i klucz publishable w `config/supabase.json` (poza repo, wzór w
    `config/supabase.example.json`). Działa tylko nowy klucz `sb_publishable_…` (w grze i w CI);
    z kluczem serwera albo dawnym kluczem JWT klient się nie łączy. APK z CI dostaje plik ze zmiennych
    repozytorium `SUPABASE_URL` i `SUPABASE_PUBLISHABLE_KEY`.
  - **Ustawienia** pokazują stan: offline, łączenie, połączono albo brak sieci.
- Wynik ataku (#99, `scripts/battle/battle_result.gd`, okno `scripts/ui/result_panel.gd`): liczony tylko ze
  stanu skończonej bitwy, w liczbach całkowitych (ten sam u atakującego, w powtórce i na serwerze).
  - **Procent zniszczeń:** zburzone budynki bez odcinków wału i palisady.
  - **Gwiazdki:** brama zdobyta (zburzona brama albo atakujący na murze po drabinie), połowa zamku
    (od 50%) i donżon (zburzony albo zdobyty, czyli wygrana).
  - **Łup z zamku-bota, tylko po wygranej:** skarbiec 1000 + 500 × numer drewna, kamienia i żywności oraz 20 + 10 × numer
    złota; połowę chroni magazyn, z reszty do 20% w proporcji do zniszczeń (wygrana liczy się co najmniej
    jak 50% zniszczeń); ponowny atak na zdobyty
    zamek daje połowę. Łup wchodzi do magazynu do jego pojemności. Liczby tymczasowe.
  - **Okno wyniku:** tytuł, gwiazdki, procent, spełnione warunki, łup, polegli i odblokowany zamek.
  - **Odbudowa:** bitwa działa na kopii budynków, więc zamek obrońcy po bitwie jest w pełnym stanie.
    Ranking PvP (#27) i tarcza obrońcy (#25) są na serwerze.
  - **Wynik w drodze na serwer** (`scripts/net/pending_finish.gd`, `PendingFinish`): treść `finish_attack`
    po ataku na gracza leży w `user://attack_result.json`, dopóki serwer nie przyjmie albo nie odrzuci
    wyniku. Gdy gra zamknie się wcześniej albo skończą się próby bez sieci, wynik idzie na serwer po
    najbliższym połączeniu (i co 30 s, gdy nie trwa inny atak), a okno wyniku mówi „Wynik ataku dotarł
    na serwer”. Ponowienie jest bezpieczne: zakończony atak serwer oddaje z zapisanym łupem, a atak
    w toku przyjmuje tylko w swoich 10 minutach od startu. Plik ma tylko id ataku, wynik, łup, ocalałych,
    zniszczone budynki i liczbę poległych; nie wchodzi do zapisu zamku. Nowa gra go usuwa.
    Dopóki wynik czeka, gra połączona z siecią nie zaczyna nowego ataku na gracza ani wyprawy na bota
    („Najpierw wysyłam wynik ataku”), bo nowy start na serwerze porzuciłby atak z zaległym wynikiem.
    Odczyt próbuje pliku głównego, pełnego .tmp i kopii .bak, jak zapis gry.
- Powtórka obrony (#29, `scripts/battle/battle_replay.gd`, `scripts/net/attack_replay.gd`, lista
  `scripts/ui/replay_panel.gd`): to nie wideo, tylko ta sama bitwa policzona jeszcze raz.
  - **Dane:** atakujący wysyła plan przy zatwierdzeniu (`launch_attack`), a serwer zapisuje go razem
    z badaniami atakującego działającymi w bitwie (A1, A2, A7), wziętymi z jego zamku na serwerze.
    Atakujący liczy bitwę z planu i badań, które oddał serwer, a obrońca dostaje z `attack_replay`
    te same seedy, kopie zamku i obrony z chwili startu, armię, plan i badania. Obie strony budują bitwę
    tą samą drogą (`PlayerCastle`), więc przebieg jest identyczny (test krok po kroku w `test_replay.gd`).
    Domyślne zadania załogi liczą się z epoki obrońcy z kopii, a nie z epoki atakującego.
  - **Ekran:** Obrona → Historia (#328) pokazuje 10 ostatnich obron, po 4 na stronę. Wiersz ma datę,
    wynik (odparty albo zdobyty), procent i 3 tarcze obrońcy (pęknięta to gwiazdka atakującego), a pod
    spodem nick napastnika, siłę jego armii (`Strength.unit_power` z armii zapisanej przez serwer) i przedział
    siły obrony jego zamku z serwera (#293, np. „Obr. 200-250”; „Obr. ?”, gdy zamku już nie ma). Obrony bez powtórki (sprzed #29) są wyszarzone.
    Historię oddaje Edge Function `defense_history` (tylko własne obrony, bez id i nazwy zamku napastnika).
  - **Powiadomienie (#328):** po połączeniu z serwerem okienko „Zaatakowano Cię N× od ostatniej wizyty”
    z przyciskami Historia i OK, a czerwona kropka nad Obroną świeci, dopóki gracz nie otworzy Historii.
    Co jest nowe, wie znacznik w profilu na telefonie (`PlayerProfile.read_seen_defense`), nie serwer.
  - **Powtórka:** dotknięcie wiersza odtwarza bitwę na zamku z chwili ataku, bez sterowania,
    z tempem x1, x2 i x4. Na końcu raport obrony: wynik i gwiazdki atakującego, stracony łup (z serwera)
    i Do obrony, które od razu otwiera ustawienia obrony. Gdy powtórka da inny wynik niż serwer, raport to mówi.
  - **Dostęp:** powtórkę dostaje tylko obrońca zakończonego ataku; ataki sprzed #29 nie mają zapisanego
    planu, więc powtórki nie mają.
- Efekty bitwy (#101, `scripts/battle/battle_effects.gd`):
  - strzały to kreska 1 px, a oszczepy i garnki smoły Podpalacza lecą łukiem z cieniem na ziemi;
  - uderzenia w budynki wzbijają pył, a zawalony budynek chmurę pyłu;
  - nad płonącym budynkiem migocze ogień i unosi się dym.

  Efekty powstają ze zdarzeń, które bitwa zapisuje tylko dla widoku (`Battle.take_fx`). Nie wchodzą do
  sumy kontrolnej, więc nie zmieniają przebiegu. Ogień w symulacji przechodzi po 4 s na sąsiednie
  drewniane budynki, także po skosie (bez losowania; wał ziemny nie płonie; czas tymczasowy).
  Gaszenie wodą ze Studni to zadanie obrony Gaszenie pożarów (#35).
- `scripts/world/save_game.gd` (`SaveGame`): zapis lokalny w `user://castle.json` (JSON z wersją formatu
  i miejscem na migracje; wersja 2 dodała badania, wersja 3 towary, wersja 4 armię). Zapisuje seed terenu, budynki, surowce,
  towary, kolejkę budowy i badania. Pisze pełny plik
  tymczasowy, a potem tylko zmienia nazwy: poprzedni zapis staje się kopią (`.bak`), a nowy plikiem
  głównym, więc na dysku zawsze leży co najmniej jeden pełny zapis. Nieczytelny plik główny jest
  odkładany obok (`.broken`) i nie trafia do kopii; zapis z nowszej wersji gry też nie jest nadpisywany.
- `scripts/world/economy_config.gd` (`EconomyConfig`): wszystkie liczby ekonomii w jednym pliku.
  Drewno, kamień, żywność i złoto. Start 500/300/300/50, Dwór mieści 1000 każdego surowca, a każdy
  ukończony Magazyn (Gospodarka, bez technologii) dodaje +500/750/1000/1500/2000 na poziomach 1–5
  i 2500/3000/3500/4500/6000 na poziomach epoki II (#262);
  Magazyny się sumują, a rozbiórka zmniejsza limit (nadmiar przepada). Złoto jest bez
  limitu (docelowo waluta premium, przybywa tylko z łupu i PvE). Gród daje 20/h drewna, kamienia
  i żywności, a Chata drwala +60/90/120/160/200 drewna/h na poziomach 1–5. Pole i spichlerz (#35) daje
  tyle samo żywności, a Kamieniołom (G4) +40/60/80/110/140 kamienia/h, jak Rybak żywności. Poziomy epoki II
  dokładają dalej (#262): Chata drwala i Pole 240–440/h, Rybak i Kamieniołom 170–310/h.
- **Młyn** (#388, ADR 0011, liczby tymczasowe): pierwszy budynek epoki II spoza MVP (#102). Gospodarka,
  2×2, tylko tuż przy rzece, po G5 Młyn wodny (epoka II, wymaga G2). Stawia się od razu na poziomie
  1/5 epoki II (narastająco 6) za 1020 Dr, 510 Ka i 170 Ży, więc wymaga Dworu w epoce II i Magazynu.
  Daje +4/8/12/16/20% całej produkcji żywności (liczy się jeden Młyn, ruina 75% premii). Grafika
  w `scripts/gfx/age_ii_building_art.gd` w palecie epoki II.
- **Pomost strzelecki** (#389, ADR 0043, liczby tymczasowe): kratka 1×1 epoki I w Umocnieniach (za Wieżą), bez
  technologii. Stawia się go tylko na gotowym odcinku Wału ziemnego, który znika (koszt wału nie wraca); gdzie indziej
  HUD mówi „Pomost stawiasz na gotowym wale ziemnym”. To odcinek linii muru: blokuje drogę, łączy się z wałem,
  palisadą, bramą i wieżą, a jego zawalenie to wyłom. Sam nie strzela; na jego kratce stoi 2 strzelców (na wale 1)
  z +1 zasięgu i 60% obrażeń od strzał, w Obronie odcinka i Obronie murów, a piechota z Obroną murów na nim nie
  staje. Poziom daje wytrzymałość jak wał (do 15), siła celu PvP jak wał. Koszt 30 Dr i 10 Ży, 20 s, czas jak
  umocnienia. Rysunek: wał z maską sąsiadów i drewniany pomost, 5 poziomów i 4 stany. Wieża drewniana zostaje
  w epoce I bez przebudowy z Pomostu. Migracja `archer_platform` uczy serwer rodzaju 40 (koszt, czas, siła).
- **Targ i sklep** (#408, ADR 0014): Targ (4×4) stoi od startu przy Dworze, jeden, bez poziomów, rozbiórki
  i produkcji; stary zapis dostaje go przy wczytaniu, a bez wolnego 4×4 HUD prosi „Zrób miejsce 4×4 na Targ”
  i Targ staje sam po zwolnieniu miejsca. W bitwie jest przeszkodą bez wytrzymałości (nie cel). Karta Targu
  ma Sklep: grupy darmowych ofert z panelu admina (po 3 karty: nazwa, ikona surowca, ilość, Odbierz),
  odliczanie odnowienia, „Magazyn pełny”, tylko online („Brak połączenia”). Odbiór przyznaje serwer
  (Edge Function `shop_claim`, migracje `market` i `shop`), nagroda przychodzi z najbliższym zapisem zamku.
  Kolejność wdrożenia: poprawka panelu admina (bez `updated_by`), migracje `market` i `shop`, funkcja
  `shop_claim`, podniesienie `min_code`, dopiero potem klient.
- **Wóz kupca** (#268, ADR 0120): na czas wizyty ustawionej w panelu admina (zakładka Wóz, flaga
  `offer.merchant_wagon` z oboma końcami okna) na Targu stoi wóz z kupcem. Dotknięcie wozu otwiera panel Targu
  w trybie wozu: do 3 ofert specjalnych z grupy `merchant`, „Odjeżdża za …”, opcjonalna cena w złocie z gry
  („Kup N Zł”), każda oferta raz na wizytę („Kupione”). Sprzedaje serwer (`merchant_catalog`, `shop_claim`,
  migracja `merchant_wagon`). Oferta może być zamiast złota za reklamę (ADR 0174, migracja `merchant_ads`): „Obejrzyj”,
  raz na wizytę, poza limitem doby, a bez reklam „Niedostępne”. Kolejność wdrożenia: migracja `merchant_wagon`, funkcja `shop_claim`, panel admina
  z zakładką Wóz, dopiero potem wizyta.
- **Tablica i Wieści** (#707, ADR 0085): Tablica (2×2) stoi od startu przy Dworze, po Targu, jedna, bez poziomów,
  rozbiórki i przenoszenia; stary zapis dostaje ją przy wczytaniu, a bez wolnego 2×2 HUD prosi „Zrób miejsce 2×2
  na Tablicę”. Rysuje się w materiałach epoki zamku (`CastleView.display_level`), choć stoi na poziomie 1. W bitwie
  jest przeszkodą jak Targ. Dotknięcie otwiera panel z zakładką Wieści (lista z datą, treść, Wróć); poczty nie
  otwiera. Wieści pisze się w panelu admina (#761, ADR 0086, tabela `public.news`, migracja `news`); gra pobiera je
  po połączeniu i co 15 minut, trzyma kopię w `user://news_cache.json`, a bez sieci i kopii pokazuje pierwsze
  ogłoszenie z kodu. Herold w czerwonym kaftanie czyta przy Tablicy, gdy jest wieść nowsza od obejrzanej (`user://news.json`).
  Kolejność wdrożenia: migracja `notice_board` (Tablica na poziomie 1, jedna, `notice_board_moved`), wydanie
  klienta z nowym `sim_version` i packiem weryfikatora, potem podniesienie `min_code`.
- **Pakiety i skrócenie budowy w sklepie** (#577, ADR 0053): oferta ma typ. Pakiet („wóz”, ikona wozu) daje
  kilka surowców naraz (co najmniej 2; złoto do 100, inne do 2000) i przechodzi tylko, gdy w magazynie zmieszczą
  się wszystkie. Skrócenie budowy (ikona klepsydry, 5–240 min, nie dłużej niż odnowienie oferty) od razu
  przyspiesza zlecenie w toku; nadmiar przepada, a bez budowy karta pokazuje „Brak budowy”. Minuty przyznaje
  serwer (`private.castle_build_bonus`, doliczane do kredytu czasu budowy przy najbliższym zapisie zamku).
  Kolejność wdrożenia: migracja `shop_bundles_speedup`, nowa wersja `shop_claim`, panel admina z nowymi typami;
  `min_code` bez zmian, bo starszy klient pomija oferty nowych typów.
- **Budynki epoki I z góry** (#667, ADR 0067, pilot): mroczniejsze rampy tylko dla budynków (`Palette.BUILDING`,
  chłodny obrys), dach według rodzaju (gospodarka strzecha, wytwórcy ciemny gont, wojsko deski, Dwór jasny gont
  czterospadowy), pas fasady 2 px z drzwiami i świecącymi oknami, szczyt nad drzwiami w domach, własna bryła
  i rekwizyt każdego warsztatu oraz podwórze z ubitej ziemi pod wytwórcami i stajnią. Rysunek dalej mieści się
  w kratkach. Epoki II–IV i podłoże przejdą na nowy wygląd w kolejnych PR-ach.
- **Podłoże zamku** (#667, ADR 0068): ciemniejsza, oliwkowa trawa z osobnych ramp `Palette.TERRAIN` w plamach
  2–3 px ze źdźbłami, poszarpane pierścienie wysokości z cieniem stoku, ścieżki z koleinami i kamykami, rzeka
  z głębszym środkiem, błotnym brzegiem i trzciną, zaokrąglone zakręty, most z ciemnych desek. Ten sam teren
  we własnym zamku, w planie ataku i w bitwie. W trybie budowy na trawie widać siatkę: delikatne krzyżyki
  na rogach kratek, pod budynkami.
- **Droga i most z epoką zamku** (#667, ADR 0069): nawierzchnia dróg zmienia się z epoką Dworu (ubita ziemia,
  żwir z koleinami, bruk z kamienia polnego, kamienne płyty), a most od epoki III jest kamienny z balustradą.
  Teren rysuje się od nowa raz przy zmianie epoki; mapa celu ataku pokazuje drogi w epoce obrońcy.
- **Pustynia Saladyna i Al-Mansura** (#1407, ADR 0250, `DesertTerrain`): ich zamek stoi na piasku z oazą i palmami, także
  w planie ataku, bitwie i powtórce. To tylko wygląd, układ mapy się nie zmienia. Zimą nie ma tam śniegu ani lodu.
- **Perki Saladyna i Al-Mansura** (#1408, ADR 0250, liczby TYMCZASOWE): zamek Saladyna atakują oddziały z morale -10 na start,
  także w falach Oblężenia, a jego ciężka piechota bije o 10% słabiej. Strzelcy Al-Mansura w ataku biją o 10% mocniej, a jego
  konnica w siodle o 10% słabiej; Dragon, który zsiadł, bije bez minusa. Balans nie jest jeszcze policzony symulacjami.
- **Jednostki Saladyna i Al-Mansura** (#1409, ADR 0250): po cztery mają własną nazwę i ikonę. U Saladyna Beduin, Mameluk,
  Nabbal i Faris, u Al-Mansura Andaluz, Spahis, Arma i Mechazni. Statystyki i koszty bez zmian, a rywal widzi je w bitwie.
- **Budynki Saladyna i Al-Mansura** (#1410, ADR 0250, `DesertBuildingArt`): w każdej epoce glina, piaskowiec i pnie palm, płaskie
  dachy domów i piasek zamiast darni, zimą bez śniegu. Kasbę (Dwór), Donżon i bramę w swoim stylu Saladyn ma w epokach I–III,
  a Al-Mansur w IV–VI, z białym murem i zieloną dachówką. Kapliczka i Kaplica to u nich Dom mądrości. Statystyki bez zmian.
- **De Molay i von Jungingen** (#1427, ADR 0252): serwer i gra znają dwóch władców krzyżowców. Nadaje ich admin, a gracz
  wybiera ich do nowego zamku. Mają własne portrety, tarcze z rozszerzanym krzyżem i ozdoby (#1428, `CrusaderLooks`):
  czarno-białe chorągwie i buławy. Ich zamek stoi na tej samej pustyni co zamek Saladyna, zimą bez śniegu
  (#1429, `Rulers.has_desert`).
- **Perki de Molaya i von Jungingena** (#1430, ADR 0252, liczby TYMCZASOWE): konnica de Molaya w ataku, w siodle, bije +10%,
  a jego strzelcy -10%. Mury i brama von Jungingena mają +10% wytrzymałości, także w Oblężeniu, a jego lekka piechota bije -10%.
- **Jednostki de Molaya i von Jungingena** (#1431, ADR 0252): po cztery mają własną nazwę i ikonę. U de Molaya Giermek,
  Turkopol, Serwient i Brat rycerz, u von Jungingena Knecht, Półbrat, Rycerz zakonny i Zaciężny. Statystyki i koszty bez
  zmian, a rywal widzi je w bitwie.
- **Budynki de Molaya i von Jungingena** (#1432, ADR 0252, `CrusaderBuildingArt`): kolory pustyni w każdej epoce. De Molay ma
  w epokach I–III jasny kamień, okrągłe wieże i okrągły Donżon, a von Jungingen w IV–VI zamek z cegły ze szczytem schodkowym.
  Dwór to u obu „Komandoria”, a Kaplica ma biały krzyż na szczycie. Proporce są białe z czarnym znakiem.
- **Nobunaga i Ieyasu** (#1450, ADR 0254): serwer i gra znają dwóch władców Japonii (#1451). Nadaje ich admin, a gracz
  wybiera ich do nowego zamku. Mają własne portrety, tarcze z wachlarzem i rogatym hełmem oraz ozdoby (#1452, `JapanLooks`).
  Ich zamek stoi na zielonym terenie z kwitnącymi wiśniami, zimą pod zwykłym śniegiem (#1453, `CherryTerrain`).
- **Perki Nobunagi i Ieyasu** (#1454, ADR 0254, liczby TYMCZASOWE, bez symulacji balansu): strzelcy Nobunagi w obronie biją
  +10%, a jego konnica w siodle -10%. Załoga zamku, który atakuje Ieyasu, zaczyna z morale -10, a jego lekka piechota bije -10%.
- **Jednostki i budynki Nobunagi i Ieyasu** (#1455, #1456, ADR 0254, `JapanBuildingArt`): po cztery jednostki mają własną nazwę
  i ikonę. Nobunaga ma w epokach I–III drewniany zamek pod strzechą, a Ieyasu w IV–VI biały donżon z piętrowymi dachami na
  kamiennej podstawie. Dwór to u obu „Goten”. Statystyki bez zmian. Przed sprzedażą (#1457) trzeba policzyć balans symulacjami.
- **Rozwiązywanie oddziałów** (ADR 0253): Rozwiąż na ekranie Wojsko odsyła wybrany oddział po potwierdzeniu, bez zwrotu
  kosztu. Szkolone jednostki zostają w kolejce.
- **Ikony sklepu** (#673, ADR 0066): zestaw 10 ikon 12×12 rysowanych w kodzie (stos monet, sakiewka, worek
  zboża, skrzynia skarbu, skrzynka, dzban, flakon, tobołek, kłoda drewna, blok kamienia). Admin wybiera
  opcjonalną ikonę grupy (przed nazwą na wstędze) i oferty (w rogu karty); bez ikony karta wygląda jak dotąd.
  Kolejność wdrożenia: migracja `shop_icons`, potem panel admina z wyborem ikony (podgląd z
  `tools/shop_icons.json`); `min_code` bez zmian, bo klient pomija nieznany klucz i brak kolumn.
- **Poczta władcy** (#411, #422, ADR 0025): w panelu władcy przycisk Poczta, a przy portrecie mały zwój, gdy
  są nowe wiadomości albo nagrody. Skrzynka (do 30 najnowszych, tylko online) pokazuje ogłoszenia i nagrody
  z panelu admina. Odbierz przyznaje serwer w całości albo wcale (`mail_claim`, „Zwolnij miejsce w magazynie”),
  a nagroda przychodzi z najbliższym zapisem zamku. Wysyłka do jednego gracza, do wybranych (do 50) albo do
  wszystkich idzie przez Edge Function `admin_mail` (rola admina z tokenu), z limitem 20 nagród na gracza
  na dobę. Kolejność wdrożenia: migracja `mail`, funkcje `mail_claim` i `admin_mail`, potem panel i klient.
- **Poborca podatkowy** (#372, ADR 0090): budynek Gospodarki 2×2 od epoki I z technologią G28 Podatki, jeden na
  zamek, bez poziomów, koszt i czas jak Koszary. Za każdą pełną dobę od ukończenia do skrzyni wpada 1 zł × numer
  epoki zamku, najwyżej za 7 dób (liczby tymczasowe). Doby liczy serwer (`public.castle_tax`, wyzwalacz na zapisie
  zamku), stan podaje `tax_status` (po połączeniu, co 5 minut i po powrocie do gry), a przy portrecie władcy stoi
  skrzynia, gdy czeka co najmniej 1 zł. Dotknięcie wypłaca złoto przez Edge Function `tax_claim`, które przychodzi
  z najbliższym zapisem zamku (`castle_loot_pending`). Karta budynku pokazuje złoto w skrzyni i czas do następnej
  doby, a Gospodarka w statystykach Dworu stawkę na dobę. Migracja `tax_collector` i funkcja `tax_claim` są na projekcie
  `castle_defender` (4.12.2026), więc klient może wyjść po merge'u.
- **Kopalnia złota** (#1036, spec #1035, ADR 0148): budynek Gospodarki 2×2 od epoki I z technologią G30 Kopalnia złota
  (★, wymaga G4, warunek przejścia I → II tylko dla zamków jeszcze w epoce I), jedna na zamek, 3 poziomy na epokę Dworu.
  Każdy poziom kosztuje też złoto (10/20/30 zł w epoce I, ×2,5 na epokę) (liczby tymczasowe); samo badanie G30 złota nie kosztuje (ADR 0175).
  Złoto za pełne cykle (24 h, 16 h, od poziomu 3 co 8 h; 2 zł, od poziomu 4 +1 zł na poziom) liczy serwer (kolumny
  `mine_*` w `castle_tax`) i wrzuca do tej samej skrzyni co Poborca na najwyżej 7 dób; jeden odbiór (`tax_claim`)
  zbiera oba. Karta Kopalni pokazuje jej złoto w skrzyni i czas do następnego cyklu. Migrację `gold_mine` wgrywa CI
  po merge'u, przed wydaniem klienta.
- **Odlewnia złota** (#1038, spec #1035, ADR 0148): budynek Gospodarki 2×2 od epoki II (staje od razu na poziomie 4)
  z technologią G31 Złotnictwo (★, wymaga G30 i G6, 5 zł (ADR 0175), warunek przejścia II → III tylko dla zamków jeszcze
  w epoce II), jedna na zamek, w epoce II poziomy 4–6 (od poziomu 7 to Mennica, #1039). Gotowa podnosi złoto
  Kopalni złota o 1 zł na cykl (3 zł zamiast 2 na poziomach 1–3); premię liczy serwer (`castle_tax.mine_bonus`),
  a postawienie albo rozbiórka zamyka cykl Kopalni w toku. Każdy poziom kosztuje też złoto (50/100/150 zł, liczby
  tymczasowe). Migrację `gold_foundry` wgrywa CI po merge'u, przed wydaniem klienta.
- **Mennica** (#1039, spec #1035, ADR 0148): Odlewnia złota od poziomu 7 (III.1) staje się Mennicą, jak Kapliczka
  Kaplicą: przebudowa wymaga G32 Mennica (★, epoka III, wymaga G31 i G23, 10 zł (ADR 0175), warunek przejścia III → IV
  tylko dla zamków jeszcze w epoce III). Gotowa Mennica podnosi złoto Kopalni złota o 2 zł na cykl (4 zł zamiast 2 na
  poziomach 1–3), a przebudowa zamyka cykl Kopalni w toku. Rośnie dalej jak każdy budynek złota (3 poziomy na epokę
  Dworu, złoto za poziom 125/250/375 zł w epoce III, liczby tymczasowe). Premię liczy serwer (`castle_tax.mine_bonus`
  0..2). Migrację `mint` wgrywa CI po merge'u, przed wydaniem klienta.
- **Kantor** (#1040, spec #1035, ADR 0148): budynek Gospodarki 2×2 od epoki IV (staje od razu na poziomie 10)
  z technologią G33 Bankowość (★, wymaga G32 i G12, 15 zł (ADR 0175), warunek przejścia IV → V tylko dla zamków jeszcze
  w epoce IV), jeden na zamek, w epoce IV poziomy 10–12 (od poziomu 13 to Bank, #1041). Gotowy powiększa wspólną
  skrzynię Poborcy i Kopalni złota z 7 do 10 dób; pojemność liczy serwer (`castle_tax.chest_days`), a postawienie albo
  rozbiórka zamyka dobę Poborcy i cykl Kopalni w toku po starej pojemności (złoto już w skrzyni zostaje). Każdy poziom
  kosztuje też złoto (467/937/1405 zł, liczby tymczasowe). Migrację `exchange` wgrywa CI po merge'u, przed wydaniem
  klienta.
- **Cyrulik i Zielarnia** (#470, ADR 0190, liczby tymczasowe): po U13 (epoka III) stawia się Zielarnię, która robi zioła
  z żywności i opatrunki z lnu. Kaplica (od poziomu 6) szkoli za nie Cyrulika. W ataku i w obronie idzie on za najbliższym
  walczącym oddziałem i co sekundę leczy o 3 najciężej ranną jednostkę w promieniu 2 kratek. Nie leczy Cyrulików, machin
  ani wozów. Migracja `barber_surgeon` idzie przed wydaniem gry, a wydanie dostaje nowy `sim_version` i pack weryfikacji
  przed APK.
- **Śluza** (#1273, ADR 0196, liczby tymczasowe): po O10 od epoki IV staje jedna Śluza bokiem przy Fosie zalewowej. Póki stoi,
  atakujący strzelcy z prochem nie strzelają w wodzie i jeszcze 3,0–5,8 s po wyjściu (zależnie od poziomu), tylko biją wręcz.
  Łuki, kusze i działa strzelają dalej, a kładka Cieśli chroni proch. Migracja `sluice` idzie przed wydaniem gry, a wydanie
  dostaje nowy `sim_version` i pack weryfikacji przed APK.
- **Barbakan** (#615, ADR 0200, liczby tymczasowe): po O12 od epoki IV staje jeden Barbakan 3×2 dłuższym bokiem przed Bramą
  od zewnątrz, także na drodze; dotknięcie przedpola bramy stawia go dokładnie przed nią. Póki stoi, jest przeszkodą z HP
  rodzaju 250%, a Taran rozbija go przed bramą. Zburzony staje się szyją: atakujący idzie po niej z połową szybkości i co
  sekundę traci 2% pełnego HP, dopóki brama stoi. Własna konnica przejeżdża przez niego jak przez bramę. Migracja `barbican`
  idzie przed wydaniem gry, a wydanie dostaje nowy `sim_version` i pack weryfikacji przed APK.
- **Rawelin** (#1256, ADR 0207, liczby tymczasowe): po O16 od epoki V staje trójkątne dzieło 2×2 przed kurtyną, z grotem od
  Dworu jak Fort zewnętrzny. Póki stoi, kule w Mur, Bramę i baszty najwyżej 3 kratki od niego zadają 75%; drugi Rawelin
  osłony nie wzmacnia, a po jego upadku osłona znika. Ma 300% HP rodzaju, jest z ziemi, strzela z łuków, a z O11 ma jedno
  działo przy żywej Prochowni. Limit z Dworu: 1 na V.1, 2 od V.3, 3 od V.5. Barbakan zostaje. Migracja `ravelin` idzie przed
  wydaniem gry, a wydanie dostaje nowy `sim_version` i pack weryfikacji przed APK.
- **Droga kryta** (#1257, ADR 0210, liczby tymczasowe): po O16 od epoki V gracz stawia przy fosie kratki dla strzelców,
  odcinkami 1–3. W planie obrony wskazuje na nich strzelców zadaniem Obrona odcinka, Obrona murów albo Odwrót do donżonu:
  dwóch na kratce, strzały zadają im 60%, a od V.5 44%. Nie schodzą za wrogiem, a z Odwrotem wycofują się przez bramę, gdy
  wróg jest 2 kratki od nich. Limit z Dworu: od 6 kratek na V.1 do 14 na V.5. Migracja `covered_way` idzie przed wydaniem
  gry, a wydanie dostaje nowy `sim_version` i pack weryfikacji przed APK.
- **Zamki-boty epoki V z nowymi dziełami** (#1306, ADR 0211, progi tymczasowe): zamki 85–100 mają przed fosą Drogę krytą,
  a na niej do 6 Muszkieterów z załogi, którzy wycofują się do donżonu, a zamki 89–100 także Rawelin na boku bez bramy.
  Liczebność załogi, łup i zamki 1–84 się nie zmieniają. Bez migracji, z nowym `sim_version` i packiem weryfikacji przed APK.
- **Szpital i namiot medyka** (#642, ADR 0194, liczby tymczasowe): po U7 (epoka III, wymaga U2 i U13) staje jeden Szpital,
  który szkoli namioty medyka za drewno, złoto, zioła i opatrunki. Zamek ma ich najwyżej 3, poza limitem armii. W Składzie
  wyprawy gracz zaznacza, czy namiot jedzie z atakiem: po wygranej wraca 25% poległych zamiast 10%, a po przegranej namiot
  przepada. Symulacja go nie zna (bez nowego `sim_version`), a rannych i stratę liczy serwer. Migracja `medic_tent`
  i Edge Functions `start_attack` oraz `attack_replay` idą przed wydaniem gry.
- **Fałszywe ślady i Fałszywe stanowiska** (#448, ADR 0188): po S4 (epoka II) gracz wskazuje na ekranie Obrona kratkę,
  na której zwiad wroga zobaczy wybrany oddział. Po S6 (epoka III) stawia do 2 makiet, które zwiad i atakujący widzą jak
  Baszty, a każda daje 2 fałszywe pułapki. Raport zwiadu ma prawdziwy poziom budynku. Migracja `false_positions` idzie
  przed wydaniem gry, a wydanie dostaje nowy `sim_version` i pack weryfikacji przed APK.
- **Kodeks rycerski i Trójpolówka** (#606, ADR 0189): technologie epoki III. U5 (po U3) trzyma morale załogi na co najmniej
  40, dopóki oddział nie straci 75% ludzi (liczba tymczasowa); potem resztka może się wycofać. G8 (po G5) daje +25%
  żywności, także w limicie utrzymania armii. Migracja `code_three_field` idzie przed wydaniem gry, a wydanie dostaje nowy
  `sim_version` i pack weryfikacji przed APK.
- **Chorągwie** (#609): technologia U8 (epoka IV, po U5) daje wszystkim oddziałom atakującego +10 morale na start bitwy,
  w PvP i w ataku na boty; załoga zamku nic nie dostaje. Migracja `banners` idzie przed wydaniem gry, a wydanie dostaje
  nowy `sim_version` i pack weryfikacji przed APK. Spichlerz chroniony (G11) ma ADR 0233.
- **Prawo targowe** (#449, ADR 0148): technologia G7 (epoka III, po G5) daje +2% złota Poborcy i Kopalni, dodawane do
  podatku i Banku, a G15 jej wymaga. Migracja `market_law` idzie przed wydaniem gry, a gra przed otwarciem epoki V.
- **Technologie z poziomem na epokę** (ADR 0244): O33 Sztuka pułapek (limit pułapek +4 na poziom) i G36 Organizacja pracy
  (budowa i badania −1% czasu na poziom), A67 Ostrzenie broni (+2% obrażeń żołnierzy w jednostki) i A68 Wzmocnione
  pancerze (+2% HP żołnierzy), po obu stronach. Poziom N od epoki N, z własnym kosztem poza pulą doktryn. Migracja
  `*_age_leveled_techs.sql` i `*_soldier_techs.sql` przed wydaniem gry.
- **Strzały zapalające** (ADR 0246): po O34 łucznicy obrońcy na murze, wieży i donżonie biją o 15% mocniej i podpalają
  drewniane machiny oraz Żagwiarza.
- **Cechy rzemieślnicze i Manufaktury** (#1249, #1251, ADR 0209): G9 (epoka III, po G7) skraca budowę o 10%, a G14 (epoka V,
  po G9) dokłada 3% (razem 13%); wynik mnoży się z perkiem Budowniczy. Zlecenia z kolejki się nie skracają. Migracja
  `guilds_manufactories` idzie przed wydaniem gry, bo bez niej serwer odrzuca szybsze budowy.
- **Rogi bojowe** (#1250, ADR 0215): technologia U4 (epoka II, po U1) przyspiesza załogę o 20% przy Rezerwie, Wypadzie
  konnicy, Na machiny, Odwrocie do donżonu i Gaszeniu pożarów. Zmienia bitwę, więc wydanie dostaje nowy `sim_version`.
  Migracja `battle_horns` idzie przed wydaniem gry.
- **Drugi plac budowy** (#1250, ADR 0216): technologia U6 (epoka III, po U4, koszt i czas ×3, TYMCZASOWE) daje dwie budowy
  naraz, w dowolnym zestawie, także z Dworem. Czekających miejsc jest tyle co dotąd (2 w toku + 3 + do 4 kupionych). Skrócenie
  budowy bierze tę, której zostało więcej czasu. Migracja `second_site` idzie przed wydaniem gry, bo bez niej serwer
  odrzuca drugą budowę (`build_too_fast`, `queue_full`).
- **Kwatermistrzostwo** (#1253, ADR 0218): technologia U10 (epoka III, po U6, koszt i czas ×3, TYMCZASOWE) daje dwa badania
  naraz, także z jednej gałęzi, ze wspólną kolejką czekających. Drugie badanie jest w zapisie jako `research.active2`.
  Migracja `quartermasters` idzie przed wydaniem gry, bo bez niej serwer nie zna kosztu drugiego badania i odrzuca zapis.
- **Musztra** (#1252, ADR 0219): technologia U9 (epoka V, po U8) przyspiesza o 15% (TYMCZASOWE) marsz oddziałów ataku i ich
  pracę (Podkop, drabiny, wysiadanie z Wieży oblężniczej) przy każdym manewrze. Zmienia bitwę, więc wydanie dostaje nowy
  `sim_version`. Migracja `drill` idzie przed wydaniem gry.
- **Generałowie epoki V** (#114, ADR 0221): do werbunku Dobromir, Inżynier fortyfikacji (Podkop +30%, Kontrminy 2×), i Jarosz,
  Pułkownik jazdy (jazda epok V i VI +15% obrażeń), a w Targu za złoto Lotar, Rotmistrz najemny (lekka jazda +20%
  szybkości), i Wacław, Obrońca bastionu (Bastion i Rawelin +15%). Oferty dodaje się w panelu admina. Migracja
  `generals_age_v` idzie przed wydaniem gry. Liczby tymczasowe.
- **Poziomy generała 4 i 5** (#1264, ADR 0222): poziom 4 od epoki zamku IV (500 PD, 250 złota), poziom 5 od epoki V (800 PD,
  400 złota), PD i złoto tylko z PvP. Na poziomie 5 generał wybiera drugi perk z tego samego tematu. Migracja
  `general_levels_4_5` idzie przed wydaniem gry, bo bez niej serwer cofa poziom do 3. Liczby tymczasowe.
- **Perki epoki V** (#1265, ADR 0223): Saper (oblężenie i obrona) przyspiesza Podkop i Kontrminy o 25%, Taktyk (pozostałe
  tematy) daje oddziałowi, który rusza po warunku, +10% obrażeń przez 15 s od pierwszego trafienia. Migracja
  `general_perks_age_v` idzie przed wydaniem gry. Liczby tymczasowe.
- **Perki władcy epoki V** (#47, ADR 0224): poziom 5 każdej linii. Strateg (A66: fale 2–4 +10% obrażeń), Mistrz fortyfikacji
  (O32: mury, bramy i baszty jeszcze +10%), Szafarz (G35: magazyny +20%) i Żelazna dyscyplina (U18: odwrót dopiero poniżej 20
  morale). Zmienia bitwę, więc wydanie dostaje nowy `sim_version`. Migracja `ruler_perks_age_five` idzie przed wydaniem gry,
  bo bez niej serwer odrzuca pełniejszy magazyn Szafarza. Liczby tymczasowe.
- **Bank** (#1041, spec #1035, ADR 0148): Kantor od poziomu 13 (V.1) staje się Bankiem; przebudowa wymaga G15 Bank
  i weksle (Gospodarka, epoka V, wymaga G33, G13 i G7). Gotowy Bank daje +20% złota Kopalni i Poborcy
  (z podatkiem się sumuje: +10% podatku i Bank to +30%, reszta setnych przechodzi dalej), a łup złota z zamku z Bankiem
  to 90% zwykłego. Premię i łup liczy serwer (`castle_tax.bank_percent`, `end_attack`, `attack_loot`), przebudowa na Bank
  i jego utrata zamykają dobę Poborcy i cykl Kopalni w toku. Liczby tymczasowe. Migrację `bank` wgrywa CI po merge'u,
  przed wydaniem klienta.
- **Podatek Poborcy** (#1037, spec #1035, ADR 0148): w lewym dolnym rogu karty Poborcy stawki 0 / +5 / +10% złota
  Poborcy (nie Kopalni); każdy punkt to −1 morale załogi na start bitwy obrony (liczby tymczasowe). Stawkę trzyma
  serwer (`castle_tax.tax_percent`, Edge Function `tax_set`), zmiana raz na 24 h zamyka bieżącą dobę, a złoto liczy się
  w setnych (całe złote w dół, reszta do następnego odbioru). Przy starcie ataku serwer wpisuje stawkę obrońcy do kopii
  zamku (`attacks_tax`), więc atakujący, powtórka i worker liczą tę samą karę. Migrację `tax_rate` wgrywa CI po merge'u.
- **Dar władcy** (#49, ADR 0119): nagroda za codzienne logowanie. Raz na dobę Europe/Warsaw, online, gracz odbiera dar;
  seria trwa 7 dni, opuszczony dzień cofa ją do dnia 1, po dniu 7 cykl zaczyna się od nowa, a seria przechodzi przez
  sezony. Dzień 1 to stała paczka (10 zł, 200 Dr, 200 Ka), dni 2–7 losuje serwer z puli w `login_reward_settings`
  (koło jarmarczne albo paczka; surowce × epoka, towary z epoki zamku i wcześniejszych, amunicja ×3; pule
  tymczasowe). Nagroda idzie przez `castle_loot_pending` (nadmiar ponad magazyn przepada, okno ostrzega), a
  przyspieszenie budowy skraca budowę w toku albo czeka na nią do 7 dni. Okno otwiera się samo przy pierwszym wejściu
  w dobie, potem dar stoi przy portrecie (kropka, gdy czeka). Edge Function `login_reward` (`status`, `claim`,
  `build`), funkcje tylko dla `service_role`. Kolejność wdrożenia: migracja `login_reward`, funkcja `login_reward`,
  potem klient; bez nich ikona daru się nie pokazuje. Konfigurację zmieni panel admina (#911).
- **Zaopatrzenie armii** (#1376, ADR 0243, `scripts/world/army_supply.gd`): od epoki II wojsko raz na dobę zużywa
  nadwyżki broni, pancerzy i amunicji ponad 300 sztuk. Odejmuje je serwer przy zapisie zamku. Zaopatrzona armia
  szkoli się o 10% szybciej przez dobę, a brak nadwyżek nie karze. Przełącznik: Statystyki Dworu, Zbrojownia.
- **Skala armii** (#862, ADR 0121): jedno miejsce w oddziale to kilku ludzi według klasy (strzelecka 20, lekka 15,
  ciężka 10, szybka 5, specjalna i inżynierowie 2, machiny 1 sztuka; `RecruitmentConfig.men_per_unit`). To tylko
  prezentacja: kwadrat `7/10`, symulacja, limity, zapis i serwer liczą miejsca. Sumy wojska (Wojsko, kolejka,
  okienko limitu, Statystyki, skład wyprawy), polegli i ranni, dezerterzy, wrogowie fali i cele samouczka są w ludziach.
  Lekki rebalans: strzelcy ×1,5 i lekka piechota ×1,25 w żywności, towarach i utrzymaniu (migracja `army_scale`,
  wgrana na projekt). Odznaka oddziału w bitwie nie ma już liczby jednostek, a opis szkolenia pokazuje „1 → 15 ludzi”.
  Wiki ma hasło „Oddział i ludzie”.
- **Flagi z panelu admina** (#280, ADR 0021): klient czyta `public.feature_flags` po połączeniu i co 15 minut
  (`scripts/net/feature_flags.gd`, `SupabaseClient.is_feature_active`), okno od–do na czasie serwera, cache na
  telefonie. Bez wiersza `feature.*` jest włączone, `offer.*` i `event.*` wyłączone; na razie żadna funkcja
  nie ma flagi. Kolejność wdrożenia: PR panelu (bez `id` i `updated_by`, rodzaj `feature`), potem migracja
  `feature_flags` na projekt.
- Pozostałe budynki MVP (#35, decyzje właścicielki z 20.11.2026, liczby tymczasowe), grafika
  w `scripts/gfx/mvp_building_art.gd` (`MvpBuildingArt`), każdy z 5 poziomami i 4 stanami:
  - **Fosa sucha** (Umocnienia, 1×1, bez technologii): rów przez całą kratkę, więc odcinki tworzą ciągły
    rów. W bitwie nie jest przeszkodą i nie da się jej zburzyć (`BuildingTypes.is_passable`, nie liczy się
    do procentu zniszczeń); atakujący idzie po niej 2× wolniej, a z O3 traci co sekundę 2/3/4/5/6 HP
    według poziomu fosy.
  - **Kopiec** (Umocnienia, 2×2, O1): wieża drewniana albo donżon, które stykają się z nim bokiem,
    strzelają o +1 kratkę dalej (od 3. poziomu Kopca o +2). Strzelcy z Obroną odcinka mogą stanąć
    na Kopcu jak na wieży, z +1 zasięgu.
  - **Pole i spichlerz**, **Kamieniołom** (G4): produkcja żywności i kamienia (wyżej). Serwer liczy Pole
    w limicie utrzymania przy starcie ataku (migracja `farm_food` jest na projekcie).
  - **Studnia** (Gospodarka, 2×2): woda dla zadania obrony Gaszenie pożarów.
  - **Wieża sygnałowa** (Wojsko, 2×2, S2): budynek badań gałęzi Specjalne od epoki I (S2 bada Dwór,
    a S3 Chata tropicieli, #28). Wykrywa zwiad wroga: −20 punktów szansy sukcesu zwiadu na zamek
    z Wieżą (`ScoutConfig.SIGNAL_TOWER_PENALTY`); działa przy zwiadzie na gracza (część serwerowa #28).
    Tropiciel się w niej nie szkoli (decyzja właścicielki): szkoli się w Chacie tropicieli.
- `scripts/world/economy.gd` (`Economy`): naliczanie produkcji w liczbach całkowitych (ten sam wynik
  co klatkę i jednym skokiem), limity magazynów (`capacities_for` z siatki: Dwór plus Magazyny,
  przeliczane w kolejce budowy, po rozbiórce i przed odczytem zapisu), łup (`add`) i wydawanie (`spend`). Produkcja liczy
  się z zegara systemowego, więc rośnie też, gdy gra jest w tle. Po powrocie komunikat podaje przyrost.
- `scripts/gfx/pixel_icons.gd` (`PixelIcons`): ikony surowców 5×5 zapisane w kodzie jako wzory znaków
  (dwa bale, kamień, jabłko, moneta), kolory z palety, atlas w cache. Ikony 7×7 głównej kolumny HUD-u (#150):
  młotek, księga, hełm, tarcza, klepsydra, zębatka (#177). Każda jednostka ma własną ikonę 5×5
  (`PixelIcons.UNITS`, #309), więc Chłop, Topornik, Oszczepnik i Włócznik z klasy lekkiej różnią się na
  kafelkach Wojska, pasku ataku i obrony, posterunkach i w bitwie; zwiad zna tylko klasę, więc pokazuje ikonę klasy.
- `scripts/ui/hud.gd`: interfejs na jeden kciuk w poziomie. Treść trzyma się 12 px od bocznych krawędzi
  (zaokrąglone narożniki), a wycięcia ekranu odsuwają ją dalej. U góry surowce z ikonami (pełny magazyn
  ma żółtą liczbę), a z prawej czas budowy z liczbą czekających zleceń oraz epoka i rok. U dołu komunikat
  i FPS. Przyciski trybów stoją w kolumnie przy prawej krawędzi, od góry (48×16 px, po teście na
  telefonie mniejsze niż dawne 56×22). W trybie oglądania kolumna jest wąska (#150): przyciski 18×16
  z ikoną na ciemnym okienku, nazwa w dymku po lewej, póki palec trzyma przycisk, a liczba zleceń
  Kolejki w czerwonej plakietce. Pasek celu sięga do samej kolumny. Tryb oglądania: Buduj, Badania, Wojsko, Obrona,
  Kolejka, a Ustawienia stoją osobno w prawym dolnym rogu (#661) (Oblężenie i Wyprawa są na karcie Strażnicy); dotknięcie budynku otwiera kartę (poziom albo czas budowy, koszt i czas ulepszenia łamane na linie oraz „Wymaga:” z poziomem Dworu dla następnego poziomu, na zielono albo czerwono;
  Ulepsz, Rozbierz lub Anuluj, Zamknij). Dotknięcie surowca na górnym pasku otwiera okienko z informacją
  (`InfoPopup`, treść z `InfoText`): zapas i magazyn, produkcja na godzinę z rozbiciem na gród, budynki
  i badania, kiedy magazyn się zapełni i jak zdobyć więcej. Na ekranie Wojsko dotknięcie licznika
  „Wojsko 12/12 Ży 12/20 (?)” mówi, skąd jest limit armii (Dwór, Kwatery i inne budynki klas), ile żywności zjada armia
  względem produkcji i jak podnieść oba limity (Kwatery w jednej linii, reszta w drugiej); pełny licznik
  jest czerwony. Tryb budowy: Gotowe i Zmień (wraca do panelu budowy), koszt
  wybranego budynku w komunikacie; dotknięcia mapy tylko stawiają, niczego nie zaznaczają.
- `scripts/ui/title_screen.gd` (`TitleScreen`, #360) i `scripts/gfx/title_art.gd` (`TitleArt`): przy uruchomieniu
  gry ekran tytułowy Dunholm (oblężenie zamku na skale burzową nocą, logo w skali 3×; grafika z kodu,
  kolory z `Palette.TITLE`). Scena jest ruchoma: chmury płyną w trzech pasach, co kilka sekund bije
  piorun, płoną koksowniki przy bramie, pochodnie i pożary na murach, straż stoi na murach, a u stóp skały
  oddziały oblegających (włócznie, pochodnie, sztandary) i katapulta, która co kilka sekund wyrzuca
  płonący kamień; dwa kolejne pociski lecą zza ekranu. Warstwy i klatki płomieni powstają raz, co klatkę tylko się je rozkłada. Przyciski Graj
  i Discord (`scripts/ui/community_link.gd`). Zamek wczytuje się i łączy z serwerem pod spodem; przeładowanie
  sceny nie pokazuje ekranu ponownie. Logo Godota przy starcie jest wyłączone (`boot_splash/show_image=false`,
  tło w kolorze cienia z palety), bo grafika startowa musiałaby być plikiem PNG.
- `scripts/ui/settings_panel.gd` (`SettingsPanel`, #177): po ekranie tytułowym gra wchodzi do zamku
  (pierwsze uruchomienie zaczyna się od onboardingu z #228). Ustawienia pod zębatką na dole kolumny HUD-u: Język polski/English
  (#64: telefon po polsku dostaje PL, każdy inny EN, wybór w Ustawieniach wygrywa po restarcie; `Lang.t` tłumaczy
  z `localization/strings.csv`, kluczem jest polski tekst, a brak EN daje polski; newsy i listy z serwera zostają po polsku), Dźwięk: wł./wył. (#475), Samouczek: wł./wył. (#251), Discord (#360), Zacznij od nowa (z potwierdzeniem; na koncie
  najpierw reset zamku na serwerze, #560, potem usuwa zapis i przeładowuje scenę, mapa zostaje ta sama, bo seed należy do gracza) i Zamknij. Stopka: gra offline
  z zapisem na telefonie i wersja z `project.godot`. Gra nie łączy się z siecią przy starcie.
- Dźwięk interfejsu (#475, ADR 0031, `scripts/audio/sound_fx.gd`, `SoundFx`): krótki klik przy każdym przycisku
  i dźwięk powiadomienia przy zdarzeniach z czasu gry (koniec budowy, badania i szkolenia, głód, raport zwiadu,
  sprawdzenie szczelności, wynik ataku, okienko o nowych atakach). Seria w odstępie poniżej 600 ms daje jeden dźwięk.
  Próbki to pliki WAV w `assets/sfx/` z `tools/make_sfx.py` (CC0), do podmiany na nagrania. Przełącznik Dźwięk: wł./wył.
  w Ustawieniach zostaje w profilu gracza.
- Gwar zamku (#476, `SoundFx`): pętla 8 s (`assets/sfx/ambient.wav`: wiatr, pomruk tłumu, głosy, stuk kowala)
  na szynie `Ambient`, 12 dB ciszej. Płynnie (0,5 s) wchodzi po „Graj” i milknie w bitwie, powtórce i ataku,
  w panelach nakładkowych, gdy aplikacja jest w tle, i po wyłączeniu Dźwięku. Warstwy zależne od budynków,
  epoki i pory dnia to osobny krok.
- Strażnica (`BuildingTypes.Kind.WATCHTOWER`, #177): budynek PvE 2×2, czatownia na słupach z drabiną.
  Stoi od startu przy Dworze (z kratką odstępu od Dworu i donżonu), jest jedna, nie da się jej rozebrać
  i ma jeden poziom (`BuildingTypes.has_levels`, decyzja właścicielki); starsze zapisy dostają ją przy
  wczytaniu. Jej karta ma tylko Oblężenie (fale samouczka), Wyprawę (atak na zamek bota) i Zamknij;
  Oblężenie i Atak zniknęły z kolumny HUD-u.
  PvP dostanie osobny budynek w etapie 9.
- Komenda umocnień (`BuildingTypes.Kind.SEAL_HOUSE`, #199): budynek 2×2 w zakładce Umocnienia,
  odblokowuje go technologia O2 Zaostrzone pale. Karta ma Sprawdź (odliczanie ~1 min, jedno naraz)
  i Domknij. Po Sprawdź luki świecą na czerwono na mapie; gracz dotyka luki (wybrana ma ramkę tuszu),
  a Domknij zleca w niej odcinek wału/palisady przez kolejkę budowy. Przy pełnej szczelności komunikat
  „Obrona szczelna”. Odliczanie, luki i wybór są w zapisie gry (format 9), ale nie idą na serwer.
  Bez gotowej Komendy nie ma tego flow (`SealCheck`).
- `scripts/ui/queue_panel.gd` (`QueuePanel`, #163): ekran Kolejka pod przyciskiem Kolejka (z liczbą
  zleceń budowy, szkolenia i badań) albo po dotknięciu czasu budowy na górnym pasku. Zakładka Budynki: zlecenia
  w kolejności wykonania (nazwa, „nowy” albo „poz. N→N+1”, czas; pierwsze z paskiem postępu, kolejne
  z klepsydrą), pod listą miejsca w kolejce. Czerwony krzyżyk przy wierszu otwiera okienko ze zwrotem kosztu
  i Tak/Nie, dotknięcie wiersza pokazuje budynek na mapie. Zakładka Jednostki: szkolenia
  pogrupowane według budynku rekrutacji (jednostka, oddział docelowy, czas, pasek trwającego), pod listą
  armia względem limitu. Zakładka Badania (#1243): trwające badanie z paskiem postępu i czekające, dotknięcie
  wiersza otwiera ekran Badania na tej technologii. Pusta zakładka ma przycisk Buduj, Wojsko albo Badania, strzałki przewijają długą listę,
  Wróć albo dotknięcie pustego miejsca wraca do mapy. Anulowania szkolenia nie ma (decyzja balansowa).
- `scripts/ui/build_panel.gd` (`BuildPanel`): panel pod Buduj, w układzie jak drzewko i Wojsko. Zakładki
  kategorii (Umocnienia, Gospodarka, Wytwórcy, Wojsko; `BuildingTypes.CATEGORIES`), kafelki budynków
  (zablokowane przygaszone) i szczegóły: rozmiar, stan, koszt i czas, wymagana technologia oraz co budynek
  daje (produkcja, towary wytwórcy, szkolone jednostki). Postaw włącza stawianie, Zamknij wraca do mapy.
- `scripts/ui/research_panel.gd` (`ResearchPanel`): ekran drzewka pod przyciskiem Badania (obok Buduj).
  Pięć zakładek gałęzi, kafelki z kodami (zbadana na zielono, w toku kolorem strzechy, zablokowana
  przygaszona, ★ z czerwonym znacznikiem w rogu), szczegóły zaznaczonej technologii z efektem, kosztem, czasem
  i wymaganiami (ramki na wymaganych kafelkach) oraz Badaj i Zamknij w miejscu Badania i Buduj.
  Szczegóły pokazują też, co technologia odblokowuje (złota ramka) i z czym łączy się przez towary
  (`TechLinks`, niebieska ramka; np. A39 Drzewcarz robi kopię dla Kopijnika z A22). Teksty zawijają się.
  Technologie z późniejszej epoki są ukryte, dopóki nie zbadasz ich wymagań (`Research.is_visible`), także
  w „Odblokowuje” i „Powiązane”; widoczna, a jeszcze niedostępna ma stan „Epoka II”.
  Zbadane technologie mają zielony kafelek ze znaczkiem w rogu. Ramki są tylko w bieżącej zakładce,
  a zakładki innych gałęzi z powiązaniami mają pasek w kolorze ramki.
- `scripts/world/ages.gd` (`Ages`): epoka i rok na pasku. Epoka I zaczyna się w 550 r., a rok rośnie
  z poziomem Dworu (550, 600, 650, 700, 750).

Wymagania technologii dla budynków i jednostek dojdą razem z efektami badań (#12).
Gra zapisuje się po każdej akcji, po ukończeniu budowy i przy zejściu do tła, a po ponownym uruchomieniu
nadrabia czas nieobecności (budowa i produkcja liczą się tak, jakby gra działała cały czas).

Do ręcznego testu na telefonie: czy Buduj, Gotowe, pasek budynków i karta dają się obsłużyć jednym
kciukiem, czy przewijanie paska palcem jest wygodne, czy budowa długiego wału kratka po kratce nie jest
zbyt męcząca, czy po zejściu do tła na kilka minut surowce przybywają i czy po zamknięciu aplikacji
(także „ubiciu” z listy ostatnich) zamek wraca z nadrobioną budową. Przy wytwórcach: czy ich rekwizyty
da się odróżnić na telefonie i czy pasek budowy z 14 budynkami przewija się wygodnie. Przy badaniach: czy kafelki
drzewka (34×14 px) dają się trafić kciukiem, czy kody i opisy są czytelne i czy badanie kończy się w tle.

## Uruchomienie

1. Zainstaluj [Godot 4.7.2](https://godotengine.org/download) (wersja standardowa, nie .NET).
2. W Godocie: **Import** → wskaż `project.godot`.
3. **F5** uruchamia scenę testową na komputerze.

## Testowy APK na telefon

Jednorazowa konfiguracja:

1. Zainstaluj JDK 17 (np. `brew install --cask zulu@17`) i Android SDK (najprościej przez Android Studio: SDK Platform-Tools, Build-Tools, SDK Platform 34+).
2. W Godocie: **Editor → Manage Export Templates → Download and Install**.
3. **Editor Settings → Export → Android**: ustaw ścieżkę do JDK i Android SDK. Debug keystore Godot tworzy sam przy pierwszym eksporcie.
4. Na telefonie włącz opcje programisty i debugowanie USB.

Potem:

- **Project → Export → Android (debug APK) → Export Project** zapisuje `build/castle_defender.apk`, albo
- ikona Androida w prawym górnym rogu edytora (**Remote Deploy**) instaluje i uruchamia grę na podłączonym telefonie jednym kliknięciem.

## Google Play (pre-alfa, test zamknięty)

Gra w sklepie nazywa się **Dunholm: Castle Siege Builder** (limit tytułu w Play to 30 znaków), pod ikoną **Dunholm**, a jej pakiet to `com.shivetay.dunhold` (preset **Android (Google Play AAB)**). Debug APK ma
`com.shivetay.dunhold.debug` i nazwę „Dunholm (debug)”, więc obie wersje mogą być na jednym telefonie. Google Play przyjmuje tylko
podpisany pakiet AAB (Gradle, target SDK 36 z szablonu Godota 4.7.2), a nie APK.

Jednorazowo:

1. Utwórz klucz wysyłania (upload key). Trzymaj go poza repo, z kopią zapasową w bezpiecznym miejscu:

   ```bash
   keytool -genkeypair -v -keystore dunhold-upload.keystore -alias upload -keyalg RSA -keysize 4096 -validity 10000
   ```

   Godot podaje jedno hasło dla keystore'a i klucza, więc ustaw oba tak samo (PKCS12 i tak to wymusza).
2. W repozytorium: **Settings → Secrets and variables → Actions → Secrets** dodaj
   `ANDROID_UPLOAD_KEYSTORE_BASE64` (wynik `base64 -w0 dunhold-upload.keystore`),
   `ANDROID_UPLOAD_KEY_ALIAS` (`upload`) i `ANDROID_UPLOAD_KEY_PASSWORD`.
3. W [Play Console](https://play.google.com/console) utwórz aplikację, włącz **Play App Signing**
   (Google trzyma klucz aplikacji, Ty tylko klucz wysyłania) i uzupełnij politykę prywatności, ocenę treści
   oraz sekcję Bezpieczeństwo danych (gra łączy się z Supabase: anonimowe konto i stan zamku).

Każde wydanie:

1. Tag `vX.Y.Z` (albo **Actions → Wydanie → Run workflow**) buduje job **AAB do Google Play**, który zapisuje
   artefakt `dunhold-X.Y.Z-google-play-aab`. Bez sekretów job tylko ostrzega i pomija AAB.
2. Pobierz `.aab` z artefaktów i wgraj go w Play Console: **Testowanie → Test wewnętrzny** (do 100 osób, od razu)
   albo **Test zamknięty** (lista testerów lub grupa Google). `version/code` rośnie z wersją, więc każdy kolejny
   AAB musi mieć wyższą wersję niż poprzedni.

Lokalnie: **Project → Install Android Build Template**, w Editor Settings ustaw release keystore, potem
**Project → Export → Android (Google Play AAB)** (odznacz *Export With Debug*).


### Logowanie kontem Google (#292, ADR 0032)

Gra wiąże konto gościa z Google tokenem ID z Credential Manager (wtyczka `DunholdGoogle`). Jednorazowo:

1. **Google Cloud → APIs & Services → Credentials** (projekt powiązany z Firebase): klient OAuth typu **Web**
   (jego identyfikator i sekret idą do Supabase) oraz klienci typu **Android** dla `com.shivetay.dunhold`
   i `com.shivetay.dunhold.debug` z odciskami SHA-1 kluczy podpisu (Play App Signing i debug).
2. **Supabase → Authentication → Sign In / Providers → Google**: włącz, wpisz identyfikator klienta Web
   w *Client IDs* i jego sekret; w ustawieniach Auth włącz **Allow manual linking**.
3. **Repozytorium → Settings → Variables**: `GOOGLE_WEB_CLIENT_ID` = identyfikator klienta Web
   (`….apps.googleusercontent.com`, publiczny). Bez niej APK działa, a Ustawienia mówią, że logowanie
   jest niedostępne.

Supabase zapisuje w `auth.identities` e-mail i imię z konta Google; gra ich nie czyta. Polityka
prywatności w Play musi o tym mówić.

Raporty błędów z gry (#500, ADR 0048) wysyłają do Supabase komunikat i stos błędu, wersję gry, platformę
i id konta. W formularzu „Bezpieczeństwo danych” w Play zaznacz *Informacje o aplikacji i jej działaniu →
Dzienniki awarii / Diagnostyka*: zbierane, nieudostępniane, w celu *Funkcjonalność aplikacji*, z możliwością
wyłączenia w grze. Przed wydaniem wgraj migrację `*_client_errors.sql` i funkcję `client_errors`.
## Testy

Wymagają Godota 4.7.2 w PATH jako `godot`. Na Windows użyj `Godot_v4.7.2-stable_win64_console.exe` i Git Bash.

```bash
bash .github/scripts/run_checks.sh          # wszystko naraz, to samo co CI
bash .github/scripts/run_tests_parallel.sh  # same testy logiki, równolegle
godot --headless --path . --script res://tests/run_tests.gd   # same testy logiki, w jednym procesie
```

Nowe testy dodajesz jako `tests/test_<nazwa>.gd` z `extends TestCase`. Każda metoda `test_*`
kończy się `return true` (wzór: `tests/test_pixel_canvas.gd`).

Baza PvP (Supabase, #21): migracje są w `supabase/migrations`, a testy RLS w pgTAP
w `supabase/tests/database`. Z Supabase CLI i Dockerem:

```bash
supabase start      # lokalny stos Supabase z migracjami
supabase test db    # testy RLS (pgTAP)
```

Połączenie gry z projektem Supabase (#22): skopiuj `config/supabase.example.json` do
`config/supabase.json` i wpisz adres projektu oraz klucz publishable (Dashboard → Project Settings →
API Keys). Plik jest w `.gitignore`; klucza serwera (`sb_secret_…`, `service_role`) nigdy tam nie wpisuj.

## Wersje i changelog

Wersja to SemVer `MAJOR.MINOR.PATCH`. Pierwsze wydanie, 0.0.1, obejmuje etapy 1 i 2 (szkielet projektu,
teren, siatka budowy i kamera). Przed 1.0.0 wersje mają postać `0.x.y`, a numer kolejnego wydania wybiera właściciel. Jedno źródło prawdy to `tools/version.py`, który trzyma w zgodzie
`project.godot`, `export_presets.cfg` (`version/name`, `version/code = MAJOR*10000 + MINOR*100 + PATCH`)
i `CHANGELOG.md`.

- **Changelog generuje się ze scalonych PR-ów.** Tytuł PR to wpis w changelogu. Podsekcję wybiera
  prefiks gałęzi (`feat/` → Dodane, `fix/` → Naprawione, reszta → Zmienione) albo etykieta PR
  (`dodane`, `zmienione`, `naprawione`, `usuniete`). Etykieta `bez-changelogu` pomija PR.
  Podgląd następnego wydania (wymaga `gh` albo `GITHUB_TOKEN`): `python3 tools/changelog.py preview`.
- Wydanie:
  1. **Actions → Przygotuj wydanie → Run workflow** (`patch`, `minor`, `major` albo `X.Y.Z`). Workflow
     generuje sekcję changelogu z PR-ów od ostatniego tagu, podbija wersję i otwiera PR „Wydanie X.Y.Z”.
     Wymaga włączonego *Settings → Actions → General → Allow GitHub Actions to create pull requests*.
     Bez tego wypchnie tylko gałąź, a PR otwierasz ręcznie.
  2. Po merge'u PR-a z wydaniem:

     ```bash
     git tag vX.Y.Z origin/main
     git push origin vX.Y.Z
     ```

  To samo lokalnie: `python3 tools/version.py bump minor`, potem commit, PR i tag.

- `python3 tools/version.py check` sprawdza zgodność wersji (uruchamia się też w CI).

## CI/CD (GitHub Actions)

| Workflow | Kiedy | Co robi |
|---|---|---|
| `ci.yml` | każdy push i PR (bez budowy APK) | wersja i changelog, import, kompilacja skryptów, test dymny, testy logiki, testy bazy (pgTAP) |
| `push-plugin.yml` | push i PR ze zmianami w `tools/android/push_plugin/`, `tools/android/google_plugin/`, `tools/android/ads_plugin/` albo `tools/android/icon_plugin/` (albo ręcznie) | budowa AAR wtyczek push, logowania Google, reklam i zimowej ikony |
| `release.yml` | tag `vX.Y.Z` | CI, debug APK (z wtyczką zimowej ikony i sprawdzeniem scalonego manifestu, ADR 0155: bez aliasu zimy job kończy się błędem), GitHub Release z opisem z changelogu (APK do pobrania na telefon), pack weryfikacji, AAB i jego wgranie na test wewnętrzny w Google Play (ADR 0138), a po zatwierdzeniu debug APK na Dysk Google (ADR 0170) |
| `release.yml` (ręcznie) | Actions → Wydanie → Run workflow | CI, debug APK, pack weryfikacji i AAB jako artefakty (przebieg → Artifacts), bez Release; z zaznaczonym `play_internal` AAB idzie też na test wewnętrzny; z `main` po zatwierdzeniu debug APK idzie na Dysk Google |
| `prepare-release.yml` | Actions → Przygotuj wydanie → Run workflow | changelog z PR-ów, nowa wersja, PR „Wydanie X.Y.Z” |
| `dependabot.yml` | co miesiąc | PR z aktualizacjami akcji |

Godot jest pobierany z oficjalnych wydań i weryfikowany przypiętą sumą SHA-512
(`.github/scripts/install_godot.sh`). Zmiana wersji Godota oznacza podmianę wersji i sum w tym pliku.
APK jest podpisany jednorazowym kluczem debug, więc przed instalacją nowej wersji odinstaluj
poprzednią. Podpis release (Google Play) dojdzie później, z kluczem w sekretach repozytorium.

## Struktura

```
scenes/          sceny Godota
scripts/         logika gry
scripts/gfx/     rysowanie proceduralne i palety
scripts/world/   dane świata: teren, siatka budowy, ekonomia, badania, armia
scripts/battle/  deterministyczna symulacja bitwy (bez renderu)
scripts/camera/  kamera z gestami (zoom 0,5×/1×/2×)
scripts/ui/      HUD
scripts/net/     klient Supabase: konto anonimowe, sesja, tryb offline
config/          wzór konfiguracji Supabase (właściwy plik poza repo)
tests/           testy headless (run_tests.gd, check_compile.gd, test_*.gd)
tools/           narzędzia (version.py, changelog.py i ich testy) i wtyczki Androida (android/push_plugin, google_plugin, ads_plugin, icon_plugin)
addons/          wtyczki edytora dunhold_*: AAR wtyczek Androida w eksporcie (push z Firebase, logowanie Google, reklamy, zimowa ikona);
                 GodotGooglePlayBilling: oficjalna wtyczka płatności Google Play 3.3.0 (MIT), gotowe AAR-y bez zmian (#892, ADR 0116)
supabase/        backend PvP: config.toml, migracje SQL i testy RLS (pgTAP)
.github/         workflowy CI/CD i skrypty instalacji Godota
.claude/skills/  skille dla agenta AI, także bezpieczeństwa i review (zob. CLAUDE.md)
.cursor/         reguły dla Cursora i Bugbota (odsyłają do CLAUDE.md i skilli)
docs/castle-defender-vault/  vault Obsidiana z notatkami projektowymi (Godot go pomija)
build/           eksportowane APK i logi (ignorowane przez git)
```

## Następny etap

Etap 8 (#130) jest zrobiony w kodzie: ustawienia obrony (#19), zadania obrony (#20) i pułapki (#100).
Gaszenie pożarów jest zadaniem obrony przy Studni (#35), komendant przeszedł do generałów (#31),
a odsłanianie pułapek do zwiadu (#28). PvE przeszło do Strażnicy, a kolumna HUD-u ma zębatkę Ustawień z trybem offline (#177). Trwa etap 9 (#131):
backend Supabase i PvP. Jest schemat bazy z RLS (#21), klient z anonimowym kontem (#22) oraz zapis
`map_seed` i `start_attack` z seedem terenu (#166), onboarding z imieniem gracza, nazwą zamku i domyślnym
władcą (#228), synchronizacja zamku z obroną z rewizjami (#23, w kodzie) i dobór przeciwnika z ekranem
3 celów (#24, migracja `match_targets` i funkcja `find_targets` są na projekcie). Konto anonimowe przetrwa
reinstalację tylko z sesją na telefonie, a logowanie kontem Google w Ustawieniach (#292, ADR 0032) wiąże je
z Google: na nowym telefonie to samo konto przywraca zamek. Do działania w APK potrzebne są klienci OAuth
w Google Cloud, dostawca Google w Supabase i zmienna repozytorium `GOOGLE_WEB_CLIENT_ID` (sekcja Google Play). Atak ma serwerowy start i koniec (#25): `start_attack` blokuje cel na czas ataku (tarcza, limit 10 startów na 10 minut, armia z zamku na serwerze w jego limicie miejsc i utrzymania żywności, #249), a `finish_attack` przyjmuje wynik tylko w limitach: łup najwyżej z niechronionych zapasów obrońcy i najwyżej tyle, ile uniosą ocaleli (piechota 5, konnica 10, Wóz 50, #235), tarcza obrońcy 8 h od 30% zniszczeń. Łup z zamków-botów też ogranicza capacity ocalałych. Klient atakuje gracza z ekranu 3 celów (#240): bitwa z kopii zamku i obrony z `start_attack`, łup z odpowiedzi `finish_attack`. Ranking PvP (#27) ma osobne tabele ataku i obrony w epoce gracza (Elo, punkty zmienia tylko serwer po bitwie); migracja `pvp_ranking` i funkcja `ranking` są na projekcie. Zamków-botów jest 20 na epokę I–V (#230, #433, #608, #966); migracja `bot_castles_age_four` (boty 60–79 i odmowa bota z wyższej epoki, ADR 0083) i nowa wersja `start_attack` (bot_idx 0–79) są na projekcie. Boty epoki V (#966, ADR 0141): migracja `age_five_bots_and_waves` (boty 80–99, licznik do 100, proch w falach epoki V) i `start_attack` z bot_idx 0–99 czekają na wgranie przez właścicielkę razem z wydaniem. Ranking PvE (#242) to trzeci widok tego ekranu: punkty za wygrane z zamkami-botami liczy serwer po `finish_attack`; migracja `pve_ranking` i nowa wersja Edge Function `ranking` są na projekcie, a dobór przeciwnika nadal używa wspólnego `rating` (przejście na ranking ataku i obrony to decyzja właścicielki). Wóz (#235) podnosi capacity łupu; migracja `wagon_carry` jest na projekcie. Limit armii przy starcie ataku (#249, migracja `army_limits`) jest na projekcie razem z nową wersją `start_attack`; klient wysyła tylko oddziały mieszczące się w limitach. Po ataku na gracza (#99) `finish_attack` zapisuje zniszczone budynki (`record_destroyed`, migracja `attack_ruins` i nowe `finish_attack` są na projekcie): tylko gotowe budynki z kopii zamku, bez umocnień, nie więcej niż procent zniszczeń. Obrońca po połączeniu czyta swoje obrony i widzi te budynki jako ruiny, które same się odbudowują (epoka I godzina, każda następna o godzinę dłużej); w ruinie Chata drwala i Rybak produkują 75%. Łup z ataku na gracza odejmuje obrońcy i dodaje atakującemu serwer (#274). Wynik ataku na gracza nie ginie przy zamknięciu gry przed odpowiedzią serwera ani bez sieci: czeka w pliku `user://attack_result.json` (`PendingFinish`) i wraca na serwer po połączeniu (#99). Z wcześniejszych etapów zostają:
część efektów badań (#12) i ogólny wygląd (#150). Sprawdzanie szczelności obrony (#199) jest w kodzie
(Komenda umocnień + Sprawdź / Domknij). Magazyn podnosi limit surowców ponad 1000 z Dworu.
Zwiad z mgłą wojny (#28, etap 10) ma część kliencką: Chata tropicieli (S1, epoka I) szkoli
Tropicieli i po S3 staje się Domem zwiadowców. Zwiad wysyła się z ekranu wyboru celu (2, 10 albo 30 min,
złoto i żywność za zwiadowcę). Wynik z seeda misji: sukces, częściowy, wykryci albo porażka;
zwiadowcy wracają wszyscy, część albo nikt. Raport jest na karcie budynku i celu. Plan ataku bez
zwiadu zakrywa cały obszar zamku (zabudowa + 1 kratka) mgłą w postaci statycznych chmur (#355, #828), a w odsłoniętym fragmencie (20–80% zabudowy) budynki, załogę, patrole
i pułapki. Zwiad na zamek-bota liczy gra, a zwiad na gracza serwer (`scout`, `scout_reports`, migracja `scouting`):
wynik z seeda serwera, raport po końcu misji. Plan ataku na gracza dostaje ze `start_attack` tylko zarys,
donżon i to, co odsłonił zwiad; pełną kopię zamku i obrony daje dopiero zatwierdzenie planu
(`launch_attack`), a bez niego serwer nie przyjmie wyniku. Migracja `scouting` i Edge Functions `scout`,
`scout_reports`, `launch_attack`, `start_attack`, `finish_attack` są na projekcie. Liczby zwiadu są tymczasowe.
Wybór strony startu ataku po zwiadzie (#601, ADR 0084) jest w kodzie: przycisk „Start: <strona> ▸” pod kartą generała
przełącza krawędź, z której wchodzi armia. Domyślna to krawędź z drogą wejścia; na gracza dochodzą strony, których
trójkąt zabudowy przeciął obszar zwiadu z ostatniej doby, a na zamkach-botach wszystkie z lądem. Serwer przyjmuje
tylko stronę odsłoniętą zwiadem zapisanym na serwerze (migracja `attack_side`, nowe wersje Edge Functions
`launch_attack`, `start_attack` i `attack_replay`). Migracja i Edge Functions są na projekcie `castle_defender`,
a pack weryfikacji nowego `sim_version` trafia na VPS z wydaniem (`docs/PO-WYDANIU.md`).
Raport i powtórka obrony (#29) są w kodzie. Migracja `attack_replay`, nowa wersja Edge Function
`launch_attack` (z planem) i nowa `attack_replay` są na projekcie. Stara wersja gry nie zatwierdzi już
ataku na gracza (`bad_plan`), więc trzeba grać z APK z #29 lub nowszego. Stara funkcja SQL
`launch_attack(uuid, uuid)` zostaje do osobnej migracji, która ją usunie. Powtórkę ma tylko obrońca
(atakujący widział bitwę na żywo). Historia obron z nickiem napastnika i okienkiem o nowych atakach (#328)
jest w kodzie; migracja `defense_history` i Edge Function `defense_history` są na projekcie.
Siła celu PvP jako przedział z serwera (#293) jest w kodzie. Migracja `target_strength` i nowe wersje Edge Functions
`find_targets` i `defense_history` są na projekcie (starsza wersja gry pomija nowe pola).
Odwet (#41, ADR 0105) jest w kodzie: przycisk w Historii obron, raz na 24 h atak na napastnika z ostatniej doby
mimo jego tarczy i Elo, w tej samej epoce, bez złota. Migracja `revenge` i nowe wersje Edge Functions `start_attack`,
`find_targets` i `defense_history` są na projekcie `castle_defender` (starsza wersja gry pomija nowe pola).
Sezony na serwerze (#639, ADR 0106) są w kodzie: tabele `seasons`, `season_results`, `season_pairs` i `season_audit`,
akcje admina `admin_season_*` (utwórz, przesuń koniec, zakończ teraz, anuluj, ustawienia, oznaczone pary), Elo tylko
w trwającym sezonie z limitem 3 zmian na parę kont, `season_closing` godzinę przed końcem i rozliczenie przez pg_cron
(ligi, spadek za brak aktywności, minimum udziału, top 4, miękki reset 0,3). Migracja `seasons` i nowa wersja
Edge Function `start_attack` (kod `season_closing`) są na projekcie `castle_defender`. Odczyty panelu (#440) są w kodzie:
migracja `season_standings` (tabela sezonu `admin_season_standings` liczona tymi samymi regułami co rozliczenie,
wspólne `private.season_standing_rows`, na projekcie `castle_defender`) i Edge Function `admin_seasons` (wdrożona); strona „Sezony” idzie
osobnym PR-em w `castle_defender_admin`, a wykluczenie z top 4 w #853. Nagrody w trakcie sezonu (#814) są w kodzie: skrzynka tygodnia za 5 zaliczonych wygranych PvP i złoto za pierwszy awans
do ligi, pocztą od serwera, liczby w ustawieniach sezonu (pola w panelu osobnym PR-em w `castle_defender_admin`);
migracja `season_rewards` jest na projekcie `castle_defender`. Skrzynia na nowy sezon (#815) jest w kodzie: `season_tick` zapisuje graczowi `season_perks` (liga z ostatniego
rozliczonego sezonu albo skrzynia powitalna, darmowy generał od Żelaznej, +1 miejsce w kolejce przez 14 dni od Stalowej)
i wysyła 3 paczki w dniach 1–3 (400/400/400 i 30 zł, paczki 2 i 3 razy mnożnik ligi ×1,0–×2,0), liczby w ustawieniach
sezonu; migracja `season_chest` jest na projekcie `castle_defender`. Użycie generała (#863) i miejsca w kolejce (#864)
w grze i władcy (#816) osobno.
Liga i sezon w grze (#640, ADR 0111) są w kodzie: Tablica ma zakładkę „Sezon” (odliczanie od zegara serwera, liga z Elo,
próg następnej, postępy, drabinka nagród lig), odznaka ligi stoi w panelu władcy i w wierszach Rankingu, a okienko
„Sezon N” zastępuje ekran „Nowy sezon” z wynikiem i nagrodami poprzedniego sezonu. Stan idzie z Edge Function `season`
(`season_me`) po zalogowaniu i co 10 minut; `pvp_ranking` ma kolumnę `league`. Migracja `season_me` i funkcje `season`
oraz nowa `ranking` są na projekcie `castle_defender`.
Trofeum sezonu na zamku (#822, ADR 0109) jest w kodzie: rozliczenie sezonu daje trofeum w kolorze ligi każdemu
z minimum udziału, gra pobiera kolekcję z `player_rewards` i stawia trofeum z zakładki Trofea w panelu Buduj (bez
kosztu i kolejki, jedno na sezon, rozbiórka zwraca je do kolekcji). W bitwie to pusta kratka. Serwer przyjmuje zamek
tylko z trofeami z kolekcji (migracja `season_trophies`, na projekcie `castle_defender`). Wariant top 4 dojdzie z #825.
Zerowanie zamków na start sezonu (#813, ADR 0107) jest w kodzie: `season_tick` zeruje zamek, ranking PvE, boosty,
tarczę i paczki sprzed sezonu (gracz z atakiem w toku po jego końcu), `players.castle_season` i `season_seed`,
nowy zamek tylko z seedem z łańcucha `WorldSeed.first_playable`, a gra przed nowym zamkiem pokazuje ekran „Nowy sezon” (#640).
Migracja `season_castle_reset` i nowa wersja `start_attack` (kod `season_reset_pending`) są na projekcie `castle_defender`.
Push o ataku (#30, ADR 0012), część serwerowa, jest w kodzie: tabela `push_tokens` (bez dostępu klienta), Edge Function `push_token` i wysyłka przez FCM z `finish_attack`, raz na atak. Migracja `push_tokens`, nowa Edge Function `push_token` i nowa wersja `finish_attack` są na projekcie; sekret `FCM_SERVICE_ACCOUNT` czeka na projekt Firebase (bez niego push się nie wysyła). Wtyczka Android i lokalne powiadomienie o końcu budowy idą w kolejnych PR-ach.
Push o ataku (#30, ADR 0012), część kliencka, jest w kodzie: własna wtyczka Androida DunholdPush
(Kotlin w `tools/android/push_plugin`, AAR budowany w CI przez `.github/scripts/build_push_plugin.sh`,
eksport w `addons/dunhold_push`), debug APK budowany przez Gradle, uprawnienie `POST_NOTIFICATIONS`,
okienko zgody przy pierwszym wejściu na Wyprawę (po odmowie znowu po 7 dniach), token urządzenia
wysyłany przez Edge Function `push_token` i przełączniki Ataki / Koniec budowy w Ustawieniach → Powiadomienia.
Push o ataku i o wozie kupca przychodzi w języku gry z tego urządzenia (ADR 0169): po polsku albo po angielsku.
Do działania potrzebny jest projekt Firebase (`config/google-services.json` poza repo, w CI sekret
`GOOGLE_SERVICES_JSON`) (część serwerowa jest już na `main` i na projekcie). Koniec budowy to lokalne powiadomienie z tej samej
wtyczki (AlarmManager, kanał `build`, bez serwera): przy wyjściu do tła gra planuje po jednym na każde
zlecenie z kolejki („Budowa zakończona”, „Palisada (poz. 3)”), a po powrocie je kasuje. Działa po zgodzie
z okienka i z włączonym przełącznikiem Koniec budowy. Po restarcie telefonu plan przepada do kolejnego
wyjścia z gry, a Android może przesunąć niedokładny alarm o kilka minut.
Wymuszenie aktualizacji (#336, ADR 0006) jest w kodzie: progi `min_code` i `recommended_code` z serwera
(migracja `client_version`), okienko o nowej wersji raz na 24 h, ekran blokady poniżej minimum (także offline,
z zapamiętaną polityką) i odrzucanie starszych wersji przez Edge Functions i zapisy zamku (`update_required`).
Migracja `client_version` i nowe wersje wszystkich Edge Functions są na projekcie (APK z #336 może iść
do graczy); progi podnosi się po każdym wydaniu według `docs/PO-WYDANIU.md` §6.
Epoka II i przejście I → II (#34) są w kodzie po stronie klienta: przebudowa Dworu z poziomu 5
z technologiami O1, G1, A7 i G30 (G30 tylko dla zamku, który jeszcze nie przeszedł, #1036), budynki wchodzą w epokę II z poziomu 5 i trzymają premie. Epoką gracza na serwerze
(`players.age`, ranking i dobór przeciwnika) zajmuje się migracja `castle_age`: po każdym zapisie zamku
serwer podnosi epokę do II, gdy zapis ma Dwór na poziomie 6+ i zbadane O1, G1, A7. Epoka tylko
rośnie, a klient nadal nie ma do niej uprawnień. Migracja `castle_age` jest na projekcie. Balans epoki II (#262, ADR 0009:
ciągła krzywa kosztu i czasu, premie poziomów 6–10) jest w kodzie, a migracja `age_two_balance` jest na projekcie (27.11.2026, na prośbę właścicielki, przed
wydaniem; w epoce II nie było wtedy żadnego gracza). Starsza wersja gry płaci za budowę epoki II mniej
i buduje krócej, niż wymaga serwer, więc jej zapis z nowym poziomem epoki II trafi na odrzut i przywrócenie
zamku z serwera; dlatego przy wydaniu klienta z #262 `min_code` podnosi się od razu, bez zwykłych 48 h
(decyzja właścicielki, wyjątek od `docs/PO-WYDANIU.md` §6), a wydanie dostaje nowy `sim_version` (ADR 0008).
Życie w zamku (#36) jest w kodzie; płynność na słabszym telefonie (próg 30 FPS) i czytelność nocy
zostają do ręcznego testu. Pozostałe budynki MVP z #35 są w kodzie (Fosa sucha, Kopiec, Pole i spichlerz, Studnia, Kamieniołom,
Wieża sygnałowa); migracja `farm_food` jest na projekcie. Sklep w Targu z darmowymi ofertami (#408, część #174)
jest w kodzie, razem z pakietami „wóz” i skróceniem budowy (#577; migracja `shop_bundles_speedup` i nowa `shop_claim` są na projekcie); panel admina do ofert idzie osobnym PR-em w `castle_defender_admin`, a zakupy za pieniądze mają część serwerową w kodzie (#893, ADR 0167: migracja `purchases`, funkcje `purchase` i `play_rtdn`, flaga `purchases` wyłączona) i klienta (#894: paczki złota w zakładce Złoto, okienko zgody, dokończenie zakupu po powrocie); panel to #895, a próba na żywo czeka na konto w Play (#889). Reklamy z nagrodą (#33, ADR 0074) mają część serwerową w kodzie: migracja `ad_rewards` (oferty za reklamę w sklepie, nonce, okna ×2 produkcji w bilansie zapisu, bez górnych granic ofert) i Edge Function `ad_reward` (nonce i SSV) są na projekcie `castle_defender`; wtyczka Androida DunholdAds (AdMob rewarded i zgody UMP, `tools/android/ads_plugin`, AAR przez `.github/scripts/build_ads_plugin.sh`, identyfikatory z `config/admob.cfg` albo zmiennych `ADMOB_APP_ID` i `ADMOB_REWARDED_UNIT`, bez nich testowe id Google) jest w kodzie, klient też (sekcja reklam w Targu z licznikiem doby i wyborem surowca ×2, przycisk Reklama w Kolejce przy budowie w toku, okna ×2 w ekonomii z zielonymi liczbami na pasku surowców, nagroda dopiero po potwierdzeniu serwera; `scripts/net/ad_net.gd`, `scripts/net/rewarded_ads.gd`), a formularz w panelu idzie kolejnym PR-em. Flaga `ads` zostaje wyłączona do wydania klienta. Poczta władcy z nagrodami (#411, serwerowa część #422) jest w kodzie; migracja `mail` i funkcje `mail_claim` oraz `admin_mail` są na projekcie, a formularz wysyłki idzie osobnym PR-em w `castle_defender_admin`. Budynki epoki II spoza MVP (#102) idą po kolei: Młyn (#388) jest w kodzie, a migracja `mill` jest na projekcie `castle_defender`; Pomost strzelecki (#389) jest w kodzie, a migracja `archer_platform` jest na projekcie `castle_defender`
(01.12.2026, za zgodą właścicielki, numer w historii jak w pliku); Kaplica (#391) i Częstokół (#390, migracja `stakes` wgrana 04.12.2026) są w kodzie, a Powroźnik z liną (#819) jest pierwszym wytwórcą epoki II (migracja `ropemaker` wgrana 05.12.2026); dalej zasięg
Domu zwiadowców (#392). Donżon strzela jak wieża,
gdy stoją na nim strzelcy obrońcy, i nie ma już ulepszeń; z wieży i donżonu strzelcy sięgają dalej (#232).
Etap 11 (#133) zaczynają generałowie (#31) w kodzie. Migracje `attack_general` i `general_budget` oraz nowe wersje Edge Functions
`launch_attack` i `attack_replay` są na projekcie `castle_defender`. Komendant zdobywa PD w obronie fali PvE
i przed graczem (ADR 0163, migracja `defense_xp`: 20 PD, za odpartą 40, przyznaje serwer, najwyżej 20 obron na dobę); generałowie z poziomami 4–5 i pozostała dziewiątka postaci zostają na kolejne zadania,
a perki władcy (#32) są w kodzie: migracja `ruler_perk` i nowe wersje Edge Functions `launch_attack`
i `attack_replay` (pole `ruler_perk`) są na projekcie `castle_defender`. Miejsca 2 i 3 oraz
pozostałe 13 perków zostają na kolejne zadania.
Dwór z epokami i garnizon (#81) domyka etap 4: migracja `garrison` (nowa wersja `begin_attack`) jest na
projekcie `castle_defender`. Bilans surowców (#282, migracja `economy_growth`) i fale PvE przez serwer (#288,
migracja `pve_wave_results` i Edge Function `pve_wave`) też są na projekcie: stara wersja gry, która dolicza
łup z bota albo nagrodę fali sama, trafia z takim zapisem na odrzut i przywrócenie zamku z serwera. Wygląd Dworu w epokach IV–VI dojdzie z tymi epokami (#43, #46, #51).
Szkielet epoki III (#104, ADR 0022) jest w kodzie: poziomy 11–15, przejście II → III z Dworem II.5 i G6, krzywa
i premie do poziomu 15, paleta `AGE_III` i Dwór z rysunkiem na każdym poziomie epoki III. Migracja `age_three_balance`
jest na projekcie `castle_defender`; wydanie dostaje nowy `sim_version` (ADR 0008), bo umocnienia na poziomach 11–15 zmieniają bitwę.
Kolejność epoki III (#38): po #104 idzie
#102 (budynki epoki II), potem #103 (budynki i rysunki epoki III), #93, #105/#106, #39/#40/#107/#108 i #433
(boty epoki III) przed wydaniem.
Budynki epoki III (#103) idą w 9 PR-ach (ADR 0026). Pierwszy, kamienny wygląd i nazwy od poziomu 11 z kamieniem
odpornym na topór i ogień, jest w kodzie (bez migracji, zmiana bitwy wchodzi z nowym `sim_version`). Drugi,
technologie Obrony O5–O10 (#442), też (niżej).
Technologie Obrony O5–O10 (#442) są w kodzie. Migracja `defense_techs_age_three` jest na projekcie `castle_defender`
(29.11.2026, za zgodą właścicielki): serwer zna O5–O10 oraz koszt i czas badań epoki III (wcześniej przyjąłby
badanie epoki III od ręki). Starszy klient nie bada O5–O10, więc jego zapisy przechodzą jak dotąd. O5 i O6 zmieniają bitwę, więc wydanie dostaje nowy
`sim_version` (ADR 0008), a pack weryfikacji musi być na serwerze przed APK. O9 Machikuły (#445, ADR 0187) są w kodzie bez migracji, też z nowym `sim_version`. Dalej w #103: Pałac kasztelana (O10 Fosa wodna, #446, i O8 Baszta
okrągła, #444, niżej).
O7 Brona (#443, ADR 0057) jest w kodzie: bez migracji, zmiana bitwy wchodzi z nowym `sim_version` i packiem weryfikacji
przed APK.
Manewry Osłona i Fałszywy atak oraz zadania Rezerwa i Odwrót do donżonu (#106, ADR 0030) są w kodzie. Migracja
`manoeuvres_age_three` (manewry 0..8 z kluczem `escort`, zadania obrony 0..9, A11/O26/O27 w drzewku) jest na projekcie
`castle_defender` (29.11.2026, za zgodą właścicielki). Obecny klient ma dla manewrów 0–6 te same reguły, więc jego
plany przechodzą jak dotąd. Zmiana bitwy wchodzi z nowym `sim_version`.
Ta sama migracja dodaje wyzwalacz `attacks_check_plan_techs`: plan ataku z manewrem bez epoki albo technologii
w zamku atakującego na serwerze dostaje `bad_plan` (dotąd sprawdzał to tylko klient, także dla A3–A6).
Wieża oblężnicza, Wybicie wyłomu i Podkop (#458–#460) są w kodzie (trzy PR-y gałąź za gałęzią), więc #106 jest
skończone: wszystkie manewry i zadania obrony do epoki III.
Donżon rosnący z epoką (ADR 0027) jest w kodzie. Migracja `keep_by_age` jest na projekcie `castle_defender`
(29.11.2026, za zgodą właścicielki), więc nowy klient może zapisywać donżon 6 albo 11. Zmiana bitwy wchodzi z nowym
`sim_version`.
Technologie produkcji żelaza epoki III (#461) są w kodzie, na razie bez efektów. Migrację `iron_techs_age_three`
(nowe drzewko `private.tech_tree`) wgrywa właścicielka razem z wydaniem; bez niej serwer odrzuci zapis z nowym
kodem jako nieznany (`bad_research`).
Węglarz i Kopalnia rudy (#462) oraz Kuźnia (#463) są w kodzie. Migracje `iron_producers` i `forge` są na projekcie
`castle_defender` (30.11.2026, za zgodą właścicielki), więc nowy klient może zapisywać 26 towarów i budynki 34–36;
starszy klient z 22 albo 24 towarami działa dalej. Wydanie dostaje nowy `sim_version` (nowe rodzaje budynków
w bitwie) i pack weryfikacji z wpisem w `private.sim_versions`.
Płatnerz (#464) jest w kodzie. Migracja `armorer` jest na projekcie `castle_defender` (30.11.2026, za zgodą
właścicielki, numer w historii jak w pliku), więc nowy klient może zapisywać 28 towarów i budynek 37; starszy
klient z 22, 24 albo 26 towarami działa dalej. Wydanie dostaje nowy `sim_version`.
Serwer liczy zużycie towarów (#493, ADR 0035): zapis zamku z jednostkami albo pułapkami bez towarów (`unit_no_goods`,
`trap_no_goods`) albo z towarem bez zużycia wejść, np. bronią bez żelaza (`goods_no_inputs`), dostaje PT422.
Migracja `goods_consumption` jest na projekcie `castle_defender` (30.11.2026, za zgodą właścicielki, numer w historii
jak w pliku); zmienia tylko serwer, więc starszy klient działa dalej.
Warsztat kuszniczy (#465) jest w kodzie. Migrację `crossbow_workshop` wgrywa właścicielka przy wydaniu, przed
klientem z #465 (nowy klient zapisuje 30 towarów i budynek 38); starszy klient z 22–28 towarami działa dalej.
Bilans zużycia towarów z #493 liczy też kusze (żelazo i cięciwa) oraz żelazne strzały i bełty (żelazo i pióra).
Wydanie dostaje nowy `sim_version`.
Rusznikarnia (#620) jest w kodzie. Migrację `gunsmith` wgrywa właścicielka przy wydaniu, przed klientem z #620
(nowy klient zapisuje 31 towarów i budynek 43); starszy klient z 22–30 towarami działa dalej. Bilans zużycia towarów
liczy 2 żelaza na hakownicę. Wydanie dostaje nowy `sim_version`.
Wytwórcy epoki IV (#621) są w kodzie. Migracja `forge_age_four` jest na projekcie `castle_defender` (4.12.2026, za zgodą
właścicielki, numer w historii jak w pliku), więc nowy klient może zapisywać 35 towarów; starszy klient z 22–31
towarami działa dalej. Bilans zużycia towarów liczy
żelazo toporów, pik i kul oraz żelazo i skórę napierśników. Bitwa nie widzi towarów, więc `sim_version` zostaje.
Technologie Obrony epoki IV (#611) są w kodzie. Migracja `defense_techs_age_four` jest na projekcie `castle_defender`
(4.12.2026, za zgodą właścicielki, numer w historii jak w pliku), więc nowy klient może zapisywać O11–O13; starszy klient
działa dalej. Bitwa się nie zmienia, więc `sim_version` zostaje. Dalej w epoce IV: Baszta artyleryjska (#614), Mur obniżony (#613) i Barbakan (#615).
Pikinier i Hakownik (#622) są w kodzie. Migracja `pikeman_arquebusier` jest na projekcie `castle_defender` (4.12.2026,
za zgodą właścicielki, numer w historii jak w pliku), więc nowy klient może zapisywać jednostki 29 i 30; starszy klient
działa dalej. Łamanie szarży i wolne przeładowanie
zmieniają bitwę, więc wydanie dostaje nowy `sim_version` i pack weryfikacji.
Drab (#623) jest w kodzie. Migracja `mercenary` jest na projekcie `castle_defender` (4.12.2026, za zgodą właścicielki,
numer w historii jak w pliku), więc nowy klient może zapisywać jednostkę 31; starszy klient działa dalej. Szybsze wspinanie i topór Draba zmieniają bitwę, więc wydanie dostaje nowy
`sim_version` i pack weryfikacji.
Prochownia (#616) i Ogniomistrz (#625) są w kodzie. Migracje `powder_house` i `fire_master` są na projekcie
`castle_defender` (4.12.2026, za zgodą właścicielki, numery w historii jak w plikach), więc nowy klient może zapisywać
budynek 44, 36 towarów i jednostkę 32. Starszy klient działa dalej, ale jego nowy Hakownik bez prochu dostaje odmowę
`unit_no_goods`. Wybuch Prochowni i garnki zmieniają bitwę,
więc wydanie dostaje nowy `sim_version` i pack weryfikacji.
Puklerz żelazny (#534) jest w kodzie. Migracja `iron_buckler` jest na projekcie `castle_defender` (4.12.2026, za zgodą
właścicielki, numer w historii jak w pliku), więc nowy klient może zapisywać 37 towarów. Starszy klient
działa dalej, ale jego nowy Puklerznik w zamku epoki IV dostaje `unit_no_goods`. Bitwa się nie zmienia.
Działa epoki IV (#626) są w kodzie. Migracja `artillery_age_four` jest na projekcie `castle_defender` (4.12.2026, za zgodą
właścicielki), więc serwer przyjmuje zapis zamku z działami i z A13/A14. Działa zmieniają
bitwę, więc wydanie dostaje nowy `sim_version` i pack weryfikacji. Utrzymanie dział w złocie wejdzie z #535.
Wóz bojowy (#627) jest w kodzie. Migracja `war_wagon` jest na projekcie `castle_defender`. Osłona wozem zmienia bitwę, więc wydanie dostaje nowy `sim_version` i pack
weryfikacji. Utrzymanie wozu w złocie wejdzie z #535.
Rycerz konny (#469) jest w kodzie. Migracja `knight` jest na projekcie `castle_defender` (4.12.2026, za zgodą
właścicielki, numer w historii jak w pliku), więc nowy klient może zapisywać jednostkę 37; starszy klient działa dalej. Szarża Rycerza zmienia bitwę, więc wydanie dostaje nowy `sim_version` i pack weryfikacji.
Fosa wodna (#446, ADR 0037) jest w kodzie. Migracja `water_moat` jest na projekcie `castle_defender` (30.11.2026,
za zgodą właścicielki, numer w historii jak w pliku), więc nowy klient może zapisywać budynek 39; starszy klient działa
dalej. Fosa zmienia bitwę (Taran, spowolnienie), więc wydanie dostaje nowy `sim_version` i pack weryfikacji.
Baszta okrągła (#444) jest w kodzie. Migracja `round_tower` jest na projekcie `castle_defender` (2.12.2026, za zgodą
właścicielki, numer w historii jak w pliku), więc nowy klient może zapisywać budynek 41. Starszy klient działa dalej. Baszta zmienia bitwę, więc wydanie dostaje nowy `sim_version` i pack weryfikacji.
Miejsca kolejki za złoto (#447, ADR 0042) są w kodzie. Migracja `queue_slots` jest na projekcie `castle_defender`
(1.12.2026, za zgodą właścicielki, numer w historii jak w pliku), więc nowy klient może zapisywać `queue.extra_slots`;
starszy klient działa dalej.
Bitwa się nie zmienia, więc `sim_version` zostaje. Kolejka badań za złoto to #527.
Pawężnik i Halabardnik (#466) są w kodzie. Migracja `halberdier_pavisier` jest na projekcie `castle_defender`
(30.11.2026, za zgodą właścicielki, numer w historii jak w pliku), więc nowy klient może zapisywać jednostki 16–17
i A23; starszy klient działa dalej. Wydanie dostaje nowy `sim_version` (nowe jednostki w bitwie).
Kusznik (#467) jest w kodzie. Migracja `crossbowman` jest na projekcie `castle_defender` (1.12.2026, za zgodą
właścicielki, numer w historii jak w pliku), więc nowy klient może zapisywać jednostkę 18; starszy klient działa dalej. Wydanie dostaje nowy `sim_version` (Kusznik w bitwie).
Puklerznik (#468) jest w kodzie. Migracja `buckler_swordsman` jest na projekcie `castle_defender` (1.12.2026, za zgodą
właścicielki, numer w historii jak w pliku), więc nowy klient może zapisywać jednostkę 19; starszy klient działa dalej.
Wydanie dostaje nowy `sim_version` (Puklerznik w bitwie).
Cieśla, Drabiniarz i Kot (#105 PR (a)) są w kodzie. Migracje `siege_engineering` i `cover_engines` są na projekcie
`castle_defender` (wgrane 1.12.2026 za zgodą właścicielki, numery w historii jak w plikach), więc nowy klient może zapisywać
jednostki 20–22, a Osłona Kota i Tarana działa po A6. Taran od wgrania zajmuje 5 Ży/h także u starszego klienta. Wydanie dostaje nowy `sim_version` (kładki, naprawy, drabiny i Kot w bitwie).
Artyleria (#105 PR (b)) jest w kodzie. Migracja `artillery` jest na projekcie `castle_defender` (wgrana 1.12.2026 za zgodą
właścicielki, numer w historii jak w pliku), więc nowy klient może zapisywać jednostki 23–26 i badania A35, A36 i A9.
Wydanie dostaje nowy `sim_version` (artyleria w bitwie).
Wieża oblężnicza i Górnik (#105 PR (c)) są w kodzie. Migracja `siege_tower_miner` jest na projekcie `castle_defender`
(wgrana 1.12.2026 za zgodą właścicielki, numer w historii jak w pliku), więc nowy klient może zapisywać jednostki 27–28
i badania A10 i A30. Wydanie dostaje nowy `sim_version` (Wieża i Górnik w bitwie).
Wybicie wyłomu (#459) jest w kodzie. Migracja `breach` jest na projekcie `castle_defender` (wgrana 1.12.2026 za zgodą
właścicielki, numer w historii jak w pliku), więc serwer przyjmuje plan z manewrem 9. Wydanie dostaje nowy
`sim_version` (Wybicie wyłomu w bitwie).
Wieża oblężnicza (#458) jest w kodzie. Migracja `siege_tower_manoeuvre` jest na projekcie `castle_defender`
(wgrana 1.12.2026 po `breach` za zgodą właścicielki), więc serwer przyjmuje plan z manewrem 10. Wydanie dostaje nowy
`sim_version` (Wieża oblężnicza w bitwie).
Podkop (#460) jest w kodzie. Migracja `mining` jest na projekcie `castle_defender` (wgrana 1.12.2026 po
`siege_tower_manoeuvre` za zgodą właścicielki), więc serwer przyjmuje plan z manewrem 11. Wydanie dostaje nowy
`sim_version` (Podkop w bitwie).
Weryfikacja ataków PvP przez worker (#284, #304): migracja `attack_verification` jest na projekcie w trybie
`shadow` (skutki ataku jak dotąd, worker tylko porównuje). Worker na VPS (`server/verifier/`) czeka na hasło roli
`verifier` i pack `verify_501.pck` (#305).
