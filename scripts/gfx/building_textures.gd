class_name BuildingTextures
extends RefCounted
## Cache tekstur budynków. Każda kombinacja (rodzaj, poziom, stan, maska) jest rysowana raz,
## przy pierwszym użyciu albo w warm_up(), a potem zwracana z pamięci jako ImageTexture.
## Zimą (`winter`, motyw z panelu admina, #729, ADR 0143) na każdy obraz idzie SnowCover; drzwi i proporce
## wykrywa się przed śniegiem. Motyw należy do całego cache: jego zmiana czyści wszystkie tekstury.

## Śnieg na budynkach i podwórzach; ustawić przed warm_up().
var winter := false:
	set(on):
		if on != winter:
			winter = on
			_clear()
## Lampki świąteczne (FairyLights, #729): miejsca girland wykryte razem z teksturą; ustawić przed warm_up().
var festive := false:
	set(on):
		if on != festive:
			festive = on
			_clear()

## Budynki wikinga, Mieszka I, Jana III, władców testerów, pustyni, krzyżowców i Japonii (#1215, #1355, #1356, #1390, #1407,
## #1432, #1456): styl całego cache, ustawia go tylko styled().
var style := VikingBuildingArt.Style.NONE
## Osobne cache stylów: własny zamek i cel ataku mogą mieć naraz różne.
var _styled: Dictionary[int, BuildingTextures] = {}

var _cache: Dictionary[int, ImageTexture] = {}
## Zamalowana część obrazu każdej tekstury (do przyklejania budynków do murów, #149).
var _used: Dictionary[int, Rect2i] = {}
## Cienie rzucane na trawę (#150), z tym samym kluczem co tekstura, liczone przy pierwszym użyciu.
var _shadows: Dictionary[int, ImageTexture] = {}
## Brak drzwi na teksturze (find_door).
const NO_DOOR := Vector2i(-1, -1)

## Proporce na teksturze (#36): Vector4i(x płachty przy drzewcu, y, kierunek ±1, epoka koloru z Palette.BUILDING_FLAGS
## albo TESTER_FLAG, SALADYN_FLAG i dalsze), wykryte raz na obrazie razem z teksturą. AmbientView rysuje na nich łopotanie.
var _flags: Dictionary[int, Array] = {}
## Zamiast epoki koloru: świecący proporzec władcy testerów (#1390).
const TESTER_FLAG := -1
## Proporce władców pustyni (#1410).
const SALADYN_FLAG := -2
const MANSUR_FLAG := -3
## Białe proporce krzyżowców z czarnym znakiem (#1432, flag_low).
const MOLAY_FLAG := -4
const JUNGINGEN_FLAG := -5
## Proporce władców Japonii (#1456, JapanBuildingArt.flag).
const NOBUNAGA_FLAG := -6
const IEYASU_FLAG := -7
## Styl z kolorami pustyni albo Japonii → jego proporzec.
const STYLE_FLAGS: Dictionary[int, int] = {
	VikingBuildingArt.Style.SALADYN: SALADYN_FLAG,
	VikingBuildingArt.Style.MANSUR: MANSUR_FLAG,
	VikingBuildingArt.Style.MOLAY: MOLAY_FLAG,
	VikingBuildingArt.Style.JUNGINGEN: JUNGINGEN_FLAG,
	VikingBuildingArt.Style.NOBUNAGA: NOBUNAGA_FLAG,
	VikingBuildingArt.Style.IEYASU: IEYASU_FLAG,
}
## Drzwi na teksturze (#850): lewy górny róg w pikselach obrazu albo NO_DOOR, wykryte raz razem z teksturą.
## TorchLights stawia przy nich pochodnię.
var _doors: Dictionary[int, Vector2i] = {}
## Podwórza z ubitej ziemi (#667, BuildingArt.yard_image) pod cieniem, z kluczem całego budynku; null to brak podwórza.
var _grounds: Dictionary[int, ImageTexture] = {}
## Okapy przybudówek nad szparą przy murze (#830, BuildingArt.eave_image): klucz (klucz budynku, klucz kratki muru,
## kierunek i numer kratki boku); null to brak okapu.
var _eaves: Dictionary[Vector3i, ImageTexture] = {}
## Lampki świąteczne (#729) z tym samym kluczem co tekstura.
var _lights: Dictionary[int, Array] = {}


## Tekstury zamku władcy `ruler`: te same albo osobny cache w jego stylu, z tym samym motywem zimy, a na pustyni bez śniegu.
## Rysowanie zamku (CastleView.drawing_of), światła i proporce biorą je same z BuildGrid.ruler.
func styled(ruler: String) -> BuildingTextures:
	var want := VikingBuildingArt.style_of(ruler)
	if style != VikingBuildingArt.Style.NONE or want == style:
		return self
	var out: BuildingTextures = _styled.get(want)
	if out == null:
		out = BuildingTextures.new()
		out.style = want
		_styled[want] = out
	out.winter = winter and not Rulers.has_desert(ruler)
	out.festive = festive
	return out


## Poziom rysunku: 0–5 jak poziom w epoce I, a wszystkie poziomy kolejnej epoki to jeden rysunek
## jej pierwszego poziomu (#34): 6 dla epoki II (6–10) i 11 dla epoki III (11–15, #104), czyli budynek
## z poziomu 5 ze znakami epoki. Wyjątki mają własny rysunek na każdym poziomie: Dwór (#81, #104) w epokach II
## i III oraz kamienne budowle epoki III (#103, AgeIiiBuildingArt: mury, brama, baszta, donżon, wał i fosa).
## Młyn i Kaplica (#436) mają własny rysunek na każdym poziomie epoki II, a w epoce III jeden. Budowle epoki IV
## (#620, AgeIvBuildingArt) mają własny rysunek na każdym poziomie 16–20, a pozostałe budynki jeden rysunek epoki IV
## (poziom 16: układ III.5 w chłodnym kamieniu pod łupkiem, #667). Poziomy epok V i VI (21–30) mają rysunek IV.5
## (BuildingArt.LAST_ART_LEVEL, #956), Dwór V i VI własny na każdym poziomie, a Kurtyna ziemna (#958), Odlewnia dział (#960)
## Bastion (#959), Rawelin (#1256) i Droga kryta (#1257, AgeVBuildingArt) własny na każdym poziomie epoki V i w epoce VI rysunek V.5 (#1084). Śluza (#1273) i Barbakan (#615) mają własny na każdym poziomie 16–30.
static func art_level(level: int, kind: int = -1) -> int:
	var lv := clampi(level, 0, Ages.MAX_TOTAL_LEVEL)
	# Trofeum sezonu (#822): poziom rysunku niesie ligę i miejsce zwycięzcy (BuildingArt.trophy_level), bez epok
	if kind == BuildingTypes.Kind.TROPHY:
		return clampi(level, 0, BuildingArt.TROPHY_MAX_LEVEL)
	# budynek złota (#1036, ADR 0148): każdy z 18 poziomów ma własny rysunek (sztaby złota poziomów epoki)
	if BuildConfig.is_gold_building(kind):
		return clampi(level, 0, BuildConfig.GOLD_LEVELS_PER_AGE * Ages.COUNT)
	if AgeViBuildingArt.draws(kind, lv) or SluiceArt.draws(kind, lv) or BarbicanArt.draws(kind, lv):
		return lv
	if AgeVBuildingArt.draws_wall(kind, lv) or AgeVBuildingArt.draws(kind, lv):
		return mini(lv, AgeVBuildingArt.LAST_LEVEL)
	if kind != BuildingTypes.Kind.MANOR:
		lv = mini(lv, BuildingArt.LAST_ART_LEVEL)
	if AgeIvBuildingArt.draws(kind, lv) or AgeIvBuildingArt.draws_wall(kind, lv):
		return lv
	# epoka IV (#667, ADR 0071): jeden rysunek na całą epokę, układ III.5 w materiałach epoki IV (Dwór ma własny)
	if kind != BuildingTypes.Kind.MANOR and Ages.of_level(lv) >= 3:
		return Ages.total_level(3, 1)
	if kind != BuildingTypes.Kind.MANOR:
		lv = mini(lv, BuildingArt.LAST_DRAWN_LEVEL)
	var age := Ages.of_level(lv)
	if kind == BuildingTypes.Kind.MANOR or age == 0 or AgeIiiBuildingArt.draws(kind, lv) \
			or (age == 1 and AgeIiBuildingArt.draws_levels(kind)):
		return lv
	return Ages.total_level(Ages.of_level(lv), 1)


## Poziomów rysunku w kluczu cache: poziomy epok i poziomy trofeum (liga i miejsce zwycięzcy, #877), żeby klucz
## jednego rodzaju nie wchodził na następny.
const LEVEL_SLOTS := maxi(Ages.MAX_TOTAL_LEVEL, BuildingArt.TROPHY_MAX_LEVEL)

## `cells` (obrys w kratkach, BuildingArt.footprint) odróżnia budynek ze starszego zapisu w starym
## rozmiarze od nowego (#340). Każdy bok mieści się w 0–7 kratkach. `banner`: liga proporca Kwatery weteranów na
## Donżonie (#817, -1 bez proporca).
static func key(kind: int, level: int, state: int, mask: int, vertical: bool = false, lean: int = 0,
		cells: Vector2i = Vector2i.ZERO, banner: int = -1) -> int:
	var c := BuildingArt.footprint(kind, cells)
	var k := ((((kind * (LEVEL_SLOTS + 1) + level) * 4 + state) * 16 + mask) * 2 + (1 if vertical else 0)) * 5 + lean
	return ((k * 8 + c.x) * 8 + c.y) * (Palette.LEAGUES.size() + 1) + banner + 1


## Liga proporca Kwatery weteranów (#817), od której zależy rysunek: tylko cały (nieuszkodzony) Donżon po budowie
## i liga 0..5; inaczej -1.
static func banner_of(kind: int, level: int, state: int, banner: int) -> int:
	if kind != BuildingTypes.Kind.KEEP or level < 1 or state != BuildingTypes.State.INTACT:
		return -1
	return banner if banner >= 0 and banner < Palette.LEAGUES.size() else -1


## Klucz cache dla wariantu po sprowadzeniu parametrów do tych, od których zależy rysunek.
func _key_of(kind: int, level: int, state: int, mask: int, vertical: bool, lean: int, cells: Vector2i) -> int:
	var m := _art_mask(kind, mask)
	var v := vertical and kind == BuildingTypes.Kind.GATE
	var lv := art_level(level, kind)
	var ln := lean if BuildingArt.can_lean(kind) else 0
	return key(kind, lv, state, m, v, ln, cells)


## Maska, od której zależy rysunek. Fosa sucha latem wygląda tak samo przy każdej (jedna tekstura na poziom), zimą ma
## śnieg na brzegach bez sąsiedniej fosy.
func _art_mask(kind: int, mask: int) -> int:
	if not BuildingTypes.has_mask(kind) or (kind == BuildingTypes.Kind.DRY_MOAT and not winter):
		return 0
	return mask


## Tekstura budynku. Maska N/E/S/W liczy się tylko dla wału, palisady, fos, Stoku i Drogi krytej (_art_mask), `vertical` tylko dla bramy.
## `lean`: przybudówka przy murze (BuildingArt.Lean, #149), tylko dla rodzajów z BuildingArt.can_lean.
## `cells`: obrys budynku w kratkach (BuildGrid.cells_of, #340); zero to rozmiar rodzaju.
## `banner`: liga proporca Kwatery weteranów na Donżonie (#817, banner_of); proporzec rysuje się na gotowym obrazie
## i ma własny wpis w cache, więc powstaje raz na ligę.
func draw_building(kind: int, level: int, state: int = BuildingTypes.State.INTACT, mask: int = 0,
		vertical: bool = false, lean: int = 0, cells: Vector2i = Vector2i.ZERO, banner: int = -1) -> ImageTexture:
	var m := _art_mask(kind, mask)
	var v := vertical and kind == BuildingTypes.Kind.GATE
	var lv := art_level(level, kind)
	var ln := lean if BuildingArt.can_lean(kind) else 0
	var b := banner_of(kind, lv, state, banner)
	var k := key(kind, lv, state, m, v, ln, cells, b)
	var tex: ImageTexture = _cache.get(k)
	if tex == null:
		var img := BuildingArt.make_image(kind, lv, state, m, v, ln, BuildingArt.footprint(kind, cells), style, winter)
		BuildingArt.draw_veteran_banner(img, b)
		_used[k] = img.get_used_rect()
		_flags[k] = find_flags(img)
		_doors[k] = find_door(img)
		# mur ciągnący się na północ, pionowa brama i przybudówka oparta od północy: górny brzeg to styk, nie niebo
		var open_top := m & BuildingTypes.N == 0 and not v and ln != BuildingArt.Lean.NORTH
		var lit := festive and state == BuildingTypes.State.INTACT and FairyLights.has_lights(kind)
		_lights[k] = FairyLights.detect(img, kind, open_top, _doors[k]) if lit else ([] as Array[Vector3i])
		if JapanBuildingArt.is_japan(style):
			JapanBuildingArt.paint(img, style, kind, lv)  # przed śniegiem, który zna jego dachy
		if winter:
			var intact := state == BuildingTypes.State.INTACT
			SnowCover.apply(img, open_top and not BuildingTypes.is_moat(kind), intact)
			if BuildingTypes.is_moat(kind) and intact:
				# Fosa wodna ma własną skarpę 2 px: śnieg tylko na jej koronie, kamień zostaje widoczny
				SnowCover.apply_rim(img, m, 1 if kind == BuildingTypes.Kind.WATER_MOAT else 2)
		if style == VikingBuildingArt.Style.TESTER and lv >= 1:
			# po śniegu i po wykryciu proporców, bo oba szukają zwykłych kolorów
			TesterLooks.accent(img, kind, state)
			_recolor_flags(k, TESTER_FLAG)
		if DesertBuildingArt.is_sandy(style):
			DesertBuildingArt.paint(img, style, kind, lv)
			BuildingArt.draw_veteran_banner(img, b)  # barwa ligi zostaje, a nie pustynna
			_recolor_flags(k, STYLE_FLAGS[style])
			_mark_flags(img, _flags[k])
		elif JapanBuildingArt.is_japan(style):
			_recolor_flags(k, STYLE_FLAGS[style])
			_paint_flags(img, _flags[k])
			BuildingArt.draw_veteran_banner(img, b)
		tex = texture_of(img)
		_cache[k] = tex
	return tex


## Proporce tekstury `k` w kolorze władcy `col` (TESTER_FLAG i dalsze) zamiast epoki.
func _recolor_flags(k: int, col: int) -> void:
	var found: Array[Vector4i] = []
	for f: Vector4i in _flags[k]:
		found.append(Vector4i(f.x, f.y, f.z, col))
	_flags[k] = found


## Czarny znak na białych proporcach krzyżowców: dolny rząd u de Molaya (czarno-biała chorągiew templariuszy, z czernią
## na dole, bo u góry zlewa się z obrysem), a u von Jungingena słup przez środek, bo na płachcie 3×2 krzyż się nie mieści.
static func _mark_flags(img: Image, found: Array) -> void:
	for f: Vector4i in found:
		if f.w == MOLAY_FLAG:
			for i in 2:  # trzeci piksel to wcięcie
				img.set_pixel(f.x + i * f.z, f.y + 1, Palette.SHADOW)
		elif f.w == JUNGINGEN_FLAG:
			for y in 2:
				img.set_pixel(f.x + f.z, f.y + y, Palette.SHADOW)


## Płachty proporców w kolorach władcy Japonii; dopiero po śniegu, bo złoto to też kolor strzechy.
static func _paint_flags(img: Image, found: Array) -> void:
	for f: Vector4i in found:
		for i in 3:
			img.set_pixel(f.x + i * f.z, f.y, flag_color(f.w))
			if i < 2:  # trzeci piksel to wcięcie
				img.set_pixel(f.x + i * f.z, f.y + 1, flag_low(f.w))


## Kolor dolnego rzędu płachty: czerń u de Molaya, własny u władców Japonii, poza tym jak flag_color.
static func flag_low(age: int) -> Color:
	match age:
		MOLAY_FLAG:
			return Palette.SHADOW
		NOBUNAGA_FLAG:
			return JapanBuildingArt.flag(VikingBuildingArt.Style.NOBUNAGA)[1]
		IEYASU_FLAG:
			return JapanBuildingArt.flag(VikingBuildingArt.Style.IEYASU)[1]
	return flag_color(age)


## Kolor proporca o wartości `age` z flags(): epoka albo stała władcy (TESTER_FLAG i dalsze).
static func flag_color(age: int) -> Color:
	match age:
		TESTER_FLAG:
			return TesterLooks.GLOW[0]
		SALADYN_FLAG:
			return DesertBuildingArt.flag(VikingBuildingArt.Style.SALADYN)
		MANSUR_FLAG:
			return DesertBuildingArt.flag(VikingBuildingArt.Style.MANSUR)
		MOLAY_FLAG, JUNGINGEN_FLAG:
			return DesertBuildingArt.flag(VikingBuildingArt.Style.MOLAY)
		NOBUNAGA_FLAG:
			return JapanBuildingArt.flag(VikingBuildingArt.Style.NOBUNAGA)[0]
		IEYASU_FLAG:
			return JapanBuildingArt.flag(VikingBuildingArt.Style.IEYASU)[0]
	return Palette.BUILDING_FLAGS[age]


func _clear() -> void:
	_cache.clear()
	_used.clear()
	_shadows.clear()
	_flags.clear()
	_doors.clear()
	_grounds.clear()
	_eaves.clear()
	_lights.clear()


## Lampki świąteczne tekstury (FairyLights.detect) w pikselach obrazu; pusto bez świąt, dla innych rodzajów
## i uszkodzonych budynków.
func lights(kind: int, level: int, state: int = BuildingTypes.State.INTACT, mask: int = 0,
		vertical: bool = false, lean: int = 0, cells: Vector2i = Vector2i.ZERO) -> Array[Vector3i]:
	draw_building(kind, level, state, mask, vertical, lean, cells)
	return _lights[_key_of(kind, level, state, mask, vertical, lean, cells)]


## Proporce tekstury budynku (#36), w pikselach obrazu. Zburzony budynek zwykle już ich nie ma.
func flags(kind: int, level: int, state: int = BuildingTypes.State.INTACT, mask: int = 0,
		vertical: bool = false, lean: int = 0, cells: Vector2i = Vector2i.ZERO) -> Array:
	draw_building(kind, level, state, mask, vertical, lean, cells)
	return _flags[_key_of(kind, level, state, mask, vertical, lean, cells)]


## Drzwi tekstury budynku (#850) w pikselach obrazu (lewy górny róg) albo NO_DOOR.
func door(kind: int, level: int, state: int = BuildingTypes.State.INTACT, mask: int = 0,
		vertical: bool = false, lean: int = 0, cells: Vector2i = Vector2i.ZERO) -> Vector2i:
	draw_building(kind, level, state, mask, vertical, lean, cells)
	return _doors[_key_of(kind, level, state, mask, vertical, lean, cells)]


## Szuka drzwi z HouseKit.facade: kwadrat 2×2 w najciemniejszym drewnie (Palette.TIMBER[0]). Z kilku drzwi
## (wrota boksów, szerokie wrota) wybiera najniższe, a z nich najbliższe środka obrazu. NO_DOOR, gdy nie ma żadnych.
static func find_door(img: Image) -> Vector2i:
	var size := img.get_size()
	var best := NO_DOOR
	for y in range(size.y - 2, -1, -1):
		for x in size.x - 1:
			if not (_is_door_px(img, x, y) and _is_door_px(img, x + 1, y) and _is_door_px(img, x, y + 1)
					and _is_door_px(img, x + 1, y + 1)):
				continue
			if best == NO_DOOR or absi(2 * x + 2 - size.x) < absi(2 * best.x + 2 - size.x):
				best = Vector2i(x, y)
		if best != NO_DOOR:
			return best
	return best


static func _is_door_px(img: Image, x: int, y: int) -> bool:
	return img.get_pixel(x, y).is_equal_approx(Palette.TIMBER[0])


## Szuka proporców z PixelCanvas.pennant: płachta 3×2 w kolorze sztandaru z wcięciem w dolnym rogu
## od strony swobodnego końca i bez sztandaru przy drzewcu. Lustro (przybudówka z prawej) łopocze na zachód.
## Tarcze 2×2 i pasy bramy tego wzoru nie mają.
static func find_flags(img: Image) -> Array[Vector4i]:
	var found: Array[Vector4i] = []
	var size := img.get_size()
	for y in range(0, size.y - 1):
		for x in size.x:
			var col := _accent_of(img, x, y, size)
			if col < 0:
				continue
			for dir: int in [1, -1]:
				if _accent_of(img, x - dir, y, size) == col:
					continue
				if _accent_of(img, x + dir, y, size) == col and _accent_of(img, x + 2 * dir, y, size) == col \
						and _accent_of(img, x, y + 1, size) == col and _accent_of(img, x + dir, y + 1, size) == col \
						and _accent_of(img, x + 2 * dir, y + 1, size) != col and _accent_of(img, x + 3 * dir, y, size) != col:
					found.append(Vector4i(x, y, dir, col))
	return found


## Epoka koloru proporca (indeks w Palette.BUILDING_FLAGS: 0 czerwień epoki I, 1 błękit epoki II,
## 2 przygaszona czerwień epoki III, 3 cegła epoki IV, 4 fiolet epoki V, 5 granat epoki VI) albo -1 dla innego koloru i spoza obrazu.
static func _accent_of(img: Image, x: int, y: int, size: Vector2i) -> int:
	if x < 0 or y < 0 or x >= size.x or y >= size.y:
		return -1
	var c := img.get_pixel(x, y)
	if c.a < 1.0:
		return -1
	for i in Palette.BUILDING_FLAGS.size():
		if c.is_equal_approx(Palette.BUILDING_FLAGS[i]):
			return i
	return -1


## Rysuje z góry wszystkie całe (nieuszkodzone) warianty i place budowy (poziom 0), także przybudówki
## przy murze (#149), żeby budowanie nie przycinało gry.
## Razem z teksturami rysuje ich cienie (#150) i podwórza (#667), żeby pierwszy widok zamku nie przycinał.
func warm_up() -> void:
	for kind in BuildingTypes.count():
		# Fosa wodna (#446) stoi od poziomu 11, więc jej 16 masek nie rysuje się z góry (tylko wał, palisada i Pomost)
		var masks := 16 if BuildingTypes.is_wall_line(kind) else 1
		for level in range(0, BuildingTypes.MAX_LEVEL + 1):
			ground(kind, level)
			for mask in masks:
				shadow(kind, level, BuildingTypes.State.INTACT, mask)
			if kind == BuildingTypes.Kind.GATE:
				shadow(kind, level, BuildingTypes.State.INTACT, 0, true)
			if BuildingArt.can_lean(kind) and level >= 1:
				for lean in range(BuildingArt.Lean.NORTH, BuildingArt.Lean.WEST + 1):
					shadow(kind, level, BuildingTypes.State.INTACT, 0, false, lean)


## Podwórze budynku (#667): osobna warstwa ziemi pod cieniem i budynkiem, więc nie zmienia sylwetki, obrysu,
## cienia ani stanów zniszczeń. Null, gdy budynek podwórza nie ma (BuildingArt.has_yard). Zależy tylko od rodzaju,
## poziomu rysunku i obrysu w kratkach: zburzony budynek zostawia swoje podwórze.
func ground(kind: int, level: int, lean: int = 0, cells: Vector2i = Vector2i.ZERO) -> ImageTexture:
	var k := _key_of(kind, level, BuildingTypes.State.INTACT, 0, false, lean, cells)
	if _grounds.has(k):
		return _grounds[k]
	var tex: ImageTexture = null
	var lv := art_level(level, kind)
	if BuildingArt.has_yard(kind, lv):
		var img := BuildingArt.yard_image(kind, lv, BuildingArt.footprint(kind, cells))
		if winter:
			SnowCover.apply_yard(img)
		if DesertBuildingArt.is_sandy(style):
			DesertBuildingArt.paint(img, style, kind, lv)
		tex = texture_of(img)
	_grounds[k] = tex
	return tex


## Okap przybudówki `kind` (z `lean`) nad szparą do kratki muru `wall_kind` przy jej `index`-tej kratce boku (#830).
## Null, gdy budynek nie jest przybudówką albo nie ma szpary. Leży w BuildingArt.eave_origin względem budynku.
func eave(kind: int, level: int, state: int, lean: int, cells: Vector2i, wall_kind: int, wall_level: int,
		wall_state: int, wall_mask: int, index: int) -> ImageTexture:
	var bk := _key_of(kind, level, state, 0, false, lean, cells)
	var wk := _key_of(wall_kind, wall_level, wall_state, wall_mask, false, 0, Vector2i.ZERO)
	var k := Vector3i(bk, wk, lean * 8 + index)
	if _eaves.has(k):
		return _eaves[k]
	var tex: ImageTexture = null
	if BuildingArt.can_lean(kind):
		var img := BuildingArt.eave_image(image_of(draw_building(kind, level, state, 0, false, lean, cells)),
				image_of(draw_building(wall_kind, wall_level, wall_state, wall_mask)), lean, index)
		if img != null:
			tex = texture_of(img)
	_eaves[k] = tex
	return tex


## Tekstura z `img`, która pamięta swój obraz (image_of). `img` po tym się nie zmienia.
static func texture_of(img: Image) -> ImageTexture:
	var tex := ImageTexture.create_from_image(img)
	tex.set_meta(&"image", img)
	return tex


## Obraz tekstury, tylko do czytania. Bez zapamiętanego czyta go z karty graficznej, co zatrzymuje rysowanie, więc
## robi to raz.
static func image_of(tex: Texture2D) -> Image:
	if not tex.has_meta(&"image"):
		tex.set_meta(&"image", tex.get_image())
	return tex.get_meta(&"image") as Image


func cached_count() -> int:
	return _cache.size()


## Zamalowany prostokąt tekstury (w pikselach obrazu), liczony raz razem z teksturą.
func used_rect(kind: int, level: int, state: int = BuildingTypes.State.INTACT, mask: int = 0,
		vertical: bool = false, lean: int = 0, cells: Vector2i = Vector2i.ZERO) -> Rect2i:
	draw_building(kind, level, state, mask, vertical, lean, cells)
	return _used[_key_of(kind, level, state, mask, vertical, lean, cells)]


## Cień budynku na trawie (#150): sylwetka tekstury przesunięta o BuildingArt.shadow_offset.
## Rysuje się w tym samym miejscu co tekstura, przed wszystkimi budynkami.
func shadow(kind: int, level: int, state: int = BuildingTypes.State.INTACT, mask: int = 0,
		vertical: bool = false, lean: int = 0, cells: Vector2i = Vector2i.ZERO) -> ImageTexture:
	var tex := draw_building(kind, level, state, mask, vertical, lean, cells)
	var k := _key_of(kind, level, state, mask, vertical, lean, cells)
	var sh: ImageTexture = _shadows.get(k)
	if sh == null:
		sh = texture_of(BuildingArt.shadow_image(image_of(tex), BuildingArt.shadow_offset(kind)))
		_shadows[k] = sh
	return sh
