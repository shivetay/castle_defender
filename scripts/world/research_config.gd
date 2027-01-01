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
	[102400, 76800, 51200, 0],
]
## Czas technologii bez wymagań w sekundach (epoka III: 2 h, #442; IV: 4 h, ADR 0060; V: 5 h, ADR 0126; VI: 6 h,
## ADR 0182). TYMCZASOWE.
const BASE_TIME_S: Array[int] = [60, 30 * 60, 2 * 60 * 60, 4 * 60 * 60, 5 * 60 * 60, 6 * 60 * 60]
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
## Udział drewna, kamienia i żywności w koszcie według gałęzi (indeks = TechTree.Branch), w procentach. Złota zwykłe
## technologie nie kosztują w żadnej epoce (ADR 0175).
const BRANCH_SHARE: Array = [
	[45, 15, 40],
	[30, 50, 20],
	[50, 25, 25],
	[20, 15, 65],
	[25, 15, 60],
]
## Koszt zaokrąglony w dół do wielokrotności.
const COST_ROUND := 5
## Złoto technologii wymaganej do przejścia do następnej epoki (Ages.TRANSITION_TECHS) według epoki technologii I–V
## (ADR 0175, ADR 0182, ADR 0255). Serwer ma je w tabeli `private.research_tech`. TYMCZASOWE.
const GATE_GOLD: Array[int] = [0, 10, 20, 30, 20]
## Ceny sprzed ADR 0255: tyle zapłacono za badanie, które czeka w kolejce bez zapisanej ceny (Research.queue_gold).
const OLD_GATE_GOLD: Array[int] = [0, 5, 10, 15, 20]
## Jedno badanie naraz, z U10 Kwatermistrzostwo (#1253, ADR 0218) dwa.
const RESEARCHERS := 1
const MAX_RESEARCHERS := 2
const SECOND_RESEARCH_TECH := "U10"
## G36 Organizacja pracy (ADR 0244): tyle punktów procentowych krócej trwają budowa (BuildConfig.time_cut) i badania
## (Research.time_of) za każdy poziom. Serwer: `private.work_cut`. TYMCZASOWE.
const WORK_TECH := "G36"
const WORK_CUT_PER_LEVEL := 1
## Kolejka badań (#527, ADR 0102), osobna od kolejki budowy: za trwającymi badaniami czeka FREE_WAITING miejsc,
## a gracz dokupuje za złoto najwyżej MAX_EXTRA_SLOTS kolejnych, po cenach miejsc budowy
## (BuildConfig.slot_price: 100, 125, 156, 195). Serwer liczy te same ceny (`private.queue_slots_gold`). TYMCZASOWE.
const FREE_WAITING := 1
const MAX_EXTRA_SLOTS := 4


## Cena następnego miejsca kolejki badań, gdy gracz ma już `owned` dokupionych; -1 po limicie.
static func slot_price(owned: int) -> int:
	return BuildConfig.slot_price(owned) if owned < MAX_EXTRA_SLOTS else -1

## Budynek badań gałęzi (#165, notatka Drzewko technologiczne): [od epoki, budynek] w kolejności epok,
## indeks = TechTree.Branch. Technologię bada budynek ostatniego wpisu, który obejmuje jej epokę;
## budynek główny to Dwór. Z notatki: Atak — budynek główny, od epoki I Koszary (Arsenału nie będzie, ADR 0213);
## Obrona — budynek główny; Gospodarka — budynek główny, od III Targ; Użyteczne — budynek główny,
## od II Kaplica, od IV Szpital; Specjalne — Wieża sygnałowa, od II Dom zwiadowców (Chata tropicieli), od VI Sztab.
## Szpital bada Użyteczne od epoki IV (#617, ADR 0199), a Sztab Specjalne epoki VI (#1086, ADR 0231). Gospodarkę wszystkich
## epok bada Dwór, bo wpisu Targu jeszcze nie ma. Kaplica już stoi, ale jej
## wpisu jeszcze nie ma, więc Użyteczne epok II i III bada Dwór. Wieża sygnałowa (#35) bada
## Specjalne od epoki I. Budynek nie bada technologii, która go odblokowuje (research_building pomija
## taki budynek): S2 bada Dwór. Chata tropicieli (#28) stoi od S1, więc S3 bada ona sama i po nim
## staje się Domem zwiadowców.
const BRANCH_BUILDINGS: Array = [
	[[0, BuildingTypes.Kind.BARRACKS]],
	[[0, BuildingTypes.Kind.MANOR]],
	[[0, BuildingTypes.Kind.MANOR]],
	[[0, BuildingTypes.Kind.MANOR], [3, BuildingTypes.Kind.HOSPITAL]],
	[[0, BuildingTypes.Kind.SIGNAL_TOWER], [1, BuildingTypes.Kind.SCOUT_HOUSE],
			[5, BuildingTypes.Kind.HEADQUARTERS]],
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
## w składzie gałęzi, plus złoto technologii przejścia (gate_gold). Dla doktryny to doctrine_cost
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
	var out: Array[int] = []
	for share: int in BRANCH_SHARE[clampi(TechTree.branch(code), 0, BRANCH_SHARE.size() - 1)]:
		@warning_ignore("integer_division")
		out.append(total * share / 100 / COST_ROUND * COST_ROUND)
	out.append(gate_gold(code))
	return out


## Koszt poziomu `level` technologii z TechTree.AGE_LEVELED (ADR 0244): suma epoki tego poziomu w składzie gałęzi, bez
## złota i bez dopłat za miejsce w drzewku. Serwer: `private.research_step_cost`.
static func step_cost(code: String, level: int) -> Array[int]:
	var total := 0
	for x: int in BASE_COST[clampi(level - 1, 0, BASE_COST.size() - 1)]:
		total += x
	var out: Array[int] = []
	for share: int in BRANCH_SHARE[TechTree.branch(code)]:
		@warning_ignore("integer_division")
		out.append(total * share / 100 / COST_ROUND * COST_ROUND)
	out.append(0)
	return out


## Czas poziomu `level` technologii z TechTree.AGE_LEVELED w milisekundach: czas epoki tego poziomu.
static func step_time_ms(level: int) -> int:
	return BASE_TIME_S[clampi(level - 1, 0, BASE_TIME_S.size() - 1)] * 1000


## Skrócenie budowy i badań z G36 w procentach.
static func work_cut(research: Research) -> int:
	return WORK_CUT_PER_LEVEL * research.level(WORK_TECH) if research != null else 0


## Złoto technologii `code` z tabeli `table` (GATE_GOLD), gdy wymaga jej przejście do następnej epoki, inaczej 0.
static func gate_gold(code: String, table: Array[int] = GATE_GOLD) -> int:
	var tech_age := TechTree.age(code)
	return table[tech_age] if Ages.transition_techs(tech_age).has(code) else 0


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
