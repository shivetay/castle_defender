class_name FairWheel
extends RefCounted
## Koło jarmarczne Daru władcy (#49, ADR 0119) rysowane w kodzie: drewniana obręcz z desek ze słojami, żelazne
## kołki na granicach pól, drewniana piasta z bolcem, pola w wyblakłej farbie (Palette.FAIR_PAINT) z ikoną nagrody.
## Koło jest lekko zniszczone: wyszczerbienia obręczy, pęknięcia desek i odpryski farby z PixelCanvas.hash2, stałe
## dla tej samej liczby pól. Sprite'ów się nie obraca (zasada 4): każda klatka obrotu jest osobnym obrazem
## liczonym piksel po pikselu z kąta, raz, a panel trzyma je w cache jako ImageTexture. Klatek jest `frames(count)`
## na pełny obrót, wielokrotność liczby pól, więc środek każdego pola trafia dokładnie pod wskaźnik u góry.

## Średnica koła (nieparzysta: środek w pikselu) i promienie: obręcz, piasta, środek ikon.
const SIZE := 59
const RIM := 4.0
const HUB := 6.0
const ICON_R := 17.0
## Najmniej klatek na obrót (płynność przy 2–5 polach); klatek na pole zawsze parzyście, środek pola w połowie.
const MIN_FRAMES := 24
## Ziarno uszkodzeń (wyszczerbienia, pęknięcia, odpryski).
const SEED := 49
## Deski obręczy na obwodzie.
const PLANKS := 10
## Wskaźnik u góry 7×7 (drewniany języczek z żelaznym gwoździem, ostrzem w dół) i jego zachodzenie na obręcz.
const POINTER: Array = [[".kkkkk.", "kwlllmk", "kwleEmk", ".kwlmk.", ".kwmmk.", "..kmk..", "...k..."]]
const POINTER_SIZE := 7
const POINTER_OVERLAP := 3
## Stojak: słup pod piastą i deska podstawy (szerokość, wysokość).
const STAND_SIZE := Vector2i(41, 39)
const POST_W := 7
const BASE_H := 4
## Skrzynka paczki dnia (dni z jednym polem) zamiast koła.
const CRATE_SIZE := Vector2i(51, 37)

static var _polar_d := PackedFloat32Array()
static var _polar_a := PackedFloat32Array()
static var _icons := {}


## Klatki na pełny obrót dla `count` pól.
static func frames(count: int) -> int:
	var per := maxi(2, ceili(float(MIN_FRAMES) / maxi(count, 1)))
	per += per % 2
	return per * maxi(count, 1)


## Pole pod wskaźnikiem w klatce `frame`.
static func pointer_sector(frame: int, count: int) -> int:
	var n := frames(count)
	return int(posmod(-frame, n) / (n / count))


## Klatka, w której środek pola `slot` stoi pod wskaźnikiem.
static func target_frame(slot: int, count: int) -> int:
	var n := frames(count)
	var per := n / count
	return posmod(-(slot * per + per / 2), n)


## Kolor farby pola `i` z `count`: na zmianę, bez dwóch takich samych obok siebie (także ostatnie z pierwszym).
static func paint(i: int, count: int) -> Color:
	var k := i % Palette.FAIR_PAINT.size()
	if i == count - 1 and k == 0 and count > 1:
		k = 2
	return Palette.FAIR_PAINT[k]


## Obraz klatki `frame` koła z ikonami pól (`icons[i]`: LoginRewardNet.Item, `icon` i `sub`).
static func frame_image(icons: Array, frame: int) -> Image:
	var count := maxi(icons.size(), 1)
	_ensure_polar()
	var n := frames(count)
	var rot := TAU * frame / n
	var w := TAU / count
	var c := (SIZE - 1) / 2.0
	var r := c + 0.5
	var data := PackedByteArray()
	data.resize(SIZE * SIZE * 4)
	var cracks: Array[int] = []
	for s in count:
		if PixelCanvas.hash2(s, count, SEED) % 3 == 0:
			cracks.append(s)
	for y in SIZE:
		for x in SIZE:
			var at := y * SIZE + x
			var d := _polar_d[at]
			if d > r:
				continue
			var la := fposmod(_polar_a[at] - rot, TAU)
			var lx := roundi(d * sin(la))
			var ly := roundi(-d * cos(la))
			var col := _pixel(d, la, lx, ly, r, w, count, cracks, x, y)
			if col.a <= 0.0:
				continue
			data.encode_u32(at * 4, _rgba(col))
	var img := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, data)
	for i in icons.size():
		var item: LoginRewardNet.Item = icons[i]
		var icon := icon_image(item.icon, item.sub)
		var a := (i + 0.5) * w + rot
		var p := Vector2(c + sin(a) * ICON_R, c - cos(a) * ICON_R) - Vector2(icon.get_size()) / 2.0
		img.blend_rect(icon, Rect2i(Vector2i.ZERO, icon.get_size()), Vector2i(roundi(p.x), roundi(p.y)))
	return img


## Kolor piksela koła w odległości `d` i kącie `la` w układzie koła (`lx`, `ly`: piksel w układzie koła dla
## uszkodzeń; `x`, `y`: piksel ekranu dla światła z lewej góry).
static func _pixel(d: float, la: float, lx: int, ly: int, r: float, w: float, count: int, cracks: Array[int],
		x: int, y: int) -> Color:
	var lit := x + y < SIZE - 6
	# wyszczerbienia obręczy: brakujące kawałki zewnętrznej krawędzi
	if d > r - 1.6 and PixelCanvas.hash2(int(la / TAU * 72.0), 1, SEED) % 7 == 0:
		return Color(0, 0, 0, 0)
	if d > r - RIM:
		if d > r - 1.0 or d <= r - RIM + 0.8:
			return Palette.WOOD[0]
		# żelazne kołki na granicach pól
		var off := fposmod(la, w)
		if minf(off, w - off) * d < 1.1 and d > r - RIM + 0.8 and d < r - 1.0:
			return Palette.STONE[2] if lit else Palette.STONE[1]
		var plank := int(la / TAU * PLANKS)
		var seam := fposmod(la, TAU / PLANKS)
		if minf(seam, TAU / PLANKS - seam) * d < 0.6:
			return Palette.WOOD[0]
		if PixelCanvas.hash2(lx >> 1, ly >> 1, SEED + 1) % 9 == 0:
			return Palette.WOOD[1]
		if lit:
			return Palette.WOOD[3] if plank % 2 == 0 else Palette.WOOD[2]
		return Palette.WOOD[2] if plank % 2 == 0 else Palette.WOOD[1]
	if d < HUB:
		if d < 2.0:
			return Palette.STONE[2] if lit else Palette.STONE[1]
		if d > HUB - 1.0:
			return Palette.WOOD[0]
		return Palette.WOOD[3] if lit else Palette.WOOD[2]
	var sector := mini(int(la / w), count - 1)
	var edge := fposmod(la, w)
	if minf(edge, w - edge) * d < 0.6:
		return Palette.WOOD[0]
	# pęknięcie deski: zygzak od piasty ku obręczy w części pól
	if cracks.has(sector) and d > HUB + 2.0 and d < r - RIM - 3.0:
		var crack := (sector + 0.3) * w + (0.5 if (int(d) / 3) % 2 == 0 else -0.5) / d
		if absf(la - crack) * d < 0.55:
			return Palette.WOOD[0]
	# odpryski farby do gołego drewna (skupiska 2×2)
	if PixelCanvas.hash2(lx >> 1, ly >> 1, SEED + 2 + sector) % 29 == 0:
		return Palette.WOOD[2]
	return paint(sector, count)


## Ikona nagrody jako obraz: surowiec, towar (5×5), losowy towar (skrzynka), broń (miecz), klepsydra, paczka (wóz).
static func icon_image(icon: int, sub: int) -> Image:
	var key := Vector2i(icon, sub)
	if not _icons.has(key):
		var img: Image
		match icon:
			LoginRewardNet.Icon.GOOD:
				img = PixelIcons.make_atlas([PixelIcons.GOODS[clampi(sub, 0, PixelIcons.GOODS.size() - 1)]],
						PixelIcons.SIZE)
			LoginRewardNet.Icon.PRODUCTION:
				img = PixelIcons.make_atlas(PixelIcons.CRATE, PixelIcons.RES_SIZE)
			LoginRewardNet.Icon.WEAPONS:
				img = PixelIcons.make_atlas(PixelIcons.SWORD, PixelIcons.RES_SIZE)
			LoginRewardNet.Icon.BUILD:
				img = PixelIcons.make_atlas(PixelIcons.HOURGLASS, PixelIcons.RES_SIZE)
			LoginRewardNet.Icon.PACK:
				img = PixelIcons.make_atlas([PixelIcons.WAGON], PixelIcons.RES_SIZE)
			_:
				img = PixelIcons.make_atlas([PixelIcons.RESOURCES[clampi(sub, 0, 3)]], PixelIcons.RES_SIZE)
		_icons[key] = img
	return _icons[key] as Image


static func icon_texture(icon: int, sub: int) -> ImageTexture:
	var key := Vector3i(icon, sub, 1)
	if not _icons.has(key):
		_icons[key] = ImageTexture.create_from_image(icon_image(icon, sub))
	return _icons[key] as ImageTexture


## Ikona nagrody na środku kratki RES_SIZE×RES_SIZE z lewym górnym rogiem w `pos`.
static func draw_icon(ci: CanvasItem, pos: Vector2, icon: int, sub: int) -> void:
	var tex := icon_texture(icon, sub)
	var at := (pos + (Vector2(PixelIcons.RES_SIZE, PixelIcons.RES_SIZE) - tex.get_size()) / 2.0).floor()
	ci.draw_texture(tex, at)


## Wskaźnik u góry koła.
static func pointer_image() -> Image:
	return PixelIcons.make_atlas(POINTER, POINTER_SIZE)


## Stojak: słup z deski pod piastą z gwoździami i deska podstawy z ukośnymi zastrzałami.
static func stand_image() -> Image:
	var img := Image.create(STAND_SIZE.x, STAND_SIZE.y, false, Image.FORMAT_RGBA8)
	var mid := STAND_SIZE.x / 2
	var post := Rect2i(mid - POST_W / 2, 0, POST_W, STAND_SIZE.y - BASE_H)
	_plank(img, post, true)
	var base := Rect2i(0, STAND_SIZE.y - BASE_H, STAND_SIZE.x, BASE_H)
	_plank(img, base, false)
	# zastrzały od słupa do podstawy (schodki 1 px)
	for i in 10:
		for side: int in [-1, 1]:
			var x := mid + side * (POST_W / 2 + 1 + i)
			var y := STAND_SIZE.y - BASE_H - 10 + i
			img.set_pixel(x, y, Palette.WOOD[0])
			img.set_pixel(x, y + 1, Palette.WOOD[2] if side < 0 else Palette.WOOD[1])
			img.set_pixel(x, y + 2, Palette.WOOD[0])
	img.set_pixel(mid, STAND_SIZE.y - BASE_H - 3, Palette.STONE[2])
	return img


## Skrzynka paczki dnia: deski z obrysem, żelazne narożniki, pęknięta deska i wyszczerbienie (stałe).
static func crate_image() -> Image:
	var img := Image.create(CRATE_SIZE.x, CRATE_SIZE.y, false, Image.FORMAT_RGBA8)
	var rows := 4
	var h := CRATE_SIZE.y / rows
	for i in rows:
		_plank(img, Rect2i(0, i * h, CRATE_SIZE.x, h if i < rows - 1 else CRATE_SIZE.y - i * h), false)
	for x in CRATE_SIZE.x:
		if PixelCanvas.hash2(x, 3, SEED) % 13 == 0:
			img.set_pixel(x, 0, Color(0, 0, 0, 0))
	# pęknięcie trzeciej deski
	for i in 9:
		img.set_pixel(30 + i, 2 * h + 2 + (i / 3) % 2, Palette.WOOD[0])
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(CRATE_SIZE.x - 4, 0), Vector2i(0, CRATE_SIZE.y - 4),
			Vector2i(CRATE_SIZE.x - 4, CRATE_SIZE.y - 4)]:
		img.fill_rect(Rect2i(corner, Vector2i(4, 4)), Palette.STONE[0])
		img.fill_rect(Rect2i(corner + Vector2i(1, 1), Vector2i(2, 2)), Palette.STONE[1])
		img.set_pixel(corner.x + 1, corner.y + 1, Palette.STONE[2])
	return img


## Deska `r` z obrysem, jaśniejszą górną krawędzią, słojami z hash2 i gwoździem przy końcach.
static func _plank(img: Image, r: Rect2i, vertical: bool) -> void:
	img.fill_rect(r, Palette.WOOD[0])
	var inner := r.grow(-1)
	if inner.size.x <= 0 or inner.size.y <= 0:
		return
	img.fill_rect(inner, Palette.WOOD[2])
	if vertical:
		img.fill_rect(Rect2i(inner.position, Vector2i(1, inner.size.y)), Palette.WOOD[3])
	else:
		img.fill_rect(Rect2i(inner.position, Vector2i(inner.size.x, 1)), Palette.WOOD[3])
	for y in range(inner.position.y, inner.end.y):
		for x in range(inner.position.x, inner.end.x):
			if PixelCanvas.hash2(x >> 1 if not vertical else x, y if not vertical else y >> 1, SEED + 5) % 7 == 0:
				img.set_pixel(x, y, Palette.WOOD[1])
	var nail_a := inner.position + Vector2i(1, 1)
	var nail_b := inner.end - Vector2i(2, 2)
	if inner.size.x >= 4 and inner.size.y >= 2:
		img.set_pixel(nail_a.x, nail_a.y, Palette.STONE[2])
		img.set_pixel(nail_b.x, nail_b.y, Palette.STONE[1])


static func _ensure_polar() -> void:
	if _polar_d.size() == SIZE * SIZE:
		return
	_polar_d.resize(SIZE * SIZE)
	_polar_a.resize(SIZE * SIZE)
	var c := (SIZE - 1) / 2.0
	for y in SIZE:
		for x in SIZE:
			var dx := x - c
			var dy := y - c
			_polar_d[y * SIZE + x] = sqrt(dx * dx + dy * dy)
			_polar_a[y * SIZE + x] = fposmod(atan2(dx, -dy), TAU)


static func _rgba(col: Color) -> int:
	return col.r8 | (col.g8 << 8) | (col.b8 << 16) | (col.a8 << 24)
