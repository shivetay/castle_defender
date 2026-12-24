class_name FairyLights
extends Node2D
## Lampki świąteczne na budynkach (#729, ADR 0143): girlanda na górnej krawędzi murów, bramy i wież oraz pod okapem
## Dworu, gdy motyw ma włączone „Budynki” i „Święta”. Miejsca wykrywa BuildingTextures raz na teksturę (detect,
## przed śniegiem), a ten węzeł rysuje je na osobnej warstwie nad nocnym tintem: kolory Palette.FAIRY_LIGHTS biegną po
## girlandzie co BLINK_TICKS tyknięć, a nocą wokół żarówek świeci słaba łuna. Czysta oprawa: nic nie wpływa na symulację.
@warning_ignore_start("integer_division")

## Tyknięcia na sekundę (jak AmbientView.TICK_HZ); kolor przesuwa się o jedną lampkę co BLINK_TICKS tyknięć
## (ok. 0,4 s, jak choinka na ekranie startowym). Węzeł tyka sam, więc działa i w AmbientView, i w AttackPlanner.
const TICK_HZ := 8
const BLINK_TICKS := 3
## Przezroczystość łuny wokół żarówki przy pełnej nocy.
const GLOW_ALPHA := 0.3
## Kolumna bez lampki, gdy jej wierzch sterczy o więcej pikseli nad oboma sąsiadami (drzewce flagi, iglica).
const SPIKE := 2

## Lampki: Vector3i(x, y, numer lampki w girlandzie) w pikselach mapy.
var spots: Array[Vector3i] = []
## Tyknięcie (mruganie).
var tick := 0
## Siła nocy 0–1 (TorchLights.strength): łuna wokół żarówek.
var glow := 0.0

var _time := 0.0


func _process(delta: float) -> void:
	if spots.is_empty() or not is_visible_in_tree():
		return
	_time += delta
	var t := int(_time * TICK_HZ)
	if t / BLINK_TICKS != tick / BLINK_TICKS:
		queue_redraw()
	tick = t


func _draw() -> void:
	for s in spots:
		var col := color_at(s.z, tick)
		draw_rect(Rect2(s.x, s.y, 1, 1), col)
		if glow > 0.0:
			var halo := Color(col, GLOW_ALPHA * glow)
			# łuna tylko w pionie: lampki co 2 px, więc w poziomie łuny sąsiadów nakładałyby się
			for d: Vector2i in [Vector2i.UP, Vector2i.DOWN]:
				draw_rect(Rect2(s.x + d.x, s.y + d.y, 1, 1), halo)


## Kolor lampki `k` w tyknięciu `t`: sąsiednie lampki mają kolejne kolory, a cały wzór przesuwa się w czasie.
static func color_at(k: int, t: int) -> Color:
	var n := Palette.FAIRY_LIGHTS.size()
	return Palette.FAIRY_LIGHTS[posmod(k + t / BLINK_TICKS, n)]


## Czy rodzaj dostaje girlandę: mury (wał, palisada), brama, wieże i baszty, strażnica i Dwór.
static func has_lights(kind: int) -> bool:
	return BuildingTypes.is_wall(kind) or BuildingTypes.is_tower(kind) or kind == BuildingTypes.Kind.GATE \
			or kind == BuildingTypes.Kind.WATCHTOWER or kind == BuildingTypes.Kind.MANOR


## Wszystkie kolory dachów (wszystkie tony): pod nimi wisi girlanda Dworu.
static func roof_colors() -> Array[Color]:
	var out: Array[Color] = []
	for ramp: Array[Color] in [Palette.ROOF_THATCH, Palette.ROOF_SHINGLE, Palette.ROOF_MANOR, Palette.ROOF_GONT,
			Palette.ROOF_TILE_DARK, Palette.ROOF_SLATE, Palette.THATCH, VikingBuildingArt.GOLD, VikingBuildingArt.GOLD_STAVE]:
		out.append_array(ramp)
	# bez złotej kalenicy Jana, bo to też kolor ścian Pałacu
	out.append_array(VikingBuildingArt.RED_TILE.slice(0, 3))
	return out


## Lampki na obrazie budynku `kind` (przed śniegiem), w pikselach obrazu. Zwykle co drugą kolumnę na górnej krawędzi
## sylwetki; Dwór pod okapem dachu (bez dachu na obrazie jak reszta). `open_top` fałsz (mur ciągnący się na północ,
## pionowa brama, jak w SnowCover): górny brzeg to styk kratek, więc girlanda biegnie co drugi wiersz po zachodniej
## ścianie. `door`: lewy górny róg drzwi 2×2 (BuildingTextures.find_door) albo NO_DOOR; na drzwiach lampek nie ma.
static func detect(img: Image, kind: int, open_top: bool = true,
		door: Vector2i = BuildingTextures.NO_DOOR) -> Array[Vector3i]:
	var door_rect := Rect2i(door, Vector2i(2, 2)) if door != BuildingTextures.NO_DOOR else Rect2i()
	if kind == BuildingTypes.Kind.MANOR:
		var eave := _under_eave(img, door_rect)
		if not eave.is_empty():
			return eave
	if not open_top:
		return _along_side(img, door_rect)
	return _along_top(img, door_rect)


static func _along_side(img: Image, door_rect: Rect2i) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for y in range(0, img.get_height(), 2):
		for x in img.get_width():
			if img.get_pixel(x, y).a >= 1.0:
				if _bulb_ok(img, x, y, door_rect):
					out.append(Vector3i(x, y, y / 2))
				break
	return out


static func _along_top(img: Image, door_rect: Rect2i) -> Array[Vector3i]:
	var w := img.get_width()
	var top: Array[int] = []
	for x in w:
		top.append(_top_of(img, x))
	var out: Array[Vector3i] = []
	for x in range(0, w, 2):
		if top[x] < 0 or _spike(top, x):
			continue
		var y := top[x] + 1
		if y >= img.get_height() or img.get_pixel(x, y).a < 1.0:
			y = top[x]
		if _bulb_ok(img, x, y, door_rect):
			out.append(Vector3i(x, y, x / 2))
	return out


static func _under_eave(img: Image, door_rect: Rect2i) -> Array[Vector3i]:
	var roofs := {}
	for c in roof_colors():
		roofs[c.to_rgba32()] = true
	var out: Array[Vector3i] = []
	for x in range(0, img.get_width(), 2):
		for y in range(img.get_height() - 2, -1, -1):
			var below := img.get_pixel(x, y + 1)
			if roofs.has(img.get_pixel(x, y).to_rgba32()) and below.a >= 1.0 and not roofs.has(below.to_rgba32()):
				if _bulb_ok(img, x, y + 1, door_rect):
					out.append(Vector3i(x, y + 1, x / 2))
				break
	# bez lampek poza linią okapu (np. przy kominie): odstające od mediany o więcej niż 1 px
	if out.size() < 3:
		return out
	var ys: Array[int] = []
	for s in out:
		ys.append(s.y)
	ys.sort()
	var median := ys[ys.size() / 2]
	return out.filter(func(s: Vector3i) -> bool: return absi(s.y - median) <= 1)


## Pierwszy pełny piksel kolumny od góry albo -1.
static func _top_of(img: Image, x: int) -> int:
	for y in img.get_height():
		if img.get_pixel(x, y).a >= 1.0:
			return y
	return -1


static func _spike(top: Array[int], x: int) -> bool:
	var lowest := -1
	for nx: int in [x - 1, x + 1]:
		if nx >= 0 and nx < top.size() and top[nx] >= 0:
			lowest = mini(lowest, top[nx]) if lowest >= 0 else top[nx]
	return lowest < 0 or top[x] < lowest - SPIKE


## Lampka tylko na pełnym pikselu, nie na proporcu ani drzwiach.
static func _bulb_ok(img: Image, x: int, y: int, door_rect: Rect2i) -> bool:
	var c := img.get_pixel(x, y)
	return c.a >= 1.0 and not door_rect.has_point(Vector2i(x, y)) and not Palette.BUILDING_FLAGS.has(c)


## Lampki zamku w pikselach mapy (jak _flag_spots w AmbientView): tylko całe budynki, bez ukrytych (`hidden`,
## mgła planu ataku). Pusto, gdy tekstury nie mają włączonych świąt.
static func spots_of(g: BuildGrid, textures: BuildingTextures, states: Dictionary = {},
		hidden: Dictionary = {}) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	if not textures.festive:
		return out
	for id in g.draw_order():
		var kind := CastleView.display_kind(g, id)
		if hidden.has(id) or g.levels[id] < 1 or not has_lights(kind):
			continue
		var origin := CastleView.draw_origin(g, id)
		var state := int(states.get(id, BuildingTypes.State.INTACT))
		for s in textures.styled(g.ruler).lights(kind, CastleView.display_level(g, id), state, g.wall_mask(id), g.is_vertical(id),
				CastleView.lean_of(g, id), g.cells_of(id)):
			out.append(Vector3i(origin.x + s.x, origin.y + s.y, s.z))
	return out
