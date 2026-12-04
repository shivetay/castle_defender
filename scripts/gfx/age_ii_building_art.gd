class_name AgeIiBuildingArt
extends RefCounted
## Rysunki budynków epoki II spoza MVP (#102, ADR 0011) w rzucie z góry, w stylu BuildingArt: światło
## z lewej góry, kolory wyłącznie z palet (gont i kamień z Palette.AGE_II), faktura z PixelCanvas.hash2.
## Budynek epoki II ma poziomy 1–5 tej epoki (narastająco 6–10), więc rysunek dostaje poziom w epoce.
## Stany zniszczeń dokłada BuildingArt._apply_state.
@warning_ignore_start("integer_division")


## Rodzaje z osobnym rysunkiem na każdym poziomie epoki II (#436): Młyn (#388), Kaplica (#391) i Częstokół (#390).
## Cache tekstur (BuildingTextures.art_level) nie zwija ich poziomów II.1–II.5 do jednego rysunku.
static func draws_levels(kind: int) -> bool:
	return kind == BuildingTypes.Kind.MILL or kind == BuildingTypes.Kind.CHAPEL or kind == BuildingTypes.Kind.STAKES


## Młyn wodny (2×2, #388; #667, ADR 0071): izba pod gontem epoki II (Palette.ROOF_GONT) z fasadą z desek
## i świecącym oknem, koło łopatkowe przy prawym boku, od strony rzeki, a przed wejściem na podwórzu stos worków mąki.
## Poziomy: 1 izba pod dachem z desek z małym kołem, 2 dach z gontu, 3 kamienna podmurówka, 4 większe koło i więcej
## worków, 5 proporzec epoki na kalenicy. `level` to poziom w epoce II (1–5; w epokach III–IV rysunek poziomu 5).
## `accent`: kolor proporca epoki (BuildingArt.age_flag).
static func draw_mill(img: Image, level: int, accent: Color = Palette.AGE_II_ACCENT) -> void:
	var size := img.get_size()
	var body := Rect2i(1, 2, size.x - 7, size.y - 8)
	var roof: Array[Color] = Palette.ROOF_GONT if level >= 2 else Palette.TIMBER
	HouseKit.roof(img, body, HouseKit.Roof.GABLE_EW, roof, HouseKit.Tex.SHINGLE if level >= 2 else HouseKit.Tex.BOARD,
			false, 277)
	HouseKit.facade(img, body.position.x + 1, body.end.y, body.size.x - 2, [3] as Array[int], [1, 6] as Array[int],
			HouseKit.board_wall())
	if level >= 3:
		# podmurówka z ciosów pod fasadą
		HouseKit.stone_front(img, body.position.x, body.end.y + 2, body.size.x, 1, Palette.STONE_DARK, 271)
		PixelCanvas.rect(img, Rect2i(body.position.x, body.end.y + 2, body.size.x, 1), Palette.STONE_DARK[1])
		PixelCanvas.rect(img, Rect2i(body.position.x + 4, body.end.y + 2, 2, 1), Palette.TIMBER[0])
	_wheel(img, Vector2i(size.x - 4, size.y / 2 - 1), 3 if level >= 4 else 2)
	# stos worków mąki przed wejściem (jasne wierzchy, wiązanie z ciemnej skóry)
	HouseKit.stamp(img, Vector2i(2, size.y - 3), ["qqpqq", "pjppj"] as Array[String])
	if level >= 4:
		HouseKit.stamp(img, Vector2i(7, size.y - 3), [".qq", "qpj"] as Array[String])
	if level == 5:
		PixelCanvas.pennant(img, Vector2i(body.position.x + 1, body.position.y - 1), accent)


## Koło łopatkowe o promieniu `r` wokół `at`: obręcz z ciemnego drewna, łopatki, piasta i ciemna woda między szprychami.
static func _wheel(img: Image, at: Vector2i, r: int) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var d := x * x + y * y
			if d > r * r + r:
				continue
			var col: Color = Palette.TIMBER[2] if d >= (r - 1) * (r - 1) + r - 1 else Palette.TERRAIN_WATER[1]
			if x == 0 or y == 0:
				col = Palette.TIMBER[0]
			if d >= (r - 1) * (r - 1) + r - 1 and x + y < 0:
				col = Palette.TIMBER[3]
			PixelCanvas.px(img, at.x + x, at.y + y, col)
	PixelCanvas.px(img, at.x, at.y, Palette.TIMBER[3])



## Pale Częstokołu w kolejności wbijania (grot pala): dwa rzędy po skosie, więc sąsiednie kratki dają ciągły pas zasieków.
const STAKE_SPOTS: Array[Vector2i] = [Vector2i(0, 1), Vector2i(3, 1), Vector2i(1, 4), Vector2i(4, 4),
		Vector2i(6, 1), Vector2i(6, 4), Vector2i(3, 6), Vector2i(0, 6)]
## Liczba pali na poziomach II.1–II.5.
const STAKE_COUNTS: Array[int] = [3, 4, 6, 8, 8]


## Częstokół (1×1, #390, ADR 0092): pas ubitej ziemi z palami wbitymi ukośnie ku północnemu zachodowi, skąd
## nadjeżdża konnica, widziany z góry. Pal to jasny, zaostrzony grot, trzon z jasnego drewna i cień od południowego
## wschodu. Poziomy: 1 trzy pale, 2 cztery i grudy wykopanej ziemi, 3 sześć, 4 osiem i żerdź wiążąca dolny rząd,
## 5 proporzec epoki II. `level` to poziom w epoce II (1–5). Kolory z palet epok I–II i budynków.
static func draw_stakes(img: Image, level: int) -> void:
	var w := img.get_width()
	for y in w:
		for x in w:
			PixelCanvas.px(img, x, y, PixelCanvas.dither(x, y, Palette.BUILDING[19], Palette.BUILDING[20]))
	if level >= 2:
		for c: Vector2i in [Vector2i(2, 3), Vector2i(7, 7), Vector2i(5, 0)]:
			PixelCanvas.px(img, c.x, c.y, Palette.BUILDING[21])
	if level >= 4:
		# żerdź przybita do pali dolnego rzędu
		PixelCanvas.rect(img, Rect2i(0, 6, 8, 1), Palette.TIMBER[2])
	for i in STAKE_COUNTS[clampi(level, 1, STAKE_COUNTS.size()) - 1]:
		var s := STAKE_SPOTS[i]
		PixelCanvas.px(img, s.x + 1, s.y + 2, Palette.BUILDING_OUTLINE)
		PixelCanvas.px(img, s.x + 1, s.y + 1, Palette.WOOD[3])
		PixelCanvas.px(img, s.x, s.y, Palette.THATCH[2])
	if level == 5:
		# proporczyk na drzewcu, bez przezroczystego wcięcia PixelCanvas.pennant (pod nim jest ziemia, nie trawa)
		PixelCanvas.px(img, 4, 2, Palette.WOOD[0])
		PixelCanvas.rect(img, Rect2i(5, 2, 2, 1), Palette.AGE_II_ACCENT)


## Kapliczka (1×1, #391, epoka I): drewniany słup z daszkiem i figurką, widziany z góry.
## Ogrodzona słupkami w rogach. Poziomy: 1 słup z daszkiem z desek, 2 daszek ze strzechy i udeptana ścieżka przed
## nim, 3 żerdzie płotu od północy, 4 kwiaty przy słupie, 5 świece na ścieżce. Kolory tylko z palety epoki I.
## `level` to poziom w epoce I (1–5).
static func draw_wayside_shrine(img: Image, level: int) -> void:
	if level >= 2:
		# udeptana ziemia przed kapliczką, od południa
		for y in range(5, 8):
			for x in range(2, 6):
				PixelCanvas.px(img, x, y, PixelCanvas.dither(x, y, Palette.EARTH[2], Palette.EARTH[1]))
	# słupki płotu w czterech rogach, od poziomu 3 z żerdziami od północy
	for at: Vector2i in [Vector2i(1, 1), Vector2i(6, 1), Vector2i(1, 6), Vector2i(6, 6)]:
		PixelCanvas.px(img, at.x, at.y, Palette.WOOD[0])
	if level >= 3:
		PixelCanvas.rect(img, Rect2i(2, 1, 4, 1), Palette.WOOD[1])
	# słup pod daszkiem, widać jego podstawę od południa
	PixelCanvas.rect(img, Rect2i(3, 5, 2, 1), Palette.WOOD[0])
	var roof_ramp: Array = Palette.THATCH if level >= 2 else [Palette.WOOD[0], Palette.WOOD[1], Palette.WOOD[2]]
	PixelCanvas.roof_gable(img, Rect2i(2, 2, 4, 3), false, roof_ramp, Palette.WOOD[0], 281)
	# figurka we wnęce pod okapem, od południa
	PixelCanvas.px(img, 4, 4, Palette.THATCH[2])
	if level >= 4:
		for at: Vector2i in [Vector2i(2, 5), Vector2i(5, 5)]:
			PixelCanvas.px(img, at.x, at.y, Palette.ACCENT)
	if level == 5:
		for at: Vector2i in [Vector2i(3, 6), Vector2i(4, 6)]:
			PixelCanvas.px(img, at.x, at.y, Palette.THATCH[2])


## Kaplica (1×1, #391, od poziomu 6; #667, ADR 0071): murowana nawa pod dachem dwuspadowym z kalenicą północ–południe,
## krzyż na szczycie od północy, od południa lico z ciosów z drzwiami, a obok cmentarzyk z krzyży z desek. Poziomy:
## 1 dach z desek, 2 dach z gontu, 3 okienko nad drzwiami, 4 dzwonek na sygnaturce i drugi krzyż, 5 proporzec epoki.
## `level` to poziom w epoce II (1–5; wyższe epoki jak 5). `accent`: kolor proporca epoki (BuildingArt.age_flag).
static func draw_chapel(img: Image, level: int, accent: Color = Palette.AGE_II_ACCENT) -> void:
	var roof: Array[Color] = Palette.ROOF_GONT if level >= 2 else Palette.TIMBER
	var nave := Rect2i(0, 1, 5, 4)
	HouseKit.roof(img, nave, HouseKit.Roof.GABLE_NS, roof, HouseKit.Tex.SHINGLE if level >= 2 else HouseKit.Tex.BOARD,
			false, 293)
	HouseKit.stone_front(img, 0, nave.end.y, 5, 2, Palette.STONE_DARK, 283)
	PixelCanvas.rect(img, Rect2i(2, nave.end.y, 1, 2), Palette.TIMBER[0])  # drzwi
	if level >= 3:
		PixelCanvas.px(img, 2, nave.position.y + 2, Palette.WINDOW_GLOW[2])
	# krzyż na szczycie od północy
	HouseKit.stamp(img, Vector2i(1, 0), [".8.", "888"] as Array[String], Palette.ACCENT, Palette.STONE_DARK)
	# cmentarzyk: krzyże z desek
	HouseKit.stamp(img, Vector2i(5, 4), [".d.", "dcb", ".b."] as Array[String])
	if level >= 4:
		PixelCanvas.px(img, 2, 2, Palette.ROOF_THATCH[3])  # dzwonek na sygnaturce
		HouseKit.stamp(img, Vector2i(5, 0), [".d.", "dcb", ".b."] as Array[String])
	if level >= 5:
		PixelCanvas.px(img, 4, 7, Palette.TIMBER[0])
		PixelCanvas.rect(img, Rect2i(5, 7, 3, 1), accent)
