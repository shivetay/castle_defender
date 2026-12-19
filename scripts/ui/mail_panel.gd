class_name MailPanel
extends Node2D
## Poczta władcy (#411, ADR 0025) z panelu władcy: okienko w ramce epoki (#673) na przyciemnionym zamku, ze wstęgą
## „Poczta” i listem z pieczęcią. Lista: jeden wiersz w ramce na wiadomość; nowa jasna z czerwoną kropką, z nagrodą
## do odebrania jasna z monetą i „Nagroda”, przeczytana ciemna, a odebrana ciemna z zielonym ptaszkiem. Lista
## przewija się przeciągnięciem albo strzałkami z paskiem. Dotknięcie otwiera wiadomość w tym samym okienku: tytuł
## na wstędze, treść, pod listwą nagroda z ikonami surowców i czas do wygaśnięcia, Odbierz w kolorze proporców.
## Zamknij to krzyżyk w prawym górnym rogu, Wróć strzała w lewym. Otwarcie oznacza wiadomość jako przeczytaną
## (serwer), a nagrodę daje dopiero serwer (`mail_claim`). Poczta działa tylko online.
## List „Draft władców” (#871) ma, dopóki draft trwa, na miejscu Odbierz przycisk Kolejność, który otwiera okno
## kolejności w drafcie.
@warning_ignore_start("integer_division")

signal closed
signal claim_requested(message_id: int)
signal read_requested(message_id: int)
## Dotknięto Kolejność na liście „Draft władców” (#871).
signal draft_requested

enum Target { NONE = -1, CLOSE = 100, BACK = 101, CLAIM = 102, DRAFT = 103, UP = 104, DOWN = 105, ROW = 1000 }

const TITLE := "Poczta"
const CLAIM_LABEL := "Odbierz"
const CLAIMED_LABEL := "Odebrane"
const DRAFT_LABEL := "Kolejność"
const LOADING := "Wczytywanie poczty..."
const EMPTY := "Brak wiadomości"
const NEW_TAG := "Nowa"
const REWARD_TAG := "Nagroda"
const EXPIRES := PixelFont.TIME_MARK + "%s"
const REWARD_PREFIX := "Nagroda: "
## Okienko: szerokość jak okienka informacji, od BOX_TOP (wstęga wystaje nad nie) do dolnego paska.
const WIDTH := InfoPopup.WIDTH
const BOX_TOP := 9
const BOX_BOTTOM_GAP := 2
## Przyciski w rogach 16×16 (jak Ustawienia).
const CORNER_SIZE := Vector2(16, 16)
const CORNER_INSET := 2
## Treść od brzegu okienka.
const PAD := PixelUi.PANEL_BORDER + 3
## Lista pod rogami.
const LIST_TOP := BOX_TOP + PixelUi.PANEL_BORDER + CORNER_INSET + 16 + 4
## Wiersz 13 px i przerwa 2 px: cel dotyku ponad 12×12 z CLAUDE.md.
const ROW_H := 13
const ROW_GAP := 2
const ARROW := 12
const SCROLLBAR_W := 2
const BUTTON_SIZE := Vector2(76, 16)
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

## Okienko Poczty na środku w poziomie, nad dolnym paskiem.
static func box_rect(view: Vector2) -> Rect2:
	var bottom := Hud.backdrop_rect(view).end.y - BOX_BOTTOM_GAP
	return Rect2(Vector2(floorf((view.x - WIDTH) / 2.0), BOX_TOP), Vector2(WIDTH, bottom - BOX_TOP))


static func _corner(view: Vector2, right: bool) -> Rect2:
	var inner := box_rect(view).grow(-PixelUi.PANEL_BORDER - CORNER_INSET)
	return Rect2(Vector2(inner.end.x - CORNER_SIZE.x if right else inner.position.x, inner.position.y), CORNER_SIZE)


## Zamknij: krzyżyk w prawym górnym rogu (na liście i w wiadomości).
static func close_rect(view: Vector2) -> Rect2:
	return _corner(view, true)


## Wróć z wiadomości do listy: strzała w lewym górnym rogu.
static func back_rect(view: Vector2) -> Rect2:
	return _corner(view, false)


## Odbierz na środku dołu okienka.
static func claim_rect(view: Vector2) -> Rect2:
	var box := box_rect(view)
	return Rect2(Vector2(floorf(box.get_center().x - BUTTON_SIZE.x / 2.0),
			box.end.y - PixelUi.PANEL_BORDER - 3 - BUTTON_SIZE.y), BUTTON_SIZE)


static func list_bottom(view: Vector2) -> float:
	return box_rect(view).end.y - PixelUi.PANEL_BORDER - 3


## Wiersz `row` listy; przy przewijanej liście (`scroll`) węższy o kolumnę strzałek.
static func row_rect(view: Vector2, row: int, scroll: bool = false) -> Rect2:
	var box := box_rect(view)
	var w := box.size.x - 2 * PAD - (ARROW + 2 if scroll else 0)
	return Rect2(Vector2(box.position.x + PAD, LIST_TOP + row * (ROW_H + ROW_GAP)), Vector2(w, ROW_H))


static func up_rect(view: Vector2) -> Rect2:
	return Rect2(Vector2(box_rect(view).end.x - PAD - ARROW, LIST_TOP), Vector2(ARROW, ARROW))


static func down_rect(view: Vector2) -> Rect2:
	return Rect2(Vector2(box_rect(view).end.x - PAD - ARROW, list_bottom(view) - ARROW), Vector2(ARROW, ARROW))


## Ile wierszy mieści się naraz (co najmniej 1).
static func visible_rows(view_h: float) -> int:
	var v := Vector2(320, view_h)
	return maxi(1, int((list_bottom(v) - LIST_TOP + ROW_GAP) / (ROW_H + ROW_GAP)))


static func max_first(count: int, view_h: float) -> int:
	return maxi(0, count - visible_rows(view_h))


## Linia nagrody i czasu w wiadomości (pod listwą, nad wynikiem odbioru).
static func info_y(view: Vector2) -> float:
	return claim_rect(view).position.y - 2 * (PixelFont.LINE + 3)


func _opened() -> MailNet.Message:
	return MailNet.find(messages, open_id) if open_id != 0 else null


## Czy otwarta wiadomość `m` to list draftu władców w trakcie draftu (przycisk Kolejność).
func has_draft_button(m: MailNet.Message) -> bool:
	return draft_open and RulerNet.is_draft_letter(m)


func target_at(p: Vector2, view: Vector2) -> int:
	if close_rect(view).has_point(p):
		return Target.CLOSE
	var m := _opened()
	if m != null:
		if back_rect(view).has_point(p):
			return Target.BACK
		if m.has_reward() and claim_rect(view).has_point(p):
			return Target.CLAIM
		if has_draft_button(m) and claim_rect(view).has_point(p):
			return Target.DRAFT
		return Target.NONE
	if loading or offline:
		return Target.NONE
	var scroll := messages.size() > visible_rows(view.y)
	if scroll and up_rect(view).has_point(p):
		return Target.UP
	if scroll and down_rect(view).has_point(p):
		return Target.DOWN
	for row in visible_rows(view.y):
		var i := first + row
		if i >= messages.size():
			break
		if row_rect(view, row, scroll).has_point(p):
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
		Target.UP:
			scroll(-1)
		Target.DOWN:
			scroll(1)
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
	var age := PixelUi.theme_age
	PixelUi.screen_backdrop(self, Hud.backdrop_rect(view))
	var box := box_rect(view)
	var m := _opened()
	var title := Lang.t(TITLE) if m == null else PixelFont._fit(m.title, int(box.size.x) - 2 * (PAD + int(CORNER_SIZE.x)) - 30)
	PixelUi.panel(self, box, age)
	PixelUi.ribbon(self, box, title, age, true, PixelIcons.BATTLE_LETTER)
	var close := close_rect(view)
	PixelUi.frame(self, close, age, _pressed == Target.CLOSE)
	PixelUi.close_cross(self, close)
	if m != null:
		_draw_message(view, box, m, age)
		return
	var list := Rect2(box.position.x, LIST_TOP, box.size.x, list_bottom(view) - LIST_TOP)
	if offline:
		PixelFont.draw_centered(self, list, Lang.t(MailNet.NO_CONNECTION), Palette.ACCENT)
	elif loading:
		PixelFont.draw_centered(self, list, Lang.t(LOADING), Palette.INK)
	elif messages.is_empty():
		PixelFont.draw_centered(self, list, Lang.t(EMPTY), Palette.INK)
	else:
		_draw_rows(view, age)


## Wiersz w ramce: nowa jasna z kropką, z nagrodą do odebrania jasna z monetą i „Nagroda”, przeczytana ciemna,
## odebrana ciemna z ptaszkiem.
func _draw_rows(view: Vector2, age: int) -> void:
	var shown := visible_rows(view.y)
	var scroll := messages.size() > shown
	for row in shown:
		var i := first + row
		if i >= messages.size():
			break
		var msg := messages[i]
		var r := row_rect(view, row, scroll)
		var pressed := _pressed == Target.ROW + i
		var news := msg.is_news()
		PixelUi.frame(self, r, age, pressed, not news and not pressed)
		var tag_w := 0
		var tag := row_tag(msg)
		if tag == Lang.t(REWARD_TAG):
			tag_w = PixelFont.text_width(tag) + PixelIcons.RES_SIZE + 2
			PixelFont.draw_right(self, r.end.x - 3, r.position.y + 3, tag, Palette.THATCH[2])
			PixelIcons.draw_resource(self, Vector2(r.end.x - 3 - tag_w, r.position.y + 3), EconomyConfig.Res.GOLD)
		elif tag == Lang.t(CLAIMED_LABEL):
			tag_w = 4
			PixelUi.mark(self, Vector2(r.end.x - 7, r.position.y + 5), ResearchPanel.CHECK_MARK, Palette.VALID)
		elif tag == Lang.t(NEW_TAG):
			tag_w = PixelUi.ALERT_SIZE
			PixelUi.alert_dot(self, Rect2(r.position + Vector2(0, 3), r.size - Vector2(2, 3)))
		PixelFont.draw_text(self, r.position + Vector2(4, 3), PixelFont._fit(msg.title, int(r.size.x) - tag_w - 12),
				Palette.INK if news or pressed else Palette.WOOD[3])
	if scroll:
		_draw_scroll(view, age)


## Strzałki i pasek przewijania przy prawym brzegu listy (jak Kolejka).
func _draw_scroll(view: Vector2, age: int) -> void:
	var up := up_rect(view)
	var down := down_rect(view)
	PixelUi.framed_arrow_button(self, up, Vector2i.UP, age, _pressed == Target.UP)
	PixelUi.framed_arrow_button(self, down, Vector2i.DOWN, age, _pressed == Target.DOWN)
	var x := floorf(up.get_center().x - SCROLLBAR_W / 2.0)
	var top := up.end.y + 2
	var h := down.position.y - 2 - top
	draw_rect(Rect2(x, top, SCROLLBAR_W, h), PixelUi.frame_ramp(age)[0])
	var shown := visible_rows(view.y)
	var thumb := maxi(4, int(h) * shown / messages.size())
	var y := top + (h - thumb) * first / maxi(1, max_first(messages.size(), view.y))
	draw_rect(Rect2(x, y, SCROLLBAR_W, thumb), Palette.THATCH[2])


## Otwarta wiadomość: Wróć w lewym rogu, treść, pod listwą nagroda i czas, wynik odbioru i Odbierz.
func _draw_message(view: Vector2, box: Rect2, m: MailNet.Message, age: int) -> void:
	var back := back_rect(view)
	PixelUi.frame(self, back, age, _pressed == Target.BACK)
	PixelIcons.draw_action(self, PixelUi.icon_pos(back, PixelIcons.HUD_MENU_SIZE), PixelIcons.ACTION_BACK)
	var left := box.position.x + PAD
	var w := int(box.size.x) - 2 * PAD
	var y := LIST_TOP
	for line in PixelFont.wrap(m.body, w, BODY_LINES):
		PixelFont.draw_text(self, Vector2(left, y), line, Palette.INK)
		y += PixelFont.LINE + 1
	var info := info_y(view)
	var shows_time := m.left_ms > 0 and not m.claimed
	if m.has_reward() or shows_time:
		PixelUi.divider_line(self, left, left + w, info - 5)
	if m.has_reward():
		PixelFont.draw_text(self, Vector2(left, info), PixelFont._fit(Lang.t(REWARD_PREFIX) + MailNet.reward_text(m.reward), w - 40),
				Palette.THATCH[2])
	if shows_time:
		PixelFont.draw_right(self, left + w, info, EXPIRES % ShopNet.countdown(m.left_ms), Palette.WOOD[3])
	if not status.is_empty():
		var col := Palette.VALID if status.begins_with(Lang.t("Odebrano:")) else Palette.ACCENT
		PixelFont.draw_centered(self, Rect2(box.position.x, info + PixelFont.LINE + 3, box.size.x, PixelFont.LINE),
				PixelFont._fit(status, w), col)
	if has_draft_button(m):
		PixelUi.accent_button(self, claim_rect(view), Lang.t(DRAFT_LABEL), age, _pressed == Target.DRAFT)
	if m.has_reward():
		var claim := claim_rect(view)
		if m.claimed or pending_claim != 0:
			PixelUi.framed_button(self, claim, claim_label(m, pending_claim), age, false, true)
		else:
			PixelUi.accent_button(self, claim, claim_label(m, pending_claim), age, _pressed == Target.CLAIM)


func _view() -> Vector2:
	return get_viewport_rect().size if is_inside_tree() else Vector2(320, 180)
