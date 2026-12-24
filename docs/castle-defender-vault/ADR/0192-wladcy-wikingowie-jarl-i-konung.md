# ADR 0192: Władcy wikingowie Jarl i Konung: płatny styl z perkiem, wyglądem i wałem zamiast ostrokołu

- **Status:** przyjęty
- **Zmieniony przez:** [[ADR/0238-wladcy-mieszko-i-jan-iii|ADR 0238]] (druga para: Mieszko I i Jan III, z imionami i z ostrokołem)
- **Uściślenie (18.12.2026, #1212):** pkt 10 na razie bez startu sezonu; wikinga wybiera się tylko po „Zacznij od nowa”
- **Uściślenie (19.12.2026, #1214):** pkt 5 w zwiadzie i raporcie dotyczy tylko budynków; zwiad zna klasę oddziału, a raport liczby. Listę w Wiki do sprzedaży (#1217) widzi posiadacz wikinga
- **Uściślenie (19.12.2026, #1213):** „strzały” Konunga to strzały i kule jednostek oraz strzały wież, bez dział na wieżach;
  −10% strzelców dotyczy jednostek i budynków. −10% Jarla obejmuje też Pomost na wale. Serwer odrzuca ostrokół na
  poziomach 1–10 i zlecenie na niego (`viking_palisade`). Próg balansu: najwyżej 5 punktów procentowych wygranych ponad
  najlepszego władcę sezonowego, osobno w ataku i w obronie (`tools/ruler_balance.gd`)
- **Uściślenie (19.12.2026, #1215):** pkt 8 i 9. Kapliczka epoki I to u wikinga „Kamień runiczny” (na kafelku „Runy”), od epoki II zostaje
  Kaplica. Budynki rosną z poziomem, obrys w kratkach się nie zmienia, a przy murze długi dom zostaje przybudówką.
  Tarcza wisi na co 2. kratce wału (epoki I–II) i co 4. kratce muru (III). Budynki odkryte zwiadem rysują się w stylu
  właściciela (władca z karty celu), a nazwy zależą tylko od własnego władcy
- **Uściślenie (19.12.2026, #1216):** pkt 8, epoki IV–VI. Akcenty są od pierwszego poziomu epoki: głowy smoków na domach
  z kalenicą, Dworze i Kaplicy, po dwie tarcze przy wejściu Dworu, Donżonu, bramy, Kwater i Dworu drużyny, tarcza na co 4.
  kratce wału i muru (Stok bez tarcz), wszystkie proporce w kolorze władcy. Budowle artyleryjskie dostają tylko kolor
  proporca; głowy ma z nich jedynie Rusznikarnia
- **Uściślenie (19.12.2026, #1217):** pkt 11 i 13. Produkty `ruler_jarl` i `ruler_konung`, cena w Play Console nadal
  otwarta. Władcę kupuje się raz na konto gry i pilnuje tego serwer, a w Google zakup zamyka się (consume) jak złoto.
  Posiadanego, także od admina, nie da się dokupić; gdy gracz dostanie go po otwarciu płatności, Google oddaje pieniądze.
  Władca nie zajmuje limitów złota. Zwrot zabiera tylko to, co dał zakup, i liczy się do blokady po 3 zwrotach;
  potem można kupić ponownie. Oferty nie ma w migracji, więc sprzedaż jest ukryta, dopóki nie doda jej admin
- **Data:** 2026-12-18
- **Issue:** #270

## Kontekst

#270 chce frakcji (wiking, arabski, krzyżowcy, słowiański) z własnymi jednostkami i wyglądem osady. [[Roadmapa do 1.0]]
odkłada frakcje z własnymi jednostkami i bonusami na czas po 1.0. Właścicielka chce teraz przygotować dwóch władców
w stylu wikingów.

Fakty z kodu i vaultu:

- Jest Kasztelan bez perka i 4 władców sezonowych z draftu top 4 ([[ADR/0096-wladcy-sezonu-1-draft-top-4|ADR 0096]]).
  Wybór jest jeden na sezon ([[ADR/0112-wladcy-odblokowania-draft-wybor-na-sezon|ADR 0112]]).
- Władcy kupieccy za pieniądze mieli czekać na dane z Sezonu 1, z perkiem w tym samym budżecie co inni
  ([[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania|ADR 0116]], pkt 2, #897).
- Zakupy Google Play działają na produkcji tylko dla paczek złota, za wyłączoną flagą `purchases`. Zwrot pieniędzy nie
  jest jeszcze sprawdzony na żywo (#1204). Trwałe odblokowania trzyma `entitlements`.
- Oddział w bitwie to odznaka z ikoną 5×5 px, nie ludzik. Nazwy i ikony jednostek są wspólne dla całej gry.
- Ostrokół i Mur kurtynowy epoki III to ta sama budowla. Wał ma 150% wytrzymałości rodzaju, ostrokół 100%.
  W epoce III nowy mur można postawić od razu na poziomie 11 ([[ADR/0064-nowy-budynek-od-wybranej-epoki-zamku|ADR 0064]]).

## Decyzja

**1. Zakres.** Powstają dwaj władcy ze stylem: **Jarl** (najeźdźca) i **Konung** (król drużyny). Styl to perk, portret,
dekoracje oraz wygląd i nazwy istniejących jednostek i budynków. Nowych jednostek z własnymi statystykami, własnej
ekonomii, manewrów ani badań nie ma. Pozostałe style z #270 zostają na później.

**2. Portrety.** Same tytuły, bez imion i wariantów płci. Jarl: hełm z okularami, ruda broda w warkoczach, topór za
ramieniem. Konung: siwa broda, złota obręcz, płaszcz z futrem i okrągłą zapinką. Bez hełmów z rogami.

**3. Dekoracje.** Każdy władca ma ozdobę pod portretem i zestaw portretu
([[ADR/0158-wyglad-wladcy-ozdoby-i-katalog-kosmetyki|ADR 0158]]): Jarl skrzyżowane topory i okrągłą tarczę z umbem,
czerwień z czernią; Konung skrzyżowane włócznie i okrągłą tarczę z umbem, błękit ze złotem. Ramki mają wzór plecionki.
Dekoracje działają z każdym władcą od razu po zakupie. Przychodzą tylko z władcą albo od admina.

**4. Jednostki.** Siedem jednostek dostaje u wikinga nową nazwę i ikonę, wspólną dla obu władców. Statystyki, koszty
i wymagania się nie zmieniają. Reszta, w tym cała piechota od epoki IV, zostaje bez zmian.

| Jednostka | Nazwa wikińska | Epoka |
|---|---|---|
| Kmieć | Karl | I |
| Topornik | Berserk | I |
| Oszczepnik | Dreng | I |
| Tarczownik | Hirdman | I |
| Włócznik | Wiking | II |
| Drużynnik | Huskarl | II |
| Halabardnik | Wareg | III |

**5. Co widzi rywal.** W zwiadzie, bitwie, raporcie i powtórce oddziały i budynki wyglądają tak, jak u właściciela.
Karta pokazuje obie nazwy, np. „Huskarl (Drużynnik)”, a Wiki ma listę odpowiedników. Kolor ramki strony się nie zmienia.

**6. Perki** (liczby TYMCZASOWE), na klasy jednostek, więc działają we wszystkich epokach:

| Władca | Plus | Minus |
|---|---|---|
| Jarl, „Nagły najazd” | lekka piechota w ataku +1 szybkości | własny wał, mur, ostrokół i brama −10% wytrzymałości |
| Konung, „Mur tarcz” | ciężka piechota −15% obrażeń od strzał, w ataku i w obronie | własna klasa strzelecka −10% obrażeń, w ataku i w obronie |

**7. Bez ostrokołu.** W epokach I–II wiking (obaj władcy) nie buduje Ostrokołu. Ma Wał grodowy, Suchy rów, Zasieki,
Wrota i baszty. Mury wchodzą normalnie od epoki III, od poziomu 11. Samouczek prosi o 4 odcinki wału. Serwer odrzuca
zapis zamku wikinga z ostrokołem na poziomie 1–10. Rekompensaty na razie nie ma.

**8. Budynki.** Epoki I–II: długie domy, smocze głowy na szczytach, tarcze na wale i bramie. Dachy z darnią
w epoce I, z drewnianego gontu w epoce II (darń zostaje na chatach gospodarczych), a Długi dom ma złoty dach. Epoka III:
kamienne mury jak dziś, domy z dachami jak w kościołach klepkowych. Epoki IV–VI: zwykłe budynki z akcentami (smocze
szczyty, tarcze, chorągwie). Własny rysunek mają Dwór, Donżon, brama, Kwatery, Dwór drużyny i Kaplica; reszta domów ma
wspólny dach i szczyt, a kopalnie, pola i działa zostają bez zmian. Jarl i Konung różnią się tylko kolorem tarcz i chorągwi.

**9. Nazwa Dworu.** Dwór wikinga to we wszystkich epokach „Długi dom” (EN „Viking Hall”), na karcie „Długi dom (Dwór)”.
Warunki typu „wymaga Dworu 5” i nazwy innych budynków się nie zmieniają.

**10. Wybór władcy.** Zakup nigdy nie zmienia obecnego zamku. Jarla i Konunga wybiera się tylko na pierwszym ekranie
nowego zamku: po „Zacznij od nowa” albo na start sezonu. Wikiński wygląd i nazwy działają tylko z tym władcą. Dla władców
z draftu zostaje jeden wybór na sezon z ADR 0112.

**11. Sprzedaż.** Dwa osobne, trwałe produkty za prawdziwe pieniądze, bez pakietu. Teraz powstaje tylko przygotowanie:
sprzedaż rusza razem z płatnościami, najwcześniej na start Sezonu 1, bez czekania na jego dane. **Cena jest otwarta.** Przed
sprzedażą gracz nie widzi wikingów; pokaże ich oferta z panelu admina przy włączonej fladze `purchases`. Nowej flagi nie ma.
Do testów admin nadaje władcę kontu.

**12. Karta w sklepie** pokazuje portret z dekoracjami, obrazek osady, plus i minus perka oraz informacje: władcę wybiera
się przy nowym zamku, w epokach I–II nie ma ostrokołu, balans perka może się zmienić.

**13. Zwrot** zabiera władcę, wygląd i dekoracje od razu, a władcą zostaje Kasztelan. Zamek i wojsko zostają. Trwająca
bitwa kończy się z władcą z chwili startu. Sprzedaż nie rusza, zanim zwrot nie zostanie sprawdzony na żywo.

**14. Balans.** Przed wydaniem seria symulowanych bitew: Jarl i Konung nie mogą wygrywać wyraźnie częściej niż darmowi
władcy sezonowi. Osobno liczy się Jarl z perkiem „Szybki marsz” (razem +2 szybkości) i Konung z Mistrzem tarcz oraz
szykiem muru tarcz; w razie potrzeby wchodzi limit. Po wydaniu liczby zmieniają się tylko między sezonami.

**15. Makiety przed kodem:** portrety (po 2 warianty na władcę, obok Kasztelana i Wodza), dekoracje, 7 ikon (także na
odznace w bitwie) i osada w epokach I, II, III i V, dziś i w wersji wikińskiej.
Właścicielka przyjęła je 18.12.2026 z portretami w wariancie A (#1210).

## Rozważane opcje

- **Władcy ze stylem** (wybrana): wyraźny charakter bez drugiego zestawu jednostek do balansowania.
- **Pełna frakcja z własnymi jednostkami**: odrzucona teraz, zostaje po 1.0 jak w roadmapie.
- **Sprzedaż za złoto z gry, draft top 4 albo dostęp dla każdego**: odrzucone, właścicielka wybrała prawdziwe pieniądze.
- **Czekanie na dane z Sezonu 1** (ADR 0116): odrzucone; przygotowanie powstaje teraz.
- **Wygląd od razu po zakupie, z dowolnym władcą**: odrzucony; wygląd należy do władcy.
- **Zmiana władcy w trakcie zamku**: odrzucona; nowy władca tylko z nowym zamkiem.
- **Jeden z władców jako wojowniczka**: odrzucone, zostaje zasada ADR 0096.
- **Brak wszystkich umocnień w epokach I–II**: odrzucony. Zamek byłby bezbronny wobec fal i w PvP, a wał i rów pasują do
  wikingów.
- **Osobne nazwy i ikony dla każdego władcy**: odrzucone; przy 5×5 px różnica byłaby prawie niewidoczna.
- **Nowe nazwy wszystkich budynków**: odrzucone; myliłyby warunki i podpowiedzi. Wyjątkiem jest Dwór.

## Konsekwencje

- Symulacja: perki zmieniają bitwę, więc potrzebna jest nowa `sim_version` i pack weryfikacji. Od Sezonu 1 taka zmiana
  wchodzi tylko na start sezonu ([[ADR/0137-wydania-epok-i-premiera-1-0-w-cyklu-sezonow|ADR 0137]]).
- Ryzyko „pay to win”: płatny perk działa w PvP. Chronią przed nim minus perka, symulacje z pkt 14 i udział wyborów
  w panelu admina.
- Wał jest mocniejszy od ostrokołu i nie płonie, więc pkt 7 może być zaletą. Rozstrzygną to symulacje.
- Serwer: odblokowanie władcy, wybór przy nowym zamku, perk w ataku i kontrola ostrokołu. Klient nie przyznaje władcy;
  nieposiadany władca to `ruler_locked`. Nowe dane gracza: posiadani władcy i wybór przy zamku, kasowane z kontem; dowód
  zakupu według [[ADR/0167-platnosci-serwer-zgoda-limity-retencja|ADR 0167]]. Testy pgTAP: właściciel tak, obcy nie.
- Grafika w kodzie, nowe kolory w palecie. Cache tekstur budynków dostaje motyw wikiński, jak zimowy.
- Każda kolejna epoka i jednostka musi odpowiedzieć, jak wygląda u wikinga.
- Kolejność, każdy punkt w osobnym PR: makiety, serwer, portrety z dekoracjami i wyborem, perki z pkt 7 i symulacjami,
  jednostki, budynki epok I–III, akcenty epok IV–VI po scaleniu epoki VI, sprzedaż ze zwrotami.

## Dotknięte notatki

- [[Władca i generałowie]]: nowa sekcja „Władcy wikingowie”.
- [[Roadmapa do 1.0]]: władcy ze stylem przed pełnymi frakcjami.
- [[Otwarte pytania]]: wpis w „Ustalone”; cena otwarta.
- [[ADR/0112-wladcy-odblokowania-draft-wybor-na-sezon|ADR 0112]] i
  [[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania|ADR 0116]]: linia „Zmieniony przez”.
