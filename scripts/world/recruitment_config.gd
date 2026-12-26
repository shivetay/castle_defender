class_name RecruitmentConfig
extends RefCounted
## Budynki rekrutacji według klas (#119), według notatek Klasy jednostek i produkcja oraz Załoga
## i administracja. Każda klasa szkoli się we własnym budynku: Koszary (lekka), Dom drużyny (ciężka),
## Strzelnica (strzelecka), Stajnia (szybka). Jednostki specjalne mają własne budynki (Podpalacz
## w Smolarni, Tropiciel w Chacie tropicieli, Zwiadowca w niej po S3, gdy staje się Domem
## zwiadowców), przypisane jednostce, a nie klasie (UnitTypes.building). Wieża sygnałowa tylko
## wykrywa zwiad wroga (decyzja właścicielki w #35 i #28). Dwór nie rekrutuje.
##
## Poziom budynku podnosi limit szkolenia i tempo. Liczby są tymczasowe (notatka zostawia je
## balansowi) i czekają na rekrutację (#89).

enum UnitClass { LIGHT, HEAVY, RANGED, FAST, SPECIAL }

const CLASS_NAMES: Array[String] = ["lekka", "ciężka", "strzelecka", "szybka", "specjalna"]

## Klasa → budynek rekrutacji. Specjalna nie ma jednego budynku (patrz opis wyżej).
const CLASS_BUILDING := {
	UnitClass.LIGHT: BuildingTypes.Kind.BARRACKS,
	UnitClass.HEAVY: BuildingTypes.Kind.WARBAND_HOUSE,
	UnitClass.RANGED: BuildingTypes.Kind.ARCHERY_RANGE,
	UnitClass.FAST: BuildingTypes.Kind.STABLE,
}

## Ile jednostek mieści kolejka szkolenia budynku na poziomach 1–30 (narastająco, 6–10 to epoka II:
## #387, ADR 0013; 11–15 epoka III: ADR 0022; 16–20 epoka IV: ADR 0060; 21–25 epoka V: ADR 0126; 26–30 epoka VI: ADR 0182).
## TYMCZASOWE.
const TRAINING_SLOTS: Array[int] = [2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16,
		17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31]
## Tempo szkolenia na poziomach 1–30 w procentach tempa poziomu 1 (#387, ADR 0013, ADR 0022, ADR 0060, ADR 0126, ADR 0182).
## Serwer liczy je tak samo w `private.train_ms`. TYMCZASOWE.
const TRAINING_SPEED_PERCENT: Array[int] = [100, 120, 140, 170, 200, 230, 260, 300, 340, 400,
		460, 520, 590, 660, 740, 820, 910, 1000, 1100, 1200, 1310, 1420, 1540, 1660, 1790,
		1920, 2060, 2200, 2350, 2500]
## Intendentura (G17, #794, ADR 0237) skraca szkolenie każdej jednostki do tylu procent czasu; mnoży się z Wojewodą
## (Rulers.train_ms). Serwer zna to samo w `private.train_plan`. TYMCZASOWE.
const SUPPLY_TECH := "G17"
const SUPPLY_TRAIN_PERCENT := 70

## Czas szkolenia jednostki na poziomie 1 budynku, w sekundach (indeks = UnitTypes.Unit). TYMCZASOWE.
## Cieśla 20, Drabiniarz 25 i Kot 75 (#105, ADR 0046) też TYMCZASOWE, a artyleria (Balista 60, Perriera 80, Mangonela
## 100, Trebusz 120), Wieża oblężnicza 150 i Górnik 30 też. Pikinier 70 i Hakownik 75 (#622) też, Drab 25 (#623),
## Ogniomistrz 60 (#625), działa jak Trebusz: Taraśnica, Kolubryna i Bombarda po 120 (#626), Wóz bojowy 90 (#627),
## Rycerz konny 75 (#469), Harcownik 45 jak Jeździec (#817), Hajduk 35 (#961),
## Gwardzista 80 (#962), Muszkieter 80 jak Gwardzista (#963), Strzelec wyborowy 80 jak Muszkieter (#964),
## Cyrulik 60 jak Ogniomistrz (#470), Fizylier, Woltyżer i Grenadier po 100 (#1087), artyleria epoki VI po 120 (#1089),
## Namiot medyka 600 (#642), Strzelec konny 60 (#624), Husarz 90 (#1254, TYMCZASOWE), Rajtar 100 (#965, TYMCZASOWE),
## Dragon 100 (#1255, TYMCZASOWE), Moździerz i Kartauna po 120 jak inne działa (#1260, TYMCZASOWE),
## Saper 45 (#1261, TYMCZASOWE), Petardier 60 (#1262, TYMCZASOWE),
## Ułan i Kirasjer po 100 jak piechota epoki VI (#1088, TYMCZASOWE), Dobosz 100 (#1091, TYMCZASOWE),
## Minier i Pontonier po 100 (#1090, TYMCZASOWE).
const TRAIN_TIME_S: Array[int] = [20, 20, 25, 40, 30, 30, 45, 25, 50, 35, 60, 90, 15, 10, 40, 45, 50, 60, 45, 30, 20, 25, 75,
		60, 80, 100, 120, 150, 30, 70, 75, 25, 60, 120, 120, 120, 90, 75, 45, 35, 80, 80, 80, 60, 100, 100, 100,
		120, 120, 120, 120, 600, 60, 90, 100, 100, 120, 120, 45, 60, 100, 100, 100,
		100, 100]
## Limit armii (wyszkoleni i szkoleni): za każdy poziom Dworu i budynków klas z ARMY_PER_LEVEL (#89, #81, ADR 0168).
## Każdy poziom Dworu daje tyle miejsc, ile wpis jego epoki (indeks = epoka): 10 w epoce I, 8 w epoce II
## (#262), 6 w epoce III (ADR 0022), 5 w epoce IV (ADR 0060), 4 w epoce V (ADR 0126) i 3 w epoce VI (ADR 0182),
## czyli do 10 × 5 + 8 × 5 + 6 × 5 + 5 × 5 + 4 × 5 + 3 × 5 = 180. TYMCZASOWE (poziomy 6–10:
## decyzja właścicielki #262, 11–15: #104, 16–20: #607, 21–25: #956, 26–30: #1084).
const ARMY_PER_MANOR_LEVEL_BY_AGE: Array[int] = [10, 8, 6, 5, 4, 3]
## Miejsca w armii za każdy poziom każdego gotowego budynku rodzaju, tyle samo w każdej epoce (ADR 0168, decyzja
## właścicielki 16.12.2026): Kwatery 4, Dwór drużyny, Plac łuczniczy i Masztalnia po 2. Serwer liczy to samo
## (`private.army_limit`).
const ARMY_PER_LEVEL := {
	BuildingTypes.Kind.BARRACKS: 4,
	BuildingTypes.Kind.WARBAND_HOUSE: 2,
	BuildingTypes.Kind.ARCHERY_RANGE: 2,
	BuildingTypes.Kind.STABLE: 2,
}
## Garnizon Dworu (#81, decyzja właścicielki 23.11.2026): Dwór mieści tyle jednostek za każdy swój
## poziom narastająco (Ages.bonus_level, #262), czyli 4–60. Poziomy 6–15 TYMCZASOWE.
const GARRISON_PER_MANOR_LEVEL := 4
## Głód (#214): co tyle ms na zerze żywności przy ujemnym bilansie odchodzi jedna jednostka.
## TYMCZASOWE, decyzja balansowa właścicielki.
const DESERT_MS := 3600 * 1000
## Najwięcej jednostek w jednym oddziale (oddział ma jeden rodzaj jednostek). TYMCZASOWE.
const SQUAD_SIZE := 10
## Jednostki, których oddział ma zawsze jedną sztukę (#1091, ADR 0230): Dobosza przydziela się do oddziału pojedynczo.
const SINGLE_UNITS: Array[int] = [UnitTypes.Unit.DRUMMER]
## Żywność za każdy oddział wchłonięty przy łączeniu (Recruitment.merge). Decyzja balansowa właścicielki.
const MERGE_FOOD := 250
## Skala armii (#862, ADR 0121): jedno miejsce w oddziale to tylu ludzi, zależnie od klasy (indeks = UnitClass).
## To tylko prezentacja: symulacja, limity, zapis i serwer liczą miejsca, a HP i atak jednostki są siłą całej grupy.
## Lekka 15, ciężka 10, strzelecka 20, szybka 5, specjalna 2.
const MEN_PER_CLASS: Array[int] = [15, 10, 20, 5, 2]
## Inżynieria bez machin (Kopacz, Cieśla, Drabiniarz, Górnik, Saper, Petardier, Minier, Pontonier): ludzie jak specjalni.
const MEN_PER_ENGINEER := 2
## Machiny i wozy liczą się w sztukach: jedno miejsce to jedna machina (Wóz taborowy jest w klasie specjalnej).
const PIECE_UNITS: Array[int] = [UnitTypes.Unit.RAM, UnitTypes.Unit.WAGON, UnitTypes.Unit.MANTLET,
		UnitTypes.Unit.BALLISTA, UnitTypes.Unit.PERRIER, UnitTypes.Unit.MANGONEL, UnitTypes.Unit.TREBUCHET,
		UnitTypes.Unit.SIEGE_TOWER, UnitTypes.Unit.FIELD_GUN, UnitTypes.Unit.CULVERIN, UnitTypes.Unit.BOMBARD,
		UnitTypes.Unit.WAR_WAGON, UnitTypes.Unit.TWELVE_POUNDER, UnitTypes.Unit.HOWITZER,
		UnitTypes.Unit.HORSE_ARTILLERY, UnitTypes.Unit.ROCKETS, UnitTypes.Unit.MEDIC_TENT,
		UnitTypes.Unit.MORTAR, UnitTypes.Unit.CANNON_ROYAL]
## Najwięcej namiotów medyka w zamku, razem ze szkolonymi i straconymi, których serwer jeszcze nie odjął (#642, ADR 0194).
const MAX_TENTS := 3
## Ile wozów taborowych może dołączyć do jednej wyprawy (#1377, ADR 0243): 5 w epoce I i o 1 więcej w każdej następnej,
## najwyżej 10. Serwer sprawdza to samo (`public.begin_attack`). TYMCZASOWE.
const WAGONS_BASE := 5
const MAX_WAGONS := 10
## Ile punktów procentowych dodaje namiot medyka do rannych z technologii po wygranym ataku (Research.wounded_percent).
## Serwer liczy to samo (`private.attacks_army_losses`). TYMCZASOWE.
const TENT_WOUNDED_PERCENT := 15
## Szpital od poziomu budynku HOSPITAL_WOUNDED_LEVEL (#617, ADR 0199) zwraca HOSPITAL_WOUNDED_PERCENT poległych, jak
## technologia z TechTree.WOUNDED_PERCENT: liczy się najwyższy procent (Research.wounded_percent). Serwer zna te same
## liczby (`private.wounded_percent`). TYMCZASOWE.
const HOSPITAL_WOUNDED_LEVEL := 16
const HOSPITAL_WOUNDED_PERCENT := 30
## Jak długo gra pamięta poległych czekających na rozliczenie z serwera (#427): doba, licząc do pierwszego udanego
## zapisu zamku po niej (Recruitment.expire_held, ADR 0161).
const HELD_TTL_MS := 86400000


## Limit wozów na wyprawę w epoce `age` (0 = I).
static func wagon_limit(age: int) -> int:
	return clampi(WAGONS_BASE + age, WAGONS_BASE, MAX_WAGONS)


## Ilu ludzi to jedno miejsce jednostki `unit` w oddziale (#862): machina 1, inżynier 2, reszta według klasy.
## Zły rodzaj: 0.
static func men_per_unit(unit: int) -> int:
	if unit < 0 or unit >= UnitTypes.count():
		return 0
	if PIECE_UNITS.has(unit):
		return 1
	var c := UnitTypes.unit_class(unit)
	return MEN_PER_ENGINEER if c == UnitTypes.ENGINEERING else MEN_PER_CLASS[c]


## Ile jednostek `unit` mieści jeden oddział.
static func squad_size(unit: int) -> int:
	return 1 if SINGLE_UNITS.has(unit) else SQUAD_SIZE


## Ilu ludzi to `count` miejsc jednostki `unit`.
static func men(unit: int, count: int) -> int:
	return men_per_unit(unit) * maxi(0, count)


## Ludzie w wierszach [[rodzaj, liczba], ...] (armia wyprawy, fala, oddziały z serwera). Zły wiersz: 0.
static func men_in(rows: Array) -> int:
	var n := 0
	for row: Variant in rows:
		if row is Array and (row as Array).size() >= 2:
			n += men(int((row as Array)[0]), int((row as Array)[1]))
	return n


## Ludzie w liście rodzajów, po jednym miejscu na wpis (np. dezerterzy z Recruitment.starve).
static func men_of_units(units: Array[int]) -> int:
	var n := 0
	for unit in units:
		n += men_per_unit(unit)
	return n


## Ludzie jako tekst w UI, np. „150 ludzi”, „1 człowiek”.
static func men_text(n: int) -> String:
	return Lang.t("1 człowiek") if n == 1 else Lang.t("%d ludzi") % n


## Liczba `count` miejsc jednostki `unit` jako tekst: machiny w sztukach („2 szt.”), reszta w ludziach.
static func count_text(unit: int, count: int) -> String:
	if PIECE_UNITS.has(unit):
		return Lang.t("%d szt.") % maxi(0, count)
	return men_text(men(unit, count))


## Budynek rekrutacji klasy albo -1 (klasa specjalna).
static func building_for(unit_class: int) -> int:
	return int(CLASS_BUILDING.get(unit_class, -1))


## Klasa, którą szkoli budynek `kind`, albo -1, gdy budynek nie rekrutuje (np. Dwór).
static func class_of(kind: int) -> int:
	for unit_class: int in CLASS_BUILDING:
		if int(CLASS_BUILDING[unit_class]) == kind:
			return unit_class
	return -1


## Ile jednostek mieści garnizon Dworu zamku `grid` (#81), z poziomu Dworu jak army_limit.
static func garrison_capacity(grid: BuildGrid) -> int:
	return garrison_places(grid.manor_level())


## Miejsca w garnizonie Dworu na poziomie `manor_level` (narastająco).
static func garrison_places(manor_level: int) -> int:
	return GARRISON_PER_MANOR_LEVEL * Ages.bonus_level(manor_level)


## Miejsca w armii, które daje Dwór na poziomie `manor_level` (narastająco): za każdy poziom
## ARMY_PER_MANOR_LEVEL_BY_AGE jego epoki (#262, ADR 0022).
static func manor_army(manor_level: int) -> int:
	var lv := Ages.bonus_level(manor_level)
	var out := 0
	for age in ARMY_PER_MANOR_LEVEL_BY_AGE.size():
		var levels := clampi(lv - age * Ages.LEVELS_PER_AGE, 0, Ages.LEVELS_PER_AGE)
		out += ARMY_PER_MANOR_LEVEL_BY_AGE[age] * levels
	return out


static func training_slots(level: int) -> int:
	return TRAINING_SLOTS[clampi(level, 1, TRAINING_SLOTS.size()) - 1]


static func training_speed_percent(level: int) -> int:
	return TRAINING_SPEED_PERCENT[clampi(level, 1, TRAINING_SPEED_PERCENT.size()) - 1]


## Czas szkolenia jednostki `unit` w budynku na poziomie `level` (ms).
static func train_ms(unit: int, level: int) -> int:
	@warning_ignore("integer_division")
	return TRAIN_TIME_S[unit] * 1000 * 100 / training_speed_percent(level)


## Czas szkolenia `duration_ms` ze zbadanymi technologiami (SUPPLY_TECH, w dół do pełnych ms), jak `private.train_plan`.
static func supplied_ms(duration_ms: int, research: Research) -> int:
	if research == null or not research.is_done(SUPPLY_TECH):
		return duration_ms
	@warning_ignore("integer_division")
	return duration_ms * SUPPLY_TRAIN_PERCENT / 100
