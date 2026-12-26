# Klasy jednostek i łańcuchy produkcji

Nazwy budynków, jednostek i technologii według [[ADR/0117-staropolskie-nazwy-i-marka-dunholm|ADR 0117]] (#400).

Każda epoka ma jednostki w 5 klasach bojowych: **lekka**, **ciężka**, **strzelecka**, **szybka** (konnica) i **specjalna**. Inżynieria i artyleria zostają osobnymi typami ([[Jednostki]]). Jednostki z wcześniejszych epok zostają dostępne, ale każda epoka dokłada co najmniej jedną własną jednostkę w każdej klasie.

Rekrutacja wymaga dwóch rzeczy: **budynku rekrutacji swojej klasy** (Kwatery, Dwór drużyny, Plac łuczniczy, Masztalnia albo budynek jednostki specjalnej) i **towarów** z budynków produkcyjnych. Bez towaru jednostki nie da się wyszkolić.

## Metal w epokach

Epoki I–II opierają się na drewnie, skórze, kości i kamieniu. Od epoki III żelazo staje się głównym kosztem ciężkich jednostek i rośnie z każdą epoką.

| Epoki | Metal | Z czego robi się wyposażenie |
| --- | --- | --- |
| I–II | brak | skóra (pancerze, tarcze, siodła), drewno (łuki, drzewca, tarcze), kość i krzemień (groty) |
| III | żelazo z Kopalni rudy: główny koszt ciężkich (2–3 szt.) | kolczugi i zbroje płytowe, halabardy, kusze, groty bełtów; lekkie dalej głównie ze skóry i drewna |
| IV | więcej żelaza (3–5 szt. na ciężką jednostkę) | napierśniki, piki, broń palna |
| V–VI | dużo żelaza (Odlewnia dział podwaja wydobycie) | kirysy, muszkiety, karabiny, działa |

## Klasy

| Klasa | Rola w bitwie | Silna przeciw | Słaba przeciw | Typowy towar (I–II → III+) |
| --- | --- | --- | --- | --- |
| Lekka | tania, szybka piechota, zajmuje mury i zasypuje luki | strzelcom w zwarciu | ciężkiej, konnicy | broń od Drzewcarza → broń z Kuźni |
| Ciężka | trzyma linię, osłania innych, szturm na bramę | lekkiej, konnicy (drzewcowe) | strzelcom z bronią palną, artylerii | zbroje skórzane i tarcze (Skórnik) → od III żelazne pancerze (Płatnerz) |
| Strzelecka | ostrzał z dystansu, obrona murów | lekkiej, ciężkiej bez tarcz | szybkiej | łuki i strzały z kościanymi grotami → kusze, broń palna, proch |
| Szybka | szarża, flanki, pościg za strzelcami i artylerią | strzelcom, artylerii | ciężkiej z drzewcami | koń (Masztalnia) + siodło (Rymarz) → + żelazna zbroja |
| Specjalna | zwiad, ogień, leczenie, morale, precyzyjne cele | zależnie od jednostki | zależnie od jednostki | własny surowiec, patrz niżej |

## Jednostki według epok i klas

Pogrubione = nowa jednostka. Statystyki nowych jednostek są w [[Jednostki]].

| Epoka | Lekka | Ciężka | Strzelecka | Szybka | Specjalna |
| --- | --- | --- | --- | --- | --- |
| I. Gród | Topornik, Oszczepnik | Tarczownik | Łucznik, Procarz | Jeździec (przeniesiony z II) | Żagwiarz, Tropiciel |
| II. Drewniano-ziemny | Włócznik | **Drużynnik** | **Strzelec z łukiem refleksyjnym** | Kopijnik | Zwiadowca |
| III. Kamienny | **Puklerznik** | Pawężnik, Halabardnik | Kusznik | **Rycerz** | **Cyrulik** |
| IV. Późnogotycki | **Drab** | Pikinier | Hakownik | **Strzelec konny** | **Ogniomistrz** |
| V. Bastionowy | **Hajduk** | **Gwardzista z partyzaną** | Muszkieter | Husarz, Rajtar, Dragon | **Strzelec wyborowy** |
| VI. Napoleoński | Woltyżer | Grenadier | Fizylier | Ułan, Kirasjer | **Dobosz** |

## Jednostki specjalne i ich surowce

| Jednostka | Epoka | Wymaga | Skąd |
| --- | --- | --- | --- |
| Żagwiarz | I | smoła, pochodnie | Smolarnia |
| Tropiciel | I | skóry (płaszcz, buty), prowiant | Chata łowczego, Pole i spichlerz |
| Zwiadowca | II | koń, siodło | Masztalnia, Rymarz |
| Cyrulik | III | 2 zioła i opatrunek | Zielarnia (#470, [[ADR/0190-cyrulik-i-zielarnia-leczenie-w-bitwie\|ADR 0190]]); szkoli go Kaplica od poziomu 6 |
| Ogniomistrz | IV | proch, smoła | Prochownia, Smolarnia |
| Strzelec wyborowy | V | gwintówka (żelazo), kule, proch | Puszkarz (szkoli go i robi gwintówki, #964), Grotnik, Prochownia |
| Dobosz | VI | bęben (skóra + drewno) | Rymarz |
| Taran (inżynieria) | II | drewno, mokre skóry na dach (chronią przed ogniem), lina | Skórnik, Powroźnik ([[ADR/0101-powroznik-i-lina\|ADR 0101]]) |

## Budynki według klas

Każda klasa ma własny budynek rekrutacji i własny łańcuch produkcji. Kowal (Kuźnia) robi tylko broń z metalu; pancerze skórzane, łuki, strzały i siodła mają osobnych wytwórców.

| Klasa | Rekrutacja | Wyposażenie w epokach I–II | Wyposażenie od epoki III |
| --- | --- | --- | --- |
| Lekka | Kwatery (od I) | Drzewcarz: włócznie, oszczepy, topory z kamiennymi głowicami | Kuźnia: miecze, topory, broń drzewcowa z żelazem |
| Ciężka | Dwór drużyny (od I) | Garbarnia → Skórnik: zbroje skórzane, przeszywanice, tarcze | Płatnerz: kolczugi, zbroje płytowe, kirysy |
| Strzelecka | Plac łuczniczy (od I), także broń palna ([[ADR/0213-rezygnacja-z-arsenalu\|ADR 0213]]) | Cięciwiarz (cięciwy) → Łukmistrz (łuki) + Grotnik (strzały) | Warsztat samostrzałów (III), Puszkarz + Prochownia (IV+), Grotnik robi bełty i kule |
| Szybka | Masztalnia (od I) | Masztalnia (konie) + Rymarz (siodła, uprząż) | + Płatnerz dla ciężkiej konnicy, Puszkarz dla rajtarów i dragonów |
| Specjalna | własny budynek każdej jednostki | Żagwiarz: Smolarnia; Tropiciel: osobny budynek zwiadu (nie Wieża ogniowa, decyzja z 20.11.2026); Zwiadowca: Dom zwiadowców | Cyrulik: Kaplica + Zielarnia; Ogniomistrz: Prochownia; Strzelec wyborowy: Puszkarz (#964); Dobosz: Sztab (#1086, [[ADR/0231-sztab-szkoli-dobosza-i-bada-specjalne\|ADR 0231]]) |

## Budynki produkcyjne i towary

| Budynek | Epoka | Towar | Z czego | Potrzebny dla |
| --- | --- | --- | --- | --- |
| Chata łowczego (myśliwy) | I | surowe skóry, kość, ścięgna, pióra (+ trochę żywności) | las wokół zamku | Garbarnia, Grotnik (groty, lotki), Cięciwiarz, Tropiciel |
| Garbarnia | I | wyprawiona skóra | surowe skóry | Skórnik, Rymarz, Łukmistrz (od poz. 3) |
| Skórnik | I | zbroje skórzane, przeszywanice, tarcze obite skórą, mokre skóry na Taran | skóra + drewno | ciężkie I–II (Tarczownik, Drużynnik), Pawężnik, Taran |
| Drzewcarz | I | włócznie, oszczepy, kopie, topory z kamiennymi głowicami | drewno + kamień | lekkie I–II (Topornik, Oszczepnik, Włócznik), Kopijnik |
| Cięciwiarz | I | cięciwy | ścięgna z Chaty łowczego albo len z Pola lnu | Łukmistrz, od III Warsztat samostrzałów |
| Powroźnik | II | lina (#819, [[ADR/0101-powroznik-i-lina\|ADR 0101]]) | 3 lnu z Pola lnu → 1 lina | Taran (1), Perriera (2) |
| Łukmistrz (wytwórca łuków) | I | łuki; od poz. 3 łuki refleksyjne | drewno + cięciwa (+ skóra od poz. 3) | Łucznik, Strzelec z łukiem refleksyjnym |
| Grotnik (wytwórca strzał) | I | strzały z grotami z kości i krzemienia i lotkami z piór; od III żelazne groty i bełty (od poziomu 11, #465); od IV kule (od poziomu 16, #621) | drewno + kość/kamień; od III żelazo | strzelcy; zapas strzał dla wież w obronie |
| Rymarz | I | siodła, uprząż, bębny | skóra + drewno | wszyscy z klasy szybkiej, Zwiadowca, Dobosz |
| Smolarnia | I | smoła | drewno | Żagwiarz, Ogniomistrz, pułapki |
| Masztalnia | I | konie | żywność | klasa szybka, Zwiadowca, Artyleria konna |
| Mielerz | III | węgiel drzewny | drewno | Kopalnia rudy, Kuźnia, Prochownia |
| Kopalnia rudy | III | żelazo | kamień + węgiel drzewny | Kuźnia, Płatnerz, Warsztat samostrzałów, Grotnik; od IV Puszkarz |
| Kuźnia (kowal) | III | broń z żelaza: od III miecze i halabardy (#463), od IV topory żelazne, piki i puklerze żelazne (od poziomu 16, #621, #534), od V partyzany (od poziomu 21, #962) | żelazo + drewno | lekkie od III (Puklerznik, Drab, Hajduk), Halabardnik, Pikinier, Gwardzista, Warsztat samostrzałów |
| Płatnerz | III | kolczugi, zbroje płytowe; od IV napierśniki (od poziomu 16, #621); od V kirysy (od poziomu 21, #962) | żelazo + skóra (bez złota, [[ADR/0033-wytworcy-nie-zuzywaja-zlota|ADR 0033]]) | ciężkie od III: Halabardnik, Pikinier, Gwardzista, Grenadier; ciężka konnica: Rycerz, Husarz, Kirasjer |
| Warsztat samostrzałów | III | kusze (#465, A8) | drewno + żelazo + cięciwa | Kusznik, Strzelec konny |
| Zielarnia | III | zioła, opatrunki | 2 żywności → zioła; 2 lnu → opatrunek, bez złota (#470, [[ADR/0190-cyrulik-i-zielarnia-leczenie-w-bitwie\|ADR 0190]]) | Cyrulik |
| Prochownia | IV | proch; od VI granaty (od poziomu 26, #1087, [[ADR/0179-piechota-epoki-vi-bagnet-szyk-granaty\|ADR 0179]]) | 1 węgiel drzewny + 2 saletry → 1 proch (#643), 1 żelazo + 1 proch → 1 granat, bez złota (#616, [[ADR/0077-prochownia-i-ogniomistrz|ADR 0077]]) | broń palna, artyleria IV+, Ogniomistrz, Grenadier |
| Saletrzarnia | IV | saletra | 2 żywności + 1 drewno → 1 saletra, bez złota (#643, [[ADR/0183-saletra-i-saletrzarnia-w-dwoch-krokach\|ADR 0183]]) | Prochownia |
| Puszkarz | IV | broń palna ręczna: od IV hakownice (#620), od V muszkiety (od poziomu 21, 3 żelaza i drewno, #963) i gwintówki (od poziomu 21, 4 żelaza i drewno, #964), pistolety (od poziomu 21, 2 żelaza i drewno, #965), od VI karabiny (od poziomu 26, 4 żelaza i drewno, #1087) | żelazo + drewno | Hakownik, Muszkieter, Hajduk, Rajtar, Dragon, Strzelec wyborowy, Fizylier, Woltyżer |
| Odlewnia dział | V | podwaja wydobycie żelaza (od #960: 2 żelaza z cyklu Kopalni rudy, jedna na zamek, [[ADR/0130-odlewnia-podwaja-zelazo|ADR 0130]]); działa później | przy działach: żelazo + kamień + złoto (złoto do zmiany przy tickecie, [[ADR/0033-wytworcy-nie-zuzywaja-zlota|ADR 0033]]) | artyleria V–VI |

## Zasady

- Wytwórcy nie zużywają ani nie dają złota ([[ADR/0033-wytworcy-nie-zuzywaja-zlota|ADR 0033]]). Złoto zostaje walutą czasu i wygody.

- Ewolucja ([[ADR/0038-ewolucja-jednostek-zastepuje-starsza-w-rekrutacji|ADR 0038]], #466): następca staje na liście za starszą jednostką (Tarczownik → Pawężnik po A8, Drużynnik → Halabardnik po A23), a starszą da się dalej szkolić ([[ADR/0062-starsze-jednostki-nadal-do-szkolenia|ADR 0062]], #663). Pawężnik = 20 żywności + tarcza + kolczuga, Halabardnik = 20 żywności + halabarda + kolczuga (liczby tymczasowe). Wytyczne kolejnych ścieżek: #519.
- Rycerz ([[ADR/0091-rycerz-konny-ewolucja-kopijnika|ADR 0091]], #469): Kopijnik → Rycerz po A51; Kopijnik zostaje do szkolenia. Rycerz = 25 żywności + koń + siodło + zbroja płytowa + kopia + miecz (4 żelaza), utrzymanie 2/h, szarża ×2 jak Kopijnik. Liczby tymczasowe. Powrót konia do magazynu: #795.
- Epoka IV ([[ADR/0075-drab-ewolucja-topornika|ADR 0075]], #623): Topornik → Drab po A52; Topornik zostaje do szkolenia. Drab = 10 żywności + topór żelazny (1 żelazo). Liczby tymczasowe.
- Strzelec konny ([[ADR/0198-strzelec-konny-strzal-w-ruchu|ADR 0198]], #624): nowa jednostka Masztalni po A53, nie ewolucja. Strzelec konny = 20 żywności + koń + siodło + kusza + 10 bełtów, utrzymanie 4/h. Liczby tymczasowe.
- Husarz ([[ADR/0204-husarz-szarza-lamie-szyk-pik|ADR 0204]], #1254): Rycerz → Husarz po A26; Rycerz zostaje do szkolenia. Husarz = 25 żywności + koń + siodło + napierśnik + kopia + miecz, utrzymanie 6/h, udźwig 15. Szarża ×2, której Pikinier nie łamie. Liczby tymczasowe.
- Rajtar ([[ADR/0205-rajtar-karakol-ewolucja-strzelca-konnego|ADR 0205]], #965): Strzelec konny → Rajtar po A27; Strzelec konny zostaje do szkolenia. Rajtar = 22 żywności + koń + siodło + 2 pistolety + 10 kul + 2 prochu, utrzymanie 4/h, udźwig 10. Karakol: po strzale odjeżdża o 2 kratki. Liczby tymczasowe.
- Dragon ([[ADR/0206-dragon-zsiada-przy-pierwszym-strzale|ADR 0206]], #1255): osobna jednostka Stajni po A27. 22 żywności + koń + siodło + muszkiet + 10 kul + 2 prochu, utrzymanie 4/h, udźwig 10. Przy pierwszym strzale zsiada na stałe: szybkość 2, drzewce nie biją go ×2. Liczby tymczasowe.
- Jazda epoki VI ([[ADR/0229-jazda-epoki-vi-ulan-i-kirasjer|ADR 0229]], #1088): Husarz → Kirasjer po A28; Husarz zostaje do szkolenia, a Ułan to osobna jednostka Stajni. Ułan = 22 żywności + koń + siodło + kopia + miecz, utrzymanie 4/h, udźwig 10. Kirasjer = 25 żywności + koń + siodło + kirys + miecz, utrzymanie 6/h, udźwig 15. Szkolenie po 100 s. Liczby tymczasowe.
- Dobosz ([[ADR/0230-dobosz-aura-bebna-i-przydzial-do-oddzialu|ADR 0230]], #1091): Sztab ([[ADR/0231-sztab-szkoli-dobosza-i-bada-specjalne|ADR 0231]]), epoka VI, po A59. 15 żywności + bęben, utrzymanie 2/h, udźwig 5, szkolenie 100 s. Bęben = 2 skóry + 2 drewna, Rymarz od poziomu 26, 2/h. Na Składzie wyprawy idzie przy wskazanym oddziale, poza limitem oddziałów fali; tak samo Drabiniarz, Cyrulik, Cieśla, Kopacz i Kot ([[ADR/0234-pomocnicy-oddzialow|ADR 0234]]). Liczby tymczasowe.
- Inżynieria epoki VI ([[ADR/0235-minier-i-pontonier-mina-i-most|ADR 0235]], #1090): Minier po A33 i Pontonier po A34, oba ze Sztabu, szkolenie 100 s, utrzymanie 2/h. Minier = 20 żywności + 5 żelaza + 10 prochu, udźwig 0. Pontonier = 20 żywności + 40 drewna + 2 liny, udźwig 5; na Składzie wyprawy pomocnik przy ludziach i machinach, poza Wozem. Liczby tymczasowe.
- Epoka IV ([[ADR/0072-pikinier-i-hakownik-ewolucje-epoki-iv|ADR 0072]], #622): Halabardnik → Pikinier po A24, Kusznik → Hakownik po A55; starsi zostają do szkolenia. Pikinier = 20 żywności + pika + napierśnik (3 żelaza), Hakownik = 15 żywności + hakownica + 10 kul (3 żelaza) + 2 prochu (od #616, [[ADR/0077-prochownia-i-ogniomistrz|ADR 0077]]). Liczby tymczasowe.
- Zaopatrzenie armii ([[ADR/0243-zaopatrzenie-armii-z-nadwyzek|ADR 0243]], #1376): od epoki II wyszkolone wojsko zużywa co dobę nadwyżki towarów, z których powstało (ponad 300 sztuk, bez koni). Zaopatrzona armia szkoli się o 10% szybciej.
- Ogniomistrz ([[ADR/0077-prochownia-i-ogniomistrz|ADR 0077]], #625) = 15 żywności + 2 prochu + 2 smoły, utrzymanie 1/h, udźwig 5, szkolenie 60 s, A54, Prochownia. Tylko do ataku; garnek bije obszar 3×3, ×2 przeciw drewnu i podpala drewno. Liczby tymczasowe.
- Kusznik ([[ADR/0041-kusznik-i-ewolucja-lucznika|ADR 0041]], #467) = 15 żywności + kusza + 10 bełtów (2 żelaza pośrednio, liczby tymczasowe), utrzymanie 2/h. Łucznik → Strzelec z łukiem refleksyjnym po A47; Kusznik to osobny kafelek, a Łucznik zostaje do szkolenia, więc Plac łuczniczy w epoce III ma 3 kafelki ([[ADR/0062-starsze-jednostki-nadal-do-szkolenia|ADR 0062]]).
- Puklerznik ([[ADR/0044-puklerznik-lekka-epoki-iii|ADR 0044]], #468) = 15 żywności + miecz z Kuźni + tarcza od Skórnika (1 żelazo pośrednio, liczby tymczasowe), utrzymanie 1/h, A50, Kwatery. Nowy kafelek bez ewolucji. Metalowy puklerz z Kuźni w późniejszej epoce: #534.
- Towar trafia do magazynu zbrojowni (limit jak przy surowcach). Rekrutacja zużywa towar, np. Łucznik = 10 żywności + 1 łuk + 20 strzał, Tarczownik = 10 żywności + 1 tarcza + 1 skórzany pancerz.
- Poziom budynku produkcyjnego przyspiesza produkcję i odblokowuje lepszy towar (np. Łukmistrz 3 → łuk refleksyjny).
- Wytwórca z kilkoma wyrobami robi je naraz, każdy w pełnym tempie. Gracz może skupić produkcję w Statystykach Dworu (zakładka Produkcja): waga 0–4 każdego wyrobu dzieli moc budynku, więc więcej jednego to mniej pozostałych, a cała moc na jednym wyrobie daje go tyle razy więcej, ile wyrobów robi budynek. Serwer pilnuje mocy całego budynku ([[ADR/0147-skupienie-produkcji-przelewa-moc-budynku|ADR 0147]], #981). Ta sama zakładka podpowiada, od którego poziomu budynku dojdą nowe wyroby: decyduje poziom budynku, nie epoka zamku.
- Wieże i strzelcy w obronie zużywają zapas strzał. Pusty magazyn strzał = obrońcy strzelają o 50% wolniej. To daje atakującemu cel dla Żagwiarza i Sabotażu.
- Konie ze Masztalni wracają do magazynu, jeśli jeździec przeżyje bitwę.
- Serwer liczy zużycie towarów przy rekrutacji, pułapkach i u wytwórców: zapis z jednostką bez towarów albo z bronią bez żelaza jest odrzucany ([[ADR/0035-serwer-liczy-dolna-granice-zuzycia-towarow|ADR 0035]]).
- Liczby (koszty, tempo produkcji, limity) to decyzje balansowe; klient i serwer trzymają te same tablice. Stan z kodu: [[Balans]] (#262 / #384 zamknięte; jednostki bez zmian w pierwszej passie).

## Zmiany względem wcześniejszych notatek

- Jeździec i Masztalnia przechodzą z epoki II do I, żeby epoka I miała jednostkę szybką (zatwierdzone 13.11).
- Kwatery przechodzą z epoki II do I. Każda klasa ma własny budynek rekrutacji: Kwatery (lekka), Dwór drużyny (ciężka, nowy), Plac łuczniczy (strzelecka, nowa), Masztalnia (szybka).
- Kuźnia zostaje w epoce III; epoki I–II nie zużywają metalu.
- Żelazo pojawia się wcześniej niż w roadmapie: z Kopalni rudy od epoki III (wcześniej: dopiero w V), Odlewnia w V podwaja wydobycie.
- 12 nowych jednostek (łącznie 63) i 16 nowych budynków: Dwór drużyny, Plac łuczniczy, Chata łowczego, Garbarnia, Skórnik, Drzewcarz, Cięciwiarz, Łukmistrz, Grotnik, Rymarz, Smolarnia (I), Kopalnia rudy, Warsztat samostrzałów, Płatnerz, Zielarnia (III), Puszkarz (IV).
- MVP dostaje: Dwór drużyny, Plac łuczniczy, Chatę łowczego, Garbarnię, Skórnika, Drzewcarza, Cięciwiarza, Łukmistrza, Grotnika, Rymarza i Smolarnię oraz jednostki Drużynnik, Strzelec z łukiem refleksyjnym i Kopijnik.

Technologie odblokowujące te budynki: A38–A59, G18–G24, U13 w [[Drzewko technologiczne]].

Powiązane: [[Jednostki]], [[Gospodarka]], [[Załoga i administracja]], [[Plan MVP]], [[Drzewko technologiczne]]
