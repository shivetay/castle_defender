class_name TerrainMap
extends RefCounted
## Teren zamku: siatka kratek 8×8 px z typem podłoża i wysokością (odcień trawy).
## Generator jest deterministyczny: ten sam seed zawsze daje ten sam teren. Logika jest
## na liczbach całkowitych, żeby wynik nie zależał od platformy (ważne przy PvP).
@warning_ignore_start("integer_division")

enum Tile { GRASS, PATH, WATER, BRIDGE }

## Teren zamku (#1364, ADR 0240): tylko tu się buduje i tylko te kratki (0..63) zna zapis zamku i serwer.
const CORE_SIZE := 64
## Pas dzikiego terenu z każdej strony: miejsce na obóz wroga, bez zabudowy, stanowisk, pułapek i patroli.
const MARGIN := 4
## Cała mapa w grze i w bitwie. Kratka mapy to kratka zapisu przesunięta o MARGIN.
const SIZE := CORE_SIZE + 2 * MARGIN
const CELL := 8
## Progi wysokości dla 4 odcieni trawy (wysokość 0..~1100).
const LEVELS: Array[int] = [300, 550, 800]
const HILL_RADIUS := 24
const HILL_BONUS := 600

var size: int
## Szerokość pasa bez zabudowy z każdej strony (MARGIN; 0 dla samego terenu zamku i dla terenów budowanych ręcznie).
var margin := 0
var world_seed: int
var tiles: PackedByteArray
var heights: PackedByteArray


## Mapa zamku: teren z generate_core pośrodku i pas MARGIN kratek dookoła, przez który biegnie dalej rzeka i drogi.
static func generate(map_seed: int) -> TerrainMap:
	var core := generate_core(map_seed)
	var map := TerrainMap.new()
	map.size = SIZE
	map.margin = MARGIN
	map.world_seed = map_seed
	map.tiles.resize(SIZE * SIZE)
	map.heights.resize(SIZE * SIZE)
	map._make_hill()
	for y in CORE_SIZE:
		for x in CORE_SIZE:
			map.tiles[(y + MARGIN) * SIZE + x + MARGIN] = core.tiles[y * CORE_SIZE + x]
	map._extend_edges()
	return map


## Sam teren zamku, bez pasa: 64×64 kratki, od zawsze te same dla danego seeda. Na nim stoi ocena seeda (WorldSeed),
## żeby pas nie zmienił terenu istniejących zamków.
static func generate_core(map_seed: int) -> TerrainMap:
	var map := TerrainMap.new()
	map.size = CORE_SIZE
	map.world_seed = map_seed
	map.tiles.resize(CORE_SIZE * CORE_SIZE)
	map.heights.resize(CORE_SIZE * CORE_SIZE)
	map._make_hill()
	var rng := RandomNumberGenerator.new()
	rng.seed = PixelCanvas.hash2(map_seed, 17, 0x5eed)
	var river_west := rng.randi_range(0, 1) == 0
	map._make_river(rng, river_west)
	map._make_paths(rng, river_west)
	map.ensure_crossing()
	return map


## Kratki terenu zamku na mapie, bez pasa: tylko tu wolno budować i stawiać obronę.
func core_rect() -> Rect2i:
	return Rect2i(0, 0, size, size).grow(-margin)


## Czy kratka leży na terenie zamku, a nie w pasie albo poza mapą.
func in_core(c: Vector2i) -> bool:
	return c.x >= margin and c.y >= margin and c.x < size - margin and c.y < size - margin


## Kratka mapy z kratki zapisu (0..63: zapis zamku, układ obrony, dane z serwera). Kratka ujemna to „brak” i zostaje bez zmian.
static func from_save(c: Vector2i) -> Vector2i:
	return c if c.x < 0 or c.y < 0 else c + Vector2i.ONE * MARGIN


## Kratka zapisu z kratki mapy (odwrotność from_save).
static func to_save(c: Vector2i) -> Vector2i:
	return c if c.x < 0 or c.y < 0 else c - Vector2i.ONE * MARGIN


## Prostokąt mapy z prostokąta w kratkach zapisu.
static func rect_from_save(r: Rect2i) -> Rect2i:
	return Rect2i(r.position + Vector2i.ONE * MARGIN, r.size)


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size and c.y < size


func get_tile(c: Vector2i) -> int:
	return tiles[c.y * size + c.x]


func get_height(c: Vector2i) -> int:
	return heights[c.y * size + c.x]


## Czy na kratce wolno budować (tylko trawa na terenie zamku; pas, ścieżki, woda i mosty są wolne od zabudowy).
func is_buildable(c: Vector2i) -> bool:
	return in_core(c) and get_tile(c) == Tile.GRASS


## Czy jednostka może stanąć na kratce (#248): na mapie i nie w wodzie. Most jest lądem.
func is_walkable(c: Vector2i) -> bool:
	return in_bounds(c) and get_tile(c) != Tile.WATER


## Czy cały ląd (trawa, ścieżki, mosty) łączy się bokami kratek, czyli czy rzeka nie odcina żadnego
## kawałka mapy (#248). Przez wodę nikt nie przechodzi, więc brzegi łączy tylko most.
func land_connected() -> bool:
	var start := Vector2i(-1, -1)
	var land := 0
	for i in tiles.size():
		if tiles[i] != Tile.WATER:
			land += 1
			if start.x < 0:
				start = Vector2i(i % size, i / size)
	if land == 0:
		return true
	var seen := PackedByteArray()
	seen.resize(tiles.size())
	seen[start.y * size + start.x] = 1
	var queue: Array[Vector2i] = [start]
	var reached := 1
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var n := c + d
			if not is_walkable(n) or seen[n.y * size + n.x] != 0:
				continue
			seen[n.y * size + n.x] = 1
			reached += 1
			queue.append(n)
	return reached == land


## Gwarancja przejścia (#248): gdy rzeka odcina część lądu, wodę w wierszu grodu przykrywa most.
## Ścieżka do rzeki zwykle już go daje, więc dla zwykłych seedów teren się nie zmienia (ten sam seed,
## ten sam teren). Zwraca true tylko wtedy, gdy most został dołożony i ląd jest już spójny.
func ensure_crossing() -> bool:
	if land_connected():
		return false
	var y := center().y
	var changed := false
	for x in size:
		if tiles[y * size + x] == Tile.WATER:
			tiles[y * size + x] = Tile.BRIDGE
			changed = true
	return changed and land_connected()


## Środek wzgórza, na którym stoi gród.
func center() -> Vector2i:
	return Vector2i(size / 2, size / 2)


func _set_tile(c: Vector2i, tile: int) -> void:
	if not in_bounds(c):
		return
	var i := c.y * size + c.x
	if tile == Tile.PATH and tiles[i] == Tile.WATER:
		tile = Tile.BRIDGE
	if tiles[i] == Tile.BRIDGE:
		return
	tiles[i] = tile


## Wzgórze: dwie oktawy szumu wartości plus łagodne wzniesienie pośrodku mapy.
func _make_hill() -> void:
	var mid := center()
	var r2 := HILL_RADIUS * HILL_RADIUS
	for y in size:
		for x in size:
			# szum liczy się od rogu terenu zamku, więc pas ma kratki ujemne i nie zmienia wysokości pośrodku
			var n := (_value_noise(x - margin, y - margin, 16) * 2 + _value_noise(x - margin, y - margin, 8)) / 3
			var d := Vector2i(x, y) - mid
			var bonus := maxi(0, r2 - (d.x * d.x + d.y * d.y)) * HILL_BONUS / r2
			var h := n / 2 + bonus
			var level := 0
			for t in LEVELS:
				if h >= t:
					level += 1
			heights[y * size + x] = level
			tiles[y * size + x] = Tile.GRASS


## Szum wartości 0..1023 z interpolacją dwuliniową na liczbach całkowitych. Kratki mogą być ujemne (pas).
func _value_noise(x: int, y: int, step: int) -> int:
	var fx := posmod(x, step)
	var fy := posmod(y, step)
	var lx := (x - fx) / step
	var ly := (y - fy) / step
	var a := PixelCanvas.hash2(lx, ly, world_seed) % 1024
	var b := PixelCanvas.hash2(lx + 1, ly, world_seed) % 1024
	var c := PixelCanvas.hash2(lx, ly + 1, world_seed) % 1024
	var d := PixelCanvas.hash2(lx + 1, ly + 1, world_seed) % 1024
	var top := a * (step - fx) + b * fx
	var bottom := c * (step - fx) + d * fx
	return (top * (step - fy) + bottom * fy) / (step * step)


## Przedłuża rzekę i drogi z krawędzi terenu zamku prosto przez pas do krawędzi mapy. Droga, która na krawędzi ma dwie
## kratki obok siebie (zakręt), idzie dalej tylko pierwszą z nich: tą, od której startuje atak (BotCastle.edge_road).
func _extend_edges() -> void:
	var last := size - 1 - margin
	for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var along := Vector2i(absi(side.y), absi(side.x))
		var from := (Vector2i(margin, margin) if side.x + side.y < 0 else Vector2i(last, last)) * side.abs()
		var road := false
		for i in range(margin, last + 1):
			var c := from + along * i
			var tile := get_tile(c)
			if tile == Tile.GRASS or tile == Tile.BRIDGE or (tile == Tile.PATH and road):
				continue
			road = road or tile == Tile.PATH
			for k in range(1, margin + 1):
				tiles[(c.y + side.y * k) * size + c.x + side.x * k] = tile


## Rzeka szerokości 2 kratek płynie z północy na południe z boku wzgórza.
func _make_river(rng: RandomNumberGenerator, west: bool) -> void:
	var lo := 3 if west else size - 19
	var hi := 17 if west else size - 5
	var x := rng.randi_range(lo + 3, hi - 3)
	for y in size:
		_set_tile(Vector2i(x, y), Tile.WATER)
		_set_tile(Vector2i(x + 1, y), Tile.WATER)
		x = clampi(x + rng.randi_range(-1, 1), lo, hi)


## Dwie ścieżki od grodu: na południe do krawędzi mapy i w stronę rzeki (przez most).
func _make_paths(rng: RandomNumberGenerator, river_west: bool) -> void:
	var mid := center()
	_walk_path(rng, mid + Vector2i(0, 4), Vector2i(0, 1))
	_walk_path(rng, mid + Vector2i(-4 if river_west else 4, 0), Vector2i(-1 if river_west else 1, 0))


## Ścieżka idzie w kierunku `dir` i co kilka kratek skręca o jedną w bok. Kratki przy skręcie
## łączą się bokami, więc ścieżka nie ma dziur.
func _walk_path(rng: RandomNumberGenerator, start: Vector2i, dir: Vector2i) -> void:
	var side := Vector2i(dir.y, dir.x)
	var c := start
	var mid := center()
	var step := 0
	while in_bounds(c):
		_set_tile(c, Tile.PATH)
		step += 1
		if step % 3 == 0:
			var turn := rng.randi_range(-1, 1)
			var next := c + side * turn
			# ścieżka nie odpływa dalej niż 6 kratek od osi grodu
			var off := next - mid
			if absi(off.x * side.x + off.y * side.y) <= 6:
				c = next
				_set_tile(c, Tile.PATH)
		c += dir
