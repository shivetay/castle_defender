class_name BarbicanArt
extends RefCounted
## Barbakan (3×2, #615, ADR 0200) z góry: grube kamienne mury w podkowę wokół brukowanego przedbramia, otwartego ku Bramie,
## a w murze od pola zewnętrzna furta z desek. Rysunek zwraca się ku bramie (BuildGrid.gate_side): obraz 24×16 ma bramę
## od północy albo południa, a obrócony 16×24 od wschodu albo zachodu. Poziomy w epoce: 1 mury i furta, 2 blanki od pola,
## 3 jasne krawędzie kamienia, 4 baszty w narożnikach od pola, 5 dachy baszt i proporzec. Epoki V i VI mają ten sam układ
## w swoim kamieniu. Stany zniszczeń i obrys dokłada BuildingArt.

## Długość i głębokość w pikselach w układzie barbakanu: `u` wzdłuż bramy, `v` od bramy (0) ku polu.
const LONG := 24
const DEEP := 16
## Grubość murów bocznych i muru od pola.
const SIDE_WALL := 4
const FAR_WALL := 5
## Furta w murze od pola i baszty w narożnikach (poziom 4).
const WICKET := Rect2i(9, 11, 6, 5)
const TURRET := 7


## Czy rodzaj `kind` na poziomie `level` (narastająco) rysuje się tutaj.
static func draws(kind: int, level: int) -> bool:
	return kind == BuildingTypes.Kind.BARBICAN and level >= 1


## `mask`: bok z bramą (bit BuildingTypes.N/E/S/W). Obraz szerszy niż wyższy ma bramę od północy albo południa (inna maska
## rysuje się jak południe), a wyższy od wschodu albo zachodu (inna maska jak wschód).
static func draw(img: Image, level: int, mask: int) -> void:
	var gate := mask
	if img.get_width() >= img.get_height():
		gate = BuildingTypes.N if mask == BuildingTypes.N else BuildingTypes.S
	else:
		gate = BuildingTypes.W if mask == BuildingTypes.W else BuildingTypes.E
	var age := Ages.of_level(level)
	var local := Ages.local_level(level)
	var stone := BuildingArt.age_stone(age)
	_paving(img, _map(Rect2i(SIDE_WALL, 0, LONG - 2 * SIDE_WALL, DEEP - FAR_WALL), gate))
	var walls: Array[Rect2i] = [Rect2i(0, 0, SIDE_WALL, DEEP), Rect2i(LONG - SIDE_WALL, 0, SIDE_WALL, DEEP),
			Rect2i(SIDE_WALL, DEEP - FAR_WALL, LONG - 2 * SIDE_WALL, FAR_WALL)]
	for i in walls.size():
		_wall(img, _map(walls[i], gate), stone, local >= 3, 3 + 2 * i)
	_wicket(img, _map(WICKET, gate), gate)
	if local >= 2:
		_merlons(img, _map(Rect2i(0, DEEP - 1, LONG, 1), gate), stone)
		_merlons(img, _map(Rect2i(0, 0, 1, DEEP), gate), stone)
		_merlons(img, _map(Rect2i(LONG - 1, 0, 1, DEEP), gate), stone)
	if local >= 4:
		for u: int in [0, LONG - TURRET]:
			var t := _map(Rect2i(u, DEEP - TURRET, TURRET, TURRET), gate)
			_turret(img, t, stone, local >= 5, age, 11 + u)
	if local >= 5:
		var flag := _map(Rect2i(10, DEEP - 3, 1, 1), gate).position
		PixelCanvas.pennant(img, flag, BuildingArt.age_flag(age))


## Prostokąt `r` w układzie barbakanu (u wzdłuż bramy, v od bramy) na obrazie z bramą od boku `gate`.
static func _map(r: Rect2i, gate: int) -> Rect2i:
	match gate:
		BuildingTypes.N:
			return r
		BuildingTypes.E:
			return Rect2i(DEEP - r.position.y - r.size.y, r.position.x, r.size.y, r.size.x)
		BuildingTypes.W:
			return Rect2i(r.position.y, r.position.x, r.size.y, r.size.x)
	return Rect2i(r.position.x, DEEP - r.position.y - r.size.y, r.size.x, r.size.y)


## Bruk przedbramia z koleinami w ciemniejszym kamieniu.
static func _paving(img: Image, r: Rect2i) -> void:
	var cobble := Palette.TERRAIN_COBBLE
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var col := cobble[1] if (x + y) % 2 == 0 else cobble[2]
			if PixelCanvas.hash2(x, y, 615) % 5 == 0:
				col = cobble[0]
			PixelCanvas.px(img, x, y, col)


## Mur z ciosów; dolne dwa rzędy to lico od frontu, `crown`: jasna krawędź od strony światła (poziom 3).
static func _wall(img: Image, r: Rect2i, stone: Array[Color], crown: bool, tex_seed: int) -> void:
	var top := r.size.y - 2 if r.size.y > 4 else r.size.y
	for y in range(r.position.y, r.position.y + top):
		for x in range(r.position.x, r.end.x):
			var col := stone[2] if (x + 2 * y + tex_seed) % 4 != 0 else stone[1]
			if x == r.end.x - 1:
				col = stone[1]
			if crown and (y == r.position.y or x == r.position.x):
				col = stone[3]
			PixelCanvas.px(img, x, y, col)
	if top < r.size.y:
		HouseKit.stone_front(img, r.position.x, r.position.y + top, r.size.x, r.size.y - top, stone, tex_seed)


## Zewnętrzna furta: deski w przejściu muru od pola i ciemny próg od strony przedbramia.
static func _wicket(img: Image, r: Rect2i, gate: int) -> void:
	var across := gate == BuildingTypes.E or gate == BuildingTypes.W
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var board := y if across else x
			PixelCanvas.px(img, x, y, Palette.TIMBER[3] if board % 2 == 0 else Palette.TIMBER[2])
	var sill := Rect2i(r.position.x, r.end.y - 1, r.size.x, 1)
	match gate:
		BuildingTypes.N:
			sill = Rect2i(r.position.x, r.position.y, r.size.x, 1)
		BuildingTypes.E:
			sill = Rect2i(r.end.x - 1, r.position.y, 1, r.size.y)
		BuildingTypes.W:
			sill = Rect2i(r.position.x, r.position.y, 1, r.size.y)
	PixelCanvas.rect(img, sill, Palette.BUILDING_OUTLINE)


## Blanki wzdłuż zewnętrznej krawędzi muru: na przemian jasny merlon i ciemna strzelnica.
static func _merlons(img: Image, r: Rect2i, stone: Array[Color]) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			PixelCanvas.px(img, x, y, stone[3] if (x + y) % 3 != 0 else stone[0])


## Baszta w narożniku od pola: kwadratowa korona z ciemnym wnętrzem, a na poziomie 5 namiotowy dach epoki.
static func _turret(img: Image, r: Rect2i, stone: Array[Color], roofed: bool, age: int, tex_seed: int) -> void:
	HouseKit.stone_block(img, r, stone, tex_seed)
	PixelCanvas.rect(img, r.grow(-2), stone[0])
	if roofed:
		HouseKit.roof(img, r.grow(-1), HouseKit.Roof.HIP, BuildingArt.age_roof(age), BuildingArt.age_roof_tex(age), false, 23)
