class_name AgeViBuildingArt
extends RefCounted
## Budowle epoki VI (#1085, ADR 0180; Sztab i Magazyn kazamatowy: #1086, ADR 0231 i 0233) w rzucie z góry, w stylu budowli epoki V (AgeVBuildingArt): światło z lewej góry,
## kolory z palety epoki VI (świeża darń, ciepły wapień) i ciemnych brązów wspólnych z epokami I–V, faktura
## z PixelCanvas.hash2. Stoją tylko od poziomu 26, więc mają własny rysunek na każdym poziomie VI.1–VI.5 (poziom w epoce
## 1–5). Stany zniszczeń, obrys i gruz dokłada BuildingArt.

const KINDS: Array[int] = [BuildingTypes.Kind.GLACIS, BuildingTypes.Kind.CASEMATE, BuildingTypes.Kind.REDOUBT,
		BuildingTypes.Kind.LUNETTE, BuildingTypes.Kind.HEADQUARTERS, BuildingTypes.Kind.CASEMATE_STORE]
## Bok rysunku budynku 2×2 w pikselach.
const SIZE := 16
## Wysokość lica Kazamaty od południa (px): na nim są strzelnice dział.
const CASEMATE_FACE := 4


## Czy rodzaj `kind` na poziomie `level` (narastająco) rysuje się tutaj.
static func draws(kind: int, level: int) -> bool:
	return level >= 1 and KINDS.has(kind)


## `mask`: sąsiednie Stoki (BuildingTypes.N/E/S/W) albo grot Fortu zewnętrznego (BuildingTypes.Facing).
static func draw(img: Image, kind: int, level: int, mask: int) -> void:
	match kind:
		BuildingTypes.Kind.GLACIS:
			_draw_glacis(img, level, mask)
		BuildingTypes.Kind.CASEMATE:
			_draw_casemate(img, level)
		BuildingTypes.Kind.REDOUBT:
			_draw_redoubt(img, level)
		BuildingTypes.Kind.LUNETTE:
			_draw_lunette(img, level, mask)
		BuildingTypes.Kind.HEADQUARTERS:
			_draw_headquarters(img, level)
		BuildingTypes.Kind.CASEMATE_STORE:
			_draw_casemate_store(img, level)


## Stok (1×1) z góry: gładki nasyp z darni, jasny od północy i zachodu, w cieniu od południa i wschodu; sąsiednie
## Stoki tworzą jeden pas. Poziomy w epoce: 1 darń, 2 przystrzyżone pasy, 3 wydeptana ziemia, 4 wapienne kamienie
## graniczne w otwartych rogach, 5 palik odległości dla strzelców.
static func _draw_glacis(img: Image, level: int, mask: int) -> void:
	var last := BuildingArt.CELL - 1
	var open_n := mask & BuildingTypes.N == 0
	var open_e := mask & BuildingTypes.E == 0
	var open_s := mask & BuildingTypes.S == 0
	var open_w := mask & BuildingTypes.W == 0
	for y in BuildingArt.CELL:
		for x in BuildingArt.CELL:
			var corner := (x == 0 and open_w or x == last and open_e) and (y == 0 and open_n or y == last and open_s)
			if corner:
				continue
			var col: Color = Palette.TURF_FRESH[1]
			if (y == last and open_s) or (x == last and open_e):
				col = Palette.TURF_DARK[0]
			elif (y == 0 and open_n) or (x == 0 and open_w):
				col = Palette.TURF_FRESH[2]
			elif (y == last - 1 and open_s) or (x == last - 1 and open_e):
				col = Palette.TURF_FRESH[0]
			elif PixelCanvas.hash2(x, y, 1085) % 6 == 0:
				col = Palette.TURF_FRESH[2]
			elif level >= 2 and (x + y) % 4 == 0:
				col = Palette.TURF_FRESH[0]
			img.set_pixel(x, y, col)
	if level >= 3:
		PixelCanvas.px(img, 2, 5, Palette.EARTH[3])
		PixelCanvas.px(img, 3, 5, Palette.EARTH[2])
	if level >= 4:
		for c: Vector3i in [Vector3i(1, 1, int(open_n or open_w)), Vector3i(last - 1, 1, int(open_n or open_e)),
				Vector3i(1, last - 1, int(open_s or open_w)), Vector3i(last - 1, last - 1, int(open_s or open_e))]:
			if c.z == 1:
				PixelCanvas.px(img, c.x, c.y, Palette.WARM_LIMESTONE_DARK[2])
	if level >= 5:
		PixelCanvas.px(img, 4, 4, Palette.TIMBER[0])
		PixelCanvas.px(img, 4, 3, BuildingArt.age_flag(5))


## Kazamata (2×2) z góry: sklepiony blok z ciepłego wapienia pod nasypem z darni, od południa lico z trzema strzelnicami.
## Poziomy w epoce: 1 blok ze strzelnicami, 2 wapienny gzyms wokół nasypu, 3 lufy w strzelnicach, 4 ceglane łuki
## strzelnic i kominy dymowe, 5 strażnica i proporzec epoki VI.
static func _draw_casemate(img: Image, level: int) -> void:
	var top := SIZE - CASEMATE_FACE
	for y in top:
		for x in SIZE:
			var edge := mini(mini(x, y), mini(SIZE - 1 - x, top - 1 - y))
			var col: Color
			if edge == 0:
				col = Palette.WARM_LIMESTONE_DARK[3] if x == 0 or y == 0 else Palette.WARM_LIMESTONE_DARK[1]
			elif edge == 1:
				col = Palette.WARM_LIMESTONE_DARK[2] if level < 2 or (x + y) % 2 == 0 else Palette.WARM_LIMESTONE_DARK[3]
			elif x % 5 == 0:
				col = Palette.TURF_FRESH[0]  # rowek między sklepieniami
			else:
				col = Palette.TURF_FRESH[2] if x % 5 == 1 or PixelCanvas.hash2(x, y, 1086) % 5 == 0 else Palette.TURF_FRESH[1]
			img.set_pixel(x, y, col)
	for y in range(top, SIZE):
		for x in SIZE:
			var col: Color = Palette.WARM_LIMESTONE_DARK[1]
			if y == SIZE - 1 or x == SIZE - 1:
				col = Palette.WARM_LIMESTONE_DARK[0]
			elif (x + (y % 2) * 2) % 4 == 0:
				col = Palette.WARM_LIMESTONE_DARK[0]
			elif x == 0:
				col = Palette.WARM_LIMESTONE_DARK[2]
			img.set_pixel(x, y, col)
	for x: int in [2, 7, 12]:
		if level >= 4:
			PixelCanvas.rect(img, Rect2i(x - 1, top, 4, 1), Palette.BRICK_CURTAIN[2])
			PixelCanvas.px(img, x - 1, top + 1, Palette.BRICK_CURTAIN[1])
			PixelCanvas.px(img, x + 2, top + 1, Palette.BRICK_CURTAIN[1])
		PixelCanvas.rect(img, Rect2i(x, top + 1, 2, 2), Palette.BUILDING_OUTLINE)
		if level >= 3:
			PixelCanvas.px(img, x, top + 2, Palette.MASONRY[1])
			PixelCanvas.px(img, x, top + 3, Palette.MASONRY[0])
	if level >= 4:
		for x: int in [3, 12]:
			PixelCanvas.px(img, x, 3, Palette.BRICK_CURTAIN[3])
			PixelCanvas.px(img, x, 4, Palette.BUILDING_OUTLINE)
	if level >= 5:
		PixelCanvas.rect(img, Rect2i(6, 4, 4, 2), Palette.ROOF_SLATE[2])
		PixelCanvas.rect(img, Rect2i(6, 6, 4, 2), Palette.ROOF_SLATE[1])
		PixelCanvas.rect(img, Rect2i(6, 8, 4, 1), Palette.WARM_LIMESTONE_DARK[3])
		PixelCanvas.pennant(img, Vector2i(7, 2), BuildingArt.age_flag(5))


## Reduta (2×2) z góry: zamknięty czworoboczny szaniec ze ściętymi rogami, z darni na wale, z majdanem i jednym działem.
## Poziomy w epoce: 1 wał i działo, 2 wapienna okładzina od środka, 3 strzelnice w wale i pomost z desek, 4 kołki
## fraise na stoku, 5 blokhauz pod łupkiem i proporzec epoki VI.
static func _draw_redoubt(img: Image, level: int) -> void:
	for y in range(1, SIZE - 1):
		for x in range(1, SIZE - 1):
			var ex := mini(x, SIZE - 1 - x) - 1
			var ey := mini(y, SIZE - 1 - y) - 1
			if ex + ey < 2:
				continue  # ścięty róg
			var edge := mini(mini(ex, ey), ex + ey - 2)
			var shade := x >= SIZE / 2 and ex <= ey or y >= SIZE / 2 and ey <= ex
			var col: Color
			if edge == 0:
				col = Palette.TURF_DARK[0] if shade else Palette.TURF_FRESH[1]
				if level >= 4 and (x + y) % 2 == 0:
					col = Palette.TIMBER[3]
			elif edge == 1:
				col = Palette.TURF_FRESH[0] if shade else Palette.TURF_FRESH[2]
			elif edge == 2:
				col = Palette.TURF_FRESH[1]
				if level >= 3 and (x == 7 or x == 8 or y == 7 or y == 8):
					col = Palette.BUILDING_OUTLINE
			elif edge == 3 and level >= 2:
				col = Palette.WARM_LIMESTONE_DARK[3] if shade else Palette.WARM_LIMESTONE_DARK[1]
			elif level >= 3:
				col = Palette.TIMBER[3] if y % 2 == 0 else Palette.TIMBER[2]
			else:
				col = Palette.EARTH[2] if (x + y) % 2 == 1 else Palette.EARTH[3]
			img.set_pixel(x, y, col)
	AgeVBuildingArt._gun(img, Vector2i(8, 9), Vector2i.DOWN)
	if level >= 5:
		PixelCanvas.rect(img, Rect2i(5, 5, 4, 2), Palette.ROOF_SLATE[2])
		PixelCanvas.rect(img, Rect2i(5, 7, 4, 1), Palette.WARM_LIMESTONE_DARK[2])
		PixelCanvas.pennant(img, Vector2i(10, 4), BuildingArt.age_flag(5))


## Fort zewnętrzny, czyli lunet (2×2), z grotem w stronę `facing`: pięciokąt jak Bastion (AgeVBuildingArt.bastion_mask), ale
## niski, z darni, z wąską wapienną okładziną i otwartym od tyłu majdanem. Poziomy w epoce: 1 wał i palisada szyi, 2 gzyms z jasnego
## wapienia, 3 działo przy grocie i pomost z desek, 4 kołki fraise na przedpiersiu i wapienne narożniki, 5 blokhauz
## na majdanie i proporzec epoki VI.
static func _draw_lunette(img: Image, level: int, facing: int) -> void:
	var f := posmod(facing, BuildingTypes.FACING_DIRS.size())
	var dir := BuildingTypes.FACING_DIRS[f]
	var m := AgeVBuildingArt.bastion_mask(f)
	var tip := Vector2i.ZERO
	var best := -SIZE * 4
	var sum := Vector2i.ZERO
	var count := 0
	for y in SIZE:
		for x in SIZE:
			if not AgeVBuildingArt._in(m, x, y):
				# niskie lico od południa
				if AgeVBuildingArt._in(m, x, y - 1) and not AgeVBuildingArt._gorge_edge(dir, x, y - 1):
					img.set_pixel(x, y, Palette.WARM_LIMESTONE_DARK[0])
				continue
			if x * dir.x + y * dir.y > best:
				best = x * dir.x + y * dir.y
				tip = Vector2i(x, y)
			sum += Vector2i(x, y)
			count += 1
			img.set_pixel(x, y, _lunette_pixel(m, dir, level, x, y))
	@warning_ignore("integer_division")
	var center := Vector2i(sum.x / count, sum.y / count)
	if level >= 4:
		for y in SIZE:
			for x in SIZE:
				if AgeVBuildingArt._in(m, x, y) and AgeVBuildingArt._depth(m, x, y) == 0 \
						and not AgeVBuildingArt._gorge_edge(dir, x, y) and AgeVBuildingArt._open_sides(m, x, y) >= 2:
					img.set_pixel(x, y, Palette.WARM_LIMESTONE_DARK[3])
	if level >= 3:
		AgeVBuildingArt._gun(img, center + dir, dir)
	if level >= 5:
		var hut := center - dir * 2 - Vector2i(1, 1)
		PixelCanvas.rect(img, Rect2i(hut, Vector2i(4, 2)), Palette.ROOF_SLATE[2])
		PixelCanvas.rect(img, Rect2i(hut + Vector2i(0, 2), Vector2i(4, 1)), Palette.WARM_LIMESTONE_DARK[2])
		PixelCanvas.pennant(img, AgeVBuildingArt._pennant_at(dir), BuildingArt.age_flag(5))


## Kolor piksela Fortu według odległości od brzegu: okładzina, gzyms, przedpiersie z darni, majdan; od szyi palisada.
static func _lunette_pixel(m: PackedByteArray, dir: Vector2i, level: int, x: int, y: int) -> Color:
	var d := AgeVBuildingArt._depth(m, x, y)
	if AgeVBuildingArt._gorge_edge(dir, x, y):
		return Palette.TIMBER[3] if (x + y) % 2 == 0 else Palette.TIMBER[1]
	if d == 0:
		return Palette.WARM_LIMESTONE_DARK[2] if AgeVBuildingArt._in(m, x, y + 1) and AgeVBuildingArt._in(m, x + 1, y) \
				else Palette.WARM_LIMESTONE_DARK[1]
	if d == 1 and level >= 2:
		return Palette.WARM_LIMESTONE_DARK[3] if (x + y) % 2 == 0 else Palette.WARM_LIMESTONE_DARK[2]
	if d <= 3:
		if level >= 4 and d == 2 and (x + y) % 3 == 0:
			return Palette.TIMBER[3]  # kołek fraise
		return Palette.TURF_FRESH[1] if PixelCanvas.hash2(x, y, 1088) % 3 != 0 else Palette.TURF_FRESH[2]
	if level >= 3:
		return Palette.TIMBER[3] if y % 2 == 0 else Palette.TIMBER[2]
	return Palette.EARTH[2] if (x + y) % 2 == 1 else Palette.EARTH[3]


## Sztab (2×2) z góry: reprezentacyjny dom z ciepłego wapienia pod czterospadowym łupkiem, z ryzalitem nad drzwiami
## i placem apelowym od południa. Poziomy w epoce: 1 dom i ubity plac, 2 kominy i drugie okno, 3 dwa
## bębny na placu, 4 wapienne słupki bramne i jasny gzyms okapu, 5 wieżyczka z proporcem epoki VI.
static func _draw_headquarters(img: Image, level: int) -> void:
	HouseKit.roof(img, Rect2i(1, 1, 14, 8), HouseKit.Roof.HIP, Palette.ROOF_SLATE, HouseKit.Tex.SLATE, false, 1086)
	HouseKit.stone_front(img, 2, 9, 12, 3, Palette.WARM_LIMESTONE_DARK, 1087)
	for y in range(12, 15):
		for x in range(1, 15):
			img.set_pixel(x, y, Palette.EARTH[1] if PixelCanvas.hash2(x >> 1, y, 1088) % 3 == 0 else Palette.EARTH[2])
	# ryzalit: trójkątny szczyt nad drzwiami
	PixelCanvas.rect(img, Rect2i(7, 6, 2, 1), Palette.WARM_LIMESTONE_DARK[3])
	PixelCanvas.rect(img, Rect2i(6, 7, 4, 1), Palette.WARM_LIMESTONE_DARK[3])
	PixelCanvas.rect(img, Rect2i(5, 8, 6, 1), Palette.WARM_LIMESTONE_DARK[2])
	PixelCanvas.rect(img, Rect2i(5, 9, 6, 3), Palette.WARM_LIMESTONE_DARK[3])
	PixelCanvas.rect(img, Rect2i(7, 10, 2, 2), Palette.TIMBER[0])
	var windows: Array[int] = [3]
	if level >= 2:
		windows = [3, 12]
		HouseKit.chimney(img, Vector2i(3, 3))
		HouseKit.chimney(img, Vector2i(11, 3))
	for x in windows:
		PixelCanvas.px(img, x, 10, Palette.WINDOW_GLOW[2])
		PixelCanvas.px(img, x, 11, Palette.WINDOW_GLOW[1])
	if level >= 3:
		for x: int in [3, 11]:
			PixelCanvas.rect(img, Rect2i(x, 12, 2, 1), Palette.WARM_LIMESTONE_DARK[3])
			PixelCanvas.rect(img, Rect2i(x, 13, 2, 1), BuildingArt.age_flag(5))
	if level >= 4:
		PixelCanvas.rect(img, Rect2i(2, 9, 3, 1), Palette.WARM_LIMESTONE_DARK[3])
		PixelCanvas.rect(img, Rect2i(11, 9, 3, 1), Palette.WARM_LIMESTONE_DARK[3])
		for x: int in [1, 14]:
			PixelCanvas.px(img, x, 13, Palette.WARM_LIMESTONE_DARK[3])
			PixelCanvas.px(img, x, 14, Palette.WARM_LIMESTONE_DARK[1])
	if level >= 5:
		PixelCanvas.rect(img, Rect2i(6, 3, 4, 1), Palette.WARM_LIMESTONE_DARK[3])
		PixelCanvas.rect(img, Rect2i(6, 4, 4, 2), Palette.WARM_LIMESTONE_DARK[2])
		PixelCanvas.rect(img, Rect2i(7, 4, 2, 1), Palette.BUILDING_OUTLINE)
		PixelCanvas.pennant(img, Vector2i(7, 1), BuildingArt.age_flag(5))


## Magazyn kazamatowy (2×2) z góry: dwie podłużne kolebki pod darnią i wapienne lico od południa z dwiema bramami
## piwnic. Poziomy w epoce: 1 kolebki i bramy, 2 wapienny gzyms między kolebkami, 3 beczki i skrzynie przed licem, 4 ceglane
## łuki bram i kominki wentylacyjne, 5 żelazne kraty w bramach i proporzec epoki VI.
static func _draw_casemate_store(img: Image, level: int) -> void:
	for y in range(1, 9):
		for x in range(1, 15):
			var i := (x - 1) % 7  # kolebka ma 7 px: jasna od zachodu, w cieniu od wschodu
			var col: Color = Palette.TURF_FRESH[1]
			if i == 6:
				col = Palette.WARM_LIMESTONE_DARK[2] if level >= 2 else Palette.TURF_DARK[0]
			elif i >= 4:
				col = Palette.TURF_FRESH[0]
			elif i == 1 or PixelCanvas.hash2(x, y, 1089) % 6 == 0:
				col = Palette.TURF_FRESH[2]
			img.set_pixel(x, y, col)
	PixelCanvas.rect(img, Rect2i(1, 8, 14, 1), Palette.WARM_LIMESTONE_DARK[3])
	HouseKit.stone_front(img, 1, 9, 14, 4, Palette.WARM_LIMESTONE_DARK, 1090)
	for y in range(13, 15):
		for x in range(1, 15):
			img.set_pixel(x, y, Palette.EARTH[1] if PixelCanvas.hash2(x >> 1, y, 1091) % 3 == 0 else Palette.EARTH[2])
	for x: int in [3, 10]:
		var arch: Color = Palette.BRICK_CURTAIN[2] if level >= 4 else Palette.WARM_LIMESTONE_DARK[3]
		PixelCanvas.rect(img, Rect2i(x, 9, 3, 1), arch)
		PixelCanvas.rect(img, Rect2i(x - 1, 10, 5, 3), arch)
		PixelCanvas.rect(img, Rect2i(x, 10, 3, 3), Palette.BUILDING_OUTLINE)
		if level >= 5:
			PixelCanvas.px(img, x + 1, 10, Palette.MASONRY[1])
			PixelCanvas.px(img, x + 1, 11, Palette.MASONRY[1])
			PixelCanvas.px(img, x + 1, 12, Palette.MASONRY[1])
		else:
			PixelCanvas.rect(img, Rect2i(x, 11, 3, 2), Palette.TIMBER[1])
	if level >= 3:
		PixelCanvas.rect(img, Rect2i(7, 12, 2, 2), Palette.TIMBER[3])
		PixelCanvas.rect(img, Rect2i(7, 13, 2, 1), Palette.TIMBER[0])
		PixelCanvas.rect(img, Rect2i(1, 13, 2, 1), Palette.TIMBER[2])
	if level >= 4:
		for x: int in [3, 10]:
			PixelCanvas.px(img, x, 3, Palette.BRICK_CURTAIN[3])
			PixelCanvas.px(img, x, 4, Palette.BUILDING_OUTLINE)
	if level >= 5:
		PixelCanvas.pennant(img, Vector2i(7, 1), BuildingArt.age_flag(5))
