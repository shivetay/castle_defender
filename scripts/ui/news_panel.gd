class_name NewsPanel
extends Node2D
## Tablica (#707, ADR 0085): modal po dotknięciu Tablicy, na przyciemnionym zamku. Panel w ramce epoki z tytułem
## na wstędze i zakładkami nad panelem: Wieści i Sezon (#640, ADR 0111).
## Lista: wiersz w ramce z tytułem i datą, najnowsza wieść na górze, przewijana przeciągnięciem albo strzałkami.
## Dotknięcie wiersza pokazuje treść, Wróć wraca do listy, a z listy zamyka panel. Otwarcie Wieści oznacza wszystkie
## jako obejrzane (sygnał `seen`), więc herold przy Tablicy znika. Tablica nie otwiera poczty (ta jest u władcy).
## Sezon: odliczanie albo przerwa, własna liga z Elo i progiem następnej, postępy i drabinka nagród lig. Stan przychodzi
## z serwera (SeasonState, main podaje go w `set_season`); otwarcie zakładki prosi o świeży (`season_requested`).
## Panel sam obsługuje dotyk, więc nic nie trafia do kamery ani do HUD.
@warning_ignore_start("integer_division")

signal closed
## Gracz obejrzał wieści do `latest_id` włącznie (main zapisuje to w NewsBoard.PATH i chowa herolda).
signal seen(latest_id: int)
## Gracz otworzył zakładkę Sezon: main odświeża stan z serwera.
signal season_requested

enum Tab { NEWS, SEASON }
enum Target { NONE = -1, TAB = 0, CLOSE = 100, UP = 101, DOWN = 102, ROW = 1000 }

const TITLE := "Tablica"
const TAB_LABELS: Array[String] = ["Wieści", "Sezon"]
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
## Zakładka Sezon: linia tekstu co SEASON_LINE px; 5 linii stanu, kreska i 6 wierszy drabinki.
const SEASON_LINE := PixelFont.LINE + 1
const SEASON_LINES := 5
const LADDER_Y := LIST_Y + SEASON_LINES * SEASON_LINE + 4
## Odznaka ligi i odstęp do tekstu; odstęp za najdłuższą nazwą ligi w drabince.
const BADGE_GAP := 2
const LADDER_NAME_GAP := 6

var tab: int = Tab.NEWS
var entries: Array[NewsBoard.Entry] = []
## Stan sezonu z serwera (null: jeszcze nie przyszedł albo nie przyszedł wcale; wtedy `season_note`).
var season: SeasonState = null
var season_note := Lang.t(SeasonText.LOADING)
## Otwarta wieść (0: lista).
var open_id := 0
## Pierwszy widoczny wiersz.
var scroll := 0
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET

var _pressed: int = Target.NONE
var _drag := 0.0
var _dragged := false
## Sekunda zegara serwera, w której zakładka Sezon była rysowana (odliczanie odświeża się co sekundę).
var _drawn_s := -1


## Otwiera Tablicę na zakładce `start_tab` z listą `list` (najnowsza pierwsza); Wieści oznacza jako obejrzane.
func open(list: Array[NewsBoard.Entry], start_tab: int = Tab.NEWS) -> void:
	entries = list
	open_id = 0
	scroll = 0
	_pressed = Target.NONE
	visible = true
	_show_tab(start_tab)


## Stan sezonu z serwera; `note` to komunikat, gdy stanu nie ma (wczytywanie, brak sieci, błąd).
func set_season(state: SeasonState, note: String = "") -> void:
	if state != null:
		season = state
	season_note = note
	queue_redraw()


func _show_tab(k: int) -> void:
	tab = clampi(k, 0, TAB_LABELS.size() - 1)
	open_id = 0
	if tab == Tab.NEWS and not entries.is_empty():
		seen.emit(NewsBoard.latest_id(entries))
	if tab == Tab.SEASON:
		season_requested.emit()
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
	if t >= Target.TAB and t < Target.TAB + TAB_LABELS.size():
		_show_tab(t - Target.TAB)
		return
	match t:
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
		x -= PixelFont.text_width(Lang.t(TAB_LABELS[i])) + TAB_PAD + (Hud.BUTTON_GAP if i < TAB_LABELS.size() - 1 else 0)
	return Rect2(x, PANEL_TOP - TAB_H, PixelFont.text_width(Lang.t(TAB_LABELS[k])) + TAB_PAD, TAB_H)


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


## Cel dotyku w punkcie `p`; `reading`: otwarta wieść albo zakładka Sezon (bez wierszy i strzałek).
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
	if tab == Tab.SEASON and season != null:
		var now_s := season.server_now(Time.get_ticks_msec())
		if now_s != _drawn_s:
			queue_redraw()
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
		if open_id != 0 or tab != Tab.NEWS:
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
	var t := target_at(touch.position, view, content_left, content_right, open_id != 0 or tab != Tab.NEWS,
			entries.size(), scroll)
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
		PixelUi.tab(self, tab_rect(k, content_right), Lang.t(TAB_LABELS[k]), ta, k == tab, _pressed == Target.TAB + k)
	var e := _opened()
	if tab == Tab.SEASON:
		_draw_season(view, box)
	elif e != null:
		_draw_entry(view, box, e)
	else:
		_draw_list(view, box)
	PixelUi.action_button(self, close_rect(view, content_right), PixelIcons.ACTION_BACK, Lang.t(CLOSE_LABEL), ta,
			_pressed == Target.CLOSE, false)


func _draw_list(view: Vector2, box: Rect2) -> void:
	var ta := PixelUi.theme_age
	PixelUi.ribbon(self, box, Lang.t(TITLE), ta)
	if entries.is_empty():
		var list := Rect2(box.position.x, LIST_Y, box.size.x, list_bottom(view) - LIST_Y)
		PixelFont.draw_centered(self, list, Lang.t(EMPTY), Palette.WOOD[3])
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


# --- Zakładka Sezon ----------------------------------------------------------------------------

## Linia `i` stanu sezonu (lewy brzeg tekstu, wysokość linii).
static func season_line_pos(i: int, left: float) -> Vector2:
	return Vector2(left + LIST_INSET, LIST_Y + i * SEASON_LINE)


## Wiersz drabinki ligi `league` (0 Drewniana na górze).
static func ladder_row_rect(league: int, left: float, right: float) -> Rect2:
	return Rect2(left + LIST_INSET, LADDER_Y + league * SEASON_LINE, right - left - 2 * LIST_INSET, SEASON_LINE)


## Kolumna nazw lig w drabince: najdłuższa nazwa i odstęp.
static func ladder_name_width() -> int:
	var w := 0
	for name in SeasonLadder.NAMES:
		w = maxi(w, PixelFont.text_width(name))
	return w + LADDER_NAME_GAP


## Szerokość tekstu nagród w wierszu drabinki (po odznace i nazwie ligi).
static func ladder_text_width(left: float, right: float) -> int:
	return int(ladder_row_rect(0, left, right).size.x) - PixelIcons.LEAGUE_BADGE_SIZE.x - BADGE_GAP \
		- ladder_name_width() - 2


## Linie stanu nad drabinką: [tekst, kolor, odznaka ligi albo -1, tekst z prawej]. Bez stanu tylko komunikat.
static func season_lines(state: SeasonState, at_s: int) -> Array:
	var out: Array = []
	var p := state.phase(at_s)
	var running := p == SeasonState.Phase.RUNNING or p == SeasonState.Phase.CLOSING
	if running and state.has_me:
		out.append([SeasonText.league_line(state), Palette.INK, state.league, SeasonText.next_line(state)])
	out.append([SeasonText.status(state, at_s), Palette.THATCH[2], -1, ""])
	if running and state.has_me:
		for line: Array in SeasonText.progress(state):
			out.append([line[0], Palette.VALID if line[1] else Palette.INK, -1, ""])
	elif state.has_prev:
		out.append([SeasonText.new_season_header(state, state.number), Palette.INK, state.prev_league, ""])
	return out


func _draw_season(view: Vector2, box: Rect2) -> void:
	var ta := PixelUi.theme_age
	if season == null:
		PixelUi.ribbon(self, box, SeasonText.title(null, 0), ta)
		var list := Rect2(box.position.x, LIST_Y, box.size.x, list_bottom(view) - LIST_Y)
		PixelFont.draw_centered(self, list, season_note, Palette.WOOD[3])
		return
	var now_s := season.server_now(Time.get_ticks_msec())
	_drawn_s = now_s
	PixelUi.ribbon(self, box, SeasonText.title(season, now_s), ta)
	var lines := season_lines(season, now_s)
	for i in lines.size():
		var line := lines[i] as Array
		var at := season_line_pos(i, content_left)
		var badge := line[2] as int
		if badge >= 0:
			PixelIcons.draw_league_badge(self, at, badge)
			at.x += PixelIcons.LEAGUE_BADGE_SIZE.x + BADGE_GAP
		PixelFont.draw_text(self, at, line[0] as String, line[1] as Color)
		if not (line[3] as String).is_empty():
			PixelFont.draw_right(self, content_right - LIST_INSET, at.y, line[3] as String, Palette.THATCH[2])
	PixelUi.divider_line(self, box.position.x + LIST_INSET, box.end.x - LIST_INSET, LADDER_Y - 3)
	var mine := season.badge_league(now_s)
	var text_w := ladder_text_width(content_left, content_right)
	for l in SeasonState.LEAGUE_COUNT:
		var r := ladder_row_rect(l, content_left, content_right)
		if l == mine:
			draw_rect(r, Color(Palette.FLAG_ACCENTS[clampi(ta, 0, Palette.FLAG_ACCENTS.size() - 1)], 0.6))
		PixelIcons.draw_league_badge(self, r.position, l)
		var x := r.position.x + PixelIcons.LEAGUE_BADGE_SIZE.x + BADGE_GAP
		PixelFont.draw_text(self, Vector2(x, r.position.y), SeasonLadder.league_name(l),
				Palette.INK if l == mine else Palette.THATCH[2])
		PixelFont.draw_text(self, Vector2(x + ladder_name_width(), r.position.y),
				PixelFont._fit(SeasonLadder.row_text(season, l), text_w), Palette.INK)
