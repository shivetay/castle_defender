class_name PortraitSets
extends RefCounted
## Zestawy portretu władcy (#60, ADR 0157): gotowa całość z kształtu i koloru tarczy za portretem oraz ramki
## portretu. Id zestawu = liga (0 Drewniana..5 Cesarska). Inne id (przyszłe zestawy ze sklepu) i -1 rysują się
## jak bez zestawu: tarcza PixelUi.crest w kolorach epoki i zwykły portret.
## Tarcza ma obrys SHADOW i listwę materiału epoki (PixelUi.frame_ramp), pole w kolorach ligi (Palette.LEAGUES
## i LEAGUE_SHADES). Ramka zastępuje złoty pierścień portretu tonami ligi, z sękami, blokami, nitami, rombami
## albo koroną. Tekstury powstają raz na zestaw, rozmiar i epokę i leżą w cache.
@warning_ignore_start("integer_division")

## Liczba zestawów ligowych (id 0..COUNT-1).
const COUNT := 6
## Bez zestawu: dzisiejszy wygląd.
const NONE := -1

static var _shields: Dictionary[String, ImageTexture] = {}
static var _portraits: Dictionary[String, ImageTexture] = {}


## Czy `set_id` to zestaw, który klient umie narysować.
static func valid(set_id: int) -> bool:
	return set_id >= 0 and set_id < COUNT


## Czy piksel (x, y) należy do tarczy w×h w kształcie zestawu `set_id` (Drewniana i bez zestawu: klasyczny).
static func inside(set_id: int, x: int, y: int, w: int, h: int) -> bool:
	if x < 0 or y < 0 or x >= w or y >= h:
		return false
	var fx := (x + 0.5) / w * 2.0 - 1.0
	var fy := (y + 0.5) / h
	var ax := absf(fx)
	var classic := fy < 0.5 or ax <= 1.0 - pow((fy - 0.5) / 0.5, 2.0) + 0.04
	match set_id:
		1:  # Kamienna: blok ze ściętymi dolnymi rogami
			return fy < 0.72 or ax <= 1.0 - (fy - 0.72) / 0.28 * 0.5
		2:  # Żelazna: okrągły dół
			return fy < 0.55 or ax * ax + pow((fy - 0.55) / 0.45, 2.0) <= 1.05
		3:  # Stalowa: sześciokąt z ostrzem u góry i u dołu
			return ax <= minf(1.0, minf((fy + 0.02) / 0.16, (1.02 - fy) / 0.3))
		4:  # Złota: blanki u góry, ostry dół
			return classic and (fy >= 0.11 or ax < 0.2 or ax > 0.6)
		5:  # Cesarska: skrzydła w górnych rogach, wcięte boki, długie ostrze
			if fy < 0.12:
				return ax > 0.68 or ax < 0.28 - (0.12 - fy)
			if fy < 0.26:
				return true
			if fy < 0.55:
				return ax <= 0.84
			return ax <= 0.84 * (1.0 - pow((fy - 0.55) / 0.45, 1.6)) + 0.05
	return classic


## Odległość piksela od brzegu tarczy (1 = brzeg), najwyżej 4.
static func _depth(set_id: int, x: int, y: int, w: int, h: int) -> int:
	for d in range(1, 4):
		for dy in range(-d, d + 1):
			var dx := d - absi(dy)
			if not inside(set_id, x - dx, y + dy, w, h) or not inside(set_id, x + dx, y + dy, w, h):
				return d
	return 4


## Tarcza zestawu `set_id` (0..COUNT-1) w rozmiarze `size` z listwą epoki `age`: obrys SHADOW, listwa
## frame_ramp, pole w jasnym tonie ligi przy lewym brzegu i w ciemnym w środku.
static func shield_image(set_id: int, size: Vector2i, age: int) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var c := PixelUi.frame_ramp(age)
	var light: Color = Palette.LEAGUES[set_id]
	var shade: Color = Palette.LEAGUE_SHADES[set_id]
	for y in size.y:
		for x in size.x:
			if not inside(set_id, x, y, size.x, size.y):
				continue
			var d := _depth(set_id, x, y, size.x, size.y)
			var col := shade
			if d == 1:
				col = Palette.SHADOW
			elif d == 2:
				col = c[2]
			elif d == 3:
				col = c[0]
			elif x < 5 and x < size.x / 2:
				col = light
			img.set_pixel(x, y, col)
	return img


static func shield_texture(set_id: int, size: Vector2i, age: int) -> ImageTexture:
	var key := "%d:%d:%d:%d" % [set_id, size.x, size.y, age]
	if not _shields.has(key):
		_shields[key] = ImageTexture.create_from_image(shield_image(set_id, size, age))
	return _shields[key]


## Tarcza za portretem władcy w prostokącie `r`: zestawu `set_id` albo, gdy klient go nie zna, PixelUi.crest.
static func draw_shield(ci: CanvasItem, r: Rect2, set_id: int, age: int) -> void:
	if not valid(set_id):
		PixelUi.crest(ci, r, age)
		return
	ci.draw_texture(shield_texture(set_id, Vector2i(r.size), clampi(age, 0, Ages.COUNT - 1)), r.position)


## Ramka zestawu `set_id` na portrecie PortraitArt.SIZE: obrys SHADOW, pierścień w tonach ligi i ozdoby.
static func frame(img: Image, set_id: int) -> void:
	var light: Color = Palette.LEAGUES[set_id]
	var shade: Color = Palette.LEAGUE_SHADES[set_id]
	var c := (PortraitArt.SIZE - 1) / 2.0
	for y in PortraitArt.SIZE:
		for x in PortraitArt.SIZE:
			var v := Vector2(x - c, y - c)
			var d := v.length()
			if d > c - 0.5 and d <= c + 0.5:
				img.set_pixel(x, y, Palette.SHADOW)
			if d > c - 1.5 and d <= c - 0.5:
				var col := light
				var a := int(floorf((v.angle() + PI) / TAU * 16.0))
				match set_id:
					0:  # sęki co ćwierć
						col = shade if a % 4 == 0 else light
					1:  # kamienne bloki
						col = shade if a % 2 == 0 else light
					3:  # światło z lewej góry
						col = light if x + y < PortraitArt.SIZE - 1 else shade
				img.set_pixel(x, y, col)
	var stud := Palette.INK
	var studs: Array[Vector2i] = []
	match set_id:
		2:  # nity po skosach
			studs = [Vector2i(3, 3), Vector2i(18, 3), Vector2i(3, 18), Vector2i(18, 18)]
		3:  # romby w czterech stronach
			studs = [Vector2i(10, 0), Vector2i(11, 0), Vector2i(10, 21), Vector2i(11, 21),
					Vector2i(0, 10), Vector2i(0, 11), Vector2i(21, 10), Vector2i(21, 11)]
		4, 5:  # korona u góry, u Cesarskiej też złote guzy
			stud = Palette.THATCH[2]
			studs = [Vector2i(7, 0), Vector2i(7, 1), Vector2i(8, 1), Vector2i(10, 0), Vector2i(11, 0), Vector2i(10, 1),
					Vector2i(11, 1), Vector2i(9, 1), Vector2i(12, 1), Vector2i(13, 1), Vector2i(14, 1), Vector2i(14, 0)]
			if set_id == 5:
				studs.append_array([Vector2i(0, 10), Vector2i(0, 11), Vector2i(21, 10), Vector2i(21, 11),
						Vector2i(3, 18), Vector2i(18, 18)])
	for s in studs:
		img.set_pixelv(s, stud)


## Portret władcy `ruler_id` z ramką zestawu `set_id` (0..COUNT-1).
static func portrait_image(ruler_id: String, set_id: int) -> Image:
	var img := PortraitArt.ruler_image(ruler_id)
	frame(img, set_id)
	return img


## Portret władcy do rysowania: z ramką zestawu `set_id`, a gdy klient go nie zna, zwykły (PortraitArt).
static func portrait_texture(ruler_id: String, set_id: int) -> ImageTexture:
	if not valid(set_id):
		return PortraitArt.ruler_texture(ruler_id)
	var key := "%s:%d" % [ruler_id, set_id]
	if not _portraits.has(key):
		_portraits[key] = ImageTexture.create_from_image(portrait_image(ruler_id, set_id))
	return _portraits[key]
