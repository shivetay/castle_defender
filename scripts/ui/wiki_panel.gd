class_name WikiPanel
extends Node2D
## Wiki (#803): ekran na całą mapę z Ustawień, miejsce, gdzie gracz szuka informacji o grze. Panel w ramce epoki jak
## Tablica (NewsPanel): wstęga „Wiki”, nad panelem zakładki działów (WikiText.Section), pod nimi lista haseł
## w ramkach z ikoną, nazwą i epoką. Hasła z epok, do których gracz jeszcze nie doszedł, są przygaszone, ale
## widoczne (decyzja właścicielki). Dotknięcie hasła pokazuje jego treść z WikiText; Wróć wraca do listy, a z listy
## zamyka Wiki. Lista i treść przewijają się przeciągnięciem albo strzałkami. Panel sam obsługuje dotyk.
@warning_ignore_start("integer_division")

signal closed

enum Target { NONE = -1, TAB = 0, CLOSE = 100, UP = 101, DOWN = 102, ROW = 1000 }

const TITLE := "Wiki"
const CLOSE_LABEL := "Wróć"
const PANEL_TOP := NewsPanel.PANEL_TOP
const TAB_H := NewsPanel.TAB_H
const TAB_PAD := NewsPanel.TAB_PAD
const LIST_Y := NewsPanel.LIST_Y
const ROW_H := NewsPanel.ROW_H
const LIST_INSET := NewsPanel.LIST_INSET
const ARROW := NewsPanel.ARROW
const SCROLLBAR_W := NewsPanel.SCROLLBAR_W
const ROW_TEXT_PAD := NewsPanel.ROW_TEXT_PAD
## Ikona w wierszu: PixelIcons.SIZE na ciemnym tle i odstęp przed nazwą.
const ROW_ICON_W := PixelIcons.SIZE + 4
## Wysokość linii treści hasła.
const BODY_LINE := PixelFont.LINE + 1

var tab: int = WikiText.Section.UNITS
var entries: Array[WikiText.Entry] = []
## Otwarte hasło (indeks w entries; -1: lista).
var open_index := -1
## Pierwszy widoczny wiersz listy albo pierwsza widoczna linia treści.
var scroll := 0
## Wikingowie gracza (Rulers.VIKINGS) i sprzedawani teraz w Targu (#1217): tylko wtedy jest hasło o nich.
var vikings: Array[String] = []
var sold_vikings: Array[String] = []
## Epoka gracza: hasła późniejszych epok są przygaszone.
var player_age := 0
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET

var _lines: PackedStringArray = []
var _pressed: int = Target.NONE
var _drag := 0.0
var _dragged := false


## Otwiera Wiki na dziale Jednostki dla gracza w epoce `age`, który ma wikingów `owned_vikings`, a Targ sprzedaje `on_sale`.
func open(age: int, owned_vikings: Array[String] = [], on_sale: Array[String] = []) -> void:
	player_age = age
	vikings = owned_vikings
	sold_vikings = on_sale
	_pressed = Target.NONE
	select_tab(WikiText.Section.UNITS)
	visible = true


func close() -> void:
	visible = false
	open_index = -1
	closed.emit()


func select_tab(section: int) -> void:
	tab = section
	entries = WikiText.entries(section, vikings, sold_vikings)
	open_index = -1
	scroll = 0
	_lines = PackedStringArray()
	queue_redraw()


func open_entry(i: int) -> void:
	if i < 0 or i >= entries.size():
		return
	open_index = i
	scroll = 0
	_lines = body_lines(entries[i], content_left, content_right)
	queue_redraw()


func activate(t: int) -> void:
	if t >= Target.ROW:
		open_entry(t - Target.ROW)
		return
	match t:
		Target.CLOSE:
			if open_index >= 0:
				open_index = -1
				scroll = 0
			else:
				close()
				return
		Target.UP, Target.DOWN:
			scroll = clampi(scroll + (1 if t == Target.DOWN else -1), 0, max_scroll(_count(), _shown(_view())))
		_:
			if t >= Target.TAB and t < Target.TAB + WikiText.SECTION_NAMES.size():
				select_tab(t - Target.TAB)
				return
	queue_redraw()


## Ile pozycji przewija się teraz: hasła na liście albo linie treści.
func _count() -> int:
	return _lines.size() if open_index >= 0 else entries.size()


func _shown(view: Vector2) -> int:
	return body_rows(view) if open_index >= 0 else visible_rows(view)


# --- Układ (bez stanu, testy) ------------------------------------------------------------------

static func panel_rect(view: Vector2, left: float, right: float) -> Rect2:
	return NewsPanel.panel_rect(view, left, right)


static func list_bottom(view: Vector2) -> float:
	return NewsPanel.list_bottom(view)


static func visible_rows(view: Vector2) -> int:
	return NewsPanel.visible_rows(view)


static func max_scroll(count: int, shown: int) -> int:
	return maxi(0, count - shown)


static func row_rect(i: int, left: float, right: float) -> Rect2:
	return NewsPanel.row_rect(i, left, right)


## Zakładka działu `k` na górnej krawędzi panelu, wyrównana do jego prawego rogu.
static func tab_rect(k: int, right: float) -> Rect2:
	var names := WikiText.SECTION_NAMES
	var x := right - PixelUi.PANEL_BORDER
	for i in range(names.size() - 1, k - 1, -1):
		x -= PixelFont.text_width(Lang.t(names[i])) + TAB_PAD + (Hud.BUTTON_GAP if i < names.size() - 1 else 0)
	return Rect2(x, PANEL_TOP - TAB_H, PixelFont.text_width(Lang.t(names[k])) + TAB_PAD, TAB_H)


static func up_rect(right: float) -> Rect2:
	return NewsPanel.up_rect(right)


static func down_rect(view: Vector2, right: float) -> Rect2:
	return NewsPanel.down_rect(view, right)


static func close_rect(view: Vector2, right: float) -> Rect2:
	return Hud.right_corner_rect(view, right)


## Szerokość treści hasła: wnętrze panelu bez kolumny strzałek przewijania.
static func body_width(left: float, right: float) -> int:
	return int(right - left) - 2 * LIST_INSET - ARROW - 3


## Treść hasła łamana na szerokość panelu: akapity jeden pod drugim.
static func body_lines(e: WikiText.Entry, left: float, right: float) -> PackedStringArray:
	var out: PackedStringArray = []
	for paragraph in e.body:
		out.append_array(PixelFont.wrap(paragraph, body_width(left, right)))
	return out


## Ile linii treści mieści się pod linią z tytułem hasła.
static func body_rows(view: Vector2) -> int:
	return maxi(1, int((list_bottom(view) - LIST_Y) / BODY_LINE) - 1)


## Cel dotyku w punkcie `p`; `reading`: otwarte hasło (bez wierszy); `count`: hasła albo linie, `first`: przewinięcie.
static func target_at(p: Vector2, view: Vector2, left: float, right: float, reading: bool, count: int,
		first: int) -> int:
	for k in WikiText.SECTION_NAMES.size():
		if tab_rect(k, right).has_point(p):
			return Target.TAB + k
	if close_rect(view, right).has_point(p):
		return Target.CLOSE
	var shown := body_rows(view) if reading else visible_rows(view)
	if count > shown:
		if up_rect(right).has_point(p):
			return Target.UP
		if down_rect(view, right).has_point(p):
			return Target.DOWN
	if reading:
		return Target.NONE
	for row in visible_rows(view):
		if row_rect(row, left, right).has_point(p):
			var i := first + row
			return Target.ROW + i if i < count else Target.NONE
	return Target.NONE


## Nowe przewinięcie po przeciągnięciu o `dy` px o całe kroki `step`; zwraca [przewinięcie, reszta przeciągnięcia].
static func drag_scroll(current: int, acc: float, dy: float, count: int, shown: int, step: int) -> Array:
	var total := acc + dy
	var steps := int(total / step)
	var next := clampi(current - steps, 0, max_scroll(count, shown))
	return [next, total - steps * step]


func _view() -> Vector2:
	return get_viewport_rect().size if is_inside_tree() else Vector2(320, 180)


func _process(_delta: float) -> void:
	if not visible:
		return
	var bounds := Hud.content_bounds(get_viewport_rect().size, Hud.safe_area_in_view(get_viewport()))
	if bounds.x != content_left or bounds.y != content_right:
		content_left = bounds.x
		content_right = bounds.y
		if open_index >= 0:
			_lines = body_lines(entries[open_index], content_left, content_right)
		queue_redraw()


# --- Dotyk -------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not visible:
		return
	var view := get_viewport_rect().size
	var drag := event as InputEventScreenDrag
	if drag != null:
		get_viewport().set_input_as_handled()
		var step := BODY_LINE if open_index >= 0 else ROW_H
		var res := drag_scroll(scroll, _drag, drag.relative.y, _count(), _shown(view), step)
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
	var t := target_at(touch.position, view, content_left, content_right, open_index >= 0, _count(), scroll)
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
	for k in WikiText.SECTION_NAMES.size():
		PixelUi.tab(self, tab_rect(k, content_right), Lang.t(WikiText.SECTION_NAMES[k]), ta, k == tab, _pressed == Target.TAB + k)
	PixelUi.ribbon(self, box, Lang.t(TITLE), ta)
	if open_index >= 0:
		_draw_entry(view, box, entries[open_index])
	else:
		_draw_list(view)
	_draw_scroll(view)
	PixelUi.action_button(self, close_rect(view, content_right), PixelIcons.ACTION_BACK, Lang.t(CLOSE_LABEL), ta,
			_pressed == Target.CLOSE, false)


## Kolor nazwy hasła: przygaszony, gdy hasło jest z epoki, do której gracz jeszcze nie doszedł.
func _title_color(e: WikiText.Entry) -> Color:
	return Palette.WOOD[3] if e.age > player_age else Palette.INK


func _draw_icon(pos: Vector2, e: WikiText.Entry) -> void:
	match e.icon:
		WikiText.Icon.UNIT:
			PixelIcons.draw_unit_badge(self, pos, e.icon_id)
		WikiText.Icon.GOOD:
			draw_rect(Rect2(pos - Vector2.ONE, Vector2(PixelIcons.SIZE + 2, PixelIcons.SIZE + 2)), Palette.SHADOW)
			PixelIcons.draw_good(self, pos, e.icon_id)


func _draw_list(view: Vector2) -> void:
	var ta := PixelUi.theme_age
	for row in mini(visible_rows(view), entries.size() - scroll):
		var i := scroll + row
		var r := row_rect(row, content_left, content_right)
		PixelUi.frame(self, r, ta, _pressed == Target.ROW + i)
		var e := entries[i]
		var text_y := r.position.y + floorf((r.size.y - PixelFont.LINE) / 2.0) + 1
		var x := r.position.x + ROW_TEXT_PAD
		if e.icon != WikiText.Icon.NONE:
			_draw_icon(Vector2(x + 1, text_y + PixelFont.icon_top(PixelIcons.SIZE)), e)
			x += ROW_ICON_W
		var tag := WikiText.age_tag(e.age)
		var room := int(r.end.x - ROW_TEXT_PAD - x) - (PixelFont.text_width(tag) + ROW_TEXT_PAD if not tag.is_empty() else 0)
		PixelFont.draw_text(self, Vector2(x, text_y), PixelFont._fit(e.title, room), _title_color(e))
		if not tag.is_empty():
			PixelFont.draw_right(self, r.end.x - ROW_TEXT_PAD, text_y, tag, Palette.THATCH[2])


func _draw_entry(view: Vector2, box: Rect2, e: WikiText.Entry) -> void:
	var left := box.position.x + LIST_INSET
	var y := float(LIST_Y)
	var x := left
	if e.icon != WikiText.Icon.NONE:
		_draw_icon(Vector2(x + 1, y + PixelFont.icon_top(PixelIcons.SIZE)), e)
		x += ROW_ICON_W
	PixelFont.draw_text(self, Vector2(x, y), e.title, Palette.ACCENT)
	var tag := WikiText.age_tag(e.age)
	if not tag.is_empty():
		PixelFont.draw_right(self, left + body_width(content_left, content_right), y, tag, Palette.THATCH[2])
	y += BODY_LINE
	for i in mini(body_rows(view), _lines.size() - scroll):
		PixelFont.draw_text(self, Vector2(left, y), _lines[scroll + i], Palette.INK)
		y += BODY_LINE


## Strzałki przewijania i pasek między nimi, gdy hasła albo linie treści się nie mieszczą.
func _draw_scroll(view: Vector2) -> void:
	var count := _count()
	var shown := _shown(view)
	if count <= shown:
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
	var thumb := maxi(4, int(h) * shown / count)
	var ty := top + (h - thumb) * scroll / max_scroll(count, shown)
	draw_rect(Rect2(x, ty, SCROLLBAR_W, thumb), Palette.THATCH[2])
