class_name UnitTypes
extends RefCounted
## Jednostki MVP (#87, #15): 13 jednostek epok I–II z notatek Jednostki oraz Klasy jednostek
## i produkcja (docs/castle-defender-vault). Każda bojowa jednostka ma jedną z 5 klas
## (RecruitmentConfig.UnitClass); inżynieria zostaje osobnym typem (klasa -1), jak w notatce.
##
## Przewagi klas (ADVANTAGE) są z tabeli klas w notatce: lekka silna przeciw strzelcom w zwarciu,
## ciężka przeciw lekkiej i konnicy, strzelecka przeciw lekkiej i ciężkiej, szybka przeciw
## strzelcom. Jednostki z drzewcem (Włócznik) mają ×2 przeciw konnicy osobno (ANTI_CAVALRY).
## Rachunek jest w liczbach całkowitych, więc ten sam pojedynek zawsze kończy się tak samo.

const C := RecruitmentConfig.UnitClass
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res

enum Unit {
	AXE_WARRIOR, JAVELINEER, ARCHER, SHIELDBEARER, FIRE_RAISER, TRACKER, RIDER,
	SPEARMAN, GAMBESON_WARRIOR, REFLEX_ARCHER, LANCER,
	RAM, DIGGER,
	PEASANT,
	SCOUT,
	WAGON,
	PAVISIER, HALBERDIER,
	CROSSBOWMAN,
	BUCKLER_SWORDSMAN,
	CARPENTER, LADDERMAN, MANTLET,
	BALLISTA, PERRIER, MANGONEL, TREBUCHET,
	SIEGE_TOWER, MINER,
	PIKEMAN, ARQUEBUSIER,
	MERCENARY,
	FIRE_MASTER,
	FIELD_GUN, CULVERIN, BOMBARD,
	WAR_WAGON,
	KNIGHT,
	HARCOWNIK,
	HAJDUK,
	GUARDSMAN,
	MUSKETEER,
	SHARPSHOOTER,
	BARBER_SURGEON,
	FUSILIER, VOLTIGEUR, GRENADIER,
	TWELVE_POUNDER, HOWITZER, HORSE_ARTILLERY, ROCKETS,
	MEDIC_TENT,
	MOUNTED_CROSSBOWMAN,
	HUSSAR,
	REITER,
	DRAGOON,
	MORTAR, CANNON_ROYAL,
	SAPPER, PETARDIER,
	UHLAN, CUIRASSIER,
	DRUMMER,
	POWDER_MINER, PONTONEER,
}

## Klasa „inżynieria”: poza 5 klasami bojowymi.
const ENGINEERING := -1

## Wiersz: [nazwa, klasa, epoka (0 = I), HP, atak, zasięg, szybkość, technologia, budynek rekrutacji
## (-1: budynku jeszcze nie ma), koszt w surowcach {Res: n}, koszt w towarach {Good: n}].
## Statystyki z notatki Jednostki; koszty w towarach z notatek, ilości surowców tymczasowe.
## Skala armii (#862, ADR 0121): jedno miejsce to kilku ludzi (RecruitmentConfig.men_per_unit), więc koszt
## strzelców (20 ludzi) i lekkiej piechoty (15) wzrósł: × (1 + (ludzi / 10 − 1) / 2), czyli ×1,5 i ×1,25.
## Żywność zaokrąglona do całości, towary i utrzymanie w połowie w dół, nie do zera. Reszta bez zmian.
## Machiny bez prochu (Taran, Kot, artyleria epok I–III, Wieża oblężnicza, Wóz bojowy) szkoli Warsztat oblężniczy
## (#662, ADR 0089); działa zostają w Prochowni, a Kopacz, Cieśla, Drabiniarz, Górnik i Saper w Koszarach i Kuźni.
const UNITS: Array = [
	["Topornik", C.LIGHT, 0, 60, 10, 1, 3, "", K.BARRACKS, {R.FOOD: 13}, {G.STONE_AXE: 1}],
	["Oszczepnik", C.LIGHT, 0, 45, 8, 3, 3, "", K.BARRACKS, {R.FOOD: 13}, {G.JAVELIN: 2}],
	["Łucznik", C.RANGED, 0, 35, 7, 6, 3, "", K.ARCHERY_RANGE, {R.FOOD: 15}, {G.BOW: 1, G.ARROW: 30}],
	["Tarczownik", C.HEAVY, 0, 90, 5, 1, 2, "A21", K.WARBAND_HOUSE, {R.FOOD: 10},
			{G.SHIELD: 1, G.LEATHER_ARMOR: 1}],
	["Żagwiarz", C.SPECIAL, 0, 35, 4, 3, 3, "A3", K.TAR_KILN, {R.FOOD: 10}, {G.PITCH: 2}],
	# Tropiciel szkoli się w Chacie tropicieli (#28) i chodzi na zwiad (Scouting).
	["Tropiciel", C.SPECIAL, 0, 25, 0, 0, 5, "S1", K.SCOUT_HOUSE, {R.FOOD: 15}, {G.RAW_HIDE: 2}],
	["Jeździec", C.FAST, 0, 90, 12, 1, 6, "A7", K.STABLE, {R.FOOD: 15}, {G.HORSE: 1, G.SADDLE: 1}],
	["Włócznik", C.LIGHT, 1, 70, 9, 2, 3, "", K.BARRACKS, {R.FOOD: 13}, {G.SPEAR: 1}],
	["Drużynnik", C.HEAVY, 1, 110, 11, 1, 2, "A46", K.WARBAND_HOUSE, {R.FOOD: 15},
			{G.GAMBESON: 1, G.LEATHER_ARMOR: 1, G.SHIELD: 1}],
	["Strzelec z łukiem refleksyjnym", C.RANGED, 1, 40, 9, 7, 3, "A47", K.ARCHERY_RANGE, {R.FOOD: 15},
			{G.REFLEX_BOW: 1, G.ARROW: 30}],
	["Kopijnik", C.FAST, 1, 140, 22, 1, 5, "A22", K.STABLE, {R.FOOD: 20},
			{G.HORSE: 1, G.SADDLE: 1, G.LANCE: 1}],
	# Taran od #819 (ADR 0101) płaci też linę od Powroźnika. TYMCZASOWE.
	["Taran", ENGINEERING, 1, 300, 40, 1, 1, "A6", K.SIEGE_WORKSHOP, {R.WOOD: 60}, {G.WET_HIDE: 2, G.ROPE: 1}],
	["Kopacz", ENGINEERING, 0, 40, 2, 1, 3, "", K.BARRACKS, {R.FOOD: 10}, {}],
	# Jednostka poziomu 0 (po teście na telefonie): bez technologii i bez towarów, tylko w epoce I.
	# Statystyki TYMCZASOWE, decyzja właściciela.
	["Kmieć", C.LIGHT, 0, 40, 5, 1, 3, "", K.BARRACKS, {R.FOOD: 6}, {}],
	# Konny zwiad epoki II (#92): statystyki z notatki Jednostki, koszt z notatki Klasy jednostek
	# i produkcja (koń ze Stajni, siodło od Rymarza); ilość żywności TYMCZASOWA.
	["Zwiadowca", C.SPECIAL, 1, 35, 2, 1, 5, "S3", K.SCOUT_HOUSE, {R.FOOD: 15}, {G.HORSE: 1, G.SADDLE: 1}],
	# Wóz łupowy (#235): logistyka, nie walczy, podnosi capacity łupu. Szkoli się w Stajni (koń
	# ze Stajni, uprząż od Rymarza), od epoki I bez badań. Liczby TYMCZASOWE, decyzja właścicielki.
	# To nie Wóz bojowy z epoki IV (WAR_WAGON, A25, Kuźnia).
	["Wóz taborowy", C.SPECIAL, 0, 120, 0, 0, 2, "", K.STABLE, {R.WOOD: 40}, {G.HORSE: 1, G.HARNESS: 1}],
	# Ciężkie epoki III na żelazie (#466): statystyki z notatki Jednostki, kolczuga od Płatnerza (ADR 0033),
	# pawęż to tarcza od Wytwórcy zbroi skórzanych, halabarda z Kuźni. Żywność TYMCZASOWA.
	# Ewolucje Tarczownika i Drużynnika (EVOLUTIONS, ADR 0038).
	["Pawężnik", C.HEAVY, 2, 110, 4, 1, 2, "A8", K.WARBAND_HOUSE, {R.FOOD: 20},
			{G.SHIELD: 1, G.CHAIN_MAIL: 1}],
	["Halabardnik", C.HEAVY, 2, 85, 15, 2, 3, "A23", K.WARBAND_HOUSE, {R.FOOD: 20},
			{G.HALBERD: 1, G.CHAIN_MAIL: 1}],
	# Strzelec epoki III na żelazie (#467, ADR 0041): statystyki z notatki Jednostki, kusza z Warsztatu
	# kuszniczego, bełty od Strzałmistrza (2 żelaza pośrednio). Żywność TYMCZASOWA.
	["Kusznik", C.RANGED, 2, 45, 16, 7, 2, "A8", K.ARCHERY_RANGE, {R.FOOD: 23}, {G.CROSSBOW: 1, G.BOLT: 15}],
	# Lekka epoki III (#468, ADR 0044): statystyki z notatki Jednostki, miecz z Kuźni (1 żelazo), puklerz to drewniana
	# Tarcza od Wytwórcy zbroi skórzanych, a w zamku epoki IV puklerz żelazny z Kuźni (AGE_GOODS_COST, #534).
	# Nikogo nie zastępuje. Żywność TYMCZASOWA.
	["Puklerznik", C.LIGHT, 2, 60, 13, 1, 4, "A50", K.BARRACKS, {R.FOOD: 19}, {G.SWORD: 1, G.SHIELD: 1}],
	# Inżynieria epok I–II (#105, ADR 0046): statystyki z notatki Jednostki, koszty TYMCZASOWE, bez nowych towarów.
	# Cieśla stawia kładki na fosie i naprawia palisady w obronie, Drabiniarz skraca wspinanie po drabinach,
	# Kot (bez ataku) osłania machiny i kopaczy przed strzałami i smołą (BattleConfig).
	["Cieśla", ENGINEERING, 0, 45, 3, 1, 3, "", K.BARRACKS, {R.FOOD: 10}, {}],
	["Drabiniarz", ENGINEERING, 1, 50, 4, 1, 3, "A5", K.BARRACKS, {R.FOOD: 10, R.WOOD: 15}, {}],
	["Kot", ENGINEERING, 1, 250, 0, 0, 1, "A6", K.SIEGE_WORKSHOP, {R.WOOD: 50}, {G.WET_HIDE: 2}],
	# Artyleria epok I–III (#105 PR (b), ADR 0046): statystyki z notatki Jednostki, koszty TYMCZASOWE. Żelazo to towar
	# (GoodsConfig.Good.IRON), więc Mangonela i Trebusz zużywają je ze zbrojowni. Cele i przeładowanie: BattleConfig.
	["Balista", ENGINEERING, 0, 60, 18, 8, 1, "A35", K.SIEGE_WORKSHOP, {R.WOOD: 40}, {G.BOWSTRING: 1}],
	# Perriera od #819 (ADR 0101) płaci 2 liny od Powroźnika (machina naciągowa ciągnięta linami). TYMCZASOWE.
	["Perriera", ENGINEERING, 1, 80, 22, 8, 1, "A36", K.SIEGE_WORKSHOP, {R.WOOD: 60}, {G.ROPE: 2}],
	["Mangonela", ENGINEERING, 2, 100, 30, 9, 1, "A9", K.SIEGE_WORKSHOP, {R.WOOD: 80}, {G.IRON: 10}],
	["Trebusz", ENGINEERING, 2, 150, 80, 12, 1, "A9", K.SIEGE_WORKSHOP, {R.WOOD: 120}, {G.IRON: 20}],
	# Wieża oblężnicza i Górnik (#105 PR (c), ADR 0046): statystyki z notatki Jednostki, koszty TYMCZASOWE. Wieża bez ataku
	# jedzie pod mur i przyjmuje ostrzał (wprowadzanie piechoty na mur: #458), Górnik bije wręcz (Podkop: #460).
	["Wieża oblężnicza", ENGINEERING, 2, 400, 0, 0, 1, "A10", K.SIEGE_WORKSHOP, {R.WOOD: 150}, {G.WET_HIDE: 2}],
	["Górnik", ENGINEERING, 2, 60, 6, 1, 2, "A30", K.FORGE, {R.FOOD: 15}, {}],
	# Ciężka i strzelecka epoki IV (#622): statystyki z notatki Jednostki, pika z Kuźni i napierśnik od Płatnerza
	# (3 żelaza pośrednio), hakownica z Rusznikarni i kule od Strzałmistrza, a od #616 (ADR 0077) 2 prochu z Prochowni.
	# Ewolucje Halabardnika i Kusznika (EVOLUTIONS). Żywność i proch TYMCZASOWE.
	["Pikinier", C.HEAVY, 3, 90, 12, 2, 2, "A24", K.WARBAND_HOUSE, {R.FOOD: 20},
			{G.PIKE: 1, G.BREASTPLATE: 1}],
	["Hakownik", C.RANGED, 3, 45, 24, 5, 2, "A55", K.ARCHERY_RANGE, {R.FOOD: 23},
			{G.ARQUEBUS: 1, G.BULLET: 15, G.POWDER: 3}],
	# Lekka epoki IV (#623, ADR 0075): statystyki z notatki Jednostki, topór żelazny z Kuźni (1 żelazo pośrednio). Tani
	# najemnik, wspina się po drabinach o 30% szybciej i bije drewno toporem jak Topornik (BattleConfig.AXE_UNITS).
	# Ewolucja Wojownika z toporem (EVOLUTIONS). Żywność TYMCZASOWA.
	["Drab", C.LIGHT, 3, 70, 14, 1, 4, "A52", K.BARRACKS, {R.FOOD: 13}, {G.IRON_AXE: 1}],
	# Specjalna epoki IV (#625, ADR 0077): rzuca garnki z prochem i smołą (obszar 3×3 jak Mangonela, ×2 przeciw drewnu,
	# podpala drewno; BattleConfig.FIRE_POT_UNITS). Szkoli się w Prochowni z prochu i smoły. Tylko do ataku
	# (NOT_IN_DEFENSE). Statystyki, żywność i towary TYMCZASOWE.
	["Ogniomistrz", C.SPECIAL, 3, 50, 20, 4, 3, "A54", K.POWDER_HOUSE, {R.FOOD: 15}, {G.POWDER: 2, G.PITCH: 2}],
	# Artyleria epoki IV (#626, ADR 0078): pierwsze działa z Prochowni, statystyki z notatki Jednostki. Kule biją budynki
	# według tabeli materiałów (BattleConfig.BALL_UNITS, ADR 0076). Żelazo i proch to towary ze zbrojowni. Cele
	# i przeładowanie: BattleConfig. Koszty TYMCZASOWE.
	["Taraśnica", ENGINEERING, 3, 90, 30, 9, 2, "A13", K.POWDER_HOUSE, {R.WOOD: 60}, {G.IRON: 15, G.POWDER: 2}],
	["Kolubryna", ENGINEERING, 3, 120, 45, 13, 2, "A14", K.POWDER_HOUSE, {R.WOOD: 80}, {G.IRON: 25, G.POWDER: 3}],
	["Bombarda", ENGINEERING, 3, 200, 120, 10, 1, "A13", K.POWDER_HOUSE, {R.WOOD: 150}, {G.IRON: 40, G.POWDER: 5}],
	# Wóz bojowy epoki IV (#627, ADR 0080): statystyki z notatki Jednostki. Ruchoma osłona: najwyżej 4 najbliższych
	# strzelców obok dostaje mniej obrażeń od strzał, kul i smoły (BattleConfig.WAR_WAGON_*), a sam strzela jak strzelec.
	# Szkoli się w Warsztacie oblężniczym (#662) po A25 Tabor wozowy; koń ze Stajni i uprząż od Rymarza jak u Wozu. Koszty TYMCZASOWE.
	["Wóz wojenny", ENGINEERING, 3, 350, 6, 4, 1, "A25", K.SIEGE_WORKSHOP, {R.WOOD: 120},
			{G.IRON: 20, G.HORSE: 1, G.HARNESS: 1}],
	# Ciężka konnica epoki III (#469, ADR 0091): statystyki z notatki Jednostki. Koń ze Stajni, siodło od Rymarza, zbroja
	# płytowa od Płatnerza, kopia od Drzewcarza i miecz z Kuźni (4 żelaza pośrednio). Szarża jak u Kopijnika
	# (BattleConfig.CHARGE_UNITS). Ewolucja Kopijnika (EVOLUTIONS). Żywność TYMCZASOWA.
	["Rycerz", C.FAST, 2, 240, 30, 1, 5, "A51", K.STABLE, {R.FOOD: 25},
			{G.HORSE: 1, G.SADDLE: 1, G.PLATE_ARMOR: 1, G.LANCE: 1, G.SWORD: 1}],
	# Jednostka dziedzictwa Sezonu 1 (#817, ADR 0097, ADR 0113): konny oszczepnik epoki I, statystyki stałe. Szkoli go
	# Donżon (Kwatera weteranów) bez badań, tylko po odblokowaniu (LEGACY, LegacyUnits). Koszt jak Jeździec plus
	# 2 oszczepy, bez złota. Rzut w biegu, odskok i brak ataku na budynki: BattleConfig.SKIRMISHERS. TYMCZASOWE.
	["Harcownik", C.FAST, 0, 60, 10, 3, 6, "", K.KEEP, {R.FOOD: 15}, {G.HORSE: 1, G.SADDLE: 1, G.JAVELIN: 2}],
	# Lekka epoki V (#961, ADR 0131): statystyki z notatki Jednostki. Rusznica to Hakownica od Puszkarza, szabla to Miecz
	# z Kuźni, do tego kule i proch. Pierwszy strzał z 4 kratek (salwa), potem szabla wręcz (BattleConfig.VOLLEY_UNITS).
	# Ewolucja Puklerznika (EVOLUTIONS). Żywność i towary TYMCZASOWE.
	["Hajduk", C.LIGHT, 4, 75, 20, 4, 4, "A56", K.BARRACKS, {R.FOOD: 19},
			{G.ARQUEBUS: 1, G.SWORD: 1, G.BULLET: 5, G.POWDER: 1}],
	# Ciężka epoki V (#962, ADR 0134): statystyki z notatki Jednostki. Kirys od Płatnerza i partyzana z Kuźni (5 żelaza
	# pośrednio, najwięcej w grze). Partyzana to drzewce (ANTI_CAVALRY). Ewolucja Pikiniera (EVOLUTIONS). Żywność
	# TYMCZASOWA.
	["Gwardzista z partyzaną", C.HEAVY, 4, 150, 24, 2, 2, "A57", K.WARBAND_HOUSE, {R.FOOD: 20},
			{G.CUIRASS: 1, G.PARTISAN: 1}],
	# Strzelecka epoki V (#963, ADR 0135): statystyki z notatki Jednostki. Muszkiet od Puszkarza (3 żelaza pośrednio),
	# kule i proch jak u Hakownika, przeładowanie też (BattleConfig.SLOW_RELOAD_UNITS). Strzela salwą oddziału (#1001).
	# Szkoli go Plac łuczniczy (ADR 0213). Ewolucja Hakownika (EVOLUTIONS). Żywność i towary TYMCZASOWE.
	["Muszkieter", C.RANGED, 4, 55, 30, 6, 2, "A15", K.ARCHERY_RANGE, {R.FOOD: 24},
			{G.MUSKET: 1, G.BULLET: 15, G.POWDER: 3}],
	# Specjalna epoki V (#964, ADR 0136): statystyki z notatki Jednostki. Gwintówka od Puszkarza (4 żelaza pośrednio),
	# kule i proch. Przeładowuje wolno jak Muszkieter (BattleConfig.SLOW_RELOAD_UNITS), a w zasięgu celuje najpierw
	# w machiny oblężnicze i działa (BattleConfig.SNIPER_PRIORITY_MACHINES), potem w strzelców (BattleConfig.SNIPER_UNITS).
	# Szkoli go Puszkarz (ADR 0213), jak Ogniomistrza Prochownia. Nie jest ewolucją. Żywność i towary
	# TYMCZASOWE.
	["Strzelec wyborowy", C.SPECIAL, 4, 45, 45, 10, 2, "A58", K.GUNSMITH, {R.FOOD: 20},
			{G.RIFLE: 1, G.BULLET: 10, G.POWDER: 2}],
	# Specjalna epoki III (#470, ADR 0190): statystyki z notatki Jednostki. Nie ma ataku, zasięg to promień leczenia
	# (BattleConfig.HEALERS). Szkoli go Kaplica (MIN_BUILDING_LEVEL), zioła i opatrunek robi Zielarnia. W ataku i w obronie.
	# Żywność i towary TYMCZASOWE.
	["Cyrulik", C.SPECIAL, 2, 40, 0, 2, 3, "U13", K.CHAPEL, {R.FOOD: 15}, {G.HERBS: 2, G.DRESSING: 1}],
	# Piechota epoki VI (#1087, ADR 0179): statystyki z notatki Jednostki, koszty TYMCZASOWE. Każda szkoli się
	# w budynku swojej klasy. Fizylier: karabin, przeładowanie jak Muszkieter, z bliska
	# bagnet (BattleConfig.BAYONET_UNITS). Ewolucja Muszkietera (EVOLUTIONS).
	["Fizylier", C.RANGED, 5, 75, 30, 6, 3, "A17", K.ARCHERY_RANGE, {R.FOOD: 24},
			{G.CARBINE: 1, G.BULLET: 15, G.POWDER: 3}],
	# Woltyżer: lekka piechota w szyku rozproszonym, -30% obrażeń od artylerii (BattleConfig.SKIRMISH_LINE_UNITS).
	# Przeładowuje wolno. Ewolucja Hajduka.
	["Woltyżer", C.LIGHT, 5, 50, 26, 8, 4, "A29", K.BARRACKS, {R.FOOD: 19},
			{G.CARBINE: 1, G.BULLET: 10, G.POWDER: 2}],
	# Grenadier: granat w obszar 3×3, cel dostaje całe obrażenia, sąsiedzi połowę (BattleConfig.GRENADE_UNITS).
	# Ewolucja Gwardzisty, ale bez drzewca.
	["Grenadier", C.HEAVY, 5, 110, 38, 3, 3, "A19", K.WARBAND_HOUSE, {R.FOOD: 20}, {G.SWORD: 1, G.GRENADE: 3}],
	# Artyleria epoki VI (#1089, ADR 0184): statystyki z notatki Jednostki, szkoli ją Prochownia jak działa epoki IV. Każde
	# działo rozstawia się przed strzałem (BattleConfig.DEPLOY_UNITS). Cele i przeładowanie: BattleConfig. Koszty TYMCZASOWE.
	# Działo 12-funtowe: kula jak Kolubryna, a z bliska kartacze w obszarze 3×3 (BattleConfig.CANISTER_UNITS).
	["Działo 12-funtowe", ENGINEERING, 5, 180, 80, 14, 1, "A14", K.POWDER_HOUSE, {R.WOOD: 120},
			{G.IRON: 40, G.POWDER: 5}],
	# Haubica: granaty w budynki za murami, obszar 3×3, manewr Bombardowanie. W Donżon nie celuje (BattleConfig.KEEP_SPARING).
	["Haubica", ENGINEERING, 5, 160, 70, 13, 1, "A18", K.POWDER_HOUSE, {R.WOOD: 120}, {G.IRON: 35, G.POWDER: 6}],
	# Artyleria konna: strzela jak Taraśnica i szybko zmienia pozycję; koń ze Stajni i uprząż od Rymarza jak u Wozu.
	["Artyleria konna", ENGINEERING, 5, 120, 50, 12, 4, "A20", K.POWDER_HOUSE, {R.WOOD: 100},
			{G.IRON: 25, G.POWDER: 4, G.HORSE: 1, G.HARNESS: 1}],
	# Rakiety: cele jak Haubica, rozrzut z seeda bitwy (BattleConfig.SCATTER_UNITS), podpalają drewno.
	["Rakiety", ENGINEERING, 5, 60, 50, 15, 3, "A37", K.POWDER_HOUSE, {R.WOOD: 60}, {G.IRON: 10, G.POWDER: 8}],
	# Namiot medyka (#642, ADR 0194): jednostka spoza armii (SUPPORT), nie ma jej w symulacji bitwy, więc wytrzymałość
	# i szybkość nic nie znaczą. Pierwsza jednostka za złoto. Koszty TYMCZASOWE.
	["Namiot medyka", C.SPECIAL, 2, 1, 0, 0, 1, "U7", K.HOSPITAL, {R.WOOD: 60, R.GOLD: 25},
			{G.DRESSING: 6, G.HERBS: 4}],
	# Szybka epoki IV (#624, ADR 0198): statystyki z notatki Jednostki. Koń ze Stajni, siodło od Rymarza, kusza
	# z Warsztatu samostrzałów i bełty od Grotnika. Strzela w ruchu i najpierw w strzelców (BattleConfig.MOUNTED_SHOOTERS),
	# przeładowuje jak Kusznik (SLOW_RELOAD_UNITS), bez przebicia pancerza. Nie jest ewolucją. Żywność i bełty TYMCZASOWE.
	["Strzelec konny", C.FAST, 3, 100, 15, 6, 5, "A53", K.STABLE, {R.FOOD: 20},
			{G.HORSE: 1, G.SADDLE: 1, G.CROSSBOW: 1, G.BOLT: 10}],
	# Szybka epoki V (#1254, ADR 0204): statystyki z notatki Jednostki. Koń ze Stajni, siodło od Rymarza, napierśnik
	# od Płatnerza, kopia od Drzewcarza i szabla (miecz z Kuźni). Kopia z 2 kratek to dalej walka wręcz (RANGED_MIN_RANGE).
	# Szarża ×2 jak u Rycerza, ale Pikinier jej nie łamie (BattleConfig.CHARGE_UNBREAKABLE). Ewolucja Rycerza (EVOLUTIONS).
	# Żywność i towary TYMCZASOWE.
	["Husarz", C.FAST, 4, 200, 34, 2, 5, "A26", K.STABLE, {R.FOOD: 25},
			{G.HORSE: 1, G.SADDLE: 1, G.BREASTPLATE: 1, G.LANCE: 1, G.SWORD: 1}],
	# Szybka epoki V (#965, ADR 0205): statystyki z notatki Jednostki. Koń ze Stajni, siodło od Rymarza, 2 pistolety
	# od Puszkarza, kule i proch. Pistolet z 2 kratek to walka wręcz (RANGED_MIN_RANGE), ale po każdym strzale w jednostkę
	# odjeżdża (karakol, BattleConfig.CARACOLE_UNITS). Ewolucja Strzelca konnego (EVOLUTIONS). Żywność i towary TYMCZASOWE.
	["Rajtar", C.FAST, 4, 130, 20, 2, 5, "A27", K.STABLE, {R.FOOD: 22},
			{G.HORSE: 1, G.SADDLE: 1, G.PISTOL: 2, G.BULLET: 10, G.POWDER: 2}],
	# Szybka epoki V (#1255, ADR 0206): statystyki z notatki Jednostki. Koń ze Stajni, siodło od Rymarza, muszkiet
	# od Puszkarza, kule i proch. Dojeżdża jak konnica, a przy pierwszym strzale zsiada na stałe (BattleConfig.DISMOUNT_UNITS):
	# pieszo jest wolny, a drzewce nie biją go ×2. Nie jest ewolucją. Żywność i towary TYMCZASOWE.
	["Dragon", C.FAST, 4, 110, 22, 5, 5, "A27", K.STABLE, {R.FOOD: 22},
			{G.HORSE: 1, G.SADDLE: 1, G.MUSKET: 1, G.BULLET: 10, G.POWDER: 2}],
	# Artyleria epoki V (#1260, ADR 0212): statystyki z notatki Jednostki, szkoli ją Prochownia jak działa epoki IV, po A14.
	# Strzela od razu, bez rozstawiania. Koszty TYMCZASOWE.
	# Moździerz: granaty nad murem w budynki wewnątrz, obszar 3×3, ogień stromy. W Donżon nie celuje (BattleConfig.KEEP_SPARING).
	["Moździerz", ENGINEERING, 4, 140, 60, 11, 1, "A14", K.POWDER_HOUSE, {R.WOOD: 100}, {G.IRON: 30, G.POWDER: 5}],
	# Kartauna: kula w mury i bramy, a do tego w baszty i dzieła zewnętrzne (BattleConfig.TOWER_BREAKERS). Jednostek nie bije.
	["Kartauna", ENGINEERING, 4, 220, 140, 11, 1, "A14", K.POWDER_HOUSE, {R.WOOD: 180}, {G.IRON: 50, G.POWDER: 7}],
	# Inżynier epoki V (#1261, ADR 0214): statystyki z notatki Jednostki, szkoli go Kuźnia jak Górnika. Kopie Podkop 2× szybciej
	# niż Górnik, także pod Bastionem, i rozbraja pułapki obok siebie (BattleConfig.SAPPERS). Nie jest ewolucją Górnika.
	# Żywność i żelazo TYMCZASOWE.
	["Saper", ENGINEERING, 4, 70, 10, 1, 2, "A16", K.FORGE, {R.FOOD: 20}, {G.IRON: 5}],
	# Petardier (#1262, ADR 0217): HP i szybkość z notatki Jednostki, szkoli go Kuźnia (ADR 0213). Atak 0, bo z jednostkami
	# nie walczy: raz wysadza bramę albo Barbakan za BattleConfig.PETARD_DAMAGE i ginie. Żywność i towary TYMCZASOWE.
	["Petardier", ENGINEERING, 4, 55, 0, 1, 3, "A32", K.FORGE, {R.FOOD: 15}, {G.IRON: 5, G.POWDER: 4}],
	# Jazda epoki VI (#1088, ADR 0229): statystyki z notatki Jednostki, szkoli ją Stajnia. Miecz z Kuźni to szabla albo
	# pałasz, kirys robi Płatnerz. Ułan: lanca z 2 kratek (wręcz), szuka strzelców (BattleConfig.SHOOTER_HUNTERS). Kirasjer:
	# następca Husarza, szarży nie łamie Pikinier (BattleConfig.CHARGE_UNBREAKABLE), a kirys jest w HP. Koszty TYMCZASOWE.
	["Ułan", C.FAST, 5, 140, 30, 2, 6, "A28", K.STABLE, {R.FOOD: 22}, {G.HORSE: 1, G.SADDLE: 1, G.LANCE: 1, G.SWORD: 1}],
	["Kirasjer", C.FAST, 5, 220, 36, 1, 5, "A28", K.STABLE, {R.FOOD: 25}, {G.HORSE: 1, G.SADDLE: 1, G.CUIRASS: 1, G.SWORD: 1}],
	# Dobosz (#1091, ADR 0230): nie walczy, idzie przy przydzielonym oddziale, a bęben daje swoim obok szybkość ataku i morale
	# (BattleConfig.DRUMMERS). Szkoli go Sztab (#1086, ADR 0231). Żywność TYMCZASOWA.
	["Dobosz", C.SPECIAL, 5, 40, 0, 0, 3, "A59", K.HEADQUARTERS, {R.FOOD: 15}, {G.DRUM: 1}],
	# Inżynierowie epoki VI (#1090, ADR 0235): HP i szybkość z notatki Jednostki, szkoli ich Sztab. Atak 0, bo z jednostkami
	# nie walczą. Minier raz wysadza Kazamatę, Bastion albo mur za BattleConfig.POWDER_MINE_DAMAGE i ginie. Pontonier to pomocnik
	# (BattleConfig.HELPERS), buduje most na Fosie zalewowej, także dla machin. Żywność, drewno i towary TYMCZASOWE.
	["Minier", ENGINEERING, 5, 70, 0, 1, 2, "A33", K.HEADQUARTERS, {R.FOOD: 20}, {G.IRON: 5, G.POWDER: 10}],
	["Pontonier", ENGINEERING, 5, 70, 0, 1, 2, "A34", K.HEADQUARTERS, {R.FOOD: 20, R.WOOD: 40}, {G.ROPE: 2}],
]

## Nowszy sprzęt w późniejszej epoce zamku (#534, ADR 0079): jednostka → [od epoki zamku (0 = I), koszt w towarach].
## Zastępuje koszt z UNITS w zamku tej epoki i późniejszej; statystyki się nie zmieniają (#748). Puklerznik w epoce IV
## płaci puklerzem żelaznym z Kuźni zamiast drewnianej Tarczy. Tę samą tabelę ma serwer
## (`private.unit_goods_cost_at`, migracja `*_iron_buckler.sql`), a test pilnuje zgodności.
const AGE_GOODS_COST := {
	Unit.BUCKLER_SWORDSMAN: [3, {G.SWORD: 1, G.IRON_BUCKLER: 1}],
}

## Capacity łupu (#25): ile surowców (suma rodzajów) unosi jedna ocalała jednostka. Piechota 5,
## konnica (Jeździec, Kopijnik, Zwiadowca, Rycerz konny, Harcownik) 10, machiny (Taran, Kot) 0, Wóz 50 (#235), Cieśla i Drabiniarz 5
## (decyzja właścicielki, TYMCZASOWE, ADR 0046). Muszkieter 5 jak Hakownik (#963, decyzja właścicielki), Strzelec
## wyborowy 5 jak Muszkieter (#964, TYMCZASOWE), Cyrulik 5 (#470, TYMCZASOWE), piechota epoki VI 5 (#1087, TYMCZASOWE), jej artyleria 0 (#1089),
## Namiot medyka 0 (#642), Strzelec konny 10 jak konnica (#624), Husarz 15 (#1254, decyzja właścicielki, TYMCZASOWE),
## Rajtar 10 jak konnica (#965), Dragon 10 jak konnica (#1255), Moździerz i Kartauna 0 (#1260), Saper 5 jak Górnik (#1261), Petardier 0 (#1262),
## Ułan 10 jak konnica, Kirasjer 15 jak Husarz (#1088), Dobosz 5 (#1091), Minier 0 i Pontonier 5 (#1090).
## Tę samą tabelę ma serwer (`private.unit_carry`, najnowsza wersja w migracji `*_powder_miner_pontoneer.sql`),
## a test pilnuje zgodności.
const CARRY: Array[int] = [5, 5, 5, 5, 5, 5, 10, 5, 5, 5, 10, 0, 5, 5, 10, 50, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0, 0, 0, 5,
		5, 5, 5, 5, 0, 0, 0, 0, 10, 10, 5, 5, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0, 0, 10, 15, 10, 10, 0, 0, 5, 0, 10, 15, 5,
		0, 5]

## Utrzymanie (#214): ile żywności na godzinę zajmuje jedna jednostka (w armii albo w szkoleniu).
## Suma utrzymania nie może przekroczyć produkcji żywności zamku (Recruitment.upkeep_limit).
## Liczby po ADR 0145 (#1025, utrzymanie ×2): piechota i strzelcy 2, konnica (Jeździec, Kopijnik, Zwiadowca, Rycerz
## konny #469, Harcownik #817) i Wóz (koń) 4, Kusznik i Hakownik 6 (#467, #622, skala armii #862, ADR 0121).
## Machiny potrzebują obsługi (#105, ADR 0046): Taran 10, Kot 8, Cieśla, Drabiniarz i Górnik 2, Balista 6, Perriera 10,
## Mangonela 12, Trebusz 16, Wieża oblężnicza 20. Proch: Taraśnica 8, Kolubryna 12, Bombarda 16 (#626), Wóz bojowy 8
## (#627). Pikinier, Drab, Ogniomistrz, Hajduk, Gwardzista, Muszkieter, Strzelec wyborowy i Cyrulik (#470) 2 jak piechota,
## Fizylier, Woltyżer i Grenadier też (#1087). Działo 12-funtowe i Haubica 8, Artyleria konna 6, Rakiety 4 (#1089),
## Namiot medyka 2 (#642), Strzelec konny 4 jak konnica (#624), Husarz 6 (#1254), Rajtar 4 jak konnica (#965),
## Dragon 4 jak konnica (#1255), Moździerz 12 i Kartauna 20 (#1260), Saper 2 jak Górnik (#1261), Petardier 2 (#1262),
## Ułan 4 jak konnica, Kirasjer 6 jak Husarz (#1088), Dobosz 2 (#1091), Minier i Pontonier 2 (#1090).
## Decyzja balansowa właścicielki, TYMCZASOWE.
const UPKEEP: Array[int] = [2, 2, 2, 2, 2, 2, 4, 2, 2, 2, 4, 10, 2, 2, 4, 4, 2, 2, 6, 2, 2, 2, 8, 6, 10, 12, 16, 20, 2,
		2, 6, 2, 2, 8, 12, 16, 8, 4, 4, 2, 2, 2, 2, 2, 2, 2, 2, 8, 8, 6, 4, 2, 4, 6, 4, 4, 12, 20, 2, 2, 4, 6, 2,
		2, 2]

## Jednostki tylko na epokę I (pospolite ruszenie): od epoki II nie da się ich szkolić.
const ERA_I_ONLY: Array[int] = [Unit.PEASANT]

## Najniższy poziom budynku (narastająco), który szkoli jednostkę; bez wpisu 1. Cyrulika (#470, ADR 0190) szkoli Kaplica,
## czyli Kapliczka od poziomu 6 (ADR 0059). Serwer sprawdza to samo (`private.train_plan`).
const MIN_BUILDING_LEVEL := {Unit.BARBER_SURGEON: 6}

## Ewolucje (#466, ADR 0038): stara jednostka → następca. Następca stoi na liście budynku zaraz
## za starą jednostką, a starą da się dalej szkolić, także po odblokowaniu następcy (#663, ADR 0062).
## Łucznik → Strzelec z łukiem refleksyjnym od A47 (#467, ADR 0041). Halabardnik → Pikinier od A24
## i Kusznik → Hakownik od A55 (#622, ADR 0072). Wojownik z toporem → Drab od A52 (#623, ADR 0075). Kopijnik → Rycerz konny
## od A51 (#469, ADR 0091). Puklerznik → Hajduk od A56 (#961, ADR 0131). Pikinier → Gwardzista z partyzaną od A57
## (#962, ADR 0134). Hakownik → Muszkieter od A15 (#963, ADR 0135), więc Kusznik → Hakownik → Muszkieter to łańcuch.
## Epoka VI (#1087, ADR 0179): Muszkieter → Fizylier od A17, Hajduk → Woltyżer od A29, Gwardzista → Grenadier od A19.
## Rycerz konny → Husarz od A26 (#1254, ADR 0204), więc Kopijnik → Rycerz → Husarz to łańcuch.
## Husarz → Kirasjer od A28 (#1088, ADR 0229) przedłuża ten łańcuch. Strzelec konny → Rajtar od A27 (#965, ADR 0205).
## Wytyczne kolejnych ścieżek: #519.
const EVOLUTIONS: Dictionary = {
	Unit.AXE_WARRIOR: Unit.MERCENARY,
	Unit.ARCHER: Unit.REFLEX_ARCHER,
	Unit.SHIELDBEARER: Unit.PAVISIER,
	Unit.GAMBESON_WARRIOR: Unit.HALBERDIER,
	Unit.HALBERDIER: Unit.PIKEMAN,
	Unit.CROSSBOWMAN: Unit.ARQUEBUSIER,
	Unit.LANCER: Unit.KNIGHT,
	Unit.BUCKLER_SWORDSMAN: Unit.HAJDUK,
	Unit.PIKEMAN: Unit.GUARDSMAN,
	Unit.ARQUEBUSIER: Unit.MUSKETEER,
	Unit.MUSKETEER: Unit.FUSILIER,
	Unit.HAJDUK: Unit.VOLTIGEUR,
	Unit.GUARDSMAN: Unit.GRENADIER,
	Unit.KNIGHT: Unit.HUSSAR,
	Unit.HUSSAR: Unit.CUIRASSIER,
	Unit.MOUNTED_CROSSBOWMAN: Unit.REITER,
}

## Krótkie nazwy na kafelkach ekranu Wojsko (szerokość ok. 60 px).
const SHORT_NAMES: Array[String] = ["Topornik", "Oszczepnik", "Łucznik", "Tarczownik", "Żagwiarz", "Tropiciel",
		"Jeździec", "Włócznik", "Drużynnik", "Strz. refl.", "Kopijnik", "Taran", "Kopacz", "Kmieć", "Zwiadowca", "Wóz",
		"Pawężnik", "Halabard.", "Kusznik", "Puklerznik", "Cieśla", "Drabiniarz", "Kot", "Balista", "Perriera",
		"Mangonela", "Trebusz", "Wieża obl.", "Górnik", "Pikinier", "Hakownik", "Drab", "Ogniomistrz",
		"Taraśnica", "Kolubryna", "Bombarda", "Wóz woj.", "Rycerz", "Harcownik", "Hajduk", "Gwardzista",
		"Muszkieter", "Strz. wyb.", "Cyrulik", "Fizylier", "Woltyżer", "Grenadier",
		"Działo 12", "Haubica", "Art. konna", "Rakiety", "Namiot med.", "Strz. konny", "Husarz",
		"Rajtar", "Dragon", "Moździerz", "Kartauna", "Saper", "Petardier", "Ułan", "Kirasjer", "Dobosz",
		"Minier", "Pontonier"]

## Krótki opis roli każdej jednostki (ekran Wojsko, przycisk Opis), z notatki Jednostki.
const ROLES: Array[String] = [
	"Piechota z toporem. Rąbie wrota i ostrokoły (×1,5 przeciw drewnu).",
	"Rzuca oszczepami z 3 kratek, zanim wróg podejdzie.",
	"Strzela z łuku z 6 kratek. Słaby wręcz.",
	"Ściana tarcz: −40% obrażeń od strzał dla siebie i sąsiadów.",
	"Podpala drewniane budynki; płoną 10 s.",
	"Tropiciel. Nie walczy, chodzi na zwiad ze Stanicy zwiadu.",
	"Szybki jeździec. Omija wolną piechotę i dopada strzelców.",
	"Włócznia z 2 kratek, ×2 obrażeń przeciw konnicy.",
	"Ciężka piechota w przeszywanicy: −25% obrażeń wręcz, trzyma wyłom.",
	"Strzela dalej i mocniej niż Łucznik (7 kratek).",
	"Ciężka jazda. Pierwsze uderzenie to szarża ×2.",
	"Bije tylko bramy, ale bardzo mocno. Bardzo wolny.",
	"Pomocnik w ataku: w 10 s zasypuje kratkę suchej fosy, także dla Tarana.",
	"Pospolite ruszenie: tanie, bez towarów i badań, tylko w epoce I.",
	"Konny zwiad z większym zasięgiem niż Tropiciel. W walce słaby.",
	"Wóz na łup: unosi 50 surowców (piechota 5). Dołączasz go do wyprawy. Po przegranej przepada.",
	"Stawia pawęż: −40% obrażeń od strzał dla siebie i sąsiadów. Następca Tarczownika.",
	"Halabarda z 2 kratek, ×2 obrażeń przeciw konnicy. Następca Drużynnika.",
	"Kusza z 7 kratek: bełt przebija pancerz ciężkich, ale przeładowanie trwa 2 s. Kryj go Pawężnikiem.",
	"Szybki szermierz z mieczem i puklerzem. Dopada strzelców (×1,5 wręcz).",
	"Pomocnik w ataku: w 10 s stawia kładkę na fosie. W obronie naprawia ostrokoły i wrota.",
	"Pomocnik piechoty w ataku: przy nim wspinanie po drabinie trwa 2 s zamiast 3 s.",
	"Pomocnik Tarana i inżynierów: bierze na siebie strzały, a obok niego −60% obrażeń od strzał i smoły.",
	"Ciężki bełt z 2-8 kratek co 2 s. Bije jednostki, przebija ścianę tarcz.",
	"Machina naciągowa z 3-8 kratek: najpierw ostrokoły i drewno, obszar 3×3 (jednostki 50%), co 3 s.",
	"Bije budynki wewnątrz murów z 3-9 kratek, obszar 3×3 (jednostki 50%), co 4 s.",
	"Kamień 80 z 4-12 kratek co 6 s. Bije tylko mury, ostrokoły i wrota.",
	"Nie walczy. Wiezie pod mur 6 piechurów i wysadza ich za murem.",
	"Bije wręcz, a podkopem wali odcinek muru. Kot osłania go przed strzałami.",
	"Pika z 2 kratek, ×2 przeciw konnicy. Łamie szarżę. Następca Halabardnika.",
	"Hakownica z 5 kratek, mocny strzał, ale wolne przeładowanie. Następca Kusznika.",
	"Tani najemnik z toporem: po drabinie o 30% szybciej, ×1,5 przeciw drewnu. Następca Topornika.",
	"Rzuca garnki z prochem i smołą: obszar 3×3, ×2 przeciw drewnu, podpala drewno.",
	"Lekkie działo polowe: kula z 2-9 kratek co 3 s w jednostki i budynki.",
	"Daleki ostrzał z 4-13 kratek co 5 s: najpierw budynki, potem jednostki.",
	"Kula 120 z 3-10 kratek co 7 s. Bije tylko mury, ostrokoły i wrota.",
	"Ruchoma osłona: 4 najbliższych strzelców obok dostaje −50% od strzał i kul. Strzela z 4 kratek.",
	"Ciężka jazda w zbroi płytowej. Pierwsze uderzenie to szarża ×2. Następca Kopijnika.",
	"Konny oszczepnik: rzuca w biegu i odskakuje przed zwarciem. Nie bije budynków.",
	"Salwa z rusznicy z 4 kratek, potem szabla wręcz (×1,5 przeciw strzelcom). Następca Puklerznika.",
	"Ciężka piechota w kirysie. Partyzana z 2 kratek, ×2 przeciw konnicy. Następca Pikiniera.",
	"Muszkiet z 6 kratek, mocny strzał, ale wolne przeładowanie. Następca Hakownika.",
	"Gwintówka z 10 kratek: najpierw machiny, potem strzelcy. Wolne przeładowanie.",
	"Pomocnik w ataku: idzie przy oddziale i leczy najciężej rannego do 2 kratek od siebie.",
	"Karabin z 6 kratek, a z bliska bagnet: +20% obrażeń i szybkie ciosy. Następca Muszkietera.",
	"Strzela z 8 kratek w szyku rozproszonym: −30% obrażeń od dział i machin. Następca Hajduka.",
	"Rzuca granaty z 3 kratek: obszar 3×3, sąsiedzi celu dostają połowę. Następca Gwardzisty.",
	"Ciężkie działo z 2-14 kratek co 6 s: kula w budynki, z bliska kartacze w obszar 3×3.",
	"Granaty z 4-13 kratek co 6 s, obszar 3×3: bije budynki za murami, ale nie Donżon.",
	"Szybkie działo polowe: kula z 3-12 kratek co 4 s w jednostki i budynki.",
	"Z 5-15 kratek co 6 s, obszar 3×3: rozrzut do 2 kratek, podpala drewno za murami.",
	"Nie walczy. Po wygranym ataku wraca więcej rannych, po przegranym namiot przepada.",
	"Konny kusznik z 6 kratek: strzela w biegu i najpierw nęka strzelców. Bełt co 2 s.",
	"Husaria z kopią z 2 kratek. Szarża ×2, której Pikinier nie łamie. Następca Rycerza.",
	"Pistolety z 2 kratek: po każdym strzale odjeżdża i wraca (karakol). Następca Strzelca konnego.",
	"Muszkiet z 5 kratek: dojeżdża konno, a przy pierwszym strzale zsiada i walczy pieszo.",
	"Granaty z 4-11 kratek co 6 s, obszar 3×3: lecą nad murem w budynki, ale nie w Donżon.",
	"Kula 140 z 4-11 kratek co 8 s: mury, wrota, baszty, Bastion i Rawelin. Nie bije jednostek.",
	"Podkopuje mury 2× szybciej niż Górnik, także Bastion. Rozbraja pułapki do 2 kratek od siebie.",
	"Raz wysadza bramę albo Barbakan i ginie w wybuchu. Z jednostkami nie walczy.",
	"Lanca z 2 kratek: ściga najpierw strzelców. Szarża ×2, ale Pikinier ją łamie.",
	"Ciężka jazda w kirysie. Szarża ×2, której Pikinier nie łamie. Następca Husarza.",
	"Nie walczy. Bęben daje swoim do 3 kratek +20% szybkości ataku i morale. Tylko do ataku.",
	"W 5 s zakłada minę pod Kazamatą, Bastionem albo murem (2000 obrażeń) i ginie w wybuchu.",
	"Pomocnik w ataku: w 20 s stawia na Fosie zalewowej most, po którym przejadą także machiny.",
]

## Minimalny zasięg artylerii w kratkach (#751, ADR 0088), TYMCZASOWE: pierścień min–max z attack_range.
const MIN_RANGE := {
	Unit.BALLISTA: 2, Unit.PERRIER: 3, Unit.MANGONEL: 3, Unit.TREBUCHET: 4,
	Unit.FIELD_GUN: 2, Unit.CULVERIN: 4, Unit.BOMBARD: 3,
	Unit.TWELVE_POUNDER: 2, Unit.HOWITZER: 4, Unit.HORSE_ARTILLERY: 3, Unit.ROCKETS: 5,
	Unit.MORTAR: 4, Unit.CANNON_ROYAL: 4,
}


## Klasy, przeciw którym jednostka zadaje więcej obrażeń (przewaga > 100%), i te, które zadają jej
## więcej. Z tabeli ADVANTAGE i drzewca, w kolejności klas.
static func strong_against(unit: int) -> Array[int]:
	var out: Array[int] = []
	for d in RecruitmentConfig.CLASS_NAMES.size():
		var a := unit_class(unit)
		var percent := 100 if a == ENGINEERING else int((ADVANTAGE[a] as Array)[d])
		if ANTI_CAVALRY.has(unit) and d == C.FAST:
			percent = percent * ANTI_CAVALRY_PERCENT / 100
		if percent > 100:
			out.append(d)
	return out


static func weak_against(unit: int) -> Array[int]:
	var out: Array[int] = []
	var mine := unit_class(unit)
	if mine == ENGINEERING:
		return out
	for a in RecruitmentConfig.CLASS_NAMES.size():
		if int((ADVANTAGE[a] as Array)[mine]) > 100:
			out.append(a)
	# drzewce (Włócznik) kontruje konnicę, choć to klasa lekka
	if mine == C.FAST and not out.has(C.LIGHT):
		out.append(C.LIGHT)
	return out


## Linia przewag do ekranu Wojsko, np. „Silny: strzelecka. Słaby: ciężka, strzelecka.”
static func counters_text(unit: int) -> String:
	if unit_class(unit) == ENGINEERING:
		return Lang.t("Inżynieria: bez przewag klas.")
	var parts: PackedStringArray = []
	var strong := PackedStringArray()
	for c in strong_against(unit):
		strong.append(Lang.t(RecruitmentConfig.CLASS_NAMES[c]))
	var weak := PackedStringArray()
	for c in weak_against(unit):
		weak.append(Lang.t(RecruitmentConfig.CLASS_NAMES[c]) + (" " + Lang.t("(drzewce)") if c == C.LIGHT and unit_class(unit) == C.FAST else ""))
	parts.append(Lang.t("Silny:") + " " + (", ".join(strong) if not strong.is_empty() else "—"))
	parts.append(Lang.t("Słaby:") + " " + (", ".join(weak) if not weak.is_empty() else "—"))
	return ". ".join(parts) + "."


## Jednostki z drzewcem: ×2 obrażeń przeciw konnicy (Włócznik, Halabardnik i Pikinier w notatce Jednostki, Gwardzista
## z partyzaną od #962).
const ANTI_CAVALRY: Array[int] = [Unit.SPEARMAN, Unit.HALBERDIER, Unit.PIKEMAN, Unit.GUARDSMAN]
const ANTI_CAVALRY_PERCENT := 200

## Bełt przebija pancerz (#467, ADR 0041): przeciw klasie ciężkiej ARMOR_PIERCING_PERCENT zamiast
## zwykłej przewagi strzelców (×1,25).
const ARMOR_PIERCING: Array[int] = [Unit.CROSSBOWMAN]
const ARMOR_PIERCING_PERCENT := 150

## Przewagi klas: [atakujący][broniący się] w procentach obrażeń (100 = bez przewagi).
## Kolejność jak RecruitmentConfig.UnitClass: lekka, ciężka, strzelecka, szybka, specjalna.
const ADVANTAGE: Array = [
	[100, 100, 150, 100, 100],  # lekka: silna przeciw strzelcom w zwarciu
	[150, 100, 100, 150, 100],  # ciężka: silna przeciw lekkiej i konnicy
	[150, 125, 100, 75, 100],   # strzelecka: silna przeciw lekkiej i ciężkiej, słaba przeciw szybkiej
	[125, 75, 150, 100, 100],   # szybka: silna przeciw strzelcom, słaba przeciw ciężkiej
	[100, 100, 100, 100, 100],  # specjalna: zależnie od jednostki
]


static func count() -> int:
	return UNITS.size()


## Ile surowców unosi jedna jednostka rodzaju `unit` (0 dla nieznanego rodzaju).
static func carry(unit: int) -> int:
	return CARRY[unit] if unit >= 0 and unit < CARRY.size() else 0


## Utrzymanie jednej jednostki w żywności na godzinę (#214).
static func upkeep(unit: int) -> int:
	return UPKEEP[unit] if unit >= 0 and unit < UPKEEP.size() else 0


## Jednostki dziedzictwa (#817, ADR 0095, ADR 0113): szkoli je Donżon tylko po odblokowaniu za sezon (LegacyUnits).
## W ataku najwyżej MAX_LEGACY_SQUADS oddział (AttackPick, AttackPlan, serwer `bad_army`), a w obronie walczy tylko
## pierwszy oddział dziedzictwa w kolejności armii (Battle). Tę samą listę ma serwer (migracja `*_harcownik.sql`).
const LEGACY: Array[int] = [Unit.HARCOWNIK]
const MAX_LEGACY_SQUADS := 1


## Czy `unit` to jednostka dziedzictwa (LEGACY).
static func is_legacy(unit: int) -> bool:
	return LEGACY.has(unit)


## Jednostki tylko do zwiadu (#648): nie idą do ataku ani do obrony (ScoutConfig.SCOUT_UNITS).
const SCOUT_ONLY: Array[int] = [Unit.TRACKER, Unit.SCOUT]
## Jednostki spoza armii (#642, ADR 0194): nie zajmują miejsc w limicie, nie stoją w oddziałach ataku ani obrony,
## a głód ich nie zabiera. Namiot medyka jedzie z atakiem jako osobny wybór w Składzie wyprawy.
const SUPPORT: Array[int] = [Unit.MEDIC_TENT]
## Jednostki, które jadą z całą wyprawą, a nie jako oddział (#1377, ADR 0245): Wóz taborowy. Zajmują miejsca w armii
## i jedzą, ale nie walczą i nie ma ich w bitwie. Ich liczbę gracz ustawia na Składzie wyprawy.
const ATTACHED: Array[int] = [Unit.WAGON]
## Jednostki, które nie bronią zamku (#648): zwiad, Wóz, Kopacz, Podpalacz i Ogniomistrz (#625, ADR 0077) mają
## zadania tylko w ataku, a Taran, Kot, artyleria (także działa, #626, #1089 i #1260), Wieża oblężnicza i Wóz bojowy (#627, ADR 0080)
## w obronie nie walczą (ADR 0046). Petardier (#1262) też nie, bo umie tylko wysadzić bramę, a Dobosz (#1091) idzie tylko przy oddziale ataku. Minier i Pontonier (#1090) mają
## zadania tylko w ataku. Cieśla, Drabiniarz, Górnik i Saper bronią się jak lekka piechota, więc ich tu nie ma.
const NOT_IN_DEFENSE: Array[int] = [Unit.TRACKER, Unit.SCOUT, Unit.WAGON, Unit.DIGGER, Unit.FIRE_RAISER,
		Unit.RAM, Unit.MANTLET, Unit.BALLISTA, Unit.PERRIER, Unit.MANGONEL, Unit.TREBUCHET, Unit.SIEGE_TOWER,
		Unit.FIRE_MASTER, Unit.FIELD_GUN, Unit.CULVERIN, Unit.BOMBARD, Unit.WAR_WAGON,
		Unit.TWELVE_POUNDER, Unit.HOWITZER, Unit.HORSE_ARTILLERY, Unit.ROCKETS, Unit.MORTAR, Unit.CANNON_ROYAL,
		Unit.PETARDIER, Unit.DRUMMER, Unit.POWDER_MINER, Unit.PONTONEER]


## Czy oddział jednostki `unit` idzie do ataku i dostaje rozkaz w planie (#648). Zły rodzaj: nie.
static func in_attack(unit: int) -> bool:
	return unit >= 0 and unit < UNITS.size() and not SCOUT_ONLY.has(unit) and not SUPPORT.has(unit) \
			and not ATTACHED.has(unit)


## Czy oddział jednostki `unit` broni zamku i jest na ekranie Obrona (#648). Zły rodzaj: nie.
static func in_defense(unit: int) -> bool:
	return unit >= 0 and unit < UNITS.size() and not NOT_IN_DEFENSE.has(unit) and not SUPPORT.has(unit)


## Czy `unit` jest spoza armii (SUPPORT).
static func is_support(unit: int) -> bool:
	return SUPPORT.has(unit)


## Następca jednostki `unit` z EVOLUTIONS albo -1.
static func successor(unit: int) -> int:
	return int(EVOLUTIONS.get(unit, -1))


## Poprzednik jednostki `unit` (ta, którą zastępuje) albo -1.
static func predecessor(unit: int) -> int:
	for old: int in EVOLUTIONS:
		if int(EVOLUTIONS[old]) == unit:
			return old
	return -1


static func unit_name(unit: int) -> String:
	return Lang.t(UNITS[unit][0] as String)


## Klasa jednostki (RecruitmentConfig.UnitClass) albo ENGINEERING.
static func unit_class(unit: int) -> int:
	return int(UNITS[unit][1])


static func age(unit: int) -> int:
	return int(UNITS[unit][2])


static func hp(unit: int) -> int:
	return int(UNITS[unit][3])


static func attack(unit: int) -> int:
	return int(UNITS[unit][4])


static func attack_range(unit: int) -> int:
	return int(UNITS[unit][5])


## Minimalny zasięg ataku w kratkach (#751, ADR 0088): cel bliżej leży w martwej strefie i jednostka go nie bije.
## Ma go każda artyleria (BattleConfig.ARTILLERY, test pilnuje 0 < min < attack_range), reszta 0. TYMCZASOWE.
static func min_range(unit: int) -> int:
	return int(MIN_RANGE.get(unit, 0))


static func speed(unit: int) -> int:
	return int(UNITS[unit][6])


static func required_tech(unit: int) -> String:
	return UNITS[unit][7] as String


static func building(unit: int) -> int:
	return int(UNITS[unit][8])


## Najniższy poziom budynku building(unit), który szkoli jednostkę `unit` (MIN_BUILDING_LEVEL).
static func min_building_level(unit: int) -> int:
	return int(MIN_BUILDING_LEVEL.get(unit, 1))


static func resource_cost(unit: int) -> Dictionary:
	return UNITS[unit][9] as Dictionary


## Koszt w towarach jednostki `unit` w zamku epoki `castle_age` (0 = I): z tabeli UNITS albo, od epoki
## z AGE_GOODS_COST, nowszy sprzęt. Bez epoki: koszt z tabeli UNITS.
static func goods_cost(unit: int, castle_age: int = 0) -> Dictionary:
	if AGE_GOODS_COST.has(unit):
		var row: Array = AGE_GOODS_COST[unit]
		if castle_age >= int(row[0]):
			return row[1] as Dictionary
	return UNITS[unit][10] as Dictionary


## Wszystkie towary, którymi jednostka `unit` płaci w którejkolwiek epoce (np. obie tarcze Puklerznika).
static func all_goods(unit: int) -> Dictionary:
	var out := (UNITS[unit][10] as Dictionary).duplicate()
	if AGE_GOODS_COST.has(unit):
		for good: int in (AGE_GOODS_COST[unit] as Array)[1] as Dictionary:
			out[good] = true
	return out


## Mnożnik obrażeń (w procentach) jednostki `attacker` przeciw `defender` z przewag klas
## i drzewca. Inżynieria nie ma przewag klasowych.
static func advantage_percent(attacker: int, defender: int) -> int:
	var a := unit_class(attacker)
	var d := unit_class(defender)
	var percent := 100
	if a != ENGINEERING and d != ENGINEERING:
		percent = int((ADVANTAGE[a] as Array)[d])
	if ARMOR_PIERCING.has(attacker) and d == C.HEAVY:
		percent = ARMOR_PIERCING_PERCENT
	if ANTI_CAVALRY.has(attacker) and d == C.FAST:
		@warning_ignore("integer_division")
		percent = percent * ANTI_CAVALRY_PERCENT / 100
	return percent


## Obrażenia jednego uderzenia `attacker` w `defender` (liczby całkowite).
static func damage(attacker: int, defender: int, with_advantage: bool = true) -> int:
	var percent := advantage_percent(attacker, defender) if with_advantage else 100
	@warning_ignore("integer_division")
	return attack(attacker) * percent / 100


## Pojedynek wręcz jeden na jeden, w turach: obie jednostki uderzają jednocześnie, dopóki któraś
## nie padnie. Zwraca [zwycięzca: 0 = `a`, 1 = `b`, -1 = remis, liczba tur]. Do testu przewag (#87);
## pełna symulacja bitwy to #14.
static func duel(a: int, b: int, with_advantage: bool = true) -> Array[int]:
	var hp_a := hp(a)
	var hp_b := hp(b)
	var hit_a := damage(a, b, with_advantage)
	var hit_b := damage(b, a, with_advantage)
	if hit_a <= 0 and hit_b <= 0:
		return [-1, 0] as Array[int]
	var turns := 0
	while hp_a > 0 and hp_b > 0:
		hp_b -= hit_a
		hp_a -= hit_b
		turns += 1
	if hp_a <= 0 and hp_b <= 0:
		return [-1, turns] as Array[int]
	return [0 if hp_b <= 0 else 1, turns] as Array[int]
