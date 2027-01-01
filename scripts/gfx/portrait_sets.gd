class_name PortraitSets
extends RefCounted
## Zestawy portretu władcy (#60, ADR 0157): gotowa całość z kształtu i koloru tarczy za portretem oraz ramki
## portretu. Id 0..5 to zestawy ligowe (0 Drewniana..5 Cesarska), id 6..15 zestawy ze sklepu (#1069, ADR 0159).
## Id 16 i 17 to zestawy wikingów (#1212, ADR 0192): okrągła tarcza z umbem przy dolnym brzegu i ramka z plecionki.
## Id 18 i 19 to zestawy Mieszka i Jana (#1352, ADR 0238): migdałowa tarcza w bieli i czerwieni ze złotym umbem i kartusz
## barokowy w karmazynie i złocie z małą tarczką. Id 20..45 to płatne chorągwie i okrągłe tarcze (#1069, PaidBanners).
## Id 46..48 to zestawy władców testerów (#1390, ADR 0247, TesterLooks): tarcza z miedzi i stali ze świecącym rdzeniem.
## Id 49 i 50 to zestawy władców pustyni (#1406, ADR 0250, DesertLooks): okrągła i ośmiokątna tarcza z gwiazdą.
## Id 51 i 52 to zestawy krzyżowców (#1428, ADR 0252, CrusaderLooks): biała tarcza z rozszerzanym krzyżem.
## Id 53 i 54 to zestawy władców Japonii (#1452, ADR 0254, JapanLooks): rozłożony wachlarz i osłona karku z lameli.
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
## Zestawy wikingów: id VIKING_FIRST + pozycja w Rulers.VIKINGS, gracz dostaje je razem z władcą.
const VIKING_FIRST := SHOP_FIRST + SHOP_COUNT
const VIKING_NAMES: Array[String] = ["Okrągła tarcza Jarla", "Okrągła tarcza Konunga"]
## Zestawy Mieszka i Jana, też razem z władcą.
const MIESZKO_SET := VIKING_FIRST + 2
const JAN_SET := MIESZKO_SET + 1
const POLISH_NAMES: Array[String] = ["Tarcza Mieszka", "Kartusz Jana"]
## Płatne chorągwie i tarcze wikingów (#1069, ADR 0241): id PAID_FIRST + pozycja w PaidBanners.ITEMS.
const PAID_FIRST := JAN_SET + 1
## Zestawy władców testerów: id TESTER_FIRST + pozycja w Rulers.TESTERS, też razem z władcą.
const TESTER_FIRST := PAID_FIRST + PaidBanners.COUNT
## Zestawy władców pustyni: id DESERT_FIRST + pozycja w Rulers.DESERT, też razem z władcą.
const DESERT_FIRST := TESTER_FIRST + TesterLooks.COUNT
## Zestawy krzyżowców: id CRUSADER_FIRST + pozycja w Rulers.CRUSADERS, też razem z władcą.
const CRUSADER_FIRST := DESERT_FIRST + DesertLooks.COUNT
## Zestawy władców Japonii: id JAPAN_FIRST + pozycja w Rulers.JAPAN, też razem z władcą.
const JAPAN_FIRST := CRUSADER_FIRST + CrusaderLooks.COUNT
## Zestawy władców na jeden zamek w kolejności Rulers.CASTLE_RULERS.
const RULER: Array[int] = [VIKING_FIRST, VIKING_FIRST + 1, MIESZKO_SET, JAN_SET, TESTER_FIRST, TESTER_FIRST + 1,
		TESTER_FIRST + 2, DESERT_FIRST, DESERT_FIRST + 1, CRUSADER_FIRST, CRUSADER_FIRST + 1,
		JAPAN_FIRST, JAPAN_FIRST + 1]
## Ile zestawów umie narysować klient.
const TOTAL := JAPAN_FIRST + JapanLooks.COUNT
## Ramka z plecionki: liczba odcinków pierścienia (trzy tony na zmianę).
const BRAID := 24
## Klinów na okrągłej tarczy i nitów na jej obręczy.
const WEDGES := 8
const RIVETS := 12
## Od tej szerokości okrągła tarcza ma nity, deski i grubszą obręcz.
const ROUND_BIG := 40
## Rozdarta płachta: głębokość 13 strzępów od lewej jako część wysokości tarczy.
const RAGS: Array[float] = [0.04, 0.14, 0.08, 0.22, 0.12, 0.02, 0.18, 0.10, 0.26, 0.06, 0.16, 0.05, 0.20]
## Bez zestawu: dzisiejszy wygląd.
const NONE := -1

static var _shields: Dictionary[String, ImageTexture] = {}
static var _portraits: Dictionary[String, ImageTexture] = {}


## Czy `set_id` to zestaw, który klient umie narysować.
static func valid(set_id: int) -> bool:
	return set_id >= 0 and set_id < TOTAL


## Czy `set_id` to zestaw ze sklepu.
static func is_shop(set_id: int) -> bool:
	return set_id >= SHOP_FIRST and set_id < SHOP_FIRST + SHOP_COUNT


## Czy `set_id` to zestaw wikinga.
static func is_viking(set_id: int) -> bool:
	return set_id >= VIKING_FIRST and set_id < MIESZKO_SET


## Czy `set_id` to zestaw Mieszka albo Jana.
static func is_polish(set_id: int) -> bool:
	return set_id == MIESZKO_SET or set_id == JAN_SET


## Czy `set_id` to płatna chorągiew albo tarcza (PaidBanners).
static func is_paid(set_id: int) -> bool:
	return set_id >= PAID_FIRST and set_id < TESTER_FIRST


## Czy `set_id` to zestaw władcy testerów (TesterLooks).
static func is_tester(set_id: int) -> bool:
	return set_id >= TESTER_FIRST and set_id < DESERT_FIRST


## Czy `set_id` to zestaw władcy pustyni (DesertLooks).
static func is_desert(set_id: int) -> bool:
	return set_id >= DESERT_FIRST and set_id < CRUSADER_FIRST


## Czy `set_id` to zestaw krzyżowca (CrusaderLooks).
static func is_crusader(set_id: int) -> bool:
	return set_id >= CRUSADER_FIRST and set_id < JAPAN_FIRST


## Czy `set_id` to zestaw władcy Japonii (JapanLooks).
static func is_japan(set_id: int) -> bool:
	return set_id >= JAPAN_FIRST and set_id < TOTAL


## Czy `set_id` przychodzi tylko z władcą na jeden zamek, więc nie jest towarem.
static func comes_with_ruler(set_id: int) -> bool:
	return RULER.has(set_id)


## Kształt zestawu ze sklepu: 0 Jaskółczy ogon, 1 Trzy szpice, 2 Drobne zęby, 3 Rozdarta płachta, 4 Trzy języki.
static func shop_shape(set_id: int) -> int:
	return (set_id - SHOP_FIRST) % SHOP_SHAPES


## Czy zestaw ze sklepu ma pole dzielone w słup z bielą (wariant B).
static func split_field(set_id: int) -> bool:
	return is_shop(set_id) and set_id >= SHOP_FIRST + SHOP_SHAPES


## Kolory zestawu `set_id` (valid) [jasny, ciemny]: tony ligi, barwa zestawu ze sklepu albo barwy władcy.
static func colors(set_id: int) -> Array[Color]:
	if is_paid(set_id):
		return PaidBanners.colors(set_id - PAID_FIRST)
	if is_tester(set_id):
		return TesterLooks.colors(set_id - TESTER_FIRST)
	if is_desert(set_id):
		return DesertLooks.colors(set_id - DESERT_FIRST)
	if is_crusader(set_id):
		return CrusaderLooks.colors(set_id - CRUSADER_FIRST)
	if is_japan(set_id):
		return JapanLooks.colors(set_id - JAPAN_FIRST)
	if set_id == VIKING_FIRST:
		return [Palette.ACCENT, Palette.SHADOW]
	if is_viking(set_id):
		return [Palette.THATCH[2], Palette.AGE_II_ACCENT]
	if set_id == MIESZKO_SET:
		return [Palette.INK, Palette.ACCENT]
	if set_id == JAN_SET:
		return [Palette.THATCH[2], Palette.AGE_III_ACCENT]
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
	if is_viking(set_id):
		return Vector2(x, y).distance_to(_round_center(w, h)) <= w / 2.0
	if is_polish(set_id):
		return _inside_polish(set_id, absf((x + 0.5) / w * 2.0 - 1.0), (y + 0.5) / h)
	if is_tester(set_id):
		return TesterLooks.inside(set_id - TESTER_FIRST, x, y, w, h)
	if is_desert(set_id):
		return DesertLooks.inside(set_id - DESERT_FIRST, x, y, w, h)
	if is_crusader(set_id):
		return CrusaderLooks.inside(x, y, w, h)
	if is_japan(set_id):
		return JapanLooks.inside(set_id - JAPAN_FIRST, x, y, w, h)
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


## Czy punkt tarczy Mieszka albo Jana leży w środku: `ax` to odległość od osi (0..1), `fy` wysokość od góry (0..1).
static func _inside_polish(set_id: int, ax: float, fy: float) -> bool:
	if set_id == MIESZKO_SET:  # migdał: okrągła góra i długie ostrze
		if fy < 0.38:
			return ax * ax + pow((0.38 - fy) / 0.40, 2.0) <= 1.0
		return ax <= 1.0 - pow((fy - 0.38) / 0.62, 1.7)
	# kartusz: zwinięte rogi, wcięte boki, okrągły dół
	if fy < 0.10:
		return ax < 0.30 or (ax > 0.62 and ax < 0.96)
	if fy < 0.24:
		return true
	if fy < 0.62:
		return ax <= 0.90 + 0.10 * absf((fy - 0.43) / 0.19)
	return ax * ax + pow((fy - 0.62) / 0.38, 2.0) <= 1.0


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
	if is_paid(set_id):
		return PaidBanners.image(set_id - PAID_FIRST, size.x, size.y)
	if is_viking(set_id):
		return _round_shield(set_id, size)
	if is_polish(set_id):
		return _polish_shield(set_id, size)
	if is_tester(set_id):
		return TesterLooks.shield(set_id - TESTER_FIRST, size)
	if is_desert(set_id):
		return DesertLooks.shield(set_id - DESERT_FIRST, size)
	if is_crusader(set_id):
		return CrusaderLooks.shield(set_id - CRUSADER_FIRST, size)
	if is_japan(set_id):
		return JapanLooks.shield(set_id - JAPAN_FIRST, size)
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


## Tarcza Mieszka albo Jana: obrys, okucie (stal albo złoto) i pole dzielone w słup. Nie zależy od epoki.
static func _polish_shield(set_id: int, size: Vector2i) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var rim: Array[Color] = [Palette.GREY_STONE[3], Palette.GREY_STONE[1]]
	if set_id == JAN_SET:
		rim = [Palette.THATCH[2], Palette.THATCH[0]]
	for y in size.y:
		for x in size.x:
			if not inside(set_id, x, y, size.x, size.y):
				continue
			var d := _depth(set_id, x, y, size.x, size.y)
			var col := Palette.SHADOW
			if d == 2 or d == 3:
				col = rim[d - 2]
			elif d > 3:
				col = _mieszko_field(x, y, size) if set_id == MIESZKO_SET else _jan_field(x, y, size)
			img.set_pixel(x, y, col)
	return img


## Pole tarczy Mieszka: biała i czerwona połowa z desek, złota listwa na osi i umbo widoczne pod portretem.
static func _mieszko_field(x: int, y: int, size: Vector2i) -> Color:
	var big := size.x >= ROUND_BIG
	var boss := Vector2(x + 0.5 - size.x / 2.0, y - size.y * 0.80)
	var r := 4.6 if big else 2.6
	if boss.length() < r:
		if boss.length() > r - 1.0:
			return Palette.SHADOW
		return Palette.THATCH[2] if boss.x + boss.y < 0.0 else Palette.THATCH[1]
	if absf(boss.x) < 1.0:
		return Palette.THATCH[1]
	var white := x < size.x / 2
	if big and x % 6 == 2:
		return Palette.STONE[2] if white else Palette.ROOF_TILE_RED[2]
	return Palette.INK if white else Palette.ACCENT


## Pole kartusza Jana: karmazyn jasny i ciemny, a pod portretem mała tarczka w złotej ramce.
static func _jan_field(x: int, y: int, size: Vector2i) -> Color:
	var half := Vector2(6, 5) if size.x >= ROUND_BIG else Vector2(3, 3)
	var at := Vector2(absf(x + 0.5 - size.x / 2.0), absf(y - size.y * 0.86))
	if at.x < half.x and at.y < half.y:
		return Palette.THATCH[2] if at.x > half.x - 1.0 or at.y > half.y - 1.0 else Palette.AGE_V_ACCENT
	return Palette.AGE_III_ACCENT if x < size.x / 2 else Palette.ROOF_TILE_RED[1]


## Środek okrągłej tarczy w prostokącie w×h: tarcza na całą szerokość stoi przy dolnym brzegu.
static func _round_center(w: int, h: int) -> Vector2:
	return Vector2(w / 2.0 - 0.5, h - w / 2.0 - 0.5)


## Okrągła tarcza wikinga: obrys, stalowa obręcz (duża ma nity), kliny w dwóch barwach, u dużej z deskami, i umbo
## przy dolnym brzegu, widoczne pod portretem. Obręcz jest stalowa w każdej epoce.
static func _round_shield(set_id: int, size: Vector2i) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var jarl := set_id == VIKING_FIRST
	# [pole, deska] jasnego i ciemnego klina
	var light: Array[Color] = [Palette.ACCENT, Palette.ROOF_TILE_RED[1]]
	var dark: Array[Color] = [Palette.TIMBER[0], Palette.SHADOW]
	if not jarl:
		light = [Palette.THATCH[1], Palette.THATCH[0]]
		dark = [Palette.AGE_II_ACCENT, Palette.WATER[0]]
	var big := size.x >= ROUND_BIG
	var r := size.x / 2.0
	var c := _round_center(size.x, size.y)
	var boss_r := 5.0 if big else 3.0
	var boss := Vector2(c.x, size.y - (8.5 if big else 4.5))
	for y in size.y:
		for x in size.x:
			var p := Vector2(x, y) - c
			var d := p.length()
			if d > r:
				continue
			var b := Vector2(x, y) - boss
			var col: Color
			if b.length() <= boss_r:
				col = _boss_color(b, boss_r)
			elif d > r - 1.0:
				col = Palette.SHADOW
			elif d > r - 2.0:
				col = Palette.GREY_STONE[3] if p.x + p.y < 0.0 else Palette.GREY_STONE[1]
			elif big and d > r - 3.0:
				col = Palette.GREY_STONE[0]
			else:
				var wedge: Array[Color] = light if _arc_part(p, WEDGES) % 2 == 0 else dark
				col = wedge[1] if big and x % 6 == 2 else wedge[0]
			img.set_pixel(x, y, col)
	if big:
		for i in RIVETS:
			var at := Vector2i((c + Vector2.from_angle(TAU * i / RIVETS) * (r - 2.5)).round())
			if Vector2(at).distance_to(boss) > boss_r:
				img.set_pixelv(at, Palette.INK)
	return img


## Kolor umba w punkcie `p` od jego środka: obrys i stal ze światłem z lewej góry.
static func _boss_color(p: Vector2, r: float) -> Color:
	if p.length() > r - 1.0:
		return Palette.SHADOW
	if p.x + p.y < -1.0:
		return Palette.GREY_STONE[3]
	return Palette.GREY_STONE[2] if p.x + p.y < 2.0 else Palette.GREY_STONE[0]


## Który z `parts` równych wycinków koła zawiera kierunek `p` (od środka).
static func _arc_part(p: Vector2, parts: int) -> int:
	return mini(int((p.angle() + PI) / TAU * parts), parts - 1)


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
	if is_paid(set_id):
		PaidBanners.frame(img, set_id - PAID_FIRST)
		return
	if is_tester(set_id):
		TesterLooks.frame(img, set_id - TESTER_FIRST)
		return
	if is_desert(set_id):
		DesertLooks.frame(img, set_id - DESERT_FIRST)
		return
	if is_crusader(set_id):
		CrusaderLooks.frame(img)
		return
	if is_japan(set_id):
		JapanLooks.frame(img, set_id - JAPAN_FIRST)
		return
	if comes_with_ruler(set_id):
		_braid_frame(img, set_id)
		return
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


## Ramka zestawu wikinga, Mieszka albo Jana: obrys, pierścień z trzech tonów na zmianę jak plecionka i guz na każdym skosie.
static func _braid_frame(img: Image, set_id: int) -> void:
	var strands: Array[Color] = [Palette.ACCENT, Palette.STONE[2], Palette.ROOF_TILE_RED[0]]
	var stud := Palette.STONE[2]
	if set_id == MIESZKO_SET:
		strands = [Palette.THATCH[1], Palette.ACCENT, Palette.THATCH[2]]
		stud = Palette.THATCH[2]
	elif set_id == JAN_SET:
		strands = [Palette.THATCH[2], Palette.THATCH[1], Palette.AGE_III_ACCENT]
		stud = Palette.INK
	elif set_id != VIKING_FIRST:
		strands = [Palette.THATCH[2], Palette.INK, Palette.AGE_II_ACCENT]
		stud = Palette.THATCH[2]
	var c := (PortraitArt.SIZE - 1) / 2.0
	for y in PortraitArt.SIZE:
		for x in PortraitArt.SIZE:
			var v := Vector2(x - c, y - c)
			var d := v.length()
			if d > c - 0.5 and d <= c + 0.5:
				img.set_pixel(x, y, Palette.SHADOW)
			elif d > c - 1.5 and d <= c - 0.5:
				img.set_pixel(x, y, strands[_arc_part(v, BRAID) % strands.size()])
	for s: Vector2i in [Vector2i(3, 3), Vector2i(18, 3), Vector2i(3, 18), Vector2i(18, 18)]:
		img.set_pixelv(s, stud)


## Portret władcy `ruler_id` w wariancie `variant` z ramką zestawu `set_id` (valid).
static func portrait_image(ruler_id: String, set_id: int, variant: int = 0) -> Image:
	var img := PortraitArt.ruler_image(ruler_id, variant)
	frame(img, set_id)
	return img


## Portret władcy do rysowania: z ramką zestawu `set_id`, a gdy klient go nie zna, zwykły (PortraitArt).
static func portrait_texture(ruler_id: String, set_id: int, variant: int = 0) -> ImageTexture:
	if not valid(set_id):
		return PortraitArt.ruler_texture(ruler_id, variant)
	var v := PortraitArt.known_variant(ruler_id, variant)
	var key := "%s:%d:%d" % [ruler_id, set_id, v]
	if not _portraits.has(key):
		_portraits[key] = ImageTexture.create_from_image(portrait_image(ruler_id, set_id, v))
	return _portraits[key]
