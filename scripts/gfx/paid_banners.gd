class_name PaidBanners
extends RefCounted
## Płatne chorągwie i okrągłe tarcze wikingów (#1069, ADR 0241): zestawy portretu od id PortraitSets.PAID_FIRST.
## Zestaw to kształt dołu, wzór pola w dwóch barwach, godło widoczne pod portretem, okucie i pierścień portretu.
## Barwy z Palette.DECO; rysunek nie zależy od epoki i nie trzyma stanu (cache tekstur ma PortraitSets).
@warning_ignore_start("integer_division")

## Liczba zestawów: 20 chorągwi i 6 tarcz wikingów.
const COUNT := 26
## Od tej szerokości tarcza ma godło, nity i grubszą listwę.
const BIG := 40

# Godła: # to piksel w barwie godła.
const LILY: Array[String] = ["....#....", "...###...", "...###...", ".#.###.#.", "###.#.###", "#..###..#", "..#.#.#..", "....#...."]
const MOON: Array[String] = ["..####..", ".###....", "###.....", "###.....", "###....#", ".######.", "..####.."]
const SUN: Array[String] = ["#...#...#", ".#.###.#.", "..#####..", "#########", "..#####..", ".#.###.#.", "#...#...#"]
const SKULL: Array[String] = [".#####.", "#######", "#..#..#", "#..#..#", "###.###", ".#####.", ".#.#.#."]
const ROSE: Array[String] = ["..##.##..", ".###.###.", ".##...##.", "...###...", ".##...##.", ".###.###.", "..##.##.."]
const ANCHOR: Array[String] = ["...#...", "..#.#..", "...#...", ".#####.", "...#...", "#..#..#", "##.#.##", ".#####."]
const OAK: Array[String] = ["...#...", ".##.##.", "#######", ".#####.", "#######", ".##.##.", "...#..."]
const BOLT: Array[String] = ["...###", "..###.", ".####.", "...##.", "..##..", ".##...", ".#...."]
const FLAKE: Array[String] = ["...#...", ".#.#.#.", "..###..", "#######", "..###..", ".#.#.#.", "...#..."]
const CROSS: Array[String] = ["..###..", "..###..", "#######", "#######", "..###..", "..###..", "..###.."]
const BEE: Array[String] = ["##.#.##", "#######", "..###..", ".#####.", "..###..", ".#####.", "...#..."]
const CROWN: Array[String] = ["#...#...#", "##.###.##", "#########", "#########", ".........", "#########"]
const RAVEN: Array[String] = ["..##.....", ".####....", "#######..", ".########", "...######", "...#.####", "..##...##"]
const TOWER: Array[String] = ["#.#.#.#", "#######", ".#####.", ".##.##.", ".#...#.", ".#...#.", "##...##"]
const STAR: Array[String] = ["...#...", "...#...", "#######", ".#####.", "..###..", ".##.##.", ".#...#."]
const CLAW: Array[String] = ["#..#..#", "#..#..#", "##.#.##", ".#####.", ".#####.", "..###.."]
const SWORD: Array[String] = ["...#...", "...#...", "...#...", "...#...", ".#####.", "...#...", "...#..."]
const HEART: Array[String] = [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."]
const EYE: Array[String] = ["..###..", ".#...#.", "#..#..#", ".#...#.", "..###.."]
const SHIP: Array[String] = ["...#####...", "...#####...", "...#####...", "#....#....#", "##...#...##", "###########", ".#########."]
const MJOLNIR: Array[String] = ["#######", "#######", "#######", "..###..", "...#...", "...#...", "..###.."]
const WOLF: Array[String] = ["#.....#", "##...##", "#######", "#.###.#", "#######", ".#####.", "..###..", "...#..."]
const SERPENT: Array[String] = ["..###......", ".##.##.....", "###.##...##", "....##..##.", "...##...##.", "..##....##.", "..##...##..", "...######.."]
const RUNE: Array[String] = ["#..#..#", "##.#.##", ".#####.", "..###..", "...#...", "...#...", "...#..."]
const HORSE: Array[String] = ["..#.#..", "..####.", ".#####.", "######.", "##.###.", "..####.", ".#####."]

## Zestawy: nazwa jak w katalogu `cosmetic_items`, dolny brzeg (disc: okrągła tarcza), wzór pola, jasny, ciemny,
## godło, barwa godła, okucie.
const ITEMS: Array[Array] = [
	["Królewska lilia", "ogive", "plain", "blue", "dblue", LILY, "gold", "gold"],
	["Płomień", "flames", "fade", "orange", "crimson", [], "yellow", "gold"],
	["Nocne niebo", "round", "stars", "navy", "dnavy", MOON, "white", "steel"],
	["Wschód słońca", "scallop", "rays", "gold", "orange", SUN, "white", "gold"],
	["Piracka czaszka", "rags", "plain", "dgrey", "black", SKULL, "white", "steel"],
	["Smocza łuska", "wing", "scales", "green", "dgreen", CLAW, "gold", "dgold"],
	["Orle pióra", "feathers", "pale", "white", "red", [], "gold", "gold"],
	["Róża ogrodów", "scallop", "plain", "crimson", "dcrimson", ROSE, "white", "gold"],
	["Morska fala", "wave", "barry", "blue", "white", ANCHOR, "gold", "steel"],
	["Szachownica", "square", "check", "red", "white", [], "gold", "steel"],
	["Kamienna baszta", "merlon", "bricks", "grey", "dgrey", TOWER, "white", "steel"],
	["Dębowy liść", "leaf", "bend", "lime", "green", OAK, "gold", "wood"],
	["Gronostaj", "fringe", "ermine", "white", "coal", CROWN, "gold", "gold"],
	["Burza", "zigzag", "bend", "dnavy", "navy", BOLT, "yellow", "steel"],
	["Lodowe sople", "icicles", "fade", "ice", "dice", FLAKE, "white", "steel"],
	["Rycerski krzyż", "ogive", "plain", "white", "sand", CROSS, "crimson", "steel"],
	["Plaster miodu", "point", "hex", "gold", "dgold", BEE, "coal", "wood"],
	["Pasy turniejowe", "tongues", "stripes", "sand", "brick", [], "gold", "gold"],
	["Koronny szkarłat", "fringe", "lozenge", "crimson", "dcrimson", CROWN, "gold", "gold"],
	["Kruk", "feathers", "plain", "violet", "purple", RAVEN, "white", "steel"],
	["Tarcza: drakkar", "disc", "wedges", "crimson", "white", SHIP, "gold", "steel"],
	["Tarcza: młot Thora", "disc", "quarters", "blue", "navy", MJOLNIR, "white", "steel"],
	["Tarcza: runy", "disc", "ring", "grey", "dgrey", RUNE, "crimson", "dgrey"],
	["Tarcza: wilk Fenrir", "disc", "swirl", "dgrey", "black", WOLF, "white", "steel"],
	["Tarcza: wąż morski", "disc", "scales", "green", "dgreen", SERPENT, "gold", "gold"],
	["Tarcza: kruk Odyna", "disc", "halves", "white", "dcrimson", RAVEN, "coal", "gold"],
]


static func name_of(i: int) -> String:
	return ITEMS[i][0]


## Barwy zestawu [jasny, ciemny], też na płat ozdoby (PortraitSets.colors).
static func colors(i: int) -> Array[Color]:
	return [_color(ITEMS[i][3]), _color(ITEMS[i][4])]


static func _color(tone: String) -> Color:
	return Palette.DECO[tone]


## Ciemniejszy ton barwy `tone` (cień obręczy, szpara między deskami).
static func _shade(tone: String) -> Color:
	return Palette.DECO[Palette.DECO_SHADES[tone]]


## Głębokość wycięcia od dołu (0..1 wysokości) w miejscu u.
static func _cut(kind: String, u: float) -> float:
	var a := absf(u * 2.0 - 1.0)
	match kind:
		"ogive": return 0.34 * a * a
		"round": return 0.36 * (1.0 - sqrt(maxf(0.0, 1.0 - a * a)))
		"point": return 0.30 * a
		"square": return 0.0
		"swallow": return 0.26 * (1.0 - a)
		"flames": return 0.05 + 0.24 * absf(sin(u * PI * 3.5)) * (0.6 + 0.4 * sin(u * 23.0))
		"scallop": return 0.13 * (1.0 - sqrt(maxf(0.0, 1.0 - pow(fposmod(u * 4.0, 1.0) * 2.0 - 1.0, 2.0)))) + 0.10 * a
		"rags": return [0.05, 0.17, 0.02, 0.24, 0.10, 0.03, 0.14, 0.28, 0.06, 0.19, 0.01, 0.12, 0.22][mini(12, int(u * 13.0))]
		"wing": return 0.30 * a * a + 0.14 * (1.0 - absf(fposmod(u * 4.0, 1.0) * 2.0 - 1.0)) * (0.3 + a)
		"feathers": return 0.22 * a + 0.10 * absf(fposmod(u * 7.0, 1.0) * 2.0 - 1.0)
		"wave": return 0.09 + 0.08 * sin(u * TAU * 2.0)
		"merlon": return 0.0 if int(u * 7.0) % 2 == 0 else 0.13
		"leaf": return 0.26 * a + 0.07 * absf(sin(u * PI * 5.0))
		"fringe": return 0.10 * a
		"zigzag": return 0.18 * absf(fposmod(u * 4.0 + 0.5, 1.0) * 2.0 - 1.0)
		"icicles": return [0.20, 0.04, 0.22, 0.14, 0.24, 0.0, 0.22, 0.10, 0.24, 0.02, 0.18][mini(10, int(u * 11.0))]
		"tongues": return 0.22 if fposmod(u * 5.0, 1.0) < 0.16 and u > 0.1 else 0.06 * a
	return 0.0


## Ile wierszy od góry zajmuje tarcza o dole `kind` w każdej kolumnie (raz na rysunek zamiast na piksel).
static func _lows(kind: String, w: int, h: int) -> PackedInt32Array:
	var out: PackedInt32Array = []
	for x in w:
		out.append(clampi(int(floorf(h * (1.0 - _cut(kind, (x + 0.5) / w)) + 0.5)), 0, h))
	return out


static func _inside(low: PackedInt32Array, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < low.size() and y < low[x]


static func _bit(rows: Array[String], x: int, y: int) -> bool:
	return y >= 0 and y < rows.size() and x >= 0 and x < rows[y].length() and rows[y][x] == "#"


## Pole: true = drugi kolor.
static func _field(pat: String, x: int, y: int, w: int, h: int) -> bool:
	var s := maxi(3, w / 8)
	match pat:
		"plain": return x > w * 0.62
		"pale": return x >= w / 2
		"fess": return y >= h / 2
		"fade": return y + ((x * 7) % 5) < h * 0.72
		"stars": return posmod(x * 7 + y * 11, 29) != 0
		"rays": return int((Vector2(x - w / 2.0, y - h * 0.75).angle() + PI) / TAU * 20.0) % 2 == 0
		"scales": return (posmod(y, 4) == 0 and posmod(x + (y / 4 % 2) * 3, 6) != 0) or (posmod(y, 4) == 1 and posmod(x + (y / 4 % 2) * 3, 6) == 0)
		"barry": return y / s % 2 == 1
		"check": return (x / s + y / s) % 2 == 1
		"bricks": return posmod(y, 5) == 4 or posmod(x + (y / 5 % 2) * 4, 8) == 0
		"bend": return x + y > (w + h) / 2
		"ermine": return posmod(y, 8) < 3 and posmod(x + (y / 8 % 2) * 4, 8) == 3
		"cross": return absi(x * 2 + 1 - w) <= w / 5
		"hex": return posmod(y, 5) == 4 or posmod(x + (y / 5 % 2) * 3, 6) == 0
		"stripes": return x / s % 2 == 1
		"runes": return _bit(["#.#.##..#.", "##..#.#.##", "#.#.##..#.", "#...#...#."], x % 12 - 1, y % 7 - 1)
		"lozenge": return (absi(posmod(x, 8) - 4) + absi(posmod(y, 8) - 4)) > 4
	return false


## Okrągła tarcza wikinga (jak PortraitSets._round_shield): obręcz z nitami, malowane deski, godło zamiast umba.
static func _disc(i: int, w: int, h: int) -> Image:
	var b: Array = ITEMS[i]
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var big := w >= BIG
	var r := w / 2.0
	var m := Vector2(r - 0.5, h - r - 0.5)
	var trim := _color(b[7])
	for y in h:
		for x in w:
			var p := Vector2(x, y) - m
			var d := p.length()
			if d > r:
				continue
			var col: Color
			if d > r - 1.0:
				col = Palette.SHADOW
			elif d > r - (3.0 if big else 2.0):
				col = trim if p.x + p.y < 0.0 else _shade(b[7])
			else:
				var second := false
				var turn := (p.angle() + PI) / TAU
				match b[2] as String:
					"wedges": second = int(turn * 8.0) % 2 == 0
					"quarters": second = (p.x > 0.0) != (p.y > 9.0 * r / 26.0)
					"ring": second = _field("runes", x, y, w, h)
					"swirl": second = int(fposmod(turn + d / r * 0.35, 1.0) * 6.0) % 2 == 0
					"scales": second = _field("scales", x, y, w, h)
					"halves": second = absf(p.x) > r * 0.52
				var tone: String = b[4] if second else b[3]
				col = _color(tone)
				if big and x % 6 == 2 and b[2] != "ring" and b[2] != "scales":
					col = _shade(tone)
			img.set_pixel(x, y, col)
	if big:
		for k in 12:
			img.set_pixelv(Vector2i((m + Vector2.from_angle(TAU * k / 12) * (r - 2.0)).round()), Palette.INK if b[7] != "gold" else _color("dgold"))
		var rows: Array[String] = []
		rows.assign(b[5] as Array)
		var rw: int = rows[0].length()
		var at := Vector2i((w - rw) / 2, h - 5 - rows.size())
		for y in range(-1, rows.size() + 1):
			for x in range(-1, rw + 1):
				if _bit(rows, x, y):
					img.set_pixelv(at + Vector2i(x, y), _color(b[6]))
				elif _bit(rows, x + 1, y) or _bit(rows, x - 1, y) or _bit(rows, x, y + 1) or _bit(rows, x, y - 1):
					img.set_pixelv(at + Vector2i(x, y), Palette.SHADOW if b[6] != "coal" else _color("straw"))
	return img


## Tarcza zestawu `i` w rozmiarze w×h.
static func image(i: int, w: int, h: int) -> Image:
	var b: Array = ITEMS[i]
	if b[1] == "disc":
		return _disc(i, w, h)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var low := _lows(b[1], w, h)
	var big := w >= BIG
	var trim := _color(b[7])
	var fringe: bool = b[1] == "fringe"
	var fh := (6 if big else 3) if fringe else 0
	for y in h:
		for x in w:
			if not _inside(low, x, y):
				continue
			var d := 4
			for k in range(1, 4):
				if not (_inside(low, x - k, y) and _inside(low, x + k, y) and _inside(low, x, y - k) and _inside(low, x, y + k)):
					d = k
					break
			var col := _color(b[4]) if _field(b[2], x, y, w, h) else _color(b[3])
			if fringe and not _inside(low, x, y + fh):
				col = trim if x % 2 == 0 else _color("dgold")
				if d == 1 and (x == 0 or x == w - 1):
					col = Palette.SHADOW
			elif d == 1:
				col = Palette.SHADOW
			elif d == 2 or (big and d == 3 and y < h / 2):
				col = trim
			img.set_pixel(x, y, col)
	var rows: Array[String] = []
	rows.assign(b[5] as Array)
	if not rows.is_empty() and big:
		var rw: int = rows[0].length()
		var x0 := (w - rw) / 2
		var y0 := h - rows.size() - 5
		if b[1] in ["rags", "scallop", "icicles", "feathers", "merlon", "zigzag", "wing", "wave", "leaf", "point"]:
			y0 -= 2
		if fringe:
			y0 -= 3
		if b[1] in ["rags", "icicles"]:
			y0 -= 3
		for y in range(-1, rows.size() + 1):
			for x in range(-1, rw + 1):
				if not _inside(low, x0 + x, y0 + y):
					continue
				if _bit(rows, x, y):
					img.set_pixel(x0 + x, y0 + y, _color(b[6]))
				elif _bit(rows, x + 1, y) or _bit(rows, x - 1, y) or _bit(rows, x, y + 1) or _bit(rows, x, y - 1):
					img.set_pixel(x0 + x, y0 + y, Palette.SHADOW if b[6] != "coal" else _color("straw"))
	return img


## Pierścień chorągwi na portrecie PortraitArt.SIZE: okucie z czterema odcinkami w barwie pola.
static func frame(img: Image, i: int) -> void:
	var trim := _color(ITEMS[i][7])
	var light := _color(ITEMS[i][3])
	var m := (PortraitArt.SIZE - 1) / 2.0
	for y in PortraitArt.SIZE:
		for x in PortraitArt.SIZE:
			var v := Vector2(x - m, y - m)
			var d := v.length()
			if d > m - 0.5 and d <= m + 0.5:
				img.set_pixel(x, y, Palette.SHADOW)
			elif d > m - 1.5 and d <= m - 0.5:
				img.set_pixel(x, y, light if int((v.angle() + PI) / TAU * 16.0) % 4 == i % 4 else trim)
