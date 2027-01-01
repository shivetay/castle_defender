class_name BuildConfig
extends RefCounted
## Koszty, czasy i wymagania budowy w jednym miejscu. Poziom 1 to postawienie budynku.
## Koszt to tablica ilości surowców w kolejności EconomyConfig.Res (drewno, kamień, żywność, złoto).
## Zmiana balansu budowy to zmiana tylko tego pliku.

const K := BuildingTypes.Kind
## Koszt poziomu 1 dla rodzajów z paska budowy. Wytwórcy (#90): koszt i czas tymczasowe,
## w skali Chaty drwala (notatka zostawia liczby balansowi).
const BASE_COST := {
	K.RAMPART: [10, 0, 10, 0],
	K.PALISADE: [20, 0, 5, 0],
	K.GATE: [60, 20, 20, 0],
	K.TOWER: [120, 40, 40, 0],
	K.LUMBER_HUT: [80, 0, 30, 0],
	K.HUNTER: [60, 0, 20, 0],
	K.TANNERY: [80, 20, 20, 0],
	K.LEATHERWORKER: [100, 20, 30, 0],
	K.POLEARM: [80, 20, 20, 0],
	K.BOWSTRING: [60, 0, 20, 0],
	K.BOWYER: [100, 0, 30, 0],
	K.FLETCHER: [80, 10, 20, 0],
	K.SADDLER: [90, 0, 30, 0],
	K.TAR_KILN: [60, 40, 10, 0],
	K.FLAX_FIELD: [30, 0, 20, 0],
	K.FISHER: [70, 0, 10, 0],
	K.STABLE: [100, 20, 40, 0],
	K.BARRACKS: [100, 20, 40, 0],
	K.WARBAND_HOUSE: [140, 30, 40, 0],
	K.ARCHERY_RANGE: [120, 10, 40, 0],
	K.KEEP: [150, 60, 40, 0],
	K.SCOUT_HOUSE: [120, 20, 40, 10],
	K.SEAL_HOUSE: [100, 40, 30, 0],
	## Magazyn: koszt tymczasowy, w skali Chaty drwala, bez żywności (sam nic nie produkuje).
	K.WAREHOUSE: [100, 40, 0, 0],
	## Pozostałe budynki MVP (#35): koszty tymczasowe, w skali Chaty drwala. Fosa to odcinek 1×1 jak wał.
	K.DRY_MOAT: [5, 0, 15, 0],
	K.MOUND: [60, 40, 40, 0],
	K.FARM: [60, 0, 20, 0],
	K.WELL: [40, 30, 10, 0],
	K.QUARRY: [100, 0, 30, 0],
	K.SIGNAL_TOWER: [100, 20, 30, 0],
	## Młyn (#388): koszt poziomu 1 z ustaleń #102 (tymczasowy); płaci się od poziomu 6 (start_level).
	K.MILL: [120, 60, 20, 0],
	## Węglarz i Kopalnia rudy (#462): koszt bazowy tymczasowy; płaci się od poziomu 11 (start_level), więc
	## III.1 to ×32: 2560/640/640 i 3200/1280/960.
	K.CHARCOAL_BURNER: [80, 20, 20, 0],
	K.ORE_MINE: [100, 40, 30, 0],
	## Kuźnia (#463): tymczasowy koszt bazowy, od poziomu 11, czyli III.1 = 3200/1920/960.
	K.FORGE: [100, 60, 30, 0],
	## Płatnerz (#464): tymczasowy koszt bazowy, od poziomu 11, czyli III.1 = 3520/2240/960.
	K.ARMORER: [110, 70, 30, 0],
	## Warsztat kuszniczy (#465): tymczasowy koszt bazowy, od poziomu 11, czyli III.1 = 3200/1920/960.
	K.CROSSBOW_WORKSHOP: [100, 60, 30, 0],
	## Fosa wodna (#446, ADR 0037): tymczasowy koszt bazowy, od poziomu 11, czyli III.1 = 320/640/480.
	K.WATER_MOAT: [10, 20, 15, 0],
	## Pomost strzelecki (#389, ADR 0043): koszt tymczasowy (decyzja właścicielki); płaci się ponad wał, który zastępuje.
	K.PLATFORM: [30, 0, 10, 0],
	## Baszta okrągła (#444): tymczasowy koszt bazowy, od poziomu 11, czyli III.1 = 4160/1920/1280.
	K.ROUND_TOWER: [130, 60, 40, 0],
	## Kapliczka (#391, ADR 0059): koszt tymczasowy (decyzja właścicielki); Kaplica II.1 = 510/340/85.
	K.CHAPEL: [60, 40, 10, 0],
	## Rusznikarnia (#620): tymczasowy koszt bazowy, od poziomu 16, czyli IV.1 = 11160/7440/2790.
	K.GUNSMITH: [120, 80, 30, 0],
	## Prochownia (#616, ADR 0077): TYMCZASOWY koszt bazowy jak Rusznikarnia, od poziomu 16, czyli IV.1 = 11160/7440/2790.
	K.POWDER_HOUSE: [120, 80, 30, 0],
	## Warsztat oblężniczy (#662, ADR 0089): koszt jak Koszary, TYMCZASOWY.
	K.SIEGE_WORKSHOP: [100, 20, 40, 0],
	## Poborca podatkowy (#372, ADR 0090): koszt jak Koszary, TYMCZASOWY; bez poziomów, więc płaci się raz.
	K.TAX_COLLECTOR: [100, 20, 40, 0],
	## Częstokół (#390, ADR 0092): koszt jak Palisada, TYMCZASOWY; płaci się od poziomu 6, czyli II.1 = 170/0/85.
	K.STAKES: [20, 0, 10, 0],
	## Powroźnik (#819, ADR 0101): koszt jak Cięciwiarz, TYMCZASOWY; płaci się od poziomu 6, czyli II.1 = 680/0/170.
	K.ROPEMAKER: [80, 0, 20, 0],
	## Odlewnia dział (#960, ADR 0130): TYMCZASOWY koszt bazowy jak Prochownia; płaci się od poziomu 21, czyli
	## V.1 = 28560/19040/7140, bez złota.
	K.FOUNDRY: [120, 80, 30, 0],
	## Bastion (#959, ADR 0139): TYMCZASOWY koszt bazowy Baszty okrągłej ×2 ([260, 120, 80, 0]) z drewnem przyciętym do 150,
	## żeby każdy poziom mieścił się w zamku z jednym Magazynem (ADR 0022); płaci się od poziomu 21, czyli
	## V.1 = 35700/28560/19040. Do tego 10 złota bazowo (decyzja właścicielki, #959), czyli V.1 = 2380 złota; złoto nie ma
	## limitu pojemności.
	K.BASTION: [150, 120, 80, 10],
	## Kopalnia złota (#1036, ADR 0148): TYMCZASOWY koszt bazowy w skali Kamieniołomu, więcej kamienia; do tego złoto
	## każdego poziomu (GOLD_LEVEL_GOLD).
	K.GOLD_MINE: [80, 60, 20, 0],
	## Odlewnia złota (#1038, ADR 0148): TYMCZASOWY koszt bazowy, drożej w drewnie (opał) i żywności niż Kopalnia; stoi od
	## poziomu 4 (×4), do tego złoto każdego poziomu (GOLD_LEVEL_GOLD).
	K.GOLD_FOUNDRY: [90, 60, 40, 0],
	## Kantor (#1040, ADR 0148): TYMCZASOWY koszt bazowy, więcej drewna (lada, skrzynie) i kamienia niż Odlewnia; stoi od
	## poziomu 10 (×25), do tego złoto każdego poziomu (GOLD_LEVEL_GOLD).
	K.EXCHANGE: [100, 80, 40, 0],
	# Fałszywe stanowisko (#448, ADR 0188): połowa kosztu i czasu Wieży, bez złota (TYMCZASOWE)
	K.DECOY_TOWER: [60, 20, 20, 0],
	## Zielarnia (#470, ADR 0190): TYMCZASOWY koszt bazowy, od poziomu 11, czyli III.1 = 2560/1280/640.
	K.HERBALIST: [80, 40, 20, 0],
	## Obrona epoki VI (#1085, ADR 0180): TYMCZASOWE koszty bazowe, płacone od poziomu 26 (×593). Drewno, kamień i żywność
	## najwyżej po 150, żeby każdy poziom mieścił się w zamku z jednym Magazynem (ADR 0022), jak Bastion.
	K.GLACIS: [10, 20, 5, 0],
	K.CASEMATE: [150, 150, 100, 12],
	K.REDOUBT: [130, 90, 60, 6],
	K.LUNETTE: [140, 110, 70, 8],
	# Saletrzarnia (#643, ADR 0183): trochę tańsza od Prochowni, bo proch potrzebuje obu. TYMCZASOWE
	K.SALTPETRE_WORKS: [100, 60, 30, 0],
	# Szpital (#642, ADR 0194): od poziomu 11, czyli III.1 = 3200/1920/1280. TYMCZASOWE
	K.HOSPITAL: [100, 60, 40, 0],
	# Śluza (#1273, ADR 0196): od poziomu 16, jedna na zamek. TYMCZASOWE
	K.SLUICE: [100, 120, 40, 0],
	# Barbakan (#615, ADR 0200): od poziomu 16, jeden na zamek; głównie kamień. TYMCZASOWE
	K.BARBICAN: [80, 150, 40, 0],
	# Rawelin (#1256, ADR 0207): od poziomu 21, dzieło przed kurtyną. TYMCZASOWE
	K.RAVELIN: [120, 100, 60, 6],
	# Droga kryta (#1257, ADR 0210): od poziomu 21, koszt kratki. TYMCZASOWE
	K.COVERED_WAY: [15, 20, 10, 0],
	# Sztab (#1086, ADR 0231): od poziomu 26, jeden na zamek. TYMCZASOWE
	K.HEADQUARTERS: [150, 140, 100, 12],
	# Magazyn kazamatowy (#1086, ADR 0233): od poziomu 26, jeden na zamek. TYMCZASOWE
	K.CASEMATE_STORE: [120, 150, 40, 6],
	# Karczma (#525, ADR 0242): od poziomu 1, jedna na zamek. TYMCZASOWE
	K.TAVERN: [80, 20, 40, 0],
}
## Czas poziomu 1 w sekundach.
const BASE_TIME_S := {
	K.RAMPART: 5, K.PALISADE: 10, K.GATE: 30, K.TOWER: 60, K.LUMBER_HUT: 45,
	K.HUNTER: 40, K.TANNERY: 50, K.LEATHERWORKER: 60, K.POLEARM: 50, K.BOWSTRING: 40, K.BOWYER: 60,
	K.FLETCHER: 50, K.SADDLER: 60, K.TAR_KILN: 45, K.FLAX_FIELD: 30, K.FISHER: 40,
	K.STABLE: 60, K.BARRACKS: 60, K.WARBAND_HOUSE: 75, K.ARCHERY_RANGE: 70,
	K.KEEP: 90, K.SCOUT_HOUSE: 70, K.SEAL_HOUSE: 60, K.WAREHOUSE: 45,
	K.DRY_MOAT: 5, K.MOUND: 60, K.FARM: 40, K.WELL: 30, K.QUARRY: 50, K.SIGNAL_TOWER: 50,
	K.MILL: 50, K.CHARCOAL_BURNER: 45, K.ORE_MINE: 50, K.FORGE: 55, K.ARMORER: 60,
	K.CROSSBOW_WORKSHOP: 55, K.WATER_MOAT: 10, K.PLATFORM: 20, K.ROUND_TOWER: 60,
	K.CHAPEL: 40, K.GUNSMITH: 65, K.POWDER_HOUSE: 65, K.SIEGE_WORKSHOP: 60,
	K.TAX_COLLECTOR: 60, K.STAKES: 10, K.ROPEMAKER: 40, K.FOUNDRY: 65, K.BASTION: 60, K.GOLD_MINE: 50,
	K.GOLD_FOUNDRY: 55, K.EXCHANGE: 60, K.DECOY_TOWER: 30, K.HERBALIST: 50,
	K.GLACIS: 10, K.CASEMATE: 70, K.REDOUBT: 50, K.LUNETTE: 60,
	K.SALTPETRE_WORKS: 45, K.HOSPITAL: 60, K.SLUICE: 60, K.BARBICAN: 60, K.RAVELIN: 50, K.COVERED_WAY: 10,
	K.HEADQUARTERS: 70, K.CASEMATE_STORE: 60, K.TAVERN: 45,
}
## Technologia, bez której budynku nie da się postawić (Drzewko technologiczne). Ulepszenia
## już postawionego budynku jej nie sprawdzają. Stajnia (#91) i Koszary (#119) nie mają technologii
## w drzewku, więc stoją od początku epoki I. Fosa sucha, Pole i spichlerz oraz Studnia (#35) też, a także
## Warsztat oblężniczy (#662, ADR 0089): każda machina ma własną technologię, Sztab (#1086, ADR 0231): wystarcza epoka VI,
## i Karczma (#525).
const REQUIRED_TECH := {
	K.HUNTER: "G18", K.TANNERY: "G19", K.LEATHERWORKER: "A38", K.POLEARM: "A39", K.BOWSTRING: "A40",
	K.BOWYER: "A41", K.FLETCHER: "A42", K.SADDLER: "A43", K.TAR_KILN: "G24",
	K.FLAX_FIELD: "G20", K.FISHER: "G21", K.WARBAND_HOUSE: "A45", K.ARCHERY_RANGE: "A44",
	K.SCOUT_HOUSE: "S1", K.SEAL_HOUSE: "O2",
	K.MOUND: "O1", K.QUARRY: "G4", K.SIGNAL_TOWER: "S2", K.MILL: "G5",
	K.CHARCOAL_BURNER: "G22", K.ORE_MINE: "G23", K.FORGE: "A48", K.ARMORER: "A49",
	K.CROSSBOW_WORKSHOP: "A8", K.WATER_MOAT: "O10", K.ROUND_TOWER: "O8", K.CHAPEL: "U1",
	K.GUNSMITH: "A55", K.POWDER_HOUSE: "G10", K.TAX_COLLECTOR: "G28", K.STAKES: "O4",
	K.ROPEMAKER: "G29", K.FOUNDRY: "G13", K.BASTION: "O14", K.GOLD_MINE: "G30",
	K.GOLD_FOUNDRY: "G31", K.EXCHANGE: "G33", K.DECOY_TOWER: "S6",
	K.HERBALIST: "U13",
	K.GLACIS: "O20", K.CASEMATE: "O21", K.REDOUBT: "O22", K.LUNETTE: "O22",
	K.SALTPETRE_WORKS: "G10", K.HOSPITAL: "U7", K.SLUICE: "O10", K.BARBICAN: "O12", K.RAVELIN: "O16",
	K.COVERED_WAY: "O16", K.CASEMATE_STORE: "G16",
}
## Kapliczka (#391, ADR 0059) staje się Kaplicą na poziomie 6, a ta przebudowa wymaga U3 Wiara (level_techs).
const CHAPEL_LEVEL_TECHS: Array[String] = ["U3"]
## Odlewnia złota staje się Mennicą na poziomie BuildingTypes.MINT_LEVEL (7, epoka III, #1039, ADR 0148), a ta przebudowa
## wymaga G32 Mennica (level_techs).
const MINT_LEVEL_TECHS: Array[String] = ["G32"]
## Kantor staje się Bankiem na poziomie BuildingTypes.BANK_LEVEL (13, epoka V, #1041, ADR 0148), a ta przebudowa wymaga
## G15 Bank i weksle (level_techs).
const BANK_LEVEL_TECHS: Array[String] = ["G15"]
## Epoka, od której budynek wchodzi do gry (#102, ADR 0011); bez wpisu epoka I. Budynek epoki II
## stawia się od razu na poziomie 1 tej epoki (narastająco 6), więc nie ma poziomów 1–5; budynek epoki III
## (#462) na poziomie 1 epoki III (narastająco 11), a budynek epoki IV (#620) na poziomie 16. Gracz widzi go
## jako „poziom 1/5, epoka III”. Budynek złota (ADR 0148) liczy poziomy po GOLD_LEVELS_PER_AGE: Odlewnia złota (#1038)
## z epoki II stoi od poziomu 4 (start_level), a Kantor (#1040) z epoki IV od poziomu 10.
const FIRST_AGE := {
	K.MILL: 1, K.CHARCOAL_BURNER: 2, K.ORE_MINE: 2, K.FORGE: 2, K.ARMORER: 2, K.CROSSBOW_WORKSHOP: 2,
	K.WATER_MOAT: 2, K.ROUND_TOWER: 2, K.GUNSMITH: 3, K.POWDER_HOUSE: 3, K.STAKES: 1, K.ROPEMAKER: 1,
	K.FOUNDRY: 4, K.BASTION: 4, K.GOLD_FOUNDRY: 1, K.EXCHANGE: 3, K.DECOY_TOWER: 2, K.HERBALIST: 2,
	K.GLACIS: 5, K.CASEMATE: 5, K.REDOUBT: 5, K.LUNETTE: 5,
	K.SALTPETRE_WORKS: 3, K.HOSPITAL: 2, K.SLUICE: 3, K.BARBICAN: 3, K.RAVELIN: 4,
	K.COVERED_WAY: 4, K.HEADQUARTERS: 5, K.CASEMATE_STORE: 5,
}
## Limit Bastionów (#959, ADR 0139): BASTION_LIMIT_FIRST przy Dworze V.1 i o jeden więcej na każdy kolejny poziom Dworu
## w epoce V (6 na V.5), a w epoce VI dalej tyle, co na V.5 (ADR 0182). Serwer sprawdza ten sam limit (`private.castle_buildings_problem`). TYMCZASOWE.
const BASTION_LIMIT_FIRST := 2
## Limit Fałszywych stanowisk na zamek od epoki III (#448, ADR 0188).
const DECOY_LIMIT := 2
## Limity obrony na poziomach Dworu epoki rodzaju (#959, #1085), indeks = poziom w epoce − 1; przed tą epoką 0, po niej
## ostatnia liczba. Kazamata jak Bastion, Reduta i Fort zewnętrzny 1, od VI.3 2, na VI.5 3, a Rawelin (#1256) tak samo w epoce V. Droga kryta (#1257)
## ma limit w kratkach, więc odcinek liczy się każdą swoją kratką (BuildQueue.check_build). Dwór gracza przeskakuje od razu
## na ostatni poziom epoki (ADR 0123), więc pośrednie liczby dotyczą zamków-botów. Fałszywe stanowisko (#448) ma stałe
## DECOY_LIMIT. TYMCZASOWE.
const DEFENSE_LIMITS := {
	K.BASTION: [BASTION_LIMIT_FIRST, 3, 4, 5, 6], K.CASEMATE: [2, 3, 4, 5, 6],
	K.REDOUBT: [1, 1, 2, 2, 3], K.LUNETTE: [1, 1, 2, 2, 3], K.RAVELIN: [1, 1, 2, 2, 3],
	K.COVERED_WAY: [6, 8, 10, 12, 14],
	K.DECOY_TOWER: [DECOY_LIMIT],
}
## Limit wytwórców (ADR 0150): 4 w każdej epoce Dworu, plus te same miejsca za złoto co w gospodarce. TYMCZASOWE.
const CRAFT_LIMIT: Array[int] = [4, 4, 4, 4, 4, 4]
## Limit liczby budynków na rodzaj w epokach Dworu I–VI (#1025, ADR 0145, ADR 0182), z placami budowy i ruinami. Rozbiórka zwalnia
## miejsce, a zamek, który ma ich więcej z czasów przed limitem, zostaje bez zmian, tylko nie postawi kolejnego.
## Serwer liczy ten sam limit (`private.building_count_limit`). TYMCZASOWE.
const COUNT_LIMITS := {
	K.LUMBER_HUT: [4, 6, 8, 10, 12, 14], K.FARM: [4, 6, 8, 10, 12, 14],
	K.QUARRY: [4, 6, 8, 10, 12, 14], K.FISHER: [4, 6, 8, 10, 12, 14],
	K.WAREHOUSE: [5, 6, 7, 8, 9, 10],
	# wytwórcy (ADR 0150): CRAFT_LIMIT w każdej epoce; Odlewnia dział stoi jedna na zamek (BuildingTypes.one_per_castle)
	K.HUNTER: CRAFT_LIMIT, K.TANNERY: CRAFT_LIMIT, K.LEATHERWORKER: CRAFT_LIMIT, K.POLEARM: CRAFT_LIMIT,
	K.BOWSTRING: CRAFT_LIMIT, K.ROPEMAKER: CRAFT_LIMIT, K.BOWYER: CRAFT_LIMIT, K.FLETCHER: CRAFT_LIMIT,
	K.SADDLER: CRAFT_LIMIT, K.TAR_KILN: CRAFT_LIMIT, K.CHARCOAL_BURNER: CRAFT_LIMIT, K.ORE_MINE: CRAFT_LIMIT,
	K.FORGE: CRAFT_LIMIT, K.ARMORER: CRAFT_LIMIT, K.CROSSBOW_WORKSHOP: CRAFT_LIMIT, K.GUNSMITH: CRAFT_LIMIT,
	K.POWDER_HOUSE: CRAFT_LIMIT, K.HERBALIST: CRAFT_LIMIT, K.SALTPETRE_WORKS: CRAFT_LIMIT,
}
## Miejsca ponad limit za złoto (#1025): najwyżej MAX_BUILDING_SLOTS na rodzaj, na stałe do końca sezonu, po cenach
## BUILDING_SLOT_GOLD (pierwsze, drugie). Zakup przyjmuje serwer (`castles.building_slots`). TYMCZASOWE.
const MAX_BUILDING_SLOTS := 4
## Cena kolejnego miejsca rośnie: pierwsze 300 zł, drugie 800, trzecie 1500, czwarte 2500 (decyzja właścicielki, #1025).
const BUILDING_SLOT_GOLD: Array[int] = [300, 800, 1500, 2500]
## Budynki złota (#1035, ADR 0148): GOLD_LEVELS_PER_AGE poziomów na epokę zamiast Ages.LEVELS_PER_AGE (epoka I poz. 1–3,
## II 4–6, III 7–9, IV 10–12, V 13–15, VI 16–18), a każdy poziom kosztuje też złoto: GOLD_LEVEL_GOLD to złoto poziomów 1–3 epoki I,
## a każda kolejna epoka ×GOLD_AGE_PERCENT / 100 (zaokrąglone w dół po każdej epoce). Kopalnia 10/20/30 zł w epoce I,
## 25/50/75 w epoce II; Odlewnia złota (#1038, od poziomu 4) 20/40/60 w skali epoki I, czyli 50/100/150 w epoce II,
## a jako Mennica (#1039, ten sam budynek od poziomu 7) 125/250/375 w epoce III i dalej ×2,5 na epokę. Kantor (#1040, od
## poziomu 10) 30/60/90 w skali epoki I, czyli 467/937/1405 w epoce IV, a jako Bank (#1041, od poziomu 13) 1167/2342/3512 w epoce V. Serwer liczy to samo (`private.build_cost`,
## `private.castle_buildings_problem`). TYMCZASOWE.
const GOLD_LEVELS_PER_AGE := 3
const GOLD_LEVEL_GOLD := {K.GOLD_MINE: [10, 20, 30], K.GOLD_FOUNDRY: [20, 40, 60], K.EXCHANGE: [30, 60, 90]}
const GOLD_AGE_PERCENT := 250
## Najwyższy poziom rodzaju (narastająco), gdy kończy się przed ostatnią epoką: Częstokół (#390, ADR 0092) tylko
## w epoce II, do poziomu 10. Bez wpisu budynek rośnie z Dworem do Ages.MAX_TOTAL_LEVEL.
const LAST_LEVEL := {K.STAKES: 10}
## Koszt poziomu w procentach kosztu poziomu 1, jedna ciągła krzywa przez wszystkie poziomy narastająco
## (#262, ADR 0009): epoka I ×1 … ×6, epoka II dalej ×8,5 … ×25, epoka III ×32 … ×76 (ADR 0022), epoka IV ×93 … ×198
## (ADR 0060), epoka V ×238 … ×494 (ADR 0126, +20% na poziom), epoka VI ×593 … ×1230 (ADR 0182, +20% na poziom), więc na
## żadnym przejściu epok nic nie tanieje. Poziomy 6–30 TYMCZASOWE (decyzje właścicielki #262, #104, #607, #956 i #1084).
const COST_PERCENT: Array[int] = [100, 150, 250, 400, 600, 850, 1150, 1500, 1950, 2500,
		3200, 4000, 5000, 6200, 7600,
		9300, 11300, 13700, 16500, 19800,
		23800, 28600, 34300, 41200, 49400,
		59300, 71200, 85400, 102500, 123000]
## Mnożnik czasu poziomu względem poziomu 1, ta sama ciągła krzywa (Wieża 5 = 60 s × 90 = 90 min,
## Wieża II.5 = 60 s × 420 = 7 h, Wieża III.5 = 60 s × 1350 = 22,5 h, Wieża IV.5 = 60 s × 3500 = 58 h,
## Wieża V.5 = 60 s × 8700 = 145 h, Wieża VI.5 = 60 s × 15000 = 250 h). Poziomy 6–30 TYMCZASOWE (decyzje właścicielki #262,
## #104, #607, #956 i #1084).
const TIME_MULT: Array[int] = [1, 3, 10, 30, 90, 130, 180, 240, 320, 420,
		550, 700, 880, 1100, 1350,
		1650, 2000, 2400, 2900, 3500,
		4200, 5050, 6050, 7250, 8700,
		9000, 10300, 11700, 13300, 15000]
## Umocnienia (wał, palisada, fosa, brama) od epoki II biorą mnożnik ostatniego poziomu poprzedniej epoki
## plus FORT_TIME_PERCENT przyrostu krzywej ponad ten poziom. Epoka II: 90 + (TIME_MULT − 90) / 2, czyli
## ×110, 135, 165, 205, 255; epoka III: 255 + (TIME_MULT − 420) / 2, czyli ×320, 395, 485, 595, 720
## (ADR 0022). Czas na przejściu nie spada i dalej rośnie z każdym poziomem. Epoka I bez zmian. Fosa wodna
## (#446) stoi od poziomu 11, więc III.1 to 10 s × 320. Pomost strzelecki (#389) i Częstokół (#390, II.1 to 10 s × 110)
## liczą czas jak umocnienia, tak samo Stok (#1085) i Droga kryta (#1257, V.1 to 10 s × 2145).
## TYMCZASOWE (decyzje właścicielki #262, PR #384, #104, #607, #956 i #1084). Epoka IV: 720 + (TIME_MULT − 1350) / 2, czyli
## ×870, 1045, 1245, 1495, 1795 (ADR 0060); epoka V: 1795 + (TIME_MULT − 3500) / 2, czyli ×2145, 2570, 3070, 3670,
## 4395 (ADR 0126); epoka VI: 4395 + (TIME_MULT − 8700) / 2, czyli ×4545, 5195, 5895, 6695, 7545 (ADR 0182).
const FORT_KINDS: Array[int] = [K.RAMPART, K.PALISADE, K.DRY_MOAT, K.GATE, K.WATER_MOAT, K.PLATFORM, K.STAKES, K.GLACIS,
		K.COVERED_WAY]
const FORT_TIME_PERCENT := 50

## Dwór (poziom zamku, ADR 0123): jeden poziom na epokę. Stoi od startu na poziomie 5 (ostatni poziom epoki I),
## a przebudowa na kolejną epokę podnosi go od razu o 5: na 10 (przejście I → II), 15 (II → III), 20 (III → IV)
## 25 (IV → V) i 30 (V → VI). Tabele są po poziomach narastająco jak u innych budynków, bo serwer liczy koszt i czas sumą poziomów
## między starym a nowym: poziomy w środku epoki są za darmo, a ostatni poziom epoki ma sumę dawnych pięciu poziomów tej
## epoki (decyzja właścicielki: koszt zsumowany), np. 10 = dawne 6–10. Przebudowa na epokę V (ADR 0126) kosztuje tyle,
## ile mieści gród z 5 Magazynami na IV.5 (1000 + 5 × 29500), bo suma dalszych poziomów (+20%) by się nie zmieściła, a na
## epokę VI (ADR 0182) tak samo z 5 Magazynami na V.5 (1000 + 5 × 74000).
## Każda przebudowa kosztuje też złoto: 20, 40, 60, 80 i 100 zł (#1424, ADR 0255).
## Czas przebudowy ma własną krzywą (#947, ADR 0145: +2 h na każdym przejściu): 10 h na epokę II, 26 h na III, 50 h na IV,
## 86 h na V i 140 h na VI. Liczby TYMCZASOWE (decyzje właścicielki #262, #104, #607, #947, #956, #1025 i #1084).
const MANOR_COST: Array = [
	[0, 0, 0, 0],
	[0, 0, 0, 0],
	[0, 0, 0, 0],
	[0, 0, 0, 0],
	[0, 0, 0, 0],
	[0, 0, 0, 0],
	[0, 0, 0, 0],
	[0, 0, 0, 0],
	[0, 0, 0, 0],
	[9000, 7600, 7600, 20],
	[0, 0, 0, 0],
	[0, 0, 0, 0],
	[0, 0, 0, 0],
	[0, 0, 0, 0],
	[27600, 22900, 22900, 40],
	[0, 0, 0, 0],
	[0, 0, 0, 0],
	[0, 0, 0, 0],
	[0, 0, 0, 0],
	[75500, 62200, 62200, 60],
	[0, 0, 0, 0],
	[0, 0, 0, 0],
	[0, 0, 0, 0],
	[0, 0, 0, 0],
	[148000, 122000, 122000, 80],
	[0, 0, 0, 0],
	[0, 0, 0, 0],
	[0, 0, 0, 0],
	[0, 0, 0, 0],
	[368000, 303000, 303000, 100],
]
const MANOR_TIME_S: Array[int] = [0, 0, 0, 0, 0,
		0, 0, 0, 0, 10 * 3600,
		0, 0, 0, 0, 26 * 3600,
		0, 0, 0, 0, 50 * 3600,
		0, 0, 0, 0, 86 * 3600,
		0, 0, 0, 0, 140 * 3600]

## Technologie, które skracają budowę, w punktach procentowych (ADR 0209): G9 Cechy rzemieślnicze (#1249) i G14
## Manufaktury (#1251). Sumują się ze sobą, a wynik mnoży się z perkiem Budowniczy i z Komesem (BuildQueue.time_ms).
const TECH_TIME_CUT: Dictionary[String, int] = {"G9": 10, "G14": 3}

## Nowy budynek postawiony od razu w późniejszej epoce (#664, #950) buduje się tyle, co poziom wejścia tej epoki
## razy NEW_BUILDING_TIME_PERCENT / 100, a nie sumę wszystkich poziomów od startu rodzaju (Wieża od IV.1: 55 h zamiast
## 127,6 h). Koszt dalej jest sumą (new_cost). Serwer liczy to samo (`private.new_building_ms`). TYMCZASOWE.
const NEW_BUILDING_TIME_PERCENT := 200

## Odcinki wału i palisady (#371): najdłuższy odcinek stawiany jednym zleceniem i dopłata w złocie
## za długość 1, 2, 3 (indeks = długość − 1). Materiały i czas liczą się ×długość. TYMCZASOWE.
const SEGMENT_MAX := 3
const SEGMENT_GOLD: Array[int] = [0, 1, 3]

## Kolejka budowy: jeden plac budowy, z U6 Drugi plac budowy (#1250, ADR 0216) dwa, a za nimi do 3 czekających zleceń.
const BUILDERS := 1
const MAX_BUILDERS := 2
const SECOND_SITE_TECH := "U6"
const MAX_WAITING := 3
## Dodatkowe miejsca czekające za złoto (#447, ADR 0042), od epoki I, na stałe: pierwsze za SLOT_GOLD_FIRST,
## każde kolejne o SLOT_GOLD_PERCENT procent poprzedniej ceny (w dół), czyli 100, 125, 156, 195 (razem 576).
## Serwer liczy te same ceny (`private.queue_slots_gold`). TYMCZASOWE.
const MAX_EXTRA_SLOTS := 4
const SLOT_GOLD_FIRST := 100
const SLOT_GOLD_PERCENT := 125


## Cena następnego miejsca kolejki, gdy gracz ma już `owned` dokupionych; -1 po limicie.
static func slot_price(owned: int) -> int:
	if owned < 0 or owned >= MAX_EXTRA_SLOTS:
		return -1
	var price := SLOT_GOLD_FIRST
	for i in owned:
		@warning_ignore("integer_division")
		price = price * SLOT_GOLD_PERCENT / 100
	return price


## Złoto wydane na `count` dokupionych miejsc kolejki (suma cen od pierwszego).
static func slots_gold_total(count: int) -> int:
	var total := 0
	for i in clampi(count, 0, MAX_EXTRA_SLOTS):
		total += slot_price(i)
	return total


## Koszt doprowadzenia budynku `kind` do poziomu `level` (z poziomu niższego o 1). Poziom liczy się
## narastająco przez epoki (Ages): 6 to poziom 1 epoki II.
static func cost(kind: int, level: int) -> Array[int]:
	var lv := clampi(level, 1, Ages.MAX_TOTAL_LEVEL)
	var out: Array[int] = []
	if kind == BuildingTypes.Kind.MANOR:
		out.assign(MANOR_COST[lv - 1])
		return out
	var base: Array = BASE_COST.get(kind, [0, 0, 0, 0])
	for amount: int in base:
		@warning_ignore("integer_division")
		out.append(amount * COST_PERCENT[lv - 1] / 100)
	out[EconomyConfig.Res.GOLD] += gold_level_cost(kind, lv)
	return out


## Czy `kind` to budynek złota (GOLD_LEVEL_GOLD): 3 poziomy na epokę i złoto za każdy poziom (ADR 0148).
static func is_gold_building(kind: int) -> bool:
	return GOLD_LEVEL_GOLD.has(kind)


## Złoto za poziom `level` budynku złota `kind`: złoto poziomu w epoce I ×GOLD_AGE_PERCENT / 100 za każdą kolejną
## epokę; 0 dla innych budynków i poziomów ponad ostatni (GOLD_LEVELS_PER_AGE × Ages.COUNT).
static func gold_level_cost(kind: int, level: int) -> int:
	if not is_gold_building(kind) or level < 1 or level > GOLD_LEVELS_PER_AGE * Ages.COUNT:
		return 0
	var gold := int((GOLD_LEVEL_GOLD[kind] as Array)[(level - 1) % GOLD_LEVELS_PER_AGE])
	for i in level_age(kind, level):
		@warning_ignore("integer_division")
		gold = gold * GOLD_AGE_PERCENT / 100
	return gold


## Epoka poziomu `level` budynku `kind` (0 = I): budynek złota liczy po GOLD_LEVELS_PER_AGE poziomów, reszta jak
## Ages.of_level. Plac budowy (poziom 0) to epoka I.
static func level_age(kind: int, level: int) -> int:
	if not is_gold_building(kind):
		return Ages.of_level(level)
	if level < 1:
		return 0
	@warning_ignore("integer_division")
	return clampi((level - 1) / GOLD_LEVELS_PER_AGE, 0, Ages.COUNT - 1)


## Poziom w obrębie epoki budynku `kind` (1–3 dla budynku złota, 1–5 dla reszty; 0 dla placu budowy).
static func level_local(kind: int, level: int) -> int:
	if not is_gold_building(kind):
		return Ages.local_level(level)
	if level < 1:
		return 0
	return level - level_age(kind, level) * GOLD_LEVELS_PER_AGE


## Czy budowa poziomu `level` przenosi budynek `kind` do nowej epoki (jak Ages.is_age_step, budynek złota po 3).
static func is_age_step(kind: int, level: int) -> bool:
	return level_age(kind, level) > 0 and level_local(kind, level) == 1


## Krótki poziom budynku `kind` do kolejki i list (jak Ages.short_level, np. „II.1” dla Kopalni złota na poziomie 4).
static func short_level(kind: int, level: int) -> String:
	if not is_gold_building(kind):
		return Ages.short_level(level)
	if level_age(kind, level) == 0:
		return str(maxi(level, 0))
	return "%s.%d" % [TechTree.AGE_NUMERALS[level_age(kind, level)], level_local(kind, level)]


## Stan poziomu na karcie budynku `kind` (jak Ages.level_status, budynek złota „poziom 1/3, epoka II”).
static func level_status(kind: int, level: int) -> String:
	if not is_gold_building(kind):
		return Ages.level_status(level)
	var text := Lang.t("poziom %d/%d") % [level_local(kind, level), GOLD_LEVELS_PER_AGE]
	if level_age(kind, level) > 0:
		text += Lang.t(", epoka %s") % TechTree.AGE_NUMERALS[level_age(kind, level)]
	return text


## Koszt odcinka wału albo palisady z `length` kratek (#371): koszt poziomu ×długość, a przy
## postawieniu (poziom startowy) także dopłata w złocie (SEGMENT_GOLD). Ulepszenie odcinka to suma kratek
## bez złota. Długość 1 to zwykły koszt.
static func segment_cost(kind: int, level: int, length: int) -> Array[int]:
	var n := clampi(length, 1, SEGMENT_MAX)
	var out := cost(kind, level)
	for res in out.size():
		out[res] *= n
	if level == start_level(kind):
		out[EconomyConfig.Res.GOLD] += SEGMENT_GOLD[n - 1]
	return out


## Skrócenie czasu budowy ze zbadanych technologii w procentach (TECH_TIME_CUT) i z G36
## Organizacja pracy (ResearchConfig.work_cut, ADR 0244), najwyżej 19. Serwer liczy tak samo
## (`private.build_time_cut`).
static func time_cut(research: Research) -> int:
	var cut := ResearchConfig.work_cut(research)
	for code: String in TECH_TIME_CUT:
		if research != null and research.is_done(code):
			cut += TECH_TIME_CUT[code]
	return cut


## Ile budów trwa naraz ze zbadanymi technologiami. Serwer liczy tak samo (`private.builders`).
static func builders(research: Research) -> int:
	return MAX_BUILDERS if research != null and research.is_done(SECOND_SITE_TECH) else BUILDERS


## Czas budowy poziomu `level` (narastająco) w milisekundach.
static func time_ms(kind: int, level: int) -> int:
	var lv := clampi(level, 1, Ages.MAX_TOTAL_LEVEL)
	if kind == BuildingTypes.Kind.MANOR:
		return MANOR_TIME_S[lv - 1] * 1000
	return int(BASE_TIME_S.get(kind, 0)) * time_mult(kind, lv) * 1000


## Poziom, na który ulepszenie podnosi budynek `kind` z poziomu `level`: o 1, a Dwór (ADR 0123) od razu na ostatni
## poziom następnej epoki (5 → 10 → 15 → 20 → 25 → 30).
static func next_level(kind: int, level: int) -> int:
	if kind == BuildingTypes.Kind.MANOR:
		return mini(Ages.age_end(level) + Ages.LEVELS_PER_AGE, Ages.MAX_TOTAL_LEVEL)
	return level + 1


## Mnożnik czasu poziomu `level` (narastająco) względem poziomu 1. Umocnienia od epoki II: mnożnik
## umocnienia z ostatniego poziomu poprzedniej epoki plus połowa przyrostu krzywej ponad ten poziom
## (FORT_KINDS, FORT_TIME_PERCENT).
static func time_mult(kind: int, level: int) -> int:
	var lv := clampi(level, 1, Ages.MAX_TOTAL_LEVEL)
	var mult := TIME_MULT[lv - 1]
	var age := Ages.of_level(lv)
	if FORT_KINDS.has(kind) and age > 0:
		var top_level := age * Ages.LEVELS_PER_AGE
		@warning_ignore("integer_division")
		mult = time_mult(kind, top_level) + (mult - TIME_MULT[top_level - 1]) * FORT_TIME_PERCENT / 100
	return mult


## Najniższy poziom, na który stawia się nowy budynek `kind` (narastająco): 1, a dla budynku epoki II 6
## (FIRST_AGE, ADR 0011). Gracz może postawić go też od wyższej epoki (age_start_level, ADR 0064). Serwer
## liczy koszt i czas budowy od tego samego poziomu. Budynek złota (ADR 0148) od pierwszego ze swoich
## GOLD_LEVELS_PER_AGE poziomów epoki rodzaju (Odlewnia złota z epoki II: 4).
static func start_level(kind: int) -> int:
	if is_gold_building(kind):
		return GOLD_LEVELS_PER_AGE * int(FIRST_AGE.get(kind, 0)) + 1
	return Ages.total_level(int(FIRST_AGE.get(kind, 0)), 1)


## Poziom startowy nowego budynku `kind` postawionego od epoki `age` (#664, ADR 0064): pierwszy poziom tej
## epoki (1, 6, 11, 16, 21, 26), ale nie niżej niż start rodzaju (start_level). Budynek bez poziomów stoi zawsze
## na start_level.
static func age_start_level(kind: int, age: int) -> int:
	if not BuildingTypes.has_levels(kind) or is_gold_building(kind):
		return start_level(kind)
	return maxi(start_level(kind), Ages.total_level(clampi(age, 0, Ages.COUNT - 1), 1))


## Epoki, od których gracz może postawić nowy budynek `kind` przy Dworze `manor_level` i badaniach
## `research` (#664, ADR 0064): od epoki rodzaju (FIRST_AGE) do epoki Dworu (najwyżej epoki LAST_LEVEL), bez epok, dla których brakuje
## technologii poziomów od startu rodzaju do pierwszego poziomu epoki (level_techs, np. U3 dla Kaplicy).
## Budynek bez poziomów i budynek złota (ADR 0148, rośnie od poziomu 1 po 3 na epokę) mają tylko epokę rodzaju.
## Pusta: budynek jeszcze nie wchodzi do gry. `ruler`: wiking stawia mur dopiero od epoki III (Rulers.forbids).
static func build_ages(kind: int, manor_level: int, research: Research, ruler: String = "") -> Array[int]:
	var first := int(FIRST_AGE.get(kind, 0))
	var top := Ages.of_level(clampi(manor_level, 1, int(LAST_LEVEL.get(kind, Ages.MAX_TOTAL_LEVEL))))
	var out: Array[int] = []
	if not BuildingTypes.has_levels(kind) or is_gold_building(kind):
		if first <= top:
			out.append(first)
		return out
	for age in range(first, top + 1):
		var level := age_start_level(kind, age)
		if new_techs_done(kind, level, research) and not Rulers.forbids(ruler, kind, level):
			out.append(age)
	return out


## Czy `research` ma technologie wszystkich poziomów nowego budynku `kind` od start_level do `level`
## (level_techs). Bez technologii poziomów zawsze true.
static func new_techs_done(kind: int, level: int, research: Research) -> bool:
	for lv in range(start_level(kind), level + 1):
		for code in level_techs(kind, lv):
			if research == null or not research.is_done(code):
				return false
	return true


## Koszt nowego budynku `kind` postawionego od razu na poziomie `level` (#664, ADR 0064): suma kosztów
## poziomów od start_level do `level`, płacona jednym zleceniem. Odcinek wału albo palisady z `length`
## kratek (#371): suma ×długość plus dopłata w złocie (SEGMENT_GOLD).
static func new_cost(kind: int, level: int, length: int = 1) -> Array[int]:
	var out: Array[int] = [0, 0, 0, 0]
	for lv in range(start_level(kind), maxi(level, start_level(kind)) + 1):
		var c := cost(kind, lv)
		for res in c.size():
			out[res] += c[res]
	var n := clampi(length, 1, SEGMENT_MAX)
	for res in out.size():
		out[res] *= n
	out[EconomyConfig.Res.GOLD] += SEGMENT_GOLD[n - 1]
	return out


## Czas budowy nowego budynku `kind` od razu na poziomie `level` (ms): czas samego poziomu wejścia
## ×NEW_BUILDING_TIME_PERCENT / 100 (#950), a na start_level czas tego poziomu jak dotąd.
static func new_time_ms(kind: int, level: int) -> int:
	var lv := maxi(level, start_level(kind))
	if lv == start_level(kind):
		return time_ms(kind, lv)
	@warning_ignore("integer_division")
	return time_ms(kind, lv) * NEW_BUILDING_TIME_PERCENT / 100


## Najwyższy poziom budynku `kind` przy Dworze na poziomie `manor_level` (oba narastająco). Budynek
## nie może przerosnąć zamku, więc do kolejnej epoki wchodzi dopiero po przebudowie Dworu i ze swojego
## poziomu 5 tej epoki. Sam Dwór rośnie do końca ostatniej otwartej epoki (Ages.MAX_OPEN_LEVEL, epoka VI jeszcze
## zamknięta). Rodzaj z LAST_LEVEL (Częstokół) nie rośnie ponad swój ostatni poziom. Budynek złota (ADR 0148) rośnie
## do ostatniego ze swoich GOLD_LEVELS_PER_AGE poziomów epoki Dworu (3 w epoce I, 6 w II … 18 w VI). Rodzaj bez poziomów
## stoi zawsze na start_level, więc Fałszywe stanowisko (poziom 11) czeka na Dwór epoki III.
static func max_level(kind: int, manor_level: int) -> int:
	if kind == BuildingTypes.Kind.MANOR:
		return Ages.MAX_OPEN_LEVEL
	if not BuildingTypes.has_levels(kind):
		return mini(start_level(kind), maxi(1, manor_level))
	if is_gold_building(kind):
		return GOLD_LEVELS_PER_AGE * (Ages.of_level(clampi(manor_level, 1, Ages.MAX_TOTAL_LEVEL)) + 1)
	return clampi(manor_level, 1, int(LAST_LEVEL.get(kind, Ages.MAX_TOTAL_LEVEL)))


## Ile budynków rodzaju `kind` (z placami budowy i ruinami) może stać przy Dworze na poziomie `manor_level`, albo -1 bez
## limitu. Bastion (#959), Fałszywe stanowisko (#448) i obrona epoki VI (#1085): DEFENSE_LIMITS dla poziomu Dworu w epoce rodzaju, wcześniej 0.
## Budynki produkcji, Magazyn (#1025, ADR 0145) i wytwórcy (ADR 0150): COUNT_LIMITS dla epoki Dworu plus `slots` miejsc
## kupionych za złoto.
static func count_limit(kind: int, manor_level: int, slots: int = 0) -> int:
	if COUNT_LIMITS.has(kind):
		var limits: Array = COUNT_LIMITS[kind]
		return int(limits[Ages.of_level(manor_level)]) + clampi(slots, 0, MAX_BUILDING_SLOTS)
	if not DEFENSE_LIMITS.has(kind):
		return -1
	if Ages.of_level(manor_level) < int(FIRST_AGE[kind]):
		return 0
	var steps: Array = DEFENSE_LIMITS[kind]
	return int(steps[mini(manor_level - Ages.total_level(int(FIRST_AGE[kind]), 1), steps.size() - 1)])


## Czy rodzaj `kind` ma limit z epoki Dworu, ponad który można dokupić miejsca za złoto (#1025).
static func has_building_slots(kind: int) -> bool:
	return COUNT_LIMITS.has(kind)


## Cena kolejnego miejsca ponad limit rodzaju, gdy kupiono już `bought` (#1025); -1 po MAX_BUILDING_SLOTS.
static func building_slot_price(bought: int) -> int:
	if bought < 0 or bought >= MAX_BUILDING_SLOTS:
		return -1
	return BUILDING_SLOT_GOLD[bought]


## Technologie wymagane do zbudowania poziomu `level` już stojącego budynku: przebudowa Dworu na nową
## epokę (technologie kluczowe przejścia, Ages.TRANSITION_TECHS) i przebudowa Kapliczki na Kaplicę
## (poziom 6, U3 Wiara, #391), a także Odlewni złota na Mennicę (poziom 7, G32 Mennica, #1039)
## i Kantoru na Bank (poziom 13, G15 Bank i weksle, #1041). Serwer (`private.locked_new_building`) jest surowszy: G32 sprawdza
## przy każdym nowym poziomie Odlewni ≥ 7, a nie tylko przy 7. To równoważne, bo badań się nie traci, a poziom 8+ powstaje
## tylko przebudową stojącej Mennicy (poziom 7 był już sprawdzony). Szerszy warunek na serwerze domyka tylko zapis spoza gry
## (zamek wstawiony od razu z Mennicą 8+ bez G32). Tak samo serwer sprawdza G15 przy każdym nowym poziomie Kantoru ≥ 13
## (Bank 14+ bez G15 tylko spoza gry).
static func level_techs(kind: int, level: int) -> Array[String]:
	# Dwór rośnie tylko przebudową na nową epokę (ADR 0123), więc każdy jego poziom ponad epoką I to przejście
	if kind == BuildingTypes.Kind.MANOR and Ages.of_level(level) > 0:
		return Ages.transition_techs(Ages.of_level(level) - 1)
	if kind == BuildingTypes.Kind.CHAPEL and level == Ages.total_level(1, 1):
		return CHAPEL_LEVEL_TECHS.duplicate()
	if kind == BuildingTypes.Kind.GOLD_FOUNDRY and level == BuildingTypes.MINT_LEVEL:
		return MINT_LEVEL_TECHS.duplicate()
	if kind == BuildingTypes.Kind.EXCHANGE and level == BuildingTypes.BANK_LEVEL:
		return BANK_LEVEL_TECHS.duplicate()
	var none: Array[String] = []
	return none


## Kod technologii wymaganej do postawienia budynku albo pusty napis.
static func required_tech(kind: int) -> String:
	return REQUIRED_TECH.get(kind, "")


## Czy przy stanie badań `research` wolno postawić budynek `kind` (bez badań: tylko budynki
## bez wymagań).
static func is_unlocked(kind: int, research: Research) -> bool:
	var tech := required_tech(kind)
	return tech.is_empty() or (research != null and research.is_done(tech))
