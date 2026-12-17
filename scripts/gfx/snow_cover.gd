class_name SnowCover
extends RefCounted
## Śnieg na budynkach motywu zimy (#729, ADR 0143): jedna nakładka na gotowy obraz budynku, dla wszystkich rodzajów
## i epok (także przyszłych). Dachy (rampy dachów, darń wałów) przechodzą w śnieg tonami od drugiego wzwyż, a najciemniejszy
## ton zostaje jako rysunek gonta i kalenicy. Górna krawędź sylwetki (piksel, nad którym nic nie ma) dostaje śnieg.
## Jasne tony drewna i kamienia (deski, blanki, płyty widziane z góry) są przyprószone: najjaśniejszy cały, drugi co
## czwarty piksel. Krawędź ma 2 px (drugi rząd ciemniejszy).
## Nie zmienia przezroczystości, drzwi (TIMBER[0]), proporców, światła okien ani obrysu, więc sylwetka, cień,
## wykrywanie drzwi i flag zostają jak latem. Podwórza z ubitej ziemi przechodzą w ubity śnieg.

## Kolor śniegu na górnej krawędzi sylwetki.
const EDGE := 6

## Słowniki kolorów (int32 pikseli RGBA8), budowane raz przy pierwszym użyciu.
static var _swap_map: Dictionary = {}
static var _keep_map: Dictionary = {}
static var _dust_map: Dictionary = {}


## Śnieg na obrazie budynku (w miejscu). `open_top`: górny brzeg obrazu to niebo; fałsz dla muru ciągnącego się
## na północ i przybudówki opartej o mur od północy, żeby styk kratek nie dostał pasa śniegu.
## `edges`: śnieg na krawędziach sylwetki; fałsz dla uszkodzonych budynków, żeby gruz w wyrwach nie bielał.
## Piksele półprzezroczyste (cienie w obrazie) zostają.
static func apply(img: Image, open_top: bool = true, edges: bool = true) -> void:
	_build_maps()
	var w := img.get_width()
	var h := img.get_height()
	var edge := TerrainRenderer.pixel_int(Palette.SNOW_GROUND[EDGE])
	var edge2 := TerrainRenderer.pixel_int(Palette.SNOW_GROUND[EDGE - 1])
	var data := img.get_data().to_int32_array()
	var out := data.duplicate()
	for y in h:
		for x in w:
			var i := y * w + x
			var v := data[i]
			if _alpha(v) != 255 or _keep_map.has(v):
				continue
			if edges and (_sky(data, i, w, 1, open_top) or _sky(data, i, w, 2, open_top)):
				out[i] = edge if _sky(data, i, w, 1, open_top) else edge2
				continue
			var to: Variant = _swap_map.get(v)
			if to != null:
				out[i] = to as int
				continue
			var tone: Variant = _dust_map.get(v)
			if tone != null and ((tone as int) == 1 or (x % 2 == 0 and y % 2 == 0)):
				out[i] = edge
	img.set_data(w, h, false, Image.FORMAT_RGBA8, out.to_byte_array())


## Czy `up` pikseli nad pikselem `i` jest niebo: przezroczysty piksel albo (przy `open_top`) brzeg obrazu.
static func _sky(data: PackedInt32Array, i: int, w: int, up: int, open_top: bool) -> bool:
	var j := i - up * w
	if j < 0:
		return open_top
	return _alpha(data[j]) == 0


## Śnieg na brzegach fosy (w miejscu): `thick` px (1 albo 2) przy każdym boku bez sąsiedniej fosy (bit `mask` nie
## ustawiony), drugi rząd ciemniejszy. Fosa wypełnia całą kratkę, więc krawędź sylwetki z `apply` dawałaby pas tylko od północy.
static func apply_rim(img: Image, mask: int, thick: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			var depth := thick
			if mask & BuildingTypes.N == 0:
				depth = mini(depth, y)
			if mask & BuildingTypes.S == 0:
				depth = mini(depth, h - 1 - y)
			if mask & BuildingTypes.W == 0:
				depth = mini(depth, x)
			if mask & BuildingTypes.E == 0:
				depth = mini(depth, w - 1 - x)
			if depth < thick:
				img.set_pixel(x, y, Palette.SNOW_GROUND[EDGE - depth])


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


static func _build_maps() -> void:
	if not _swap_map.is_empty():
		return
	_swap_map = _roof_swap()
	_keep_map = _keep()
	_dust_map = _dust()


## Rampy dachów: ton 1 → SNOW_GROUND[5], 2 → SNOW_GROUND[6], 3 → biel; ton 0 zostaje. Darń wałów i bastionów
## oraz trawa na wałach przechodzą w śnieg całe (trawa tonami jak podłoże w TerrainRenderer.winterize).
static func _roof_swap() -> Dictionary:
	var to: Array[Color] = [Palette.SNOW_GROUND[5], Palette.SNOW_GROUND[6], Palette.SNOW[3]]
	var out := {}
	for ramp: Array[Color] in [Palette.ROOF_THATCH, Palette.ROOF_SHINGLE, Palette.ROOF_MANOR, Palette.ROOF_GONT,
			Palette.ROOF_TILE_DARK, Palette.ROOF_SLATE, Palette.THATCH]:
		for i in range(1, ramp.size()):
			out[TerrainRenderer.pixel_int(ramp[i])] = TerrainRenderer.pixel_int(to[mini(i - 1, to.size() - 1)])
	for turf: Array[Color] in [Palette.TURF_DARK, Palette.TURF_FRESH]:
		for i in range(1, turf.size()):
			out[TerrainRenderer.pixel_int(turf[i])] = TerrainRenderer.pixel_int(to[i - 1])
	for i in Palette.TURF.size():
		out[TerrainRenderer.pixel_int(Palette.TURF[i])] = TerrainRenderer.pixel_int(Palette.SNOW_GROUND[5 + i])
	for i in Palette.TERRAIN_GRASS.size():
		out[TerrainRenderer.pixel_int(Palette.TERRAIN_GRASS[i])] = TerrainRenderer.pixel_int(Palette.SNOW_GROUND[i])
	return out


## Jasne tony drewna i kamienia do przyprószenia: kolor → 1 (najjaśniejszy, cały) albo 2 (drugi, co czwarty piksel).
static func _dust() -> Dictionary:
	var out := {}
	for ramp: Array[Color] in [Palette.TIMBER, Palette.MASONRY, Palette.STONE_DARK, Palette.LIMESTONE_DARK,
			Palette.STONE_COLD, Palette.SANDSTONE_DARK, Palette.BRICK_CURTAIN, Palette.LIMESTONE, Palette.GREY_STONE,
			Palette.SANDSTONE, Palette.BRICK_RED, Palette.WARM_LIMESTONE_DARK]:
		var n := ramp.size()
		out[TerrainRenderer.pixel_int(ramp[n - 1])] = 1
		if n >= 3:
			out[TerrainRenderer.pixel_int(ramp[n - 2])] = 2
	return out


## Kolory, których śnieg nie rusza: drzwi, proporce, światło okien, obrys, cień i gruz w wyrwach.
static func _keep() -> Dictionary:
	var out := {}
	var cols: Array[Color] = [Palette.TIMBER[0], Palette.BUILDING_OUTLINE, Palette.SHADOW, Palette.EARTH[0],
			Palette.YARD[0]]
	cols.append_array(Palette.BUILDING_FLAGS)
	cols.append_array(Palette.WINDOW_GLOW)
	for c in cols:
		out[TerrainRenderer.pixel_int(c)] = true
	return out
