class_name AgeIvBuildingArt
extends RefCounted
## Budowle epoki IV (#610, ADR 0060) w rzucie z góry, w stylu budynków z #667 (ADR 0071): światło z lewej góry, kolory
## wyłącznie z palet (chłodny kamień i łupek z Palette.BUILDING_AGES, ceglany akcent, ciemne drewno budynków),
## faktura z PixelCanvas.hash2. Rysują się tu Rusznikarnia (#620), Prochownia (#616) i Saletrzarnia (#643), wytwórcy epoki IV: stoją tylko
## od poziomu 16, więc mają własny rysunek na każdym poziomie IV.1–IV.5 (bez przycięcia do III.5,
## BuildingArt.LAST_DRAWN_LEVEL), oraz Baszta artyleryjska (Baszta okrągła od poziomu 16, #614). Rysunek dostaje
## poziom w epoce (1–5); stany zniszczeń i obrys dokłada BuildingArt.

## Mur obniżony i pogrubiony (#613): grubość na ziemi jak mur kurtynowy (AgeIiiBuildingArt.WALL_T), żeby odcinek 16
## łączył się bez szpar z murem 15, basztami i bramą.
const WALL_T := AgeIiiBuildingArt.WALL_T

## Rodzaje, które rysują się tu na każdym poziomie (poziom w epoce 1–5).
const KINDS: Array[int] = [BuildingTypes.Kind.GUNSMITH, BuildingTypes.Kind.POWDER_HOUSE,
		BuildingTypes.Kind.SALTPETRE_WORKS]
## Rodzaje starszych epok, które od poziomu 16 mają tu własny rysunek: Baszta okrągła jako Baszta artyleryjska (#614).
const AGE_IV_KINDS: Array[int] = [BuildingTypes.Kind.ROUND_TOWER]


## Czy rodzaj `kind` na poziomie `level` (narastająco) rysuje się tutaj.
static func draws(kind: int, level: int) -> bool:
	return (level >= 1 and KINDS.has(kind)) or (Ages.of_level(level) >= 3 and AGE_IV_KINDS.has(kind))


static func draw(img: Image, kind: int, level: int) -> void:
	match kind:
		BuildingTypes.Kind.GUNSMITH:
			_draw_gunsmith(img, level)
		BuildingTypes.Kind.POWDER_HOUSE:
			_draw_powder_house(img, level)
		BuildingTypes.Kind.SALTPETRE_WORKS:
			_draw_saltpetre_works(img, level)
		BuildingTypes.Kind.ROUND_TOWER:
			_draw_artillery_tower(img, level)


## Czy odcinek rodzaju `kind` na poziomie `level` (narastająco) to Mur obniżony i pogrubiony (Palisada od poziomu 16).
static func draws_wall(kind: int, level: int) -> bool:
	return kind == BuildingTypes.Kind.PALISADE and Ages.of_level(level) >= 3


## Mur obniżony i pogrubiony (Palisada od poziomu 16, #613) z góry, w chłodnym kamieniu epoki IV: niski mur z lica 1 px
## (mur kurtynowy ma 2 px), szeroka korona i kamienna skarpa u stóp z każdej strony. Poziomy w epoce: 1 mur ze skarpą,
## 2 nasyp ziemny za skarpą od północy i zachodu, 3 otwory strzelnicze na koronie od strony światła, 4 ceglany pas
## na koronie od strony cienia, 5 ganek pod łupkiem na koronie. Wyrwę rysuje sam odcinek.
static func draw_lowered_wall(img: Image, level: int, mask: int, state: int) -> void:
	var stone := BuildingArt.age_stone(3)
	var f := BuildingArt.wall_shape(mask, WALL_T)
	var cell := BuildingArt.CELL
	for y in cell:
		for x in cell:
			if BuildingArt._on(f, x, y):
				continue
			if BuildingArt._on_line(f, mask, WALL_T, x, y - 1):
				# niskie lico: jeden rząd ciosów w cieniu
				PixelCanvas.px(img, x, y, stone[1] if (x + y) % 3 != 0 else stone[0])
			elif BuildingArt._on_line(f, mask, WALL_T, x, y - 2) or BuildingArt._on_line(f, mask, WALL_T, x, y + 1) \
					or BuildingArt._on_line(f, mask, WALL_T, x - 1, y) or BuildingArt._on_line(f, mask, WALL_T, x + 1, y):
				# skarpa u stóp muru: pochyłe ciosy, ciemniejsze od cienia muru
				PixelCanvas.px(img, x, y, PixelCanvas.dither(x, y, stone[0], stone[1]))
			elif level >= 2 and (BuildingArt._on_line(f, mask, WALL_T, x, y + 2) or BuildingArt._on_line(f, mask, WALL_T, x + 2, y)):
				PixelCanvas.px(img, x, y, PixelCanvas.dither(x, y, Palette.EARTH[1], Palette.EARTH[0]))  # nasyp ziemny
	var roof := BuildingArt.age_roof(3)
	for y in cell:
		for x in cell:
			if not BuildingArt._on(f, x, y):
				continue
			var e := BuildingArt._edge(f, mask, WALL_T, x, y)
			var col: Color
			if e < 0:
				col = stone[3]
				if level >= 3 and (x + y) % 3 == 0:
					col = Palette.BUILDING_OUTLINE  # otwór strzelniczy
			elif e > 0:
				col = stone[0]
				if level >= 4:
					col = Palette.BRICK[1] if (x + y) % 2 == 0 else Palette.BRICK[0]  # ceglany pas
			else:
				col = HouseKit.ashlar(x, y, stone, 613)
				if level >= 5:
					col = roof[2] if (x + y) % 2 == 0 else roof[1]
			PixelCanvas.px(img, x, y, col)
			if state == BuildingTypes.State.BREACHED and BuildingArt._breached(BuildingTypes.Kind.PALISADE, x, y):
				AgeIiiBuildingArt._breach_pixel(img, x, y, stone)


## Baszta artyleryjska (rondel, 2×2, Baszta okrągła od poziomu 16, #614) z góry, w chłodnym kamieniu epoki IV: niższa
## i szersza od Baszty okrągłej, z grubym obwodem (3 px zamiast 2) i otwartą platformą bojową w środku, bez stożka.
## Obwód jasny od lewej góry, ciemny od prawego dołu, w obwodzie cztery otwory strzelnicze na osiach. Poziomy w epoce:
## 1 trzon z otworami i kamienna platforma, 2 platforma z desek i działo w środku (miejsce na działo z O11),
## 3 ceglany pas na obwodzie od strony cienia, 4 łupkowy daszek na wewnętrznej części obwodu (środek z działem
## zostaje otwarty), 5 proporzec epoki IV. Jak Baszta okrągła rysuje się jak walec: korona spłaszczona w pionie
## i lico z ciosów od południa (AgeIiiBuildingArt._round_front).
static func _draw_artillery_tower(img: Image, level: int) -> void:
	var stone := BuildingArt.age_stone(3)
	var slate := BuildingArt.age_roof(3)
	var w := img.get_width()
	var outer := (w - 1) * (w - 1)
	var band := (w - 5) * (w - 5)
	var rim := (w - 8) * (w - 8)
	for y in w:
		for x in w:
			var dx := 2 * x + 1 - w
			var dy := AgeIiiBuildingArt.round_dy(y, w)
			var d := dx * dx + dy * dy
			if d > outer:
				AgeIiiBuildingArt._round_front(img, x, y, w, outer, stone, level >= 4, 616)
				continue
			var col := HouseKit.ashlar(x, y, stone, 614)
			if d > rim:
				col = stone[2] if dx + dy < 0 else stone[0]
				if d > band and level >= 3 and dx + dy > 0:
					col = Palette.BRICK[1] if (x + y) % 2 == 0 else Palette.BRICK[0]  # ceglany pas
				if d <= band and level >= 4:
					col = slate[2] if dx + dy < 0 else slate[1]  # łupkowy daszek nad obwodem
					if (x + 2 * y) % 4 == 0:
						col = slate[0]
				if absi(dx) <= 1 or absi(dy) <= 1:
					col = Palette.BUILDING_OUTLINE  # otwór strzelniczy na osi
			else:
				col = MvpBuildingArt._clump(stone, 1, x, y, 615, 4)
				if level >= 2:
					col = Palette.TIMBER[3] if (y >> 1) % 2 == 0 else Palette.TIMBER[2]
			PixelCanvas.px(img, x, y, col)
	@warning_ignore("integer_division")
	var c := w / 2
	if level >= 2:
		# działo na łożu, lufą ku południowemu otworowi
		HouseKit.stamp(img, Vector2i(c - 2, c - 3), [".Ob.", "bklb", "bklb", ".lm.", ".mn."] as Array[String])
	if level >= 5:
		PixelCanvas.pennant(img, Vector2i(c - 3, c - 4), BuildingArt.age_flag(3))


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


## Prochownia (2×2, #616, ADR 0077): przysadzisty magazyn prochu z chłodnego kamienia pod dachem epoki IV, bez okien,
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


## Pryzma saletrzana z góry (`size` px): ziemia z nalotem saletry na wierzchu, deska od strony światła i cień od wschodu.
static func _nitre_bed(img: Image, at: Vector2i, size: Vector2i) -> void:
	for y in size.y:
		for x in size.x:
			var white := PixelCanvas.hash2(at.x + x, at.y + y, 643) % 5 < 2
			PixelCanvas.px(img, at.x + x, at.y + y, Palette.MASONRY[3] if white else Palette.EARTH[(x + y) % 2])
	PixelCanvas.rect(img, Rect2i(at.x - 1, at.y, 1, size.y), Palette.TIMBER[2])
	PixelCanvas.rect(img, Rect2i(at.x + size.x, at.y, 1, size.y), Palette.BUILDING_OUTLINE)


## Saletrzarnia (2×2, #643, ADR 0183): warzelnia z chłodnego kamienia pod dachem epoki IV, a przed nią pryzmy ziemi
## z białym nalotem saletry. Poziomy: 1 warzelnia i jedna pryzma, 2 dym z komina i druga pryzma, 3 kocioł do warzenia
## przy ścianie, 4 trzecia pryzma, 5 skrzynia gotowej saletry i proporzec epoki IV.
static func _draw_saltpetre_works(img: Image, level: int) -> void:
	var w := img.get_width()
	var body := AgeIiiBuildingArt._shop(img, Rect2i(1, 1, 9, 4), level, 3, HouseKit.Roof.GABLE_EW, 643)
	HouseKit.chimney(img, Vector2i(7, 2))
	if level >= 2:
		AgeIiiBuildingArt._smoke(img, Vector2i(8, 0), 1)
	var beds := 1 if level < 2 else (2 if level < 4 else 3)
	for i in beds:
		_nitre_bed(img, Vector2i(2 + i * 5, 9), Vector2i(3, 5))
	if level >= 3:
		# kocioł z ługiem: żelazny brzeg i jasna saletra w środku
		PixelCanvas.rect(img, Rect2i(w - 5, 3, 4, 4), Palette.BUILDING_OUTLINE)
		PixelCanvas.rect(img, Rect2i(w - 4, 4, 2, 2), Palette.MASONRY[3])
	if level >= 5:
		HouseKit.stamp(img, Vector2i(w - 5, 0), ["bcb", "OOO"] as Array[String])
		PixelCanvas.rect(img, Rect2i(w - 4, 0, 1, 1), Palette.MASONRY[3])
		PixelCanvas.pennant(img, Vector2i(body.position.x + 1, 0), BuildingArt.age_flag(3))
