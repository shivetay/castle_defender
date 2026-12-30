class_name DesertTerrain
extends RefCounted
## Pustynia w zamku władców pustyni (#1407, ADR 0250) i krzyżowców (#1429, ADR 0252): gotowy zielony teren z TerrainRenderer dostaje kolory piasku
## (Palette.DESERT), a potem zielony brzeg oazy, palmy i suche krzewy. Tylko wygląd: układ mapy, miejsca pod budowę i bitwa
## zostają. Zimą bez śniegu i lodu. Hasze liczą się od rogu terenu zamku, jak w TerrainRenderer.
@warning_ignore_start("integer_division")

## Roślina na całą kratkę 8×8, rysowana zamiast ozdoby z TerrainRenderer.
enum Plant { NONE, PALM, SHRUB }

## Co która kratka piasku przy wodzie (najdalej OASIS_CELLS kratek w poziomie i w pionie) ma palmę.
const PALM_NEAR_WATER := 4
const OASIS_CELLS := 2
## Szerokość zielonego brzegu w pikselach; gęstość spada z odległością od wody.
const OASIS_REACH := 7

const PALM: Array[String] = [
	"..gG.G..",
	".GggGgG.",
	"GgdggdgG",
	"gd.wd.dg",
	"...w....",
	"...mw...",
	"....w...",
	"..kkmkk.",
]
const SHRUB: Array[String] = [
	"s.p.s",
	".tst.",
	"..r..",
]


## Roślina na kratce `c`: palma w miejscu połowy krzaków i gęściej przy wodzie, suchy krzew w miejscu reszty krzaków
## i połowy kęp trawy.
static func plant_at(map: TerrainMap, c: Vector2i) -> Plant:
	if map.get_tile(c) != TerrainMap.Tile.GRASS:
		return Plant.NONE
	var h := _hash(map, c)
	var decor := TerrainRenderer.decor_at(map, c)
	if (decor == TerrainRenderer.Decor.BUSH and h % 2 == 0) or (h % PALM_NEAR_WATER == 0 and _near_water(map, c)):
		return Plant.PALM
	if decor == TerrainRenderer.Decor.BUSH or (decor == TerrainRenderer.Decor.TUFT and h % 2 == 0):
		return Plant.SHRUB
	return Plant.NONE


## Wszystkie rośliny mapy: kratka → rodzaj. Liczone raz na rysowanie terenu.
static func plants(map: TerrainMap) -> Dictionary[Vector2i, Plant]:
	var out: Dictionary[Vector2i, Plant] = {}
	for y in map.size:
		for x in map.size:
			var plant := plant_at(map, Vector2i(x, y))
			if plant != Plant.NONE:
				out[Vector2i(x, y)] = plant
	return out


## Zamienia obraz `img` terenu `map` w pustynię z roślinami `growing` (plants).
static func paint(img: Image, map: TerrainMap, growing: Dictionary[Vector2i, Plant]) -> void:
	TerrainRenderer.recolor(img, _swap())
	for y in map.size:
		for x in map.size:
			_draw_oasis(img, map, Vector2i(x, y))
	for c in growing:
		_draw_plant(img, map, c, growing[c])


## Kolory zielonego terenu → pustyni. Nawierzchnie dróg epok II–VI i drewniany most zostają, ich fugi są z ziemi ścieżek.
static func _swap() -> Dictionary[int, int]:
	var pairs: Array[Array] = []
	for ramps: Array in [[Palette.TERRAIN_GRASS, Palette.DESERT_SAND], [Palette.TERRAIN_PATH, Palette.DESERT_PATH],
			[Palette.TERRAIN_WATER, Palette.DESERT_WATER], [Palette.MASONRY, Palette.DESERT_STONE]]:
		for i in (ramps[0] as Array).size():
			pairs.append([ramps[0][i], ramps[1][i]])
	pairs.append([Palette.TERRAIN_FLOWER[0], Palette.DESERT_GREEN[2]])
	pairs.append([Palette.TERRAIN_FLOWER[1], Palette.DESERT_PATH[3]])
	return TerrainRenderer.swap_of(pairs)


static func _hash(map: TerrainMap, c: Vector2i) -> int:
	var k := c - Vector2i.ONE * map.margin
	return PixelCanvas.hash2(k.x, k.y, map.world_seed + 501)


static func _is_water(map: TerrainMap, c: Vector2i) -> bool:
	return map.in_bounds(c) and map.get_tile(c) == TerrainMap.Tile.WATER


static func _near_water(map: TerrainMap, c: Vector2i) -> bool:
	for y in range(-OASIS_CELLS, OASIS_CELLS + 1):
		for x in range(-OASIS_CELLS, OASIS_CELLS + 1):
			if _is_water(map, c + Vector2i(x, y)):
				return true
	return false


## Zieleń na kratce piasku, która styka się bokiem z wodą: przy samej wodzie ciemna i gęsta, dalej w grudkach 2×2 px.
static func _draw_oasis(img: Image, map: TerrainMap, c: Vector2i) -> void:
	if map.get_tile(c) != TerrainMap.Tile.GRASS:
		return
	var cell := TerrainMap.CELL
	var left := _is_water(map, c + Vector2i.LEFT)
	var right := _is_water(map, c + Vector2i.RIGHT)
	var up := _is_water(map, c + Vector2i.UP)
	var down := _is_water(map, c + Vector2i.DOWN)
	if not (left or right or up or down):
		return
	var green := Palette.DESERT_GREEN
	for y in cell:
		for x in cell:
			var far := cell
			if left:
				far = mini(far, x + 1)
			if right:
				far = mini(far, cell - x)
			if up:
				far = mini(far, y + 1)
			if down:
				far = mini(far, cell - y)
			var k := (c - Vector2i.ONE * map.margin) * cell + Vector2i(x, y)
			if far > OASIS_REACH or PixelCanvas.hash2(k.x >> 1, k.y >> 1, map.world_seed + 502) % 8 < far:
				continue
			var tone := 0 if far == 1 else 1 + PixelCanvas.hash2(k.x, k.y, map.world_seed + 503) % 2
			img.set_pixelv(c * cell + Vector2i(x, y), green[tone])


static func _draw_plant(img: Image, map: TerrainMap, c: Vector2i, plant: Plant) -> void:
	var h := _hash(map, c)
	var at := c * TerrainMap.CELL
	match plant:
		Plant.PALM:
			_stamp(img, at, PALM, h % 3 == 0)
		Plant.SHRUB:
			_stamp(img, at + Vector2i(1 + h % 3, 2), SHRUB, false)


## Wzór z liter od punktu `at`; `flip`: odbicie w poziomie.
static func _stamp(img: Image, at: Vector2i, rows: Array[String], flip: bool) -> void:
	var legend: Dictionary[String, Color] = {
		"d": Palette.DESERT_GREEN[0], "s": Palette.DESERT_GREEN[1], "g": Palette.DESERT_GREEN[2], "G": Palette.DESERT_GREEN[3],
		"t": Palette.DESERT_PATH[1], "p": Palette.DESERT_PATH[2], "r": Palette.DESERT_PATH[0],
		"w": Palette.DESERT_PALM[1], "m": Palette.DESERT_PALM[0], "k": Palette.DESERT_SAND[0],
	}
	for y in rows.size():
		var row := rows[y]
		for x in row.length():
			var ch := row[row.length() - 1 - x if flip else x]
			if legend.has(ch):
				img.set_pixelv(at + Vector2i(x, y), legend[ch])
