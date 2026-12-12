class_name ResearchConfig
extends RefCounted
## Koszty i czasy badań w jednym miejscu. Koszt to tablica ilości surowców w kolejności
## EconomyConfig.Res (drewno, kamień, żywność, złoto). Zmiana balansu badań to zmiana tylko tego pliku
## i tabeli serwera (`private.research_tech`, test_research_tree_cost pilnuje zgodności).
##
## Koszt i czas technologii zależą od epoki, miejsca w drzewku i gałęzi (#954, ADR 0125):
## d = najdłuższy łańcuch wymagań w tej samej epoce (wymaganie z wcześniejszej epoki liczy się jako 1), najwyżej 3;
## n = liczba wszystkich technologii po drodze (przechodnio), najwyżej 10. Suma kosztu = suma epoki ×
## (100 + 30·d + 10·n) / 100, czas = czas epoki × (100 + 40·d + 15·n) / 100, kluczowa ★ ×1,5, TechTree.COST_FACTOR
## (S14) ×3. Skład surowców według gałęzi. Doktryny (TechTree.DOCTRINES) mają wspólny koszt epoki (BASE_COST)
## i ×1,6 za każdą wcześniej rozpoczętą doktrynę tej samej epoki, bo serwer nie wie, która doktryna opłaciła
## który krok. Liczby są TYMCZASOWE (balans).

## Koszt doktryny epoki (indeks = epoka, 0 = I); jej suma to też suma epoki we wzorze drzewka. TYMCZASOWE.
const BASE_COST: Array = [
	[100, 50, 50, 0],
	[400, 300, 200, 0],
	[1600, 1200, 800, 0],
	[6400, 4800, 3200, 0],
	[25600, 19200, 12800, 0],
]
## Czas technologii bez wymagań w sekundach (epoka III: 2 h, #442; IV: 4 h, ADR 0060; V: 5 h, ADR 0126). TYMCZASOWE.
const BASE_TIME_S: Array[int] = [60, 30 * 60, 2 * 60 * 60, 4 * 60 * 60, 5 * 60 * 60]
## Wzrost kosztu doktryny na każdą wcześniej rozpoczętą doktrynę tej samej epoki, w procentach (×1,6).
const COST_STEP_PERCENT := 160
## Punkty procentowe kosztu i czasu za każdy krok głębokości d i za każde wymaganie po drodze n (ADR 0125).
const DEPTH_COST_PERCENT := 30
const REQS_COST_PERCENT := 10
const DEPTH_TIME_PERCENT := 40
const REQS_TIME_PERCENT := 15
const MAX_DEPTH := 3
const MAX_REQS := 10
## Mnożnik technologii kluczowej ★ w procentach.
const KEY_PERCENT := 150
## Udział surowców w koszcie według gałęzi (indeks = TechTree.Branch), w procentach. W epoce I złoto
## przechodzi na żywność, bo złota na start prawie nie ma.
const BRANCH_SHARE: Array = [
	[45, 15, 30, 10],
	[30, 50, 15, 5],
	[50, 25, 25, 0],
	[20, 15, 50, 15],
	[25, 15, 30, 30],
]
## Koszt zaokrąglony w dół do wielokrotności.
const COST_ROUND := 5
## Dopłata w złocie do technologii łańcucha złota (#1035, ADR 0148) ponad koszt z drzewka, indeks = epoka technologii
## (0 = I). Doliczana także w epoce I, w której udział złota z BRANCH_SHARE przechodzi na żywność. Serwer ma ją
## w tabeli `private.research_tech` (test_research_tree_cost). TYMCZASOWE.
const GOLD_TECH_SURCHARGE: Array[int] = [20, 50, 100, 200, 400]
## Technologie łańcucha złota z dopłatą (ADR 0148): G30 Kopalnia złota, G31 Złotnictwo (#1038), G32 Mennica (#1039), G33 Bankowość
## (#1040) i G15 Bank i weksle (#1041).
const GOLD_TECHS: Array[String] = ["G30", "G31", "G32", "G33", "G15"]
## Jedno badanie naraz (drugie miejsce da U10 Kwatermistrzostwo w epoce V).
const RESEARCHERS := 1
## Kolejka badań (#527, ADR 0102), osobna od kolejki budowy: za trwającym badaniem czeka FREE_WAITING miejsc,
## a gracz dokupuje za złoto najwyżej MAX_EXTRA_SLOTS kolejnych, po cenach miejsc budowy
## (BuildConfig.slot_price: 100, 125, 156, 195). Serwer liczy te same ceny (`private.queue_slots_gold`). TYMCZASOWE.
const FREE_WAITING := 1
const MAX_EXTRA_SLOTS := 4


## Cena następnego miejsca kolejki badań, gdy gracz ma już `owned` dokupionych; -1 po limicie.
static func slot_price(owned: int) -> int:
	return BuildConfig.slot_price(owned) if owned < MAX_EXTRA_SLOTS else -1

## Budynek badań gałęzi (#165, notatka Drzewko technologiczne): [od epoki, budynek] w kolejności epok,
## indeks = TechTree.Branch. Technologię bada budynek ostatniego wpisu, który obejmuje jej epokę;
## budynek główny to Dwór. Z notatki: Atak — budynek główny, od epoki I Koszary, od V Arsenał;
## Obrona — budynek główny; Gospodarka — budynek główny, od III Targ; Użyteczne — budynek główny,
## od II Kaplica, od IV Szpital; Specjalne — Wieża sygnałowa, od II Dom zwiadowców (Chata tropicieli), od VI Sztab.
## Arsenału, Targu, Kaplicy, Szpitala i Sztabu jeszcze nie ma w grze, więc ich wpisy dojdą razem
## z nimi; do tego czasu bada je poprzedni budynek z listy albo Dwór. Wieża sygnałowa (#35) bada
## Specjalne od epoki I. Budynek nie bada technologii, która go odblokowuje (research_building pomija
## taki budynek): S2 bada Dwór. Chata tropicieli (#28) stoi od S1, więc S3 bada ona sama i po nim
## staje się Domem zwiadowców.
const BRANCH_BUILDINGS: Array = [
	[[0, BuildingTypes.Kind.BARRACKS]],
	[[0, BuildingTypes.Kind.MANOR]],
	[[0, BuildingTypes.Kind.MANOR]],
	[[0, BuildingTypes.Kind.MANOR]],
	[[0, BuildingTypes.Kind.SIGNAL_TOWER], [1, BuildingTypes.Kind.SCOUT_HOUSE]],
]


## Koszt doktryny epoki `tech_age`: `step` to liczba poziomów doktryn tej epoki opłaconych wcześniej.
static func doctrine_cost(tech_age: int, step: int) -> Array[int]:
	var out: Array[int] = []
	out.assign(BASE_COST[clampi(tech_age, 0, BASE_COST.size() - 1)])
	for i in maxi(0, step):
		for res in out.size():
			@warning_ignore("integer_division")
			out[res] = out[res] * COST_STEP_PERCENT / 100
	return out


## Koszt technologii `code` z drzewka (bez kroku doktryn): suma epoki razy mnożnik miejsca w drzewku,
## w składzie gałęzi, plus dopłata w złocie technologii złota (gold_surcharge). Dla doktryny to doctrine_cost
## epoki z krokiem 0.
static func tech_cost(code: String) -> Array[int]:
	var a := clampi(TechTree.age(code), 0, BASE_COST.size() - 1)
	if TechTree.is_doctrine(code):
		return doctrine_cost(a, 0)
	var total := 0
	for x: int in BASE_COST[a]:
		total += x
	@warning_ignore("integer_division")
	total = total * _percent(code, DEPTH_COST_PERCENT, REQS_COST_PERCENT) / 100
	var share: Array[int] = []
	share.assign(BRANCH_SHARE[clampi(TechTree.branch(code), 0, BRANCH_SHARE.size() - 1)])
	if a == 0:
		share[EconomyConfig.Res.FOOD] += share[EconomyConfig.Res.GOLD]
		share[EconomyConfig.Res.GOLD] = 0
	var out: Array[int] = []
	for res in share.size():
		@warning_ignore("integer_division")
		out.append(total * share[res] / 100 / COST_ROUND * COST_ROUND)
	out[EconomyConfig.Res.GOLD] += gold_surcharge(code)
	return out


## Dopłata w złocie technologii `code` (GOLD_TECH_SURCHARGE jej epoki); 0 poza łańcuchem złota (GOLD_TECHS).
static func gold_surcharge(code: String) -> int:
	if not GOLD_TECHS.has(code):
		return 0
	return GOLD_TECH_SURCHARGE[clampi(TechTree.age(code), 0, GOLD_TECH_SURCHARGE.size() - 1)]


## Czas technologii `code` w milisekundach: czas epoki razy mnożnik miejsca w drzewku.
static func tech_time_ms(code: String) -> int:
	var s: int = BASE_TIME_S[clampi(TechTree.age(code), 0, BASE_TIME_S.size() - 1)]
	@warning_ignore("integer_division")
	return s * _percent(code, DEPTH_TIME_PERCENT, REQS_TIME_PERCENT) / 100 * 1000


## Mnożnik w procentach: 100 + per_depth·d + per_req·n, potem ★ i TechTree.COST_FACTOR.
static func _percent(code: String, per_depth: int, per_req: int) -> int:
	var p := 100 + per_depth * mini(depth(code), MAX_DEPTH) + per_req * mini(reqs_count(code), MAX_REQS)
	if TechTree.is_key(code):
		@warning_ignore("integer_division")
		p = p * KEY_PERCENT / 100
	return p * TechTree.cost_factor(code)


static var _depth: Dictionary = {}


## Najdłuższy łańcuch wymagań technologii `code` w jej epoce; wymaganie z wcześniejszej epoki liczy się jako 1.
static func depth(code: String) -> int:
	if _depth.has(code):
		return int(_depth[code])
	var d := 0
	for req in TechTree.requires(code):
		if not TechTree.has(req):
			continue
		d = maxi(d, depth(req) + 1 if TechTree.age(req) == TechTree.age(code) else 1)
	_depth[code] = d
	return d


## Liczba wszystkich technologii, które trzeba zbadać przed `code` (przechodnio, także z wcześniejszych epok).
static func reqs_count(code: String) -> int:
	var seen: Dictionary = {}
	var todo: Array[String] = TechTree.requires(code)
	while not todo.is_empty():
		var c: String = todo.pop_back()
		if seen.has(c) or not TechTree.has(c):
			continue
		seen[c] = true
		todo.append_array(TechTree.requires(c))
	return seen.size()


## Budynek, w którym bada się technologię `code`: ostatni budynek jej gałęzi dostępny w jej epoce,
## z pominięciem budynku, który ta technologia dopiero odblokowuje; bez takiego Dwór.
static func research_building(code: String) -> int:
	var list: Array = BRANCH_BUILDINGS[TechTree.branch(code)]
	for i in range(list.size() - 1, -1, -1):
		var e: Array = list[i]
		var kind := int(e[1])
		if int(e[0]) <= TechTree.age(code) and BuildConfig.required_tech(kind) != code:
			return kind
	return BuildingTypes.Kind.MANOR
