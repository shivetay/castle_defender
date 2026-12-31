class_name DesertBuildingArt
extends RefCounted
## Budynki Saladyna i Al-Mansura (#1410, ADR 0250). W każdej epoce domy mają płaskie dachy z attyką (flat_roof), a gotowy
## obraz zmienia kolory na pustynne (paint): glina i piaskowiec, pnie palm zamiast bali, piasek zamiast darni. Kasbę, Donżon
## i bramę w stylu władcy ma Saladyn w epokach I–III (glina i szafran), a Al-Mansur w IV–VI (biały mur, zielona dachówka
## i złoto). Dom mądrości (Kapliczka i Kaplica) ma własny rysunek u obu w każdej epoce, bo zwykły ma krzyże.
## Obrys w kratkach, statystyki i rodzaje się nie zmieniają, więc symulacja o tym nie wie. Gruz i plac budowy zmieniają
## tylko kolory. Bez symboli religijnych i napisów.
## Kolory (paint, rampy, epoki władcy) są wspólne z krzyżowcami (#1432): ich kształty rysuje CrusaderBuildingArt.
@warning_ignore_start("integer_division")

const Style := VikingBuildingArt.Style
const Kind := BuildingTypes.Kind
const STYLES: Array[Style] = [Style.SALADYN, Style.MANSUR]
## Budynki z rysunkiem w stylu władcy w jego epokach; Dom mądrości osobno.
const OWN_KINDS: Array[int] = [Kind.MANOR, Kind.KEEP, Kind.GATE]
## Tu rośliny zostają zielone, w barwach oazy.
const FIELD_KINDS: Array[int] = [Kind.FLAX_FIELD, Kind.FARM, Kind.HERBALIST]

## Części Kasby w kolejności, w jakiej dochodzą z poziomami: Saladyn zaczyna od samej izby, Al-Mansur od gotowego pałacu.
enum Part { WEST_TOWER, EAST_TOWER, DOME, FLAG, TALL, BAND, BIG_DOME, WINDOWS, ARCH, PLINTH, WEST_CAP, EAST_CAP, MOSAIC,
		SLITS, TWIN_SLITS, LANTERNS, RIBS, CORNERS }
const SALADYN_PARTS: Array[Part] = [Part.WEST_TOWER, Part.EAST_TOWER, Part.DOME, Part.FLAG, Part.TALL, Part.BAND,
		Part.BIG_DOME, Part.WINDOWS, Part.ARCH, Part.PLINTH, Part.WEST_CAP, Part.EAST_CAP, Part.MOSAIC, Part.SLITS]
## Tyle części z początku listy Al-Mansur ma od pierwszego poziomu epoki IV.
const MANSUR_START := 4
const MANSUR_PARTS: Array[Part] = [Part.WEST_TOWER, Part.EAST_TOWER, Part.DOME, Part.FLAG, Part.TALL, Part.BAND,
		Part.BIG_DOME, Part.WINDOWS, Part.ARCH, Part.PLINTH, Part.WEST_CAP, Part.EAST_CAP, Part.MOSAIC, Part.SLITS,
		Part.TWIN_SLITS, Part.LANTERNS, Part.RIBS, Part.CORNERS]

## Szczegół na płaskim dachu domu, według rodzaju (roof_detail).
enum Detail { DOME, AWNING, HATCH, JARS, CARPET }

## Zamiany kolorów (paint) według stylu, dachu i rodzaju budynku, liczone raz.
static var _swaps: Dictionary[int, Dictionary] = {}


## Czy styl ma arabskie domy z płaskim dachem, Kasbę i Dom mądrości.
static func is_desert(style: Style) -> bool:
	return STYLES.has(style)


## Czy budynki mają kolory pustyni (paint): władcy pustyni i krzyżowcy.
static func is_sandy(style: Style) -> bool:
	return is_desert(style) or CrusaderBuildingArt.is_crusader(style)


## Czy epoka (indeks) ma własne kształty władcy: Saladyn i de Molay I–III, Al-Mansur i von Jungingen IV–VI.
static func is_own_age(style: Style, age: int) -> bool:
	return is_sandy(style) and (age > VikingBuildingArt.LAST_OWN_AGE) == (style in [Style.MANSUR, Style.JUNGINGEN])


## Rampa ścian w epokach władcy: biały mur Al-Mansura i de Molaya, cegła von Jungingena; poza tym jasna glina.
static func wall_ramp(style: Style, age: int) -> Array[Color]:
	if is_own_age(style, age):
		match style:
			Style.MANSUR, Style.MOLAY:
				return Palette.KASBA_WHITE
			Style.JUNGINGEN:
				return Palette.KASBA_RED_CLAY
	return Palette.KASBA_WALL


## Rampa dachów w epokach władcy: zielona dachówka Al-Mansura, czerwona glina de Molaya i ciemna dachówka von Jungingena;
## poza tym glina.
static func roof_ramp(style: Style, age: int) -> Array[Color]:
	if is_own_age(style, age):
		match style:
			Style.MANSUR:
				return Palette.KASBA_GREEN_TILE
			Style.MOLAY:
				return Palette.KASBA_RED_CLAY
			Style.JUNGINGEN:
				return Palette.ROOF_TILE_DARK
	return Palette.KASBA_CLAY


# --- Kolory ------------------------------------------------------------------------------------

## Kolor proporców na gotowym obrazie: szafran Saladyna, zieleń Al-Mansura i biel krzyżowców.
static func flag(style: Style) -> Color:
	if CrusaderBuildingArt.is_crusader(style):
		return Palette.INK
	return Palette.MANSUR_GREEN[1] if style == Style.MANSUR else Palette.SAFFRON[1]


## Zamienia kolory gotowego obrazu budynku albo podwórza na pustynne. Proporce i drzwi trzeba wykryć wcześniej
## (BuildingTextures), bo szuka się ich po zwykłych kolorach. Trofeum sezonu ma barwy ligi, więc zostaje.
static func paint(img: Image, style: Style, kind: int, level: int) -> void:
	if kind == Kind.TROPHY:
		return
	var age := BuildConfig.level_age(kind, level) if BuildConfig.is_gold_building(kind) else Ages.of_level(level)
	var group := 0
	if FIELD_KINDS.has(kind):
		group = 1
	elif BuildingTypes.is_wall_line(kind):
		group = 2
	elif kind == Kind.HOSPITAL:
		group = 3
	var key := (style * 2 + int(is_own_age(style, age))) * 4 + group
	if not _swaps.has(key):
		_swaps[key] = _swap(style, age, group)
	TerrainRenderer.recolor(img, _swaps[key] as Dictionary[int, int])


## `group`: 1 pola (zieleń oazy zamiast piasku), 2 mury (glina i cegła na koronie, a nie dachówka i proporzec), 3 Szpital (znak medyków zostaje).
static func _swap(style: Style, age: int, group: int) -> Dictionary[int, int]:
	var pairs: Array[Array] = []
	var roof := Palette.KASBA_CLAY if group == 2 else roof_ramp(style, age)
	var wall := wall_ramp(style, age)
	var stone := Palette.DESERT_STONE
	var sand := Palette.DESERT_SAND
	var green := Palette.DESERT_GREEN
	for ramp: Array[Color] in [Palette.ROOF_THATCH, Palette.ROOF_SHINGLE]:
		_add(pairs, ramp, Palette.KASBA_CLAY)  # także beczki, liny i kosze (HouseKit.stamp), więc nigdy zielone
	for ramp: Array[Color] in [Palette.ROOF_GONT, Palette.ROOF_TILE_DARK, Palette.ROOF_SLATE, Palette.ROOF_MANOR,
			Palette.ROOF_TILE_RED, Palette.SLATE, Palette.SHINGLE]:
		_add(pairs, ramp, roof)
	_add(pairs, [Palette.SLATE_NAVY], roof)
	for ramp: Array[Color] in [Palette.STONE_DARK, Palette.LIMESTONE_DARK, Palette.STONE_COLD, Palette.SANDSTONE_DARK,
			Palette.WARM_LIMESTONE_DARK, Palette.GREY_STONE, Palette.MASONRY]:
		_add(pairs, ramp, stone)
	for ramp: Array[Color] in [Palette.STONE, Palette.SANDSTONE, Palette.WARM_LIMESTONE]:
		_add(pairs, ramp, stone.slice(4 - ramp.size()))
	_add(pairs, Palette.BRICK_CURTAIN, Palette.KASBA_RED_CLAY)
	_add(pairs, Palette.BRICK_RED, Palette.KASBA_RED_CLAY)
	_add(pairs, Palette.PLASTER, [wall[1], wall[2]])
	_add(pairs, Palette.YARD, sand)
	_add(pairs, Palette.TIMBER.slice(1), Palette.PALM_TIMBER)  # bez TIMBER[0]: ciemne drzwi zostają
	_add(pairs, Palette.TERRAIN_PATH, Palette.DESERT_PATH)
	_add(pairs, Palette.TERRAIN_WATER, Palette.DESERT_WATER)
	_add(pairs, Palette.WATER, Palette.DESERT_WATER.slice(1))
	if group == 1:
		for ramp: Array[Color] in [Palette.GRASS, Palette.TURF, Palette.TURF_DARK, Palette.TURF_FRESH]:
			_add(pairs, ramp, green)
		_add(pairs, Palette.TERRAIN_GRASS, [green[0], green[0], green[1], green[1], green[2], green[2], green[3]])
	else:
		for ramp: Array[Color] in [Palette.TURF, Palette.TURF_DARK, Palette.TURF_FRESH, [Palette.AGE_VI[8], Palette.AGE_VI[9]] as Array[Color]]:
			_add(pairs, ramp, sand.slice(2))
		_add(pairs, Palette.TERRAIN_GRASS, sand)
	if group != 3:
		_add(pairs, Palette.LIMESTONE, stone)
		if group != 1:
			_add(pairs, Palette.GRASS, sand.slice(2))
	for ramp: Array[Color] in [Palette.BUILDING_FLAGS, Palette.FLAG_ACCENTS]:
		for c in ramp:
			pairs.append([c, flag(style)])
	if group == 2:
		_add(pairs, Palette.BRICK, wall if style == Style.MOLAY and is_own_age(style, age) else Palette.KASBA_RED_CLAY)
	return TerrainRenderer.swap_of(pairs)


static func _add(pairs: Array[Array], from: Array[Color], to: Array[Color]) -> void:
	for i in from.size():
		pairs.append([from[i], to[i]])


# --- Domy --------------------------------------------------------------------------------------

## Płaski dach z attyką w `r`: jasny brzeg od światła, cień za nim i plamy gliny. `flip`: obraz zostanie odbity w poziomie.
static func flat_roof(img: Image, r: Rect2i, wall: Array[Color], roof: Array[Color], tex_seed: int, flip: bool = false) -> void:
	var lit := r.end.x - 1 if flip else r.position.x
	var dark := r.position.x if flip else r.end.x - 1
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var col := roof[1] if PixelCanvas.hash2(x >> 1, y >> 1, tex_seed) % 5 == 0 else roof[2]
			if y == r.position.y or y == r.end.y - 1 or x == lit:
				col = wall[3]
			elif x == dark:
				col = wall[2]
			elif y == r.position.y + 1 or x == lit + (-1 if flip else 1):
				col = roof[0]
			PixelCanvas.px(img, x, y, col)


## Ściana pod płaskim dachem (HouseKit.facade): górny rząd w świetle, dolny w cieniu.
static func house_wall(style: Style, age: int) -> Array[Color]:
	var wall := wall_ramp(style, age)
	return [wall[2], wall[1]]


## Szczegół na dachu `r` domu rodzaju `kind`: kopuła, płócienny daszek, właz, dzbany albo dywan. Za mały dach nie ma nic.
static func roof_detail(img: Image, r: Rect2i, kind: int, style: Style, age: int) -> void:
	if r.size.x < 7 or r.size.y < 6:
		return
	var wall := wall_ramp(style, age)
	var roof := roof_ramp(style, age)
	var cloth := flag(style)
	# prawa dolna część dachu: w lewym górnym rogu stoi proporzec
	var at := Vector2i(r.end.x - 6, r.end.y - 5)
	match kind % Detail.size():
		Detail.DOME:
			_dome(img, at.x + 1, r.end.y - 2, 2, wall, Palette.THATCH[2])
		Detail.AWNING:
			for x in 4:
				PixelCanvas.rect(img, Rect2i(at.x + x, at.y + 1, 1, 2), cloth if x % 2 == 0 else wall[3])
			PixelCanvas.rect(img, Rect2i(at.x, at.y + 3, 4, 1), roof[0])
		Detail.HATCH:
			PixelCanvas.rect(img, Rect2i(at.x + 1, at.y + 1, 3, 3), wall[1])
			PixelCanvas.rect(img, Rect2i(at.x + 2, at.y + 1, 2, 2), Palette.BUILDING_OUTLINE)
		Detail.JARS:
			for x: int in [0, 2]:
				PixelCanvas.px(img, at.x + x, at.y + 1, Palette.HIDE[1])
				PixelCanvas.rect(img, Rect2i(at.x + x, at.y + 2, 2, 2), Palette.HIDE[1])
				PixelCanvas.rect(img, Rect2i(at.x + x + 1, at.y + 2, 1, 2), Palette.HIDE[0])
		Detail.CARPET:
			PixelCanvas.rect(img, Rect2i(at.x, at.y + 1, 4, 3), cloth)
			PixelCanvas.rect(img, Rect2i(at.x + 1, at.y + 2, 2, 1), wall[3])


# --- Własne rysunki ----------------------------------------------------------------------------

## Czy budynek w całości rysuje draw(): Dom mądrości zawsze, Kasba, Donżon i brama w epokach władcy. Gruz jest zwykły.
static func draws(style: Style, kind: int, level: int, state: int) -> bool:
	if not is_desert(style) or level < 1 or state == BuildingTypes.State.RUBBLE:
		return false
	return kind == Kind.CHAPEL or (OWN_KINDS.has(kind) and is_own_age(style, Ages.of_level(level)))


## Rysuje cały budynek z obrysem. Proporzec i drzwi w zwykłych kolorach, bo po nich szuka BuildingTextures.
static func draw(img: Image, style: Style, kind: int, level: int, vertical: bool) -> void:
	var age := Ages.of_level(level)
	var lv := VikingBuildingArt.level_in_age(kind, level)
	var wall := wall_ramp(style, age)
	var roof := roof_ramp(style, age)
	match kind:
		Kind.MANOR:
			_draw_kasba(img, style, level, wall, roof)
		Kind.KEEP:
			_draw_keep(img, age, lv, wall, roof)
		Kind.CHAPEL:
			_draw_wisdom(img, style, age, lv, wall, roof)
		Kind.GATE:
			_draw_gate(img, style, age, lv, wall, roof, vertical)
			return  # łączy się z murem, więc bez obrysu (BuildingArt.has_outline)
	BuildingArt._outline_and_light(img)


## Czy Kasba na poziomie `level` (narastającym) ma część `part`.
static func has_part(style: Style, level: int, part: Part) -> bool:
	if style == Style.MANSUR:
		var first := Ages.total_level(VikingBuildingArt.LAST_OWN_AGE + 1, 1)
		return MANSUR_PARTS.slice(0, MANSUR_START + level - first).has(part)
	return SALADYN_PARTS.slice(0, level - 1).has(part)


## Kasba (Dwór): izba z łukiem wejścia, dwie wieże i kopuła. Każdy poziom dokłada jedną część (Part).
static func _draw_kasba(img: Image, style: Style, level: int, wall: Array[Color], roof: Array[Color]) -> void:
	var has := func(part: Part) -> bool: return has_part(style, level, part)
	var green := style == Style.MANSUR
	var top := 6 if has.call(Part.TALL) else 8
	_block(img, Rect2i(1, top, 14, 15 - top), wall)
	var tip := Palette.THATCH[2]
	var dome := roof if green else wall
	if has.call(Part.BIG_DOME):
		_dome(img, 7, top + 1, 4, dome, tip)
	elif has.call(Part.DOME):
		_dome(img, 7, top, 3, dome, tip)
	if has.call(Part.RIBS):
		PixelCanvas.rect(img, Rect2i(6, top - 1, 4, 1), tip)
	if has.call(Part.BAND):
		PixelCanvas.rect(img, Rect2i(4, top + 2, 8, 1), roof[1] if green else Palette.SAFFRON[0])
	if has.call(Part.MOSAIC):
		for x in range(4, 12, 2):
			PixelCanvas.px(img, x, top + 2, tip)
	for west: bool in [true, false]:
		if not has.call(Part.WEST_TOWER if west else Part.EAST_TOWER):
			continue
		var x := 0 if west else 12
		_tower(img, Rect2i(x, top - 2, 4, 17 - top), wall, roof)
		if has.call(Part.WEST_CAP if west else Part.EAST_CAP):
			PixelCanvas.rect(img, Rect2i(x + 1, top, 2, 2), roof[3] if green else Palette.SAFFRON[1])
			PixelCanvas.px(img, x + 1, top, tip)
		if has.call(Part.SLITS):
			PixelCanvas.rect(img, Rect2i(x + 1, 11, 1, 2), Palette.WINDOW_GLOW[1])
		if has.call(Part.TWIN_SLITS):
			PixelCanvas.rect(img, Rect2i(x + 2, 11, 1, 2), Palette.WINDOW_GLOW[2])
		if has.call(Part.CORNERS):
			PixelCanvas.rect(img, Rect2i(x, top - 2, 4, 1), tip)
	if has.call(Part.WINDOWS):
		for x: int in [5, 10]:
			PixelCanvas.px(img, x, top + 4, Palette.WINDOW_GLOW[2])
	if has.call(Part.PLINTH):
		PixelCanvas.rect(img, Rect2i(1, 14, 14, 1), Palette.DESERT_STONE[1])
	_arch(img, Rect2i(7, 11, 2, 4), tip if has.call(Part.ARCH) else wall[0])
	if has.call(Part.LANTERNS):
		for x: int in [5, 10]:
			PixelCanvas.px(img, x, 13, Palette.WINDOW_GLOW[1])
	if has.call(Part.FLAG):
		PixelCanvas.pennant(img, Vector2i(1, top - 4), Palette.ACCENT)


## Donżon: czworoboczna wieża z mniejszą na dachu. Poziomy: 1 wieża, 2 szersza, 3 górna wieża, 4 okna i pas, 5 proporzec.
## Epoka II ma kamienny cokół, a III jeszcze kamienne naroża.
static func _draw_keep(img: Image, age: int, lv: int, wall: Array[Color], roof: Array[Color]) -> void:
	var r := Rect2i(3, 2, 10, 13) if lv < 2 else Rect2i(2, 1, 12, 14)
	_tower(img, r, wall, roof, 4)
	if age >= 2:
		for x: int in [r.position.x, r.end.x - 1]:
			for y in range(r.end.y - 4, r.end.y, 2):
				PixelCanvas.px(img, x, y, Palette.DESERT_STONE[1])
	if age >= 1:
		PixelCanvas.rect(img, Rect2i(r.position.x, r.end.y - 1, r.size.x, 1), Palette.DESERT_STONE[1])
	if lv >= 3:
		_tower(img, Rect2i(5, 3, 6, 6), wall, roof, 2)
	if lv >= 4:
		PixelCanvas.rect(img, Rect2i(r.position.x + 1, r.end.y - 4, r.size.x - 2, 1),
				Palette.SAFFRON[0] if roof == Palette.KASBA_CLAY else roof[1])
		for x: int in [4, 11]:
			PixelCanvas.px(img, x, 13, Palette.WINDOW_GLOW[2])
	PixelCanvas.rect(img, Rect2i(7, 13, 2, 2), Palette.TIMBER[0])
	if lv >= 5:
		PixelCanvas.pennant(img, Vector2i(6, 4), Palette.ACCENT)


## Dom mądrości (Kapliczka, od epoki II Kaplica): biała izba z kopułą i łukiem wejścia. Poziomy w epoce I: 1 izba, 2 udeptana
## ziemia, 3 kopuła, 4 okna, 5 lampy przy wejściu. Epoka II: kopuła od razu, 2 pas pod nią, 3 okna, 4 złoty łuk, 5 lampy.
static func _draw_wisdom(img: Image, style: Style, age: int, lv: int, wall: Array[Color], roof: Array[Color]) -> void:
	var late := age >= 1
	var tip := Palette.THATCH[2]
	if lv >= 2 or late:
		PixelCanvas.rect(img, Rect2i(2, 7, 4, 1), Palette.DESERT_PATH[2])
	_block(img, Rect2i(1, 3 if late else 4, 6, 4 if late else 3), wall)
	if late or lv >= 3:
		_dome(img, 3, 3, 3 if late else 2, roof if roof == Palette.KASBA_GREEN_TILE else wall, tip)
	else:
		PixelCanvas.rect(img, Rect2i(2, 3, 4, 1), wall[3])
	if late and lv >= 2:
		PixelCanvas.rect(img, Rect2i(1, 4, 6, 1), Palette.MANSUR_GREEN[1] if style == Style.MANSUR else Palette.SAFFRON[1])
	if lv >= (3 if late else 4):
		for x: int in [1, 6]:
			PixelCanvas.px(img, x, 5, Palette.WINDOW_GLOW[2])
	if late and lv >= 4:
		PixelCanvas.rect(img, Rect2i(2, 5, 4, 2), tip)
	PixelCanvas.rect(img, Rect2i(3, 5, 2, 2), Palette.TIMBER[0])
	if lv >= 5:
		for x: int in [0, 7]:
			PixelCanvas.px(img, x, 6, Palette.WINDOW_GLOW[2])
			PixelCanvas.px(img, x, 7, Palette.PALM_TIMBER[0])


## Brama (3×1, `vertical` 1×3): przejazd z łukiem między dwiema wieżami. Poziomy: 1 gładkie wieże, 2 blanki, 3 obramowany
## łuk, 4 okna, 5 pas w barwie władcy. Od epoki II kamienny cokół, w III kamienne naroża.
static func _draw_gate(img: Image, style: Style, age: int, lv: int, wall: Array[Color], roof: Array[Color], vertical: bool) -> void:
	var length := 3 * BuildingArt.CELL
	var band := roof[1] if style == Style.MANSUR else Palette.SAFFRON[1]
	if vertical:
		_block(img, Rect2i(1, 6, 6, length - 12), wall)
		PixelCanvas.rect(img, Rect2i(2, 7, 4, length - 14), roof[2])
		PixelCanvas.rect(img, Rect2i(2, 7, 1, length - 14), roof[0])
		for x: int in [1, 6]:
			PixelCanvas.rect(img, Rect2i(x, 9, 1, 6), Palette.BUILDING_OUTLINE)  # przejazd z boku
			if lv >= 3:
				for y: int in [8, 15]:
					PixelCanvas.px(img, x, y, Palette.THATCH[2])
		if lv >= 5:
			PixelCanvas.rect(img, Rect2i(3, 11, 2, 2), band)
	else:
		_block(img, Rect2i(6, 1, 12, 7), wall)
		if lv >= 5:
			PixelCanvas.rect(img, Rect2i(7, 2, 10, 1), band)
		_arch(img, Rect2i(10, 4, 4, 4), Palette.THATCH[2] if lv >= 3 else wall[0])
	for n in 2:
		var r := Rect2i(0, n * (length - 7), 8, 7) if vertical else Rect2i(n * (length - 7), 0, 7, 8)
		_tower(img, r, wall, roof, 2, lv >= 2)
		if age >= 1:
			PixelCanvas.rect(img, Rect2i(r.position.x, r.end.y - 1, r.size.x, 1), Palette.DESERT_STONE[1])
		if age >= 2:
			for x: int in [r.position.x, r.end.x - 1]:
				PixelCanvas.px(img, x, r.end.y - 2, Palette.DESERT_STONE[2])
		if lv >= 4:
			PixelCanvas.px(img, r.position.x + 3, r.end.y - 2, Palette.WINDOW_GLOW[1])


# --- Części ------------------------------------------------------------------------------------

## Ściana od frontu z jasnym górnym brzegiem i cieniem od wschodu.
static func _block(img: Image, r: Rect2i, wall: Array[Color]) -> void:
	PixelCanvas.rect(img, r, wall[2])
	PixelCanvas.rect(img, Rect2i(r.position, Vector2i(r.size.x, 1)), wall[3])
	PixelCanvas.rect(img, Rect2i(r.end.x - 1, r.position.y + 1, 1, r.size.y - 1), wall[1])


## Wieża z góry: płaski dach z attyką, a pod nim `face` rzędów ściany (-1: dach kwadratowy, reszta ściana). `crenels`: blanki.
static func _tower(img: Image, r: Rect2i, wall: Array[Color], roof: Array[Color], face: int = -1, crenels: bool = true) -> void:
	var low := face if face >= 0 else r.size.y - r.size.x - 1
	_block(img, r, wall)
	var inner := Rect2i(r.position + Vector2i.ONE, r.size - Vector2i(2, 2 + low))
	PixelCanvas.rect(img, inner, roof[2])
	PixelCanvas.rect(img, Rect2i(inner.position, Vector2i(inner.size.x, 1)), roof[0])
	PixelCanvas.rect(img, Rect2i(r.position.x, r.end.y - low - 1, r.size.x, 1), wall[3])
	if crenels:
		for x in range(r.position.x + 1, r.end.x - 1, 2):
			PixelCanvas.px(img, x, r.position.y, wall[1])
			PixelCanvas.px(img, x, r.end.y - low - 1, wall[1])


## Kopuła o promieniu 2–4 px, z podstawą w rzędzie `base` i osią między kolumnami `cx` i `cx` + 1; na szczycie gałka `tip`.
static func _dome(img: Image, cx: int, base: int, radius: int, ramp: Array[Color], tip: Color) -> void:
	var halves: Array = [[1, 2, 2], [2, 3, 3], [2, 3, 4, 4]][radius - 2]
	var top := base - halves.size() + 1
	for j in halves.size():
		var half: int = halves[j]
		for i in 2 * half:
			var col := ramp[2]
			if i < half - 1 and j < halves.size() - 1:
				col = ramp[3]
			elif i >= 2 * half - 1 or j == halves.size() - 1:
				col = ramp[1]
			PixelCanvas.px(img, cx - half + 1 + i, top + j, col)
	PixelCanvas.rect(img, Rect2i(cx, top - 1, 2, 1), tip)


## Przejście `r` z łukiem w ramce `rim`; w środku drzwi (TIMBER[0]), po których BuildingTextures stawia pochodnię.
static func _arch(img: Image, r: Rect2i, rim: Color) -> void:
	PixelCanvas.rect(img, Rect2i(r.position.x - 1, r.position.y, r.size.x + 2, r.size.y), rim)
	PixelCanvas.rect(img, Rect2i(r.position.x, r.position.y - 1, r.size.x, 1), rim)
	PixelCanvas.rect(img, r, Palette.TIMBER[0])
	if r.size.x > 2:
		for x: int in [r.position.x, r.end.x - 1]:
			PixelCanvas.px(img, x, r.position.y, rim)
