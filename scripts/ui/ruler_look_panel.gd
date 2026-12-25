class_name RulerLookPanel
extends Node2D
## Ekran „Wygląd władcy” (#60, ADR 0158) po dotknięciu dużego portretu w okienku władcy: zestaw portretu i ozdoba
## pod portretem z kolekcji gracza z podglądem w rozmiarze okienka władcy i karty celu (RulerLook). Ekran na całą
## mapę jak Skarbiec: panel ze wstęgą przy lewym rogu i Wróć w prawym dolnym rogu. Wybór zapisuje serwer (Edge
## Function `showcase`, jedno żądanie na zmianę); offline kolekcja jest widoczna z pliku, a zmiana zablokowana.
## Zakładki nad panelem przy prawym rogu (#1292, ADR 0208): „Portret” (zestaw i ozdoba, RulerLook), „Flaga” (flaga
## zamku, #1069, RulerFlags) i „Tytuły” (tytuł gracza, RulerTitles). Ekran otwiera się na „Portret”, a „Załóż” na
## fladze w Targu na „Flaga”.

signal closed
## Wybór do wysłania (treść z TreasuryNet, np. portrait_request).
signal pick_requested(body: Dictionary)

enum Target { NONE = -1, CLOSE = 1000, TAB = 1001 }
enum Tab { LOOK, FLAG, TITLES }

const TITLE := "Wygląd władcy"
const CLOSE_LABEL := "Wróć"
const TAB_LABELS: Array[String] = ["Portret", "Flaga", "Tytuły"]
## Układ jak Skarbiec (#673): panel od PANEL_TOP do rzędu przycisków.
const PANEL_TOP := TreasuryPanel.PANEL_TOP
const INSET := TreasuryPanel.INSET

var look := RulerLook.new()
var flags := RulerFlags.new()
var titles := RulerTitles.new()
var tab: int = Tab.LOOK
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET
var _pressed: int = Target.NONE


func open(s: TreasuryNet.State, is_online: bool, ruler: String, first_tab: int = Tab.LOOK) -> void:
	look.ruler = ruler
	look.open(s, is_online)
	flags.open(s, is_online)
	titles.ruler = ruler
	titles.open(s, is_online)
	tab = first_tab
	visible = true
	_pressed = Target.NONE
	queue_redraw()


func close() -> void:
	visible = false
	closed.emit()


## Nowy stan z serwera albo błąd wyboru (`error`; stan null zostawia poprzedni).
func set_state(s: TreasuryNet.State, error: String) -> void:
	look.set_state(s, error)
	flags.set_state(s, error)
	titles.set_state(s, error)
	queue_redraw()


## Stan w drodze z serwera (po otwarciu): zakładki czekają z wyborem.
func set_busy() -> void:
	look.busy = true
	flags.busy = true
	titles.busy = true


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


## Zakładka `k` nad panelem, przy prawym rogu (jak w Skarbcu, TreasuryPanel.tab_rect).
static func tab_rect(k: int, right: float) -> Rect2:
	var x := right
	for i in range(TAB_LABELS.size() - 1, k - 1, -1):
		x -= PixelFont.text_width(Lang.t(TAB_LABELS[i])) + TreasuryPanel.TAB_PAD
		x -= Hud.BUTTON_GAP if i < TAB_LABELS.size() - 1 else 0
	return Rect2(x, PANEL_TOP - TreasuryPanel.TAB_H, PixelFont.text_width(Lang.t(TAB_LABELS[k])) + TreasuryPanel.TAB_PAD,
			TreasuryPanel.TAB_H)


func target_at(p: Vector2, view: Vector2) -> int:
	if close_rect(view, content_right).has_point(p):
		return Target.CLOSE
	for k in TAB_LABELS.size():
		if tab_rect(k, content_right).has_point(p):
			return Target.TAB + k
	var area := area_rect(view, content_left, content_right)
	match tab:
		Tab.LOOK:
			return look.target_at(p, area)
		Tab.FLAG:
			return flags.target_at(p, area)
	return titles.target_at(p, area)


func activate(t: int) -> void:
	if t == Target.CLOSE:
		close()
		return
	if t == Target.NONE:
		return
	if t >= Target.TAB:
		tab = t - Target.TAB
		queue_redraw()
		return
	var body: Dictionary
	match tab:
		Tab.LOOK:
			body = look.tap(t)
		Tab.FLAG:
			body = flags.tap(t)
		_:
			body = titles.tap(t)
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
	for k in TAB_LABELS.size():
		PixelUi.tab(self, tab_rect(k, content_right), Lang.t(TAB_LABELS[k]), ta, k == tab, _pressed == Target.TAB + k)
	PixelUi.ribbon(self, box, Lang.t(TITLE), ta)
	var area := area_rect(view, content_left, content_right)
	if tab == Tab.LOOK:
		look.draw(self, area, _pressed)
	elif tab == Tab.FLAG:
		flags.draw(self, area, _pressed)
	else:
		titles.draw(self, area, _pressed, look.shown_set(), look.shown_ornament())
	PixelUi.action_button(self, close_rect(view, content_right), PixelIcons.ACTION_BACK, Lang.t(CLOSE_LABEL), ta,
			_pressed == Target.CLOSE, false)
