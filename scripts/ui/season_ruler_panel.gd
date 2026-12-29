class_name SeasonRulerPanel
extends Node2D
## Władcy sezonowi (#871, ADR 0112) na przyciemnionym zamku, jak Poczta. Dwa tryby:
## - Wybór władcy na sezon (z panelu władcy, gdy serwer nie ma jeszcze wyboru, a gracz ma odblokowanych): rząd
##   portretów (Kasztelan i odblokowani przed startem sezonu), nazwa i perk zaznaczonego, Wróć i Wybierz.
##   Wybór jest ostateczny do końca sezonu; zapisuje go serwer.
## - Kolejność w drafcie top 4 (z listu „Draft władców” / „Draft generałów” albo z panelu władcy, dopóki draft trwa):
##   wiersze z portretem, nazwą i perkiem, bez posiadanych wariantów (władców albo unikalnych generałów, #826);
##   ▲ przesuwa wariant o miejsce wyżej, Zapisz wysyła kolejność.
## Rysowanie rzędu portretów (pick_rects, draw_pick) wykorzystuje też ekran „Nowy sezon”.

signal closed
signal choose_requested(ruler: String)
signal prefs_requested(order: Array[String])

enum Mode { CHOOSE, DRAFT }
enum Target { NONE = -1, BACK = 100, OK = 101, PICK = 1000, UP = 2000 }

const CHOOSE_TITLE := "Władca na sezon"
const CHOOSE_HINT := "Wybór zostaje do końca sezonu"
const CHOOSE_HINT_CASTLE := "Wybór zostaje do końca tego zamku"
const BACK_LABEL := "Wróć"
const CHOOSE_LABEL := "Wybierz"
const SAVE_LABEL := "Zapisz"
const BUSY_LABEL := "..."
const DRAFT_INFO := "Miejsce %d · koniec za %s"
const DRAFT_CLOSED := "Draft zamknięty"
const SAVED := "Kolejność zapisana"
## Portret w ramce: PICK_SIZE px, odstęp PICK_GAP (cel dotyku ponad 12×12).
const PICK_SIZE := Vector2(PortraitArt.SIZE + 4, PortraitArt.SIZE + 4)
const PICK_GAP := 6
## Najszerszy rząd portretów: mieści się w panelu „Nowy sezon”. Dłuższy zmniejsza odstęp, a od 10 portretów ramki
## nachodzą na siebie brzegiem (#1405).
const PICK_ROW_W := 250
const LIST_TOP := 18
const ROW_W := 248.0
const ROW_H := 24
const UP_SIZE := Vector2(14, 14)
const BUTTON_SIZE := Vector2(76, 14)

var mode: int = Mode.CHOOSE
var state: RulerNet.State = null
## Tryb wyboru: władcy do wyboru i zaznaczony.
var choices: Array[String] = []
var selected := Rulers.DEFAULT
## Tryb draftu: kolejność w oknie, miejsce i sekundy do zamknięcia (0: zamknięty).
var order: Array[String] = []
var place := 0
var seconds_left := 0
## Żądanie czeka na serwer.
var busy := false
## Linia nad przyciskami: wynik albo błąd.
var status := ""
var _pressed: int = Target.NONE


func open_choose(rulers_state: RulerNet.State) -> void:
	mode = Mode.CHOOSE
	state = rulers_state
	choices = rulers_state.choices() if rulers_state != null else [Rulers.DEFAULT] as Array[String]
	selected = Rulers.DEFAULT
	_open()


func open_draft(rulers_state: RulerNet.State, ticks_ms: int) -> void:
	mode = Mode.DRAFT
	state = rulers_state
	order = rulers_state.draft_order() if rulers_state != null else [] as Array[String]
	place = rulers_state.draft_place if rulers_state != null else 0
	seconds_left = 0
	if rulers_state != null and rulers_state.draft_open(rulers_state.server_now(ticks_ms)):
		seconds_left = rulers_state.draft_closes_at - rulers_state.server_now(ticks_ms)
	_open()


func _open() -> void:
	busy = false
	status = ""
	_pressed = Target.NONE
	visible = true
	queue_redraw()


func close() -> void:
	visible = false
	closed.emit()


## Odpowiedź serwera na wybór: sukces zamyka okno, błąd zostaje w linii stanu.
func choose_done(error: String) -> void:
	busy = false
	if error.is_empty():
		close()
		return
	status = RulerNet.error_text(error)
	queue_redraw()


## Odpowiedź serwera na kolejność.
func prefs_done(error: String) -> void:
	busy = false
	status = Lang.t(SAVED) if error.is_empty() else RulerNet.error_text(error)
	queue_redraw()


## Rodzaj nagrody w drafcie (RulerNet.KIND_*).
func draft_kind() -> String:
	return state.draft_kind if state != null else RulerNet.KIND_RULER


func draft_is_open() -> bool:
	return seconds_left > 0


## Napis przycisku OK.
func ok_label() -> String:
	if busy:
		return BUSY_LABEL
	return Lang.t(CHOOSE_LABEL) if mode == Mode.CHOOSE else Lang.t(SAVE_LABEL)


func ok_enabled() -> bool:
	if busy:
		return false
	return mode == Mode.CHOOSE or (draft_is_open() and not order.is_empty())


# --- Układ (bez stanu, testy) ------------------------------------------------------------------

## Ramki `count` portretów w rzędzie wyśrodkowanym na `center_x`, od wysokości `y`.
static func pick_rects(center_x: float, y: float, count: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var gap := PICK_GAP if count < 2 else mini(PICK_GAP, floori((PICK_ROW_W - count * PICK_SIZE.x) / (count - 1)))
	var span := count * PICK_SIZE.x + maxi(0, count - 1) * gap
	var x := floorf(center_x - span / 2.0)
	for i in count:
		out.append(Rect2(Vector2(x + i * (PICK_SIZE.x + gap), y), PICK_SIZE))
	return out


## Portret z ramkami `rects` pod punktem `p`; -1 poza nimi. Na zakładce wygrywa prawa ramka, bo leży na wierzchu.
static func pick_index(rects: Array[Rect2], p: Vector2) -> int:
	for i in range(rects.size() - 1, -1, -1):
		if rects[i].has_point(p):
			return i
	return -1


static func buttons_y(view: Vector2) -> float:
	return Hud.backdrop_rect(view).end.y - BUTTON_SIZE.y - 2


static func back_rect(view: Vector2) -> Rect2:
	return Rect2(Vector2(floorf(view.x / 2.0) - BUTTON_SIZE.x - 2, buttons_y(view)), BUTTON_SIZE)


static func ok_rect(view: Vector2) -> Rect2:
	return Rect2(Vector2(floorf(view.x / 2.0) + 2, buttons_y(view)), BUTTON_SIZE)


## Linia stanu (wynik, błąd, informacja o drafcie) nad przyciskami.
static func status_y(view: Vector2) -> float:
	return buttons_y(view) - 11


static func choose_row_y() -> float:
	return LIST_TOP + PixelFont.LINE + 4


static func row_rect(view: Vector2, row: int) -> Rect2:
	return Rect2(Vector2(floorf((view.x - ROW_W) / 2.0), LIST_TOP + row * ROW_H), Vector2(ROW_W, ROW_H - 2))


## ▲ przy prawej krawędzi wiersza `row`.
static func up_rect(view: Vector2, row: int) -> Rect2:
	var r := row_rect(view, row)
	return Rect2(Vector2(r.end.x - UP_SIZE.x - 2, r.position.y + floorf((r.size.y - UP_SIZE.y) / 2.0)), UP_SIZE)


## Szerokość tekstu w wierszu draftu (od portretu do ▲).
static func row_text_width() -> int:
	return int(ROW_W) - PortraitArt.SIZE - 6 - int(UP_SIZE.x) - 6


func target_at(p: Vector2, view: Vector2) -> int:
	if back_rect(view).has_point(p):
		return Target.BACK
	if ok_rect(view).has_point(p):
		return Target.OK
	if mode == Mode.CHOOSE:
		var pick := pick_index(pick_rects(view.x / 2.0, choose_row_y(), choices.size()), p)
		if pick >= 0:
			return Target.PICK + pick
	elif draft_is_open():
		for i in range(1, order.size()):
			if up_rect(view, i).has_point(p):
				return Target.UP + i
	return Target.NONE


func activate(t: int) -> void:
	if t == Target.BACK:
		close()
	elif t == Target.OK:
		_ok()
	elif t >= Target.UP and not busy:
		order = RulerNet.move_up(order, t - Target.UP)
		status = ""
		queue_redraw()
	elif t >= Target.PICK and t - Target.PICK < choices.size() and not busy:
		selected = choices[t - Target.PICK]
		status = ""
		queue_redraw()


func _ok() -> void:
	if not ok_enabled():
		return
	busy = true
	status = ""
	queue_redraw()
	if mode == Mode.CHOOSE:
		choose_requested.emit(selected)
	else:
		prefs_requested.emit(order.duplicate())


# --- Dotyk -------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not visible:
		return
	get_viewport().set_input_as_handled()
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	var t := target_at(touch.position, _view())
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

## Jak długo zostaje wybór władcy `id`: władca ze stylem do końca zamku (#1212, #1351), inni do końca sezonu.
static func choose_hint(id: String) -> String:
	return Lang.t(CHOOSE_HINT_CASTLE) if Rulers.is_castle_ruler(id) else Lang.t(CHOOSE_HINT)


## Rząd portretów w ramkach epoki; zaznaczony ma wciśniętą ramkę. `treasury` (może być null)
## mówi, który portret władcy ma gracz (#1352).
static func draw_pick(ci: CanvasItem, rects: Array[Rect2], ids: Array[String], chosen: String, pressed: int,
		treasury: TreasuryNet.State = null) -> void:
	var order: Array = range(mini(rects.size(), ids.size()))
	# zaznaczony na wierzchu, bo ramki długiego rzędu nachodzą na siebie
	if ids.has(chosen) and ids.find(chosen) < order.size():
		order.erase(ids.find(chosen))
		order.append(ids.find(chosen))
	for i: int in order:
		PixelUi.frame(ci, rects[i], PixelUi.theme_age, ids[i] == chosen or pressed == i)
		ci.draw_texture(PortraitArt.ruler_texture(ids[i], treasury.variant(ids[i]) if treasury != null else 0),
				rects[i].position + Vector2(2, 2))


## Nazwa i perk władcy `id` wyśrodkowane od wysokości `y`.
static func draw_ruler_info(ci: CanvasItem, view: Vector2, y: float, id: String, width: int) -> void:
	PixelFont.draw_centered(ci, Rect2(0, y, view.x, PixelFont.LINE), Rulers.ruler_name(id), Palette.THATCH[2])
	PixelFont.draw_centered(ci, Rect2(0, y + PixelFont.LINE + 1, view.x, PixelFont.LINE),
			PixelFont._fit(Rulers.perk_text(id), width), Palette.INK)


func _draw() -> void:
	var view := _view()
	PixelUi.screen_backdrop(self, Hud.backdrop_rect(view))
	var title := Lang.t(CHOOSE_TITLE) if mode == Mode.CHOOSE else RulerNet.draft_title(draft_kind())
	PixelFont.draw_centered(self, Rect2(0, 5, view.x, 10), title.to_upper(), Palette.THATCH[2])
	draw_rect(Rect2(floorf(view.x / 2.0) - 20, 15, 40, 1), Palette.WOOD[2])
	if mode == Mode.CHOOSE:
		_draw_choose(view)
	else:
		_draw_draft(view)
	if not status.is_empty():
		var col := Palette.VALID if status == Lang.t(SAVED) else Palette.ACCENT
		PixelFont.draw_centered(self, Rect2(0, status_y(view), view.x, PixelFont.LINE), status, col)
	Hud.paint_button(self, back_rect(view), Lang.t(BACK_LABEL), _pressed == Target.BACK, false)
	Hud.paint_button(self, ok_rect(view), ok_label(), _pressed == Target.OK, not ok_enabled())


func _draw_choose(view: Vector2) -> void:
	PixelFont.draw_centered(self, Rect2(0, LIST_TOP, view.x, PixelFont.LINE), Lang.t(CHOOSE_HINT), Palette.WOOD[3])
	var rects := pick_rects(view.x / 2.0, choose_row_y(), choices.size())
	draw_pick(self, rects, choices, selected, _pressed - Target.PICK if _pressed >= Target.PICK else -1)
	draw_ruler_info(self, view, choose_row_y() + PICK_SIZE.y + 6, selected, int(ROW_W))


func _draw_draft(view: Vector2) -> void:
	for i in order.size():
		var r := row_rect(view, i)
		draw_rect(r, Color(Palette.WOOD[0], 0.9))
		var id := order[i]
		draw_texture(RulerNet.variant_texture(draft_kind(), id), r.position + Vector2(1, 0))
		var x := r.position.x + PortraitArt.SIZE + 5
		PixelFont.draw_text(self, Vector2(x, r.position.y + 2),
				PixelFont._fit("%d. %s" % [i + 1, RulerNet.variant_name(draft_kind(), id)], row_text_width()),
				Palette.THATCH[2])
		PixelFont.draw_text(self, Vector2(x, r.position.y + 2 + PixelFont.LINE + 1),
				PixelFont._fit(RulerNet.variant_perk(draft_kind(), id), row_text_width()), Palette.INK)
		if i > 0 and draft_is_open():
			PixelUi.framed_arrow_button(self, up_rect(view, i), Vector2i.UP, PixelUi.theme_age, _pressed == Target.UP + i)
	if status.is_empty():
		var info := Lang.t(DRAFT_INFO) % [place, ShopNet.countdown(seconds_left * 1000)] if draft_is_open() else Lang.t(DRAFT_CLOSED)
		PixelFont.draw_centered(self, Rect2(0, status_y(view), view.x, PixelFont.LINE), info, Palette.WOOD[3])


func _view() -> Vector2:
	return get_viewport_rect().size if is_inside_tree() else Vector2(320, 180)
