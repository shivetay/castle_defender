class_name VikingBuildingArt
extends RefCounted
## Budynki zamku wikinga w epokach I–III (#1215, ADR 0192): długie domy z głowami smoków na szczytach i tarczami przy
## wejściu, dachy z darni (epoka I i chaty gospodarki w II), z gontu (II) i schodkowe dachy kościołów słupowych (III),
## złoty dach Długiego domu. Jarl i Konung różnią się tylko kolorem tarcz i proporców. Obrys w kratkach, statystyki
## i rodzaje się nie zmieniają, więc symulacja o tym nie wie. Place budowy i gruz zostają zwykłe, a epoki IV–VI mają zwykłe
## budynki z akcentami: głowy smoków, tarcze i proporce w kolorze władcy (#1216).
## Mieszko I (#1355, ADR 0238) ma ten sam układ: strzechę i gont, skrzyżowane deski zamiast głów smoków i biało-czerwone
## tarcze, a Palatium i Kapliczkę rysuje PolishBuildingArt.
## Jan III (#1356) odwrotnie: w epokach I–III same proporce i tarcze, a własny styl w IV–VI: czerwone dachówki ze złotą
## kalenicą i gałkami, Pałac i barokowa Kaplica (PolishBuildingArt).
## Zimą dachy mają od razu śnieżną rampę, bo ich drewno i darń to też kolory ścian i rekwizytów, których SnowCover
## nie może zabielić.
@warning_ignore_start("integer_division")

## Kto rządzi zamkiem: NONE to zwykłe budynki. TESTER (#1390) też ma zwykłe budynki, a jego światła i zębatki dokłada
## BuildingTextures na gotowym obrazie (TesterLooks.accent). Budynki SALADYN i MANSUR rysuje DesertBuildingArt (#1410),
## a MOLAY i JUNGINGEN CrusaderBuildingArt (#1432), nigdy pod śniegiem. NOBUNAGA i IEYASU rysuje JapanBuildingArt (#1456),
## ze zwykłym śniegiem.
enum Style { NONE, JARL, KONUNG, MIESZKO, JAN, TESTER, SALADYN, MANSUR, MOLAY, JUNGINGEN, NOBUNAGA, IEYASU }
## Style bez wyglądu z tej klasy (Look) i bez tarcz na murach.
const PLAIN_STYLES: Array[Style] = [Style.NONE, Style.TESTER, Style.SALADYN, Style.MANSUR, Style.MOLAY, Style.JUNGINGEN,
		Style.NOBUNAGA, Style.IEYASU]

## Najwyższa epoka (indeks) z rysunkami i dachami wikinga; w wyższych są tylko akcenty. U Jana odwrotnie.
const LAST_OWN_AGE := 2
## Budynki z własnym rysunkiem w epokach I–III; reszta domów dostaje tylko dach, głowy smoków i kolor proporca.
const OWN_KINDS: Array[int] = [BuildingTypes.Kind.MANOR, BuildingTypes.Kind.KEEP, BuildingTypes.Kind.GATE,
		BuildingTypes.Kind.BARRACKS, BuildingTypes.Kind.WARBAND_HOUSE, BuildingTypes.Kind.CHAPEL]
## Budynki bez zmian: pola, kopalnie, studnia, rowy, kopiec, Targ, Tablica, Śluza, Barbakan i Droga kryta. Wał i mur dostają tylko tarcze (shield_for).
const PLAIN_KINDS: Array[int] = [BuildingTypes.Kind.FLAX_FIELD, BuildingTypes.Kind.FARM, BuildingTypes.Kind.WELL,
		BuildingTypes.Kind.QUARRY, BuildingTypes.Kind.ORE_MINE, BuildingTypes.Kind.GOLD_MINE, BuildingTypes.Kind.DRY_MOAT,
		BuildingTypes.Kind.WATER_MOAT, BuildingTypes.Kind.MOUND, BuildingTypes.Kind.STAKES, BuildingTypes.Kind.PLATFORM,
		BuildingTypes.Kind.RAMPART, BuildingTypes.Kind.PALISADE, BuildingTypes.Kind.TROPHY, BuildingTypes.Kind.DECOY_TOWER,
		BuildingTypes.Kind.MARKET, BuildingTypes.Kind.NOTICE_BOARD, BuildingTypes.Kind.SLUICE,
		BuildingTypes.Kind.BARBICAN, BuildingTypes.Kind.COVERED_WAY]
## Budynki bez głów smoków w epokach IV–VI: Donżon, brama, budowle artyleryjskie, Sztab i Magazyn kazamatowy (#1086). Baszt i wież strażniczych nie ma tu,
## bo głów nie mają w żadnej epoce (dress).
const HEADLESS_KINDS: Array[int] = [BuildingTypes.Kind.KEEP, BuildingTypes.Kind.GATE, BuildingTypes.Kind.POWDER_HOUSE,
		BuildingTypes.Kind.SALTPETRE_WORKS, BuildingTypes.Kind.FOUNDRY, BuildingTypes.Kind.GLACIS,
		BuildingTypes.Kind.REDOUBT, BuildingTypes.Kind.LUNETTE, BuildingTypes.Kind.RAVELIN, BuildingTypes.Kind.HEADQUARTERS,
		BuildingTypes.Kind.CASEMATE_STORE]
## Od tego poziomu epoki domy mają głowy smoków (w epokach IV–VI od pierwszego).
const HEADS_LEVEL := 4
## Co która kratka wału i muru ma tarczę w każdej epoce.
const SHIELD_EVERY: Array[int] = [2, 2, 4, 4, 4, 4]
## Tarcze przy wejściu Donżonu i na wieżyczkach kamiennej bramy (3×1 i 1×3).
const KEEP_SHIELDS: Array[Vector2i] = [Vector2i(2, 12), Vector2i(11, 12)]
const GATE_SHIELDS: Array[Vector2i] = [Vector2i(1, 4), Vector2i(20, 4)]
const GATE_SHIELDS_V: Array[Vector2i] = [Vector2i(3, 2), Vector2i(3, 19)]
## Tarcze na słupach drewnianych wrót epok I–II.
const POST_SHIELDS: Array[Vector2i] = [Vector2i(0, 4), Vector2i(21, 4)]
const POST_SHIELDS_V: Array[Vector2i] = [Vector2i(3, 0), Vector2i(3, 21)]
## Lewy górny róg tarczy na kratce muru.
const SHIELD_AT := Vector2i(2, 3)

const TURF: Array[Color] = [Palette.TURF_DARK[0], Palette.TURF_DARK[1], Palette.TURF[1], Palette.GRASS[3]]
const SHINGLE: Array[Color] = [Palette.TIMBER[1], Palette.TIMBER[3], Palette.WOOD[2], Palette.WOOD[3]]
## Strzecha chat i domów Mieszka.
const POLE_THATCH: Array[Color] = [Palette.WOOD[1], Palette.THATCH[0], Palette.THATCH[1], Palette.THATCH[2]]
const STAVE: Array[Color] = [Palette.TIMBER[0], Palette.TIMBER[2], Palette.TIMBER[3], Palette.WOOD[3]]
## Złoty dach Długiego domu: w epokach I–II i ciemniejszy w III.
const GOLD: Array[Color] = [Palette.WOOD[1], Palette.WOOD[3], Palette.THATCH[1], Palette.THATCH[2]]
const GOLD_STAVE: Array[Color] = [Palette.WOOD[0], Palette.WOOD[2], Palette.THATCH[0], Palette.THATCH[2]]
## Dachówki Jana ze złotą kalenicą.
const RED_TILE: Array[Color] = [Palette.ROOF_TILE_RED[0], Palette.BRICK_RED[1], Palette.BRICK_RED[2], Palette.SANDSTONE[0]]

## Tarcze na mury (shield_for), rysowane raz.
static var _shields: Dictionary[int, ImageTexture] = {}


## Wygląd jednego budynku: władca, zima, epoka i poziom rysunku.
class Look:
	extends RefCounted
	var style := Style.JARL
	var snowy := false
	## Epoka rysunku (indeks).
	var age := 0
	## Poziom w epoce 1–5; gdy epoka ma jeden rysunek (BuildingTextures.art_level) albo same akcenty (IV–VI), zawsze 5.
	var level := 1

	## Czy epoka ma pełny styl władcy (własne rysunki i dachy), a nie same akcenty.
	func is_full() -> bool:
		return (age > LAST_OWN_AGE) == (style == Style.JAN)

	## Kolor proporców: czerwień Jarla i Mieszka, błękit Konunga, karmazyn Jana, w każdej epoce. Zawsze
	## z Palette.BUILDING_FLAGS, inaczej proporzec nie łopocze (BuildingTextures.find_flags).
	func flag() -> Color:
		match style:
			Style.KONUNG:
				return Palette.AGE_II_ACCENT
			Style.JAN:
				return Palette.BUILDING_FLAGS[2]
		return Palette.ACCENT

	## Drugi kolor tarcz: czerń Jarla, złoto Konunga i Jana, biel Mieszka.
	func trim() -> Color:
		match style:
			Style.JARL:
				return Palette.TIMBER[0]
			Style.MIESZKO:
				return Palette.INK
		return gold()

	## Złoto głów smoków; zimą kolor, którego śnieg nie rusza (SnowCover).
	func gold() -> Color:
		return Palette.WINDOW_GLOW[2] if snowy else Palette.THATCH[2]

	## Rampa dachu; zimą ten sam cień okapu i śnieg, a złoty dach i dachówki Jana zachowują złotą kalenicę.
	func roof(ramp: Array[Color]) -> Array[Color]:
		if not snowy:
			return ramp
		var top := gold() if ramp in [GOLD, GOLD_STAVE, RED_TILE] else Palette.SNOW[3]
		return [ramp[0], Palette.SNOW_GROUND[5], Palette.SNOW_GROUND[6], top]


static func style_of(ruler: String) -> Style:
	match ruler:
		Rulers.JARL:
			return Style.JARL
		Rulers.KONUNG:
			return Style.KONUNG
		Rulers.MIESZKO:
			return Style.MIESZKO
		Rulers.JAN:
			return Style.JAN
		Rulers.SALADYN:
			return Style.SALADYN
		Rulers.MANSUR:
			return Style.MANSUR
		Rulers.MOLAY:
			return Style.MOLAY
		Rulers.JUNGINGEN:
			return Style.JUNGINGEN
		Rulers.NOBUNAGA:
			return Style.NOBUNAGA
		Rulers.IEYASU:
			return Style.IEYASU
	return Style.TESTER if Rulers.is_tester(ruler) else Style.NONE


## Wygląd wikinga dla budynku albo null, gdy rysuje się zwyczajnie. `level`: poziom rysunku (BuildingTextures.art_level).
static func look_of(kind: int, level: int, state: int, style: Style, snowy: bool) -> Look:
	if style in PLAIN_STYLES or level < 1 or state == BuildingTypes.State.RUBBLE or kind in PLAIN_KINDS:
		return null
	var out := Look.new()
	out.style = style
	out.snowy = snowy
	out.age = Ages.of_level(level)
	out.level = level_in_age(kind, level)
	if style == Style.JAN and kind == BuildingTypes.Kind.MANOR:
		out.level = Ages.local_level(level)  # Pałac rośnie także w epokach IV–VI
	return out


## Poziom w epoce 1–5 dla własnego rysunku; najwyższy, gdy epoka ma jeden rysunek (BuildingTextures.art_level).
static func level_in_age(kind: int, level: int) -> int:
	var age := Ages.of_level(level)
	var grows := age <= LAST_OWN_AGE and (age == 0 or kind == BuildingTypes.Kind.MANOR \
			or AgeIiiBuildingArt.draws(kind, level) or (age == 1 and AgeIiBuildingArt.draws_levels(kind)))
	return Ages.local_level(level) if grows else BuildingTypes.MAX_LEVEL


# --- Dachy domów ---------------------------------------------------------------------------

## Czy domy mają dach władcy (epoki I–III, u Jana IV–VI), a nie zwykły.
static func has_roof(look: Look) -> bool:
	return look != null and look.is_full()


## Rampa dachu domu bez własnego rysunku: darń na chatach gospodarki (I–II) i wojsku epoki I, gont wytwórców
## i wojska epoki II, klepki w epoce III. U Mieszka strzecha zamiast darni, a gont także w epoce III. U Jana dachówki.
static func house_roof(look: Look, kind: int) -> Array[Color]:
	if look.style == Style.JAN:
		return look.roof(RED_TILE)
	if look.style == Style.MIESZKO:
		return look.roof(POLE_THATCH if _has_turf(look, kind) else SHINGLE)
	if look.age >= 2:
		return look.roof(STAVE)
	return look.roof(TURF if _has_turf(look, kind) else SHINGLE)


static func house_tex(look: Look, kind: int) -> int:
	if look.style == Style.JAN:
		return HouseKit.Tex.TILE
	return HouseKit.Tex.THATCH if (look.age < 2 or look.style == Style.MIESZKO) and _has_turf(look, kind) else HouseKit.Tex.SHINGLE


static func _has_turf(look: Look, kind: int) -> bool:
	var cat := BuildingTypes.category(kind)
	return cat == BuildingTypes.Category.ECONOMY or kind == BuildingTypes.Kind.HUNTER \
			or (look.age == 0 and cat != BuildingTypes.Category.PRODUCERS)


## Dach dużych budynków z własnym rysunkiem (Kwatery, izba bramna, brama epoki III): darń, gont i klepki wikinga,
## strzecha i gont Mieszka.
static func _hall_roof(look: Look) -> Array[Color]:
	if look.style == Style.MIESZKO:
		return look.roof(POLE_THATCH if look.age == 0 else SHINGLE)
	return look.roof(([TURF, SHINGLE, STAVE] as Array[Array])[look.age] as Array[Color])


## Znaki wikinga na rysunku zwykłego budynku: dach budynków spoza _draw_workshop, proporce w kolorze władcy,
## głowy smoków na kalenicy, a na przybudówce długiego domu i na wieży epok I–II także tarcze. W epokach IV–VI dach
## zostaje, a tarcze wiszą też przy wejściu Dworu, Donżonu i bramy (`vertical`: brama 1×3). Jan w epokach I–III ma same
## proporce i tarcze, a w IV–VI dachówki także zamiast łupku.
static func dress(img: Image, look: Look, kind: int, lean: int, vertical: bool) -> void:
	var own := has_roof(look)
	var jan := look.style == Style.JAN
	var roof := house_roof(look, kind) if own else _plain_roof(look, kind)
	if own and (kind in [BuildingTypes.Kind.LUMBER_HUT, BuildingTypes.Kind.MILL] or AgeIiiBuildingArt.PRODUCER_KINDS.has(kind)):
		for ramp: Array[Color] in [Palette.ROOF_THATCH, Palette.ROOF_GONT, Palette.ROOF_TILE_DARK]:
			_recolor(img, ramp, roof)
	if own and jan:
		_recolor(img, Palette.ROOF_SLATE, roof)
	_recolor_flags(img, look)
	if BuildingTypes.is_tower(kind):
		if kind == BuildingTypes.Kind.TOWER and look.age < 2 and look.level >= 3:
			_shield(img, look, Vector2i(3, 11), 0)
			_shield(img, look, Vector2i(10, 11), 1)
		return
	if kind in [BuildingTypes.Kind.WATCHTOWER, BuildingTypes.Kind.SIGNAL_TOWER]:
		return
	if not own and kind == BuildingTypes.Kind.MANOR:
		_accent_hall(img, look)
		return
	if not own and kind == BuildingTypes.Kind.CHAPEL:
		if jan:
			return
		_head(img, look, Vector2i(1, 2), -1)
		_head(img, look, Vector2i(6, 2), 1)
		return
	if (jan or not own) and kind in HEADLESS_KINDS:
		if look.level < 3:
			return
		if kind == BuildingTypes.Kind.KEEP:
			_shield_row(img, look, KEEP_SHIELDS)
		elif kind == BuildingTypes.Kind.GATE:
			_shield_row(img, look, _gate_shields(look, vertical))
		return
	if own and jan and OWN_KINDS.has(kind):
		_deepen_door(img, roof[0])
	if OWN_KINDS.has(kind) and lean != BuildingArt.Lean.SOUTH and look.level >= 3:
		var used := img.get_used_rect()
		var gap := used.size.x * 2 / 3 - 4
		# bryła stoi od zachodu, a przy murze od wschodu odbita; po drugiej stronie leżą rekwizyty
		var x0 := used.end.x - gap - 5 if lean == BuildingArt.Lean.EAST else used.position.x + 2
		for n in 2:
			_shield(img, look, Vector2i(x0 + n * gap, used.end.y - 4), n)
	if look.level >= HEADS_LEVEL and (own or not jan):
		_ridge_heads(img, look, roof[3], BuildingArt.shape_of(kind) == BuildingArt.Shape.PLAIN_NS)


## Drzwi Kwater widać spod okapu na 1 px: cień okapu nad nimi jest w kolorze drzwi, a nie dachówki, żeby stała przy nich
## pochodnia (BuildingTextures.find_door).
static func _deepen_door(img: Image, eave: Color) -> void:
	for y in range(1, img.get_height()):
		for x in img.get_width():
			if img.get_pixel(x, y).is_equal_approx(Palette.TIMBER[0]) and img.get_pixel(x, y - 1).is_equal_approx(eave):
				img.set_pixel(x, y - 1, Palette.TIMBER[0])


## Rampa zwykłego dachu w epokach IV–VI: wytwórcy epoki III i Rusznikarnia mają dach epoki, reszta własny.
static func _plain_roof(look: Look, kind: int) -> Array[Color]:
	if AgeIiiBuildingArt.PRODUCER_KINDS.has(kind) or AgeIvBuildingArt.KINDS.has(kind):
		return BuildingArt.age_roof(look.age)
	return BuildingArt.roof_ramp(kind)


## Akcenty Dworu epok IV–VI: głowy smoków na końcach kalenicy i tarcze po bokach frontu. Dwór na poziomie 1 epoki
## jest o piksel węższy z każdej strony. U Jana (epoki I–III) same tarcze, od poziomu 3.
static func _accent_hall(img: Image, look: Look) -> void:
	var left := clampi(img.get_used_rect().position.x, 1, 2)
	var right := img.get_width() - 1 - left
	if look.style != Style.JAN:
		_head(img, look, Vector2i(2, 5), -1)
		_head(img, look, Vector2i(img.get_width() - 3, 5), 1)
	elif look.level < 3:
		return
	_shield_row(img, look, [Vector2i(left, 10), Vector2i(right - 2, 10)])


static func _recolor_flags(img: Image, look: Look) -> void:
	var to: Array[Color] = []
	to.resize(Palette.BUILDING_FLAGS.size())
	to.fill(look.flag())
	_recolor(img, Palette.BUILDING_FLAGS, to)


static func _recolor(img: Image, from: Array[Color], to: Array[Color]) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 1.0:
				continue
			for i in from.size():
				if c.is_equal_approx(from[i]):
					img.set_pixel(x, y, to[i])
					break


## Głowy na końcach najdłuższego poziomego pasa koloru kalenicy `ridge` (co najmniej 4 px); dach z kalenicą
## północ–południe (`north_south`) ma jedną, na północnym szczycie.
static func _ridge_heads(img: Image, look: Look, ridge: Color, north_south: bool) -> void:
	var best := 0
	var at := Vector2i.ZERO
	for y in img.get_height():
		var run := 0
		for x in img.get_width() + 1:
			if x < img.get_width() and img.get_pixel(x, y).is_equal_approx(ridge):
				run += 1
				continue
			if run > best:
				best = run
				at = Vector2i(x - run, y)
			run = 0
	if best >= 4 and not north_south:
		_head(img, look, at, -1)
		_head(img, look, at + Vector2i(best - 1, 0), 1)
	else:
		_head(img, look, img.get_used_rect().position + Vector2i(2, 3), -1)


# --- Części ----------------------------------------------------------------------------------

## Głowa smoka na końcu kalenicy `at`: wygięta belka na zewnątrz, `dir` -1 na zachód, 1 na wschód. U Mieszka skrzyżowane
## deski szczytowe, u Jana złota gałka, takie same po obu stronach.
static func _head(img: Image, look: Look, at: Vector2i, dir: int) -> void:
	if look.style == Style.MIESZKO:
		# jasny krzyż 3×3 na ciemnym tle, żeby odcinał się od strzechy i od gontu; tło tylko na budynku
		for y in range(-2, 1):
			for x in range(-1, 2):
				var p := at + Vector2i(x, y)
				if (x + y) % 2 != 0:
					PixelCanvas.px(img, p.x, p.y, Palette.THATCH[2])
				elif Rect2i(Vector2i.ZERO, img.get_size()).has_point(p) and img.get_pixel(p.x, p.y).a > 0.0:
					PixelCanvas.px(img, p.x, p.y, Palette.WOOD[0])
		return
	if look.style == Style.JAN:
		PixelCanvas.rect(img, Rect2i(at.x, at.y - 1, 1, 2), look.gold())
		return
	PixelCanvas.px(img, at.x, at.y, Palette.WOOD[3])
	PixelCanvas.px(img, at.x + dir, at.y - 1, look.gold() if look.snowy else Palette.THATCH[1])
	PixelCanvas.px(img, at.x + dir, at.y - 2, look.gold())
	PixelCanvas.px(img, at.x + 2 * dir, at.y - 2, look.gold())


## Okrągła tarcza 3×3 z umbem, w ćwiartkach kolorów władcy; `n` nieparzyste zamienia kolory. Tarcza
## Mieszka jest zawsze taka sama: biało-czerwona po skosie. Tarcza Jana też: karmazynowy krzyż na złocie z fioletowym umbem.
static func _shield(img: Image, look: Look, at: Vector2i, n: int) -> void:
	var a := look.flag() if n % 2 == 0 else look.trim()
	var b := look.trim() if n % 2 == 0 else look.flag()
	var cols: Array[Color] = [b, a, a, a, Palette.STONE[2], b, b, b, a]
	if look.style == Style.MIESZKO:
		var w := look.trim()
		var r := look.flag()
		cols = [w, w, r, w, look.gold(), r, w, r, r]
	elif look.style == Style.JAN:
		var g := look.trim()
		var c := look.flag()
		cols = [g, c, g, c, Palette.AGE_V_ACCENT, c, g, c, g]
	for i in cols.size():
		PixelCanvas.px(img, at.x + i % 3, at.y + i / 3, cols[i])


## Proporzec w kolorze władcy na drzewcu w drugim kolorze.
static func _flag(img: Image, look: Look, at: Vector2i) -> void:
	PixelCanvas.pennant(img, at, look.flag())
	PixelCanvas.px(img, at.x, at.y, look.trim())


## Długi dom w `r`: dach z kalenicą wschód–zachód i zwężonymi końcami, pod nim ściana z desek z drzwiami i oknami.
## `shields`: liczba tarcz po bokach drzwi; `flag`: proporzec z lewej strony dachu.
static func _longhouse(img: Image, look: Look, r: Rect2i, ramp: Array[Color], tex: int, shields: int, heads: bool,
		hearth: bool, flag: bool) -> void:
	var w := r.size.x
	var h := r.size.y
	# osobny obraz: obrys domu z przodu oddziela go od dachu domu za nim
	var house := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	for j in h:
		for i in w:
			var e := mini(i, w - 1 - i)
			var inset := 2 if e == 0 else (1 if e <= 2 else 0)
			if j < inset or j >= h - inset:
				continue
			var x := r.position.x + i
			var y := r.position.y + j
			var col := HouseKit._roof_pixel(i, j, w, h, HouseKit.Roof.GABLE_EW, ramp, tex, false, 5, x, y, ramp[0])
			if j == h - 1 - inset:
				col = ramp[0]
			if e == 0:
				col = Palette.WOOD[3] if i == 0 else Palette.WOOD[2]  # deska szczytowa
			PixelCanvas.px(house, x, y, col)
	var mid := r.position.y + (h - 1) / 2
	var door := w / 2 - 2
	var left := r.position.x + 1
	PixelCanvas.rect(house, Rect2i(left, r.end.y - 1, w - 2, 1), Palette.TIMBER[0])
	HouseKit.facade(house, left, r.end.y, w - 2, [door] as Array[int], [] as Array[int], HouseKit.board_wall())
	for i in range(0, w - 2, 4):
		if absi(i - door) > 3:
			PixelCanvas.px(house, left + i, r.end.y, Palette.WINDOW_GLOW[2])
	if w >= 12:
		var cx := r.position.x + w / 2 - 1
		HouseKit.gable_front(house, cx, r.end.y, 3)
		if heads:
			PixelCanvas.px(house, cx - 1, r.end.y - 4, look.gold())
			PixelCanvas.px(house, cx + 2, r.end.y - 4, look.gold())
	if hearth:
		PixelCanvas.px(house, r.position.x + w / 2 + 2, mid, Palette.BUILDING_OUTLINE)
		PixelCanvas.px(house, r.position.x + w / 2 + 3, mid, Palette.WINDOW_GLOW[1])
	if flag:
		_flag(house, look, Vector2i(r.position.x + 2, mid - 2))
	BuildingArt._outline_and_light(house)
	for n in shields:
		var west := n % 2 == 0
		var k := n / 2
		_shield(house, look, Vector2i(r.position.x + (1 + k * 4 if west else w - 4 - k * 4), r.end.y - 1), k + (0 if west else 1))
	if heads:
		_head(house, look, Vector2i(r.position.x, mid), -1)
		_head(house, look, Vector2i(r.end.x - 1, mid), 1)
	img.blend_rect(house, Rect2i(Vector2i.ZERO, house.get_size()), Vector2i.ZERO)


## Dach kościoła słupowego: czterospadowy `r`, a przy `two` na nim mniejszy dach `upper` (HouseKit.Roof), oddzielony
## cieniem. Zwraca prostokąt najwyższego dachu.
static func _tiered_roof(img: Image, r: Rect2i, ramp: Array[Color], upper: int, two: bool) -> Rect2i:
	HouseKit.roof(img, r, HouseKit.Roof.HIP, ramp, HouseKit.Tex.SHINGLE, false, 7)
	if not two:
		return r
	var top := Rect2i(r.position + Vector2i(3, 1), r.size - Vector2i(6, 5))
	PixelCanvas.rect(img, Rect2i(top.position.x, top.end.y, top.size.x, 1), Palette.BUILDING_OUTLINE)
	HouseKit.roof(img, top, upper, ramp, HouseKit.Tex.SHINGLE, false, 8)
	return top


static func _shield_row(img: Image, look: Look, spots: Array[Vector2i]) -> void:
	for n in spots.size():
		_shield(img, look, spots[n], n)


# --- Własne rysunki --------------------------------------------------------------------------

## Czy budynek ma własny rysunek (epoki I–III, a u Jana Pałac i Kaplica w IV–VI); przy murze długie domy zostają przybudówkami (BuildingArt._draw_workshop i dress).
static func draws(look: Look, kind: int, lean: int) -> bool:
	return has_roof(look) and lean == BuildingArt.Lean.NONE \
			and (PolishBuildingArt.KINDS if look.style == Style.JAN else OWN_KINDS).has(kind)


## Rysuje cały (nieuszkodzony) budynek z OWN_KINDS, z obrysem i ozdobami.
static func draw(img: Image, look: Look, kind: int, vertical: bool) -> void:
	if look.style in [Style.MIESZKO, Style.JAN] and PolishBuildingArt.KINDS.has(kind):
		PolishBuildingArt.draw(img, look, kind)
		return
	match kind:
		BuildingTypes.Kind.MANOR:
			_draw_hall(img, look)
		BuildingTypes.Kind.KEEP:
			_draw_keep(img, look)
		BuildingTypes.Kind.GATE:
			_draw_gate(img, look, vertical)
		BuildingTypes.Kind.BARRACKS, BuildingTypes.Kind.WARBAND_HOUSE:
			_draw_quarters(img, look)
		BuildingTypes.Kind.CHAPEL:
			if look.age == 0:
				_draw_rune_stone(img, look)
			else:
				_draw_chapel(img, look)


## Długi dom (Dwór) ze złotym dachem. Poziomy w epoce I: 1 mała izba, 2 z dymnikiem, 3 dłuższy dom z tarczami, 4 z głowami
## smoków, 5 z proporcem. Epoka II: gont, od 2 górny dach, od 3 jego głowy, od 4 proporzec. Epoka III: kamienna ściana,
## od 2 górny dach, od 3 tarcze, od 4 głowy smoków, od 5 proporzec.
static func _draw_hall(img: Image, look: Look) -> void:
	var lv := look.level
	if look.age == 0:
		var r := Rect2i(2, 4, 12, 8) if lv < 3 else Rect2i(1, 3, 14, 9)
		_longhouse(img, look, r, look.roof(GOLD), HouseKit.Tex.THATCH, 2 if lv >= 3 else 0, lv >= HEADS_LEVEL, lv >= 2, lv >= 5)
		return
	if look.age == 1:
		var gold := look.roof(GOLD)
		_longhouse(img, look, Rect2i(1, 3, 14, 9), gold, HouseKit.Tex.SHINGLE, 2, true, lv < 2, false)
		if lv >= 2:
			HouseKit.roof(img, Rect2i(4, 1, 8, 5), HouseKit.Roof.GABLE_EW, gold, HouseKit.Tex.SHINGLE, false, 4)
			PixelCanvas.rect(img, Rect2i(4, 6, 8, 1), Palette.BUILDING_OUTLINE)
			PixelCanvas.rect(img, Rect2i(4, 0, 8, 1), Palette.BUILDING_OUTLINE)
		if lv >= 4:
			_flag(img, look, Vector2i(6, 1))
			PixelCanvas.px(img, 9, 2, gold[2])  # wcięcie płachty leży na dachu
		if lv >= 3:
			_head(img, look, Vector2i(4, 3), -1)
			_head(img, look, Vector2i(11, 3), 1)
		return
	HouseKit.stone_front(img, 2, 10, 12, 4, Palette.LIMESTONE_DARK, 82)
	var top := _tiered_roof(img, Rect2i(1, 2, 14, 9), look.roof(GOLD_STAVE), HouseKit.Roof.GABLE_EW, lv >= 2)
	PixelCanvas.rect(img, Rect2i(7, 12, 2, 2), Palette.TIMBER[0])
	for x: int in [5, 10]:
		PixelCanvas.px(img, x, 12, Palette.WINDOW_GLOW[2])
	if lv >= 5:
		_flag(img, look, Vector2i(6, 3))
	BuildingArt._outline_and_light(img)
	if lv >= 3:
		_shield(img, look, Vector2i(2, 11), 0)
		_shield(img, look, Vector2i(11, 11), 1)
	if lv >= HEADS_LEVEL:
		var ridge := top.position.y + (top.size.y - 1) / 2
		_head(img, look, Vector2i(top.position.x, ridge), -1)
		_head(img, look, Vector2i(top.end.x - 1, ridge), 1)


## Donżon: wieża z bali (I–II) albo z wapienia (III) pod schodkowym dachem. Poziomy: 1 wieża, 2 szersza, 3 górny dach,
## 4 głowy smoków, 5 tarcze i proporzec.
static func _draw_keep(img: Image, look: Look) -> void:
	var lv := look.level
	var roof := Rect2i(2, 2, 12, 10) if lv < 2 else Rect2i(1, 1, 14, 11)
	if look.age < 2:
		var w := roof.size.x - 2
		HouseKit.facade(img, roof.position.x + 1, 12, w, [w / 2 - 1] as Array[int], [2, w - 3] as Array[int],
				HouseKit.board_wall())
	else:
		HouseKit.stone_front(img, roof.position.x, 11, roof.size.x, 4, Palette.LIMESTONE_DARK, 77)
		PixelCanvas.rect(img, Rect2i(7, 13, 2, 2), Palette.TIMBER[0])
	var top := _tiered_roof(img, roof, look.roof(SHINGLE if look.age < 2 or look.style == Style.MIESZKO else STAVE), HouseKit.Roof.HIP, lv >= 3)
	if lv >= 5:
		_flag(img, look, Vector2i(6, 3))
	BuildingArt._outline_and_light(img)
	if lv >= HEADS_LEVEL:
		var inset := 0 if look.style == Style.MIESZKO else 1  # szersze deski Mieszka nie wchodzą na proporzec
		_head(img, look, top.position + Vector2i(inset, 2), -1)
		_head(img, look, Vector2i(top.end.x - 1 - inset, top.position.y + 2), 1)
	if lv >= 5:
		_shield_row(img, look, KEEP_SHIELDS)


## Kwatery i Dwór drużyny: długi dom, a w budynku wysokim na 3 kratki dwa, jeden za drugim. Poziomy: 1 krótki dom,
## 2 z dymnikiem, 3 z parą tarcz, 4 z głowami smoków, 5 z pełnym rzędem tarcz i proporcem.
static func _draw_quarters(img: Image, look: Look) -> void:
	var lv := look.level
	var ramp := _hall_roof(look)
	var tex := HouseKit.Tex.THATCH if look.age == 0 else HouseKit.Tex.SHINGLE
	var size := img.get_size()
	var wide := size.x > 2 * BuildingArt.CELL
	var shields := 0 if lv < 3 else (4 if lv >= 5 and wide else 2)
	var heads := lv >= HEADS_LEVEL
	var cut := 1 if lv < 2 else 0
	if size.y < 3 * BuildingArt.CELL:
		_longhouse(img, look, Rect2i(1 + cut, 3, size.x - 2 - 2 * cut, 9), ramp, tex, shields, heads, lv >= 2, lv >= 5)
		return
	_longhouse(img, look, Rect2i(1 + cut, 2, size.x - 2 - 2 * cut, 8), ramp, tex, 0, heads, lv >= 2, lv >= 5)
	var front := Rect2i(3, 12, size.x - 6, 8) if wide else Rect2i(2, 12, size.x - 4, 8)
	_longhouse(img, look, front, ramp, tex, shields, heads, lv >= 2, false)


## Brama. Epoki I–II: zwykłe wrota grodowe, od 3 tarcze na słupach, od 4 izba pod dachem z darni albo gontu z rzędem
## tarcz, od 5 głowy smoków. Epoka III: kamienna brama, od 3 tarcze na wieżyczkach.
static func _draw_gate(img: Image, look: Look, vertical: bool) -> void:
	var lv := look.level
	var length := 3 * BuildingArt.CELL
	var spots: Array[Vector2i] = []
	if look.age == 2:
		AgeIiiBuildingArt.draw(img, BuildingTypes.Kind.GATE, lv, 0, vertical, BuildingTypes.State.INTACT, look.age)
		_recolor(img, Palette.ROOF_TILE_DARK, _hall_roof(look))
		_recolor_flags(img, look)
		if lv >= 3:
			spots = _gate_shields(look, vertical)
	elif lv < HEADS_LEVEL:
		BuildingArt._draw_gate(img, lv, vertical)
		if lv >= 3:
			spots = _gate_shields(look, vertical)
	else:
		_gate_house(img, look, vertical, length)
		spots.assign([Vector2i(3, 21)] if vertical else [Vector2i(3, 5), Vector2i(7, 5), Vector2i(14, 5), Vector2i(18, 5)])
		if lv >= 5:
			_head(img, look, Vector2i(2, 3) if vertical else Vector2i(2, 2), -1)
			_head(img, look, Vector2i(5, 3) if vertical else Vector2i(length - 3, 2), 1)
	_shield_row(img, look, spots)


## Miejsca tarcz na bramie: na słupach wrót epok I–II i na wieżyczkach kamiennej bramy.
static func _gate_shields(look: Look, vertical: bool) -> Array[Vector2i]:
	if look.age >= 2:
		return GATE_SHIELDS_V if vertical else GATE_SHIELDS
	return POST_SHIELDS_V if vertical else POST_SHIELDS


## Izba bramna epok I–II: słupy na końcach i długi dach nad przejazdem; w bramie poziomej od południa widać ścianę.
static func _gate_house(img: Image, look: Look, vertical: bool, length: int) -> void:
	var ramp := _hall_roof(look)
	var tex := HouseKit.Tex.THATCH if look.age == 0 else HouseKit.Tex.SHINGLE
	for a: int in [0, length - 3]:
		var post := Rect2i(1, a, 6, 3) if vertical else Rect2i(a, 1, 3, 7)
		PixelCanvas.rect(img, post, Palette.TIMBER[2])
		PixelCanvas.rect(img, Rect2i(post.position, Vector2i(6, 1) if vertical else Vector2i(1, 7)), Palette.TIMBER[3])
	if vertical:
		HouseKit.roof(img, Rect2i(1, 2, 6, length - 5), HouseKit.Roof.GABLE_NS, ramp, tex, false, 6)
		return
	HouseKit.roof(img, Rect2i(2, 0, length - 4, 5), HouseKit.Roof.GABLE_EW, ramp, tex, false, 6)
	PixelCanvas.rect(img, Rect2i(3, 5, length - 6, 3), Palette.TIMBER[1])
	PixelCanvas.rect(img, Rect2i(length / 2 - 2, 5, 4, 3), Palette.BUILDING_OUTLINE)  # przejazd


## Kamień runiczny (Kapliczka epoki I). Poziomy: 1 mały głaz, 2 udeptana ziemia przed nim, 3 wysoki kamień, 4 runy
## w kolorze władcy, 5 dary u stóp.
static func _draw_rune_stone(img: Image, look: Look) -> void:
	if look.level >= 2:
		_trodden_ground(img)
	var rune := look.flag() if look.level >= 4 else Palette.STONE_DARK[0]
	if look.level < 3:
		HouseKit.stamp(img, Vector2i(2, 2), [".77.", "7886", "7A86", "78A6", "7765"] as Array[String], rune, Palette.STONE_DARK)
		return
	HouseKit.stamp(img, Vector2i(1, 0), [".777..", "78887.", "78A876", "7A8A76", "78A876", "78AA76", "777665"] as Array[String],
			rune, Palette.STONE_DARK)
	if look.level >= 5:
		_offerings(img, look)


## Udeptana ziemia przed Kapliczką epoki I.
static func _trodden_ground(img: Image) -> void:
	for y in range(5, 8):
		for x in range(1, 7):
			PixelCanvas.px(img, x, y, PixelCanvas.dither(x, y, Palette.EARTH[2], Palette.EARTH[1]))


## Dary po bokach Kapliczki epoki I.
static func _offerings(img: Image, look: Look) -> void:
	for x: int in [0, 7]:
		PixelCanvas.px(img, x, 6, look.gold())
		PixelCanvas.px(img, x, 7, Palette.WOOD[1])


## Kaplica (1×1) jak kościół słupowy: ściana z desek z drzwiami pod stromym dachem. Poziomy w epoce II: 1 jeden dach,
## 2 drugi nad nim, 3 okna, 4 głowy smoków, 5 tarcze w kolorach władcy przy wejściu. Epoka III jak II.5 w ciemnych klepkach.
static func _draw_chapel(img: Image, look: Look) -> void:
	var lv := look.level
	var ramp := look.roof(SHINGLE if look.age == 1 else STAVE)
	# jasne deski po bokach ciemnych drzwi, żeby wejście było widać
	PixelCanvas.rect(img, Rect2i(1, 6, 6, 2), Palette.TIMBER[3])
	for x: int in [1, 6]:
		PixelCanvas.rect(img, Rect2i(x, 6, 1, 2), Palette.TIMBER[1])
	PixelCanvas.rect(img, Rect2i(3, 6, 2, 2), Palette.TIMBER[0])
	if lv >= 3:
		for x: int in [2, 5]:
			PixelCanvas.px(img, x, 6, Palette.WINDOW_GLOW[2])
	# dolny dach: połać, okap szerszy od ściany i cień pod nim
	PixelCanvas.rect(img, Rect2i(1, 3, 6, 1), ramp[3])
	PixelCanvas.rect(img, Rect2i(0, 4, 8, 1), ramp[2])
	PixelCanvas.rect(img, Rect2i(1, 5, 6, 1), Palette.BUILDING_OUTLINE)
	if lv < 2:
		PixelCanvas.rect(img, Rect2i(2, 2, 4, 1), ramp[2])
	else:
		PixelCanvas.rect(img, Rect2i(3, 0, 2, 1), ramp[3])
		PixelCanvas.rect(img, Rect2i(2, 1, 4, 1), ramp[2])
		PixelCanvas.rect(img, Rect2i(2, 2, 4, 1), Palette.BUILDING_OUTLINE)
	if lv >= HEADS_LEVEL:
		for p: Vector2i in [Vector2i(0, 3), Vector2i(7, 3), Vector2i(1, 0), Vector2i(6, 0)]:
			PixelCanvas.px(img, p.x, p.y, look.gold())
	if lv >= 5:
		for x: int in [0, 7]:
			PixelCanvas.px(img, x, 6, look.flag())
			PixelCanvas.px(img, x, 7, look.trim())


# --- Tarcze na murach --------------------------------------------------------------------------

## Tarcza na kratce `cell` wału, ostrokołu albo muru (do narysowania na odcinku w SHIELD_AT) albo null. Co druga kratka
## w epokach I–II, co czwarta od III; o miejscu decyduje tylko kratka, więc zamek wygląda tak samo u każdego. Odcinek
## z wyrwą albo zburzony tarczy nie ma.
static func shield_for(style: Style, kind: int, level: int, state: int, cell: Vector2i) -> ImageTexture:
	if style in PLAIN_STYLES or level < 1 or state >= BuildingTypes.State.BREACHED \
			or not kind in [BuildingTypes.Kind.RAMPART, BuildingTypes.Kind.PALISADE]:
		return null
	var every := SHIELD_EVERY[Ages.of_level(level)]
	if posmod(cell.x + cell.y, every) != 0:
		return null
	return _shield_texture(style, (cell.x + cell.y) / every % 2)


static func _shield_texture(style: Style, n: int) -> ImageTexture:
	var k := style * 2 + n
	if not _shields.has(k):
		var look := Look.new()
		look.style = style
		var img := Image.create(3, 3, false, Image.FORMAT_RGBA8)
		_shield(img, look, Vector2i.ZERO, n)
		_shields[k] = BuildingTextures.texture_of(img)
	return _shields[k]
