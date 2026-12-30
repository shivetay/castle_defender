class_name CrusaderLooks
extends RefCounted
## Wygląd krzyżowców (#1428, ADR 0252): portrety, zestawy portretu (PortraitSets.CRUSADER_FIRST) i ozdoby
## (PortraitOrnaments.CRUSADER_FIRST). Indeks `i` to wszędzie pozycja w Rulers.CRUSADERS: 0 de Molay (czerwony krzyż
## templariuszy), 1 von Jungingen (czarny krzyż krzyżacki). Krzyż ma zawsze ramiona szersze na końcach: czerwony krzyż
## o prostych ramionach na bieli to znak chroniony i nie może się tu pojawić.

const COUNT := 2
## Nazwy jak w katalogu `cosmetic_items`.
const SET_NAMES: Array[String] = ["Tarcza de Molaya", "Tarcza von Jungingena"]
const ORNAMENT_NAMES: Array[String] = ["Czarno-białe chorągwie", "Skrzyżowane buławy"]
const MOLAY_INDEX := 0

## Barwa krzyża na bieli.
const CROSSES: Array[Color] = [Palette.ACCENT, Palette.SHADOW]
## Obręcz tarczy: stal i złoto.
const RIMS: Array[Color] = [Palette.GREY_STONE[2], Palette.THATCH[2]]
## Środek krzyża jako część wysokości tarczy i jego promień jako część szerokości.
const CROSS_Y: Array[float] = [0.56, 0.5]
const CROSS_R: Array[float] = [0.33, 0.4]
## Wysokość czarnej głowicy tarczy de Molaya jako część wysokości tarczy.
const CHIEF := 0.22
## Najwęższa tarcza ze złotym krzyżem w czarnym.
const GOLD_MIN := 20

const MOLAY: Array[String] = [
	"......................",
	"........KKKKKK........",
	"......KKLMMMmmKK......",
	".....KLMMmMMmMmmK.....",
	".....KMmMMmMMmMmK.....",
	"....KMmKSssssSKmmK....",
	"....KMmSssssssSmmK....",
	"....KmMsKKssKKsMmK....",
	"....KMmssKssKssmmK....",
	"....KmMsssSSsssMmK....",
	"....KMmgggssgggmmK....",
	"....KmMggKKKKggMmK....",
	".....KmGggggggGmK.....",
	"....KKKmGggggGmKKK....",
	"..KKiiiKmGggGmKiiIKK..",
	".KiiiiiiixxxxiiiiiIIK.",
	".KiiiiiixixxixiiiiIIK.",
	".KiiiiiixxxxxxiiiiIIK.",
	".KiiiiiixixxixiiiiIIK.",
	".KiiiiiiixxxxiiiiiIIK.",
	".KiiiiiiiiiiiiiiiiIIK.",
	".KiiiiiiiiiiiiiiiiIIK.",
]
const JUNGINGEN: Array[String] = [
	"......................",
	"........KKKKKK........",
	"......KKbbBBbbKK......",
	".....KbbBBBbbbbbK.....",
	".....KbBbbbbbBbbK.....",
	"....KTTTTTtTTTTTtK....",
	"....KbbSssssssSbbK....",
	"....KbbsKKssKKsbbK....",
	"....KbBssKssKssBbK....",
	"....KbbsssSSsssbbK....",
	"....KbBsbbbbbbsBbK....",
	"....KbbbbKKKKbbbbK....",
	"....KbBKbbBBbbKBbK....",
	"....KKMKbbbBbbKMKK....",
	"..KKiiiKLKbbKLKiiIKK..",
	".KiiiiiiixxxxiiiiiIIK.",
	".KiiiiiixixxixiiiiIIK.",
	".KiiiiiixxTTxxiiiiIIK.",
	".KiiiiiixixxixiiiiIIK.",
	".KiiiiiiixxxxiiiiiIIK.",
	".KiiiiiiiiiiiiiiiiIIK.",
	".KiiiiiiiiiiiiiiiiIIK.",
]


## Kolory zestawu [jasny, ciemny].
static func colors(i: int) -> Array[Color]:
	return [Palette.INK, CROSSES[i]]


# --- Tarcze ------------------------------------------------------------------------------------

## Czy punkt `v` od środka leży w krzyżu o promieniu `r`: ramię na końcu jest dużo szersze niż przy środku.
static func in_cross(v: Vector2, r: float) -> bool:
	var along := maxf(absf(v.x), absf(v.y))
	var across := minf(absf(v.x), absf(v.y))
	return along <= r and across <= r * 0.13 + along * along / r * 0.5


## Tarcza w×h: prosta góra i zaokrąglony dół.
static func inside(x: int, y: int, w: int, h: int) -> bool:
	if x < 0 or y < 0 or x >= w or y >= h:
		return false
	var t := maxf(0.0, (y - h * 0.4) / (h * 0.6))
	return absf(x + 0.5 - w / 2.0) <= w / 2.0 * sqrt(1.0 - t * t)


## Tarcza: obrys, obręcz, białe pole w dwóch tonach i krzyż; u de Molaya czarna głowica, u von Jungingena cienki złoty
## krzyż w czarnym (na najmniejszej tarczy zasłoniłby czerń, więc go nie ma). Nie zależy od epoki.
static func shield(i: int, size: Vector2i) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var r := size.x * CROSS_R[i]
	var gold := i != MOLAY_INDEX and size.x >= GOLD_MIN
	for y in size.y:
		for x in size.x:
			if not inside(x, y, size.x, size.y):
				continue
			var depth := PortraitSets._depth(PortraitSets.CRUSADER_FIRST + i, x, y, size.x, size.y)
			var v := Vector2(x + 0.5 - size.x / 2.0, y + 0.5 - size.y * CROSS_Y[i])
			var col := Palette.INK if x < size.x * 0.6 else Palette.STONE[2]
			if depth == 1:
				col = Palette.SHADOW
			elif depth == 2:
				col = RIMS[i]
			elif in_cross(v, r):
				var inner := minf(absf(v.x), absf(v.y)) < 1.0 and maxf(absf(v.x), absf(v.y)) < r * 0.8
				col = Palette.THATCH[2] if gold and inner else CROSSES[i]
			elif i == MOLAY_INDEX and y < size.y * CHIEF:
				col = Palette.SHADOW
			img.set_pixel(x, y, col)
	return img


## Ramka portretu: obrys i złoty pierścień.
static func frame(img: Image) -> void:
	var c := (PortraitArt.SIZE - 1) / 2.0
	for y in PortraitArt.SIZE:
		for x in PortraitArt.SIZE:
			var d := Vector2(x - c, y - c).length()
			if d > c - 0.5 and d <= c + 0.5:
				img.set_pixel(x, y, Palette.SHADOW)
			elif d > c - 1.5 and d <= c - 0.5:
				img.set_pixel(x, y, Palette.THATCH[2])


# --- Ozdoby ------------------------------------------------------------------------------------

## Przedmiot `i` po stronie `side` w obrazku ozdoby: czarno-biała chorągiew templariuszy albo buława.
static func ornament(img: Image, side: int, i: int) -> void:
	if i == MOLAY_INDEX:
		PortraitOrnaments._flag(img, side, [Palette.SHADOW, Palette.INK])
	else:
		_mace(img, side)


## Buława: drzewce i stalowa kula ze światłem z lewej góry.
static func _mace(img: Image, side: int) -> void:
	var k := img.get_height() / float(PortraitOrnaments.LARGE.y)
	var r := maxf(4.2 * k, 1.5)
	var ends := PortraitOrnaments._ends(img, side, Vector2(maxf(6.0 * k, 2.5), maxf(7.0 * k, 2.5)), 1.5)
	PortraitOrnaments._shaft(img, ends)
	for y in img.get_height():
		for x in img.get_width():
			var v := Vector2(x, y) - ends[1]
			if v.length() <= r:
				img.set_pixel(x, y, Palette.GREY_STONE[3] if v.x + v.y < 0.0 else Palette.GREY_STONE[1])
