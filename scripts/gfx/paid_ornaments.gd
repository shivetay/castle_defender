class_name PaidOrnaments
extends RefCounted
## Płatne ozdoby pod portretem (#1069, ADR 0241): id od PortraitOrnaments.PAID_FIRST, 20 zwykłych i 6 wikingów.
## Każda to dwa skrzyżowane przedmioty opisane kolorem punktu w układzie przedmiotu (_paint) w skali dużego rysunku;
## mały rozmiar próbkuje kilka punktów na piksel, żeby drzewca nie znikały. Barwy z Palette.DECO.
@warning_ignore_start("integer_division")

const COUNT := 26
## Ozdoby: nazwa jak w katalogu `cosmetic_items` i rodzaj przedmiotu.
const ITEMS: Array[Array] = [
	["Miecze", "sword"], ["Szable", "sabre"], ["Berdysze", "bardiche"], ["Halabardy", "halberd"],
	["Buzdygany", "mace"], ["Kiścienie", "flail"], ["Młoty wojenne", "hammer"], ["Trójzęby", "trident"],
	["Strzały", "arrow"], ["Kopie turniejowe", "lance"], ["Pochodnie", "torch"], ["Klucze do bram", "key"],
	["Berła", "sceptre"], ["Gęsie pióra", "quill"], ["Gałązki laurowe", "laurel"], ["Kłosy zboża", "wheat"],
	["Kości", "bone"], ["Muszkiety", "musket"], ["Kosy", "scythe"], ["Orle skrzydła", "wing"],
	["Brodate topory", "beard_axe"], ["Młoty Thora", "mjolnir"], ["Smocze dzioby", "prow"], ["Włócznie runiczne", "rune_spear"],
	["Wiosła drakkaru", "oar"], ["Okrągłe tarcze", "round_shield"],
]
## Wysokość rysunku, w której liczą się wymiary przedmiotów (PortraitOrnaments.LARGE).
const SCALE_H := 36.0
## Próbek na bok piksela w małym rozmiarze i ile z nich musi trafić w przedmiot.
const SAMPLES := 3
const SAMPLES_MIN := 3
## Najdalej od osi sięga przedmiot (kosa) z zapasem na mały rozmiar.
const REACH := 17.0
## Odstęp górnego końca od brzegu obrazka (reszta: MARGIN_DEFAULT).
const MARGIN: Dictionary[String, float] = {"sword": 2.0, "sabre": 3.0, "arrow": 3.0, "lance": 2.0, "quill": 6.0, "laurel": 6.0, "wheat": 4.0, "bone": 4.0,
		"musket": 3.0, "torch": 6.0, "key": 6.0, "sceptre": 5.0, "trident": 6.0, "wing": 3.0, "scythe": 5.0,
		"beard_axe": 8.0, "mjolnir": 9.0, "prow": 12.0, "rune_spear": 4.0, "oar": 6.0, "round_shield": 9.0}
const MARGIN_DEFAULT := 8.0
## Głowa smoka (r czerwień, g złoto, y oko, c paszcza, w kły); rysunek patrzy w lewo, w grze na zewnątrz.
const DRAGON: Array[String] = ["....g..g....", "...ggg.gg...", "..rrrrrrrg..", ".rryyrrrrrg.", "rrrrrrrrrrg.", "rrrrrrrrrrrg", "w.wccrrrrrrg", "ccccc.rrrrrg", "rrrrr.rrrrrg", ".rrr..rrrrg."]
const DRAGON_COLORS: Dictionary[String, String] = {"r": "red", "g": "gold", "y": "yellow", "c": "dcrimson", "w": "white"}


static func name_of(i: int) -> String:
	return ITEMS[i][0]


## Ozdoba `i` w rozmiarze `size`: lewy przedmiot pod spodem, prawy na wierzchu, każdy z obrysem.
static func image(i: int, size: Vector2i) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var kind: String = ITEMS[i][1]
	for side: int in [-1, 1]:
		var layer := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		_item(layer, kind, side)
		if kind == "prow":
			_dragon(layer, side)
		PortraitOrnaments._outline(layer)
		_close_edges(layer)
		img.blend_rect(layer, Rect2i(Vector2i.ZERO, size), Vector2i.ZERO)
	return img


## Obrys na brzegu obrazka tam, gdzie wzór do niego sięga: nic nie wygląda na ucięte.
static func _close_edges(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		var step := 1 if y == 0 or y == h - 1 else w - 1
		for x in range(0, w, step):
			if img.get_pixel(x, y).a > 0.0:
				img.set_pixel(x, y, Palette.SHADOW)


static func _dragon(img: Image, side: int) -> void:
	var s := img.get_height() / SCALE_H
	for y in int(DRAGON.size() * s):
		for x in int(12 * s):
			var k := DRAGON[int(y / s)][int(x / s)]
			if k == ".":
				continue
			var px := x if side < 0 else img.get_width() - 1 - x
			img.set_pixel(px + (1 if side < 0 else -1), y + 1, Palette.DECO[DRAGON_COLORS[k]])


## Przedmiot `kind` strony `side`: d = odległość od górnego końca w dół, o = na zewnątrz (skala SCALE_H).
static func _item(img: Image, kind: StringName, side: int) -> void:
	var s := img.get_height() / SCALE_H
	var ends := PortraitOrnaments._ends(img, side, Vector2(MARGIN.get(kind, MARGIN_DEFAULT) as float * s, 3.5 * s), 1.5)
	var dirs := PortraitOrnaments._axes_of(ends, side)
	var n := ends[0].distance_to(ends[1]) / s
	var small := s < 0.9
	for y in img.get_height():
		for x in img.get_width():
			var p := (Vector2(x, y) - ends[1]) / s
			var d := -p.dot(dirs[0])
			var o := p.dot(dirs[1])
			if absf(o) > REACH or d < -REACH / 2.0 or d > n + REACH / 2.0:
				continue  # daleko od przedmiotu
			var tone := _sampled(kind, d, o, 1.0 / s, dirs, n) if small else _paint(kind, d, o, n)
			if not tone.is_empty():
				img.set_pixel(x, y, Palette.DECO[tone])


## Najczęstsza barwa z SAMPLES×SAMPLES punktów piksela o boku `size` wokół (d, o); pusta, gdy przedmiot zajmuje
## go za mało.
static func _sampled(kind: StringName, d: float, o: float, size: float, dirs: Array[Vector2], n: float) -> String:
	var tones: PackedStringArray = []
	for j in SAMPLES:
		for i in SAMPLES:
			var p := (Vector2(i + 0.5, j + 0.5) / SAMPLES - Vector2(0.5, 0.5)) * size
			var tone := _paint(kind, d - p.dot(dirs[0]), o + p.dot(dirs[1]), n)
			if not tone.is_empty():
				tones.append(tone)
	if tones.size() < SAMPLES_MIN:
		return ""
	var best := tones[0]
	for tone in tones:
		if tones.count(tone) > tones.count(best):
			best = tone
	return best


## Drzewce: jasny i ciemny ton, promień `r`; pusty kolor poza nim.
static func _shaft(d: float, o: float, n: float, a: String = "lwood", b: String = "wood", r: float = 1.1) -> String:
	if d < 0.0 or d > n or absf(o) > r:
		return ""
	return a if o < 0.1 else b


## Barwa (klucz Palette.DECO) punktu przedmiotu `k` długości `n`; pusta poza nim.
static func _paint(k: StringName, d: float, o: float, n: float) -> String:
	var ao := absf(o)
	match k:
		&"sword":
			var hilt := n - 9.0
			if d > hilt and d < hilt + 2.2 and ao < 5.0: return "gold"
			if d >= hilt + 2.0 and d < n - 1.5 and ao < 1.0: return "wood" if int(d) % 2 == 0 else "dwood"
			if d >= n - 2.0 and d < n + 1.5 and ao < 1.8: return "gold"
			if d > -1.0 and d <= hilt and ao < minf(1.9, 0.3 + (d + 1.0) * 0.4): return "white" if o < -0.4 else ("grey" if o < 0.6 else "steel")
		&"sabre":
			var bend := 5.0 * sin(clampf(d / n, 0.0, 1.0) * PI)
			var q := o - bend * 0.7
			if d > n - 8.0 and d < n - 6.0 and absf(q) < 4.0: return "gold"
			if d >= n - 6.0 and d < n and absf(q) < 1.1: return "crimson"
			if d > 0.0 and d <= n - 8.0 and absf(q) < minf(1.7, 0.3 + d * 0.25): return "white" if q > 0.4 else "grey"
		&"bardiche":
			if d > 0.0 and d < 17.0:
				var edge := 6.5 * sin(clampf((d + 2.0) / 19.0, 0.0, 1.0) * PI) + 0.8
				if o > 0.8 and o < edge: return "white" if o > edge - 1.4 else "grey"
			return _shaft(d, o, n)
		&"halberd":
			if d < 6.0 and d > -3.0 and ao < 0.4 + (d + 3.0) * 0.18: return "steel"
			if d >= 6.0 and d < 14.0:
				if o > 0.8 and o < 6.5 - absf(d - 10.0) * 0.4: return "white" if o > 5.0 - absf(d - 10.0) * 0.4 else "grey"
				if o < -0.8 and o > -5.5 + absf(d - 9.0) * 1.8: return "steel"
			return _shaft(d, o, n, "crimson" if d > 14.0 and d < 17.0 else "lwood")
		&"mace":
			var r := Vector2(d - 4.5, o).length()
			if r < 5.2:
				if r > 3.6: return "gold" if int((atan2(o, d - 4.5) + PI) / TAU * 16.0) % 2 == 0 else ""
				return "yellow" if o < -0.5 else "gold" if r < 2.5 else "dgold"
			return _shaft(d, o, n, "steel", "dgrey")
		&"flail":
			var r := Vector2(d - 10.0, o - 7.0).length()
			if r < 3.6: return "steel" if o < 6.5 else "dgrey"
			if r < 5.0 and int((atan2(o - 7.0, d - 10.0) + PI) / TAU * 12.0) % 2 == 0: return "steel"
			if d > -1.0 and d < 7.0 and absf(o - clampf(d * 1.2 + 0.5, 0.0, 7.0)) < 0.9: return "grey" if int(d * 2.0) % 2 == 0 else "dgrey"
			return _shaft(d, o, n)
		&"hammer":
			if d > 2.0 and d < 8.5:
				if o > 0.5 and o < 6.0: return "white" if o > 4.6 else ("grey" if d < 5.5 else "dgrey")
				if o < -0.5 and o > -6.5 + absf(d - 4.5) * 2.0: return "steel"
			if d > -2.0 and d <= 2.0 and ao < 0.8: return "steel"
			return _shaft(d, o, n)
		&"trident":
			if d > -2.0 and d < 9.0:
				if ao < 0.9: return "gold"
				if absf(ao - 4.5) < 0.9 and d < 8.0: return "gold" if o < 0.0 else "dgold"
			if d >= 7.0 and d < 9.5 and ao < 5.0: return "dgold"
			if d > -1.0 and d < 1.0 and ao > 3.0 and ao < 6.2: return "gold"
			return _shaft(d, o, n, "blue", "dblue")
		&"arrow":
			if d > -2.0 and d < 6.0 and ao < (d + 2.0) * 0.42: return "white" if o < 0.0 else "grey"
			if d > n - 11.0 and d < n - 2.0 and ao < 3.6 - absf(d - n + 6.0) * 0.25 and ao > 0.6: return "crimson" if int(d) % 3 != 0 else "white"
			return _shaft(d, o, n, "lwood", "wood", 0.8)
		&"lance":
			if d > n - 11.0 and d < n - 7.0 and ao < 1.0 + (d - n + 11.0) * 0.9: return "gold" if o < 0.0 else "dgold"
			if d > 0.0 and d < n and ao < 0.6 + d / n * 1.4: return "crimson" if posmod(int(d + o), 8) < 4 else "white"
		&"torch":
			if d < 10.0:
				var fr := 4.2 * sin(clampf((d + 3.0) / 13.0, 0.0, 1.0) * PI) + 0.4 * sin(d * 2.0)
				if ao < fr: return "yellow" if ao < fr * 0.4 and d > 2.0 else ("orange" if ao < fr * 0.75 else "crimson")
				return ""
			if d < 14.0 and ao < 2.6: return "dgrey" if int(d) % 2 == 0 else "steel"
			return _shaft(d, o, n, "lwood", "wood", 1.4)
		&"key":
			var r := Vector2(d - n + 4.0, o).length()
			if r < 4.6: return ("gold" if o < 0.0 else "dgold") if r > 2.2 else ""
			if d > 1.0 and d < 9.0 and o > 0.5 and o < 5.5 and not (d > 4.2 and d < 5.8): return "gold"
			return _shaft(d, o, n - 7.0, "yellow", "dgold", 1.2)
		&"sceptre":
			var r := Vector2(d - 4.0, o).length()
			if d < 0.5 and d > -3.0 and (ao < 0.8 or (absf(d + 1.0) < 0.8 and ao < 2.0)): return "gold"
			if r < 4.0: return "white" if r < 3.0 and o < -1.0 and d < 4.0 else "crimson"
			if r < 5.0: return "gold"
			if posmod(int(d), 8) == 2 and ao < 2.2 and d > 8.0 and d < n: return "yellow"
			return _shaft(d, o, n, "gold", "dgold", 1.0)
		&"quill":
			if d > 0.0 and d < n - 9.0:
				var fw := 5.0 * sin(clampf(d / (n - 9.0) * 0.9 + 0.08, 0.0, 1.0) * PI)
				if ao < 0.5: return "straw"
				if ao < fw and posmod(int(d - ao), 6) != 0: return "white" if o < 0.0 else "steel"
			return _shaft(d, o, n, "straw", "dgold", 0.7) if d > n - 10.0 else ""
		&"laurel":
			if d < n - 5.0:
				var k2 := fposmod(d - ao * 0.9, 6.0) - 3.0
				if ao > 0.6 and ao < 5.6 and absf(k2) < 1.9 * sin(clampf((ao - 0.4) / 5.4, 0.0, 1.0) * PI): return "lime" if k2 > 0.0 else "green"
			return _shaft(d, o, n, "wood", "dwood", 0.7)
		&"wheat":
			if d > -1.0 and d < 17.0:
				var k3 := fposmod(d - ao * 0.8, 4.0) - 2.0
				if ao < 3.6 and absf(k3) < 1.5: return "yellow" if o < 0.0 else "gold"
				if ao < 5.0 and ao > 3.4 and absf(k3) < 0.5: return "straw"
				return ""
			return _shaft(d, o, n, "straw", "dgold", 0.8)
		&"bone":
			for e: float in [1.5, n - 1.5]:
				for t: float in [-2.2, 2.2]:
					if Vector2(d - e, o - t).length() < 2.6: return "white" if o < 1.0 else "sand"
			return _shaft(d, o, n, "white", "sand", 1.6)
		&"musket":
			if d > n - 13.0 and d < n + 1.0 and o > -1.6 and o < 1.4 + (d - n + 13.0) * 0.28: return "lwood" if o < 0.8 else "wood"
			if d > n - 16.0 and d < n - 12.0 and o < 0.0 and o > -3.4: return "gold"
			if d > 0.0 and d <= n - 13.0:
				if ao < 0.9: return "steel" if o < 0.0 else "dgrey"
				if d > 7.0 and o >= 0.9 and o < 1.9: return "wood"
		&"scythe":
			if d > -3.0 and d < 9.0 and o > -0.5 and o < 14.0:
				var arc := 0.045 * o * o
				if d > arc - 1.0 and d < arc + 3.6 - o * 0.22: return "white" if d > arc + 1.8 - o * 0.2 else "grey"
			return _shaft(d, o, n)
		&"beard_axe":
			if d > 0.5 and d < 14.0 and o > 0.6 and o < 8.0:
				# ostrze szerokie na zewnątrz, z brodą opadającą w dół
				var low := 6.0 + maxf(0.0, o - 2.0) * 1.35
				if d > 2.6 - o * 0.25 and d < low: return "white" if o > 6.4 else ("grey" if d < 7.0 else "steel")
			if d > 1.0 and d < 6.5 and o <= 0.6 and o > -2.2: return "dgrey"
			if d > n - 9.0 and d < n - 2.0 and ao < 1.4: return "crimson" if int(d) % 2 == 0 else "dcrimson"
			return _shaft(d, o, n)
		&"mjolnir":
			if d > 0.0 and d < 9.0 and ao < 7.5 - maxf(0.0, d - 6.5):
				if d < 1.2 or ao > 6.2: return "white" if o < 0.0 else "grey"
				if absf(d - 4.5) + ao < 2.6: return "gold"
				return "steel" if d < 5.0 else "dgrey"
			if d >= n - 3.0 and d < n + 1.0 and ao < 2.2: return "gold"
			return _shaft(d, o, n, "lwood" if int(d) % 3 != 0 else "gold", "wood", 1.3)
		&"prow":
			# szyja; głowę dokleja image()
			if d > -3.0 and d < n and ao < 2.6: return "gold" if posmod(int(d), 5) == 0 else ("red" if o > 0.0 else "dred")
		&"rune_spear":
			if d > -2.0 and d < 11.0:
				var leaf := 3.4 * sin(clampf((d + 2.0) / 13.0, 0.0, 1.0) * PI) + 0.2
				if ao < leaf: return "ice" if ao < 0.6 and int(d) % 3 != 0 else ("white" if o < 0.0 else "grey")
			if d >= 11.0 and d < 13.0 and ao < 3.4: return "gold"
			if d > 16.0 and d < n - 4.0 and ao < 1.6 and posmod(int(d), 5) == 0: return "ice"
			return _shaft(d, o, n)
		&"oar":
			if d > -1.0 and d < 17.0 and ao < minf(4.2, 1.0 + (17.0 - d) * 0.6) and ao < 3.0 + d * 1.2: return "crimson" if posmod(int(d), 6) < 3 else "white"
			if d > n - 2.0 and d < n + 1.0 and ao < 2.0: return "wood"
			return _shaft(d, o, n, "lwood", "wood", 1.3)
		&"round_shield":
			var v2 := Vector2(d - 9.0, o)
			var r2 := v2.length()
			if r2 < 2.4: return "white" if o < 0.0 and d < 9.0 else "steel"
			if r2 < 3.2: return "coal"
			if r2 < 8.6: return "crimson" if (d < 9.0) == (o < 0.0) else "white"
			if r2 < 9.8: return "gold" if o < 0.0 else "dgold"
			return _shaft(d, o, n)
		&"wing":
			if d > 0.0 and d < n - 3.0:
				var w2 := 9.0 * pow(clampf(1.0 - d / n, 0.0, 1.0), 0.6)
				if o > -2.0 and o < w2 - fposmod(d + o * 0.6, 5.0) * 0.7:
					if o < 0.5: return "gold"
					return "dgold" if fposmod(d + o * 0.6, 5.0) < 1.0 else ("white" if o < w2 * 0.55 else "straw")
			if d >= n - 3.0 and d < n and ao < 1.5: return "gold"
	return ""
