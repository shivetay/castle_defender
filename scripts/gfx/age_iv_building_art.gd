class_name AgeIvBuildingArt
extends RefCounted
## Budowle epoki IV (#610, ADR 0060) w rzucie z góry, w stylu budynków z #667 (ADR 0071): światło z lewej góry, kolory
## wyłącznie z palet (chłodny kamień i łupek z Palette.BUILDING_AGES, ceglany akcent, ciemne drewno budynków),
## faktura z PixelCanvas.hash2. Rysują się tu Rusznikarnia (#620) i Prochownia (#616), wytwórcy epoki IV: stoją tylko
## od poziomu 16, więc mają własny rysunek na każdym poziomie IV.1–IV.5 (bez przycięcia do III.5,
## BuildingArt.LAST_DRAWN_LEVEL). Rysunek dostaje poziom w epoce (1–5); stany zniszczeń dokłada BuildingArt.

## Rodzaje, które rysują się tu na każdym poziomie (poziom w epoce 1–5).
const KINDS: Array[int] = [BuildingTypes.Kind.GUNSMITH, BuildingTypes.Kind.POWDER_HOUSE]


## Czy rodzaj `kind` na poziomie `level` (narastająco) rysuje się tutaj.
static func draws(kind: int, level: int) -> bool:
	return level >= 1 and KINDS.has(kind)


static func draw(img: Image, kind: int, level: int) -> void:
	match kind:
		BuildingTypes.Kind.GUNSMITH:
			_draw_gunsmith(img, level)
		BuildingTypes.Kind.POWDER_HOUSE:
			_draw_powder_house(img, level)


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


## Beczka prochu z góry (3×2): klepki z drewna, pod nią cień.
static func _keg(img: Image, at: Vector2i) -> void:
	HouseKit.stamp(img, at, ["bcb", "OOO"] as Array[String])


## Tablica ostrzegawcza (2×3): ceglana tabliczka w kolorze epoki IV na ciemnym słupku.
static func _warning_sign(img: Image, at: Vector2i, flag: Color) -> void:
	PixelCanvas.rect(img, Rect2i(at, Vector2i(2, 2)), flag)
	PixelCanvas.px(img, at.x, at.y + 2, Palette.TIMBER[0])


## Prochownia (2×2, #616, ADR 0076): przysadzisty magazyn prochu z chłodnego kamienia pod dachem epoki IV, bez okien,
## z okutymi drzwiami; przed nim na podwórzu beczki prochu i tablica ostrzegawcza. Poziomy: 1 magazyn i dwie beczki,
## 2 tablica ostrzegawcza i trzecia beczka, 3 grube mury ochronne po bokach magazynu, 4 druga tablica i czwarta beczka,
## 5 komora prochowa z tyłu (drugi dach) i proporzec epoki IV.
static func _draw_powder_house(img: Image, level: int) -> void:
	var w := img.get_width()
	var flag := BuildingArt.age_flag(3)
	var stone := BuildingArt.age_stone(3)
	if level >= 5:
		# komora prochowa z tyłu, za magazynem
		HouseKit.roof(img, Rect2i(4, 0, 6, 3), HouseKit.Roof.GABLE_EW, BuildingArt.age_roof(3), BuildingArt.age_roof_tex(3),
				false, 618)
	var body := Rect2i(3, 2, 8, 4)
	HouseKit.roof(img, body, HouseKit.Roof.GABLE_EW, BuildingArt.age_roof(3), BuildingArt.age_roof_tex(3), false, 616)
	HouseKit.stone_front(img, body.position.x, body.end.y, body.size.x, 2, stone, 617)
	# okute drzwi bez okien: ciemne drewno z żelaznym pasem
	PixelCanvas.rect(img, Rect2i(body.position.x + 3, body.end.y, 2, 2), Palette.TIMBER[0])
	PixelCanvas.rect(img, Rect2i(body.position.x + 3, body.end.y + 1, 2, 1), Palette.BUILDING_OUTLINE)
	if level >= 3:
		# grube mury ochronne po bokach: wybuch idzie w górę, a nie na sąsiadów
		for x: int in [body.position.x - 2, body.end.x]:
			HouseKit.stone_front(img, x, body.position.y + 1, 2, body.size.y + 2, stone, 619)
	var kegs := 2 if level < 2 else (3 if level < 4 else 4)
	for i in kegs:
		_keg(img, Vector2i(1 + (i % 3) * 4, 11 + (i / 3) * 3))
	if level >= 2:
		_warning_sign(img, Vector2i(w - 3, 9), flag)
	if level >= 4:
		_warning_sign(img, Vector2i(1, 8), flag)
	if level >= 5:
		PixelCanvas.pennant(img, Vector2i(body.position.x + 1, 0), flag)
