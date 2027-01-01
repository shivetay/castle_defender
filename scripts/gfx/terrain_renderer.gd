class_name TerrainRenderer
extends RefCounted
## Rysuje TerrainMap do jednego obrazu (kratka 8×8 px) w kolorach podłoża Palette.TERRAIN (#667, ADR 0068).
## Nawierzchnia dróg i most zależą od epoki zamku (ADR 0069): ziemia, żwir z koleinami, bruk, płyty;
## most drewniany w epokach I–II, kamienny z balustradą w III–IV. Reszta terenu jest w każdej epoce ta sama.
## Kafelki bazowe (trawa każdej wysokości, ścieżka wzdłuż osi, płytka i głęboka woda) powstają raz,
## a potem kopiuje się je przez blit_rect. Piksel po pikselu liczone są tylko kratki na styku wysokości
## (poszarpane przejście z cieniem stoku i jasną krawędzią), brzegi ścieżek i wody, mosty oraz drobne
## ozdoby, dzięki czemu mapa 576×576 px generuje się bez widocznego przycięcia.
## Hasze wyglądu liczą się od rogu terenu zamku (_seed_cell), więc pas dookoła (#1364) nie zmienił wyglądu istniejących
## zamków. Sam pas jest gęściej zarośnięty (STRIP_*), żeby było widać, że to dziki teren.
## Siatkę budowy (krzyżyki na rogach kratek trawy) rysuje osobno build_grid, jako warstwę nad terenem.
## Zamek Saladyna i Al-Mansura stoi na pustyni (DesertTerrain, #1407, ADR 0250).
## Zimą (motyw z panelu admina, #729, ADR 0143) gotowy obraz przechodzi przez winterize: trawa pod śniegiem,
## ścieżki i żwir z ubitego śniegu, woda skuta lodem, śnieg na najjaśniejszych kamieniach. Tylko wygląd.
@warning_ignore_start("integer_division")

const VARIANTS := 8
## Kafelki gęstych płatów ciemniejszej trawy (na rzadkich obszarach z seeda), po VARIANTS zwykłych.
const PATCH_VARIANTS := 4
const TILES_PER_LEVEL := VARIANTS + PATCH_VARIANTS
## Liczba wysokości trawy (odcieni): progi TerrainMap.LEVELS dzielą teren na 4 poziomy.
const LEVELS := 4
## Bloki 2×2 px na bok kratki: poziom trawy na zboczu liczy się na blok, żeby przejście szło grudkami.
const BLOCKS := 4
## Co która kratka trawy (z 100) dostaje ozdobę: kępkę, kwiatki, kamienie, krzak albo suchą łatę.
const DECOR_TUFT := 10
const DECOR_FLOWERS := 15
const DECOR_STONE := 18
const DECOR_BUSH := 21
const DECOR_DRY := 24
## To samo na pasie dookoła zamku (#1364): bez kwiatków i suchych łat, za to dużo kęp, kamieni i krzaków.
const STRIP_TUFT := 18
const STRIP_STONE := 24
const STRIP_BUSH := 42
## Krycie krzyżyków siatki budowy: najciemniejsza trawa położona na teren, więc krzyżyk jest zawsze
## o ton ciemniejszy od trawy pod nim, także na zboczach.
const GRID_ALPHA := 0.6

## Bok wzoru bruku i płyt (epoki III–IV). Wzór jest okresowy, a kratka drogi bierze z niego wycinek
## według swojej pozycji na mapie, więc kamienie przechodzą przez granice kratek bez szwów.
const SURFACE := 48
## Pierwsza epoka (0 = I) z kamiennym mostem.
const STONE_BRIDGE_AGE := 2

## Ile pikseli brzegu ścieżki zarasta trawą, według hasha odcinka (0, 1 albo 2).
const EATEN: Array[int] = [0, 1, 1, 2]

enum Decor { NONE, TUFT, FLOWERS, STONE, BUSH, DRY }
## Kierunek kolein ścieżki: brak (zakręt, skrzyżowanie), wzdłuż x albo wzdłuż y.
enum Axis { NONE, ALONG_X, ALONG_Y }


## Wypełnienie dróg jednej epoki: kafelki 8×8 po osi i wariancie (epoki I–II) albo okresowy wzór
## (epoki III–IV). Z niego biorą piksele kratki drogi i wklęsłe narożniki na trawie obok.
class RoadArt:
	var age := 0
	var tiles: Array[Image] = []
	var surface: Image

	func _init(road_age: int) -> void:
		age = road_age
		if age >= 2:
			surface = TerrainRenderer._stone_surface(age)
			return
		for axis in 3:
			for v in VARIANTS:
				tiles.append(TerrainRenderer._path_tile(axis, v) if age == 0 else TerrainRenderer._gravel_tile(axis, v))

	## Miejsce we wzorze nawierzchni dla piksela mapy `p`.
	static func _at(map: TerrainMap, p: Vector2i) -> Vector2i:
		var k := p - TerrainRenderer._seed_shift(map)
		return Vector2i(posmod(k.x, SURFACE), posmod(k.y, SURFACE))

	## Wklejenie wypełnienia kratki drogi `c`.
	func blit(img: Image, map: TerrainMap, c: Vector2i) -> void:
		var cell := TerrainMap.CELL
		var src := Rect2i(0, 0, cell, cell)
		if surface != null:
			src.position = _at(map, c * cell)
			img.blit_rect(surface, src, c * cell)
		else:
			img.blit_rect(tiles[TerrainRenderer._path_axis(map, c) * VARIANTS + TerrainRenderer._variant(map, c)], src, c * cell)

	## Kolor drogi w pikselu mapy `p`, tak jakby kratka `c` (droga) sięgała do niego.
	func pixel(map: TerrainMap, c: Vector2i, p: Vector2i) -> Color:
		if surface != null:
			return surface.get_pixelv(_at(map, p))
		return tiles[TerrainRenderer._path_axis(map, c) * VARIANTS + TerrainRenderer._variant(map, c)].get_pixel(p.x & 7, p.y & 7)


## Teren w epoce zamku `age` (0 = I): od niej zależą tylko drogi i most. `winter`: zimowe podłoże.
## `desert`: pustynia (Rulers.has_desert), także zimą bez śniegu. `cherries`: kwitnące wiśnie (Rulers.has_cherries), latem.
static func render(map: TerrainMap, age: int = 0, winter: bool = false, desert: bool = false,
		cherries: bool = false) -> Image:
	age = clampi(age, 0, Ages.COUNT - 1)
	var cell := TerrainMap.CELL
	var img := Image.create(map.size * cell, map.size * cell, false, Image.FORMAT_RGBA8)
	var grass: Array[Image] = []
	var grass_px: Array[PackedColorArray] = []
	var grass_rgba := PackedInt32Array()
	for level in LEVELS:
		for v in TILES_PER_LEVEL:
			var tile := _grass_tile(level, v)
			grass.append(tile)
			var px := PackedColorArray()
			for y in cell:
				for x in cell:
					px.append(tile.get_pixel(x, y))
			grass_px.append(px)
			grass_rgba.append_array(tile.get_data().to_int32_array())
	var road := RoadArt.new(age)
	var waters: Array[Image] = []
	for v in VARIANTS:
		waters.append(_water_tile(v))
	var src := Rect2i(0, 0, cell, cell)
	var slopes: Array[Vector2i] = []
	for y in map.size:
		for x in map.size:
			var c := Vector2i(x, y)
			var v := _variant(map, c)
			var at := c * cell
			match map.tiles[y * map.size + x]:
				TerrainMap.Tile.GRASS:
					if _on_slope(map, c):
						slopes.append(c)
					else:
						img.blit_rect(grass[_grass_index(map, c, map.get_height(c))], src, at)
				TerrainMap.Tile.PATH:
					road.blit(img, map, c)
				TerrainMap.Tile.WATER:
					img.blit_rect(waters[v], src, at)
				TerrainMap.Tile.BRIDGE:
					_draw_bridge(img, map, c, age)
	_draw_slopes(img, map, slopes, grass_rgba, _levels(map, slopes, _slope_jitter(map)))
	for y in map.size:
		for x in map.size:
			_draw_edges(img, map, Vector2i(x, y), grass_px, road)
	# na pustyni część ozdób zastępują palmy i suche krzewy
	var plants: Dictionary[Vector2i, DesertTerrain.Plant] = {}
	if desert:
		plants = DesertTerrain.plants(map)
	for y in map.size:
		for x in map.size:
			var c := Vector2i(x, y)
			if cherries and not winter and CherryTerrain.grows_at(map, c):
				CherryTerrain.draw(img, map, c)
			elif not plants.has(c):
				_draw_decor(img, map, c)
	if desert:
		DesertTerrain.paint(img, map, plants)
	elif winter:
		winterize(img)
	return img


## Zamiana kolorów podłoża z lata na zimowe (Palette.WINTER_TERRAIN). Most, kamyki i obrys zostają.
static func winterize(img: Image) -> void:
	recolor(img, _winter_swap())


## Zamiana kolorów obrazu według `swap` (z swap_of), w jednym przebiegu po jego danych.
static func recolor(img: Image, swap: Dictionary[int, int]) -> void:
	assert(img.get_format() == Image.FORMAT_RGBA8, "recolor: tylko obraz RGBA8 z render()")
	var data := img.get_data().to_int32_array()
	for i in data.size():
		var to: Variant = swap.get(data[i])
		if to != null:
			data[i] = to as int
	img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, data.to_byte_array())


## Kolory lata → zimy.
static func _winter_swap() -> Dictionary[int, int]:
	var pairs: Array[Array] = []
	for i in Palette.TERRAIN_GRASS.size():
		pairs.append([Palette.TERRAIN_GRASS[i], Palette.SNOW_GROUND[i]])
	for i in Palette.TERRAIN_PATH.size():
		pairs.append([Palette.TERRAIN_PATH[i], Palette.TRODDEN_SNOW[i]])
	for i in Palette.TERRAIN_WATER.size():
		pairs.append([Palette.TERRAIN_WATER[i], Palette.ICE[i]])
	pairs.append([Palette.TERRAIN_FLOWER[0], Palette.SNOW_GROUND[5]])
	pairs.append([Palette.TERRAIN_FLOWER[1], Palette.SNOW_GROUND[4]])
	# żwir: baza i jasny ton jak ubity śnieg, koleina najciemniejsza
	pairs.append([Palette.TERRAIN_GRAVEL[0], Palette.TRODDEN_SNOW[1]])
	pairs.append([Palette.TERRAIN_GRAVEL[1], Palette.TRODDEN_SNOW[2]])
	pairs.append([Palette.TERRAIN_GRAVEL[2], Palette.TRODDEN_SNOW[3]])
	pairs.append([Palette.TERRAIN_GRAVEL[3], Palette.TRODDEN_SNOW[0]])
	pairs.append([Palette.TERRAIN_COBBLE[3], Palette.SNOW_GROUND[6]])
	pairs.append([Palette.TERRAIN_SLAB[3], Palette.SNOW_GROUND[6]])
	return swap_of(pairs)


## Słownik zamiany z par [stary kolor, nowy kolor], oba jako int32 pikseli RGBA8 (jak w PackedInt32Array obrazu).
static func swap_of(pairs: Array[Array]) -> Dictionary[int, int]:
	var out: Dictionary[int, int] = {}
	for p in pairs:
		out[pixel_int(p[0] as Color)] = pixel_int(p[1] as Color)
	return out


## Kolor jako int32 piksela RGBA8 (bajty R, G, B, A; liczba ze znakiem, jak w to_int32_array).
static func pixel_int(c: Color) -> int:
	var v := c.to_abgr32()
	return v - (1 << 32) if v >= (1 << 31) else v


## Siatka budowy (#667, ADR 0068): przezroczysty obraz wielkości mapy z krzyżykiem na każdym rogu kratek
## (piksel rogu i po 1 px w każdą stronę). Piksel krzyżyka stoi tylko na kratce trawy terenu zamku, bo tylko na niej
## wolno budować, a granicę z pasem (#1364) obrysowuje linia. Powstaje raz z mapy; gra pokazuje ją wyłącznie
## w trybie budowy (Hud.build_grid_visible). Na pustyni (`desert`) jest w kolorze cienia wydmy.
static func build_grid(map: TerrainMap, desert: bool = false) -> Image:
	var cell := TerrainMap.CELL
	var img := Image.create(map.size * cell, map.size * cell, false, Image.FORMAT_RGBA8)
	var col := Color(Palette.DESERT_SAND[0] if desert else Palette.TERRAIN_GRASS[0], GRID_ALPHA)
	var last := map.size * cell - 1
	for cy in map.size + 1:
		for cx in map.size + 1:
			var q := Vector2i(cx, cy) * cell
			for d: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var p := q + d
				if p.x < 0 or p.y < 0 or p.x > last or p.y > last:
					continue
				if map.is_buildable(Vector2i(p.x / cell, p.y / cell)):
					img.set_pixelv(p, col)
	if map.margin > 0:
		_draw_border(img, map, Palette.DESERT_SAND[0] if desert else Palette.THATCH[2])
	return img


## Linia 1 px po zewnętrznej stronie terenu zamku: dalej nie wolno budować (#1364).
static func _draw_border(img: Image, map: TerrainMap, col: Color) -> void:
	var core := map.core_rect()
	var r := Rect2i(core.position * TerrainMap.CELL, core.size * TerrainMap.CELL).grow(1)
	img.fill_rect(Rect2i(r.position, Vector2i(r.size.x, 1)), col)
	img.fill_rect(Rect2i(r.position.x, r.end.y - 1, r.size.x, 1), col)
	img.fill_rect(Rect2i(r.position, Vector2i(1, r.size.y)), col)
	img.fill_rect(Rect2i(r.end.x - 1, r.position.y, 1, r.size.y), col)


## Czy piksel (lx, ly) w kratce leży na krzyżyku siatki budowy (róg kratki albo 1 px obok rogu).
static func is_grid_pixel(lx: int, ly: int) -> bool:
	var last := TerrainMap.CELL - 1
	var corner_x := lx == 0 or lx == 1 or lx == last
	var corner_y := ly == 0 or ly == 1 or ly == last
	return (lx == 0 and corner_y) or (ly == 0 and corner_x)


## Kratka `c` liczona od rogu terenu zamku: z niej idą wszystkie hasze wyglądu kratki.
static func _seed_cell(map: TerrainMap, c: Vector2i) -> Vector2i:
	return c - Vector2i.ONE * map.margin


## Przesunięcie rogu terenu zamku na mapie w pikselach, dla haszy liczonych z piksela.
static func _seed_shift(map: TerrainMap) -> Vector2i:
	return Vector2i.ONE * map.margin * TerrainMap.CELL


static func _variant(map: TerrainMap, c: Vector2i) -> int:
	c = _seed_cell(map, c)
	return PixelCanvas.hash2(c.x, c.y, map.world_seed + 11) % VARIANTS


## Indeks kafelka trawy kratki `c` na wysokości `level`: zwykły wariant albo gęsty płat. Płaty to
## suma dwóch przesuniętych siatek bloków 2×2 kratek z seeda, więc mają nieregularne kształty.
static func _grass_index(map: TerrainMap, c: Vector2i, level: int) -> int:
	var s := map.world_seed
	var v := _variant(map, c)
	c = _seed_cell(map, c)
	var patch := PixelCanvas.hash2(c.x >> 1, c.y >> 1, s + 13) % 11 == 0 \
			or PixelCanvas.hash2((c.x + 1) >> 1, (c.y + 1) >> 1, s + 14) % 11 == 0
	return level * TILES_PER_LEVEL + (VARIANTS + v % PATCH_VARIANTS if patch else v)


## Ozdoba kratki trawy (stała dla seeda). Tylko na kratkach otoczonych trawą, żeby nie wchodziła
## na brzegi ścieżek i wody.
static func decor_at(map: TerrainMap, c: Vector2i) -> int:
	var k := _seed_cell(map, c)
	var roll := PixelCanvas.hash2(k.x, k.y, map.world_seed + 77) % 100
	if not map.in_core(c):
		if roll >= STRIP_BUSH or not _grass_all_around(map, c):
			return Decor.NONE
		if roll < STRIP_TUFT:
			return Decor.TUFT
		return Decor.STONE if roll < STRIP_STONE else Decor.BUSH
	if roll >= DECOR_DRY or not _grass_all_around(map, c):
		return Decor.NONE
	if roll < DECOR_TUFT:
		return Decor.TUFT
	if roll < DECOR_FLOWERS:
		return Decor.FLOWERS
	if roll < DECOR_STONE:
		return Decor.STONE
	if roll < DECOR_BUSH:
		return Decor.BUSH
	return Decor.DRY


## Kratka trawy, której 4 sąsiedzi (w granicach mapy) też są trawą.
static func _grass_all_around(map: TerrainMap, c: Vector2i) -> bool:
	var n := map.size
	var i := c.y * n + c.x
	var g := TerrainMap.Tile.GRASS
	if map.tiles[i] != g:
		return false
	return (c.x == 0 or map.tiles[i - 1] == g) and (c.x == n - 1 or map.tiles[i + 1] == g) \
			and (c.y == 0 or map.tiles[i - n] == g) and (c.y == n - 1 or map.tiles[i + n] == g)


## Trawa wysokości `level`: baza z plamami 3×3 ciemniejszego tonu (co trzeci róg plamy odpada z hasha,
## więc plama jest nieregularna i nie myli się z krzyżykiem siatki budowy, a przy krawędzi kafelka
## zostają z niej co najmniej 2 px) i dwoma źdźbłami (jasny piksel nad ciemnym). Warianty od VARIANTS
## to gęste płaty z większą liczbą plam.
static func _grass_tile(level: int, variant: int) -> Image:
	var cell := TerrainMap.CELL
	var tile := Image.create(cell, cell, false, Image.FORMAT_RGBA8)
	var base: Color = Palette.TERRAIN_GRASS[1 + level]
	var dark: Color = Palette.TERRAIN_GRASS[level]
	var light: Color = Palette.TERRAIN_GRASS[2 + level]
	tile.fill(base)
	var dense := variant >= VARIANTS
	var s0 := 20 + level * TILES_PER_LEVEL + variant
	var blobs := 4 if dense else variant % 3
	for b in blobs:
		var h := PixelCanvas.hash2(b, variant, s0)
		var at := Vector2i(h % 8 - 1, (h / 8) % 8 - 1)
		for y in 3:
			for x in 3:
				var corner := (x != 1) and (y != 1)
				if corner and PixelCanvas.hash2(x, y, h) % 3 == 0:
					continue
				var p := at + Vector2i(x, y)
				if p.x >= 0 and p.y >= 0 and p.x < cell and p.y < cell:
					tile.set_pixelv(p, dark)
	for i in 2:
		var h := PixelCanvas.hash2(i, variant, 90 + level)
		var p := Vector2i(h % cell, 1 + (h / cell) % (cell - 1))
		tile.set_pixelv(p + Vector2i.UP, light)
		tile.set_pixelv(p, dark)
	return tile


## Ścieżka: ciemna ubita ziemia w grudkach 2×2, koleiny wzdłuż osi drogi (przerywane co 2 px)
## i kamyk z kamienia budynków (jasny z lewej, ciemny z prawej) w co drugim wariancie.
static func _path_tile(axis: int, variant: int) -> Image:
	var cell := TerrainMap.CELL
	var tile := Image.create(cell, cell, false, Image.FORMAT_RGBA8)
	var earth := Palette.TERRAIN_PATH
	for y in cell:
		for x in cell:
			var h := PixelCanvas.hash2((x + variant) >> 1, (y + variant / 2) >> 1, 30 + variant) % 9
			var col: Color = earth[2]
			if h == 0:
				col = earth[3]
			elif h <= 2:
				col = earth[1]
			tile.set_pixel(x, y, col)
	if axis != Axis.NONE:
		for rut: int in [2, 5]:
			for i in cell:
				if PixelCanvas.hash2(i >> 1, rut, 40 + variant) % 4 == 0:
					continue
				tile.set_pixelv(Vector2i(i, rut) if axis == Axis.ALONG_X else Vector2i(rut, i), earth[0])
	if variant % 2 == 0:
		var h := PixelCanvas.hash2(variant, axis, 41)
		var p := Vector2i(1 + h % 5, 1 + (h / 5) % 6)
		tile.set_pixelv(p, Palette.MASONRY[2])
		tile.set_pixelv(p + Vector2i.RIGHT, Palette.MASONRY[0])
	return tile


## Żwir drogi epoki II: baza z ziarnami 2×1 px (jaśniejsze i ciemniejsze) i dwie koleiny wzdłuż osi
## drogi, przerywane odcinkami po 2 px jak w ubitej ziemi. Na zakręcie i skrzyżowaniu bez kolein.
static func _gravel_tile(axis: int, variant: int) -> Image:
	var cell := TerrainMap.CELL
	var tile := Image.create(cell, cell, false, Image.FORMAT_RGBA8)
	var g := Palette.TERRAIN_GRAVEL
	for y in cell:
		for x in cell:
			var h := PixelCanvas.hash2((x + y + variant) >> 1, y, 60 + variant) % 7
			var col: Color = g[1]
			if h == 0:
				col = g[2]
			elif h == 1:
				col = g[0]
			tile.set_pixel(x, y, col)
	if axis != Axis.NONE:
		for rut: int in [2, 5]:
			for i in cell:
				if PixelCanvas.hash2(i >> 1, rut, 61 + variant) % 4 == 0:
					continue
				tile.set_pixelv(Vector2i(i, rut) if axis == Axis.ALONG_X else Vector2i(rut, i), g[3])
	return tile


## Wzór SURFACE×SURFACE nawierzchni z kamienia: bruk (epoka III) albo płyty (epoka IV), okresowy
## w obu osiach.
static func _stone_surface(age: int) -> Image:
	var img := Image.create(SURFACE, SURFACE, false, Image.FORMAT_RGBA8)
	if age == 2:
		_draw_cobble(img)
	else:
		_draw_slabs(img)
	return img


## Bruk z kamienia polnego: rzędy wysokości 3 px (kamień 2 px i fuga 1 px), w każdym rzędzie kamienie
## szerokości 2 albo 3 px z hasha, a rzędy przesunięte, więc spoiny się mijają. Kamień ma ton z hasha,
## jaśniejszy piksel w lewym górnym rogu i ciemniejszy w prawym dolnym. Fuga to ciemna ziemia, odcinkami po 2 px.
static func _draw_cobble(img: Image) -> void:
	var stone := Palette.TERRAIN_COBBLE
	var mortar := Palette.TERRAIN_PATH
	for y in SURFACE:
		for x in SURFACE:
			img.set_pixel(x, y, mortar[PixelCanvas.hash2(x >> 1, y, 70) % 2])
	for row in SURFACE / 3:
		var y0 := row * 3
		var x := PixelCanvas.hash2(row, 0, 71) % 4
		var left := SURFACE
		var k := 0
		while left > 0:
			# odcinek kamień + fuga ma 3 albo 4 px; reszta rzędu nie może zostać 1, 2 ani 5 px
			var seg := 3 + PixelCanvas.hash2(row, k, 72) % 2
			if left <= 4:
				seg = left
			elif left - seg == 5 or left - seg < 3:
				seg = 7 - seg
			var t := 1 + int(PixelCanvas.hash2(row, k, 73) % 3 == 0)
			var w := seg - 1
			for dy in 2:
				for dx in w:
					var col: Color = stone[t]
					if dx == 0 and dy == 0:
						col = stone[t + 1]
					elif dx == w - 1 and dy == 1:
						col = stone[t - 1]
					img.set_pixel((x + dx) % SURFACE, y0 + dy, col)
			x += seg
			left -= seg
			k += 1


## Kamienne płyty 4×4 px (płyta 3×3 i równa fuga 1 px, po dwie na bok kratki). Górny wiersz i lewa
## kolumna płyty są jaśniejsze (światło z lewej góry), ton płyty z hasha.
static func _draw_slabs(img: Image) -> void:
	var slab := Palette.TERRAIN_SLAB
	var mortar: Color = Palette.TERRAIN_PATH[1]
	for y in SURFACE:
		for x in SURFACE:
			var sx := x % 4
			var sy := y % 4
			if sx == 3 or sy == 3:
				img.set_pixel(x, y, mortar)
				continue
			var h := PixelCanvas.hash2(x / 4, y / 4, 74) % 7
			var t := 2 if h == 0 else (0 if h == 1 else 1)
			img.set_pixel(x, y, slab[t + 1] if sx == 0 or sy == 0 else slab[t])


## Oś kolein ścieżki `c`: wzdłuż x, gdy droga biegnie tylko w bok, wzdłuż y, gdy tylko w pionie;
## na zakręcie i skrzyżowaniu bez kolein.
static func _path_axis(map: TerrainMap, c: Vector2i) -> int:
	var horiz := _is_road(map, c + Vector2i.LEFT) or _is_road(map, c + Vector2i.RIGHT)
	var vert := _is_road(map, c + Vector2i.UP) or _is_road(map, c + Vector2i.DOWN)
	if horiz and not vert:
		return Axis.ALONG_X
	if vert and not horiz:
		return Axis.ALONG_Y
	return Axis.NONE


## Woda: głęboka toń z refleksami w kreskach 2 px. Jaśniejszy pas przy brzegu dokłada _draw_edges,
## więc środek rzeki zostaje najciemniejszy. Najjaśniejszy refleks tylko w jednym wariancie.
static func _water_tile(variant: int) -> Image:
	var cell := TerrainMap.CELL
	var tile := Image.create(cell, cell, false, Image.FORMAT_RGBA8)
	var w := Palette.TERRAIN_WATER
	tile.fill(w[0])
	for k in 1 + variant % 2:
		var h := PixelCanvas.hash2(k, variant, 50)
		var p := Vector2i(h % (cell - 2), 2 + (h / cell) % (cell - 4))
		var col: Color = w[4] if variant == 0 and k == 0 else (w[3] if k == 0 else w[2])
		tile.set_pixelv(p, col)
		tile.set_pixelv(p + Vector2i.RIGHT, col)
	return tile


## Kratka trawy, której któryś z 8 sąsiadów ma inną wysokość.
static func _on_slope(map: TerrainMap, c: Vector2i) -> bool:
	var n := map.size
	var h := map.heights[c.y * n + c.x]
	for y in range(maxi(c.y - 1, 0), mini(c.y + 2, n)):
		for x in range(maxi(c.x - 1, 0), mini(c.x + 2, n)):
			if map.heights[y * n + x] != h:
				return true
	return false


## Poziomy trawy w blokach 2×2 px całej mapy (4×4 bloki na kratkę): wysokość kratki (powiększenie
## mapy wysokości, natywnie), a w kratkach zbocza interpolacja dwuliniowa wysokości środków kratek
## plus szum w tych samych blokach, więc granica odcieni jest poszarpana grudkami 2 px, a nie schodkowa.
## Ten sam wzór daje w kratkach bez zbocza dokładnie ich wysokość, więc na styku nie ma szwów.
static func _levels(map: TerrainMap, slopes: Array[Vector2i], jitter: PackedInt32Array) -> PackedByteArray:
	var width := map.size * BLOCKS
	var top := LEVELS - 1
	var heights := Image.create_from_data(map.size, map.size, false, Image.FORMAT_L8, map.heights)
	heights.resize(width, width, Image.INTERPOLATE_NEAREST)
	var out := heights.get_data()
	# wagi interpolacji zależą tylko od bloku w kratce: indeks lewej górnej z 4 kratek i 4 wagi (w 1/256)
	var corner := PackedInt32Array()
	var weights := PackedInt32Array()
	for by in BLOCKS:
		var w := by * 4 - 6
		var fy := w + 16 if w < 0 else w
		for bx in BLOCKS:
			var u := bx * 4 - 6
			var fx := u + 16 if u < 0 else u
			corner.append((0 if w < 0 else 3) + (0 if u < 0 else 1))
			weights.append_array([(16 - fx) * (16 - fy), fx * (16 - fy), (16 - fx) * fy, fx * fy])
	var hs := PackedInt32Array()
	hs.resize(9)
	for c in slopes:
		# wysokości 3×3 kratek wokół: blok interpoluje między środkami czterech z nich
		var k := 0
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				hs[k] = _height(map, c.x + dx, c.y + dy)
				k += 1
		var j := 0
		for by in BLOCKS:
			var gy := c.y * BLOCKS + by
			var row := gy * width
			var jrow := (gy & 15) * 16
			for bx in BLOCKS:
				var gx := c.x * BLOCKS + bx
				var i := corner[j]
				var q := j * 4
				var h := hs[i] * weights[q] + hs[i + 1] * weights[q + 1] + hs[i + 3] * weights[q + 2] + hs[i + 4] * weights[q + 3]
				out[row + gx] = clampi((h + 128 + jitter[jrow + (gx & 15)]) >> 8, 0, top)
				j += 1
	return out


## Zbocza: kolor z kafelka trawy poziomu bloku. Niższy piksel, nad którym od zachodu, północy
## albo z ukosa (2 px) leży wyższy, dostaje cień stoku, a wyższy piksel z niższym od wschodu albo
## południa jasną krawędź. Bloki mają 2×2 px, więc sąsiedzi piksela to sąsiednie bloki (ukos 2 px to
## zawsze blok z lewej u góry). Poza mapą sąsiad liczy się jak blok brzegowy. Piksele idą jako RGBA
## w jednej tablicy liczb (bez set_pixel), bo zboczy jest kilkaset kratek.
static func _draw_slopes(img: Image, map: TerrainMap, slopes: Array[Vector2i], grass: PackedInt32Array,
		levels: PackedByteArray) -> void:
	var cell := TerrainMap.CELL
	var width := map.size * cell
	var bw := map.size * BLOCKS
	var last := bw - 1
	var g := Palette.TERRAIN_GRASS
	var shade := PackedInt32Array()
	for col in g:
		shade.append(_rgba(col))
	var bright := g.size() - 1
	var level_tiles := TILES_PER_LEVEL * cell * cell
	var px := img.get_data().to_int32_array()
	for c in slopes:
		var tile := _grass_index(map, c, 0) * cell * cell
		for by in BLOCKS:
			var gy := c.y * BLOCKS + by
			var row := gy * bw
			var up := row - bw if gy > 0 else row
			var down := row + bw if gy < last else row
			for bx in BLOCKS:
				var gx := c.x * BLOCKS + bx
				var left := gx - 1 if gx > 0 else gx
				var right := gx + 1 if gx < last else gx
				var level := levels[row + gx]
				var l := levels[row + left] > level
				var u := levels[up + gx] > level
				var ul := levels[up + left] > level
				var r := levels[row + right] < level
				var d := levels[down + gx] < level
				var dark := shade[maxi(level - 1, 0)]
				var lit := shade[mini(level + 3, bright)]
				var t := tile + level * level_tiles + by * 2 * cell + bx * 2
				var p := (gy * 2) * width + gx * 2
				px[p] = dark if l or u or ul else grass[t]
				px[p + 1] = dark if u or ul else (lit if r else grass[t + 1])
				px[p + width] = dark if l or ul else (lit if d else grass[t + cell])
				px[p + width + 1] = dark if ul else (lit if r or d else grass[t + cell + 1])
	img.set_data(width, width, false, Image.FORMAT_RGBA8, px.to_byte_array())


## Kolor jako liczba RGBA8 w kolejności bajtów obrazu (do tablicy pikseli w _draw_slopes).
static func _rgba(col: Color) -> int:
	var b := PackedByteArray([col.r8, col.g8, col.b8, col.a8])
	return b.to_int32_array()[0]


## Szum progu na zboczach: 16×16 wartości, po jednej na blok 2×2 px (z seeda mapy). Zakres mniejszy
## niż pół poziomu (±112 z 256), więc płaski teren zostaje dokładnie na swojej wysokości.
static func _slope_jitter(map: TerrainMap) -> PackedInt32Array:
	var out := PackedInt32Array()
	var s := map.world_seed
	for y in 16:
		for x in 16:
			out.append(PixelCanvas.hash2(x, y, s + 5) % 224 - 112)
	return out


static func _height(map: TerrainMap, x: int, y: int) -> int:
	return map.get_height(Vector2i(clampi(x, 0, map.size - 1), clampi(y, 0, map.size - 1)))


## Most z ciemnych desek budynków: deski w poprzek drogi ze szczelinami co 3 px i najciemniejsze
## poręcze wzdłuż niej. Od epoki III most jest kamienny (_draw_stone_bridge).
static func _draw_bridge(img: Image, map: TerrainMap, c: Vector2i, age: int) -> void:
	var cell := TerrainMap.CELL
	var along_x := _is_road(map, c + Vector2i.LEFT) or _is_road(map, c + Vector2i.RIGHT)
	if age >= STONE_BRIDGE_AGE:
		_draw_stone_bridge(img, c, along_x)
		return
	var wood := Palette.TIMBER
	for y in cell:
		for x in cell:
			var across := y if along_x else x
			var plank := x if along_x else y
			var col: Color = wood[2]
			if across == 0 or across == cell - 1:
				col = wood[0]
			elif plank % 3 == 0:
				col = wood[1]
			elif across == 1:
				col = wood[3]
			img.set_pixel(c.x * cell + x, c.y * cell + y, col)


## Kamienny most z balustradą: po obu stronach murek 2 px z kamienia budynków (jaśniejsza korona
## od lewej góry, spoiny co 4 px), między nimi pomost z płyt w poprzek drogi z cieniem pod murkiem
## od strony światła.
static func _draw_stone_bridge(img: Image, c: Vector2i, along_x: bool) -> void:
	var cell := TerrainMap.CELL
	var m := Palette.MASONRY
	var slab := Palette.TERRAIN_SLAB
	for y in cell:
		for x in cell:
			var across := y if along_x else x
			var run := x if along_x else y
			var joint := run % 4 == 3
			var col: Color
			match across:
				0, 6:
					col = m[1] if joint else m[2]
				1:
					col = m[0] if joint else m[1]
				7:
					col = m[0]
				2:
					col = slab[0]
				_:
					col = Palette.TERRAIN_PATH[1] if joint else (slab[2] if run % 4 == 0 else slab[1])
			img.set_pixel(c.x * cell + x, c.y * cell + y, col)


## Krawędzie: woda z jaśniejszym pasem przy brzegu, trawa przy wodzie z błotnym brzegiem i trzciną,
## poszarpany skraj ścieżki z trawą i zaokrąglone narożniki (wypukłe i wklęsłe). Każda kratka
## zmienia tylko swoje piksele, a poszarpanie idzie odcinkami po 2 px.
static func _draw_edges(img: Image, map: TerrainMap, c: Vector2i, grass: Array[PackedColorArray],
		road: RoadArt) -> void:
	if _grass_all_around(map, c):
		return
	var tile := map.get_tile(c)
	var cell := TerrainMap.CELL
	var o := c * cell
	var s := map.world_seed
	var shift := _seed_shift(map)
	var water := Palette.TERRAIN_WATER
	var earth := Palette.TERRAIN_PATH
	for dir: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var n := c + dir
		if not map.in_bounds(n):
			continue
		var other := map.get_tile(n)
		var land := other == TerrainMap.Tile.GRASS or other == TerrainMap.Tile.PATH
		if tile == TerrainMap.Tile.WATER and land:
			for i in cell:
				var h := _segment(o + _edge_pixel(dir, i, 0) - shift, dir, s + 8)
				img.set_pixelv(o + _edge_pixel(dir, i, 0), water[2])
				img.set_pixelv(o + _edge_pixel(dir, i, 1), water[2] if h % 3 == 0 else water[1])
				if h % 2 == 0:
					img.set_pixelv(o + _edge_pixel(dir, i, 2), water[1])
		elif tile == TerrainMap.Tile.GRASS and other == TerrainMap.Tile.WATER:
			for i in cell:
				var p := o + _edge_pixel(dir, i, 0)
				var h := _segment(p - shift, dir, s + 10)
				img.set_pixelv(p, earth[0] if h % 3 == 0 else earth[1])
				if h % 2 == 0:
					img.set_pixelv(o + _edge_pixel(dir, i, 1), earth[1])
			_draw_reeds(img, map, c, dir)
		elif tile == TerrainMap.Tile.PATH and other == TerrainMap.Tile.GRASS:
			var under := grass[_grass_index(map, n, map.get_height(n))]
			for i in cell:
				# ile pikseli brzegu ścieżki zarasta trawą: 0, 1 albo 2, stałe na odcinku 2 px
				var eaten: int = EATEN[_segment(o + _edge_pixel(dir, i, 0) - shift, dir, s + 9) % 4]
				for depth in eaten:
					var p := o + _edge_pixel(dir, i, depth)
					img.set_pixelv(p, under[(p.y & 7) * cell + (p.x & 7)])
		elif tile == TerrainMap.Tile.GRASS and other == TerrainMap.Tile.PATH:
			for i in cell:
				var p := o + _edge_pixel(dir, i, 0)
				if _segment(p - shift, dir, s + 15) % 4 == 0:
					img.set_pixelv(p, earth[1])
	_round_corners(img, map, c, grass, road)


## Hash odcinka 2 px wzdłuż krawędzi `dir` zawierającego piksel `p`, żeby poszarpanie szło
## grudkami, a nie szumem 1 px.
static func _segment(p: Vector2i, dir: Vector2i, s: int) -> int:
	if dir.y != 0:
		return PixelCanvas.hash2(p.x >> 1, p.y, s)
	return PixelCanvas.hash2(p.x, p.y >> 1, s)


## Zaokrąglone narożniki. Wypukły: narożnik ścieżki albo wody, przy którym oba boczne sąsiady to trawa,
## dostaje trójkąt trawy 3 px (przy wodzie z błotem za nim). Wklęsły: narożnik trawy, przy którym oba
## boczne sąsiady to ścieżka albo oba woda, dostaje trójkąt ziemi (od epoki II: ciąg dalszy nawierzchni
## drogi) albo wody (przy wodzie z błotem). Schodki rzeki i ścieżek wychodzą przez to łagodne.
static func _round_corners(img: Image, map: TerrainMap, c: Vector2i, grass: Array[PackedColorArray],
		road: RoadArt) -> void:
	var tile := map.get_tile(c)
	if tile == TerrainMap.Tile.BRIDGE:
		return
	var cell := TerrainMap.CELL
	var last := cell - 1
	var mud: Color = Palette.TERRAIN_PATH[1]
	for corner: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		var hn := c + Vector2i(corner.x, 0)
		var vn := c + Vector2i(0, corner.y)
		if not (map.in_bounds(hn) and map.in_bounds(vn)):
			continue
		var side := map.get_tile(hn)
		if map.get_tile(vn) != side:
			continue
		var cx := 0 if corner.x < 0 else last
		var cy := 0 if corner.y < 0 else last
		var sx := 1 if corner.x < 0 else -1
		var sy := 1 if corner.y < 0 else -1
		var fill: Color
		var rim := false
		if tile != TerrainMap.Tile.GRASS and side == TerrainMap.Tile.GRASS:
			rim = tile == TerrainMap.Tile.WATER
			var under := grass[_grass_index(map, hn, map.get_height(hn))]
			for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
				var p := c * cell + Vector2i(cx + k.x * sx, cy + k.y * sy)
				img.set_pixelv(p, under[(p.y & 7) * cell + (p.x & 7)])
		elif tile == TerrainMap.Tile.GRASS and side == TerrainMap.Tile.PATH:
			fill = Palette.TERRAIN_PATH[2]
		elif tile == TerrainMap.Tile.GRASS and side == TerrainMap.Tile.WATER:
			fill = Palette.TERRAIN_WATER[2]
			rim = true
		else:
			continue
		if tile == TerrainMap.Tile.GRASS:
			for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
				var p := c * cell + Vector2i(cx + k.x * sx, cy + k.y * sy)
				img.set_pixelv(p, road.pixel(map, hn, p) if side == TerrainMap.Tile.PATH and road.age > 0 else fill)
		if rim:
			for k: Vector2i in [Vector2i(2, 0), Vector2i(1, 1), Vector2i(0, 2)]:
				img.set_pixelv(c * cell + Vector2i(cx + k.x * sx, cy + k.y * sy), mud)


## Trzcina na trawie przy wodzie, za błotnym brzegiem: co kilka pikseli źdźbło 2 px w pionie
## (ciemna nasada, jasny czubek). Nie wychodzi poza kratkę.
static func _draw_reeds(img: Image, map: TerrainMap, c: Vector2i, dir: Vector2i) -> void:
	var cell := TerrainMap.CELL
	var o := c * cell
	var g := Palette.TERRAIN_GRASS
	var tip: Color = g[mini(map.get_height(c) + 3, g.size() - 1)]
	for i in range(1, cell - 1):
		var p := o + _edge_pixel(dir, i, 2)
		var k := p - _seed_shift(map)
		if PixelCanvas.hash2(k.x, k.y, map.world_seed + 12) % 5 != 0:
			continue
		if p.y - 1 < o.y:
			continue
		img.set_pixelv(p, g[0])
		img.set_pixel(p.x, p.y - 1, tip)


## Ozdoby na trawie w stałym miejscu kratki (z seeda). Mieszczą się w kratce (najwyżej 5×5 px).
static func _draw_decor(img: Image, map: TerrainMap, c: Vector2i) -> void:
	var kind := decor_at(map, c)
	if kind == Decor.NONE:
		return
	var at := _seed_cell(map, c)
	var h := PixelCanvas.hash2(at.x, at.y, map.world_seed + 78)
	var o := c * TerrainMap.CELL + Vector2i(1 + h % 3, 1 + (h / 3) % 3)
	var level := map.get_height(c)
	var g := Palette.TERRAIN_GRASS
	var dark: Color = g[level]
	var base: Color = g[level + 1]
	var light: Color = g[level + 2]
	var bright: Color = g[mini(level + 3, g.size() - 1)]
	match kind:
		Decor.TUFT:
			# kępa: jasne źdźbła nad ciemną nasadą 3 px
			_put(img, o, [[0, 0, light], [2, 0, light], [1, 1, light], [0, 2, dark], [1, 2, dark], [2, 2, dark]])
		Decor.FLOWERS:
			# dwa stonowane kwiatki z ciemną łodyżką pod spodem
			for k in 2:
				var hk := PixelCanvas.hash2(k, h, 3)
				var col: Color = Palette.TERRAIN_FLOWER[hk % 2]
				var p := Vector2i(hk % 4, (hk / 4) % 3)
				_put(img, o, [[p.x, p.y, col], [p.x, p.y + 1, dark]])
		Decor.STONE:
			# skupisko: kamień 2×2 z kamienia budynków (światło z lewej góry) i mniejszy obok
			var m := Palette.MASONRY
			_put(img, o, [[0, 0, m[2]], [1, 0, m[1]], [0, 1, m[1]], [1, 1, m[0]], [2, 1, Palette.BUILDING_OUTLINE],
					[1, 2, Palette.BUILDING_OUTLINE], [3, 2, m[1]], [3, 3, Palette.BUILDING_OUTLINE]])
		Decor.BUSH:
			# krzak 5×5: obrys z lewej góry o ton ciemniejszy, z prawej dołu obrys budynków
			var out := Palette.BUILDING_OUTLINE
			_put(img, o, [[1, 0, dark], [2, 0, dark], [3, 0, dark],
					[0, 1, dark], [1, 1, bright], [2, 1, light], [3, 1, light], [4, 1, out],
					[0, 2, dark], [1, 2, light], [2, 2, light], [3, 2, base], [4, 2, out],
					[0, 3, dark], [1, 3, base], [2, 3, base], [3, 3, dark], [4, 3, out],
					[1, 4, out], [2, 4, out], [3, 4, out]])
		Decor.DRY:
			# sucha łata ubitej ziemi 4×2 z jaśniejszym środkiem; rogi odpadają z hasha
			var e := Palette.TERRAIN_PATH
			for y in 2:
				for x in 4:
					var corner := (x == 0 or x == 3)
					if corner and PixelCanvas.hash2(x, y, h) % 2 == 0:
						continue
					_put(img, o, [[x, y, e[2] if (x == 1 or x == 2) and y == 0 else e[1]]])


## Wstawia piksele [dx, dy, kolor] względem `o`.
static func _put(img: Image, o: Vector2i, pixels: Array) -> void:
	for it: Array in pixels:
		img.set_pixel(o.x + int(it[0]), o.y + int(it[1]), it[2] as Color)


## Piksel przy krawędzi kratki od strony `dir`: `i` wzdłuż krawędzi, `depth` w głąb kratki.
static func _edge_pixel(dir: Vector2i, i: int, depth: int) -> Vector2i:
	var last := TerrainMap.CELL - 1
	if dir == Vector2i.UP:
		return Vector2i(i, depth)
	if dir == Vector2i.DOWN:
		return Vector2i(i, last - depth)
	if dir == Vector2i.LEFT:
		return Vector2i(depth, i)
	return Vector2i(last - depth, i)


static func _is_road(map: TerrainMap, c: Vector2i) -> bool:
	if not map.in_bounds(c):
		return false
	var t := map.get_tile(c)
	return t == TerrainMap.Tile.PATH or t == TerrainMap.Tile.BRIDGE
