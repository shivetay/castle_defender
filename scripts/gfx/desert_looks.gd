class_name DesertLooks
extends RefCounted
## Wygląd władców pustyni (#1406, ADR 0250): portrety, zestawy portretu (PortraitSets.DESERT_FIRST) i ozdoby
## (PortraitOrnaments.DESERT_FIRST). Bez symboli religijnych i napisów. Indeks `i` to wszędzie pozycja w Rulers.DESERT:
## 0 Saladyn (szafran), 1 Al-Mansur (zieleń).
@warning_ignore_start("integer_division")

const COUNT := 2
## Nazwy jak w katalogu `cosmetic_items`.
const SET_NAMES: Array[String] = ["Tarcza Saladyna", "Tarcza Al-Mansura"]
const ORNAMENT_NAMES: Array[String] = ["Łuk i kołczan", "Skrzyżowane muszkiety"]
const SALADYN_INDEX := 0
const MANSUR_INDEX := 1

## Barwy tarcz [ciemna, jasna].
const FIELDS: Array[Array] = [Palette.SAFFRON, Palette.MANSUR_GREEN]
## Promień ośmioramiennej gwiazdy jako część promienia tarczy.
const STAR := 0.72
## Odcinków na pierścieniu ramki, co trzeci w drugiej barwie.
const SEGMENTS := 24

const SALADYN: Array[String] = [
	"......................",
	"..........KK..........",
	".........KLmK.........",
	"........KLMmmK........",
	".......KLMMmmmK.......",
	"......KiiiiiiiIK......",
	".....KiiIiiiIiiIK.....",
	".....KiIiiIiiiIIK.....",
	".....KIiiIiiIIiIK.....",
	"......KSssssssSK......",
	"......KsKKssKKsK......",
	"......KssKssKssK......",
	"......KssssSsssK......",
	"......KbsbbbbsbK......",
	"......KbbbKKbbbK......",
	".......KbBbbbbK.......",
	"....KKKKKbbbbKKKKK....",
	"...KqqqqKMmMmKqqQQK...",
	"..KqqqqqKmMmMKqqqQQK..",
	".KqqqqqqqKMmKqqqqqQQK.",
	".KqqqqqqqqTTqqqqqqQQK.",
	".KqqqqqqqqTYqqqqqqQQK.",
]

const MANSUR: Array[String] = [
	"......................",
	".......KKKKKKKK.......",
	".....KKiiiiiiiIKK.....",
	"....KiiiIiiiIiiiIK....",
	"...KiiIiiiTTiiIiiIK...",
	"...KiIiiiTeeTiiIiIK...",
	"...KiiiIiiTTiiiiIIK...",
	"....KIiiiIiiiIiIIK....",
	".....KKIIIIIIIIKK.....",
	"......KSssssssSK......",
	"......KsKKssKKsK......",
	"......KssKssKssK......",
	"......KssssSsssK......",
	"......KGsGGGGsGK......",
	"......KGGGKKGGgK......",
	"......KgGGGGGGgK......",
	"....KKiKgGGGGgKiKK....",
	"...KiieTKgGGgKTeiIK...",
	"..KiiieTiKggKiTeiiIK..",
	".KiiiieTiiKKiiTeiiiIK.",
	".KiiiieTiiiiiiTeiiiIK.",
	".KiiiieTiiiiiiTeiiiIK.",
]


## Kolory zestawu [jasny, ciemny].
static func colors(i: int) -> Array[Color]:
	return [FIELDS[i][1], FIELDS[i][0]]


# --- Tarcze ------------------------------------------------------------------------------------

## Odległość wektora `v` od środka: w ośmiokącie, a dla tarczy Saladyna w kole.
static func _reach(i: int, v: Vector2) -> float:
	if i == MANSUR_INDEX:
		return maxf(maxf(absf(v.x), absf(v.y)), (absf(v.x) + absf(v.y)) * sqrt(0.5))
	return v.length()


## Wektor od środka tarczy w×h do piksela (x, y). Tarcza leży przy dolnym brzegu, żeby portret jej nie zasłonił.
static func _from_center(x: int, y: int, w: int, h: int) -> Vector2:
	return Vector2(x + 0.5 - w / 2.0, y + 0.5 - (h - w / 2.0))


static func inside(i: int, x: int, y: int, w: int, h: int) -> bool:
	return _reach(i, _from_center(x, y, w, h)) <= w / 2.0


## Tarcza: obrys, złota obręcz, pole w dwóch tonach i gwiazda ośmioramienna z dwóch kwadratów. Nie zależy od epoki.
static func shield(i: int, size: Vector2i) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var big := size.x >= PortraitSets.ROUND_BIG
	var r := size.x / 2.0
	var line := Palette.THATCH[2] if i == MANSUR_INDEX else Palette.SHADOW
	for y in size.y:
		for x in size.x:
			if not inside(i, x, y, size.x, size.y):
				continue
			var v := _from_center(x, y, size.x, size.y)
			var edge := r - _reach(i, v)
			var a := absf(v.x)
			var b := absf(v.y)
			var star := minf(maxf(a, b), (a + b) * sqrt(0.5))
			# poza gwiazdą tony są odwrócone, więc widać jej ramiona także pod portretem
			var col: Color = FIELDS[i][1] if (v.x < 0.0) == (star <= r * STAR) else FIELDS[i][0]
			if edge < 1.0:
				col = Palette.SHADOW
			elif edge < (3.5 if big else 2.0):
				col = Palette.THATCH[2] if v.x + v.y < 0.0 else Palette.THATCH[1]
			elif absf(star - r * STAR) < (1.0 if big else 0.5):
				col = line
			img.set_pixel(x, y, col)
	return img


## Ramka portretu: obrys i pierścień, u Saladyna szafranowy z bielą, u Al-Mansura złoty z zielenią.
static func frame(img: Image, i: int) -> void:
	var main: Color = Palette.THATCH[2] if i == MANSUR_INDEX else FIELDS[i][1]
	var mark: Color = FIELDS[i][1] if i == MANSUR_INDEX else Palette.INK
	var c := (PortraitArt.SIZE - 1) / 2.0
	for y in PortraitArt.SIZE:
		for x in PortraitArt.SIZE:
			var v := Vector2(x - c, y - c)
			var d := v.length()
			if d > c - 0.5 and d <= c + 0.5:
				img.set_pixel(x, y, Palette.SHADOW)
			elif d > c - 1.5 and d <= c - 0.5:
				img.set_pixel(x, y, mark if int((v.angle() + PI) / TAU * SEGMENTS) % 3 == 0 else main)


# --- Ozdoby ------------------------------------------------------------------------------------

## Przedmiot `i` po stronie `side` w obrazku ozdoby: łuk (lewa) i kołczan (prawa) Saladyna albo muszkiet Al-Mansura.
static func ornament(img: Image, side: int, i: int) -> void:
	var k := img.get_height() / float(PortraitOrnaments.LARGE.y)
	if i == SALADYN_INDEX and side < 0:
		_bow(img, side, k)
		return
	var margin := Vector2(maxf(7.0 * k, 2.5), maxf(9.0 * k, 3.0)) if i == SALADYN_INDEX else Vector2(2.5, 1.5)
	var ends := PortraitOrnaments._ends(img, side, margin, 1.5)
	var dirs := PortraitOrnaments._axes_of(ends, side)
	var length := ends[0].distance_to(ends[1])
	for y in range(1, img.get_height() - 1):
		for x in range(1, img.get_width() - 1):
			var p := Vector2(x, y) - ends[1]
			var down := -p.dot(dirs[0])
			var out := p.dot(dirs[1])
			if down > length:
				continue
			var col := _musket(down, out, length, k) if i == MANSUR_INDEX else _quiver(down, out, k)
			if col.a > 0.0:
				img.set_pixel(x, y, col)


## Łuk refleksyjny: wygięte ramię ze złotymi końcami i chwytem oraz prosta cięciwa.
static func _bow(img: Image, side: int, k: float) -> void:
	var ends := PortraitOrnaments._ends(img, side, Vector2(maxf(5.0 * k, 2.5), maxf(7.0 * k, 3.0)), 1.5)
	var limb := PortraitOrnaments._arc(ends[0], ends[1], side, 6.0 * k)
	for y in range(1, img.get_height() - 1):
		for x in range(1, img.get_width() - 1):
			var p := Vector2(x, y)
			var q := PortraitOrnaments._nearest(p, limb)
			if q.y <= maxf(1.5 * k, 0.7):
				var gold := q.x < 0.08 or q.x > 0.92 or absf(q.x - 0.5) < 0.06
				img.set_pixel(x, y, Palette.THATCH[2] if gold else Palette.WOOD[3])
			elif PortraitOrnaments._nearest(p, ends).y <= 0.5:
				img.set_pixel(x, y, Palette.INK)


## Kołczan: białe lotki i drzewca strzał nad złotym brzegiem, niżej skóra zwężona ku dołowi.
static func _quiver(down: float, out: float, k: float) -> Color:
	var a := absf(out)
	if down < 3.0 * k:
		if down < -7.0 * k or a > 4.5 * k:
			return Color.TRANSPARENT
		if absf(fposmod(out / k + 1.5, 3.0) - 1.5) > 0.9:
			return Color.TRANSPARENT
		return Palette.INK if down < -1.0 * k else Palette.THATCH[1]
	if a > maxf((5.0 - down / k * 0.05) * k, 1.2):
		return Color.TRANSPARENT
	if down < 6.0 * k:
		return Palette.THATCH[2]
	return Palette.WOOD[2] if out < 0.0 else Palette.WOOD[1]


## Długi muszkiet: stalowa lufa ze złotymi obejmami, drewniane łoże i kolba rozszerzona ku końcowi.
static func _musket(down: float, out: float, length: float, k: float) -> Color:
	var t := down / length
	var a := absf(out)
	if down < 0.0 or a > maxf((1.5 + 2.5 * maxf(0.0, t - 0.8) / 0.2) * k, 0.6):
		return Color.TRANSPARENT
	if t < 0.7 and int(t * 20.0) in [3, 7, 11]:
		return Palette.THATCH[2]
	if t < 0.45:
		return Palette.GREY_STONE[3] if out < 0.0 else Palette.GREY_STONE[1]
	return Palette.WOOD[3] if out < 0.0 else Palette.WOOD[2]
