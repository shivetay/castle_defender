class_name CastleFlags
extends RefCounted
## Flagi zamku (#1069, ADR 0241): płat 13×9 na maszcie przy Dworze (CastleFlagView). Id jak w katalogu `cosmetic_items`:
## 0..19 wzory, 20..214 państwa (CountryFlags), 215..220 wikingowie. Inne id się nie rysują.
@warning_ignore_start("integer_division")

const NONE := -1
const PATTERNS := 20
const COUNTRY_FIRST := PATTERNS
const VIKING_FIRST := COUNTRY_FIRST + CountryFlags.COUNT
const VIKINGS := 6
const TOTAL := VIKING_FIRST + VIKINGS
## Obraz z masztem; płat zaczyna się w CLOTH_AT.
const SIZE := Vector2i(16, 18)
const CLOTH_AT := Vector2i(2, 1)
const CW := CountryFlags.W
const CH := CountryFlags.H
## Wzory, a po nich wikingowie: nazwa, krój, wzór, tło, rysunek (barwy z Palette.DECO).
const ITEMS: Array[Array] = [
	["Husarska", "swallow", "barry", "crimson", "white"], ["Czarna z czaszką", "rect", "skull", "coal", "white"],
	["Złoty krzyż", "rect", "cross", "dcrimson", "gold"], ["Biały krzyż", "swallow", "cross", "purple", "white"],
	["Szachownica", "rect", "check", "white", "coal"], ["Trójpas zielony", "rect", "barry", "green", "white"],
	["Płomienny jęzor", "flame", "fade", "yellow", "crimson"], ["Nocne niebo", "rect", "stars", "dnavy", "yellow"],
	["Słońce", "rect", "sun", "blue", "yellow"], ["Skos błękitny", "rect", "bend", "white", "blue"],
	["Proporzec czerwony", "pennon", "pale", "gold", "red"], ["Proporzec morski", "pennon", "barry", "blue", "white"],
	["Złote romby", "rect", "lozenge", "gold", "coal"], ["Krzyż ukośny", "rect", "saltire", "coal", "orange"],
	["Lodowa", "swallow", "fess", "ice", "blue"], ["Purpura z koroną", "swallow", "crown", "dcrimson", "gold"],
	["Leśna", "swallow", "pale", "green", "dgreen"], ["Cztery pola", "rect", "quarter", "red", "gold"],
	["Postrzępiona", "rags", "plain", "dgrey", "coal"], ["Cesarski orzeł", "rect", "eagle", "gold", "coal"],
	["Kruczy sztandar", "raven", "raven", "white", "coal"], ["Młot Thora", "swallow", "mjolnir", "navy", "steel"],
	["Żagiel drakkaru", "rect", "sail", "white", "crimson"], ["Wilk Fenrir", "rags", "wolf", "black", "white"],
	["Runa", "swallow", "rune", "dgreen", "gold"], ["Wąż morski", "pennon", "serpent", "dblue", "gold"],
]

static var _textures: Dictionary[int, ImageTexture] = {}


## Czy `id` to flaga, którą klient umie narysować.
static func valid(id: int) -> bool:
	return id >= 0 and id < TOTAL


static func is_country(id: int) -> bool:
	return id >= COUNTRY_FIRST and id < VIKING_FIRST


## Polska nazwa flagi `id` (valid) jak w katalogu.
static func name_of(id: int) -> String:
	return CountryFlags.name_of(id - COUNTRY_FIRST) if is_country(id) else str(ITEMS[_index(id)][0])


## Pozycja w ITEMS flagi, która nie jest państwem.
static func _index(id: int) -> int:
	return id if id < PATTERNS else id - VIKING_FIRST + PATTERNS


## Flaga `id` (valid) na maszcie, z obrysem.
static func image(id: int) -> Image:
	var img := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	var cloth := CountryFlags.image(id - COUNTRY_FIRST) if is_country(id) else _pattern(ITEMS[_index(id)])
	img.blit_rect(cloth, Rect2i(0, 0, CW, CH), CLOTH_AT)
	PortraitOrnaments._outline(img)
	for y in SIZE.y:
		img.set_pixel(0, y, Palette.SHADOW)
		img.set_pixel(1, y, Palette.WOOD[2])
	img.set_pixel(1, 0, Palette.GOLD[1])
	return img


static func texture(id: int) -> ImageTexture:
	if not _textures.has(id):
		_textures[id] = ImageTexture.create_from_image(image(id))
	return _textures[id]


## Czy piksel płata należy do kroju `kind`.
static func _cloth(kind: String, x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= CW or y >= CH:
		return false
	var m := absf(y - (CH - 1) / 2.0)
	match kind:
		"swallow": return x <= CW - 5 + m
		"pennon": return x <= (CW - 1) * (1.0 - m / 5.2)
		"raven": return y <= 8 - maxi(0, x - 5) * 0.75 - (1 if x % 3 == 2 else 0)
		"flame": return x <= CW - 1 - [3, 0, 4, 1, 6, 2, 5, 1, 4][y]
		"rags": return x <= CW - 1 - [0, 2, 1, 4, 0, 3, 5, 1, 2][y]
	return true


static func _bit(rows: Array[String], x: int, y: int) -> bool:
	return y >= 0 and y < rows.size() and x >= 0 and x < rows[y].length() and rows[y][x] == "#"


## Płat z wzorem `item` (wiersz ITEMS).
static func _pattern(item: Array) -> Image:
	var img := Image.create(CW, CH, false, Image.FORMAT_RGBA8)
	for y in CH:
		for x in CW:
			if _cloth(item[1], x, y):
				img.set_pixel(x, y, Palette.DECO[item[4] if _drawn(item[2], x, y) else item[3]])
	return img


## Czy piksel płata ma barwę rysunku wzoru `kind`.
static func _drawn(kind: String, x: int, y: int) -> bool:
	match kind:
		"fess": return y >= 5
		"cross": return x in [3, 4] or y == 4
		"check": return (x / 3 + y / 3) % 2 == 1
		"barry": return y / 3 == 1
		"fade": return x > 5 + (y % 3)
		"stars": return Vector2i(x, y) in [Vector2i(2, 2), Vector2i(6, 1), Vector2i(10, 3), Vector2i(4, 5), Vector2i(8, 6), Vector2i(2, 7)]
		"sun": return Vector2(x - 6, y - 4).length() < 2.3 or ((x == 6 or y == 4 or absi(x - 6) == absi(y - 4)) and Vector2(x - 6, y - 4).length() < 4.3 and Vector2(x - 6, y - 4).length() > 3.1)
		"bend": return absi(x * 2 - y * 3) <= 3
		"pale": return x > 5
		"lozenge": return absi(x % 6 - 3) + absi(y - 4) <= 2
		"saltire": return absi(x * 8 - y * 12) <= 7 or absi(x * 8 - (8 - y) * 12) <= 7
		"quarter": return (x > 6) != (y > 4)
		"plain": return (x * 5 + y * 3) % 7 == 0
		"skull": return _bit([".###.", "#.#.#", "#####", ".#.#."], x - 4, y - 2)
		"crown": return _bit(["#.#.#", "#####", "#####"], x - 2, y - 3)
		"eagle": return _bit(["#..#..#", "##.#.##", "#######", ".#####.", "..###..", ".#.#.#."], x - 3, y - 1)
		"raven": return _bit([".##....", "####...", ".######", "..####.", "..#.#.."], x - 1, y - 1)
		"mjolnir": return _bit(["#####", "#####", "..#..", "..#..", ".###."], x - 2, y - 2)
		"sail": return x / 2 % 2 == 1
		"wolf": return _bit(["#...#", "##.##", "#.#.#", "#####", ".###.", "..#.."], x - 2, y - 1)
		"rune": return _bit(["#.#.#", "#.#.#", ".###.", "..#..", "..#..", "..#.."], x - 2, y - 1)
		"serpent": return _bit([".##......", "#.##...#.", "...##.##.", "....###.."], x - 1, y - 2)
	return false
