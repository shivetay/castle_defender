class_name AgeVBuildingArt
extends RefCounted
## Budowle epoki V (#958, ADR 0126, ADR 0129) w rzucie z góry, w stylu budynków z #667 (ADR 0071): światło z lewej góry,
## kolory wyłącznie z palety AGE_V (darń, ceglana czerwień kurtyn, jasny piaskowiec) i ciemnych brązów wspólnych
## z epokami I–IV, faktura z PixelCanvas.hash2. Rysuje się tu Kurtyna ziemna z okładziną (mur od poziomu 21) i Odlewnia
## dział (#960), która stoi tylko od poziomu 21, więc ma własny rysunek na każdym poziomie V.1–V.5, Bastion (#959,
## draw_bastion) z grotem w jedną z 8 stron Rawelin (#1256, draw_ravelin) z grotem od Dworu i Droga kryta
## (#1257, draw_covered_way) z maską fos. Rysunek dostaje poziom w epoce (1–5); stany zniszczeń, obrys i gruz dokłada
## BuildingArt.

## Ostatni poziom z własnym rysunkiem budowli epoki V (V.5); w epoce VI (26–30) wyglądają tak samo (ADR 0182).
const LAST_LEVEL := 25
## Kurtyna ziemna z okładziną (#958): niższa i szersza od Muru obniżonego (AgeIvBuildingArt.WALL_T, 4 px), 6 px na ziemi.
const WALL_T := 6
## Krycie cienia wału na ziemi od południa: wał jest niski, więc cień zamiast lica.
const SHADOW_ALPHA := 0.45
## Rodzaje, które rysują się tu na każdym poziomie (poziom w epoce 1–5): Odlewnia dział (#960), Bastion (#959, który
## z grotem i stanem rysuje draw_bastion, a nie draw) Rawelin (#1256, draw_ravelin) i Droga kryta (#1257, draw_covered_way).
const KINDS: Array[int] = [BuildingTypes.Kind.FOUNDRY, BuildingTypes.Kind.BASTION, BuildingTypes.Kind.RAVELIN,
		BuildingTypes.Kind.COVERED_WAY]
## Wielki piec Odlewni (#960): kwadratowy szyb z cegły w prawej części, `FURNACE` px boku.
const FURNACE := 7
## Bastion (#959, ADR 0139): bok rysunku 2×2 i wielokąty korony w pikselach ×2 (środek piksela to nieparzysta liczba).
## Grot na Pd: szyja na całej górnej krawędzi, barki na wysokości 6, grot w (8, 14), pod nim 2 px lica skarpy. Grot
## narożny na Pd-Wsch: szyja w lewym górnym rogu. Pozostałe strony to obroty o 90° (BASTION_TURN).
const BASTION_SIZE := 16
const BASTION_TIP_S: Array[Vector2i] = [Vector2i(0, 0), Vector2i(32, 0), Vector2i(32, 12), Vector2i(16, 28), Vector2i(0, 12)]
const BASTION_TIP_SE: Array[Vector2i] = [Vector2i(0, 0), Vector2i(18, 0), Vector2i(20, 8), Vector2i(29, 29), Vector2i(8, 20),
		Vector2i(0, 18)]
## Ziarno faktury darni Bastionu (PixelCanvas.hash2).
const BASTION_SEED := 959
## Rawelin (#1256, ADR 0207): trójkąt w pikselach ×2 jak BASTION_TIP_*. Grot na Pd: podstawa (szyja) na całej górnej
## krawędzi, czoła zbiegają się w (16, 30). Grot narożny na Pd-Wsch: szyja w lewym górnym rogu, czoła do (30, 30).
const RAVELIN_TIP_S: Array[Vector2i] = [Vector2i(0, 0), Vector2i(32, 0), Vector2i(16, 30)]
const RAVELIN_TIP_SE: Array[Vector2i] = [Vector2i(0, 0), Vector2i(18, 0), Vector2i(30, 30), Vector2i(0, 18)]
## Ziarno faktury darni Rawelinu (PixelCanvas.hash2).
const RAVELIN_SEED := 1256
## Ziarno faktury ścieżki i przedpiersia Drogi krytej (PixelCanvas.hash2).
const COVERED_WAY_SEED := 1257


## Czy rodzaj `kind` na poziomie `level` (narastająco) rysuje się tutaj (Odlewnia dział na każdym poziomie).
static func draws(kind: int, level: int) -> bool:
	return level >= 1 and KINDS.has(kind)


## Droga kryta (#1257, ADR 0210) z góry, 1×1: ścieżka z ubitej ziemi, od strony fosy (`moats`: bity BuildingTypes.N/E/S/W)
## ceglana przeciwskarpa, a po przeciwnej stronie przedpiersie z darni. W kratce narożnej bez fosy zostaje sama ścieżka, więc
## odcinki łączą się bez szpary. Poziomy w epoce: 1 ścieżka i przedpiersie, 2 deski ławki strzeleckiej i kładka pod nogi,
## 3 palisada na przedpiersiu i szersza kładka, 4 piaskowcowy gzyms przeciwskarpy, 5 kosze z ziemią na przedpiersiu i na ścieżce.
static func draw_covered_way(img: Image, level: int, moats: int) -> void:
	var n := BuildingArt.CELL
	for y in n:
		for x in n:
			img.set_pixel(x, y, Palette.EARTH[3] if PixelCanvas.hash2(x, y, COVERED_WAY_SEED) % 4 == 0 else Palette.EARTH[2])
	if level >= 2:
		img.fill_rect(Rect2i(3, 3, 2, 2 if level >= 3 else 1), Palette.TIMBER[2])
	if level >= 5:
		img.fill_rect(Rect2i(3, 5, 2, 1), Palette.SANDSTONE[0])
	var sides: Array[int] = [BuildingTypes.N, BuildingTypes.E, BuildingTypes.S, BuildingTypes.W]
	for i in sides.size():
		if moats & sides[i] != 0 or moats & sides[(i + 2) % 4] == 0:
			continue
		for a in n:
			var turf := Palette.TURF[1] if PixelCanvas.hash2(a, i, COVERED_WAY_SEED) % 3 != 0 else Palette.TURF[0]
			_way_px(img, i, a, 0, Palette.TURF[0])
			_way_px(img, i, a, 1, turf)
			if level >= 2:
				_way_px(img, i, a, 2, Palette.TIMBER[2] if a % 4 != 3 else Palette.TIMBER[1])
			if level >= 3 and a % 2 == 0:
				_way_px(img, i, a, 0, Palette.TIMBER[3])
			if level >= 5 and a % 4 == 1:
				_way_px(img, i, a, 1, Palette.SANDSTONE[0])
	for i in sides.size():
		if moats & sides[i] == 0:
			continue
		for a in n:
			var brick := Palette.BRICK_RED[2] if a % 3 != 0 else Palette.BRICK_RED[1]
			_way_px(img, i, a, 0, Palette.BRICK_RED[0])
			_way_px(img, i, a, 1, Palette.SANDSTONE[a % 2] if level >= 4 else brick)


## Piksel Drogi krytej: `a` wzdłuż boku nr `side` (N, E, S, W), `depth` pikseli od krawędzi do środka.
static func _way_px(img: Image, side: int, a: int, depth: int, col: Color) -> void:
	var last := BuildingArt.CELL - 1
	match side:
		0:
			img.set_pixel(a, depth, col)
		1:
			img.set_pixel(last - depth, a, col)
		2:
			img.set_pixel(a, last - depth, col)
		3:
			img.set_pixel(depth, a, col)


## Bastion (#959, ADR 0139) z góry, z grotem w stronę `facing` (BuildingTypes.Facing): pięciokątny wał z darnią na
## koronie i ceglaną okładziną na czołach i barkach, a od strony szyi (do środka zamku) goły stok ziemny bez okładziny.
## Pod krawędziami od południa 2 px lica skarpy; krótki cień dokłada BuildingArt (shadow_offset). Poziomy w epoce: 1 wał
## z okładziną, 2 piaskowcowy gzyms, pomost z desek i działo przy grocie, 3 strzelnice w przedpiersiu, 4 piaskowcowe
## narożniki grotu i barków oraz dwa działa na barkach wzdłuż kurtyny, 5 strażnica na grocie i proporzec epoki V.
## Wyłom przy BREACHED jest w grocie; rysy i gruz dokłada BuildingArt._apply_state.
static func draw_bastion(img: Image, level: int, facing: int, state: int) -> void:
	var f := posmod(facing, BuildingTypes.FACING_DIRS.size())
	var tip_dir := BuildingTypes.FACING_DIRS[f]
	var m := bastion_mask(f)
	var n := BASTION_SIZE
	# lico skarpy pod krawędziami od południa (bez szyi)
	for y in n:
		for x in n:
			if _in(m, x, y):
				continue
			if _in(m, x, y - 1) and not _gorge_edge(tip_dir, x, y - 1):
				img.set_pixel(x, y, Palette.BRICK_RED[0] if (x + y) % 2 == 0 else Palette.BRICK_RED[1])
			elif _in(m, x, y - 2) and not _gorge_edge(tip_dir, x, y - 2):
				img.set_pixel(x, y, Palette.BRICK_RED[0])
	var tip := Vector2i(-1, -1)
	var best := -BASTION_SIZE * 4
	var sum := Vector2i.ZERO
	var count := 0
	for y in n:
		for x in n:
			if not _in(m, x, y):
				continue
			var reach := x * tip_dir.x + y * tip_dir.y
			if reach > best:
				best = reach
				tip = Vector2i(x, y)
			sum += Vector2i(x, y)
			count += 1
			img.set_pixel(x, y, _bastion_pixel(m, tip_dir, level, x, y))
	@warning_ignore("integer_division")
	var center := Vector2i(sum.x / count, sum.y / count)
	if level >= 4:
		# piaskowcowe narożniki: grot i zgięcia czół (barki)
		for y in n:
			for x in n:
				if _in(m, x, y) and _depth(m, x, y) == 0 and not _gorge_edge(tip_dir, x, y) and _open_sides(m, x, y) >= 2:
					img.set_pixel(x, y, Palette.SANDSTONE[0])
		img.set_pixel(tip.x, tip.y, Palette.SANDSTONE[1])
	if level >= 2:
		_gun(img, center, tip_dir)  # działo czołowe ku grotowi
	if level >= 4:
		# dwa działa na barkach, ogień wzdłuż kurtyny (krzyżowy ogień)
		var cardinal := tip_dir.x == 0 or tip_dir.y == 0
		var side := Vector2i(tip_dir.y, -tip_dir.x) if cardinal else Vector2i(tip_dir.x, 0)
		var side2 := -side if cardinal else Vector2i(0, tip_dir.y)
		_gun(img, center + side * 2 - tip_dir * 2, side)
		_gun(img, center + side2 * 2 - tip_dir * 2, side2)
	if level >= 5:
		# strażnica na grocie i proporzec epoki V przy szyi
		PixelCanvas.px(img, tip.x - tip_dir.x, tip.y - tip_dir.y, Palette.SLATE[2])
		PixelCanvas.px(img, tip.x - 2 * tip_dir.x, tip.y - 2 * tip_dir.y, Palette.SANDSTONE[1])
		PixelCanvas.pennant(img, _pennant_at(tip_dir), BuildingArt.age_flag(4))
	if state == BuildingTypes.State.BREACHED:
		# wyłom w grocie: czoło osypane do ziemi
		for y in n:
			for x in n:
				var d := absi(x - tip.x) + absi(y - tip.y)
				if d <= 3 and img.get_pixel(x, y).a > 0.0:
					img.set_pixel(x, y, Color(Palette.SHADOW, 0.0) if (x + y) % 2 == 0 else Palette.EARTH[0])
				elif d == 4 and _in(m, x, y):
					img.set_pixel(x, y, Palette.SHADOW)


## Rawelin (#1256, ADR 0207) z góry, z grotem w stronę `facing`: trójkątny wał z darnią na koronie i ceglaną okładziną
## czół, od szyi goły stok ziemny; pod czołami od południa 2 px lica skarpy. Poziomy w epoce: 1 wał z okładziną,
## 2 piaskowcowy gzyms, 3 strzelnice w przedpiersiu i działo przy grocie, 4 piaskowcowy grot i pomost z desek w majdanie,
## 5 wartownia przy szyi i proporzec epoki V. Stany zniszczeń, obrys i gruz dokłada BuildingArt.
static func draw_ravelin(img: Image, level: int, facing: int) -> void:
	var f := posmod(facing, BuildingTypes.FACING_DIRS.size())
	var tip_dir := BuildingTypes.FACING_DIRS[f]
	var m := ravelin_mask(f)
	var n := BASTION_SIZE
	for y in n:
		for x in n:
			if not _in(m, x, y) and _in(m, x, y - 1) and not _gorge_edge(tip_dir, x, y - 1):
				img.set_pixel(x, y, Palette.BRICK_RED[0] if (x + y) % 2 == 0 else Palette.BRICK_RED[1])
	var tip := Vector2i(-1, -1)
	var best := -BASTION_SIZE * 4
	var sum := Vector2i.ZERO
	var count := 0
	for y in n:
		for x in n:
			if not _in(m, x, y):
				continue
			var reach := x * tip_dir.x + y * tip_dir.y
			if reach > best:
				best = reach
				tip = Vector2i(x, y)
			sum += Vector2i(x, y)
			count += 1
			img.set_pixel(x, y, _ravelin_pixel(m, tip_dir, level, x, y))
	@warning_ignore("integer_division")
	var center := Vector2i(sum.x / count, sum.y / count)
	if level >= 3:
		_gun(img, center, tip_dir)  # działo ku grotowi
	if level >= 4:
		img.set_pixel(tip.x, tip.y, Palette.SANDSTONE[1])
		img.set_pixel(tip.x - tip_dir.x, tip.y - tip_dir.y, Palette.SANDSTONE[0])
	if level >= 5:
		# wartownia przy szyi i proporzec epoki V
		var hut := center - tip_dir * 3 - Vector2i(1, 1)
		PixelCanvas.rect(img, Rect2i(hut, Vector2i(3, 2)), Palette.SLATE[2])
		PixelCanvas.pennant(img, _pennant_at(tip_dir), BuildingArt.age_flag(4))


## Kolor piksela korony Rawelinu według odległości od brzegu: okładzina, gzyms, przedpiersie z darni, majdan.
static func _ravelin_pixel(m: PackedByteArray, tip_dir: Vector2i, level: int, x: int, y: int) -> Color:
	var d := _depth(m, x, y)
	var gorge := _gorge_edge(tip_dir, x, y)
	if d == 0 and gorge:
		return Palette.EARTH[1] if (x + y) % 2 == 1 else Palette.EARTH[2]  # stok szyi, bez okładziny
	if d == 0:
		if _in(m, x, y + 1) and _in(m, x + 1, y):
			return Palette.BRICK_RED[2]
		return Palette.BRICK_RED[1] if (x + y) % 3 != 0 else Palette.BRICK_RED[0]
	if d == 1 and not gorge and level >= 2:
		return Palette.SANDSTONE[1] if (x + y) % 2 == 0 else Palette.SANDSTONE[0]  # gzyms
	if d <= 2:
		if level >= 3 and d == 2 and (x + 2 * y) % 4 == 0:
			return Palette.BUILDING_OUTLINE  # strzelnica w przedpiersiu
		return Palette.TURF[0] if PixelCanvas.hash2(x, y, RAVELIN_SEED) % 3 != 0 else Palette.TURF[1]
	if level >= 4:
		return Palette.TIMBER[3] if (y >> 1) % 2 == 0 else Palette.TIMBER[2]  # pomost z desek
	return Palette.EARTH[2] if (x + y) % 2 == 1 else Palette.EARTH[3]  # majdan z ubitej ziemi


## Korona Rawelinu z grotem `facing` (#1256): jak bastion_mask, z trójkąta RAVELIN_TIP_S albo RAVELIN_TIP_SE.
static func ravelin_mask(facing: int) -> PackedByteArray:
	return _turned_mask(RAVELIN_TIP_SE if facing % 2 == 1 else RAVELIN_TIP_S, facing)


## Korona Bastionu z grotem `facing` jako tablica BASTION_SIZE² (1: piksel wału), z wielokąta BASTION_TIP_S
## albo BASTION_TIP_SE obróconego o 90° zgodnie z ruchem wskazówek zegara tyle razy, ile trzeba.
static func bastion_mask(facing: int) -> PackedByteArray:
	return _turned_mask(BASTION_TIP_SE if facing % 2 == 1 else BASTION_TIP_S, facing)


## Wielokąt `poly` z grotem na Pd (grot prosty) albo Pd-Wsch (grot narożny) obrócony do grotu `facing` jako tablica
## BASTION_SIZE² (1: piksel wału).
static func _turned_mask(poly: Array[Vector2i], facing: int) -> PackedByteArray:
	var corner := facing % 2 == 1
	var base := BuildingTypes.Facing.SE if corner else BuildingTypes.Facing.S
	@warning_ignore("integer_division")
	var turns := posmod(facing - base, 8) / 2
	var n := BASTION_SIZE
	var out := PackedByteArray()
	out.resize(n * n)
	for y in n:
		for x in n:
			# obrót zgodnie z ruchem wskazówek: piksel (x, y) pochodzi z (y, n - 1 - x) rysunku przed obrotem
			var p := Vector2i(x, y)
			for t in turns:
				p = Vector2i(p.y, n - 1 - p.x)
			out[y * n + x] = 1 if _in_polygon(poly, Vector2i(p.x * 2 + 1, p.y * 2 + 1)) else 0
	return out


## Czy punkt `p` (piksele ×2) leży w wielokącie `poly` (reguła parzystości, liczby całkowite).
static func _in_polygon(poly: Array[Vector2i], p: Vector2i) -> bool:
	var inside := false
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		if (a.y > p.y) != (b.y > p.y):
			# p.x < a.x + (b.x - a.x) * (p.y - a.y) / (b.y - a.y), bez dzielenia
			var lhs := (p.x - a.x) * (b.y - a.y)
			var rhs := (b.x - a.x) * (p.y - a.y)
			if (lhs < rhs) if b.y > a.y else (lhs > rhs):
				inside = not inside
	return inside


static func _in(m: PackedByteArray, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < BASTION_SIZE and y < BASTION_SIZE and m[y * BASTION_SIZE + x] == 1


## Czy piksel (x, y) leży na krawędzi kafla od strony szyi (przeciwnie do grotu `tip_dir`): tam stok bez okładziny.
static func _gorge_edge(tip_dir: Vector2i, x: int, y: int) -> bool:
	var last := BASTION_SIZE - 1
	return (tip_dir.x > 0 and x == 0) or (tip_dir.x < 0 and x == last) or (tip_dir.y > 0 and y == 0) \
			or (tip_dir.y < 0 and y == last)


## Odległość piksela wału od brzegu korony w metryce szachownicy (0: brzeg), najwyżej 4.
static func _depth(m: PackedByteArray, x: int, y: int) -> int:
	for d in range(1, 5):
		for j in range(-d, d + 1):
			for i in range(-d, d + 1):
				if not _in(m, x + i, y + j):
					return d - 1
	return 4


## Ile z 4 sąsiadów piksela (x, y) leży poza koroną.
static func _open_sides(m: PackedByteArray, x: int, y: int) -> int:
	var out := 0
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if not _in(m, x + d.x, y + d.y):
			out += 1
	return out


## Kolor piksela korony Bastionu według odległości od brzegu: okładzina, gzyms, przedpiersie z darni, majdan.
static func _bastion_pixel(m: PackedByteArray, tip_dir: Vector2i, level: int, x: int, y: int) -> Color:
	var d := _depth(m, x, y)
	var gorge := _gorge_edge(tip_dir, x, y)
	if d == 0 and gorge:
		return Palette.EARTH[1] if (x + y) % 2 == 1 else Palette.EARTH[2]  # stok szyi, bez okładziny
	if d == 0:
		if _in(m, x, y + 1) and _in(m, x + 1, y):
			return Palette.BRICK_RED[2]  # okładzina od światła
		return Palette.BRICK_RED[1] if (x + 2 * y) % 3 != 0 else Palette.BRICK_RED[0]
	if d == 1 and not gorge:
		if level >= 2:
			return Palette.SANDSTONE[1] if (x + y) % 2 == 0 else Palette.SANDSTONE[0]  # gzyms
		return Palette.BRICK_RED[2]
	if d <= 2:
		if level >= 3 and d == 2 and (x + y) % 3 == 0:
			return Palette.BUILDING_OUTLINE  # strzelnica w przedpiersiu
		return Palette.TURF[0] if PixelCanvas.hash2(x, y, BASTION_SEED) % 3 != 0 else Palette.TURF[1]
	if level >= 2:
		return Palette.TIMBER[3] if (y >> 1) % 2 == 0 else Palette.TIMBER[2]  # pomost z desek
	return Palette.EARTH[2] if (x + y) % 2 == 1 else Palette.EARTH[3]  # majdan z ubitej ziemi


## Działo z góry: łoże, lufa i wylot w kierunku `dir`.
static func _gun(img: Image, at: Vector2i, dir: Vector2i) -> void:
	PixelCanvas.px(img, at.x, at.y, Palette.TIMBER[0])
	PixelCanvas.px(img, at.x + dir.x, at.y + dir.y, Palette.BUILDING_OUTLINE)
	PixelCanvas.px(img, at.x + 2 * dir.x, at.y + 2 * dir.y, Palette.MASONRY[1])


## Miejsce proporca Bastionu: przy szyi, po stronie przeciwnej do grotu `tip_dir`.
static func _pennant_at(tip_dir: Vector2i) -> Vector2i:
	@warning_ignore("integer_division")
	var mid := BASTION_SIZE / 2
	var x := 2 if tip_dir.x > 0 else (BASTION_SIZE - 5 if tip_dir.x < 0 else mid - 2)
	var y := 1 if tip_dir.y > 0 else (BASTION_SIZE - 6 if tip_dir.y < 0 else mid - 2)
	return Vector2i(x, y)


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
