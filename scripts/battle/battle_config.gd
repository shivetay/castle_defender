class_name BattleConfig
extends RefCounted
## Liczby bitwy w jednym miejscu (#14). Logika liczy się w stałym kroku TICK_HZ, a pozycje są
## w podjednostkach kratki (SUB na kratkę), więc nie ma floatów. Wartości wytrzymałości budynków
## (poza palisadą z notatki Progresja budowy) i wież są tymczasowe.

const TICK_HZ := 30
## Podjednostki na kratkę: pozycja jednostki to (kratka × SUB + przesunięcie).
const SUB := 256
## Limit czasu bitwy; po nim wygrywa obrońca. 8 s ponad 180 z notatki to marsz przez pas dookoła zamku (#1364, ADR 0240).
const TIME_LIMIT_S := 188
## Od tej sekundy bitwy atakująca piechota i strzelcy idą prosto na donżon: z własnego wyboru nie burzą już Gospodarki,
## Wytwórców (ADR 0197) ani baszt i nie gonią wroga, którego tylko widzą (ADR 0257). Reszta limitu zostaje na
## dojście i zdobycie. Z 90 s przesunięte o marsz przez pas (ADR 0240).
const KEEP_FIRST_S := 98
## Szybkość z notatki Jednostki (1–6) to ćwierć kratki na sekundę za punkt: 6 = 1,5 kratki/s.
const SPEED_SUB_PER_TICK := SUB / 4 / TICK_HZ
## Odstęp między uderzeniami jednostki (1 na sekundę).
const ATTACK_COOLDOWN_TICKS := TICK_HZ
## Rozrzut obrażeń z RNG bitwy, w procentach.
const DAMAGE_MIN_PERCENT := 90
const DAMAGE_MAX_PERCENT := 110
## Z jakiej odległości (w kratkach, ponad zasięg) jednostka zauważa wroga i rusza na niego.
const AGGRO_EXTRA := 3
## Obrońca przy celu widzi dalej: cała załoga reaguje razem, zamiast wchodzić do walki pojedynczo,
## gdy atakujący nadchodzą zbitą grupą (samouczek #16). TYMCZASOWE.
const DEFENDER_AGGRO_EXTRA := 8
## Koszt przejścia przez kratkę z budynkiem w szukaniu drogi: atakujący idą przez najsłabsze
## miejsce linii umocnień zamiast obchodzić ją w nieskończoność.
const BUILDING_PATH_WEIGHT := 12.0
## Waga wolnej kratki (także po wyłomie).
## Jedyne liczby zmiennoprzecinkowe bitwy: AStarGrid2D przyjmuje wagi tylko jako float. Wagi są
## stałe i dokładne w IEEE (całe liczby), więc ten sam teren daje te same ścieżki. Test
## test_battle_logic_uses_no_floats dopuszcza tylko te dwie stałe.
const FREE_PATH_WEIGHT := 1.0
## Co ile ticków jednostka bez celu szuka drogi od nowa.
const REPATH_TICKS := 15

## Wytrzymałość budynku na poziomie 1; poziomy mnożą ją jak palisadę z notatki Progresja budowy
## (100, 150, 220, 320, 450), a poziomy epok II–VI dalej, przyrost o 10 większy z każdym poziomem
## (TYMCZASOWE, decyzje właścicielki #262, #104, #607, #956 i #1084).
const BASE_HP := 100
const LEVEL_HP_PERCENT: Array[int] = [100, 150, 220, 320, 450, 560, 680, 810, 950, 1100,
		1260, 1430, 1610, 1800, 2000, 2210, 2430, 2660, 2900, 3150, 3410, 3680, 3960, 4250, 4550,
		4860, 5180, 5510, 5850, 6200]
## Mnożnik wytrzymałości rodzaju w procentach (domyślnie 100). TYMCZASOWE.
const KIND_HP_PERCENT := {
	BuildingTypes.Kind.RAMPART: 150,
	## Pomost strzelecki (#389, ADR 0043): wytrzymałość jak wał, który zastępuje.
	BuildingTypes.Kind.PLATFORM: 150,
	BuildingTypes.Kind.GATE: 200,
	BuildingTypes.Kind.TOWER: 250,
	## Baszta okrągła (#444): odporniejsza od czworobocznej. TYMCZASOWE.
	BuildingTypes.Kind.ROUND_TOWER: 300,
	## Bastion (#959, ADR 0139): ziemny wał z ceglaną okładziną, mocniejszy od Baszty okrągłej. TYMCZASOWE.
	BuildingTypes.Kind.BASTION: 350,
	## Fałszywe stanowisko (#448, ADR 0188): makieta z desek, 20% wytrzymałości baszty na tym samym poziomie. TYMCZASOWE.
	BuildingTypes.Kind.DECOY_TOWER: 50,
	## Obrona epoki VI (#1085, ADR 0180). TYMCZASOWE.
	BuildingTypes.Kind.CASEMATE: 400,
	BuildingTypes.Kind.REDOUBT: 300,
	BuildingTypes.Kind.LUNETTE: 350,
	BuildingTypes.Kind.MANOR: 400,
	BuildingTypes.Kind.KEEP: 600,
	## Kopiec (#35): usypana ziemia, trudna do rozkopania.
	BuildingTypes.Kind.MOUND: 300,
	## Barbakan (#615, ADR 0200): przedbramie mocniejsze od Bramy. TYMCZASOWE.
	BuildingTypes.Kind.BARBICAN: 250,
	## Rawelin (#1256, ADR 0207): ziemne dzieło przed kurtyną, jak Reduta. TYMCZASOWE.
	BuildingTypes.Kind.RAVELIN: 300,
}
## Zdobycie donżonu (#120): piechota atakującego stoi przy nim tyle sekund bez obrońców w pobliżu.
const CAPTURE_S := 10
## Ile kolejnych kratek sprawdza rozstawienie, gdy kratkę zajęła jednostka z sąsiedniego
## posterunku obrony (#19); potem jednostka staje na niej mimo to (mapa bez wolnego miejsca).
const SPAWN_RETRIES := 64
## Obrona odcinka (#20): oddział ściga wrogów, którzy podeszli na tyle kratek do jego miejsca. TYMCZASOWE.
const HOLD_RADIUS := 4
## Stanowisko na murze (#20): strzelec na wale albo palisadzie ma +1 kratkę zasięgu i dostaje 60%
## obrażeń od strzał (−40%), a wręcz dosięgnie go tylko atakujący po drabinie. TYMCZASOWE.
const WALL_RANGE_BONUS := 1
## Pomost strzelecki (#389, ADR 0043): tylu strzelców staje na jego kratce (na wale i palisadzie 1), na każdym
## poziomie tak samo. Mają premię zasięgu i osłonę jak na wale.
const PLATFORM_SLOTS := 2
## Strzelec na wieży drewnianej albo na donżonie (#232) ma +2 kratki zasięgu (wyżej niż mur) i ochronę
## przed strzałami jak na murze. Wręcz na wieży dosięgnie go tylko atakujący po drabinie, a na donżonie
## także piechota spod donżonu (balans: 2 łuczników nie zatrzymuje dużego szturmu). TYMCZASOWE.
const TOWER_STATION_RANGE_BONUS := 2
const WALL_ARROW_PERCENT := 60
## Technologie Obrony (#442, ADR 0026): obrońca na stanowisku (ten sam warunek co WALL_ARROW_PERCENT) z O5 Hurdycje
## dostaje 90% obrażeń od strzał, a z O6 Blanki i krenelaż 75%. Mnożą się po kolei po WALL_ARROW_PERCENT
## (60% → ×90/100 → ×75/100, dzielenie całkowite): 60%, z O5 54%, z O6 45%, z obiema 40%. TYMCZASOWE.
const O5_WALL_ARROW_PERCENT := 90
const O6_WALL_ARROW_PERCENT := 75
## O7 Brona i most zwodzony (#443, ADR 0057): Brama obrońcy od tego poziomu (Brama z broną), która pierwszy raz w bitwie
## spada do 0 HP, nie pada, tylko opada brona i brama wraca z tylu procent swojego max HP. Raz na bitwę. TYMCZASOWE.
const O7_MIN_GATE_LEVEL := 11
const O7_PORTCULLIS_HP_PERCENT := 50
## O9 Machikuły (#445, ADR 0187): co tyle sekund atakujący pod Murem, basztą albo bramą obrońcy od tego poziomu traci
## tyle HP od kamieni, raz niezależnie od liczby umocnień obok. Bez zużycia towarów i bez podpalania. TYMCZASOWE.
const MACHICOLATION_MIN_LEVEL := 11
const MACHICOLATION_EVERY_S := 2
const MACHICOLATION_DAMAGE := 12
## Wypad konnicy (#20): rusza, gdy atakujący podejdzie na tyle kratek do bramy, i bije wrogów najwyżej
## tyle kratek od niej (potem wraca za bramę). TYMCZASOWE.
const SORTIE_TRIGGER := 2
const SORTIE_REACH := 6
## Konnica przed murami (#20): bije wrogów najwyżej tyle kratek od swojego miejsca. TYMCZASOWE.
const FIELD_RADIUS := 6
## Jak blisko donżonu (w kratkach od jego krawędzi) liczy się zajmowanie i obrona.
const CAPTURE_RANGE := 1
## Morale oddziałów (#98), liczby całkowite 0–100. Z notatki Drzewko technologiczne: poniżej 30 oddział
## sam się wycofuje, powyżej 80 dostaje +10% obrażeń. Start i strata za poległego są TYMCZASOWE.
const MORALE_MAX := 100
const MORALE_START := 70
const MORALE_ROUT := 30
const MORALE_HIGH := 80
const MORALE_HIGH_DAMAGE_PERCENT := 110
## Ile morale traci oddział, gdy polegnie cały jego skład; za jednego poległego traci
## MORALE_SQUAD_LOSS / początkowa liczebność (co najmniej 1). Przy starcie 70 oddział łamie się,
## gdy straci ponad połowę ludzi, niezależnie od liczebności.
const MORALE_SQUAD_LOSS := 80
## Śmierć generała (notatka Władca i generałowie): −20 morale jego oddziałów. Generałowie to #31, #32.
const MORALE_GENERAL_DEATH := -20
## U1 Wiec grodowy: +5 morale załogi.
const MORALE_U1_DEFENDERS := 5
## A19 Kolumna szturmowa (#1087, ADR 0179): +15 morale oddziałów ataku złożonych tylko z piechoty lekkiej i ciężkiej.
## TYMCZASOWE.
const MORALE_A19_ASSAULT := 15
## U3 Wiara (#391, ADR 0059): +10 morale załogi.
const MORALE_U3_DEFENDERS := 10
## U5 Kodeks rycerski (#606, ADR 0189): morale oddziału załogi nie spada poniżej MORALE_U5_MIN, dopóki oddział nie
## straci MORALE_U5_LOSS_PERCENT składu. Potem liczy się prawdziwe morale, więc resztka się wycofuje. TYMCZASOWE.
const MORALE_U5_MIN := 40
const MORALE_U5_LOSS_PERCENT := 75
## U8 Chorągwie (#609, epoka IV): +10 morale wszystkich oddziałów atakującego na start bitwy. Załoga nic nie dostaje.
const MORALE_U8_ATTACKERS := 10
## U4 Rogi bojowe (#1250, ADR 0215, epoka II): krok załogi w procentach, gdy wykonuje zadanie z Battle._answers_horn.
## TYMCZASOWE.
const HORNS_SPEED_PERCENT := 120
## U9 Musztra (#1252, ADR 0219, epoka V): marsz i praca (Podkop, drabiny, wysiadanie z Wieży oblężniczej) oddziałów
## atakującego w procentach, przy każdym manewrze. TYMCZASOWE.
const DRILL_PERCENT := 115
## Kapliczka / Kaplica (#391, ADR 0059): +1 morale załogi za każdy poziom narastająco (Kapliczka I.1–I.5
## +1…+5, Kaplica II.1–II.5 +6…+10), najwyżej CHAPEL_MORALE_MAX. TYMCZASOWE.
const CHAPEL_MORALE_PER_LEVEL := 1
const CHAPEL_MORALE_MAX := 10
## Karczma (#525, ADR 0242): tyle sekund oddział załogi walczy jeszcze po spadku morale poniżej progu wycofania:
## TAVERN_COURAGE_S + poziom, najwyżej TAVERN_COURAGE_MAX_S. Raz na oddział w bitwie. TYMCZASOWE.
const TAVERN_COURAGE_S := 5
const TAVERN_COURAGE_MAX_S := 15
## Podatek Poborcy (#1037, ADR 0148): tyle morale załogi mniej na start bitwy obrony za każdy punkt procentowy
## podatku zamku (BuildGrid.tax_percent, +10% → −10). TYMCZASOWE.
const TAX_MORALE_PER_PERCENT := 1


## Premia morale załogi na start bitwy (#98): U1 Wiec grodowy, U3 Wiara i Kapliczka albo Kaplica z zamku
## `grid` (#391), minus kara za podatek Poborcy (#1037). Perki władcy (Ukochany władca) dolicza osobno
## Battle.create_squads.
static func defender_morale_bonus(research: Research, grid: BuildGrid = null) -> int:
	var bonus := chapel_morale(grid) + tax_morale(grid)
	if research != null and research.is_done("U1"):
		bonus += MORALE_U1_DEFENDERS
	if research != null and research.is_done("U3"):
		bonus += MORALE_U3_DEFENDERS
	return bonus


## Morale załogi z Kapliczki albo Kaplicy (#391): liczy się jedna, na najwyższym ukończonym poziomie
## (plac budowy, poziom 0, nic nie daje). Ruiny po ataku PvP (Ruins) nie zmieniają premii, bo bitwa
## na serwerze idzie na kopii zamku bez ruin.
static func chapel_morale(grid: BuildGrid) -> int:
	if grid == null:
		return 0
	var best := 0
	for id: int in grid.buildings:
		if grid.kinds[id] == BuildingTypes.Kind.CHAPEL:
			best = maxi(best, int(grid.levels.get(id, 0)))
	return chapel_level_morale(best)


## Morale załogi z Kapliczki albo Kaplicy na poziomie `level` (narastająco).
static func chapel_level_morale(level: int) -> int:
	return mini(level * CHAPEL_MORALE_PER_LEVEL, CHAPEL_MORALE_MAX)


## Ticki odwagi załogi z Karczmy zamku `grid` (#525); bez Karczmy i na placu budowy 0. Zburzenie w bitwie jej nie zabiera.
static func tavern_courage_ticks(grid: BuildGrid) -> int:
	return tavern_courage_s(grid.top_level(BuildingTypes.Kind.TAVERN)) * TICK_HZ


## Sekundy odwagi z Karczmy na poziomie `level` (narastająco), 0 bez niej.
static func tavern_courage_s(level: int) -> int:
	return mini(TAVERN_COURAGE_S + level, TAVERN_COURAGE_MAX_S) if level > 0 else 0


## Kara morale załogi za podatek Poborcy (#1037): −TAX_MORALE_PER_PERCENT za każdy punkt `grid.tax_percent`
## (0 bez siatki). Cudzy zamek ma stawkę z kopii serwera (PlayerCastle.apply_launch), własny ze skrzyni (main).
static func tax_morale(grid: BuildGrid) -> int:
	if grid == null:
		return 0
	return -TaxCollector.percent_from(grid.tax_percent) * TAX_MORALE_PER_PERCENT


## Cechy jednostek z notatki Jednostki (#15, #92), w procentach otrzymywanych albo zadawanych obrażeń.
## Od tego zasięgu (w kratkach) atak jest dystansowy: łuki, oszczepy, ogień. Włócznia (2) to wciąż walka wręcz.
const RANGED_MIN_RANGE := 3
## Tarczownik: ściana tarcz, −40% obrażeń od strzał dla siebie i sąsiadów (do 1 kratki).
const SHIELD_WALL_PERCENT := 60
## Jednostki ze ścianą tarcz: Tarczownik i jego następca Pawężnik z pawężą (#466, ADR 0038).
const SHIELD_WALL_UNITS: Array[int] = [UnitTypes.Unit.SHIELDBEARER, UnitTypes.Unit.PAVISIER]
## Wolne przeładowanie (#467, ADR 0041): te jednostki uderzają co SLOW_RELOAD_PERCENT% ATTACK_COOLDOWN_TICKS.
## Hakownik też (#622, ADR 0072), a Muszkieter jak Hakownik (#963, ADR 0135) i Strzelec wyborowy jak Muszkieter
## (#964, ADR 0136), a od #1087 (ADR 0179) Fizylier i Woltyżer, a od #624 (ADR 0198) Strzelec konny z kuszą.
const SLOW_RELOAD_UNITS: Array[int] = [UnitTypes.Unit.CROSSBOWMAN, UnitTypes.Unit.ARQUEBUSIER,
		UnitTypes.Unit.MUSKETEER, UnitTypes.Unit.SHARPSHOOTER, UnitTypes.Unit.FUSILIER, UnitTypes.Unit.VOLTIGEUR,
		UnitTypes.Unit.MOUNTED_CROSSBOWMAN]
const SLOW_RELOAD_PERCENT := 200
## A17 Bagnet (#1087, ADR 0179): te jednostki biją wroga o 1 kratkę wręcz, o BAYONET_PERCENT% mocniej i bez wolnego
## przeładowania (Battle._with_bayonet). Nie ze stanowiska na murze ani w cel na stanowisku. TYMCZASOWE.
const BAYONET_UNITS: Array[int] = [UnitTypes.Unit.MUSKETEER, UnitTypes.Unit.FUSILIER]
const BAYONET_PERCENT := 120
## Szyk rozproszony (#1087, ADR 0179): Woltyżer dostaje tyle procent obrażeń od artylerii (ARTILLERY) i dział w basztach.
## TYMCZASOWE.
const SKIRMISH_LINE_UNITS: Array[int] = [UnitTypes.Unit.VOLTIGEUR]
const SKIRMISH_LINE_PERCENT := 70
## Strzelcy obrońcy, którzy strzelają strzałami ze zbrojowni: bez strzał przeładowują 2× dłużej (#504).
const ARROW_UNITS: Array[int] = [UnitTypes.Unit.ARCHER, UnitTypes.Unit.REFLEX_ARCHER]
## Strzelcy obrońcy na bełtach ze zbrojowni: bez bełtów przeładowują 2× dłużej (#504). Strzelec konny też (#624).
const BOLT_UNITS: Array[int] = [UnitTypes.Unit.CROSSBOWMAN, UnitTypes.Unit.MOUNTED_CROSSBOWMAN]
## Drużynnik w przeszywanicy: −25% obrażeń wręcz.
const GAMBESON_MELEE_PERCENT := 75
## Szarża: ×2 obrażeń w pierwszym uderzeniu. Kopijnik, Rycerz konny (#469, ADR 0091) i Husarz (#1254, ADR 0204),
## Ułan i Kirasjer (#1088, ADR 0229).
const CHARGE_PERCENT := 200
const CHARGE_UNITS: Array[int] = [UnitTypes.Unit.LANCER, UnitTypes.Unit.KNIGHT, UnitTypes.Unit.HUSSAR,
		UnitTypes.Unit.UHLAN, UnitTypes.Unit.CUIRASSIER]
## Na tych jednostkach szarża się łamie (#622, ADR 0072): pierwsze uderzenie bez CHARGE_PERCENT, a szarża przepada.
const CHARGE_STOPPERS: Array[int] = [UnitTypes.Unit.PIKEMAN]
## Szarży tych jednostek CHARGE_STOPPERS nie łamią: Husarz (#1254, ADR 0204) i Kirasjer (#1088, ADR 0229) łamią szyk
## Pikinierów. Drzewce dalej biją ich ×2 (UnitTypes.ANTI_CAVALRY).
const CHARGE_UNBREAKABLE: Array[int] = [UnitTypes.Unit.HUSSAR, UnitTypes.Unit.CUIRASSIER]
## Salwa, potem szabla (#961, ADR 0131): te jednostki pierwszy raz uderzają z zasięgu z UnitTypes (Hajduk: rusznica
## z 4 kratek), a po pierwszym uderzeniu w jednostkę albo budynek (Battle.Fighter.charged) walczą wręcz z zasięgiem
## VOLLEY_MELEE_RANGE. Jedna salwa na jednostkę w bitwie. Ostrzału (AttackPlan) nie umieją. TYMCZASOWE.
const VOLLEY_UNITS: Array[int] = [UnitTypes.Unit.HAJDUK]
const VOLLEY_MELEE_RANGE := 1
## Salwa oddziału (#1001, ADR 0225), TYMCZASOWE: strzelcy z tych jednostek w jednym oddziale strzelają do jednostek
## w tym samym kroku (Battle._fire_volleys), w ataku i w obronie. Nabity czeka najwyżej SQUAD_VOLLEY_WAIT_TICKS na tych,
## którzy zdążą w tym czasie nabić; od SQUAD_VOLLEY_MIN luf naraz strzał zadaje SQUAD_VOLLEY_PERCENT%. Nie dotyczy
## budynków, bagnetu i mokrego prochu.
const SQUAD_VOLLEY_UNITS: Array[int] = [UnitTypes.Unit.MUSKETEER, UnitTypes.Unit.FUSILIER]
const SQUAD_VOLLEY_MIN := 4
const SQUAD_VOLLEY_PERCENT := 115
const SQUAD_VOLLEY_WAIT_TICKS := TICK_HZ
## Strzelec wyborowy (#964, ADR 0136): spośród żywych wrogów w swoim zasięgu (Battle.range_of) celuje najpierw
## w machinę oblężniczą albo działo (SNIPER_PRIORITY_MACHINES, bez jadących w Wieży oblężniczej), potem w strzelca
## (klasa strzelecka), a dopiero bez nich w najbliższego wroga jak inni. Przy remisie bliższy, potem niższe id.
## W ataku i w obronie.
const SNIPER_UNITS: Array[int] = [UnitTypes.Unit.SHARPSHOOTER]
## Machiny, w które Strzelec wyborowy celuje najpierw (decyzja właścicielki, #964): cała artyleria (ARTILLERY) oraz
## Taran, Kot, Wieża oblężnicza i Wóz wojenny. Pomocnicy z klasy inżynieryjnej (Kopacz, Cieśla, Drabiniarz, Górnik, Saper, Petardier,
## Minier, Pontonier) to ludzie, nie machiny, więc tu ich nie ma.
const SNIPER_PRIORITY_MACHINES: Array[int] = [
	UnitTypes.Unit.BALLISTA, UnitTypes.Unit.PERRIER, UnitTypes.Unit.MANGONEL, UnitTypes.Unit.TREBUCHET,
	UnitTypes.Unit.FIELD_GUN, UnitTypes.Unit.CULVERIN, UnitTypes.Unit.BOMBARD,
	UnitTypes.Unit.TWELVE_POUNDER, UnitTypes.Unit.HOWITZER, UnitTypes.Unit.HORSE_ARTILLERY, UnitTypes.Unit.ROCKETS,
	UnitTypes.Unit.MORTAR, UnitTypes.Unit.CANNON_ROYAL,
	UnitTypes.Unit.RAM, UnitTypes.Unit.MANTLET, UnitTypes.Unit.SIEGE_TOWER, UnitTypes.Unit.WAR_WAGON,
]
## Leczenie w bitwie (#470, ADR 0190): co HEAL_EVERY_S sekund każdy Cyrulik leczy jedną jednostkę swojej strony w promieniu
## zasięgu z UnitTypes (2 kratki), najciężej ranną w procentach pełnej wytrzymałości, o HEAL_HP. Jedną jednostkę leczy
## naraz najwyżej jeden Cyrulik. Nie leczy Cyrulików, machin ani wozów (RecruitmentConfig.PIECE_UNITS). TYMCZASOWE.
const HEALERS: Array[int] = [UnitTypes.Unit.BARBER_SURGEON]
const HEAL_EVERY_S := 1
const HEAL_HP := 3
## Cyrulik jako pomocnik w ataku (#1343) jest sam, więc leczy o tyle. TYMCZASOWE.
const HELPER_HEAL_HP := 10
## Cyrulik obrońcy idący za swoimi staje tyle kratek od nich.
const HEALER_FOLLOW_CELLS := 1
## Pomocnicy oddziałów (#1343, ADR 0234), tylko w ataku: w armii pomocnik stoi sam (1 jednostka) zaraz za swoim oddziałem,
## idzie HELPER_FOLLOW_CELLS kratek od niego, nie walczy i nie ma rozkazu. Do kogo pasuje: AttackPlan.helper_fits.
const HELPERS: Array[int] = [UnitTypes.Unit.DRUMMER, UnitTypes.Unit.LADDERMAN, UnitTypes.Unit.BARBER_SURGEON,
		UnitTypes.Unit.CARPENTER, UnitTypes.Unit.DIGGER, UnitTypes.Unit.MANTLET, UnitTypes.Unit.PONTONEER]
const HELPER_FOLLOW_CELLS := 1
## O34 Strzały zapalające (ADR 0246): łucznicy obrońcy (nie kusze ani broń palna) na murze, wieży albo donżonie
## biją jednostki o tyle procent mocniej i podpalają FIRE_ARROW_BURNS: drewniane machiny i Żagwiarza ze smołą.
## Z koszem Płonących strzał (TrapConfig.FIRE_ARROWS_PERCENT) się nie sumuje, liczy się mocniejszy kosz. TYMCZASOWE.
const FIRE_ARROW_TECH := "O34"
const FIRE_ARROW_PERCENT := 115
const BOW_UNITS: Array[int] = [UnitTypes.Unit.ARCHER, UnitTypes.Unit.REFLEX_ARCHER]
const FIRE_ARROW_BURNS: Array[int] = [UnitTypes.Unit.RAM, UnitTypes.Unit.MANTLET, UnitTypes.Unit.BALLISTA,
		UnitTypes.Unit.PERRIER, UnitTypes.Unit.MANGONEL, UnitTypes.Unit.TREBUCHET, UnitTypes.Unit.SIEGE_TOWER,
		UnitTypes.Unit.FIRE_RAISER]
## Technologie z poziomem na epokę w bitwie (ADR 0244), po obu stronach: A67 Ostrzenie broni i A68 Wzmocnione pancerze.
## Tyle procent na poziom, tylko dla żołnierzy (is_soldier). TYMCZASOWE.
const WEAPONS_TECH := "A67"
const ARMOR_TECH := "A68"
const WEAPONS_PERCENT_PER_LEVEL := 2
const ARMOR_PERCENT_PER_LEVEL := 2
## Najwięcej pomocników w jednej fali ataku; oddział ma najwyżej jednego (AttackPlan.helpers_ok, serwer: `begin_attack`).
const MAX_WAVE_HELPERS := 4
## Pierwsza wersja symulacji z pomocnikami (#1343): wydanie 0.30.0. Starszy atak serwer sprawdza po staremu.
const HELPERS_SIM_VERSION := 3000
## Cieśla, Kopacz i Pontonier wychodzą przed oddział do fosy na jego drodze, gdy jest najwyżej tyle kratek ścieżki przed nim. TYMCZASOWE.
const MOAT_AHEAD_CELLS := 6
## Kopacz zasypuje kratkę suchej fosy przez tyle sekund (#1343). TYMCZASOWE.
const MOAT_FILL_S := 10
## Pontonier (#1090, ADR 0235), TYMCZASOWE: stawia most na kratce Fosy zalewowej przez tyle sekund. Po moście przejadą także machiny,
## nikt na nim nie zwalnia, nie moczy prochu i nie jest odsłonięty. Trwa do końca bitwy.
const PONTOON_BUILD_S := 20
## Droga machiny z Pontonierem: kratka fosy bez mostu waży tyle co jazda Tarana przez PONTOON_BUILD_S (szybkość 1, ok. 4,7
## kratki) i sama kratka, więc machina jedzie suchym objazdem, gdy jest szybszy od budowy.
const PONTOON_PATH_WEIGHT := 6
## Dobosz (#1091, ADR 0230). Oddział, z którego ktokolwiek stoi do DRUM_RADIUS kratek od żywego Dobosza, ma DRUM_SPEED_PERCENT% szybkości
## ataku i DRUM_MORALE_PERCENT% bieżącego morale (najwyżej MORALE_MAX). Aury się nie sumują, a machin, dział i wozów
## (RecruitmentConfig.PIECE_UNITS) bęben nie obejmuje. TYMCZASOWE.
const DRUMMERS: Array[int] = [UnitTypes.Unit.DRUMMER]
const DRUM_RADIUS := 3
const DRUM_SPEED_PERCENT := 120
const DRUM_MORALE_PERCENT := 120
## Najwięcej Doboszów wśród pomocników jednej fali (AttackPlan.helpers_ok, serwer: `begin_attack`).
const MAX_WAVE_DRUMMERS := 2
## Pierwsza wersja symulacji z Doboszem (#1091): wydanie 0.30.0. Starszy pack nie zna jednostki 62, więc serwer odrzuca
## atak z nią ze starszą wersją (`unsupported_version`, migracja `*_drummer.sql`).
const DRUMMER_SIM_VERSION := 3000
## Pierwsza wersja symulacji na mapie z pasem dookoła zamku (#1364, ADR 0240, wydanie 0.31.0): plan ataku sięga kratki 71,
## a starszych bitew nie da się odtworzyć (`attacks_check_plan_cells` i `old_map` w migracji `*_map_strip.sql`).
const STRIP_SIM_VERSION := 3100
## Wojownik z toporem: ×1,5 obrażeń przeciw drewnu (budynki poza wałem ziemnym).
const AXE_VS_WOOD_PERCENT := 150
## Jednostki z toporem (×1,5 przeciw drewnu i premia A1): Wojownik z toporem i Drab (#623, ADR 0075).
const AXE_UNITS: Array[int] = [UnitTypes.Unit.AXE_WARRIOR, UnitTypes.Unit.MERCENARY]
## Technologie w bitwie (#12, notatka Drzewko technologiczne): A1 Hartowane topory (wojownik z toporem
## +15% przeciw drewnu), A2 Łuk kompozytowy (łuki +20% zasięgu, w całych kratkach w dół); obie na
## poziomie 1, każdy kolejny poziom doktryny +5 punktów (Battle.doctrine_percent),
## A7 Strzemię (konnica +25% szybkości), O2 Zaostrzone pale (palisada obrońcy +20% wytrzymałości).
const A1_WOOD_PERCENT := 115
const A2_RANGE_PERCENT := 120
const A7_CAVALRY_SPEED_PERCENT := 125
const O2_PALISADE_HP_PERCENT := 120
## Garnizon Dworu (#81, decyzja właścicielki 23.11.2026): jednostki oddziału w garnizonie mają tyle
## procent wytrzymałości (stoją przy donżonie, nie idą do ataku).
const GARRISON_HP_PERCENT := 120
## Jeździec omija wolne cele (szybkość do tej wartości), chyba że stoją tuż obok.
const RIDER_IGNORES_SPEED := 2
## Harcownik (#817, ADR 0113), TYMCZASOWE: cel jak u strzelca (najbliższa wroga jednostka), rzut oszczepem z zasięgu
## także w biegu, a gdy wrogich jednostek już nie ma, stoi w miejscu. Gdy wróg z bronią do zwarcia (zasięg poniżej
## RANGED_MIN_RANGE) podejdzie na SKIRMISH_TRIGGER_CELLS kratki, odskakuje o SKIRMISH_JUMP_CELLS kratki od niego drogą
## omijającą budynki, najwyżej raz na SKIRMISH_COOLDOWN_TICKS kroków symulacji (4 s); w tym czasie walczy normalnie.
const SKIRMISHERS: Array[int] = [UnitTypes.Unit.HARCOWNIK]
const SKIRMISH_TRIGGER_CELLS := 1
const SKIRMISH_JUMP_CELLS := 2
const SKIRMISH_COOLDOWN_TICKS := 4 * TICK_HZ
## Strzelec konny (#624, ADR 0198): strzał w ruchu. W każdym kroku, w którym kusza jest gotowa, a jego ruch nie był
## strzałem, bije najbliższego wroga w zasięgu (Battle._shoot_on_the_move), więc strzał nie zatrzymuje jazdy. Bez
## wrogów idzie jak konnica. Nie odskakuje. Cele wybiera jak SHOOTER_HUNTERS.
const MOUNTED_SHOOTERS: Array[int] = [UnitTypes.Unit.MOUNTED_CROSSBOWMAN]
## Pościg za strzelcami: Strzelec konny (#624, ADR 0198) i Ułan (#1088, ADR 0229) z celów w polu widzenia wybierają
## najpierw strzelca (klasa strzelecka), potem najbliższego wroga (Battle._enemy_for). W ataku i w obronie.
const SHOOTER_HUNTERS: Array[int] = [UnitTypes.Unit.MOUNTED_CROSSBOWMAN, UnitTypes.Unit.UHLAN]
## Pierwsza wersja symulacji ze Strzelcem konnym (kod wersji gry, ADR 0008): wydanie 0.29.0. Starszy pack nie zna
## jednostki 52, więc serwer odrzuca atak z nią ze starszą wersją (`unsupported_version`, migracja
## `*_mounted_crossbowman.sql`).
const MOUNTED_CROSSBOWMAN_SIM_VERSION := 2900
## Pierwsza wersja symulacji z Husarzem (#1254, ADR 0204): wydanie 0.29.0, jak Strzelec konny. Starszy pack nie zna
## jednostki 53, więc serwer odrzuca atak z nią ze starszą wersją (`unsupported_version`, migracja `*_hussar.sql`).
const HUSSAR_SIM_VERSION := 2900
## Pierwsza wersja symulacji z Ułanem i Kirasjerem (#1088, ADR 0229): wydanie 0.30.0. Starszy pack nie zna jednostek 60
## i 61, więc serwer odrzuca atak z nimi ze starszą wersją (`unsupported_version`, migracja `*_uhlan_cuirassier.sql`).
const AGE_SIX_CAVALRY_SIM_VERSION := 3000
## Karakol Rajtara (#965, ADR 0205), TYMCZASOWE: po każdym strzale w jednostkę odjeżdża o SKIRMISH_JUMP_CELLS kratki
## od celu drogą odskoku Harcownika (Battle._jump_cell) i nie walczy, aż dojedzie albo minie CARACOLE_RIDE_TICKS kroków
## symulacji (2 s); potem wraca do walki jak konnica. Nie ze stanowiska na murze ani z Wieży oblężniczej.
const CARACOLE_UNITS: Array[int] = [UnitTypes.Unit.REITER]
const CARACOLE_RIDE_TICKS := 2 * TICK_HZ
## Pierwsza wersja symulacji z Rajtarem (#965, ADR 0205): wydanie 0.29.0, jak Husarz. Starszy pack nie zna jednostki 54,
## więc serwer odrzuca atak z nią ze starszą wersją (`unsupported_version`, migracja `*_reiter.sql`).
const REITER_SIM_VERSION := 2900
## Zsiadanie Dragona (#1255, ADR 0206), TYMCZASOWE: przy pierwszym strzale (w jednostkę albo budynek) zsiada na stałe
## (Battle.Fighter.dismounted). Pieszo idzie z szybkością DISMOUNTED_SPEED (jak Muszkieter) bez premii A7 dla konnicy,
## drzewce nie biją go ×2 (UnitTypes.ANTI_CAVALRY), a Częstokół i kolczatka nie działają na niego jak na konnicę.
## Klasa w danych zostaje szybka.
const DISMOUNT_UNITS: Array[int] = [UnitTypes.Unit.DRAGOON]
const DISMOUNTED_SPEED := 2
## Pierwsza wersja symulacji z Dragonem (#1255, ADR 0206): wydanie 0.29.0, jak Rajtar. Starszy pack nie zna jednostki 55,
## więc serwer odrzuca atak z nią ze starszą wersją (`unsupported_version`, migracja `*_dragoon.sql`).
const DRAGOON_SIM_VERSION := 2900
## Pierwsza wersja symulacji z Moździerzem i Kartauną (#1260, ADR 0212): wydanie 0.29.0, jak Dragon. Starszy pack nie zna
## jednostek 56 i 57, więc serwer odrzuca atak z nimi ze starszą wersją (`unsupported_version`, `*_age_five_artillery.sql`).
const AGE_FIVE_ARTILLERY_SIM_VERSION := 2900
## Jednostki, które nie biją budynków (#817): ani na drodze, ani jako cel manewru.
const NO_BUILDING_UNITS: Array[int] = [UnitTypes.Unit.HARCOWNIK]
## Pierwsza wersja symulacji z Harcownikiem (kod wersji gry, ADR 0008): wydanie 0.12.0. Starszy pack nie zna jednostki
## 38, więc serwer odrzuca atak z Harcownikiem ze starszą wersją (`unsupported_version`, migracja `*_harcownik.sql`).
const HARCOWNIK_SIM_VERSION := 1200
## Unikalni generałowie (#826, ADR 0115): wersja symulacji z perkami generałów 12–15 (wydanie 0.12.0, jak Harcownik).
## Serwer odrzuca atak z unikalnym generałem przy starszej wersji (`private.attacks_check_unique_general`).
const UNIQUE_GENERALS_SIM_VERSION := 1200
## Mistrz łuku (#826): łucznicy i oszczepnicy, którym dodaje obrażeń.
const BOW_MASTER_UNITS: Array[int] = [UnitTypes.Unit.ARCHER, UnitTypes.Unit.REFLEX_ARCHER, UnitTypes.Unit.JAVELINEER]
## Podpalacz: trafiony drewniany budynek płonie tyle sekund i traci tyle punktów na sekundę. TYMCZASOWE.
const FIRE_S := 10
const FIRE_DAMAGE_PER_S := 4
## Ogień przechodzi na sąsiednie drewniane budynki (także po skosie), gdy budynek płonie już tyle
## sekund (#101). Bez losowania, więc przebieg jest powtarzalny. TYMCZASOWE.
const FIRE_SPREAD_S := 4

## Plan ataku (#18). TYMCZASOWE.
## Szturm z drabinami: tyle sekund przy murze, zanim jednostka zejdzie po drugiej stronie.
const LADDER_CLIMB_S := 3
## Oskrzydlenie bez własnej trasy: punkt obejścia co najmniej tyle kratek w bok od prostej drogi.
const FLANK_MIN_CELLS := 6
## Taranowanie bramy: osłona walczy tylko z wrogami w tylu kratkach od taranu, inaczej idzie przy nim.
const ESCORT_RADIUS := 3
## Manewry i zadania epok II–III (#106, ADR 0030). TYMCZASOWE.
## Osłona: wieża albo strzelec obrońcy, który celuje w atakującego do tylu kratek od żywej osłony, bije osłonę.
const COVER_RADIUS := 2
## Osłona idzie najdalej tyle kratek od najbliższej jednostki osłanianego oddziału (bliżej już nie podchodzi).
const COVER_FOLLOW := 1
## Fałszywy atak: tyle sekund walki pod wskazanym odcinkiem, zanim oddział wróci na start.
const FEINT_S := 15
## Rezerwa: co tyle ticków bitwa szuka zagrożenia od nowa (wyłom, wróg na murze albo pod murem).
const THREAT_TICKS := 10

## Fale ataku (#691, ADR 0070, ADR 0172). TYMCZASOWE.
## Najwięcej fal w składzie wyprawy: każda ma najwyżej limit oddziałów epoki (AttackPlan.max_squads), więc armia
## ma razem najwyżej ATTACK_WAVES × limit oddziałów, a na polu walczy naraz najwyżej limit.
const ATTACK_WAVES := 4
## Oddział z rezerwy wchodzi w punkcie startu atakującego tyle sekund po zwolnieniu miejsca na polu.
## TYMCZASOWE: 6 s (decyzja właścicielki 04.12.2026, wcześniej 3 s), do korekty po pomiarze balansu (#691).
const RESERVE_ENTRY_S := 6

## Inżynieria epok I–II (#105, ADR 0046). TYMCZASOWE.
## Cieśla atakującego na kratce fosy (suchej albo wodnej) stawia kładkę w tyle sekund. Kratka z kładką nie spowalnia
## atakujących, a kolce O3 na niej nie ranią. Taran przejedzie fosę wodną tylko po moście Pontoniera (ADR 0037, 0235).
const BRIDGE_BUILD_S := 10
## Cieśla obrońcy sam (bez zadania) naprawia najbliższą uszkodzoną palisadę albo bramę najwyżej tyle kratek od siebie,
## tyle punktów na sekundę, do pełnej wytrzymałości. Zburzonego budynku nie podnosi.
const REPAIR_RADIUS := 6
const REPAIR_HP_PER_S := 2
const REPAIR_KINDS: Array[int] = [BuildingTypes.Kind.PALISADE, BuildingTypes.Kind.GATE]
## Drabiniarz atakującego najwyżej tyle kratek od wspinającej się jednostki skraca wspinanie do LADDER_CLIMB_FAST_S.
const LADDERMAN_RADIUS := 2
const LADDER_CLIMB_FAST_S := 2
## Drab (#623, ADR 0075): wspina się w CLIMBER_PERCENT% czasu, także obok Drabiniarza (3 s → 2,1 s, 2 s → 1,4 s).
const CLIMBER_UNITS: Array[int] = [UnitTypes.Unit.MERCENARY]
const CLIMBER_PERCENT := 70
## Kot: jednostki z MANTLET_UNITS najwyżej MANTLET_RADIUS kratek od żywego Kota swojej strony (atakującego) dostają
## MANTLET_PERCENT% obrażeń od strzał (strzelcy, wieże) i od smoły (−60%), także Górnik (#105 PR (c)), Saper (#1261)
## Petardier (#1262), Minier i Pontonier (#1090).
const MANTLET_RADIUS := 1
const MANTLET_PERCENT := 40
const MANTLET_UNITS: Array[int] = [UnitTypes.Unit.RAM, UnitTypes.Unit.DIGGER, UnitTypes.Unit.CARPENTER,
		UnitTypes.Unit.MINER, UnitTypes.Unit.SAPPER, UnitTypes.Unit.PETARDIER,
		UnitTypes.Unit.POWDER_MINER, UnitTypes.Unit.PONTONEER]
## Wóz bojowy (#627, ADR 0080): każdy żywy Wóz bojowy atakującego osłania najwyżej WAR_WAGON_SEATS najbliższych
## jednostek strzeleckich swojej strony (klasa strzelecka) najdalej WAR_WAGON_RADIUS kratek od siebie (przy remisie
## niższe id). Osłonięty dostaje WAR_WAGON_PERCENT% obrażeń od strzał i kul (strzelcy, wieże) i od smoły, nie od walki
## wręcz. Osłony kilku wozów się nie sumują. TYMCZASOWE.
const WAR_WAGON_RADIUS := 1
const WAR_WAGON_SEATS := 4
const WAR_WAGON_PERCENT := 50

## Artyleria epok I–III (#105 PR (b), ADR 0046) i działa epok IV (#626, ADR 0078), V (#1260, ADR 0212)
## i VI (#1089, ADR 0184). W obronie stoi bez walki
## (siła obrony 0).
const ARTILLERY: Array[int] = [UnitTypes.Unit.BALLISTA, UnitTypes.Unit.PERRIER, UnitTypes.Unit.MANGONEL,
		UnitTypes.Unit.TREBUCHET, UnitTypes.Unit.FIELD_GUN, UnitTypes.Unit.CULVERIN, UnitTypes.Unit.BOMBARD,
		UnitTypes.Unit.TWELVE_POUNDER, UnitTypes.Unit.HOWITZER, UnitTypes.Unit.HORSE_ARTILLERY, UnitTypes.Unit.ROCKETS,
		UnitTypes.Unit.MORTAR, UnitTypes.Unit.CANNON_ROYAL]
## Przeładowanie w sekundach (zamiast uderzenia co sekundę): Balista 2, Perriera 3, Mangonela 4, Trebusz 6,
## Taraśnica 3, Kolubryna 5, Bombarda 7 (#626, TYMCZASOWE), Działo 12-funtowe, Haubica i Rakiety 6, Artyleria konna 4
## (#1089, TYMCZASOWE), Moździerz 6 i Kartauna 8 (#1260, TYMCZASOWE).
const RELOAD_S := {
	UnitTypes.Unit.BALLISTA: 2, UnitTypes.Unit.PERRIER: 3, UnitTypes.Unit.MANGONEL: 4, UnitTypes.Unit.TREBUCHET: 6,
	UnitTypes.Unit.FIELD_GUN: 3, UnitTypes.Unit.CULVERIN: 5, UnitTypes.Unit.BOMBARD: 7,
	UnitTypes.Unit.TWELVE_POUNDER: 6, UnitTypes.Unit.HOWITZER: 6, UnitTypes.Unit.HORSE_ARTILLERY: 4,
	UnitTypes.Unit.ROCKETS: 6, UnitTypes.Unit.MORTAR: 6, UnitTypes.Unit.CANNON_ROYAL: 8,
}
## Rozstawianie (#1089, ADR 0184): działo epoki VI atakującego stoi DEPLOY_S sekund przed pierwszym strzałem, a każdy ruch
## liczy to od nowa. Z A20 Artyleria konna stoi A20_DEPLOY_PERCENT% tego. Starsze działa strzelają od razu. TYMCZASOWE.
const DEPLOY_UNITS: Array[int] = [UnitTypes.Unit.TWELVE_POUNDER, UnitTypes.Unit.HOWITZER,
		UnitTypes.Unit.HORSE_ARTILLERY, UnitTypes.Unit.ROCKETS]
const DEPLOY_S := 4
const A20_DEPLOY_PERCENT := 50
## Kartacze (#1089): wroga najdalej o CANISTER_RANGE kratek (i poza martwą strefą) działo bije przed budynkami, w obszarze
## 3×3: cel dostaje całe obrażenia, inni wrogowie AREA_UNIT_PERCENT%, budynki nic. TYMCZASOWE.
const CANISTER_UNITS: Array[int] = [UnitTypes.Unit.TWELVE_POUNDER]
const CANISTER_RANGE := 5
## Machiny bijące budynki wewnątrz murów (Battle._inside_structure): Mangonela, Haubica i Rakiety (#1089), Moździerz (#1260).
const INSIDE_ARTILLERY: Array[int] = [UnitTypes.Unit.MANGONEL, UnitTypes.Unit.HOWITZER, UnitTypes.Unit.ROCKETS,
		UnitTypes.Unit.MORTAR]
## Haubica, Rakiety (#1089, ADR 0184) i Moździerz (#1260) nigdy nie strzelają w donżon; obszar pocisku może go zahaczyć.
const KEEP_SPARING: Array[int] = [UnitTypes.Unit.HOWITZER, UnitTypes.Unit.ROCKETS, UnitTypes.Unit.MORTAR]
## Rakieta spada w kratkę odległą od celu najwyżej o SCATTER_CELLS w każdej osi, losowo z RNG bitwy (#1089). TYMCZASOWE.
const SCATTER_UNITS: Array[int] = [UnitTypes.Unit.ROCKETS]
const SCATTER_CELLS := 2
## Artyleria strzelająca jak zwykły strzelec (najpierw jednostki, po drodze to, co zagradza drogę): Balista,
## Taraśnica (#626) i Artyleria konna (#1089). Reszta artylerii sama wybiera budynki (Battle._aims).
const FREE_FIRE_ARTILLERY: Array[int] = [UnitTypes.Unit.BALLISTA, UnitTypes.Unit.FIELD_GUN,
		UnitTypes.Unit.HORSE_ARTILLERY]
## Kolubryna (#626, ADR 0078) i Działo 12-funtowe (#1089) biją wszystko: najbliższy budynek w zasięgu, a bez niego wroga w zasięgu.
const ANY_TARGET_ARTILLERY: Array[int] = [UnitTypes.Unit.CULVERIN, UnitTypes.Unit.TWELVE_POUNDER]
## Balista przebija ścianę tarcz: jej strzał nie dostaje SHIELD_WALL_PERCENT.
const SHIELD_PIERCING: Array[int] = [UnitTypes.Unit.BALLISTA]
## Obszar 3×3 (promień 1 kratki wokół kratki trafienia): budynki w nim dostają pełne obrażenia, a wrogie
## jednostki AREA_UNIT_PERCENT%. Ogniomistrz (#625, ADR 0077) rzuca garnki z takim samym obszarem.
const AREA_UNITS: Array[int] = [UnitTypes.Unit.PERRIER, UnitTypes.Unit.MANGONEL, UnitTypes.Unit.FIRE_MASTER,
		UnitTypes.Unit.GRENADIER, UnitTypes.Unit.HOWITZER, UnitTypes.Unit.ROCKETS, UnitTypes.Unit.MORTAR]
const AREA_RADIUS := 1
const AREA_UNIT_PERCENT := 50
## Granat (#1087, ADR 0179): jednostka, w którą leci, dostaje całe obrażenia, a inne w obszarze AREA_UNIT_PERCENT%.
## Nie podpala i nie bije drewna mocniej (to garnki, FIRE_POT_UNITS).
const GRENADE_UNITS: Array[int] = [UnitTypes.Unit.GRENADIER]
## Ogniomistrz (#625, ADR 0077): garnek z prochem i smołą bije drewniane budynki (BuildingTypes.is_wooden_at)
## FIRE_POT_VS_WOOD_PERCENT% (Battle.structure_damage), a każde żywe drewno w obszarze 3×3, które jeszcze nie płonie,
## zajmuje się ogniem jak od Podpalacza (FIRE_S). Rakiety (#1089) podpalają tak samo (IGNITING_UNITS), ale nie biją drewna
## mocniej. TYMCZASOWE.
const FIRE_POT_UNITS: Array[int] = [UnitTypes.Unit.FIRE_MASTER]
const FIRE_POT_VS_WOOD_PERCENT := 200
const IGNITING_UNITS: Array[int] = [UnitTypes.Unit.FIRE_MASTER, UnitTypes.Unit.ROCKETS]
## Prochownia (#616, ADR 0077): zniszczona wybucha raz i zadaje POWDER_BLAST_DAMAGE (bez rozrzutu) każdemu innemu
## żywemu budynkowi, który zachodzi na jej prostokąt powiększony o POWDER_BLAST_RADIUS kratek, i każdej żywej jednostce
## obu stron (poza Wieżą oblężniczą) na tym prostokącie. TYMCZASOWE.
const POWDER_BLAST_KINDS: Array[int] = [BuildingTypes.Kind.POWDER_HOUSE]
const POWDER_BLAST_DAMAGE := 60
const POWDER_BLAST_RADIUS := 1
## Trebusz, Bombarda (#626) i Kartauna (#1260) biją tylko umocnienia: mury, palisady i bramy (Battle._breach_kind),
## a jednostek nie. Kartauna (TOWER_BREAKERS, ADR 0212) bije też baszty z Bastionem i dzieła zewnętrzne (Battle._siege_kind).
const WALL_ONLY: Array[int] = [UnitTypes.Unit.TREBUCHET, UnitTypes.Unit.BOMBARD, UnitTypes.Unit.CANNON_ROYAL]
const TOWER_BREAKERS: Array[int] = [UnitTypes.Unit.CANNON_ROYAL]

## Tabela obrażeń kul (#612, ADR 0076): działa (kule z prochu) zadają budynkowi tyle procent obrażeń według
## materiału celu. Machin I–III (kamienie, bełty) tabela nie dotyczy. TYMCZASOWE.
enum HitMaterial { WOOD, EARTH, STONE, LOWERED_WALL, EARTH_CURTAIN }
## Procent obrażeń kuli według materiału (indeks HitMaterial): drewno 100, ziemia 60 (pochłania kule), kamień 100,
## mur obniżony i pogrubiony 60 (O13: −40%), Kurtyna ziemna z okładziną 45 (O15: −55%, #958, ADR 0129).
const BALL_MATERIAL_PERCENT: Array[int] = [100, 60, 100, 60, 45]
## A14 Kule żeliwne: kula strony z A14 zadaje kamieniowi i murowi obniżonemu tyle procent (×1,3; 60% → 78%).
## Kurtyny ziemnej żeliwo nie kruszy (ADR 0129).
const A14_STONE_PERCENT := 130
## Mur (palisada narastająco) od tego poziomu, czyli od epoki IV, to Mur obniżony i pogrubiony, gdy obrońca
## ma O13 (#613 daje mu nazwę i rysunek).
const LOWERED_WALL_MIN_LEVEL := 16
## Mur od tego poziomu, czyli od epoki V, to Kurtyna ziemna z okładziną, gdy obrońca ma O15 (#958, ADR 0129).
## Bez O15 liczy się jak mur epoki IV (z O13 mur obniżony).
const EARTH_CURTAIN_MIN_LEVEL := 21
## Szturm epok V i VI (ADR 0248): jednostki od epoki MODERN_AGE biją budynki od tej samej epoki za tyle procent,
## a artyleria (ARTILLERY) za MODERN_ARTILLERY_PERCENT%. Wcześniejsze epoki bez zmian. TYMCZASOWE.
const MODERN_AGE := 4
const MODERN_SIEGE_PERCENT := 300
const MODERN_ARTILLERY_PERCENT := 500
## Jednostki strzelające kulami w budynki: Taraśnica, Kolubryna i Bombarda (#626), Działo 12-funtowe i Artyleria konna
## (#1089), Kartauna (#1260). Haubica i Moździerz miotają granaty, a Rakiety to nie kule. Działa w basztach (#629) biją
## tylko jednostki, więc tabela materiałów ich nie dotyczy.
const BALL_UNITS: Array[int] = [UnitTypes.Unit.FIELD_GUN, UnitTypes.Unit.CULVERIN, UnitTypes.Unit.BOMBARD,
		UnitTypes.Unit.TWELVE_POUNDER, UnitTypes.Unit.HORSE_ARTILLERY, UnitTypes.Unit.CANNON_ROYAL]
## Baszta artyleryjska (#614, Baszta okrągła od poziomu 16) z O11 obrońcy: tyle miejsc na działo (Battle.gun_slots).
## Każde miejsce to jedna kula na przeładowanie. TYMCZASOWE.
const ARTILLERY_TOWER_GUN_SLOTS := 1
## Miejsca na działa z O11 obrońcy w budynkach, które mają je na każdym poziomie (Battle.gun_slots): Bastion (#959, ADR 0139),
## Kazamata, Reduta i Fort zewnętrzny (#1085, ADR 0180) oraz Rawelin (#1256, ADR 0207). TYMCZASOWE.
const GUN_SLOTS := {
	BuildingTypes.Kind.BASTION: 2,
	BuildingTypes.Kind.CASEMATE: 3,
	BuildingTypes.Kind.REDOUBT: 1,
	BuildingTypes.Kind.LUNETTE: 1,
	BuildingTypes.Kind.RAVELIN: 1,
}
## O17 Krzyżowy ogień (#959): strzały i kule z Bastionu zadają tyle procent obrażeń, a Bastion bez celu z priorytetu
## bierze najpierw wroga pod murem (jak Baszta okrągła, brak martwych pól). TYMCZASOWE.
const CROSSFIRE_PERCENT := 125
## Działa obrońcy w Basztach artyleryjskich (#629, ADR 0081): strzelają obok strzał baszty, tylko gdy obrońca ma żywą
## Prochownię (TOWER_GUN_SUPPLY_KINDS), bez zużycia prochu. Kula zadaje TOWER_GUN_ATTACK (z rozrzutem) celowi,
## a innym atakującym w obszarze 3×3 wokół niego (AREA_RADIUS) AREA_UNIT_PERCENT%. Zasięg w kratkach od środka baszty,
## przeładowanie w sekundach. TYMCZASOWE.
const TOWER_GUN_ATTACK := 40
## Kula działa w zamku z Dworem epoki V i VI (ADR 0248), według epoki Dworu; wcześniejsze epoki mają TOWER_GUN_ATTACK.
## W epoce VI dział jest kilka razy więcej niż w V. TYMCZASOWE.
const TOWER_GUN_ATTACK_BY_AGE: Dictionary[int, int] = {MODERN_AGE: 30, MODERN_AGE + 1: 15}
const TOWER_GUN_RANGE := 10
## Działo Fortu zewnętrznego (#1085) stoi przed murem i sięga dalej (tower_gun_range). TYMCZASOWE.
const LUNETTE_GUN_RANGE := 12
## Minimalny zasięg działa w baszcie w kratkach od środka baszty (#751, ADR 0088): bliżej martwa strefa. TYMCZASOWE.
const TOWER_GUN_MIN_RANGE := 2
const TOWER_GUN_RELOAD_S := 5
const TOWER_GUN_SUPPLY_KINDS: Array[int] = [BuildingTypes.Kind.POWDER_HOUSE]
## Budynki z własnym zapasem prochu (#1085): ich działo strzela też bez Prochowni.
const OWN_POWDER_KINDS: Array[int] = [BuildingTypes.Kind.REDOUBT]
## Stok (#1085, O20, ADR 0180): kula, która w ostatnich GLACIS_REACH kratkach przed celem leci nad Stokiem, zadaje budynkowi
## tyle procent (mnoży się z materiałem), a atakujący na Stoku dostaje od strzał i kul obrońcy o GLACIS_EXPOSED_PERCENT%
## więcej na VI.1 i o GLACIS_EXPOSED_STEP punktów procentowych więcej z każdym poziomem. TYMCZASOWE.
const GLACIS_BALL_PERCENT := 75
const GLACIS_REACH := 3
const GLACIS_EXPOSED_PERCENT := 15
const GLACIS_EXPOSED_STEP := 5
## Rawelin (#1256, O16, ADR 0207): póki stoi, kula w Mur, Bramę albo basztę (Battle.ravelin_covers), która ma kratkę najwyżej
## RAVELIN_COVER_CELLS kratek od Rawelinu (Battle.ravelin_cover), zadaje RAVELIN_BALL_PERCENT% (mnoży się z materiałem
## i ze Stokiem). Drugi Rawelin nie wzmacnia osłony. Bez losowości. TYMCZASOWE.
const RAVELIN_BALL_PERCENT := 75
const RAVELIN_COVER_CELLS := 3
## Droga kryta (#1257, O16, ADR 0210): strzelec obrońcy na jej kratce dostaje od strzał i kul COVERED_WAY_ARROW_PERCENT% na V.1
## i o COVERED_WAY_ARROW_STEP punktów mniej z każdym poziomem epoki V (44% na V.5, w epoce VI tyle samo). Na kratce stoi
## COVERED_WAY_SLOTS strzelców. Z Odwrotem do donżonu oddział wycofuje się, gdy wróg podejdzie na COVERED_WAY_WITHDRAW_CELLS
## kratki do któregoś z nich. TYMCZASOWE.
const COVERED_WAY_ARROW_PERCENT := 60
const COVERED_WAY_ARROW_STEP := 4
const COVERED_WAY_SLOTS := 2
const COVERED_WAY_WITHDRAW_CELLS := 2
## Co tyle ticków bitwa sprawdza, czy wróg podszedł do Drogi krytej (Battle._check_covered_way).
const COVERED_WAY_CHECK_TICKS := 5
## Ogień stromy (#1085, ADR 0180) przez sklepienie Kazamaty zadaje CASEMATE_STEEP_PERCENT%. Trebusz i Bombarda w baszty
## i tak nie biją (WALL_ONLY), więc liczą się Mangonela, Haubica (#1089) i Moździerz (#1260). TYMCZASOWE.
const STEEP_FIRE_UNITS: Array[int] = [UnitTypes.Unit.MANGONEL, UnitTypes.Unit.TREBUCHET, UnitTypes.Unit.BOMBARD,
		UnitTypes.Unit.HOWITZER, UnitTypes.Unit.MORTAR]
const CASEMATE_STEEP_PERCENT := 40
## Granaty (GRENADE_UNITS) wrzucone w strzelnice Kazamaty i za wał Reduty zadają GRENADE_VS_WEAK_PERCENT% (#1085). TYMCZASOWE.
const GRENADE_WEAK_KINDS: Array[int] = [BuildingTypes.Kind.CASEMATE, BuildingTypes.Kind.REDOUBT]
const GRENADE_VS_WEAK_PERCENT := 150
## Machiny, które działo w baszcie bije najpierw (najbliższa w zasięgu): artyleria, Taran, Kot, Wieża oblężnicza
## i Wóz bojowy. Bez machiny w zasięgu bije najbliższego atakującego.
const TOWER_GUN_PRIORITY: Array[int] = [UnitTypes.Unit.BALLISTA, UnitTypes.Unit.PERRIER, UnitTypes.Unit.MANGONEL,
		UnitTypes.Unit.TREBUCHET, UnitTypes.Unit.FIELD_GUN, UnitTypes.Unit.CULVERIN, UnitTypes.Unit.BOMBARD,
		UnitTypes.Unit.TWELVE_POUNDER, UnitTypes.Unit.HOWITZER, UnitTypes.Unit.HORSE_ARTILLERY, UnitTypes.Unit.ROCKETS,
		UnitTypes.Unit.MORTAR, UnitTypes.Unit.CANNON_ROYAL,
		UnitTypes.Unit.RAM, UnitTypes.Unit.MANTLET, UnitTypes.Unit.SIEGE_TOWER, UnitTypes.Unit.WAR_WAGON]
## Na machiny (#692, ADR 0087): oddziały, na które poluje konnica z tym manewrem albo zadaniem, czyli lista działa
## w baszcie bez Wieży oblężniczej (decyzja właścicielki: konnica nie bije wieży).
const HUNT_TARGETS: Array[int] = [UnitTypes.Unit.BALLISTA, UnitTypes.Unit.PERRIER, UnitTypes.Unit.MANGONEL,
		UnitTypes.Unit.TREBUCHET, UnitTypes.Unit.FIELD_GUN, UnitTypes.Unit.CULVERIN, UnitTypes.Unit.BOMBARD,
		UnitTypes.Unit.TWELVE_POUNDER, UnitTypes.Unit.HOWITZER, UnitTypes.Unit.HORSE_ARTILLERY, UnitTypes.Unit.ROCKETS,
		UnitTypes.Unit.MORTAR, UnitTypes.Unit.CANNON_ROYAL,
		UnitTypes.Unit.RAM, UnitTypes.Unit.MANTLET, UnitTypes.Unit.WAR_WAGON]
## Ile najbliższych celów danej grupy (machiny, reszta wrogów) polowanie sprawdza drogą, zanim uzna, że nie dojedzie:
## granica kosztu A* na telefonie i w weryfikatorze.
const HUNT_PATH_CHECKS := 6

## Wieża oblężnicza (#105 PR (c), ADR 0046): bez ataku jedzie pod najbliższy odcinek muru (albo wskazany w rozkazie)
## i tam stoi, przyjmując ostrzał. W obronie stoi. Jeździ drogami Tarana: fosę wodną przejedzie tylko po moście Pontoniera (ADR 0049, 0235).
const SIEGE_TOWERS: Array[int] = [UnitTypes.Unit.SIEGE_TOWER]
## Manewr Wieża oblężnicza (#458, ADR 0049), TYMCZASOWE: w każdej Wieży jedzie najwyżej tylu piechurów (nie do trafienia),
## a przy murze wysiada z niej za mur jeden co tyle sekund.
const SIEGE_TOWER_SEATS := 6
const SIEGE_TOWER_UNLOAD_S := 1
## Manewr Podkop (#460, ADR 0049), TYMCZASOWE: odcinek muru wali się w wyłom po tylu górniko-sekundach kopania (każdy
## żywy Górnik przy odcinku dodaje sekundę na sekundę; liczone w tickach).
const MINE_S := 60
## Saper (#1261, ADR 0214), TYMCZASOWE: kopie Podkop SAPPER_MINE_RATE× szybciej niż Górnik (praca obu przy jednym odcinku
## się sumuje) i jako jedyny podkopie Bastion, który wali się po BASTION_MINE_S górniko-sekundach (60 sapero-sekund).
const SAPPERS: Array[int] = [UnitTypes.Unit.SAPPER]
const SAPPER_MINE_RATE := 2
const BASTION_MINE_S := 120
## Kontrminy (O18, #1263, ADR 0220), TYMCZASOWE: Górnicy i Saperzy obrońcy (Saper SAPPER_MINE_RATE× szybciej) słyszą podkop
## do COUNTERMINE_RADIUS kratek od swojego posterunku i niszczą go po COUNTERMINE_S górniko-sekundach. Każdy kopiący pod
## tym odcinkiem dostaje COUNTERMINE_DAMAGE obrażeń, a odcinka nie da się już podkopać w tej bitwie.
const COUNTERMINE_RADIUS := 5
const COUNTERMINE_S := 20
const COUNTERMINE_DAMAGE := 40
## Żywy Saper atakującego rozbraja każdą pułapkę do tylu kratek od siebie, także działającą (Battle._disarm_traps). TYMCZASOWE.
const TRAP_DISARM_RADIUS := 2
## Pierwsza wersja symulacji z Saperem (#1261, ADR 0214): wydanie 0.29.0, jak Kartauna. Starszy pack nie zna jednostki 58,
## więc serwer odrzuca atak z nią ze starszą wersją (`unsupported_version`, migracja `*_sapper.sql`).
const SAPPER_SIM_VERSION := 2900
## Petardier (#1262, ADR 0217), TYMCZASOWE: idzie do bramy jak Taran (najpierw Barbakan), raz wysadza ją za PETARD_DAMAGE
## obrażeń (rozrzut i premie jak przy zwykłym ciosie w budynek, bez Mistrza taranów) i ginie w wybuchu (Battle._petard).
## Brony (O7) petarda nie omija, a nadwyżka obrażeń przepada. Innym budynkom i jednostkom nie robi nic.
const PETARDIERS: Array[int] = [UnitTypes.Unit.PETARDIER]
const PETARD_DAMAGE := 600
## Pierwsza wersja symulacji z Petardierem (#1262, ADR 0217): wydanie 0.29.0, jak Saper. Ze starszą wersją serwer odrzuca atak
## z jednostką 59 (`unsupported_version`, migracja `*_petardier.sql`).
const PETARDIER_SIM_VERSION := 2900
## Minier (#1090, ADR 0235), TYMCZASOWE: pod Kazamatą, Bastionem albo odcinkiem muru zakłada minę przez POWDER_MINE_S górniko-sekund
## (każdy swoją), wysadza go za POWDER_MINE_DAMAGE obrażeń (rozrzut i premie jak przy petardzie) i ginie (Battle._mine_act). Zakładanie
## słychać w Kontrminach jak podkop. Innym budynkom i jednostkom nie robi nic.
const POWDER_MINERS: Array[int] = [UnitTypes.Unit.POWDER_MINER]
const POWDER_MINE_S := 5
const POWDER_MINE_DAMAGE := 2000
## Budynki, pod które Minier idzie bez rozkazu najpierw; bez nich idzie pod mur.
const POWDER_MINE_KINDS: Array[int] = [BuildingTypes.Kind.CASEMATE, BuildingTypes.Kind.BASTION]
## Pierwsza wersja symulacji z Minierem i Pontonierem (#1090): wydanie 0.30.0. Ze starszą wersją serwer odrzuca atak z jednostkami
## 63 i 64 (`unsupported_version`, migracja `*_powder_miner_pontoneer.sql`).
const AGE_SIX_ENGINEERS_SIM_VERSION := 3000

## Wieża drewniana strzela do atakujących (łucznicy na wieży). TYMCZASOWE.
const TOWER_ATTACK := 6
const TOWER_RANGE := 6

## Pozostałe budynki MVP (#35, decyzje właścicielki z 20.11.2026). TYMCZASOWE.
## Fosa sucha: atakujący na jej kratce idzie z tylu procentami szybkości (−50%, notatka Budynki).
const MOAT_SPEED_PERCENT := 50
## Fosa wodna (#446, ADR 0037): atakujący idzie po niej wpław z tylu procentami szybkości (4× wolniej), na każdym
## poziomie tak samo. Taran atakującego przejedzie ją tylko po moście Pontoniera (#1090). TYMCZASOWE.
const WATER_MOAT_SPEED_PERCENT := 25
## Atakujący w fosie wodnej dostaje od strzał i kul obrońcy o WATER_MOAT_EXPOSED_PERCENT% więcej na III.1 i o
## WATER_MOAT_EXPOSED_STEP punkt procentowy więcej z każdym poziomem, do 29% na VI.5 (#1271, ADR 0195). TYMCZASOWE.
const WATER_MOAT_EXPOSED_PERCENT := 10
const WATER_MOAT_EXPOSED_STEP := 1
## Szyja Barbakanu (#615, ADR 0200): po zburzeniu Barbakanu atakujący na jego kratkach idzie z NECK_SPEED_PERCENT%
## szybkości i co sekundę traci NECK_HP_PERCENT% pełnej wytrzymałości (co najmniej 1), póki stoi Brama, przed którą stał
## Barbakan. Na każdym poziomie tak samo. TYMCZASOWE.
const NECK_SPEED_PERCENT := 50
const NECK_HP_PERCENT := 2
## Śluza (#1273, ADR 0196): póki stoi, atakujący z bronią na proch (WET_POWDER_UNITS) moczy go w fosie wodnej. Z mokrym
## prochem nie strzela, tylko bije wręcz (Battle.wet_melee), jeszcze WET_POWDER_TICKS ticków po wyjściu z wody na IV.1
## (3 s) i o WET_POWDER_STEP_TICKS (0,2 s) dłużej z każdym poziomem, do 5,8 s na VI.5. Artyleria strzela dalej,
## a Petardier (#1262) i Minier (#1090) czekają pod celem, aż proch wyschnie. TYMCZASOWE.
const WET_POWDER_UNITS: Array[int] = [UnitTypes.Unit.ARQUEBUSIER, UnitTypes.Unit.MUSKETEER, UnitTypes.Unit.SHARPSHOOTER,
		UnitTypes.Unit.HAJDUK, UnitTypes.Unit.FUSILIER, UnitTypes.Unit.VOLTIGEUR, UnitTypes.Unit.GRENADIER,
		UnitTypes.Unit.FIRE_MASTER, UnitTypes.Unit.REITER, UnitTypes.Unit.DRAGOON, UnitTypes.Unit.PETARDIER, UnitTypes.Unit.POWDER_MINER]
const WET_POWDER_TICKS := 90
const WET_POWDER_STEP_TICKS := 6
## Uderzenie kolbą przy mokrym prochu zadaje tyle procent obrażeń strzału; szabla Hajduka i bagnet (A17) biją jak zawsze. TYMCZASOWE.
const WET_POWDER_RANGE := 1
const WET_POWDER_MELEE_PERCENT := 50
## O3 Fosa z kolcami: co sekundę tyle HP traci atakujący na kratce fosy, według poziomu fosy 1–30
## (6–10 to epoka II: #387, ADR 0013; 11–15 epoka III: ADR 0022; 16–20 epoka IV: ADR 0060; 21–25 epoka V: ADR 0126;
## 26–30 epoka VI: ADR 0182).
const MOAT_SPIKE_DAMAGE: Array[int] = [2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16,
		17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31]
## Częstokół (#390, O4, ADR 0092): konnica atakującego na jego kratce idzie z tylu procentami szybkości (−50%)
## i co sekundę traci STAKES_DAMAGE HP według poziomu 6–10 (II.1–II.5). Piechoty nie rani. TYMCZASOWE.
const STAKES_SPEED_PERCENT := 50
const STAKES_DAMAGE: Array[int] = [6, 8, 10, 12, 14]
## Kopiec: wieża drewniana albo donżon, które stykają się z nim bokiem, strzelają o tyle kratek dalej
## (Kopiec poziomu 1–2: +1, 3–8: +2, 9–13, czyli II.4–III.3: +3, 14–18: +4, 19–23: +5, 24–28: +6, 29–30: +7; #387, ADR 0013,
## ADR 0022, ADR 0060, ADR 0126, ADR 0182). Strzelcy na samym Kopcu mają +1 (WALL_RANGE_BONUS).
const MOUND_RANGE_BONUS: Array[int] = [1, 1, 2, 2, 2, 2, 2, 2, 3, 3, 3, 3, 3, 4, 4,
		4, 4, 4, 5, 5, 5, 5, 5, 6, 6, 6, 6, 6, 7, 7]
## Gaszenie pożarów: Studnia obsługuje pożary najwyżej tyle kratek od siebie, a każdy gaszący przy
## płonącym budynku co sekundę skraca ogień o tyle sekund.
const FIREFIGHT_RADIUS := 8
const FIREFIGHT_S := 3


## Premia zasięgu wieży od Kopca na poziomie `level` (poza zakresem: najbliższy poziom).
static func mound_range_bonus(level: int) -> int:
	return MOUND_RANGE_BONUS[clampi(level, 1, MOUND_RANGE_BONUS.size()) - 1]


## Obrażenia Częstokołu na sekundę na poziomie `level` (narastająco, 6–10; poza zakresem najbliższy poziom).
static func stakes_damage(level: int) -> int:
	var first := BuildConfig.start_level(BuildingTypes.Kind.STAKES)
	return STAKES_DAMAGE[clampi(level - first, 0, STAKES_DAMAGE.size() - 1)]


## Obrażenia kolców fosy na poziomie `level` (O3).
static func moat_spike_damage(level: int) -> int:
	return MOAT_SPIKE_DAMAGE[clampi(level, 1, MOAT_SPIKE_DAMAGE.size()) - 1]


## Premia strzał i kul obrońcy w atakującego w fosie wodnej poziomu `level` (narastająco) w procentach (#1271).
static func water_moat_exposed_percent(level: int) -> int:
	var first := BuildConfig.start_level(BuildingTypes.Kind.WATER_MOAT)
	return WATER_MOAT_EXPOSED_PERCENT + WATER_MOAT_EXPOSED_STEP * maxi(0, level - first)


## Ile ticków po wyjściu z wody schnie proch przy Śluzie poziomu `level` (narastająco) (#1273).
static func wet_powder_ticks(level: int) -> int:
	var first := BuildConfig.start_level(BuildingTypes.Kind.SLUICE)
	return WET_POWDER_TICKS + WET_POWDER_STEP_TICKS * maxi(0, level - first)


## Premia strzał i kul obrońcy w atakującego na Stoku poziomu `level` (narastająco) w procentach (#1085).
static func glacis_exposed_percent(level: int) -> int:
	return GLACIS_EXPOSED_PERCENT + GLACIS_EXPOSED_STEP * (Ages.local_level(level) - 1)


## Ile procent strzały albo kuli dostaje strzelec obrońcy na Drodze krytej poziomu `level` (narastająco) (#1257).
static func covered_way_arrow_percent(level: int) -> int:
	var step := clampi(level - BuildConfig.start_level(BuildingTypes.Kind.COVERED_WAY), 0, Ages.LEVELS_PER_AGE - 1)
	return COVERED_WAY_ARROW_PERCENT - COVERED_WAY_ARROW_STEP * step


## Zasięg działa w budynku `kind` w kratkach od środka: Fort zewnętrzny (#1085) LUNETTE_GUN_RANGE, reszta TOWER_GUN_RANGE.
static func tower_gun_range(kind: int) -> int:
	return LUNETTE_GUN_RANGE if kind == BuildingTypes.Kind.LUNETTE else TOWER_GUN_RANGE


## Materiał budynku `kind` na poziomie `level` (narastająco) dla tabeli kul (#612, ADR 0076): drewno według
## BuildingTypes.is_wooden_at; ziemia to Kopiec, Pole lnu, Reduta i Fort zewnętrzny (#1085), Rawelin (#1256), każda fosa (sucha i wodna, w każdej epoce) oraz wał
## przed epoką III; mur od EARTH_CURTAIN_MIN_LEVEL z O15 obrońcy (`earth_curtain`) to Kurtyna ziemna, a mur
## od LOWERED_WALL_MIN_LEVEL z O13 obrońcy (`lowered`) to mur obniżony; reszta to kamień.
static func material_of(kind: int, level: int, lowered: bool, earth_curtain: bool = false) -> HitMaterial:
	if BuildingTypes.is_wooden_at(kind, level):
		return HitMaterial.WOOD
	if kind == BuildingTypes.Kind.MOUND or kind == BuildingTypes.Kind.FLAX_FIELD or BuildingTypes.is_moat(kind) \
			or BuildingTypes.is_outwork(kind):
		return HitMaterial.EARTH
	if kind == BuildingTypes.Kind.RAMPART and Ages.of_level(level) < 2:
		return HitMaterial.EARTH
	if kind == BuildingTypes.Kind.PALISADE and earth_curtain and level >= EARTH_CURTAIN_MIN_LEVEL:
		return HitMaterial.EARTH_CURTAIN
	if kind == BuildingTypes.Kind.PALISADE and lowered and level >= LOWERED_WALL_MIN_LEVEL:
		return HitMaterial.LOWERED_WALL
	return HitMaterial.STONE


## Procent obrażeń kuli przeciw materiałowi `material`; `iron_shot` to A14 Kule żeliwne strony strzelającej.
static func ball_percent(material: HitMaterial, iron_shot: bool) -> int:
	var pct := BALL_MATERIAL_PERCENT[material]
	if iron_shot and (material == HitMaterial.STONE or material == HitMaterial.LOWERED_WALL):
		@warning_ignore("integer_division")
		pct = pct * A14_STONE_PERCENT / 100
	return pct


static func building_hp(kind: int, level: int) -> int:
	var lv := clampi(level, 1, LEVEL_HP_PERCENT.size())
	@warning_ignore("integer_division")
	return BASE_HP * LEVEL_HP_PERCENT[lv - 1] / 100 * int(KIND_HP_PERCENT.get(kind, 100)) / 100


static func time_limit_ticks() -> int:
	return TIME_LIMIT_S * TICK_HZ


## Szybka bitwa za złoto (#260, ADR 0082): tyle złota kosztuje pominięcie oglądania bitwy (PvP, wyprawa, fala PvE).
## Wynik jest ten sam co po obejrzeniu, bo symulacja jest deterministyczna. TYMCZASOWE: do korekty przy balansie.
## Ta sama liczba jest na serwerze (`private.ruler_gold_left`, migracja *_quick_battle.sql).
const QUICK_BATTLE_GOLD := 5


## Czy A67 i A68 wzmacniają jednostkę `unit`: walczy sama i nie jest machiną, inżynierem ani pomocnikiem oddziału.
static func is_soldier(unit: int) -> bool:
	return UnitTypes.unit_class(unit) != UnitTypes.ENGINEERING and UnitTypes.attack(unit) > 0 and not HELPERS.has(unit)


## Procent obrażeń jednostki `unit` w budynek poziomu `level` (ADR 0248). Petarda i mina mają stałe obrażenia, bez premii.
static func siege_percent(unit: int, level: int) -> int:
	if UnitTypes.age(unit) < MODERN_AGE or Ages.of_level(level) < MODERN_AGE \
			or PETARDIERS.has(unit) or POWDER_MINERS.has(unit):
		return 100
	return MODERN_ARTILLERY_PERCENT if ARTILLERY.has(unit) else MODERN_SIEGE_PERCENT
