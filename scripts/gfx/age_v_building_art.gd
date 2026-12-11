class_name AgeVBuildingArt
extends RefCounted
## Budowle epoki V (#958, ADR 0126, ADR 0129) w rzucie z góry, w stylu budynków z #667 (ADR 0071): światło z lewej góry,
## kolory wyłącznie z palety AGE_V (darń, ceglana czerwień kurtyn, jasny piaskowiec) i ciemnych brązów wspólnych
## z epokami I–IV, faktura z PixelCanvas.hash2. Rysuje się tu Kurtyna ziemna z okładziną (mur od poziomu 21) i Odlewnia
## dział (#960), która stoi tylko od poziomu 21, więc ma własny rysunek na każdym poziomie V.1–V.5. Rysunek dostaje poziom
## w epoce (1–5); stany zniszczeń, obrys i gruz dokłada BuildingArt.

## Kurtyna ziemna z okładziną (#958): niższa i szersza od Muru obniżonego (AgeIvBuildingArt.WALL_T, 4 px), 6 px na ziemi.
const WALL_T := 6
## Krycie cienia wału na ziemi od południa: wał jest niski, więc cień zamiast lica.
const SHADOW_ALPHA := 0.45
## Rodzaje, które rysują się tu na każdym poziomie (poziom w epoce 1–5): Odlewnia dział (#960).
const KINDS: Array[int] = [BuildingTypes.Kind.FOUNDRY]
## Wielki piec Odlewni (#960): kwadratowy szyb z cegły w prawej części, `FURNACE` px boku.
const FURNACE := 7


## Czy rodzaj `kind` na poziomie `level` (narastająco) rysuje się tutaj (Odlewnia dział na każdym poziomie).
static func draws(kind: int, level: int) -> bool:
	return level >= 1 and KINDS.has(kind)


static func draw(img: Image, kind: int, level: int) -> void:
	match kind:
		BuildingTypes.Kind.FOUNDRY:
			_draw_foundry(img, level)


## Odlewnia dział (3×2, #960, ADR 0130) z góry: hala odlewni z piaskowca pod łupkiem po lewej, po prawej wielki piec,
## kwadratowy szyb z ceglanej czerwieni epoki V z żarem w gardzieli, a na podwórzu przed nimi dół odlewniczy i świeżo
## odlane lufy. Poziomy w epoce: 1 hala i piec z żarem, 2 dół odlewniczy z płynnym metalem i dym z pieca, 3 pierwsza lufa
## na podwórzu, 4 piaskowcowe narożniki pieca i druga lufa ze stosem kul, 5 komin hali i proporzec epoki V.
## Obrócona Odlewnia (2×3, #368): hala na całą szerokość u góry, piec pod nią po lewej, dół i lufy po prawej.
static func _draw_foundry(img: Image, level: int) -> void:
	var w := img.get_width()
	var tall := img.get_height() > w
	var flag := BuildingArt.age_flag(4)
	var hall := AgeIiiBuildingArt._shop(img, Rect2i(1, 1, w - 2 if tall else 12, 5), level, 4, HouseKit.Roof.GABLE_EW, 960)
	var furnace := Vector2i(1, 9) if tall else Vector2i(w - FURNACE - 2, 1)
	var yard := Vector2i(9, 10) if tall else Vector2i(2, 11)
	var barrel := Vector2i(9, 15) if tall else Vector2i(10, 11)
	_furnace(img, furnace, level)
	if level >= 2:
		_casting_pit(img, Rect2i(yard, Vector2i(6, 3)))
		AgeIiiBuildingArt._smoke(img, furnace + Vector2i(2, 3), 2)
	if level >= 3:
		_barrel(img, barrel)
	if level >= 4:
		_barrel(img, barrel + Vector2i(0, 2))
		for i in 3:
			PixelCanvas.px(img, furnace.x + 1 + i, furnace.y + 11, Palette.MASONRY[1] if i % 2 == 0 else Palette.MASONRY[0])
		PixelCanvas.px(img, furnace.x + 2, furnace.y + 10, Palette.MASONRY[2])
	if level >= 5:
		HouseKit.chimney(img, Vector2i(hall.end.x - 4, hall.position.y + 1))
		PixelCanvas.pennant(img, Vector2i(hall.position.x + 1, 0), flag)


## Szyb wielkiego pieca z góry: ceglany kwadrat FURNACE × FURNACE, jasny od lewej góry i ciemny od prawego dołu,
## z żarem w gardzieli; pod nim lico z cegły z otworem spustowym. Od poziomu 4 piaskowcowe narożniki.
static func _furnace(img: Image, at: Vector2i, level: int) -> void:
	for j in FURNACE:
		for i in FURNACE:
			var edge := i == 0 or j == 0 or i == FURNACE - 1 or j == FURNACE - 1
			var col: Color = Palette.BRICK_RED[1]
			if edge:
				col = Palette.BRICK_RED[2] if i == 0 or j == 0 else Palette.BRICK_RED[0]
				var corner := (i == 0 or i == FURNACE - 1) and (j == 0 or j == FURNACE - 1)
				if corner and level >= 4:
					col = Palette.SANDSTONE[1] if i + j == 0 else Palette.SANDSTONE[0]
			elif i >= 2 and j >= 2 and i <= FURNACE - 3 and j <= FURNACE - 3:
				# gardziel z żarem
				col = Palette.WINDOW_GLOW[2] if i + j <= 5 else Palette.WINDOW_GLOW[1]
			elif (i + 2 * j) % 3 == 0:
				col = Palette.BRICK_RED[0]  # spoina
			PixelCanvas.px(img, at.x + i, at.y + j, col)
	# lico pieca od południa z otworem spustowym
	for i in FURNACE:
		var col: Color = Palette.BRICK_RED[0] if (i + at.y) % 2 == 0 else Palette.BRICK_RED[1]
		PixelCanvas.px(img, at.x + i, at.y + FURNACE, col)
		PixelCanvas.px(img, at.x + i, at.y + FURNACE + 1, Palette.BRICK_RED[0])
	@warning_ignore("integer_division")
	var tap := at.x + FURNACE / 2
	PixelCanvas.px(img, tap, at.y + FURNACE, Palette.BUILDING_OUTLINE)
	PixelCanvas.px(img, tap, at.y + FURNACE + 1, Palette.WINDOW_GLOW[0])


## Dół odlewniczy w `r`: obmurowanie z ciemnego kamienia z rynną płynnego metalu w środku.
static func _casting_pit(img: Image, r: Rect2i) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var inner := y == r.position.y + 1 and x > r.position.x and x < r.end.x - 1
			var col: Color = Palette.WINDOW_GLOW[1] if inner else Palette.MASONRY[0]
			if not inner and y == r.position.y:
				col = Palette.MASONRY[1]
			PixelCanvas.px(img, x, y, col)


## Świeżo odlana lufa z góry (6×1 z cieniem): ciemny metal z jaśniejszym zamkiem i wylotem.
static func _barrel(img: Image, at: Vector2i) -> void:
	HouseKit.stamp(img, at, ["mlllkO", ".OOOO."] as Array[String])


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
