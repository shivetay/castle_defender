class_name AgeIvBuildingArt
extends RefCounted
## Budowle epoki IV (#610, ADR 0060) w rzucie z góry, w stylu BuildingArt: światło z lewej góry, kolory wyłącznie
## z palet (szary kamień, łupek i ceglany akcent z Palette.AGE_IV, ciemne drewno i ziemia wspólne z I–III),
## faktura z PixelCanvas.hash2. Na razie rysuje się tu Rusznikarnia (#620), pierwszy wytwórca epoki IV: stoi tylko
## od poziomu 16, więc ma własny rysunek na każdym poziomie IV.1–IV.5 (bez przycięcia do III.5,
## BuildingArt.LAST_DRAWN_LEVEL). Rysunek dostaje poziom w epoce (1–5); stany zniszczeń dokłada BuildingArt.

## Rodzaje, które rysują się tu na każdym poziomie (poziom w epoce 1–5).
const KINDS: Array[int] = [BuildingTypes.Kind.GUNSMITH]


## Czy rodzaj `kind` na poziomie `level` (narastająco) rysuje się tutaj.
static func draws(kind: int, level: int) -> bool:
	return level >= 1 and KINDS.has(kind)


static func draw(img: Image, kind: int, level: int) -> void:
	match kind:
		BuildingTypes.Kind.GUNSMITH:
			_draw_gunsmith(img, level)


## Ciosy szarego kamienia (jak mur Dworu IV): rzędy na zakładkę z jaśniejszą spoiną, stałe dla położenia.
static func _grey_stone(x: int, y: int, tex_seed: int) -> Color:
	if (x + y * 2) % 4 == 0:
		return Palette.GREY_STONE[1]
	if PixelCanvas.hash2(x, y, tex_seed) % 5 == 0:
		return Palette.GREY_STONE[3]
	return Palette.GREY_STONE[2]


## Rusznikarnia (2×2, #620): kamienny warsztat z kominem kuźni pod łupkowym dachem, przed nim klepisko z kowadłem
## i stojak z lufami hakownic (ciemna stal na drewnianych łożach). Poziomy: 1 warsztat z kominem i stojak z dwiema
## hakownicami, 2 dym z komina i trzecia hakownica, 3 drugi komin, 4 szyld z ceglanym akcentem nad drzwiami,
## 5 łupkowa przybudówka z beczką i proporzec epoki IV.
static func _draw_gunsmith(img: Image, level: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	# klepisko przed warsztatem
	for y in range(8, h - 1):
		for x in range(1, w - 1):
			PixelCanvas.px(img, x, y, PixelCanvas.dither(x, y, Palette.EARTH[1], Palette.EARTH[0]))
	# kamienny warsztat pod łupkiem, od frontu pas ciosów i ciemne drzwi
	var shop := Rect2i(1, 1, 11, 5)
	PixelCanvas.roof_gable(img, shop, true, Palette.SLATE, Palette.GREY_STONE[0], 620)
	for y in range(shop.end.y, shop.end.y + 2):
		for x in range(shop.position.x, shop.end.x):
			PixelCanvas.px(img, x, y, _grey_stone(x, y, 621))
	PixelCanvas.rect(img, Rect2i(5, shop.end.y, 2, 2), Palette.WOOD[0])
	PixelCanvas.chimney(img, Vector2i(8, 2))
	if level >= 2:
		# dym znad komina: rzadkie jasne piksele w prawo w górę
		for p: Vector2i in [Vector2i(10, 1), Vector2i(10, 0), Vector2i(11, 0)]:
			PixelCanvas.px(img, p.x, p.y, Palette.GREY_STONE[3])
	if level >= 3:
		PixelCanvas.chimney(img, Vector2i(3, 2))
	if level >= 4:
		# szyld nad drzwiami: ceglana tabliczka na ciemnym wsporniku
		PixelCanvas.px(img, 7, shop.end.y, Palette.WOOD[0])
		PixelCanvas.rect(img, Rect2i(7, shop.end.y + 1, 2, 1), Palette.AGE_IV_ACCENT)
	# kowadło na pieńku przy warsztacie
	PixelCanvas.rect(img, Rect2i(2, 11, 4, 1), Palette.SHADOW)
	PixelCanvas.px(img, 6, 11, Palette.GREY_STONE[0])
	PixelCanvas.rect(img, Rect2i(3, 12, 2, 1), Palette.WOOD[1])
	# stojak z hakownicami: drewniana belka, na niej lufy ze stali (łupek) z łożem i hakiem u wylotu
	var guns := 2 if level < 2 else 3
	var rack_x := w - 2 - guns * 2
	PixelCanvas.rect(img, Rect2i(rack_x - 1, 13, guns * 2 + 1, 1), Palette.WOOD[0])
	for i in guns:
		var x := rack_x + i * 2
		PixelCanvas.rect(img, Rect2i(x, 9, 1, 4), Palette.SLATE[0])
		PixelCanvas.px(img, x, 12, Palette.WOOD[1])
		PixelCanvas.px(img, x + 1, 10, Palette.SLATE[1])
	if level >= 5:
		# łupkowa przybudówka z prawej z beczką i proporzec epoki IV na kalenicy
		var shed := Rect2i(w - 4, 1, 3, 5)
		PixelCanvas.roof_gable(img, shed, false, Palette.SLATE, Palette.GREY_STONE[0], 622)
		PixelCanvas.rect(img, Rect2i(w - 4, 6, 3, 2), Palette.WOOD[1])
		PixelCanvas.rect(img, Rect2i(w - 4, 7, 3, 1), Palette.SHADOW)
		PixelCanvas.pennant(img, Vector2i(shop.position.x + 1, 3), Palette.AGE_IV_ACCENT)
