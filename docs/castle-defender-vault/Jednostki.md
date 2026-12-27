# Jednostki

Nazwy budynków, jednostek i technologii według [[ADR/0117-staropolskie-nazwy-i-marka-dunholm|ADR 0117]] (#400).

Jednostka w każdej z 5 klas w każdej z 6 epok, od ok. 500 r. do 1815 r. (kryterium zamiast liczby, [[ADR/0160-epoka-vi-szkielet-przejscie-i-zakres|ADR 0160]]), w 6 typach: piechota, strzelcy, konnica, specjalne, inżynieria i artyleria. Piechota, strzelcy i konnica atakują i bronią. Inżynieria i artyleria polowa działają w ataku; w obronie artylerię zastępują działa w basztach i bastionach, a cieśle i pionierzy naprawiają mury w trakcie bitwy.

Przewagi: piechota z włóczniami, halabardami i pikami jest silna przeciw konnicy; konnica przeciw strzelcom i artylerii; strzelcy przeciw zwykłej piechocie; artyleria przeciw murom i budynkom; inżynieria otwiera drogę (fosy, bramy, mury). HP = wytrzymałość, Atak = obrażenia na uderzenie lub strzał, Zasięg w kratkach siatki, Szybkość 1–6. Kolumna „Wymaga” to kod z [[Drzewko technologiczne]], manewry w [[Manewry i zadania]].

Jednostki specjalne działają tylko we własnym kontekście ([[ADR/0061-jednostki-specjalne-tylko-we-wlasciwym-kontekscie|ADR 0061]]): Tropiciel i Zwiadowca chodzą tylko na zwiad, nie atakują i nie bronią. Wóz taborowy jedzie z wyprawą, ale nie jako oddział ([[ADR/0245-wozy-dolaczane-do-wyprawy|ADR 0245]]). Kopacz, Żagwiarz, Taran, Kot, artyleria i Wieża oblężnicza idą do ataku, ale nie bronią zamku. Górnik atakuje i broni się jak lekka piechota. Drabiniarz, Cyrulik, Cieśla, Kopacz, Kot, Dobosz i Pontonier idą w ataku jako pomocnicy: po jednym przy oddziale, najwyżej 4 na falę, poza limitem oddziałów ([[ADR/0234-pomocnicy-oddzialow|ADR 0234]]). W obronie Cieśla, Drabiniarz i Cyrulik to zwykłe oddziały. Minier atakuje sam, ale zamku nie broni. W Wojsku widać wszystkich.

Każda epoka ma jednostki w 5 klasach bojowych (lekka, ciężka, strzelecka, szybka, specjalna), a rekrutacja zużywa towary z budynków produkcyjnych: [[Klasy jednostek i produkcja]].

Skala oddziału (#862, [[ADR/0121-skala-armii-ludzie-na-miejsce|ADR 0121]]): oddział ma do 10 miejsc, a jedno miejsce to kilku ludzi według klasy: strzelecka 20, lekka 15, ciężka 10, szybka 5, specjalna 2, inżynierowie 2, machiny i wozy 1 sztuka. Pełny oddział Łuczników to 200 ludzi. To tylko prezentacja: statystyki z tabel to siła całego miejsca, a limity i bitwa liczą miejsca. Odznaka oddziału w bitwie nie pokazuje liczby jednostek, a opis szkolenia pokazuje, ilu ludzi daje jedno szkolenie („1 → 15 ludzi”).

## Epoka I — Gród (ok. 500–1050)

| Jednostka | Typ | HP | Atak | Zasięg | Szybkość | Rola | Wymaga | Budynek |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Topornik | piechota | 60 | 10 | 1 | 3 | szturm, ×1,5 obrażeń przeciw drewnu | — | Kwatery |
| Oszczepnik | piechota | 45 | 8 | 3 | 3 | rzuca oszczepami przed starciem wręcz | — | Kwatery |
| Tarczownik | piechota | 90 | 5 | 1 | 2 | ściana tarcz, −40% obrażeń od strzał dla siebie i sąsiadów | A21 | Dwór drużyny |
| Procarz | strzelcy | 30 | 5 | 5 | 3 | tani ostrzał | — | Plac łuczniczy |
| Łucznik | strzelcy | 35 | 7 | 6 | 3 | ostrzał z dystansu; od A47 obok niego Strzelec z łukiem refleksyjnym ([[ADR/0041-kusznik-i-ewolucja-lucznika|ADR 0041]], [[ADR/0062-starsze-jednostki-nadal-do-szkolenia|ADR 0062]]) | — | Plac łuczniczy |
| Żagwiarz | specjalne | 35 | 4 + ogień | 3 | 3 | podpala drewniane budowle na 10 s, ogień przechodzi na sąsiednie drewno; płonącej nie podpala od nowa | A3 | Smolarnia |
| Tropiciel | specjalne | 25 | — | — | 5 | zwiad przed atakiem | S1 | osobny budynek zwiadu (do ustalenia; nie Wieża ogniowa) |
| Jeździec | konnica | 90 | 12 | 1 | 6 | szybki, omija wolne cele | A7 | Masztalnia |

## Epoka II — Zamek drewniano-ziemny (1050–1200)

| Jednostka | Typ | HP | Atak | Zasięg | Szybkość | Rola | Wymaga | Budynek |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Włócznik | piechota | 70 | 9 | 2 | 3 | ×2 obrażeń przeciw konnicy | — | Kwatery |
| Kopijnik | konnica | 140 | 22 | 1 | 5 | szarża: ×2 obrażeń w pierwszym uderzeniu | A22 | Masztalnia |
| Zwiadowca | specjalne | 35 | 2 | — | 5 | zwiad z większym zasięgiem | S3 | Dom zwiadowców |

## Epoka III — Zamek kamienny (1200–1400)

| Jednostka | Typ | HP | Atak | Zasięg | Szybkość | Rola | Wymaga | Budynek |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Kusznik | strzelcy | 45 | 16 | 7 | 2 | przebija pancerz (×1,5 przeciw ciężkiej), przeładowuje 2 s; nowa jednostka obok Strzelca z łukiem refleksyjnym ([[ADR/0041-kusznik-i-ewolucja-lucznika|ADR 0041]]) | A8 | Plac łuczniczy |
| Pawężnik | piechota | 110 | 4 | 1 | 2 | stawia pawęż, osłania kuszników; następca Tarczownika, który zostaje do szkolenia ([[ADR/0062-starsze-jednostki-nadal-do-szkolenia|ADR 0062]]) | A8 | Dwór drużyny |
| Halabardnik | piechota | 85 | 15 | 2 | 3 | silny przeciw konnicy i rycerzom; następca Drużynnika, który zostaje do szkolenia ([[ADR/0062-starsze-jednostki-nadal-do-szkolenia|ADR 0062]]) | A23 | Dwór drużyny |

## Epoka IV — Zamek późnogotycki (1400–1550)

| Jednostka | Typ | HP | Atak | Zasięg | Szybkość | Rola | Wymaga | Budynek |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Hakownik | strzelcy | 45 | 24 | 5 | 2 | pierwsza broń palna, przeładowuje 2 s; następca Kusznika, który zostaje do szkolenia ([[ADR/0072-pikinier-i-hakownik-ewolucje-epoki-iv|ADR 0072]]) | A55 (Puszkarstwo, wymaga A12) | Plac łuczniczy |
| Pikinier | piechota | 90 | 12 | 2 | 2 | zatrzymuje szarże konnicy (×2 przeciw konnicy, szarża na nim bez ×2); następca Halabardnika, który zostaje do szkolenia ([[ADR/0072-pikinier-i-hakownik-ewolucje-epoki-iv|ADR 0072]]) | A24 | Dwór drużyny |

## Epoka V — Fortyfikacja bastionowa (1550–1700)

| Jednostka | Typ | HP | Atak | Zasięg | Szybkość | Rola | Wymaga | Budynek |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Muszkieter | strzelcy | 55 | 30 | 6 | 2 | salwa oddziału: od 4 luf naraz +15% obrażeń (#1001, [[ADR/0225-salwa-oddzialu\|ADR 0225]]), dobra obrona drogi krytej; w grze od #963 na Placu łuczniczym jako następca Hakownika ([[ADR/0135-muszkieter-nastepca-hakownika\|ADR 0135]]) | A15 | Plac łuczniczy |
| Husarz | konnica | 200 | 34 | 2 | 5 | najsilniejsza szarża, łamie szyk pikinierów ([[ADR/0204-husarz-szarza-lamie-szyk-pik\|ADR 0204]]) | A26 | Masztalnia |
| Rajtar | konnica | 130 | 20 | 2 | 5 | strzela z pistoletów i odjeżdża (karakol), następca Strzelca konnego ([[ADR/0205-rajtar-karakol-ewolucja-strzelca-konnego\|ADR 0205]]) | A27 | Masztalnia |
| Dragon | konnica | 110 | 22 | 5 | 5 | dojeżdża konno, strzela pieszo: zsiada przy pierwszym strzale ([[ADR/0206-dragon-zsiada-przy-pierwszym-strzale\|ADR 0206]]) | A27 | Masztalnia |

## Epoka VI — Twierdza napoleońska (1700–1815)

| Jednostka | Typ | HP | Atak | Zasięg | Szybkość | Rola | Wymaga | Budynek |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Fizylier | strzelcy | 75 | 30 | 6 | 3 | karabin i bagnet: wroga o 1 kratkę bije +20% bez wolnego przeładowania; salwa oddziału jak Muszkieter (#1001, [[ADR/0225-salwa-oddzialu\|ADR 0225]]); następca Muszkietera (w grze od #1087, [[ADR/0179-piechota-epoki-vi-bagnet-szyk-granaty\|ADR 0179]]) | A17 | Plac łuczniczy |
| Woltyżer | piechota | 50 | 26 | 8 | 4 | szyk rozproszony, −30% obrażeń od artylerii i dział w basztach; następca Hajduka ([[ADR/0179-piechota-epoki-vi-bagnet-szyk-granaty\|ADR 0179]]) | A29 | Kwatery |
| Grenadier | piechota | 110 | 38 | 3 | 3 | granaty w obszar 3×3: cel całe obrażenia, sąsiedzi połowę; następca Gwardzisty. Premia na kazamaty i reduty w #1085 ([[ADR/0179-piechota-epoki-vi-bagnet-szyk-granaty\|ADR 0179]]) | A19 | Dwór drużyny (w notatce Sztab) |
| Ułan | konnica | 140 | 30 | 2 | 6 | lanca z 2 kratek (wręcz), z wrogów w polu widzenia bierze najpierw strzelców; szarża ×2, którą Pikinier łamie; osobny kafelek (w grze od #1088, [[ADR/0229-jazda-epoki-vi-ulan-i-kirasjer\|ADR 0229]]) | A28 | Masztalnia |
| Kirasjer | konnica | 220 | 36 | 1 | 5 | szarża ×2, której Pikinier nie łamie; kirys jest w HP; następca Husarza, kontruje go Gwardzista (w grze od #1088, [[ADR/0229-jazda-epoki-vi-ulan-i-kirasjer\|ADR 0229]]) | A28 | Masztalnia |

## Inżynieria (wszystkie epoki)

| Jednostka | Epoka | HP | Atak | Zasięg | Szybkość | Rola | Wymaga | Budynek |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Kopacz | I | 40 | 2 | 1 | 3 | pomocnik w ataku: zasypuje kratkę suchej fosy w 10 s, także dla machin ([[ADR/0234-pomocnicy-oddzialow\|ADR 0234]]) | — | Kwatery |
| Wóz | I | 120 | — | — | 2 | wóz na łup: unosi 50 surowców (piechota 5, konnica 10), nie walczy; dołączany do wyprawy na Składzie wyprawy (5 wozów w epoce I, o 1 więcej w każdej następnej, najwyżej 10), po wygranej wraca, po przegranej przepada (#1377, [[ADR/0245-wozy-dolaczane-do-wyprawy\|ADR 0245]]); koń i uprząż, utrzymanie 2 Ży/h (#235, liczby tymczasowe). To nie Wóz wojenny | — | Masztalnia |
| Cieśla | I | 45 | 3 | 1 | 3 | pomocnik w ataku: stawia kładkę przez suchą i wodną fosę w 10 s (dla ludzi, nie dla machin, [[ADR/0234-pomocnicy-oddzialow\|ADR 0234]]); w obronie sam naprawia palisadę i bramę do 6 kratek, 2 HP/s ([[ADR/0046-inzynieria-i-artyleria-epok-i-iii|ADR 0046]]) | — | Kwatery |
| Drabiniarz | II | 50 | 4 | 1 | 3 | pomocnik piechoty w ataku ([[ADR/0234-pomocnicy-oddzialow\|ADR 0234]]), niesie drabiny: do 2 kratek od niego wspinanie trwa 2 s zamiast 3 s ([[ADR/0046-inzynieria-i-artyleria-epok-i-iii|ADR 0046]]) | A5 | Kwatery |
| Taran | II | 300 | 40 (tylko bramy) | 1 | 1 | niszczy bramy | A6 | Warsztat machin, lina od Powroźnika ([[ADR/0101-powroznik-i-lina\|ADR 0101]]; [[ADR/0089-warsztat-oblezniczy-szkoli-machiny\|ADR 0089]]) |
| Kot (szałas oblężniczy) | II | 250 | — | — | 1 | ruchomy dach: Taran, Kopacz, Cieśla i Górnik do 1 kratki od Kota −60% obrażeń od strzał i smoły; pomocnik Tarana i inżynierów, przejmuje strzały, a oddział idzie jego tempem ([[ADR/0234-pomocnicy-oddzialow\|ADR 0234]], [[ADR/0046-inzynieria-i-artyleria-epok-i-iii|ADR 0046]]) | A6 | Warsztat machin ([[ADR/0089-warsztat-oblezniczy-szkoli-machiny\|ADR 0089]]) |
| Wieża oblężnicza | III | 400 | — | — | 1 | wprowadza 6 piechurów na mur | A10 | Warsztat machin ([[ADR/0089-warsztat-oblezniczy-szkoli-machiny\|ADR 0089]]) |
| Górnik | III | 60 | 6 | 1 | 2 | powolny podkop pod mur (manewr Podkop) | A30 | Kuźnia |
| Wóz wojenny | IV | 350 | 6 | 4 | 1 | ruchoma osłona dla 4 strzelców: 4 najbliżsi strzelcy o kratkę od wozu dostają −50% od strzał, kul i smoły (nie wręcz); strzela jak strzelec, Osłona po A25 bez przejmowania strzałów, w obronie nie walczy; 120 drewna, 20 żelaza, koń i uprząż (#627, [[ADR/0080-woz-bojowy\|ADR 0080]]) | A25 | Warsztat machin ([[ADR/0089-warsztat-oblezniczy-szkoli-machiny\|ADR 0089]]) |
| Pionier | IV | 65 | 6 | 1 | 2 | stawia szaniec z koszy, artyleria za nim −40% obrażeń; w obronie naprawia mury | A31 | Kuźnia |
| Saper | V | 70 | 10 | 1 | 2 | Podkop 2× szybszy niż Górnika, jako jedyny także pod Bastionem; rozbraja pułapki do 2 kratek od siebie; 20 żywności, 5 żelaza (#1261, [[ADR/0214-saper-podkop-bastionu-i-pulapki\|ADR 0214]]) | A16 (Podkop: A30) | Kuźnia ([[ADR/0213-rezygnacja-z-arsenalu\|ADR 0213]]) |
| Petardier | V | 55 | 600 (tylko brama i Barbakan, jednorazowo) | 1 | 3 | wysadza bramę petardą i ginie w wybuchu, morale nie spada; Brony nie omija; 15 żywności, 5 żelaza, 4 prochu (#1262, [[ADR/0217-petardier-petarda-na-brame\|ADR 0217]]) | A32 | Kuźnia ([[ADR/0213-rezygnacja-z-arsenalu\|ADR 0213]]) |
| Minier | VI | 70 | 2000 (Kazamata, Bastion i mur, jednorazowo) | 1 | 2 | w 5 s zakłada minę i ginie w wybuchu, morale nie spada; bez rozkazu najbliższa dostępna Kazamata albo Bastion, potem mur, a Podkop wskazuje budynek; Kontrminy niszczą minę, mokry proch musi wyschnąć; 20 żywności, 5 żelaza, 10 prochu (#1090, [[ADR/0235-minier-i-pontonier-mina-i-most\|ADR 0235]]) | A33 | Sztab |
| Pontonier | VI | 70 | — | — | 2 | pomocnik w ataku, także przy machinach: stawia most na kratce Fosy zalewowej w 20 s; most nie spowalnia, chroni proch i stoi do końca bitwy, a machina czeka na niego na brzegu; 20 żywności, 40 drewna, 2 liny (#1090, [[ADR/0235-minier-i-pontonier-mina-i-most\|ADR 0235]]) | A34 | Sztab |

## Artyleria (wszystkie epoki)

| Jednostka | Epoka | HP | Atak | Zasięg | Szybkość | Rola | Wymaga | Budynek |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Balista | I | 60 | 18 | 2–8 | 1 | ciężki bełt, przebija tarcze (ignoruje ścianę tarcz), co 2 s ([[ADR/0046-inzynieria-i-artyleria-epok-i-iii|ADR 0046]]) | A35 | Warsztat machin ([[ADR/0089-warsztat-oblezniczy-szkoli-machiny\|ADR 0089]]) |
| Perriera | II | 80 | 22 (obszar) | 3–8 | 1 | machina naciągowa, najpierw palisada i drewno, obszar 3×3 (jednostki 50%), co 3 s | A36 | Warsztat machin, lina od Powroźnika ([[ADR/0101-powroznik-i-lina\|ADR 0101]]; [[ADR/0089-warsztat-oblezniczy-szkoli-machiny\|ADR 0089]]) |
| Mangonela | III | 100 | 30 (obszar) | 3–9 | 1 | ostrzał budynków wewnątrz murów, obszar 3×3, co 4 s | A9 | Warsztat machin ([[ADR/0089-warsztat-oblezniczy-szkoli-machiny\|ADR 0089]]) |
| Trebusz | III | 150 | 80 (mury) | 4–12 | 1 | bije tylko mury, palisady i bramy, wybija wyłomy, co 6 s | A9 | Warsztat machin ([[ADR/0089-warsztat-oblezniczy-szkoli-machiny\|ADR 0089]]) |
| Taraśnica | IV | 90 | 30 | 2–9 | 2 | lekkie działo polowe: kula co 3 s w jednostki i budynki na drodze; 60 drewna, 15 żelaza, 2 prochu (#626, [[ADR/0078-dziala-epoki-iv|ADR 0078]]) | A13 | Prochownia |
| Kolubryna | IV | 120 | 45 | 4–13 | 2 | daleki ostrzał co 5 s: najbliższy budynek, bez niego wróg; Wybicie wyłomu; 80 drewna, 25 żelaza, 3 prochu (#626, [[ADR/0078-dziala-epoki-iv|ADR 0078]]) | A14 | Prochownia |
| Bombarda | IV | 200 | 120 (mury) | 3–10 | 1 | kruszy wysokie mury: tylko mury, palisady i bramy co 7 s; Wybicie wyłomu; 150 drewna, 40 żelaza, 5 prochu (#626, [[ADR/0078-dziala-epoki-iv|ADR 0078]]) | A13 | Prochownia |
| Moździerz | V | 140 | 60 (obszar) | 4–11 | 1 | granaty co 6 s w budynki za murami, obszar 3×3, ogień stromy; w donżon nie celuje; bez rozstawiania; 100 drewna, 30 żelaza, 5 prochu (#1260, [[ADR/0212-mozdzierz-i-kartauna-artyleria-epoki-v\|ADR 0212]]) | A14 | Prochownia (w notatce Odlewnia dział) |
| Kartauna | V | 220 | 140 (umocnienia) | 4–11 | 1 | ciężkie działo oblężnicze co 8 s: mury, bramy, baszty, Bastion i dzieła zewnętrzne, jednostek nie bije; Wybicie wyłomu; 180 drewna, 50 żelaza, 7 prochu (#1260, [[ADR/0212-mozdzierz-i-kartauna-artyleria-epoki-v\|ADR 0212]]) | A14 | Prochownia (w notatce Odlewnia dział) |
| Działo 12-funtowe | VI | 180 | 80 | 2–14 | 1 | kula co 6 s jak Kolubryna, a wroga do 5 kratek bije kartaczami w obszar 3×3; Wybicie wyłomu (#1089, [[ADR/0184-artyleria-epoki-vi-i-bombardowanie\|ADR 0184]]) | A14 | Prochownia (w notatce Odlewnia dział) |
| Artyleria konna | VI | 120 | 50 | 3–12 | 4 | strzela co 4 s jak Taraśnica, szybko zmienia pozycję (#1089, [[ADR/0184-artyleria-epoki-vi-i-bombardowanie\|ADR 0184]]) | A20 | Prochownia (w notatce Odlewnia dział) |
| Haubica | VI | 160 | 70 (obszar) | 4–13 | 1 | granaty co 6 s w budynki za murami, obszar 3×3, ogień stromy; manewr Bombardowanie; w donżon nie celuje (#1089, [[ADR/0184-artyleria-epoki-vi-i-bombardowanie\|ADR 0184]]) | A18 | Prochownia (w notatce Odlewnia dział) |
| Rakiety | VI | 60 | 50 (obszar) | 5–15 | 3 | cele jak Haubica co 6 s, rozrzut do 2 kratek z seeda bitwy, podpalają drewno; w donżon nie celują (#1089, [[ADR/0184-artyleria-epoki-vi-i-bombardowanie\|ADR 0184]]) | A37 | Prochownia (w notatce Sztab) |

Zasięg artylerii to pierścień min–max w kratkach: cel bliżej niż minimum jest w martwej strefie i machina go nie bije ([[ADR/0088-minimalny-zasieg-artylerii|ADR 0088]], TYMCZASOWE).

Działa epoki VI **rozstawiają się** 4 s przed pierwszym strzałem, z A20 2 s; każdy ruch liczy to od nowa. Starsze działa strzelają od razu ([[ADR/0184-artyleria-epoki-vi-i-bombardowanie|ADR 0184]], TYMCZASOWE).

## Jednostki dziedzictwa

Odblokowuje je na stałe sezon (próg ligi ustalany na sezon, w Sezonie 1 Stalowa, Złota i Cesarska, [[ADR/0113-kwatera-w-donzonie-harcownik-trzech-lig|ADR 0113]]) albo kampania botów (#556), [[ADR/0095-sezon-zeruje-zamki-nagrody-dziedzictwa|ADR 0095]]. Każda należy do jakiejś epoki, ma budżet siły zwykłej jednostki tej epoki, wyraźną cechę i wyraźny minus. Szkoli je Donżon (sekcja „Kwatera weteranów” na karcie, [[ADR/0113-kwatera-w-donzonie-harcownik-trzech-lig|ADR 0113]]). W armii najwyżej 1 oddział dziedzictwa w ataku i 1 w obronie; serwer odrzuca jednostkę, której gracz nie odblokował (`bad_army`). Jednostkę z późniejszej epoki szkoli się dopiero w tej epoce.

| Jednostka | Epoka | Typ | HP | Zasięg | Rola | Skąd | Budynek |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Harcownik | I | konnica (szybka) | 60 | 3 | konny oszczepnik: rzuca w biegu i odskakuje o 2 pola, gdy wróg do zwarcia podejdzie na 1 pole (odnowienie 4 s), cel jak strzelec, nie atakuje budynków; koszt jak Jeździec plus 2 oszczepy, bez A7; proporzec według ligi (stalowy, złoty, purpurowy, [[ADR/0113-kwatera-w-donzonie-harcownik-trzech-lig|ADR 0113]]); TYMCZASOWE ([[ADR/0097-harcownik-i-kwatera-weteranow|ADR 0097]]) | Sezon 1, Stalowa, Złota i Cesarska | Donżon |

## Nowe jednostki: domknięcie klas w każdej epoce

| Jednostka | Epoka | Klasa | HP | Atak | Zasięg | Szybkość | Rola | Budynek | Towary |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Drużynnik | II | ciężka | 110 | 11 | 1 | 2 | trzyma wyłom, −25% obrażeń wręcz | Dwór drużyny | przeszywanica, zbroja skórzana i tarcza (Skórnik) |
| Strzelec z łukiem refleksyjnym | II | strzelecka | 40 | 9 | 7 | 3 | dalszy i mocniejszy strzał niż Łucznik | Plac łuczniczy | łuk refleksyjny (Łukmistrz 3), strzały |
| Puklerznik | III | lekka | 60 | 13 | 1 | 4 | szybki szermierz, ×1,5 obrażeń przeciw strzelcom w zwarciu (z przewag klasy lekkiej); w grze od #468, A50 ([[ADR/0044-puklerznik-lekka-epoki-iii|ADR 0044]]) | Kwatery | miecz (Kuźnia, żelazo), puklerz: w epoce III drewniana tarcza (Skórnik), od epoki IV puklerz żelazny z Kuźni (#534, [[ADR/0079-sprzet-jednostki-wedlug-epoki-zamku|ADR 0079]]; statystyki bez zmian, #748) |
| Rycerz | III | szybka | 240 | 30 | 1 | 5 | ciężka szarża w zbroi płytowej (×2 w pierwszym uderzeniu, łamie się na Pikinierze); następca Kopijnika, który zostaje do szkolenia; w grze od #469, A51 ([[ADR/0091-rycerz-konny-ewolucja-kopijnika|ADR 0091]]) | Masztalnia | koń, siodło (Rymarz), zbroja płytowa (Płatnerz), kopia (Drzewcarz), miecz (Kuźnia); 4 żelaza pośrednio |
| Cyrulik | III | specjalna | 40 | — | 2 | 3 | pomocnik w ataku (10 HP/s, [[ADR/0234-pomocnicy-oddzialow\|ADR 0234]]); leczy w bitwie 3 HP/s najciężej ranną jednostkę w promieniu 2 (jednego rannego leczy naraz jeden Cyrulik), bez Cyrulików, machin i wozów; nie atakuje, idzie za walczącym oddziałem; w grze od #470, U13 ([[ADR/0190-cyrulik-i-zielarnia-leczenie-w-bitwie\|ADR 0190]]) | Kaplica (od poziomu 6) | 2 zioła i opatrunek (Zielarnia); 15 żywności (TYMCZASOWE) |
| Namiot medyka | III | specjalna, poza armią | — | — | — | — | nie walczy; jeden na atak, po wygranej +15 punktów do procentu rannych i wraca, po przegranej przepada; nie zajmuje miejsc w armii, najwyżej 3 na zamek; w grze od #642, U7 ([[ADR/0194-szpital-i-namiot-medyka\|ADR 0194]]) | Szpital | 6 opatrunków i 4 zioła (Zielarnia); 60 drewna i 25 złota, 10 min (TYMCZASOWE) |
| Drab | IV | lekka | 70 | 14 | 1 | 4 | tani najemnik, wspina się po drabinach o 30% szybciej (także obok Drabiniarza), topór ×1,5 przeciw drewnu i A1 jak Topornik; następca Topornika, który zostaje do szkolenia ([[ADR/0075-drab-ewolucja-topornika|ADR 0075]]) | Kwatery | broń (Kuźnia, żelazo) |
| Strzelec konny | IV | szybka | 100 | 15 | 6 | 5 | strzela z kuszy w ruchu (strzał nie zatrzymuje jazdy), co 2 s jak Kusznik, bez przebicia pancerza; w polu widzenia najpierw strzelcy, potem najbliższy wróg, bez wrogów jak konnica; bez odskoku; w grze od #624, A53 ([[ADR/0198-strzelec-konny-strzal-w-ruchu\|ADR 0198]]) | Masztalnia | koń, siodło (Rymarz), kusza (Warsztat samostrzałów), 10 bełtów; 20 żywności (TYMCZASOWE) |
| Ogniomistrz | IV | specjalna | 50 | 20 + ogień (obszar) | 4 | 3 | rzuca garnki z prochem i smołą: obszar 3×3, ×2 przeciw drewnu, podpala drewno; tylko do ataku (#625, [[ADR/0077-prochownia-i-ogniomistrz|ADR 0077]]) | Prochownia | proch, smoła |
| Hajduk | V | lekka | 75 | 20 | 4 | 4 | szabla i rusznica: pierwszy strzał z 4 kratek (salwa), potem szabla wręcz jak lekka piechota, bez Ostrzału; następca Puklerznika, który zostaje do szkolenia; w grze od #961, A56 ([[ADR/0131-hajduk-salwa-potem-szabla|ADR 0131]]) | Kwatery | hakownica jako rusznica (Puszkarz), miecz jako szabla (Kuźnia), 5 kul, 1 proch; 19 żywności (TYMCZASOWE) |
| Gwardzista z partyzaną | V | ciężka | 150 | 24 | 2 | 2 | kirys i partyzana (drzewce: ×2 przeciw konnicy, szarży nie łamie); następca Pikiniera, który zostaje do szkolenia; w grze od #962, A57 ([[ADR/0134-gwardzista-z-partyzana-nastepca-pikiniera|ADR 0134]]) | Dwór drużyny | kirys (Płatnerz, żelazo), partyzana (Kuźnia) |
| Husarz | V | szybka | 200 | 34 | 2 | 5 | najsilniejsza szarża: kopia z 2 kratek (wręcz), ×2 w pierwszym uderzeniu, której Pikinier nie łamie; drzewce dalej biją go ×2, więc kontruje go Gwardzista; następca Rycerza, który zostaje do szkolenia; w grze od #1254, A26 ([[ADR/0204-husarz-szarza-lamie-szyk-pik\|ADR 0204]]) | Masztalnia | koń, siodło (Rymarz), napierśnik (Płatnerz), kopia (Drzewcarz), miecz (Kuźnia); 25 żywności, utrzymanie 6/h, udźwig 15 (TYMCZASOWE) |
| Muszkieter | V | strzelecka | 55 | 30 | 6 | 2 | muszkiet z 6 kratek, wolne przeładowanie jak Hakownik, salwa oddziału (#1001, [[ADR/0225-salwa-oddzialu\|ADR 0225]]); następca Hakownika, który zostaje do szkolenia; w grze od #963, A15 ([[ADR/0135-muszkieter-nastepca-hakownika|ADR 0135]]) | Plac łuczniczy | muszkiet (Puszkarz, 3 żelaza), 15 kul, 3 prochu; 24 żywności (TYMCZASOWE) |
| Strzelec wyborowy | V | specjalna | 45 | 45 | 10 | 2 | gwintówka z 10 kratek, wolne przeładowanie; wśród wrogów w zasięgu celuje najpierw w machiny oblężnicze i działa (nie w Kopacza, Cieślę, Drabiniarza ani Górnika), potem w strzelców, bez nich w najbliższego (w ataku i w obronie); w grze od #964, A58 ([[ADR/0136-strzelec-wyborowy-celuje-w-machiny-i-strzelcow\|ADR 0136]]) | Puszkarz | gwintówka (Puszkarz, 4 żelaza), 10 kul, 2 prochu; 20 żywności (TYMCZASOWE) |
| Dobosz | VI | specjalna | 40 | — | — | 3 | bęben: +20% szybkości ataku i bieżącego morale swoich ludzi do 3 kratek (bez machin); idzie przy przydzielonym oddziale, 1 na oddział i 2 na falę; tylko atak (w grze od #1091, [[ADR/0230-dobosz-aura-bebna-i-przydzial-do-oddzialu\|ADR 0230]]) | Sztab (#1086, [[ADR/0231-sztab-szkoli-dobosza-i-bada-specjalne\|ADR 0231]]) | bęben (Rymarz) |

Wymagane technologie nowych jednostek są do dopisania w [[Drzewko technologiczne]].

Aktualne koszty rekrutacji, utrzymania i limity z kodu: [[Balans]]. Koszty, utrzymanie machin (Taran 5, Kot 4, Balista 3, Perriera 5, Mangonela 6, Trebusz 8, Wieża 10 żywności na godzinę) i zachowanie inżynierii i artylerii epok I–III: [[ADR/0046-inzynieria-i-artyleria-epok-i-iii|ADR 0046]]. Machiny i działa kosztują też złoto na dobę (małe 1, duże 3), a nieopłacone nie idą do ataku: [[ADR/0045-utrzymanie-machin-w-zlocie|ADR 0045]], [[ADR/0146-utrzymanie-machin-odejmuje-serwer|ADR 0146]]. Machiny w garnizonie nie walczą. Od epoki II pozostałe jednostki zużywają też co dobę nadwyżki broni, pancerzy i amunicji, bez kary za ich brak: [[ADR/0243-zaopatrzenie-armii-z-nadwyzek|ADR 0243]].

Powiązane: [[Klasy jednostek i produkcja]], [[Epoki]], [[Załoga i administracja]], [[Gospodarka]], [[Balans]]
