class_name PortraitOrnaments
extends RefCounted
## Ozdoby pod portretem władcy (#60, ADR 0158): dwa przedmioty skrzyżowane pod ostrzem tarczy (wariant B
## z makiety). Rysują się na tarczy, a pod portretem: szeroki dół chorągwi ich nie zasłania. Górne końce wystają
## po bokach dolnej części tarczy, a dolne pod ostrzem.
## Id: 0 rogi, 1 flagi, 2 trąby, 3 topory Jarla, 4 włócznie Konunga (#1212), 5 miecze Mieszka i 6 skrzydła
## husarskie Jana (#1352); ozdoby 3..6 gracz dostaje razem z władcą. Id 7..32 to płatne
## ozdoby (#1069, PaidOrnaments), 33..35 ozdoby władców testerów (#1390, TesterLooks), 36 i 37 ozdoby
## władców pustyni (#1406, DesertLooks), 38 i 39 krzyżowców (#1428, CrusaderLooks),
## a 40 i 41 władców Japonii (#1452, JapanLooks). Inne id (przyszłe) się nie rysują. Płat flag i chorągiewka trąb mają
## kolor pokazanego zestawu portretu (PortraitSets.colors: ligi albo barwa zestawu ze sklepu), a bez zestawu kolor
## proporca epoki.

## Obrys SHADOW, światło z lewej góry. Rysunek liczy się w rozmiarze docelowym (bez skalowania) i leży w cache
## jako tekstura na rodzaj, rozmiar, zestaw i epokę.
@warning_ignore_start("integer_division")

enum Kind { HORNS, FLAGS, TRUMPETS, AXES, SPEARS, SWORDS, WINGS }

## Płatne ozdoby (#1069, ADR 0241): id PAID_FIRST + pozycja w PaidOrnaments.ITEMS.
const PAID_FIRST := 7
## Ozdoby władców testerów (#1390, ADR 0247): id TESTER_FIRST + pozycja w Rulers.TESTERS.
const TESTER_FIRST := PAID_FIRST + PaidOrnaments.COUNT
## Ozdoby władców pustyni (#1406, ADR 0250): id DESERT_FIRST + pozycja w Rulers.DESERT.
const DESERT_FIRST := TESTER_FIRST + TesterLooks.COUNT
## Ozdoby krzyżowców (#1428, ADR 0252): id CRUSADER_FIRST + pozycja w Rulers.CRUSADERS.
const CRUSADER_FIRST := DESERT_FIRST + DesertLooks.COUNT
## Ozdoby władców Japonii (#1452, ADR 0254): id JAPAN_FIRST + pozycja w Rulers.JAPAN.
const JAPAN_FIRST := CRUSADER_FIRST + CrusaderLooks.COUNT
## Ile ozdób umie narysować klient.
const COUNT := JAPAN_FIRST + JapanLooks.COUNT
## Ozdoby z płatem w kolorze zestawu albo epoki; reszta ma jedną teksturę na rozmiar.
const WITH_CLOTH: Array[int] = [Kind.FLAGS, Kind.TRUMPETS]
## Ozdoby władców na jeden zamek w kolejności Rulers.CASTLE_RULERS.
const RULER: Array[int] = [Kind.AXES, Kind.SPEARS, Kind.SWORDS, Kind.WINGS, TESTER_FIRST, TESTER_FIRST + 1,
		TESTER_FIRST + 2, DESERT_FIRST, DESERT_FIRST + 1, CRUSADER_FIRST, CRUSADER_FIRST + 1,
		JAPAN_FIRST, JAPAN_FIRST + 1]
## Bez ozdoby.
const NONE := -1
## Rozmiary: pod tarczą okienka władcy (52×64), na kafelku wyboru i pod tarczą karty celu (28×32).
const LARGE := Vector2i(84, 36)
const TILE := Vector2i(32, 16)
const CARD := Vector2i(30, 10)
## O ile px dolne końce ozdoby wychodzą pod dolną krawędź tarczy (okienko władcy i karta celu).
const LARGE_DROP := 8
const CARD_DROP := 2
## Nazwy ozdób 0..PAID_FIRST-1 jak w katalogu `cosmetic_items` (indeks = id).
const NAMES: Array[String] = ["Skrzyżowane rogi", "Skrzyżowane flagi", "Skrzyżowane trąby",
		"Skrzyżowane topory", "Skrzyżowane włócznie", "Skrzyżowane miecze", "Skrzydła husarskie"]
## Wiersz skrzyżowania jako część wysokości obrazka.
const CROSS := 0.78
## Ile punktów łamanej na przedmiot.
const SAMPLES := 48

static var _textures: Dictionary[String, ImageTexture] = {}


## Czy `id` to ozdoba, którą klient umie narysować.
static func valid(id: int) -> bool:
	return id >= 0 and id < COUNT


## Czy `id` to płatna ozdoba (PaidOrnaments).
static func is_paid(id: int) -> bool:
	return id >= PAID_FIRST and id < TESTER_FIRST


## Polska nazwa ozdoby `id` (valid).
static func name_of(id: int) -> String:
	if id >= JAPAN_FIRST:
		return JapanLooks.ORNAMENT_NAMES[id - JAPAN_FIRST]
	if id >= CRUSADER_FIRST:
		return CrusaderLooks.ORNAMENT_NAMES[id - CRUSADER_FIRST]
	if id >= DESERT_FIRST:
		return DesertLooks.ORNAMENT_NAMES[id - DESERT_FIRST]
	if id >= TESTER_FIRST:
		return TesterLooks.ORNAMENT_NAMES[id - TESTER_FIRST]
	return NAMES[id] if id < PAID_FIRST else PaidOrnaments.name_of(id - PAID_FIRST)


## Prostokąt ozdoby `size` pod tarczą `crest`: wyśrodkowany, dolne końce `drop` px pod tarczą.
static func rect_under(crest: Rect2, size: Vector2i, drop: int) -> Rect2:
	return Rect2(floorf(crest.get_center().x - size.x / 2.0), crest.end.y + drop - size.y, size.x, size.y)


## Płat flagi i chorągiewki: [jasny, ciemny] w kolorach zestawu `set_id` (ligi albo barwa zestawu ze sklepu), a bez
## zestawu proporzec epoki `age`.
static func cloth(set_id: int, age: int) -> Array[Color]:
	if PortraitSets.valid(set_id):
		return PortraitSets.colors(set_id)
	var flag: Color = Palette.FLAG_ACCENTS[clampi(age, 0, Palette.FLAG_ACCENTS.size() - 1)]
	return [flag, flag]


## Ozdoba `id` w rozmiarze `size` (przezroczyste tło, obrys SHADOW); nieznane id: pusty obraz.
static func image(id: int, size: Vector2i, set_id: int, age: int) -> Image:
	if is_paid(id):
		return PaidOrnaments.image(id - PAID_FIRST, size)
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	if not valid(id):
		return img
	if id >= TESTER_FIRST:
		for side: int in [-1, 1]:
			if id >= JAPAN_FIRST:
				JapanLooks.ornament(img, side, id - JAPAN_FIRST)
			elif id >= CRUSADER_FIRST:
				CrusaderLooks.ornament(img, side, id - CRUSADER_FIRST)
			elif id >= DESERT_FIRST:
				DesertLooks.ornament(img, side, id - DESERT_FIRST)
			else:
				TesterLooks.ornament(img, side, id - TESTER_FIRST)
		_outline(img)
		return img
	var colors := cloth(set_id, age)
	# lewy przedmiot pod spodem, prawy na wierzchu; dolny koniec przy środku, górny na zewnątrz
	for side: int in [-1, 1]:
		match id:
			Kind.HORNS:
				_horn(img, side)
			Kind.FLAGS:
				_flag(img, side, colors)
			Kind.TRUMPETS:
				_trumpet(img, side, colors)
			Kind.AXES:
				_axe(img, side)
			Kind.SPEARS:
				_spear(img, side)
			Kind.SWORDS:
				_sword(img, side)
			Kind.WINGS:
				_wing(img, side)
	_outline(img)
	return img


static func texture(id: int, size: Vector2i, set_id: int, age: int) -> ImageTexture:
	var cloth_kind := WITH_CLOTH.has(id)
	var s := set_id if cloth_kind and PortraitSets.valid(set_id) else -1
	var a := clampi(age, 0, Palette.FLAG_ACCENTS.size() - 1) if cloth_kind and s < 0 else 0
	var key := "%d:%d:%d:%d:%d" % [id, size.x, size.y, s, a]
	if not _textures.has(key):
		_textures[key] = ImageTexture.create_from_image(image(id, size, s, a))
	return _textures[key]


## Ozdoba `id` pod tarczą `crest` (rysować po tarczy, a przed portretem); nieznane id: nic.
static func draw_under(ci: CanvasItem, crest: Rect2, id: int, size: Vector2i, drop: int, set_id: int, age: int) -> void:
	if valid(id):
		ci.draw_texture(texture(id, size, set_id, age), rect_under(crest, size, drop).position)


## Ozdoba `id` w rozmiarze `size` na środku prostokąta `r` (kafelek wyboru).
static func draw_centered(ci: CanvasItem, r: Rect2, id: int, size: Vector2i, set_id: int, age: int) -> void:
	if valid(id):
		ci.draw_texture(texture(id, size, set_id, age), (r.get_center() - Vector2(size) / 2.0).floor())


# --- Rysunek -----------------------------------------------------------------------------------

## Punkt skrzyżowania w obrazku `img`: na środku, nisko (CROSS wysokości), więc dolne części są krótkie, a górne
## długie i wystają po bokach tarczy (jak skrzyżowane miecze pod tarczą).
static func _cross(img: Image) -> Vector2:
	return Vector2(img.get_width() / 2.0 - 0.5, roundf(img.get_height() * CROSS) - 0.5)


## Końce przedmiotu strony `side`: górny na zewnątrz po stronie `side`, `top` px od górnego rogu, dolny po
## przeciwnej stronie, `bottom` px nad dolnym brzegiem, na prostej przez punkt skrzyżowania.
static func _ends(img: Image, side: int, top: Vector2, bottom: float) -> PackedVector2Array:
	var c := _cross(img)
	var b := Vector2(c.x + side * (img.get_width() / 2.0 - 0.5 - top.x), top.y)
	var k := (b.x - c.x) / (c.y - b.y)
	var low := img.get_height() - 1 - bottom
	return PackedVector2Array([Vector2(c.x - k * (low - c.y), low), b])


static func _put(img: Image, x: int, y: int, col: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, col)


## Najbliższy punkt łamanej `pts` do `p`: (t od 0 do 1 wzdłuż łamanej, odległość, za końcem: 1, inaczej 0).
static func _nearest(p: Vector2, pts: PackedVector2Array) -> Vector3:
	var best := Vector3(0, INF, 0)
	var n := pts.size() - 1
	for i in n:
		var a := pts[i]
		var ab := pts[i + 1] - a
		var u := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := p.distance_to(a + ab * u)
		if d < best.y:
			var past := 1.0 if i == n - 1 and (p - a).dot(ab) > ab.length_squared() else 0.0
			best = Vector3((i + u) / n, d, past)
	return best


## Łamana wzdłuż łuku od `a` do `b` przedmiotu strony `side`, wygiętego o `bulge` px na zewnątrz (od tarczy).
static func _arc(a: Vector2, b: Vector2, side: int, bulge: float) -> PackedVector2Array:
	var dir := (b - a).normalized()
	var out_n := Vector2(dir.y, -dir.x) * -side
	var out := PackedVector2Array()
	for i in SAMPLES + 1:
		var t := float(i) / SAMPLES
		out.append(a.lerp(b, t) + out_n * bulge * 4.0 * t * (1.0 - t))
	return out


## Róg myśliwski: łuk wygięty w górę od ustnika przy środku do czary na zewnątrz, grubieje ku czarze; róg od
## ciemnego czubka do jasnej czary, jasna krawędź od góry, złoty ustnik i obręcz czary, w czarze ciemny otwór.
static func _horn(img: Image, side: int) -> void:
	var h := float(img.get_height())
	var big := h >= TILE.y
	var bell := maxf(1.5, h * 0.14)
	var ends := _ends(img, side, Vector2(bell + 1.5, bell + 1.0), 1.5)
	var pts := _arc(ends[0], ends[1], side, h * 0.12)
	for y in img.get_height():
		for x in img.get_width():
			var p := Vector2(x, y)
			var q := _nearest(p, pts)
			var t := q.x
			var r := 0.5 + (bell - 0.5) * pow(t, 1.8)
			if q.y > r:
				continue
			# strona światła: nad osią łuku
			var lit := p.y < pts[int(round(t * SAMPLES))].y
			var col: Color
			if q.z > 0.0:
				col = Palette.WOOD[0] if q.y < r - 1.0 else Palette.GOLD[1]
			elif big and t > 0.9:
				col = Palette.GOLD[1] if lit else Palette.GOLD[0]
			elif big and (t < 0.07 or absf(t - 0.55) < 0.03):
				col = Palette.GOLD[0]
			elif t < 0.35:
				col = Palette.WOOD[1] if lit else Palette.WOOD[0]
			elif t < 0.7:
				col = Palette.WOOD[2] if lit else Palette.WOOD[1]
			else:
				col = Palette.THATCH[1] if lit and q.y > r - 1.0 else (Palette.WOOD[3] if lit else Palette.WOOD[2])
			_put(img, x, y, col)


## Flaga: drzewce od środka do góry na zewnątrz ze złotym grotem; pod grotem płat w kolorze `colors` od drzewca
## na zewnątrz, z wcięciem jaskółczego ogona.
static func _flag(img: Image, side: int, colors: Array[Color]) -> void:
	var h := img.get_height()
	var ch := maxi(3, h / 4)
	var cw := maxi(4, h / 4)
	var ends := _ends(img, side, Vector2(cw + 1.5, 1.5), 1.5)
	var pts := PackedVector2Array([ends[0], ends[1]])
	var pole := 0.75 if h >= LARGE.y else 0.5
	for y in h:
		for x in img.get_width():
			var q := _nearest(Vector2(x, y), pts)
			if q.y <= pole and q.z == 0.0:
				_put(img, x, y, Palette.WOOD[3] if q.y < 0.3 else Palette.WOOD[2])
	var top := Vector2i(roundi(ends[1].x), roundi(ends[1].y))
	_put(img, top.x, top.y, Palette.GOLD[1])
	if h >= TILE.y:
		_put(img, top.x, top.y + 1, Palette.GOLD[0])
	var dx := (ends[1].x - ends[0].x) / (ends[1].y - ends[0].y)
	for k in ch:
		var y := top.y + 1 + k
		var x0 := roundi(ends[1].x + dx * (y - ends[1].y)) + side
		var notch := ch >= 4 and k > 0 and k < ch - 1
		for i in cw:
			if not (notch and i >= cw - 2):
				_put(img, x0 + side * i, y, colors[0] if k < (ch + 1) / 2 else colors[1])


## Trąba: prosta złota rura od ustnika przy środku do czary na zewnątrz; z jej górnej części zwisa mała
## chorągiewka w kolorze `colors` zakończona szpicem.
static func _trumpet(img: Image, side: int, colors: Array[Color]) -> void:
	var h := img.get_height()
	var flare := maxf(1.2, h * 0.11)
	var ends := _ends(img, side, Vector2(flare + 1.5, flare + 1.0), 1.5)
	var pts := PackedVector2Array([ends[0], ends[1]])
	var tube := 0.75 if h >= LARGE.y else 0.5
	for y in h:
		for x in img.get_width():
			var p := Vector2(x, y)
			var q := _nearest(p, pts)
			var r := tube + flare * clampf((q.x - 0.8) / 0.2, 0.0, 1.0)
			if q.y > r or q.z > 0.0:
				continue
			var axis := ends[0].lerp(ends[1], q.x)
			_put(img, x, y, Palette.GOLD[1] if p.y <= axis.y else Palette.GOLD[0])
	var bw := maxi(3, h / 5 + 1)
	var bh := maxi(3, h / 5 + 2)
	var at := ends[0].lerp(ends[1], 0.66)
	var x0 := roundi(at.x) - bw / 2
	var y0 := roundi(at.y) + 1
	for k in bh:
		for i in bw:
			if k == bh - 1 and i != bw / 2:
				continue
			_put(img, x0 + i, y0 + k, colors[0] if i < (bw + 1) / 2 else colors[1])


## Drzewce broni wikinga między `ends`, ze światłem z lewej góry; duże ma złote obejmy w górnej połowie.
static func _shaft(img: Image, ends: PackedVector2Array) -> void:
	var big := img.get_height() >= LARGE.y
	var r := 1.1 if big else 0.5
	for y in img.get_height():
		for x in img.get_width():
			var p := Vector2(x, y)
			var q := _nearest(p, ends)
			if q.y > r or q.z > 0.0:
				continue
			var axis := ends[0].lerp(ends[1], q.x)
			if big and q.x > 0.5 and int(q.x * 20.0) % 5 == 0:
				_put(img, x, y, Palette.GOLD[0])
			else:
				_put(img, x, y, Palette.WOOD[3] if p.x + p.y < axis.x + axis.y else Palette.WOOD[2])


## Kierunek od dolnego do górnego końca `ends` i prostopadły do niego na zewnątrz po stronie `side`.
static func _axes_of(ends: PackedVector2Array, side: int) -> Array[Vector2]:
	var along := (ends[1] - ends[0]).normalized()
	var across := Vector2(-along.y, along.x)
	return [along, across if across.x * side > 0.0 else -across]


## Topór brodaty Jarla: ostrze na zewnątrz, wąskie przy drzewcu, szerokie na krawędzi, z brodą w dół.
static func _axe(img: Image, side: int) -> void:
	var h := float(img.get_height())
	var ends := _ends(img, side, Vector2(h * 0.22 + 1.5, h * 0.08 + 1.5), 1.5)
	_shaft(img, ends)
	var dirs := _axes_of(ends, side)
	var length := h * 0.36
	var width := h * 0.30
	for y in img.get_height():
		for x in img.get_width():
			var p := Vector2(x, y) - ends[1]
			var down := -p.dot(dirs[0])
			var out := p.dot(dirs[1])
			if out < -0.8 or out > width:
				continue
			var k := clampf(out / width, 0.0, 1.0)
			var top := length * (0.16 - k * 0.22)
			var bottom := length * (0.42 + k * k * 0.55)
			if down < top or down > bottom:
				continue
			var col := Palette.GREY_STONE[2] if down < (top + bottom) / 2.0 else Palette.GREY_STONE[1]
			_put(img, x, y, Palette.GREY_STONE[3] if out > width - 1.6 else col)


## Włócznia Konunga: długi liściasty grot, jasny z jednej strony, i złota tuleja pod nim.
static func _spear(img: Image, side: int) -> void:
	var h := float(img.get_height())
	var ends := _ends(img, side, Vector2(2.5, 1.5), 1.5)
	_shaft(img, ends)
	var dirs := _axes_of(ends, side)
	var length := h * 0.34
	for y in img.get_height():
		for x in img.get_width():
			var p := Vector2(x, y) - ends[1]
			var down := -p.dot(dirs[0])
			var out := p.dot(dirs[1])
			if down >= -0.5 and down <= length:
				var half := h * 0.085 * sin(clampf(0.12 + down / length * 0.95, 0.0, 1.0) * PI)
				if absf(out) <= maxf(half, 0.5):
					_put(img, x, y, Palette.GREY_STONE[3] if out < 0.0 else Palette.GREY_STONE[1])
			elif down > length and down <= length + h * 0.06 and absf(out) <= 1.6:
				_put(img, x, y, Palette.GOLD[1])


## Miecz Mieszka: rękojeść u góry na zewnątrz ze złotą głowicą i jelcem, głownia schodzi pod tarczę. Brzeg obrazka zostaje
## na obrys.
static func _sword(img: Image, side: int) -> void:
	var k := img.get_height() / 26.0
	var ends := _ends(img, side, Vector2(1.5 + 3.0 * k, 1.5 + 2.0 * k), 1.5)
	var dirs := _axes_of(ends, side)
	var length := ends[0].distance_to(ends[1])
	for y in range(1, img.get_height() - 1):
		for x in range(1, img.get_width() - 1):
			var p := Vector2(x, y) - ends[1]
			var down := -p.dot(dirs[0])
			var out := p.dot(dirs[1])
			var a := absf(out)
			if down < -1.0 or down > length:
				continue
			if down < 2.0 * k and a <= 1.9 * k:
				_put(img, x, y, Palette.GOLD[1])
			elif down < 6.5 * k and a <= maxf(0.9 * k, 0.5):
				_put(img, x, y, Palette.WOOD[1])
			elif down >= 6.5 * k and down < 8.5 * k and a <= 5.0 * k:
				_put(img, x, y, Palette.GOLD[1] if down < 7.5 * k else Palette.GOLD[0])
			elif down >= 8.5 * k and a <= maxf(1.7 * k, 0.7):
				_put(img, x, y, Palette.GREY_STONE[3] if out < 0.0 else Palette.GREY_STONE[1])


## Skrzydło husarskie Jana: wygięta listwa w złocie i rząd białych piór na zewnątrz. Brzeg obrazka zostaje na obrys.
static func _wing(img: Image, side: int) -> void:
	var h := img.get_height()
	var w := img.get_width()
	var c := w / 2.0 - 0.5
	for y in range(1, h - 1):
		var t := 1.0 - float(y) / h
		var spine := w * (0.04 + 0.36 * pow(t, 0.75))
		var length := w * (0.06 + 0.05 * t)
		for x in range(1, w - 1):
			var out := (x - c) * side - spine
			var row := (y + int(out)) % 4
			if out >= -1.6 and out < 0.4:
				_put(img, x, y, Palette.GOLD[1] if out < -0.6 else Palette.WOOD[1])
			elif out >= 0.4 and out <= length and row != 3:
				_put(img, x, y, Palette.INK if row < 2 else Palette.STONE[2])


## Obrys SHADOW wokół nieprzezroczystych pikseli (sąsiedztwo czwórkowe).
static func _outline(img: Image) -> void:
	var src := img.duplicate() as Image
	for y in img.get_height():
		for x in img.get_width():
			if src.get_pixel(x, y).a > 0.0:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height() and src.get_pixelv(q).a > 0.0:
					img.set_pixel(x, y, Palette.SHADOW)
					break
