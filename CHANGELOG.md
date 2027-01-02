# Changelog

Wszystkie istotne zmiany w grze. Format według [Keep a Changelog](https://keepachangelog.com/pl/1.1.0/),
wersje według [SemVer](https://semver.org/lang/pl/). Przed 1.0.0 wersje mają postać `0.x.y`, a numer
kolejnego wydania wybiera właściciel.

Od wersji 0.0.1 sekcje wydań generują się ze scalonych PR-ów (`tools/changelog.py`): jeden PR to
jeden wpis z tytułu PR, a podsekcję (Dodane, Zmienione, Naprawione, Usunięte) wybiera prefiks gałęzi
albo etykieta. Sekcja „Nieopublikowane” zostaje na ręczne wyjątki. Wydanie przygotowuje workflow
„Przygotuj wydanie” albo `python3 tools/version.py bump ...` (szczegóły w README).

## [Nieopublikowane]

## [0.34.0] - 2027-01-02

### Dodane

- Kasztelania: tylko jedna na zamek (#1446)
- Władcy Japonii: Nobunaga i Ieyasu (#270) (#1448)
- Złoto: mniej z reklam, nowe koszty i jeńcy, którzy przyspieszają budowę (#1424) (#1449)
- Atak: generał woła do ataku, na donżon i do odwrotu (#1462)

### Zmienione

- Dziennik wdrożenia 0.33.0 (#1444)
- Bitwa: od połowy bitwy atakujący idą prosto na donżon, a strzelcy nie stoją przed bramą (#1461)

### Naprawione

- Bitwa: płynny obraz przy dużych atakach i tempie x4 (#1445)

## [0.33.0] - 2027-01-01

### Dodane

- Władcy pustyni: Saladyn i Al-Mansur do wyboru przy nowym zamku (#1405) (#1412)
- Pomiń: wynik bitwy liczy serwer, telefon się nie zacina (#1421)
- Władcy krzyżowcy: serwer zna de Molaya i von Jungingena (#1427) (#1434)
- Wojsko: rozwiązywanie oddziału (#1441)

### Zmienione

- Władcy pustyni: decyzja o Saladynie, Al-Mansurze i pustynnym terenie (#270) (#1403)
- Krzyżowcy: decyzja o de Molayu i von Jungingenie na pustyni (#270) (#1425)
- Nazwa gry pod ikoną na telefonie to Dunholm (#1440)

### Naprawione

- Discord: nowy link zaproszenia, stary wygasł (#1419)
- Bitwa: duże ataki liczą się 2–3 razy szybciej (#1420)

## [0.32.0] - 2026-12-29

### Dodane

- Epoka V otwarta dla graczy (#1082) (#1400)
- Targ: zakładka Czas ze skróceniami budowy (#1401)

## [0.31.0] - 2026-12-28

### Dodane

- Mapa: pas dzikiego terenu wokół zamku, obozy dalej od murów (#1364) (#1374)
- Zaopatrzenie armii: wojsko zużywa nadwyżki towarów i szybciej się szkoli (#1376) (#1378)
- Karczma: załoga walczy chwilę dłużej po załamaniu morale (#525) (#1379)
- Wozy taborowe: dołączasz je do wyprawy, po przegranej przepadają (#1377) (#1380)
- Nowe technologie z poziomami: więcej pułapek oraz szybsza budowa i badania (#1381)
- Badania: technologia z poziomami do zdobycia jest żółta, nie zielona (#1389)
- Pomiń bitwę: pojedynek konnych rycerzy zamiast zamrożonego ekranu (#1388)
- Władcy testerów: Żelazny Strażnik, Zegarmistrz i Alchemik za grę przed Sezonem 1 (#1390) (#1391)

### Zmienione

- Władcy testerów: prezent przyznaje admin, a nie start Sezonu 1 (#1390) (#1395)
- Płatności: paczki 500 i 1000 złota, limit 3000 na sezon (#1204) (#1397)
- Epoki V i VI: łatwiej zburzyć zamek, słabsze działa obrońcy (#1396)

### Naprawione

- Wojsko: szkolenie po ataku nie cofa już zamku (#1387)
- Panel Buduj: przyciski epok V i VI mieszczą się obok zakupu miejsca (#1392)
- Portret: chorągwie nie zasłaniają już ozdób (#1398)

## [0.30.0] - 2026-12-26

### Dodane

- Ułan i Kirasjer: jazda epoki VI z badania Kirys i lanca (#1088) (#1338)
- Dobosz i bęben: premia do szybkości ataku i morale w epoce VI (#1091) (#1339)
- Sztab: budynek epoki VI, który szkoli Dobosza (#1086) (#1341)
- Plan ataku: po zwiadzie wybierasz stronę osobno dla fal 1 i 3 oraz 2 i 4 (#1342)
- Ochrona zapasów przed łupem: Spichlerz chroniony i Magazyn kazamatowy (#609, #1086) (#1344)
- Drabiniarz, Cyrulik, Cieśla, Kopacz i Kot idą przy oddziale jak Dobosz (#1343) (#1346)
- Minier i Pontonier: mina pod Bastionem i most na Fosie zalewowej (#1090) (#1347)
- Boty epoki VI i fale PvE z artylerią (#1092) (#1348)
- Epoka VI: Chirurgia polowa, Ordre de bataille i Intendentura (#794) (#1349)
- Generałowie epoki VI: Stanimir, Bogusz, Arnulf i Gerard (#117) (#1359)
- Nowi władcy Mieszko I i Jan III: perki, portrety, jednostki i budynki (#1351) (#1358)
- Panel admina: obrazki kosmetyki z rysunków gry (#1068) (#1370)
- Targ: Mieszko I i Jan III w sprzedaży, po dwa portrety (#1357) (#1373)
- Dekoracje za pieniądze: chorągwie, ozdoby i flagi zamku na serwerze (#1069) (#1372)

### Zmienione

- Opis Google Play i dziennik wdrożenia 0.29.0 (#1335)
- Weryfikator bitew: sprawdzian packa z artylerią epoki VI (#1089) (#1345)
- Większa mapa: ustalenia o pasie bez zabudowy wokół zamku (#1364) (#1366)
- Mieszko I i Jan III: ustalenia o nowych władcach (#270) (#1350)
- Jan III i Mieszko I: pierwsza korekta perków (#1353) (#1369)

### Naprawione

- Nowy gracz nie zostaje bez zamku przez nadmiar surowców (#1336) (#1337)
- Atak i Obrona: dolny panel nie zasłania już dołu mapy (#1363)

## [0.29.0] - 2026-12-23

### Dodane

- Strzelec konny: szybka jednostka epoki IV strzela w ruchu (#624) (#1284)
- Szpital od poziomu 16: 30% rannych wraca (#617) (#1282)
- Chorągwie: +10 morale oddziałów ataku (#609) (#1285)
- Barbakan: przedbramie, które po zburzeniu staje się szyją pod ostrzałem (#615) (#1286)
- Generałowie epoki IV: Działomistrz, Hetman taboru, Kondotier i Starosta barbakanu (#111) (#1289)
- Targ: skrócenie budowy o 4 h za reklamę raz na 7 dni (#1288)
- Perki władcy epoki IV: Pogromca murów, Niezłomny, Uczony i Charyzma (#644) (#1290)
- Husarz: ciężka szarża konnicy epoki V, której Pikinier nie łamie (#1254) (#1291)
- Rajtar: karakol z pistoletami, następca Strzelca konnego (#965) (#1297)
- Wojsko: dzielenie oddziału na pół (#1299) (#1300)
- Rawelin: dzieło przed kurtyną, które osłania mur przed kulami (#1256) (#1303)
- Tytuły gracza: serwer, katalog, nadawanie za ligę i wybór (#1293) (#1301)
- Cechy rzemieślnicze i Manufaktury: szybsza budowa z badań (#1249, #1251) (#1304)
- Droga kryta: strzelcy przed fosą (#1257) (#1305)
- Zamki-boty epoki V: Droga kryta z Muszkieterami i Rawelin (#1306) (#1308)
- Moździerz i Kartauna: artyleria epoki V (#1260) (#1307)
- Saper: szybszy podkop, podkop pod Bastionem i rozbrajanie pułapek (#1261) (#1310)
- Rogi bojowe: załoga szybciej rusza do zadań obrony (#1250) (#1311)
- Musztra: oddziały w ataku maszerują i pracują 15% szybciej (#1252) (#1316)
- Generałowie epoki V: Dobromir, Jarosz, Lotar i Wacław (#114) (#1318)
- Perki władcy epoki V: Strateg, Mistrz fortyfikacji, Szafarz i Żelazna dyscyplina (#47) (#1321)
- Salwa oddziału: Muszkieterzy i Fizylierzy strzelają razem (#1001) (#1322)
- Kasztelania: lista zniszczeń i odcinki muru bez Kontrmin (#711) (#1326)
- Machiny: przycisk „Opłać” od razu odblokowuje nieopłacone machiny (#1327) (#1329)

### Zmienione

- Opisy Google Play dla 0.27.0 i 0.28.0 (#1281)
- Arsenał nie powstanie: jego jednostki szkolą istniejące budynki (#1258) (#1309)

### Naprawione

- Plan ataku: mgła nie zdradza ukrytych budynków (#1323) (#1328)
- Badania: Sieć szpiegów wypada z drzewka, a jej koszt wraca do zamku (#1330)
- Badania: serwer nie przyjmuje technologii spoza drzewka jako trwającej (#1331)
- Wdrożenie bazy: migracja usunięcia Sieci szpiegów ma numer wyższy niż poprzednie (#1333)

## [0.28.0] - 2026-12-20

### Naprawione

- Wdrożenie na test: migracja perków wikingów znów się wgrywa (#1276)
- Karta celu: tytuł, herb i odznaka w osobnej linii, pełny nick gracza (#1277)
- Armia idzie na donżon, gdy go zobaczy, a od połowy bitwy przestaje burzyć zabudowę (#1278)
- Karta celu szarzeje, gdy serwer mówi „cel niedostępny” (#1279)

## [0.27.0] - 2026-12-20

### Dodane

- Zwiad: zasięg rośnie z poziomem, jeden budynek zwiadu na zamek (#392) (#1200)
- Machikuły: kamienie ranią wrogów pod murem, basztą i bramą (#445) (#1201)
- Prawo targowe: +2% złota Poborcy i Kopalni (#449) (#1202)
- Fałszywe ślady i Fałszywe stanowiska: zwiad wroga widzi nieprawdę (#448) (#1203)
- Kodeks rycerski i Trójpolówka: nowe badania epoki III (#606) (#1207)
- Wypad konnicy: wybór bramy na mapie, gdy zamek ma ich kilka (#1205) (#1208)
- Cyrulik i Zielarnia: leczenie oddziałów w bitwie (#470) (#1218)
- Wikingowie: serwer zna władców Jarla i Konunga (#1211) (#1220)
- Epoka VI: szkielet z Cytadelą, poziomami 26–30 i przejściem V → VI (#1084) (#1179)
- Jarl i Konung: portrety, dekoracje i wybór przy nowym zamku (#1212) (#1223)
- Zamek: przycisk pokazujący wszystkie budynki wybranego rodzaju (#1224) (#1225)
- Jarl i Konung: perki w bitwie i wał zamiast ostrokołu (#1213) (#1230)
- Tarcza przy portrecie władcy pokazuje, ile jeszcze trwa ochrona (#1234) (#1239)
- Zasieki: stawianie odcinkami do 3 kratek (#1240)
- Jarl i Konung: wikińskie nazwy i ikony jednostek (#1214) (#1233)
- Targ: oferty za reklamę na górze, z ikoną odtwarzania (#1244)
- Kolejka: zakładka Badania z trwającym i czekającymi badaniami (#1243) (#1245)
- Szpital w epoce III i namiot medyka (#642) (#1246)
- Karta budynku: „?” pokazuje, co daje każdy poziom (#1247) (#1270)
- Śluza moczy wrogom proch, a Fosa zalewowa wzmacnia strzały i kule z każdym poziomem (#1273, #1271) (#1274)

### Naprawione

- Zwiad: raport pokazuje też nowsze jednostki, od Pawężnika i Halabardnika (#1219)
- Zbrojownia: widać, że towar jest pełny i produkcja stoi (#1222)
- Wyprawa: po odmowie serwera bitwa z zamkiem-botem się nie zaczyna (#1226) (#1227)
- Targ: szerokie oferty jako stragany z towarem na półce (#1236)
- Kolejka, Skład wyprawy i Poczta w ramkach epoki (#1238)
- Opisy: Mur obniżony, Wieża oblężnicza i Górnik bez nieaktualnego „wkrótce” (#1248)

## [0.26.0] - 2026-12-18

### Dodane

- Zakupy: serwer sprawdza płatności Google Play, limity i zwroty (#893) (#1128)
- Atakujący burzy Gospodarkę i Wytwórców w polu widzenia (#1195) (#1196)

### Zmienione

- Ekran bitwy: generał w lewym górnym rogu, po prawej Tempo i Pomiń (#1197)

## [0.25.0] - 2026-12-17

### Dodane

- Targ: jedna albo dwie oferty wypełniają cały rząd (#1169)
- Ranking: zakładki epok, podgląd najlepszych z każdej epoki (#1176)
- Statystyki: podpowiedź, od którego poziomu budynku dojdą nowe wyroby (#1181)
- Ochrona słabszych zamków w PvP i nowych graczy, aż zamek będzie gotowy (#1185) (#1186)
- Generałowie: perki dopasowane do roli i epoki, zmiana za 50 złota (#1184) (#1187)

### Naprawione

- Atak: plan na nowy zamek zaczyna się od zera, bez czekania z poprzedniego ataku (#1168)
- Odlewnia złota: krótka nazwa „Odlewnia” zamiast „Sztaby” (#1177)
- Fosa wodna: odcinek 2 i 3 kratek nie cofa już zamku (#1189)
- Karta Poborcy: całe złoto ze skrzyni, także z Kopalni złota (#1190)

## [0.24.1] - 2026-12-17

### Naprawione

- Wdrożenie bazy: migracja zapisu zamku ma numer wyższy niż poprzednia, a CI pilnuje kolejności (#1167)
- Badania bez złota: tylko technologie przejścia epoki kosztują 5–15 zł (#1171)

## [0.24.0] - 2026-12-16

### Dodane

- Panel admina: liczniki i lista aktywnych graczy (#1154)
- Wynik bitwy: przyczyna porażki i zwycięstwa (#1155) (#1159)
- Generałowie: licznik złota z łupów PvP przy generale (#1158) (#1163)
- Oblężenie: licznik nagród za fale i czas do następnej (#1156) (#1164)

### Zmienione

- Rzadszy zapis zamku na serwerze: co 45 s i bez osobnego zapisu obrony (#1161)

### Naprawione

- Oblężenie dużego zamku nie zamraża obrazu przy ×4 (#1157) (#1162)
- Szybszy zapis zamku: serwer nie liczy dwa razy tych samych sprawdzeń (#1160)

## [0.23.0] - 2026-12-16

### Naprawione

- Skład wyprawy: na początku wypełniona tylko fala 1, a pełna fala mówi, co zrobić (#1147) (#1152)

## [0.22.0] - 2026-12-16

### Dodane

- Atak: po zwiadzie fala 2 wchodzi z drugiego obozu (#1145) (#1146)

## [0.21.0] - 2026-12-16

### Dodane

- Powiadomienia push w języku gracza i działający push o wozie kupca (#1138)
- Większy limit armii z budynków wojska i większe fale ataku (#1136)
- Atak: po zwiadzie oddziały i machiny od razu dzielą się na dwa obozy (#1140) (#1142)

### Zmienione

- Notatka z wdrożenia 0.20.0 (#1134)
- Wydanie: debug APK na Dysk Google po zatwierdzeniu (#1139)

### Naprawione

- Brakujące tłumaczenia na angielski i ikona złota zamiast „zł” (#1137)
- Wojsko: koszt machin w złocie na 24 h (#535) (#1141)

## [0.20.0] - 2026-12-16

### Dodane

- Ogłoszenie wydania na Discordzie po angielsku (#1122)
- Warsztat machin zwiększa limit pułapek, do 5 więcej (#1120) (#1121)
- Samouczek: 24 h ochrony nowego gracza i ostrzeżenie przy wyłączaniu (#1124) (#1126)

### Zmienione

- Baza: usunięcie nieużywanej funkcji market_rect (#1132)

### Naprawione

- Duży zamek: płynna gra podczas budowy (#1123)
- Zapis dużego zamku nie przekracza już limitu czasu serwera (#1130)

## [0.19.0] - 2026-12-15

### Dodane

- Google Play: opis wydania po polsku i angielsku (#1106)
- Zwiad: lista w Stanicy i oko z raportem przy portrecie (#1111)
- Wyprawa: ostatnio zwiadowany gracz zawsze na liście celów (#1109)
- Komendant dostaje doświadczenie za obronę przed atakiem gracza (#1117)

### Zmienione

- Notatka z wdrożenia 0.18.2 (#1107)

### Naprawione

- Premia ×2 z reklamy działa też przy źle ustawionym zegarze telefonu (#1114)
- Gra mówi, gdy serwer nie przyjął zamku, i nie pozwala wtedy kręcić Darem władcy (#1113)
- Gra nie odświeża sesji w kółko na telefonie ze źle ustawionym zegarem (#1112)
- Szkolące się jednostki nie biorą udziału w ataku i go nie blokują (#1108)
- Atak na zamek-bota: jednostki wyszkolone podczas planowania zostają w domu (#1116)
- Reklamy: jasny komunikat, gdy zgoda Google się nie wczyta, i numer błędu (#1118)

## [0.18.2] - 2026-12-15

### Zmienione

- CI: testy bazy w czterech równoległych częściach (#1102)

### Naprawione

- Zamek nie cofa się po Połącz, odświeżaniu celów i szybkiej bitwie (#1104)

## [0.18.1] - 2026-12-14

### Zmienione

- Ogłoszenie na Discordzie dopiero po publikacji w Google Play (#1099)

### Naprawione

- Test strat ataku: powtórzone id oddziału odrzucone przy zapisie (#1095) (#1100)

## [0.18.0] - 2026-12-14

### Dodane

- Sezony: proporzec ligi na Dworze (#60) (#1070)
- Zestawy portretu władcy za ligę: odblokowanie i wybór na serwerze (#60) (#1071)
- Kosmetyka w panelu admina: przyznawanie i cofanie na serwerze (#1068) (#1076)
- Sklep z kosmetyką za złoto: zestawy i ozdoby na serwerze (#1069) (#1078)
- Sklep z kosmetyką: zestawy portretu i ozdoby za złoto w Targu (#1069) (#1081)
- Statystyki: dymek z budynkiem, z którego pochodzi surowiec albo towar (#1094) (#1096)
- Wojsko: łączenie oddziałów jednego rodzaju za żywność (#1080)

### Zmienione

- ADR 0160: epoka VI — szkielet, przejście V → VI i zakres (#51) (#1079)

### Naprawione

- Straty ataku nie znikają po przenumerowaniu oddziału (#1095)
- Wdrożenie: migracja strat ataku z własnym numerem wersji (#1095) (#1097)

## [0.17.1] - 2026-12-14

### Naprawione

- Zapis zamku nie odpada, gdy cięciwy powstają z lnu (#1061)

## [0.17.0] - 2026-12-14

### Dodane

- Reklamy: łączny limit na dobę ustawiany w panelu admina (#1054)
- Ustawienia: Prywatność reklam tylko tam, gdzie prawo jej wymaga (#1056)
- Zimowa ikona gry na telefonie w motywie zimy (#1058)

### Naprawione

- Licznik limitu w budowie, zwiad bez surowców, zasięg zimą i fale od nowa po resecie (#1055)
- Atak: gdy brakuje graczy o podobnym rankingu, gra pokazuje najbliższych (#1057)

## [0.16.0] - 2026-12-13

Gra jest wciąż we wczesnym dostępie (early access).

Zmiany od 0.14.3, także z 0.15.0:

- Epoka V: Gwardzista, Muszkieter, Bastion, boty i fale PvE z prochem.
- Kopalnia złota, utrzymanie machin w złocie.
- Limity budynków produkcji, Magazynu i wytwórców, miejsca ponad limit za złoto.
- Samouczek, obracanie budynków 3×2, motyw zimy.
- Za reklamy: wywiad, ochrona magazynu, do 30 na dobę.

### Dodane

- Wytwórcy: limit 4 budynków na rodzaj i miejsca za złoto (#1051)

## [0.15.0] - 2026-12-12

### Dodane

- Gwardzista z partyzaną: ciężka jednostka epoki V (#962) (#1000)
- Obracanie budynków 3×2 przy stawianiu (#368) (#1003)
- Muszkieter: strzelecka jednostka epoki V (#963) (#1002)
- Bastion: pięciokątny budynek 2×2 z krzyżowym ogniem (#959) (#1011)
- Wóz kupca: zapis wizyty z panelu, powtarzanie co tydzień lub co miesiąc i push o przyjeździe (#1013) (#1014)
- Boty epoki V z Bastionami i fale PvE epoki V z prochem (#966) (#1015)
- Samouczek: pierwsze 10 minut z obroną i pierwszą Wyprawą (#57) (#1017)
- Karty budynków: ikony na wszystkich przyciskach i przełącznik Podpowiedzi (#758) (#1022)
- Motyw zimy i świąt z panelu admina: ekran startowy z Mikołajem (#729) (#1018)
- Nagrody za reklamy: wywiad i ochrona magazynu (#44) (#1016)
- Limit budynków produkcji na epokę i miejsca za złoto (#1025) (#1026)
- Utrzymanie machin oblężniczych w złocie (#535) (#1031)
- Skupienie produkcji w Statystykach Dworu (#981) (#1034)
- Kopalnia złota: złoto do skrzyni Poborcy i technologia G30 (#1036) (#1042)

### Zmienione

- Wydanie: tag i start po merge'u PR-a wydania (#998)
- Reset zamku: test, że ranking i liga zostają (#999) (#1006)
- Wydanie: AAB sam trafia na test wewnętrzny w Google Play (#1012)
- Reklamy: łącznie 30 reklam z nagrodą na dobę (#1044)

### Naprawione

- Stanica zwiadu: karta pokazuje koszt ulepszenia (#1029) (#1030)
- Zwiad i ulepszenie: widać, czego brakuje (#1032)

## [0.14.3] - 2026-12-10

### Dodane

- Epoka V: przejście z Dworu IV.5 ze Szkołą włoską, poziomy 21–25 i paleta (#956) (#972)
- Atak: pierwszy start zawsze z dołu mapy, wybór strony tylko po zwiadzie (#974)
- Kurtyna ziemna z okładziną: mur epoki V odporny na kule z O15 (#958) (#975)
- Odlewnia dział: podwaja żelazo z Kopalni rudy (#960) (#983)
- Hajduk: lekka jednostka epoki V z salwą i szablą (#961) (#984)
- Karta ruiny: stopień zniszczenia i odliczanie odbudowy (#989) (#991)
- Wieża przy bramie staje bez luki (#996) (#995)

### Zmienione

- Ogłoszenie nowej wersji na kanale #patch-notes w Discordzie (#971)
- Władca: umiejętności zamiast perków w drzewku badań (#955)

### Naprawione

- Wdrożenie Supabase z CI przez pooler IPv4 (#944)
- Przycisk Zgody na reklamy otwiera formularz Google (#945) (#946)
- Dwór: krótsza przebudowa na kolejną epokę, 8 h na epokę II (#947) (#948)
- Nowy budynek od późniejszej epoki buduje się krócej (#950) (#951)
- Angielskie napisy bez polskich wtrąceń i komunikaty gońców zamiast serwera (#949)
- Pieczęć reklamy nie zużywa ofert z Targu (#977) (#976)
- Bez pustych kont gościa z urządzeń testowych Google Play (#979) (#978)
- Panel budowy: Postaw wyłączone, gdy Poborca już stoi (#980) (#982)
- Wieża i brama nie domykają same luk w murach (#985) (#986)
- Zacznij od nowa: reset kończy się także po zerwanym połączeniu (#987) (#988)
- Dwór: przebudowa na epokę V zablokowana do czasu jej ukończenia (#990)
- Okno wyniku: zabici wrogowie i stracone jednostki (#992) (#993)

## [0.14.2] - 2026-12-10

### Dodane

- Epoka V: przejście z Dworu IV.5 ze Szkołą włoską, poziomy 21–25 i paleta (#956) (#972)
- Atak: pierwszy start zawsze z dołu mapy, wybór strony tylko po zwiadzie (#974)
- Kurtyna ziemna z okładziną: mur epoki V odporny na kule z O15 (#958) (#975)
- Odlewnia dział: podwaja żelazo z Kopalni rudy (#960) (#983)
- Hajduk: lekka jednostka epoki V z salwą i szablą (#961) (#984)
- Karta ruiny: stopień zniszczenia i odliczanie odbudowy (#989) (#991)

### Zmienione

- Ogłoszenie nowej wersji na kanale #patch-notes w Discordzie (#971)
- Władca: umiejętności zamiast perków w drzewku badań (#955)

### Naprawione

- Wdrożenie Supabase z CI przez pooler IPv4 (#944)
- Przycisk Zgody na reklamy otwiera formularz Google (#945) (#946)
- Dwór: krótsza przebudowa na kolejną epokę, 8 h na epokę II (#947) (#948)
- Nowy budynek od późniejszej epoki buduje się krócej (#950) (#951)
- Angielskie napisy bez polskich wtrąceń i komunikaty gońców zamiast serwera (#949)
- Pieczęć reklamy nie zużywa ofert z Targu (#977) (#976)
- Bez pustych kont gościa z urządzeń testowych Google Play (#979) (#978)
- Panel budowy: Postaw wyłączone, gdy Poborca już stoi (#980) (#982)
- Wieża i brama nie domykają same luk w murach (#985) (#986)
- Zacznij od nowa: reset kończy się także po zerwanym połączeniu (#987) (#988)
- Dwór: przebudowa na epokę V zablokowana do czasu jej ukończenia (#990)
- Okno wyniku: zabici wrogowie i stracone jednostki (#992) (#993)

## [0.14.1] - 2026-12-09

### Naprawione

- Wdrożenie Supabase z CI przez pooler IPv4 (#944)
- Przycisk Zgody na reklamy otwiera formularz Google (#945) (#946)
- Dwór: krótsza przebudowa na kolejną epokę, 8 h na epokę II (#947) (#948)
- Nowy budynek od późniejszej epoki buduje się krócej (#950) (#951)
- Angielskie napisy bez polskich wtrąceń i komunikaty gońców zamiast serwera (#949)

## [0.14.0] - 2026-12-09

### Zmienione

- Środowisko testowe weryfikatora na VPS i kopia konfiguracji do bazy testowej (#933)
- Debug APK na bazie testowej, wdrożenie Supabase na test i na prod po zatwierdzeniu (#934)
- Nowa ikona gry: zamek nocą (#941)
- Tańsze odcinki murów i fos: dopłata 1 zł za 2 kratki, 3 zł za 3 (#936) (#937)

### Naprawione

- Plac budowy przy palisadzie bez szpary, przyklejanie tylko o kratkę (#940) (#942)
- Lico od południa na bramach, basztach okrągłych, Wieży grodowej i Strażnicy (#938) (#939)

## [0.13.0] - 2026-12-09

### Dodane

- Dwór: jeden poziom na epokę (#931)

### Naprawione

- Reklama skrócenia budowy widzi budowę zaraz po zleceniu (#929) (#930)

## [0.12.1] - 2026-12-08

### Naprawione

- Rekrutacja generała za złoto nie cofa zamku (#925) (#926)
- Karta budowy: opisy Kasztelanii, Garbarza i Pola lnu (#927)

## [0.12.0] - 2026-12-08

### Dodane

- Karta wytwórcy: „?” z odbiorcami towarów (#803) (#805)
- Atak: piechota i strzelcy burzą baszty, które ich ostrzeliwują (#756) (#808)
- Technologie epoki IV: Kopalnie i Sieć szpiegów (#609) (#810)
- Mgła wojny jak chmury (#828) (#831)
- Powroźnik: lina, pierwszy towar epoki II (#819) (#829)
- Generałowie epoki III: Mistrz oblężniczy, Kasztelan, Mistrz kuszników i Komtur (#789) (#836)
- Kolejka badań z miejscami za złoto (#527) (#839)
- Dobór przeciwnika według Elo ataku i obrony (#811) (#844)
- Oblężenie: fale bez końca po samouczku (#753) (#842)
- Znaczniki progresji: czas do epoki i poziomu Dworu (#812) (#846)
- Odwet: atak na napastnika mimo tarczy (#41) (#847)
- Noc: łuna pochodni przy budynkach, murach i wieżach (#850) (#851)
- Sezony na serwerze: ligi, limit Elo pary, zamykanie i rozliczenie (#639) (#849)
- Sezon: skrzynka tygodnia i złoto za awans do ligi (#814) (#855)
- Nagrody za ligę na serwerze: herb, odznaka, tytuł, Pionier, top 10 PvE (#641) (#858)
- Skrzynia na nowy sezon w poczcie i skrzynia powitalna (#815) (#859)
- Sezon w grze: stan sezonu z serwera i liga w rankingu (#640) (#867)
- Władcy na serwerze: odblokowania, draft top 4 i wybór na sezon (#873)
- Nowi władcy w grze: wybór na Nowy sezon i draft w poczcie (#871) (#874)
- Targ: zakładki kategorii ofert i przypinanie (#860) (#882)
- Jednostki dziedzictwa: odblokowanie na serwerze (#817) (#879)
- Skarbiec: wybór nagród na pokaz na serwerze (#832) (#886)
- Skarbiec: wybór herbu, odznaki, tytułu i proporca w okienku władcy (#832) (#891)
- Unikalni generałowie na serwerze: zdobycie w drafcie top 4 i odmowy (#826) (#887)
- Ustawienia: automatyczny wybór języka (#64) (#904)
- Targ: nazwy grup i ofert po angielsku z panelu admina (#451) (#910)
- Dar władcy: codzienna nagroda za logowanie z kołem jarmarcznym (#49) (#913)
- Wóz kupca ze specjalnymi ofertami (#268) (#915)
- Armia: jedno miejsce w oddziale to kilku ludzi (#862) (#917)
- Bitwa: odznaka oddziału bez liczby, przy szkoleniu „1 → N ludzi” (#862) (#918)
- Wiki: ludzie w oddziale i koszt jednostki (#919) (#920)
- Pieczęć reklamy pod portretem władcy (#921)
- Lista podejrzanych kont z niezgodności weryfikacji (#432) (#922)

### Zmienione

- Kamera: bez zoomu 4× (#806) (#807)
- Sezony: zamki od zera i nagrody dziedzictwa (ADR 0095) (#818)
- Sezony: władcy Sezonu 1 dla top 4 (ADR 0096) (#820)
- Sezony: Harcownik i Kwatera weteranów (ADR 0097) (#821)
- Sezony: Sala chwały i nagroda top 4 (ADR 0100) (#827)
- Supabase README: usunięte wiersze wgranych migracji generałów epoki III (#838)
- ADR: płatności Google Play, złoto za PLN i trwałe odblokowania (#890)
- README: migracje i funkcje Edge są już na projekcie (#916)

### Naprawione

- Zakup generała nie cofa zamku z serwera (#801) (#802)
- Budynki przy murach: okap do lica muru (#830) (#833)
- Budowa: produkcja budynku z wybranej epoki (#841) (#848)
- Atak: dowolna strona startu bez zwiadu, drugi start po zwiadzie (#834) (#868)

## [0.11.0] - 2026-12-04

### Dodane

- Technologie jednostek epoki IV i podzakładki epok w drzewku badań (#656)
- Kasztelan: prostszy panel z portretem, Poczta i Zamknij w rogach (#668)
- HUD: młotek w kolumnie, Ustawienia w rogu, Buduj i Anuluj po lewej (#669)
- Starsze jednostki nadal do szkolenia po odblokowaniu nowszych (#670)
- Ekran tytułowy: ikony Google i Discord pod „Graj” (#671)
- Widok władcy w ramce epoki: wstęga z imieniem i portret na tarczy herbowej (#695)
- Ekran powitalny: oblężenie grodu nocą, z ruchomym niebem i ogniem (#704)
- Rusznikarnia: hakownice z żelaza i drewna w epoce IV (#713)
- Okno budowy: liczba już zbudowanych budynków w opisie (#718)
- Droga i most zmieniają się z epoką zamku (#719)
- Atak w dwóch falach: rezerwy wchodzą na miejsce rozbitych oddziałów (#722)
- Kuźnia, Płatnerz i Strzałmistrz w epoce IV: topory, piki, napierśniki i kule (#724)
- Technologie Obrony epoki IV: Otwory strzelnicze, Barbakan i Mury obniżone w drzewku (#727)
- Pikinier i Hakownik: ciężka i strzelecka jednostka epoki IV (#728)
- Obrona: zadanie oddziału z listy, jak manewr przy ataku (#734)
- Zasięg wież i strzelców na planie ataku i obrony (#733)
- Reklamy z nagrodą: oferty z panelu i weryfikacja SSV na serwerze (#732)
- Drab: lekka piechota epoki IV, szybciej po drabinach (#740)
- Działa: tabela obrażeń kul według materiału i efekty kuli (#741)
- Baszta artyleryjska od poziomu 16: rondel z miejscem na działo (#746)
- Prochownia i Ogniomistrz na main: proch, wybuch i garnki z ogniem w epoce IV (#745)
- Puklerz żelazny z Kuźni dla Puklerznika w epoce IV (#749)
- Wóz bojowy: ruchoma osłona dla 4 strzelców w epoce IV (#750)
- Działa w Basztach artyleryjskich strzelają kulami w machiny oblężnicze (#752)
- Szybka bitwa: wynik od razu za złoto w PvP, wyprawie i fali (#754)
- Boty epoki IV: 20 zamków-botów do Wyprawy i doboru (#755)
- Fosa sucha i wodna: odcinki 2 i 3 kratek (#757)
- Targ: dotknięcie od razu otwiera sklep (#759)
- Dwór: Statystyki gospodarki, zbrojowni i wojska (#760)
- Wybór strony startu ataku po zwiadzie (#762)
- Tablica przy Dworze z Wieściami i heroldem (#707) (#763)
- Konnica: manewr i zadanie Na machiny (#692) (#766)
- Wyprawa: klepsydry i strzałki zamiast napisów (#773)
- Karta budynku: ikony, bez martwych przycisków, „?” z jednostkami (#770) (#771)
- Oblężenie: okno z falą i nagrodą przed startem bitwy (#753) (#781)
- Artyleria: minimalny i maksymalny zasięg (#751) (#783)
- Plan obrony: pierścień zasięgu działa w Baszcie artyleryjskiej (#784) (#786)
- Warsztat oblężniczy: machiny oblężnicze z jednego budynku (#662) (#782)
- Generałowie: imię, specjalizacja i portret (#595) (#769)
- Poborca podatkowy: złoto ze skrzyni co dobę (#372) (#796)
- Częstokół: rani i spowalnia konnicę (#390) (#798)
- Rycerz konny: ciężka konnica epoki III (#469) (#799)

### Zmienione

- Skill do projektowania HUD-u w pixel arcie i ramki interfejsu z epoki (#674)
- Zmiany wizualne bez testów logiki (#705)
- Budynki epoki I: mroczniejsze kolory, fasady i własny wygląd warsztatów (#714)
- Budynki epoki I: pole, studnia, kamieniołom, wał i fosy w nowym stylu (#720)
- CI: testy równolegle i bez podwójnych przebiegów (#737)
- Szczegóły odrzuconych zapisów zamku w logach serwera (budowa, ekonomia, skrócenie ze sklepu) (#743)
- Numer ticketu z GitHuba w tytule PR agenta (#767)
- Zasady pracy z AI: agent zawsze usuwa martwy kod (#776)
- Usunięcie martwej karty Targu i przycisku Szkol z kodu kart (#775)

### Naprawione

- HUD widoczny, gdy gra stoi na drugim monitorze (#660)
- Wybór składu wyprawy przed atakiem: drugi oddział i balista do bitwy (#676)
- Nowe budynki można stawiać od poziomu epoki zamku (#685)
- Ranni po fali i w wyniku wznowionym z pliku (#108) (#793)
- Sklep: zapis zamku po zakupie generała (#599) (#791)

## [0.10.0] - 2026-12-03

### Dodane

- Technologie jednostek epoki IV i podzakładki epok w drzewku badań (#656)
- Kasztelan: prostszy panel z portretem, Poczta i Zamknij w rogach (#668)
- HUD: młotek w kolumnie, Ustawienia w rogu, Buduj i Anuluj po lewej (#669)
- Starsze jednostki nadal do szkolenia po odblokowaniu nowszych (#670)
- Ekran tytułowy: ikony Google i Discord pod „Graj” (#671)
- Widok władcy w ramce epoki: wstęga z imieniem i portret na tarczy herbowej (#695)
- Ekran powitalny: oblężenie grodu nocą, z ruchomym niebem i ogniem (#704)

### Zmienione

- Skill do projektowania HUD-u w pixel arcie i ramki interfejsu z epoki (#674)
- Zmiany wizualne bez testów logiki (#705)

### Naprawione

- HUD widoczny, gdy gra stoi na drugim monitorze (#660)
- Wybór składu wyprawy przed atakiem: drugi oddział i balista do bitwy (#676)
- Nowe budynki można stawiać od poziomu epoki zamku (#685)

## [0.9.0] - 2026-12-02

### Dodane

- Baszta okrągła: nowa baszta bez martwego pola (O8) (#579)
- Ukryj treści epok wyższych niż epoka gracza (#583)
- Sklep: pakiet zasobów „wóz” i skrócenie budowy (#585)
- Perki władcy epoki III i zamiana perka za 500 zł (#587)
- Zgłoś błąd: formularz w grze i zgłoszenia w panelu admina (#605)
- Brona: wyłamana Brama z broną opada kratą i wraca z połową HP (#645)
- Zielarstwo: 10% rannych wraca do oddziału po bitwie (#646)
- Kapliczka i Kaplica: morale załogi z wiary (#647)
- Epoka IV: przejście z Dworu III.5 z prochem, poziomy 16–20 i Dwór z kamienia (#649)

### Zmienione

- Przycisk Buduj w lewym dolnym rogu, pod lewym kciukiem (#582)
- Edge Functions wdrażane automatycznie po merge'u (#584)
- Plan generałów na epoki i generał ze sklepu (ADR 0055) (#591)
- CI: wtyczka Android budowana z gradle/actions v5 (bez licencji v6) (#602)

### Naprawione

- Logowanie Google: kod błędu zamiast samego „anulowano” (#578)
- Potwierdzenie przed rozbiórką budynku (#581)
- Okno wyniku: skrzyżowane miecze zamiast gwiazdek (#588)
- Budowa: podgląd odcinka muru zmienia się od razu przy długości i kierunku (#590)
- Widoczny zwiad na kartach celów, w planie i w wyniku (#603)
- Siła obrony i ataku z ikoną w lewym górnym rogu (#650)
- Wyprawa: Planuj aktywny na karcie gracza (#652)
- Młyn i Kaplica mają rysunek każdego poziomu epoki II (#651)
- Jednostki specjalne tylko w ataku, obronie albo zwiadzie, gdzie mają zadanie (#654)

## [0.8.1] - 2026-12-01

### Dodane

- Manewr Podkop: górnicy podkopują mur aż do wyłomu (#568)

### Zmienione

- Praca z AI: stos gałęzi scala się od góry (#569)

### Naprawione

- Atak na gracza znowu się zaczyna zamiast „Brak połączenia z serwerem” (#563)
- „Zacznij od nowa” działa na rozbudowanym zamku (#566)
- Atak na gracza nie przepada, gdy telefon zejdzie do tła po zapisie zamku (#567)

## [0.8.0] - 2026-12-01

### Dodane

- Dźwięk: klik przycisków i powiadomienia (#478)
- Węglarz i Kopalnia rudy: węgiel drzewny i żelazo (#480)
- Gwar zamku po wejściu do gry (#485)
- Kuźnia: miecze i halabardy z żelaza (#486)
- Logowanie kontem Google w Ustawieniach (#496)
- Płatnerz: kolczugi i zbroje płytowe z żelaza i skóry (#497)
- Warsztat kuszniczy: kusze, a Strzałmistrz robi żelazne groty i bełty (#507)
- Fosa wodna (O10): Taran jej nie przejedzie, atakujący idą wpław (#521)
- Pawężnik i Halabardnik: ciężkie jednostki epoki III na żelazie (#522)
- Wojsko, badania i budowa pokazują, co odblokowuje jednostki (#523)
- Retencja ataków: stare kopie zamków, powtórki i zwiad znikają same (#524)
- Przesuwanie budynku strzałkami przed potwierdzeniem budowy (#528)
- Kusznik: strzelec epoki III z kuszą i bełtami (#529)
- Dodatkowe miejsca w kolejce budowy za złoto, Dom kasztelana w epoce III (#530)
- Pomost strzelecki: 2 łuczników na kratce wału (#531)
- Puklerznik: lekka piechota epoki III z mieczem i puklerzem (#536)
- Cieśla, Drabiniarz i Kot: kładki, naprawy i drabiny (#537)
- Artyleria oblężnicza: Balista, Perriera, Mangonela i Trebusz (#539)
- Wieża oblężnicza i Górnik w armii epoki III (#542)
- Doktryny zamku: Rycerska, Murów i Kupiecka z technologii S5 (#543)
- Raporty błędów z gry dla panelu admina (#548)
- Wyprawa: 20 zamków-botów epoki III (#546)
- Brak strzał i bełtów spowalnia ostrzał obrońcy (−50%) (#547)
- Manewr Wybicie wyłomu: machiny biją jeden odcinek muru aż do wyłomu (#545)
- Manewr Wieża oblężnicza: piechota wjeżdża na mur w wieży (#549)

### Zmienione

- Historia migracji na produkcji: zaległy repair i lista niewgranych (#492)
- CI: APK tylko z wydania albo ręcznie (#494)
- CI: wtyczka Android budowana tylko przy jej zmianach (#495)
- Szybszy zapis zamku na serwerze (#520)
- Targ: otwarte stragany w kształcie L (#526)
- Testy tylko dla tego, czego dotyka zmiana (#532)
- CI pomija testy przy zmianach tylko w dokumentacji (.md) (#533)
- Praca z AI: powiązane funkcje odbijane od istniejącej gałęzi (#541)
- Praca z AI: PR odbitej gałęzi idzie do gałęzi bazowej (#551)

### Naprawione

- Wyprawa: lista zamków od razu na pełną szerokość (#498)
- Usunięte konto: gra zaczyna od zera zamiast zapętlać zapis zamku (#505)
- Serwer liczy zużycie towarów przy rekrutacji, pułapkach i u wytwórców (#506)
- Zamek pokazuje się dopiero po odpowiedzi serwera (#510)
- Wytwórcy pracują także po wyłączeniu gry (#512)
- Budynek nie przesuwa się do postawionej obok palisady (#513)
- Zapis zamku nie odpada jako zbyt szybki przyrost surowców po kilku minutach gry (#517)
- Czytelniejszy font i ikony z cieniowaniem (#540)

## [0.7.0] - 2026-11-30

### Dodane

- Etap 2: generator terenu 64×64, siatka budowy i kamera z gestami (#72)
- Budynki epoki I: wał, palisada, brama, wieża i chata drwala z 5 poziomami (#76)
- Budynki pękają, tracą blanki i rozsypują się w gruz (#78)
- Zamek produkuje drewno, kamień i żywność, także gdy gra jest w tle (#79)
- Budowa kosztuje surowce, trwa i czeka w kolejce, a Dwór wyznacza poziom zamku (#80)
- Zamek zapisuje się i wraca po zamknięciu gry z nadrobioną budową (#83)
- Budowanie w osobnym trybie pod przyciskiem Buduj, z epoką i rokiem na pasku (#118)
- Każdy gracz dostaje własną, losową mapę zamku na stałe (#138)
- Badania: drzewko 34 technologii z ekranem Badania i premiami do produkcji (#139)
- Towary i łańcuchy produkcji: wytwórcy zamieniają surowce w wyposażenie (#140)
- Wytwórcy epoki I: dziewięć budynków produkujących wyposażenie dla wojska (#142)
- Pole lnu i Rybak: len dla cięciw i żywność z rzeki (#143)
- Stajnia w epoce I: konie dla konnicy (#144)
- Budynki rekrutacji: Koszary, Dom drużyny i Strzelnica (#145)
- Klasy jednostek: 13 jednostek MVP i przewagi klas (#146)
- Rekrutacja do oddziałów: ekran Wojsko z limitem armii, globalnie i z budynku (#147)
- Drzewko badań: powiązania technologii i wyróżnione zbadane (#157)
- Panel budowy z kategoriami, koszt ulepszenia i mniejsze przyciski w kolumnie (#160)
- Mapa: dodatkowe oddalenie do 0,5× (#159)
- Chłop: jednostka epoki I do szkolenia bez badań i towarów (#158)
- Deterministyczna symulacja bitwy: ten sam seed, ten sam wynik (#148)
- Donżon jako cel ataku: Wieża grodowa obok Dworu (#152)
- Jednostki w bitwie: oddziały, cechy jednostek i ikony oddziałów (#153)
- Morale oddziałów: złamane oddziały same się wycofują (#155)
- Ekran Wojsko: opis jednostki z rolą i przewagami (#167)
- Brama na linii wału albo palisady zastępuje odcinki (#168)
- Brakujące surowce w kosztach są na czerwono (#169)
- Samouczek PvE: 5 fal oblężenia pod przyciskiem Oblężenie (#170)
- Efekty bitwy: strzały, pociski z cieniem, pył, ogień i dym (#171)
- Zwiadowca i Dom zwiadowców w epoce II (#172)
- Polegli w fali oblężenia znikają z armii (#173)
- Manewry ataku: oddziały wykonują rozkazy z planu (#175)
- Ekran planowania ataku na zamek-cel (#176)
- Ustawienia obrony: posterunki załogi wokół donżonu (#179)
- Zadania obrony: Obrona odcinka, Patrol i priorytet celów wież (#181)
- Badania wymagają budynku gałęzi (#182)
- Ekran Kolejka: co się buduje i szkoli, w zakładkach (#183)
- Zadania obrony: strzelcy na murach, Wypad konnicy i zadania domyślne (#184)
- Pułapki: Wilczy dół, Kolczatka, Zrzucane kłody, Płonące strzały i Wrząca smoła (#186)
- Badania działają w bitwie, a manewry wymagają swoich technologii (#187)
- Prowadzenie gracza przez 5 fal samouczka (#189)
- Budynki przyklejają się do murów jako przybudówki (#190)
- Żywszy zamek: zbocza, ozdoby, cienie, dym i wąska kolumna przycisków (#191)
- Strażnica z wyprawami PvE i ustawienia pod zębatką (#192)
- 20 zamków-botów do zdobycia z wyborem celu Wyprawy (#193)
- Wynik ataku z gwiazdkami, procentem zniszczeń i łupem (#194)
- Baza PvP w Supabase: schemat z regułami dostępu (#196)
- Anonimowe konto gracza i połączenie z serwerem w tle (#201)
- Wieża drewniana na wale i palisadzie, tak jak brama (#204)
- Okienka z informacją: produkcja surowców i limit armii (#206)
- Zamek w rzucie z góry (#207)
- Onboarding: wybór władcy, imię gracza i nazwa zamku, portret w HUD-zie (#229)
- Zamek i obrona zapisują się na serwerze i wracają po reinstalacji (#233)
- Wojsko: ikony zapasu zbrojowni między przyciskami (#234)
- Wyprawa: wybór z 3 celów, gracze z serwera i zamki-boty (#236)
- Atak na serwerze: blokada celu, łup z capacity ocalałych i tarcze (#237)
- Magazyn: większy limit drewna, kamienia i żywności (#238)
- Atak na gracza z ekranu wyboru celu (#241)
- Ranking PvP: osobne tabele ataku i obrony w epoce gracza (#243)
- Donżon strzela z załogą strzelców, strzelcy na wieży i donżonie sięgają dalej (#244)
- Wojsko: limit armii z produkcji żywności (utrzymanie) (#247)
- Wóz ze Stajni zwiększa łup z ataku (#252)
- Zamek obrońcy odbudowuje się po ataku, a ruina produkuje mniej (#255)
- Fosa sucha, Kopiec, Pole i spichlerz, Studnia, Kamieniołom i Wieża sygnałowa (#256)
- Strzemię przyspiesza konnicę, a technologie kolejnej epoki widać po zbadaniu wymagań (#257)
- Zwiad z Chaty tropicieli i mgła wojny w planie ataku (#258)
- Zwiad na gracza liczy serwer, a plan ataku widzi obronę dopiero po zwiadzie (#259)
- Epoka II: przebudowa Dworu z O1, G1 i A7 oraz budynki wchodzące w nową epokę z poziomu 5 (#261)
- Ranking PvE za zdobyte zamki-boty, osobny od rankingu PvP (#264)
- Obrońca ogląda powtórkę ataku i od razu poprawia obronę (#266)
- Generałowie: Wódz drużyny, Łowczy i Budowniczy kopców dowodzą atakiem albo obroną (#273)
- Perki władcy: 6 perków MVP do wyboru z portretu władcy (#276)
- Dwór zmienia się z epokami i mieści garnizon (#277)
- Surowce: serwer odrzuca nierealne zapasy i sam przenosi łup PvP (#278)
- Zabudowa: serwer odrzuca budynki, których nie dało się zbudować (#279)
- Wynik ataku na gracza nie ginie po zamknięciu gry ani bez sieci (#283)
- Wojsko, badania i towary: serwer odrzuca to, czego nie dało się zdobyć w grze (#285)
- Surowce: serwer pilnuje przyrostu, kosztów i chowania zapasów (#287)
- Życie w zamku: mieszkańcy, straż na murach, łopoczące flagi i pora dnia (#286)
- Fale PvE: nagrodę za wygraną falę daje serwer (#290)
- Samouczek podświetla, co dotknąć, żeby postawić Koszary i wyszkolić 6 żołnierzy (#289)
- Wskaźniki siły armii i obrony na ekranach Wojsko i Obrona (#291)
- Gra jako Dunhold (com.shivetay.dunhold) z podpisanym AAB do Google Play (#295)
- Konto gościa nie ginie między uruchomieniami, a porzucone konta „Gracz” znikają po 7 dniach (#322)
- Serwer sprawdza ataki PvP: kolejka weryfikacji dla workera i rola verifier (#323)
- Badania: stały koszt i czas technologii w epoce, drożeją tylko doktryny (#325)
- Badania: poziomy doktryn gospodarczych G1 i G2 (#332)
- Nowe cele Wyprawy za złoto (#361)
- Historia obron z nickiem napastnika i powiadomieniem o ataku (#365)
- Siła obrony celu PvP jako przedział na karcie ataku i w historii obron (#367)
- Budynki mają różne rozmiary: Koszary 3×3, budynki wojska i pola 3×2 (#369)
- Komunikat o nowej wersji i blokada gry na starej wersji (#370)
- Wyższy Dwór i technologia Wysunięte straże poszerzają strefę obrony (#373)
- Atak PvP liczy się wersją symulacji z telefonu gracza (#382)
- Epoka II: płynne przejście, droższe i dłuższe poziomy oraz nowe premie budynków (#384)
- Wyprawa: 20 zamków-botów w każdej epoce (#385)
- Przeciwnicy PvP tylko z tej samej epoki (#395)
- Ikony surowców zamiast skrótów Dr, Ka, Ży, Zł w tekstach (#398)
- Ekran tytułowy Dunholm z linkiem do Discorda (#397)
- Młyn: budynek epoki II przy rzece z premią do żywności (#396)
- Epoka II: szybsze szkolenie, mocniejsze kolce w fosie i dalszy zasięg z Kopca (#409)
- Sklep w Targu: darmowe oferty z odnowieniem (#412)
- Wał i palisada: odcinki 2 i 3 kratek za złoto (#414)
- Powiadomienie push o ataku na zamek: tokeny i wysyłka z serwera (#402)
- Powiadomienia o ataku na telefonie: zgoda, wtyczka Androida i przełączniki (#407)
- Powiadomienie o końcu budowy przy zamkniętej grze (#410)
- Serwer sprawdza wynik ataku na zamek-bota (#423)
- Obrona murów: strzelcy i piechota na wale i palisadzie (#424)
- Porzucony atak rozstrzyga serwer, a wynik wyprawy nie ginie bez sieci (#426)
- Straty wojska po ataku odejmuje serwer (#428)
- Do ataku idzie tylko obrona, którą zamek ma na serwerze (#429)
- Flagi ofert, eventów i funkcji z panelu admina (#430)
- Epoka III: przejście z Dworu II.5, poziomy 11–15 i murowany Dwór (#435)
- Wynik ataku czeka na weryfikację serwera, a kronikarz daje znać, gdy przyjdzie (#434)
- Poczta władcy: wiadomości i nagrody od twórców (#438)
- Epoka III: kamienne mury, baszta, brama z broną i donżon (#439)
- Donżon rośnie z epoką: Wieża grodowa, Wieża na kopcu, Donżon (#441)
- Epoka III: technologie Obrony, Hurdycje i Blanki chronią strzelców na murach (#456)
- Wynik bitwy przerwanej zamknięciem gry, którą dokończył serwer (#471)
- Epoka III: technologie żelaza w drzewku (#472)
- Manewry Osłona i Fałszywy atak, zadania obrony Rezerwa i Odwrót do donżonu (#474)
- Push o ataku także po wyniku serwera i przy porzuconym ataku (#473)

### Zmienione

- Organizacja projektu: Godot 4.7, reguły AI, wersjonowanie i CI/CD (#67)
- CI: Bump the actions group with 4 updates (#68)
- Reguły agenta: opisowe nazwy gałęzi, PR-y od agenta, merge tylko przez właściciela (#70)
- Reguły agenta: stałe obserwowanie własnych PR-ów (#73)
- CI: debug APK przy każdym pushu na main (#71)
- Changelog generowany automatycznie ze scalonych PR-ów (#75)
- Zasady bezpieczeństwa danych graczy i review dla agentów (Claude i Cursor) (#197)
- Wersja migracji kopii ataku zgodna z projektem Supabase (#198)
- Wojsko: produkcja cywilnych wytwórców (drwal, drzewcarz…) (#208)
- Domknij krótkie luki wału i palisady do bramy i wieży (#209)
- Routing modeli Claude Code: triage i implementer (#211)
- Seed mapy zamku na serwerze i ten sam teren dla atakującego (#213)
- Mapa repozytorium i README folderów dla agentów (#224)
- Budowa: Anuluj kończy stawianie (#219)
- Bez pętli ścian przy wieży po auto-fill (#220)
- Ostrzał: stój w punkcie i strzelaj, idź tylko bez wroga w zasięgu (#223)
- Wyprawa: zwarta lista, Planuj rozwija, kolejne startuje (#222)
- Wojsko: zapas towarów jednostkowych ze zbrojowni (#216)
- Ikony klas czytelne w planie ataku i obrony (#218)
- Vault: Bugs — znalezione vs naprawione (#227)
- Komenda umocnień: Sprawdź, czerwone luki i Domknij (#215)
- Plan ataku: przeciąganie końca strzałki z donżonu (#221)
- Dachy warsztatów wg kategorii: strzecha, pomost, namiot (#217)
- docs(vault): zasady przejścia epoki (#34) (#246)
- Ranking PvE na projekcie Supabase: migracja z wersją z projektu (#265)
- docs(vault): Balans — koszty z kodu i dwie opcje (#262) (#275)
- Docker scaffold: Godot headless verifier (#284) (#300)
- Wrapper claim/submit workera weryfikacji (psycopg) (#302)
- VerifyJob i verify_main: headless weryfikacja bitwy PvP (#303) (#307)
- Wyprawa boty: od razu lista 20, Planuj bez rozwijania (#312) (#320)
- Zwiad: czas misji dopiero po kliknięciu Zwiad (#317) (#321)
- Powtórka ataku: wersja migracji zgodna z projektem Supabase (#324)
- CI: testy pgTAP bazy przy każdym pushu i PR (#326)
- Testy bazy w CI z prawdziwym pg_cron (#333)
- Weryfikacja ataków: migracja z wersją z projektu Supabase (#338)
- Skille pracy AI: grillowanie, ADR, specyfikacja i tickety (#344)
- CI: pack weryfikacji bitew dla workera na serwerze (#343)
- Worker weryfikacji: przełączenie na VPS z .env i runbook (#347)
- Lista kroków po wydaniu: serwer i Google Play (#353)
- Vault: stan na 27.11 — balans, ADR i Serwer (#401)
- Fale PvE: świadomie zostaje limit nagród bez weryfikacji wyniku (#437)
- Po wydaniu: min_code rośnie razem z wydaniem epoki III (#453)
- Vault: notatka o złocie i modelu free-to-play (#454)

### Naprawione

- Włącz kompresję ETC2/ASTC wymaganą przy eksporcie na Androida (#69)
- Brama zajmuje 3 kratki i staje nad drogą, w poprzek niej (#82)
- Wał łączy się z palisadą, a luka w linii umocnień daje się wypełnić (#85)
- Napisy na paskach nie chowają się w zaokrąglonych narożnikach ekranu (#86)
- Ekran Wojsko: długie teksty zawijają się zamiast wychodzić poza ekran (#156)
- Ekran Wojsko: braki towarów mieszczą się w dwóch liniach (#162)
- Manewry: zejście z drabiny na wolną kratkę i stan rozkazów w sumie kontrolnej (#178)
- Złamany oddział z posterunku wycofuje się pod donżon (#180)
- Zamki-boty: szczelny pierścień murów i grody na wale (#200)
- Plan ataku: manewry tylko dla jednostek, które je umieją, z listą braków (#202)
- Karta budynku: pełny opis i wymagania następnego poziomu (#203)
- Gra na telefonie łączy się z serwerem (uprawnienie INTERNET) (#205)
- Bitwa: widać zniszczone mury, a odznaki oddziałów nie skaczą (#212)
- Brak błędu po przegranej fali obrony (#231)
- Jednostki nigdy nie wchodzą do wody, rzekę przechodzą tylko mostem (#250)
- Plan ataku: pasek łupu nie zasłania listy manewrów (#253)
- Serwer odrzuca atak armią ponad limit miejsc i utrzymania (#254)
- Zmiany w obronie zapisują się na serwerze (#299)
- Każda jednostka ma własną ikonę (#334)
- Testy bazy: migracje doktryn po weryfikacji ataków (#339)
- Karta celu Wyprawy: tylko władca, imię, zamek i siła (#346)
- Worker weryfikacji: Godot bez błędów zapisu w katalogu domowym (#351)
- Perki władcy odblokowujesz technologiami, nie wybierasz z listy (#350)
- Ostrzał łuczników: obszar postoju na mapie i marsz tylko bez celu w zasięgu (#359)
- Kamieniołom dostępny już w epoce I po zbadaniu Kamieniarstwa (#358)
- Komunikaty widoczne pod ekranami Generałów, Władcy i Ustawień (#363)
- Zasłona ładowania przy synchronizacji z serwerem zamiast migania ekranu (#362)
- Lżejszy, czytelniejszy font w interfejsie (#364)
- Mgła wojny zakrywa cały obszar zamku (#366)
- Pułapki i posterunki spoza strefy obrony nie działają w bitwie (#377)
- Zadanie obrony niedozwolone dla klasy lub epoki oddziału nie działa w bitwie (#380)
- Wojsko: lista pokazuje tylko jednostki, które da się szkolić (#381)
- Test balansu epok działa po podziale botów na epoki (#394)
- Technologie: wyraźne zaznaczenie, zbadane i niedostępne kafelki (#403)
- Budynek nie stanie na kratce z pułapką (#406)
- Fosa: ciągły rów bez pasków trawy przy murach i w rogach (#416)
- Serwer nie przyjmie ataku na zamek-bota, którego gracz jeszcze nie odblokował (#415)
- Gaszenie pożarów i Wypad konnicy działają w bitwie tylko tuż przy Studni i bramie (#418)
- Targ stoi z odstępem od innych budynków (#481)

## [0.6.0] - 2026-11-26

### Dodane

- Etap 2: generator terenu 64×64, siatka budowy i kamera z gestami (#72)
- Budynki epoki I: wał, palisada, brama, wieża i chata drwala z 5 poziomami (#76)
- Budynki pękają, tracą blanki i rozsypują się w gruz (#78)
- Zamek produkuje drewno, kamień i żywność, także gdy gra jest w tle (#79)
- Budowa kosztuje surowce, trwa i czeka w kolejce, a Dwór wyznacza poziom zamku (#80)
- Zamek zapisuje się i wraca po zamknięciu gry z nadrobioną budową (#83)
- Budowanie w osobnym trybie pod przyciskiem Buduj, z epoką i rokiem na pasku (#118)
- Każdy gracz dostaje własną, losową mapę zamku na stałe (#138)
- Badania: drzewko 34 technologii z ekranem Badania i premiami do produkcji (#139)
- Towary i łańcuchy produkcji: wytwórcy zamieniają surowce w wyposażenie (#140)
- Wytwórcy epoki I: dziewięć budynków produkujących wyposażenie dla wojska (#142)
- Pole lnu i Rybak: len dla cięciw i żywność z rzeki (#143)
- Stajnia w epoce I: konie dla konnicy (#144)
- Budynki rekrutacji: Koszary, Dom drużyny i Strzelnica (#145)
- Klasy jednostek: 13 jednostek MVP i przewagi klas (#146)
- Rekrutacja do oddziałów: ekran Wojsko z limitem armii, globalnie i z budynku (#147)
- Drzewko badań: powiązania technologii i wyróżnione zbadane (#157)
- Panel budowy z kategoriami, koszt ulepszenia i mniejsze przyciski w kolumnie (#160)
- Mapa: dodatkowe oddalenie do 0,5× (#159)
- Chłop: jednostka epoki I do szkolenia bez badań i towarów (#158)
- Deterministyczna symulacja bitwy: ten sam seed, ten sam wynik (#148)
- Donżon jako cel ataku: Wieża grodowa obok Dworu (#152)
- Jednostki w bitwie: oddziały, cechy jednostek i ikony oddziałów (#153)
- Morale oddziałów: złamane oddziały same się wycofują (#155)
- Ekran Wojsko: opis jednostki z rolą i przewagami (#167)
- Brama na linii wału albo palisady zastępuje odcinki (#168)
- Brakujące surowce w kosztach są na czerwono (#169)
- Samouczek PvE: 5 fal oblężenia pod przyciskiem Oblężenie (#170)
- Efekty bitwy: strzały, pociski z cieniem, pył, ogień i dym (#171)
- Zwiadowca i Dom zwiadowców w epoce II (#172)
- Polegli w fali oblężenia znikają z armii (#173)
- Manewry ataku: oddziały wykonują rozkazy z planu (#175)
- Ekran planowania ataku na zamek-cel (#176)
- Ustawienia obrony: posterunki załogi wokół donżonu (#179)
- Zadania obrony: Obrona odcinka, Patrol i priorytet celów wież (#181)
- Badania wymagają budynku gałęzi (#182)
- Ekran Kolejka: co się buduje i szkoli, w zakładkach (#183)
- Zadania obrony: strzelcy na murach, Wypad konnicy i zadania domyślne (#184)
- Pułapki: Wilczy dół, Kolczatka, Zrzucane kłody, Płonące strzały i Wrząca smoła (#186)
- Badania działają w bitwie, a manewry wymagają swoich technologii (#187)
- Prowadzenie gracza przez 5 fal samouczka (#189)
- Budynki przyklejają się do murów jako przybudówki (#190)
- Żywszy zamek: zbocza, ozdoby, cienie, dym i wąska kolumna przycisków (#191)
- Strażnica z wyprawami PvE i ustawienia pod zębatką (#192)
- 20 zamków-botów do zdobycia z wyborem celu Wyprawy (#193)
- Wynik ataku z gwiazdkami, procentem zniszczeń i łupem (#194)
- Baza PvP w Supabase: schemat z regułami dostępu (#196)
- Anonimowe konto gracza i połączenie z serwerem w tle (#201)
- Wieża drewniana na wale i palisadzie, tak jak brama (#204)
- Okienka z informacją: produkcja surowców i limit armii (#206)
- Zamek w rzucie z góry (#207)
- Onboarding: wybór władcy, imię gracza i nazwa zamku, portret w HUD-zie (#229)
- Zamek i obrona zapisują się na serwerze i wracają po reinstalacji (#233)
- Wojsko: ikony zapasu zbrojowni między przyciskami (#234)
- Wyprawa: wybór z 3 celów, gracze z serwera i zamki-boty (#236)
- Atak na serwerze: blokada celu, łup z capacity ocalałych i tarcze (#237)
- Magazyn: większy limit drewna, kamienia i żywności (#238)
- Atak na gracza z ekranu wyboru celu (#241)
- Ranking PvP: osobne tabele ataku i obrony w epoce gracza (#243)
- Donżon strzela z załogą strzelców, strzelcy na wieży i donżonie sięgają dalej (#244)
- Wojsko: limit armii z produkcji żywności (utrzymanie) (#247)
- Wóz ze Stajni zwiększa łup z ataku (#252)
- Zamek obrońcy odbudowuje się po ataku, a ruina produkuje mniej (#255)
- Fosa sucha, Kopiec, Pole i spichlerz, Studnia, Kamieniołom i Wieża sygnałowa (#256)
- Strzemię przyspiesza konnicę, a technologie kolejnej epoki widać po zbadaniu wymagań (#257)
- Zwiad z Chaty tropicieli i mgła wojny w planie ataku (#258)
- Zwiad na gracza liczy serwer, a plan ataku widzi obronę dopiero po zwiadzie (#259)
- Epoka II: przebudowa Dworu z O1, G1 i A7 oraz budynki wchodzące w nową epokę z poziomu 5 (#261)
- Ranking PvE za zdobyte zamki-boty, osobny od rankingu PvP (#264)
- Obrońca ogląda powtórkę ataku i od razu poprawia obronę (#266)
- Generałowie: Wódz drużyny, Łowczy i Budowniczy kopców dowodzą atakiem albo obroną (#273)
- Perki władcy: 6 perków MVP do wyboru z portretu władcy (#276)
- Dwór zmienia się z epokami i mieści garnizon (#277)
- Surowce: serwer odrzuca nierealne zapasy i sam przenosi łup PvP (#278)
- Zabudowa: serwer odrzuca budynki, których nie dało się zbudować (#279)
- Wynik ataku na gracza nie ginie po zamknięciu gry ani bez sieci (#283)
- Wojsko, badania i towary: serwer odrzuca to, czego nie dało się zdobyć w grze (#285)
- Surowce: serwer pilnuje przyrostu, kosztów i chowania zapasów (#287)
- Życie w zamku: mieszkańcy, straż na murach, łopoczące flagi i pora dnia (#286)
- Fale PvE: nagrodę za wygraną falę daje serwer (#290)
- Samouczek podświetla, co dotknąć, żeby postawić Koszary i wyszkolić 6 żołnierzy (#289)
- Wskaźniki siły armii i obrony na ekranach Wojsko i Obrona (#291)
- Gra jako Dunhold (com.shivetay.dunhold) z podpisanym AAB do Google Play (#295)
- Konto gościa nie ginie między uruchomieniami, a porzucone konta „Gracz” znikają po 7 dniach (#322)
- Serwer sprawdza ataki PvP: kolejka weryfikacji dla workera i rola verifier (#323)
- Badania: stały koszt i czas technologii w epoce, drożeją tylko doktryny (#325)
- Badania: poziomy doktryn gospodarczych G1 i G2 (#332)

### Zmienione

- Organizacja projektu: Godot 4.7, reguły AI, wersjonowanie i CI/CD (#67)
- CI: Bump the actions group with 4 updates (#68)
- Reguły agenta: opisowe nazwy gałęzi, PR-y od agenta, merge tylko przez właściciela (#70)
- Reguły agenta: stałe obserwowanie własnych PR-ów (#73)
- CI: debug APK przy każdym pushu na main (#71)
- Changelog generowany automatycznie ze scalonych PR-ów (#75)
- Zasady bezpieczeństwa danych graczy i review dla agentów (Claude i Cursor) (#197)
- Wersja migracji kopii ataku zgodna z projektem Supabase (#198)
- Wojsko: produkcja cywilnych wytwórców (drwal, drzewcarz…) (#208)
- Domknij krótkie luki wału i palisady do bramy i wieży (#209)
- Routing modeli Claude Code: triage i implementer (#211)
- Seed mapy zamku na serwerze i ten sam teren dla atakującego (#213)
- Mapa repozytorium i README folderów dla agentów (#224)
- Budowa: Anuluj kończy stawianie (#219)
- Bez pętli ścian przy wieży po auto-fill (#220)
- Ostrzał: stój w punkcie i strzelaj, idź tylko bez wroga w zasięgu (#223)
- Wyprawa: zwarta lista, Planuj rozwija, kolejne startuje (#222)
- Wojsko: zapas towarów jednostkowych ze zbrojowni (#216)
- Ikony klas czytelne w planie ataku i obrony (#218)
- Vault: Bugs — znalezione vs naprawione (#227)
- Komenda umocnień: Sprawdź, czerwone luki i Domknij (#215)
- Plan ataku: przeciąganie końca strzałki z donżonu (#221)
- Dachy warsztatów wg kategorii: strzecha, pomost, namiot (#217)
- docs(vault): zasady przejścia epoki (#34) (#246)
- Ranking PvE na projekcie Supabase: migracja z wersją z projektu (#265)
- docs(vault): Balans — koszty z kodu i dwie opcje (#262) (#275)
- Docker scaffold: Godot headless verifier (#284) (#300)
- Wrapper claim/submit workera weryfikacji (psycopg) (#302)
- VerifyJob i verify_main: headless weryfikacja bitwy PvP (#303) (#307)
- Wyprawa boty: od razu lista 20, Planuj bez rozwijania (#312) (#320)
- Zwiad: czas misji dopiero po kliknięciu Zwiad (#317) (#321)
- Powtórka ataku: wersja migracji zgodna z projektem Supabase (#324)
- CI: testy pgTAP bazy przy każdym pushu i PR (#326)
- Testy bazy w CI z prawdziwym pg_cron (#333)
- Weryfikacja ataków: migracja z wersją z projektu Supabase (#338)
- Skille pracy AI: grillowanie, ADR, specyfikacja i tickety (#344)
- CI: pack weryfikacji bitew dla workera na serwerze (#343)
- Worker weryfikacji: przełączenie na VPS z .env i runbook (#347)

### Naprawione

- Włącz kompresję ETC2/ASTC wymaganą przy eksporcie na Androida (#69)
- Brama zajmuje 3 kratki i staje nad drogą, w poprzek niej (#82)
- Wał łączy się z palisadą, a luka w linii umocnień daje się wypełnić (#85)
- Napisy na paskach nie chowają się w zaokrąglonych narożnikach ekranu (#86)
- Ekran Wojsko: długie teksty zawijają się zamiast wychodzić poza ekran (#156)
- Ekran Wojsko: braki towarów mieszczą się w dwóch liniach (#162)
- Manewry: zejście z drabiny na wolną kratkę i stan rozkazów w sumie kontrolnej (#178)
- Złamany oddział z posterunku wycofuje się pod donżon (#180)
- Zamki-boty: szczelny pierścień murów i grody na wale (#200)
- Plan ataku: manewry tylko dla jednostek, które je umieją, z listą braków (#202)
- Karta budynku: pełny opis i wymagania następnego poziomu (#203)
- Gra na telefonie łączy się z serwerem (uprawnienie INTERNET) (#205)
- Bitwa: widać zniszczone mury, a odznaki oddziałów nie skaczą (#212)
- Brak błędu po przegranej fali obrony (#231)
- Jednostki nigdy nie wchodzą do wody, rzekę przechodzą tylko mostem (#250)
- Plan ataku: pasek łupu nie zasłania listy manewrów (#253)
- Serwer odrzuca atak armią ponad limit miejsc i utrzymania (#254)
- Zmiany w obronie zapisują się na serwerze (#299)
- Każda jednostka ma własną ikonę (#334)
- Testy bazy: migracje doktryn po weryfikacji ataków (#339)
- Karta celu Wyprawy: tylko władca, imię, zamek i siła (#346)

## [0.5.1] - 2026-11-23

### Dodane

- Etap 2: generator terenu 64×64, siatka budowy i kamera z gestami (#72)
- Budynki epoki I: wał, palisada, brama, wieża i chata drwala z 5 poziomami (#76)
- Budynki pękają, tracą blanki i rozsypują się w gruz (#78)
- Zamek produkuje drewno, kamień i żywność, także gdy gra jest w tle (#79)
- Budowa kosztuje surowce, trwa i czeka w kolejce, a Dwór wyznacza poziom zamku (#80)
- Zamek zapisuje się i wraca po zamknięciu gry z nadrobioną budową (#83)
- Budowanie w osobnym trybie pod przyciskiem Buduj, z epoką i rokiem na pasku (#118)
- Każdy gracz dostaje własną, losową mapę zamku na stałe (#138)
- Badania: drzewko 34 technologii z ekranem Badania i premiami do produkcji (#139)
- Towary i łańcuchy produkcji: wytwórcy zamieniają surowce w wyposażenie (#140)
- Wytwórcy epoki I: dziewięć budynków produkujących wyposażenie dla wojska (#142)
- Pole lnu i Rybak: len dla cięciw i żywność z rzeki (#143)
- Stajnia w epoce I: konie dla konnicy (#144)
- Budynki rekrutacji: Koszary, Dom drużyny i Strzelnica (#145)
- Klasy jednostek: 13 jednostek MVP i przewagi klas (#146)
- Rekrutacja do oddziałów: ekran Wojsko z limitem armii, globalnie i z budynku (#147)
- Drzewko badań: powiązania technologii i wyróżnione zbadane (#157)
- Panel budowy z kategoriami, koszt ulepszenia i mniejsze przyciski w kolumnie (#160)
- Mapa: dodatkowe oddalenie do 0,5× (#159)
- Chłop: jednostka epoki I do szkolenia bez badań i towarów (#158)
- Deterministyczna symulacja bitwy: ten sam seed, ten sam wynik (#148)
- Donżon jako cel ataku: Wieża grodowa obok Dworu (#152)
- Jednostki w bitwie: oddziały, cechy jednostek i ikony oddziałów (#153)
- Morale oddziałów: złamane oddziały same się wycofują (#155)
- Ekran Wojsko: opis jednostki z rolą i przewagami (#167)
- Brama na linii wału albo palisady zastępuje odcinki (#168)
- Brakujące surowce w kosztach są na czerwono (#169)
- Samouczek PvE: 5 fal oblężenia pod przyciskiem Oblężenie (#170)
- Efekty bitwy: strzały, pociski z cieniem, pył, ogień i dym (#171)
- Zwiadowca i Dom zwiadowców w epoce II (#172)
- Polegli w fali oblężenia znikają z armii (#173)
- Manewry ataku: oddziały wykonują rozkazy z planu (#175)
- Ekran planowania ataku na zamek-cel (#176)
- Ustawienia obrony: posterunki załogi wokół donżonu (#179)
- Zadania obrony: Obrona odcinka, Patrol i priorytet celów wież (#181)
- Badania wymagają budynku gałęzi (#182)
- Ekran Kolejka: co się buduje i szkoli, w zakładkach (#183)
- Zadania obrony: strzelcy na murach, Wypad konnicy i zadania domyślne (#184)
- Pułapki: Wilczy dół, Kolczatka, Zrzucane kłody, Płonące strzały i Wrząca smoła (#186)
- Badania działają w bitwie, a manewry wymagają swoich technologii (#187)
- Prowadzenie gracza przez 5 fal samouczka (#189)
- Budynki przyklejają się do murów jako przybudówki (#190)
- Żywszy zamek: zbocza, ozdoby, cienie, dym i wąska kolumna przycisków (#191)
- Strażnica z wyprawami PvE i ustawienia pod zębatką (#192)
- 20 zamków-botów do zdobycia z wyborem celu Wyprawy (#193)
- Wynik ataku z gwiazdkami, procentem zniszczeń i łupem (#194)
- Baza PvP w Supabase: schemat z regułami dostępu (#196)
- Anonimowe konto gracza i połączenie z serwerem w tle (#201)
- Wieża drewniana na wale i palisadzie, tak jak brama (#204)
- Okienka z informacją: produkcja surowców i limit armii (#206)
- Zamek w rzucie z góry (#207)
- Onboarding: wybór władcy, imię gracza i nazwa zamku, portret w HUD-zie (#229)
- Zamek i obrona zapisują się na serwerze i wracają po reinstalacji (#233)
- Wojsko: ikony zapasu zbrojowni między przyciskami (#234)
- Wyprawa: wybór z 3 celów, gracze z serwera i zamki-boty (#236)
- Atak na serwerze: blokada celu, łup z capacity ocalałych i tarcze (#237)
- Magazyn: większy limit drewna, kamienia i żywności (#238)
- Atak na gracza z ekranu wyboru celu (#241)
- Ranking PvP: osobne tabele ataku i obrony w epoce gracza (#243)
- Donżon strzela z załogą strzelców, strzelcy na wieży i donżonie sięgają dalej (#244)
- Wojsko: limit armii z produkcji żywności (utrzymanie) (#247)
- Wóz ze Stajni zwiększa łup z ataku (#252)
- Zamek obrońcy odbudowuje się po ataku, a ruina produkuje mniej (#255)
- Fosa sucha, Kopiec, Pole i spichlerz, Studnia, Kamieniołom i Wieża sygnałowa (#256)
- Strzemię przyspiesza konnicę, a technologie kolejnej epoki widać po zbadaniu wymagań (#257)
- Zwiad z Chaty tropicieli i mgła wojny w planie ataku (#258)
- Zwiad na gracza liczy serwer, a plan ataku widzi obronę dopiero po zwiadzie (#259)
- Epoka II: przebudowa Dworu z O1, G1 i A7 oraz budynki wchodzące w nową epokę z poziomu 5 (#261)
- Ranking PvE za zdobyte zamki-boty, osobny od rankingu PvP (#264)
- Obrońca ogląda powtórkę ataku i od razu poprawia obronę (#266)
- Generałowie: Wódz drużyny, Łowczy i Budowniczy kopców dowodzą atakiem albo obroną (#273)
- Perki władcy: 6 perków MVP do wyboru z portretu władcy (#276)
- Dwór zmienia się z epokami i mieści garnizon (#277)
- Surowce: serwer odrzuca nierealne zapasy i sam przenosi łup PvP (#278)
- Zabudowa: serwer odrzuca budynki, których nie dało się zbudować (#279)
- Wynik ataku na gracza nie ginie po zamknięciu gry ani bez sieci (#283)
- Wojsko, badania i towary: serwer odrzuca to, czego nie dało się zdobyć w grze (#285)
- Surowce: serwer pilnuje przyrostu, kosztów i chowania zapasów (#287)
- Życie w zamku: mieszkańcy, straż na murach, łopoczące flagi i pora dnia (#286)
- Fale PvE: nagrodę za wygraną falę daje serwer (#290)
- Samouczek podświetla, co dotknąć, żeby postawić Koszary i wyszkolić 6 żołnierzy (#289)
- Wskaźniki siły armii i obrony na ekranach Wojsko i Obrona (#291)
- Gra jako Dunhold (com.shivetay.dunhold) z podpisanym AAB do Google Play (#295)

### Zmienione

- Organizacja projektu: Godot 4.7, reguły AI, wersjonowanie i CI/CD (#67)
- CI: Bump the actions group with 4 updates (#68)
- Reguły agenta: opisowe nazwy gałęzi, PR-y od agenta, merge tylko przez właściciela (#70)
- Reguły agenta: stałe obserwowanie własnych PR-ów (#73)
- CI: debug APK przy każdym pushu na main (#71)
- Changelog generowany automatycznie ze scalonych PR-ów (#75)
- Zasady bezpieczeństwa danych graczy i review dla agentów (Claude i Cursor) (#197)
- Wersja migracji kopii ataku zgodna z projektem Supabase (#198)
- Wojsko: produkcja cywilnych wytwórców (drwal, drzewcarz…) (#208)
- Domknij krótkie luki wału i palisady do bramy i wieży (#209)
- Routing modeli Claude Code: triage i implementer (#211)
- Seed mapy zamku na serwerze i ten sam teren dla atakującego (#213)
- Mapa repozytorium i README folderów dla agentów (#224)
- Budowa: Anuluj kończy stawianie (#219)
- Bez pętli ścian przy wieży po auto-fill (#220)
- Ostrzał: stój w punkcie i strzelaj, idź tylko bez wroga w zasięgu (#223)
- Wyprawa: zwarta lista, Planuj rozwija, kolejne startuje (#222)
- Wojsko: zapas towarów jednostkowych ze zbrojowni (#216)
- Ikony klas czytelne w planie ataku i obrony (#218)
- Vault: Bugs — znalezione vs naprawione (#227)
- Komenda umocnień: Sprawdź, czerwone luki i Domknij (#215)
- Plan ataku: przeciąganie końca strzałki z donżonu (#221)
- Dachy warsztatów wg kategorii: strzecha, pomost, namiot (#217)
- docs(vault): zasady przejścia epoki (#34) (#246)
- Ranking PvE na projekcie Supabase: migracja z wersją z projektu (#265)
- docs(vault): Balans — koszty z kodu i dwie opcje (#262) (#275)

### Naprawione

- Włącz kompresję ETC2/ASTC wymaganą przy eksporcie na Androida (#69)
- Brama zajmuje 3 kratki i staje nad drogą, w poprzek niej (#82)
- Wał łączy się z palisadą, a luka w linii umocnień daje się wypełnić (#85)
- Napisy na paskach nie chowają się w zaokrąglonych narożnikach ekranu (#86)
- Ekran Wojsko: długie teksty zawijają się zamiast wychodzić poza ekran (#156)
- Ekran Wojsko: braki towarów mieszczą się w dwóch liniach (#162)
- Manewry: zejście z drabiny na wolną kratkę i stan rozkazów w sumie kontrolnej (#178)
- Złamany oddział z posterunku wycofuje się pod donżon (#180)
- Zamki-boty: szczelny pierścień murów i grody na wale (#200)
- Plan ataku: manewry tylko dla jednostek, które je umieją, z listą braków (#202)
- Karta budynku: pełny opis i wymagania następnego poziomu (#203)
- Gra na telefonie łączy się z serwerem (uprawnienie INTERNET) (#205)
- Bitwa: widać zniszczone mury, a odznaki oddziałów nie skaczą (#212)
- Brak błędu po przegranej fali obrony (#231)
- Jednostki nigdy nie wchodzą do wody, rzekę przechodzą tylko mostem (#250)
- Plan ataku: pasek łupu nie zasłania listy manewrów (#253)
- Serwer odrzuca atak armią ponad limit miejsc i utrzymania (#254)

## [0.5.0] - 2026-11-23

### Dodane

- Etap 2: generator terenu 64×64, siatka budowy i kamera z gestami (#72)
- Budynki epoki I: wał, palisada, brama, wieża i chata drwala z 5 poziomami (#76)
- Budynki pękają, tracą blanki i rozsypują się w gruz (#78)
- Zamek produkuje drewno, kamień i żywność, także gdy gra jest w tle (#79)
- Budowa kosztuje surowce, trwa i czeka w kolejce, a Dwór wyznacza poziom zamku (#80)
- Zamek zapisuje się i wraca po zamknięciu gry z nadrobioną budową (#83)
- Budowanie w osobnym trybie pod przyciskiem Buduj, z epoką i rokiem na pasku (#118)
- Każdy gracz dostaje własną, losową mapę zamku na stałe (#138)
- Badania: drzewko 34 technologii z ekranem Badania i premiami do produkcji (#139)
- Towary i łańcuchy produkcji: wytwórcy zamieniają surowce w wyposażenie (#140)
- Wytwórcy epoki I: dziewięć budynków produkujących wyposażenie dla wojska (#142)
- Pole lnu i Rybak: len dla cięciw i żywność z rzeki (#143)
- Stajnia w epoce I: konie dla konnicy (#144)
- Budynki rekrutacji: Koszary, Dom drużyny i Strzelnica (#145)
- Klasy jednostek: 13 jednostek MVP i przewagi klas (#146)
- Rekrutacja do oddziałów: ekran Wojsko z limitem armii, globalnie i z budynku (#147)
- Drzewko badań: powiązania technologii i wyróżnione zbadane (#157)
- Panel budowy z kategoriami, koszt ulepszenia i mniejsze przyciski w kolumnie (#160)
- Mapa: dodatkowe oddalenie do 0,5× (#159)
- Chłop: jednostka epoki I do szkolenia bez badań i towarów (#158)
- Deterministyczna symulacja bitwy: ten sam seed, ten sam wynik (#148)
- Donżon jako cel ataku: Wieża grodowa obok Dworu (#152)
- Jednostki w bitwie: oddziały, cechy jednostek i ikony oddziałów (#153)
- Morale oddziałów: złamane oddziały same się wycofują (#155)
- Ekran Wojsko: opis jednostki z rolą i przewagami (#167)
- Brama na linii wału albo palisady zastępuje odcinki (#168)
- Brakujące surowce w kosztach są na czerwono (#169)
- Samouczek PvE: 5 fal oblężenia pod przyciskiem Oblężenie (#170)
- Efekty bitwy: strzały, pociski z cieniem, pył, ogień i dym (#171)
- Zwiadowca i Dom zwiadowców w epoce II (#172)
- Polegli w fali oblężenia znikają z armii (#173)
- Manewry ataku: oddziały wykonują rozkazy z planu (#175)
- Ekran planowania ataku na zamek-cel (#176)
- Ustawienia obrony: posterunki załogi wokół donżonu (#179)
- Zadania obrony: Obrona odcinka, Patrol i priorytet celów wież (#181)
- Badania wymagają budynku gałęzi (#182)
- Ekran Kolejka: co się buduje i szkoli, w zakładkach (#183)
- Zadania obrony: strzelcy na murach, Wypad konnicy i zadania domyślne (#184)
- Pułapki: Wilczy dół, Kolczatka, Zrzucane kłody, Płonące strzały i Wrząca smoła (#186)
- Badania działają w bitwie, a manewry wymagają swoich technologii (#187)
- Prowadzenie gracza przez 5 fal samouczka (#189)
- Budynki przyklejają się do murów jako przybudówki (#190)
- Żywszy zamek: zbocza, ozdoby, cienie, dym i wąska kolumna przycisków (#191)
- Strażnica z wyprawami PvE i ustawienia pod zębatką (#192)
- 20 zamków-botów do zdobycia z wyborem celu Wyprawy (#193)
- Wynik ataku z gwiazdkami, procentem zniszczeń i łupem (#194)
- Baza PvP w Supabase: schemat z regułami dostępu (#196)
- Anonimowe konto gracza i połączenie z serwerem w tle (#201)
- Wieża drewniana na wale i palisadzie, tak jak brama (#204)
- Okienka z informacją: produkcja surowców i limit armii (#206)
- Zamek w rzucie z góry (#207)
- Onboarding: wybór władcy, imię gracza i nazwa zamku, portret w HUD-zie (#229)
- Zamek i obrona zapisują się na serwerze i wracają po reinstalacji (#233)
- Wojsko: ikony zapasu zbrojowni między przyciskami (#234)
- Wyprawa: wybór z 3 celów, gracze z serwera i zamki-boty (#236)
- Atak na serwerze: blokada celu, łup z capacity ocalałych i tarcze (#237)
- Magazyn: większy limit drewna, kamienia i żywności (#238)
- Atak na gracza z ekranu wyboru celu (#241)
- Ranking PvP: osobne tabele ataku i obrony w epoce gracza (#243)
- Donżon strzela z załogą strzelców, strzelcy na wieży i donżonie sięgają dalej (#244)
- Wojsko: limit armii z produkcji żywności (utrzymanie) (#247)
- Wóz ze Stajni zwiększa łup z ataku (#252)
- Zamek obrońcy odbudowuje się po ataku, a ruina produkuje mniej (#255)
- Fosa sucha, Kopiec, Pole i spichlerz, Studnia, Kamieniołom i Wieża sygnałowa (#256)
- Strzemię przyspiesza konnicę, a technologie kolejnej epoki widać po zbadaniu wymagań (#257)
- Zwiad z Chaty tropicieli i mgła wojny w planie ataku (#258)
- Zwiad na gracza liczy serwer, a plan ataku widzi obronę dopiero po zwiadzie (#259)
- Epoka II: przebudowa Dworu z O1, G1 i A7 oraz budynki wchodzące w nową epokę z poziomu 5 (#261)
- Ranking PvE za zdobyte zamki-boty, osobny od rankingu PvP (#264)
- Obrońca ogląda powtórkę ataku i od razu poprawia obronę (#266)
- Generałowie: Wódz drużyny, Łowczy i Budowniczy kopców dowodzą atakiem albo obroną (#273)
- Perki władcy: 6 perków MVP do wyboru z portretu władcy (#276)
- Dwór zmienia się z epokami i mieści garnizon (#277)
- Surowce: serwer odrzuca nierealne zapasy i sam przenosi łup PvP (#278)
- Zabudowa: serwer odrzuca budynki, których nie dało się zbudować (#279)
- Wynik ataku na gracza nie ginie po zamknięciu gry ani bez sieci (#283)
- Wojsko, badania i towary: serwer odrzuca to, czego nie dało się zdobyć w grze (#285)
- Surowce: serwer pilnuje przyrostu, kosztów i chowania zapasów (#287)
- Życie w zamku: mieszkańcy, straż na murach, łopoczące flagi i pora dnia (#286)
- Fale PvE: nagrodę za wygraną falę daje serwer (#290)
- Samouczek podświetla, co dotknąć, żeby postawić Koszary i wyszkolić 6 żołnierzy (#289)
- Wskaźniki siły armii i obrony na ekranach Wojsko i Obrona (#291)

### Zmienione

- Organizacja projektu: Godot 4.7, reguły AI, wersjonowanie i CI/CD (#67)
- CI: Bump the actions group with 4 updates (#68)
- Reguły agenta: opisowe nazwy gałęzi, PR-y od agenta, merge tylko przez właściciela (#70)
- Reguły agenta: stałe obserwowanie własnych PR-ów (#73)
- CI: debug APK przy każdym pushu na main (#71)
- Changelog generowany automatycznie ze scalonych PR-ów (#75)
- Zasady bezpieczeństwa danych graczy i review dla agentów (Claude i Cursor) (#197)
- Wersja migracji kopii ataku zgodna z projektem Supabase (#198)
- Wojsko: produkcja cywilnych wytwórców (drwal, drzewcarz…) (#208)
- Domknij krótkie luki wału i palisady do bramy i wieży (#209)
- Routing modeli Claude Code: triage i implementer (#211)
- Seed mapy zamku na serwerze i ten sam teren dla atakującego (#213)
- Mapa repozytorium i README folderów dla agentów (#224)
- Budowa: Anuluj kończy stawianie (#219)
- Bez pętli ścian przy wieży po auto-fill (#220)
- Ostrzał: stój w punkcie i strzelaj, idź tylko bez wroga w zasięgu (#223)
- Wyprawa: zwarta lista, Planuj rozwija, kolejne startuje (#222)
- Wojsko: zapas towarów jednostkowych ze zbrojowni (#216)
- Ikony klas czytelne w planie ataku i obrony (#218)
- Vault: Bugs — znalezione vs naprawione (#227)
- Komenda umocnień: Sprawdź, czerwone luki i Domknij (#215)
- Plan ataku: przeciąganie końca strzałki z donżonu (#221)
- Dachy warsztatów wg kategorii: strzecha, pomost, namiot (#217)
- docs(vault): zasady przejścia epoki (#34) (#246)
- Ranking PvE na projekcie Supabase: migracja z wersją z projektu (#265)
- docs(vault): Balans — koszty z kodu i dwie opcje (#262) (#275)

### Naprawione

- Włącz kompresję ETC2/ASTC wymaganą przy eksporcie na Androida (#69)
- Brama zajmuje 3 kratki i staje nad drogą, w poprzek niej (#82)
- Wał łączy się z palisadą, a luka w linii umocnień daje się wypełnić (#85)
- Napisy na paskach nie chowają się w zaokrąglonych narożnikach ekranu (#86)
- Ekran Wojsko: długie teksty zawijają się zamiast wychodzić poza ekran (#156)
- Ekran Wojsko: braki towarów mieszczą się w dwóch liniach (#162)
- Manewry: zejście z drabiny na wolną kratkę i stan rozkazów w sumie kontrolnej (#178)
- Złamany oddział z posterunku wycofuje się pod donżon (#180)
- Zamki-boty: szczelny pierścień murów i grody na wale (#200)
- Plan ataku: manewry tylko dla jednostek, które je umieją, z listą braków (#202)
- Karta budynku: pełny opis i wymagania następnego poziomu (#203)
- Gra na telefonie łączy się z serwerem (uprawnienie INTERNET) (#205)
- Bitwa: widać zniszczone mury, a odznaki oddziałów nie skaczą (#212)
- Brak błędu po przegranej fali obrony (#231)
- Jednostki nigdy nie wchodzą do wody, rzekę przechodzą tylko mostem (#250)
- Plan ataku: pasek łupu nie zasłania listy manewrów (#253)
- Serwer odrzuca atak armią ponad limit miejsc i utrzymania (#254)

## [0.4.0] - 2026-11-17

### Dodane

- Etap 2: generator terenu 64×64, siatka budowy i kamera z gestami (#72)
- Budynki epoki I: wał, palisada, brama, wieża i chata drwala z 5 poziomami (#76)
- Budynki pękają, tracą blanki i rozsypują się w gruz (#78)
- Zamek produkuje drewno, kamień i żywność, także gdy gra jest w tle (#79)
- Budowa kosztuje surowce, trwa i czeka w kolejce, a Dwór wyznacza poziom zamku (#80)
- Zamek zapisuje się i wraca po zamknięciu gry z nadrobioną budową (#83)
- Budowanie w osobnym trybie pod przyciskiem Buduj, z epoką i rokiem na pasku (#118)
- Każdy gracz dostaje własną, losową mapę zamku na stałe (#138)
- Badania: drzewko 34 technologii z ekranem Badania i premiami do produkcji (#139)
- Towary i łańcuchy produkcji: wytwórcy zamieniają surowce w wyposażenie (#140)
- Wytwórcy epoki I: dziewięć budynków produkujących wyposażenie dla wojska (#142)
- Pole lnu i Rybak: len dla cięciw i żywność z rzeki (#143)
- Stajnia w epoce I: konie dla konnicy (#144)
- Budynki rekrutacji: Koszary, Dom drużyny i Strzelnica (#145)
- Klasy jednostek: 13 jednostek MVP i przewagi klas (#146)
- Rekrutacja do oddziałów: ekran Wojsko z limitem armii, globalnie i z budynku (#147)
- Drzewko badań: powiązania technologii i wyróżnione zbadane (#157)
- Panel budowy z kategoriami, koszt ulepszenia i mniejsze przyciski w kolumnie (#160)
- Mapa: dodatkowe oddalenie do 0,5× (#159)
- Chłop: jednostka epoki I do szkolenia bez badań i towarów (#158)
- Deterministyczna symulacja bitwy: ten sam seed, ten sam wynik (#148)
- Donżon jako cel ataku: Wieża grodowa obok Dworu (#152)
- Jednostki w bitwie: oddziały, cechy jednostek i ikony oddziałów (#153)
- Morale oddziałów: złamane oddziały same się wycofują (#155)
- Ekran Wojsko: opis jednostki z rolą i przewagami (#167)
- Brama na linii wału albo palisady zastępuje odcinki (#168)
- Brakujące surowce w kosztach są na czerwono (#169)
- Samouczek PvE: 5 fal oblężenia pod przyciskiem Oblężenie (#170)
- Efekty bitwy: strzały, pociski z cieniem, pył, ogień i dym (#171)
- Zwiadowca i Dom zwiadowców w epoce II (#172)
- Polegli w fali oblężenia znikają z armii (#173)
- Manewry ataku: oddziały wykonują rozkazy z planu (#175)
- Ekran planowania ataku na zamek-cel (#176)
- Ustawienia obrony: posterunki załogi wokół donżonu (#179)
- Zadania obrony: Obrona odcinka, Patrol i priorytet celów wież (#181)
- Badania wymagają budynku gałęzi (#182)
- Ekran Kolejka: co się buduje i szkoli, w zakładkach (#183)
- Zadania obrony: strzelcy na murach, Wypad konnicy i zadania domyślne (#184)
- Pułapki: Wilczy dół, Kolczatka, Zrzucane kłody, Płonące strzały i Wrząca smoła (#186)
- Badania działają w bitwie, a manewry wymagają swoich technologii (#187)
- Prowadzenie gracza przez 5 fal samouczka (#189)
- Budynki przyklejają się do murów jako przybudówki (#190)
- Żywszy zamek: zbocza, ozdoby, cienie, dym i wąska kolumna przycisków (#191)
- Strażnica z wyprawami PvE i ustawienia pod zębatką (#192)
- 20 zamków-botów do zdobycia z wyborem celu Wyprawy (#193)
- Wynik ataku z gwiazdkami, procentem zniszczeń i łupem (#194)

### Zmienione

- Organizacja projektu: Godot 4.7, reguły AI, wersjonowanie i CI/CD (#67)
- CI: Bump the actions group with 4 updates (#68)
- Reguły agenta: opisowe nazwy gałęzi, PR-y od agenta, merge tylko przez właściciela (#70)
- Reguły agenta: stałe obserwowanie własnych PR-ów (#73)
- CI: debug APK przy każdym pushu na main (#71)
- Changelog generowany automatycznie ze scalonych PR-ów (#75)

### Naprawione

- Włącz kompresję ETC2/ASTC wymaganą przy eksporcie na Androida (#69)
- Brama zajmuje 3 kratki i staje nad drogą, w poprzek niej (#82)
- Wał łączy się z palisadą, a luka w linii umocnień daje się wypełnić (#85)
- Napisy na paskach nie chowają się w zaokrąglonych narożnikach ekranu (#86)
- Ekran Wojsko: długie teksty zawijają się zamiast wychodzić poza ekran (#156)
- Ekran Wojsko: braki towarów mieszczą się w dwóch liniach (#162)
- Manewry: zejście z drabiny na wolną kratkę i stan rozkazów w sumie kontrolnej (#178)
- Złamany oddział z posterunku wycofuje się pod donżon (#180)

## [0.3.0] - 2026-11-16

### Dodane

- Etap 2: generator terenu 64×64, siatka budowy i kamera z gestami (#72)
- Budynki epoki I: wał, palisada, brama, wieża i chata drwala z 5 poziomami (#76)
- Budynki pękają, tracą blanki i rozsypują się w gruz (#78)
- Zamek produkuje drewno, kamień i żywność, także gdy gra jest w tle (#79)
- Budowa kosztuje surowce, trwa i czeka w kolejce, a Dwór wyznacza poziom zamku (#80)
- Zamek zapisuje się i wraca po zamknięciu gry z nadrobioną budową (#83)
- Budowanie w osobnym trybie pod przyciskiem Buduj, z epoką i rokiem na pasku (#118)
- Każdy gracz dostaje własną, losową mapę zamku na stałe (#138)
- Badania: drzewko 34 technologii z ekranem Badania i premiami do produkcji (#139)
- Towary i łańcuchy produkcji: wytwórcy zamieniają surowce w wyposażenie (#140)
- Wytwórcy epoki I: dziewięć budynków produkujących wyposażenie dla wojska (#142)
- Pole lnu i Rybak: len dla cięciw i żywność z rzeki (#143)
- Stajnia w epoce I: konie dla konnicy (#144)
- Budynki rekrutacji: Koszary, Dom drużyny i Strzelnica (#145)
- Klasy jednostek: 13 jednostek MVP i przewagi klas (#146)
- Rekrutacja do oddziałów: ekran Wojsko z limitem armii, globalnie i z budynku (#147)
- Drzewko badań: powiązania technologii i wyróżnione zbadane (#157)
- Panel budowy z kategoriami, koszt ulepszenia i mniejsze przyciski w kolumnie (#160)
- Mapa: dodatkowe oddalenie do 0,5× (#159)
- Chłop: jednostka epoki I do szkolenia bez badań i towarów (#158)

### Zmienione

- Organizacja projektu: Godot 4.7, reguły AI, wersjonowanie i CI/CD (#67)
- CI: Bump the actions group with 4 updates (#68)
- Reguły agenta: opisowe nazwy gałęzi, PR-y od agenta, merge tylko przez właściciela (#70)
- Reguły agenta: stałe obserwowanie własnych PR-ów (#73)
- CI: debug APK przy każdym pushu na main (#71)
- Changelog generowany automatycznie ze scalonych PR-ów (#75)

### Naprawione

- Włącz kompresję ETC2/ASTC wymaganą przy eksporcie na Androida (#69)
- Brama zajmuje 3 kratki i staje nad drogą, w poprzek niej (#82)
- Wał łączy się z palisadą, a luka w linii umocnień daje się wypełnić (#85)
- Napisy na paskach nie chowają się w zaokrąglonych narożnikach ekranu (#86)
- Ekran Wojsko: długie teksty zawijają się zamiast wychodzić poza ekran (#156)

## [0.2.0] - 2026-11-13

### Dodane

- Etap 2: generator terenu 64×64, siatka budowy i kamera z gestami (#72)
- Budynki epoki I: wał, palisada, brama, wieża i chata drwala z 5 poziomami (#76)
- Budynki pękają, tracą blanki i rozsypują się w gruz (#78)
- Zamek produkuje drewno, kamień i żywność, także gdy gra jest w tle (#79)
- Budowa kosztuje surowce, trwa i czeka w kolejce, a Dwór wyznacza poziom zamku (#80)
- Zamek zapisuje się i wraca po zamknięciu gry z nadrobioną budową (#83)

### Zmienione

- Organizacja projektu: Godot 4.7, reguły AI, wersjonowanie i CI/CD (#67)
- CI: Bump the actions group with 4 updates (#68)
- Reguły agenta: opisowe nazwy gałęzi, PR-y od agenta, merge tylko przez właściciela (#70)
- Reguły agenta: stałe obserwowanie własnych PR-ów (#73)
- CI: debug APK przy każdym pushu na main (#71)
- Changelog generowany automatycznie ze scalonych PR-ów (#75)

### Naprawione

- Włącz kompresję ETC2/ASTC wymaganą przy eksporcie na Androida (#69)
- Brama zajmuje 3 kratki i staje nad drogą, w poprzek niej (#82)

## [0.1.0] - 2026-11-13

### Dodane

- Etap 2: generator terenu 64×64, siatka budowy i kamera z gestami (#72)
- Budynki epoki I: wał, palisada, brama, wieża i chata drwala z 5 poziomami (#76)

### Zmienione

- Organizacja projektu: Godot 4.7, reguły AI, wersjonowanie i CI/CD (#67)
- CI: Bump the actions group with 4 updates (#68)
- Reguły agenta: opisowe nazwy gałęzi, PR-y od agenta, merge tylko przez właściciela (#70)
- Reguły agenta: stałe obserwowanie własnych PR-ów (#73)
- CI: debug APK przy każdym pushu na main (#71)
- Changelog generowany automatycznie ze scalonych PR-ów (#75)

### Naprawione

- Włącz kompresję ETC2/ASTC wymaganą przy eksporcie na Androida (#69)

## [0.0.1] - 2026-11-13

### Dodane

- Etap 1: projekt Godot, viewport 320×180 ze skalowaniem całkowitym, orientacja pozioma, emulacja dotyku myszą.
- Scena testowa z proceduralnym terenem, ścieżką, palisadą i dwiema chatami (grafika rysowana kodem).
- Paleta epoki I (Gród) i deterministyczny `hash2()` do rysowania pikseli.
- Preset eksportu „Android (debug APK)” (arm64-v8a).
- Reguły pracy z AI (`CLAUDE.md`) i 15 skilli Godota w `.claude/skills/`.
- System wersji: `CHANGELOG.md` i `tools/version.py` (zgodność wersji w projekcie, presecie i changelogu).
- Testy headless: `tests/check_compile.gd` i `tests/run_tests.gd` z testami determinizmu grafiki.
- GitHub Actions: CI (testy przy każdym pushu i PR) oraz wydanie (debug APK i GitHub Release po tagu `v*`).
- Etap 2: teren 64×64 kratki generowany z seeda (wzgórze, rzeka, ścieżki z mostem), rysowany raz do jednej tekstury.
- Siatka budowy: tap na wolnej trawie stawia chatę 2×2, tap na chacie ją usuwa; niedozwolone miejsce świeci na czerwono.
- Kamera: przeciąganie, szczypanie i kółko myszy (zoom 1×/2×/4×), granice mapy, pozycja w całych pikselach.
- Testy generatora terenu, siatki budowy i kamery (determinizm seeda, walidacja miejsca, granice widoku).
- Każdy push na `main` buduje testowy debug APK jako artefakt workflow „Wydanie” (bez GitHub Release).
- Reguła w `CLAUDE.md`: gałęzie tylko z opisowymi nazwami (`<typ>/<opis>`), merge do `main` robi właściciel, a PR-y agent otwiera sam.
- Reguła w `CLAUDE.md`: agent obserwuje swoje PR-y i sam poprawia uwagi z review oraz błędy CI.

### Zmienione

- Godot 4.5 → 4.7 (sprawdzone na 4.7.2).
- Scena startowa pokazuje widok zamku z etapu 2 zamiast statycznej sceny testowej z etapu 1.
- `tools/version.py bump` przy pierwszym wydaniu pozwala opublikować bieżącą wersję bez podbijania numeru.

### Naprawione

- Eksport na Androida: włączona kompresja tekstur ETC2/ASTC, której wymaga Godot przy eksporcie APK.
