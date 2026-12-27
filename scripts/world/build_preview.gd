class_name BuildPreview
extends RefCounted
## Podgląd budowy (#509, ADR 0040): dotknięcie mapy w trybie budowy pokazuje ramkę budynku bez
## pobierania kosztu, strzałki przesuwają ją o kratkę, a zlecenie idzie dopiero po „Buduj”.
## Trzyma punkt zaczepienia (dotkniętą kratkę) i liczy ramkę oraz wynik tymi samymi regułami co
## BuildQueue.order_build(): przyklejanie do linii umocnień, orientacja bramy, odcinek wału z 2–3 kratek.

## Dotknięta kratka, od której liczy się ramka (jak `c` w order_build).
var anchor: Vector2i
## Rodzaj budynku (BuildingTypes.Kind).
var kind: int
## Odcinek wału albo palisady (#371): długość i orientacja; dla innych budynków 1. Orientacja dotyczy też
## budynku 3×2, który z `vertical` staje jako 2×3 (#368).
var length: int
var vertical: bool
## Epoka, od której staje nowy budynek (#664, ADR 0064; BuildQueue.order_build), -1: start rodzaju.
var age: int
## Grot Bastionu (#959, BuildingTypes.Facing) wybrany przyciskiem orientacji; -1: od Dworu w miejscu ramki (facing_on).
var facing: int


func _init(c: Vector2i, building_kind: int, segment_length: int = 1, segment_vertical: bool = false,
		build_age: int = -1, build_facing: int = -1) -> void:
	anchor = c
	kind = building_kind
	length = segment_length
	vertical = segment_vertical and _orients(building_kind)
	age = build_age
	facing = build_facing if BuildingTypes.has_facing(building_kind) else -1


## Grot budynku z podglądu: Bastionu (#959) wybrany albo od Dworu w obecnej ramce, Fortu zewnętrznego (#1085) zawsze od
## Dworu; -1 dla innych rodzajów.
func facing_on(grid: BuildGrid) -> int:
	if not BuildingTypes.points_out(kind):
		return -1
	return facing if facing >= 0 else grid.default_facing(frame(grid))


## Przesuwa podgląd o jedną kratkę w kierunku `dir`. Poza mapę nie wychodzi: wtedy `false`.
func move(dir: Vector2i, grid: BuildGrid) -> bool:
	if absi(dir.x) + absi(dir.y) != 1:
		return false
	var next := anchor + dir
	if not grid.terrain.in_bounds(next):
		return false
	anchor = next
	return true


## Zmienia długość i orientację odcinka w tym samym punkcie zaczepienia (#575): ramka od razu
## przyjmuje nowy kształt, bez ponownego dotknięcia mapy. Inne budynki zostają przy jednej kratce,
## a budynek 3×2 przyjmuje samą orientację (#368).
func reshape(segment_length: int, segment_vertical: bool) -> void:
	var line := BuildingTypes.has_segments(kind)
	length = clampi(segment_length, 1, BuildConfig.SEGMENT_MAX) if line else 1
	vertical = segment_vertical and _orients(kind)


## Czy rodzaj ma orientację w podglądzie: odcinek umocnień albo budynek 3×2 (#368).
static func _orients(building_kind: int) -> bool:
	return BuildingTypes.has_segments(building_kind) or BuildingTypes.can_rotate(building_kind)


## Czy to odcinek wału, palisady albo fosy z kilku kratek.
func is_segment() -> bool:
	return BuildingTypes.has_segments(kind) and length > 1


## Budynek pod punktem zaczepienia, który blokuje budowę (0: brak). Brama i wieża na wale albo
## palisadzie zastępują odcinki w linii, więc umocnienie pod nimi nie jest przeszkodą.
func blocker(grid: BuildGrid) -> int:
	var id := grid.building_at(anchor)
	if id != 0 and BuildGrid.replaces_walls(kind) and BuildingTypes.is_wall(grid.kinds[id]):
		return 0
	return id


## Ramka podglądu w kratkach: obrys, który dostanie zlecenie, a w zablokowanym miejscu pierwszy
## wariant położenia (np. pionowa brama), jak ramka nieudanej próby.
func frame(grid: BuildGrid) -> Rect2i:
	if is_segment():
		return Rect2i(anchor, Vector2i(1, length) if vertical else Vector2i(length, 1))
	if blocker(grid) == 0:
		var rect := grid.placement_for(anchor, kind, true, vertical)
		if rect != Rect2i():
			return rect
	return grid.placement_candidates(anchor, kind, true, vertical)[0]


## Czy ramka wchodzi na pas dookoła terenu zamku, gdzie nie wolno budować (#1364).
func on_strip(grid: BuildGrid) -> bool:
	return not grid.terrain.core_rect().encloses(frame(grid))


## Wynik zlecenia w tym miejscu bez pobierania kosztu (BuildQueue.check_build). Budynek pod punktem
## zaczepienia daje NO_PLACE; jego nazwę podaje blocker().
func check(grid: BuildGrid, economy: Economy, queue: BuildQueue, research: Research = null) -> BuildQueue.Result:
	if blocker(grid) != 0:
		return BuildQueue.Result.NO_PLACE
	return queue.check_build(grid, economy, anchor, kind, research, length, vertical, age)
