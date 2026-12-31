class_name CrusaderBuildingArt
extends RefCounted
## Budynki de Molaya i von Jungingena (#1432, ADR 0252, makiety z #1426). Komandorię (Dwór), Donżon, bramę i Kaplicę w stylu
## zakonu ma de Molay w epokach I–III (jasny kamień, okrągłe wieże, dachy z czerwonej gliny), a von Jungingen w IV–VI (cegła,
## kwadratowe wieże, szczyt schodkowy i ciemna dachówka). Reszta budynków ma zwykły kształt, a kolory pustyni w każdej epoce
## daje DesertBuildingArt.paint. Obrys w kratkach, statystyki i rodzaje się nie zmieniają, więc symulacja o tym nie wie.
## Krzyż na Kaplicy jest biały; czerwonego krzyża na budynkach nie ma, bo w tej skali miałby proste ramiona.
@warning_ignore_start("integer_division")

const Style := VikingBuildingArt.Style
const Kind := BuildingTypes.Kind
const STYLES: Array[Style] = [Style.MOLAY, Style.JUNGINGEN]
## Budynki z rysunkiem w stylu zakonu w epokach władcy.
const OWN_KINDS: Array[int] = [Kind.MANOR, Kind.KEEP, Kind.GATE, Kind.CHAPEL]


static func is_crusader(style: Style) -> bool:
	return STYLES.has(style)


## Czy budynek w całości rysuje draw(). Gruz i plac budowy są zwykłe.
static func draws(style: Style, kind: int, level: int, state: int) -> bool:
	return is_crusader(style) and level >= 1 and state != BuildingTypes.State.RUBBLE and OWN_KINDS.has(kind) \
			and DesertBuildingArt.is_own_age(style, Ages.of_level(level))


## Rysuje cały budynek z obrysem. Proporzec i drzwi w zwykłych kolorach, bo po nich szuka BuildingTextures.
static func draw(img: Image, style: Style, kind: int, level: int, vertical: bool) -> void:
	var age := Ages.of_level(level)
	var lv := VikingBuildingArt.level_in_age(kind, level)
	var wall := DesertBuildingArt.wall_ramp(style, age)
	var roof := DesertBuildingArt.roof_ramp(style, age)
	var round_towers := style == Style.MOLAY
	match kind:
		Kind.MANOR:
			if round_towers:
				_draw_templar_house(img, level, wall, roof)
			else:
				_draw_brick_castle(img, level - Ages.total_level(VikingBuildingArt.LAST_OWN_AGE + 1, 1) + 1, wall, roof)
		Kind.KEEP:
			if round_towers:
				_draw_round_keep(img, age, lv, wall)
			else:
				_draw_brick_keep(img, wall, roof)
		Kind.CHAPEL:
			_draw_chapel(img, age, lv, wall, roof)
		Kind.GATE:
			_draw_gate(img, age, lv, wall, roof, vertical, round_towers)
			return  # łączy się z murem, więc bez obrysu (BuildingArt.has_outline)
	BuildingArt._outline_and_light(img)


# --- Komandoria --------------------------------------------------------------------------------

## Komandoria de Molaya, `n` to poziom 1–15; każdy dokłada jedną część: dom z dachem, wieże, okna, a w epoce III wielką wieżę.
static func _draw_templar_house(img: Image, n: int, wall: Array[Color], roof: Array[Color]) -> void:
	var gold := Palette.THATCH[2]
	DesertBuildingArt._block(img, Rect2i(1, 8, 14, 7), wall)
	PixelCanvas.roof_gable(img, Rect2i(1, 4, 14, 6), true, roof, roof[3], 3)
	if n >= 2:
		_round(img, 0, 5, 5, 5, wall)
	if n >= 6:
		_round(img, 11, 5, 5, 5, wall)
	if n >= 11:
		_round(img, 4, 1, 8, 4, wall)
	if n >= 5:
		for x: int in [6, 9]:
			PixelCanvas.px(img, x, 10, Palette.WINDOW_GLOW[2])
	if n >= 7:
		PixelCanvas.rect(img, Rect2i(1, 14, 14, 1), Palette.DESERT_STONE[1])
	if n >= 8:
		PixelCanvas.rect(img, Rect2i(2, 11, 1, 2), Palette.WINDOW_GLOW[1])
	if n >= 9:
		PixelCanvas.rect(img, Rect2i(13, 11, 1, 2), Palette.WINDOW_GLOW[1])
	if n >= 12:
		PixelCanvas.rect(img, Rect2i(5, 9, 6, 1), roof[2])
	if n >= 13:
		PixelCanvas.rect(img, Rect2i(7, 4, 2, 2), roof[1])
	if n >= 14:
		for x: int in [2, 13]:
			PixelCanvas.px(img, x, 7, gold)
	if n >= 15:
		PixelCanvas.rect(img, Rect2i(7, 3, 2, 1), gold)
		for x: int in [6, 9]:
			PixelCanvas.px(img, x, 4, gold)
	DesertBuildingArt._arch(img, Rect2i(7, 12, 2, 3), gold if n >= 10 else (roof[1] if n >= 4 else wall[0]))
	if n >= 3:
		PixelCanvas.pennant(img, Vector2i(7, 0) if n >= 11 else Vector2i(2, 2), Palette.ACCENT)


## Zamek zakonny von Jungingena, `n` to poziom 1–15 w epokach IV–VI. Od początku ma szczyt schodkowy, dwie wieże i proporzec.
static func _draw_brick_castle(img: Image, n: int, wall: Array[Color], roof: Array[Color]) -> void:
	var gold := Palette.THATCH[2]
	var white := Palette.KASBA_WHITE
	DesertBuildingArt._block(img, Rect2i(1, 7, 14, 8), wall)
	PixelCanvas.roof_gable(img, Rect2i(1, 3, 14, 6), true, roof, roof[3], 5)
	for s in 4:
		DesertBuildingArt._block(img, Rect2i(7 - s, 3 + s, 2 + 2 * s, 12 - s), wall)
	for x: int in [0, 12]:
		_spire(img, x, 3, 12, wall, roof)
		if n >= 5:
			PixelCanvas.rect(img, Rect2i(x, 7, 4, 1), white[2])
		if n >= 3:
			PixelCanvas.px(img, x + 1, 9, Palette.WINDOW_GLOW[2])
		if n >= 11:
			PixelCanvas.px(img, x + 2, 9, Palette.WINDOW_GLOW[2])
		if n >= 12:
			PixelCanvas.rect(img, Rect2i(x + 1, 3, 2, 1), gold)
	for part: Array in [[2, 7], [2, 8], [4, 5], [4, 10]]:  # blendy
		if n >= int(part[0]):
			PixelCanvas.rect(img, Rect2i(int(part[1]), 8, 1, 2), white[3])
	if n >= 6:
		for x: int in [4, 11]:
			PixelCanvas.rect(img, Rect2i(x, 11, 1, 2), Palette.WINDOW_GLOW[1])
	if n >= 7:
		PixelCanvas.rect(img, Rect2i(1, 14, 14, 1), Palette.DESERT_STONE[2])
	if n >= 9:
		PixelCanvas.rect(img, Rect2i(5, 6, 6, 1), gold)
	if n >= 10:
		for x: int in [2, 13]:
			PixelCanvas.rect(img, Rect2i(x, 11, 1, 2), white[3])
	if n >= 13:
		for x: int in [7, 8]:
			PixelCanvas.px(img, x, 4, Palette.WINDOW_GLOW[2])
	if n >= 14:  # złote stopnie szczytu
		for at: Vector2i in [Vector2i(5, 5), Vector2i(10, 5), Vector2i(6, 4), Vector2i(9, 4)]:
			PixelCanvas.px(img, at.x, at.y, gold)
	DesertBuildingArt._arch(img, Rect2i(7, 12, 2, 3), gold if n >= 15 else (white[2] if n >= 8 else wall[0]))
	PixelCanvas.pennant(img, Vector2i(7, 0), Palette.ACCENT)


# --- Donżon, Kaplica i brama ---------------------------------------------------------------------

## Okrągły donżon de Molaya. Poziomy: 1 wieża, 2 szersza, 3 górna wieża, 4 okna, 5 proporzec. Epoka II ma kamienny cokół,
## a III jeszcze złotą gałkę.
static func _draw_round_keep(img: Image, age: int, lv: int, wall: Array[Color]) -> void:
	if lv < 2:
		_round(img, 3, 3, 10, 2, wall)
	else:
		_round(img, 2, 1, 12, 2, wall)
	if age >= 1:
		PixelCanvas.rect(img, Rect2i(5, 14, 6, 1), Palette.DESERT_STONE[1])
	if lv >= 3:
		_round(img, 5, 3, 6, 2, wall)
	if age >= 2:
		PixelCanvas.rect(img, Rect2i(7, 5, 2, 1), Palette.THATCH[2])
	if lv >= 4:
		for x: int in [4, 11]:
			PixelCanvas.px(img, x, 12, Palette.WINDOW_GLOW[2])
	PixelCanvas.rect(img, Rect2i(7, 13, 2, 2), Palette.TIMBER[0])
	if lv >= 5:
		PixelCanvas.pennant(img, Vector2i(7, 1), Palette.ACCENT)


## Ceglany donżon von Jungingena: epoki IV–VI mają po jednym rysunku (VikingBuildingArt.level_in_age), więc jest od razu gotowy.
static func _draw_brick_keep(img: Image, wall: Array[Color], roof: Array[Color]) -> void:
	DesertBuildingArt._tower(img, Rect2i(2, 2, 12, 13), wall, roof, 4)
	PixelCanvas.rect(img, Rect2i(3, 11, 10, 1), Palette.KASBA_WHITE[2])
	PixelCanvas.roof_hip(img, Rect2i(5, 4, 6, 5), roof, Palette.THATCH[2])
	for x: int in [4, 11]:
		PixelCanvas.px(img, x, 13, Palette.WINDOW_GLOW[2])
	PixelCanvas.rect(img, Rect2i(7, 13, 2, 2), Palette.TIMBER[0])
	PixelCanvas.pennant(img, Vector2i(7, 1), Palette.ACCENT)


## Kapliczka, od epoki II Kaplica: izba z krzyżem na szczycie. Poziomy: 1 izba, 2 udeptana ziemia, 3 okna, 4 obramowane
## drzwi, 5 lampy. Od epoki II izba jest szersza i ma kamienny cokół.
static func _draw_chapel(img: Image, age: int, lv: int, wall: Array[Color], roof: Array[Color]) -> void:
	var late := age >= 1
	var r := Rect2i(0, 4, 8, 3) if late else Rect2i(1, 4, 6, 3)
	if lv >= 2:
		PixelCanvas.rect(img, Rect2i(2, 7, 4, 1), Palette.DESERT_PATH[2])
	DesertBuildingArt._block(img, r, wall)
	PixelCanvas.rect(img, Rect2i(r.position.x, 3, r.size.x, 1), roof[2])
	PixelCanvas.rect(img, Rect2i(r.position.x, 4, r.size.x, 1), roof[1])
	if late:
		PixelCanvas.rect(img, Rect2i(0, 6, 8, 1), Palette.DESERT_STONE[1])
	if lv >= 4:
		PixelCanvas.rect(img, Rect2i(2, 5, 4, 2), Palette.THATCH[2])
	if lv >= 3:
		for x: int in [1, 6]:
			PixelCanvas.px(img, x, 5, Palette.WINDOW_GLOW[2])
	PixelCanvas.rect(img, Rect2i(3, 5, 2, 2), Palette.TIMBER[0])
	if lv >= 5:
		for x: int in [1, 6]:
			PixelCanvas.px(img, x, 7, Palette.WINDOW_GLOW[1])
	PixelCanvas.rect(img, Rect2i(3, 0, 1, 3), Palette.INK)
	PixelCanvas.rect(img, Rect2i(2, 1, 3, 1), Palette.INK)


## Brama (3×1, `vertical` 1×3): przejazd z łukiem między dwiema wieżami, okrągłymi u de Molaya. Poziomy: 1 gładka, 2 cokół,
## 3 obramowany łuk, 4 okna, 5 pas nad łukiem.
static func _draw_gate(img: Image, age: int, lv: int, wall: Array[Color], roof: Array[Color], vertical: bool, round_towers: bool) -> void:
	var length := 3 * BuildingArt.CELL
	if vertical:
		DesertBuildingArt._block(img, Rect2i(1, 6, 6, length - 12), wall)
		PixelCanvas.rect(img, Rect2i(2, 7, 4, length - 14), roof[2])
		PixelCanvas.rect(img, Rect2i(2, 7, 1, length - 14), roof[0])
		for x: int in [1, 6]:
			PixelCanvas.rect(img, Rect2i(x, 9, 1, 6), Palette.BUILDING_OUTLINE)  # przejazd z boku
			if lv >= 3:
				for y: int in [8, 15]:
					PixelCanvas.px(img, x, y, Palette.THATCH[2])
		if lv >= 5:
			PixelCanvas.rect(img, Rect2i(3, 11, 2, 2), Palette.KASBA_WHITE[2])
	else:
		DesertBuildingArt._block(img, Rect2i(6, 1, 12, 7), wall)
		if lv >= 5:
			PixelCanvas.rect(img, Rect2i(7, 2, 10, 1), roof[2] if round_towers else Palette.KASBA_WHITE[2])
		DesertBuildingArt._arch(img, Rect2i(10, 4, 4, 4), Palette.DESERT_STONE[3] if lv >= 3 else wall[0])
	for n in 2:
		var at := Vector2i(0, n * (length - 8)) if vertical else Vector2i(n * (length - 7), 0)
		if round_towers:
			_round(img, at.x, at.y, 7, 1, wall)
		else:
			DesertBuildingArt._tower(img, Rect2i(at, Vector2i(7, 8)), wall, roof, 2)
		if lv >= 2 or age >= 1:
			PixelCanvas.rect(img, Rect2i(at.x + 2, at.y + 7, 3, 1), Palette.DESERT_STONE[1])
		if age >= 2:
			PixelCanvas.px(img, at.x + 3, at.y + 3, Palette.THATCH[2])
		if lv >= 4:
			PixelCanvas.px(img, at.x + 3, at.y + 6, Palette.WINDOW_GLOW[1])


# --- Części ------------------------------------------------------------------------------------

## Okrągła wieża o średnicy `d` od punktu (`left`, `top`): taras z blankami, a pod nim `face` rzędów ściany.
static func _round(img: Image, left: int, top: int, d: int, face: int, wall: Array[Color]) -> void:
	var c := (d - 1) / 2.0
	var edge := c + 0.3
	for x in d:
		var half := sqrt(maxf(0.0, edge * edge - (x - c) * (x - c)))
		var col := wall[3] if x < d / 3 else (wall[2] if x < d - maxi(1, d / 4) else wall[1])
		for y in range(int(c), int(c + half) + face + 1):
			PixelCanvas.px(img, left + x, top + y, col)
	for y in d:
		for x in d:
			var dist := Vector2(x - c, y - c).length()
			if dist > edge:
				continue
			var col := wall[3]
			if dist <= c - 0.8:
				var shaded := Vector2(x - c, y - 1 - c).length() > c - 0.8
				col = Palette.DESERT_STONE[0 if shaded else 2]
			elif d > 6 and (x + y) % 3 == 0:
				col = wall[1]
			PixelCanvas.px(img, left + x, top + y, col)


## Kwadratowa wieża 4 px szerokości i `h` px wysokości ze spiczastym dachem.
static func _spire(img: Image, x: int, top: int, h: int, wall: Array[Color], roof: Array[Color]) -> void:
	DesertBuildingArt._block(img, Rect2i(x, top + 4, 4, h - 4), wall)
	for y in 4:
		var half := 1 + y / 2
		for i in half * 2:
			PixelCanvas.px(img, x + 2 - half + i, top + y, roof[2 if i < half else 1])
