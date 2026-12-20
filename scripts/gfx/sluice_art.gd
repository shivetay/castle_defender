class_name SluiceArt
extends RefCounted
## Śluza (2×2, #1273, ADR 0196) z góry: kanał między dwoma kamiennymi przyczółkami, a w nim zamknięte wrota z desek.
## Kanał biegnie do boku z Fosą zalewową (BuildGrid.moat_side), a za wrotami od tej strony pieni się woda. Poziomy
## w epoce: 1 wrota i przyczółki, 2 kołowroty, 3 jasne krawędzie kamienia, 4 drugie wrota, 5 dach nad kołowrotami
## i proporzec. Epoki V i VI mają ten sam układ w swoim kamieniu. Stany zniszczeń i obrys dokłada BuildingArt.

const WATER := Palette.TERRAIN_WATER
## Bok obrazu 2×2 w pikselach.
const SIDE := 16


## Czy rodzaj `kind` na poziomie `level` (narastająco) rysuje się tutaj.
static func draws(kind: int, level: int) -> bool:
	return kind == BuildingTypes.Kind.SLUICE and level >= 1


## `mask`: bok z fosą (bit BuildingTypes.N/E/S/W); 0 rysuje się jak południe.
static func draw(img: Image, level: int, mask: int) -> void:
	var age := Ages.of_level(level)
	var local := Ages.local_level(level)
	if mask == BuildingTypes.E or mask == BuildingTypes.W:
		_draw_across(img, local, age, mask == BuildingTypes.E)
	else:
		_draw_along(img, local, age, mask != BuildingTypes.N)


## Kanał z północy na południe; `south`: fosa jest od południa.
static func _draw_along(img: Image, local: int, age: int, south: bool) -> void:
	var stone := BuildingArt.age_stone(age)
	PixelCanvas.rect(img, Rect2i(4, 0, 8, SIDE), stone[1])
	_water(img, Rect2i(5, 0, 6, SIDE))
	_pier(img, Rect2i(1, 3, 4, 8), stone, local >= 3, 3)
	_pier(img, Rect2i(11, 3, 4, 8), stone, local >= 3, 5)
	_boards(img, Rect2i(5, 5, 6, 5))
	for x in range(5, 11):
		_foam(img, Vector2i(x, 10 if south else 2), Vector2i(x, 11 if south else 1), x)
	_beam(img, Rect2i(1, 3, 14, 1))
	if local >= 2:
		for x: int in [2, 12]:
			_winch(img, Vector2i(x, 6))
	if local >= 4:
		_beam(img, Rect2i(5, 12 if south else 0, 6, 1))
	if local >= 5:
		HouseKit.roof(img, Rect2i(3, 1, 10, 4), HouseKit.Roof.GABLE_EW, BuildingArt.age_roof(age), BuildingArt.age_roof_tex(age),
				false, 71)
		PixelCanvas.pennant(img, Vector2i(4, 0), BuildingArt.age_flag(age))


## Kanał z zachodu na wschód; `east`: fosa jest od wschodu.
static func _draw_across(img: Image, local: int, age: int, east: bool) -> void:
	var stone := BuildingArt.age_stone(age)
	PixelCanvas.rect(img, Rect2i(0, 5, SIDE, 8), stone[1])
	_water(img, Rect2i(0, 6, SIDE, 6))
	_pier(img, Rect2i(4, 1, 8, 4), stone, local >= 3, 3)
	_pier(img, Rect2i(4, 11, 8, 2), stone, local >= 3, 5)
	_boards(img, Rect2i(6, 5, 4, 7))
	for y in range(6, 11):
		_foam(img, Vector2i(10 if east else 5, y), Vector2i(11 if east else 4, y), y)
	if local >= 2:
		for y: int in [2, 11]:
			_winch(img, Vector2i(7, y))
	if local >= 4:
		for y in range(6, 12):
			PixelCanvas.px(img, 13 if east else 1, y, Palette.TIMBER[3])
			PixelCanvas.px(img, 14 if east else 2, y, Palette.TIMBER[1])
	if local >= 5:
		HouseKit.roof(img, Rect2i(3, 1, 10, 4), HouseKit.Roof.GABLE_EW, BuildingArt.age_roof(age), BuildingArt.age_roof_tex(age),
				false, 71)
		PixelCanvas.pennant(img, Vector2i(4, 0), BuildingArt.age_flag(age))


static func _water(img: Image, r: Rect2i) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var col := WATER[1] if ((x >> 1) + (y >> 1)) % 3 != 0 else WATER[0]
			if (y + 3 * x + 1) % 8 == 2:
				col = WATER[3]
			PixelCanvas.px(img, x, y, col)


## Piana za wrotami: jasny piksel `near` przy deskach i rzadszy `far` dalej.
static func _foam(img: Image, near: Vector2i, far: Vector2i, i: int) -> void:
	PixelCanvas.px(img, near.x, near.y, WATER[4] if i % 2 == 0 else WATER[3])
	if i % 3 != 1:
		PixelCanvas.px(img, far.x, far.y, WATER[3])


## Przyczółek z ciosów z licem od południa; `crown`: jasna krawędź od strony światła (poziom 3).
static func _pier(img: Image, r: Rect2i, stone: Array[Color], crown: bool, tex_seed: int) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var col := stone[2] if (x + 2 * y + tex_seed) % 4 != 0 else stone[1]
			if x == r.end.x - 1:
				col = stone[1]
			if crown and (y == r.position.y or x == r.position.x):
				col = stone[3]
			PixelCanvas.px(img, x, y, col)
	HouseKit.stone_front(img, r.position.x, r.end.y, r.size.x, 2, stone, tex_seed)


## Wrota z pionowych desek z żelaznym okuciem u dołu.
static func _boards(img: Image, r: Rect2i) -> void:
	for x in range(r.position.x, r.end.x):
		PixelCanvas.rect(img, Rect2i(x, r.position.y, 1, r.size.y), Palette.TIMBER[3] if x % 2 == 0 else Palette.TIMBER[2])
	PixelCanvas.rect(img, Rect2i(r.position.x, r.end.y - 2, r.size.x, 1), Palette.BUILDING_OUTLINE)


## Belka z cieniem pod spodem.
static func _beam(img: Image, r: Rect2i) -> void:
	PixelCanvas.rect(img, r, Palette.TIMBER[3])
	PixelCanvas.rect(img, Rect2i(r.position + Vector2i.DOWN, r.size), Palette.TIMBER[1])


## Kołowrót 2×2 z błyskiem żelaza.
static func _winch(img: Image, at: Vector2i) -> void:
	PixelCanvas.rect(img, Rect2i(at, Vector2i(2, 2)), Palette.BUILDING_OUTLINE)
	PixelCanvas.px(img, at.x, at.y, Palette.MASONRY[3])
