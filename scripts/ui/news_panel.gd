class_name NewsPanel
extends Node2D
## Tablica (#707, ADR 0085): modal po dotknięciu Tablicy, na przyciemnionym zamku. Panel w ramce epoki z tytułem
## na wstędze i zakładkami nad panelem; na razie jedna zakładka, Wieści (Tab), żeby kolejne doszły bez przebudowy.
## Lista: wiersz w ramce z tytułem i datą, najnowsza wieść na górze, przewijana przeciągnięciem albo strzałkami.
## Dotknięcie wiersza pokazuje treść, Wróć wraca do listy, a z listy zamyka panel. Otwarcie Wieści oznacza wszystkie
## jako obejrzane (sygnał `seen`), więc herold przy Tablicy znika. Tablica nie otwiera poczty (ta jest u władcy).
## Panel sam obsługuje dotyk, więc nic nie trafia do kamery ani do HUD.
@warning_ignore_start("integer_division")

signal closed
## Gracz obejrzał wieści do `latest_id` włącznie (main zapisuje to w NewsBoard.PATH i chowa herolda).
signal seen(latest_id: int)

enum Tab { NEWS }
enum Target { NONE = -1, TAB = 0, CLOSE = 100, UP = 101, DOWN = 102, ROW = 1000 }

const TITLE := "Tablica"
const TAB_LABELS: Array[String] = ["Wieści"]
const CLOSE_LABEL := "Wróć"
const EMPTY := "Na Tablicy nie ma jeszcze wieści"
## Górna krawędź panelu: zakładki stoją na niej, wstęga z tytułem wystaje nad nią (jak RankingPanel).
const PANEL_TOP := Hud.BAR_H + 15
const TAB_H := 12
const TAB_PAD := 10
const LIST_Y := PANEL_TOP + PixelUi.RIBBON_H - PixelUi.RIBBON_RISE + 1
## Wiersz w ramce 14 px i 1 px odstępu: cel dotyku ponad 12×12 z CLAUDE.md.
const ROW_H := 15
const LIST_INSET := PixelUi.PANEL_BORDER + 2
const ARROW := 12
const SCROLLBAR_W := 2
## Odstęp między tytułem a datą w wierszu i marginesy tekstu w ramce.
const ROW_TEXT_PAD := 4

var tab: int = Tab.NEWS
var entries: Array[NewsBoard.Entry] = []
## Otwarta wieść (0: lista).
var open_id := 0
## Pierwszy widoczny wiersz.
var scroll := 0
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET

var _pressed: int = Target.NONE
var _drag := 0.0
var _dragged := false


## Otwiera Tablicę na Wieściach z listą `list` (najnowsza pierwsza) i oznacza ją jako obejrzaną.
func open(list: Array[NewsBoard.Entry]) -> void:
	entries = list
	tab = Tab.NEWS
	open_id = 0
	scroll = 0
	_pressed = Target.NONE
	visible = true
	if not list.is_empty():
		seen.emit(NewsBoard.latest_id(list))
	queue_redraw()


func close() -> void:
	visible = false
	open_id = 0
	closed.emit()


func _opened() -> NewsBoard.Entry:
	for e in entries:
		if e.id == open_id:
			return e
	return null


func activate(t: int) -> void:
	match t:
		Target.TAB:
			open_id = 0
		Target.CLOSE:
			if open_id != 0:
				open_id = 0
			else:
				close()
				return
		Target.UP, Target.DOWN:
			var shown := visible_rows(_view())
			scroll = clampi(scroll + (1 if t == Target.DOWN else -1), 0, max_scroll(entries.size(), shown))
		_:
			var i := t - Target.ROW
			if t >= Target.ROW and i < entries.size():
				open_id = entries[i].id
	queue_redraw()


# --- Układ (bez stanu, testy) ------------------------------------------------------------------

## Panel: od PANEL_TOP do 3 px nad rzędem przycisków.
static func panel_rect(view: Vector2, left: float, right: float) -> Rect2:
	return Rect2(left, PANEL_TOP, right - left, Hud.row_y(view) - 3 - PANEL_TOP)


## Dolna granica wnętrza panelu.
static func list_bottom(view: Vector2) -> float:
	return Hud.row_y(view) - 3 - PixelUi.PANEL_BORDER


static func visible_rows(view: Vector2) -> int:
	return maxi(1, int((list_bottom(view) - LIST_Y + 1) / ROW_H))


static func max_scroll(count: int, shown: int) -> int:
	return maxi(0, count - shown)


static func row_rect(i: int, left: float, right: float) -> Rect2:
	return Rect2(left + LIST_INSET, LIST_Y + i * ROW_H, right - left - 2 * LIST_INSET - ARROW - 3, ROW_H - 1)


## Zakładka `k` na górnej krawędzi panelu, wyrównana do jego prawego rogu.
static func tab_rect(k: int, right: float) -> Rect2:
	var x := right - PixelUi.PANEL_BORDER
	for i in range(TAB_LABELS.size() - 1, k - 1, -1):
		x -= PixelFont.text_width(TAB_LABELS[i]) + TAB_PAD + (Hud.BUTTON_GAP if i < TAB_LABELS.size() - 1 else 0)
	return Rect2(x, PANEL_TOP - TAB_H, PixelFont.text_width(TAB_LABELS[k]) + TAB_PAD, TAB_H)


static func up_rect(right: float) -> Rect2:
	return Rect2(right - LIST_INSET - ARROW, LIST_Y, ARROW, ARROW)


static func down_rect(view: Vector2, right: float) -> Rect2:
	return Rect2(right - LIST_INSET - ARROW, list_bottom(view) - ARROW - 1, ARROW, ARROW)


static func close_rect(view: Vector2, right: float) -> Rect2:
	return Hud.right_corner_rect(view, right)


## Tytuł wiersza przycięty tak, żeby obok zmieściła się data (`w`: szerokość wiersza).
static func row_title(title: String, date_text: String, w: int) -> String:
	return PixelFont._fit(title, w - PixelFont.text_width(date_text) - 3 * ROW_TEXT_PAD)


## Linie treści wieści w szerokości panelu.
static func body_lines(body: String, left: float, right: float) -> PackedStringArray:
	return PixelFont.wrap(body, int(right - left) - 2 * LIST_INSET)


## Ile linii treści mieści się pod linią z datą.
static func body_max_lines(view: Vector2) -> int:
	return maxi(1, int((list_bottom(view) - LIST_Y) / (PixelFont.LINE + 1)) - 1)


## Cel dotyku w punkcie `p`; `reading`: otwarta wieść (bez wierszy i strzałek).
static func target_at(p: Vector2, view: Vector2, left: float, right: float, reading: bool,
		count: int = 0, first: int = 0) -> int:
	for k in TAB_LABELS.size():
		if tab_rect(k, right).has_point(p):
			return Target.TAB + k
	if close_rect(view, right).has_point(p):
		return Target.CLOSE
	if reading:
		return Target.NONE
	if up_rect(right).has_point(p):
		return Target.UP
	if down_rect(view, right).has_point(p):
		return Target.DOWN
	for row in visible_rows(view):
		if row_rect(row, left, right).has_point(p):
			var i := first + row
			return Target.ROW + i if count <= 0 or i < count else Target.NONE
	return Target.NONE


## Nowe przewinięcie po przeciągnięciu o `dy` px, o całe wiersze; zwraca [przewinięcie, reszta przeciągnięcia].
static func drag_scroll(current: int, acc: float, dy: float, count: int, shown: int) -> Array:
	var total := acc + dy
	var steps := int(total / ROW_H)
	var next := clampi(current - steps, 0, max_scroll(count, shown))
	return [next, total - steps * ROW_H]


func _view() -> Vector2:
	return get_viewport_rect().size if is_inside_tree() else Vector2(320, 180)


func _process(_delta: float) -> void:
	if not visible:
		return
	var bounds := Hud.content_bounds(get_viewport_rect().size, Hud.safe_area_in_view(get_viewport()))
	if bounds.x != content_left or bounds.y != content_right:
		content_left = bounds.x
		content_right = bounds.y
		queue_redraw()


# --- Dotyk -------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not visible:
		return
	var view := get_viewport_rect().size
	var drag := event as InputEventScreenDrag
	if drag != null:
		get_viewport().set_input_as_handled()
		if open_id != 0:
			return
		var res := drag_scroll(scroll, _drag, drag.relative.y, entries.size(), visible_rows(view))
		_drag = res[1] as float
		if res[0] as int != scroll:
			scroll = res[0] as int
			_dragged = true
			_pressed = Target.NONE
			queue_redraw()
		return
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	if touch.position.y < Hud.BAR_H or touch.position.y >= view.y - Hud.BAR_H:
		return
	get_viewport().set_input_as_handled()
	var t := target_at(touch.position, view, content_left, content_right, open_id != 0, entries.size(), scroll)
	if touch.pressed:
		_pressed = t
		_drag = 0.0
		_dragged = false
		queue_redraw()
		return
	var was := _pressed
	_pressed = Target.NONE
	if not _dragged and was != Target.NONE and t == was:
		SoundFx.click()
		activate(was)
	queue_redraw()


# --- Rysowanie ---------------------------------------------------------------------------------

func _draw() -> void:
	var view := get_viewport_rect().size
	var ta := PixelUi.theme_age
	PixelUi.screen_backdrop(self, Rect2(0, Hud.BAR_H, view.x, view.y - 2 * Hud.BAR_H))
	var box := panel_rect(view, content_left, content_right)
	PixelUi.panel(self, box, ta)
	for k in TAB_LABELS.size():
		PixelUi.tab(self, tab_rect(k, content_right), TAB_LABELS[k], ta, k == tab, _pressed == Target.TAB + k)
	var e := _opened()
	if e != null:
		_draw_entry(view, box, e)
	else:
		_draw_list(view, box)
	PixelUi.action_button(self, close_rect(view, content_right), PixelIcons.ACTION_BACK, CLOSE_LABEL, ta,
			_pressed == Target.CLOSE, false)


func _draw_list(view: Vector2, box: Rect2) -> void:
	var ta := PixelUi.theme_age
	PixelUi.ribbon(self, box, TITLE, ta)
	if entries.is_empty():
		var list := Rect2(box.position.x, LIST_Y, box.size.x, list_bottom(view) - LIST_Y)
		PixelFont.draw_centered(self, list, EMPTY, Palette.WOOD[3])
		return
	var shown := visible_rows(view)
	for row in mini(shown, entries.size() - scroll):
		var i := scroll + row
		var r := row_rect(row, content_left, content_right)
		PixelUi.frame(self, r, ta, _pressed == Target.ROW + i)
		var item := entries[i]
		var date := NewsBoard.date_label(item.date)
		var text_y := r.position.y + floorf((r.size.y - PixelFont.LINE) / 2.0) + 1
		PixelFont.draw_text(self, Vector2(r.position.x + ROW_TEXT_PAD, text_y),
				row_title(item.title, date, int(r.size.x)), Palette.INK)
		PixelFont.draw_right(self, r.end.x - ROW_TEXT_PAD, text_y, date, Palette.THATCH[2])
	_draw_scroll(view, shown)


func _draw_entry(view: Vector2, box: Rect2, e: NewsBoard.Entry) -> void:
	var ta := PixelUi.theme_age
	PixelUi.ribbon(self, box, e.title, ta)
	var left := box.position.x + LIST_INSET
	var y := float(LIST_Y)
	PixelFont.draw_text(self, Vector2(left, y), NewsBoard.date_label(e.date), Palette.THATCH[2])
	y += PixelFont.LINE + 1
	var lines := body_lines(e.body, content_left, content_right)
	var max_lines := body_max_lines(view)
	for i in mini(lines.size(), max_lines):
		PixelFont.draw_text(self, Vector2(left, y), lines[i], Palette.INK)
		y += PixelFont.LINE + 1


## Strzałki przewijania i pasek między nimi, gdy wiersze się nie mieszczą (jak RankingPanel).
func _draw_scroll(view: Vector2, shown: int) -> void:
	if entries.size() <= shown:
		return
	var ta := PixelUi.theme_age
	var up := up_rect(content_right)
	var down := down_rect(view, content_right)
	PixelUi.framed_arrow_button(self, up, Vector2i.UP, ta, _pressed == Target.UP)
	PixelUi.framed_arrow_button(self, down, Vector2i.DOWN, ta, _pressed == Target.DOWN)
	var x := floorf(up.get_center().x - SCROLLBAR_W / 2.0)
	var top := up.end.y + 2
	var h := down.position.y - 2 - top
	draw_rect(Rect2(x, top, SCROLLBAR_W, h), PixelUi.frame_ramp(ta)[0])
	var thumb := maxi(4, int(h) * shown / entries.size())
	var ty := top + (h - thumb) * scroll / max_scroll(entries.size(), shown)
	draw_rect(Rect2(x, ty, SCROLLBAR_W, thumb), Palette.THATCH[2])
