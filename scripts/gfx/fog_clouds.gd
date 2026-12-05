class_name FogClouds
extends RefCounted
## Mgła wojny jako chmury (#828): statyczna tekstura liczona raz przy otwarciu planu ataku, deterministycznie
## z seeda zamku. Kłęby (koła z przesunięciem i promieniem z hash2) stoją na stałej siatce mapy co PUFF_STEP pikseli;
## kłęby niżej na mapie nakładają się na wyższe, więc ich cienie układają się w łuski cumulusa. Obszar mgły zawsze jest kryty w całości, a kłęby
## przy brzegu wychodzą za niego na kilka pikseli. Odsłonięty przez zwiad fragment zostaje czysty.
## Światło z lewej góry jak w budynkach: jasny wierzch kłębu, cień pod spodem i cień chmury na terenie.

## Dwie warstwy kłębów: małe gęsto i duże rzadko, żeby chmura nie układała się w równy bruk. Dla każdej warstwy
## odstęp na siatce mapy w pikselach (siatka od rogu mapy, więc kawałki mgły pasują do siebie), najmniejszy promień
## i rozrzut promienia z hash2.
const PUFF_STEP: Array[int] = [10, 20]
const PUFF_RADIUS: Array[int] = [6, 11]
const PUFF_SPREAD: Array[int] = [5, 5]
## Przesunięcie środka kłębu od środka oczka siatki: od -PUFF_JITTER do +PUFF_JITTER pikseli.
const PUFF_JITTER := 2
## Środek kłębu stoi co najmniej tyle pikseli w głąb mgły, więc kłąb wychodzi za brzeg najwyżej o promień minus to.
const PUFF_INSET := 3
## Cień chmury na terenie: przesunięcie w dół i w prawo oraz krycie.
const DROP := Vector2i(2, 3)
const DROP_ALPHA := 0.35
## Indeksy w Palette.FOG_CLOUD.
const DEEP := 0
const SHADE := 1
const MID := 2
const LIGHT := 3
const RIM := 4


## Prostokąt tekstury w pikselach mapy: kratki mgły `rects` z zapasem na kłęby i cień, przycięty do mapy
## `map_cells`×`map_cells` kratek. Pusty, gdy nie ma mgły.
static func bounds(rects: Array[Rect2i], map_cells: int) -> Rect2i:
	var box := Rect2i()
	for r in rects:
		box = r if not box.has_area() else box.merge(r)
	if not box.has_area():
		return Rect2i()
	var px := Rect2i(box.position * TerrainMap.CELL, box.size * TerrainMap.CELL)
	var pad := PUFF_RADIUS[1] + PUFF_SPREAD[1] - PUFF_INSET + maxi(DROP.x, DROP.y)
	return px.grow(pad).intersection(Rect2i(0, 0, map_cells * TerrainMap.CELL, map_cells * TerrainMap.CELL))


## Chmury nad kratkami `rects` (AttackPlanner.fog_rects) bez kratek `cut` (odsłonięte przez zwiad). Obraz ma rozmiar
## i położenie `bounds(rects, map_cells)`; ten sam `seed` i te same dane dają zawsze ten sam obraz.
static func render(rects: Array[Rect2i], cut: Rect2i, map_cells: int, seed: int) -> Image:
	var area := bounds(rects, map_cells)
	if not area.has_area():
		return null
	var w := area.size.x
	var h := area.size.y
	var cut_px := Rect2i(cut.position * TerrainMap.CELL, cut.size * TerrainMap.CELL) if cut.has_area() else Rect2i()
	# -1 = bez chmury, inaczej indeks w Palette.FOG_CLOUD
	var shade := PackedInt32Array()
	shade.resize(w * h)
	shade.fill(-1)
	var puffs: Array[Vector3i] = []
	for r in rects:
		var at := Vector2i(r.position * TerrainMap.CELL) - area.position
		_fill(shade, w, h, Rect2i(at, r.size * TerrainMap.CELL), MID)
		for layer in PUFF_STEP.size():
			_puffs(puffs, Rect2i(r.position * TerrainMap.CELL, r.size * TerrainMap.CELL), layer, seed + 3 * layer)
	# kłęby od góry mapy: niższy przykrywa wyższy, a jego cień zostaje na wyższym
	puffs.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for p in puffs:
		_puff_disc(shade, w, h, Vector2i(p.x, p.y) - area.position, p.z, cut_px.position - area.position, cut_px.size)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var drop := Color(Palette.SHADOW, DROP_ALPHA)
	for y in h:
		for x in w:
			var s := shade[y * w + x]
			if s >= 0:
				img.set_pixel(x, y, Palette.FOG_CLOUD[_edge(shade, w, h, x, y, s)])
			elif _at(shade, w, h, x - DROP.x, y - DROP.y) >= 0 and not cut_px.has_point(area.position + Vector2i(x, y)):
				img.set_pixel(x, y, drop)
	return img


## Kłęby warstwy `layer` w oczkach siatki, których środek leży w prostokącie `px` (piksele mapy):
## środek (x, y) i promień (z).
static func _puffs(out: Array[Vector3i], px: Rect2i, layer: int, seed: int) -> void:
	var step := PUFF_STEP[layer]
	@warning_ignore("integer_division")
	var half := step / 2
	var inner := px.grow(-PUFF_INSET)
	if not inner.has_area():
		inner = Rect2i(px.get_center(), Vector2i.ONE)
	@warning_ignore("integer_division")
	var g0 := (px.position - Vector2i.ONE * half) / step
	@warning_ignore("integer_division")
	var g1 := (px.end + Vector2i.ONE * half) / step
	var span := 2 * PUFF_JITTER + 1
	for gy in range(g0.y, g1.y + 1):
		for gx in range(g0.x, g1.x + 1):
			var c := Vector2i(gx, gy) * step + Vector2i.ONE * half
			if not px.has_point(c):
				continue
			c.x += PixelCanvas.hash2(gx, gy, seed) % span - PUFF_JITTER
			c.y += PixelCanvas.hash2(gx, gy, seed + 1) % span - PUFF_JITTER
			c = c.clamp(inner.position, inner.end - Vector2i.ONE)
			out.append(Vector3i(c.x, c.y, PUFF_RADIUS[layer] + PixelCanvas.hash2(gx, gy, seed + 2) % PUFF_SPREAD[layer]))


static func _fill(shade: PackedInt32Array, w: int, h: int, r: Rect2i, s: int) -> void:
	var c := r.intersection(Rect2i(0, 0, w, h))
	for y in range(c.position.y, c.end.y):
		for x in range(c.position.x, c.end.x):
			shade[y * w + x] = s


## Koło kłębu o środku `c` i promieniu `r` (w pikselach tekstury) bez prostokąta `cut_at`/`cut_size`:
## dolny łuk w cieniu, kopuła od lewej góry jaśniejsza z błyskiem, reszta w tonie środkowym.
static func _puff_disc(shade: PackedInt32Array, w: int, h: int, c: Vector2i, r: int, cut_at: Vector2i,
		cut_size: Vector2i) -> void:
	var cut := Rect2i(cut_at, cut_size)
	var r2 := r * r + r  # pikselowe koło bez pojedynczych pikseli na osiach
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var d2 := dx * dx + dy * dy
			if d2 > r2:
				continue
			var x := c.x + dx
			var y := c.y + dy
			if x < 0 or y < 0 or x >= w or y >= h or cut.has_point(Vector2i(x, y)):
				continue
			var s := MID
			var lit := 2 * dx + 3 * dy  # ujemne = strona światła (lewa góra)
			if dy > 0 and d2 > (r - 2) * (r - 2) + r:
				s = SHADE
			elif lit < -3 * r and d2 < (r - 2) * (r - 2):
				s = RIM
			elif lit < -r and d2 < (r - 1) * (r - 1):
				s = LIGHT
			shade[y * w + x] = s


## Brzeg całej chmury: pod spodem najciemniejszy cień, na wierzchu jasna krawędź.
static func _edge(shade: PackedInt32Array, w: int, h: int, x: int, y: int, s: int) -> int:
	if _at(shade, w, h, x, y + 1) < 0:
		return DEEP
	if _at(shade, w, h, x, y + 2) < 0:
		return SHADE
	if _at(shade, w, h, x, y - 1) < 0 or _at(shade, w, h, x - 1, y) < 0:
		return RIM
	return s


static func _at(shade: PackedInt32Array, w: int, h: int, x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= w or y >= h:
		return -1
	return shade[y * w + x]
