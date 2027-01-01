class_name CherryTerrain
extends RefCounted
## Kwitnące wiśnie na zielonym terenie władców Japonii (#1453, ADR 0254): zastępują część ozdób z TerrainRenderer. Tylko
## wygląd: układ mapy, miejsca pod budowę i bitwa zostają. Zimą ich nie ma, teren jest wtedy zwykły, pod śniegiem.
@warning_ignore_start("integer_division")

## Co który krzak i co która kępa trawy jest wiśnią; reszta zostaje jak na zwykłym terenie.
const BUSHES := 2
const TUFTS := 6

## Drzewa na całą kratkę 8×8: rozłożysta i wąska korona.
const TREES: Array = [
	[
		"..lL.l..",
		".lLLlml.",
		"lLlmLlmd",
		"mlLlmmld",
		".dmwmdd.",
		"...wk.p.",
		".p.wk...",
		"..gkkg..",
	],
	[
		"...Ll...",
		"..lLlm..",
		".lLlmld.",
		".mlLmmd.",
		"..dmwd..",
		".p.wk...",
		"...wk.p.",
		"..gkkg..",
	],
]


## Czy na kratce `c` rośnie wiśnia.
static func grows_at(map: TerrainMap, c: Vector2i) -> bool:
	match TerrainRenderer.decor_at(map, c):
		TerrainRenderer.Decor.BUSH:
			return _hash(map, c) % BUSHES == 0
		TerrainRenderer.Decor.TUFT:
			return _hash(map, c) % TUFTS == 0
	return false


static func _hash(map: TerrainMap, c: Vector2i) -> int:
	var k := c - Vector2i.ONE * map.margin
	return PixelCanvas.hash2(k.x, k.y, map.world_seed + 511)


## Wiśnia na kratce `c` gotowego zielonego terenu `img`.
static func draw(img: Image, map: TerrainMap, c: Vector2i) -> void:
	var h := _hash(map, c) / TUFTS
	var rows: Array = TREES[h % TREES.size()]
	var flip := (h / TREES.size()) % 2 == 0
	var legend: Dictionary[String, Color] = {
		"d": Palette.CHERRY[0], "m": Palette.CHERRY[1], "l": Palette.CHERRY[2], "L": Palette.CHERRY[3], "p": Palette.CHERRY[2],
		"w": Palette.WOOD[1], "k": Palette.WOOD[0], "g": Palette.TERRAIN_GRASS[map.get_height(c)],
	}
	for y in rows.size():
		var row := rows[y] as String
		for x in row.length():
			var ch := row[row.length() - 1 - x if flip else x]
			if legend.has(ch):
				img.set_pixelv(c * TerrainMap.CELL + Vector2i(x, y), legend[ch])
