class_name HouseKit
extends RefCounted
## Prymitywy budynków epoki I w rzucie z góry (#667, ADR 0067): dachy z fakturą strzechy, gontu albo desek,
## pas fasady 2 px z drzwiami i świecącymi oknami, szczyt domu nad drzwiami, kamienny komin, podwórze z ubitej
## ziemi i małe rekwizyty z map znaków. Kolory tylko z rampy budynków (Palette.BUILDING) i akcentów epoki.
## Światło pada z lewej góry: połacie od północy i zachodu są jasne, od południa i wschodu ciemne.
## Funkcje nie trzymają stanu; rysują raz do Image, a BuildingTextures trzyma wynik w cache.
@warning_ignore_start("integer_division")

## Kształt dachu: dwuspadowy z kalenicą wschód–zachód albo północ–południe, czterospadowy (Dwór)
## i jednospadowy z kalenicą od strony muru (przybudówka, dobudówka).
enum Roof { GABLE_EW, GABLE_NS, HIP, MONO_N, MONO_S, MONO_W, MONO_E }
## Faktura połaci: strzecha (smugi w dół połaci), gont (rzędy z przesuniętymi stykami), deski (szwy w dół połaci),
## dachówka (rzędy 2 px z rowkami co 2 px, epoka III) i łupek (rzędy 3 px z przesuniętymi stykami, epoka IV).
enum Tex { THATCH, SHINGLE, BOARD, TILE, SLATE }


## Dach w prostokącie `r` w rampie 4 tonów (ciemny → jasny). Kalenica jest najjaśniejsza, najniższy rząd
## to cień okapu nad fasadą. `flip`: rysunek zostanie odbity w poziomie (przybudówka przy murze z prawej),
## więc jasna strona wschód–zachód jest od razu zamieniona. `ridge`: kolor belki kalenicy dachu jednospadowego.
static func roof(img: Image, r: Rect2i, shape: int, ramp: Array[Color], tex: int, flip: bool = false,
		tex_seed: int = 0, ridge: Color = Palette.TIMBER[1]) -> void:
	var w := r.size.x
	var h := r.size.y
	for j in h:
		for i in w:
			var x := r.position.x + i
			var y := r.position.y + j
			var col := _roof_pixel(i, j, w, h, shape, ramp, tex, flip, tex_seed, x, y, ridge)
			PixelCanvas.px(img, x, y, col)


static func _roof_pixel(i: int, j: int, w: int, h: int, shape: int, ramp: Array[Color], tex: int, flip: bool,
		tex_seed: int, x: int, y: int, ridge: Color) -> Color:
	var base := 2
	var slope_ns := true  # połać opada na północ albo południe (smugi i szwy pionowe)
	match shape:
		Roof.GABLE_EW:
			var mid := (h - 1) / 2
			if j == mid:
				return ramp[3]
			base = 2 if j < mid else 1
		Roof.GABLE_NS:
			var mid := (w - 1) / 2
			if i == mid:
				return ramp[3]
			var west := i < mid
			base = 2 if west != flip else 1
			slope_ns = false
		Roof.HIP:
			var horizontal := w >= h
			var d_side := mini(j, h - 1 - j) if horizontal else mini(i, w - 1 - i)
			var d_end := mini(i, w - 1 - i) if horizontal else mini(j, h - 1 - j)
			var mid := ((h if horizontal else w) - 1) / 2
			var a := j if horizontal else i
			if a == mid and d_end > d_side:
				return ramp[3]
			var north := j < h / 2
			var west := (i < w / 2) != flip
			if d_end == d_side:
				# narożnik: jasny między połaciami w świetle, ciemny przy połaciach w cieniu
				return ramp[3] if north and west else ramp[0]
			var end_face := d_end < d_side
			if end_face == horizontal:
				# połać zachodnia albo wschodnia
				base = 2 if west else 1
				slope_ns = false
			else:
				base = 3 if north else 1
		_:
			var high := _mono_high(shape)
			var horizontal := high.y != 0
			var across := h if horizontal else w
			var a := j if horizontal else i
			if high == Vector2i.DOWN or high == Vector2i.RIGHT:
				a = across - 1 - a
			if a == 0:
				return ridge
			# połać patrzy od kalenicy: na zachód albo północ jest jasna
			var lit := high == Vector2i.DOWN or high == Vector2i.RIGHT
			if not horizontal:
				lit = lit != flip
			base = 2 if lit else 1
			if a >= across / 2 + 1:
				base -= 1
			slope_ns = horizontal
	if j == h - 1:
		return ramp[0]  # cień okapu nad fasadą
	return ramp[_texture(base, i, j, x, y, tex, slope_ns, tex_seed)]


## Strona kalenicy dachu jednospadowego.
static func _mono_high(shape: int) -> Vector2i:
	match shape:
		Roof.MONO_N:
			return Vector2i.UP
		Roof.MONO_S:
			return Vector2i.DOWN
		Roof.MONO_W:
			return Vector2i.LEFT
	return Vector2i.RIGHT


## Indeks tonu w rampie po nałożeniu faktury na ton połaci `base`. Faktura biegnie w dół połaci
## (`slope_ns`: połać opada na północ albo południe), skupiska mają co najmniej 2 px.
static func _texture(base: int, i: int, j: int, x: int, y: int, tex: int, slope_ns: bool, tex_seed: int) -> int:
	var along := x if slope_ns else y  # współrzędna wzdłuż kalenicy
	var down := j if slope_ns else i  # współrzędna w dół połaci
	match tex:
		Tex.THATCH:
			var v := PixelCanvas.hash2(along, 0, tex_seed) % 5
			if v == 0:
				return mini(base + 1, 3)
			if v == 1:
				return maxi(base - 1, 0)
		Tex.SHINGLE:
			var row := down >> 1
			if down % 2 == 1 or (along + (row % 2) * 2) % 4 == 0:
				return maxi(base - 1, 0)
		Tex.BOARD:
			if along % 3 == 0:
				return maxi(base - 1, 0)
		Tex.TILE:
			if down % 2 == 1 or ((along >> 1) % 2 == 1 and down % 4 < 2):
				return maxi(base - 1, 0)
		Tex.SLATE:
			var row := down / 3
			if down % 3 == 2 or (along + row * 2) % 5 == 0:
				return maxi(base - 1, 0)
	return base


## Pas fasady 2 px pod okapem od (x, y) szerokości `w`: górny rząd w cieniu okapu (`wall[0]`), dolny ściana
## (`wall[1]`), drzwi 2×2 i okna 1×2 świecące ogniem (Palette.WINDOW_GLOW). `doors` i `windows`: przesunięcia od x.
static func facade(img: Image, x: int, y: int, w: int, doors: Array[int], windows: Array[int], wall: Array[Color]) -> void:
	PixelCanvas.rect(img, Rect2i(x, y, w, 1), wall[0])
	PixelCanvas.rect(img, Rect2i(x, y + 1, w, 1), wall[1])
	for d in doors:
		PixelCanvas.rect(img, Rect2i(x + d, y, 2, 2), Palette.TIMBER[0])
	for wd in windows:
		PixelCanvas.px(img, x + wd, y, Palette.WINDOW_GLOW[2])
		PixelCanvas.px(img, x + wd, y + 1, Palette.WINDOW_GLOW[1])


## Ściana domu: belka w cieniu okapu i tynk.
static func house_wall() -> Array[Color]:
	return [Palette.TIMBER[1], Palette.PLASTER[0]]


## Ściana z desek (wojsko, stajnia, wieża).
static func board_wall() -> Array[Color]:
	return [Palette.TIMBER[0], Palette.TIMBER[2]]


## Szczyt domu nad drzwiami (trójkąt wysokości `height` nad okapem `eave_y`, wierzchołek 2 px nad drzwiami
## w kolumnach cx i cx + 1): obrys po skosach, jasna deska szczytowa z lewej, ciemna z prawej, tynk w środku
## i belka nad drzwiami w najniższym rzędzie.
static func gable_front(img: Image, cx: int, eave_y: int, height: int) -> void:
	for r in height:
		var y := eave_y - height + r
		PixelCanvas.px(img, cx - r - 1, y, Palette.BUILDING_OUTLINE)
		PixelCanvas.px(img, cx + r + 2, y, Palette.BUILDING_OUTLINE)
		for x in range(cx - r, cx + r + 2):
			var col: Color = Palette.PLASTER[1]
			if x == cx - r:
				col = Palette.TIMBER[3]
			elif x == cx + r + 1:
				col = Palette.TIMBER[2]
			elif r == height - 1 and (x == cx or x == cx + 1):
				col = Palette.TIMBER[1]
			PixelCanvas.px(img, x, y, col)


## Kamienny komin 2×2 z góry: jasny róg od lewej góry i ciemny wylot.
static func chimney(img: Image, at: Vector2i) -> void:
	PixelCanvas.rect(img, Rect2i(at, Vector2i(2, 2)), Palette.MASONRY[2])
	PixelCanvas.px(img, at.x, at.y, Palette.MASONRY[3])
	PixelCanvas.px(img, at.x + 1, at.y + 1, Palette.BUILDING_OUTLINE)


## Palenisko z góry: kamienny krąg w `r` z żarem w środku (smolarnia, kuźnia).
static func hearth(img: Image, r: Rect2i) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var ex := x == r.position.x or x == r.end.x - 1
			var ey := y == r.position.y or y == r.end.y - 1
			if ex and ey:
				continue
			var col: Color = Palette.MASONRY[1]
			if ex or ey:
				col = Palette.MASONRY[2] if x == r.position.x or y == r.position.y else Palette.MASONRY[0]
			else:
				col = Palette.WINDOW_GLOW[2] if (x - r.position.x) + (y - r.position.y) <= 2 else Palette.WINDOW_GLOW[1]
			PixelCanvas.px(img, x, y, col)


## Podwórze z ubitej ziemi w `r`: plamy 2×2 w 3 tonach, brzeg poszarpany blokami 2×2 z hash2, więc
## skupiska mają co najmniej 2 px. Rysuje się na osobnej warstwie pod cieniem (BuildingTextures.ground).
static func yard(img: Image, r: Rect2i, tex_seed: int) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var bx := x >> 1
			var by := y >> 1
			var edge := x - r.position.x < 2 or r.end.x - x <= 2 or y - r.position.y < 2 or r.end.y - y <= 2
			if edge and PixelCanvas.hash2(bx, by, tex_seed) % 3 == 0:
				continue
			var v := PixelCanvas.hash2(bx, by, tex_seed + 1) % 9
			var col: Color = Palette.YARD[1]
			if v == 0:
				col = Palette.YARD[0]
			elif v == 1:
				col = Palette.YARD[2]
			PixelCanvas.px(img, x, y, col)


## Mała mapa znaków (rekwizyt) od lewego górnego rogu `at`; kropka to piksel pusty. Legenda w _ink.
## `accent`: kolor znaku „A” (proporce, tarcze; zwykle Palette.ACCENT). `alt`: rampa 4 tonów dla znaków 5–8
## (kamień albo dach epoki, #667, ADR 0071).
static func stamp(img: Image, at: Vector2i, rows: Array[String], accent: Color = Palette.ACCENT,
		alt: Array[Color] = Palette.MASONRY) -> void:
	for j in rows.size():
		var row := rows[j]
		for i in row.length():
			var ch := row[i]
			if ch == ".":
				continue
			var col := accent if ch == "A" else _ink(ch)
			if ch >= "5" and ch <= "8":
				col = alt[ch.unicode_at(0) - "5".unicode_at(0)]
			PixelCanvas.px(img, at.x + i, at.y + j, col)


## Cios kamienia z rampy 4 tonów `ramp` (#667, ADR 0071): rzędy 2 px na zakładkę z ciemniejszą spoiną co 4 px,
## rzadki jaśniejszy kamień z hash2 w blokach 2×1. Kolor stały dla położenia.
static func ashlar(x: int, y: int, ramp: Array[Color], tex_seed: int) -> Color:
	if (x + (y >> 1) * 2) % 4 == 0:
		return ramp[1]
	if PixelCanvas.hash2(x >> 1, y, tex_seed) % 6 == 0:
		return ramp[3]
	return ramp[2]


## Blok z ciosów w `r`: jasny brzeg od północy i zachodu, ciemny od południa i wschodu, w środku ciosy.
static func stone_block(img: Image, r: Rect2i, ramp: Array[Color], tex_seed: int) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var col := ashlar(x, y, ramp, tex_seed)
			if x == r.end.x - 1 or y == r.end.y - 1:
				col = ramp[0]
			elif x == r.position.x or y == r.position.y:
				col = ramp[3]
			PixelCanvas.px(img, x, y, col)


## Ściana z ciosów od frontu (`rows` rzędów pod okapem od (x, y), szerokość `w`): górny rząd w cieniu okapu,
## niżej ciosy z rampy `ramp`, a najniższy rząd to cokół w cieniu.
static func stone_front(img: Image, x: int, y: int, w: int, rows: int, ramp: Array[Color], tex_seed: int) -> void:
	for j in rows:
		for i in w:
			var col := ashlar(x + i, y + j, ramp, tex_seed)
			if j == 0:
				col = ramp[0]
			elif j == rows - 1 and rows > 2:
				col = ramp[1]
			PixelCanvas.px(img, x + i, y + j, col)


## Legenda map znaków: O obrys, a–d drewno, 1–4 strzecha, s–v gont, k–n kamień, p q tynk, h j skóra
## (jasna, ciemna), g G r światło i żar, w W woda, A akcent.
static func _ink(ch: String) -> Color:
	match ch:
		"O":
			return Palette.BUILDING_OUTLINE
		"a":
			return Palette.TIMBER[0]
		"b":
			return Palette.TIMBER[1]
		"c":
			return Palette.TIMBER[2]
		"d":
			return Palette.TIMBER[3]
		"1":
			return Palette.ROOF_THATCH[0]
		"2":
			return Palette.ROOF_THATCH[1]
		"3":
			return Palette.ROOF_THATCH[2]
		"4":
			return Palette.ROOF_THATCH[3]
		"s":
			return Palette.ROOF_SHINGLE[0]
		"t":
			return Palette.ROOF_SHINGLE[1]
		"u":
			return Palette.ROOF_SHINGLE[2]
		"v":
			return Palette.ROOF_SHINGLE[3]
		"k":
			return Palette.MASONRY[0]
		"l":
			return Palette.MASONRY[1]
		"m":
			return Palette.MASONRY[2]
		"n":
			return Palette.MASONRY[3]
		"p":
			return Palette.PLASTER[0]
		"q":
			return Palette.PLASTER[1]
		"h":
			return Palette.HIDE[1]
		"j":
			return Palette.HIDE[0]
		"g":
			return Palette.WINDOW_GLOW[2]
		"G":
			return Palette.WINDOW_GLOW[1]
		"r":
			return Palette.WINDOW_GLOW[0]
		"w":
			return Palette.WATER[2]
		"W":
			return Palette.WATER[1]
	return Palette.ACCENT
