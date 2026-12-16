class_name MailPanel
extends Node2D
## Poczta władcy (#411, ADR 0025) z panelu władcy, na przyciemnionym zamku. Lista: jeden wiersz na wiadomość
## (tytuł i stan: „Nowa”, „Nagroda”, „Odebrane”), przewijana przeciągnięciem po całym wierszu. Dotknięcie otwiera
## wiadomość: tytuł, treść, nagroda z ikonami surowców, czas do wygaśnięcia i Odbierz. Otwarcie oznacza wiadomość
## jako przeczytaną (serwer), a nagrodę daje dopiero serwer (`mail_claim`). Poczta działa tylko online.
## List „Draft władców” (#871) ma, dopóki draft trwa, przycisk Kolejność, który otwiera okno kolejności w drafcie.

signal closed
signal claim_requested(message_id: int)
signal read_requested(message_id: int)
## Dotknięto Kolejność na liście „Draft władców” (#871).
signal draft_requested

enum Target { NONE = -1, CLOSE = 100, BACK = 101, CLAIM = 102, DRAFT = 103, ROW = 1000 }

const TITLE := "Poczta"
const CLOSE_LABEL := "Zamknij"
const BACK_LABEL := "Wróć"
const CLAIM_LABEL := "Odbierz"
const CLAIMED_LABEL := "Odebrane"
const DRAFT_LABEL := "Kolejność"
const LOADING := "Wczytywanie poczty..."
const EMPTY := "Brak wiadomości"
const NEW_TAG := "Nowa"
const REWARD_TAG := "Nagroda"
const EXPIRES := "Wygasa za %s"
const REWARD_PREFIX := "Nagroda: "
const LIST_TOP := 18
const ROW_W := 248.0
## Wiersz 13 px i przerwa 2 px: cel dotyku ponad 12×12 z CLAUDE.md.
const ROW_H := 13
const ROW_GAP := 2
const BUTTON_SIZE := Vector2(76, 14)
const BODY_LINES := 9
## Przeciągnięcie o tyle pikseli przewija o jeden wiersz.
const DRAG_STEP := 15

var economy: Economy
var messages: Array[MailNet.Message] = []
var loading := false
var offline := false
## Otwarta wiadomość (0: lista).
var open_id := 0
## Wiadomość, której odbiór czeka na serwer (0: żadna).
var pending_claim := 0
## Linia nad przyciskami: wynik ostatniego odbioru albo błąd.
var status := ""
## Draft władców trwa (#871): list „Draft władców” ma przycisk Kolejność.
var draft_open := false
## Pierwszy widoczny wiersz listy.
var first := 0
var _pressed: int = Target.NONE
var _drag := 0.0
var _dragged := false


func open(castle_economy: Economy) -> void:
	economy = castle_economy
	loading = true
	offline = false
	open_id = 0
	pending_claim = 0
	status = ""
	first = 0
	visible = true
	_pressed = Target.NONE
	queue_redraw()


func close() -> void:
	visible = false
	closed.emit()


## Skrzynka z serwera (`mail_loaded`); `ok` = false: brak połączenia. Otwarta wiadomość zostaje, jeśli wciąż jest.
func set_messages(loaded: Array[MailNet.Message], ok: bool) -> void:
	loading = false
	offline = not ok
	if ok:
		messages = loaded
	if open_id != 0 and MailNet.find(messages, open_id) == null:
		open_id = 0
	first = clampi(first, 0, max_first(messages.size(), _view().y))
	queue_redraw()


func show_offline() -> void:
	loading = false
	offline = true
	pending_claim = 0
	queue_redraw()


## Otwiera wiadomość; nieprzeczytana idzie na serwer jako przeczytana.
func open_message(message_id: int) -> void:
	var m := MailNet.find(messages, message_id)
	if m == null:
		return
	open_id = message_id
	status = ""
	if not m.read:
		m.read = true
		read_requested.emit(m.id)
	queue_redraw()


## Serwer przyjął odbiór: wiadomość jest odebrana.
func claim_done(claim: Dictionary) -> void:
	pending_claim = 0
	var m := MailNet.find(messages, int(claim.get("message_id", 0)))
	if m != null:
		m.claimed = true
	var reward: Array[int] = []
	reward.assign(claim.get("reward", []) as Array)
	status = Lang.t("Odebrano: %s") % MailNet.reward_text(reward)
	queue_redraw()


## Serwer odrzucił odbiór (kod z `mail_claim`). Już odebrana nagroda zostaje oznaczona jako odebrana.
func claim_failed(error: String) -> void:
	var m := MailNet.find(messages, pending_claim)
	if m != null and error == "already_claimed":
		m.claimed = true
	pending_claim = 0
	if error == SupabaseClient.NETWORK_ERROR:
		offline = true
	status = MailNet.error_text(error)
	queue_redraw()


## Czy w skrzynce jest coś nowego (zwój przy portrecie i na przycisku Poczta).
func has_news() -> bool:
	return MailNet.has_news(messages)


## Stan wiersza listy: „Nagroda” (do odebrania), „Odebrane”, „Nowa” albo nic.
static func row_tag(m: MailNet.Message) -> String:
	if m.has_reward():
		return Lang.t(CLAIMED_LABEL) if m.claimed else Lang.t(REWARD_TAG)
	return "" if m.read else Lang.t(NEW_TAG)


## Napis przycisku odbioru; pusty, gdy wiadomość nie ma nagrody.
static func claim_label(m: MailNet.Message, pending: int) -> String:
	if not m.has_reward():
		return ""
	if m.claimed:
		return Lang.t(CLAIMED_LABEL)
	return "..." if pending == m.id else Lang.t(CLAIM_LABEL)


# --- Układ --------------------------------------------------------------------------------------

static func buttons_y(view: Vector2) -> float:
	return Hud.backdrop_rect(view).end.y - BUTTON_SIZE.y - 2


## Zamknij na liście, Wróć w wiadomości: zawsze na środku dołu (lewy, gdy obok jest Odbierz).
static func close_rect(view: Vector2, with_claim: bool) -> Rect2:
	var x := floorf(view.x / 2.0) - (BUTTON_SIZE.x + 2 if with_claim else floorf(BUTTON_SIZE.x / 2.0))
	return Rect2(Vector2(x, buttons_y(view)), BUTTON_SIZE)


static func claim_rect(view: Vector2) -> Rect2:
	return Rect2(Vector2(floorf(view.x / 2.0) + 2, buttons_y(view)), BUTTON_SIZE)


static func list_bottom(view: Vector2) -> float:
	return buttons_y(view) - 10


static func row_rect(view: Vector2, row: int) -> Rect2:
	return Rect2(Vector2(floorf((view.x - ROW_W) / 2.0), LIST_TOP + row * (ROW_H + ROW_GAP)), Vector2(ROW_W, ROW_H))


## Ile wierszy mieści się naraz (co najmniej 1).
static func visible_rows(view_h: float) -> int:
	var v := Vector2(320, view_h)
	return maxi(1, int((list_bottom(v) - LIST_TOP + ROW_GAP) / (ROW_H + ROW_GAP)))


static func max_first(count: int, view_h: float) -> int:
	return maxi(0, count - visible_rows(view_h))


func _opened() -> MailNet.Message:
	return MailNet.find(messages, open_id) if open_id != 0 else null


## Czy otwarta wiadomość `m` ma drugi przycisk: Odbierz (nagroda) albo Kolejność (draft władców).
func has_second(m: MailNet.Message) -> bool:
	return m.has_reward() or has_draft_button(m)


func has_draft_button(m: MailNet.Message) -> bool:
	return draft_open and RulerNet.is_draft_letter(m)


func target_at(p: Vector2, view: Vector2) -> int:
	var m := _opened()
	if m != null:
		if close_rect(view, has_second(m)).has_point(p):
			return Target.BACK
		if m.has_reward() and claim_rect(view).has_point(p):
			return Target.CLAIM
		if has_draft_button(m) and claim_rect(view).has_point(p):
			return Target.DRAFT
		return Target.NONE
	if close_rect(view, false).has_point(p):
		return Target.CLOSE
	if loading or offline:
		return Target.NONE
	for row in visible_rows(view.y):
		var i := first + row
		if i >= messages.size():
			break
		if row_rect(view, row).has_point(p):
			return Target.ROW + i
	return Target.NONE


func activate(t: int) -> void:
	match t:
		Target.CLOSE:
			close()
		Target.BACK:
			open_id = 0
			status = ""
			queue_redraw()
		Target.CLAIM:
			_claim()
		Target.DRAFT:
			visible = false
			draft_requested.emit()
		_:
			if t >= Target.ROW and t - Target.ROW < messages.size():
				open_message(messages[t - Target.ROW].id)


func _claim() -> void:
	var m := _opened()
	if m == null or not m.has_reward() or m.claimed or pending_claim != 0:
		return
	if economy != null and not MailNet.fits_storage(m.reward, economy.amounts, economy.capacities):
		status = Lang.t(MailNet.STORAGE_FULL)
		queue_redraw()
		return
	pending_claim = m.id
	status = ""
	queue_redraw()
	claim_requested.emit(m.id)


func scroll(steps: int) -> void:
	first = clampi(first + steps, 0, max_first(messages.size(), _view().y))
	queue_redraw()


# --- Dotyk -------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not visible:
		return
	var drag := event as InputEventScreenDrag
	if drag != null:
		get_viewport().set_input_as_handled()
		if open_id != 0:
			return
		_drag += drag.relative.y
		while absf(_drag) >= DRAG_STEP:
			# palec w górę (ujemny ruch) pokazuje dalsze wiadomości
			scroll(1 if _drag < 0.0 else -1)
			_drag += DRAG_STEP if _drag < 0.0 else -DRAG_STEP
			_dragged = true
			_pressed = Target.NONE
		return
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	get_viewport().set_input_as_handled()
	var t := target_at(touch.position, _view())
	if touch.pressed:
		_pressed = t
		_drag = 0.0
		_dragged = false
		queue_redraw()
		return
	var was := _pressed
	_pressed = Target.NONE
	queue_redraw()
	if not _dragged and was != Target.NONE and t == was:
		SoundFx.click()
		activate(was)


# --- Rysowanie ---------------------------------------------------------------------------------

func _draw() -> void:
	var view := _view()
	PixelUi.screen_backdrop(self, Hud.backdrop_rect(view))
	var m := _opened()
	if m != null:
		_draw_message(view, m)
		return
	PixelFont.draw_centered(self, Rect2(0, 5, view.x, 10), Lang.t(TITLE).to_upper(), Palette.THATCH[2])
	draw_rect(Rect2(floorf(view.x / 2.0) - 20, 15, 40, 1), Palette.WOOD[2])
	var list := Rect2(0, LIST_TOP, view.x, list_bottom(view) - LIST_TOP)
	if offline:
		PixelFont.draw_centered(self, list, Lang.t(MailNet.NO_CONNECTION), Palette.ACCENT)
	elif loading:
		PixelFont.draw_centered(self, list, Lang.t(LOADING), Palette.INK)
	elif messages.is_empty():
		PixelFont.draw_centered(self, list, Lang.t(EMPTY), Palette.INK)
	else:
		_draw_rows(view)
	Hud.paint_button(self, close_rect(view, false), Lang.t(CLOSE_LABEL), _pressed == Target.CLOSE, false)


func _draw_rows(view: Vector2) -> void:
	var shown := visible_rows(view.y)
	for row in shown:
		var i := first + row
		if i >= messages.size():
			break
		var msg := messages[i]
		var r := row_rect(view, row)
		draw_rect(r, Palette.WOOD[2] if _pressed == Target.ROW + i else Color(Palette.WOOD[0], 0.9))
		var tag := row_tag(msg)
		var tag_w := PixelFont.text_width(tag)
		if msg.is_news():
			PixelIcons.draw_scroll(self, r.position + Vector2(3, 4))
		PixelFont.draw_text(self, r.position + Vector2(11, 3), PixelFont._fit(msg.title, int(r.size.x) - tag_w - 18),
				Palette.INK if msg.is_news() else Palette.WOOD[3])
		if not tag.is_empty():
			var col := Palette.THATCH[2] if tag == REWARD_TAG or tag == NEW_TAG else Palette.WOOD[3]
			PixelFont.draw_right(self, r.end.x - 3, r.position.y + 3, tag, col)
	if first > 0:
		_arrow(Vector2(row_rect(view, 0).end.x - 5, 8), true)
	if first < max_first(messages.size(), view.y):
		_arrow(Vector2(row_rect(view, 0).end.x - 5, list_bottom(view) + 2), false)


func _draw_message(view: Vector2, m: MailNet.Message) -> void:
	var left := floorf((view.x - ROW_W) / 2.0)
	var w := int(ROW_W)
	PixelFont.draw_centered(self, Rect2(0, 5, view.x, 10), PixelFont._fit(m.title, w).to_upper(), Palette.THATCH[2])
	draw_rect(Rect2(floorf(view.x / 2.0) - 20, 15, 40, 1), Palette.WOOD[2])
	var y := LIST_TOP
	for line in PixelFont.wrap(m.body, w, BODY_LINES):
		PixelFont.draw_text(self, Vector2(left, y), line, Palette.INK)
		y += PixelFont.LINE + 1
	var info := buttons_y(view) - 20
	if m.has_reward():
		PixelFont.draw_text(self, Vector2(left, info), PixelFont._fit(Lang.t(REWARD_PREFIX) + MailNet.reward_text(m.reward), w),
				Palette.THATCH[2])
	if m.left_ms > 0 and not m.claimed:
		PixelFont.draw_right(self, left + w, info, Lang.t(EXPIRES) % ShopNet.countdown(m.left_ms), Palette.WOOD[3])
	if not status.is_empty():
		var col := Palette.VALID if status.begins_with(Lang.t("Odebrano:")) else Palette.ACCENT
		PixelFont.draw_centered(self, Rect2(0, info + 9, view.x, 10), PixelFont._fit(status, w), col)
	Hud.paint_button(self, close_rect(view, has_second(m)), Lang.t(BACK_LABEL), _pressed == Target.BACK, false)
	if has_draft_button(m):
		Hud.paint_button(self, claim_rect(view), Lang.t(DRAFT_LABEL), _pressed == Target.DRAFT, false)
	if m.has_reward():
		Hud.paint_button(self, claim_rect(view), claim_label(m, pending_claim), _pressed == Target.CLAIM,
				m.claimed or pending_claim != 0)


## Trójkąt 5×3 px w górę albo w dół (więcej wiadomości nad albo pod listą).
func _arrow(at: Vector2, up: bool) -> void:
	for i in 3:
		var yy := at.y + (2 - i if up else i)
		draw_rect(Rect2(at.x + i, yy, 5 - 2 * i, 1), Palette.INK)


func _view() -> Vector2:
	return get_viewport_rect().size if is_inside_tree() else Vector2(320, 180)
