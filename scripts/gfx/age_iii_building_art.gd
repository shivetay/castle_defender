class_name AgeIiiBuildingArt
extends RefCounted
## Kamienne budowle epoki III (#103, ADR 0026) w rzucie z góry, w stylu budynków z #667 (ADR 0067, ADR 0071): światło
## z lewej góry, chłodny obrys budynków, kamień i dach z mroczniejszych ramp epoki (Palette.BUILDING_AGES: wapień
## i ciemna dachówka w epoce III, chłodny kamień i łupek w epoce IV), faktura z PixelCanvas.hash2. Od poziomu 11 rysują
## się tu: Wał (kamienna okładzina), Mur kurtynowy (Palisada), Brama z broną, Baszta czworoboczna (Wieża), Donżon
## (Wieża grodowa) i Fosa sucha z kamiennym dnem.
## Tu rysują się też wytwórcy epoki III (#462): Węglarz z mielerzem i Kopalnia rudy ze sztolnią, Kuźnia z paleniskiem
## i kowadłem (#463), Płatnerz ze zbroją na stojaku (#464), Warsztat kuszniczy z kuszami (#465) oraz Zielarnia z grządkami
## ziół i opatrunkami na sznurze (#470) oraz Szpital (#642); stoją na podwórzu z ubitej ziemi (BuildingArt.has_yard). Fosa wodna (#446) i Baszta okrągła (#444) stoją od poziomu 11 i rysują się tu
## na każdym poziomie.
## Rysunek dostaje poziom w epoce (1–5, czyli narastająco 11–15) i epokę materiału `age` (2 epoka III, 3 epoka IV:
## w epoce IV te same budowle mają rysunek III.5 w chłodnym kamieniu pod łupkiem). Stany zniszczeń dokłada
## BuildingArt._apply_state; wyrwę w murach rysuje sam odcinek (jak w epoce I).
@warning_ignore_start("integer_division")

const CELL := BuildingArt.CELL
## Grubość kamiennego odcinka (Wał i Mur kurtynowy) w pikselach: mur jest tak gruby jak wał.
const WALL_T := 4
const KINDS: Array[int] = [BuildingTypes.Kind.RAMPART, BuildingTypes.Kind.PALISADE, BuildingTypes.Kind.GATE,
		BuildingTypes.Kind.TOWER, BuildingTypes.Kind.KEEP, BuildingTypes.Kind.DRY_MOAT]


## Wytwórcy epoki III (#462–#465, #470): Węglarz, Kopalnia rudy, Kuźnia, Płatnerz, Warsztat kuszniczy i Zielarnia,
## a z nimi Szpital (#642). Stoją tylko od poziomu 11, więc rysują się tu na każdym
## poziomie (poziom w epoce 1–5).
const PRODUCER_KINDS: Array[int] = [BuildingTypes.Kind.CHARCOAL_BURNER, BuildingTypes.Kind.ORE_MINE,
		BuildingTypes.Kind.FORGE, BuildingTypes.Kind.ARMORER, BuildingTypes.Kind.CROSSBOW_WORKSHOP,
		BuildingTypes.Kind.HERBALIST, BuildingTypes.Kind.HOSPITAL]


## Czy rodzaj `kind` na poziomie `level` (narastająco) rysuje się tutaj, z własnym rysunkiem na każdy poziom.
static func draws(kind: int, level: int) -> bool:
	return (Ages.of_level(level) >= 2 and KINDS.has(kind)) \
			or (level >= 1 and (PRODUCER_KINDS.has(kind) or kind == BuildingTypes.Kind.WATER_MOAT
					or kind == BuildingTypes.Kind.ROUND_TOWER))


static func draw(img: Image, kind: int, level: int, mask: int, vertical: bool, state: int, age: int = 2) -> void:
	var a := clampi(age, 2, 3)
	match kind:
		BuildingTypes.Kind.RAMPART:
			_draw_rampart(img, level, mask, state, a)
		BuildingTypes.Kind.PALISADE:
			_draw_curtain_wall(img, level, mask, state, a)
		BuildingTypes.Kind.GATE:
			_draw_gate(img, level, vertical, a)
		BuildingTypes.Kind.TOWER:
			_draw_tower(img, level, a)
		BuildingTypes.Kind.ROUND_TOWER:
			_draw_round_tower(img, level, a)
		BuildingTypes.Kind.KEEP:
			_draw_keep(img, level, a)
		BuildingTypes.Kind.DRY_MOAT:
			_draw_moat(img, level, a)
		BuildingTypes.Kind.WATER_MOAT:
			_draw_water_moat(img, level, mask, a)
		BuildingTypes.Kind.CHARCOAL_BURNER:
			_draw_charcoal_burner(img, level, a)
		BuildingTypes.Kind.ORE_MINE:
			_draw_ore_mine(img, level, a)
		BuildingTypes.Kind.FORGE:
			_draw_forge(img, level, a)
		BuildingTypes.Kind.ARMORER:
			_draw_armorer(img, level, a)
		BuildingTypes.Kind.CROSSBOW_WORKSHOP:
			_draw_crossbow_workshop(img, level, a)
		BuildingTypes.Kind.HERBALIST:
			_draw_herbalist(img, level, a)
		BuildingTypes.Kind.HOSPITAL:
			_draw_hospital(img, level, a)


## Wyrwa w kamiennym odcinku: połowa pikseli bloku znika, reszta to ciemne kamienie.
static func _breach_pixel(img: Image, x: int, y: int, stone: Array[Color]) -> void:
	if (x + y) % 2 == 0:
		img.set_pixel(x, y, Color(Palette.SHADOW, 0.0))
	else:
		img.set_pixel(x, y, stone[0])


## Lico odcinka od południa: piksel pod linią (z ramionami sąsiadów) to ciosy w cieniu, piksel niżej cokół.
## Zwraca true, gdy piksel należał do lica.
static func _wall_face(img: Image, f: PackedByteArray, mask: int, x: int, y: int, stone: Array[Color], rows: int) -> bool:
	if BuildingArt._on_line(f, mask, WALL_T, x, y - 1):
		PixelCanvas.px(img, x, y, stone[1] if (x + (y >> 1)) % 3 != 0 else stone[0])
		return true
	if rows >= 2 and BuildingArt._on_line(f, mask, WALL_T, x, y - 2):
		PixelCanvas.px(img, x, y, stone[0] if x % 2 == 0 else Palette.BUILDING_OUTLINE)
		return true
	return false


## Wał z kamienną okładziną: lica z kamienia epoki, na koronie darń z rampy podłoża, od południa 1 px lica okładziny.
## Poziomy: 1 okładzina i darń, 2 kamienna ścieżka na koronie, 3 rów wokół, 4 jasne zęby blanków od strony światła,
## 5 strzelnice w licu od strony cienia.
static func _draw_rampart(img: Image, level: int, mask: int, state: int, age: int) -> void:
	var kind := BuildingTypes.Kind.RAMPART
	var stone := BuildingArt.age_stone(age)
	var f := BuildingArt.wall_shape(mask, WALL_T)
	for y in CELL:
		for x in CELL:
			if BuildingArt._on(f, x, y):
				continue
			if _wall_face(img, f, mask, x, y, stone, 1):
				continue
			if level >= 3 and (BuildingArt._on_line(f, mask, WALL_T, x, y + 1) or BuildingArt._on_line(f, mask, WALL_T, x - 1, y)
					or BuildingArt._on_line(f, mask, WALL_T, x + 1, y) or BuildingArt._on_line(f, mask, WALL_T, x, y - 2)):
				PixelCanvas.px(img, x, y, Palette.TERRAIN_PATH[0])
	for y in CELL:
		for x in CELL:
			if not BuildingArt._on(f, x, y):
				continue
			var e := BuildingArt._edge(f, mask, WALL_T, x, y)
			var col: Color
			if e < 0:
				col = stone[3] if level >= 4 and (x + y) % 2 == 0 else stone[2]
			elif e > 0:
				col = Palette.BUILDING_OUTLINE if level >= 5 and (x + y) % 3 == 0 else stone[0]
			else:
				col = MvpBuildingArt._clump(Palette.TERRAIN_GRASS, 4, x, y, 421, 4)
				if level >= 2 and (x + y) % 2 == 0:
					col = stone[1]  # ścieżka z płyt
			PixelCanvas.px(img, x, y, col)
			if state == BuildingTypes.State.BREACHED and BuildingArt._breached(kind, x, y):
				_breach_pixel(img, x, y, stone)


## Mur kurtynowy (Palisada od poziomu 11): gruby mur z ciosów, jasne lico od północy i zachodu, a pod odcinkiem
## odsłoniętym od południa 2 px lica muru (fasada z ciosów). Poziomy: 1 mur z ciosów, 2 ganek z desek na koronie,
## 3 blanki (szczeliny) od strony światła, 4 kamienny cokół u stóp muru, 5 ganek pod dachem epoki.
static func _draw_curtain_wall(img: Image, level: int, mask: int, state: int, age: int) -> void:
	var kind := BuildingTypes.Kind.PALISADE
	var stone := BuildingArt.age_stone(age)
	var roof := BuildingArt.age_roof(age)
	var f := BuildingArt.wall_shape(mask, WALL_T)
	for y in CELL:
		for x in CELL:
			if BuildingArt._on(f, x, y):
				continue
			if _wall_face(img, f, mask, x, y, stone, 2):
				continue
			if level >= 4 and (BuildingArt._on_line(f, mask, WALL_T, x, y + 1) or BuildingArt._on_line(f, mask, WALL_T, x - 1, y)
					or BuildingArt._on_line(f, mask, WALL_T, x + 1, y)):
				PixelCanvas.px(img, x, y, stone[0] if (x >> 1) % 2 == 0 else stone[1])  # cokół
	for y in CELL:
		for x in CELL:
			if not BuildingArt._on(f, x, y):
				continue
			var e := BuildingArt._edge(f, mask, WALL_T, x, y)
			var col: Color
			if e < 0:
				col = stone[3]
				if level >= 3 and (x + y) % 2 == 1:
					col = Palette.BUILDING_OUTLINE  # szczelina między blankami
			elif e > 0:
				col = stone[0]
			else:
				col = HouseKit.ashlar(x, y, stone, 311)
				if level >= 5:
					col = roof[2] if (x + y) % 2 == 0 else roof[1]
				elif level >= 2:
					col = Palette.TIMBER[3] if (x + y) % 2 == 0 else Palette.TIMBER[2]
			PixelCanvas.px(img, x, y, col)
			if state == BuildingTypes.State.BREACHED and BuildingArt._breached(kind, x, y):
				_breach_pixel(img, x, y, stone)


## Blok z ciosów kamienia epoki we współrzędnych bramy (wzdłuż, w poprzek), dla bramy pionowej z zamienionymi osiami.
static func _gate_block(img: Image, vertical: bool, a: int, b: int, la: int, lb: int, stone: Array[Color], tex_seed: int) -> void:
	HouseKit.stone_block(img, BuildingArt._gate_rect(vertical, a, b, la, lb), stone, tex_seed)


## Brama z broną (3×1, Brama od poziomu 11): dwie kamienne wieżyczki bramne i przejazd z drewnianymi wrotami
## w grubości muru. Poziomy: 1 wieżyczki i wrota, 2 żelazna brona w przejeździe, 3 most zwodzony z desek
## przed bramą, 4 dachy epoki na wieżyczkach, 5 proporce epoki na wieżyczkach.
## Brama pozioma ma lico od południa (ADR 0067): czoła wieżyczek z ciosów i wrota (od poziomu 2 brona) w rzędach
## BuildingArt.GATE_FACE_B..+1, most zwodzony leży w ostatnim rzędzie. Pionowa ma lico na czole południowej wieżyczki.
static func _draw_gate(img: Image, level: int, vertical: bool, age: int) -> void:
	var stone := BuildingArt.age_stone(age)
	var length := 3 * CELL
	var tower := 6
	var face := not vertical
	var fb := BuildingArt.GATE_FACE_B
	# przejazd z góry: nadproże (jasne), wrota, cień pod licem muru
	var top_b0 := 1 if face else 2
	for a in range(tower, length - tower):
		BuildingArt._gate_px(img, vertical, a, top_b0, stone[3])
		BuildingArt._gate_px(img, vertical, a, top_b0 + 3, stone[0])
		for b in range(top_b0 + 1, top_b0 + 3):
			var col: Color = Palette.TIMBER[2] if b == top_b0 + 1 else Palette.TIMBER[1]
			if a == length / 2 or a == length / 2 - 1:
				col = Palette.BUILDING_OUTLINE if a == length / 2 else Palette.TIMBER[0]
			BuildingArt._gate_px(img, vertical, a, b, col)
	if level >= 2:
		# brona: żelazna krata w poprzek przejazdu, tuż za licem muru
		for a in range(tower, length - tower):
			BuildingArt._gate_px(img, vertical, a, top_b0, Palette.BUILDING_OUTLINE if a % 2 == 0 else Palette.MASONRY[1])
	if face:
		# lico przejazdu: wrota z desek w pionie albo opuszczona brona
		for b in range(fb, fb + 2):
			for a in range(tower, length - tower):
				var col: Color = Palette.TIMBER[2] if a % 2 == 0 else Palette.TIMBER[1]
				if a == length / 2:
					col = Palette.BUILDING_OUTLINE
				if level >= 2:
					col = Palette.BUILDING_OUTLINE if a % 2 == 0 or b == fb + 1 else Palette.MASONRY[1]
				PixelCanvas.px(img, a, b, col)
	if level >= 3:
		# most zwodzony: deski przed bramą i łańcuchy przy wieżyczkach
		var bridge_b0 := fb + 2 if face else 6
		for a in range(tower, length - tower):
			for b in range(bridge_b0, CELL):
				BuildingArt._gate_px(img, vertical, a, b, Palette.TIMBER[3] if a % 2 == 0 else Palette.TIMBER[2])
		BuildingArt._gate_px(img, vertical, tower, bridge_b0 if face else 6, Palette.MASONRY[1])
		BuildingArt._gate_px(img, vertical, length - tower - 1, bridge_b0 if face else 6, Palette.MASONRY[1])
	for a0: int in [0, length - tower]:
		if face:
			_gate_block(img, vertical, a0, 0, tower, fb, stone, 313 + a0)
			HouseKit.stone_front(img, a0, fb, tower, 2, stone, 314 + a0)
			PixelCanvas.rect(img, Rect2i(a0 + tower / 2 - (0 if a0 == 0 else 1), fb, 1, 2), Palette.BUILDING_OUTLINE)  # strzelnica
		else:
			_gate_block(img, vertical, a0, 1, tower, CELL - 2, stone, 313 + a0)
		if level >= 4:
			var roof := BuildingArt._gate_rect(vertical, a0 + 1, 0 if face else 2, tower - 2, fb if face else CELL - 4)
			HouseKit.roof(img, roof, HouseKit.Roof.HIP, BuildingArt.age_roof(age), BuildingArt.age_roof_tex(age), false, 315 + a0)
		if level >= 5:
			var r := BuildingArt._gate_rect(vertical, a0 + 2, 0, 2, 1)
			PixelCanvas.rect(img, r, BuildingArt.age_flag(age))
	if not face:
		# lico bramy pionowej: czoło południowej wieżyczki
		HouseKit.stone_front(img, 1, length - 2, CELL - 2, 2, stone, 316)


## Baszta czworoboczna (2×2, Wieża od poziomu 11): kamienna wieża na planie kwadratu z licem ze strzelnicą od południa.
## Poziomy: 1 mury i płyty posadzki, 2 pomost z desek dla strzelców, 3 blanki na koronie, 4 dach namiotowy epoki,
## 5 szerszy dach z proporcem epoki. Stoi w linii muru, więc obrys rysuje sama (jak wieża epoki I).
static func _draw_tower(img: Image, level: int, age: int) -> void:
	var stone := BuildingArt.age_stone(age)
	var w := img.get_width()
	var body := Rect2i(1, 1, w - 2, w - 5)
	HouseKit.stone_block(img, body, stone, 317)
	var deck_r := body.grow(-2)
	for y in range(deck_r.position.y, deck_r.end.y):
		for x in range(deck_r.position.x, deck_r.end.x):
			PixelCanvas.px(img, x, y, MvpBuildingArt._clump(stone, 1, x, y, 318, 4))
	if level >= 2:
		PixelCanvas.deck(img, deck_r.grow(-1), true, Palette.TIMBER, 319)
	if level >= 3:
		for i in range(2, w - 2, 2):
			for p: Vector2i in [Vector2i(i, 1), Vector2i(1, i - 1), Vector2i(w - 2, i - 1)]:
				if p.y < body.end.y - 1:
					PixelCanvas.px(img, p.x, p.y, Palette.BUILDING_OUTLINE)
	if level >= 4:
		var inset := 3 if level == 4 else 2
		HouseKit.roof(img, Rect2i(inset, inset, w - 2 * inset, body.end.y - inset), HouseKit.Roof.HIP,
				BuildingArt.age_roof(age), BuildingArt.age_roof_tex(age), false, 320)
	HouseKit.stone_front(img, 2, body.end.y, w - 4, 2, stone, 321)
	PixelCanvas.rect(img, Rect2i(w / 2 - 1, body.end.y, 1, 2), Palette.BUILDING_OUTLINE)  # strzelnica
	if level == 5:
		PixelCanvas.pennant(img, Vector2i(w / 2, w / 2 - 3), BuildingArt.age_flag(age))
	BuildingArt._outline_and_light(img)


## Baszta okrągła (#444, 2×2, od poziomu 11): niska, szeroka baszta z ciosów na planie koła, z pomostem w środku.
## Obwód jasny od lewej góry, ciemny od prawego dołu. Rysuje się jak walec: korona spłaszczona w pionie, a pod nią
## lico z ciosów od południa ze strzelnicą (_round_front). Poziomy: 1 okrągły trzon i kamienny pomost, 2 pomost z desek,
## 3 blanki na obwodzie, 4 stożkowy dach epoki, 5 szerszy dach i proporzec epoki. Obrys rysuje sama.
static func _draw_round_tower(img: Image, level: int, age: int) -> void:
	var stone := BuildingArt.age_stone(age)
	var roof_ramp := BuildingArt.age_roof(age)
	var w := img.get_width()
	var outer := (w - 2) * (w - 2)
	var rim := (w - 6) * (w - 6)
	var deck := (w - 8) * (w - 8)
	var roof := (w - 8) * (w - 8) if level == 4 else (w - 6) * (w - 6)
	for y in w:
		for x in w:
			var dx := 2 * x + 1 - w
			var dy := round_dy(y, w)
			var d := dx * dx + dy * dy
			if d > outer:
				_round_front(img, x, y, w, outer, stone, level >= 4, 349)
				continue
			var col := HouseKit.ashlar(x, y, stone, 347)
			if d > rim:
				col = stone[2] if dx + dy < 0 else stone[0]
				if level >= 3 and (x + y) % 2 == 0:
					col = Palette.BUILDING_OUTLINE  # szczelina między blankami
			elif d <= deck:
				col = MvpBuildingArt._clump(stone, 1, x, y, 348, 4)
				if level >= 2:
					col = Palette.TIMBER[3] if (y >> 1) % 2 == 0 else Palette.TIMBER[2]
			if level >= 4 and d <= roof:
				# stożek: jasna połać od lewej góry, ciemna od prawego dołu, rzędy co drugi piksel
				col = roof_ramp[2] if dx + dy < 0 else roof_ramp[1]
				if (x + y) % 4 == 0:
					col = roof_ramp[0]
				if absi(dx) <= 1 and absi(dy) <= 1:
					col = roof_ramp[3]
			PixelCanvas.px(img, x, y, col)
	if level == 5:
		PixelCanvas.pennant(img, Vector2i(w / 2, w / 2 - 3), BuildingArt.age_flag(age))
	BuildingArt._outline_and_light(img)


## Rzędy lica walcowej baszty pod koroną (ADR 0067): korona to elipsa spłaszczona w pionie (rzędy 1..w-4), a pod jej
## dolnym obwodem stoi lico z ciosów wysokie na ROUND_FRONT px.
const ROUND_FRONT := 2


## Odległość w pionie od środka korony walcowej baszty w podwojonych pikselach, rozciągnięta 7/6, żeby korona
## o promieniu baszty mieściła się w rzędach 1..w-4, a pod nią zostało miejsce na lico.
static func round_dy(y: int, w: int) -> int:
	return (2 * y + 1 - (w - 2)) * 7 / 6


## Piksel lica walcowej baszty w (x, y) poza koroną o promieniu `outer`: ciosy pod dolnym obwodem korony, jaśniejsze
## od zachodu i ciemne od wschodu, w najwyższym rzędzie cień okapu (gdy baszta ma dach), w środku strzelnica.
static func _round_front(img: Image, x: int, y: int, w: int, outer: int, stone: Array[Color], roofed: bool,
		tex_seed: int) -> void:
	var dx := 2 * x + 1 - w
	if round_dy(y, w) <= 0:
		return
	for k in range(1, ROUND_FRONT + 1):
		var dy := round_dy(y - k, w)
		if dy > 0 and dx * dx + dy * dy <= outer:
			# walec w cieniu: jaśniej od zachodu, ciemno od wschodu, spoiny co 4 px w dolnym rzędzie
			var col: Color = stone[1]
			if dx < -w / 2:
				col = stone[2]
			elif dx > w / 3:
				col = stone[0]
			elif k == ROUND_FRONT and (x + PixelCanvas.hash2(x / 4, y, tex_seed) % 2) % 4 == 0:
				col = stone[0]
			if k == 1 and roofed:
				col = stone[0]
			if absi(dx) <= 1:
				col = Palette.BUILDING_OUTLINE  # strzelnica
			PixelCanvas.px(img, x, y, col)
			return


## Donżon (2×2, Wieża grodowa od poziomu 11): najwyższa wieża z ciosów, cel każdego ataku, z licem i drzwiami od
## południa. Poziomy: 1 trzon z ciosów, 2 uskok muru (jaśniejszy pierścień), 3 blanki na koronie, 4 dach namiotowy
## epoki, 5 wyższy dach, proporzec i sztandar epoki.
static func _draw_keep(img: Image, level: int, age: int) -> void:
	var stone := BuildingArt.age_stone(age)
	var w := img.get_width()
	var outer := Rect2i(1, 1, w - 2, w - 4)
	for y in range(outer.position.y, outer.end.y):
		for x in range(outer.position.x, outer.end.x):
			var corner := (x == outer.position.x or x == outer.end.x - 1) and (y == outer.position.y or y == outer.end.y - 1)
			if corner:
				continue
			var col := HouseKit.ashlar(x, y, stone, 331)
			if x + y < outer.position.x + outer.position.y + 3:
				col = stone[3]
			elif x + y > outer.end.x + outer.end.y - 5:
				col = stone[0]
			PixelCanvas.px(img, x, y, col)
	HouseKit.stone_front(img, 2, outer.end.y, w - 4, 2, stone, 333)
	PixelCanvas.rect(img, Rect2i(w / 2 - 1, outer.end.y, 2, 2), Palette.TIMBER[0])  # drzwi
	if level >= 2:
		BuildingArt._ring(img, Rect2i(3, 3, w - 6, w - 8), stone[1], stone[2])
	if level >= 3:
		for i in range(2, w - 2, 2):
			for p: Vector2i in [Vector2i(i, 1), Vector2i(1, i - 1)]:
				if p.y < outer.end.y - 1:
					PixelCanvas.px(img, p.x, p.y, Palette.BUILDING_OUTLINE)
	if level >= 4:
		var rs := 8 if level == 4 else 10
		var o := (w - rs) / 2
		HouseKit.roof(img, Rect2i(o, o - 1, rs, rs), HouseKit.Roof.HIP, BuildingArt.age_roof(age),
				BuildingArt.age_roof_tex(age), false, 335)
	if level == 5:
		PixelCanvas.pennant(img, Vector2i(w / 2, w / 2 - 3), BuildingArt.age_flag(age))
		PixelCanvas.rect(img, Rect2i(2, w / 2 - 1, 1, 3), BuildingArt.age_flag(age))


## Fosa sucha z kamiennym dnem (1×1): rów przez całą kratkę, więc sąsiednie odcinki łączą się w każdym kierunku.
## Poziomy: 1 dno z ciemnej ziemi z kamieniami, 2 rzędy płyt w dnie, 3–5 coraz więcej okutych pali (2, 4, 6).
static func _draw_moat(img: Image, level: int, age: int) -> void:
	var stone := BuildingArt.age_stone(age)
	var w := img.get_width()
	for y in w:
		for x in w:
			var col := MvpBuildingArt._clump(Palette.TERRAIN_PATH, 1, x, y, 337, 4)
			if PixelCanvas.hash2(x >> 1, y >> 1, 338) % 5 == 0:
				col = stone[0]
			if level >= 2 and y % 4 == 1 and ((x >> 1) + y / 4) % 3 != 0:
				col = stone[1]
			PixelCanvas.px(img, x, y, col)
	var stakes: Array[Vector2i] = [Vector2i(2, 2), Vector2i(5, 5), Vector2i(5, 2), Vector2i(2, 6),
			Vector2i(0, 4), Vector2i(7, 3)]
	var n := 0 if level < 3 else (level - 2) * 2
	for i in n:
		var s := stakes[i]
		PixelCanvas.px(img, s.x, s.y, Palette.MASONRY[3])  # okuty szpic
		PixelCanvas.px(img, s.x, s.y + 1, Palette.TIMBER[0])


## Fosa wodna (#446): ciemna woda z rampy podłoża, a od strony bez sąsiedniej fosy (bit maski `mask` nie ustawiony)
## skarpa grubości 2 px. Poziomy: 1 ziemna skarpa, 2 skarpa z ciosów, 3 refleksy na wodzie, 4 jasna korona skarpy,
## 5 zatopione pale przy brzegu.
static func _draw_water_moat(img: Image, level: int, mask: int, age: int) -> void:
	for y in CELL:
		for x in CELL:
			var col: Color = Palette.TERRAIN_WATER[1] if ((x >> 1) + (y >> 1)) % 3 != 0 else Palette.TERRAIN_WATER[0]
			if level >= 3 and (x + 3 * (y >> 1)) % 7 == 2:
				col = Palette.TERRAIN_WATER[3]
			PixelCanvas.px(img, x, y, col)
	if level >= 5:
		for c: Vector2i in [Vector2i(2, 2), Vector2i(5, 2), Vector2i(2, 5), Vector2i(5, 5)]:
			PixelCanvas.px(img, c.x, c.y, Palette.TIMBER[0])
	var sides: Array[int] = [BuildingTypes.N, BuildingTypes.E, BuildingTypes.S, BuildingTypes.W]
	for bit: int in sides:
		if mask & bit:
			continue
		for i in CELL:
			for depth in 2:
				var c := _bank_cell(bit, i, depth)
				PixelCanvas.px(img, c.x, c.y, _bank_color(level, c.x, c.y, depth, age))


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


## Kolor skarpy fosy wodnej: ubita ziemia na poziomie 1, od poziomu 2 ciosy kamienia epoki (spoina co 3 px),
## od poziomu 4 jasna korona przy krawędzi kratki.
static func _bank_color(level: int, x: int, y: int, depth: int, age: int) -> Color:
	var stone := BuildingArt.age_stone(age)
	if level < 2:
		return Palette.YARD[1] if depth == 0 else Palette.YARD[0]
	if level >= 4 and depth == 0:
		return stone[3]
	if (x + y) % 3 == 0:
		return stone[1]
	return stone[2] if depth == 0 else stone[0]


# --- Wytwórcy epoki III ------------------------------------------------------------------------

## Warsztat wytwórcy (#667, ADR 0071): dach epoki (dachówka, w epoce IV łupek) nad korpusem `body`, pod nim lico
## z ciosów kamienia epoki z drzwiami i świecącym oknem; od poziomu 3 kamienny komin. Zwraca prostokąt korpusu.
static func _shop(img: Image, body: Rect2i, level: int, age: int, roof_shape: int, tex_seed: int) -> Rect2i:
	var stone := BuildingArt.age_stone(age)
	HouseKit.roof(img, body, roof_shape, BuildingArt.age_roof(age), BuildingArt.age_roof_tex(age), false, tex_seed)
	var fx := body.position.x + 1
	var fw := body.size.x - 2
	HouseKit.stone_front(img, fx, body.end.y, fw, 2, stone, tex_seed + 1)
	var door := fw / 2 - 1
	PixelCanvas.rect(img, Rect2i(fx + door, body.end.y, 2, 2), Palette.TIMBER[0])
	PixelCanvas.px(img, fx + 1, body.end.y + 1, Palette.WINDOW_GLOW[1])
	PixelCanvas.px(img, fx + 1, body.end.y, Palette.WINDOW_GLOW[2])
	if level >= 2 and fw >= 7:
		PixelCanvas.px(img, fx + fw - 2, body.end.y + 1, Palette.WINDOW_GLOW[1])
		PixelCanvas.px(img, fx + fw - 2, body.end.y, Palette.WINDOW_GLOW[2])
	return body


## Mielerz: kopiec z ziemi o promieniu `r` wokół `at`, okopcony od południowego wschodu, z żarzącym się czopem
## na szczycie.
static func _clamp(img: Image, at: Vector2i, r: int) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var d := x * x + y * y
			if d > r * r + r / 2:
				continue
			var col: Color = Palette.TERRAIN_PATH[2] if x + y < -1 else Palette.TERRAIN_PATH[1]
			if x + y > r - 1:
				col = Palette.TERRAIN_PATH[0]
			if PixelCanvas.hash2((at.x + x) >> 1, (at.y + y) >> 1, 347) % 5 == 0:
				col = Palette.BUILDING_OUTLINE  # okopcone darnie
			PixelCanvas.px(img, at.x + x, at.y + y, col)
	HouseKit.stamp(img, at - Vector2i(1, 1), ["rG", "Gr"] as Array[String])


## Dym znad mielerza albo komina: kłęby 2 px w szarości kamienia budynków, coraz jaśniejsze w górę.
static func _smoke(img: Image, at: Vector2i, n: int) -> void:
	for i in n:
		var p := at + Vector2i(i % 2, -2 * i)
		PixelCanvas.rect(img, Rect2i(p, Vector2i(2, 1)), Palette.MASONRY[1 + mini(i, 2)])


## Stos szczap: `n` polan z ciemnego drewna od `at` w prawo, z jasnym czołem.
static func _logs(img: Image, at: Vector2i, n: int) -> void:
	for i in n:
		HouseKit.stamp(img, at + Vector2i(0, i * 2), ["ccc4", "bbbc"] as Array[String])


## Węglarz (2×2, #462): mielerz z dymem, w którym drewno tli się na węgiel drzewny, szopa i stos drewna, na podwórzu.
## Poziomy: 1 mielerz i stos szczap, 2 szopa z desek pod dachem epoki, 3 większy mielerz i więcej dymu, 4 drugi,
## mały mielerz, 5 kosze z węglem przy szopie i proporzec epoki.
static func _draw_charcoal_burner(img: Image, level: int, age: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	if level >= 2:
		var shed := Rect2i(1, 1, 7, 5)
		HouseKit.roof(img, shed, HouseKit.Roof.GABLE_EW, BuildingArt.age_roof(age), BuildingArt.age_roof_tex(age), false, 349)
		HouseKit.facade(img, 2, shed.end.y, 5, [1] as Array[int], [] as Array[int], HouseKit.board_wall())
	var big := 5 if level >= 3 else 4
	_clamp(img, Vector2i(w - 6, h - 6), big)
	_smoke(img, Vector2i(w - 6, h - 9 - big + 4), 3 if level >= 3 else 2)
	if level >= 4:
		_clamp(img, Vector2i(4, h - 4), 2)
	_logs(img, Vector2i(1, 8) if level >= 4 else Vector2i(1, h - 6), 2 if level >= 4 else 3)
	if level == 5:
		HouseKit.stamp(img, Vector2i(9, 2), [".bb.", "bOOb", ".bb."] as Array[String])  # kosz z węglem
		PixelCanvas.pennant(img, Vector2i(2, 0), BuildingArt.age_flag(age))


## Kopalnia rudy (2×2, #462): wychodnia skały ze sztolnią w obudowie z belek, na podwórzu. Poziomy: 1 skała i wejście
## sztolni, 2 hałda rudy przy wejściu, 3 tory z podkładami ze sztolni w dół, 4 wózek z rudą na torach, 5 kołowrót pod
## dachem epoki i proporzec epoki.
static func _draw_ore_mine(img: Image, level: int, age: int) -> void:
	var stone := BuildingArt.age_stone(age)
	# skała wzgórza o ton ciemniejsza niż ciosy muru, żeby nie świeciła na trawie
	var rock: Array[Color] = [stone[0], stone[0], stone[1], stone[2]]
	var w := img.get_width()
	var h := img.get_height()
	for y in range(1, 8):
		for x in range(1, w - 1):
			if y == 1 and (x < 3 or x > w - 4):
				continue
			var col := HouseKit.ashlar(x, y, rock, 353)
			if x + y < 5:
				col = stone[2]
			elif y >= 6:
				col = Palette.BUILDING_OUTLINE if y == 7 else stone[0]  # lico skały od południa
			PixelCanvas.px(img, x, y, col)
	var door := Rect2i(w / 2 - 2, 4, 4, 4)
	PixelCanvas.rect(img, door, Palette.BUILDING_OUTLINE)
	PixelCanvas.frame(img, door.grow(1), Palette.TIMBER[1])
	PixelCanvas.rect(img, Rect2i(door.position.x - 1, door.position.y - 1, door.size.x + 2, 1), Palette.TIMBER[3])
	if level >= 2:
		# hałda rudy: rdzawe grudy w skupiskach 2 px
		HouseKit.stamp(img, Vector2i(w - 6, h - 6), [".hj.", "hjjh", "jjhj"] as Array[String])
	if level >= 3:
		for y in range(door.end.y + 1, h - 1):
			if y % 2 == 0:
				PixelCanvas.rect(img, Rect2i(door.position.x - 1, y, door.size.x + 2, 1), Palette.TIMBER[1])
			PixelCanvas.px(img, door.position.x, y, Palette.MASONRY[2])
			PixelCanvas.px(img, door.end.x - 1, y, Palette.MASONRY[2])
	if level >= 4:
		# wózek z rudą: skrzynia z desek, ruda na wierzchu, koła po bokach
		HouseKit.stamp(img, Vector2i(door.position.x - 1, h - 6), ["O....O", "dhjhjc", "cbbbbb", "O....O"] as Array[String])
	if level == 5:
		HouseKit.roof(img, Rect2i(1, 9, 5, 5), HouseKit.Roof.HIP, BuildingArt.age_roof(age), BuildingArt.age_roof_tex(age), false, 355)
		PixelCanvas.pennant(img, Vector2i(2, 8), BuildingArt.age_flag(age))


## Kowadło z góry na pieńku (5×3): ciemna stal z jasnym rogiem, pod nim pieniek.
static func _anvil(img: Image, at: Vector2i) -> void:
	HouseKit.stamp(img, at, ["Olllm", ".OOl.", ".cbb."] as Array[String])


## Kuźnia (2×2, #463): kamienna kuźnia pod dachem epoki, przed nią na podwórzu palenisko z żarem i kowadło.
## Poziomy: 1 palenisko i kowadło pod wiatą, 2 kamienna kuźnia, 3 komin z dymem, 4 stojak z halabardami i mieczem,
## 5 druga, większa kuźnia z proporcem epoki.
static func _draw_forge(img: Image, level: int, age: int) -> void:
	var w := img.get_width()
	if level >= 2:
		var body := _shop(img, Rect2i(1, 1, 10 if level < 5 else 12, 5), level, age, HouseKit.Roof.GABLE_EW, 361)
		if level >= 3:
			HouseKit.chimney(img, Vector2i(body.end.x - 3, body.position.y + 1))
			_smoke(img, Vector2i(body.end.x - 2, body.position.y - 1), 1)
	else:
		HouseKit.roof(img, Rect2i(1, 1, 9, 5), HouseKit.Roof.GABLE_EW, Palette.TIMBER, HouseKit.Tex.BOARD, false, 362)
		for x: int in [2, 8]:
			PixelCanvas.px(img, x, 6, Palette.TIMBER[0])
	HouseKit.hearth(img, Rect2i(1, 9, 5, 5))
	_anvil(img, Vector2i(7, 11))
	if level >= 4:
		# stojak z bronią przy prawej krawędzi: drzewca halabard z ostrzami i miecz
		HouseKit.stamp(img, Vector2i(w - 4, 7), ["n.n", "c.c", "cmc", "cmc", "cmc", "aaa"] as Array[String])
	if level == 5:
		PixelCanvas.pennant(img, Vector2i(2, 0), BuildingArt.age_flag(age))


## Płatnerz (2×2, #464): kamienny warsztat pod dachem epoki, przed nim na podwórzu zbroja na stojaku i ława z małym
## kowadłem. Poziomy: 1 stojak ze zbroją i ława, 2 warsztat, 3 komin z dymem, 4 drugi stojak z hełmem i tarczą,
## 5 dłuższy warsztat z proporcem epoki.
static func _draw_armorer(img: Image, level: int, age: int) -> void:
	var w := img.get_width()
	if level >= 2:
		var width := 10 if level < 5 else 13
		var body := _shop(img, Rect2i(w - 1 - width, 1, width, 5), level, age, HouseKit.Roof.GABLE_EW, 469)
		if level >= 3:
			HouseKit.chimney(img, Vector2i(body.end.x - 3, body.position.y + 1))
			_smoke(img, Vector2i(body.end.x - 2, body.position.y - 1), 1)
	# zbroja na stojaku: hełm, napierśnik z jasnym barkiem, nagolenice, słup ze stopą
	HouseKit.stamp(img, Vector2i(1, 8), [".mn.", "mnnl", "nmml", ".ml.", ".b.b", "aaaa"] as Array[String])
	# ława z małym kowadłem i młotkiem
	HouseKit.stamp(img, Vector2i(6, 11), [".OOc.", "dcccb", "a...a"] as Array[String])
	if level >= 4:
		HouseKit.stamp(img, Vector2i(w - 5, 8), [".nm.", "nmml", ".ll.", "..b.", "aaaa"] as Array[String])
		HouseKit.stamp(img, Vector2i(w - 5, 13), ["dAc"] as Array[String], BuildingArt.age_flag(age))
	if level == 5:
		PixelCanvas.pennant(img, Vector2i(w - 12, 0), BuildingArt.age_flag(age))


## Kusza z góry (5×3): łoże z drewna wzdłuż, stalowe łuczysko w poprzek na przodzie i cięciwa.
static func _crossbow(img: Image, at: Vector2i) -> void:
	HouseKit.stamp(img, at, ["m....", "m3ddc", "m...."] as Array[String])


## Warsztat kuszniczy (#465, 2×2): kamienny warsztat pod dachem epoki, przed nim na podwórzu ława z kuszami i szpula
## cięciwy. Poziomy: 1 ława z kuszą i szpula, 2 warsztat, 3 beczka z bełtami, 4 tarcza strzelecka na słupku i trzecia
## kusza na stojaku, 5 dłuższy warsztat z proporcem epoki.
static func _draw_crossbow_workshop(img: Image, level: int, age: int) -> void:
	var w := img.get_width()
	if level >= 2:
		_shop(img, Rect2i(1, 1, 11 if level < 5 else 13, 5), level, age, HouseKit.Roof.GABLE_EW, 573)
	# ława z dwiema kuszami
	HouseKit.stamp(img, Vector2i(2, 9), ["ddddddd", "ccccccb", "a.....a"] as Array[String])
	_crossbow(img, Vector2i(2, 11))
	_crossbow(img, Vector2i(2, 7))
	HouseKit.stamp(img, Vector2i(9, 12), [".44", "434", "44."] as Array[String])  # szpula cięciwy
	if level >= 3:
		# beczka z bełtami: klepki z obręczą, w środku jasne lotki
		HouseKit.stamp(img, Vector2i(w - 4, 9), ["4d4", "bcb", "OOO", "bcb"] as Array[String])
	if level >= 4:
		HouseKit.stamp(img, Vector2i(w - 3, 1) if level < 5 else Vector2i(w - 3, 7), [".3.", "3A3", ".b."] as Array[String],
				BuildingArt.age_flag(age))
		_crossbow(img, Vector2i(8, 7))
	if level == 5:
		PixelCanvas.pennant(img, Vector2i(9, 0), BuildingArt.age_flag(age))


## Zielarnia (#470): chata zielarza pod dachem epoki, przed nią grządki ziół. Poziomy: 1 mała chata i grządka, 2 druga
## grządka, 3 większa chata z moździerzem przed drzwiami, 4 opatrunki schną na sznurze, 5 proporzec i pęki ziół pod dachem.
static func _draw_herbalist(img: Image, level: int, age: int) -> void:
	var w := img.get_width()
	var herbs: Array[Color] = [Palette.TERRAIN_GRASS[1], Palette.TERRAIN_GRASS[3], Palette.TERRAIN_GRASS[5], Palette.ACCENT]
	var body := Rect2i(1, 1, 9 if level < 3 else 13, 5)
	_shop(img, body, level, age, HouseKit.Roof.HIP, 587)
	var bed: Array[String] = ["6768676", "5657565", "aaaaaaa"]
	HouseKit.stamp(img, Vector2i(1, 12), bed, Palette.ACCENT, herbs)
	if level >= 2:
		HouseKit.stamp(img, Vector2i(w - 6, 12), ["67867", "56565", "aaaaa"] as Array[String], Palette.ACCENT, herbs)
	if level >= 3:
		HouseKit.stamp(img, Vector2i(1, 8), ["..d", "nmc", "lk."] as Array[String])  # kamienny moździerz z tłuczkiem
	if level >= 4:
		HouseKit.stamp(img, Vector2i(w - 8, 8), ["bcccccb", "bq.q.qb", "bp.q.pb"] as Array[String])  # opatrunki z lnu na sznurze
	if level == 5:
		for x: int in [3, 11]:
			HouseKit.stamp(img, Vector2i(x, 5), ["7", "6"] as Array[String], Palette.ACCENT, herbs)
		PixelCanvas.pennant(img, Vector2i(7, 0), BuildingArt.age_flag(age))


## Szpital (#642, ADR 0194): jedna hala pod dachem z białym krzyżem na zielonym polu (czerwony krzyż na bieli to znak
## chroniony). Poziomy: 1 hala, 2 płótno na sznurze, 3 stół z narzędziami i komin, 4 grządka ziół pod ścianą, 5 proporzec.
static func _draw_hospital(img: Image, level: int, age: int) -> void:
	_shop(img, Rect2i(1, 1, 14, 7), level, age, HouseKit.Roof.HIP, 611)
	MedicTentArt.cross(img, Vector2i(6, 2))
	if level >= 2:
		HouseKit.stamp(img, Vector2i(1, 12), ["bcccccb", "bq.q.qb", "bp.q.pb"] as Array[String])
	if level >= 3:
		HouseKit.stamp(img, Vector2i(10, 12), ["knnk", "qpqn", "kkkk"] as Array[String])
	if level >= 4:
		var herbs: Array[Color] = [Palette.TERRAIN_GRASS[1], Palette.TERRAIN_GRASS[3], Palette.TERRAIN_GRASS[5], Palette.ACCENT]
		HouseKit.stamp(img, Vector2i(2, 10), ["6768"] as Array[String], Palette.ACCENT, herbs)
	if level == 5:
		PixelCanvas.pennant(img, Vector2i(12, 1), BuildingArt.age_flag(age))
