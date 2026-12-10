class_name AgeVBuildingArt
extends RefCounted
## Budowle epoki V (#958, ADR 0126, ADR 0128) w rzucie z góry, w stylu budynków z #667 (ADR 0071): światło z lewej góry,
## kolory wyłącznie z palety AGE_V (darń, ceglana czerwień kurtyn, jasny piaskowiec) i ciemnych brązów wspólnych
## z epokami I–IV, faktura z PixelCanvas.hash2. Rysuje się tu Kurtyna ziemna z okładziną (mur od poziomu 21). Rysunek
## dostaje poziom w epoce (1–5); stany zniszczeń i gruz dokłada BuildingArt.

## Kurtyna ziemna z okładziną (#958): niższa i szersza od Muru obniżonego (AgeIvBuildingArt.WALL_T, 4 px), 6 px na ziemi.
const WALL_T := 6
## Krycie cienia wału na ziemi od południa: wał jest niski, więc cień zamiast lica.
const SHADOW_ALPHA := 0.45


## Czy odcinek rodzaju `kind` na poziomie `level` (narastająco) to Kurtyna ziemna z okładziną (Palisada od poziomu 21).
static func draws_wall(kind: int, level: int) -> bool:
	return kind == BuildingTypes.Kind.PALISADE and Ages.of_level(level) >= 4


## Kurtyna ziemna z okładziną (Palisada od poziomu 21, #958) z góry: szeroki wał bez lica, z darnią na koronie
## i ceglaną okładziną na stoku od strony cienia; od południa rzuca tylko półprzezroczysty cień (SHADOW_ALPHA).
## Pas korony od strony światła to przedpiersie, następny pas ławka, środek darń, pas przed okładziną gzyms. Poziomy w epoce: 1 wał z darnią i okładziną, 2 piaskowcowy gzyms nad
## okładziną, 3 przedpiersie ziemne z otworami strzelniczymi, 4 ławka strzelecka z desek, 5 kołki fraise na koronie.
## Wyrwę rysuje sam odcinek.
static func draw_earth_curtain(img: Image, level: int, mask: int, state: int) -> void:
	var f := BuildingArt.wall_shape(mask, WALL_T)
	for y in BuildingArt.CELL:
		for x in BuildingArt.CELL:
			if not BuildingArt._on(f, x, y):
				if BuildingArt._on_line(f, mask, WALL_T, x, y - 1):
					img.set_pixel(x, y, Color(Palette.SHADOW, SHADOW_ALPHA))
				continue
			var col := _curtain_pixel(f, mask, level, x, y)
			if state == BuildingTypes.State.BREACHED and BuildingArt._breached(BuildingTypes.Kind.PALISADE, x, y):
				col = Color(Palette.SHADOW, 0.0) if (x + y) % 2 == 0 else Palette.EARTH[0]
			img.set_pixel(x, y, col)


## Kolor piksela korony (x, y) według pasa: brzeg od cienia, pas przed nim, brzeg od światła, pas za nim, środek.
static func _curtain_pixel(f: PackedByteArray, mask: int, level: int, x: int, y: int) -> Color:
	var e := BuildingArt._edge(f, mask, WALL_T, x, y)
	if e > 0:
		# ceglana okładzina na stoku od strony cienia
		return Palette.BRICK_RED[1] if (x + 2 * y) % 3 != 0 else Palette.BRICK_RED[0]
	if e < 0:
		if level >= 3:
			# przedpiersie ziemne z otworami strzelniczymi
			return Palette.BUILDING_OUTLINE if (x + y) % 3 == 0 else Palette.EARTH[2]
		return Palette.TURF[1]
	if _next_to(f, mask, x, y, 1):
		if level >= 2:
			return Palette.SANDSTONE[1] if (x + y) % 2 == 0 else Palette.SANDSTONE[0]  # gzyms nad okładziną
		return Palette.BRICK_RED[2]
	if _next_to(f, mask, x, y, -1) and level >= 4:
		return Palette.WOOD[2] if (x + y) % 3 != 0 else Palette.WOOD[1]  # ławka strzelecka z desek
	if level >= 5 and (x + y) % 3 == 0:
		return Palette.WOOD[3]  # kołek fraise
	return Palette.TURF[0] if PixelCanvas.hash2(x, y, 958) % 3 != 0 else Palette.TURF[1]


## Czy piksel (x, y) sąsiaduje z brzegiem korony strony `side` (1 cień: południe i wschód, -1 światło: północ i zachód).
static func _next_to(f: PackedByteArray, mask: int, x: int, y: int, side: int) -> bool:
	for d: Vector2i in [Vector2i(side, 0), Vector2i(0, side)]:
		var p := Vector2i(x, y) + d
		if BuildingArt._on_line(f, mask, WALL_T, p.x, p.y) and BuildingArt._edge(f, mask, WALL_T, p.x, p.y) == side:
			return true
	return false
