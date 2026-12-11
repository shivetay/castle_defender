class_name SnowCover
extends RefCounted
## Śnieg na budynkach motywu zimy (#729, ADR 0142): jedna nakładka na gotowy obraz budynku, dla wszystkich rodzajów
## i epok (także przyszłych). Dachy (rampy dachów, darń wałów) przechodzą w śnieg tonami od drugiego wzwyż, a najciemniejszy
## ton zostaje jako rysunek gonta i kalenicy. Górna krawędź sylwetki (piksel, nad którym nic nie ma) dostaje śnieg.
## Jasne tony drewna i kamienia (deski, blanki, płyty widziane z góry) są przyprószone: najjaśniejszy cały, drugi co
## czwarty piksel. Krawędź ma 2 px (drugi rząd ciemniejszy).
## Nie zmienia przezroczystości, drzwi (TIMBER[0]), proporców, światła okien ani obrysu, więc sylwetka, cień,
## wykrywanie drzwi i flag zostają jak latem. Podwórza z ubitej ziemi przechodzą w ubity śnieg.

## Kolor śniegu na górnej krawędzi sylwetki.
const EDGE := 6


## Śnieg na obrazie budynku (w miejscu).
static func apply(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var swap := _roof_swap()
	var keep := _keep()
	var dust := _dust()
	var edge := TerrainRenderer.pixel_int(Palette.SNOW_GROUND[EDGE])
	var edge2 := TerrainRenderer.pixel_int(Palette.SNOW_GROUND[EDGE - 1])
	var powder := TerrainRenderer.pixel_int(Palette.SNOW_GROUND[EDGE])
	var data := img.get_data().to_int32_array()
	var out := data.duplicate()
	for y in h:
		for x in w:
			var i := y * w + x
			var v := data[i]
			if _alpha(v) == 0 or keep.has(v):
				continue
			if y == 0 or _alpha(data[i - w]) == 0:
				out[i] = edge
				continue
			if y == 1 or _alpha(data[i - 2 * w]) == 0:
				out[i] = edge2
				continue
			var to: Variant = swap.get(v)
			if to != null:
				out[i] = to as int
				continue
			var tone: Variant = dust.get(v)
			if tone != null and ((tone as int) == 3 or (x % 2 == 0 and y % 2 == 0)):
				out[i] = powder
	img.set_data(w, h, false, Image.FORMAT_RGBA8, out.to_byte_array())


## Podwórze z ubitej ziemi (Palette.YARD) jako ubity śnieg (w miejscu).
static func apply_yard(img: Image) -> void:
	var swap := {}
	for i in Palette.YARD.size():
		swap[TerrainRenderer.pixel_int(Palette.YARD[i])] = TerrainRenderer.pixel_int(Palette.TRODDEN_SNOW[i + 1])
	var data := img.get_data().to_int32_array()
	for i in data.size():
		var to: Variant = swap.get(data[i])
		if to != null:
			data[i] = to as int
	img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, data.to_byte_array())


static func _alpha(v: int) -> int:
	return (v >> 24) & 0xff


## Rampy dachów: ton 1 → SNOW_GROUND[5], 2 → SNOW_GROUND[6], 3 → biel; ton 0 zostaje.
static func _roof_swap() -> Dictionary:
	var to: Array[Color] = [Palette.SNOW_GROUND[5], Palette.SNOW_GROUND[6], Palette.SNOW[3]]
	var out := {}
	for ramp: Array[Color] in [Palette.ROOF_THATCH, Palette.ROOF_SHINGLE, Palette.ROOF_MANOR, Palette.ROOF_GONT,
			Palette.ROOF_TILE_DARK, Palette.ROOF_SLATE]:
		for i in range(1, ramp.size()):
			out[TerrainRenderer.pixel_int(ramp[i])] = TerrainRenderer.pixel_int(to[mini(i - 1, to.size() - 1)])
	for i in range(1, Palette.TURF_DARK.size()):
		out[TerrainRenderer.pixel_int(Palette.TURF_DARK[i])] = TerrainRenderer.pixel_int(to[i - 1])
	return out


## Jasne tony drewna i kamienia do przyprószenia: kolor → ton (2 albo 3).
static func _dust() -> Dictionary:
	var out := {}
	for ramp: Array[Color] in [Palette.TIMBER, Palette.MASONRY, Palette.STONE_DARK, Palette.LIMESTONE_DARK,
			Palette.STONE_COLD, Palette.SANDSTONE_DARK, Palette.BRICK_CURTAIN]:
		for i in range(2, ramp.size()):
			out[TerrainRenderer.pixel_int(ramp[i])] = i
	return out


## Kolory, których śnieg nie rusza: drzwi, proporce, światło okien, obrys.
static func _keep() -> Dictionary:
	var out := {}
	var cols: Array[Color] = [Palette.TIMBER[0], Palette.BUILDING_OUTLINE]
	cols.append_array(Palette.BUILDING_FLAGS)
	cols.append_array(Palette.WINDOW_GLOW)
	for c in cols:
		out[TerrainRenderer.pixel_int(c)] = true
	return out
