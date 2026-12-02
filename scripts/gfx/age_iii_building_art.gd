class_name AgeIiiBuildingArt
extends RefCounted
## Kamienne budowle epoki III (#103, ADR 0026) w rzucie z góry, w stylu BuildingArt: światło z lewej góry,
## kolory wyłącznie z palet (wapień i dachówka z Palette.AGE_III, ciemne drewno i trawa wspólne z I–II),
## faktura z PixelCanvas.hash2. Od poziomu 11 rysują się tu: Wał (kamienna okładzina), Mur kurtynowy
## (Palisada), Brama z broną, Baszta czworoboczna (Wieża), Donżon (Wieża grodowa) i Fosa sucha z kamiennym dnem.
## Tu rysują się też wytwórcy epoki III (#462): Węglarz z mielerzem i Kopalnia rudy ze sztolnią w wapieniu,
## Kuźnia z paleniskiem i kowadłem (#463), Płatnerz ze stojakami na pancerze (#464) oraz Warsztat kuszniczy
## z ławą i kuszami (#465). Fosa wodna (#446) i Baszta okrągła (#444) stoją od poziomu 11 i rysują się tu na każdym
## poziomie.
## Rysunek dostaje poziom w epoce (1–5, czyli narastająco 11–15). Stany zniszczeń dokłada BuildingArt._apply_state;
## wyrwę w murach rysuje sam odcinek (jak w epoce I).
@warning_ignore_start("integer_division")

const CELL := BuildingArt.CELL
## Grubość kamiennego odcinka (Wał i Mur kurtynowy) w pikselach: mur jest tak gruby jak wał.
const WALL_T := 4
const KINDS: Array[int] = [BuildingTypes.Kind.RAMPART, BuildingTypes.Kind.PALISADE, BuildingTypes.Kind.GATE,
		BuildingTypes.Kind.TOWER, BuildingTypes.Kind.KEEP, BuildingTypes.Kind.DRY_MOAT]


## Wytwórcy epoki III (#462–#465): Węglarz, Kopalnia rudy, Kuźnia, Płatnerz i Warsztat kuszniczy. Stoją tylko od poziomu 11, więc rysują się tu na każdym
## poziomie (poziom w epoce 1–5).
const PRODUCER_KINDS: Array[int] = [BuildingTypes.Kind.CHARCOAL_BURNER, BuildingTypes.Kind.ORE_MINE,
		BuildingTypes.Kind.FORGE, BuildingTypes.Kind.ARMORER, BuildingTypes.Kind.CROSSBOW_WORKSHOP]


## Czy rodzaj `kind` na poziomie `level` (narastająco) rysuje się tutaj, z własnym rysunkiem na każdy poziom.
static func draws(kind: int, level: int) -> bool:
	return (Ages.of_level(level) >= 2 and KINDS.has(kind)) \
			or (level >= 1 and (PRODUCER_KINDS.has(kind) or kind == BuildingTypes.Kind.WATER_MOAT
					or kind == BuildingTypes.Kind.ROUND_TOWER))


static func draw(img: Image, kind: int, level: int, mask: int, vertical: bool, state: int) -> void:
	match kind:
		BuildingTypes.Kind.RAMPART:
			_draw_rampart(img, level, mask, state)
		BuildingTypes.Kind.PALISADE:
			_draw_curtain_wall(img, level, mask, state)
		BuildingTypes.Kind.GATE:
			_draw_gate(img, level, vertical)
		BuildingTypes.Kind.TOWER:
			_draw_tower(img, level)
		BuildingTypes.Kind.ROUND_TOWER:
			_draw_round_tower(img, level)
		BuildingTypes.Kind.KEEP:
			_draw_keep(img, level)
		BuildingTypes.Kind.DRY_MOAT:
			_draw_moat(img, level)
		BuildingTypes.Kind.WATER_MOAT:
			_draw_water_moat(img, level, mask)
		BuildingTypes.Kind.CHARCOAL_BURNER:
			_draw_charcoal_burner(img, level)
		BuildingTypes.Kind.ORE_MINE:
			_draw_ore_mine(img, level)
		BuildingTypes.Kind.FORGE:
			_draw_forge(img, level)
		BuildingTypes.Kind.ARMORER:
			_draw_armorer(img, level)
		BuildingTypes.Kind.CROSSBOW_WORKSHOP:
			_draw_crossbow_workshop(img, level)


## Cios wapienia: jasne tło z rzadką spoiną i jaśniejszym kamieniem (hash2), stały dla położenia.
static func _ashlar(x: int, y: int, tex_seed: int) -> Color:
	var h := PixelCanvas.hash2(x, y, tex_seed)
	if (x + (y >> 1) * 2) % 4 == 0:
		return Palette.LIMESTONE[1]
	if h % 7 == 0:
		return Palette.LIMESTONE[3]
	return Palette.LIMESTONE[2]


## Wyrwa w kamiennym odcinku: połowa pikseli bloku znika, reszta to ciemne kamienie.
static func _breach_pixel(img: Image, x: int, y: int) -> void:
	if (x + y) % 2 == 0:
		img.set_pixel(x, y, Color(Palette.SHADOW, 0.0))
	else:
		img.set_pixel(x, y, Palette.LIMESTONE[0])


## Wał z kamienną okładziną: lica z wapienia, na koronie darń. Poziomy: 1 okładzina i darń, 2 kamienna ścieżka
## na koronie, 3 rów wokół, 4 jasne zęby blanków od strony światła, 5 strzelnice w licu od strony cienia.
static func _draw_rampart(img: Image, level: int, mask: int, state: int) -> void:
	var kind := BuildingTypes.Kind.RAMPART
	var f := BuildingArt.wall_shape(mask, WALL_T)
	if level >= 3:
		for y in CELL:
			for x in CELL:
				if BuildingArt._on(f, x, y):
					continue
				if BuildingArt._on_line(f, mask, WALL_T, x, y - 1) or BuildingArt._on_line(f, mask, WALL_T, x, y + 1) \
						or BuildingArt._on_line(f, mask, WALL_T, x - 1, y) or BuildingArt._on_line(f, mask, WALL_T, x + 1, y):
					PixelCanvas.px(img, x, y, PixelCanvas.dither(x, y, Palette.EARTH[0], Palette.SHADOW))
	for y in CELL:
		for x in CELL:
			if not BuildingArt._on(f, x, y):
				continue
			var e := BuildingArt._edge(f, mask, WALL_T, x, y)
			var col: Color
			if e < 0:
				col = Palette.LIMESTONE[3] if level >= 4 and (x + y) % 2 == 0 else Palette.LIMESTONE[2]
			elif e > 0:
				col = Palette.SHADOW if level >= 5 and (x + y) % 3 == 0 else Palette.LIMESTONE[0]
			else:
				col = PixelCanvas.dither(x, y, Palette.GRASS[2], Palette.GRASS[3])
				if level >= 2 and (x + y) % 2 == 0:
					col = Palette.LIMESTONE[1]  # ścieżka z płyt
			PixelCanvas.px(img, x, y, col)
			if state == BuildingTypes.State.BREACHED and BuildingArt._breached(kind, x, y):
				_breach_pixel(img, x, y)


## Mur kurtynowy (Palisada od poziomu 11): gruby mur z ciosów, jasne lico od północy i zachodu.
## Poziomy: 1 mur z ciosów, 2 ganek z desek na koronie, 3 blanki (szczeliny) od strony światła,
## 4 kamienny cokół u stóp muru, 5 ganek pod dachówką.
static func _draw_curtain_wall(img: Image, level: int, mask: int, state: int) -> void:
	var kind := BuildingTypes.Kind.PALISADE
	var f := BuildingArt.wall_shape(mask, WALL_T)
	if level >= 4:
		for y in CELL:
			for x in CELL:
				if BuildingArt._on(f, x, y):
					continue
				var near := BuildingArt._on_line(f, mask, WALL_T, x, y - 1) or BuildingArt._on_line(f, mask, WALL_T, x - 1, y) \
						or BuildingArt._on_line(f, mask, WALL_T, x, y + 1) or BuildingArt._on_line(f, mask, WALL_T, x + 1, y)
				if near:
					PixelCanvas.px(img, x, y, PixelCanvas.dither(x, y, Palette.LIMESTONE[0], Palette.EARTH[1]))
	for y in CELL:
		for x in CELL:
			if not BuildingArt._on(f, x, y):
				continue
			var e := BuildingArt._edge(f, mask, WALL_T, x, y)
			var col: Color
			if e < 0:
				col = Palette.LIMESTONE[3]
				if level >= 3 and (x + y) % 2 == 1:
					col = Palette.SHADOW  # szczelina między blankami
			elif e > 0:
				col = Palette.LIMESTONE[0]
			else:
				col = _ashlar(x, y, 311)
				if level >= 5:
					col = Palette.ROOF_TILE_RED[1] if (x + y) % 2 == 0 else Palette.ROOF_TILE_RED[2]
				elif level >= 2:
					col = Palette.WOOD[2] if (x + y) % 2 == 0 else Palette.WOOD[1]
			PixelCanvas.px(img, x, y, col)
			if state == BuildingTypes.State.BREACHED and BuildingArt._breached(kind, x, y):
				_breach_pixel(img, x, y)


## Blok z ciosów w prostokącie `r`: jasny brzeg od północy i zachodu, ciemny od południa i wschodu.
static func _stone_block(img: Image, r: Rect2i, tex_seed: int) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var col := _ashlar(x, y, tex_seed)
			if x == r.position.x or y == r.position.y:
				col = Palette.LIMESTONE[3]
			elif x == r.end.x - 1 or y == r.end.y - 1:
				col = Palette.LIMESTONE[0]
			PixelCanvas.px(img, x, y, col)


## Ten sam blok we współrzędnych bramy (wzdłuż, w poprzek), dla bramy pionowej z zamienionymi osiami.
static func _gate_block(img: Image, vertical: bool, a: int, b: int, la: int, lb: int, tex_seed: int) -> void:
	_stone_block(img, BuildingArt._gate_rect(vertical, a, b, la, lb), tex_seed)


## Brama z broną (3×1, Brama od poziomu 11): dwie kamienne wieżyczki bramne i przejazd z drewnianymi wrotami
## w grubości muru. Poziomy: 1 wieżyczki i wrota, 2 żelazna brona w przejeździe, 3 most zwodzony z desek
## przed bramą, 4 dachy z dachówki na wieżyczkach, 5 proporce epoki III na wieżyczkach.
static func _draw_gate(img: Image, level: int, vertical: bool) -> void:
	var length := 3 * CELL
	var tower := 6
	# ściany przejazdu w grubości muru i wrota: deski w poprzek, szpara pośrodku
	for a in range(tower, length - tower):
		BuildingArt._gate_px(img, vertical, a, 2, Palette.LIMESTONE[3])
		BuildingArt._gate_px(img, vertical, a, 5, Palette.LIMESTONE[0])
		for b in range(3, 5):
			var col: Color = Palette.WOOD[2] if b == 3 else Palette.WOOD[1]
			if a == length / 2 or a == length / 2 - 1:
				col = Palette.SHADOW if a == length / 2 else Palette.WOOD[0]
			BuildingArt._gate_px(img, vertical, a, b, col)
	if level >= 2:
		# brona: żelazna krata w poprzek przejazdu, tuż za licem muru
		for a in range(tower, length - tower):
			BuildingArt._gate_px(img, vertical, a, 2, Palette.SHADOW if a % 2 == 0 else Palette.LIMESTONE[0])
	if level >= 3:
		# most zwodzony: deski przed bramą i łańcuchy przy wieżyczkach
		for a in range(tower, length - tower):
			for b in range(6, CELL):
				BuildingArt._gate_px(img, vertical, a, b, Palette.WOOD[2] if a % 2 == 0 else Palette.WOOD[1])
		BuildingArt._gate_px(img, vertical, tower, 6, Palette.SHADOW)
		BuildingArt._gate_px(img, vertical, length - tower - 1, 6, Palette.SHADOW)
	for a0: int in [0, length - tower]:
		_gate_block(img, vertical, a0, 1, tower, CELL - 2, 313 + a0)
		if level >= 4:
			var roof := BuildingArt._gate_rect(vertical, a0 + 1, 2, tower - 2, CELL - 4)
			PixelCanvas.roof_hip(img, roof, Palette.ROOF_TILE_RED, Palette.LIMESTONE[0])
		if level >= 5:
			var r := BuildingArt._gate_rect(vertical, a0 + 2, 0, 2, 1)
			PixelCanvas.rect(img, r, Palette.AGE_III_ACCENT)


## Baszta czworoboczna (2×2, Wieża od poziomu 11): kamienna wieża na planie kwadratu. Poziomy: 1 mury i płyty
## posadzki, 2 pomost z desek dla strzelców, 3 blanki na koronie, 4 dach namiotowy z dachówki,
## 5 wyższy dach z proporcem epoki III.
static func _draw_tower(img: Image, level: int) -> void:
	var w := img.get_width()
	_stone_block(img, Rect2i(1, 1, w - 2, w - 2), 317)
	var deck_r := Rect2i(3, 3, w - 6, w - 6)
	for y in range(deck_r.position.y, deck_r.end.y):
		for x in range(deck_r.position.x, deck_r.end.x):
			PixelCanvas.px(img, x, y, PixelCanvas.dither(x, y, Palette.LIMESTONE[1], Palette.LIMESTONE[2]))
	if level >= 2:
		_planks(img, deck_r.grow(-1))
	if level >= 3:
		# blanki: co drugi piksel korony to szczelina
		for i in range(1, w - 1):
			if i % 2 == 0:
				for p: Vector2i in [Vector2i(i, 1), Vector2i(1, i), Vector2i(i, w - 2), Vector2i(w - 2, i)]:
					PixelCanvas.px(img, p.x, p.y, Palette.SHADOW)
	if level >= 4:
		var inset := 3 if level == 4 else 2
		PixelCanvas.roof_hip(img, Rect2i(inset, inset, w - 2 * inset, w - 2 * inset), Palette.ROOF_TILE_RED,
				Palette.LIMESTONE[0])
	if level == 5:
		PixelCanvas.pennant(img, Vector2i(w / 2, w / 2 - 2), Palette.AGE_III_ACCENT)


## Baszta okrągła (#444, 2×2, od poziomu 11): niska, szeroka baszta z ciosów wapienia na planie koła, z pomostem
## w środku. Obwód jasny od lewej góry, ciemny od prawego dołu. Poziomy: 1 okrągły trzon i kamienny pomost,
## 2 pomost z desek, 3 blanki na obwodzie, 4 stożkowy dach z dachówki, 5 szerszy dach i proporzec epoki III.
static func _draw_round_tower(img: Image, level: int) -> void:
	var w := img.get_width()
	# odległości od środka w połówkach piksela (jak roof_hip), porównywane w kwadracie, bez ułamków
	var outer := (w - 2) * (w - 2)
	var rim := (w - 6) * (w - 6)
	var deck := (w - 8) * (w - 8)
	var roof := (w - 8) * (w - 8) if level == 4 else (w - 6) * (w - 6)
	for y in w:
		for x in w:
			var dx := 2 * x + 1 - w
			var dy := 2 * y + 1 - w
			var d := dx * dx + dy * dy
			if d > outer:
				continue
			var col := _ashlar(x, y, 347)
			if d > rim:
				col = Palette.LIMESTONE[3] if dx + dy < 0 else Palette.LIMESTONE[0]
				if level >= 3 and (x + y) % 2 == 0:
					col = Palette.SHADOW  # szczelina między blankami
			elif d <= deck:
				col = PixelCanvas.dither(x, y, Palette.LIMESTONE[1], Palette.LIMESTONE[2])
				if level >= 2:
					col = Palette.WOOD[2] if (y >> 1) % 2 == 0 else Palette.WOOD[1]
			if level >= 4 and d <= roof:
				# stożek: jasna połać od lewej góry, ciemna od prawego dołu, rzędy dachówek co drugi piksel
				col = Palette.ROOF_TILE_RED[2] if dx + dy < 0 else Palette.ROOF_TILE_RED[1]
				if (x + y) % 4 == 0:
					col = Palette.ROOF_TILE_RED[0]
				if absi(dx) <= 1 and absi(dy) <= 1:
					col = Palette.LIMESTONE[0]
			PixelCanvas.px(img, x, y, col)
	if level == 5:
		PixelCanvas.pennant(img, Vector2i(w / 2, w / 2 - 2), Palette.AGE_III_ACCENT)


## Deski z ciemnego drewna (bez jasnego odcienia epoki I, którego nie ma w palecie epoki III).
static func _planks(img: Image, r: Rect2i) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var col: Color = Palette.WOOD[2] if ((y - r.position.y) >> 1) % 2 == 0 else Palette.WOOD[1]
			if PixelCanvas.hash2(x, y, 319) % 7 == 0:
				col = Palette.WOOD[0]
			PixelCanvas.px(img, x, y, col)


## Donżon (2×2, Wieża grodowa od poziomu 11): najwyższa, okrągła wieża z wapienia, cel każdego ataku.
## Poziomy: 1 okrągły trzon z ciosów, 2 uskok muru (jaśniejszy pierścień), 3 blanki na koronie,
## 4 dach namiotowy z dachówki, 5 wyższy dach, proporzec i sztandar epoki III.
static func _draw_keep(img: Image, level: int) -> void:
	var w := img.get_width()
	var outer := Rect2i(1, 1, w - 2, w - 2)
	for y in range(outer.position.y, outer.end.y):
		for x in range(outer.position.x, outer.end.x):
			var corner := (x == outer.position.x or x == outer.end.x - 1) and (y == outer.position.y or y == outer.end.y - 1)
			if corner:
				continue
			var col := _ashlar(x, y, 331)
			if x + y < outer.position.x + outer.position.y + 3:
				col = Palette.LIMESTONE[3]
			elif x + y > outer.end.x + outer.end.y - 5:
				col = Palette.LIMESTONE[0]
			PixelCanvas.px(img, x, y, col)
	if level >= 2:
		BuildingArt._ring(img, Rect2i(3, 3, w - 6, w - 6), Palette.LIMESTONE[1], Palette.LIMESTONE[2])
	if level >= 3:
		for i in range(2, w - 2, 2):
			for p: Vector2i in [Vector2i(i, 1), Vector2i(1, i)]:
				PixelCanvas.px(img, p.x, p.y, Palette.SHADOW)
	if level >= 4:
		var rs := 10 if level == 4 else 12
		var o := (w - rs) / 2
		PixelCanvas.roof_hip(img, Rect2i(o, o, rs, rs), Palette.ROOF_TILE_RED, Palette.LIMESTONE[0])
	if level == 5:
		PixelCanvas.pennant(img, Vector2i(w / 2, w / 2 - 2), Palette.AGE_III_ACCENT)
		PixelCanvas.rect(img, Rect2i(2, w / 2, 1, 3), Palette.AGE_III_ACCENT)


## Fosa sucha z kamiennym dnem (1×1): rów przez całą kratkę, więc sąsiednie odcinki łączą się w każdym
## kierunku. Poziomy: 1 dno z ziemi z kamieniami, 2 rzędy płyt w dnie, 3–5 coraz więcej pali (2, 4, 6).
static func _draw_moat(img: Image, level: int) -> void:
	var w := img.get_width()
	for y in w:
		for x in w:
			var col := PixelCanvas.dither(x, y, Palette.EARTH[1], Palette.EARTH[0])
			if PixelCanvas.hash2(x, y, 337) % 5 == 0:
				col = Palette.LIMESTONE[0]
			if level >= 2 and y % 4 == 1 and (x + y / 4) % 3 != 0:
				col = Palette.LIMESTONE[1]
			PixelCanvas.px(img, x, y, col)
	var stakes: Array[Vector2i] = [Vector2i(2, 2), Vector2i(5, 5), Vector2i(5, 2), Vector2i(2, 6),
			Vector2i(0, 4), Vector2i(7, 3)]
	var n := 0 if level < 3 else (level - 2) * 2
	for i in n:
		var s := stakes[i]
		PixelCanvas.px(img, s.x, s.y, Palette.LIMESTONE[3])  # okuty szpic
		PixelCanvas.px(img, s.x, s.y + 1, Palette.WOOD[0])


## Fosa wodna (#446): woda z palety, a od strony bez sąsiedniej fosy (bit maski `mask` nie ustawiony) skarpa
## grubości 2 px. Poziomy: 1 ziemna skarpa, 2 skarpa z ciosów wapienia, 3 jaśniejsze fale, 4 jasna korona skarpy,
## 5 zatopione pale przy brzegu.
static func _draw_water_moat(img: Image, level: int, mask: int) -> void:
	for y in CELL:
		for x in CELL:
			var col := PixelCanvas.dither(x, y, Palette.WATER[1], Palette.WATER[0])
			if level >= 3 and (x + 3 * y) % 7 == 2:
				col = Palette.WATER[2]
			PixelCanvas.px(img, x, y, col)
	if level >= 5:
		for c: Vector2i in [Vector2i(2, 2), Vector2i(5, 2), Vector2i(2, 5), Vector2i(5, 5)]:
			PixelCanvas.px(img, c.x, c.y, Palette.WOOD[0])
	var sides: Array[int] = [BuildingTypes.N, BuildingTypes.E, BuildingTypes.S, BuildingTypes.W]
	for bit: int in sides:
		if mask & bit:
			continue
		for i in CELL:
			for depth in 2:
				var c := _bank_cell(bit, i, depth)
				PixelCanvas.px(img, c.x, c.y, _bank_color(level, c.x, c.y, depth))


## Kratka skarpy przy boku `bit`: `i` wzdłuż boku, `depth` 0 przy krawędzi kratki, 1 bliżej wody.
static func _bank_cell(bit: int, i: int, depth: int) -> Vector2i:
	match bit:
		BuildingTypes.N:
			return Vector2i(i, depth)
		BuildingTypes.S:
			return Vector2i(i, CELL - 1 - depth)
		BuildingTypes.W:
			return Vector2i(depth, i)
	return Vector2i(CELL - 1 - depth, i)


## Kolor skarpy fosy wodnej: ziemia na poziomie 1, od poziomu 2 ciosy wapienia (spoina co 3 px), od poziomu 4
## jasna korona przy krawędzi kratki.
static func _bank_color(level: int, x: int, y: int, depth: int) -> Color:
	if level < 2:
		return Palette.EARTH[1] if depth == 0 else Palette.EARTH[0]
	if level >= 4 and depth == 0:
		return Palette.LIMESTONE[3]
	if (x + y) % 3 == 0:
		return Palette.LIMESTONE[1]
	return Palette.LIMESTONE[2] if depth == 0 else Palette.LIMESTONE[0]


## Mielerz: kopiec z ziemi o promieniu `r` wokół `at`, okopcony od dołu i z ciemnym czopem na szczycie.
static func _clamp(img: Image, at: Vector2i, r: int) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var d := x * x + y * y
			if d > r * r + r / 2:
				continue
			var col := Palette.EARTH[2] if x + y < -1 else Palette.EARTH[1]
			if x + y > r - 1:
				col = Palette.EARTH[0]
			if PixelCanvas.hash2(at.x + x, at.y + y, 347) % 6 == 0:
				col = Palette.SHADOW
			PixelCanvas.px(img, at.x + x, at.y + y, col)
	PixelCanvas.rect(img, Rect2i(at - Vector2i(1, 1), Vector2i(2, 2)), Palette.SHADOW)


## Stos szczap: `n` polan z ciemnego drewna od `at` w prawo, z jaśniejszym czołem.
static func _logs(img: Image, at: Vector2i, n: int) -> void:
	for i in n:
		PixelCanvas.rect(img, Rect2i(at + Vector2i(0, i * 2), Vector2i(4, 1)), Palette.WOOD[1])
		PixelCanvas.px(img, at.x + 3, at.y + i * 2, Palette.WOOD[2])


## Węglarz (2×2, #462): mielerz, w którym drewno tli się na węgiel drzewny, szopa i stos drewna. Poziomy:
## 1 mielerz i stos szczap, 2 szopa z desek pod dachem z gontu z ciemnego drewna, 3 większy mielerz i dym,
## 4 drugi, mały mielerz, 5 dach szopy z dachówki i proporzec epoki III.
static func _draw_charcoal_burner(img: Image, level: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	if level >= 2:
		var shed := Rect2i(1, 1, 7, 6)
		_planks(img, shed)
		var ramp: Array[Color] = [Palette.WOOD[0], Palette.WOOD[1], Palette.WOOD[2]]
		PixelCanvas.roof_gable(img, shed, true, Palette.ROOF_TILE_RED if level == 5 else ramp, Palette.WOOD[0], 349)
	_clamp(img, Vector2i(w - 6, h - 6), 5 if level >= 3 else 4)
	if level >= 3:
		# dym znad czopa: rzadkie szare piksele w górę
		for i in 3:
			PixelCanvas.px(img, w - 6 + i % 2, h - 9 - i * 2, Palette.LIMESTONE[0])
	if level >= 4:
		_clamp(img, Vector2i(4, h - 4), 2)
	_logs(img, Vector2i(1, 8) if level >= 4 else Vector2i(1, h - 5), 2 if level >= 4 else 3)
	if level == 5:
		PixelCanvas.pennant(img, Vector2i(2, 1), Palette.AGE_III_ACCENT)


## Kopalnia rudy (2×2, #462): wychodnia wapienia ze sztolnią w obudowie z belek. Poziomy: 1 skała i wejście
## sztolni, 2 hałda rudy przy wejściu, 3 tory z podkładami ze sztolni w dół, 4 wózek z rudą na torach,
## 5 kołowrót pod dachem z dachówki i proporzec epoki III.
static func _draw_ore_mine(img: Image, level: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	# wychodnia: górna część kratek, jaśniejsza od lewej góry
	for y in range(1, 9):
		for x in range(1, w - 1):
			if y == 1 and (x < 3 or x > w - 4):
				continue
			var col := _ashlar(x, y, 353)
			if x + y < 5:
				col = Palette.LIMESTONE[3]
			elif y >= 7:
				col = Palette.LIMESTONE[0]
			PixelCanvas.px(img, x, y, col)
	# grunt przed sztolnią
	for y in range(9, h - 1):
		for x in range(2, w - 2):
			PixelCanvas.px(img, x, y, PixelCanvas.dither(x, y, Palette.EARTH[1], Palette.EARTH[0]))
	# wejście: ciemny otwór w ramie z belek
	var door := Rect2i(w / 2 - 2, 4, 4, 5)
	PixelCanvas.rect(img, door, Palette.SHADOW)
	PixelCanvas.frame(img, door.grow(1), Palette.WOOD[0])
	PixelCanvas.rect(img, Rect2i(door.position.x - 1, door.position.y - 1, door.size.x + 2, 1), Palette.WOOD[2])
	if level >= 2:
		# hałda rudy: rdzawe grudy
		for p: Vector2i in [Vector2i(w - 5, h - 5), Vector2i(w - 4, h - 5), Vector2i(w - 5, h - 4),
				Vector2i(w - 4, h - 4), Vector2i(w - 3, h - 4), Vector2i(w - 4, h - 3)]:
			PixelCanvas.px(img, p.x, p.y, Palette.ROOF_TILE_RED[(p.x + p.y) % 3])
	if level >= 3:
		for y in range(door.end.y + 1, h - 1):
			if y % 2 == 0:
				PixelCanvas.rect(img, Rect2i(door.position.x - 1, y, door.size.x + 2, 1), Palette.WOOD[1])
			PixelCanvas.px(img, door.position.x, y, Palette.LIMESTONE[0])
			PixelCanvas.px(img, door.end.x - 1, y, Palette.LIMESTONE[0])
	if level >= 4:
		var cart := Rect2i(door.position.x, h - 5, door.size.x, 3)
		PixelCanvas.rect(img, cart, Palette.WOOD[2])
		PixelCanvas.frame(img, cart, Palette.WOOD[0])
		PixelCanvas.px(img, cart.position.x + 1, cart.position.y, Palette.ROOF_TILE_RED[1])
		PixelCanvas.px(img, cart.position.x + 2, cart.position.y, Palette.ROOF_TILE_RED[2])
	if level == 5:
		PixelCanvas.roof_hip(img, Rect2i(1, 9, 5, 5), Palette.ROOF_TILE_RED, Palette.WOOD[0])
		PixelCanvas.pennant(img, Vector2i(3, 9), Palette.AGE_III_ACCENT)


## Kuźnia (2×2, #463): klepisko z kamiennym paleniskiem, w którym jarzy się żar (akcent epoki I i strzecha
## jako płomień), i kowadło. Poziomy: 1 palenisko i kowadło na klepisku, 2 kamienna szopa kowalska pod dachem
## z ciemnego drewna, 3 komin z dymem, 4 stojak z halabardami i mieczem, 5 dach z dachówki i proporzec epoki III.
static func _draw_forge(img: Image, level: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	# klepisko przed kuźnią
	for y in range(7, h - 1):
		for x in range(1, w - 1):
			PixelCanvas.px(img, x, y, PixelCanvas.dither(x, y, Palette.EARTH[1], Palette.EARTH[0]))
	if level >= 2:
		var shed := Rect2i(1, 1, 10, 7)
		for y in range(shed.position.y, shed.end.y):
			for x in range(shed.position.x, shed.end.x):
				PixelCanvas.px(img, x, y, _ashlar(x, y, 359))
		var ramp: Array[Color] = [Palette.WOOD[0], Palette.WOOD[1], Palette.WOOD[2]]
		PixelCanvas.roof_gable(img, shed, true, Palette.ROOF_TILE_RED if level == 5 else ramp, Palette.WOOD[0], 361)
	if level >= 3:
		PixelCanvas.chimney(img, Vector2i(8, 2))
		# dym znad komina: rzadkie szare piksele w prawo w górę
		for p: Vector2i in [Vector2i(10, 2), Vector2i(10, 1), Vector2i(11, 0)]:
			PixelCanvas.px(img, p.x, p.y, Palette.LIMESTONE[0])
	# palenisko: krąg z kamieni, w środku żar
	var hearth := Rect2i(2, 9, 5, 4)
	PixelCanvas.rect(img, hearth, Palette.LIMESTONE[0])
	PixelCanvas.rect(img, hearth.grow(-1), Palette.ACCENT)
	PixelCanvas.px(img, hearth.position.x + 2, hearth.position.y + 1, Palette.THATCH[1])
	PixelCanvas.px(img, hearth.position.x + 1, hearth.position.y + 2, Palette.SHADOW)
	# kowadło: ciemna stal na pieńku
	PixelCanvas.rect(img, Rect2i(8, 11, 4, 1), Palette.SHADOW)
	PixelCanvas.px(img, 12, 11, Palette.STONE[0])
	PixelCanvas.rect(img, Rect2i(9, 12, 2, 1), Palette.WOOD[1])
	if level >= 4:
		# stojak z bronią przy prawej krawędzi: drzewca halabard z ostrzami i miecz
		for i in 2:
			var x := w - 3 + i
			PixelCanvas.rect(img, Rect2i(x, 6, 1, 7), Palette.WOOD[1])
			PixelCanvas.px(img, x, 5, Palette.LIMESTONE[3])
		PixelCanvas.rect(img, Rect2i(w - 4, 12, 3, 1), Palette.WOOD[0])
		PixelCanvas.rect(img, Rect2i(w - 5, 8, 1, 4), Palette.LIMESTONE[2])
		PixelCanvas.px(img, w - 5, 12, Palette.WOOD[0])
	if level == 5:
		PixelCanvas.pennant(img, Vector2i(2, 1), Palette.AGE_III_ACCENT)


## Płatnerz (2×2, #464): klepisko ze stojakiem, na którym wisi kolczuga (plecionka z wapienia), i ławą z małym
## kowadłem. Poziomy: 1 stojak z kolczugą i ława, 2 kamienny warsztat z prawej pod dachem z ciemnego drewna,
## 3 komin z dymem, 4 drugi stojak ze zbroją płytową i hełmem, 5 dach z dachówki i proporzec epoki III.
static func _draw_armorer(img: Image, level: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	# klepisko przed warsztatem
	for y in range(7, h - 1):
		for x in range(1, w - 1):
			PixelCanvas.px(img, x, y, PixelCanvas.dither(x, y, Palette.EARTH[1], Palette.EARTH[0]))
	if level >= 2:
		var shop := Rect2i(w - 11, 1, 10, 7)
		for y in range(shop.position.y, shop.end.y):
			for x in range(shop.position.x, shop.end.x):
				PixelCanvas.px(img, x, y, _ashlar(x, y, 467))
		var ramp: Array[Color] = [Palette.WOOD[0], Palette.WOOD[1], Palette.WOOD[2]]
		PixelCanvas.roof_gable(img, shop, true, Palette.ROOF_TILE_RED if level == 5 else ramp, Palette.WOOD[0], 469)
	if level >= 3:
		PixelCanvas.chimney(img, Vector2i(w - 4, 2))
		# dym znad komina: rzadkie szare piksele w lewo w górę
		for p: Vector2i in [Vector2i(w - 5, 1), Vector2i(w - 6, 0)]:
			PixelCanvas.px(img, p.x, p.y, Palette.LIMESTONE[0])
	# stojak z kolczugą: drewniany słup, głowica i plecionka z dwóch odcieni wapienia z rękawami
	PixelCanvas.rect(img, Rect2i(3, 7, 1, 7), Palette.WOOD[1])
	PixelCanvas.px(img, 3, 6, Palette.WOOD[2])
	for y in range(8, 12):
		for x in range(1, 6):
			if (x == 1 or x == 5) and y > 9:
				continue
			PixelCanvas.px(img, x, y, PixelCanvas.dither(x, y, Palette.LIMESTONE[1], Palette.LIMESTONE[2]))
	# ława z małym kowadłem i młotkiem
	PixelCanvas.rect(img, Rect2i(7, 12, 5, 1), Palette.WOOD[1])
	PixelCanvas.px(img, 7, 13, Palette.WOOD[0])
	PixelCanvas.px(img, 11, 13, Palette.WOOD[0])
	PixelCanvas.rect(img, Rect2i(8, 11, 2, 1), Palette.SHADOW)
	PixelCanvas.px(img, 11, 11, Palette.WOOD[2])
	if level >= 4:
		# drugi stojak: zbroja płytowa (jasny napierśnik z cieniem) i hełm
		var x0 := w - 4
		PixelCanvas.rect(img, Rect2i(x0 + 1, 12, 1, 2), Palette.WOOD[1])
		PixelCanvas.rect(img, Rect2i(x0, 7, 3, 2), Palette.LIMESTONE[2])
		PixelCanvas.px(img, x0 + 1, 8, Palette.SHADOW)
		PixelCanvas.rect(img, Rect2i(x0 - 1, 9, 5, 3), Palette.LIMESTONE[3])
		PixelCanvas.rect(img, Rect2i(x0 + 2, 9, 2, 3), Palette.LIMESTONE[1])
	if level == 5:
		PixelCanvas.pennant(img, Vector2i(w - 10, 1), Palette.AGE_III_ACCENT)


## Warsztat kuszniczy (2×2, #465): klepisko z ławą, na której leży kusza (drewniane łoże, stalowe łuczysko
## z wapienia i cięciwa ze strzechy), i szpula cięciwy. Poziomy: 1 ława z kuszą i szpula, 2 kamienny warsztat
## z lewej pod dachem z ciemnego drewna, 3 beczka z bełtami, 4 tarcza strzelecka na słupku i druga kusza
## na ścianie, 5 dach z dachówki i proporzec epoki III.
static func _draw_crossbow_workshop(img: Image, level: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	# klepisko przed warsztatem
	for y in range(7, h - 1):
		for x in range(1, w - 1):
			PixelCanvas.px(img, x, y, PixelCanvas.dither(x, y, Palette.EARTH[0], Palette.EARTH[1]))
	if level >= 2:
		var shop := Rect2i(1, 1, 11, 7)
		for y in range(shop.position.y, shop.end.y):
			for x in range(shop.position.x, shop.end.x):
				PixelCanvas.px(img, x, y, _ashlar(x, y, 571))
		var ramp: Array[Color] = [Palette.WOOD[0], Palette.WOOD[1], Palette.WOOD[2]]
		PixelCanvas.roof_gable(img, shop, true, Palette.ROOF_TILE_RED if level == 5 else ramp, Palette.WOOD[0], 573)
		# drzwi z ciemnego drewna
		PixelCanvas.rect(img, Rect2i(5, 5, 2, 3), Palette.WOOD[0])
	# ława z kuszą: łoże wzdłuż ławy, łuczysko w poprzek na przodzie, cięciwa za nim
	PixelCanvas.rect(img, Rect2i(3, 12, 8, 1), Palette.WOOD[1])
	PixelCanvas.px(img, 3, 13, Palette.WOOD[0])
	PixelCanvas.px(img, 10, 13, Palette.WOOD[0])
	PixelCanvas.rect(img, Rect2i(4, 10, 5, 1), Palette.WOOD[2])
	PixelCanvas.rect(img, Rect2i(8, 8, 1, 5), Palette.LIMESTONE[3])
	PixelCanvas.rect(img, Rect2i(7, 9, 1, 3), Palette.THATCH[1])
	PixelCanvas.px(img, 4, 11, Palette.WOOD[0])
	# szpula cięciwy przy ławie
	PixelCanvas.rect(img, Rect2i(1, 9, 2, 2), Palette.THATCH[2])
	PixelCanvas.px(img, 1, 9, Palette.WOOD[0])
	if level >= 3:
		# beczka z bełtami: drewniana klepka z obręczą, w środku jasne lotki
		var barrel := Rect2i(w - 4, 9, 3, 4)
		PixelCanvas.rect(img, barrel, Palette.WOOD[1])
		PixelCanvas.rect(img, Rect2i(barrel.position.x, barrel.position.y + 2, barrel.size.x, 1), Palette.SHADOW)
		for x in range(barrel.position.x, barrel.end.x):
			PixelCanvas.px(img, x, barrel.position.y - 1, Palette.LIMESTONE[2] if x % 2 == 0 else Palette.WOOD[2])
	if level >= 4:
		# tarcza strzelecka na słupku: koła z wapienia i akcentu epoki III
		PixelCanvas.rect(img, Rect2i(w - 2, 3, 1, 4), Palette.WOOD[1])
		PixelCanvas.rect(img, Rect2i(w - 3, 1, 3, 3), Palette.LIMESTONE[3])
		PixelCanvas.px(img, w - 2, 2, Palette.AGE_III_ACCENT)
		# druga kusza zawieszona na ścianie warsztatu
		PixelCanvas.rect(img, Rect2i(2, 4, 3, 1), Palette.WOOD[2])
		PixelCanvas.px(img, 2, 3, Palette.LIMESTONE[0])
		PixelCanvas.px(img, 2, 5, Palette.LIMESTONE[0])
	if level == 5:
		PixelCanvas.pennant(img, Vector2i(9, 1), Palette.AGE_III_ACCENT)
