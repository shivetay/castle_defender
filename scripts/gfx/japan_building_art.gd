class_name JapanBuildingArt
extends RefCounted
## Budynki Nobunagi i Ieyasu (#1456, ADR 0254). Goten (Dwór), Donżon, bramę i Kaplicę w stylu władcy ma Nobunaga w epokach
## I–III (drewniany zamek górski: ciemne drewno, strzecha, kamienny cokół), a Ieyasu w IV–VI (biały donżon z piętrowymi
## dachami na pochyłej kamiennej podstawie). W tych epokach reszta domów dostaje tylko kolor dachu (paint): strzechę albo
## ciemną dachówkę z białym tynkiem. W pozostałych epokach zostają zwykłe budynki z proporcem władcy.
## Obrys w kratkach, statystyki i rodzaje się nie zmieniają, więc symulacja o tym nie wie. Zimą działa zwykły SnowCover,
## bo dachy są z ramp, które zna. Kaplica nie ma bramy torii, a budynki herbów rodów.
@warning_ignore_start("integer_division")

const Style := VikingBuildingArt.Style
const Kind := BuildingTypes.Kind
const STYLES: Array[Style] = [Style.NOBUNAGA, Style.IEYASU]
## Budynki z rysunkiem w stylu władcy w jego epokach.
const OWN_KINDS: Array[int] = [Kind.MANOR, Kind.KEEP, Kind.GATE, Kind.CHAPEL]

## Ściany Nobunagi: drewno, którego SnowCover nie prószy, więc zimą deski nie są w kropki.
const WALL_WOOD: Array[Color] = [Palette.WOOD[0], Palette.WOOD[0], Palette.WOOD[1], Palette.WOOD[2]]

## Zamiany kolorów (paint) według stylu, liczone raz.
static var _swaps: Dictionary[int, Dictionary] = {}


static func is_japan(style: Style) -> bool:
	return STYLES.has(style)


## Czy epoka (indeks) ma własne kształty władcy: Nobunaga I–III, Ieyasu IV–VI.
static func is_own_age(style: Style, age: int) -> bool:
	return is_japan(style) and (age > VikingBuildingArt.LAST_OWN_AGE) == (style == Style.IEYASU)


## Ściany, dach i kamień cokołu: drewno pod strzechą albo biały tynk pod dachówką.
static func wall_ramp(style: Style) -> Array[Color]:
	return WALL_WOOD if style == Style.NOBUNAGA else Palette.KASBA_WHITE


static func roof_ramp(style: Style) -> Array[Color]:
	return Palette.ROOF_THATCH if style == Style.NOBUNAGA else Palette.ROOF_SLATE


static func stone_ramp(style: Style) -> Array[Color]:
	return Palette.STONE_DARK if style == Style.NOBUNAGA else Palette.STONE_COLD


# --- Kolory ------------------------------------------------------------------------------------

## Kolory dachów i tynku gotowego obrazu w epokach władcy. Proporce, drzwi i lampki trzeba wykryć wcześniej, a śnieg
## położyć później (BuildingTextures). Mury i trofeum sezonu zostają.
static func paint(img: Image, style: Style, kind: int, level: int) -> void:
	var age := BuildConfig.level_age(kind, level) if BuildConfig.is_gold_building(kind) else Ages.of_level(level)
	if not is_own_age(style, age) or kind == Kind.TROPHY or BuildingTypes.is_wall_line(kind):
		return
	if not _swaps.has(style):
		_swaps[style] = _swap(style)
	TerrainRenderer.recolor(img, _swaps[style] as Dictionary[int, int])


static func _swap(style: Style) -> Dictionary[int, int]:
	var pairs: Array[Array] = []
	var roof := roof_ramp(style)
	for ramp: Array[Color] in [Palette.ROOF_SHINGLE, Palette.ROOF_GONT, Palette.ROOF_TILE_DARK, Palette.ROOF_MANOR,
			Palette.ROOF_TILE_RED, Palette.SHINGLE]:
		for i in ramp.size():
			pairs.append([ramp[i], roof[i]])
	if style == Style.IEYASU:
		for i in Palette.PLASTER.size():
			pairs.append([Palette.PLASTER[i], Palette.KASBA_WHITE[i + 2]])
	return TerrainRenderer.swap_of(pairs)


## Kolory proporca [górny rząd, dolny]: złoty Nobunagi, biały ze złotem Ieyasu.
static func flag(style: Style) -> Array[Color]:
	return [Palette.THATCH[2], Palette.THATCH[1]] if style == Style.NOBUNAGA else [Palette.INK, Palette.THATCH[2]]


# --- Własne rysunki ----------------------------------------------------------------------------

## Czy budynek w całości rysuje draw(). Gruz i plac budowy są zwykłe.
static func draws(style: Style, kind: int, level: int, state: int) -> bool:
	return is_japan(style) and level >= 1 and state != BuildingTypes.State.RUBBLE and OWN_KINDS.has(kind) \
			and is_own_age(style, Ages.of_level(level))


## Rysuje cały budynek z obrysem. Proporzec i drzwi w zwykłych kolorach, bo po nich szuka BuildingTextures.
static func draw(img: Image, style: Style, kind: int, level: int, vertical: bool) -> void:
	var age := Ages.of_level(level)
	var lv := VikingBuildingArt.level_in_age(kind, level)
	match kind:
		Kind.MANOR:
			if style == Style.NOBUNAGA:
				_draw_mountain_hall(img, level)
			else:
				_draw_white_castle(img, level - Ages.total_level(VikingBuildingArt.LAST_OWN_AGE + 1, 1) + 1)
		Kind.KEEP:
			_draw_keep(img, style, age, lv)
		Kind.CHAPEL:
			_draw_chapel(img, style, age, lv)
		Kind.GATE:
			_draw_gate(img, style, age, lv, vertical)
			return  # łączy się z murem, więc bez obrysu (BuildingArt.has_outline)
	BuildingArt._outline_and_light(img)


## Goten Nobunagi, `n` to poziom 1–15; każdy dokłada jedną część: hala pod strzechą, cokół, papierowe ściany, piętro
## i skrzydła.
static func _draw_mountain_hall(img: Image, n: int) -> void:
	var wall := wall_ramp(Style.NOBUNAGA)
	var roof := roof_ramp(Style.NOBUNAGA)
	var gold := Palette.THATCH[2]
	var paper := Palette.KASBA_WHITE[3]
	DesertBuildingArt._block(img, Rect2i(1, 9, 14, 6), wall)
	if n >= 2:
		PixelCanvas.rect(img, Rect2i(1, 14, 14, 1), stone_ramp(Style.NOBUNAGA)[2])
	if n >= 4:
		PixelCanvas.rect(img, Rect2i(3, 11, 2, 2), paper)
	if n >= 5:
		PixelCanvas.rect(img, Rect2i(11, 11, 2, 2), paper)
	_eaves(img, Rect2i(0, 5, 16, 5), roof)
	if n >= 6:
		DesertBuildingArt._block(img, Rect2i(5, 3, 6, 3), wall)
		_eaves(img, Rect2i(3, 0, 10, 4), roof)
	if n >= 7:
		PixelCanvas.px(img, 6, 5, Palette.WINDOW_GLOW[2])
	if n >= 8:
		PixelCanvas.px(img, 9, 5, Palette.WINDOW_GLOW[2])
	if n >= 9:
		PixelCanvas.rect(img, Rect2i(6, 0, 4, 1), gold)
	for part: Array in [[11, 0], [12, 11]]:  # skrzydła z własnym daszkiem
		if n >= int(part[0]):
			_eaves(img, Rect2i(int(part[1]), 8, 5, 3), roof)
	if n >= 13:
		PixelCanvas.rect(img, Rect2i(5, 6, 6, 1), Palette.ROOF_TILE_RED[1])
	PixelCanvas.rect(img, Rect2i(6, 11, 4, 4), gold if n >= 10 else wall[1])
	PixelCanvas.rect(img, Rect2i(7, 12, 2, 3), Palette.TIMBER[0])
	if n >= 14:
		for x: int in [5, 10]:
			PixelCanvas.px(img, x, 13, Palette.WINDOW_GLOW[1])
	if n >= 15:
		for x: int in [3, 12]:
			PixelCanvas.px(img, x, 2, gold)
	if n >= 3:
		PixelCanvas.pennant(img, Vector2i(1, 2), Palette.ACCENT)


## Goten Ieyasu, `n` to poziom 1–15 w epokach IV–VI: biały donżon na pochyłej podstawie. Od początku ma dwa dachy
## i proporzec, od 6. poziomu trzy.
static func _draw_white_castle(img: Image, n: int) -> void:
	var wall := wall_ramp(Style.IEYASU)
	var roof := roof_ramp(Style.IEYASU)
	var stone := stone_ramp(Style.IEYASU)
	var gold := Palette.THATCH[2]
	var tall := n >= 6
	_base(img, 12, 15, 1, 14, stone)
	DesertBuildingArt._block(img, Rect2i(2, 9, 12, 4), wall)
	DesertBuildingArt._block(img, Rect2i(4, 5, 8, 3), wall)
	_eaves(img, Rect2i(1, 7, 14, 3), roof)
	if tall:
		DesertBuildingArt._block(img, Rect2i(5, 2, 6, 2), wall)
	_eaves(img, Rect2i(3, 3, 10, 3), roof)
	if tall:
		_eaves(img, Rect2i(4, 0, 8, 3), roof)
	for part: Array in [[2, 4, 11], [3, 11, 11], [4, 5, 6], [5, 10, 6]]:  # okna
		if n >= int(part[0]):
			PixelCanvas.px(img, int(part[1]), int(part[2]), Palette.WINDOW_GLOW[2])
	if n >= 7:
		PixelCanvas.rect(img, Rect2i(7, 6, 2, 1), Palette.WINDOW_GLOW[1])
	if n >= 8:
		PixelCanvas.rect(img, Rect2i(6, 0, 4, 1), gold)
	if n >= 9:  # trójkątny szczyt na dolnym dachu
		PixelCanvas.rect(img, Rect2i(7, 7, 2, 1), wall[3])
		PixelCanvas.rect(img, Rect2i(6, 8, 4, 1), wall[3])
	if n >= 11:
		PixelCanvas.rect(img, Rect2i(7, 8, 2, 1), gold)
	if n >= 12:
		for x: int in [3, 12]:
			PixelCanvas.px(img, x, 4, gold)
	if n >= 13:
		for x: int in [1, 14]:
			PixelCanvas.px(img, x, 8, gold)
	if n >= 14:
		for x: int in [5, 10]:
			PixelCanvas.px(img, x, 13, Palette.WINDOW_GLOW[1])
	if n >= 15:
		for x: int in [4, 11]:
			PixelCanvas.px(img, x, 1, gold)
	PixelCanvas.rect(img, Rect2i(6, 11, 4, 4), gold if n >= 10 else roof[1])
	PixelCanvas.rect(img, Rect2i(7, 12, 2, 3), Palette.TIMBER[0])
	PixelCanvas.pennant(img, Vector2i(12, 0), Palette.ACCENT)


## Donżon. U Nobunagi poziomy: 1 wieża, 2 szeroki parter, 3 górne piętro, 4 okna, 5 proporzec; epoka II ma kamienny cokół,
## a III jeszcze złotą kalenicę. Ieyasu ma w epokach IV–VI po jednym rysunku (VikingBuildingArt.level_in_age).
static func _draw_keep(img: Image, style: Style, age: int, lv: int) -> void:
	var wall := wall_ramp(style)
	var roof := roof_ramp(style)
	var stone := stone_ramp(style)
	var wide := lv >= 2
	if style == Style.IEYASU:
		_base(img, 12, 15, 1, 14, stone)
	DesertBuildingArt._block(img, Rect2i(2, 10, 12, 3 if style == Style.IEYASU else 5) if wide else Rect2i(4, 10, 8, 5), wall)
	if age >= 1 and style == Style.NOBUNAGA:
		PixelCanvas.rect(img, Rect2i(2, 14, 12, 1) if wide else Rect2i(4, 14, 8, 1), stone[2])
	DesertBuildingArt._block(img, Rect2i(4, 6, 8, 3), wall)
	_eaves(img, Rect2i(1, 8, 14, 3) if wide else Rect2i(3, 5, 10, 4), roof)
	if wide:
		_eaves(img, Rect2i(3, 4, 10, 3), roof)
	if lv >= 3:
		DesertBuildingArt._block(img, Rect2i(5, 3, 6, 2), wall)
		_eaves(img, Rect2i(4, 1, 8, 3), roof)
	if lv >= 4:
		for x: int in [4, 11]:
			PixelCanvas.px(img, x, 12, Palette.WINDOW_GLOW[2])
	if age >= 2 and lv >= 3:
		PixelCanvas.rect(img, Rect2i(6, 1, 4, 1), Palette.THATCH[2])
	PixelCanvas.rect(img, Rect2i(7, 13, 2, 2), Palette.TIMBER[0])
	if lv >= 5:
		PixelCanvas.pennant(img, Vector2i(12, 0), Palette.ACCENT)


## Kapliczka, od epoki II Kaplica: mała izba pod wywiniętym dachem. Poziomy: 1 izba, 2 kamienny próg, 3 okna, 4 obramowane
## drzwi, 5 lampy. Od epoki II izba jest szersza i ma cokół, od III złotą kalenicę.
static func _draw_chapel(img: Image, style: Style, age: int, lv: int) -> void:
	var wall := wall_ramp(style)
	var late := age >= 1
	DesertBuildingArt._block(img, Rect2i(0, 4, 8, 3) if late else Rect2i(1, 4, 6, 3), wall)
	if late:
		PixelCanvas.rect(img, Rect2i(0, 6, 8, 1), stone_ramp(style)[2])
	if lv >= 2:
		PixelCanvas.rect(img, Rect2i(2, 7, 4, 1), stone_ramp(style)[3])
	if lv >= 4:
		PixelCanvas.rect(img, Rect2i(2, 5, 4, 2), Palette.THATCH[2])
	if lv >= 3:
		for x: int in [1, 6]:
			PixelCanvas.px(img, x, 5, Palette.WINDOW_GLOW[2])
	PixelCanvas.rect(img, Rect2i(3, 5, 2, 2), Palette.TIMBER[0])
	_eaves(img, Rect2i(0, 0, 8, 5), roof_ramp(style))
	if age >= 2:
		PixelCanvas.rect(img, Rect2i(3, 0, 2, 1), Palette.THATCH[2])
	if lv >= 5:
		for x: int in [1, 6]:
			PixelCanvas.px(img, x, 7, Palette.WINDOW_GLOW[1])


## Brama (3×1, `vertical` 1×3) z jednym długim dachem nad przejazdem. Poziomy: 1 gładka, 2 kamienne naroża, 3 obramowane
## wrota, 4 okna, 5 złota kalenica.
static func _draw_gate(img: Image, style: Style, age: int, lv: int, vertical: bool) -> void:
	var length := 3 * BuildingArt.CELL
	var wall := wall_ramp(style)
	var roof := roof_ramp(style)
	var stone := stone_ramp(style)
	var gold := Palette.THATCH[2]
	if vertical:
		DesertBuildingArt._block(img, Rect2i(0, 1, 8, length - 1), wall)
		PixelCanvas.roof_gable(img, Rect2i(0, 1, 8, length - 5), false, roof, gold if lv >= 5 else roof[3], 7)
		for x: int in [0, 7]:
			PixelCanvas.rect(img, Rect2i(x, 9, 1, 6), Palette.BUILDING_OUTLINE)  # przejazd z boku
			if lv >= 3:
				for y: int in [8, 15]:
					PixelCanvas.px(img, x, y, gold)
			if lv >= 2 or age >= 1:
				PixelCanvas.rect(img, Rect2i(x, length - 2, 1, 2), stone[2])
		if lv >= 4:
			PixelCanvas.rect(img, Rect2i(3, length - 3, 2, 1), Palette.WINDOW_GLOW[2])
		return
	DesertBuildingArt._block(img, Rect2i(1, 4, length - 2, 4), wall)
	_eaves(img, Rect2i(0, 0, length, 5), roof)
	if lv >= 5:
		PixelCanvas.rect(img, Rect2i(5, 0, length - 10, 1), gold)
	PixelCanvas.rect(img, Rect2i(9, 5, 6, 3), gold if lv >= 3 else wall[1])
	PixelCanvas.rect(img, Rect2i(10, 5, 4, 3), Palette.TIMBER[0])
	for x: int in [1, length - 5]:
		if lv >= 2 or age >= 1:
			PixelCanvas.rect(img, Rect2i(x, 7, 4, 1), stone[2])
		if lv >= 4:
			PixelCanvas.px(img, x + (4 if x == 1 else -1), 6, Palette.WINDOW_GLOW[2])
		if age >= 2:
			PixelCanvas.px(img, x + 1, 5, gold)


# --- Części ------------------------------------------------------------------------------------

## Dach z wywiniętymi okapami w `r`: jasna kalenica, połać szersza ku dołowi, ciemny okap i rogi uniesione o 1 px.
static func _eaves(img: Image, r: Rect2i, roof: Array[Color]) -> void:
	var h := r.size.y
	for j in h:
		var inset := h - 1 - j
		for x in range(r.position.x + inset, r.end.x - inset):
			var col := roof[2] if x < r.get_center().x else roof[1]
			if j == 0:
				col = roof[3]
			elif j == h - 1:
				col = roof[0]
			PixelCanvas.px(img, x, r.position.y + j, col)
	PixelCanvas.px(img, r.position.x, r.end.y - 1, Color.TRANSPARENT)
	PixelCanvas.px(img, r.end.x - 1, r.end.y - 1, Color.TRANSPARENT)
	PixelCanvas.px(img, r.position.x, r.end.y - 2, roof[3])
	PixelCanvas.px(img, r.end.x - 1, r.end.y - 2, roof[2])


## Pochyła kamienna podstawa między rzędami `top` i `bottom` (bez niego), u dołu od kolumny `left` szeroka na `w`.
static func _base(img: Image, top: int, bottom: int, left: int, w: int, stone: Array[Color]) -> void:
	for y in range(top, bottom):
		var inset := 1 if y == top else 0
		for x in range(left + inset, left + w - inset):
			var joint := (x + 2 * (y % 2)) % 4 == 0
			PixelCanvas.px(img, x, y, stone[1] if joint else stone[2])
