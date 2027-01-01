# Władca i generałowie

Gracz jest władcą zamku i ma własne perki. Do tego dowodzą generałowie: jeden prowadzi atak, drugi (komendant) dowodzi obroną. Generałowie nie mają państw ani narodowości, tylko archetypy zgodne z epoką.

## Perki władcy

- Perków nie wybiera się z listy ([[ADR/0002-perki-wladcy-z-technologii|ADR 0002]], #308). Władca ma 0–1 perk wrodzony (osobna pula, dojdzie z nowymi władcami; Kasztelan nie ma żadnego) i 1 miejsce na perk z technologii. Kolejnych miejsc nie będzie ([[ADR/0054-perki-wladcy-epoki-iii-i-zamiana|ADR 0054]], #39).
- Perki z technologii to linie z poziomami, po jednej technologii na poziom: Zdobywca → Łupieżca (A60, A61), Gospodarz grodu (O23, O24: 10 → 15% wytrzymałości), Gospodarny → Budowniczy (G25, G26), Ukochany władca (U14, U15: 10 → 15 morale). Poziom 1 jest w epoce I, poziom 2 w epoce II i wymaga poziomu 1. Łupieżca i Budowniczy dokładają swój efekt do poziomu 1.
- Poziom 3 jest w epoce III i wymaga poziomu 2 (ADR 0054): Oblegający (A62: Łupieżca i machiny atakującego +15% HP), Gospodarz grodu III (O28: budynki +20%), Kupiec (G27: Budowniczy i +10% złota z botów i fal PvE), Ukochany władca III (U16: +20 morale załogi).
- Poziom 4 jest w epoce IV, wymaga poziomu 3 i dokłada nowy perk ([[ADR/0203-perki-wladcy-epoki-iv-poziom-4-linii|ADR 0203]], #644): Pogromca murów (A65: Oblegający i +15% obrażeń ataku w budynki), Niezłomny (O31: budynki +20% i tarcza po przegranej obronie 12 h zamiast 8 h), Uczony (G34: Kupiec i badania −15% czasu), Charyzma (U17: +20 morale załogi i +10 morale oddziałów w ataku). Mistrz intryg czeka na sabotaż (#637).
- Poziom 5 jest w epoce V, wymaga poziomu 4 i dokłada nowy perk ([[ADR/0224-perki-wladcy-epoki-v-poziom-5-linii|ADR 0224]], #47): Strateg (A66: Pogromca murów i +10% obrażeń oddziałów z fal 2–4), Mistrz fortyfikacji (O32: Niezłomny, a mury, bramy i baszty jeszcze +10% wytrzymałości), Szafarz (G35: Uczony i pojemność magazynów +20%), Żelazna dyscyplina (U18: Charyzma, a oddziały wycofują się dopiero poniżej 20 morale, w ataku i w obronie).
- Zamiana perka (ADR 0054): S14 Kancelaria władcy (epoka III, wymaga S5, koszt i czas ×3) odblokowuje dwa silniejsze perki zamiany, Wódz-uzdrowiciel (A63: +10% obrażeń w ataku, co 2 s oddziały ataku odzyskują 1% HP) i Pan na zamku (O29: budynki +15% i +15 morale załogi). Perk zamiany zastępuje perk z linii na stałe, a zamiana kosztuje 500 zł (bez perka z linii jest darmowa). Po zamianie wszystkie linie i drugi perk zamiany są zablokowane.
- Pierwsza technologia perkowa wybiera linię na stałe i blokuje pozostałe linie we wszystkich epokach. Okno 24 h i opłata za zmianę znikają. Serwer liczy perk z badań w zapisie zamku (jedna linia, poziom 2 od epoki II, poziom 3 i perk zamiany od epoki III, poziom 4 od epoki IV, poziom 5 od epoki V) i pilnuje opłaty za zamianę.
- Miejsca na perki: jedno. Wcześniejszy plan (2. miejsce w epoce III, 3. w epoce V) zastąpiły poziom 3 i zamiana (ADR 0054).
- Perki władcy działają na cały zamek: w ataku, w obronie i w gospodarce.
- Wcześniej (#32): wybór 1 z 6 perków z portretu władcy, zmiana darmowa raz na 24 h, potem 50 zł; zastąpione przez ADR 0002. Utracone perki z listy: #349.

Pełna lista perków z notatki (pomysły na 1.0; w grze są 4 linie powyżej z poziomami 1–5 i 2 perki zamiany):

| Perk | Kategoria | Od epoki | Efekt |
| --- | --- | --- | --- |
| Zdobywca | atak | I | +10% obrażeń wszystkich oddziałów w ataku |
| Łupieżca | atak | II | +15% łupu z ataków PvP |
| Oblegający | atak | III | inżynieria i artyleria +15% HP |
| Strateg | atak | V | oddziały z fal 2–4 +10% obrażeń |
| Gospodarz grodu | obrona | I | wszystkie budynki +10% wytrzymałości |
| Czujny | obrona | II | pułapki +20% obrażeń |
| Niezłomny | obrona | IV | tarcza po przegranej obronie +4 h |
| Mistrz fortyfikacji | obrona | V | mury, bramy i baszty +10% wytrzymałości |
| Gospodarny | gospodarka | I | +10% produkcji wszystkich surowców |
| Budowniczy | gospodarka | II | budowa −10% czasu |
| Kupiec | gospodarka | III | +20% złota |
| Uczony | gospodarka | IV | badania −15% czasu |
| Szafarz | gospodarka | V | pojemność magazynów +20% |
| Ukochany władca | morale | I | +10 morale załogi |
| Pobożny | morale | II | efekt Kaplicy ×2 |
| Charyzma | morale | III | +10 morale oddziałów ataku |
| Żelazna dyscyplina | morale | V | oddziały wycofują się dopiero przy morale 20 (zamiast 30) |
| Przebiegły | specjalne | II | zwiad +20% zasięgu |
| Mecenas | specjalne | III | +1 miejsce na generała w rezerwie |
| Mistrz intryg | specjalne | IV | sabotaż +10 pkt proc. skuteczności, wróg słabiej go wykrywa |

## Władcy z perkiem wrodzonym (sezony)

- Władców z perkiem wrodzonym dostaje na stałe tylko top 4 rankingu na koniec sezonu, draftem: 1. miejsce wybiera z 4, 2. z 3, 3. z 2, 4. dostaje ostatniego; tylko gracz co najmniej w Złotej, inaczej władca nie jest przyznany ([[ADR/0099-progi-sezonu|ADR 0099]]; [[ADR/0096-wladcy-sezonu-1-draft-top-4|ADR 0096]], zmienia [[ADR/0095-sezon-zeruje-zamki-nagrody-dziedzictwa|ADR 0095]]). Władca nie jest nagrodą w każdym sezonie: top 4 zawsze dostaje coś unikalnego, ale rodzaj nagrody się zmienia. Każdy perk ma plus i wyraźny minus i działa na inny parametr niż linie z technologii.
- Gracz wybiera władcę na starcie sezonu i nie zmienia go do końca sezonu. Kasztelan bez perka jest zawsze dostępny. Władcy mają same tytuły, bez imion i wariantów płci; imię może mieć tylko postać historyczna ([[ADR/0238-wladcy-mieszko-i-jan-iii|ADR 0238]]).
- Draft na preferencjach: przez 48 h po zamknięciu sezonu każdy z top 4 ustawia kolejność władców (list „Draft władców” w poczcie), potem serwer przydziela ich w kolejności miejsc; bez listy pierwszy wolny w kolejności Wojewoda, Starosta, Komes, Wódz. Władca z draftu działa od kolejnego sezonu; wybór jeden na sezon, a zapis zamku z władcą spoza wyboru serwer odrzuca (`ruler_locked`). Odblokowania i wybór trzyma serwer ([[ADR/0112-wladcy-odblokowania-draft-wybor-na-sezon|ADR 0112]]).
- W grze (#871): gracz z odblokowanymi władcami wybiera władcę na ekranie „Nowy sezon” po „Dalej” (Kasztelan zaznaczony), a gdy wybór się nie udał, przyciskiem „Wybierz władcę” w panelu władcy. Kolejność w drafcie ustawia się w oknie z listu „Draft władców” (przycisk Kolejność) albo z panelu władcy. Onboarding zostaje z Kasztelanem i pustymi miejscami pod przyszłych władców do kupienia. Portrety mają format Kasztelana, z obrysem jak generałowie.
- Władcy Sezonu 1 (TYMCZASOWE): Wojewoda (szkolenie −20% czasu, utrzymanie armii +15% żywności), Starosta (+15% produkcji drewna i kamienia, −10 morale załogi w obronie), Komes (pułapki +20% obrażeń, budowa budynków gospodarczych +10% czasu), Wódz (oddziały ataku +10 morale na start, łup z PvP −10%).
- Perki w grze (#872): działają w każdej bitwie, także w obronie przed falami PvE i w ataku na zamki-boty. W obronie liczy się władca zamku, w ataku władca atakującego; Wódz w obronie i Starosta w ataku nic nie zmieniają. Łup Wodza (×90/100) liczy się po Łupieżcy, a przed doktryną Kupiecką, tylko w ataku na gracza. Pułapki Komesa mnożą się z premiami badań i komendanta Mistrza pułapek. Szkolenie Wojewody (×80/100) dotyczy jednostek, nie generałów; utrzymanie (×115/100) zaokrągla się w górę. Starosta dodaje 15 punktów procentowych do premii badań i Gospodarnego. Władców ataku serwer zapisuje przy starcie (`attacks.attacker_ruler`, `defender_ruler`) i oddaje w starcie, zatwierdzeniu, powtórce i jobie workera; limity zapisu zamku (produkcja, szkolenie) biorą władcę z `profile.ruler`, który `ruler_locked` trzyma zgodnym z wyborem na sezon. Perki działają w kliencie od wersji z #872 i w packu weryfikacji tej wersji ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]).
- Po sezonie generałowie zostają odblokowani, ale startują od poziomu 1 (poziom i PD wracają do zera). Gracz z Żelaznej ligi i wyżej dostaje na nowy sezon jedną darmową rekrutację generała ze sklepu epoki I ([[ADR/0098-drabinka-nagrod-lig|ADR 0098]]).

## Władcy wikingowie (plan)

- Jarl i Konung (#270, [[ADR/0192-wladcy-wikingowie-jarl-i-konung|ADR 0192]]) to płatni władcy ze stylem, jeszcze nie w grze. Kupuje się ich na stałe, każdego osobno; cena jest otwarta. Wybiera się ich tylko na pierwszym ekranie nowego zamku po „Zacznij od nowa”; na starcie sezonu na razie ich nie ma (decyzja z 18.12.2026, #1212).
- Perki (TYMCZASOWE): Jarl „Nagły najazd” (lekka piechota w ataku +1 szybkości, własny wał, mur, ostrokół i brama −10% wytrzymałości), Konung „Mur tarcz” (ciężka piechota −15% obrażeń od strzał, własna klasa strzelecka −10% obrażeń, w ataku i w obronie). Są w grze od #1213 i działają w każdej bitwie, jak perki sezonowe: w obronie liczy się władca zamku, w ataku atakujący. Strzały to pociski jednostek i strzały wież, bez dział na wieżach.
- Nazwy u wikinga: Kmieć to Karl, Topornik Berserk, Oszczepnik Dreng, Tarczownik Hirdman, Włócznik Wiking, Drużynnik Huskarl, Halabardnik Wareg, a Dwór Długi dom. Statystyki bez zmian. Nazwy i ikony jednostek są w grze (#1214): w bitwie i powtórce według władcy każdej strony, w zwiadzie zostają ikony klas.
- Budynki wikinga w epokach I–III są w grze (#1215): długie domy ze smoczymi głowami, dachy z darni, gontu i klepek, tarcze na wale, murze i bramie, czerwono-czarne u Jarla i niebiesko-złote u Konunga. Kapliczka epoki I to Kamień runiczny. Styl widać też w zwiadzie, bitwie i powtórce. W epokach IV–VI zostają zwykłe budynki z akcentami (#1216): głowy smoków, tarcze przy wejściach i na co 4. kratce muru oraz proporce w kolorze władcy.
- Sprzedaż (#1217) ma gotowy serwer: zgoda przed zapłatą, władca raz na konto, zwrot zostawia Kasztelana. Nikt jej nie widzi, dopóki admin nie doda oferty i nie włączy flagi `purchases`; w Targu jest wtedy zakładka „Władcy”: kafelek z portretem, dekoracjami i ceną, a po dotknięciu okno z osadą w stylu władcy, plusem i minusem perka i trzema informacjami przed zapłatą. Bez sprzedaży nie ma zakładki ani zdania o zakupie w Wiki. Formularz w panelu admina powstanie osobno.
- W epokach I–II wiking nie buduje Ostrokołu, tylko Wał grodowy, rów, bramę i baszty. Mury ma od epoki III. Kafelek muru ma wtedy kłódkę, uszczelnianie i samouczek biorą wał, a serwer odrzuca zapis z ostrokołem (`viking_palisade`).

## Mieszko I i Jan III (plan)

- Druga para płatnych władców ze stylem (#270, [[ADR/0238-wladcy-mieszko-i-jan-iii|ADR 0238]]), jeszcze nie w grze. Zakup, wybór przy nowym zamku i zwrot jak u wikingów; cena jest otwarta.
- Perki (TYMCZASOWE): Mieszko I „Cedynia” (lekka i ciężka piechota w obronie +10% obrażeń, oddziały ataku −5 morale na start), Jan III „Odsiecz” (konnica w ataku −10% obrażeń od strzał, własna ciężka piechota −10% obrażeń w ataku i w obronie).
- Nazwy u Mieszka: Topornik to Woj, Jeździec Konny woj, Drużynnik Pancerny, Kopijnik Witeź, a Dwór Palatium. U Jana: Drab to Wybraniec, Muszkieter Janczar, Gwardzista z partyzaną Drabant, Rajtar Arkebuzer, a Dwór Pałac.
- Portrety: każdy ma dwa, w osobnych ofertach. Pierwszy daje władcę, perk i dekoracje, drugi dokłada tylko portret. Kto ma oba, przełącza je na ekranie „Wygląd władcy”.
- Budynki: pełny styl Mieszka w epokach I–III, Jana w epokach IV–VI, w pozostałych tylko akcenty. Obaj budują ostrokół.

## Władcy pustyni (plan)

- Saladyn i Al-Mansur (#270, [[ADR/0250-wladcy-pustyni-saladyn-i-al-mansur|ADR 0250]]): trzecia para płatnych władców ze stylem, jeszcze nie w grze. Zakup, wybór przy nowym zamku i zwrot jak u wikingów, po jednym portrecie; ceny są otwarte.
- Perki (TYMCZASOWE): Saladyn „Hattin” (oddziały atakujące jego zamek −10 morale na start, także w falach Oblężenia, własna ciężka piechota −10% obrażeń w ataku i w obronie), Al-Mansur „Tondibi” (klasa strzelecka w ataku +10% obrażeń, własna konnica −10% obrażeń w ataku i w obronie).
- Nazwy u Saladyna: Jeździec to Beduin, Drużynnik Mameluk, Strzelec z łukiem refleksyjnym Nabbal, Kopijnik Faris. U Al-Mansura: Hakownik to Andaluz, Strzelec konny Spahis, Muszkieter Arma, Gwardzista z partyzaną Mechazni. U obu Dwór to Kasba, a Kaplica Dom mądrości.
- Zamek stoi na pustyni zamiast na trawie, co zmienia tylko wygląd. Pustynne kolory budynków są we wszystkich epokach, a własne kształty u Saladyna w I–III, u Al-Mansura w IV–VI. Bez symboli religijnych. Obaj budują ostrokół.

## Krzyżowcy (plan)

- De Molay (templariusz) i von Jungingen (Krzyżak) (#270, [[ADR/0252-wladcy-krzyzowcy-de-molay-i-von-jungingen|ADR 0252]]): czwarta para płatnych władców ze stylem, jeszcze nie w grze. Zakup, wybór przy nowym zamku i zwrot jak u wikingów, po jednym portrecie; ceny są otwarte.
- Perki (TYMCZASOWE): de Molay „Montgisard” (konnica w ataku +10% obrażeń, tylko w siodle, własna klasa strzelecka −10% obrażeń w ataku i w obronie), von Jungingen „Montfort” (własna linia murów i brama +10% wytrzymałości, własna lekka piechota −10% obrażeń w ataku i w obronie).
- Nazwy u de Molaya: Topornik to Giermek, Jeździec Turkopol, Drużynnik Serwient, Kopijnik Brat rycerz. U von Jungingena: Topornik to Knecht, Drużynnik Półbrat, Rycerz Rycerz zakonny, Drab Zaciężny. Czekają na źródła. U obu Dwór to Komandoria, a Kaplica zostaje Kaplicą.
- Zamek stoi na pustyni jak u Saladyna. Własne kształty budynków ma de Molay w epokach I–III (jasny kamień), von Jungingen w IV–VI (cegła). Krzyże zakonów są na tarczach, płaszczach i chorągwiach. Obaj budują ostrokół.

## Władcy Japonii

- Nobunaga i Ieyasu (#270, [[ADR/0254-wladcy-japonii-nobunaga-i-ieyasu|ADR 0254]]): piąta para władców ze stylem. Kod wchodzi z PR #1460, władców daje na razie tylko admin, a sprzedaży jeszcze nie ma (#1457). Zakup, wybór przy nowym zamku i zwrot jak u wikingów, po jednym portrecie; ceny są otwarte. Kod powstał bez symulacji (01.01.2027), a symulacje są warunkiem sprzedaży.
- Perki (TYMCZASOWE): Nobunaga „Nagashino” (własna klasa strzelecka w obronie +10% obrażeń, własna konnica −10% obrażeń w ataku i w obronie, tylko w siodle), Ieyasu „Sekigahara” (załoga atakowanego zamku −10 morale na start, własna lekka piechota −10% obrażeń w ataku i w obronie).
- Nazwy u Nobunagi: Włócznik to Ashigaru, Drużynnik Samuraj, Kopijnik Konny samuraj, Hakownik Teppo. U Ieyasu: Drab to Ashigaru, Pikinier Nagae-yari, Gwardzista z partyzaną Hatamoto, Muszkieter Teppo. U obu Dwór to Goten, a Kaplica zostaje Kaplicą.
- Teren jest zielony, z kwitnącymi wiśniami. Własne kształty budynków ma Nobunaga w epokach I–III (drewno i strzecha), Ieyasu w IV–VI (biały donżon na kamiennej podstawie). Zamiast herbów rodów mają wachlarz i hełm z rogami. Obaj budują ostrokół.

## Władcy testerów

- Żelazny Strażnik, Zegarmistrz i Alchemik (#1390, [[ADR/0247-wladcy-testerow|ADR 0247]]): prezent za testy, przyznaje go admin w panelu wskazanym graczom, razem z dekoracjami; tytuł Wielki Tester osobno. Nigdy na sprzedaż. Gracz wybiera jednego z posiadanych do nowego zamku: na ekranie „Nowy sezon” albo po „Zacznij od nowa”.
- Perki (TYMCZASOWE) działają tylko w zamku: Strażnik budowa −5% czasu, Zegarmistrz badania −5% czasu (obaj szkolenie +5% czasu), Alchemik żywność +5%, a budowa budynków gospodarczych +5% czasu.
- Budynki i nazwy zostają zwykłe. Okna i proporce świecą na błękitno, a trzy budynki mają mosiężną zębatkę.

## Nagroda top 4 sezonu

- Każdy z top 4 (co najmniej w Złotej) dostaje co sezon wpis w Sali chwały i trofeum zwycięzcy z numerem miejsca ([[ADR/0100-nagroda-top-4-sala-chwaly|ADR 0100]]).
- Nagroda główna zmienia się według planu na 3 sezony: Sezon 2 unikalni generałowie (draft), Sezon 3 nowi władcy, Sezon 4 skórka Dworu. Gracz z kompletem wariantów odpada z draftu. Nagrody top 4 wychodzą 48 h po zamknięciu sezonu, po przeglądzie admina.
- Sala chwały i trofeum zwycięzcy powstają po 48 h, razem z draftem, już po przeglądzie. Admin w tym czasie wyklucza gracza z top 4 (i może to cofnąć): miejsca przesuwają się w górę, a kolejny gracz od Złotej wchodzi do draftu. Usunięte konto zostaje w Sali jako „Gracz usunięty”. Rodzaj nagrody głównej to klucz `top_reward` w ustawieniach sezonu, pokazywany w grze na podium pod skrzynią „Nagrody top 4” w zakładce Chwała ([[ADR/0114-sala-chwaly-wykluczenie-trofeum-zwyciezcy|ADR 0114]]).
- Unikalny generał: zasady generała ze sklepu (epoka I, własne imię, portret i perk, limit 3, od poziomu 1 w każdym sezonie, rezerwa), tylko dla zwycięzcy, nie do kupienia. Sezon 2: Mistrz łuku Maren (łucznik i oszczepnik +15% obrażeń), Mistrz ognia Nolt (ogień podpalacza +25% w budynki), Strażnik bramy Osric (brama +25% wytrzymałości), Mistrz tarcz Piran (tarczownik −20% od strzał). Zdobyty zostaje na stałe (`player_generals`) i dołącza od razu po drafcie; listy „Draft generałów” i „Nowy generał” ([[ADR/0115-unikalni-generalowie-sezonu-2|ADR 0115]]).

## Poczta władcy

- Z panelu władcy otwiera się poczta: jednokierunkowe wiadomości i nagrody od twórców ([[ADR/0025-poczta-wladcy|ADR 0025]], #411). Gracz czyta i odbiera, nie odpisuje. Mały zwój przy portrecie oznacza nowe wiadomości albo nagrody do odebrania.
- Nagrodę (pakiet surowców) odbiera serwer w całości albo wcale (pełny magazyn). Wiadomości wygasają po 30 dniach. Poczta działa tylko online.
- Tablica przy Dworze nie otwiera poczty: ma tylko Wieści dla wszystkich graczy ([[ADR/0085-tablica-i-wiesci|ADR 0085]], #707).

## Generałowie

- Masz do 3 generałów (4 z perkiem Mecenas). Do bitwy wysyłasz jednego jako dowódcę ataku, a jednego ustawiasz jako komendanta obrony.
- Generała można zwolnić z miejsca, z potwierdzeniem ([[ADR/0093-generalowie-epoki-iii-i-zwalnianie-generala|ADR 0093]], #788). Zwykły znika na dobre: złoto i PD nie wracają, ponowna rekrutacja kosztuje 50 zł od poziomu 1. Kupiony w sklepie trafia do rezerwy z poziomem, PD i perkiem. Rezerwa nie ma limitu i nie dowodzi, a powrót na wolne miejsce kosztuje 50 zł (TYMCZASOWE). Wydatki zwolnionych i przywrócenia liczy serwer z różnicy zapisów zamku.
- Generał nie stoi na siatce i nie da się go wystawić w bitwie (decyzja z 21.11.2026, #31). Przypisany do ataku albo obrony dowodzi całą stroną, a jego perki działają na wszystkie jej oddziały. Wcześniejszy pomysł z postacią na siatce (HP 150, aura 4 kratek, −20 morale po śmierci) odpadł.
- Generałów rekrutuje się i szkoli za złoto ([[Ekonomia i złoto]]); do awansu trzeba też PD z bitew, więc samo złoto go nie daje. Rekrutacja w budynku głównym. Dostępni są tylko ci z bieżącej i wcześniejszych epok.
- Generał zdobywa doświadczenie w bitwach i ma poziomy 1–5. Na poziomie 1 ma perk główny, na poziomie 3 wybiera perk dodatkowy, a na poziomie 5 drugi dodatkowy, z puli poniżej. Poziom 4 (500 PD i 250 zł) jest od epoki zamku IV i sam nic nie daje, poziom 5 (800 PD i 400 zł) od epoki V; PD i złoto tylko z PvP (TYMCZASOWE, [[ADR/0222-poziomy-4-5-i-drugi-perk-generala|ADR 0222]]). Komendant dostaje PD także wtedy, gdy zamek zaatakuje inny gracz: 20, a za odpartą obronę 40, najwyżej 20 obron na dobę (TYMCZASOWE, [[ADR/0163-pd-komendanta-za-obrone-przed-graczem|ADR 0163]]).

Plan na 1.0 ([[ADR/0055-generalowie-plan-epok-i-general-ze-sklepu|ADR 0055]], #589): w każdej epoce 3 generałów (atak, obrona, trzeci mieszany albo od zwiadu) i 1 w sklepie (🛒); od epoki IV 2 zwykłych i 2 w sklepie ([[ADR/0201-generalowie-epoki-iv-dwoch-zwyklych-dwoch-ze-sklepu|ADR 0201]]). Każdy ma stałe imię (w epokach I–III neutralne, od epoki IV słowiańskie albo frankijskie, [[ADR/0201-generalowie-epoki-iv-dwoch-zwyklych-dwoch-ze-sklepu|ADR 0201]]), specjalizację, bonus i portret 22×22 px rysowany w kodzie. Portret widać przy wyborze dowódcy ataku, przy komendancie obrony, w panelu, w raporcie i w bitwie przez cały czas, pod przyciskiem tempa. Generała ze sklepu kupuje się na razie za złoto z gry (nowy typ oferty sklepu, cena z panelu admina, bez flagi). Działa jak zwykły: ta sama siła, awans i miejsce w limicie 3. Później dojdą nowi generałowie tylko za pieniądze: perk w budżecie swojej epoki, limit 3, trwałe odblokowanie od poziomu 1 w każdym sezonie; władców z nagród lig się nie sprzedaje, za pieniądze tylko osobna pula „kupiecka” ([[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania|ADR 0116]]). Imiona i bonusy to propozycje (TYMCZASOWE); obecnych 3 generałów można dopasować do planu.

| Epoka | Generał | Imię | Specjalizacja | Perk główny |
| --- | --- | --- | --- | --- |
| I | Wódz drużyny | Aren | atak | piechota +10% obrażeń, +10 morale |
| I | Łowczy | Borr | atak, zwiad | zwiad +20%, Oskrzydlenie 20% szybciej |
| I | Budowniczy kopców (w MVP od I; było II) | Cael | obrona | wał, palisada i kopiec +15% wytrzymałości |
| I 🛒 | Wieszcz | Dain | morale | +15 morale na start, straty zabierają 20% mniej morale |
| II | Mistrz konnicy | Evar | atak | szarża konnicy +15% obrażeń |
| II | Mistrz taranów | Fenn | atak | taran i Kot +20% obrażeń przeciw bramom |
| II | Strażnik motte | Garr | obrona | wieża na kopcu i fosa +15% wytrzymałości, strzelcy na wieży +10% obrażeń |
| II 🛒 | Rycerz najemny | Hale | atak | ciężka piechota +10% życia |
| III | Mistrz oblężniczy | Iven | atak | artyleria (Balista, Perriera, Mangonela, Trebusz, działa epoki IV) +20% obrażeń przeciw wałowi, palisadzie, bramie i basztom ([[ADR/0093-generalowie-epoki-iii-i-zwalnianie-generala\|ADR 0093]]) |
| III | Kasztelan | Joren | obrona | wał, palisada, brama i baszty +10% wytrzymałości, morale obrońców nie spada poniżej 50; tylko jako komendant obrony |
| III | Mistrz kuszników | Kael | atak, obrona | Kusznik +15% obrażeń po stronie, którą dowodzi, także na murach i w basztach |
| III 🛒 | Komtur | Lorn | atak, obrona | ciężka piechota +10% życia, +10 morale |
| IV | Działomistrz | Radomir | atak, obrona | artyleria i działa w basztach +15% zasięgu, co najmniej +1 kratka ([[ADR/0201-generalowie-epoki-iv-dwoch-zwyklych-dwoch-ze-sklepu\|ADR 0201]]) |
| IV | Hetman taboru | Zbyszko | atak | strzelcy osłaniani przez Wóz wojenny +20% obrażeń |
| IV 🛒 | Starosta barbakanu | Mirosz | obrona | Barbakan i Brama +20% wytrzymałości; tylko jako komendant obrony |
| IV 🛒 | Kondotier | Odo | atak | oddziały ataku +1 szybkości, piechota +5% obrażeń |
| V | Inżynier fortyfikacji | Dobromir | atak, obrona | Podkop 30% szybciej (atak), Kontrminy 2× szybciej (obrona) ([[ADR/0221-generalowie-epoki-v\|ADR 0221]]) |
| V | Pułkownik jazdy | Jarosz | atak | Husarz, Rajtar, Dragon, Ułan i Kirasjer (#1088) +15% obrażeń, nie tylko w szarży |
| V 🛒 | Rotmistrz najemny | Lotar | atak | lekka jazda (Jeździec, Harcownik, Strzelec konny, Rajtar, Ułan i Dragon na koniu) +20% szybkości |
| V 🛒 | Obrońca bastionu | Wacław | obrona | Bastion i Rawelin +15% wytrzymałości; tylko jako komendant obrony |
| VI | Marszałek | Stanimir | atak | marsz i praca oddziałów 10% szybciej (mnoży się z Musztrą), +10 morale ([[ADR/0239-generalowie-epoki-vi-i-perk-sztab\|ADR 0239]]) |
| VI | Komendant twierdzy | Bogusz | obrona | strzały i działa Bastionu, Kazamaty, Reduty i Fortu zewnętrznego +15% obrażeń; tylko jako komendant obrony |
| VI 🛒 | Generał artylerii | Arnulf | atak | Taraśnica, Działo 12-funtowe, Artyleria konna i Haubica +15% obrażeń |
| VI 🛒 | Pułkownik gwardii | Gerard | atak | Muszkieter, Fizylier i Grenadier +10% obrażeń, ich morale nie spada poniżej 40 |

**Pula perków dodatkowych (poziom 3 i 5)**

Perki na poziomie 3 i 5 wybiera się z tematu generała ([[ADR/0178-perki-generalow-wedlug-tematu|ADR 0178]], #1184): każda epoka zamku I–VI dokłada jeden perk (w epoce VI wspólny dla wszystkich tematów Sztab), działają tylko wybrane, dwa różne na poziomie 5, pierwszy wybór na każde miejsce jest darmowy, zmiana kosztuje 50 zł. Liczby TYMCZASOWE.

| Temat | Generałowie | I | II | III | IV | V | VI |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Piechota | Aren, Hale, Lorn, Piran, Stanimir, Gerard | Zaprawieni (piechota +8% życia) | Ostrożny | Natchniony | Zimna krew | Taktyk | Sztab |
| Rajd | Borr, Evar | Szybki marsz | Pościg (+15% obrażeń w strzelców) | Natchniony | Zimna krew | Taktyk | Sztab |
| Oblężenie | Fenn, Iven, Nolt, Arnulf | Solidne machiny (inżynieria i artyleria +10% życia) | Wyłom (+10% obrażeń w umocnienia) | Natchniony | Artylerzysta | Saper | Sztab |
| Strzelcy | Kael, Maren | Celne oko (strzelcy +5% obrażeń) | Ostrożny | Zapas strzał (strzelcy 10% szybciej) | Zimna krew | Taktyk | Sztab |
| Obrona | Cael, Garr, Joren, Osric, Bogusz | Mocne domy (budynki poza umocnieniami +10%) | Czujne wieże (baszty +10% obrażeń) | Mistrz pułapek | Artylerzysta | Saper | Sztab |
| Morale | Dain | Pieśń (+5 morale na start) | Ostrożny | Natchniony | Zimna krew | Taktyk | Sztab |

Wcześniej (#31) wszyscy mieli wspólną listę: z puli epok I–II działały Szybki marsz (wszyscy +1 szybkości) i Ostrożny (wszyscy −15% od strzał). Weteran i Twardy nie mają sensu bez postaci na siatce, a Okrutny czeka na łup z generałem liczony na serwerze. Wódz drużyny: piechota +10% obrażeń i +10 morale całej armii. Koszty MVP (tymczasowe, obniżone 22.11.2026): rekrutacja 50 zł, poziom 2: 100 PD i 80 zł, poziom 3: 300 PD i 150 zł; 20 PD za bitwę, +20 za wygraną. Głównym źródłem złota i PD jest PvP: boty i fale PvE wystarczają najwyżej na poziom 2, poziom 3 tylko za PD i złoto z PvP. Awans robi się w Dworze (Wyszkol) i zużywa PD oraz złoto z zamku. Serwer przy zapisie zamku sprawdza, czy złoto i PD generałów mają pokrycie w łupach, nagrodach fal i bitwach zapisanych na serwerze (anti-cheat).

| Perk | Od epoki | Efekt |
| --- | --- | --- |
| Weteran | I | aura +2 kratki |
| Twardy | I | generał +100% HP |
| Szybki marsz | I | oddziały w aurze +1 szybkości |
| Ostrożny | II | oddziały w aurze −15% obrażeń od strzał |
| Okrutny | II | +10% łupu, ale −5 morale własnych oddziałów |
| Natchniony | III | +10 morale strony za zniszczony budynek (atak) albo zniszczoną machinę wroga (obrona), [[ADR/0093-generalowie-epoki-iii-i-zwalnianie-generala\|ADR 0093]] |
| Mistrz pułapek | III | wszystkie pułapki obrońcy +30% obrażeń, tylko u komendanta obrony |
| Artylerzysta | IV | artyleria strony, w obronie także działa w basztach, przeładowuje 20% szybciej |
| Zimna krew | IV | pierwsze 30 s bitwy oddziały nie tracą morale |
| Saper | V | Podkop ataku i Kontrminy obrony 25% szybciej, [[ADR/0223-perki-epoki-v-saper-i-taktyk\|ADR 0223]] |
| Taktyk | V | atak: oddział, który rusza po sekundach albo po innym oddziale, +10% obrażeń przez 15 s od pierwszego trafienia, [[ADR/0223-perki-epoki-v-saper-i-taktyk\|ADR 0223]] |
| Sztab | VI | jednostki strony +5% obrażeń, w ataku i w obronie, bez strzał i dział z budynków, [[ADR/0239-generalowie-epoki-vi-i-perk-sztab\|ADR 0239]] |

Powiązane: [[Koncept gry]], [[Jednostki]], [[Manewry i zadania]], [[Drzewko technologiczne]], [[Ekonomia i złoto]]
