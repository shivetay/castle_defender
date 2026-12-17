class_name CastleAnimations
extends Node2D
## Ruchome znaki nad własnym zamkiem: pasek postępu budowy, pierścienie przebudowy Dworu (#34) i pulsująca ramka
## Stróży z samouczka (#57). Osobna warstwa nad budynkami, żeby ich ruch nie przerysowywał co klatkę całego
## zamku: przy kilkuset budynkach jedno takie przerysowanie trwa dłużej niż klatka.

const AGE_ANIM_MS := 2400

var grid: BuildGrid
var queue: BuildQueue
## Początek animacji przebudowy Dworu na nową epokę (ms) albo -1.
var age_start_ms := -1
## Samouczek wskazuje Stróżę na mapie (TutorialHints.Step.MAP_WATCH).
var watch_hint := false

var _now_ms := 0
var _was_active := false


## Woła main co klatkę z czasem `now_ms`. Warstwa rysuje się tylko, gdy coś się rusza, i jeszcze raz, gdy
## przestanie, żeby znak zniknął. Zwraca, czy poprosiła o przerysowanie.
func tick(now_ms: int) -> bool:
	_now_ms = now_ms
	if age_start_ms >= 0 and (now_ms < age_start_ms or now_ms >= age_start_ms + AGE_ANIM_MS):
		age_start_ms = -1
	var active := not queue.orders.is_empty() or age_start_ms >= 0 or watch_hint
	var redraw := active or _was_active
	_was_active = active
	if redraw:
		queue_redraw()
	return redraw


func _draw() -> void:
	if not queue.orders.is_empty():
		_draw_progress(queue.orders[0].building_id)
		for extra in queue.orders[0].extra_ids:
			_draw_progress(extra)
	_draw_age_rebuild()
	var watch := grid.watchtower_id()
	if watch_hint and watch != 0:
		var r := grid.buildings[watch]
		TutorialHints.draw_frame(self, Rect2(r.position * TerrainMap.CELL, r.size * TerrainMap.CELL), _now_ms)


## Animacja przebudowy Dworu na nową epokę (#34): od Dworu rozchodzą się 3 pierścienie pyłu
## w kolorach kamienia i sztandaru nowej epoki, w całych pikselach. Tylko wizualia, bez wpływu na grę.
func _draw_age_rebuild() -> void:
	if age_start_ms < 0 or grid.manor_id() == 0:
		return
	var t := _now_ms - age_start_ms
	var r := grid.buildings[grid.manor_id()]
	var px_rect := Rect2i(r.position * TerrainMap.CELL, r.size * TerrainMap.CELL)
	for ring in 3:
		@warning_ignore("integer_division")
		var grow := (t - ring * 300) / 60
		if grow < 0:
			continue
		var fade := 1.0 - float(t) / AGE_ANIM_MS
		var age := clampi(grid.age(), 1, Palette.FLAG_ACCENTS.size() - 1)
		var col := Palette.FLAG_ACCENTS[age] if ring == 1 else (Palette.WARM_LIMESTONE[0] if age >= 5 else Palette.SANDSTONE[0] if age == 4 else Palette.GREY_STONE[1] if age >= 3 else Palette.LIMESTONE[1] if age >= 2 else Palette.STONE[1])
		var g := px_rect.grow(grow)
		var a := Color(col, fade)
		for x in range(g.position.x, g.end.x, 3):
			draw_rect(Rect2(x, g.position.y, 1, 1), a)
			draw_rect(Rect2(x, g.end.y - 1, 1, 1), a)
		for y in range(g.position.y, g.end.y, 3):
			draw_rect(Rect2(g.position.x, y, 1, 1), a)
			draw_rect(Rect2(g.end.x - 1, y, 1, 1), a)


## Pasek postępu 2 px nad kratkami budowanego budynku, w całych pikselach.
func _draw_progress(id: int) -> void:
	if not grid.buildings.has(id):
		return
	var r := grid.buildings[id]
	var w := r.size.x * TerrainMap.CELL - 2
	var at := r.position * TerrainMap.CELL + Vector2i(1, -3)
	@warning_ignore("integer_division")
	var fill := w * queue.progress_permille(id, _now_ms) / 1000
	draw_rect(Rect2(at.x, at.y, w, 2), Palette.SHADOW)
	draw_rect(Rect2(at.x, at.y, fill, 2), Palette.VALID)
