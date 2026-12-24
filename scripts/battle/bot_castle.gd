class_name BotCastle
extends RefCounted
## Zamek-cel do ataku (#17) i zamek-bot z listy BotRoster (#26): gród z seeda. Dwór i donżon
## w pierścieniu palisady albo wału (BotRoster.inner_wall_of) z bramą od strony drogi, wieże, budynki gospodarcze i rekrutacji poza
## pierścieniem, od siły 10 zewnętrzny wał, oraz załoga. `strength` (siła konstrukcji 0–19,
## BotRoster.structure_of) wybiera wszystko z BotRoster; BotRoster.generate podmienia załogę na
## załogę zamku z listy (epoki II–VI), a w epokach III–VI podaje też poziom budynków (11–30) i Fosę wodną
## przed bramą (#433, #608), od epoki V Bastiony na pierścieniu (#966), Drogę krytą przed fosą i Rawelin (#1306), a w epoce VI
## Stok, Kazamaty, Forty zewnętrzne i Reduty (#1092). Ten sam seed i siła dają zawsze ten sam zamek. Liczby TYMCZASOWE.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit

var seed_value := 0
var strength := 0
## Numer zamku na liście BotRoster (0–119).
var index := 0
var grid: BuildGrid
## Id donżonu: cel ataku.
var objective := 0
## Miejsce wejścia atakującego (droga przy krawędzi mapy), środek strefy rozstawienia.
var spawn := Vector2i.ZERO
## Drugi start na ekranie planu (#834, AttackSide.second_cell; ustawia AttackPanel) albo (-1, -1). Bitwa liczy go
## sama z planu (Battle.set_plan).
var spawn2 := Vector2i(-1, -1)
## Załoga: oddziały [rodzaj, liczba] jak w Battle.create_squads.
var defenders: Array = []
## Zadania oddziałów z `defenders` w tej samej kolejności, jak w Battle.create_squads (null: oddział broni donżonu). Mają je
## tylko strzelcy na Drodze krytej (#1306, man_covered_way).
var orders: Array[DefensePlan.Order] = []
## Kratki Drogi krytej przed fosą, od lewej (#1306); puste w zamkach bez niej.
var covered_way: Array[Vector2i] = []
## Badania załogi, które działają w bitwie (#1092, BotRoster.defender_techs); puste przed epoką VI.
var techs: Array[String] = []


## Seed zamku numer `index` dla gracza z `world_seed` (inny niż seed jego zamku i fal PvE).
## Tylko testy i starszy kod: Wyprawa w grze używa wspólnej listy BotRoster.seed_of (#26), więc
## nie podpinaj tu z powrotem seeda świata gracza.
static func seed_for(world_seed: int, index: int) -> int:
	return PixelCanvas.hash2(world_seed, index, 0xb07) & 0x7fffffff


## `level` < 1: poziom z siły (BotRoster.level_of). `water_moat`: Fosa wodna w przejściu zewnętrznego wału
## na wprost bramy (Taran jej nie przejedzie, ADR 0037). `bastions`: Bastiony na wewnętrznym pierścieniu (#966,
## `_place_bastions`). `with_covered_way`: Droga kryta tuż przed fosą (#1306), `with_ravelin`: Rawelin przed kurtyną z boku bez
## bramy (`_place_ravelin`). `age_six_works`: dzieła epoki VI (#1092): Kazamaty (`_place_casemates`), Stok przed Drogą krytą,
## Forty zewnętrzne i Reduty (`_place_outworks`). Wszystkie stają przed wieżami i gospodarstwami, które szukają potem wolnego
## miejsca.
static func generate(seed_value: int, strength: int = 0, level: int = 0, water_moat: bool = false,
		bastions: int = 0, with_covered_way: bool = false, with_ravelin: bool = false,
		age_six_works: bool = false) -> BotCastle:
	var bot := BotCastle.new()
	bot.seed_value = seed_value
	bot.strength = maxi(0, strength)
	# ten sam tor co atak z start_attack (#166): map_seed → first_playable → TerrainMap
	var terrain := AttackStart.terrain_map(seed_value)
	var grid := BuildGrid.new(terrain)
	bot.grid = grid
	if level < 1:
		level = BotRoster.level_of(bot.strength)
	var manor := grid.place(grid.manor_spot(WorldSeed.MANOR_MAX_RING), K.MANOR, level)
	bot.objective = grid.place(grid.keep_spot(WorldSeed.KEEP_MAX_RING), K.KEEP, level)
	bot.spawn = edge_road(terrain)
	var inner := grid.buildings[manor] if manor != 0 else Rect2i(terrain.center(), Vector2i.ONE)
	if bot.objective != 0:
		inner = inner.merge(grid.buildings[bot.objective])
	var ring := inner.grow(2)
	var gx := _place_ring(grid, ring, level, bot.spawn, BotRoster.inner_wall_of(bot.strength), true)
	_place_bastions(grid, ring, level, bot.spawn, bastions)
	if bot.strength >= BotRoster.OUTER_WALL_FROM:
		# zewnętrzny wał 2 kratki dalej, z przejściem na wprost bramy
		var outer := ring.grow(2)
		_place_ring(grid, outer, level, bot.spawn, K.RAMPART, false, gx)
		var gate_up := bot.spawn.y < outer.get_center().y
		if age_six_works:
			_place_casemates(grid, outer, level, gate_up)
		if water_moat:
			var gate_y := outer.position.y if gate_up else outer.end.y - 1
			var out := -1 if gate_up else 1
			for x in range(gx, gx + 3):
				grid.place_on_any_ground(Rect2i(x, gate_y, 1, 1), K.WATER_MOAT, level)
			if with_covered_way:
				bot._place_covered_way(gx, gate_y + out, level)
			if age_six_works:
				# Stok na wprost bramy, tuż przed Drogą krytą, także na drodze
				for x in range(gx, gx + 3):
					grid.place_on_any_ground(Rect2i(x, gate_y + 2 * out, 1, 1), K.GLACIS, level)
		if with_ravelin:
			_place_ravelin(grid, outer, level, bot.spawn)
		if age_six_works:
			_place_outworks(grid, outer, level, gate_up)
	for i in BotRoster.towers_of(bot.strength):
		grid.place(grid.spot_around(ring, K.TOWER, 3), K.TOWER, level)
	var kinds: Array[int] = [K.LUMBER_HUT, K.HUNTER, K.LUMBER_HUT]
	kinds.append_array(BotRoster.recruit_buildings(bot.strength))
	for kind in kinds:
		grid.place(grid.spot_around(ring, kind, 6), kind, level)
	bot.defenders = BotRoster.defenders(bot.strength)
	return bot


## Bastiony 2×2 na pierścieniu `ring` (#966), najwyżej `count`: najpierw narożniki od strony bramy, potem dalsze,
## a potem środki boków bez bramy: lewego, prawego i dalszego od bramy. Bastion wystaje na zewnątrz, a jego szyja
## zastępuje odcinek pierścienia (narożny w rogu, boczny dwa odcinki boku), więc kurtyna łączy się z nią (ADR 0139).
## Grot narożnego patrzy po skosie, bocznego prosto na zewnątrz. Miejsce, na którym Bastion nie stanie (droga, woda,
## krawędź mapy), zostaje murem, a Bastion idzie na następne.
static func _place_bastions(grid: BuildGrid, ring: Rect2i, level: int, spawn: Vector2i, count: int) -> void:
	if count <= 0:
		return
	var f := BuildingTypes.Facing
	var top: Array = [[Vector2i(ring.position.x - 1, ring.position.y - 1), f.NW],
			[Vector2i(ring.end.x - 1, ring.position.y - 1), f.NE]]
	var bottom: Array = [[Vector2i(ring.position.x - 1, ring.end.y - 1), f.SW],
			[Vector2i(ring.end.x - 1, ring.end.y - 1), f.SE]]
	var gate_up := spawn.y < ring.get_center().y
	var spots: Array = top + bottom if gate_up else bottom + top
	@warning_ignore("integer_division")
	var mid := ring.position.y + ring.size.y / 2 - 1
	@warning_ignore("integer_division")
	var cx := ring.position.x + ring.size.x / 2 - 1
	spots.append([Vector2i(ring.position.x - 1, mid), f.W])
	spots.append([Vector2i(ring.end.x - 1, mid), f.E])
	spots.append([Vector2i(cx, ring.end.y - 1), f.S] if gate_up else [Vector2i(cx, ring.position.y - 1), f.N])
	var placed := 0
	for spot: Array in spots:
		if placed >= count:
			return
		if grid.place(Rect2i(spot[0] as Vector2i, Vector2i(2, 2)), K.BASTION, level, int(spot[1])) != 0:
			placed += 1


## Droga kryta (#1306): 3 kratki w wierszu `y` od kolumny `gx`, tuż przed fosą na wprost bramy, także na drodze. Na wodzie, poza
## mapą i tam, gdzie obok nie ma fosy, kratki nie ma.
func _place_covered_way(gx: int, y: int, level: int) -> void:
	for x in range(gx, gx + 3):
		var rect := Rect2i(x, y, 1, 1)
		if grid.touches_moat(rect) and grid.place_on_any_ground(rect, K.COVERED_WAY, level) != 0:
			covered_way.append(rect.position)


## Wydziela z załogi strzelców `unit` na Drogę krytą (#1306): po BattleConfig.COVERED_WAY_SLOTS na kratkę, najwyżej tylu, ilu
## ich jest, jako osobny oddział z Odwrotem do donżonu. Staje pierwszy, żeby liczna załoga przy donżonie nie rozlała się na
## jego kratki. Liczebność załogi się nie zmienia.
func man_covered_way(unit: int) -> void:
	orders.resize(defenders.size())
	for i in defenders.size():
		var row: Array = defenders[i]
		if int(row[0]) != unit or covered_way.is_empty():
			continue
		var n := mini(covered_way.size() * BattleConfig.COVERED_WAY_SLOTS, int(row[1]))
		if n == int(row[1]):
			defenders.remove_at(i)
			orders.remove_at(i)
		else:
			defenders[i] = [unit, int(row[1]) - n]
		var o := DefensePlan.Order.new()
		o.task = DefensePlan.Task.RETREAT
		o.post = covered_way[0]
		defenders.push_front([unit, n])
		orders.push_front(o)
		return


## Rawelin 2×2 (#1306) tuż przed zewnętrznym wałem `outer`, na boku bez bramy: lewym, prawym albo dalszym od bramy, na środku
## boku albo najbliżej środka, jak się da. Od kurtyny (2 kratki za wałem) dzielą go wtedy 3 kratki, czyli zasięg jego osłony
## (BattleConfig.RAVELIN_COVER_CELLS).
static func _place_ravelin(grid: BuildGrid, outer: Rect2i, level: int, spawn: Vector2i) -> void:
	var gate_up := spawn.y < outer.get_center().y
	@warning_ignore("integer_division")
	var mid := outer.position + outer.size / 2 - Vector2i.ONE
	var sides: Array = [[Vector2i(outer.position.x - 2, mid.y), Vector2i.DOWN], [Vector2i(outer.end.x, mid.y), Vector2i.DOWN],
			[Vector2i(mid.x, outer.end.y if gate_up else outer.position.y - 2), Vector2i.RIGHT]]
	for side: Array in sides:
		for shift: int in [0, 1, -1, 2, -2, 3, -3]:
			if grid.place(Rect2i((side[0] as Vector2i) + (side[1] as Vector2i) * shift, Vector2i(2, 2)), K.RAVELIN, level) != 0:
				return


## Kazamaty 2×2 (#1092) na narożnikach zewnętrznego wału `outer`: tyle, ile limit gracza na tym poziomie, najwyżej cztery,
## najpierw od strony bramy. Wystają na zewnątrz jak Bastion i zastępują odcinek w rogu. Narożnik na drodze, wodzie albo za
## krawędzią mapy zostaje wałem, a Kazamata idzie na następny.
static func _place_casemates(grid: BuildGrid, outer: Rect2i, level: int, gate_up: bool) -> void:
	var top := outer.position.y - 1
	var bottom := outer.end.y - 1
	var left := BuildConfig.count_limit(K.CASEMATE, level)
	for y: int in [top, bottom] if gate_up else [bottom, top]:
		for x: int in [outer.position.x - 1, outer.end.x - 1]:
			if left > 0 and grid.place(Rect2i(x, y, 2, 2), K.CASEMATE, level) != 0:
				left -= 1


## Forty zewnętrzne i Reduty 2×2 (#1092) w polu przed zewnętrznym wałem `outer`, po tyle, ile limit gracza na tym poziomie.
## Forty stoją po obu stronach wejścia, a trzeci na tyłach; Reduty na bokach, a trzecia na tyłach. Gdy dzieło nie mieści się
## na swoim miejscu, szuka go wzdłuż boku i trochę bliżej albo dalej od wału; bez miejsca nie powstaje.
static func _place_outworks(grid: BuildGrid, outer: Rect2i, level: int, gate_up: bool) -> void:
	var front := Vector2i(0, -1) if gate_up else Vector2i(0, 1)
	var x0 := outer.position.x + 1
	var x1 := outer.end.x - 3
	@warning_ignore("integer_division")
	var mid := outer.position + outer.size / 2 - Vector2i.ONE
	var fort_spots: Array = [[front, x0], [front, x1], [-front, x0]]
	var redoubt_spots: Array = [[Vector2i.LEFT, mid.y + 4 * front.y], [Vector2i.RIGHT, mid.y + 4 * front.y], [-front, x1]]
	for i in BuildConfig.count_limit(K.LUNETTE, level):
		_place_outwork(grid, outer, K.LUNETTE, level, fort_spots[i][0] as Vector2i, int(fort_spots[i][1]))
	for i in BuildConfig.count_limit(K.REDOUBT, level):
		_place_outwork(grid, outer, K.REDOUBT, level, redoubt_spots[i][0] as Vector2i, int(redoubt_spots[i][1]))


## Jedno dzieło `kind` po stronie `side` prostokąta `outer`, od współrzędnej `along` wzdłuż boku (_place_outworks).
static func _place_outwork(grid: BuildGrid, outer: Rect2i, kind: int, level: int, side: Vector2i, along: int) -> void:
	for gap: int in [3, 4, 2, 5]:
		for shift: int in [0, 1, -1, 2, -2, 3, -3, 4, -4]:
			var at := Vector2i(along + shift, along + shift)
			if side.x != 0:
				at.x = outer.position.x - gap - 2 if side.x < 0 else outer.end.x + gap
			else:
				at.y = outer.position.y - gap - 2 if side.y < 0 else outer.end.y + gap
			if grid.place(Rect2i(at, Vector2i(2, 2)), kind, level) != 0:
				return


## Pierwsza kratka drogi na krawędzi mapy (kolejność stała), a bez drogi środek dolnej krawędzi.
static func edge_road(terrain: TerrainMap) -> Vector2i:
	var last := terrain.size - 1
	for i in terrain.size:
		for c: Vector2i in [Vector2i(i, last), Vector2i(i, 0), Vector2i(0, i), Vector2i(last, i)]:
			if terrain.get_tile(c) == TerrainMap.Tile.PATH:
				return c
	@warning_ignore("integer_division")
	return Vector2i(terrain.size / 2, last - 1)


## Pierścień umocnień `kind` po brzegu `ring` z bramą 3×1 (albo przejściem bez bramy) w boku od strony
## wejścia (górnym albo dolnym). Kratki z wodą i poza mapą zostają luką (tam i tak nikt nie przejdzie),
## a zajęte przez inny budynek zamyka ten budynek. Droga, która przecina pierścień, dostaje odcinek
## umocnienia mimo drogi (BuildGrid.place_on_any_ground), więc pierścień z bramą jest szczelny (w zamku 1
## droga zostawiała lukę, przez którą wchodzili Chłopi). Bez drugiej bramy, żeby gwiazdka „Brama
## zdobyta” nie przychodziła łatwiej z boku (review #200).
## `gate_x` < 0: brama na środku boku. Zwraca lewą kolumnę bramy.
static func _place_ring(grid: BuildGrid, ring: Rect2i, level: int, spawn: Vector2i, kind: int = K.PALISADE,
		gate: bool = true, gate_x: int = -1) -> int:
	var gate_y := ring.position.y if spawn.y < ring.get_center().y else ring.end.y - 1
	@warning_ignore("integer_division")
	var gx := ring.position.x + ring.size.x / 2 - 1 if gate_x < 0 else gate_x
	var holes: Array[Vector2i] = []
	for y in range(ring.position.y, ring.end.y):
		for x in range(ring.position.x, ring.end.x):
			var edge := y == ring.position.y or y == ring.end.y - 1 or x == ring.position.x or x == ring.end.x - 1
			var c := Vector2i(x, y)
			var in_gate := y == gate_y and x >= gx and x < gx + 3
			if not edge or (in_gate and gate):
				continue
			if in_gate or not grid.terrain.in_bounds(c) or grid.terrain.get_tile(c) == TerrainMap.Tile.WATER \
					or grid.building_at(c) != 0:
				continue  # przejście bez bramy (zewnętrzny wał), woda, krawędź mapy albo inny budynek
			if grid.place(Rect2i(c, Vector2i.ONE), kind, level) == 0:
				holes.append(c)
	if gate:
		if grid.place(Rect2i(gx, gate_y, 3, 1), K.GATE, level) == 0:
			for i in 3:
				holes.append(Vector2i(gx + i, gate_y))
	for c in holes:
		grid.place_on_any_ground(Rect2i(c, Vector2i.ONE), kind, level)
	return gx
