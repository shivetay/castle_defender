class_name KindHighlight
extends Node2D
## Podświetlenie wszystkich budynków jednego rodzaju na własnym zamku (#1224): mapa ciemnieje, a budynki rodzaju
## rysują się jeszcze raz na wierzchu, w ramce i z poziomem w rogu. Sam widok: nie zmienia zamku ani zapisu.
## main włącza je przyciskiem „Pokaż wszystkie” z karty budynku albo „Pokaż” z panelu budowy.

const NONE := -1
## Kolor ramki (strzecha): inny niż zielone zaznaczenie i czerwone luki umocnień.
const FRAME := Palette.THATCH[2]
## Plakietka poziomu: odstęp napisu od brzegu i o ile wystaje nad budynek.
const TAG_PAD := 2
const TAG_RISE := 6

var grid: BuildGrid
var textures: BuildingTextures
## Stany ruin po ataku (id → BuildingTypes.State), jak na zamku pod spodem; ustawia main.
var states: Dictionary = {}
var kind := NONE
## Ile pikseli mapy ma piksel ekranu (2 przy zoomie 0,5×): ramki i plakietki rosną, żeby nie gubiły co drugiego piksela.
var _step := 1
var _key: Array = []


## Czy rodzaj `k` ma przycisk pokazywania: elementów linii umocnień jest za dużo, żeby je wskazywać (jak licznik, #672).
static func can_show(k: int) -> bool:
	return BuildPanel.shows_count(k)


## Budynki rodzaju `k` na siatce `g` w kolejności postawienia, z placami budowy i ruinami.
static func ids_of(g: BuildGrid, k: int) -> Array[int]:
	var out: Array[int] = []
	for id: int in g.kinds:
		if g.kinds[id] == k:
			out.append(id)
	out.sort()
	return out


## Prostokąt w pikselach mapy, który obejmuje budynki `ids`.
static func bounds_of(g: BuildGrid, ids: Array[int]) -> Rect2:
	var out := Rect2()
	for i in ids.size():
		var r := Rect2(_pixels(g.buildings[ids[i]]))
		out = r if i == 0 else out.merge(r)
	return out


## Napis plakietki: poziom budynku; pusty na placu budowy i przy rodzaju bez poziomów.
static func tag_text(k: int, level: int) -> String:
	return Ages.short_level(level) if level > 0 and BuildingTypes.has_levels(k) else ""


func is_active() -> bool:
	return kind != NONE


func show_kind(k: int) -> void:
	kind = k
	_key = []


func clear() -> void:
	kind = NONE
	queue_redraw()


## Co klatkę przy włączonym podświetleniu: rysuje od nowa tylko po zmianie budynków rodzaju, ruin albo zoomu
## (`zoom_level` w procentach).
func refresh(zoom_level: int) -> void:
	_step = maxi(1, floori(100.0 / zoom_level))
	var key: Array = [kind, _step, states.hash(), grid.ruler]
	for id in ids_of(grid, kind):
		key.append_array([id, grid.levels[id], grid.buildings[id]])
	if key != _key:
		_key = key
		queue_redraw()


func _draw() -> void:
	if not is_active():
		return
	draw_rect(Rect2(Vector2.ZERO, Vector2.ONE * grid.terrain.size * TerrainMap.CELL), Color(Palette.SHADOW, PixelUi.DIM_LIGHT))
	var ids := ids_of(grid, kind)
	var drawings: Array[CastleView.Drawing] = []
	for id in ids:
		drawings.append(CastleView.drawing_of(grid, textures, id, states))
	CastleView.draw_all(self, drawings)
	for id in ids:
		var r := _pixels(grid.buildings[id])
		for i in _step:
			CastleView.draw_frame(self, r.grow(_step - i), FRAME)
	# plakietki na końcu, żeby ramka sąsiada ich nie przecięła
	for id in ids:
		_draw_tag(_pixels(grid.buildings[id]), tag_text(kind, grid.levels[id]))


## Plakietka z poziomem w prawym górnym rogu budynku `r`; przy zoomie 0,5× dwa razy większa na mapie, więc na ekranie
## ma ten sam rozmiar.
func _draw_tag(r: Rect2i, text: String) -> void:
	if text.is_empty():
		return
	draw_set_transform(Vector2(r.end.x, r.position.y), 0.0, Vector2.ONE * _step)
	var w := PixelFont.text_width(text) + 2 * TAG_PAD
	draw_rect(Rect2(-TAG_PAD * 2, -TAG_RISE, w, PixelFont.LINE + 1), Palette.SHADOW)
	PixelFont.draw_text(self, Vector2(-TAG_PAD, -TAG_RISE + 1), text, Palette.INK)
	draw_set_transform(Vector2.ZERO)


static func _pixels(cells: Rect2i) -> Rect2i:
	return Rect2i(cells.position * TerrainMap.CELL, cells.size * TerrainMap.CELL)
