class_name TorchLights
extends Node2D
## Pochodnie nocą (#850): mała łuna przy drzwiach budynków, na murach od strony podwórza i w narożniku wież.
## Rysuje się na osobnej CanvasLayer nad nocnym CanvasModulate (AmbientView), mieszaniem addytywnym, więc
## rozjaśnia przyciemniony świat. Łuna to jedna tekstura w schodkach pikseli, rysowana raz na światło; migocze
## tylko płomyk. Czysta oprawa: miejsca biorą się z siatki i hash2, nic nie wpływa na symulację.
@warning_ignore_start("integer_division")

## Promień łuny w pikselach mapy (wariant A z makiet, przygaszony na prośbę właścicielki).
const RADIUS := 4
## Łuna od brzegu do środka: (kolor z Palette.FIRE, przezroczystość). Celowo słaba, także w środku (prośba
## właścicielki): noc ma zostać nocą.
const GLOW_RINGS: Array[Vector2] = [Vector2(1, 0.16), Vector2(1, 0.22), Vector2(2, 0.24)]
## Na murze świeci co tyle kratek (wzór z pozycji kratki, więc odstęp jest równy w poziomie i w pionie).
const WALL_EVERY := 4
## O tyle pikseli od środka kratki muru w stronę podwórza.
const WALL_INSET := 3
## Płomyk przygasa raz na tyle tyknięć AmbientView (faza z hasha, żeby pochodnie nie migały razem).
const FLICKER_CYCLE := 5
## Siła światła według klatek pory dnia (indeks Palette.DAYLIGHT): noc, świt, dzień, zmierzch.
const STRENGTH_BY_DAYLIGHT: Array[float] = [1.0, 0.5, 0.0, 0.5]

## Światła: Vector3i(x, y, hash) w pikselach mapy; płomyk stoi na (x, y - 1), łuna ma środek w (x, y).
var spots: Array[Vector3i] = []
## Siła światła 0–1 (strength_at): mnoży przezroczystość łuny i płomyka.
var strength := 1.0
## Tyknięcie AmbientView (migotanie).
var tick := 0

static var _glow: ImageTexture


func _ready() -> void:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat


func _draw() -> void:
	if strength <= 0.0:
		return
	var glow := glow_texture()
	var fade := Color(1, 1, 1, strength)
	for s in spots:
		draw_texture(glow, Vector2(s.x - RADIUS, s.y - RADIUS), fade)
		var dim := posmod(tick + s.z, FLICKER_CYCLE) == 0
		draw_rect(Rect2(s.x, s.y - 1, 1, 2), Color(Palette.FIRE[1] if dim else Palette.FIRE[2], strength))
		if not dim:
			draw_rect(Rect2(s.x, s.y - 1, 1, 1), Color(Palette.FIRE[3], strength))


## Tekstura łuny: koła w schodkach pikseli, od słabego żaru na brzegu do jasnego środka. Liczona raz.
static func glow_texture() -> ImageTexture:
	if _glow == null:
		_glow = ImageTexture.create_from_image(glow_image())
	return _glow


static func glow_image() -> Image:
	var size := RADIUS * 2 + 1
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rings := GLOW_RINGS.size()
	for y in size:
		for x in size:
			var d := Vector2(x - RADIUS, y - RADIUS).length()
			if d > float(RADIUS) + 0.35:
				continue
			# pierścień 0 na brzegu, ostatni w środku
			var ring := clampi(rings - 1 - int(d * float(rings) / (float(RADIUS) + 0.35)), 0, rings - 1)
			var r := GLOW_RINGS[ring]
			img.set_pixel(x, y, Color(Palette.FIRE[int(r.x)], r.y))
	return img


## Siła światła o danej minucie doby: płynnie po klatkach AmbientView.DAY_KEYS (noc pełna, świt i zmierzch połowa,
## dzień zero).
static func strength_at(minute: int) -> float:
	var m := posmod(minute, 1440)
	var keys := AmbientView.DAY_KEYS
	for i in range(1, keys.size()):
		var b := keys[i]
		if m <= b.x:
			var a := keys[i - 1]
			var t := float(m - a.x) / float(b.x - a.x)
			return lerpf(STRENGTH_BY_DAYLIGHT[a.y], STRENGTH_BY_DAYLIGHT[b.y], t)
	return STRENGTH_BY_DAYLIGHT[0]


## Miejsca świateł na zamku `g`. Świecą tylko gotowe (poziom ≥ 1) i całe budynki (`states`: id → BuildingTypes.State).
## Mury co WALL_EVERY kratek od strony Dworu, baszty, brama, strażnica i wieża sygnałowa w narożniku od strony Dworu,
## a reszta budynków przy drzwiach (BuildingTextures.door) albo, gdy rysunek drzwi nie ma, przy frontowej ścianie.
static func spots_of(g: BuildGrid, textures: BuildingTextures, states: Dictionary = {}) -> Array[Vector3i]:
	var styled := textures.styled(g.ruler)
	var out: Array[Vector3i] = []
	var manor := g.manor_id()
	var inside := (g.buildings[manor].get_center() if manor != 0 else Vector2i.ONE * (g.terrain.size / 2)) \
			* TerrainMap.CELL
	for id in g.draw_order():
		var kind := CastleView.display_kind(g, id)
		if g.levels[id] < 1 or int(states.get(id, BuildingTypes.State.INTACT)) != BuildingTypes.State.INTACT \
				or not lit(kind):
			continue
		var cell := g.buildings[id].position
		var h := PixelCanvas.hash2(cell.x, cell.y, 53)
		var px := Rect2i(cell * TerrainMap.CELL, g.buildings[id].size * TerrainMap.CELL)
		var c := px.get_center()
		var to_in := Vector2i(signi(inside.x - c.x), signi(inside.y - c.y))
		if BuildingTypes.is_wall_line(kind):
			if posmod(cell.x + cell.y, WALL_EVERY) != 0:
				continue
			# przy poziomym murze wnętrze leży w pionie, przy pionowym w poziomie, w narożniku po skosie
			var mask := g.wall_mask(id)
			var across_x := mask & (BuildingTypes.N | BuildingTypes.S) != 0
			var across_y := mask & (BuildingTypes.E | BuildingTypes.W) != 0
			var d := Vector2i(to_in.x if across_x or not across_y else 0, to_in.y if across_y or not across_x else 0)
			out.append(Vector3i(c.x + d.x * WALL_INSET, c.y + d.y * WALL_INSET, h))
		elif is_lookout(kind):
			out.append(Vector3i(c.x + to_in.x * (px.size.x / 2 - 2), c.y + to_in.y * (px.size.y / 2 - 2), h))
		else:
			var at := _door_spot(g, styled, id, h)
			out.append(Vector3i(at.x, at.y, h))
	return out


## Czy budynek ma pochodnię: bez fos, częstokołu, Stoku (#1085), Drogi krytej (#1257), kopca i pola lnu (nikt tam nie mieszka ani nie stoi na straży).
static func lit(kind: int) -> bool:
	return not (BuildingTypes.is_moat(kind) or kind in [BuildingTypes.Kind.STAKES, BuildingTypes.Kind.GLACIS,
			BuildingTypes.Kind.COVERED_WAY, BuildingTypes.Kind.MOUND, BuildingTypes.Kind.FLAX_FIELD])


## Baszty (z Fałszywym stanowiskiem, #448), dzieła zewnętrzne (#1085), brama, strażnica i wieża sygnałowa: światło na
## wieży, nie przy drzwiach.
static func is_lookout(kind: int) -> bool:
	return BuildingTypes.is_tower(kind) or BuildingTypes.is_outwork(kind) or kind in [BuildingTypes.Kind.DECOY_TOWER,
			BuildingTypes.Kind.GATE, BuildingTypes.Kind.WATCHTOWER,
			BuildingTypes.Kind.SIGNAL_TOWER]


## Pochodnia obok drzwi (z lewej albo prawej, z hasha), na wysokości ich górnej krawędzi. Bez drzwi na rysunku:
## przy dolnej (frontowej) ścianie, w jednej trzeciej szerokości od lewej albo prawej.
static func _door_spot(g: BuildGrid, textures: BuildingTextures, id: int, h: int) -> Vector2i:
	var kind := g.kinds[id]
	var level := CastleView.display_level(g, id)
	var lean := CastleView.lean_of(g, id)
	var cells := g.cells_of(id)
	var origin := CastleView.draw_origin(g, id)
	var left := h % 2 == 0
	var door := textures.door(kind, level, BuildingTypes.State.INTACT, g.wall_mask(id), g.is_vertical(id), lean, cells)
	if door != BuildingTextures.NO_DOOR:
		return origin + Vector2i(door.x - 1 if left else door.x + 2, door.y)
	var used := textures.used_rect(kind, level, BuildingTypes.State.INTACT, g.wall_mask(id), g.is_vertical(id), lean,
			cells)
	var x := used.position.x + (used.size.x / 3 if left else used.size.x - 1 - used.size.x / 3)
	return origin + Vector2i(x, used.end.y - 2)
