class_name MvpBuildingArt
extends RefCounted
## Rysunki pozostałych budynków MVP (#35) w rzucie z góry, w stylu budynków epoki I z #667 (ADR 0067): mroczniejsze
## rampy budynków (Palette.BUILDING), trawa z rampy podłoża (Palette.TERRAIN_GRASS), żeby kopiec i pole nie odcinały
## się od nowej trawy, chłodny obrys (BuildingArt._outline_and_light) i światło z lewej góry. Faktura z
## PixelCanvas.hash2 w skupiskach co najmniej 2 px. Każdy budynek ma 5 poziomów o różnym wyglądzie; stany zniszczeń
## dokłada BuildingArt._apply_state. Studnia i Kamieniołom stoją na podwórzu z ubitej ziemi (BuildingArt.yard_image).
@warning_ignore_start("integer_division")


## Czy punkt (`x`, `y`) obrazu `w`×`w` leży w kole o promieniu `r` (w połówkach piksela) wokół środka.
static func _in_disc(x: int, y: int, w: int, r: int) -> bool:
	var dx := 2 * x + 1 - w
	var dy := 2 * y + 1 - w
	return dx * dx + dy * dy <= r * r


## Ton z rampy według bloku 2×2 z hash2: zwykle `base`, czasem stopień ciemniej albo jaśniej (bez szumu 1 px).
static func _clump(ramp: Array[Color], base: int, x: int, y: int, tex_seed: int, rare: int = 5) -> Color:
	var v := PixelCanvas.hash2(x >> 1, y >> 1, tex_seed) % rare
	if v == 0:
		return ramp[maxi(base - 1, 0)]
	if v == 1:
		return ramp[mini(base + 1, ramp.size() - 1)]
	return ramp[base]


## Fosa sucha (1×1): rów wykopany przez całą kratkę, więc sąsiednie odcinki tworzą ciągły rów w każdym kierunku.
## Dno z ciemnej ziemi ścieżek (Palette.TERRAIN_PATH) w plamach 2×2; poziomy: 1 sam rów, 2 grudy jaśniejszej ziemi,
## 3–5 coraz więcej zaostrzonych pali w dnie (2, 4, 6), każdy z cieniem od południowego wschodu.
static func draw_dry_moat(img: Image, level: int) -> void:
	var w := img.get_width()
	for y in w:
		for x in w:
			PixelCanvas.px(img, x, y, _clump(Palette.TERRAIN_PATH, 1, x, y, 211, 4))
	if level >= 2:
		for c: Vector2i in [Vector2i(1, 5), Vector2i(5, 1)]:
			HouseKit.stamp(img, c, ["dc"] as Array[String])
			PixelCanvas.rect(img, Rect2i(c, Vector2i(2, 1)), Palette.TERRAIN_PATH[3])
			PixelCanvas.px(img, c.x + 1, c.y + 1, Palette.TERRAIN_PATH[0])
	# pale: jasny, zaostrzony wierzch, ciemny trzon i cień na dnie
	var stakes: Array[Vector2i] = [Vector2i(2, 1), Vector2i(5, 4), Vector2i(6, 0), Vector2i(1, 5),
			Vector2i(4, 2), Vector2i(3, 5)]
	var n := 0 if level < 3 else (level - 2) * 2
	for i in n:
		var s := stakes[i]
		PixelCanvas.px(img, s.x, s.y, Palette.TIMBER[3])
		PixelCanvas.px(img, s.x, s.y + 1, Palette.TIMBER[1])
		PixelCanvas.px(img, s.x + 1, s.y + 1, Palette.BUILDING_OUTLINE)


## Kopiec (2×2): usypane wzgórze z trawiastymi zboczami z rampy podłoża, jasne od północnego zachodu, ciemne od
## południowego wschodu. Poziomy: 1 goła, ubita ziemia, 2 zbocza obrośnięte trawą, 3 częstokół wokół szczytu,
## 4 schody z bali od południa, 5 proporzec na szczycie.
static func draw_mound(img: Image, level: int) -> void:
	var w := img.get_width()
	var r := 13 if level == 1 else 15
	var grass := level >= 2
	for y in w:
		for x in w:
			if not _in_disc(x, y, w, r):
				continue
			var dx := 2 * x + 1 - w
			var dy := 2 * y + 1 - w
			var d := dx * dx + dy * dy
			var lit := -(dx + dy)  # dodatnie od północnego zachodu
			var col: Color
			if d <= 25:
				col = Palette.YARD[2] if lit >= 0 else Palette.YARD[1]  # ubity szczyt
			elif grass:
				var t := 3
				if lit > 10:
					t = 5 if d > 100 else 4
				elif lit < -10:
					t = 1 if d > 100 else 2
				col = _clump(Palette.TERRAIN_GRASS, t, x, y, 311, 6)
			else:
				var t := 1
				if lit > 8:
					t = 2
				elif lit < -8:
					t = 0
				col = _clump(Palette.YARD, t, x, y, 313, 6)
			PixelCanvas.px(img, x, y, col)
	if level >= 3:
		# częstokół: pierścień pali wokół szczytu, jasne szpice od północnego zachodu
		for y in w:
			for x in w:
				var dx := 2 * x + 1 - w
				var dy := 2 * y + 1 - w
				var d := dx * dx + dy * dy
				if d > 36 and d <= 72 and (x + y) % 2 == 0:
					PixelCanvas.px(img, x, y, Palette.TIMBER[3] if dx + dy < 0 else Palette.TIMBER[1])
				elif d > 72 and d <= 100 and (x + y) % 2 == 1 and dx + dy > 0:
					PixelCanvas.px(img, x, y, Palette.TIMBER[0])  # cień pali na zboczu
	if level >= 4:
		# schody z bali od południa: stopnie na przemian jasne i ciemne
		for y in range(11, 15):
			var step: Color = Palette.TIMBER[3] if y % 2 == 1 else Palette.TIMBER[2]
			PixelCanvas.rect(img, Rect2i(7, y, 2, 1), step)
			PixelCanvas.px(img, 9, y, Palette.TIMBER[0])
	if level == 5:
		PixelCanvas.pennant(img, Vector2i(7, 5), Palette.ACCENT)


## Rzędy upraw w `field`: bruzdy z ubitej ziemi podwórza (Palette.YARD), a w co `rows`-tym rzędzie kępy roślin
## w skupiskach 2 px z cieniem pod spodem; między kępami prześwituje ziemia. `crop`: rampa rośliny (cień, środek,
## jasny wierzch).
static func _field(img: Image, field: Rect2i, crop: Array[Color], rows: int, tex_seed: int) -> void:
	for y in range(field.position.y, field.end.y):
		for x in range(field.position.x, field.end.x):
			var row := (y - field.position.y) % rows
			var top := y - row
			var plant := PixelCanvas.hash2(x >> 1, top, tex_seed) % 5 != 0
			var col: Color = Palette.YARD[1] if row == rows - 1 else Palette.YARD[0]
			if row == 0 and plant:
				col = crop[2] if PixelCanvas.hash2(x >> 1, top, tex_seed + 1) % 3 == 0 else crop[1]
			elif row == 1 and plant:
				col = crop[0]  # cień kępy
			PixelCanvas.px(img, x, y, col)


## Snopek z góry 2×3: jasne kłosy na górze, powrósło w pasie.
static func _sheaf(img: Image, at: Vector2i) -> void:
	HouseKit.stamp(img, at, ["43", "bb", "32"] as Array[String])


## Pole i spichlerz (3×2, #340): pole zboża w rzędach i spichlerz pod strzechą w prawym górnym rogu, z fasadą
## z desek i wrotami od południa. Poziomy: 1 grządka z zielonym zbożem i mały spichlerz, 2 całe pole, 3 zboże
## dojrzewa (złote), 4 większy spichlerz na palach, 5 snopy na skraju pola.
static func draw_farm(img: Image, level: int) -> void:
	var size := img.get_size()
	var extra := size - Vector2i(16, 16)
	var field := Rect2i(1, 8, size.x - 2, size.y - 9) if level >= 2 else Rect2i(1, 9 + extra.y, 9, 6)
	var green: Array[Color] = [Palette.TERRAIN_GRASS[2], Palette.TERRAIN_GRASS[4], Palette.TERRAIN_GRASS[6]]
	var ripe: Array[Color] = [Palette.ROOF_THATCH[0], Palette.ROOF_THATCH[1], Palette.ROOF_THATCH[2]]
	_field(img, field, ripe if level >= 3 else green, 3, 223)
	# spichlerz: dach ze strzechy z kalenicą wschód–zachód, pod nim fasada z desek z wrotami
	var barn := Rect2i(8 + extra.x, 1, 7, 4) if level < 4 else Rect2i(6 + extra.x, 1, 9, 5)
	HouseKit.roof(img, barn, HouseKit.Roof.GABLE_EW, Palette.ROOF_THATCH, HouseKit.Tex.THATCH, false, 227)
	HouseKit.facade(img, barn.position.x + 1, barn.end.y, barn.size.x - 2, [1] as Array[int], [] as Array[int],
			HouseKit.board_wall())
	if level >= 4:
		# pale pod spichlerzem (chronią zboże przed wilgocią i myszami)
		for x: int in [barn.position.x + 1, barn.end.x - 2]:
			PixelCanvas.px(img, x, barn.end.y + 2, Palette.TIMBER[0])
		PixelCanvas.px(img, barn.end.x - 4, barn.end.y + 2, Palette.TIMBER[0])
	if level == 5:
		for sx: int in [2, 5, 8]:
			_sheaf(img, Vector2i(sx, 3))


## Studnia (2×2): cembrowina z kamienia wokół wody, z poziomem coraz porządniej, na podwórzu z ubitej ziemi.
## Poziomy: 1 ziemny wylot z wodą, 2 cembrowina z ciosów i kołowrót, 3 wiadro i koryto z wodą, 4 bruk dookoła,
## 5 daszek ze strzechy nad kołowrotem.
static func draw_well(img: Image, level: int) -> void:
	var w := img.get_width()
	if level >= 4:
		# bruk: płaskie kamienie 2×2 w pierścieniu wokół cembrowiny
		for y in range(1, w - 1):
			for x in range(1, w - 1):
				if not _in_disc(x, y, w, 15):
					continue
				var v := PixelCanvas.hash2(x >> 1, y >> 1, 233) % 4
				var col: Color = Palette.MASONRY[1] if v != 0 else Palette.MASONRY[0]
				if (x % 2 == 1 and y % 2 == 1) or v == 1:
					col = Palette.MASONRY[0]
				if (x + y) % 2 == 0 and x % 2 == 0 and v == 2:
					col = Palette.MASONRY[2]
				PixelCanvas.px(img, x, y, col)
	for y in w:
		for x in w:
			var dx := 2 * x + 1 - w
			var dy := 2 * y + 1 - w
			var d := dx * dx + dy * dy
			if d > 100:
				continue
			var col: Color
			if d <= 36:
				# woda w cieniu cembrowiny od północnego zachodu, refleks od południowego wschodu
				col = Palette.TERRAIN_WATER[0] if dx + dy < 0 else Palette.TERRAIN_WATER[1]
				if dx + dy >= 4 and d >= 16:
					col = Palette.TERRAIN_WATER[3]
			elif level == 1:
				col = Palette.YARD[2] if dx + dy > 0 else Palette.YARD[0]
			else:
				# ciosy cembrowiny: brzeg od południowego wschodu w świetle (patrzy w górę na północny zachód),
				# spoiny co 3 px po obwodzie
				col = Palette.MASONRY[2] if dx + dy < 0 else Palette.MASONRY[3]
				if d > 64:
					col = Palette.MASONRY[1] if dx + dy > 0 else Palette.MASONRY[2]
				if PixelCanvas.hash2(x >> 1, y >> 1, 239) % 4 == 0:
					col = Palette.MASONRY[1]
			PixelCanvas.px(img, x, y, col)
	if level >= 2:
		# kołowrót w poprzek wylotu na dwóch słupkach, z liną do wody
		HouseKit.stamp(img, Vector2i(3, 6), ["d..........", "bccccccccb", "a........a"] as Array[String])
		PixelCanvas.px(img, 7, 8, Palette.TIMBER[0])
	if level >= 3:
		HouseKit.stamp(img, Vector2i(9, 9), ["dc", "cb"] as Array[String])  # wiadro
		HouseKit.stamp(img, Vector2i(1, 12), ["dcccb", "cwwWb", "bbbba"] as Array[String])  # koryto
	if level == 5:
		HouseKit.roof(img, Rect2i(3, 3, 10, 5), HouseKit.Roof.GABLE_EW, Palette.ROOF_THATCH, HouseKit.Tex.THATCH, false, 241)
		for x: int in [3, 12]:
			PixelCanvas.px(img, x, 8, Palette.TIMBER[0])  # słupki daszku


## Kamieniołom (3×2, #340): wyrobisko z szarej skały schodzące tarasami w głąb, przy nim podwórze z ciosami gotowymi
## do wywózki. W wykopie światło pada odwrotnie niż na bryle: ściana od północy i zachodu jest w cieniu, od południa
## i wschodu w świetle. Poziomy: 1 płytkie wyrobisko, 2 drugi taras i stos ciosów, 3 żuraw z bali, 4 rampa z desek
## do wywózki, 5 drugi stos ciosów i proporzec na żurawiu. Obrócony Kamieniołom (2×3, #368): wyrobisko u góry,
## podwórze z ciosami pod nim, rampa w dolnym rogu wyrobiska.
static func draw_quarry(img: Image, level: int) -> void:
	var size := img.get_size()
	var extra := size - Vector2i(16, 16)
	var tall := size.y > size.x
	var pit_h := size.y - 10 if tall else size.y - 4
	var pit := Rect2i(1, 1, 14 + extra.x / 2, pit_h) if level >= 2 else Rect2i(2, 2, 10, 9)
	for y in range(pit.position.y, pit.end.y):
		for x in range(pit.position.x, pit.end.x):
			var nw := mini(x - pit.position.x, y - pit.position.y)
			var se := mini(pit.end.x - 1 - x, pit.end.y - 1 - y)
			var edge := mini(nw, se)
			var col: Color
			if edge == 0:
				col = Palette.MASONRY[1]  # krawędź wyrobiska
			elif edge <= 2:
				col = Palette.BUILDING_OUTLINE if nw <= se and edge == 1 else (Palette.MASONRY[0] if nw <= se else Palette.MASONRY[2])
			elif edge <= 4 and level >= 2:
				col = Palette.MASONRY[0] if nw <= se else Palette.MASONRY[1]
			else:
				col = _clump(Palette.MASONRY, 0, x, y, 251, 5)
			if edge > 0 and PixelCanvas.hash2(x >> 1, y, 253) % 11 == 0:
				col = Palette.BUILDING_OUTLINE  # szczelina w skale
			PixelCanvas.px(img, x, y, col)
	var yard := Vector2i(2, size.y - 6) if tall else Vector2i(pit.end.x + 2, size.y - 6)
	if level >= 2:
		_blocks(img, yard)
	if level >= 3:
		# żuraw: słup w rogu wyrobiska i wysięgnik nad nim, hak z liną
		HouseKit.stamp(img, Vector2i(pit.end.x - 2, 1), ["dc", "cb"] as Array[String])
		for i in 6:
			PixelCanvas.px(img, pit.end.x - 3 - i, 2 + i / 2, Palette.TIMBER[2])
		PixelCanvas.px(img, pit.end.x - 8, 5, Palette.TIMBER[0])
		PixelCanvas.px(img, pit.end.x - 8, 6, Palette.MASONRY[3])
	if level >= 4:
		var ramp := Vector2i(pit.end.x - 5, pit.end.y - 3) if tall else Vector2i(pit.end.x - 3, pit.end.y - 5)
		PixelCanvas.deck(img, Rect2i(ramp, Vector2i(5, 3)), true, Palette.TIMBER, 257)
	if level == 5:
		_blocks(img, Vector2i(size.x - 7, size.y - 6) if tall else Vector2i(size.x - 5, 2))
		PixelCanvas.pennant(img, Vector2i(pit.end.x - 2, 0), Palette.ACCENT)


## Stos ciosów: dwa bloki 3×2 z jasnym wierzchem i ciemnym bokiem, trzeci na wierzchu.
static func _blocks(img: Image, at: Vector2i) -> void:
	HouseKit.stamp(img, at, [".nnm.", "nmml.", "mmlml", "llkkk"] as Array[String])


## Wieża sygnałowa (2×2): wysoka czatownia z koszem ogniska sygnałowego, w ciemnych deskach wojska (#667).
## Poziomy: 1 pomost na czterech nogach z koszem ognia, 2 balustrada, 3 obudowa z bali z fasadą od południa,
## daszek namiotowy nad czatownią i ogień w rogu, 4 drugi kosz z ogniem, 5 proporzec.
static func draw_signal_tower(img: Image, level: int) -> void:
	var w := img.get_width()
	var fire := Vector2i(6, 5)
	if level <= 2:
		for c: Vector2i in [Vector2i(2, 2), Vector2i(w - 4, 2), Vector2i(2, w - 5), Vector2i(w - 4, w - 5)]:
			PixelCanvas.rect(img, Rect2i(c, Vector2i(2, 2)), Palette.TIMBER[0])
		var deck := Rect2i(3, 3, w - 6, w - 7)
		PixelCanvas.deck(img, deck, true, Palette.TIMBER, 263)
		if level == 2:
			PixelCanvas.frame(img, deck, Palette.TIMBER[1])
			for c: Vector2i in [deck.position, Vector2i(deck.end.x - 1, deck.position.y)]:
				PixelCanvas.px(img, c.x, c.y, Palette.TIMBER[3])
	else:
		# obudowa z bali: pierścień 1 px, w środku pomost, od południa fasada z desek z drabiną
		var body := Rect2i(1, 1, w - 2, w - 4)
		PixelCanvas.rect(img, body, Palette.TIMBER[1])
		PixelCanvas.rect(img, Rect2i(1, 1, w - 2, 1), Palette.TIMBER[3])
		PixelCanvas.rect(img, Rect2i(1, 1, 1, body.size.y), Palette.TIMBER[2])
		PixelCanvas.deck(img, body.grow(-1), true, Palette.TIMBER, 263)
		HouseKit.facade(img, 2, body.end.y, w - 4, [] as Array[int], [] as Array[int], HouseKit.board_wall())
		HouseKit.stamp(img, Vector2i(w / 2 - 1, body.end.y), ["dcd", "dcd"] as Array[String])
		HouseKit.roof(img, Rect2i(2, 2, 7, 7), HouseKit.Roof.HIP, Palette.TIMBER, HouseKit.Tex.BOARD, false, 265)
		fire = Vector2i(9, 8)
	_beacon(img, fire)
	if level >= 4:
		_beacon(img, Vector2i(9, 2))
	if level == 5:
		PixelCanvas.pennant(img, Vector2i(4, 1), Palette.ACCENT)


## Kosz z ogniem sygnałowym 3×3: żelazne obręcze w rogach, żar i jasny płomień w środku (Palette.WINDOW_GLOW).
static func _beacon(img: Image, at: Vector2i) -> void:
	HouseKit.stamp(img, at, ["OrO", "rgG", "OGO"] as Array[String])


## Targ (4×4, #408; #667, ADR 0071): otwarty plac w kształcie L. Trzy stragany stoją na trawie wzdłuż północnej
## i zachodniej krawędzi, pod markizami w przygaszonej czerwieni, ochrze i szarym błękicie (Palette.AWNING), z ladą
## z ciemnego drewna; w otwartym rogu na południowym wschodzie są skrzynie, beczki, kosze i słup z proporcem epoki
## (`accent`). Między straganami widać teren, więc każdy dostaje własny obrys i cień. Targ nie ma poziomów.
static func draw_market(img: Image, accent: Color = Palette.ACCENT) -> void:
	var stall := Vector2i(13, 11)
	_stall(img, Rect2i(Vector2i(1, 1), stall), 0)
	_stall(img, Rect2i(Vector2i(17, 1), stall), 1)
	_stall(img, Rect2i(Vector2i(1, 16), stall), 2)
	# kosze z towarem przed ladami
	_basket(img, Vector2i(18, 13), Palette.HIDE[1])
	_basket(img, Vector2i(25, 13), Palette.TERRAIN_GRASS[5])
	_basket(img, Vector2i(3, 28), Palette.ROOF_THATCH[3])
	_basket(img, Vector2i(9, 28), Palette.TERRAIN_WATER[4])
	# otwarty róg: beczki, skrzynie i słup z proporcem
	_barrel(img, Vector2i(17, 18))
	_barrel(img, Vector2i(20, 19))
	_crate(img, Vector2i(17, 24))
	_crate(img, Vector2i(21, 26))
	_basket(img, Vector2i(23, 22), Palette.ROOF_THATCH[2])
	PixelCanvas.rect(img, Rect2i(27, 19, 1, 9), Palette.TIMBER[1])
	PixelCanvas.px(img, 27, 27, Palette.TIMBER[0])
	PixelCanvas.pennant(img, Vector2i(27, 17), accent)


## Tablica (2×2, #707, ADR 0085) frontem na południe: deska ogłoszeń na dwóch słupkach pod daszkiem, z przypiętymi
## kartkami. Epoka zamku (`age`, 0–3) zmienia daszek (strzecha, gont, dachówka, łupek) i podstawę: w epoce I słupki
## wbite w ziemię, od epoki II kamienny cokół. Bez kolorów proporców (BuildingTextures.find_flags), więc nic nie łopocze.
static func draw_notice_board(img: Image, age: int = 0) -> void:
	var roofs: Array = [Palette.ROOF_THATCH, Palette.ROOF_SHINGLE, Palette.ROOF_TILE_DARK, Palette.ROOF_SLATE]
	var plinths: Array = [Palette.TIMBER, Palette.STONE_DARK, Palette.LIMESTONE_DARK, Palette.STONE_COLD]
	var a := clampi(age, 0, roofs.size() - 1)
	var roof: Array = roofs[a]
	var plinth: Array = plinths[a]
	# podstawa: kołki w ziemi albo kamienny cokół na całą szerokość
	if a == 0:
		for x: int in [2, 12]:
			PixelCanvas.rect(img, Rect2i(x, 14, 2, 1), Palette.TIMBER[0])
	else:
		PixelCanvas.rect(img, Rect2i(1, 13, 14, 2), plinth[1] as Color)
		PixelCanvas.rect(img, Rect2i(1, 13, 14, 1), plinth[2] as Color)
		for x in range(2, 14, 4):
			PixelCanvas.px(img, x, 14, plinth[0] as Color)
	# słupki
	for x: int in [2, 12]:
		PixelCanvas.rect(img, Rect2i(x, 3, 2, 11), Palette.TIMBER[1])
		PixelCanvas.rect(img, Rect2i(x, 3, 1, 11), Palette.TIMBER[2])
	# deska z poziomymi klepkami w ramie
	var board := Rect2i(1, 5, 14, 7)
	PixelCanvas.rect(img, board, Palette.TIMBER[2])
	for y in range(board.position.y + 2, board.end.y, 2):
		PixelCanvas.rect(img, Rect2i(board.position.x, y, board.size.x, 1), Palette.TIMBER[1])
	PixelCanvas.frame(img, board, Palette.TIMBER[0])
	# kartki z jasnego pergaminu, każda innej wielkości i wysokości; pinezki po przekątnej, żeby deska nie
	# wyglądała jak twarz (dwie pinezki w jednym rzędzie czytały się jak oczy)
	var notes: Array[Rect2i] = [Rect2i(3, 6, 4, 5), Rect2i(8, 7, 3, 3), Rect2i(12, 8, 2, 3)]
	var pins: Array[Vector2i] = [Vector2i(4, 6), Vector2i(9, 7), Vector2i(12, 8)]
	for i in notes.size():
		var n := notes[i]
		PixelCanvas.rect(img, n, Palette.ROOF_MANOR[3])
		PixelCanvas.rect(img, Rect2i(n.position.x, n.end.y - 1, n.size.x, 1), Palette.ROOF_MANOR[2])
		# linijki pisma co drugi wiersz
		for y in range(n.position.y + 2, n.end.y - 1, 2):
			PixelCanvas.rect(img, Rect2i(n.position.x + 1, y, maxi(1, n.size.x - 2), 1), Palette.ROOF_MANOR[1])
		PixelCanvas.px(img, pins[i].x, pins[i].y, Palette.AWNING[1] if i != 1 else Palette.AWNING[3])
	# daszek dwuspadowy w rzucie z ukosa: grzbiet jasny, okap ciemny, wysunięty poza słupki
	PixelCanvas.rect(img, Rect2i(0, 1, 16, 4), roof[1] as Color)
	PixelCanvas.rect(img, Rect2i(1, 0, 14, 1), roof[3] as Color)
	PixelCanvas.rect(img, Rect2i(0, 1, 16, 1), roof[2] as Color)
	PixelCanvas.rect(img, Rect2i(0, 4, 16, 1), roof[0] as Color)
	for x in range(1, 16, 3):
		PixelCanvas.px(img, x, 2 + x % 2, roof[0] as Color)


## Stragan w rzucie z ukosa, frontem na południe: markiza z zakładkami i falbaną w ząbki od dołu, dwa słupki, w głębi
## półka z towarem, z przodu lada z ciemnego drewna. `variant` wybiera markizę i towar: 0 czerwona z jabłkami i chlebem,
## 1 ochrowa ze skórami i zbożem, 2 szaroniebieska z rybami i dzbanami.
static func _stall(img: Image, r: Rect2i, variant: int) -> void:
	var x0 := r.position.x
	var y0 := r.position.y
	var w := r.size.x
	var dark := Palette.AWNING[variant * 2]
	var lit := Palette.AWNING[variant * 2 + 1]
	# markiza: pasy co 2 px (jasny i ciemny), zakładki co 4 px, falbana w ząbki od dołu, wierzch w świetle
	for y in 5:
		for x in w:
			var fold := x % 4 == 3
			if y == 4 and fold:
				continue  # wcięcie falbany
			var col: Color = lit if (x >> 1) % 2 == 0 else dark
			if y == 4 or fold:
				col = dark
			if y == 0 and not fold:
				col = lit
			PixelCanvas.px(img, x0 + x, y0 + y, col)
	# słupki pod markizą i ciemna głębia straganu z półką towaru
	PixelCanvas.rect(img, Rect2i(x0 + 2, y0 + 5, w - 4, 2), Palette.BUILDING_OUTLINE)
	for x: int in [1, w - 2]:
		PixelCanvas.rect(img, Rect2i(x0 + x, y0 + 5, 1, 6), Palette.TIMBER[1])
	var goods := _goods(variant)
	for k in range(0, w - 5, 2):
		PixelCanvas.px(img, x0 + 3 + k, y0 + 6, goods[(k / 2) % goods.size()])
	# lada: blat z towarem, deska frontu w cieniu
	PixelCanvas.rect(img, Rect2i(x0 + 1, y0 + 7, w - 2, 1), Palette.TIMBER[3])
	for k in range(0, w - 4, 3):
		PixelCanvas.rect(img, Rect2i(x0 + 2 + k, y0 + 7, 2, 1), goods[(k / 3 + 1) % goods.size()])
	PixelCanvas.rect(img, Rect2i(x0 + 1, y0 + 8, w - 2, 2), Palette.TIMBER[2])
	PixelCanvas.rect(img, Rect2i(x0 + 1, y0 + 9, w - 2, 1), Palette.TIMBER[1])


## Towar straganu: kolejne kolory na półce i na ladzie.
static func _goods(variant: int) -> Array[Color]:
	match variant:
		0:
			return [Palette.ACCENT, Palette.ROOF_THATCH[3], Palette.TERRAIN_GRASS[5]]
		1:
			return [Palette.HIDE[1], Palette.ROOF_THATCH[2], Palette.HIDE[0]]
	return [Palette.TERRAIN_WATER[4], Palette.PLASTER[1], Palette.MASONRY[2]]


## Kosz 3×2 na ziemi: towar na wierzchu, plecionka pod spodem.
static func _basket(img: Image, at: Vector2i, goods: Color) -> void:
	PixelCanvas.rect(img, Rect2i(at, Vector2i(3, 1)), goods)
	HouseKit.stamp(img, at + Vector2i(0, 1), ["cbc"] as Array[String])


## Beczka 2×3: klepki z obręczą pośrodku, jasny wierzch.
static func _barrel(img: Image, at: Vector2i) -> void:
	HouseKit.stamp(img, at, ["dc", "ab", "cb"] as Array[String])


## Skrzynia 4×3 z ciemnych desek: jasna krawędź od lewej góry, listwy w cieniu.
static func _crate(img: Image, at: Vector2i) -> void:
	HouseKit.stamp(img, at, ["dddc", "dbcb", "cbbb"] as Array[String])
