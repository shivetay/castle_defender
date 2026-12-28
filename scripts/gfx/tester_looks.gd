class_name TesterLooks
extends RefCounted
## Wygląd władców testerów (#1390, ADR 0247): średniowiecze z odrobiną techniki, mosiądz, stal i świecące rdzenie.
## Portrety, zestawy portretu (PortraitSets.TESTER_FIRST), ozdoby (PortraitOrnaments.TESTER_FIRST) i akcenty na
## budynkach. Indeks `i` to wszędzie pozycja w Rulers.TESTERS: 0 Żelazny Strażnik, 1 Zegarmistrz, 2 Alchemik.
@warning_ignore_start("integer_division")

const COUNT := 3
## Nazwy jak w katalogu `cosmetic_items`.
const SET_NAMES: Array[String] = ["Tarcza Strażnika", "Tarcza Zegarmistrza", "Tarcza Alchemika"]
const ORNAMENT_NAMES: Array[String] = ["Iskrzące ostrza", "Piorunochrony", "Skrzyżowane fiolki"]
const WARDEN_INDEX := 0
const CLOCK_INDEX := 1
const ALCHEMIST_INDEX := 2

## Świecący błękit: poświata i rdzeń.
const GLOW: Array[Color] = [Palette.WINTER[18], Palette.TITLE_BOLT[1]]
## Tła portretów.
const BACKS: Array[Color] = [Palette.GENERAL_BACKS[1], Palette.SLATE[1], Palette.GENERAL_BACKS[2]]
## Segmenty pierścienia ramki, z których co szósty świeci.
const SEGMENTS := 24
## Zębów na tarczy Zegarmistrza.
const TEETH := 12

## Mosiężna zębatka ze świecącą osią na ważnych budynkach i jej legenda.
const GEAR: Array[String] = ["K.K.K", ".TyT.", "KyEyK", ".TyT.", "K.K.K"]
const GEAR_LEGEND := {"K": Palette.THATCH[0], "y": Palette.THATCH[1], "T": Palette.THATCH[2], "E": Palette.TITLE_BOLT[1]}
const GEAR_KINDS: Array[int] = [BuildingTypes.Kind.MANOR, BuildingTypes.Kind.KEEP, BuildingTypes.Kind.BARRACKS]

const WARDEN: Array[String] = [
	"..........KK..........",
	".........KeEK.........",
	"..........yK..........",
	"........KKyyKK........",
	".......KLLMMmmK.......",
	"......KLLMMMMmmK......",
	"......KLMMMMMMmK......",
	".....KyTyyyyyyyyK.....",
	".....KTKKKKKKKKyK.....",
	"....KyKeEEeeEEeKyK....",
	"....KyKKKKKKKKKKyK....",
	".....KyLMMyyMMmyK.....",
	"......KLKMKMKMmK......",
	"......KMKMKMKMmK......",
	".......KmMMMMmK.......",
	"...KKKKKKmmmmKKKKKK...",
	"..KLLMMmKyTTyKLMMmmK..",
	".KLLyMMMmKKKKLMMyMmmK.",
	".KLMMMMmMMyTyMMmMMMmK.",
	".KLMMMmKMyeEeyMKmMMmK.",
	".KmmmmmKMTEEETMKmmmmK.",
	".KLMMMmKMyeEeyMKmMMmK.",
]

const CLOCKMASTER: Array[String] = [
	"......................",
	"......................",
	"........KKKKKK....e...",
	".......KWWwwwwK..eEe..",
	"......KWWwwwwwoK..e...",
	"......KWwwwwwwoK.KTK..",
	"......KooooooooK.KyK..",
	".....KKyTyKKyTyKKKTK..",
	".....KoTEeyyTEeoK.y...",
	".....KKyeeKKyeeKK.y...",
	"......KsyysSyysK..y...",
	"......KsssssSssK.KTK..",
	"......KbBbbbbBbK..y...",
	"......KBBbKKbBBK..y...",
	".......KBBBBBbK...y...",
	"....KKKKbBBBbKKKK.y...",
	"...KWwwoKbBbKowwwKsK..",
	"..KWwwwwoKKKowwwwKsK..",
	"..KWwwwwyTyTywwwwoyK..",
	".KWwwwwwTeEeTwwwwoooK.",
	".KWwwwwwyEEeywwwwwooK.",
	".KWwwwwwTeeeTwwwwwooK.",
]

const ALCHEMIST: Array[String] = [
	"......................",
	"..........KK..........",
	".........KPpK.........",
	"........KPppqK........",
	".......KPppppqK.......",
	"......KPppKKppqK......",
	".....KPppKKKKppqK.....",
	".....KPpKKKKKKpqK.....",
	".....KPKyTyKyTyKK.....",
	".....KPKTGvKTGvKK.KKK.",
	".....KPKyvvyyvvKK.KoK.",
	".....KPpKyyTyyKqK.KLK.",
	".....KPpKKyTyKKqK.KLK.",
	"......KPpKmLmKpqKKLGLK",
	"......KPppKmKppqKLvvvL",
	".....KKqPppKppqKKLvGvL",
	"....KPPqqPpKpqqpKKvvLK",
	"...KPPppqqyTyqpppKsKK.",
	"..KPPppppyTGTyppppsqK.",
	"..KPpppppyGvGyppppqqK.",
	".KPPppppppyTypppppqqK.",
	".KPpppppppKyKpppppqqK.",
]


## Poświata władcy `i`: zieleń Alchemika, błękit pozostałych.
static func glow(i: int) -> Color:
	return Palette.VALID if i == ALCHEMIST_INDEX else GLOW[0]


## Kolory zestawu [jasny, ciemny].
static func colors(i: int) -> Array[Color]:
	return [glow(i), Palette.IMPERIAL[0] if i == ALCHEMIST_INDEX else Palette.SLATE[1]]


# --- Tarcze ------------------------------------------------------------------------------------

## Głębokość zębów koła zębatego na tarczy o szerokości `w`.
static func _tooth(w: int) -> int:
	return 4 if w >= PortraitSets.ROUND_BIG else 2


## Czy piksel (x, y) należy do tarczy w×h: puklerz Strażnika z uciętym dołem, koło zębate Zegarmistrza przy dolnym
## brzegu, kolba Alchemika z okrągłym dnem.
static func inside(i: int, x: int, y: int, w: int, h: int) -> bool:
	var ax := absf((x + 0.5) / w * 2.0 - 1.0)
	var fy := (y + 0.5) / h
	match i:
		CLOCK_INDEX:
			var v := Vector2(x + 0.5 - w / 2.0, y + 0.5 - (h - w / 2.0))
			var a := fposmod(absf(v.angle()) / TAU * TEETH + 0.5, 1.0)
			return v.length() <= (w / 2.0 if absf(a - 0.5) < 0.28 else w / 2.0 - _tooth(w))
		ALCHEMIST_INDEX:
			if fy <= 0.6:
				return ax <= 0.90 + maxf(0.0, fy - 0.5)
			return ax * ax + pow((fy - 0.60) / 0.40, 2.0) <= 1.0
	if fy < 0.10:
		return ax < 0.75 + fy * 2.0
	if fy < 0.58:
		return true
	return ax < 0.88 - maxf(0.0, fy - 0.66) / 0.34 * 0.52


## Tarcza: obrys, okucie, pole w dwóch tonach i świecący rdzeń przy dole, widoczny pod portretem. Nie zależy od epoki.
static func shield(i: int, size: Vector2i) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var big := size.x >= PortraitSets.ROUND_BIG
	var set_id := PortraitSets.TESTER_FIRST + i
	var rim: Array[Color] = [Palette.THATCH[2], Palette.THATCH[0]]
	if i == WARDEN_INDEX:
		rim = [Palette.GREY_STONE[3], Palette.GREY_STONE[1]]
	var core := 2.4 if big else 1.3
	var boss := Vector2(size.x / 2.0, size.y - (9.0 if big else 5.0))
	var hub := Vector2(size.x / 2.0, size.y - size.x / 2.0)
	# wewnętrzny promień obręczy koła zębatego
	var ring := size.x / 2.0 - _tooth(size.x) - (4.0 if big else 2.0)
	for y in size.y:
		for x in size.x:
			if not inside(i, x, y, size.x, size.y):
				continue
			var d := PortraitSets._depth(set_id, x, y, size.x, size.y)
			var p := Vector2(x + 0.5, y + 0.5)
			var b := p.distance_to(boss)
			var col := _field(i, x, y, size)
			if d == 1:
				col = Palette.SHADOW
			elif b < core:
				col = Palette.FIRE[4] if i == ALCHEMIST_INDEX else GLOW[1]
			elif b < core + 1.2:
				col = glow(i)
			elif b < core + 2.2:
				col = Palette.SHADOW
			elif i == CLOCK_INDEX and p.distance_to(hub) > ring:
				col = Palette.THATCH[2] if x + y < size.x * 0.95 else Palette.THATCH[1]
			elif i == CLOCK_INDEX and p.distance_to(hub) > ring - 1.0:
				col = Palette.SHADOW
			elif d == 2:
				col = rim[0] if x < size.x / 2 else rim[1]
			elif d == 3:
				col = rim[1]
			img.set_pixel(x, y, col)
	return img


## Pole tarczy: łupek ze świecącymi żyłami Strażnika, łupek Zegarmistrza, fiolet z zielonym płynem na dnie u Alchemika.
static func _field(i: int, x: int, y: int, size: Vector2i) -> Color:
	var left := x < size.x / 2
	match i:
		CLOCK_INDEX:
			return Palette.SLATE[1] if left else Palette.SLATE[0]
		ALCHEMIST_INDEX:
			if y > size.y * 0.80:
				return Palette.VALID
			return Palette.IMPERIAL[0] if left else Palette.TITLE[3]
	var drop := size.y - (9 if size.x >= PortraitSets.ROUND_BIG else 5)
	var side := absi(2 * x + 1 - size.x) / 2
	if y == drop or (side == size.x * 7 / 25 and y < drop):
		return GLOW[0]
	return Palette.SLATE[2] if left else Palette.SLATE[1]


## Ramka portretu: obrys i pierścień z odcinków metalu, z których co szósty świeci.
static func frame(img: Image, i: int) -> void:
	var metal: Array[Color] = [Palette.THATCH[2], Palette.THATCH[0]]
	if i == WARDEN_INDEX:
		metal = [Palette.GREY_STONE[3], Palette.GREY_STONE[1]]
	var c := (PortraitArt.SIZE - 1) / 2.0
	for y in PortraitArt.SIZE:
		for x in PortraitArt.SIZE:
			var v := Vector2(x - c, y - c)
			var d := v.length()
			if d > c - 0.5 and d <= c + 0.5:
				img.set_pixel(x, y, Palette.SHADOW)
			elif d > c - 1.5 and d <= c - 0.5:
				var part := int((v.angle() + PI) / TAU * SEGMENTS) % 6
				img.set_pixel(x, y, glow(i) if part == 0 else metal[0 if part in [2, 3, 4] else 1])


# --- Ozdoby ------------------------------------------------------------------------------------

## Przedmiot `i` po stronie `side` w obrazku ozdoby: ostrze z iskrą, piorunochron z cewką albo fiolka z korkiem.
static func ornament(img: Image, side: int, i: int) -> void:
	var k := img.get_height() / float(PortraitOrnaments.LARGE.y)
	var margin := maxf(6.0 * k, 2.0)
	var ends := PortraitOrnaments._ends(img, side, Vector2(margin, margin), 1.5)
	var dirs := PortraitOrnaments._axes_of(ends, side)
	var length := ends[0].distance_to(ends[1])
	if i == CLOCK_INDEX:
		PortraitOrnaments._shaft(img, ends)
	for y in range(1, img.get_height() - 1):
		for x in range(1, img.get_width() - 1):
			var p := Vector2(x, y) - ends[1]
			var down := -p.dot(dirs[0]) / k
			var a := absf(p.dot(dirs[1]))
			if down > length / k:
				continue
			var col := Color.TRANSPARENT
			match i:
				WARDEN_INDEX:
					col = _blade(down, a, k)
				CLOCK_INDEX:
					col = _rod(p.length(), down, a, k)
				ALCHEMIST_INDEX:
					col = _vial(down, a, k)
			if col.a > 0.0:
				img.set_pixel(x, y, col)


## Ostrze: rękojeść u góry, mosiężny jelec i świecąca głownia. `down` w pikselach dużej ozdoby, `a` w pikselach obrazka.
static func _blade(down: float, a: float, k: float) -> Color:
	if down > -4.0 and down < 2.0 and a < maxf(1.6 * k, 0.8):
		return Palette.GREY_STONE[1]
	if down >= 2.0 and down < 4.0 and a < 5.0 * k:
		return Palette.THATCH[2]
	if down >= 4.0 and a < maxf(2.0 * k, 1.1):
		return GLOW[1] if a < 0.8 * k else GLOW[0]
	return Color.TRANSPARENT


## Piorunochron: świecąca kula i miedziana cewka na drzewcu.
static func _rod(r: float, down: float, a: float, k: float) -> Color:
	if r < maxf(2.0 * k, 0.8):
		return GLOW[1]
	if r < maxf(3.6 * k, 1.8):
		return GLOW[0]
	if down > 3.5 and down < 13.0 and a < maxf(2.9 * k, 1.2):
		return Palette.THATCH[2] if int(down) % 3 == 0 else Palette.WOOD[1]
	return Color.TRANSPARENT


## Fiolka: korek, szkło i zielony płyn z bąbelkami.
static func _vial(down: float, a: float, k: float) -> Color:
	if down <= -4.0 or a >= maxf(2.8 * k, 1.4):
		return Color.TRANSPARENT
	if down < -1.0:
		return Palette.WOOD[2]
	if a > maxf(1.7 * k, 0.9):
		return Palette.GENERAL_METAL[2]
	if int(down) in [9, 15, 22] and a < 1.0:
		return Palette.FIRE[4]
	return Palette.VALID if down > 7.0 else Palette.STONE[2]


# --- Budynki -----------------------------------------------------------------------------------

## Akcenty na gotowym rysunku budynku `kind` w stanie `state`: okna i proporce świecą na błękitno, a cały Dwór, Donżon
## i Koszary mają zębatkę na środku.
static func accent(img: Image, kind: int, state: int) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 1.0:
				continue
			if Palette.BUILDING_FLAGS.any(c.is_equal_approx) or Palette.WINDOW_GLOW.any(c.is_equal_approx):
				img.set_pixel(x, y, GLOW[0])
	if state != BuildingTypes.State.INTACT or not GEAR_KINDS.has(kind):
		return
	var at := img.get_size() / 2 - Vector2i(2, 4)
	for y in GEAR.size():
		for x in GEAR[y].length():
			if GEAR_LEGEND.has(GEAR[y][x]):
				img.set_pixel(at.x + x, at.y + y, GEAR_LEGEND[GEAR[y][x]] as Color)
