class_name GoodsConfig
extends RefCounted
## Towary i przepisy produkcji (#88) w jednym miejscu, według notatki Klasy jednostek i produkcja
## (docs/castle-defender-vault). Budynek produkcyjny (wytwórca) wykonuje cykle przepisu: zużywa
## wejścia (surowce z EconomyConfig.Res i towary) i daje wyjścia. Wejścia są z kolumny „Z czego”
## notatki. Epoki I–II nie zużywają metalu. Od epoki III (#462) Węglarz robi węgiel drzewny, a Kopalnia rudy
## żelazo; oba to towary w zbrojowni (nie surowce z paska, nie da się ich złupić). Kuźnia (#463) robi z żelaza
## i drewna tylko broń: miecze i halabardy, a Płatnerz (#464) z żelaza i skóry pancerze: kolczugi i zbroje płytowe.
## Warsztat kuszniczy (#465) robi kusze z drewna, żelaza i cięciwy, a Strzałmistrz od poziomu 11 (III.1) dokłada
## strzały z żelaznymi grotami i bełty. Rusznikarnia (#620, epoka IV) robi hakownice z żelaza i drewna. Od poziomu 16
## (IV.1, #621) Kuźnia robi też topory żelazne i piki, Płatnerz napierśniki, a Strzałmistrz kule. Prochownia (#616)
## robi proch z węgla drzewnego i saletry. Od poziomu 16 Kuźnia robi też puklerze żelazne (#534), którymi Puklerznik
## płaci w zamku epoki IV zamiast drewnianej Tarczy (UnitTypes.AGE_GOODS_COST).
## Powroźnik (#819, ADR 0101), pierwszy wytwórca epoki II, robi z lnu linę dla Taranu i Perriery.
## Gotowa Odlewnia dział (#960, ADR 0130) podwaja wyjście Kopalni rudy: 2 żelaza z cyklu przy tych samych wejściach.
## Od poziomu 21 (V.1, #962, ADR 0134) Płatnerz robi kirysy, a Kuźnia partyzany dla Gwardzisty, a Puszkarz
## (#963, ADR 0135) muszkiety dla Muszkietera, a od #964 (ADR 0136) gwintówki dla Strzelca wyborowego.
## Zielarnia (#470, ADR 0190, epoka III) robi zioła z żywności i opatrunki z lnu dla Cyrulika.
## Od poziomu 26 (VI.1, #1087, ADR 0179) Puszkarz robi karabiny, a Prochownia granaty.
## Od poziomu 21 (V.1, #965, ADR 0205) Puszkarz robi też pistolety dla Rajtara.
## Od poziomu 26 (VI.1, #1091, ADR 0230) Rymarz robi też bębny dla Dobosza.
## Saletrzarnia (#643, ADR 0183, epoka IV) robi saletrę z żywności i drewna, a Prochownia bierze ją na proch.
## Żaden wytwórca nie zużywa ani nie daje złota (ADR 0033).
##
## Notatka zostawia liczby (ilości, tempo, limity) jako decyzje balansowe, więc ilości w przepisach
## i tempa są tymczasowe. Budynki wytwórców przypisuje PRODUCER_KINDS (#90).

enum Good {
	RAW_HIDE, LEATHER, BONE, SINEW, FEATHER, FLAX,
	LEATHER_ARMOR, GAMBESON, SHIELD, WET_HIDE,
	SPEAR, JAVELIN, LANCE, STONE_AXE,
	BOWSTRING, BOW, REFLEX_BOW, ARROW,
	SADDLE, HARNESS, PITCH, HORSE,
	CHARCOAL, IRON,
	SWORD, HALBERD,
	CHAIN_MAIL, PLATE_ARMOR,
	CROSSBOW, BOLT,
	ARQUEBUS,
	IRON_AXE, PIKE, BREASTPLATE, BULLET,
	POWDER,
	IRON_BUCKLER,
	ROPE,
	CUIRASS, PARTISAN,
	MUSKET,
	RIFLE,
	HERBS, DRESSING,
	CARBINE, GRENADE,
	SALTPETRE,
	PISTOL,
	DRUM,
}

const NAMES: Array[String] = [
	"Surowe skóry", "Wyprawiona skóra", "Kość", "Ścięgna", "Pióra", "Len",
	"Zbroja skórzana", "Przeszywanica", "Tarcza", "Mokre skóry",
	"Włócznia", "Oszczep", "Kopia", "Topór kamienny",
	"Cięciwa", "Łuk", "Łuk refleksyjny", "Strzały",
	"Siodło", "Uprząż", "Smoła", "Koń",
	"Węgiel drzewny", "Żelazo",
	"Miecz", "Halabarda",
	"Kolczuga", "Zbroja płytowa",
	"Kusza", "Bełty",
	"Hakownica",
	"Topór żelazny", "Pika", "Napierśnik", "Kule",
	"Proch",
	"Puklerz żelazny",
	"Lina",
	"Kirys", "Partyzana",
	"Muszkiet",
	"Gwintówka",
	"Zioła", "Opatrunki",
	"Karabin", "Granat",
	"Saletra",
	"Pistolet",
	"Bęben",
]

## Pojemność zbrojowni dla każdego towaru: „limit jak przy surowcach” (EconomyConfig.CAPACITY).
const ARMORY_CAPACITY := 1000

## Wytwórcy w kolejności łańcucha (od półproduktów do ich odbiorców), np. na liście w panelu rekrutacji.
## Goods.advance liczy w kolejności przepisów RECIPES, nie tej listy (#508).
const PRODUCERS: Array[String] = ["hunter", "flax_field", "tannery", "bowstring", "polearm", "bowyer",
		"fletcher", "leatherworker", "saddler", "tar_kiln", "stable", "charcoal_burner", "ore_mine", "forge",
		"armorer", "crossbow_workshop", "gunsmith", "saltpetre_works", "powder_house", "ropemaker",
		"herbalist"]
const PRODUCER_NAMES := {
	"hunter": "Chata łowczego", "flax_field": "Pole lnu", "tannery": "Garbarnia",
	"bowstring": "Cięciwiarz", "polearm": "Drzewcarz", "bowyer": "Łukmistrz", "fletcher": "Grotnik",
	"leatherworker": "Skórnik", "saddler": "Rymarz", "tar_kiln": "Smolarnia",
	"stable": "Masztalnia", "charcoal_burner": "Mielerz", "ore_mine": "Kopalnia rudy", "forge": "Kuźnia",
	"armorer": "Płatnerz", "crossbow_workshop": "Warsztat samostrzałów",
	"gunsmith": "Puszkarz", "powder_house": "Prochownia", "ropemaker": "Powroźnik",
	"herbalist": "Zielarnia",
	"saltpetre_works": "Saletrzarnia",
}
## Rodzaj budynku (BuildingTypes.Kind) → wytwórca (#90, Pole lnu #122, Stajnia #91).
const PRODUCER_KINDS := {
	BuildingTypes.Kind.HUNTER: "hunter", BuildingTypes.Kind.TANNERY: "tannery",
	BuildingTypes.Kind.LEATHERWORKER: "leatherworker", BuildingTypes.Kind.POLEARM: "polearm",
	BuildingTypes.Kind.BOWSTRING: "bowstring", BuildingTypes.Kind.BOWYER: "bowyer",
	BuildingTypes.Kind.FLETCHER: "fletcher", BuildingTypes.Kind.SADDLER: "saddler",
	BuildingTypes.Kind.TAR_KILN: "tar_kiln", BuildingTypes.Kind.FLAX_FIELD: "flax_field",
	BuildingTypes.Kind.STABLE: "stable", BuildingTypes.Kind.CHARCOAL_BURNER: "charcoal_burner",
	BuildingTypes.Kind.ORE_MINE: "ore_mine", BuildingTypes.Kind.FORGE: "forge",
	BuildingTypes.Kind.ARMORER: "armorer", BuildingTypes.Kind.CROSSBOW_WORKSHOP: "crossbow_workshop",
	BuildingTypes.Kind.GUNSMITH: "gunsmith", BuildingTypes.Kind.POWDER_HOUSE: "powder_house",
	BuildingTypes.Kind.ROPEMAKER: "ropemaker", BuildingTypes.Kind.HERBALIST: "herbalist",
	BuildingTypes.Kind.SALTPETRE_WORKS: "saltpetre_works",
}

## Klucz gotowej Odlewni dział w słowniku wytwórców (Goods.producers): nie jest wytwórcą (nie ma przepisów),
## ale jej obecność mnoży wyjście Kopalni rudy (output_factor, #960, ADR 0130).
const FOUNDRY_KEY := "foundry"
## Wytwórca, którego wyjście mnoży Odlewnia, i mnożnik: ×2 na każdym poziomie Odlewni (decyzja właścicielki, #960).
const FOUNDRY_PRODUCER := "ore_mine"
const FOUNDRY_IRON_FACTOR := 2

const R := EconomyConfig.Res
const G := Good
## Przepis: [wytwórca, od poziomu budynku, cykle na godzinę na poziomie 1,
##   wejścia surowców {Res: ilość}, wejścia towarów {Good: ilość},
##   wyjścia towarów {Good: ilość}, wyjścia surowców {Res: ilość}]. TYMCZASOWE liczby.
## Ułamki cykli w zapisie (Goods._progress) są indeksowane pozycją przepisu w tej tablicy: nowe
## przepisy dopisuj na końcu, a przy zmianie kolejności podnieś RECIPE_ORDER i dopisz przeniesienie w
## Goods.load_data (review PR 140).
## Ta kolejność to też kolejność liczenia (Goods.advance, #508): wejście przepisu robią tylko wcześniejsze
## przepisy (pilnuje test_chain_fits_server_rules), a przy braku surowca pierwszy bierze wcześniejszy przepis.
## Budynek wykonuje naraz wszystkie przepisy, do których ma poziom (np. Łukmistrz 3 robi
## też łuki refleksyjne; to jedyny próg poziomu w notatce).
const RECIPES: Array = [
	["hunter", 1, 6, {}, {}, {G.RAW_HIDE: 2, G.BONE: 1, G.SINEW: 1, G.FEATHER: 2}, {R.FOOD: 2}],
	["flax_field", 1, 6, {}, {}, {G.FLAX: 3}, {}],
	["tannery", 1, 4, {}, {G.RAW_HIDE: 2}, {G.LEATHER: 1}, {}],
	["bowstring", 1, 4, {}, {G.SINEW: 2}, {G.BOWSTRING: 1}, {}],
	["bowstring", 1, 4, {}, {G.FLAX: 2}, {G.BOWSTRING: 1}, {}],
	["polearm", 1, 3, {R.WOOD: 3, R.STONE: 1}, {}, {G.SPEAR: 1}, {}],
	["polearm", 1, 3, {R.WOOD: 2, R.STONE: 1}, {}, {G.JAVELIN: 2}, {}],
	["polearm", 1, 2, {R.WOOD: 2, R.STONE: 2}, {}, {G.STONE_AXE: 1}, {}],
	["polearm", 1, 2, {R.WOOD: 5, R.STONE: 1}, {}, {G.LANCE: 1}, {}],
	["bowyer", 1, 2, {R.WOOD: 3}, {G.BOWSTRING: 1}, {G.BOW: 1}, {}],
	["bowyer", 3, 1, {R.WOOD: 4}, {G.BOWSTRING: 1, G.LEATHER: 1}, {G.REFLEX_BOW: 1}, {}],
	["fletcher", 1, 3, {R.WOOD: 1}, {G.BONE: 1, G.FEATHER: 2}, {G.ARROW: 10}, {}],
	["leatherworker", 1, 2, {R.WOOD: 1}, {G.LEATHER: 2}, {G.LEATHER_ARMOR: 1}, {}],
	["leatherworker", 1, 2, {R.WOOD: 2}, {G.LEATHER: 1}, {G.SHIELD: 1}, {}],
	["leatherworker", 1, 1, {}, {G.LEATHER: 1, G.FLAX: 2}, {G.GAMBESON: 1}, {}],
	["leatherworker", 1, 1, {}, {G.RAW_HIDE: 2}, {G.WET_HIDE: 1}, {}],
	["saddler", 1, 2, {R.WOOD: 1}, {G.LEATHER: 2}, {G.SADDLE: 1}, {}],
	["saddler", 1, 2, {}, {G.LEATHER: 1}, {G.HARNESS: 1}, {}],
	["tar_kiln", 1, 3, {R.WOOD: 4}, {}, {G.PITCH: 1}, {}],
	["stable", 1, 1, {R.FOOD: 10}, {}, {G.HORSE: 1}, {}],
	## Epoka III (#462): budynki stoją od poziomu 11, więc tempo to ×8,5–12,5 (LEVEL_PERCENT): węgiel 17–25/h,
	## żelazo 8–12/h na poziomach III.1–III.5.
	["charcoal_burner", 1, 2, {R.WOOD: 3}, {}, {G.CHARCOAL: 1}, {}],
	["ore_mine", 1, 1, {R.STONE: 2}, {G.CHARCOAL: 1}, {G.IRON: 1}, {}],
	## Kuźnia (#463): oba przepisy od pierwszego poziomu (poziom tylko przyspiesza), 8–12 sztuk na godzinę każdy.
	## Na pełnym tempie zjada 16–24 żelaza na godzinę, czyli więcej, niż daje jedna Kopalnia (świadomie).
	["forge", 1, 1, {R.WOOD: 1}, {G.IRON: 1}, {G.SWORD: 1}, {}],
	["forge", 1, 1, {R.WOOD: 3}, {G.IRON: 1}, {G.HALBERD: 1}, {}],
	## Płatnerz (#464, ADR 0033): pancerze z żelaza i skóry, bez złota, oba od pierwszego poziomu, 8–12 na godzinę
	## każdy. Na pełnym tempie zjada 40–60 żelaza na godzinę (więcej, niż daje jedna Kopalnia, świadomie).
	["armorer", 1, 1, {}, {G.IRON: 2, G.LEATHER: 1}, {G.CHAIN_MAIL: 1}, {}],
	["armorer", 1, 1, {}, {G.IRON: 3, G.LEATHER: 1}, {G.PLATE_ARMOR: 1}, {}],
	## Warsztat kuszniczy (#465): kusza z drewna, żelaza i cięciwy od pierwszego poziomu, 8–12 na godzinę.
	["crossbow_workshop", 1, 1, {R.WOOD: 2}, {G.IRON: 1, G.BOWSTRING: 1}, {G.CROSSBOW: 1}, {}],
	## Strzałmistrz od poziomu 11 (III.1, #465): strzały z żelaznym grotem i bełty, obok kościanych strzał wyżej.
	## Każdy przepis to ok. 25 żelaza na godzinę, czyli więcej, niż daje jedna Kopalnia (świadomie).
	["fletcher", 11, 3, {R.WOOD: 1}, {G.IRON: 1, G.FEATHER: 2}, {G.ARROW: 10}, {}],
	["fletcher", 11, 3, {R.WOOD: 1}, {G.IRON: 1, G.FEATHER: 1}, {G.BOLT: 10}, {}],
	## Rusznikarnia (#620, epoka IV): hakownica z 2 żelaza i 1 drewna od pierwszego poziomu (16), 13–17 na godzinę
	## na IV.1–IV.5. Zjada 27–35 żelaza na godzinę, czyli więcej, niż daje jedna Kopalnia (świadomie).
	["gunsmith", 1, 1, {R.WOOD: 1}, {G.IRON: 2}, {G.ARQUEBUS: 1}, {}],
	## Epoka IV (#621): od poziomu 16 (IV.1), obok przepisów epoki III. Kuźnia: topór żelazny (Drab, #623) i pika
	## (Pikinier, #622), po 13–17 na godzinę. Płatnerz: napierśnik (Pikinier) z 2 żelaza i skóry, 13–17 na godzinę;
	## z piką to 3 żelaza na Pikiniera. Strzałmistrz: kule (Hakownik, działa #626), 40–52 cykle po 10 kul. Stoją na
	## końcu, więc przy braku żelaza biorą je ostatnie (świadomie, Kopalnia bez zmian).
	["forge", 16, 1, {R.WOOD: 1}, {G.IRON: 1}, {G.IRON_AXE: 1}, {}],
	["forge", 16, 1, {R.WOOD: 4}, {G.IRON: 1}, {G.PIKE: 1}, {}],
	["armorer", 16, 1, {}, {G.IRON: 2, G.LEATHER: 1}, {G.BREASTPLATE: 1}, {}],
	["fletcher", 16, 3, {R.WOOD: 1}, {G.IRON: 1}, {G.BULLET: 10}, {}],
	## Saletrzarnia (#643, ADR 0183, epoka IV): saletra z 2 żywności i 1 drewna od pierwszego poziomu (16), 27–35 na godzinę
	## na IV.1–IV.5, czyli dość dla jednej Prochowni tego samego poziomu. Bez złota (ADR 0033). TYMCZASOWE.
	["saltpetre_works", 1, 2, {R.FOOD: 2, R.WOOD: 1}, {}, {G.SALTPETRE: 1}, {}],
	## Puklerz żelazny (#534): Kuźnia od poziomu 16 (IV.1) z 2 żelaza i drewna, 13–17 na godzinę na IV.1–IV.5 jak topór
	## i pika. Z mieczem to 3 żelaza na Puklerznika w epoce IV. Na końcu, więc żelazo bierze ostatni. TYMCZASOWE.
	["forge", 16, 1, {R.WOOD: 1}, {G.IRON: 2}, {G.IRON_BUCKLER: 1}, {}],
	## Powroźnik (#819, ADR 0101, epoka II): lina z 3 lnu od pierwszego poziomu (6), 8–15 na godzinę na II.1–II.5. Zjada
	## 24–45 lnu na godzinę (Pole lnu daje 76–135). Bez złota (ADR 0033). TYMCZASOWE.
	["ropemaker", 1, 2, {}, {G.FLAX: 3}, {G.ROPE: 1}, {}],
	## Epoka V (#962, ADR 0134): od poziomu 21 (V.1), obok przepisów epok III–IV. Płatnerz: kirys z 3 żelaza i skóry,
	## Kuźnia: partyzana z 2 żelaza i 4 drewna, po 18–22 na godzinę na V.1–V.5. Razem 5 żelaza na Gwardzistę, najwięcej
	## w grze. Na końcu, więc przy braku żelaza biorą je ostatnie. TYMCZASOWE.
	["armorer", 21, 1, {}, {G.IRON: 3, G.LEATHER: 1}, {G.CUIRASS: 1}, {}],
	["forge", 21, 1, {R.WOOD: 4}, {G.IRON: 2}, {G.PARTISAN: 1}, {}],
	## Puszkarz od poziomu 21 (V.1, #963, ADR 0135): muszkiet z 3 żelaza i 1 drewna, 18–22 na godzinę na V.1–V.5, obok
	## hakownic. Na końcu, więc przy braku żelaza bierze je ostatni. TYMCZASOWE.
	["gunsmith", 21, 1, {R.WOOD: 1}, {G.IRON: 3}, {G.MUSKET: 1}, {}],
	## Puszkarz od poziomu 21 (V.1, #964, ADR 0136): gwintówka z 4 żelaza i 1 drewna, w tym samym tempie co muszkiet
	## (18–22 na godzinę na V.1–V.5). Na końcu, więc przy braku żelaza bierze je ostatni. TYMCZASOWE.
	["gunsmith", 21, 1, {R.WOOD: 1}, {G.IRON: 4}, {G.RIFLE: 1}, {}],
	## Zielarnia (#470, ADR 0190, epoka III): zioła z 2 żywności i opatrunek z 2 lnu od pierwszego poziomu (11), po 8–12
	## na godzinę na III.1–III.5. Bez złota (ADR 0033). TYMCZASOWE.
	["herbalist", 1, 1, {R.FOOD: 2}, {}, {G.HERBS: 1}, {}],
	["herbalist", 1, 1, {}, {G.FLAX: 2}, {G.DRESSING: 1}, {}],
	## Epoka VI (#1087, ADR 0179): od poziomu 26 (VI.1) Puszkarz robi karabin z 4 żelaza i 1 drewna (23–27 na godzinę na
	## VI.1–VI.5), a Prochownia granat z żelaza i prochu (za prochem). Na końcu, więc przy braku żelaza biorą je ostatnie. TYMCZASOWE.
	["gunsmith", 26, 1, {R.WOOD: 1}, {G.IRON: 4}, {G.CARBINE: 1}, {}],
	## Prochownia (#616, #643, ADR 0183, epoka IV): proch z 1 węgla drzewnego i 2 saletr od pierwszego poziomu (16), 13–17
	## na godzinę na IV.1–IV.5, jak hakownica. Zjada 26–34 saletry na godzinę. Bez złota (ADR 0033). TYMCZASOWE.
	["powder_house", 1, 1, {}, {G.CHARCOAL: 1, G.SALTPETRE: 2}, {G.POWDER: 1}, {}],
	["powder_house", 26, 1, {}, {G.IRON: 1, G.POWDER: 1}, {G.GRENADE: 1}, {}],
	## Puszkarz od poziomu 21 (V.1, #965, ADR 0205): pistolet z 2 żelaza i 1 drewna, w tym samym tempie co muszkiet
	## (18–22 na godzinę na V.1–V.5). Na końcu, bo ułamki cykli w zapisie liczą się pozycją przepisu. TYMCZASOWE.
	["gunsmith", 21, 1, {R.WOOD: 1}, {G.IRON: 2}, {G.PISTOL: 1}, {}],
	## Rymarz od poziomu 26 (VI.1, #1091, ADR 0230): bęben z 2 skór i 2 drewna, w tempie siodła. TYMCZASOWE.
	["saddler", 26, 2, {R.WOOD: 2}, {G.LEATHER: 2}, {G.DRUM: 1}, {}],
]
## Numer kolejności RECIPES w zapisie. 1: od #643 saletra stoi przed prochem, a proch przed granatem.
const RECIPE_ORDER := 1
## Pozycje przepisów w zapisie sprzed RECIPE_ORDER 1: nowa pozycja → stara (saletra, proch, granat). Reszta bez zmian.
const OLD_RECIPE_SLOTS := {34: 45, 44: 34, 45: 44}
## Tempo poziomów 1–30 (narastająco) w procentach tempa poziomu 1. TYMCZASOWE; poziomy 6–10:
## decyzja właścicielki #262, poziomy 11–30 (epoki III–VI, ADR 0022, ADR 0060, ADR 0126, ADR 0182) dalej o 100 na poziom.
const LEVEL_PERCENT: Array[int] = [100, 150, 200, 275, 350, 425, 500, 575, 650, 750,
		850, 950, 1050, 1150, 1250, 1350, 1450, 1550, 1650, 1750, 1850, 1950, 2050, 2150, 2250,
		2350, 2450, 2550, 2650, 2750]
## Puste strzały w zbrojowni zmniejszają tempo strzelania wież i strzelców do tylu procent.
const NO_ARROWS_FIRE_PERCENT := 50
## Skupienie produkcji (#981, ADR 0147): każdy przepis ma wagę 0–FOCUS_MAX, domyślnie FOCUS_DEFAULT. Budynek dzieli
## swoją moc (tyle przepisów, ile ma czynnych, każdy w pełnym tempie) według wag, więc równe wagi dają dzisiejsze tempo,
## a cała waga na jednym przepisie daje mu tyle razy więcej, ile przepisów ma budynek.
const FOCUS_MAX := 4
const FOCUS_DEFAULT := 2


static func count() -> int:
	return NAMES.size()


static func capacity(_good: int) -> int:
	return ARMORY_CAPACITY


## Nazwa budynku, który produkuje towar `good` (pierwszy przepis z tym wyjściem), np. „Łukmistrz”.
static func producer_name(good: int) -> String:
	for row: Array in RECIPES:
		if (row[5] as Dictionary).has(good):
			return Lang.t(PRODUCER_NAMES[row[0]] as String)
	return ""


## Mnożnik wyjścia przepisu `recipe` przy wytwórcach `producers` (jak z Goods.producers): FOUNDRY_IRON_FACTOR dla
## Kopalni rudy, gdy w zamku stoi gotowa Odlewnia dział (#960), inaczej 1. Wejścia cyklu się nie zmieniają.
static func output_factor(recipe: int, producers: Dictionary) -> int:
	if RECIPES[recipe][0] == FOUNDRY_PRODUCER and producers.has(FOUNDRY_KEY):
		return FOUNDRY_IRON_FACTOR
	return 1


## Przepisy wytwórcy `producer` czynne w budynku na poziomie `level`, w kolejności RECIPES.
static func recipes_at(producer: String, level: int) -> Array[int]:
	var out: Array[int] = []
	for recipe in RECIPES.size():
		if RECIPES[recipe][0] == producer and level >= int(RECIPES[recipe][1]):
			out.append(recipe)
	return out


## Wszystkie przepisy wytwórcy `producer` (bez progu poziomu), w kolejności RECIPES.
static func recipes_of(producer: String) -> Array[int]:
	return recipes_at(producer, LEVEL_PERCENT.size())


## Czy wytwórca ma co najmniej dwa przepisy, czyli czy da się skupić jego produkcję (#981).
static func has_focus(producer: String) -> bool:
	return recipes_of(producer).size() >= 2


## Cykle na godzinę przepisu `recipe` w budynku na poziomie `level` przy wagach skupienia `focus` (indeks = przepis,
## #981): udział przepisu w mocy budynku to jego waga przez sumę wag czynnych przepisów budynku, a moc to tyle pełnych
## temp przepisu, ile przepisów jest czynnych. Pusta tablica wag albo budynek z jednym przepisem: tempo bez skupienia.
static func focused_cycles_per_hour(recipe: int, level: int, focus: Array[int]) -> int:
	var base := cycles_per_hour(recipe, level)
	if base <= 0 or focus.is_empty():
		return base
	var active := recipes_at(RECIPES[recipe][0] as String, level)
	if active.size() < 2:
		return base
	var total := 0
	for r in active:
		total += focus[r]
	if total <= 0:
		return 0
	@warning_ignore("integer_division")
	return base * active.size() * focus[recipe] / total


## Cykle na godzinę przepisu `recipe` w budynku na poziomie `level` (0, gdy poziom za niski).
static func cycles_per_hour(recipe: int, level: int) -> int:
	var row: Array = RECIPES[recipe]
	if level < int(row[1]):
		return 0
	@warning_ignore("integer_division")
	return int(row[2]) * LEVEL_PERCENT[clampi(level, 1, LEVEL_PERCENT.size()) - 1] / 100
