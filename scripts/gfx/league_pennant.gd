class_name LeaguePennant
extends Node2D
## Proporzec ligi na Dworze (#60, ADR 0157): maszt nad dachem i płachta z jaskółczym ogonem w kolorze ligi
## (Palette.LEAGUES) z ostatniego sezonu z minimum udziału. Osobny węzeł, bo sterczy nad rysunek budynku
## i łopocze sam, na własnym zamku (AmbientView) i na zamku celu (AttackPlanner). Czysta oprawa: nic nie wpływa
## na symulację.
@warning_ignore_start("integer_division")

## Klatki łopotania i klatki na sekundę (jak proporce AmbientView).
const FRAMES := 4
const FRAME_HZ := 4
## Rozmiar rysunku z masztem i jego lewy górny róg względem rysunku Dworu.
const SIZE := Vector2i(8, 9)
const OFFSET := Vector2i(5, -7)
const NO_SPOT := Vector2i(-1, -1)

## Lewy górny róg w pikselach mapy (NO_SPOT: bez proporca) i liga (-1: bez).
var spot := NO_SPOT
var league := -1

var _time := 0.0
var _frame := 0


## Ustawia miejsce i ligę; przerysowuje tylko po zmianie.
func show_at(at: Vector2i, shown_league: int) -> void:
	if at == spot and shown_league == league:
		return
	spot = at
	league = shown_league
	queue_redraw()


## Miejsce proporca nad Dworem z `grid`: NO_SPOT, gdy Dworu nie ma, jest w budowie, w gruzach (`states`)
## albo zakryty mgłą (`hidden`, żeby nie zdradzić jego położenia).
static func spot_of(grid: BuildGrid, states: Dictionary = {}, hidden: Dictionary = {}) -> Vector2i:
	var id := manor_of(grid, states, hidden)
	return anchor(CastleView.draw_origin(grid, id)) if id >= 0 else NO_SPOT


## Id stojącego i widocznego Dworu, na którym może wisieć proporzec albo flaga (CastleFlagView); -1: nie ma takiego.
static func manor_of(grid: BuildGrid, states: Dictionary, hidden: Dictionary) -> int:
	for id in grid.draw_order():
		if grid.kinds[id] != BuildingTypes.Kind.MANOR:
			continue
		if grid.levels[id] < 1 or hidden.has(id) \
				or int(states.get(id, BuildingTypes.State.INTACT)) == BuildingTypes.State.RUBBLE:
			return -1
		return id
	return -1


## Róg proporca dla rysunku Dworu w `origin`, nie wyżej niż górna krawędź mapy.
static func anchor(origin: Vector2i) -> Vector2i:
	var at := origin + OFFSET
	return Vector2i(at.x, maxi(0, at.y))


## Prostokąty [Rect2i, Color] klatki `frame` dla ligi `shown_league`, względem rogu; pusto dla ligi spoza 0..5.
## Klatki: spokojna, fala w środku płachty, wcięcie ogona wypełnione, koniec opadający.
static func parts(shown_league: int, frame: int) -> Array:
	if shown_league < 0 or shown_league >= Palette.LEAGUES.size():
		return []
	var light: Color = Palette.LEAGUES[shown_league]
	var shade: Color = Palette.LEAGUE_SHADES[shown_league]
	var out := [
		[Rect2i(1, 0, 6, 1), Palette.SHADOW],
		[Rect2i(1, 4, 6, 1), Palette.SHADOW],
		[Rect2i(6, 1, 1, 1), Palette.SHADOW],
		[Rect2i(6, 3, 1, 1), Palette.SHADOW],
		[Rect2i(1, 1, 5, 2), light],
		[Rect2i(1, 3, 5, 1), shade],
		[Rect2i(5, 2, 1, 1), Palette.SHADOW],
		[Rect2i(0, 0, 1, SIZE.y), Palette.WOOD[0]],
	]
	match posmod(frame, FRAMES):
		1:
			out.append([Rect2i(3, 1, 1, 2), shade])
		2:
			out.append([Rect2i(5, 2, 2, 1), light])
		3:
			out.append([Rect2i(4, 1, 1, 2), shade])
			out.append([Rect2i(5, 3, 1, 1), Palette.SHADOW])
	return out


func _process(delta: float) -> void:
	if league < 0 or spot == NO_SPOT or not is_visible_in_tree():
		return
	_time += delta
	var frame := int(_time * FRAME_HZ) % FRAMES
	if frame != _frame:
		_frame = frame
		queue_redraw()


func _draw() -> void:
	if spot == NO_SPOT:
		return
	for p: Array in parts(league, _frame):
		var r := p[0] as Rect2i
		draw_rect(Rect2(spot + r.position, r.size), p[1] as Color)
