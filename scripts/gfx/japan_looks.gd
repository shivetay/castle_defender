class_name JapanLooks
extends RefCounted
## Wygląd władców Japonii (#1452, ADR 0254): portrety, zestawy portretu (PortraitSets.JAPAN_FIRST) i ozdoby
## (PortraitOrnaments.JAPAN_FIRST). Indeks `i` to wszędzie pozycja w Rulers.JAPAN: 0 Nobunaga (znak: wachlarz),
## 1 Ieyasu (znak: hełm z rogami). Bez herbów rodów Oda i Tokugawa.

const COUNT := 2
## Nazwy jak w katalogu `cosmetic_items`.
const SET_NAMES: Array[String] = ["Tarcza Nobunagi", "Tarcza Ieyasu"]
const ORNAMENT_NAMES: Array[String] = ["Skrzyżowane wachlarze", "Skrzyżowane katany"]
const NOBUNAGA_INDEX := 0

## Tła portretów.
const BACKS: Array[Color] = [Palette.ROOF_TILE_RED[0], Palette.STONE[0]]
## Pole tarczy i ramki [jasny, ciemny]: czerwień wachlarza i granat zbroi.
const FIELDS: Array = [[Palette.ACCENT, Palette.AGE_III_ACCENT], [Palette.WATER[1], Palette.WATER[0]]]
## Żeber na rozłożonym wachlarzu (tarcza) i pasów lameli na tarczy Ieyasu.
const RIBS := 9
const LAMES := 8
## Połowa kąta rozłożonego wachlarza na tarczy i w ozdobie.
const FAN_ANGLE := 0.62
## Odcinków pierścienia ramki.
const SEGMENTS := 16

const NOBUNAGA: Array[String] = [
	"......................",
	".........KKKK.........",
	".........KbbK.........",
	".......KKKbbKKK.......",
	".....KKSssssssSKK.....",
	"....KbSssssssssSbK....",
	"....KbssssssssssbK....",
	"....KbsKKKssKKKsbK....",
	"....KbssKssssKssbK....",
	"....KSssssSSssssSK....",
	".....KssssSSssssK.....",
	".....KsKKKKKKKKsK.....",
	".....KSssSSSSssSK.....",
	"......KSssKKssSK......",
	"......KKSsKKsSKK......",
	"....KKcKiSssSiKcKK....",
	"..KKcCCKiiSSiiKCCcKK..",
	".KcCCCCCKiiiiKCCCCCcK.",
	".KcCCCCCcKiiKcCCCCCcK.",
	".KcCCCdCCcKKcCCdCCCcK.",
	".KcCCCdCCcKKcCCdCCCcK.",
	".KcCCCdCCcKKcCCdCCCcK.",
]
const IEYASU: Array[String] = [
	"......................",
	".......T......T.......",
	".....TT..KKKK..TT.....",
	"....KTT.KVVVVK.TTK....",
	"....KTTKVVTTVVKTTK....",
	".....KTTVTTTTVTTK.....",
	".....KKTTTTTTTTKK.....",
	"....KvVKKTTTTKKVvK....",
	"...KvVKKKKKKKKKKVvK...",
	"...KVvKsKKssKKsKvVK...",
	"...KvVKssKssKssKVvK...",
	"...KVvKsssSSsssKvVK...",
	"....KvKsKKKKKKsKvK....",
	"....KKKKssKKssKKKK....",
	".....KRKKKKKKKKRK.....",
	"...KKmRRKRRRRKRRmKK...",
	"..KvVKmRRRmmRRRmKVvK..",
	".KvVvVKmmmmmmmmKVvVvK.",
	".KVvVvKLMLMMLMLKvVvVK.",
	".KvVvVKMLMLLMLMKVvVvK.",
	".KVvVvKLMLMMLMLKvVvVK.",
	".KvVvVKMLMLLMLMKVvVvK.",
]


## Kolory zestawu [jasny, ciemny].
static func colors(i: int) -> Array[Color]:
	return [FIELDS[i][0], FIELDS[i][1]]


# --- Tarcze ------------------------------------------------------------------------------------

## Tarcza w×h: u Nobunagi wachlarz rozłożony w dół, czyli prosta góra i łuk na dole, u Ieyasu osłona karku hełmu,
## szersza ku dołowi, ze ściętymi rogami.
static func inside(i: int, x: int, y: int, w: int, h: int) -> bool:
	if x < 0 or y < 0 or x >= w or y >= h:
		return false
	var ax := absf(x + 0.5 - w / 2.0)
	if i == NOBUNAGA_INDEX:
		return Vector2(ax, y + 0.5).length() <= h and ax <= w * (0.34 + 0.45 * (y + 0.5) / h)
	var t := (y + 0.5) / h
	return ax <= w * (0.38 + 0.12 * t) and ax / w + t <= 1.36


## Tarcza: obrys, złota obręcz i pole. U Nobunagi wachlarz (_fan_field), u Ieyasu
## pasy lameli ze złotym sznurowaniem. Nie zależy od epoki.
static func shield(i: int, size: Vector2i) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var big := size.x >= PortraitSets.ROUND_BIG
	for y in size.y:
		for x in size.x:
			if not inside(i, x, y, size.x, size.y):
				continue
			var depth := PortraitSets._depth(PortraitSets.JAPAN_FIRST + i, x, y, size.x, size.y)
			var col := _fan_field(x, y, size) if i == NOBUNAGA_INDEX else _lame_field(x, y, size, big)
			if depth == 1:
				col = Palette.SHADOW
			elif depth == 2 or (big and depth == 3):
				col = Palette.THATCH[2] if x < size.x / 2.0 else Palette.THATCH[1]
			img.set_pixel(x, y, col)
	return img


## Wachlarz na tarczy: u góry bambusowe żebra, niżej czerwony liść w dwóch tonach fałd za złotym pasem. Bez białych
## promieni, bo czerwono-białe promienie to znak wojenny z XX wieku.
static func _fan_field(x: int, y: int, size: Vector2i) -> Color:
	var v := Vector2(x + 0.5 - size.x / 2.0, y + 0.5)
	var far := v.length() / size.y
	var fold := int((atan2(v.x, v.y) + FAN_ANGLE) / (2.0 * FAN_ANGLE) * RIBS * 2) % 2
	if far < 0.5:
		return Palette.WOOD[3] if fold == 0 else Palette.WOOD[1]
	if far < 0.5 + 2.0 / size.y:
		return Palette.THATCH[2]
	return FIELDS[0][fold]


static func _lame_field(x: int, y: int, size: Vector2i, big: bool) -> Color:
	var row := float(y) / size.y * LAMES
	var within := fposmod(row, 1.0) * size.y / LAMES
	if within < 1.0:
		return Palette.SHADOW
	if x % (4 if big else 3) == 1 and within < (4.0 if big else 2.0):
		return Palette.THATCH[2]
	return FIELDS[1][0] if x < size.x / 2.0 else FIELDS[1][1]


## Ramka portretu: obrys i pierścień, u Nobunagi czerwony ze złotem, u Ieyasu złoty z granatem.
static func frame(img: Image, i: int) -> void:
	var main: Color = FIELDS[0][0] if i == NOBUNAGA_INDEX else Palette.THATCH[2]
	var mark: Color = Palette.THATCH[2] if i == NOBUNAGA_INDEX else FIELDS[1][1]
	var c := (PortraitArt.SIZE - 1) / 2.0
	for y in PortraitArt.SIZE:
		for x in PortraitArt.SIZE:
			var v := Vector2(x - c, y - c)
			var d := v.length()
			if d > c - 0.5 and d <= c + 0.5:
				img.set_pixel(x, y, Palette.SHADOW)
			elif d > c - 1.5 and d <= c - 0.5:
				img.set_pixel(x, y, mark if int((v.angle() + PI) / TAU * SEGMENTS) % 4 == 0 else main)


# --- Ozdoby ------------------------------------------------------------------------------------

## Przedmiot `i` po stronie `side` w obrazku ozdoby: rozłożony wachlarz albo katana.
static func ornament(img: Image, side: int, i: int) -> void:
	if i == NOBUNAGA_INDEX:
		_fan(img, side)
	else:
		_katana(img, side)


## Wachlarz: trzonek spod tarczy i bambusowe żebra i czerwony liść ze złotym kręgiem i brzegiem.
static func _fan(img: Image, side: int) -> void:
	var k := img.get_height() / float(PortraitOrnaments.LARGE.y)
	var ends := PortraitOrnaments._ends(img, side, Vector2(maxf(9.0 * k, 3.5), maxf(4.0 * k, 1.5)), 1.5)
	PortraitOrnaments._shaft(img, ends)
	var pivot := ends[0].lerp(ends[1], 0.45)
	var reach := pivot.distance_to(ends[1])
	var along := (ends[1] - ends[0]).normalized()
	for y in range(1, img.get_height() - 1):
		for x in range(1, img.get_width() - 1):
			var v := Vector2(x, y) - pivot
			var a := along.angle_to(v)
			if v.length() > reach or v.length() < reach * 0.25 or absf(a) > FAN_ANGLE:
				continue
			var far := v.length() / reach
			var col: Color = FIELDS[0][0]
			if far < 0.5:
				if int((a + FAN_ANGLE) / (2.0 * FAN_ANGLE) * RIBS) % 2 == 1:
					continue
				col = Palette.WOOD[3]
			elif v.length() > reach - maxf(2.0 * k, 1.0) or v.distance_to(along * reach * 0.72) <= 2.6 * k:
				col = Palette.THATCH[2]
			img.set_pixel(x, y, col)


## Katana: rękojeść u góry na zewnątrz w ciemnym oplocie ze złotem, okrągły jelec i głownia lekko wygięta na zewnątrz.
static func _katana(img: Image, side: int) -> void:
	var k := img.get_height() / float(PortraitOrnaments.LARGE.y)
	var ends := PortraitOrnaments._ends(img, side, Vector2(2.5 + 3.0 * k, 1.5 + k), 1.5)
	var dirs := PortraitOrnaments._axes_of(ends, side)
	var length := ends[0].distance_to(ends[1])
	for y in range(1, img.get_height() - 1):
		for x in range(1, img.get_width() - 1):
			var p := Vector2(x, y) - ends[1]
			var down := -p.dot(dirs[0])
			if down < 0.0 or down > length:
				continue
			var t := down / length
			var out := p.dot(dirs[1]) - 10.0 * k * t * (1.0 - t)
			var a := absf(out)
			if t < 0.3 and a <= maxf(1.6 * k, 0.6):
				img.set_pixel(x, y, Palette.THATCH[2] if int(down / maxf(2.0 * k, 1.0)) % 2 == 0 else Palette.WATER[0])
			elif t >= 0.3 and t < 0.3 + 2.0 * k / length + 0.02 and a <= maxf(4.0 * k, 1.5):
				img.set_pixel(x, y, Palette.THATCH[1])
			elif t >= 0.3 and a <= maxf(1.3 * k, 0.6):
				img.set_pixel(x, y, Palette.GREY_STONE[3] if out > 0.0 else Palette.GREY_STONE[2])
