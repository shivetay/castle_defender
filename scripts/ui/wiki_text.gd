class_name WikiText
extends RefCounted
## Hasła Wiki (#803, ekran z Ustawień): wszystko liczone z danych gry, bez osobnego tekstu do pilnowania.
## Działy: jednostki, budynki, klasy i przewagi (z regułami: drzewce, bełty, dziedzictwo, Odwet), towary, generałowie. Wiki pokazuje wszystkie epoki; hasło ma epokę,
## a panel przygasza te, do których gracz jeszcze nie doszedł. Hasło jednostki: epoka, gdzie się szkoli, ludzie w oddziale
## i koszt miejsca (#919), ciąg produkcyjny (towar → wytwórca → z czego), kogo bije i kto ją kontruje. Liczby są tylko
## w liniach oddziału i kosztu, reszta hasła jest bez liczb (decyzja właścicielki).

enum Section { UNITS, BUILDINGS, CLASSES, GOODS, GENERALS }
## Ikona wiersza na liście: bez ikony, jednostka (PixelIcons.draw_unit_badge) albo towar (PixelIcons.draw_good).
enum Icon { NONE, UNIT, GOOD }

## Wytwórca z kilkoma wyrobami (#981, ADR 0147): skupienie produkcji w Statystykach Dworu.
const FOCUS_TEXT := "Skupienie: w Statystykach Dworu (Produkcja) przelewasz moc budynku na wybrane wyroby. Więcej jednego, mniej pozostałych."
const SECTION_NAMES: Array[String] = ["Jednostki", "Budynki", "Klasy", "Towary", "Generałowie"]
const ENGINEERING_NAME := "inżynieria"
## Pusta lista (font nie ma pauzy).
const NONE := "brak"
## Grupa budynków, które zamek ma od startu (bez kategorii w panelu Buduj).
const STARTING_GROUP := "budynek startowy zamku"
## Reguła Odlewni dział (#960, ADR 0130), której dane nie mówią: hasło Odlewni i Kopalni rudy.
const FOUNDRY_IRON_TEXT := "Gotowa Odlewnia dział podwaja żelazo z każdej Kopalni rudy: 2 żelaza z tego samego kamienia i węgla. Stoi jedna na zamek."
## Saletra (#643, ADR 0183): Prochownia bez Saletrzarni stoi. Hasło obu budynków, saletry i prochu.
const SALTPETRE_TEXT := "Proch robi się z węgla drzewnego i saletry. Bez saletry z Saletrzarni Prochownia stoi."
## Budynek 3×2 obraca się przy stawianiu (#368, BuildingTypes.can_rotate).
const ROTATE_TEXT := "Przy stawianiu przycisk orientacji w kolumnie przełącza budynek między 3×2 a 2×3. Ulepszenie zachowuje to ustawienie."
## Bastion (#959, ADR 0139): grot, szyja, limit i O17, czego dane nie mówią.
const BASTION_TEXT := "Przy stawianiu przycisk orientacji obraca grot o 45° (8 stron); na początku grot patrzy od Dworu. Kurtyna łączy się z Bastionem tylko od szyi, od strony środka zamku. Dwór V.1 pozwala na 2 Bastiony, każdy kolejny poziom Dworu na jeden więcej."
## Machikuły (#445, ADR 0187): reguła walki w haśle Muru, baszt i Bramy.
const MACHICOLATION_TEXT := "Machikuły (O9): od epoki III kamienie z tego umocnienia co chwilę ranią każdego, kto stoi pod murem. Nie zużywają smoły. Kot i Wóz wojenny osłaniają tych, których kryją przed strzałami."
const CROSSFIRE_TEXT := "Krzyżowy ogień (O17): strzały i kule Bastionu biją o 25% mocniej, a Bastion najpierw bije wrogów pod murem."
## Premia za poziom Fosy zalewowej (#1271, ADR 0195).
const WATER_MOAT_TEXT := "W ataku wróg w wodzie jest odsłonięty: strzały i kule obrońcy biją go mocniej, z każdym poziomem fosy bardziej. Na kładce Cieśli i na moście Pontoniera wróg nie jest odsłonięty. Najlepiej działa w zasięgu baszt i strzelców."
## Śluza (#1273, ADR 0196): miejsce, mokry proch i co na niego pomaga.
const SLUICE_TEXTS: Array[String] = ["Postawisz ją tylko bokiem przy Fosie zalewowej.",
		"Działa na całą Fosę zalewową zamku. Z mokrym prochem wróg nie strzela i nie rzuca granatów, tylko bije wręcz, a po wyjściu z wody proch jeszcze schnie: im wyższy poziom, tym dłużej. Łuki, kusze i działa strzelają dalej.",
		"Efekt znika, gdy Śluza padnie. Kładka Cieśli i most Pontoniera pozwalają przejść z suchym prochem."]
## Barbakan (#615, ADR 0200): miejsce, Taran i szyja po zburzeniu.
const BARBICAN_TEXTS: Array[String] = ["Postawisz go tylko przed Bramą, od zewnątrz, dłuższym bokiem przy niej.",
		"Taran najpierw rozbija Barbakan, a dopiero potem bramę. Własna konnica przejeżdża przez niego jak przez bramę.",
		"Zburzony staje się szyją: wróg idzie po niej wolniej i co sekundę traci część zdrowia od obrońców bramy. Szyja działa, dopóki brama stoi."]
## Rawelin (#1256, ADR 0207): miejsce, osłona muru przed kulami, uzbrojenie i limit.
const RAVELIN_TEXTS: Array[String] = ["Stoi osobno przed murami, a grot sam patrzy od Dworu. Kurtyna się z nim nie łączy i nie ma tu stanowisk strzelców.",
		"Póki stoi, kule wroga słabiej biją Mur, Bramę i baszty blisko niego. Drugi Rawelin obok nie osłania mocniej. Gdy padnie, osłona znika.",
		"Strzela z łuków, a po badaniu Otwory strzelnicze i z gotową Prochownią także z działa.",
		"Dwór epoki V pozwala na 1 Rawelin, od V.3 na 2, a od V.5 na 3."]
## Droga kryta (#1257, ADR 0210): miejsce, strzelcy, osłona i odwrót.
const COVERED_WAY_TEXTS: Array[String] = ["Postawisz ją tylko przy Suchym rowie albo Fosie zalewowej: odcinek musi dotykać fosy bokiem. Limit z poziomu Dworu liczy się w kratkach.",
		"W planie obrony ustaw na niej strzelców z zadaniem Obrona odcinka, Obrona murów albo Odwrót do donżonu. Na kratce stoi dwóch. Strzały i kule wroga biją ich słabiej, z każdym poziomem epoki V bardziej, ale wręcz bije się ich normalnie.",
		"Strzelcy nie schodzą z niej do wroga. Z zadaniem Odwrót do donżonu wycofują się przez bramę, gdy wróg podejdzie blisko, a z innymi walczą do końca. Bez bramy w murach nie mają którędy wrócić.",
		"Wróg przechodzi po niej bez zwalniania i nie ma na niej osłony. Nie da się jej zburzyć."]
## Obrona epoki VI (#1085, ADR 0180): rodzaj → zdania, których dane nie mówią.
const AGE_VI_DEFENSE_TEXTS := {
	BuildingTypes.Kind.GLACIS: ["Wróg przechodzi po Stoku bez zwalniania, a w ataku jest na nim odsłonięty: strzały i kule obrońcy biją go mocniej, z każdym poziomem bardziej. Kula, która tuż przed celem leci nad Stokiem, traci część siły na budynku. Dwa Stoki pod rząd nie działają mocniej. Nie da się go zburzyć."],
	BuildingTypes.Kind.CASEMATE: ["Stoi w linii muru, a kurtyna łączy się z nią z każdej strony, bez obracania. Strzela z łuków, a po badaniu Otwory strzelnicze i z gotową Prochownią także z trzech dział. Mangonela słabo kruszy jej sklepienie, ale granaty Grenadiera biją ją mocniej.",
			"Dwór epoki VI pozwala na 2 Kazamaty, każdy kolejny poziom Dworu na jedną więcej."],
	BuildingTypes.Kind.REDOUBT: ["Stoi osobno przed murami: kurtyna się z nią nie łączy i nie ma tu stanowisk strzelców. Działo (po badaniu Otwory strzelnicze) ma własny zapas prochu, więc strzela bez Prochowni. Granaty Grenadiera biją ją mocniej.", OUTWORK_LIMIT_TEXT],
	BuildingTypes.Kind.LUNETTE: ["Stoi osobno przed murami, a grot sam patrzy od Dworu. Strzela z łuków i z działa, które sięga dalej niż w basztach. Działo wymaga badania Otwory strzelnicze i gotowej Prochowni.", OUTWORK_LIMIT_TEXT],
}
const OUTWORK_LIMIT_TEXT := "Dwór epoki VI pozwala na 1 taki budynek, od VI.3 na 2, a od VI.5 na 3. Reduty i Forty zewnętrzne liczą się osobno."
## Limit budynków produkcji i Magazynu (#1025, ADR 0145) i wytwórców (ADR 0150): liczby z BuildConfig.COUNT_LIMITS i BUILDING_SLOT_GOLD.
const COUNT_LIMIT_TEXT := "Limit tych budynków rośnie z epoką Dworu: %s w epokach od I do VI. Do limitu liczą się place budowy i ruiny, a rozbiórka zwalnia miejsce."
## Wytwórcy (ADR 0150): ten sam limit w każdej epoce.
const FLAT_LIMIT_TEXT := "Na zamku stanie najwyżej %d takich budynków, w każdej epoce Dworu. Do limitu liczą się place budowy i ruiny, a rozbiórka zwalnia miejsce."
const BUILDING_SLOT_TEXT := "Gdy dojdziesz do limitu, w panelu Buduj dokupisz za złoto najwyżej %d miejsca ponad limit (%s). Kupione miejsce działa w każdej epoce do końca sezonu."
## Podświetlenie budynków jednego rodzaju (#1224, KindHighlight) w hasłach budynków, których stawia się kilka.
const SHOW_KIND_TEXT := "Pokaż wszystkie na karcie budynku albo Pokaż w panelu Buduj podświetla na mapie wszystkie twoje budynki tego rodzaju, z poziomami. Dotknięcie pustego miejsca wraca do zwykłego widoku."
## Limit nagród za fale Oblężenia (#1156, ADR 0104): bez liczb, stan pokazuje okno Oblężenia.
const WAVE_LIMIT_TEXT := "Po samouczku nagrodę daje tylko część wygranych fal w ciągu doby. Okno Oblężenia pokazuje, ile nagród już było i za ile wróci następna. Bez nagrody też możesz walczyć dalej."
## Paczki złota za pieniądze (#894, ADR 0167) w haśle Targu.
const PURCHASE_TEXT := "Gdy Targ sprzedaje złoto za pieniądze, paczki są w zakładce Złoto, pod darmowymi ofertami. Potrzebujesz do nich konta Google. Każda paczka ma limit na tydzień, a całe kupione złoto limit na sezon. Złoto przepada z końcem sezonu, także kupione. Anulowany zakup nic nie kosztuje, a opłacony dotrze do zamku, nawet gdy zamkniesz grę."
## Kasztelania (#711, ADR 0226): lista ruin i odcinki bez Kontrmin.
const DAMAGE_LIST_TEXT := "Przycisk Zniszczenia na karcie Kasztelanii pokazuje budynki zniszczone w ataku innego gracza i czas ich odbudowy. Dotknięty wiersz prowadzi do budynku na mapie. Przycisk Odbuduj od razu odbudowuje wszystkie ruiny za złoto; bez opłaty odbudują się same."
const MINE_RISK_TEXT := "Po badaniu Kontrminy przycisk Sprawdź w Kasztelanii zaznacza też na złoto odcinki muru, Bastiony i Kazamaty, pod którymi żaden oddział z Kontrminami nie usłyszy podkopu ani miny."
## Wóz taborowy (#1377, ADR 0245): dołączany do wyprawy zamiast oddziału.
const ATTACHED_TEXT := "Nie broni zamku i nie idzie jako oddział. Dołączasz go na Składzie wyprawy przyciskami - i +, bez zajmowania miejsca oddziału. Im późniejsza epoka, tym więcej wozów weźmie jedna wyprawa. Po wygranej wszystkie wracają z łupem, a po przegranej wszystkie przepadają."
## Zakładka Czas (ShopPanel.Tab.TIME) w haśle Targu.
const TIME_TAB_TEXT := "Skrócenia budowy są w Targu, w zakładce Czas."
## Wóz kupca (#268, ADR 0120, push #1013): reguła spoza danych gry w haśle Targu.
## Nagrody PvP za reklamę (ADR 0144): ochrona Magazynu i talon na zwiad z Chaty tropicieli.
const GUARD_AD_TEXT := "Gdy gra pokazuje reklamy, w prawym dolnym rogu karty Magazynu stoi pieczęć: reklama raz na dobę chroni przez %d h %d%% zapasów przed łupem zamiast %d%%. Napastnik tego nie widzi, a w trakcie ochrony karta pokazuje jej czas."
## Odwaga z Karczmy (#525, ADR 0242), w haśle Karczmy i w haśle Morale.
const COURAGE_TEXT := "Karczma w twoim zamku daje załodze odwagę. Oddział, którego morale spadnie poniżej progu, walczy jeszcze chwilę, zanim się wycofa. Im wyższy poziom, tym dłużej. Działa raz na oddział w bitwie i tylko w obronie, także po zburzeniu Karczmy. Kufel nad odznaką znaczy, że odwaga trwa."
## Ochrona zapasów (#609, #1086, ADR 0233, BattleResult.protected_percent), w hasłach obu magazynów.
const PROTECTION_TEXT := "Magazyn chroni %d%% zapasów przed łupem PvP, a po badaniu Spichlerz chroniony %d%%. Magazyn kazamatowy chroni %d%% i o %d%% więcej na każdym poziomie. Liczy się najwyższa ochrona, bez sumowania, także z pieczęcią reklamy. Gdy zamek sam chroni tyle co reklama albo więcej, pieczęć znika."
const VOUCHER_AD_TEXT := "Gdy gra pokazuje reklamy, w Wyprawie po dotknięciu Zwiadu stoi pieczęć: reklama daje talon. Następny zwiad na gracza ma pewny sukces, a koszt zapłacony przy wysyłce wraca do skarbca."
## Limit pułapek z Warsztatu oblężniczego (#1120, TrapConfig.WORKSHOP_LIMIT_MAX).
const WORKSHOP_TRAPS_TEXT := "Każdy poziom gotowego Warsztatu machin podnosi limit pułapek w obronie o 1, najwyżej o %d. Po rozbiórce Warsztatu pułapki ponad limit znikają bez zwrotu kosztu."
## Fałszywe stanowisko (S6) i fałszywy ślad (S4, #448, ADR 0188).
const DECOY_TOWER_TEXT := "W raporcie zwiadu i w trakcie ataku przeciwnik widzi zwykłą basztę, ty widzisz drewnianą makietę. Makieta nie strzela, nie potrzebuje załogi i jest dużo słabsza od baszty. Nie da się jej ulepszyć."
const DECOY_TRAPS_TEXT := "Każda gotowa makieta daje %d fałszywe pułapki ponad limit, za darmo. Stawiasz je na ekranie Obrona: Pułapki, potem Fałszywe. Zwiad widzi je jak prawdziwe, w bitwie nie działają. Najwyżej %d makiety na zamek."
const TRACE_TEXT := "Po badaniu Fałszywe ślady przycisk Ślad na ekranie Obrona wskazuje miejsce, w którym zwiad zobaczy wybrany oddział. Prawdziwego miejsca i trasy patrolu raport nie pokaże, a w bitwie oddział stoi tam, gdzie go postawisz. Zamek ma jeden ślad."
## Miejsca w armii z Kwater, Dworu drużyny, Placu łuczniczego i Masztalni (ADR 0168, RecruitmentConfig.ARMY_PER_LEVEL).
const ARMY_PLACES_TEXT := "Każdy poziom gotowego budynku podnosi limit armii o %d miejsca. Liczy się każdy taki budynek na zamku."
## Ekran Zwiady (ScoutPanel) z karty Stanicy zwiadu.
const SCOUT_LIST_TEXT := "Przycisk z okiem na karcie budynku otwiera Zwiady: zwiad w drodze z czasem powrotu i ostatnie raporty. Gdy zwiad wróci, oko pojawia się też przy portrecie: raport z przyciskami Atakuj i Odrzuć. Raport starcza na jeden atak: po nim zwiad na ten zamek trzeba wysłać od nowa. Raport o graczu jest ważny dobę."
## Budynki złota (#1036, ADR 0148): poziomy po 3 na epokę i złoto za poziom (BuildConfig.GOLD_LEVELS_PER_AGE).
const GOLD_BUILDING_TEXT := "Budynek złota: %d poziomy na epokę Dworu, a każdy poziom kosztuje też złoto."
## Cel zwiadu w Wyprawie (ADR 0162): zasady serwera, czego dane nie mówią.
const SCOUT_TARGET_TEXT := "Zwiad na gracza idzie tylko tam, gdzie możesz teraz zaatakować. Ostatnio zwiadowany gracz stoi pierwszy w Wyprawie, także po Losuj. Znika na czas, gdy nie możesz go zaatakować."
## Zasięg zwiadu z poziomu budynku i jeden budynek zwiadu na zamek (#392): liczby z ScoutConfig.
const SCOUT_RANGE_TEXT := "Każdy poziom Stanicy zwiadu ponad pierwszy odsłania o %d%% zamku więcej, razem najwyżej %d%%. Liczy się poziom z chwili wysłania zwiadu."
## Jedyny na zamek budynek, którego opis tego nie mówi: budynki zwiadu (#392) i Kasztelania.
const ONE_BUILDING_TEXT := "W zamku stoi tylko jeden taki budynek."
## Kopalnia złota (#1036): cykle i skrzynia z GoldMine, wspólny odbiór z Poborcą, czego dane nie mówią.
const GOLD_MINE_TEXT := "Złoto liczy serwer za pełne cykle: na poziomie 1 co 24 h, na 2 co 16 h, od 3 co 8 h, po %d Zł, a od poziomu 4 każdy poziom daje +%d Zł na cykl. Zmiana poziomu zamyka cykl w toku."
## Odlewnia złota (#1038) i Mennica (#1039): premie do cyklu Kopalni (GoldMine.FOUNDRY_GOLD, MINT_GOLD) w obu hasłach.
const GOLD_FOUNDRY_TEXT := "Gotowa Odlewnia złota dokłada %d Zł do każdego cyklu Kopalni złota, więc na poziomach 1–3 Kopalnia daje %d Zł zamiast %d. Postawienie albo rozbiórka Odlewni zamyka cykl Kopalni w toku, jak zmiana poziomu."
const MINT_TEXT := "Od poziomu %s (epoka III) Odlewnia staje się Mennicą, a przebudowa wymaga badania o tej samej nazwie. Mennica dokłada %d Zł do każdego cyklu Kopalni, więc na poziomach 1–3 Kopalnia daje %d Zł. Przebudowa na Mennicę też zamyka cykl Kopalni w toku. Mennica rośnie dalej z Dworem."
const GOLD_CHEST_TEXT := "Złoto czeka w skrzyni przy portrecie władcy, wspólnej z Poborcą podatkowym: jeden odbiór zbiera oba. Skrzynia mieści %d dób, a z gotowym Kantorem %d."
## Kantor (#1040, ADR 0148): pojemność skrzyni (TaxCollector.cap_days) i co się dzieje przy jej zmianie, w haśle Kantora.
const EXCHANGE_TEXT := "Gotowy Kantor powiększa skrzynię złota Poborcy podatkowego i Kopalni złota z %d do %d dób. Postawienie albo rozbiórka Kantora zamyka dobę Poborcy i cykl Kopalni w toku (niepełne przepadają), ale złoto, które już wpadło do skrzyni, zostaje do odbioru."
## Bank (#1041, ADR 0148): premia złota (TaxCollector.BANK_PERCENT, dodawana do podatku) i łup złota z zamku
## (BattleResult.BANK_GOLD_LOOT_PERCENT), w hasłach Kantora, Poborcy i Kopalni.
const BANK_TEXT := "Od poziomu %s (epoka V) Kantor staje się Bankiem, a przebudowa wymaga badania Bank i weksle. Bank dokłada %d%% złota Poborcy podatkowego i Kopalni złota, a z podatkiem się sumuje (%s podatku i Bank to %s). Napastnik, który złupi twój zamek, bierze tylko %d%% złota, które wziąłby bez Banku. Przebudowa na Bank zamyka dobę Poborcy i cykl Kopalni w toku. Bank rośnie dalej z Dworem."
## Prawo targowe (#449, G7): premia złota (TaxCollector.MARKET_PERCENT), w hasłach Poborcy i Kopalni.
const MARKET_LAW_TEXT := "Badanie Prawo targowe (epoka III) dokłada %d%% złota Poborcy podatkowego i Kopalni złota i sumuje się z podatkiem i Bankiem. Doba Poborcy i cykl Kopalni w toku liczą się dalej."
## O34 (ADR 0246) w haśle Grotnika, który daje strzały.
const FIRE_ARROWS_TEXT := "Badanie Strzały zapalające działa na łuczników obrońcy, którzy stoją na murze, wieży albo donżonie: ich strzały mocniej ranią i podpalają drewniane machiny oraz Żagwiarza. Kusznicy i strzelcy z bronią palną z niego nie korzystają. Z pułapką Płonące strzały się nie sumuje, działa mocniejsza premia."
## Szturm epok V i VI (ADR 0248): w hasłach jednostek z BattleConfig.siege_percent i w haśle Prochowni.
const MODERN_SIEGE_TEXT := "Budynki w zamkach epok V i VI burzy dużo szybciej niż jednostki wcześniejszych epok. Budynki wcześniejszych epok bije jak dotąd."
const MODERN_ARTILLERY_TEXT := "Najszybciej ze wszystkich burzy budynki w zamkach epok V i VI. Budynki wcześniejszych epok bije jak dotąd."
const MODERN_GUNS_TEXT := "W zamku z Dworem epoki V działa ranią wroga słabiej niż we wcześniejszych epokach, a w epoce VI jeszcze słabiej, bo jest ich dużo więcej."
## A67 i A68 (ADR 0244) w haśle budynku, który bada Atak.
const SOLDIER_TECHS_TEXT := "Badania Ostrzenie broni i Wzmocnione pancerze wzmacniają żołnierzy w ataku i w obronie: pierwsze zwiększa obrażenia w jednostki, drugie wytrzymałość. Nie działają na machiny i pomocników, a na budynki broń bije jak dotąd. W każdej epoce zbadasz jeden kolejny poziom."
## Technologie z poziomem na epokę (ADR 0244): O33 w haśle Dworu i Warsztatu machin, G36 w haśle Dworu.
const TRAP_TECH_TEXT := "Badanie Sztuka pułapek podnosi limit pułapek o %d na każdy poziom. W każdej epoce zbadasz jeden kolejny poziom."
const WORK_TECH_TEXT := "Badanie Organizacja pracy skraca budowę i następne badania o %d%% na każdy poziom. W każdej epoce zbadasz jeden kolejny poziom."
## Cechy rzemieślnicze i Manufaktury (#1249, #1251, BuildConfig.TECH_TIME_CUT), w haśle Dworu.
const BUILD_TIME_TEXT := "Badanie Cechy rzemieślnicze (epoka III) skraca budowę i ulepszanie budynków, także Dworu, o %d%%, a Manufaktury (epoka V) dokładają %d%%. Zlecenia złożone wcześniej trwają tyle co dotąd."
## Drugi plac budowy (U6, #1250, ADR 0216), w haśle Dworu.
const SECOND_SITE_TEXTS: Array[String] = [
	"Badanie Drugi plac budowy (epoka III) pozwala budować dwie rzeczy naraz, także Dwór. Miejsc czekających w kolejce jest tyle samo.",
	"Skrócenie budowy ze sklepu, z reklamy i z Daru władcy dostaje ta budowa, której zostało więcej czasu.",
]
## Kwatermistrzostwo (U10, #1253, ADR 0218), w haśle Dworu, bo tam bada się Użyteczne.
const SECOND_RESEARCH_TEXTS: Array[String] = [
	"Badanie Kwatermistrzostwo (epoka III) pozwala prowadzić dwa badania naraz, także z jednej gałęzi. Kolejka badań jest dla nich wspólna.",
	"Umiejętności władcy nie czekają w kolejce i nie bada się dwóch naraz.",
]
## Podatek Poborcy (#1037, ADR 0148): stawki, kara morale i blokada 24 h, czego dane nie mówią.
const TAX_RATE_TEXT := "W lewym dolnym rogu karty Poborcy ustawisz podatek: %s złota Poborcy (nie Kopalni). Każdy punkt procentowy to %d morale załogi mniej na start każdej bitwy obrony (%s to %d). Stawkę trzyma serwer: w ataku gracza obowiązuje ta z chwili, gdy przeciwnik wylosował twój zamek, a późniejsza zmiana tej bitwy nie dotyczy. Zmiana zamyka bieżącą dobę (niepełna przepada), a następną zmianę zrobisz po %d h."
## Zdanie w haśle machiny (#535): bez liczb, stawki są w haśle Utrzymanie machin.
const SIEGE_UNIT_TEXT := "Utrzymanie w złocie co dobę: bez złota nie idzie do ataku, ale broni (hasło Utrzymanie machin)."
const MERCHANT_TEXT := "Czasem na Targu staje Wóz kupca z ofertami specjalnymi, innymi niż w Targu. Dotknij wozu, żeby je zobaczyć. Niektóre kupisz za złoto, inne odbierzesz za obejrzenie reklamy. Każdą weźmiesz raz na wizytę, a wóz odjeżdża o czasie podanym w jego oknie. O przyjeździe i o godzinie przed odjazdem powie powiadomienie (przełącznik Wóz kupca w Ustawieniach, w Powiadomieniach)."


## Hasło: tytuł, epoka (0 = I; -1: bez epoki), ikona na liście i akapity treści (panel łamie je na szerokość).
class Entry:
	var title := ""
	var age := -1
	var icon: int = Icon.NONE
	var icon_id := -1
	var body: PackedStringArray = []

	func _init(t: String, a: int, i: int = Icon.NONE, id: int = -1) -> void:
		title = t
		age = a
		icon = i
		icon_id = id


## Zakup władcy za pieniądze (#1217, ADR 0192) w haśle Wikingowie, tylko w czasie sprzedaży.
const RULER_SALE_TEXT := "W Targu, w zakładce Władcy, kupisz wikinga za pieniądze, raz na konto. Zwrot pieniędzy zabiera kupionego władcę, a zamek zostaje z Kasztelanem."
## To samo przy Mieszku i Janie (#1357): ofertą jest portret.
const PORTRAIT_SALE_TEXT := "W Targu, w zakładce Władcy, kupisz portret za pieniądze. Pierwszy daje też władcę i jego dekoracje, a drugi tego samego władcy jest tańszy. Zwrot pieniędzy zabiera portret, a z ostatnim także władcę, a zamek zostaje z Kasztelanem."


## Hasła działu `section` w kolejności listy. Hasło o wikingach jest tylko dla gracza, który ma któregoś z nich
## (wśród posiadanych władców ze stylem `vikings`) albo może go kupić (`sold`, #1217), a hasło o Mieszku i Janie
## (#1352, #1357) tak samo dla nich. Hasła o władcach testerów (#1390), pustyni (#1406) i krzyżowcach (#1428) widzi tylko ich posiadacz.
static func entries(section: int, vikings: Array[String] = [], sold: Array[String] = []) -> Array[Entry]:
	match section:
		Section.UNITS:
			return unit_entries()
		Section.BUILDINGS:
			return building_entries()
		Section.CLASSES:
			var out := class_entries()
			if vikings.any(Rulers.is_viking) or sold.any(Rulers.is_viking):
				out.append(viking_entry(vikings, sold))
			var polish := func(id: String) -> bool: return id in [Rulers.MIESZKO, Rulers.JAN]
			if vikings.any(polish) or sold.any(polish):
				out.append(polish_entry(vikings, sold))
			if vikings.any(Rulers.is_tester):
				out.append(tester_entry(vikings))
			if vikings.any(Rulers.is_desert):
				out.append(desert_entry(vikings))
			if vikings.any(Rulers.is_crusader):
				out.append(crusader_entry(vikings))
			if vikings.any(Rulers.is_japan):
				out.append(japan_entry(vikings))
			return out
		Section.GOODS:
			return good_entries()
		Section.GENERALS:
			return general_entries()
	return []


const ROMAN: Array[String] = ["I", "II", "III", "IV", "V", "VI"]


## Napis epoki do wiersza listy, np. „E. III”.
static func age_tag(age: int) -> String:
	return "" if age < 0 else Lang.t("E. %s") % ROMAN[clampi(age, 0, Ages.COUNT - 1)]


static func _join(names: PackedStringArray) -> String:
	return Lang.t(NONE) if names.is_empty() else ", ".join(names)


# --- Jednostki ---------------------------------------------------------------------------------

## Jednostki od epoki I do ostatniej, w każdej epoce w kolejności UnitTypes.
static func unit_order() -> Array[int]:
	var out: Array[int] = []
	for age in Ages.COUNT:
		for unit in UnitTypes.count():
			if UnitTypes.age(unit) == age:
				out.append(unit)
	return out


static func unit_entries() -> Array[Entry]:
	var out: Array[Entry] = []
	for unit in unit_order():
		var e := Entry.new(UnitTypes.unit_name(unit), UnitTypes.age(unit), Icon.UNIT, unit)
		e.body = unit_body(unit)
		out.append(e)
	return out


## Nazwa klasy jednostki, z inżynierią dla machin (UnitTypes.ENGINEERING).
static func class_name_of(unit: int) -> String:
	var c := UnitTypes.unit_class(unit)
	return Lang.t(ENGINEERING_NAME) if c == UnitTypes.ENGINEERING else Lang.t(RecruitmentConfig.CLASS_NAMES[c])


static func unit_body(unit: int) -> PackedStringArray:
	var out: PackedStringArray = []
	out.append(Lang.t("%s, klasa %s.") % [Ages.age_name(UnitTypes.age(unit)), class_name_of(unit)])
	var kind := UnitTypes.building(unit)
	out.append(Lang.t("Szkoli się w: %s.") % (BuildingTypes.name_of(kind, null, UnitTypes.min_building_level(unit))
			if kind >= 0 else Lang.t(NONE)))
	var tech := UnitTypes.required_tech(unit)
	if not tech.is_empty():
		out.append(Lang.t("Wymaga badania: %s.") % TechTree.tech_name(tech))
	var prev := UnitTypes.predecessor(unit)
	if prev >= 0:
		out.append(Lang.t("Rozwija się z: %s.") % UnitTypes.unit_name(prev))
	var next := UnitTypes.successor(unit)
	if next >= 0:
		out.append(Lang.t("Rozwija się w: %s.") % UnitTypes.unit_name(next))
	if not UnitTypes.is_support(unit):
		out.append(squad_line(unit))
	out.append_array(chain_lines(unit))
	if not UnitTypes.is_support(unit):
		out.append_array(counter_lines(unit))
	if UnitTypes.is_support(unit):
		out.append(Lang.t("Jednostka spoza armii: nie zajmuje miejsc w limicie, nie broni zamku. Głód jej nie zabiera."))
	elif UnitTypes.ATTACHED.has(unit):
		out.append(Lang.t(ATTACHED_TEXT))
	elif UnitTypes.SCOUT_ONLY.has(unit):
		out.append(Lang.t("Tylko zwiad: nie idzie do ataku i nie broni zamku."))
	elif not UnitTypes.in_defense(unit):
		out.append(Lang.t("Tylko w ataku: nie broni zamku."))
	var siege := siege_text(unit)
	if not siege.is_empty():
		out.append(Lang.t(siege))
	if SiegeUpkeep.rate(unit) > 0:
		out.append(Lang.t(SIEGE_UNIT_TEXT))
	return out


## Zdanie o burzeniu budynków epok V i VI (ADR 0248); puste, gdy jednostka nie ma tej premii (epoki I–IV, petarda, mina,
## pomocnicy i jednostki, które nie walczą).
static func siege_text(unit: int) -> String:
	if BattleConfig.siege_percent(unit, Ages.COUNT * Ages.LEVELS_PER_AGE) == 100 or UnitTypes.attack(unit) <= 0 \
			or UnitTypes.is_support(unit) or UnitTypes.ATTACHED.has(unit) or UnitTypes.SCOUT_ONLY.has(unit) \
			or AttackPlan.is_helper(unit):
		return ""
	return MODERN_ARTILLERY_TEXT if BattleConfig.ARTILLERY.has(unit) else MODERN_SIEGE_TEXT


## Oddział jednostki (#919): do ilu miejsc, ilu ludzi na miejsce i ilu w pełnym oddziale (RecruitmentConfig.men);
## machiny i wozy w sztukach.
static func squad_line(unit: int) -> String:
	if RecruitmentConfig.PIECE_UNITS.has(unit):
		return Lang.t("Oddział: do %d sztuk.") % RecruitmentConfig.SQUAD_SIZE
	if RecruitmentConfig.squad_size(unit) == 1:
		return Lang.t("Oddział: 1 miejsce, ludzi: %d.") % RecruitmentConfig.men(unit, 1)
	return Lang.t("Oddział: do %d miejsc po %d ludzi, pełny to %d ludzi.") % [RecruitmentConfig.SQUAD_SIZE,
			RecruitmentConfig.men_per_unit(unit), RecruitmentConfig.men(unit, RecruitmentConfig.SQUAD_SIZE)]


## Koszt z ilościami: surowce, potem towary, np. „Żywność 15, Łuk 1, Strzały 30”.
static func cost_text(res: Dictionary, goods: Dictionary) -> String:
	var parts: PackedStringArray = []
	for r: int in res:
		parts.append("%s %d" % [Lang.t(EconomyConfig.NAMES[r]), int(res[r])])
	for g: int in goods:
		parts.append("%s %d" % [Lang.t(GoodsConfig.NAMES[g]), int(goods[g])])
	return _join(parts)


## Koszt jednego miejsca (#919, jak w panelu szkolenia), a potem ciąg produkcyjny bez liczb: każdy towar z wytwórcą
## i tym, z czego go robi. Towary z kosztu w zamku epoki jednostki; jednostka, która w późniejszej epoce płaci innym
## towarem (UnitTypes.AGE_GOODS_COST), ma dopisek z ilościami.
static func chain_lines(unit: int) -> PackedStringArray:
	var out: PackedStringArray = []
	var goods := UnitTypes.goods_cost(unit, UnitTypes.age(unit))
	var label := Lang.t("Koszt sztuki: %s.") if RecruitmentConfig.PIECE_UNITS.has(unit) else Lang.t("Koszt miejsca: %s.")
	out.append(label % cost_text(UnitTypes.resource_cost(unit), goods))
	if goods.is_empty():
		out.append(Lang.t("Towary: brak."))
	for good: int in goods:
		out.append(good_chain(good, UnitTypes.age(unit)))
	if UnitTypes.AGE_GOODS_COST.has(unit):
		var row: Array = UnitTypes.AGE_GOODS_COST[unit]
		out.append(Lang.t("W zamku epoki %s zamiast tego: %s.") % [ROMAN[int(row[0])], cost_text({}, row[1] as Dictionary)])
	return out


## Jedna linia ciągu w epoce `age`: „Łuk: Łukmistrz, z: Drewno, Cięciwa.”
static func good_chain(good: int, age: int) -> String:
	var inputs := good_inputs(good, age)
	var maker := GoodsConfig.producer_name(good)
	if inputs.is_empty():
		return "%s: %s." % [Lang.t(GoodsConfig.NAMES[good]), maker]
	return Lang.t("%s: %s, z: %s.") % [Lang.t(GoodsConfig.NAMES[good]), maker, ", ".join(inputs)]


## Wejścia (surowce i towary) przepisów, które dają towar `good` do epoki `age` (próg poziomu przepisu), bez powtórzeń;
## np. strzały w epoce I są z kości, a od epoki III także z żelaza.
static func good_inputs(good: int, age: int = Ages.COUNT - 1) -> PackedStringArray:
	var out: PackedStringArray = []
	for row: Array in GoodsConfig.RECIPES:
		if not (row[5] as Dictionary).has(good) or Ages.of_level(int(row[1])) > age:
			continue
		for r: int in row[3] as Dictionary:
			if not out.has(Lang.t(EconomyConfig.NAMES[r])):
				out.append(Lang.t(EconomyConfig.NAMES[r]))
		for g: int in row[4] as Dictionary:
			if not out.has(Lang.t(GoodsConfig.NAMES[g])):
				out.append(Lang.t(GoodsConfig.NAMES[g]))
	return out


## Kogo jednostka bije i kto ją kontruje, klasami (szczegóły w dziale Klasy), plus drzewce i bełty.
static func counter_lines(unit: int) -> PackedStringArray:
	var out: PackedStringArray = []
	if UnitTypes.unit_class(unit) == UnitTypes.ENGINEERING:
		out.append(Lang.t("Machina: bez przewag klas, bije budynki i umocnienia."))
		if BattleConfig.DEPLOY_UNITS.has(unit):
			out.append(Lang.t("Rozstawia się: po każdym ruchu stoi chwilę, zanim strzeli."))
		if BattleConfig.CANISTER_UNITS.has(unit):
			out.append(Lang.t("Kartacze: wrogów tuż przed sobą bije przed budynkami, z odłamkami wokół celu."))
		if BattleConfig.KEEP_SPARING.has(unit):
			out.append(Lang.t("Bije budynki za murami, ale nigdy Donżon."))
		if BattleConfig.TOWER_BREAKERS.has(unit):
			out.append(Lang.t("Kruszy mury, bramy, baszty, Bastion i dzieła przed murem. W jednostki nie strzela."))
		if UnitTypes.in_defense(unit) and AttackPlan.unit_can(AttackPlan.Manoeuvre.MINE, unit):
			out.append(Lang.t("Kontrminy: w obronie po badaniu niszczy podkopy pod murem."))
		if BattleConfig.SAPPERS.has(unit):
			out.append(Lang.t("Podkop: kopie szybciej niż Górnik i jako jedyny podkopie Bastion."))
			out.append(Lang.t("Rozbraja pułapki obok siebie, zanim wejdą w nie inni."))
		if BattleConfig.PETARDIERS.has(unit):
			out.append(Lang.t("Petarda: raz wysadza bramę albo Barbakan i ginie w wybuchu. Najpierw bije Barbakan."))
			out.append(Lang.t("Mokry proch: po Fosie zalewowej zamku ze Śluzą czeka pod bramą, aż proch wyschnie."))
		if BattleConfig.POWDER_MINERS.has(unit):
			out.append(Lang.t("Mina: raz wysadza Kazamatę, Bastion albo mur i ginie w wybuchu. Zabity wcześniej nie wysadzi niczego."))
			out.append(Lang.t("Bez rozkazu idzie pod najbliższą dostępną Kazamatę albo Bastion, a bez nich pod mur. Podkop wskazuje mu konkretny budynek."))
			out.append(Lang.t("Kontrminy niszczą minę, zanim wybuchnie. Mokry proch: Minier czeka, aż proch wyschnie."))
		if unit == UnitTypes.Unit.PONTONEER:
			out.append(Lang.t("Most: na Fosie zalewowej, dla ludzi i machin. Nie spowalnia, chroni proch i stoi do końca bitwy. Wróg go nie zniszczy."))
		if BattleConfig.SCATTER_UNITS.has(unit):
			out.append(Lang.t("Rozrzut: spada blisko celu, nie zawsze w cel, i podpala drewno."))
		return out
	var strong: PackedStringArray = []
	for c in UnitTypes.strong_against(unit):
		strong.append(Lang.t(RecruitmentConfig.CLASS_NAMES[c]))
	if UnitTypes.ARMOR_PIERCING.has(unit) and not strong.has(Lang.t(RecruitmentConfig.CLASS_NAMES[RecruitmentConfig.UnitClass.HEAVY])):
		strong.append(Lang.t(RecruitmentConfig.CLASS_NAMES[RecruitmentConfig.UnitClass.HEAVY]))
	var weak: PackedStringArray = []
	for c in UnitTypes.weak_against(unit):
		weak.append(Lang.t(RecruitmentConfig.CLASS_NAMES[c]) + (" " + Lang.t("(drzewce)") if c == RecruitmentConfig.UnitClass.LIGHT
				and UnitTypes.unit_class(unit) == RecruitmentConfig.UnitClass.FAST else ""))
	if not BattleConfig.DRUMMERS.has(unit):
		out.append(Lang.t("Dobrze bije: %s.") % _join(strong))
	out.append(Lang.t("Kontruje ją: %s.") % _join(weak))
	if UnitTypes.ANTI_CAVALRY.has(unit):
		out.append(Lang.t("Drzewce: mocno bije konnicę."))
	if BattleConfig.CHARGE_UNBREAKABLE.has(unit):
		out.append(Lang.t("Szarża: pierwsze uderzenie bije mocniej, a Pikinier jej nie łamie."))
	elif BattleConfig.CHARGE_UNITS.has(unit):
		out.append(Lang.t("Szarża: pierwsze uderzenie bije mocniej, ale Pikinier ją łamie."))
	if BattleConfig.CHARGE_STOPPERS.has(unit):
		out.append(Lang.t("Łamie szarżę konnicy, poza husarią i kirasjerami."))
	if UnitTypes.ARMOR_PIERCING.has(unit):
		out.append(Lang.t("Bełt przebija pancerz: mocno bije ciężką piechotę."))
	if BattleConfig.VOLLEY_UNITS.has(unit):
		out.append(Lang.t("Salwa: pierwszy strzał z dystansu, potem walka wręcz."))
	if BattleConfig.SQUAD_VOLLEY_UNITS.has(unit):
		out.append(Lang.t("Salwa oddziału: strzelają razem, a wtedy każdy strzał bije mocniej."))
	if BattleConfig.SNIPER_UNITS.has(unit):
		out.append(Lang.t("Wyborowy strzał: najpierw machiny oblężnicze i działa, potem strzelcy."))
	if BattleConfig.MOUNTED_SHOOTERS.has(unit):
		out.append(Lang.t("Strzał w ruchu: strzela w biegu, najpierw w strzelców."))
	elif BattleConfig.SHOOTER_HUNTERS.has(unit):
		out.append(Lang.t("Pościg: z wrogów, których widzi, atakuje najpierw strzelców."))
	if BattleConfig.CARACOLE_UNITS.has(unit):
		out.append(Lang.t("Karakol: po każdym strzale odjeżdża i wraca do walki."))
	if BattleConfig.DISMOUNT_UNITS.has(unit):
		out.append(Lang.t("Zsiadanie: przy pierwszym strzale zsiada i walczy pieszo."))
	if BattleConfig.HELPERS.has(unit):
		out.append(Lang.t("Pomocnik: w ataku idzie sam przy jednym oddziale i mu pomaga."))
	if BattleConfig.HEALERS.has(unit):
		out.append(Lang.t("Leczenie w bitwie: idzie za swoimi i leczy najciężej rannego obok siebie."))
	if BattleConfig.DRUMMERS.has(unit):
		out.append(Lang.t("Bęben: swoi obok niego atakują szybciej i mają wyższe morale. Sam nie walczy."))
	if BattleConfig.BAYONET_UNITS.has(unit):
		out.append(Lang.t("Bagnet (po badaniu): wroga tuż obok bije mocniej i bez przeładowania."))
	if BattleConfig.SKIRMISH_LINE_UNITS.has(unit):
		out.append(Lang.t("Szyk rozproszony: mniej obrażeń od machin i dział."))
	if BattleConfig.GRENADE_UNITS.has(unit):
		out.append(Lang.t("Granat: trafia cel i wszystko tuż obok niego."))
	if BattleConfig.WET_POWDER_UNITS.has(unit):
		out.append(Lang.t("Mokry proch: w Fosie zalewowej zamku ze Śluzą nie strzela, dopóki proch nie wyschnie."))
	return out


# --- Budynki -----------------------------------------------------------------------------------

## Budynki startowe zamku (BuildingTypes.is_unique: Dwór, donżon, Strażnica z Oblężeniem…), potem budynki
## w kolejności kategorii panelu Buduj, a w kategorii od epoki I.
static func building_order() -> Array[int]:
	var out: Array[int] = []
	for kind: int in BuildingTypes.Kind.values():
		if BuildingTypes.is_unique(kind):
			out.append(kind)
	for cat in BuildingTypes.CATEGORY_NAMES.size():
		for age in Ages.COUNT:
			for kind in BuildingTypes.in_category(cat):
				if BuildPanel.age_of(kind) == age:
					out.append(kind)
	return out


static func building_entries() -> Array[Entry]:
	var out: Array[Entry] = []
	for kind in building_order():
		var e := Entry.new(BuildingLook.own_full_name(kind), BuildPanel.age_of(kind))
		e.body = building_body(kind)
		out.append(e)
	out.append(trophy_entry())
	return out


## Trofeum sezonu (#822, ADR 0109): budynek spoza panelu Buduj (zakładka Trofea), z regułami, których nie ma w danych.
static func trophy_entry() -> Entry:
	var e := Entry.new(BuildingTypes.name_of(BuildingTypes.Kind.TROPHY), -1)
	e.body.append("%s." % Lang.t(BuildPanel.DESCRIPTIONS[BuildingTypes.Kind.TROPHY]))
	e.body.append(Lang.t("Dostajesz je po sezonie z minimum udziału, jedno na sezon. Kolor znaku i cokołu to liga na koniec sezonu."))
	e.body.append(Lang.t("Stawiasz je z zakładki Trofea w panelu Buduj: bez kosztu i kolejki, najwyżej jedno trofeum danego sezonu."))
	e.body.append(Lang.t("Top 4 sezonu dostaje też trofeum zwycięzcy z cyfrą miejsca, a 1. miejsce ma złoty wierzchołek."))
	e.body.append(Lang.t("W bitwie to pusta kratka: nie jest celem, wojsko przez nie przechodzi."))
	e.body.append(Lang.t("Rozbiórka zwraca je do kolekcji. Nowy sezon i Zacznij od nowa zdejmują trofea z zamku, kolekcja zostaje."))
	return e


static func building_body(kind: int) -> PackedStringArray:
	var out: PackedStringArray = []
	var cat := BuildingTypes.category(kind)
	var group := Lang.t(STARTING_GROUP) if cat < 0 else Lang.t(BuildingTypes.CATEGORY_NAMES[cat]).to_lower()
	out.append("%s, %s." % [Ages.age_name(BuildPanel.age_of(kind)), group])
	if BuildPanel.DESCRIPTIONS.has(kind):
		out.append("%s." % Lang.t(BuildPanel.DESCRIPTIONS[kind]))
	if kind == BuildingTypes.Kind.MANOR:
		out.append(Lang.t(BUILD_TIME_TEXT) % [BuildConfig.TECH_TIME_CUT["G9"], BuildConfig.TECH_TIME_CUT["G14"]])
		out.append(Lang.t(WORK_TECH_TEXT) % ResearchConfig.WORK_CUT_PER_LEVEL)
		out.append(Lang.t(TRAP_TECH_TEXT) % TrapConfig.TRAPS_PER_TECH_LEVEL)
		for text: String in SECOND_SITE_TEXTS + SECOND_RESEARCH_TEXTS:
			out.append(Lang.t(text))
	if kind == BuildingTypes.Kind.BARRACKS:
		out.append(Lang.t(SOLDIER_TECHS_TEXT))
	if kind == BuildingTypes.Kind.POWDER_HOUSE:
		out.append(Lang.t(MODERN_GUNS_TEXT))
	if kind == BuildingTypes.Kind.FLETCHER:
		out.append(Lang.t(FIRE_ARROWS_TEXT))
	if kind == BuildingTypes.Kind.MARKET:
		out.append(Lang.t(TIME_TAB_TEXT))
		out.append(Lang.t(MERCHANT_TEXT))
		out.append(Lang.t(PURCHASE_TEXT))
	if kind == BuildingTypes.Kind.WATCHTOWER:
		out.append(Lang.t(WAVE_LIMIT_TEXT))
	if kind == BuildingTypes.Kind.SEAL_HOUSE:
		out.append(Lang.t(DAMAGE_LIST_TEXT))
		out.append(Lang.t(MINE_RISK_TEXT))
	if kind == BuildingTypes.Kind.WAREHOUSE:
		out.append(Lang.t(GUARD_AD_TEXT) % [AdNet.GUARD_HOURS, AdNet.GUARD_PROTECTED_PERCENT, BattleResult.PROTECTED_PERCENT])
	if kind == BuildingTypes.Kind.WAREHOUSE or kind == BuildingTypes.Kind.CASEMATE_STORE:
		out.append(Lang.t(PROTECTION_TEXT) % [BattleResult.PROTECTED_PERCENT, BattleResult.GRANARY_PROTECTED_PERCENT,
				BattleResult.CASEMATE_PROTECTED_PERCENT, BattleResult.CASEMATE_PROTECTED_STEP])
	if kind == BuildingTypes.Kind.TAVERN:
		out.append(Lang.t(COURAGE_TEXT))
	if RecruitmentConfig.ARMY_PER_LEVEL.has(kind):
		out.append(Lang.t(ARMY_PLACES_TEXT) % int(RecruitmentConfig.ARMY_PER_LEVEL[kind]))
	if kind == BuildingTypes.Kind.SIEGE_WORKSHOP:
		out.append(Lang.t(WORKSHOP_TRAPS_TEXT) % TrapConfig.WORKSHOP_LIMIT_MAX)
		out.append(Lang.t(TRAP_TECH_TEXT) % TrapConfig.TRAPS_PER_TECH_LEVEL)
	if kind == BuildingTypes.Kind.SCOUT_HOUSE:
		out.append(Lang.t(SCOUT_LIST_TEXT))
		out.append(Lang.t(VOUCHER_AD_TEXT))
		out.append(Lang.t(SCOUT_TARGET_TEXT))
		out.append(Lang.t(SCOUT_RANGE_TEXT) % [ScoutConfig.LEVEL_PERCENT, ScoutConfig.MAX_PERCENT])
	if kind == BuildingTypes.Kind.SCOUT_HOUSE or kind == BuildingTypes.Kind.SIGNAL_TOWER or kind == BuildingTypes.Kind.SEAL_HOUSE:
		out.append(Lang.t(ONE_BUILDING_TEXT))
	if kind == BuildingTypes.Kind.DECOY_TOWER:
		out.append(Lang.t(DECOY_TOWER_TEXT))
		out.append(Lang.t(DECOY_TRAPS_TEXT) % [DefensePlan.DECOY_TRAPS_PER_TOWER, BuildConfig.DECOY_LIMIT])
	if kind == BuildingTypes.Kind.DECOY_TOWER or kind == BuildingTypes.Kind.SIGNAL_TOWER:
		out.append(Lang.t(TRACE_TEXT))
	if kind == BuildingTypes.Kind.FOUNDRY or kind == BuildingTypes.Kind.ORE_MINE:
		out.append(Lang.t(FOUNDRY_IRON_TEXT))
	if kind == BuildingTypes.Kind.SALTPETRE_WORKS or kind == BuildingTypes.Kind.POWDER_HOUSE:
		out.append(Lang.t(SALTPETRE_TEXT))
	if BuildConfig.is_gold_building(kind):
		out.append(Lang.t(GOLD_BUILDING_TEXT) % BuildConfig.GOLD_LEVELS_PER_AGE)
	if kind == BuildingTypes.Kind.TAX_COLLECTOR:
		var rates: PackedStringArray = []
		for r: int in TaxCollector.PERCENTS:
			rates.append(Hud.tax_label(r))
		out.append(Lang.t(TAX_RATE_TEXT) % [" / ".join(rates), BattleConfig.TAX_MORALE_PER_PERCENT,
				Hud.tax_label(TaxCollector.MAX_PERCENT), -TaxCollector.MAX_PERCENT * BattleConfig.TAX_MORALE_PER_PERCENT,
				TaxCollector.cooldown_hours()])
	if kind == BuildingTypes.Kind.GOLD_MINE:
		out.append(Lang.t(GOLD_MINE_TEXT) % [GoldMine.BASE_GOLD, GoldMine.GROWTH_GOLD])
		out.append(Lang.t(GOLD_CHEST_TEXT) % [TaxCollector.cap_days(false), TaxCollector.cap_days(true)])
	if kind == BuildingTypes.Kind.EXCHANGE:
		out.append(Lang.t(EXCHANGE_TEXT) % [TaxCollector.cap_days(false), TaxCollector.cap_days(true)])
	if kind == BuildingTypes.Kind.EXCHANGE or kind == BuildingTypes.Kind.TAX_COLLECTOR or kind == BuildingTypes.Kind.GOLD_MINE:
		out.append(Lang.t(BANK_TEXT) % [BuildConfig.short_level(BuildingTypes.Kind.EXCHANGE, BuildingTypes.BANK_LEVEL),
				TaxCollector.BANK_PERCENT, Hud.tax_label(TaxCollector.MAX_PERCENT),
				Hud.tax_label(TaxCollector.MAX_PERCENT + TaxCollector.BANK_PERCENT), BattleResult.BANK_GOLD_LOOT_PERCENT])
	if kind == BuildingTypes.Kind.TAX_COLLECTOR or kind == BuildingTypes.Kind.GOLD_MINE:
		out.append(Lang.t(MARKET_LAW_TEXT) % TaxCollector.MARKET_PERCENT)
	if kind == BuildingTypes.Kind.GOLD_MINE or kind == BuildingTypes.Kind.GOLD_FOUNDRY:
		out.append(Lang.t(GOLD_FOUNDRY_TEXT) % [GoldMine.FOUNDRY_GOLD, GoldMine.gold_per_cycle(1, GoldMine.FOUNDRY_GOLD),
				GoldMine.gold_per_cycle(1)])
		out.append(Lang.t(MINT_TEXT) % [BuildConfig.short_level(BuildingTypes.Kind.GOLD_FOUNDRY, BuildingTypes.MINT_LEVEL),
				GoldMine.MINT_GOLD, GoldMine.gold_per_cycle(1, GoldMine.MINT_GOLD)])
	if BuildingTypes.can_rotate(kind):
		out.append(Lang.t(ROTATE_TEXT))
	if kind == BuildingTypes.Kind.BASTION:
		out.append(Lang.t(BASTION_TEXT))
		out.append(Lang.t(CROSSFIRE_TEXT))
	if kind == BuildingTypes.Kind.WATER_MOAT:
		out.append(Lang.t(WATER_MOAT_TEXT))
	if kind == BuildingTypes.Kind.SLUICE:
		for text in SLUICE_TEXTS:
			out.append(Lang.t(text))
		out.append(Lang.t("Jednostki: %s.") % _join(_names(BattleConfig.WET_POWDER_UNITS)))
	if kind == BuildingTypes.Kind.BARBICAN:
		for text in BARBICAN_TEXTS:
			out.append(Lang.t(text))
	if kind == BuildingTypes.Kind.RAVELIN:
		for text in RAVELIN_TEXTS:
			out.append(Lang.t(text))
	if kind == BuildingTypes.Kind.COVERED_WAY:
		for text in COVERED_WAY_TEXTS:
			out.append(Lang.t(text))
	for text: String in AGE_VI_DEFENSE_TEXTS.get(kind, []):
		out.append(Lang.t(text))
	if BuildingTypes.has_machicolations(kind):
		out.append(Lang.t(MACHICOLATION_TEXT))
	if BuildConfig.has_building_slots(kind):
		var limits: Array = BuildConfig.COUNT_LIMITS[kind]
		if limits.count(limits[0]) == limits.size():
			out.append(Lang.t(FLAT_LIMIT_TEXT) % int(limits[0]))
		else:
			out.append(Lang.t(COUNT_LIMIT_TEXT) % "/".join(PackedStringArray(limits.map(func(n: int) -> String: return str(n)))))
		var prices: PackedStringArray = []
		for p in BuildConfig.BUILDING_SLOT_GOLD:
			prices.append(Lang.t("%d Zł") % p)
		out.append(Lang.t(BUILDING_SLOT_TEXT) % [BuildConfig.MAX_BUILDING_SLOTS, ", ".join(prices)])
		out.append(Lang.t(SHOW_KIND_TEXT))
	var tech: String = BuildConfig.REQUIRED_TECH.get(kind, "")
	if not tech.is_empty():
		out.append(Lang.t("Wymaga badania: %s.") % TechTree.tech_name(tech))
	if EconomyConfig.BUILDING_PRODUCTION.has(kind):
		var prod: Array = EconomyConfig.BUILDING_PRODUCTION[kind]
		out.append(Lang.t("Daje: %s.") % Lang.t(EconomyConfig.NAMES[int(prod[0])]))
	var producer: String = GoodsConfig.PRODUCER_KINDS.get(kind, "")
	if not producer.is_empty():
		var made: PackedStringArray = []
		var inputs: PackedStringArray = []
		for row: Array in GoodsConfig.RECIPES:
			if row[0] != producer:
				continue
			for g: int in row[5] as Dictionary:
				if not made.has(Lang.t(GoodsConfig.NAMES[g])):
					made.append(Lang.t(GoodsConfig.NAMES[g]))
			for r: int in row[3] as Dictionary:
				if not inputs.has(Lang.t(EconomyConfig.NAMES[r])):
					inputs.append(Lang.t(EconomyConfig.NAMES[r]))
			for g: int in row[4] as Dictionary:
				if not inputs.has(Lang.t(GoodsConfig.NAMES[g])):
					inputs.append(Lang.t(GoodsConfig.NAMES[g]))
		out.append(Lang.t("Robi: %s.") % _join(made))
		out.append(Lang.t("Z: %s.") % _join(inputs))
		if GoodsConfig.has_focus(producer):
			out.append(Lang.t(FOCUS_TEXT))
		var units: PackedStringArray = []
		var makers: PackedStringArray = []
		for row: Array in InfoPopup.consumer_rows(kind, Ages.COUNT - 1):
			if int(row[0]) == InfoPopup.Item.UNIT:
				units.append(UnitTypes.unit_name(int(row[1])))
			else:
				makers.append(BuildingTypes.name_of(int(row[1])))
		if not units.is_empty():
			out.append(Lang.t("Dla jednostek: %s.") % ", ".join(units))
		if not makers.is_empty():
			out.append(Lang.t("Dla wytwórców: %s.") % ", ".join(makers))
	var trained: PackedStringArray = []
	for unit in RecruitPanel.units_for(kind):
		trained.append(UnitTypes.unit_name(unit))
	if not trained.is_empty():
		out.append(Lang.t("Szkoli: %s.") % ", ".join(trained))
	return out


# --- Klasy i przewagi --------------------------------------------------------------------------

static func class_entries() -> Array[Entry]:
	var out: Array[Entry] = []
	var names := RecruitmentConfig.CLASS_NAMES
	for c in names.size():
		var e := Entry.new(Lang.t("Klasa %s") % Lang.t(names[c]), -1)
		if c != RecruitmentConfig.UnitClass.SPECIAL:
			var strong: PackedStringArray = []
			var weak: PackedStringArray = []
			for d in names.size():
				if int((UnitTypes.ADVANTAGE[c] as Array)[d]) > 100:
					strong.append(Lang.t(names[d]))
				if int((UnitTypes.ADVANTAGE[d] as Array)[c]) > 100:
					weak.append(Lang.t(names[d]))
			e.body.append(Lang.t("Dobrze bije: %s.") % _join(strong))
			e.body.append(Lang.t("Kontruje ją: %s.") % _join(weak))
		else:
			e.body.append(Lang.t("Bez przewag klas: każda jednostka ma swoje zadanie (zwiad, ogień, wozy)."))
		e.body.append(Lang.t("Jednostki: %s.") % _join(_units_of_class(c)))
		out.append(e)
	var eng := Entry.new(Lang.t("Inżynieria"), -1)
	eng.body.append(Lang.t("Machiny i działa: bez przewag klas, biją budynki i umocnienia."))
	eng.body.append(Lang.t("Kule dział słabiej biją ziemię i Mur obniżony (O13), a najsłabiej Kurtynę ziemną (O15)."))
	eng.body.append(Lang.t("Jednostki: %s.") % _join(_units_of_class(UnitTypes.ENGINEERING)))
	out.append(eng)
	var deploy := Entry.new(Lang.t("Rozstawianie dział"), -1)
	deploy.body.append(Lang.t("Działo epoki VI po zatrzymaniu stoi %d s, zanim strzeli. Każdy ruch liczy to od nowa.") % BattleConfig.DEPLOY_S)
	deploy.body.append(Lang.t("Badanie %s skraca rozstawianie o połowę. Starsze działa strzelają od razu.") % TechTree.tech_name("A20"))
	deploy.body.append(Lang.t("Jednostki: %s.") % _join(_names(BattleConfig.DEPLOY_UNITS)))
	out.append(deploy)
	var canister := Entry.new(Lang.t("Kartacze"), -1)
	canister.body.append(Lang.t("Wroga najdalej o %d kratek działo bije kartaczami: cel dostaje całe obrażenia, a inni tuż obok połowę.") % BattleConfig.CANISTER_RANGE)
	canister.body.append(Lang.t("Budynków kartacze nie ruszają. Dalej działo strzela kulą, najpierw w budynki."))
	canister.body.append(Lang.t("Jednostki: %s.") % _join(_names(BattleConfig.CANISTER_UNITS)))
	out.append(canister)
	var bombard := Entry.new(Lang.t("Bombardowanie"), -1)
	bombard.body.append(Lang.t("Manewr Haubicy: bije wskazany budynek za murami z pełnego zasięgu, aż padnie, a potem najbliższy następny."))
	bombard.body.append(Lang.t("Donżonu nie można wskazać. Moździerz, Haubica i Rakiety nigdy w niego nie celują."))
	bombard.body.append(Lang.t("Granaty Haubicy lecą nad Stokiem bez strat, ale sklepienie Kazamaty je osłabia."))
	out.append(bombard)
	var rockets := Entry.new(Lang.t("Rakiety"), -1)
	rockets.body.append(Lang.t("Lecą najdalej, ale spadają do %d kratek od celu w każdą stronę i biją obszar wokół.") % BattleConfig.SCATTER_CELLS)
	rockets.body.append(Lang.t("Podpalają drewno jak garnki Ogniomistrza, ale nie biją go mocniej."))
	out.append(rockets)
	out.append(squad_entry())
	var pole := Entry.new(Lang.t("Drzewce"), -1)
	pole.body.append(Lang.t("Jednostki z drzewcem mocno biją konnicę, choć same są lekką albo ciężką piechotą."))
	pole.body.append(Lang.t("Jednostki: %s.") % _join(_names(UnitTypes.ANTI_CAVALRY)))
	out.append(pole)
	var charge := Entry.new(Lang.t("Szarża"), -1)
	charge.body.append(Lang.t("Konnica z kopią pierwszym uderzeniem w bitwie bije dwa razy mocniej. Potem walczy zwyczajnie."))
	charge.body.append(Lang.t("Szarżę łamie: %s. Wtedy pierwsze uderzenie jest zwykłe, a szarża przepada.") % _join(_names(BattleConfig.CHARGE_STOPPERS)))
	charge.body.append(Lang.t("Szyk pik łamie: %s. Drzewce dalej mocno ją biją.") % _join(_names(BattleConfig.CHARGE_UNBREAKABLE)))
	charge.body.append(Lang.t("Jednostki: %s.") % _join(_names(BattleConfig.CHARGE_UNITS)))
	out.append(charge)
	var bolt := Entry.new(Lang.t("Bełty"), -1)
	bolt.body.append(Lang.t("Bełt przebija pancerz: kusznicy mocniej niż inni strzelcy biją ciężką piechotę."))
	bolt.body.append(Lang.t("Jednostki: %s.") % _join(_names(UnitTypes.ARMOR_PIERCING)))
	out.append(bolt)
	var volley := Entry.new(Lang.t("Salwa"), -1)
	volley.body.append(Lang.t("Jednostka z salwą strzela raz z dystansu, a potem walczy wręcz jak lekka piechota."))
	volley.body.append(Lang.t("Nie umie Ostrzału, bo po salwie nie ma czym strzelać."))
	volley.body.append(Lang.t("Jednostki: %s.") % _join(_names(BattleConfig.VOLLEY_UNITS)))
	out.append(volley)
	var squad_volley := Entry.new(Lang.t("Salwa oddziału"), -1)
	squad_volley.body.append(Lang.t("Strzelcy jednego oddziału czekają chwilę na siebie i strzelają do wroga naraz."))
	squad_volley.body.append(Lang.t("Strzał w salwie bije mocniej. Garstka strzelców strzela od razu, bez premii."))
	squad_volley.body.append(Lang.t("Budynki, bagnet i mokry proch działają bez salwy. Działa w ataku i w obronie."))
	squad_volley.body.append(Lang.t("Jednostki: %s.") % _join(_names(BattleConfig.SQUAD_VOLLEY_UNITS)))
	out.append(squad_volley)
	var sniper := Entry.new(Lang.t("Wyborowy strzał"), -1)
	sniper.body.append(Lang.t("Wśród wrogów w swoim zasięgu celuje najpierw w machiny oblężnicze i działa, potem w strzelców."))
	sniper.body.append(Lang.t("Machiny: %s.") % _join(_names(BattleConfig.SNIPER_PRIORITY_MACHINES)))
	sniper.body.append(Lang.t("Bez nich bije najbliższego wroga jak inni. Działa w ataku i w obronie."))
	sniper.body.append(Lang.t("Jednostki: %s.") % _join(_names(BattleConfig.SNIPER_UNITS)))
	out.append(sniper)
	var harrier := Entry.new(Lang.t("Strzał w ruchu"), -1)
	harrier.body.append(Lang.t("Konny strzelec strzela w biegu: strzał go nie zatrzymuje, staje dopiero przy swoim celu."))
	harrier.body.append(Lang.t("Z wrogów, których widzi, wybiera najpierw strzelców. Bez wrogów idzie jak inna konnica."))
	harrier.body.append(Lang.t("Nie odskakuje przed zwarciem, więc drzewce mocno go biją. Działa w ataku i w obronie."))
	harrier.body.append(Lang.t("Jednostki: %s.") % _join(_names(BattleConfig.MOUNTED_SHOOTERS)))
	out.append(harrier)
	var hunt := Entry.new(Lang.t("Pościg za strzelcami"), -1)
	hunt.body.append(Lang.t("Z wrogów, których widzi, wybiera najpierw strzelców, choćby inny wróg stał bliżej. Bez strzelców bije najbliższego."))
	hunt.body.append(Lang.t("Działa w ataku i w obronie. Drzewce mocno go biją, więc strzelców osłaniaj pikami."))
	hunt.body.append(Lang.t("Jednostki: %s.") % _join(_names(BattleConfig.SHOOTER_HUNTERS)))
	out.append(hunt)
	var caracole := Entry.new(Lang.t("Karakol"), -1)
	caracole.body.append(Lang.t("Rajtar strzela z pistoletu z bliska, a po każdym strzale w jednostkę odjeżdża od celu."))
	caracole.body.append(Lang.t("W odjeździe nie walczy. Gdy dojedzie albo minie chwila, wraca do walki jak konnica."))
	caracole.body.append(Lang.t("Pistolet to broń z bliska, więc drzewce mocno go biją. W zalanej fosie moknie mu proch."))
	caracole.body.append(Lang.t("Działa w ataku i w obronie, ale nie ze stanowiska na murze."))
	caracole.body.append(Lang.t("Jednostki: %s.") % _join(_names(BattleConfig.CARACOLE_UNITS)))
	out.append(caracole)
	var dismount := Entry.new(Lang.t("Zsiadanie"), -1)
	dismount.body.append(Lang.t("Dragon dojeżdża konno, a przy pierwszym strzale zsiada i do końca bitwy walczy pieszo."))
	dismount.body.append(Lang.t("Pieszo idzie wolno jak muszkieter, ale drzewce nie biją go już mocniej niż piechotę."))
	dismount.body.append(Lang.t("Częstokół, kolczatka, wieże i doktryna Rycerska traktują go jak piechotę. Odznaka oddziału pokazuje pieszego."))
	dismount.body.append(Lang.t("Jednostki: %s.") % _join(_names(BattleConfig.DISMOUNT_UNITS)))
	out.append(dismount)
	var healer := Entry.new(Lang.t("Leczenie w bitwie"), -1)
	healer.body.append(Lang.t("Cyrulik nie walczy. W ataku idzie przy swoim oddziale, w obronie za najbliższym walczącym, i leczy najciężej rannego obok siebie."))
	healer.body.append(Lang.t("Jednego rannego leczy naraz jeden Cyrulik. Nie leczy Cyrulików, machin, dział i wozów."))
	healer.body.append(Lang.t("Poległych nie podnosi. Gdy zostaną sami Cyrulicy, bitwa się kończy."))
	healer.body.append(Lang.t("W ataku idzie jako pomocnik oddziału. W obronie leczy jako zwykły oddział."))
	healer.body.append(Lang.t("Jednostki: %s.") % _join(_names(BattleConfig.HEALERS)))
	out.append(healer)
	var helper := Entry.new(Lang.t("Pomocnicy oddziałów"), -1)
	helper.body.append(Lang.t("Pomocnik idzie w ataku sam jeden przy oddziale i mu pomaga. Nie walczy, nie ma rozkazu i nie zajmuje miejsca oddziału w fali."))
	helper.body.append(Lang.t("W Składzie wyprawy dotknij kwadratu przy oddziale i wybierz pomocnika. Schodzi ze swojego oddziału w zamku, a reszta zostaje w domu."))
	helper.body.append(Lang.t("Oddział ma najwyżej jednego pomocnika, a fala czterech, w tym dwóch Doboszów."))
	helper.body.append(Lang.t("Gdy oddział padnie albo ucieknie, pomocnik dołącza do najbliższego walczącego. Sami pomocnicy bitwy nie przedłużą."))
	helper.body.append(Lang.t("Drabiniarz pomaga piechocie lekkiej i ciężkiej, Kot Taranowi i inżynierom, Pontonier ludziom i machinom, a pozostali tylko ludziom."))
	helper.body.append(Lang.t("Cieśla i Kopacz wychodzą przed oddział do fosy na jego drodze, kończą pracę i wracają. Oddział na nich nie czeka."))
	helper.body.append(Lang.t("Kładka Cieśli pomaga ludziom na suchej i wodnej fosie. Zasypana przez Kopacza sucha fosa nie spowalnia także machin."))
	helper.body.append(Lang.t("Pontonier stawia most na Fosie zalewowej. Machina czeka na niego na brzegu, a ludzie idą dalej wpław."))
	helper.body.append(Lang.t("W obronie Cieśla, Drabiniarz i Cyrulik działają jak zwykłe oddziały."))
	helper.body.append(Lang.t("Jednostki: %s.") % _join(_names(BattleConfig.HELPERS)))
	out.append(helper)
	var drum := Entry.new(Lang.t("Bęben w bitwie"), -1)
	drum.body.append(Lang.t("Dobosz nie walczy. Oddział, którego choć jeden żołnierz stoi blisko bębna, atakuje szybciej i ma wyższe morale."))
	drum.body.append(Lang.t("Dwa bębny obok siebie nie dają więcej niż jeden. Na machiny, działa i wozy bęben nie działa."))
	drum.body.append(Lang.t("Dobosza można zabić, a wtedy premia znika. Oddziału, który już ucieka, bęben nie zawróci. Dobosz nie broni zamku."))
	drum.body.append(Lang.t("Jednostki: %s.") % _join(_names(BattleConfig.DRUMMERS)))
	out.append(drum)
	var wounded := Entry.new(Lang.t("Ranni po bitwie"), -1)
	wounded.body.append(Lang.t("Po badaniu Zielarstwo część poległych wraca po bitwie do swojego oddziału. Ilu, podaje opis badania."))
	wounded.body.append(Lang.t("Szpital szkoli Namiot medyka. W Składzie wyprawy zaznaczasz, czy jeden jedzie z atakiem. Po wygranej wraca z nim więcej rannych, a namiot wraca do zamku."))
	wounded.body.append(Lang.t("Po przegranym ataku namiot przepada. Nie działa w obronie ani w falach Strażnicy."))
	wounded.body.append(Lang.t("Szpital rozbudowany do epoki IV sam zwraca więcej rannych, po ataku i po obronie przed falą. Z namiotem po wygranej wraca ich jeszcze więcej."))
	wounded.body.append(Lang.t("Chirurgia polowa (epoka VI) zwraca połowę poległych, więcej niż Szpital. Liczy się najwyższy procent, bez sumowania, a namiot dalej dodaje swoje."))
	out.append(wounded)
	var bayonet := Entry.new(Lang.t("Bagnet"), -1)
	bayonet.body.append(Lang.t("Po badaniu strzelec kłuje wroga tuż obok siebie: mocniej i bez czekania na przeładowanie."))
	bayonet.body.append(Lang.t("Nie działa ze stanowiska na murze ani przeciw wrogom na murze."))
	bayonet.body.append(Lang.t("Jednostki: %s.") % _join(_names(BattleConfig.BAYONET_UNITS)))
	out.append(bayonet)
	var skirmish := Entry.new(Lang.t("Szyk rozproszony"), -1)
	skirmish.body.append(Lang.t("Piechota w luźnym szyku dostaje mniej obrażeń od machin oblężniczych i dział, także tych w basztach."))
	skirmish.body.append(Lang.t("Jednostki: %s.") % _join(_names(BattleConfig.SKIRMISH_LINE_UNITS)))
	out.append(skirmish)
	var grenade := Entry.new(Lang.t("Granaty"), -1)
	grenade.body.append(Lang.t("Cel dostaje całe obrażenia, a inni wrogowie tuż obok połowę. W ataku granat bije też budynki w zasięgu wybuchu."))
	grenade.body.append(Lang.t("Mury i tarcze osłaniają przed granatem jak przed strzałą."))
	grenade.body.append(Lang.t("Kazamatę i Redutę granat bije mocniej niż inne budynki."))
	grenade.body.append(Lang.t("Granat nie podpala drewna, to robią garnki Ogniomistrza."))
	grenade.body.append(Lang.t("Jednostki: %s.") % _join(_names(BattleConfig.GRENADE_UNITS)))
	out.append(grenade)
	var column := Entry.new(Lang.t("Kolumna szturmowa"), -1)
	column.body.append(Lang.t("Po badaniu oddziały ataku złożone tylko z piechoty lekkiej i ciężkiej zaczynają bitwę z wyższym morale."))
	out.append(column)
	var targets := Entry.new(Lang.t("Cele w ataku"), -1)
	targets.body.append(Lang.t("Piechota i strzelcy najpierw biją wroga w zasięgu, potem basztę, która ich ostrzeliwuje."))
	targets.body.append(Lang.t("Potem gonią wroga w polu widzenia, a bez niego burzą pobliski budynek z Gospodarki albo Wytwórców."))
	targets.body.append(Lang.t("Gdy zobaczą donżon, zostawiają te budynki i idą na niego."))
	targets.body.append(Lang.t("Najpóźniej w połowie bitwy idą prosto na donżon: nie burzą już baszt i nie gonią wroga, którego tylko widzą."))
	targets.body.append(Lang.t("Oddział z innym rozkazem najpierw go kończy."))
	targets.body.append(Lang.t("Konnica i machiny mają własne cele."))
	out.append(targets)
	var legacy := Entry.new(Lang.t("Dziedzictwo"), -1)
	legacy.body.append(Lang.t("Jednostki dziedzictwa zdobywasz w sezonie, nie badaniem. Szkoli je Donżon."))
	legacy.body.append(Lang.t("W ataku najwyżej %d oddział dziedzictwa. W obronie walczy tylko pierwszy.") %
			UnitTypes.MAX_LEGACY_SQUADS)
	legacy.body.append(Lang.t("Harcownik rzuca w biegu, odskakuje przed zwarciem i nie bije budynków."))
	var leagues: PackedStringArray = []
	for league: String in TrophyNet.LEAGUE_NAMES.slice(SeasonLadder.VETERAN_LEAGUE):
		leagues.append(Lang.t(league))
	var last := leagues[leagues.size() - 1]
	leagues.remove_at(leagues.size() - 1)
	legacy.body.append(Lang.t("W Sezonie 1 Harcownika dostają ligi %s i %s.") % [", ".join(leagues), last])
	legacy.body.append(Lang.t("Po odblokowaniu karta Donżonu ma przycisk z hełmem (%s), który otwiera szkolenie.") % Lang.t(Hud.VETERANS_LABEL))
	legacy.body.append(Lang.t("Na Donżonie powiewa wtedy proporzec w kolorze ligi wybranej w Skarbcu, domyślnie najlepszej."))
	legacy.body.append(Lang.t("Jednostki: %s.") % _join(_names(UnitTypes.LEGACY)))
	out.append(legacy)
	out.append(battle_end_entry())
	out.append(morale_entry())
	out.append(horns_entry())
	out.append(countermine_entry())
	out.append(drill_entry())
	out.append(tutorial_entry())
	out.append(revenge_entry())
	out.append(captives_entry())
	out.append(start_entry())
	out.append(fog_plan_entry())
	out.append(siege_upkeep_entry())
	out.append(army_supply_entry())
	out.append(season_entry())
	out.append(hall_entry())
	out.append(ruler_entry())
	out.append(gift_entry())
	return out


## Koniec bitwy (#1155): kiedy wygrywa atakujący, a kiedy obrońca. Przyczynę podaje też okno wyniku (ResultPanel).
## Na końcu Pomiń: kto liczy bitwę i co, gdy serwer jej nie policzy (ADR 0251).
static func battle_end_entry() -> Entry:
	var e := Entry.new(Lang.t("Koniec bitwy"), -1)
	e.body.append(Lang.t("Atak wygrywa, gdy Donżon padnie albo piechota atakującego stoi przy nim %d s bez obrońców w pobliżu.")
			% BattleConfig.CAPTURE_S)
	e.body.append(Lang.t("Atak przegrywa, gdy wszyscy polegną, gdy reszta ucieka bez morale albo gdy minie limit czasu (%s).")
			% Hud.format_time(BattleConfig.TIME_LIMIT_S * 1000))
	e.body.append(Lang.t("Okno wyniku podaje przyczynę obok Zwycięstwa albo Porażki."))
	e.body.append(Lang.t("Pomiń kończy bitwę od razu za %d Zł. Atak na gracza i wyprawę liczy wtedy serwer: okno wyniku otwiera się samo, zwykle po kilku sekundach, a następna Wyprawa czeka na wynik najwyżej %d min. Falę, a bez odpowiedzi serwera każdą bitwę, liczy telefon.")
			% [BattleConfig.QUICK_BATTLE_GOLD, VerifyWait.SKIP_BLOCK_S / 60])
	e.body.append(Lang.t("Gdy serwer nie da rady policzyć pominiętej bitwy, nie ma łupu, ale cała armia wraca, a ranking się nie zmienia."))
	return e


## Morale oddziału: kiedy się wycofuje, kiedy bije mocniej, co daje Kodeks rycerski (U5, #606, ADR 0189)
## i Chorągwie (U8, #609) oraz odwaga z Karczmy (#525).
static func morale_entry() -> Entry:
	var e := Entry.new(Lang.t("Morale"), -1)
	e.body.append(Lang.t("Każdy poległy zabiera morale swojemu oddziałowi. Poniżej %d oddział się wycofuje, a powyżej %d zadaje większe obrażenia.")
			% [BattleConfig.MORALE_ROUT, BattleConfig.MORALE_HIGH])
	e.body.append(Lang.t("Badanie Kodeks rycerski (epoka III) trzyma morale załogi twojego zamku na co najmniej %d, dopóki oddział nie straci %d%% ludzi. Potem resztka może się wycofać. W ataku nie działa.")
			% [BattleConfig.MORALE_U5_MIN, BattleConfig.MORALE_U5_LOSS_PERCENT])
	e.body.append(Lang.t("Badanie Chorągwie (epoka IV) daje wszystkim twoim oddziałom w ataku +%d morale na start bitwy. W obronie nie działa.")
			% BattleConfig.MORALE_U8_ATTACKERS)
	e.body.append(Lang.t("Umiejętność władcy Charyzma (epoka IV) daje załodze twojego zamku +%d morale, a twoim oddziałom w ataku +%d morale na start bitwy.")
			% [RulerPerks.CHARISMA_MORALE, RulerPerks.CHARISMA_ATTACK_MORALE])
	e.body.append(Lang.t("Umiejętność władcy Żelazna dyscyplina (epoka V) sprawia, że twoje oddziały wycofują się dopiero poniżej %d morale, w ataku i w obronie.")
			% RulerPerks.DISCIPLINE_ROUT)
	e.body.append(Lang.t(COURAGE_TEXT))
	return e


## Rogi bojowe (U4, #1250, ADR 0215): przy których zadaniach obrony załoga jest szybsza (Battle._answers_horn).
static func horns_entry() -> Entry:
	var e := Entry.new(Lang.t("Rogi bojowe"), -1)
	e.body.append(Lang.t("Badanie Rogi bojowe (epoka II) przyspiesza załogę o %d%% przy zadaniach Rezerwa, Wypad konnicy i Na machiny.")
			% (BattleConfig.HORNS_SPEED_PERCENT - 100))
	e.body.append(Lang.t("Przy zadaniu Odwrót do donżonu działa od chwili odwrotu, a przy Gaszeniu pożarów, gdy obok Studni płonie budynek. W ataku nie działa."))
	return e


## Kontrminy (O18, #1263, ADR 0220): kto je kopie i co robią z podkopem (Battle._countermine_act).
static func countermine_entry() -> Entry:
	var e := Entry.new(Lang.t("Kontrminy"), -1)
	e.body.append(Lang.t("Badanie Kontrminy (epoka V) daje Górnikom i Saperom zadanie obrony Kontrminy. Oddział stoi na swojej kratce i słyszy każdy podkop do %d kratek od niej.")
			% BattleConfig.COUNTERMINE_RADIUS)
	e.body.append(Lang.t("Zniszczony podkop rani kopiących, a tego miejsca nie da się już podkopać ani zaminować w tej bitwie. Saper pracuje %d razy szybciej, a z wrogiem obok oddział najpierw walczy.")
			% BattleConfig.SAPPER_MINE_RATE)
	e.body.append(Lang.t(MINE_RISK_TEXT))
	return e


## Musztra (U9, #1252, ADR 0219): co przyspiesza w ataku (Battle._drilled).
static func drill_entry() -> Entry:
	var e := Entry.new(Lang.t("Musztra"), -1)
	e.body.append(Lang.t("Badanie Musztra (epoka V) przyspiesza o %d%% marsz twoich oddziałów w ataku, przy każdym manewrze.")
			% (BattleConfig.DRILL_PERCENT - 100))
	e.body.append(Lang.t("Szybciej idzie też praca: kopanie Podkopu, wspinaczka po drabinach i wysiadanie z Wieży oblężniczej. Przeładowanie i czas startu z planu się nie zmieniają. W obronie nie działa."))
	return e


## Skala oddziału (#862, ADR 0121): miejsca w oddziale, ludzie na miejsce według klasy i co liczy limit.
static func squad_entry() -> Entry:
	var e := Entry.new(Lang.t("Oddział i ludzie"), -1)
	e.body.append(Lang.t("Oddział ma do %d miejsc jednej jednostki. Jedno miejsce to kilku ludzi, zależnie od klasy.")
			% RecruitmentConfig.SQUAD_SIZE)
	var per: PackedStringArray = []
	for c in RecruitmentConfig.CLASS_NAMES.size():
		per.append("%s %d" % [Lang.t(RecruitmentConfig.CLASS_NAMES[c]), RecruitmentConfig.MEN_PER_CLASS[c]])
	per.append("%s %d" % [Lang.t(ENGINEERING_NAME), RecruitmentConfig.MEN_PER_ENGINEER])
	e.body.append(Lang.t("Ludzi na miejsce: %s. Machiny i wozy liczą się w sztukach.") % ", ".join(per))
	@warning_ignore("integer_division")
	e.body.append(Lang.t("Pełny oddział Łuczników to %d ludzi, a pół oddziału %d.") % [
			RecruitmentConfig.men(UnitTypes.Unit.ARCHER, RecruitmentConfig.SQUAD_SIZE),
			RecruitmentConfig.men(UnitTypes.Unit.ARCHER, RecruitmentConfig.SQUAD_SIZE / 2)])
	e.body.append(Lang.t("Limit armii i Garnizon liczą miejsca. Siła w bitwie zależy od miejsc, nie od liczby ludzi."))
	e.body.append(Lang.t("Oddziały jednej jednostki, które razem mieszczą się w %d miejscach, połączysz przyciskiem %s na ekranie Wojsko, za %d żywności od każdego wchłoniętego oddziału. Garnizon Dworu łączy się tylko z garnizonem.") % [
			RecruitmentConfig.SQUAD_SIZE, Lang.t(RecruitPanel.MERGE_LABEL), RecruitmentConfig.MERGE_FOOD])
	e.body.append(Lang.t("Przyciskiem %s podzielisz oddział na pół za darmo: wybrany, jeśli ma co najmniej 2 jednostki, a inaczej największy. Nowy oddział zaczyna bez rozkazów obrony.") % Lang.t(RecruitPanel.SPLIT_LABEL))
	e.body.append(Lang.t("Przyciskiem %s odeślesz na zawsze wybrany oddział, bez zwrotu kosztu. Zwalnia to miejsca w armii i żywność. Jednostki w szkoleniu zostają w kolejce.") % Lang.t(RecruitPanel.DISBAND_LABEL))
	e.body.append(Lang.t("Badanie Intendentura (epoka VI) skraca szkolenie wszystkich jednostek. Zlecenia złożone wcześniej trwają tyle co dotąd."))
	e.body.append(Lang.t("Strzelcy i lekka piechota kosztują więcej, bo ich miejsce to więcej ludzi."))
	return e


static func _units_of_class(c: int) -> PackedStringArray:
	var list: Array[int] = []
	for unit in unit_order():
		if UnitTypes.unit_class(unit) == c:
			list.append(unit)
	return _names(list)


static func _names(units: Array[int]) -> PackedStringArray:
	var out: PackedStringArray = []
	for unit in units:
		out.append(UnitTypes.unit_name(unit))
	return out


# --- Towary ------------------------------------------------------------------------------------

## Epoka, od której towar da się zrobić: najwcześniejszy przepis (próg poziomu i epoka budynku wytwórcy).
static func good_age(good: int) -> int:
	var best := Ages.COUNT - 1
	for row: Array in GoodsConfig.RECIPES:
		if not (row[5] as Dictionary).has(good):
			continue
		var kind := _producer_kind(row[0] as String)
		best = mini(best, maxi(Ages.of_level(int(row[1])), BuildPanel.age_of(kind)))
	return best


static func _producer_kind(producer: String) -> int:
	for kind: int in GoodsConfig.PRODUCER_KINDS:
		if GoodsConfig.PRODUCER_KINDS[kind] == producer:
			return kind
	return -1


static func good_entries() -> Array[Entry]:
	var out: Array[Entry] = []
	for good in GoodsConfig.count():
		var e := Entry.new(Lang.t(GoodsConfig.NAMES[good]), good_age(good), Icon.GOOD, good)
		e.body.append(Lang.t("Robi: %s.") % _join(PackedStringArray([GoodsConfig.producer_name(good)])))
		e.body.append(Lang.t("Z: %s.") % _join(good_inputs(good)))
		var units: PackedStringArray = []
		for unit in unit_order():
			if UnitTypes.all_goods(unit).has(good):
				units.append(UnitTypes.unit_name(unit))
		var makers: PackedStringArray = []
		for producer: String in GoodsConfig.PRODUCERS:
			for row: Array in GoodsConfig.RECIPES:
				if row[0] == producer and (row[4] as Dictionary).has(good):
					var name := Lang.t(GoodsConfig.PRODUCER_NAMES[producer] as String)
					if not makers.has(name):
						makers.append(name)
		if not units.is_empty():
			e.body.append(Lang.t("Biorą jednostki: %s.") % ", ".join(units))
		if not makers.is_empty():
			e.body.append(Lang.t("Biorą wytwórcy: %s.") % ", ".join(makers))
		if good == GoodsConfig.Good.SALTPETRE or good == GoodsConfig.Good.POWDER:
			e.body.append(Lang.t(SALTPETRE_TEXT))
		out.append(e)
	return out


# --- Generałowie -------------------------------------------------------------------------------

const GENERAL_UNIQUE := "Nagroda top 4 sezonu: zdobywa się go w drafcie, na stałe."
const GENERAL_SHOP := "Do kupienia w Targu."
const GENERAL_RECRUIT := "Werbunek w Dworze za złoto."
## Reguła spoza danych (#111, ADR 0201): które oddziały dostają premię Hetmana taboru (Battle.war_wagon_covers).
const GENERAL_WAGON_HETMAN := "Premię Hetmana taboru dostają tylko strzelcy osłaniani przez Wóz wojenny: najwyżej 4 najbliżsi przy każdym wozie."
## Reguła spoza danych (#114, ADR 0221): kogo Rotmistrz najemny liczy do lekkiej jazdy (Generals.LIGHT_CAVALRY).
const GENERAL_MERCENARY_CAPTAIN := "Lekka jazda to Jeździec, Harcownik, Strzelec konny, Rajtar, Ułan i Dragon, dopóki nie zsiądzie z konia."
## Reguły spoza danych (#117, ADR 0239): kogo i co wzmacniają generałowie epoki VI (Generals.COMMANDANT_KINDS,
## FIELD_ARTILLERY, GUARD_UNITS).
const GENERAL_MARSHAL := "Marszałek przyspiesza marsz, Podkop, wspinaczkę i wysiadanie z Wieży oblężniczej, tak jak Musztra, a obie premie się mnożą. Działa tylko w ataku."
const GENERAL_FORTRESS_COMMANDANT := "Jako komendant obrony wzmacnia strzały i działa budynków: Bastion, Kazamata, Reduta i Fort zewnętrzny."
const GENERAL_ARTILLERY_GENERAL := "Premię w ataku dostają: Taraśnica, Działo 12-funtowe, Artyleria konna i Haubica."
const GENERAL_GUARD_COLONEL := "Gwardia to Muszkieter, Fizylier i Grenadier w ataku."
const GENERAL_RULES := {
	Generals.Kind.WAGON_HETMAN: GENERAL_WAGON_HETMAN,
	Generals.Kind.MERCENARY_CAPTAIN: GENERAL_MERCENARY_CAPTAIN,
	Generals.Kind.MARSHAL: GENERAL_MARSHAL,
	Generals.Kind.FORTRESS_COMMANDANT: GENERAL_FORTRESS_COMMANDANT,
	Generals.Kind.ARTILLERY_GENERAL: GENERAL_ARTILLERY_GENERAL,
	Generals.Kind.GUARD_COLONEL: GENERAL_GUARD_COLONEL,
}
## Reguła spoza danych (#117): perk Sztab (Battle._strike).
const GENERAL_HEADQUARTERS := "Perk Sztab działa w ataku i w obronie, ale nie wzmacnia strzał ani dział z budynków."
## Złoto na poziomy od 3 (#1158): tylko z łupów w atakach na graczy (Generals.pvp_gold), licznik w panelu Generałowie.
const GENERAL_PVP_GOLD := "Poziomy od 3 wymagają też złota z łupów w atakach na graczy: to wspólna pula wszystkich generałów, a licznik stoi w wierszu generała. Pulę wydaje się razem ze złotem ze skarbca, a obrona jej nie zasila."
const GENERAL_PERK_THEMES := "Generałowie o podobnej roli mają wspólny temat perków. Każda epoka zamku dokłada do tematu jeden perk, a działają tylko wybrane. Pierwszy wybór jest darmowy, zmiana kosztuje złoto."
## Poziomy 4–5 (#1264, ADR 0222): bramka epoki i drugi perk.
const GENERAL_LEVELS := "Poziom 4 jest od epoki IV, a poziom 5 od epoki V. Poziom 4 to tylko krok do poziomu 5, na którym generał wybiera drugi perk z tego samego tematu. W bitwie działają oba."
## Reguła spoza danych (#1265, ADR 0223): kogo i od kiedy wzmacnia Taktyk (Battle._tactician_percent).
const GENERAL_TACTICIAN := "Taktyk wzmacnia oddział, który w planie ataku rusza po sekundach albo po innym oddziale. Premia zaczyna się od pierwszego trafienia tego oddziału."
const GENERAL_XP := "Generał zdobywa doświadczenie w bitwach, także jako komendant, gdy zamek zaatakuje inny gracz. Liczba takich obron na dobę ma limit."


## Skąd się bierze generał `kind`: draft top 4 (#826), Targ albo Dwór.
static func _general_source(kind: int) -> String:
	if Generals.is_unique(kind):
		return Lang.t(GENERAL_UNIQUE)
	return Lang.t(GENERAL_SHOP if Generals.SHOP[kind] else GENERAL_RECRUIT)


static func general_entries() -> Array[Entry]:
	var out: Array[Entry] = []
	for kind in Generals.NAMES.size():
		var e := Entry.new(Lang.t(Generals.NAMES[kind]), Generals.KIND_AGE[kind])
		var specs: PackedStringArray = []
		for spec: int in Generals.SPECS[kind]:
			specs.append(Lang.t(Generals.SPEC_NAMES[spec]))
		e.body.append(Lang.t("%s, najlepszy w: %s.") % [Ages.age_name(Generals.KIND_AGE[kind]), _join(specs)])
		e.body.append(Lang.t("Perk: %s.") % Lang.t(Generals.MAIN_PERKS[kind]))
		if GENERAL_RULES.has(kind):
			e.body.append(Lang.t(GENERAL_RULES[kind] as String))
		e.body.append(Lang.t("Temat perków: %s.") % Lang.t(Generals.THEME_NAMES[Generals.KIND_THEME[kind]]))
		e.body.append(_general_source(kind))
		out.append(e)
	var perks := Entry.new(Lang.t("Perki dodatkowe"), -1)
	perks.body.append(Lang.t("Generał wybiera jeden perk dodatkowy na poziomie %d.") % Generals.PERK_LEVEL)
	perks.body.append(Lang.t(GENERAL_LEVELS))
	perks.body.append(Lang.t(GENERAL_PERK_THEMES))
	for t in Generals.THEME_NAMES.size():
		var names: PackedStringArray = []
		for p: int in Generals.THEME_PERKS[t]:
			names.append(Lang.t(Generals.PERK_NAMES[p]))
		perks.body.append("%s: %s." % [Lang.t(Generals.THEME_NAMES[t]).capitalize(), ", ".join(names)])
	for p in Generals.PERK_NAMES.size():
		perks.body.append("%s (%s): %s." % [Lang.t(Generals.PERK_NAMES[p]), Ages.age_name(Generals.PERK_AGE[p]),
				Lang.t(Generals.PERK_DESC[p])])
	perks.body.append(Lang.t(GENERAL_TACTICIAN))
	perks.body.append(Lang.t(GENERAL_HEADQUARTERS))
	perks.body.append(Lang.t("Generał dowodzi całym atakiem albo całą obroną; jego perki działają na wszystkie oddziały."))
	perks.body.append(Lang.t(GENERAL_XP))
	perks.body.append(Lang.t(GENERAL_PVP_GOLD))
	out.append(perks)
	return out


## Samouczek (#57, ADR 0142, TutorialGoals): pierwsze 10 minut i pierwsza Wyprawa, reguła spoza danych gry obok Odwetu.
static func tutorial_entry() -> Entry:
	var e := Entry.new(Lang.t("Samouczek"), -1)
	e.body.append(Lang.t("Pasek Cel prowadzi przez pierwsze 10 minut: wojsko z Kwater, Drzewcarz i Toporniki, zadanie obrony i pierwsza fala Oblężenia."))
	e.body.append(Lang.t("Po pierwszej fali ruszasz ze Stróży na Wyprawę na pierwszy zamek kampanii. Ramka pokazuje, czego dotknąć."))
	e.body.append(Lang.t("Cele tylko podpowiadają i niczego nie blokują. Samouczek wyłączysz w Ustawieniach."))
	e.body.append(Lang.t("Przez pierwszą dobę od założenia zamku inni gracze Cię nie zaatakują. Potem ochrona trwa, aż zamek będzie gotowy: z wojskiem i umocnieniami, rozbudowany albo w epoce II. Kończy się wcześniej, gdy wyłączysz samouczek lub zaatakujesz gracza, i już nie wraca."))
	e.body.append(Lang.t("Po ataku z dużymi zniszczeniami też dostajesz ochronę, na kilka godzin. Omija ją tylko Odwet."))
	e.body.append(Lang.t("Dopóki trwa ochrona, przy portrecie władcy stoi jego tarcza. Dotknij jej, a zobaczysz, ile jeszcze zostało."))
	e.body.append(Lang.t("Także później dobór nie daje mocnym graczom dużo słabszych zamków. Rozbudowany zamek bez obrony może jednak być celem. Gdy brakuje graczy o podobnej sile, karty celów zajmują zamki-boty."))
	return e


## Odwet (#41, ADR 0105): reguła PvP spoza danych gry. Stoi w dziale Klasy obok innych reguł, bo szósta
## zakładka nie mieści się w 320 px.
static func revenge_entry() -> Entry:
	var revenge := Entry.new(Lang.t("Odwet"), -1)
	revenge.body.append(Lang.t("Raz na dobę możesz zaatakować gracza, który napadł Twój zamek w ciągu ostatniej doby, nawet gdy ma tarczę."))
	revenge.body.append(Lang.t("Przycisk Odwet jest w Historii obron. Napastnik musi być w Twojej epoce, a każdy atak pomścisz raz."))
	revenge.body.append(Lang.t("Odwet daje drewno, kamień i żywność, ale nie złoto. Ranking zmienia się jak zwykle."))
	revenge.body.append(Lang.t("Odwetu nie da się pomścić. Napastnik widzi w historii, że to był Odwet."))
	return revenge


## Jeńcy (#1424, ADR 0256): reguła PvP spoza danych gry, obok Odwetu.
static func captives_entry() -> Entry:
	var e := Entry.new(Lang.t("Jeńcy"), -1)
	e.body.append(Lang.t("Wygrany atak na innego gracza daje jeńców: im więcej gwiazdek, tym więcej. Zamki-boty, fale Oblężenia i Odwet jeńców nie dają."))
	e.body.append(Lang.t("Jeńcy pracują przy budowie. W Kolejce, na zakładce Budynki, wyślesz ich za złoto do budowy w toku, a ta od razu się skróci. Cena jest jedna, bez względu na liczbę jeńców. Im wyższa epoka zamku, tym więcej zrobi każdy."))
	e.body.append(Lang.t("Wysłani jeńcy znikają. Zamek mieści ich ograniczoną liczbę, a na dobę też jest limit. Nadmiar przepada."))
	e.body.append(Lang.t("Jeńcy nie jedzą i nie uciekają. Przepadają z końcem sezonu i przy założeniu zamku od nowa. Obrońca niczego przez nich nie traci."))
	return e


## Utrzymanie machin w złocie (#535, ADR 0146): stawki z SiegeUpkeep, a reguły naliczania spoza danych gry. Stoi
## w dziale Klasy obok innych reguł; hasła machin mają tylko zdanie bez liczb (SIEGE_UNIT_TEXT).
static func siege_upkeep_entry() -> Entry:
	var e := Entry.new(Lang.t("Utrzymanie machin"), -1)
	e.body.append(Lang.t("Machiny i działa kosztują złoto co dobę, także w garnizonie: %d za sztukę (%s), %d za sztukę (%s).")
			% [SiegeUpkeep.SMALL_GOLD, _join(_names(SiegeUpkeep.SMALL)), SiegeUpkeep.BIG_GOLD, _join(_names(SiegeUpkeep.BIG))])
	e.body.append(Lang.t("Złoto schodzi przy zapisie zamku, za pełne doby, najwyżej za %d dób naraz. Kopacz, Cieśla, Drabiniarz, Górnik, Saper, Petardier, Minier i Pontonier nie płacą.")
			% SiegeUpkeep.MAX_DAYS)
	e.body.append(Lang.t("Bez złota najpierw opłacają się małe machiny. Nieopłacona machina nie idzie do ataku, ale broni zamku."))
	e.body.append(Lang.t("Gdy zdobędziesz złoto, dotknij Opłać na Składzie wyprawy: zapłacisz za jedną dobę nieopłaconych machin i od razu mogą iść. Bez tego czekają na opłatę następnej doby."))
	e.body.append(Lang.t("Koszt sztuki na dobę widać w panelu Wojsko, a sumę w okienku złota na górnym pasku."))
	return e


## Zaopatrzenie armii (#1376, ADR 0243): liczby z ArmySupply, reguły spoza danych gry. Stoi za Utrzymaniem machin.
static func army_supply_entry() -> Entry:
	var e := Entry.new(Lang.t("Zaopatrzenie armii"), -1)
	e.body.append(Lang.t("Od epoki II armia raz na dobę zużywa nadwyżki towarów ze zbrojowni: broń, pancerze i amunicję, także garnizon. Na dobę potrzebuje %d%% tego, co kosztowało jej szkolenie.") % ArmySupply.DEMAND_PERCENT)
	e.body.append(Lang.t("Zawsze zostaje %d sztuk każdego towaru, więc na szkolenie i pułapki nie zabraknie. Kto nie ma nadwyżek, nic nie traci.") % ArmySupply.RESERVE)
	e.body.append(Lang.t("Gdy armia dostanie co najmniej połowę potrzebnych towarów, przez następną dobę szkolenie trwa o %d%% krócej. Liczy się średnia ze wszystkich rodzajów towarów.") % (100 - ArmySupply.TRAIN_PERCENT))
	e.body.append(Lang.t("Koni armia nie zużywa, a machiny i działa płacą utrzymanie w złocie. Towary schodzą przy zapisie zamku, najwyżej za jedną dobę naraz."))
	e.body.append(Lang.t("Zaopatrzenie wyłączysz i włączysz w Statystykach Dworu, w zakładce Zbrojownia."))
	return e


## Obóz ataku (#601, #834, ADR 0110, ADR 0232, #400): reguła planu ataku spoza danych gry, w dziale Klasy obok Odwetu.
static func start_entry() -> Entry:
	var start := Entry.new(Lang.t("Obóz ataku"), -1)
	start.body.append(Lang.t("Bez zwiadu cała armia rozbija obóz u dołu mapy, przy drodze, i stamtąd wchodzi."))
	start.body.append(Lang.t("Udany zwiad pozwala wybrać obóz na stronach, które odsłonił: osobno dla fal 1 i 3 i osobno dla fal 2 i 4. Każda grupa wchodzi z innej strony."))
	start.body.append(Lang.t("Na początku wojsko staje tylko w fali 1, a następne fale układasz po kolei, bez pustej w środku. Gdy fala straci wszystkie oddziały, następne się przesuwają."))
	start.body.append(Lang.t("Każda fala ma swoją zakładkę w planie i własne rozkazy. Oddział dalszej fali bez rozkazu robi to, co podobny oddział fali 1, albo szturmuje Donżon."))
	start.body.append(Lang.t("Badanie Ordre de bataille (epoka VI) pozwala dodać o jeden oddział więcej w każdej fali."))
	start.body.append(Lang.t("Start po czasie liczy się od wejścia oddziału na pole. Osłona i start po innym oddziale działają tylko w tej samej fali."))
	start.body.append(Lang.t("Gdy nie wybierzesz strony dla fal 2 i 4, wchodzą z tego samego obozu co fale 1 i 3."))
	start.body.append(Lang.t("Na zamku-bocie jest jeden obóz."))
	start.body.append(Lang.t("Zamek otacza pas dzikiego terenu na obóz wroga. Nie wolno tam budować ani ustawiać oddziałów i pułapek, ale trasa ataku i postój Ostrzału mogą na nim leżeć."))
	return start


## Mgła w planie ataku (#1323): co robi dotknięcie zakrytej kratki, reguła spoza danych gry, obok Obozu ataku.
static func fog_plan_entry() -> Entry:
	var fog := Entry.new(Lang.t("Mgła w planie ataku"), -1)
	fog.body.append(Lang.t("Mgła zakrywa zamek, którego nie odsłonił zwiad. W planie każda zakryta kratka lądu działa jak trawa: dotknięcie dodaje punkt trasy, także gdy stoi tam budynek."))
	fog.body.append(Lang.t("Żeby wskazać cel w ciemno, przeciągnij koniec strzałki na zakryte miejsce. Gdy w bitwie nic tam nie stoi, oddział sam wybiera cel."))
	fog.body.append(Lang.t("Postój Ostrzału też postawisz pod mgłą. Gdy stoi tam budynek, w bitwie oddział zajmie najbliższe wolne miejsce."))
	return fog


## Sezony i ligi (#640, ADR 0111), ze Skarbcem (#832, ADR 0108): reguły PvP spoza danych gry, obok Odwetu. Bez liczb, bo progi, minimum ataków
## i nagrody ustawia każdy sezon (zakładka „Sezon” na Tablicy pokazuje bieżące).
static func season_entry() -> Entry:
	var season := Entry.new(Lang.t("Sezony i ligi"), -1)
	season.body.append(Lang.t("Sezon trwa kilka tygodni. Liga zależy od Elo z ataku albo obrony, od %s do %s.") % [
			Lang.t(SeasonLadder.NAMES_GEN[0]), Lang.t(SeasonLadder.NAMES_GEN[SeasonState.TOP_LEAGUE])])
	season.body.append(Lang.t("Tablica, zakładka Sezon: czas do końca, Twoja liga, próg następnej, postępy i nagrody lig."))
	season.body.append(Lang.t("Po sezonie z minimum udziału na Dworze powiewa proporzec w kolorze Twojej ligi."))
	season.body.append(Lang.t("Atakujący zobaczy go po zwiadzie Dworu albo w trakcie ataku."))
	season.body.append(Lang.t("Liga daje też zestaw portretu: kształt i kolor tarczy oraz ramkę portretu władcy."
			+ " Wyższa liga daje też zestawy niższych."))
	season.body.append(Lang.t("Zestaw zostaje na zawsze. Wybierasz go na ekranie %s: dotknij dużego portretu w okienku"
			+ " władcy.") % Lang.t(RulerLookPanel.TITLE))
	season.body.append(Lang.t("Inni widzą zestaw w Rankingu i na karcie celu."))
	season.body.append(Lang.t("Pod portretem może być ozdoba: skrzyżowane rogi, flagi albo trąby. Ozdoby są w sklepie albo"
			+ " w nagrodę od admina, liga ich nie daje."))
	season.body.append(Lang.t("Zestawy z postrzępionym dołem tarczy i ozdoby kupisz za złoto w Targu, w zakładce"
			+ " Dekoracje. Każdy element kupujesz raz, na zawsze, a zakładasz go sam na ekranie %s.") % Lang.t(RulerLookPanel.TITLE))

	season.body.append(Lang.t("W tej samej zakładce są chorągwie, ozdoby i flagi zamku za pieniądze. Też zostają na zawsze,"
			+ " także po nowym zamku, i zmieniają tylko wygląd. Zwrot pieniędzy zabiera kupiony element."))
	season.body.append(Lang.t("Flaga zamku powiewa na Dworze obok proporca ligi. Wybierasz ją na ekranie %s, w zakładce %s,"
			+ " a atakujący widzi ją jak proporzec.") % [Lang.t(RulerLookPanel.TITLE),
			Lang.t(RulerLookPanel.TAB_LABELS[RulerLookPanel.Tab.FLAG])])
	season.body.append(Lang.t("Ozdobę widać w okienku władcy i na karcie celu. Gdy masz zestaw albo ozdobę, wybierzesz"
			+ " wygląd też przy tworzeniu zamku i na starcie sezonu."))
	# tytuły gracza (#1292, ADR 0208): osobno od tytułu ligi ze Skarbca
	season.body.append(Lang.t("Na ekranie %s, w zakładce %s, wybierasz tytuł gracza, np. „%s”. Widać go złotą linią"
			+ " w okienku władcy i na karcie celu.") % [Lang.t(RulerLookPanel.TITLE),
			Lang.t(RulerLookPanel.TAB_LABELS[RulerLookPanel.Tab.TITLES]), PlayerTitles.title_name(0)])
	season.body.append(Lang.t("Tytuł gracza dostajesz za ligę, w której kończysz sezon, razem z tytułami lig niższych,"
			+ " albo od admina. Zostaje na zawsze i niczego w walce nie zmienia. Tytuł ligi ze Skarbca to osobna nagroda."))
	season.body.append(Lang.t("Nagrody ligi dostajesz po minimum ataków w sezonie. Bez ataków w ostatnich dniach liga spada."))
	season.body.append(Lang.t("Odznakę ligi widać w panelu władcy i w Rankingu. Wygrane w tygodniu dają skrzynkę w poczcie."))
	season.body.append(Lang.t("Ranking każdej epoki jest osobny. Wybierasz ją z lewej strony i widzisz też epoki przed sobą."))
	season.body.append(Lang.t("Po pierwszej bitwie trafiasz do rankingu epoki, w której jest teraz Twój zamek."))
	season.body.append(Lang.t("%s obok Poczty w okienku władcy trzyma nagrody sezonów. Wybierasz tam herb, odznakę, tytuł"
			+ " i proporzec, które widzą inni, i stawiasz trofea na zamku.") % Lang.t(TreasuryPanel.TITLE))
	season.body.append(Lang.t("Bez połączenia kolekcję widać, ale wyboru nie zmienisz."))
	season.body.append(Lang.t("Nowy sezon zaczyna zamek od nowa na nowym terenie, a nagrody za ligę czekają w poczcie."))
	return season


## Sala chwały (#877, ADR 0100, 0114): kto do niej trafia i kiedy, spoza danych gry, obok Sezonów.
static func hall_entry() -> Entry:
	var e := Entry.new(Lang.t("Sala chwały"), -1)
	e.body.append(Lang.t("Ranking, zakładka Chwała: top 4 każdego sezonu z miejscem, nickiem i odznaką ligi, na zawsze."))
	e.body.append(Lang.t("Trafia tu top 4 z ligi od %s wzwyż, 48 h po końcu sezonu. Bez takiego gracza miejsce jest puste.") %
			Lang.t(SeasonLadder.NAMES_GEN[SeasonState.TOP_LEAGUE - 1]))
	e.body.append(Lang.t("Po usunięciu konta wpis zostaje jako „%s”, bez nicku i odznaki.") % Lang.t(HallOfFame.DELETED_NAME))
	e.body.append(Lang.t("Skrzynia „%s” nad listą pokazuje podium z nagrodami top 4 trwającego sezonu.") %
			Lang.t(RankingPanel.CHEST_LABEL))
	e.body.append(Lang.t("Top 4 dostaje też trofeum zwycięzcy z miejscem. Stawiasz je na zamku z zakładki Trofea."))
	return e


## Władcy sezonowi (#871, ADR 0096, 0112): zasady draftu i wyboru spoza danych gry, obok Sezonów. Lista władców
## i perki liczą się z Rulers.
## Dar władcy (#49, ADR 0119): nagroda za codzienne logowanie, zasady serii bez liczb nagród (pule zmienia serwer).
static func gift_entry() -> Entry:
	var e := Entry.new(Lang.t("Dar władcy"), -1)
	e.body.append(Lang.t("Raz na dobę, online, odbierasz dar. Doba zaczyna się o północy czasu polskiego."))
	e.body.append(Lang.t("Seria trwa %d dni, potem zaczyna się od nowa. Opuszczony dzień cofa ją do dnia 1.") %
			LoginRewardNet.DAYS)
	e.body.append(Lang.t("Dzień 1 to stała paczka. W inne dni kręcisz kołem jarmarcznym albo dostajesz losową paczkę."))
	e.body.append(Lang.t("Wynik losuje serwer, koło tylko go pokazuje. Surowce rosną z epoką zamku."))
	e.body.append(Lang.t("Nagroda trafia do magazynu i zbrojowni. Nadmiar ponad pojemność przepada."))
	e.body.append(Lang.t("Przyspieszenie skraca budowę w toku. Bez budowy czeka na nią do 7 dni."))
	e.body.append(Lang.t("Okno otwiera się samo przy pierwszym wejściu w dobie; potem dar jest przy portrecie władcy."))
	return e


## Wikingowie (#1212, #1213, ADR 0192): zasady wyboru, perki, brak ostrokołu, nazwy jednostek (#1214) i dekoracje
## władców posiadanych (`vikings`) i sprzedawanych (`sold`).
static func viking_entry(vikings: Array[String], sold: Array[String] = []) -> Entry:
	var e := Entry.new(Lang.t("Wikingowie"), -1)
	e.body.append(Lang.t("Wikinga wybierasz tylko do nowego zamku, po „Zacznij od nowa”."))
	e.body.append(Lang.t("Rządzi do końca tego zamku i nie zużywa wyboru władcy na sezon."))
	if sold.any(Rulers.is_viking):
		e.body.append(Lang.t(RULER_SALE_TEXT))
	for id in Rulers.VIKINGS:
		if vikings.has(id) or sold.has(id):
			e.body.append("%s: %s." % [Rulers.ruler_name(id), Rulers.perk_text(id)])
	e.body.append(Lang.t("Wiking nie stawia ostrokołu, tylko wał. Mur ma od epoki III."))
	e.body.append(Lang.t("Siedem jednostek ma u wikinga własną nazwę i ikonę, a statystyki i koszty jak zwykle:"))
	for unit: int in UnitLook.VIKING_NAMES:
		e.body.append(UnitLook.both_names(unit, Rulers.JARL))
	e.body.append(Lang.t("Budynki mają wikiński wygląd, od epoki IV tylko w dodatkach, a dwa także własną nazwę:"))
	for kind: int in BuildingLook.VIKING_NAMES:
		e.body.append(BuildingLook.both_names(kind, Rulers.JARL))
	e.body.append(Lang.t("Rozmiary, koszty i działanie budynków są takie jak zwykle. Tarcze i proporce mają kolory władcy."))
	e.body.append(Lang.t("Z wikingiem dostajesz okrągłą tarczę z plecioną ramką i ozdobę pod portretem: topory Jarla albo"
			+ " włócznie Konunga."))
	e.body.append(Lang.t("Nic nie zakłada się samo. Dekoracje zakładasz na ekranie %s, także przy innym władcy.")
			% Lang.t(RulerLookPanel.TITLE))
	return e


## Mieszko I i Jan III (#1352, ADR 0238): zasady wyboru, perki, nazwy jednostek (#1354) i Dworu (#1355, #1356), dekoracje i dwa portrety władców
## posiadanych (`owned`) i sprzedawanych (`sold`, #1357).
static func polish_entry(owned: Array[String], sold: Array[String] = []) -> Entry:
	var e := Entry.new(Lang.t("Mieszko I i Jan III"), -1)
	e.body.append(Lang.t("Mieszka I i Jana III wybierasz tylko do nowego zamku, po „Zacznij od nowa”."))
	e.body.append(Lang.t("Wybrany rządzi do końca tego zamku i nie zużywa wyboru władcy na sezon."))
	if sold.has(Rulers.MIESZKO) or sold.has(Rulers.JAN):
		e.body.append(Lang.t(PORTRAIT_SALE_TEXT))
	owned = owned + sold
	for id: String in [Rulers.MIESZKO, Rulers.JAN]:
		if owned.has(id):
			e.body.append("%s: %s." % [Rulers.ruler_name(id), Rulers.perk_text(id)])
			e.body.append(Lang.t("Cztery jednostki mają u niego własną nazwę i ikonę, a statystyki i koszty jak zwykle:"))
			for unit: int in UnitLook.names_of(id):
				e.body.append(UnitLook.both_names(unit, id))
	if owned.has(Rulers.MIESZKO):
		e.body.append(Lang.t("Zamek Mieszka wygląda jak gród Piastów, od epoki IV tylko w dodatkach. Jeden budynek ma własną nazwę:"))
		for kind: int in BuildingLook.MIESZKO_NAMES:
			e.body.append(BuildingLook.both_names(kind, Rulers.MIESZKO))
	if owned.has(Rulers.JAN):
		e.body.append(Lang.t("Zamek Jana wygląda od epoki IV jak barokowa rezydencja, wcześniej tylko w dodatkach. Jeden budynek ma własną nazwę:"))
		for kind: int in BuildingLook.JAN_NAMES:
			e.body.append(BuildingLook.both_names(kind, Rulers.JAN))
	e.body.append(Lang.t("Rozmiary, koszty i działanie budynków są takie jak zwykle."))
	if owned.has(Rulers.JAN):
		e.body.append(Lang.t("Osłona Jana działa na konnicę w siodle. Dragon, który zsiadł z konia, już jej nie ma."))
	e.body.append(Lang.t("Z Mieszkiem dostajesz migdałową tarczę i skrzyżowane miecze, a z Janem kartusz i skrzydła husarskie."))
	e.body.append(Lang.t("Każdy z nich ma dwa portrety. Gdy masz oba, wybierasz jeden na ekranie %s.")
			% Lang.t(RulerLookPanel.TITLE))
	e.body.append(Lang.t("Nic nie zakłada się samo. Dekoracje zakładasz na ekranie %s, także przy innym władcy.")
			% Lang.t(RulerLookPanel.TITLE))
	return e


## Władcy testerów (#1390, ADR 0247): skąd są, zasady wyboru, perki posiadanych (`owned`), wygląd zamku i dekoracje.
static func tester_entry(owned: Array[String]) -> Entry:
	var e := Entry.new(Lang.t("Władcy testerów"), -1)
	e.body.append(Lang.t("Prezent za pomoc w testach gry. Nie da się ich kupić."))
	e.body.append(Lang.t("Wybierasz jednego z nich tylko do nowego zamku: na starcie sezonu albo po „Zacznij od nowa”."))
	e.body.append(Lang.t("Wybrany rządzi do końca tego zamku i nie zużywa wyboru władcy na sezon."))
	for id in Rulers.TESTERS:
		if owned.has(id):
			e.body.append("%s: %s." % [Rulers.ruler_name(id), Rulers.perk_text(id)])
	e.body.append(Lang.t("Ich umiejętności działają tylko w zamku. W bitwie nic nie zmieniają."))
	e.body.append(Lang.t("Okna i proporce zamku świecą na błękitno, a trzy budynki mają mosiężną zębatkę:"))
	for kind in TesterLooks.GEAR_KINDS:
		e.body.append(Lang.t(BuildingTypes.NAMES[kind]))
	e.body.append(Lang.t("Z każdym dostajesz jego tarczę z ramką i ozdobę pod portretem."))
	e.body.append(Lang.t("Nic nie zakłada się samo. Dekoracje zakładasz na ekranie %s, także przy innym władcy.")
			% Lang.t(RulerLookPanel.TITLE))
	return e


## Władcy pustyni (#1406, ADR 0250): zasady wyboru, perki i nazwy jednostek (#1409) posiadanych (`owned`) oraz dekoracje.
static func desert_entry(owned: Array[String]) -> Entry:
	var e := Entry.new(Lang.t("Władcy pustyni"), -1)
	e.body.append(Lang.t("Saladyna i Al-Mansura wybierasz tylko do nowego zamku, po „Zacznij od nowa”."))
	e.body.append(Lang.t("Wybrany rządzi do końca tego zamku i nie zużywa wyboru władcy na sezon."))
	e.body.append(Lang.t("Ich zamek stoi na pustyni z oazą, także u rywala na mapie ataku. To tylko wygląd."))
	for id in Rulers.DESERT:
		if owned.has(id):
			e.body.append("%s: %s." % [Rulers.ruler_name(id), Rulers.perk_text(id)])
			e.body.append(Lang.t("Cztery jednostki mają u niego własną nazwę i ikonę, a statystyki i koszty jak zwykle:"))
			for unit: int in UnitLook.names_of(id):
				e.body.append(UnitLook.both_names(unit, id))
	e.body.append(Lang.t("Domy mają płaskie dachy z gliny. Saladyn ma własną Kasbę, Donżon i bramę do epoki III, a Al-Mansur od IV."))
	e.body.append(Lang.t("Dwa budynki mają u nich własną nazwę:"))
	for kind: int in BuildingLook.DESERT_NAMES:
		e.body.append(BuildingLook.both_names(kind, Rulers.SALADYN))
	e.body.append(Lang.t("Rozmiary, koszty i działanie budynków są takie jak zwykle."))
	if owned.has(Rulers.SALADYN):
		e.body.append(Lang.t("Zamek Saladyna osłabia morale atakujących na start bitwy, także w Oblężeniu."))
	if owned.has(Rulers.MANSUR):
		e.body.append(Lang.t("Słabsza konnica Al-Mansura to każda w siodle, także strzelcy na koniach. Dragon, który zsiadł z konia, bije jak zwykle."))
	e.body.append(Lang.t("Z Saladynem dostajesz okrągłą tarczę oraz łuk i kołczan, a z Al-Mansurem ośmiokątną tarczę i skrzyżowane muszkiety."))
	e.body.append(Lang.t("Nic nie zakłada się samo. Dekoracje zakładasz na ekranie %s, także przy innym władcy.")
			% Lang.t(RulerLookPanel.TITLE))
	return e


## Krzyżowcy (#1428, ADR 0252): zasady wyboru, pustynia (#1429), perki (#1430) i nazwy jednostek (#1431) posiadanych
## (`owned`), zamek (#1432) oraz dekoracje.
static func crusader_entry(owned: Array[String]) -> Entry:
	var e := Entry.new(Lang.t("Krzyżowcy"), -1)
	e.body.append(Lang.t("De Molaya i von Jungingena wybierasz tylko do nowego zamku, po „Zacznij od nowa”."))
	e.body.append(Lang.t("Wybrany rządzi do końca tego zamku i nie zużywa wyboru władcy na sezon."))
	e.body.append(Lang.t("Ich zamek stoi na pustyni z oazą, także u rywala na mapie ataku. To tylko wygląd."))
	for id in Rulers.CRUSADERS:
		if owned.has(id):
			e.body.append("%s: %s." % [Rulers.ruler_name(id), Rulers.perk_text(id)])
			e.body.append(Lang.t("Cztery jednostki mają u niego własną nazwę i ikonę, a statystyki i koszty jak zwykle:"))
			for unit: int in UnitLook.names_of(id):
				e.body.append(UnitLook.both_names(unit, id))
	e.body.append(Lang.t("Zamek de Molaya ma do epoki III okrągłe wieże z jasnego kamienia, a von Jungingena od epoki IV wieże z cegły. Jeden budynek ma własną nazwę:"))
	for kind: int in BuildingLook.CRUSADER_NAMES:
		e.body.append(BuildingLook.both_names(kind, Rulers.MOLAY))
	e.body.append(Lang.t("Rozmiary, koszty i działanie budynków są takie jak zwykle."))
	if owned.has(Rulers.MOLAY):
		e.body.append(Lang.t("Premię de Molaya ma każda konnica w siodle, także strzelcy na koniach. Dragon, który zsiadł z konia, bije bez niej."))
	if owned.has(Rulers.JUNGINGEN):
		e.body.append(Lang.t("Mocniejsze mury von Jungingena to wał, ostrokół albo mur, Pomost i brama. Działa to także w Oblężeniu."))
	e.body.append(Lang.t("Z de Molayem dostajesz białą tarczę z czerwonym krzyżem i czarno-białe chorągwie, a z von Jungingenem białą tarczę z czarnym krzyżem i skrzyżowane buławy."))
	e.body.append(Lang.t("Nic nie zakłada się samo. Dekoracje zakładasz na ekranie %s, także przy innym władcy.")
			% Lang.t(RulerLookPanel.TITLE))
	return e


## Władcy Japonii (#1452, ADR 0254): zasady wyboru, wiśnie (#1453), perki (#1454) i nazwy jednostek (#1455) posiadanych
## (`owned`), zamek (#1456) oraz dekoracje.
static func japan_entry(owned: Array[String]) -> Entry:
	var e := Entry.new(Lang.t("Władcy Japonii"), -1)
	e.body.append(Lang.t("Nobunagę i Ieyasu wybierasz tylko do nowego zamku, po „Zacznij od nowa”."))
	e.body.append(Lang.t("Wybrany rządzi do końca tego zamku i nie zużywa wyboru władcy na sezon."))
	e.body.append(Lang.t("Ich zamek stoi na zielonym terenie z kwitnącymi wiśniami, także u rywala na mapie ataku. To tylko wygląd."))
	for id in Rulers.JAPAN:
		if owned.has(id):
			e.body.append("%s: %s." % [Rulers.ruler_name(id), Rulers.perk_text(id)])
			e.body.append(Lang.t("Cztery jednostki mają u niego własną nazwę i ikonę, a statystyki i koszty jak zwykle:"))
			for unit: int in UnitLook.names_of(id):
				e.body.append(UnitLook.both_names(unit, id))
	e.body.append(Lang.t("Zamek Nobunagi jest do epoki III drewniany, pod strzechą, a Ieyasu od epoki IV biały, z piętrowymi dachami. Jeden budynek ma własną nazwę:"))
	for kind: int in BuildingLook.JAPAN_NAMES:
		e.body.append(BuildingLook.both_names(kind, Rulers.NOBUNAGA))
	e.body.append(Lang.t("Rozmiary, koszty i działanie budynków są takie jak zwykle."))
	if owned.has(Rulers.NOBUNAGA):
		e.body.append(Lang.t("Premię Nobunagi ma cała jego klasa strzelecka, gdy broni zamku. Słabsza konnica to każda w siodle. Dragon, który zsiadł z konia, bije jak zwykle."))
	if owned.has(Rulers.IEYASU):
		e.body.append(Lang.t("Ieyasu osłabia morale załogi zamku, który atakuje, na start bitwy. Ze Starostą w obronie oba minusy się sumują."))
	e.body.append(Lang.t("Z Nobunagą dostajesz tarczę z wachlarzem i skrzyżowane wachlarze, a z Ieyasu tarczę z lameli i skrzyżowane katany."))
	e.body.append(Lang.t("Nic nie zakłada się samo. Dekoracje zakładasz na ekranie %s, także przy innym władcy.")
			% Lang.t(RulerLookPanel.TITLE))
	return e


static func ruler_entry() -> Entry:
	var e := Entry.new(Lang.t("Władcy"), -1)
	e.body.append(Lang.t("%s jest zawsze dostępny i nie ma umiejętności. Nowych władców daje draft po sezonie.") % Rulers.ruler_name(
			Rulers.DEFAULT))
	e.body.append(Lang.t("Top 4 sezonu z ligi od %s wzwyż przez 48 h ustawia kolejność władców w poczcie albo panelu władcy.") %
			Lang.t(SeasonLadder.NAMES_GEN[SeasonState.TOP_LEAGUE - 1]))
	e.body.append(Lang.t("Serwer przydziela ich według miejsc, każdego władcę jednej osobie. Posiadanych się nie dostaje."))
	e.body.append(Lang.t("Na starcie sezonu wybierasz władcę z odblokowanych. Wybór zostaje do końca sezonu."))
	for id in Rulers.SEASONAL:
		e.body.append("%s: %s." % [Rulers.ruler_name(id), Rulers.innate_perk(id)])
	e.body.append(Lang.t("Umiejętność działa w każdej bitwie: w obronie zamku liczy się jego władca, w ataku władca atakującego."))
	e.body.append(Lang.t("Łup Wodza maleje tylko w ataku na gracza. Czas budowy Komesa dotyczy budynków z Gospodarki."))
	return e
