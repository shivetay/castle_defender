class_name PortraitSets
extends RefCounted
## Zestawy portretu władcy (#60, ADR 0157): gotowa całość z kształtu i koloru tarczy za portretem oraz ramki
## portretu. Id 0..5 to zestawy ligowe (0 Drewniana..5 Cesarska), id 6..15 zestawy ze sklepu (#1069, ADR 0159).
## Inne id (przyszłe) i -1 rysują się jak bez zestawu: tarcza PixelUi.crest w kolorach epoki i zwykły portret.
## Tarcza ma obrys SHADOW i listwę materiału epoki (PixelUi.frame_ramp), pole w kolorach ligi (Palette.LEAGUES
## i LEAGUE_SHADES). Ramka zastępuje złoty pierścień portretu tonami ligi, z sękami, blokami, nitami, rombami
## albo koroną. Zestawy ze sklepu mają prostokątną tarczę z postrzępionym dołem (5 kształtów) w barwie z palet epok
## (Palette.SHOP_SET_TINCTURES): wariant A (6..10) z polem z jasnej i ciemnej połowy i pierścieniem w barwie,
## wariant B (11..15) z polem dzielonym w słup z bielą i pierścieniem z 8 odcinków bieli i barwy.
## Tekstury powstają raz na zestaw, rozmiar i epokę i leżą w cache.
@warning_ignore_start("integer_division")

## Liczba zestawów ligowych (id 0..COUNT-1).
const COUNT := 6
## Zestawy ze sklepu (#1069): id SHOP_FIRST..SHOP_FIRST+SHOP_COUNT-1, SHOP_SHAPES kształtów w dwóch wariantach barw.
const SHOP_FIRST := COUNT
const SHOP_SHAPES := 5
const SHOP_COUNT := 2 * SHOP_SHAPES
## Nazwy zestawów ze sklepu jak w katalogu `cosmetic_items` (indeks = id - SHOP_FIRST).
const SHOP_NAMES: Array[String] = ["Jaskółczy ogon, czerwień", "Trzy szpice, błękit", "Drobne zęby, zieleń",
		"Rozdarta płachta, czerń", "Trzy języki, piaskowa", "Jaskółczy ogon, czerwień i biel",
		"Trzy szpice, błękit i biel", "Drobne zęby, zieleń i biel", "Rozdarta płachta, czerń i biel",
		"Trzy języki, piaskowa i biel"]
## Rozdarta płachta: głębokość 13 strzępów od lewej jako część wysokości tarczy.
const RAGS: Array[float] = [0.04, 0.14, 0.08, 0.22, 0.12, 0.02, 0.18, 0.10, 0.26, 0.06, 0.16, 0.05, 0.20]
## Bez zestawu: dzisiejszy wygląd.
const NONE := -1

static var _shields: Dictionary[String, ImageTexture] = {}
static var _portraits: Dictionary[String, ImageTexture] = {}


## Czy `set_id` to zestaw, który klient umie narysować.
static func valid(set_id: int) -> bool:
	return set_id >= 0 and set_id < SHOP_FIRST + SHOP_COUNT


## Czy `set_id` to zestaw ze sklepu.
static func is_shop(set_id: int) -> bool:
	return set_id >= SHOP_FIRST and set_id < SHOP_FIRST + SHOP_COUNT


## Kształt zestawu ze sklepu: 0 Jaskółczy ogon, 1 Trzy szpice, 2 Drobne zęby, 3 Rozdarta płachta, 4 Trzy języki.
static func shop_shape(set_id: int) -> int:
	return (set_id - SHOP_FIRST) % SHOP_SHAPES


## Czy zestaw ze sklepu ma pole dzielone w słup z bielą (wariant B).
static func split_field(set_id: int) -> bool:
	return is_shop(set_id) and set_id >= SHOP_FIRST + SHOP_SHAPES


## Kolory zestawu `set_id` (valid) [jasny, ciemny]: tony ligi albo barwa zestawu ze sklepu.
static func colors(set_id: int) -> Array[Color]:
	if is_shop(set_id):
		var shape := shop_shape(set_id)
		return [Palette.SHOP_SET_TINCTURES[shape], Palette.SHOP_SET_TINCTURE_SHADES[shape]]
	return [Palette.LEAGUES[set_id], Palette.LEAGUE_SHADES[set_id]]


## Wycięcie dołu tarczy zestawu ze sklepu o kształcie `shape` w miejscu `u` (0..1 od lewej), jako część wysokości.
static func shop_cut(shape: int, u: float) -> float:
	match shape:
		0:  # Jaskółczy ogon: jedno wcięcie na środku
			return 0.24 * (1.0 - absf(u * 2.0 - 1.0))
		1:  # Trzy szpice: trzy równe zęby
			return 0.20 * absf(fposmod(u * 3.0, 1.0) * 2.0 - 1.0)
		2:  # Drobne zęby: sześć zębów
			return 0.09 * absf(fposmod(u * 6.0, 1.0) * 2.0 - 1.0)
		3:  # Rozdarta płachta: nierówne strzępy
			return RAGS[mini(int(u * RAGS.size()), RAGS.size() - 1)]
		4:  # Trzy języki: dwa wąskie wcięcia w 1/3 i 2/3 szerokości
			var d := minf(absf(u - 0.33), absf(u - 0.67))
			return maxf(0.0, 0.28 * (1.0 - d / 0.09))
	return 0.0


## Czy piksel (x, y) należy do tarczy w×h w kształcie zestawu `set_id` (Drewniana i bez zestawu: klasyczny).
static func inside(set_id: int, x: int, y: int, w: int, h: int) -> bool:
	if x < 0 or y < 0 or x >= w or y >= h:
		return false
	if is_shop(set_id):
		return y + 0.5 <= h * (1.0 - shop_cut(shop_shape(set_id), (x + 0.5) / w))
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


## Tarcza zestawu `set_id` (valid) w rozmiarze `size` z listwą epoki `age`: obrys SHADOW, listwa frame_ramp
## i pole (field_color).
static func shield_image(set_id: int, size: Vector2i, age: int) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var c := PixelUi.frame_ramp(age)
	for y in size.y:
		for x in size.x:
			if not inside(set_id, x, y, size.x, size.y):
				continue
			var d := _depth(set_id, x, y, size.x, size.y)
			var col: Color
			if d == 1:
				col = Palette.SHADOW
			elif d == 2:
				col = c[2]
			elif d == 3:
				col = c[0]
			else:
				col = field_color(set_id, x, size.x)
			img.set_pixel(x, y, col)
	return img


## Kolor pola tarczy w kolumnie `x` przy szerokości `w`. Liga: jasny ton przy lewym brzegu, ciemny w środku. Sklep A:
## jasna lewa połowa i ciemna prawa; sklep B: lewa połowa biała (INK, przy podziale STONE[2]), prawa w barwie.
static func field_color(set_id: int, x: int, w: int) -> Color:
	var tones := colors(set_id)
	if not is_shop(set_id):
		return tones[0] if x < 5 and x < w / 2 else tones[1]
	if not split_field(set_id):
		return tones[0] if x < w / 2 else tones[1]
	if x < w / 2 - 1:
		return Palette.INK
	return Palette.STONE[2] if x < w / 2 else tones[0]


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


## Ramka zestawu `set_id` na portrecie PortraitArt.SIZE: obrys SHADOW, pierścień w tonach zestawu i ozdoby ligi.
## Zestaw ze sklepu nie ma ozdób: A ma pierścień ze światłem z lewej góry, B z 8 odcinków bieli i barwy.
static func frame(img: Image, set_id: int) -> void:
	var tones := colors(set_id)
	var light := tones[0]
	var shade := tones[1]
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
				if split_field(set_id):
					col = Palette.INK if (a / 2) % 2 == 0 else light
				elif is_shop(set_id):
					col = light if x + y < PortraitArt.SIZE - 1 else shade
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


## Portret władcy `ruler_id` z ramką zestawu `set_id` (valid).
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
