class_name CastleFlagView
extends Node2D
## Płatna flaga zamku na Dworze (#1069, ADR 0241): maszt przy prawym brzegu dachu, na własnym zamku (AmbientView) i na
## zamku celu (AttackPlanner), obok proporca ligi (LeaguePennant), który stoi z lewej. Płat faluje paskami o 1 px.
## Czysta oprawa: nic nie wpływa na symulację.

const FRAMES := 4
const FRAME_HZ := 4
## Lewy górny róg flagi względem prawego górnego rogu rysunku Dworu.
const OFFSET := Vector2i(-5, -13)
## Paski flagi [x, szerokość] od masztu; dalszy pasek faluje z opóźnieniem klatki, a maszt stoi.
const STRIPS: Array[Vector2i] = [Vector2i(0, 5), Vector2i(5, 4), Vector2i(9, 4), Vector2i(13, 3)]
const WAVE: Array[int] = [0, 0, 1, 1]

## Lewy górny róg w pikselach mapy (LeaguePennant.NO_SPOT: bez flagi) i id flagi (-1: bez).
var spot := LeaguePennant.NO_SPOT
var flag := CastleFlags.NONE

var _time := 0.0
var _frame := 0


## Ustawia miejsce i flagę; przerysowuje tylko po zmianie.
func show_at(at: Vector2i, shown_flag: int) -> void:
	if at == spot and shown_flag == flag:
		return
	spot = at
	flag = shown_flag
	queue_redraw()


## Miejsce flagi na Dworze z `grid`: NO_SPOT w tych samych przypadkach co proporzec (LeaguePennant.manor_of).
static func spot_of(grid: BuildGrid, states: Dictionary = {}, hidden: Dictionary = {}) -> Vector2i:
	var id := LeaguePennant.manor_of(grid, states, hidden)
	if id < 0:
		return LeaguePennant.NO_SPOT
	return anchor(CastleView.draw_origin(grid, id), grid.buildings[id].size.x * TerrainMap.CELL)


## Róg flagi dla rysunku Dworu szerokiego na `width` w `origin`, nie wyżej niż górna krawędź mapy.
static func anchor(origin: Vector2i, width: int) -> Vector2i:
	var at := origin + Vector2i(width, 0) + OFFSET
	return Vector2i(at.x, maxi(0, at.y))


## O ile px w dół schodzi pasek `strip` w klatce `frame`.
static func drop(strip: int, frame: int) -> int:
	return 0 if strip == 0 else WAVE[posmod(frame - strip, FRAMES)]


func _shown() -> bool:
	return spot != LeaguePennant.NO_SPOT and CastleFlags.valid(flag)


func _process(delta: float) -> void:
	if not _shown() or not is_visible_in_tree():
		return
	_time += delta
	var frame := int(_time * FRAME_HZ) % FRAMES
	if frame != _frame:
		_frame = frame
		queue_redraw()


func _draw() -> void:
	if not _shown():
		return
	var tex := CastleFlags.texture(flag)
	for i in STRIPS.size():
		var src := Rect2(STRIPS[i].x, 0, STRIPS[i].y, CastleFlags.SIZE.y)
		draw_texture_rect_region(tex, Rect2(Vector2(spot) + Vector2(src.position.x, drop(i, _frame)), src.size), src)
