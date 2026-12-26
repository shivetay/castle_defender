class_name TechTree
extends RefCounted
## Drzewko technologii MVP (#12): 34 z 131 technologii z notatki, S3, G5 Młyn wodny (#388), 8 technologii perków władcy (#308,
## RulerPerks.LINES), O25 Wysunięte straże (#342, strefa obrony), technologie Obrony O5–O10 (#442, epoka II i III;
## działają O5 Hurdycje, O6 Blanki i krenelaż, O7 Brona (#443, ADR 0057) i O9 Machikuły (#445, ADR 0187) w bitwie, O8 daje Basztę okrągłą (#444),
## O10 Fosę wodną (#446, ADR 0037))
## i technologie produkcji żelaza epoki III (#461): G22 Węglarstwo i G23 Górnictwo rudy (budynki od #462), A48 (Kuźnia od #463), A49 (Płatnerz od #464), A50–A51, A8 Kusza z korbą (Warsztat kuszniczy od #465, Pawężnik od #466)
## i A23 Halabarda (Halabardnik, #466)
## i U13 Zielarnia z wymaganiami U2 Zielarstwo (I) i U3 Wiara (II); U13 działa od #470 (Zielarnia i Cyrulik, ADR 0190),
## U7 Szpital działa od #642 (Szpital i Namiot medyka, ADR 0194),
## U2 działa od #108 (ranni po bitwie, WOUNDED_PERCENT), a U3 od #391 (+10 morale, Kaplica, ADR 0059);
## technologie manewrów i zadań obrony epoki III (#106, ADR 0030): A11 Pozorowany odwrót, O26 Odwody, O27 Ostatnia linia.
## Technologie z notatki Drzewko technologiczne
## (docs/castle-defender-vault), w pięciu gałęziach, z epoką, oznaczeniem technologii kluczowej
## (★, warunek przejścia do następnej epoki, #34: O1, G1, A7 i G30 (#1036) dla I → II, G6 i G31 (#1038) dla II → III, A12 i G32 (#1039) dla III → IV, O14 i G33 (#1040) dla IV → V,
## O19 i G15 (#1084) dla V → VI),
## efektem i zależnościami.
## A67 Ostrzenie broni, A68 Wzmocnione pancerze, O33 Sztuka pułapek i G36 Organizacja pracy (epoka I) mają jeden poziom na epokę (AGE_LEVELED, ADR 0244).
## Zależności są według notatki, łącznie z jej sekcją „Zmienione zależności”
## (A21 ← A38, A3 ← G24, a A7 Strzemię wymaga A2 i A43).
## Działają już efekty, które mają w grze na co wpłynąć (PRODUCTION_BONUS, bitwa, jednostki, budynki).
## O1, G1, A7 i G30 (#1036, tylko zamek, który jeszcze nie przeszedł) są warunkami przejścia I → II (Ages.TRANSITION_TECHS, #34), a G6 i G31 (#1038, jak G30 tylko zamek, który
## jeszcze nie przeszedł) przejścia II → III (ADR 0022)
## A12 Proch strzelniczy i G32 Mennica (#1039, jak G30 tylko zamek, który jeszcze nie przeszedł) przejścia III → IV (#607, ADR 0060), a O14 Szkoła włoska i G33 Bankowość (#1040, jak G30 tylko zamek, który jeszcze nie
## przeszedł) przejścia IV → V (#956, ADR 0126).
## Zwiad S1/S3 działa od #28 (Scouting). S5 Doktryna (#107, ADR 0047) daje wybór doktryny zamku (CastleDoctrine);
## to zwykła technologia epoki III, nie jedna z DOCTRINES. Perki władcy epoki III (#39, ADR 0054): poziom 3 linii
## (A62, O28, G27, U16), S14 Kancelaria władcy (koszt i czas ×3, COST_FACTOR) i silniejsze perki do zamiany A63 i O29.
## Perki władcy epoki IV (#644, ADR 0203): poziom 4 linii (A65, O31, G34, U17), a epoki V (#47, ADR 0224): poziom 5
## (A66, O32, G35, U18).
## Technologie jednostek epoki IV (#619): A24 Pika, A52 Zaciąg drabów, A53 Strzelcy konni, A54 Ogniomistrzostwo
## i A55 Rusznikarstwo. A55 stawia Rusznikarnię (#620), A24 i A55 dają Pikiniera i Hakownika (#622), A52 Draba (#623),
## A54 Ogniomistrza (#625, ADR 0077), a A53 Strzelca konnego (#624, ADR 0198). G10 Saletra (epoka IV, wymaga A12) stawia
## Prochownię (#616, ADR 0077).
## G28 Podatki (#372, ADR 0090, epoka I, bez wymagań) stawia Poborcę podatkowego.
## G30 Kopalnia złota (#1036, ADR 0148, epoka I, ★ I → II, wymaga G4) stawia Kopalnię złota; pierwsze ogniwo łańcucha
## złota (ADR 0148). G31 Złotnictwo (#1038, epoka II, ★ II → III, wymaga G30 i G6)
## stawia Odlewnię złota: Kopalnia daje +1 zł na cykl (GoldMine.FOUNDRY_GOLD). G32 Mennica (#1039, epoka III, ★ III → IV,
## wymaga G31 i G23) pozwala przebudować Odlewnię złota na poziomie 7 w Mennicę: Kopalnia +2 zł na cykl (GoldMine.MINT_GOLD).
## G33 Bankowość (#1040, epoka IV, ★ IV → V, wymaga G32 i G12) stawia Kantor: skrzynia złota Poborcy i Kopalni mieści
## TaxCollector.EXCHANGE_CAP_DAYS dób zamiast CAP_DAYS.
## G7 Prawo targowe (#449, epoka III, bez ★, wymaga G5): +2% złota Kopalni i Poborcy (TaxCollector.MARKET_PERCENT).
## G8 Trójpolówka (#606, epoka III, bez ★, wymaga G5): +25% żywności (PRODUCTION_BONUS), zwykła technologia bez poziomów.
## G9 Cechy rzemieślnicze (#1249, epoka III, wymaga G7) i G14 Manufaktury (#1251, epoka V, wymaga G9): krótsza budowa
## (BuildConfig.TECH_TIME_CUT, ADR 0209).
## U5 Kodeks rycerski (#606, ADR 0189, epoka III, wymaga U3): próg morale załogi (BattleConfig.MORALE_U5_MIN).
## U8 Chorągwie (#609, epoka IV, wymaga U5): +10 morale oddziałów ataku na start bitwy (BattleConfig.MORALE_U8_ATTACKERS).
## U9 Musztra (#1252, ADR 0219, epoka V, wymaga U8): marsz i praca oddziałów ataku ×1,15 (BattleConfig.DRILL_PERCENT).
## G15 Bank i weksle (#1041, epoka V, ★ V → VI od #1084, wymaga G33, G13 i G7) pozwala przebudować Kantor na poziomie 13 w Bank:
## +20% złota Kopalni i Poborcy (TaxCollector.BANK_PERCENT) i −10% łupu złota z zamku (BattleResult.BANK_GOLD_LOOT_PERCENT).
## S4 Fałszywe ślady (#448, ADR 0188, epoka II, bez ★, wymaga S2): jeden ślad oddziału dla zwiadu (DefensePlan.trace_squad).
## S6 Fałszywe stanowiska (#448, ADR 0188, epoka III, bez ★, wymaga S4): budynek Fałszywe stanowisko i fałszywe pułapki.
## G29 Powroźnictwo (#819, ADR 0101, epoka II, wymaga G20) stawia Powroźnika: lina dla Taranu i Perriery.
## Artyleria epoki IV (#626, ADR 0078): A13 Bombardy (Taraśnica i Bombarda) i A14 Kule żeliwne (Kolubryna i +30% kul
## przeciw kamieniowi, BattleConfig.A14_STONE_PERCENT).
## A25 Tabor wozowy (#627, ADR 0080): Wóz bojowy z Kuźni i Osłona wozem (AttackPlan.COVER_WAGON_TECH).
## Technologie Obrony epoki IV (#611): O11 Otwory strzelnicze, O12 Barbakan i O13 Mury obniżone i pogrubione,
## O11 daje działo w Baszcie artyleryjskiej (#629), O13 odporność muru na kule (#612), a O12 budynek Barbakan (#615).
## Konnica na machiny (#692, ADR 0087): A64 Łowcy machin (manewr) i O30 Wycieczki na machiny (zadanie obrony), epoka II.
## O4 Częstokół (#390, ADR 0092, epoka II, wymaga O3) stawia Częstokół, który rani i spowalnia konnicę atakującego.
## Pozostałe technologie epoki IV (#609): G12 Kopalnie (+25% kamienia, wymaga G4, zwykła technologia, nie doktryna)
## S8 Sieć szpiegów wypadła z drzewka (nie miała efektu); może wrócić z sabotażem (#637).
## Technologie epoki V (#957): O15 Okładziny ziemne i O17 Krzyżowy ogień (wymagają O14), G13 Wielki piec (wymaga G10
## i G23), A56 Hajducy (wymaga A55) i A57 Gwardia (wymaga A49 i A24). Efekty „wkrótce”: podepną je zadania bastionów
## z #46. O15 działa od Kurtyny ziemnej (#958), G13 od Odlewni dział (#960), A56 od Hajduka (#961), a A57 od Gwardzisty (#962).
## A15 Muszkiet (#963, ADR 0135, epoka V, wymaga A13) daje Muszkietera, następcę Hakownika.
## A58 Gwintówka (#964, ADR 0136, epoka V, wymaga A15) daje Strzelca wyborowego z Puszkarza.
## Wojsko epoki VI (#794, ADR 0237): U11 Chirurgia polowa (wymaga U7, WOUNDED_PERCENT), U12 Ordre de bataille (wymaga U9,
## AttackPlan.max_squads) i G17 Intendentura (wymaga G14, RecruitmentConfig.supplied_ms).
## O16 Rawelin (wymaga O12 i O14, budynki Rawelin z #1256, ADR 0207, i Droga kryta z #1257, ADR 0210) i O19 System fortów zewnętrznych (★ V → VI, wymaga O16
## i O17) zamykają Obronę epoki V (#1084, ADR 0182). Technologie epoki VI dojdą w swoich ticketach.
## Piechota epoki VI (#1087, ADR 0179): A17 Bagnet (epoka V, wymaga A15) daje Fizyliera, A19 Kolumna szturmowa Grenadiera,
## a A29 Strzelcy lekcy Woltyżera (epoka VI, wymagają A17).
## G11 Spichlerz chroniony (#609, epoka IV, wymaga G8) i G16 Magazyny kazamatowe (#1086, epoka VI, wymaga G11): większa
## ochrona zapasów przed łupem PvP (BattleResult.protected_percent, ADR 0233).
## Obrona epoki VI (#1085, ADR 0180): O20 Glacis stawia Stok, O21 Kazamaty sklepione Kazamatę, a O22 Reduty Redutę i Fort
## zewnętrzny.
## A26 Kopia husarska (#1254, ADR 0204, epoka V, wymaga A22) daje Husarza, następcę Rycerza konnego, a po niej A28 Kirys
## i lanca (#1088, ADR 0229, epoka VI) Kirasjera, następcę Husarza, i Ułana.
## A59 Bębny wojskowe (#1091, ADR 0230, epoka VI, wymaga U8 z gałęzi Użytkowe) daje Dobosza.
## A27 Pistolet kołowy (#965, ADR 0205, epoka V, wymaga A15) daje Rajtara, następcę Strzelca konnego,
## i Dragona, który zsiada przy pierwszym strzale (#1255, ADR 0206).
## Artyleria epoki VI (#1089, ADR 0184): A16 Szkoła saperów (epoka V, wymaga A14; Saper od #1261, ADR 0214) otwiera A18
## Haubica (manewr Bombardowanie), a ta A20 Artyleria konna (krótsze rozstawianie dział) i A37 Rakiety. Działo 12-funtowe
## daje A14 w epoce VI, a Moździerz i Kartaunę (#1260, ADR 0212) A14 w epoce V. A32 Petarda (epoka V, wymaga A16) daje
## Petardiera (#1262, ADR 0217). Inżynieria epoki VI (#1090, ADR 0235): A33 Miny prochowe (wymaga A32) daje Miniera, a A34 Mosty
## pontonowe (wymaga A16) Pontoniera. O18 Kontrminy (#1263, ADR 0220, epoka V, wymaga O15) daje zadanie obrony Kontrminy.

enum Branch { ATTACK, DEFENSE, ECONOMY, UTILITY, SPECIAL }

const BRANCH_NAMES: Array[String] = ["Atak", "Obrona", "Gospodarka", "Użyteczne", "Specjalne"]
## Numery epok na ekranie (indeks = epoka, 0 = epoka I).
const AGE_NUMERALS: Array[String] = ["I", "II", "III", "IV", "V", "VI"]

## Wiersz: [kod, nazwa, gałąź, epoka (0 = I), kluczowa ★, wymagane kody, efekt].
## Kolejność wierszy to kolejność kafelków na ekranie drzewka.
const TECHS: Array = [
	["A1", "Hartowane topory", Branch.ATTACK, 0, false, [], "wojownicy z toporem i drabi +15% obrażeń przeciw drewnu"],
	["A2", "Łuk kompozytowy", Branch.ATTACK, 0, false, [], "łucznicy +20% zasięgu"],
	["A67", "Ostrzenie broni", Branch.ATTACK, 0, false, [], "żołnierze +2% obrażeń w jednostki na poziom, nowy poziom w każdej epoce"],
	["A68", "Wzmocnione pancerze", Branch.ATTACK, 0, false, [], "żołnierze +2% HP na poziom, nowy poziom w każdej epoce"],
	["A3", "Pochodnie smolne", Branch.ATTACK, 0, false, ["G24"], "jednostka Żagwiarz, manewr Podpalenie"],
	["A4", "Taktyka oskrzydlenia", Branch.ATTACK, 0, false, ["A1"], "manewr Oskrzydlenie"],
	["A7", "Strzemię", Branch.ATTACK, 0, true, ["A2", "A43"], "jednostka Jeździec, konnica +25% szybkości, warunek przejścia I → II"],
	["A21", "Ściana tarcz", Branch.ATTACK, 0, false, ["A38"], "jednostka Tarczownik, manewr Osłona (od epoki II)"],
	["A38", "Wyroby skórzane", Branch.ATTACK, 0, false, ["G19"], "budynek Skórnik"],
	["A39", "Drzewcarstwo", Branch.ATTACK, 0, false, [], "budynek Drzewcarz"],
	["A40", "Cięciwy ze ścięgien", Branch.ATTACK, 0, false, ["G18"], "budynek Cięciwiarz"],
	["A41", "Łukmistrzostwo", Branch.ATTACK, 0, false, ["A40"], "budynek Łukmistrz"],
	["A42", "Strzałmistrzostwo", Branch.ATTACK, 0, false, ["G18"], "budynek Grotnik, zapas strzał dla wież"],
	["A43", "Rymarstwo", Branch.ATTACK, 0, false, ["G19"], "budynek Rymarz (siodła, uprząż)"],
	["A44", "Ćwiczenia strzeleckie", Branch.ATTACK, 0, false, ["A41"], "budynek Plac łuczniczy (rekrutacja strzelców)"],
	["A45", "Drużyna", Branch.ATTACK, 0, false, ["A38"], "budynek Dwór drużyny (rekrutacja ciężkich)"],
	["A35", "Balista", Branch.ATTACK, 0, false, ["A2"], "jednostka Balista"],
	["A5", "Drabiny oblężnicze", Branch.ATTACK, 1, false, ["A4"], "manewr Szturm z drabinami, jednostka Drabiniarz"],
	["A6", "Taran okuty", Branch.ATTACK, 1, false, ["A1"], "jednostka Taran, manewr Taranowanie bramy, jednostka Kot"],
	["A22", "Kopia rycerska", Branch.ATTACK, 1, false, ["A7"], "jednostka Kopijnik"],
	["A46", "Przeszywanica", Branch.ATTACK, 1, false, ["A45"], "jednostka Drużynnik"],
	["A47", "Łuk refleksyjny", Branch.ATTACK, 1, false, ["A2"], "jednostka Strzelec z łukiem refleksyjnym (następca Łucznika)"],
	["A36", "Machina naciągowa", Branch.ATTACK, 1, false, ["A35"], "jednostka Perriera"],
	["A64", "Łowcy machin", Branch.ATTACK, 1, false, ["A7"], "manewr konnicy Na machiny"],
	["A48", "Kowalstwo", Branch.ATTACK, 2, false, ["G23"], "budynek Kuźnia: miecze i halabardy z żelaza"],
	["A49", "Płatnerstwo", Branch.ATTACK, 2, false, ["A48"], "budynek Płatnerz: kolczugi i zbroje płytowe z żelaza"],
	["A50", "Szermierka z puklerzem", Branch.ATTACK, 2, false, ["A48"], "jednostka Puklerznik"],
	["A51", "Rycerstwo", Branch.ATTACK, 2, false, ["A49", "A22"], "jednostka Rycerz (następca Kopijnika)"],
	["A8", "Kusza z korbą", Branch.ATTACK, 2, false, ["A2", "A48"], "budynek Warsztat samostrzałów, jednostka Pawężnik (następca Tarczownika), jednostka Kusznik"],
	["A23", "Halabarda", Branch.ATTACK, 2, false, ["A8"], "jednostka Halabardnik (następca Drużynnika)"],
	["A11", "Pozorowany odwrót", Branch.ATTACK, 2, false, ["A7"], "manewr Fałszywy atak"],
	["A9", "Machiny przeciwwagowe", Branch.ATTACK, 2, false, ["A6"], "jednostki Mangonela i Trebusz, manewr Wybicie wyłomu"],
	["A12", "Proch strzelniczy", Branch.ATTACK, 2, true, ["A9"], "warunek przejścia III → IV, broń palna w epoce IV"],
	["A10", "Wieże oblężnicze", Branch.ATTACK, 2, false, ["A5"], "jednostka Wieża oblężnicza, manewr Wieża oblężnicza"],
	["A30", "Sztuka minierska", Branch.ATTACK, 2, false, ["A6"], "jednostka Górnik, manewr Podkop"],
	["A24", "Pika", Branch.ATTACK, 3, false, ["A23"], "jednostka Pikinier (następca Halabardnika)"],
	["A52", "Zaciąg drabów", Branch.ATTACK, 3, false, ["A48"], "jednostka Drab (następca Topornika)"],
	["A53", "Strzelcy konni", Branch.ATTACK, 3, false, ["A8", "A7"], "jednostka Strzelec konny"],
	["A54", "Ogniomistrzostwo", Branch.ATTACK, 3, false, ["A12", "A3"], "jednostka Ogniomistrz: garnki z prochem i smołą"],
	["A55", "Puszkarstwo", Branch.ATTACK, 3, false, ["A12", "A48"], "budynek Puszkarz, jednostka Hakownik (następca Kusznika)"],
	["A13", "Bombardy", Branch.ATTACK, 3, false, ["A12"], "jednostki Taraśnica i Bombarda"],
	["A14", "Kule żeliwne", Branch.ATTACK, 3, false, ["A13"], "jednostka Kolubryna, działa +30% obrażeń przeciw kamieniowi, w epoce V jednostki Moździerz i Kartauna, w epoce VI jednostka Działo 12-funtowe"],
	["A25", "Tabor wozowy", Branch.ATTACK, 3, false, ["A12"], "jednostka Wóz wojenny: ruchoma osłona dla 4 strzelców"],
	["A56", "Hajducy", Branch.ATTACK, 4, false, ["A55"], "jednostka Hajduk (następca Puklerznika)"],
	["A57", "Gwardia", Branch.ATTACK, 4, false, ["A49", "A24"], "jednostka Gwardzista z partyzaną (następca Pikiniera)"],
	["A26", "Kopia husarska", Branch.ATTACK, 4, false, ["A22"], "jednostka Husarz (następca Rycerza): szarży nie łamie Pikinier"],
	["A15", "Muszkiet", Branch.ATTACK, 4, false, ["A13"], "jednostka Muszkieter (następca Hakownika)"],
	["A58", "Gwintówka", Branch.ATTACK, 4, false, ["A15"], "jednostka Strzelec wyborowy: celuje w machiny i strzelców"],
	["A27", "Pistolet kołowy", Branch.ATTACK, 4, false, ["A15"], "jednostki Rajtar (strzał i odjazd) i Dragon (dojeżdża konno, strzela pieszo)"],
	["A17", "Bagnet", Branch.ATTACK, 4, false, ["A15"], "Muszkieter i Fizylier z bliska +20% obrażeń, w epoce VI jednostka Fizylier"],
	["A16", "Szkoła saperów", Branch.ATTACK, 4, false, ["A14"], "jednostka Saper: szybszy Podkop, także pod Bastionem, rozbraja pułapki"],
	["A32", "Petarda", Branch.ATTACK, 4, false, ["A16"], "jednostka Petardier: wysadza bramę albo Barbakan i ginie"],
	["A19", "Kolumna szturmowa", Branch.ATTACK, 5, false, ["A17"], "jednostka Grenadier, w ataku +15 morale oddziałów lekkich i ciężkich"],
	["A29", "Strzelcy lekcy", Branch.ATTACK, 5, false, ["A17"], "jednostka Woltyżer (następca Hajduka)"],
	["A28", "Kirys i lanca", Branch.ATTACK, 5, false, ["A26"], "jednostki Kirasjer (następca Husarza) i Ułan (ściga strzelców)"],
	["A33", "Miny prochowe", Branch.ATTACK, 5, false, ["A32"], "jednostka Minier: mina pod Kazamatą, Bastionem albo murem, Minier ginie"],
	["A34", "Mosty pontonowe", Branch.ATTACK, 5, false, ["A16"], "jednostka Pontonier: most na Fosie zalewowej, także dla machin"],
	["A59", "Bębny wojskowe", Branch.ATTACK, 5, false, ["U8"], "jednostka Dobosz: szybkość ataku i morale oddziałów obok"],
	["A18", "Haubica", Branch.ATTACK, 5, false, ["A16"], "jednostka Haubica, manewr Bombardowanie"],
	["A20", "Artyleria konna", Branch.ATTACK, 5, false, ["A18"], "jednostka Artyleria konna, działa epoki VI rozstawiają się 2× szybciej"],
	["A37", "Rakiety", Branch.ATTACK, 5, false, ["A18"], "jednostka Rakiety: podpalają wnętrze twierdzy"],
	["A60", "Zdobywca", Branch.ATTACK, 0, false, [], "umiejętność władcy: +10% obrażeń w ataku, wyklucza inne umiejętności"],
	["A61", "Łupieżca", Branch.ATTACK, 1, false, ["A60"], "umiejętność władcy: Zdobywca i +15% łupu z PvP"],
	["A62", "Oblegający", Branch.ATTACK, 2, false, ["A61"], "umiejętność władcy: Łupieżca i machiny +15% HP w ataku"],
	["A63", "Wódz-uzdrowiciel", Branch.ATTACK, 2, false, ["S14"], "umiejętność władcy: +10% obrażeń w ataku i leczenie oddziałów; zamiana umiejętności za 500 Zł"],
	["A65", "Pogromca murów", Branch.ATTACK, 3, false, ["A62"], "umiejętność władcy: Oblegający i +15% obrażeń w budynki w ataku"],
	["A66", "Strateg", Branch.ATTACK, 4, false, ["A65"], "umiejętność władcy: Pogromca murów i +10% obrażeń oddziałów z fal 2-4"],
	["O1", "Sypanie kopców", Branch.DEFENSE, 0, true, [], "budynek Gródek stożkowaty, warunek przejścia I → II"],
	["O2", "Zaostrzone pale", Branch.DEFENSE, 0, false, [], "ostrokół +20% wytrzymałości, budynek Kasztelania"],
	["O3", "Fosa z kolcami", Branch.DEFENSE, 0, false, ["O2"], "suchy rów rani wrogów"],
	["O25", "Wysunięte straże", Branch.DEFENSE, 0, false, [], "strefa obrony +1 kratka na poziom"],
	["O33", "Sztuka pułapek", Branch.DEFENSE, 0, false, [], "limit pułapek +4 na poziom, nowy poziom w każdej epoce"],
	["O23", "Gospodarz grodu", Branch.DEFENSE, 0, false, [], "umiejętność władcy: budynki +10% wytrzymałości, wyklucza inne umiejętności"],
	["O24", "Gospodarz grodu II", Branch.DEFENSE, 1, false, ["O23"], "umiejętność władcy: budynki +15% wytrzymałości"],
	["O28", "Gospodarz grodu III", Branch.DEFENSE, 2, false, ["O24"], "umiejętność władcy: budynki +20% wytrzymałości"],
	["O29", "Pan na zamku", Branch.DEFENSE, 2, false, ["S14"], "umiejętność władcy: budynki +15% wytrzymałości i +15 morale załogi; zamiana umiejętności za 500 Zł"],
	["O31", "Niezłomny", Branch.DEFENSE, 3, false, ["O28"], "umiejętność władcy: budynki +20% wytrzymałości i tarcza po przegranej obronie 12 h"],
	["O32", "Mistrz fortyfikacji", Branch.DEFENSE, 4, false, ["O31"], "umiejętność władcy: Niezłomny, a mury, bramy i baszty jeszcze +10% wytrzymałości"],
	["O4", "Zasieki", Branch.DEFENSE, 1, false, ["O3"], "budynek Zasieki: rani i spowalnia konnicę"],
	["O5", "Hurdycje", Branch.DEFENSE, 1, false, ["O1"], "drewniane ganki: obrońcy na stanowisku -10% obrażeń od strzał"],
	["O30", "Wycieczki na machiny", Branch.DEFENSE, 1, false, ["O1"], "zadanie konnicy Na machiny"],
	["O34", "Strzały zapalające", Branch.DEFENSE, 1, false, ["A42"], "łucznicy na murze i wieży +15% obrażeń, podpalają machiny"],
	["O6", "Blanki i krenelaż", Branch.DEFENSE, 2, false, ["G6"], "obrońcy na stanowisku -25% obrażeń od strzał"],
	["O7", "Brona i most zwodzony", Branch.DEFENSE, 2, false, ["O6"], "Brama z broną: po wyłamaniu opada brona (+50% HP), raz"],
	["O8", "Basteja", Branch.DEFENSE, 2, false, ["O6"], "budynek Basteja: odporniejsza, najpierw bije wroga pod murem"],
	["O9", "Machikuły", Branch.DEFENSE, 2, false, ["O5", "O6"], "Mur, baszty i Brama od poz. 11: kamienie ranią wroga pod murem"],
	["O10", "Fosa zalewowa", Branch.DEFENSE, 2, false, ["O3", "O6"], "budynek Fosa zalewowa: Taran nie przejedzie jej bez mostu, piechota idzie wpław; od epoki IV Śluza: moczy wrogom proch"],
	["O26", "Odwody", Branch.DEFENSE, 2, false, ["O6"], "zadanie obrony Rezerwa"],
	["O27", "Ostatnia linia", Branch.DEFENSE, 2, false, ["O26"], "zadanie obrony Odwrót do donżonu"],
	["O11", "Otwory strzelnicze", Branch.DEFENSE, 3, false, ["A12"], "Baszta artyleryjska (od poz. 16): działo, gdy stoi Prochownia"],
	["O12", "Barbakan", Branch.DEFENSE, 3, false, ["O7"], "budynek Barbakan: przedbramie, zburzone staje się szyją pod ostrzałem bramy"],
	["O13", "Mury obniżone i pogrubione", Branch.DEFENSE, 3, false, ["O11"], "Mur obniżony (od poz. 16): -40% obrażeń od kul"],
	["O14", "Szkoła włoska", Branch.DEFENSE, 3, true, ["O11", "O13"], "warunek przejścia IV → V, bastiony w epoce V"],
	["O15", "Okładziny ziemne", Branch.DEFENSE, 4, false, ["O14"], "Kurtyna ziemna z okładziną (Mur od poz. 21): -55% obrażeń od kul"],
	["O16", "Rawelin", Branch.DEFENSE, 4, false, ["O12", "O14"], "budynki Rawelin i Droga kryta: osłona muru i strzelców"],
	["O17", "Krzyżowy ogień", Branch.DEFENSE, 4, false, ["O14"], "Bastion: +25% obrażeń strzał i kul, najpierw bije wrogów pod murem"],
	["O18", "Kontrminy", Branch.DEFENSE, 4, false, ["O15"], "zadanie obrony Kontrminy: Górnik i Saper niszczą podkop pod murem"],
	["O19", "System fortów zewnętrznych", Branch.DEFENSE, 4, true, ["O16", "O17"], "warunek przejścia V → VI"],
	["O20", "Glacis", Branch.DEFENSE, 5, false, ["O19"], "budynek Stok: kule nad nim rykoszetują, a wróg na nim jest odsłonięty"],
	["O21", "Kazamaty sklepione", Branch.DEFENSE, 5, false, ["O17"], "budynek Kazamata: trzy działa, odporna na ogień stromy"],
	["O22", "Reduty", Branch.DEFENSE, 5, false, ["O19"], "budynki Reduta i Fort zewnętrzny przed murami"],
	["G1", "Karczowanie lasu", Branch.ECONOMY, 0, true, [], "+20% drewna, warunek przejścia I → II"],
	["G2", "Żarna", Branch.ECONOMY, 0, false, [], "+15% żywności"],
	["G18", "Łowiectwo", Branch.ECONOMY, 0, false, [], "budynek Chata łowczego"],
	["G19", "Garbarstwo", Branch.ECONOMY, 0, false, ["G18"], "budynek Garbarnia"],
	["G20", "Uprawa lnu", Branch.ECONOMY, 0, false, ["G2"], "budynek Pole lnu"],
	["G21", "Rybołówstwo", Branch.ECONOMY, 0, false, [], "budynek Rybak przy rzece"],
	["G24", "Smolarstwo", Branch.ECONOMY, 0, false, ["G1"], "budynek Smolarnia"],
	["G4", "Kamieniarstwo", Branch.ECONOMY, 0, false, ["G1"], "budynek Kamieniołom"],
	["G28", "Podatki", Branch.ECONOMY, 0, false, [], "budynek Poborca podatkowy: złoto co dobę do skrzyni"],
	["G36", "Organizacja pracy", Branch.ECONOMY, 0, false, [], "budowa i badania -1% czasu na poziom, nowy poziom w każdej epoce"],
	["G30", "Kopalnia złota", Branch.ECONOMY, 0, true, ["G4"], "budynek Kopalnia złota: złoto do skrzyni, warunek przejścia I → II"],
	["G5", "Młyn wodny", Branch.ECONOMY, 1, false, ["G2"], "budynek Młyn: +4–20% żywności (#388)"],
	["G6", "Zaprawa wapienna", Branch.ECONOMY, 1, true, ["G4"], "warunek przejścia II → III"],
	["G29", "Powroźnictwo", Branch.ECONOMY, 1, false, ["G20"], "budynek Powroźnik: lina z lnu dla Taranu i Perriery"],
	["G31", "Złotnictwo", Branch.ECONOMY, 1, true, ["G30", "G6"], "budynek Odlewnia złota: Kopalnia +1 Zł na cykl, warunek przejścia II → III"],
	["G22", "Węglarstwo", Branch.ECONOMY, 2, false, ["G1"], "budynek Mielerz: węgiel drzewny z drewna (#462)"],
	["G23", "Górnictwo rudy", Branch.ECONOMY, 2, false, ["G4", "G22"], "budynek Kopalnia rudy: żelazo z kamienia i węgla (#462)"],
	["G32", "Mennica", Branch.ECONOMY, 2, true, ["G31", "G23"], "Odlewnia złota staje się Mennicą: Kopalnia +2 Zł na cykl, warunek przejścia III → IV"],
	["G7", "Prawo targowe", Branch.ECONOMY, 2, false, ["G5"], "+2% złota Kopalni i Poborcy"],
	["G8", "Trójpolówka", Branch.ECONOMY, 2, false, ["G5"], "+25% żywności"],
	["G9", "Cechy rzemieślnicze", Branch.ECONOMY, 2, false, ["G7"], "budowa -10% czasu"],
	["G10", "Saletra", Branch.ECONOMY, 3, false, ["A12"], "budynki Prochownia i Saletrzarnia: proch i saletra"],
	["G11", "Spichlerz chroniony", Branch.ECONOMY, 3, false, ["G8"], "magazyn chroni 65% zapasów przed łupem PvP zamiast 50%"],
	["G12", "Kopalnie", Branch.ECONOMY, 3, false, ["G4"], "+25% kamienia"],
	["G33", "Bankowość", Branch.ECONOMY, 3, true, ["G32", "G12"], "budynek Kantor: skrzynia złota na 10 dób, warunek przejścia IV → V"],
	["G13", "Wielki piec", Branch.ECONOMY, 4, false, ["G10", "G23"], "budynek Odlewnia dział, podwaja wydobycie żelaza"],
	["G14", "Manufaktury", Branch.ECONOMY, 4, false, ["G9"], "budowa -3% czasu, razem z Cechami -13%"],
	["G15", "Bank i weksle", Branch.ECONOMY, 4, true, ["G33", "G13", "G7"], "Bank z Kantoru: +20% złota Kopalni i Poborcy, łup złota −10%, warunek przejścia V → VI"],
	["G16", "Magazyny kazamatowe", Branch.ECONOMY, 5, false, ["G11"], "budynek Magazyn kazamatowy: chroni od 70% zapasów przed łupem PvP"],
	["G17", "Intendentura", Branch.ECONOMY, 5, false, ["G14"], "szkolenie jednostek trwa 30% krócej"],
	["G25", "Gospodarny", Branch.ECONOMY, 0, false, [], "umiejętność władcy: +10% produkcji, wyklucza inne umiejętności"],
	["G26", "Budowniczy", Branch.ECONOMY, 1, false, ["G25"], "umiejętność władcy: Gospodarny i budowa -10% czasu"],
	["G27", "Kupiec", Branch.ECONOMY, 2, false, ["G26"], "umiejętność władcy: Budowniczy i +10% złota z botów i fal PvE"],
	["G34", "Uczony", Branch.ECONOMY, 3, false, ["G27"], "umiejętność władcy: Kupiec i badania -15% czasu"],
	["G35", "Szafarz", Branch.ECONOMY, 4, false, ["G34"], "umiejętność władcy: Uczony i pojemność magazynów +20%"],
	["U1", "Wiec grodowy", Branch.UTILITY, 0, false, [], "+5 morale załogi, budynek Kapliczka"],
	["U2", "Zielarstwo", Branch.UTILITY, 0, false, [], "10% rannych wraca do służby po bitwie"],
	["U3", "Wiara", Branch.UTILITY, 1, false, ["U1"], "+10 morale załogi, Kapliczka staje się Kaplicą"],
	["U4", "Rogi bojowe", Branch.UTILITY, 1, false, ["U1"], "Rezerwa, Wypad, Na machiny, Odwrót i Gaszenie: załoga 20% szybsza"],
	["U5", "Kodeks rycerski", Branch.UTILITY, 2, false, ["U3"], "morale załogi nie spada poniżej 40, aż oddział straci 75% ludzi"],
	["U6", "Drugi plac budowy", Branch.UTILITY, 2, false, ["U4"], "2 budowy jednocześnie"],
	["U10", "Kwatermistrzostwo", Branch.UTILITY, 2, false, ["U6"], "2 badania jednocześnie"],
	["U13", "Zielarnia", Branch.UTILITY, 2, false, ["U2", "U3"], "budynek Zielarnia, jednostka Cyrulik: leczy rannych w bitwie"],
	["U7", "Szpital", Branch.UTILITY, 2, false, ["U2", "U13"], "budynek Szpital (od poziomu 16 wraca 30% rannych), jednostka Namiot medyka: po wygranym ataku wraca więcej rannych"],
	["U8", "Chorągwie", Branch.UTILITY, 3, false, ["U5"], "+10 morale oddziałów ataku"],
	["U9", "Musztra", Branch.UTILITY, 4, false, ["U8"], "oddziały w ataku: marsz i praca przy manewrach 15% szybsze"],
	["U11", "Chirurgia polowa", Branch.UTILITY, 5, false, ["U7"], "50% rannych wraca do służby po bitwie"],
	["U12", "Ordre de bataille", Branch.UTILITY, 5, false, ["U9"], "+1 oddział w każdej fali ataku"],
	["U14", "Ukochany władca", Branch.UTILITY, 0, false, [], "umiejętność władcy: +10 morale załogi, wyklucza inne umiejętności"],
	["U15", "Ukochany władca II", Branch.UTILITY, 1, false, ["U14"], "umiejętność władcy: +15 morale załogi"],
	["U16", "Ukochany władca III", Branch.UTILITY, 2, false, ["U15"], "umiejętność władcy: +20 morale załogi"],
	["U17", "Charyzma", Branch.UTILITY, 3, false, ["U16"], "umiejętność władcy: +20 morale załogi i +10 morale oddziałów w ataku"],
	["U18", "Żelazna dyscyplina", Branch.UTILITY, 4, false, ["U17"], "umiejętność władcy: Charyzma, a oddziały wycofują się dopiero poniżej 20 morale"],
	["S1", "Tropiciele", Branch.SPECIAL, 0, false, [], "budynek Stanica zwiadu, jednostka Tropiciel, zwiad odsłania 20% zamku przeciwnika"],
	["S2", "Ogniska sygnałowe", Branch.SPECIAL, 0, false, [], "budynek Wieża ogniowa"],
	["S3", "Dom zwiadowców", Branch.SPECIAL, 1, false, ["S1"], "Stanica zwiadu staje się Domem zwiadowców, jednostka Zwiadowca, zwiad +10% zasięgu i szansy"],
	["S4", "Fałszywe ślady", Branch.SPECIAL, 1, false, ["S2"], "jeden oddział załogi zostawia zwiadowcom fałszywy ślad w innym miejscu"],
	["S6", "Fałszywe stanowiska", Branch.SPECIAL, 2, false, ["S4"], "budynek Fałszywe stanowisko: w zwiadzie wygląda jak baszta i daje 2 fałszywe pułapki"],
	["S5", "Doktryna", Branch.SPECIAL, 2, false, ["S3"], "doktryna zamku do wyboru: Rycerska, Murów albo Kupiecka"],
	["S14", "Kancelaria władcy", Branch.SPECIAL, 2, false, ["S5"], "pozwala zamienić umiejętność władcy na silniejszą: A63 albo O29"],
]

## Doktryny: technologie, których cały efekt to premia liczbowa (procent ataku, zasięgu, produkcji albo
## kratki strefy obrony, O25 #342), bez nowych budynków, jednostek i manewrów. Mają wspólny koszt epoki i drożeją z każdą kolejną
## doktryną tej samej epoki (ResearchConfig.doctrine_cost); pozostałe technologie biorą koszt z miejsca w drzewku (ADR 0125).
const DOCTRINES: Array[String] = ["A1", "A2", "G1", "G2", "O25"]
## Doktryny, które da się badać ponownie na kolejne poziomy: gospodarcze (produkcja), ataku (bitwa,
## Battle.tech_level; poziom atakującego przychodzi z serwera w `techs` jako „A1:3”) i O25 Wysunięte
## straże (strefa obrony, DefensePlan.radius; poziom obrońcy bitwa bierze z kopii zamku).
const LEVELED_DOCTRINES: Array[String] = ["A1", "A2", "G1", "G2", "O25"]
## Premia każdego poziomu doktryny ponad pierwszy, w punktach procentowych (poziom 1 to efekt z TECHS).
const DOCTRINE_LEVEL_PERCENT := 5
## Najwyższy poziom doktryny w epoce zamku (indeks = epoka): w epoce I 3, w epoce II 5; epoki III, IV (#607),
## V (#956) i VI (#1084) też 5, jak serwer (`private.doctrine_max_level`).
const DOCTRINE_MAX_LEVEL: Array[int] = [3, 5, 5, 5, 5, 5]
## Technologie z jednym poziomem na epokę (ADR 0244): poziom N od epoki N, z własnym kosztem i czasem
## (ResearchConfig.step_cost, step_time_ms), poza wspólną pulą doktryn. O33 Sztuka pułapek (TrapConfig.tech_bonus)
## i G36 Organizacja pracy (ResearchConfig.work_cut). Serwer: `private.research_age_leveled`.
const AGE_LEVELED: Array[String] = ["A67", "A68", "O33", "G36"]

## Technologie droższe, niż wynika z ich miejsca w drzewku (#39, ADR 0054, ADR 0125): kod → mnożnik kosztu i czasu.
## S14 Kancelaria władcy, U6 Drugi plac budowy (#1250, ADR 0216) i U10 Kwatermistrzostwo (#1253, ADR 0218) kosztują i trwają 3 razy więcej.
const COST_FACTOR := {"S14": 3, "U6": 3, "U10": 3}

## Efekty, które już działają: kod → [surowiec (EconomyConfig.Res), premia do produkcji w %].
const PRODUCTION_BONUS := {
	"G1": [EconomyConfig.Res.WOOD, 20],
	"G2": [EconomyConfig.Res.FOOD, 15],
	"G8": [EconomyConfig.Res.FOOD, 25],
	"G12": [EconomyConfig.Res.STONE, 25],
}

## Ranni po bitwie (#108, ADR 0058): kod → procent poległych, którzy wracają do swojego oddziału (zaokrąglony
## w dół osobno w każdym oddziale, Recruitment.with_wounded). Gdy gracz ma kilka takich technologii, liczy się
## najwyższy procent (Research.wounded_percent), bez sumowania. Serwer ma tę samą tabelę (private.wounded_percent).
const WOUNDED_PERCENT := {"U2": 10, "U11": 50}

static var _rows: Dictionary = {}


static func count() -> int:
	return TECHS.size()


static func has(code: String) -> bool:
	return _row(code).size() > 0


## Kody wszystkich technologii w kolejności z TECHS.
static func codes() -> Array[String]:
	var out: Array[String] = []
	for row: Array in TECHS:
		out.append(row[0] as String)
	return out


## Kody technologii jednej gałęzi w kolejności kafelków.
static func in_branch(branch: int) -> Array[String]:
	var out: Array[String] = []
	for row: Array in TECHS:
		if int(row[2]) == branch:
			out.append(row[0] as String)
	return out


static func tech_name(code: String) -> String:
	var row := _row(code)
	return Lang.t(row[1] as String) if row.size() > 0 else code


static func branch(code: String) -> int:
	var row := _row(code)
	return int(row[2]) if row.size() > 0 else -1


static func age(code: String) -> int:
	var row := _row(code)
	return int(row[3]) if row.size() > 0 else 0


static func is_key(code: String) -> bool:
	var row := _row(code)
	return row.size() > 0 and bool(row[4])


static func requires(code: String) -> Array[String]:
	var out: Array[String] = []
	var row := _row(code)
	if row.size() > 0:
		out.assign(row[5] as Array)
	return out


## Mnożnik kosztu i czasu technologii (COST_FACTOR); zwykła technologia ma 1.
static func cost_factor(code: String) -> int:
	return int(COST_FACTOR.get(code, 1))


## Efekt technologii słowami, jak w notatce.
static func effect(code: String) -> String:
	var row := _row(code)
	return row[6] as String if row.size() > 0 else ""


## Czy technologia jest doktryną (DOCTRINES), czyli drożeje z każdą kolejną doktryną epoki.
static func is_doctrine(code: String) -> bool:
	return DOCTRINES.has(code)


## Czy technologię `code` da się badać na kolejne poziomy (LEVELED_DOCTRINES, AGE_LEVELED).
static func is_leveled(code: String) -> bool:
	return LEVELED_DOCTRINES.has(code) or AGE_LEVELED.has(code)


## Najwyższy poziom technologii `code` w epoce zamku `castle_age`: 1 dla zwykłej technologii.
static func max_level(code: String, castle_age: int) -> int:
	if not is_leveled(code):
		return 1
	if AGE_LEVELED.has(code):
		return clampi(castle_age, 0, DOCTRINE_MAX_LEVEL.size() - 1) + 1
	return DOCTRINE_MAX_LEVEL[clampi(castle_age, 0, DOCTRINE_MAX_LEVEL.size() - 1)]


## Najwyższy poziom doktryny w ogóle (ostatnia epoka), do walidacji zapisu.
static func max_level_any(code: String) -> int:
	return max_level(code, DOCTRINE_MAX_LEVEL.size() - 1)


## Napis epoki, np. „Epoka II”.
static func age_label(tech_age: int) -> String:
	return Lang.t("Epoka %s") % AGE_NUMERALS[clampi(tech_age, 0, AGE_NUMERALS.size() - 1)]


static func _row(code: String) -> Array:
	if _rows.is_empty():
		for row: Array in TECHS:
			_rows[row[0]] = row
	return _rows.get(code, []) as Array
