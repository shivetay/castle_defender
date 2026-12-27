class_name BuildGrid
extends RefCounted
## Zajętość kratek: który budynek stoi na której kratce. Budynek zajmuje prostokąt kratek,
## ma rodzaj (`BuildingTypes.Kind`) i poziom 1..Ages.MAX_TOTAL_LEVEL, liczony narastająco przez epoki
## (6 to poziom 1 epoki II, #34). Poziom 0 to plac budowy: budynek
## zajmuje już kratki, ale jeszcze nie działa (nie produkuje, rysuje się jako rusztowanie).
## Identyfikatory rosną od 1 (0 oznacza wolną kratkę) i nie są używane ponownie.

## Najdłuższa krótka luka (liczba pustych kratek) między odcinkiem a bramą/wieżą, którą wykrywa Komenda
## umocnień (`is_fort_gap`). Gra jej sama nie domyka (#985): gracz stawia kratki i płaci za nie.
const SEAL_MAX := 2

## Dlaczego nie da się budować ani ustawić obrony na pasie dookoła terenu zamku (#1364, ADR 0240).
const STRIP_HINT := "Tu nie wolno budować: miejsce na obóz wroga"

var terrain: TerrainMap
var cells: PackedInt32Array
var buildings: Dictionary[int, Rect2i] = {}
var kinds: Dictionary[int, int] = {}
var levels: Dictionary[int, int] = {}
## Budynki w ruinie po ataku PvP (#99, Ruins.active_at): tylko obniżają produkcję (Economy.rates).
## Ustawia je BuildQueue.update; nie trafiają do zapisu.
var ruined: Dictionary[int, bool] = {}
## Perk władcy zamku (#32, #308, RulerPerks.Perk): działa na cały zamek, więc czytają go produkcja
## (Economy.rates), czas budowy (BuildQueue) i bitwa w obronie (Battle.create_squads). Liczy się
## z badań (RulerPerks.from_research): ustawiają go SaveGame.from_dict i BuildQueue.update po ukończeniu
## badania; nie trafia do zapisu.
var ruler_perk: int = RulerPerks.Perk.NONE
## Skrócenie czasu budowy z technologii w procentach (BuildConfig.time_cut, #1249, #1251). Ustawiają je SaveGame.from_dict
## i BuildQueue.update po ukończeniu badania; nie trafia do zapisu.
var build_time_cut: int = 0
## Premia limitu pułapek z O33 Sztuka pułapek (TrapConfig.tech_bonus, ADR 0244). Ustawiają ją SaveGame.from_dict
## i BuildQueue.update po ukończeniu badania; nie trafia do zapisu.
var trap_bonus: int = 0
## Władca zamku z perkiem wrodzonym (#872, #1213, Rulers.has_innate; pusty: Kasztelan albo brak). Czytają go produkcja
## (Economy.rates), czas budowy (BuildQueue) i bitwa w obronie (Battle.create_squads). Własny zamek dostaje go z profilu
## gracza (main), cudzy z odpowiedzi serwera przy ataku (PlayerCastle); nie trafia do zapisu.
var ruler := ""
## Podatek Poborcy zamku w punktach procentowych (#1037, TaxCollector.PERCENTS): kara morale załogi na start bitwy
## obrony (BattleConfig.tax_morale). Stawkę trzyma serwer: własny zamek dostaje ją ze skrzyni (`tax_status`, main),
## cudzy z kopii zamku z chwili startu ataku (PlayerCastle); nie trafia do zapisu.
var tax_percent := 0
## Poziom technologii O25 Wysunięte straże (#342, DefensePlan.reach_level): poszerza strefę obrony
## (DefensePlan.radius). Jak perk władcy liczy się z badań: ustawiają go SaveGame.from_dict
## i BuildQueue.update po ukończeniu badania; nie trafia do zapisu.
var reach_level: int = 0
## Aktywna doktryna zamku (#107, CastleDoctrine.Doctrine): bitwa w obronie bierze z niej Murów
## (Battle.create_squads). Ustawiają ją SaveGame.from_dict (tylko przy zbadanym S5) i wybór w panelu badań;
## sama siatka jej nie zapisuje (zapis ma pole `doctrine`).
var doctrine: int = CastleDoctrine.Doctrine.NONE
## Kratki z pułapkami obrony (#341, DefensePlan.mark_traps): kratka → rodzaj (TrapConfig.Kind).
## Budynek nie staje na pułapce (placement_for, place), ale can_place ich nie zna, więc luka
## w umocnieniach z pułapką zostaje luką (Sprawdź szczelność). Ustawia je main przed każdą zmianą
## budynków (_tick); nie trafiają do zapisu.
var trap_cells: Dictionary[Vector2i, int] = {}
## Odcinki wału i palisady (#371): kratka → wszystkie kratki jej odcinka w kolejności od początku
## (Array[int], 2..BuildConfig.SEGMENT_MAX). Odcinek ulepsza się i rozbiera w całości; brama albo wieża
## na jego kratce go skraca (remove). Zapisywane w save_data.
var segments: Dictionary[int, Array] = {}
## Trofea sezonu na zamku (#822, ADR 0109): id budynku TROPHY → (sezon, liga 0..5). Zapisywane w save_data
## jako dwa ostatnie pola wpisu budynku; serwer przyjmuje tylko trofea z kolekcji gracza, jedno na sezon.
var trophies: Dictionary[int, Vector3i] = {}
## Kierunek grotu Bastionów (#959, ADR 0139): id budynku BASTION → BuildingTypes.Facing. Zapisywany w save_data jako
## ósme pole wpisu budynku; serwer przyjmuje tylko 0..7. Bastion bez wpisu (zarys z planu ataku) patrzy od Dworu.
var facings: Dictionary[int, int] = {}
## Poziom baszty, jaką udaje Fałszywe stanowisko dla atakującego (#448, ADR 0188): najwyższa gotowa Baszta czworoboczna
## zamku, a bez niej poziom makiety (disguise_level). 0: rysuje się jako makieta (właściciel). Cudzy zamek w ataku
## dostaje go w PlayerCastle.apply_launch; nie trafia do zapisu.
var decoy_level := 0
var _next_id := 1
## Kolejność rysowania z draw_order(), pusta po każdej zmianie `buildings`. Zmiana podstawia nową tablicę, więc
## pętla po poprzedniej kolejności idzie dalej bezpiecznie.
var _order: Array[int] = []


func _init(map: TerrainMap) -> void:
	terrain = map
	cells.resize(map.size * map.size)


## Czy cały prostokąt mieści się na terenie zamku (bez pasa dookoła, #1364), leży na trawie i jest wolny. Rybak (`kind` = FISHER)
## musi też stykać się bokiem z wodą (rzeka z generatora terenu, #122).
## Brama (`kind` = GATE) może też stać na drodze, ale tylko w poprzek: pozioma brama na drodze
## biegnącej z północy na południe, pionowa na drodze ze wschodu na zachód. Brama może też stanąć
## na odcinkach wału i palisady (po teście na telefonie): place() je wtedy zastępuje. Tak samo wieża
## (replaces_walls). Pomost strzelecki (#389) zastępuje tylko gotowy Wał ziemny, a place() stawia go wyłącznie
## na nim (on_rampart). Na pustej trawie can_place go przepuszcza, bo tak wczytuje się zapis, w którym
## wału pod Pomostem już nie ma. Barbakan (#615) też staje na drodze: przedbramie zamyka drogę do bramy.
func can_place(rect: Rect2i, kind: int = -1) -> bool:
	if rect.size.x <= 0 or rect.size.y <= 0:
		return false
	var gate_across := Vector2i.ZERO
	if kind == BuildingTypes.Kind.GATE:
		# oś drogi, w poprzek której brama może stać: pozioma brama → droga pionowa
		gate_across = Vector2i.DOWN if rect.size.x > rect.size.y else Vector2i.RIGHT
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := Vector2i(x, y)
			if not terrain.in_core(c):
				return false
			var occupant := cells[y * terrain.size + x]
			if occupant != 0:
				if _replaceable(kind, occupant):
					continue
				return false
			if terrain.is_buildable(c):
				continue
			if kind == BuildingTypes.Kind.BARBICAN and terrain.get_tile(c) == TerrainMap.Tile.PATH:
				continue
			if gate_across == Vector2i.ZERO or terrain.get_tile(c) != TerrainMap.Tile.PATH \
					or road_axis(c) != gate_across:
				return false
	if BuildingTypes.needs_water(kind) and not touches_water(rect):
		return false
	return true


## Czy któraś kratka stykająca się bokiem z prostokątem jest wodą (most się nie liczy).
func touches_water(rect: Rect2i) -> bool:
	for y in range(rect.position.y - 1, rect.end.y + 1):
		for x in range(rect.position.x - 1, rect.end.x + 1):
			var inside_x := x >= rect.position.x and x < rect.end.x
			var inside_y := y >= rect.position.y and y < rect.end.y
			if inside_x == inside_y:
				continue  # środek prostokąta albo narożnik po skosie
			var c := Vector2i(x, y)
			if terrain.in_bounds(c) and terrain.get_tile(c) == TerrainMap.Tile.WATER:
				return true
	return false


## Kierunek drogi na kratce: Vector2i.DOWN (z północy na południe) albo Vector2i.RIGHT (ze wschodu
## na zachód), według liczby sąsiednich kratek drogi (lub mostu). Na zakręcie, gdzie obie osie mają
## po jednym sąsiedzie, wygrywa oś pionowa. Zero, gdy kratka nie jest drogą.
func road_axis(c: Vector2i) -> Vector2i:
	if not terrain.in_bounds(c) or terrain.get_tile(c) != TerrainMap.Tile.PATH:
		return Vector2i.ZERO
	var vertical := int(_is_road(c + Vector2i.UP)) + int(_is_road(c + Vector2i.DOWN))
	var horizontal := int(_is_road(c + Vector2i.LEFT)) + int(_is_road(c + Vector2i.RIGHT))
	return Vector2i.DOWN if vertical >= horizontal else Vector2i.RIGHT


func _is_road(c: Vector2i) -> bool:
	if not terrain.in_bounds(c):
		return false
	var t := terrain.get_tile(c)
	return t == TerrainMap.Tile.PATH or t == TerrainMap.Tile.BRIDGE


## Czy budynek `kind` może zastąpić budynek `occupant` stojący na jego miejscu: brama i wieża zastępują
## odcinki wału i palisady, a Pomost strzelecki (#389, ADR 0043) tylko gotowy Wał ziemny.
func _replaceable(kind: int, occupant: int) -> bool:
	if not kinds.has(occupant):
		return false
	if kind == BuildingTypes.Kind.PLATFORM:
		return kinds[occupant] == BuildingTypes.Kind.RAMPART and levels[occupant] >= 1
	return replaces_walls(kind) and BuildingTypes.is_wall(kinds[occupant])


## Czy każda kratka prostokąta to gotowy Wał ziemny (poziom ≥ 1): jedyne miejsce Pomostu strzeleckiego (#389).
func on_rampart(rect: Rect2i) -> bool:
	if not rect.has_area():
		return false
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var id := building_at(Vector2i(x, y))
			if id == 0 or kinds[id] != BuildingTypes.Kind.RAMPART or levels[id] < 1:
				return false
	return true


## Czy budynek `kind` może stanąć w prostokącie `rect` poza regułami can_place: Pomost strzelecki tylko na wale, Śluza
## (#1273) bokiem przy Fosie zalewowej, a Barbakan (#615) przed Bramą od zewnątrz (barbican_gate). Zapis tego nie sprawdza,
## więc Śluza zostaje, gdy gracz rozbierze fosę, a Barbakan, gdy rozbierze bramę. Droga kryta (#1257) potrzebuje fosy
## przy choć jednej kratce całego odcinka, więc sprawdzają ją placement_for i segment_cells, a nie place() kratka po kratce.
func _spot_ok(rect: Rect2i, kind: int) -> bool:
	if kind == BuildingTypes.Kind.SLUICE:
		return moat_side(rect) != 0
	if kind == BuildingTypes.Kind.BARBICAN:
		return barbican_gate(rect) != 0
	return kind != BuildingTypes.Kind.PLATFORM or on_rampart(rect)


## Czy przy boku prostokąta `rect` (nie po skosie) leży fosa, sucha albo zalewowa, także w budowie (#1257).
func touches_moat(rect: Rect2i) -> bool:
	for y in range(rect.position.y - 1, rect.end.y + 1):
		for x in range(rect.position.x - 1, rect.end.x + 1):
			var id := building_at(Vector2i(x, y))
			if id != 0 and BuildingTypes.is_moat(kinds[id]) and DefensePlan.touches_side(rect, Vector2i(x, y)):
				return true
	return false


## Bok prostokąta `rect` (bit BuildingTypes.N/E/S/W), do którego przylega Fosa zalewowa, także w budowie; 0, gdy żaden.
## Z kilku boków wygrywa południe, potem wschód, zachód i północ. `hidden`: jak w wall_mask.
func moat_side(rect: Rect2i, hidden: Dictionary = {}) -> int:
	var sides: Array = [
		[BuildingTypes.S, Rect2i(rect.position.x, rect.end.y, rect.size.x, 1)],
		[BuildingTypes.E, Rect2i(rect.end.x, rect.position.y, 1, rect.size.y)],
		[BuildingTypes.W, Rect2i(rect.position.x - 1, rect.position.y, 1, rect.size.y)],
		[BuildingTypes.N, Rect2i(rect.position.x, rect.position.y - 1, rect.size.x, 1)],
	]
	for side: Array in sides:
		var edge := side[1] as Rect2i
		for y in range(edge.position.y, edge.end.y):
			for x in range(edge.position.x, edge.end.x):
				var id := building_at(Vector2i(x, y))
				if id != 0 and kinds[id] == BuildingTypes.Kind.WATER_MOAT and not hidden.has(id):
					return int(side[0])
	return 0


## Przedpole Bramy `gate` na Barbakan (#615, ADR 0200): pas 2 kratek wzdłuż całego dłuższego boku bramy, po stronie dalszej
## od Dworu (bez Dworu od donżonu, jak default_facing). Pusty prostokąt, gdy nie ma bramy ani obu budynków albo ich środek
## leży w linii bramy.
func barbican_rect(gate: int) -> Rect2i:
	var center := manor_id()
	if center == 0:
		center = keep_id()
	if center == 0 or not buildings.has(gate) or kinds[gate] != BuildingTypes.Kind.GATE:
		return Rect2i()
	var g := buildings[gate]
	# środki na połówkach kratek, w liczbach całkowitych
	var mid := buildings[center].position * 2 + buildings[center].size
	var at := g.position * 2 + g.size
	var depth := BuildingTypes.size_of(BuildingTypes.Kind.BARBICAN).y
	if g.size.x > g.size.y:
		if mid.y > at.y:
			return Rect2i(g.position.x, g.position.y - depth, g.size.x, depth)
		if mid.y < at.y:
			return Rect2i(g.position.x, g.end.y, g.size.x, depth)
	elif g.size.y > g.size.x:
		if mid.x > at.x:
			return Rect2i(g.position.x - depth, g.position.y, depth, g.size.y)
		if mid.x < at.x:
			return Rect2i(g.end.x, g.position.y, depth, g.size.y)
	return Rect2i()


## Id Bramy (także w budowie), której przedpole (barbican_rect) to dokładnie `rect`, albo 0 (#615).
func barbican_gate(rect: Rect2i) -> int:
	if not rect.has_area():
		return 0
	for id: int in kinds:
		if kinds[id] == BuildingTypes.Kind.GATE and barbican_rect(id) == rect:
			return id
	return 0


## Bok prostokąta `rect` Barbakanu (bit BuildingTypes.N/E/S/W), przy którym stoi jego Brama (barbican_gate); 0 bez bramy.
func gate_side(rect: Rect2i) -> int:
	var gate := barbican_gate(rect)
	if gate == 0:
		return 0
	var g := buildings[gate]
	if g.position.y >= rect.end.y:
		return BuildingTypes.S
	if g.end.y <= rect.position.y:
		return BuildingTypes.N
	return BuildingTypes.E if g.position.x >= rect.end.x else BuildingTypes.W


## Stawia budynek i zwraca jego id albo 0, gdy miejsce jest niedozwolone.
## Poziom 0 stawia plac budowy (kolejka budowy podnosi go potem do 1). `facing`: grot Bastionu (#959,
## BuildingTypes.Facing); spoza 0..7 grot od Dworu (default_facing). Inne rodzaje go pomijają.
func place(rect: Rect2i, kind: int = BuildingTypes.Kind.LUMBER_HUT, level: int = 1, facing: int = -1) -> int:
	if not can_place(rect, kind) or trap_under(rect) >= 0 or not _spot_ok(rect, kind):
		return 0
	if replaces_walls(kind):
		for wall in walls_under(rect):
			remove(wall)
	var id := _next_id
	_next_id += 1
	buildings[id] = rect
	_order = []
	kinds[id] = kind
	levels[id] = clampi(level, 0, Ages.MAX_TOTAL_LEVEL)
	if BuildingTypes.has_facing(kind):
		facings[id] = facing if facing >= 0 and facing < BuildingTypes.FACING_DIRS.size() else default_facing(rect)
	_fill(rect, id)
	return id


## Grot Bastionu w prostokącie `rect` przy pierwszym ustawieniu (#959): od środka Dworu w stronę środka bastionu
## (BuildingTypes.facing_toward, na połówkach kratek), więc szyja patrzy do środka zamku. Gdy Dworu nie ma
## na siatce (plan ataku po zwiadzie, który go nie odsłonił), od donżonu, którego miejsce gracz zna; bez obu na Pd.
func default_facing(rect: Rect2i) -> int:
	var center := manor_id()
	if center == 0:
		center = keep_id()
	if center == 0:
		return BuildingTypes.Facing.S
	var m := buildings[center]
	return BuildingTypes.facing_toward(m.position * 2 + m.size, rect.position * 2 + rect.size)


## Grot Bastionu `id` (#959): zapisany albo, bez wpisu, od Dworu (default_facing).
func facing_of(id: int) -> int:
	if facings.has(id):
		return facings[id]
	return default_facing(buildings[id]) if buildings.has(id) else BuildingTypes.Facing.S


## Poziom budynku `kind` z zapisu zamku gracza: `level` w granicach 0..MAX_TOTAL_LEVEL, a Dwór (ADR 0123) zawsze
## na ostatnim poziomie swojej epoki (3 → 5, 7 → 10), bo w starszym zapisie Dwór rósł co poziom. Zamków-botów
## (BotCastle) to nie dotyczy: nie są zapisywane, a ich układ się nie zmienia.
static func stored_level(kind: int, level: int) -> int:
	var lv := clampi(level, 0, Ages.MAX_TOTAL_LEVEL)
	if kind == BuildingTypes.Kind.MANOR and lv >= 1:
		return Ages.age_end(lv)
	return lv


## Stawia odcinek wału, palisady, Fosy wodnej, Drogi krytej (#1306) albo Stoku (#1092) bez sprawdzania rodzaju terenu, np. na drodze. Tylko dla
## generatora zamków-botów (BotCastle), który tak zamyka pierścień tam, gdzie przecina go droga, i kładzie fosę
## przed bramą epoki III (#433). Inne rodzaje budynków dają 0 (review #200). Kratki muszą być na terenie zamku, wolne i bez wody. Zwraca id albo 0.
## Takiego odcinka nie odtworzy load_data (wymaga can_place), ale zamków-botów się nie zapisuje.
func place_on_any_ground(rect: Rect2i, kind: int, level: int = 1) -> int:
	if not rect.has_area() or not (BuildingTypes.is_wall(kind) or kind == BuildingTypes.Kind.WATER_MOAT \
			or kind == BuildingTypes.Kind.COVERED_WAY or kind == BuildingTypes.Kind.GLACIS):
		return 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := Vector2i(x, y)
			if not terrain.in_core(c) or cells[y * terrain.size + x] != 0 \
					or terrain.get_tile(c) == TerrainMap.Tile.WATER:
				return 0
	var id := _next_id
	_next_id += 1
	buildings[id] = rect
	_order = []
	kinds[id] = kind
	levels[id] = clampi(level, 0, Ages.MAX_TOTAL_LEVEL)
	_fill(rect, id)
	return id


## Stawia zarys budynku z serwera (#28, plan ataku na gracza przed zatwierdzeniem): dowolny rodzaj
## i prostokąt bez reguł budowy, byle na terenie zamku i na wolnych kratkach. Siatka planu ma tylko zarys
## i odsłonięte przez zwiad budynki; bitwa idzie z pełną kopią zamku (PlayerCastle.apply_launch).
## Zwraca id albo 0. `facing`: grot zwiadowanego Bastionu (#959, ScoutIntel), spoza 0..7 grot od Dworu (facing_of).
func place_outline(rect: Rect2i, kind: int, level: int = 1, facing: int = -1) -> int:
	if not rect.has_area() or kind < 0 or kind >= BuildingTypes.count():
		return 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if not terrain.in_core(Vector2i(x, y)) or cells[y * terrain.size + x] != 0:
				return 0
	var id := _next_id
	_next_id += 1
	buildings[id] = rect
	_order = []
	kinds[id] = kind
	levels[id] = stored_level(kind, level)
	if BuildingTypes.has_facing(kind) and facing >= 0 and facing < BuildingTypes.FACING_DIRS.size():
		facings[id] = facing
	_fill(rect, id)
	return id


## Stawia budynek danego rodzaju na dotkniętej kratce `c`. Zwykle `c` to lewy górny róg.
## Brama (3×1) staje środkiem na dotkniętej kratce, a gdy tam się nie mieści, dosuwa się tak,
## żeby dotknięta kratka była jej końcem. Staje pionowo (1×3), gdy obok jest pionowa palisada.
## Dotknięta droga ustawia bramę w poprzek drogi, z drogą pośrodku. `rotated`: budynek 3×2 jako 2×3 (#368).
## `facing`: grot Bastionu (#959, place).
func place_kind(c: Vector2i, kind: int, level: int = 1, stick: bool = false, rotated: bool = false,
		facing: int = -1) -> int:
	var rect := placement_for(c, kind, stick, rotated)
	if not rect.has_area():
		return 0
	return place(rect, kind, level, facing)


## Czy budynek `kind` może stanąć na odcinkach wału i palisady i je zastąpić: brama i wieża
## (po teście na telefonie), bo obie stoją w linii umocnień, i Pomost strzelecki (#389), ale tylko na wale
## (_replaceable).
static func replaces_walls(kind: int) -> bool:
	return kind == BuildingTypes.Kind.GATE or BuildingTypes.is_tower(kind) or kind == BuildingTypes.Kind.PLATFORM


## Czy budynek jest kotwicą linii umocnień, do której odcinki mają dochodzić bez szpary: brama, wieża
## i Pomost strzelecki (#389).
static func is_fort_anchor(kind: int) -> bool:
	return kind == BuildingTypes.Kind.GATE or BuildingTypes.is_tower(kind) or kind == BuildingTypes.Kind.PLATFORM


## Pierwsze miejsce, w które place_kind() postawiłby budynek dla kratki `c`, albo pusty prostokąt.
## Brama i wieża (replaces_walls) najpierw szukają miejsca bez zastępowania umocnień (luka w linii),
## a dopiero potem stawiają się na odcinkach wału albo palisady.
func placement_for(c: Vector2i, kind: int, stick: bool = false, rotated: bool = false) -> Rect2i:
	var candidates := placement_candidates(c, kind, stick, rotated)
	var covered := kind == BuildingTypes.Kind.COVERED_WAY
	for rect in candidates:
		if can_place(rect, kind) and trap_under(rect) < 0 and (not replaces_walls(kind) or walls_under(rect).is_empty()) \
				and _spot_ok(rect, kind) and (not covered or touches_moat(rect)):
			return rect
	for rect in candidates:
		if can_place(rect, kind) and trap_under(rect) < 0 and _spot_ok(rect, kind) and (not covered or touches_moat(rect)):
			return rect
	return Rect2i()


## Kratki odcinka wału, palisady albo fosy (#665) o długości `length` od kratki `c` (#371): w prawo albo, przy
## `vertical`, w dół. Pusta tablica, gdy którakolwiek kratka nie nadaje się do budowy (zajęta, woda,
## pułapka), `kind` nie jest umocnieniem albo żadna kratka Drogi krytej (#1257) nie leży przy fosie. Długość 1 to dotknięta kratka bez wskakiwania w lukę.
func segment_cells(c: Vector2i, kind: int, length: int, vertical: bool) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	if not BuildingTypes.has_segments(kind) or length < 1 or length > BuildConfig.SEGMENT_MAX:
		return out
	var along := Vector2i.DOWN if vertical else Vector2i.RIGHT
	for i in length:
		var r := Rect2i(c + along * i, Vector2i.ONE)
		if not can_place(r, kind) or trap_under(r) >= 0:
			out.clear()
			return out
		out.append(r)
	if kind == BuildingTypes.Kind.COVERED_WAY and not touches_moat(out[0].merge(out[-1])):
		out.clear()
	return out


## Łączy kratki `ids` w jeden odcinek (#371). Mniej niż 2 kratki to zwykłe pojedyncze umocnienia.
func link_segment(ids: Array[int]) -> void:
	if ids.size() < 2:
		return
	var members: Array[int] = ids.duplicate()
	for id in members:
		segments[id] = members


## Wszystkie kratki odcinka, do którego należy budynek `id` (od początku odcinka), albo [id].
func segment_ids(id: int) -> Array[int]:
	var out: Array[int] = []
	if segments.has(id):
		out.assign(segments[id])
	else:
		out.append(id)
	return out


## Prostokąt obejmujący cały odcinek budynku `id` (sam budynek, gdy nie jest w odcinku).
func segment_rect(id: int) -> Rect2i:
	var r := Rect2i()
	for m in segment_ids(id):
		if buildings.has(m):
			r = buildings[m] if not r.has_area() else r.merge(buildings[m])
	return r


## Wyjmuje kratkę `id` z odcinka: reszta zostaje odcinkiem, gdy ma co najmniej 2 kratki i dalej
## leży w jednej linii bez przerwy; inaczej rozpada się na pojedyncze kratki.
func _unlink(id: int) -> void:
	if not segments.has(id):
		return
	var rest: Array[int] = []
	for m: int in segments[id]:
		segments.erase(m)
		if m != id:
			rest.append(m)
	var span := Rect2i()
	for m in rest:
		span = buildings[m] if not span.has_area() else span.merge(buildings[m])
	if rest.size() >= 2 and span.get_area() == rest.size() and (span.size.x == 1 or span.size.y == 1):
		link_segment(rest)


## Pierwsza pułapka (TrapConfig.Kind) na kratkach odcinka albo -1 (komunikat przy odrzuceniu, #341).
func segment_trap(c: Vector2i, length: int, vertical: bool) -> int:
	var along := Vector2i.DOWN if vertical else Vector2i.RIGHT
	for i in length:
		var t := trap_under(Rect2i(c + along * i, Vector2i.ONE))
		if t >= 0:
			return t
	return -1


## Rodzaj pułapki (TrapConfig.Kind) na którejś kratce prostokąta albo -1 (#341).
func trap_under(rect: Rect2i) -> int:
	for c: Vector2i in trap_cells:
		if rect.has_point(c):
			return trap_cells[c]
	return -1


## Rodzaj pułapki, przez którą placement_for() nie znalazł miejsca dla `kind` przy kratce `c`:
## pod pierwszym wariantem, który bez pułapki byłby wolny. -1, gdy przeszkodą jest coś innego (#341).
func trap_blocking(c: Vector2i, kind: int, stick: bool = false, rotated: bool = false) -> int:
	for rect in placement_candidates(c, kind, stick, rotated):
		if can_place(rect, kind):
			var trap := trap_under(rect)
			if trap >= 0:
				return trap
	return -1


## Id Dworu albo 0, gdy go nie ma.
func manor_id() -> int:
	for id: int in kinds:
		if kinds[id] == BuildingTypes.Kind.MANOR:
			return id
	return 0


## Miejsce na Dwór: pierwszy wolny prostokąt na kolejnych pierścieniach wokół środka mapy
## (kolejność stała dla seeda), najdalej `max_ring` kratek od środka. Pusty prostokąt, gdy brak.
func manor_spot(max_ring: int) -> Rect2i:
	return spot_near(terrain.center(), BuildingTypes.Kind.MANOR, max_ring)


## Poziom donżonu w epoce `age` (#103, ADR 0027): pierwszy poziom epoki, czyli 1 / 6 / 11 (na karcie „poziom 1 / 2 / 3”).
## Donżonu się nie ulepsza: rośnie sam, gdy Dwór wchodzi w nową epokę.
static func keep_level_for_age(age: int) -> int:
	return Ages.total_level(clampi(age, 0, Ages.COUNT - 1), 1)


## Ustawia donżon na poziom epoki zamku (keep_level_for_age). Wołane po ukończeniu Dworu i po wczytaniu zapisu,
## więc stary zapis z donżonem na poziomie 1 dostaje poziom swojej epoki. True, gdy poziom się zmienił.
func sync_keep_level() -> bool:
	var id := keep_id()
	if id == 0:
		return false
	var target := keep_level_for_age(age())
	if levels[id] == target:
		return false
	levels[id] = target
	return true


## Id donżonu (Wieży grodowej, #120) albo 0, gdy go nie ma.
func keep_id() -> int:
	for id: int in kinds:
		if kinds[id] == BuildingTypes.Kind.KEEP:
			return id
	return 0


## Id Strażnicy (budynku PvE, #177) albo 0, gdy jej nie ma.
func watchtower_id() -> int:
	for id: int in kinds:
		if kinds[id] == BuildingTypes.Kind.WATCHTOWER:
			return id
	return 0


## Miejsce na Strażnicę: pierwszy wolny prostokąt wokół Dworu, najdalej `max_ring` kratek, z kratką
## wolnego miejsca dookoła (wysoka czatownia nie zasłania donżonu ani Dworu). Gdy takiego nie ma,
## pierwszy wolny bez odstępu.
func watchtower_spot(max_ring: int) -> Rect2i:
	var id := manor_id()
	var around := Rect2i(terrain.center(), Vector2i.ONE) if id == 0 else buildings[id]
	var kind := BuildingTypes.Kind.WATCHTOWER
	var spot := _clear_spot_around(around, kind, max_ring)
	return spot if spot.has_area() else spot_around(around, kind, max_ring)


## Pierwszy wolny prostokąt dla `kind` na pierścieniach wokół `around` (od 2. pierścienia, kolejność jak
## w spot_around), wokół którego w pasie 1 kratki nie stoi żaden budynek. Pusty prostokąt, gdy brak.
func _clear_spot_around(around: Rect2i, kind: int, max_ring: int) -> Rect2i:
	for r in range(2, mini(max_ring, terrain.size) + 1):
		var ring := around.grow(r)
		for y in range(ring.position.y, ring.end.y):
			for x in range(ring.position.x, ring.end.x):
				if y != ring.position.y and y != ring.end.y - 1 and x != ring.position.x and x != ring.end.x - 1:
					continue
				var rect := placement_for(Vector2i(x, y), kind)
				if rect.has_area() and _clear_around(rect):
					return rect
	return Rect2i()


## Id Targu (#408) albo 0, gdy go nie ma.
func market_id() -> int:
	for id: int in kinds:
		if kinds[id] == BuildingTypes.Kind.MARKET:
			return id
	return 0


## Miejsce na Targ (#408): najbliższy wolny prostokąt 4×4 wokół Dworu (albo środka mapy, gdy Dworu nie ma),
## w stałej kolejności pierścieni, najdalej `max_ring` kratek, z kratką wolnego pola dookoła (#479), żeby nie
## przylegał do Dworu, donżonu ani Strażnicy. Gdy takiego nie ma, najbliższy wolny bez odstępu (spot_around).
## Pusty prostokąt, gdy brak. Tak samo w nowej grze i w starym zapisie bez Targu, więc ten sam zamek dostaje
## zawsze to samo miejsce. Kratki z pułapkami (trap_cells, #341) omija jak każdy budynek (placement_for).
func market_spot(max_ring: int) -> Rect2i:
	var id := manor_id()
	var kind := BuildingTypes.Kind.MARKET
	var around := Rect2i(terrain.center(), Vector2i.ONE) if id == 0 else buildings[id]
	var spot := _clear_spot_around(around, kind, max_ring)
	if spot.has_area():
		return spot
	if id == 0:
		return spot_near(terrain.center(), kind, max_ring)
	return spot_around(around, kind, max_ring)


## Stawia brakujący Targ (#408) na market_spot: w nowej grze po Strażnicy, w starym zapisie przy wczytaniu
## i po zwolnieniu miejsca. `true`, gdy Targ stoi (także gdy stał już wcześniej).
func place_market() -> bool:
	if market_id() != 0:
		return true
	var spot := market_spot(terrain.size)
	return spot.has_area() and place(spot, BuildingTypes.Kind.MARKET) != 0


## Id Tablicy (#707) albo 0, gdy jej nie ma.
func notice_board_id() -> int:
	for id: int in kinds:
		if kinds[id] == BuildingTypes.Kind.NOTICE_BOARD:
			return id
	return 0


## Miejsce na Tablicę (#707, ADR 0085): jak market_spot, ale 2×2. Najbliższy wolny prostokąt wokół Dworu
## (albo środka mapy) z kratką wolnego pola dookoła, a gdy takiego nie ma, najbliższy wolny bez odstępu.
## Ta sama kolejność pierścieni w nowej grze i w starym zapisie, więc ten sam zamek dostaje to samo miejsce.
func notice_board_spot(max_ring: int) -> Rect2i:
	var id := manor_id()
	var kind := BuildingTypes.Kind.NOTICE_BOARD
	var around := Rect2i(terrain.center(), Vector2i.ONE) if id == 0 else buildings[id]
	var spot := _clear_spot_around(around, kind, max_ring)
	if spot.has_area():
		return spot
	if id == 0:
		return spot_near(terrain.center(), kind, max_ring)
	return spot_around(around, kind, max_ring)


## Stawia brakującą Tablicę (#707) na notice_board_spot: w nowej grze po Targu, w starym zapisie przy wczytaniu
## i po zwolnieniu miejsca. `true`, gdy Tablica stoi (także gdy stała już wcześniej).
func place_notice_board() -> bool:
	if notice_board_id() != 0:
		return true
	var spot := notice_board_spot(terrain.size)
	return spot.has_area() and place(spot, BuildingTypes.Kind.NOTICE_BOARD) != 0


## Czy w pasie 1 kratki wokół `r` nie stoi żaden budynek.
func _clear_around(r: Rect2i) -> bool:
	var g := r.grow(1)
	for y in range(g.position.y, g.end.y):
		for x in range(g.position.x, g.end.x):
			if building_at(Vector2i(x, y)) != 0:
				return false
	return true


## Miejsce na donżon: pierwszy wolny prostokąt wokół Dworu (albo środka mapy, gdy Dworu nie ma).
func keep_spot(max_ring: int) -> Rect2i:
	var id := manor_id()
	if id == 0:
		return spot_near(terrain.center(), BuildingTypes.Kind.KEEP, max_ring)
	return spot_around(buildings[id], BuildingTypes.Kind.KEEP, max_ring)


## Pierwszy wolny prostokąt dla `kind` na pierścieniach wokół całego prostokąta `around`
## (pierścień r to brzeg `around.grow(r)`), najdalej `max_ring` kratek. Odległość liczy się od
## każdego boku jednakowo, więc żadna strona nie ma przewagi z samej odległości; w pierścieniu
## kolejność jest stała (wierszami od góry). Pusty prostokąt, gdy brak.
func spot_around(around: Rect2i, kind: int, max_ring: int) -> Rect2i:
	for r in range(1, mini(max_ring, terrain.size) + 1):
		var ring := around.grow(r)
		for y in range(ring.position.y, ring.end.y):
			for x in range(ring.position.x, ring.end.x):
				if y != ring.position.y and y != ring.end.y - 1 and x != ring.position.x and x != ring.end.x - 1:
					continue
				var rect := placement_for(Vector2i(x, y), kind)
				if rect.has_area():
					return rect
	return Rect2i()


## Pierwszy wolny prostokąt dla rodzaju `kind` na kolejnych pierścieniach wokół `c`, najdalej
## `max_ring` kratek (kolejność stała dla seeda). Pusty prostokąt, gdy brak.
func spot_near(c: Vector2i, kind: int, max_ring: int) -> Rect2i:
	for r in mini(max_ring, terrain.size) + 1:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var rect := placement_for(c + Vector2i(dx, dy), kind)
				if rect.has_area():
					return rect
	return Rect2i()


## Poziom zamku, czyli poziom Dworu (1, gdy Dworu nie ma albo jest w budowie).
## Czy stoi gotowy (poziom co najmniej 1, nie plac budowy) budynek rodzaju `kind`.
func has_built(kind: int) -> bool:
	for id: int in kinds:
		if kinds[id] == kind and levels[id] >= 1:
			return true
	return false


## Najwyższy poziom budynku rodzaju `kind` na zamku; 0, gdy go nie ma albo jest placem budowy.
func top_level(kind: int) -> int:
	var top := 0
	for id: int in kinds:
		if kinds[id] == kind:
			top = maxi(top, levels[id])
	return top


## Poziom, na którym Fałszywe stanowisko pokazuje się obcym (#448): jak najwyższa gotowa Baszta czworoboczna, a bez niej
## jak baszta na poziomie makiety. Tak samo liczy `private.scout_intel`.
func disguise_level() -> int:
	var top := top_level(BuildingTypes.Kind.TOWER)
	return top if top > 0 else BuildConfig.start_level(BuildingTypes.Kind.DECOY_TOWER)


func manor_level() -> int:
	var id := manor_id()
	return maxi(1, levels[id]) if id != 0 else 1


## Epoka zamku (0 = epoka I): epoka Dworu, bo przejście to przebudowa Dworu (#34).
func age() -> int:
	return Ages.of_level(manor_level())


## Prostokąty, które place_kind() próbuje po kolei dla dotkniętej kratki.
## Ze `stick` (stawianie przez gracza, #149) zwykły budynek przykleja się do pobliskiej linii umocnień;
## bez niego (generator zamków, szukanie miejsc) zostaje dokładnie przy kratce. Ze `stick` wieża i brama
## kratkę od siebie dosuwają się bez luki (_gate_tower_slide, ADR 0133). `rotated` (#368) stawia budynek 3×2
## jako 2×3 (BuildingTypes.placed_size); inne rodzaje go ignorują.
func placement_candidates(c: Vector2i, kind: int, stick: bool = false, rotated: bool = false) -> Array[Rect2i]:
	var size := BuildingTypes.placed_size(kind, rotated)
	if BuildingTypes.is_wall(kind):
		return _wall_candidates(c, kind)
	if kind == BuildingTypes.Kind.BARBICAN:
		return _barbican_candidates(c, size)
	if kind != BuildingTypes.Kind.GATE:
		# wieża łączy się z linią umocnień, więc staje w niej, a nie obok; Dwór i donżon stoją od startu
		if stick and not BuildingTypes.is_tower(kind) and not BuildingTypes.is_outwork(kind) \
				and kind != BuildingTypes.Kind.PLATFORM and kind != BuildingTypes.Kind.GLACIS \
				and kind != BuildingTypes.Kind.COVERED_WAY \
				and not BuildingTypes.is_unique(kind):
			return _stick_candidates(c, kind, size)
		if BuildingTypes.is_tower(kind) and _is_palisade(c):
			return _tower_on_wall_candidates(c, size)
		var rect := Rect2i(c, size)
		if stick and BuildingTypes.is_tower(kind):
			var slid := _gate_tower_slide(rect, kind)
			if slid.has_area():
				return [slid, rect] as Array[Rect2i]
		return [rect] as Array[Rect2i]
	var axis := road_axis(c)
	var vertical := axis == Vector2i.RIGHT
	if axis == Vector2i.ZERO:
		var beside := _is_palisade(c + Vector2i.LEFT) or _is_palisade(c + Vector2i.RIGHT)
		var above_below := _is_palisade(c + Vector2i.UP) or _is_palisade(c + Vector2i.DOWN)
		vertical = above_below and not beside
	var along := Vector2i.DOWN if vertical else Vector2i.RIGHT
	var rect_size := Vector2i(size.y, size.x) if vertical else size
	var out: Array[Rect2i] = []
	# środek na dotkniętej kratce, potem dotknięta kratka jako pierwsza i jako ostatnia
	for back: int in [1, 0, 2]:
		out.append(Rect2i(c - along * back, rect_size))
	if not stick:
		return out
	var slid: Array[Rect2i] = []
	for r in out:
		var s := _gate_tower_slide(r, kind)
		if s.has_area():
			slid.append(s)
	slid.append_array(out)
	return slid


## Kandydaci Barbakanu (#615): przedpole bramy (barbican_rect), na które padło dotknięcie, w obrocie bramy, a po nim
## zwykła pozycja od dotkniętej kratki. Bramy w stałej kolejności, więc wynik zależy tylko od siatki.
func _barbican_candidates(c: Vector2i, size: Vector2i) -> Array[Rect2i]:
	for id: int in kinds:
		if kinds[id] != BuildingTypes.Kind.GATE:
			continue
		var front := barbican_rect(id)
		if front.has_point(c):
			return [front, Rect2i(c, size)] as Array[Rect2i]
	return [Rect2i(c, size)] as Array[Rect2i]


## Położenie `rect` (wieża albo brama stawiana przez gracza) przesunięte o kratkę do bramy albo wieży, od której
## dzieli je dokładnie jedna pusta kratka w linii bramy (ADR 0133), albo pusty prostokąt. Gra nie stawia darmowej
## kratki muru w takiej luce (ADR 0132), więc dosuwa sam budynek. Czy przesunięty budynek się zmieści, sprawdza
## placement_for. Kierunki w stałej kolejności, więc wynik zależy tylko od siatki.
func _gate_tower_slide(rect: Rect2i, kind: int) -> Rect2i:
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var edge := rect.position + Vector2i(rect.size.x - 1 if d.x > 0 else 0, rect.size.y - 1 if d.y > 0 else 0)
		var across := Vector2i(absi(d.y), absi(d.x))
		var span := rect.size.x if d.x == 0 else rect.size.y
		for i in span:
			var p := edge + across * i
			var other := building_at(p + d * 2)
			if building_at(p + d) == 0 and other != 0 and _slides_to(rect, kind, other, d):
				return Rect2i(rect.position + d, rect.size)
	return Rect2i()


## Czy budynek `kind` w `rect` dosuwa się w kierunku `d` do budynku `other`: wieża do bramy, brama do wieży,
## i tylko wzdłuż linii bramy (brama pozioma: w lewo albo w prawo), bo z boku bramy luka nie przepuszcza nikogo
## przez linię umocnień.
func _slides_to(rect: Rect2i, kind: int, other: int, d: Vector2i) -> bool:
	var gate_vertical: bool
	if BuildingTypes.is_tower(kind) and kinds[other] == BuildingTypes.Kind.GATE:
		gate_vertical = is_vertical(other)
	elif kind == BuildingTypes.Kind.GATE and BuildingTypes.is_tower(kinds[other]):
		gate_vertical = rect.size.y > rect.size.x
	else:
		return false
	return (d.y != 0) == gate_vertical


## Wieża dotknięta na odcinku umocnienia: każde położenie, które obejmuje dotkniętą kratkę, najpierw
## te, które przykrywają najwięcej odcinków (wieża w linii, nie obok niej), przy remisie w stałej
## kolejności od dotkniętej kratki jako lewego górnego rogu.
func _tower_on_wall_candidates(c: Vector2i, size: Vector2i) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	for dy in size.y:
		for dx in size.x:
			out.append(Rect2i(c - Vector2i(dx, dy), size))
	var under: Dictionary[Rect2i, int] = {}
	for r in out:
		var n := 0
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				n += int(_is_palisade(Vector2i(x, y)))
		under[r] = n
	var sorted: Array[Rect2i] = []
	for want in range(size.x * size.y, 0, -1):
		for r in out:
			if under[r] == want:
				sorted.append(r)
	return sorted


## Kandydaci zwykłego budynku (#149, #940): gdy budynek z dotkniętej kratki już przylega do wału albo palisady,
## zostaje tam. Gdy mur jest o jedną kratkę dalej, budynek dosuwa się do niego o tę jedną kratkę prosto w stronę
## muru, bez przesuwania wzdłuż linii. Z kilku stron wygrywa najdłuższy styk, potem pierwsza w stałej kolejności
## (góra, dół, lewo, prawo). Na końcu zwykła pozycja od dotkniętej kratki, gdy przyklejenie się nie mieści.
func _stick_candidates(c: Vector2i, kind: int, size: Vector2i) -> Array[Rect2i]:
	var plain := Rect2i(c, size)
	if wall_contact(plain) > 0:
		return [plain] as Array[Rect2i]
	var best := Rect2i()
	var best_contact := 0
	for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var r := Rect2i(c + side, size)
		var contact := _side_contact(r, side)
		if contact > best_contact and can_place(r, kind) and trap_under(r) < 0:
			best = r
			best_contact = contact
	if not best.has_area():
		return [plain] as Array[Rect2i]
	return [best, plain] as Array[Rect2i]


## Bok, którym zwykły budynek `id` przylega do wału albo palisady (#149): kierunek do muru i kratka
## muru przy tym boku (pierwsza w stałej kolejności), z najdłuższym stykiem; [ZERO, (-1, -1)], gdy nie
## przylega. Umocnienia, brama, wieża i Fałszywe stanowisko (#448) się nie przyklejają (łączą się w linii). Fosa sucha i wodna też nie (#404):
## przesunięta do muru zostawiała pasek trawy po drugiej stronie i łamała rów w rogach.
func wall_side(id: int) -> Array:
	var none := [Vector2i.ZERO, Vector2i(-1, -1)]
	if not buildings.has(id):
		return none
	var kind := kinds[id]
	if BuildingTypes.is_wall_line(kind) or BuildingTypes.is_moat(kind) or BuildingTypes.is_tower(kind) \
			or BuildingTypes.is_outwork(kind) or kind in [BuildingTypes.Kind.GATE, BuildingTypes.Kind.GLACIS,
			BuildingTypes.Kind.COVERED_WAY, BuildingTypes.Kind.DECOY_TOWER]:
		return none
	var r := buildings[id]
	var best := none
	var best_n := 0
	for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var n := 0
		var first := Vector2i(-1, -1)
		var length := r.size.x if side.y != 0 else r.size.y
		for k in length:
			var edge := Vector2i(r.position.x + k, r.position.y if side.y < 0 else r.end.y - 1) if side.y != 0 \
					else Vector2i(r.position.x if side.x < 0 else r.end.x - 1, r.position.y + k)
			var w := building_at(edge + side) if terrain.in_bounds(edge + side) else 0
			if w != 0 and BuildingTypes.is_wall(kinds[w]):
				n += 1
				if first.x < 0:
					first = edge + side
		if n > best_n:
			best_n = n
			best = [side, first]
	return best


## Ile kratek jednego boku prostokąta przylega do wału albo palisady (najwięcej z czterech boków).
func wall_contact(r: Rect2i) -> int:
	var best := 0
	for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		best = maxi(best, _side_contact(r, side))
	return best


## Ile kratek boku `side` prostokąta `r` przylega do wału albo palisady.
func _side_contact(r: Rect2i, side: Vector2i) -> int:
	var n := 0
	var length := r.size.x if side.y != 0 else r.size.y
	for k in length:
		var edge := Vector2i(r.position.x + k, r.position.y if side.y < 0 else r.end.y - 1) if side.y != 0 \
				else Vector2i(r.position.x if side.x < 0 else r.end.x - 1, r.position.y + k)
		var w := building_at(edge + side) if terrain.in_bounds(edge + side) else 0
		if w != 0 and BuildingTypes.is_wall(kinds[w]):
			n += 1
	return n


## Kratki dla odcinka umocnienia. Wierzch umocnienia rysuje się o pół kratki wyżej niż jego kratka,
## a palec na telefonie zakrywa kilka kratek, więc dotknięcie widocznej luki w linii często trafia
## w kratkę obok. Gdy dotknięta kratka sama nie jest luką, a sąsiednia wolna kratka jest (łączy się
## z co najmniej dwoma odcinkami albo domyka krótką lukę do bramy/wieży), odcinek wskakuje w tę lukę.
## Najpierw sprawdzana jest kratka pod dotkniętą, bo tam najczęściej leży luka, w którą celował gracz.
func _wall_candidates(c: Vector2i, kind: int) -> Array[Rect2i]:
	var tapped := Rect2i(c, Vector2i.ONE)
	if is_wall_gap(c, kind):
		return [tapped]
	for d: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
		var n := c + d
		if is_wall_gap(n, kind):
			return [Rect2i(n, Vector2i.ONE), tapped]
	return [tapped]


## Wolna luka w linii umocnień tuż przy punkcie `pos` (piksele świata), w którą da się postawić
## odcinek `kind`, albo (-1, -1). Liczy się luka sąsiadująca z dotkniętą kratką, gdy punkt leży
## najwyżej `tolerance` px od wspólnej krawędzi; wygrywa najbliższa. Dzięki temu palec, który
## w wąskiej luce trafił w sąsiedni odcinek, stawia odcinek w luce zamiast zaznaczać sąsiada.
func gap_near(pos: Vector2, kind: int, tolerance: int) -> Vector2i:
	var cell := TerrainMap.CELL
	var c := Vector2i((pos / cell).floor())
	var local := pos - Vector2(c * cell)
	var dist: Array[float] = [local.y, cell - local.x, cell - local.y, local.x]  # N, E, S, W
	var dirs: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	var best := Vector2i(-1, -1)
	var best_dist := float(tolerance)
	for i in dirs.size():
		var n := c + dirs[i]
		if dist[i] > best_dist or building_at(n) != 0:
			continue
		if is_wall_gap(n, kind):
			best = n
			best_dist = dist[i]
	return best


## Czy wolna kratka `c` to luka do wypełnienia odcinkiem `kind`: łączy co najmniej dwa budynki
## albo leży na krótkiej prostej między wałem/palisadą a bramą/wieżą (do SEAL_MAX pustych).
## Przy wieży 2×2 nie uznaje „równoległej” kratki obok już podłączonego odcinka (pętla 1×1).
func is_wall_gap(c: Vector2i, kind: int) -> bool:
	if not can_place(Rect2i(c, Vector2i.ONE), kind):
		return false
	if wall_links(c, kind) >= 2 and not _tower_parallel_spur(c):
		return true
	return _anchor_line_gap(c, kind)


## Czy wolna kratka `c` to prawdziwa luka w pierścieniu umocnień (Sprawdź z Komendy, #199).
## Jak is_wall_gap, ale dwa odcinki pod kątem prostym liczą się tylko wtedy, gdy nie łączy ich już
## kratka narożna: wewnętrzny narożnik szczelnego pierścienia nie jest luką.
func is_fort_gap(c: Vector2i, kind: int) -> bool:
	if not can_place(Rect2i(c, Vector2i.ONE), kind):
		return false
	var links: Array[Vector2i] = []
	for d: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		var other := building_at(c + d)
		if other != 0 and _connects_dir(kind, other, d, c + d):
			links.append(d)
	for i in links.size():
		for j in range(i + 1, links.size()):
			var a := links[i]
			var b := links[j]
			if a == -b:
				return true
			var corner := c + a + b
			if _joins_fort(building_at(corner)):
				continue
			# brakujący narożnik da się domknąć z obu stron przekątnej: luką jest kratka,
			# do której dochodzi prosta linia odcinków (zewnętrzny narożnik pierścienia)
			if not can_place(Rect2i(corner, Vector2i.ONE), kind) \
					or _joins_fort(building_at(c + a * 2)) or _joins_fort(building_at(c + b * 2)):
				return true
	return _anchor_line_gap(c, kind)


## Czy budynek `id` spina umocnienia (odcinek, brama albo wieża).
func _joins_fort(id: int) -> bool:
	return id != 0 and (BuildingTypes.is_wall(kinds[id]) or is_fort_anchor(kinds[id]))


## Krótka prosta (do SEAL_MAX pustych) między wałem/palisadą a bramą/wieżą przez kratkę `c`.
func _anchor_line_gap(c: Vector2i, kind: int) -> bool:
	for axis: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
		var forward := _gap_end(c, axis, kind)
		var back := _gap_end(c, -axis, kind)
		if forward.is_empty() or back.is_empty():
			continue
		var a: int = forward["id"]
		var b: int = back["id"]
		var empty_count: int = int(forward["empties"]) + 1 + int(back["empties"])
		if empty_count > SEAL_MAX:
			continue
		# kratka kotwicy na końcu pustek i kierunek do niej od luki (Bastion łączy się tylko od szyi, #959)
		var at_a := c + axis * (int(forward["empties"]) + 1)
		var at_b := c - axis * (int(back["empties"]) + 1)
		if BuildingTypes.is_wall(kinds[a]) and is_fort_anchor(kinds[b]) and _anchor_dir_ok(b, -axis, at_b) \
				and not _parallel_tower_seal(c, axis, b):
			return true
		if BuildingTypes.is_wall(kinds[b]) and is_fort_anchor(kinds[a]) and _anchor_dir_ok(a, axis, at_a) \
				and not _parallel_tower_seal(c, -axis, a):
			return true
	return false


## Z iloma sąsiednimi budynkami połączyłby się odcinek umocnienia `kind` postawiony na kratce `c`.
func wall_links(c: Vector2i, kind: int) -> int:
	var n := 0
	for d: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		var other := building_at(c + d)
		if other == 0 or not _connects_dir(kind, other, d, c + d):
			continue
		n += 1
	return n


## Puste kratki będące lukami w umocnieniach (#199): `is_fort_gap` dla wału albo palisady,
## w stałej kolejności (wiersz po wierszu).
func fort_gaps() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in terrain.size:
		for x in terrain.size:
			var c := Vector2i(x, y)
			if building_at(c) == 0 and is_fort_gap_any(c):
				out.append(c)
	return out


## Czy kratka `c` to luka dla wału albo palisady.
func is_fort_gap_any(c: Vector2i) -> bool:
	return is_fort_gap(c, BuildingTypes.Kind.RAMPART) or is_fort_gap(c, BuildingTypes.Kind.PALISADE)


## Rodzaj odcinka do uszczelnienia luki `c`: ten, który da się tam postawić; gdy oba, rodzaj
## sąsiednich odcinków (albo odcinka po drugiej stronie pustek do bramy/wieży), inaczej palisada. Uszczelnianie stawia
## odcinek od poziomu startu, więc u wikinga zawsze wał (#1213).
func wall_kind_for_gap(c: Vector2i) -> int:
	if Rulers.forbids(ruler, BuildingTypes.Kind.PALISADE, BuildConfig.start_level(BuildingTypes.Kind.PALISADE)):
		return BuildingTypes.Kind.RAMPART
	var rampart_ok := is_fort_gap(c, BuildingTypes.Kind.RAMPART)
	var palisade_ok := is_fort_gap(c, BuildingTypes.Kind.PALISADE)
	if rampart_ok != palisade_ok:
		return BuildingTypes.Kind.RAMPART if rampart_ok else BuildingTypes.Kind.PALISADE
	var rampart := false
	var palisade := false
	for d: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		var id := building_at(c + d)
		if id == 0:
			continue
		match kinds[id]:
			BuildingTypes.Kind.RAMPART:
				rampart = true
			BuildingTypes.Kind.PALISADE:
				palisade = true
	if rampart != palisade:
		return BuildingTypes.Kind.RAMPART if rampart else BuildingTypes.Kind.PALISADE
	# luka do kotwicy: ten sam rodzaj co odcinek po drugiej stronie pustek
	for axis: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
		for dir: Vector2i in [axis, -axis]:
			var end := _gap_end(c, dir, BuildingTypes.Kind.PALISADE)
			if not end.is_empty() and BuildingTypes.is_wall(kinds[int(end["id"])]):
				return kinds[int(end["id"])]
	return BuildingTypes.Kind.PALISADE
	# luka do kotwicy: ten sam rodzaj co odcinek po drugiej stronie pustek
	for axis: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
		for dir: Vector2i in [axis, -axis]:
			var end := _gap_end(c, dir, BuildingTypes.Kind.PALISADE)
			if end.is_empty():
				end = _gap_end(c, dir, BuildingTypes.Kind.RAMPART)
			if end.is_empty():
				continue
			var id: int = int(end["id"])
			if BuildingTypes.is_wall(kinds[id]):
				return kinds[id]
	if is_wall_gap(c, BuildingTypes.Kind.RAMPART) and not is_wall_gap(c, BuildingTypes.Kind.PALISADE):
		return BuildingTypes.Kind.RAMPART
	return BuildingTypes.Kind.PALISADE


## Id budynku na końcu prostej od `from` w kierunku `dir` (przez co najwyżej SEAL_MAX pustych
## kratek, na których da się postawić `kind`) albo pusty słownik.
func _gap_end(from: Vector2i, dir: Vector2i, kind: int) -> Dictionary:
	var p := from + dir
	var empties := 0
	while terrain.in_bounds(p) and building_at(p) == 0:
		if empties >= SEAL_MAX or not can_place(Rect2i(p, Vector2i.ONE), kind):
			return {}
		empties += 1
		p += dir
	if not terrain.in_bounds(p) or building_at(p) == 0:
		return {}
	return {"id": building_at(p), "empties": empties}


## Czy odcinek `wall_kind` łączy się z budynkiem `other_id`, którego kratkę `at` ma w kierunku `d`.
func _connects_dir(wall_kind: int, other_id: int, d: Vector2i, at: Vector2i) -> bool:
	if not BuildingTypes.connects(wall_kind, kinds[other_id]):
		return false
	return _anchor_dir_ok(other_id, d, at)


## Z bramą łączy się tylko odcinek leżący na jej osi (nie z boku skrzydeł). Z Bastionem (#959) tylko odcinek przy boku
## kratki szyi (BuildingTypes.gorge_joins): `at` to kratka bastionu, do której odcinek dochodzi w kierunku `d`.
func _anchor_dir_ok(other_id: int, d: Vector2i, at: Vector2i) -> bool:
	if kinds[other_id] == BuildingTypes.Kind.BASTION:
		return BuildingTypes.gorge_joins(facing_of(other_id), at - buildings[other_id].position, -d)
	if kinds[other_id] != BuildingTypes.Kind.GATE:
		return true
	return (d.x == 0) == is_vertical(other_id)


## Kratka `c` na prostej do wieży `tower_id` (kierunek `toward_tower`) leży równolegle do
## odcinka, który już styka się z tą wieżą — auto-fill zrobiłby małą pętlę przy wieży.
func _parallel_tower_seal(c: Vector2i, toward_tower: Vector2i, tower_id: int) -> bool:
	if not buildings.has(tower_id) or not BuildingTypes.is_tower(kinds[tower_id]):
		return false
	var side := Vector2i(toward_tower.y, -toward_tower.x)
	for s: Vector2i in [side, -side]:
		var n := c + s
		var wid := building_at(n)
		if wid == 0 or not BuildingTypes.is_wall(kinds[wid]):
			continue
		for td: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			if building_at(n + td) == tower_id:
				return true
	return false


## Wolna kratka przy wieży i przy odcinku, który już łączy się z tą wieżą (kształt L) —
## to nie luka w linii, tylko równoległa kratka domykająca pętlę.
func _tower_parallel_spur(c: Vector2i) -> bool:
	for d: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		var other := building_at(c + d)
		if other == 0 or not BuildingTypes.is_tower(kinds[other]):
			continue
		if _parallel_tower_seal(c, d, other):
			return true
	return false


## Czy budynek stoi pionowo (dłuższy w osi y), np. brama w pionowej linii palisady.
func is_vertical(id: int) -> bool:
	return buildings.has(id) and buildings[id].size.y > buildings[id].size.x


## Obrys budynku `id` do rysunku (BuildingArt.make_image, `cells`): zapisany prostokąt, a dla bramy
## w pionowej linii jej obrys bez obrotu. Budynek ze starszego zapisu ma tu stary rozmiar (#340).
func cells_of(id: int) -> Vector2i:
	if not buildings.has(id):
		return Vector2i.ZERO
	var s := buildings[id].size
	return Vector2i(s.y, s.x) if kinds[id] == BuildingTypes.Kind.GATE and s.y > s.x else s


func _is_palisade(c: Vector2i) -> bool:
	var id := building_at(c)
	return id != 0 and BuildingTypes.is_wall(kinds[id])


## Odcinki wału i palisady pod prostokątem (brama w linii umocnień je zastępuje).
func walls_under(rect: Rect2i) -> Array[int]:
	var out: Array[int] = []
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var id := building_at(Vector2i(x, y))
			if id != 0 and BuildingTypes.is_wall(kinds[id]) and not out.has(id):
				out.append(id)
	return out


## Podnosi poziom jak ulepszenie (BuildConfig.next_level): o 1, a Dwór na następną epokę. Zwraca false, gdy budynku
## nie ma albo ma już najwyższy poziom.
func upgrade(id: int) -> bool:
	if not buildings.has(id) or levels[id] >= Ages.MAX_TOTAL_LEVEL:
		return false
	levels[id] = mini(BuildConfig.next_level(kinds[id], levels[id]), Ages.MAX_TOTAL_LEVEL)
	return true


## Maska sąsiadów N/E/S/W dla odcinka umocnienia (0 dla innych budynków). Fosa wodna (#446) i sucha liczą jako
## sąsiadów sąsiednie odcinki obu fos (BuildingTypes.has_mask), a Stok (#1085) sąsiednie Stoki. Droga kryta (#1257)
## ma maskę boków z fosą, bo tam jest przeciwskarpa. Bastion (#959) i Fort
## zewnętrzny (#1085) zamiast maski mają kierunek
## grotu (facing_of), od którego zależy jego rysunek, Śluza (#1273) bok z fosą (moat_side), a Barbakan (#615) bok z bramą
## (gate_side). `hidden` (id → true): budynki pod mgłą (#28); fosa nie liczy ich
## jako sąsiadów, bo jej brzeg zdradzałby dalszy ciąg.
func wall_mask(id: int, hidden: Dictionary = {}) -> int:
	if not buildings.has(id) or not BuildingTypes.has_mask(kinds[id]):
		return 0
	if BuildingTypes.points_out(kinds[id]):
		return facing_of(id)
	if kinds[id] == BuildingTypes.Kind.SLUICE:
		return moat_side(buildings[id], hidden)
	if kinds[id] == BuildingTypes.Kind.BARBICAN:
		return gate_side(buildings[id])
	var c := buildings[id].position
	var mask := 0
	var bits: Array[int] = [BuildingTypes.N, BuildingTypes.E, BuildingTypes.S, BuildingTypes.W]
	var dirs: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	var moat := BuildingTypes.is_moat(kinds[id]) or kinds[id] == BuildingTypes.Kind.COVERED_WAY
	for i in dirs.size():
		var other := building_at(c + dirs[i])
		if other == 0:
			continue
		if kinds[id] == BuildingTypes.Kind.GLACIS:
			if kinds[other] == BuildingTypes.Kind.GLACIS and not hidden.has(other):
				mask |= bits[i]
			continue
		if moat:
			if BuildingTypes.is_moat(kinds[other]) and not hidden.has(other):
				mask |= bits[i]
			continue
		if not _connects_dir(kinds[id], other, dirs[i], c + dirs[i]):
			continue
		mask |= bits[i]
	return mask


## Odcinki umocnień przylegające do budynku wielokratkowego (poza bramą, która leży w linii).
## Każdy wpis to (kratka budynku, bit kierunku do odcinka). Na tych kratkach rysuje się
## „wpust” palisady, żeby linia dochodziła do korpusu budynku bez szpary. Bastion (#959) ma wpusty tylko od szyi.
func wall_stubs(id: int) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	if not buildings.has(id) or BuildingTypes.is_wall_line(kinds[id]) or kinds[id] == BuildingTypes.Kind.GATE:
		return out
	var r := buildings[id]
	var bits: Array[int] = [BuildingTypes.N, BuildingTypes.E, BuildingTypes.S, BuildingTypes.W]
	var dirs: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var c := Vector2i(x, y)
			for i in dirs.size():
				var other := building_at(c + dirs[i])
				if other != 0 and other != id and BuildingTypes.is_wall(kinds[other]) \
						and BuildingTypes.connects(kinds[other], kinds[id]) and _anchor_dir_ok(id, -dirs[i], c):
					out.append(Vector3i(x, y, bits[i]))
	return out


## Usuwa budynek. Zwraca false, gdy takiego nie ma.
func remove(id: int) -> bool:
	if not buildings.has(id):
		return false
	_unlink(id)
	_fill(buildings[id], 0)
	buildings.erase(id)
	_order = []
	kinds.erase(id)
	levels.erase(id)
	trophies.erase(id)
	facings.erase(id)
	return true


## Id budynku na kratce albo 0.
func building_at(c: Vector2i) -> int:
	if not terrain.in_bounds(c):
		return 0
	return cells[c.y * terrain.size + c.x]


func _fill(rect: Rect2i, id: int) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			cells[y * terrain.size + x] = id


## Id budynków w kolejności rysowania: od tylnych (wyżej na mapie) do przednich, żeby
## budynek bliżej dołu ekranu zasłaniał ten za nim. Kolejność jest zawsze ta sama.
## Sortuje się raz po zmianie zabudowy; wynik jest wspólny, więc wywołujący go nie zmienia.
func draw_order() -> Array[int]:
	if not _order.is_empty():
		return _order
	var ids: Array[int] = []
	ids.assign(buildings.keys())
	ids.sort_custom(func(a: int, b: int) -> bool:
		var ra := buildings[a]
		var rb := buildings[b]
		if ra.end.y != rb.end.y:
			return ra.end.y < rb.end.y
		if ra.position.x != rb.position.x:
			return ra.position.x < rb.position.x
		return a < b)
	_order = ids
	return ids


## Stan do zapisu: budynki w kolejności id, każdy jako [id, rodzaj, poziom, x, y, szer., wys.], a trofeum (#822)
## dodatkowo [..., sezon, liga], trofeum zwycięzcy (#877) jeszcze [..., miejsce], a Bastion (#959) [..., grot].
## Teren nie jest zapisywany, bo odtwarza się z seeda. Kratki w zapisie liczą się od rogu terenu zamku, bez pasa
## (TerrainMap.MARGIN), więc zapisy i dane na serwerze sprzed pasa (#1364) dalej pasują.
func save_data() -> Dictionary:
	var list: Array = []
	var ids: Array[int] = []
	ids.assign(buildings.keys())
	ids.sort()
	for id in ids:
		var r := buildings[id]
		var entry: Array = [id, kinds[id], levels[id], r.position.x - terrain.margin, r.position.y - terrain.margin,
				r.size.x, r.size.y]
		if trophies.has(id):
			entry.append_array([trophies[id].x, trophies[id].y])
			if trophies[id].z > 0:
				entry.append(trophies[id].z)
		if BuildingTypes.has_facing(kinds[id]):
			entry.append(facing_of(id))
		list.append(entry)
	var segs: Array = []
	for id in ids:
		if segments.has(id) and int(segments[id][0]) == id:
			segs.append((segments[id] as Array).duplicate())
	var out := {"next_id": _next_id, "buildings": list}
	if not segs.is_empty():
		out["segments"] = segs
	return out


## Wczytuje budynki z save_data() do pustej siatki. Wpis, który nie mieści się na tym terenie
## (zły rodzaj, poza mapą, na zajętej kratce), jest pomijany, żeby uszkodzony zapis nie wywrócił gry.
## Zwraca liczbę pominiętych wpisów.
func load_data(d: Dictionary) -> int:
	var skipped := 0
	var max_id := 0
	for entry: Variant in d.get("buildings", []) as Array:
		var e := entry as Array
		if e == null or e.size() < 7:
			skipped += 1
			continue
		var id := int(e[0])
		var kind := int(e[1])
		var rect := Rect2i(int(e[3]) + terrain.margin, int(e[4]) + terrain.margin, int(e[5]), int(e[6]))
		if id <= 0 or buildings.has(id) or kind < 0 or kind >= BuildingTypes.count() or not can_place(rect, kind):
			skipped += 1
			continue
		if kind == BuildingTypes.Kind.TROPHY:
			# trofeum (#822): 1×1 z sezonem i ligą (zwycięzcy też z miejscem, #877); bez nich albo drugie z tego samego
			# sezonu jest pomijane
			var meta := _trophy_meta(e)
			if rect.size != Vector2i.ONE or meta.x < 1 or has_trophy(meta.x):
				skipped += 1
				continue
			trophies[id] = meta
		if BuildingTypes.has_facing(kind):
			# Bastion (#959): 2×2 z grotem 0..7 w ósmym polu, jak `private.castle_buildings_problem` na serwerze
			var facing := _facing_meta(e)
			if rect.size != BuildingTypes.size_of(kind) or facing < 0:
				skipped += 1
				continue
			facings[id] = facing
		buildings[id] = rect
		_order = []
		kinds[id] = kind
		levels[id] = 1 if kind == BuildingTypes.Kind.TROPHY else stored_level(kind, int(e[2]))
		_fill(rect, id)
		max_id = maxi(max_id, id)
	_next_id = maxi(int(d.get("next_id", 1)), max_id + 1)
	_load_segments(d.get("segments", []) as Array)
	return skipped


## Sezon, liga i miejsce trofeum z wpisu zapisu (pola 7, 8 i 9; bez pola 9 trofeum ligowe z miejscem 0) albo
## (0, 0, 0), gdy ich brak lub są złe. Jak `check_castle_trophies` na serwerze: 9 albo 10 pól, miejsce 1..100.
static func _trophy_meta(e: Array) -> Vector3i:
	if e.size() < 9 or e.size() > 10 or not (e[7] is float or e[7] is int) or not (e[8] is float or e[8] is int):
		return Vector3i.ZERO
	var league := int(e[8])
	if league < 0 or league > 5:
		return Vector3i.ZERO
	var place := 0
	if e.size() == 10:
		if not (e[9] is float or e[9] is int) or int(e[9]) < 1 or int(e[9]) > TrophyNet.MAX_PLACE:
			return Vector3i.ZERO
		place = int(e[9])
	return Vector3i(maxi(int(e[7]), 0), league, place)


## Grot Bastionu z wpisu zapisu (pole 7, BuildingTypes.Facing) albo -1, gdy wpis nie ma dokładnie 8 pól albo grot
## nie jest liczbą całkowitą 0..7 (#959).
static func _facing_meta(e: Array) -> int:
	if e.size() != 8 or not (e[7] is float or e[7] is int) or float(e[7]) != floorf(float(e[7])):
		return -1
	var f := int(e[7])
	return f if f >= 0 and f < BuildingTypes.FACING_DIRS.size() else -1


## Czy na zamku stoi trofeum sezonu `season` (#822): najwyżej jedno na sezon.
func has_trophy(season: int) -> bool:
	for id in trophies:
		if trophies[id].x == season:
			return true
	return false


## Czy trofeum może stanąć na kratce `c` (#822): wolna kratka pod budynek 1×1, bez pułapki i nie w luce umocnień
## (trofeum jest w bitwie przechodnie, więc zasłoniłoby lukę przed Sprawdź szczelność).
func can_place_trophy(c: Vector2i) -> bool:
	var r := Rect2i(c, Vector2i.ONE)
	return can_place(r, BuildingTypes.Kind.TROPHY) and trap_under(r) < 0 and not is_fort_gap_any(c)


## Stawia od razu trofeum sezonu `season` w wariancie ligi `league` (#822, bez kolejki i kosztu); `place` 1..100 to
## trofeum zwycięzcy z miejscem w top 4 (#877), 0 trofeum ligowe. Zwraca id albo 0, gdy kratka się nie nadaje
## albo trofeum tego sezonu już stoi.
func place_trophy(c: Vector2i, season: int, league: int, place_in_top: int = 0) -> int:
	if season < 1 or league < 0 or league > 5 or place_in_top < 0 or place_in_top > TrophyNet.MAX_PLACE \
			or has_trophy(season) or not can_place_trophy(c):
		return 0
	var id := place(Rect2i(c, Vector2i.ONE), BuildingTypes.Kind.TROPHY, 1)
	if id != 0:
		trophies[id] = Vector3i(season, league, place_in_top)
	return id


## Odcinki z zapisu (#371): tylko 2..SEGMENT_MAX istniejących kratek wału, palisady albo fosy jednego rodzaju
## i poziomu, każda w jednym odcinku, w jednej linii bez przerwy. Inne wpisy są pomijane (kratki zostają
## pojedyncze), żeby spreparowany zapis nie złączył obcych budynków.
func _load_segments(list: Array) -> void:
	for entry: Variant in list:
		var e := entry as Array
		if e == null or e.size() < 2 or e.size() > BuildConfig.SEGMENT_MAX:
			continue
		var ids: Array[int] = []
		var ok := true
		var span := Rect2i()
		for v: Variant in e:
			var id := int(v)
			if not buildings.has(id) or segments.has(id) or ids.has(id) or not BuildingTypes.has_segments(kinds[id]) \
					or (not ids.is_empty() and (kinds[id] != kinds[ids[0]] or levels[id] != levels[ids[0]])):
				ok = false
				break
			ids.append(id)
			span = buildings[id] if not span.has_area() else span.merge(buildings[id])
		if ok and span.get_area() == ids.size() and (span.size.x == 1 or span.size.y == 1):
			link_segment(ids)
