class_name AgeIvBuildingArt
extends RefCounted
## Budowle epoki IV (#610, ADR 0060) w rzucie z góry, w stylu budynków z #667 (ADR 0071): światło z lewej góry, kolory
## wyłącznie z palet (chłodny kamień i łupek z Palette.BUILDING_AGES, ceglany akcent, ciemne drewno budynków),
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


## Hakownica z góry (6×2): długa lufa z ciemnej stali z hakiem u wylotu na drewnianym łożu.
static func _hook_gun(img: Image, at: Vector2i) -> void:
	HouseKit.stamp(img, at, ["kllllm", "O.dcb."] as Array[String])


## Rusznikarnia (2×2, #620; #667, ADR 0071): warsztat z chłodnego kamienia pod łupkiem epoki IV z kominem kuźni, przed
## nim na podwórzu kowadło i stojak z hakownicami. Poziomy: 1 warsztat z kominem i stojak z dwiema hakownicami, 2 dym
## z komina i trzecia hakownica, 3 drugi komin, 4 szyld z ceglanym akcentem nad drzwiami, 5 łupkowa przybudówka
## z beczką prochu i proporzec epoki IV.
static func _draw_gunsmith(img: Image, level: int) -> void:
	var w := img.get_width()
	var flag := BuildingArt.age_flag(3)
	var shop := AgeIiiBuildingArt._shop(img, Rect2i(1, 1, 11, 5), level, 3, HouseKit.Roof.GABLE_EW, 620)
	HouseKit.chimney(img, Vector2i(8, 2))
	if level >= 2:
		AgeIiiBuildingArt._smoke(img, Vector2i(9, 0), 1)
	if level >= 3:
		HouseKit.chimney(img, Vector2i(3, 2))
	if level >= 4:
		PixelCanvas.rect(img, Rect2i(shop.position.x + 7, shop.end.y + 2, 2, 1), flag)  # szyld
	# kowadło na pieńku przy warsztacie
	AgeIiiBuildingArt._anvil(img, Vector2i(1, 10))
	# stojak z hakownicami: belka z ciemnego drewna, na niej lufy
	var guns := 2 if level < 2 else 3
	for i in guns:
		_hook_gun(img, Vector2i(w - 8, 9 + i * 2))
	PixelCanvas.rect(img, Rect2i(w - 9, 9, 1, guns * 2), Palette.TIMBER[1])
	if level >= 5:
		HouseKit.roof(img, Rect2i(w - 4, 1, 3, 5), HouseKit.Roof.GABLE_NS, Palette.ROOF_SLATE, HouseKit.Tex.SLATE, false, 622)
		HouseKit.stamp(img, Vector2i(w - 4, 6), ["bcb", "OOO"] as Array[String])  # beczka prochu
		PixelCanvas.pennant(img, Vector2i(shop.position.x + 1, 0), flag)
