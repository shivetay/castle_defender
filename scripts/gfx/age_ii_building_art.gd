class_name AgeIiBuildingArt
extends RefCounted
## Rysunki budynków epoki II spoza MVP (#102, ADR 0011) w rzucie z góry, w stylu BuildingArt: światło
## z lewej góry, kolory wyłącznie z palet (gont i kamień z Palette.AGE_II), faktura z PixelCanvas.hash2.
## Budynek epoki II ma poziomy 1–5 tej epoki (narastająco 6–10), więc rysunek dostaje poziom w epoce.
## Stany zniszczeń dokłada BuildingArt._apply_state.
@warning_ignore_start("integer_division")


## Rodzaje z osobnym rysunkiem na każdym poziomie epoki II (#436): Młyn (#388) i Kaplica (#391).
## Cache tekstur (BuildingTextures.art_level) nie zwija ich poziomów II.1–II.5 do jednego rysunku.
static func draws_levels(kind: int) -> bool:
	return kind == BuildingTypes.Kind.MILL or kind == BuildingTypes.Kind.CHAPEL


## Młyn wodny (2×2, #388): izba pod gontem i koło łopatkowe przy prawym boku, od strony rzeki.
## Poziomy: 1 drewniana izba z małym kołem, 2 dach z gontu na całej izbie, 3 kamienna podmurówka,
## 4 większe koło i worki mąki przed wejściem, 5 proporzec epoki II na kalenicy. `level` to poziom w epoce II
## (1–5; w epoce III rysunek poziomu 5). `accent`: kolor proporca epoki (Palette.FLAG_ACCENTS).
static func draw_mill(img: Image, level: int, accent: Color = Palette.AGE_II_ACCENT) -> void:
	var size := img.get_size()
	var body := Rect2i(1, 3, size.x - 7, size.y - 5)
	if level >= 3:
		# podmurówka z ciosów: jaśniejsze od lewej góry, spoiny z faktury
		var base := body.grow(1)
		for y in range(base.position.y, base.end.y):
			for x in range(base.position.x, base.end.x):
				var col := Palette.STONE[1] if x + y < base.position.x + base.end.y else Palette.STONE[0]
				if PixelCanvas.hash2(x, y, 271) % 5 == 0:
					col = Palette.STONE[2]
				PixelCanvas.px(img, x, y, col)
	PixelCanvas.rect(img, body, Palette.WOOD[1])
	PixelCanvas.frame(img, body, Palette.WOOD[0])
	var roof := body if level >= 2 else Rect2i(body.position + Vector2i(1, 1), body.size - Vector2i(2, 3))
	PixelCanvas.roof_gable(img, roof, true, Palette.SHINGLE, Palette.WOOD[0], 277)
	_wheel(img, Vector2i(size.x - 4, size.y / 2), 3 if level >= 4 else 2)
	if level >= 4:
		# worki mąki przy wejściu
		for o: Vector2i in [Vector2i(2, size.y - 2), Vector2i(4, size.y - 2)]:
			PixelCanvas.rect(img, Rect2i(o, Vector2i(2, 1)), Palette.THATCH[2])
			PixelCanvas.px(img, o.x, o.y, Palette.THATCH[1])
	if level == 5:
		PixelCanvas.pennant(img, Vector2i(body.position.x + 1, body.position.y), accent)


## Koło łopatkowe o promieniu `r` wokół `at`: obręcz z drewna, piasta i szprychy w krzyż.
static func _wheel(img: Image, at: Vector2i, r: int) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var d := x * x + y * y
			if d > r * r + r:
				continue
			var col := Palette.WOOD[2] if d >= (r - 1) * (r - 1) + r - 1 else Palette.WATER[1]
			if x == 0 or y == 0:
				col = Palette.WOOD[0]
			PixelCanvas.px(img, at.x + x, at.y + y, col)
	PixelCanvas.px(img, at.x, at.y, Palette.WOOD[3])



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


## Kaplica (1×1, #391, od poziomu 6): murowana nawa pod dachem dwuspadowym, krzyż na szczycie od północy,
## a od południa widać ścianę szczytową z drzwiami. Poziomy: 1 dach z desek, 2 dach z gontu, 3 okienko nad
## drzwiami, 4 dzwonek na sygnaturce, 5 proporzec epoki II. `level` to poziom w epoce II (1–5; wyższe
## epoki jak 5).
static func draw_chapel(img: Image, level: int) -> void:
	# ściana szczytowa z ciosów od południa
	var wall := Rect2i(1, 5, 6, 3)
	for y in range(wall.position.y, wall.end.y):
		for x in range(wall.position.x, wall.end.x):
			var col := Palette.STONE[2] if x < 3 else Palette.STONE[1]
			if PixelCanvas.hash2(x, y, 283) % 4 == 0:
				col = Palette.STONE[0]
			PixelCanvas.px(img, x, y, col)
	PixelCanvas.rect(img, Rect2i(3, 6, 2, 2), Palette.WOOD[0])
	if level >= 3:
		PixelCanvas.px(img, 4, 5, Palette.SHADOW)
	var roof_ramp: Array = Palette.SHINGLE if level >= 2 else [Palette.WOOD[0], Palette.WOOD[1], Palette.WOOD[2]]
	PixelCanvas.roof_gable(img, Rect2i(1, 1, 6, 4), false, roof_ramp, Palette.WOOD[0], 293)
	# krzyż na szczycie od północy
	PixelCanvas.rect(img, Rect2i(4, 0, 1, 3), Palette.STONE[2])
	PixelCanvas.rect(img, Rect2i(3, 1, 3, 1), Palette.STONE[2])
	if level >= 4:
		# dzwonek na sygnaturce, na kalenicy
		PixelCanvas.px(img, 4, 3, Palette.THATCH[2])
	if level >= 5:
		PixelCanvas.px(img, 7, 1, Palette.WOOD[0])
		PixelCanvas.px(img, 7, 2, Palette.AGE_II_ACCENT)
		PixelCanvas.px(img, 6, 0, Palette.AGE_II_ACCENT)
