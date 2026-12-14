class_name RulerLookPanel
extends Node2D
## Ekran „Wygląd władcy” (#60, ADR 0158) po dotknięciu dużego portretu w okienku władcy: zestaw portretu i ozdoba
## pod portretem z kolekcji gracza z podglądem w rozmiarze okienka władcy i karty celu (RulerLook). Ekran na całą
## mapę jak Skarbiec: panel ze wstęgą przy lewym rogu i Wróć w prawym dolnym rogu. Wybór zapisuje serwer (Edge
## Function `showcase`, jedno żądanie na zmianę); offline kolekcja jest widoczna z pliku, a zmiana zablokowana.

signal closed
## Wybór do wysłania (treść z TreasuryNet.portrait_request albo ornament_request).
signal pick_requested(body: Dictionary)

enum Target { NONE = -1, CLOSE = 1000 }

const TITLE := "Wygląd władcy"
const CLOSE_LABEL := "Wróć"
## Układ jak Skarbiec (#673): panel od PANEL_TOP do rzędu przycisków.
const PANEL_TOP := TreasuryPanel.PANEL_TOP
const INSET := TreasuryPanel.INSET

var look := RulerLook.new()
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET
var _pressed: int = Target.NONE


func open(s: TreasuryNet.State, is_online: bool, ruler: String) -> void:
	look.ruler = ruler
	look.open(s, is_online)
	visible = true
	_pressed = Target.NONE
	queue_redraw()


func close() -> void:
	visible = false
	closed.emit()


## Nowy stan z serwera albo błąd wyboru (`error`; stan null zostawia poprzedni).
func set_state(s: TreasuryNet.State, error: String) -> void:
	look.set_state(s, error)
	queue_redraw()


# --- Układ (bez stanu, testy) ------------------------------------------------------------------

static func panel_rect(view: Vector2, left: float, right: float) -> Rect2:
	return TreasuryPanel.panel_rect(view, left, right)


## Treść (RulerLook.AREA) na środku panelu, pod wstęgą.
static func area_rect(view: Vector2, left: float, right: float) -> Rect2:
	var inner := panel_rect(view, left, right).grow(-PixelUi.PANEL_BORDER - INSET)
	var top := PANEL_TOP + TreasuryPanel.TILE_TOP
	return Rect2(floorf(inner.get_center().x - RulerLook.AREA.x / 2.0), top, RulerLook.AREA.x, RulerLook.AREA.y)


static func close_rect(view: Vector2, right: float) -> Rect2:
	return Hud.right_corner_rect(view, right)


func target_at(p: Vector2, view: Vector2) -> int:
	if close_rect(view, content_right).has_point(p):
		return Target.CLOSE
	return look.target_at(p, area_rect(view, content_left, content_right))


func activate(t: int) -> void:
	if t == Target.CLOSE:
		close()
		return
	if t == Target.NONE:
		return
	var body := look.tap(t)
	if not body.is_empty():
		pick_requested.emit(body)
	queue_redraw()


# --- Dotyk -------------------------------------------------------------------------------------

func _process(_delta: float) -> void:
	if not visible:
		return
	var bounds := Hud.content_bounds(get_viewport_rect().size, Hud.safe_area_in_view(get_viewport()))
	if bounds.x != content_left or bounds.y != content_right:
		content_left = bounds.x
		content_right = bounds.y
		queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		return
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	get_viewport().set_input_as_handled()
	var t := target_at(touch.position, get_viewport_rect().size)
	if touch.pressed:
		_pressed = t
		queue_redraw()
		return
	var was := _pressed
	_pressed = Target.NONE
	queue_redraw()
	if was != Target.NONE and t == was:
		SoundFx.click()
		activate(was)


# --- Rysowanie ---------------------------------------------------------------------------------

func _draw() -> void:
	var view := get_viewport_rect().size
	var ta := PixelUi.theme_age
	PixelUi.screen_backdrop(self, Rect2(0, Hud.BAR_H, view.x, view.y - 2 * Hud.BAR_H))
	var box := panel_rect(view, content_left, content_right)
	PixelUi.panel(self, box, ta)
	PixelUi.ribbon(self, box, Lang.t(TITLE), ta)
	look.draw(self, area_rect(view, content_left, content_right), _pressed)
	PixelUi.action_button(self, close_rect(view, content_right), PixelIcons.ACTION_BACK, Lang.t(CLOSE_LABEL), ta,
			_pressed == Target.CLOSE, false)
