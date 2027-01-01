class_name BuildingTypes
extends RefCounted
## Budynki epoki I: rozmiar w kratkach, nazwa w UI i reguły łączenia umocnień.
## Wał i palisada to odcinki 1×1, które same łączą się z sąsiadami (autotiling N/E/S/W).
## Dwór to siedziba władcy: jeden na zamek, stoi od startu, a jego poziom jest poziomem zamku.
## Nie ma go na pasku budowy (BUILD_BAR). Wytwórcy (#90) dochodzą za Dworem, żeby numery rodzajów
## w starszych zapisach się nie zmieniły.

enum Kind {
	RAMPART, PALISADE, GATE, TOWER, LUMBER_HUT, MANOR,
	HUNTER, TANNERY, LEATHERWORKER, POLEARM, BOWSTRING, BOWYER, FLETCHER, SADDLER, TAR_KILN,
	FLAX_FIELD, FISHER, STABLE,
	BARRACKS, WARBAND_HOUSE, ARCHERY_RANGE,
	KEEP,
	## Chata tropicieli (#28, od S1): szkoli Tropicieli i wysyła zwiad. Po S3 Dom zwiadowców (#92),
	## w którym szkolą się też Zwiadowcy. Jeden rodzaj, więc stare zapisy Domu zwiadowców zostają.
	SCOUT_HOUSE,
	WATCHTOWER,
	## Komenda umocnień (#199): Sprawdź szczelność pierścienia i uszczelnij luki.
	SEAL_HOUSE,
	## Magazyn: podnosi pojemność drewna, kamienia i żywności ponad zapas Dworu.
	WAREHOUSE,
	## Pozostałe budynki MVP (#35): Fosa sucha (1×1, przechodnia, spowalnia), Kopiec (O1, podwyższa
	## sąsiednie wieże), Pole i spichlerz (żywność), Studnia (gaszenie pożarów), Kamieniołom (G4, kamień)
	## i Wieża sygnałowa (S2, budynek badań gałęzi Specjalne, wykrywanie zwiadu z #28).
	DRY_MOAT,
	MOUND,
	FARM,
	WELL,
	QUARRY,
	SIGNAL_TOWER,
	## Budynki epoki II spoza MVP (#102, ADR 0011): stawiane od razu na poziomie 6 (BuildConfig.start_level).
	## Młyn (#388, G5): premia do całej żywności, przy rzece.
	MILL,
	## Targ (#408): stoi od startu jak Dwór, jeden na zamek, bez poziomów, bez rozbiórki i bez produkcji.
	## Otwiera tylko sklep. W bitwie jest przeszkodą, nie celem (Battle).
	MARKET,
	## Wytwórcy epoki III (#462): Węglarz (G22, węgiel drzewny z drewna) i Kopalnia rudy (G23, żelazo z kamienia
	## i węgla). Stawiane od razu na poziomie 1 epoki III (BuildConfig.start_level, narastająco 11).
	CHARCOAL_BURNER,
	ORE_MINE,
	## Kuźnia (#463, A48): broń z żelaza (miecze, halabardy) z żelaza i drewna; od poziomu 11 jak wytwórcy wyżej.
	FORGE,
	## Płatnerz (#464, A49): kolczugi i zbroje płytowe z żelaza i skóry, bez złota (ADR 0033); od poziomu 11.
	ARMORER,
	## Warsztat kuszniczy (#465, A8): kusze z drewna, żelaza i cięciwy; od poziomu 11.
	CROSSBOW_WORKSHOP,
	## Fosa wodna (#446, O10, ADR 0037): odcinek 1×1 od poziomu 11, przechodni jak Fosa sucha. Taran atakującego
	## jej nie przejedzie, reszta atakujących idzie wpław wolniej (Battle).
	WATER_MOAT,
	## Pomost strzelecki (#389, ADR 0043): kratka 1×1 epoki I stawiana tylko na gotowym Wale ziemnym, który
	## zastępuje. Odcinek linii muru (is_wall_line) z 2 stanowiskami strzelców; sam nie strzela.
	PLATFORM,
	## Baszta okrągła (#444, O8): baszta 2×2 z kamienia od poziomu 11, stoi w linii muru jak Baszta czworoboczna
	## (is_tower). Odporniejsza, a w swoim zasięgu najpierw bije wrogów pod murem (brak martwego pola, Battle).
	ROUND_TOWER,
	## Kapliczka (#391, U1, ADR 0059): kratka 1×1 epoki I, od poziomu 6 (po U3 Wiara) Kaplica. Daje załodze
	## morale na start bitwy (BattleConfig.chapel_morale); liczy się jedna, na najwyższym poziomie.
	CHAPEL,
	## Rusznikarnia (#620, A55): hakownice z żelaza i drewna; pierwszy wytwórca epoki IV, od poziomu 16.
	GUNSMITH,
	## Prochownia (#616, G10, ADR 0077): proch z węgla drzewnego i saletry; kamienny wytwórca epoki IV, od poziomu 16.
	## Zniszczona w bitwie wybucha raz (BattleConfig.POWDER_BLAST_DAMAGE w sąsiadów obu stron).
	POWDER_HOUSE,
	## Tablica (#707, ADR 0085): stoi od startu przy Dworze jak Targ, jedna, bez poziomów, rozbiórki i przenoszenia.
	## Otwiera Wieści; w bitwie jest przeszkodą, nie celem (Battle).
	NOTICE_BOARD,
	## Warsztat oblężniczy (#662, ADR 0089): szkoli machiny bez prochu, od epoki I bez technologii, jeden na zamek.
	SIEGE_WORKSHOP,
	## Poborca podatkowy (#372, G28, ADR 0090): złoto do skrzyni (TaxCollector), jeden na zamek, bez poziomów.
	TAX_COLLECTOR,
	## Częstokół (#390, O4, ADR 0092): kratka 1×1 epoki II z wbitych ukośnie pali, od poziomu 6 do 10. Przechodni jak
	## Fosa sucha i nie do zburzenia; rani i spowalnia tylko konnicę atakującego (Battle).
	STAKES,
	## Powroźnik (#819, G29, ADR 0101): lina z lnu dla Taranu i Perriery; pierwszy wytwórca epoki II, od poziomu 6.
	ROPEMAKER,
	## Trofeum sezonu (#822, ADR 0109): ozdoba 1×1 z kolekcji gracza (sezon i liga w zapisie, BuildGrid.trophies),
	## bez poziomów, kosztu i kolejki. Poza paskiem budowy: stawia się z zakładki trofeów w panelu budowy. W bitwie
	## jest jak pusta kratka (Battle): przechodnie i nie jest celem.
	TROPHY,
	## Odlewnia dział (#960, G13, ADR 0130): murowany wielki piec epoki V, jeden na zamek, od poziomu 21. Gotowa podwaja
	## żelazo z Kopalni rudy (GoodsConfig.output_factor); sama nie ma jeszcze przepisów.
	FOUNDRY,
	## Bastion (#959, O14, ADR 0139): pięciokątny wał 2×2 epoki V z ceglaną okładziną, od poziomu 21. Baszta w linii muru
	## (is_tower) z grotem w jedną z 8 stron (BuildGrid.facings); kurtyna łączy się z nim tylko od strony szyi (gorge_joins).
	BASTION,
	## Kopalnia złota (#1036, G30, ADR 0148): szyb ze złotem, jedna na zamek, od epoki I, 3 poziomy na epokę
	## (BuildConfig.GOLD_LEVELS_PER_AGE). Złoto za cykle liczy i wypłaca serwer do skrzyni Poborcy (GoldMine).
	GOLD_MINE,
	## Odlewnia złota (#1038, G31, ADR 0148): piec z tyglem i formami na sztaby, jedna na zamek, od epoki II (poziom 4),
	## 3 poziomy na epokę. Gotowa podnosi złoto Kopalni złota o GoldMine.FOUNDRY_GOLD na cykl (liczy serwer). Od poziomu
	## MINT_LEVEL (7, epoka III, po G32) to Mennica (#1039): GoldMine.MINT_GOLD na cykl. To nie Odlewnia dział (FOUNDRY).
	GOLD_FOUNDRY,
	## Kantor (#1040, G33, ADR 0148): lada z wagą i okutą skrzynią, jeden na zamek, od epoki IV (poziom 10), 3 poziomy
	## na epokę. Gotowy powiększa wspólną skrzynię Poborcy i Kopalni złota z TaxCollector.CAP_DAYS do EXCHANGE_CAP_DAYS dób
	## (liczy serwer). Od poziomu BANK_LEVEL (13, epoka V, po G15) to Bank (#1041): +20% złota Kopalni i Poborcy
	## i −10% łupu złota z zamku (liczy serwer).
	EXCHANGE,
	## Fałszywe stanowisko (#448, S6, ADR 0188): drewniana makieta baszty 2×2 od epoki III (poziom 11, bez ulepszeń).
	## Zwiad i atakujący widzą ją jako TOWER (BuildGrid.decoy_level, serwer: `private.scout_intel`). W bitwie jest celem
	## jak baszta, ale nie strzela i nie ma stanowisk, więc nie należy do is_tower. Każda gotowa daje 2 fałszywe pułapki
	## (DefensePlan.decoy_limit).
	DECOY_TOWER,
	## Zielarnia (#470, U13, ADR 0190): zioła z żywności i opatrunki z lnu dla Cyrulika; wytwórca epoki III, od poziomu 11.
	HERBALIST,
	## Stok (#1085, O20, ADR 0180): glacis epoki VI, kratka 1×1 od poziomu 26 stawiana odcinkami jak fosa, przechodnia i nie
	## do zburzenia. Kule nad nim rykoszetują, a atakujący na nim jest odsłonięty (Battle.ricochet, Battle.exposed_damage).
	GLACIS,
	## Kazamata (#1085, O21, ADR 0180): sklepiona baszta 2×2 w linii muru od poziomu 26, trzy działa z O11, odporna na
	## ogień stromy (BattleConfig.STEEP_FIRE_UNITS).
	CASEMATE,
	## Reduta (#1085, O22, ADR 0180): zamknięty szaniec 2×2 poza linią muru (is_outwork), działo z własnym zapasem prochu.
	REDOUBT,
	## Fort zewnętrzny (#1085, O22, ADR 0180): lunet 2×2 poza linią muru (is_outwork), strzały i działo o większym zasięgu.
	## Grot sam patrzy od Dworu (BuildGrid.default_facing), bez pola w zapisie.
	LUNETTE,
	## Saletrzarnia (#643, G10, ADR 0183): saletra z żywności i drewna; kamienny wytwórca epoki IV, od poziomu 16.
	SALTPETRE_WORKS,
	## Szpital (#642, U7, ADR 0194): szkoli Namiot medyka; jeden na zamek, od poziomu 11.
	HOSPITAL,
	## Śluza (#1273, O10, ADR 0196): przy Fosie zalewowej; moczy proch strzelców wroga w wodzie. Jedna na zamek, od poziomu 16.
	SLUICE,
	## Barbakan (#615, O12, ADR 0200): przedbramie 3×2 dłuższym bokiem przy Bramie od zewnątrz. Po zburzeniu jego kratki to
	## szyja, w której wróg zwalnia i traci HP, póki brama stoi. Jeden na zamek, od poziomu 16.
	BARBICAN,
	## Rawelin (#1256, O16, ADR 0207): trójkątne dzieło 2×2 poza linią muru (is_outwork) od poziomu 21, grot sam patrzy od
	## Dworu. Póki stoi, kule w Mur, Bramę i baszty blisko niego zadają mniej (Battle.ravelin_cover).
	RAVELIN,
	## Droga kryta (#1257, O16, ADR 0210): kratka 1×1 przed fosą (BuildGrid.touches_moat), stawiana odcinkami od poziomu 21.
	## Nie jest przeszkodą. Dwaj strzelcy obrońcy na kratce dostają mniej od strzał (Battle.covered_way).
	COVERED_WAY,
	## Sztab (#1086, ADR 0231): szkoli Dobosza, Miniera i Pontoniera (#1090) i bada Specjalne epoki VI; jeden na zamek, od poziomu 26, bez technologii.
	HEADQUARTERS,
	## Magazyn kazamatowy (#1086, G16, ADR 0233): chroni 70–78% zapasów przed łupem PvP (BattleResult.protected_percent);
	## jeden na zamek, od poziomu 26, bez dodatkowej pojemności.
	CASEMATE_STORE,
	## Karczma (#525, ADR 0242): załoga o złamanym morale walczy jeszcze chwilę (BattleConfig.tavern_courage_ticks); jedna na
	## zamek, od poziomu 1, bez technologii.
	TAVERN,
}
## Stan budynku zależny od wytrzymałości: cały, pęknięcia, wyrwa w blankach, gruz.
enum State { INTACT, CRACKED, BREACHED, RUBBLE }

## Chata tropicieli po zbadaniu S3 (BuildingTypes.name_of).
const SCOUT_HOUSE_S3_NAME := "Dom zwiadowców"
## Nazwy od poziomu 11 (epoka III, ADR 0022, #103): ta sama budowla, tylko z kamienia. Wał i Fosa sucha
## zmieniają tylko rysunek.
const AGE_III_NAMES: Dictionary[int, String] = {
	Kind.PALISADE: "Mur kurtynowy", Kind.TOWER: "Baszta czworoboczna", Kind.GATE: "Brama z broną",
	Kind.KEEP: "Donżon", Kind.MANOR: "Dom kasztelana",
}
## Dwór od poziomu 11 to Dom kasztelana (#447, ADR 0042): sama nazwa, rysunek zostaje.
const AGE_III_SHORT_NAMES: Dictionary[int, String] = {
	Kind.PALISADE: "Mur", Kind.TOWER: "Baszta", Kind.GATE: "Brama", Kind.KEEP: "Donżon", Kind.MANOR: "Dwór",
}
## Nazwy epoki IV (#613): od poziomu 16 Mur kurtynowy staje się niższym i grubszym Murem obniżonym i pogrubionym.
## Odporność na kule (−40%) daje mu O13 (#612, ADR 0076). Krótka nazwa zostaje z AGE_III_SHORT_NAMES („Mur”).
## Baszta okrągła od poziomu 16 to Baszta artyleryjska (rondel, #614); miejsce na działo daje jej O11 (Battle.gun_slots).
const AGE_IV_NAMES: Dictionary[int, String] = {
	Kind.PALISADE: "Mur obniżony i pogrubiony", Kind.ROUND_TOWER: "Baszta artyleryjska",
}
## Krótkie nazwy epoki IV (#614), przed AGE_III_SHORT_NAMES.
const AGE_IV_SHORT_NAMES: Dictionary[int, String] = {Kind.ROUND_TOWER: "Rondel"}
## Nazwy epoki V (#958, ADR 0129): od poziomu 21 mur to niższa i szersza Kurtyna ziemna z okładziną. Odporność na kule
## (−55%) daje jej O15 (BattleConfig.EARTH_CURTAIN_MIN_LEVEL).
const AGE_V_NAMES: Dictionary[int, String] = {Kind.PALISADE: "Kurtyna ziemna z okładziną"}
## Krótkie nazwy epoki V (#958), przed AGE_IV_SHORT_NAMES.
const AGE_V_SHORT_NAMES: Dictionary[int, String] = {Kind.PALISADE: "Kurtyna"}
## Nazwy epoki VI (#1084, ADR 0182): od poziomu 26 Dwór to Cytadela. Donżon i Kurtyna zachowują nazwy.
const AGE_VI_NAMES: Dictionary[int, String] = {Kind.MANOR: "Cytadela"}
## Kapliczka od poziomu 6 (epoka II, #391, ADR 0059) to murowana Kaplica.
const CHAPEL_AGE_II_NAME := "Kaplica"
## Odlewnia złota od poziomu MINT_LEVEL (pierwszy poziom budynku złota w epoce III, #1039, ADR 0148) to Mennica.
const MINT_LEVEL := 7
const MINT_NAME := "Mennica"
## Kantor od poziomu BANK_LEVEL (pierwszy poziom budynku złota w epoce V, #1041, ADR 0148) to Bank.
const BANK_LEVEL := 13
const BANK_NAME := "Bank"
## Donżon w epoce II (od poziomu 6, ADR 0027): Wieża na kopcu. W epoce III Donżon (AGE_III_NAMES).
const KEEP_AGE_II_NAME := "Wieża na kopcu"
## Budowle, które od poziomu 11 są z kamienia (ADR 0026): topór i ogień nie mają przeciw nim premii.
## Brama z broną zostaje drewniana, bo jej wrota są z drewna.
const AGE_III_STONE: Array[int] = [Kind.RAMPART, Kind.PALISADE, Kind.TOWER, Kind.KEEP, Kind.DRY_MOAT]

const MAX_LEVEL := 5
## Najniższy procent wytrzymałości, przy którym budynek jest jeszcze w danym stanie
## (cały, pęknięcia, wyrwa). Przy 0% zostaje gruz.
const STATE_MIN_HP_PERCENT: Array[int] = [76, 41, 1]
## Bity maski sąsiadów dla autotilingu.
const N := 1
const E := 2
const S := 4
const W := 8

const NAMES: Array[String] = ["Wał grodowy", "Ostrokół", "Wrota grodowe", "Stołp drewniany", "Chata rębacza", "Dwór",
		"Chata łowczego", "Garbarnia", "Skórnik", "Drzewcarz", "Cięciwiarz", "Łukmistrz",
		"Grotnik", "Rymarz", "Smolarnia", "Pole lnu", "Rybak", "Masztalnia", "Kwatery żołdaków", "Dwór drużyny", "Plac łuczniczy",
		"Donżon", "Stanica zwiadu", "Stróża", "Kasztelania", "Magazyn",
		"Suchy rów", "Gródek stożkowaty", "Pole i spichlerz", "Studnia", "Kamieniołom", "Wieża ogniowa", "Młyn", "Targ",
		"Mielerz", "Kopalnia rudy", "Kuźnia", "Płatnerz", "Warsztat samostrzałów", "Fosa zalewowa",
		"Hurdycja", "Basteja", "Kapliczka", "Puszkarz", "Prochownia", "Tablica",
		"Warsztat machin", "Poborca podatkowy", "Zasieki", "Powroźnik", "Trofeum sezonu", "Odlewnia dział", "Bastion",
		"Kopalnia złota", "Odlewnia złota", "Kantor", "Fałszywe stanowisko", "Zielarnia",
		"Stok", "Kazamata", "Reduta", "Fort zewnętrzny", "Saletrzarnia", "Szpital", "Śluza", "Barbakan", "Rawelin",
		"Droga kryta", "Sztab", "Magazyn kazamatowy", "Karczma"]
## Napisy na kafelkach panelu budowy (BuildPanel, ok. 57–71 px).
const SHORT_NAMES: Array[String] = ["Wał", "Ostrokół", "Wrota", "Stołp", "Rębacz", "Dwór",
		"Łowczy", "Garbarnia", "Skórnik", "Drzewcarz", "Cięciwy", "Łukmistrz", "Grotnik", "Rymarz", "Smolarnia",
		"Len", "Rybak", "Masztalnia", "Kwatery", "Drużyna", "Strzelnica", "Donżon",
		"Zwiad", "Stróża", "Kasztelania", "Magazyn", "Przekop", "Kopiec", "Spichlerz", "Studnia", "Kamień",
		"Ogniowa", "Młyn", "Targ", "Mielerz", "Kopalnia",
		"Kuźnia", "Płatnerz", "Kusze", "Fosa", "Hurdycja", "Basteja", "Kapliczka", "Puszkarz", "Prochownia",
		"Tablica", "Machiny", "Poborca", "Zasieki", "Powroźnik", "Trofeum", "Odlewnia", "Bastion", "Szyb złota",
		"Odlewnia", "Kantor", "Makieta", "Zielarnia", "Stok", "Kazamata", "Reduta", "Fort", "Saletra", "Szpital", "Śluza",
		"Barbakan", "Rawelin", "Droga kryta", "Sztab", "Kazamatowy", "Karczma"]
## Rozmiar w kratkach (#340, ADR 0005): Koszary 3×3, budynki wojska, Magazyn i pola 3×2 (poziomo),
## reszta 2×2, a umocnienia 1×1 i brama 3×1. Budynek ze starszego zapisu zostaje w zapisanym prostokącie
## (BuildGrid.cells_of), więc ta tabela dotyczy tylko nowych budowli.
const SIZES: Array[Vector2i] = [Vector2i(1, 1), Vector2i(1, 1), Vector2i(3, 1), Vector2i(2, 2), Vector2i(2, 2),
		Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2),
		Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 2), Vector2i(3, 2),
		Vector2i(3, 3), Vector2i(3, 2), Vector2i(3, 2), Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2),
		Vector2i(3, 2), Vector2i(1, 1), Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 2), Vector2i(3, 2),
		Vector2i(2, 2), Vector2i(2, 2), Vector2i(4, 4), Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2),
		Vector2i(2, 2), Vector2i(2, 2), Vector2i(1, 1), Vector2i(1, 1), Vector2i(2, 2), Vector2i(1, 1), Vector2i(2, 2), Vector2i(2, 2),
		Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2), Vector2i(1, 1), Vector2i(2, 2), Vector2i(1, 1), Vector2i(3, 2),
		Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2),
		Vector2i(1, 1), Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2),
		Vector2i(3, 2), Vector2i(2, 2), Vector2i(1, 1), Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2)]
## Rodzaje na pasku budowy, w kolejności przycisków (bez Dworu): umocnienia, gospodarka (#122),
## Magazyn, wytwórcy w kolejności łańcucha, na końcu budynki rekrutacji (#119), Chata tropicieli (#28, #92)
## i Wieża sygnałowa (#35). Częstokół (#390) stoi za Fosą wodną. Młyn (#388) stoi za Rybakiem, a Węglarz, Kopalnia rudy (#462), Kuźnia (#463),
## Płatnerz (#464), Warsztat kuszniczy (#465), Rusznikarnia (#620), Prochownia (#616) i Odlewnia dział (#960) za Smolarnią. Powroźnik (#819)
## stoi za Cięciwiarzem, a Zielarnia (#470) za Warsztatem kuszniczym. Fosa wodna (#446) stoi za Fosą suchą, a Pomost
## strzelecki (#389) i Baszta okrągła (#444) za Wieżą, a Bastion (#959) za Basztą okrągłą, a za nim Rawelin (#1256), Kazamata, Reduta i Fort
## zewnętrzny (#1085); Droga kryta (#1257) i Stok (#1085) stoją za Częstokołem, a za nimi Śluza (#1273) i Barbakan (#615). Fałszywe stanowisko (#448) stoi za Kasztelanią. Warsztat oblężniczy (#662) za Strzelnicą, a Poborca podatkowy (#372), Kopalnia złota (#1036), Odlewnia złota (#1038) i Kantor (#1040) za Magazynem. Kapliczka (#391)
## za Wieżą sygnałową, za nią Karczma (#525), a na końcu Szpital (#642) i Sztab (#1086). Magazyn kazamatowy (#1086) stoi za Magazynem.
const BUILD_BAR: Array[int] = [Kind.RAMPART, Kind.PALISADE, Kind.GATE, Kind.TOWER, Kind.ROUND_TOWER, Kind.BASTION, Kind.RAVELIN, Kind.CASEMATE, Kind.REDOUBT, Kind.LUNETTE, Kind.PLATFORM, Kind.DRY_MOAT, Kind.WATER_MOAT, Kind.STAKES, Kind.COVERED_WAY, Kind.GLACIS, Kind.SLUICE, Kind.BARBICAN, Kind.MOUND,
		Kind.SEAL_HOUSE, Kind.LUMBER_HUT, Kind.FARM, Kind.FISHER, Kind.MILL, Kind.FLAX_FIELD, Kind.QUARRY, Kind.WELL,
		Kind.WAREHOUSE, Kind.CASEMATE_STORE, Kind.TAX_COLLECTOR, Kind.GOLD_MINE, Kind.GOLD_FOUNDRY, Kind.EXCHANGE, Kind.HUNTER, Kind.TANNERY, Kind.LEATHERWORKER, Kind.POLEARM, Kind.BOWSTRING, Kind.ROPEMAKER, Kind.BOWYER,
		Kind.FLETCHER, Kind.SADDLER, Kind.STABLE, Kind.TAR_KILN, Kind.CHARCOAL_BURNER, Kind.ORE_MINE,
		Kind.FORGE, Kind.ARMORER, Kind.CROSSBOW_WORKSHOP, Kind.HERBALIST, Kind.GUNSMITH, Kind.SALTPETRE_WORKS, Kind.POWDER_HOUSE, Kind.FOUNDRY, Kind.BARRACKS,
		Kind.WARBAND_HOUSE,
		Kind.ARCHERY_RANGE, Kind.SIEGE_WORKSHOP, Kind.SCOUT_HOUSE, Kind.DECOY_TOWER, Kind.SIGNAL_TOWER, Kind.CHAPEL, Kind.TAVERN,
		Kind.HOSPITAL, Kind.HEADQUARTERS]


## Kategorie w panelu budowy (po teście na telefonie): zakładki zamiast jednego długiego paska.
enum Category { DEFENSE, ECONOMY, PRODUCERS, MILITARY }
const CATEGORY_NAMES: Array[String] = ["Umocnienia", "Gospodarka", "Wytwórcy", "Wojsko"]
## Rodzaje w kategoriach, w kolejności kafelków (ta sama kolejność co BUILD_BAR).
const CATEGORIES: Array = [
	[Kind.RAMPART, Kind.PALISADE, Kind.GATE, Kind.TOWER, Kind.ROUND_TOWER, Kind.BASTION, Kind.RAVELIN, Kind.CASEMATE, Kind.REDOUBT, Kind.LUNETTE, Kind.PLATFORM, Kind.DRY_MOAT, Kind.WATER_MOAT, Kind.STAKES, Kind.COVERED_WAY, Kind.GLACIS, Kind.SLUICE, Kind.BARBICAN, Kind.MOUND,
			Kind.SEAL_HOUSE],
	[Kind.LUMBER_HUT, Kind.FARM, Kind.FISHER, Kind.MILL, Kind.FLAX_FIELD, Kind.QUARRY, Kind.WELL, Kind.WAREHOUSE,
			Kind.CASEMATE_STORE, Kind.TAX_COLLECTOR, Kind.GOLD_MINE, Kind.GOLD_FOUNDRY, Kind.EXCHANGE],
	[Kind.HUNTER, Kind.TANNERY, Kind.LEATHERWORKER, Kind.POLEARM, Kind.BOWSTRING, Kind.ROPEMAKER, Kind.BOWYER,
			Kind.FLETCHER, Kind.SADDLER, Kind.TAR_KILN, Kind.CHARCOAL_BURNER, Kind.ORE_MINE, Kind.FORGE, Kind.ARMORER,
			Kind.CROSSBOW_WORKSHOP, Kind.HERBALIST, Kind.GUNSMITH, Kind.SALTPETRE_WORKS, Kind.POWDER_HOUSE, Kind.FOUNDRY],
	[Kind.BARRACKS, Kind.WARBAND_HOUSE, Kind.ARCHERY_RANGE, Kind.STABLE, Kind.SIEGE_WORKSHOP, Kind.SCOUT_HOUSE,
			Kind.DECOY_TOWER, Kind.SIGNAL_TOWER, Kind.CHAPEL, Kind.TAVERN, Kind.HOSPITAL, Kind.HEADQUARTERS],
]


static func in_category(cat: int) -> Array[int]:
	var out: Array[int] = []
	out.assign(CATEGORIES[cat] as Array)
	return out


## Kategoria rodzaju albo -1 (Dwór nie stoi w panelu).
static func category(kind: int) -> int:
	for i in CATEGORIES.size():
		if (CATEGORIES[i] as Array).has(kind):
			return i
	return -1


static func count() -> int:
	return NAMES.size()


## Nazwa budynku w UI z uwzględnieniem badań i poziomu: Chata tropicieli (#28) po S3 staje się Domem
## zwiadowców (#92), w którym szkolą się też Zwiadowcy, a od poziomu 11 (`level`, narastająco) mury, wieża,
## brama i donżon mają nazwy epoki III (AGE_III_NAMES), od poziomu 16 mur i Baszta okrągła nazwy epoki IV
## (AGE_IV_NAMES, #613, #614), od poziomu 21 mur nazwę epoki V (AGE_V_NAMES, #958), a od
## poziomu 26 Dwór nazwę epoki VI (AGE_VI_NAMES, #1084). Odlewnia złota od poziomu MINT_LEVEL
## (w skali budynku złota) to Mennica (#1039), a Kantor od poziomu BANK_LEVEL to Bank (#1041).
## Bez `research` i `level` nazwa z NAMES.
static func name_of(kind: int, research: Research = null, level: int = 0) -> String:
	if kind == Kind.SCOUT_HOUSE and research != null and research.is_done("S3"):
		return Lang.t(SCOUT_HOUSE_S3_NAME)
	if Ages.of_level(level) >= 5 and AGE_VI_NAMES.has(kind):
		return Lang.t(AGE_VI_NAMES[kind])
	if Ages.of_level(level) >= 4 and AGE_V_NAMES.has(kind):
		return Lang.t(AGE_V_NAMES[kind])
	if Ages.of_level(level) >= 3 and AGE_IV_NAMES.has(kind):
		return Lang.t(AGE_IV_NAMES[kind])
	if Ages.of_level(level) >= 2 and AGE_III_NAMES.has(kind):
		return Lang.t(AGE_III_NAMES[kind])
	if kind == Kind.KEEP and Ages.of_level(level) == 1:
		return Lang.t(KEEP_AGE_II_NAME)
	if kind == Kind.CHAPEL and Ages.of_level(level) >= 1:
		return Lang.t(CHAPEL_AGE_II_NAME)
	if kind == Kind.GOLD_FOUNDRY and level >= MINT_LEVEL:
		return Lang.t(MINT_NAME)
	if kind == Kind.EXCHANGE and level >= BANK_LEVEL:
		return Lang.t(BANK_NAME)
	return Lang.t(NAMES[kind])


## Krótka nazwa (kafelki, kolejka) z uwzględnieniem poziomu, jak name_of.
static func short_name_of(kind: int, level: int = 0) -> String:
	if Ages.of_level(level) >= 4 and AGE_V_SHORT_NAMES.has(kind):
		return Lang.short(AGE_V_SHORT_NAMES[kind])
	if Ages.of_level(level) >= 3 and AGE_IV_SHORT_NAMES.has(kind):
		return Lang.short(AGE_IV_SHORT_NAMES[kind])
	if Ages.of_level(level) >= 2 and AGE_III_SHORT_NAMES.has(kind):
		return Lang.short(AGE_III_SHORT_NAMES[kind])
	if kind == Kind.CHAPEL and Ages.of_level(level) >= 1:
		return Lang.short(CHAPEL_AGE_II_NAME)
	if kind == Kind.GOLD_FOUNDRY and level >= MINT_LEVEL:
		return Lang.short(MINT_NAME)
	if kind == Kind.EXCHANGE and level >= BANK_LEVEL:
		return Lang.short(BANK_NAME)
	return Lang.short(SHORT_NAMES[kind])


## Czy budynek jest z drewna (wszystko poza wałem ziemnym, polem lnu, fosą suchą i wodną, #446, kopcem, studnią,
## kamieniołomem, kopalnią rudy, #462, kuźnią, #463, płatnerzem, #464, warsztatem kuszniczym, #465,
## rusznikarnią, #620, prochownią, #616, odlewnią dział, #960, bastionem, #959, obroną epoki VI, #1085, śluzą, #1273, barbakanem, #615, rawelinem, #1256, drogą krytą, #1257, sztabem i magazynem kazamatowym, #1086). Topór
## i ogień działają mocniej na drewno (#15). Pomost strzelecki (#389, ADR 0043) stoi na wale i ma jego
## reguły: nie płonie, topór nie ma premii. Baszta okrągła (#444) stoi od poziomu 11, więc jest z kamienia.
static func is_wooden(kind: int) -> bool:
	return not kind in [Kind.RAMPART, Kind.FLAX_FIELD, Kind.DRY_MOAT, Kind.MOUND, Kind.WELL, Kind.QUARRY,
			Kind.ORE_MINE, Kind.FORGE, Kind.ARMORER, Kind.CROSSBOW_WORKSHOP, Kind.WATER_MOAT, Kind.PLATFORM,
			Kind.ROUND_TOWER, Kind.GUNSMITH, Kind.POWDER_HOUSE, Kind.FOUNDRY, Kind.BASTION, Kind.GLACIS, Kind.CASEMATE,
			Kind.REDOUBT, Kind.LUNETTE, Kind.SALTPETRE_WORKS, Kind.SLUICE, Kind.BARBICAN, Kind.RAVELIN,
			Kind.COVERED_WAY, Kind.HEADQUARTERS, Kind.CASEMATE_STORE]


## Czy budynek na poziomie `level` (narastająco) jest z drewna: jak is_wooden, ale od poziomu 11 mur,
## baszta i donżon są z kamienia (AGE_III_STONE, ADR 0026). Kapliczka (#391) od poziomu 6 to murowana Kaplica.
## `level` 0 to rodzaj bez poziomu (jak is_wooden).
static func is_wooden_at(kind: int, level: int) -> bool:
	if Ages.of_level(level) >= 2 and AGE_III_STONE.has(kind):
		return false
	if kind == Kind.CHAPEL and Ages.of_level(level) >= 1:
		return false
	return is_wooden(kind)


## Czy przez budynek da się przejść w bitwie (#35): Fosa sucha i Fosa wodna (#446) to rowy, nie przeszkody.
## Nie blokują drogi pieszym i nie da się ich zburzyć, tylko spowalniają atakujących (Battle). Fosy wodnej
## nie przejedzie Taran atakującego (ADR 0037). Częstokół (#390, ADR 0092) też jest przejściem: rani i spowalnia
## tylko konnicę atakującego. Stok (#1085, ADR 0180) to łagodny nasyp, a Droga kryta (#1257, ADR 0210) ścieżka za
## przedpiersiem: nikogo nie spowalniają.
static func is_passable(kind: int) -> bool:
	return kind == Kind.DRY_MOAT or kind == Kind.WATER_MOAT or kind == Kind.STAKES or kind == Kind.GLACIS \
			or kind == Kind.COVERED_WAY


## Czy to fosa (sucha albo wodna). Odcinki fosy wodnej łączą się na rysunku z każdą sąsiednią fosą.
static func is_moat(kind: int) -> bool:
	return kind == Kind.DRY_MOAT or kind == Kind.WATER_MOAT


## Czy rysunek zależy od maski (BuildGrid.wall_mask): wał, palisada i Pomost strzelecki (#389, autotiling murów)
## oraz fosy: wodna (#446) ma skarpę od strony bez sąsiedniej fosy, a obie zimą śnieg na tym brzegu (SnowCover.apply_rim),
## biorą maskę sąsiadów N/E/S/W, Stok (#1085) maskę sąsiednich Stoków, Droga kryta (#1257) boki, od których ma fosę, Śluza (#1273) bok, od którego ma Fosę zalewową,
## Barbakan (#615) bok z Bramą, a Bastion (#959), Fort zewnętrzny (#1085) i Rawelin (#1256) kierunek grotu (Facing).
static func has_mask(kind: int) -> bool:
	return is_wall_line(kind) or is_moat(kind) or kind == Kind.GLACIS or kind == Kind.SLUICE \
			or kind == Kind.BARBICAN or kind == Kind.COVERED_WAY or points_out(kind)


## Czy budynek stoi tylko przy wodzie: Rybak (#122) i Młyn wodny (#388).
static func needs_water(kind: int) -> bool:
	return kind == Kind.FISHER or kind == Kind.MILL


## Budynki, które zamek ma od startu, po jednym, i których nie da się rozebrać: Dwór, donżon (#120),
## Strażnica (PvE, #177), Targ (#408) i Tablica (#707).
static func is_unique(kind: int) -> bool:
	return kind == Kind.MANOR or kind == Kind.KEEP or kind == Kind.WATCHTOWER or kind == Kind.MARKET \
			or kind == Kind.NOTICE_BOARD


## Czy gracz stawia najwyżej jeden budynek tego rodzaju (BuildQueue.Result.ONE_PER_CASTLE): Warsztat oblężniczy
## (#662, ADR 0089), do którego stoi wiele poziomów, Poborca podatkowy (#372, ADR 0090) i Odlewnia dział (#960, ADR 0130):
## druga nie podwoiłaby żelaza jeszcze raz, Kopalnia złota (#1036, ADR 0148), Odlewnia złota (#1038), Kantor (#1040)
## oraz budynki zwiadu (#392): Stanica zwiadu (Dom zwiadowców) i Wieża ogniowa, których limit trzyma na serwerze
## `private.building_count_limit`, a także Szpital (#642), Śluza (#1273), Barbakan (#615), Sztab i Magazyn kazamatowy (#1086)
## i Karczma (#525). Kasztelanię liczy ten sam limit serwera co budynki zwiadu.
static func one_per_castle(kind: int) -> bool:
	return kind == Kind.SIEGE_WORKSHOP or kind == Kind.TAX_COLLECTOR or kind == Kind.FOUNDRY or kind == Kind.GOLD_MINE \
			or kind == Kind.GOLD_FOUNDRY or kind == Kind.EXCHANGE or kind == Kind.SCOUT_HOUSE or kind == Kind.SIGNAL_TOWER \
			or kind == Kind.HOSPITAL or kind == Kind.SLUICE or kind == Kind.BARBICAN or kind == Kind.HEADQUARTERS \
			or kind == Kind.CASEMATE_STORE or kind == Kind.TAVERN or kind == Kind.SEAL_HOUSE


## Czy budynek ma poziomy do ulepszania. Strażnica (#177) ma jeden poziom (decyzja właścicielki):
## ulepszenie nic by w PvE nie zmieniało. Donżon (#232), Targ (#408), Tablica (#707) i Poborca podatkowy (#372,
## stawkę podnosi epoka zamku, ADR 0090) też się nie ulepszają, a Fałszywe stanowisko (#448) stoi zawsze na poziomie 11.
static func has_levels(kind: int) -> bool:
	return kind != Kind.WATCHTOWER and kind != Kind.KEEP and kind != Kind.MARKET and kind != Kind.NOTICE_BOARD \
			and kind != Kind.TAX_COLLECTOR and kind != Kind.TROPHY and kind != Kind.DECOY_TOWER


## Czy budynek jest w bitwie tylko przeszkodą (#408): blokuje drogę, ale nie ma wytrzymałości, nie jest
## celem i nie da się go zburzyć. Tak stoją Targ i Tablica (#707).
static func is_obstacle(kind: int) -> bool:
	return kind == Kind.MARKET or kind == Kind.NOTICE_BOARD


## Czy budynek jest w bitwie jak pusta kratka (#822, ADR 0109): przechodni, bez wytrzymałości i nie jest celem.
## Tak stoi Trofeum sezonu, ozdoba bez wpływu na bitwę.
static func is_decoration(kind: int) -> bool:
	return kind == Kind.TROPHY


## Liczba rodzajów, które gracz stawia z panelu budowy (bez Dworu i donżonu).
static func buildable_count() -> int:
	return BUILD_BAR.size()


## Rodzaj budynku na miejscu `index` listy BUILD_BAR (kolejność rodzajów w panelu budowy).
static func bar_kind(index: int) -> int:
	return BUILD_BAR[clampi(index, 0, BUILD_BAR.size() - 1)]


static func size_of(kind: int) -> Vector2i:
	return SIZES[kind]


## Czy gracz może obrócić budynek przy stawianiu (#368): budynki 3×2 stają też jako 2×3. Brama (3×1) obraca się
## sama w linii umocnień, więc tu jej nie ma.
static func can_rotate(kind: int) -> bool:
	return SIZES[kind] == Vector2i(3, 2)


## Rozmiar nowego budynku w kratkach z obrotem gracza (#368): `rotated` zamienia boki tylko przy can_rotate.
static func placed_size(kind: int, rotated: bool) -> Vector2i:
	var s := size_of(kind)
	return Vector2i(s.y, s.x) if rotated and can_rotate(kind) else s


static func is_wall(kind: int) -> bool:
	return kind == Kind.RAMPART or kind == Kind.PALISADE


## Czy budynek stawia się odcinkami 1..BuildConfig.SEGMENT_MAX kratek jednym zleceniem: wał, palisada (#371)
## oraz Fosa sucha i Fosa wodna (#665), Stok (#1085), Zasieki (ADR 0193) i Droga kryta (#1257). Odcinek ulepsza się i rozbiera
## w całości, a w bitwie każda kratka zostaje osobnym budynkiem 1×1.
static func has_segments(kind: int) -> bool:
	return is_wall(kind) or is_moat(kind) or kind == Kind.STAKES or kind == Kind.GLACIS \
			or kind == Kind.COVERED_WAY


## Czy budynek jest basztą w linii muru: Wieża drewniana / Baszta czworoboczna, Baszta okrągła (#444), Bastion (#959)
## albo Kazamata (#1085). Stoją w linii umocnień, same strzelają i mają stanowiska strzelców.
static func is_tower(kind: int) -> bool:
	return kind == Kind.TOWER or kind == Kind.ROUND_TOWER or kind == Kind.BASTION or kind == Kind.CASEMATE


## Czy budynek to dzieło zewnętrzne (#1085, ADR 0180): Reduta, Fort zewnętrzny albo Rawelin (#1256, ADR 0207). Strzelają
## same, ale stoją poza linią muru: kurtyna się z nimi nie łączy, nie zastępują odcinków i nie mają stanowisk strzelców.
static func is_outwork(kind: int) -> bool:
	return kind == Kind.REDOUBT or kind == Kind.LUNETTE or kind == Kind.RAVELIN


## Umocnienia, które z O9 Machikuły zrzucają kamienie (#445, ADR 0187): Mur, baszty i brama, bez Wału, Hurdycji i donżonu.
static func has_machicolations(kind: int) -> bool:
	return kind == Kind.PALISADE or kind == Kind.GATE or is_tower(kind)


## Kierunek grotu Bastionu (#959, ADR 0139): 8 stron zgodnie z ruchem wskazówek zegara od północy. Numer idzie do zapisu
## (ósme pole wpisu budynku, BuildGrid.save_data) i na serwer, więc kolejność się nie zmienia.
enum Facing { N, NE, E, SE, S, SW, W, NW }
## Wektor grotu dla każdego Facing (y w dół, jak kratki mapy).
const FACING_DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1),
		Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]
## Napisy przycisku orientacji (skróty stron świata).
const FACING_NAMES: Array[String] = ["Pn", "Pn-Wsch", "Wsch", "Pd-Wsch", "Pd", "Pd-Zach", "Zach", "Pn-Zach"]


## Czy budynek ma kierunek grotu wybierany przy stawianiu (#959): Bastion.
static func has_facing(kind: int) -> bool:
	return kind == Kind.BASTION


## Czy rysunek budynku ma grot w jedną z 8 stron (BuildGrid.facing_of): Bastion (#959), wybierany przez gracza, oraz Fort
## zewnętrzny (#1085) i Rawelin (#1256), zawsze od Dworu.
static func points_out(kind: int) -> bool:
	return has_facing(kind) or kind == Kind.LUNETTE or kind == Kind.RAVELIN


## Następny kierunek grotu przy przycisku orientacji: o 45° zgodnie z ruchem wskazówek zegara.
static func next_facing(facing: int) -> int:
	return posmod(facing + 1, FACING_DIRS.size())


## Kierunek grotu od punktu `from` w stronę `to` (np. od Dworu do bastionu): najbliższa z 8 stron w liczbach
## całkowitych. Oś przeważa, gdy druga składowa jest mniejsza niż jej 5/12 (tg 22,5° ≈ 0,414); zero to Pd.
static func facing_toward(from: Vector2i, to: Vector2i) -> int:
	var d := to - from
	if d == Vector2i.ZERO:
		return Facing.S
	var ax := absi(d.x)
	var ay := absi(d.y)
	var sx := signi(d.x) if ax * 12 >= ay * 5 else 0
	var sy := signi(d.y) if ay * 12 >= ax * 5 else 0
	return FACING_DIRS.find(Vector2i(sx, sy))


## Czy kurtyna łączy się z Bastionem z grotem `facing` przez bok `side` (kierunek na zewnątrz: N/E/S/W) kratki `cell`
## bastionu (0..1 w obu osiach od lewego górnego rogu): tylko kratki szyi (po przeciwnej stronie środka niż grot)
## i tylko boki, które nie patrzą w stronę grotu. Grot na Pd: górny rząd przez boki Zach, Wsch i Pn; grot narożny
## na Pd-Wsch: lewa górna kratka przez Pn i Zach.
static func gorge_joins(facing: int, cell: Vector2i, side: Vector2i) -> bool:
	var tip := FACING_DIRS[posmod(facing, FACING_DIRS.size())]
	var offset := cell * 2 - Vector2i.ONE  # środek kratki względem środka bastionu, ×2
	return offset.x * tip.x + offset.y * tip.y < 0 and side.x * tip.x + side.y * tip.y <= 0


## Czy budynek jest odcinkiem linii muru w bitwie i w obronie: wał, palisada albo Pomost strzelecki (#389).
## Pomost nie jest is_wall, bo nie buduje się go linią ani odcinkami, tylko na kratce wału.
static func is_wall_line(kind: int) -> bool:
	return is_wall(kind) or kind == Kind.PLATFORM


## Czy odcinek umocnienia `wall` łączy się z sąsiednim budynkiem `other`. Wał i palisada łączą się
## ze sobą nawzajem (mieszana linia nie ma szpar) oraz z bramą, basztami (is_tower) i Pomostem strzeleckim
## (#389), żeby stały w linii. Z Fałszywym stanowiskiem (#448) tak samo jak z basztą: inaczej mur zdradzałby makietę.
static func connects(wall: int, other: int) -> bool:
	if not is_wall_line(wall):
		return false
	return is_wall(other) or other == Kind.GATE or is_tower(other) or other == Kind.PLATFORM \
			or other == Kind.DECOY_TOWER


## Stan budynku dla wytrzymałości `hp` z `max_hp`. Procent liczy się w liczbach całkowitych
## i zaokrągla w górę, więc budynek z choćby 1 punktem nigdy nie jest gruzem.
static func state_for_hp(hp: int, max_hp: int) -> int:
	if max_hp <= 0 or hp <= 0:
		return State.RUBBLE
	@warning_ignore("integer_division")
	var percent := (100 * mini(hp, max_hp) + max_hp - 1) / max_hp
	for state in STATE_MIN_HP_PERCENT.size():
		if percent >= STATE_MIN_HP_PERCENT[state]:
			return state
	return State.RUBBLE
