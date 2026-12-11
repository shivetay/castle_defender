class_name SnowfallView
extends Node2D
## Padający śnieg nad widokiem zamku (#729, ADR 0142): warstwa w pikselach ekranu (CanvasLayer z AmbientView,
## pod HUD-em), płatki ze Snowfall według czasu od startu. Kolor przyciemnia AmbientView tintem pory dnia, bo warstwa
## leży poza CanvasModulate świata. Nowa klatka co STEP_MS, żeby nie rysować co klatkę gry.

const STEP_MS := 50

var _elapsed_ms := 0
var _frame := -1


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_elapsed_ms += int(delta * 1000.0)
	var frame := _elapsed_ms / STEP_MS
	if frame != _frame:
		_frame = frame
		queue_redraw()


func _draw() -> void:
	var view := get_viewport_rect().size
	Snowfall.paint(_fill, Vector2i(int(view.x), int(view.y)), _frame * STEP_MS)


func _fill(r: Rect2i, col: Color) -> void:
	draw_rect(Rect2(r), col)
