class_name EconomyConfig
extends RefCounted
## Liczby ekonomii w jednym miejscu: surowce, zapasy na start, produkcja i pojemność magazynów.
## Stawki są na godzinę, w całych jednostkach. Zmiana balansu to zmiana tylko tego pliku.

enum Res { WOOD, STONE, FOOD, GOLD }

const NAMES: Array[String] = ["Drewno", "Kamień", "Żywność", "Złoto"]
## Skróty w komunikacie o nieobecności („+120 Dr +20 Ka”). Pasek surowców ma ikony (PixelIcons).
const SHORT_NAMES: Array[String] = ["Dr", "Ka", "Ży", "Zł"]

const START: Array[int] = [500, 300, 300, 50]
## Pojemność na start, którą daje Dwór (niezależnie od poziomu). 0 oznacza brak limitu: złoto
## to docelowo waluta premium. Więcej mieści się dopiero po postawieniu Magazynów.
const CAPACITY: Array[int] = [1000, 1000, 1000, 0]
## Ile pojemności dodaje każdy Magazyn na poziomach 1–30 narastająco (drewnu, kamieniowi i żywności
## po równo). Magazyny się sumują. Liczby tymczasowe; poziomy 6–10: decyzja właścicielki #262, 11–15
## (epoka III, ADR 0022), 16–20 (epoka IV, ADR 0060), 21–25 (epoka V, ADR 0126) i 26–30 (epoka VI, ADR 0182): tak, żeby koszt każdego poziomu
## mieścił się w grodzie z jednym Magazynem (najdroższy jest Donżon, 150 drewna na poziomie 1).
const WAREHOUSE_CAPACITY: Array[int] = [500, 750, 1000, 1500, 2000, 2500, 3000, 3500, 4500, 6000,
		7500, 9000, 11000, 13000, 15000,
		17500, 20000, 23000, 26000, 29500,
		35000, 42500, 51000, 61500, 74000,
		88500, 106500, 127500, 153500, 184500]
## Produkcja samego grodu, niezależna od budynków. Złoto nie rośnie samo, przybywa z łupu i PvE.
const BASE_PER_HOUR: Array[int] = [20, 20, 20, 0]

## Produkcja budynków: rodzaj → [surowiec, stawki na godzinę dla poziomów 1–30 narastająco].
## Poziomy 6–10 (epoka II) TYMCZASOWE, decyzja właścicielki #262; 11–15 (epoka III, ADR 0022), 16–20 (epoka IV,
## ADR 0060), 21–25 (epoka V, ADR 0126) i 26–30 (epoka VI, ADR 0182) rosną dalej w tempie poprzednich poziomów. ADR 0145 (#1025): wszystkie stawki
## −10%, zaokrąglone do całych jednostek (bazowe 20/h grodu bez zmian).
const BUILDING_PRODUCTION := {
	BuildingTypes.Kind.LUMBER_HUT: [Res.WOOD, [54, 81, 108, 144, 180, 216, 252, 297, 342, 396,
			450, 513, 576, 648, 720, 801, 882, 972, 1062, 1161, 1260, 1368, 1476, 1593, 1710,
			1836, 1962, 2097, 2232, 2376]],
	## Rybak (#122): żywność, stawiany tylko przy wodzie. Stawki tymczasowe, w skali Chaty drwala.
	BuildingTypes.Kind.FISHER: [Res.FOOD, [36, 54, 72, 99, 126, 153, 180, 207, 243, 279,
			315, 360, 405, 459, 513, 567, 630, 693, 765, 837, 909, 990, 1071, 1161, 1251,
			1350, 1449, 1557, 1665, 1782]],
	## Pole i spichlerz (#35): główne źródło żywności epoki I, w skali Chaty drwala. Kamieniołom (#35,
	## G4): kamień. Stawki tymczasowe, do decyzji balansowej właścicielki.
	BuildingTypes.Kind.FARM: [Res.FOOD, [54, 81, 108, 144, 180, 216, 252, 297, 342, 396,
			450, 513, 576, 648, 720, 801, 882, 972, 1062, 1161, 1260, 1368, 1476, 1593, 1710,
			1836, 1962, 2097, 2232, 2376]],
	BuildingTypes.Kind.QUARRY: [Res.STONE, [36, 54, 72, 99, 126, 153, 180, 207, 243, 279,
			315, 360, 405, 459, 513, 567, 630, 693, 765, 837, 909, 990, 1071, 1161, 1251,
			1350, 1449, 1557, 1665, 1782]],
}

## Młyn (#388, ADR 0011): premia do całej produkcji żywności w punktach procentowych dla poziomów
## od 1 epoki II (narastająco 6–30: 11–15 to epoka III, ADR 0022; 16–20 epoka IV, ADR 0060; 21–25 epoka V, ADR 0126; 26–30 epoka VI,
## ADR 0182).
## Liczy się jeden Młyn, ten o najwyższym poziomie. TYMCZASOWE.
const MILL_FOOD_PERCENT: Array[int] = [4, 8, 12, 16, 20, 24, 28, 32, 36, 40, 44, 48, 52, 56, 60,
		64, 68, 72, 76, 80, 84, 88, 92, 96, 100]

## Najdłuższa nieobecność, za którą liczy się produkcję. Magazyny i tak zapełniają się
## wcześniej; limit chroni rachunek przed absurdalnym zegarem systemowym.
const MAX_CATCH_UP_MS := 30 * 24 * 3600 * 1000


## Premia Młyna o poziomie `level` (narastająco) w procentach; poniżej epoki II 0.
static func mill_food_percent(level: int) -> int:
	if Ages.of_level(level) < 1:
		return 0
	var first := BuildConfig.start_level(BuildingTypes.Kind.MILL)
	return MILL_FOOD_PERCENT[clampi(level - first, 0, MILL_FOOD_PERCENT.size() - 1)]


static func count() -> int:
	return NAMES.size()


static func is_capped(res: int) -> bool:
	return CAPACITY[res] > 0


## O ile Magazyn mieści więcej po dojściu do poziomu `level` (z poziomu niższego o 1); poziom 1
## to postawienie. Poza zakresem poziomów 0.
static func warehouse_gain(level: int) -> int:
	if level < 1 or level > WAREHOUSE_CAPACITY.size():
		return 0
	return WAREHOUSE_CAPACITY[level - 1] - (WAREHOUSE_CAPACITY[level - 2] if level >= 2 else 0)
