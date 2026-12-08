class_name LoginRewardPanel
extends Node2D
## Okno „Dar władcy” (#49, ADR 0119): nagroda za codzienne logowanie przez 7 dni. Pasek 7 dni serii, a pod nim koło
## jarmarczne (dzień z 2..8 polami) z listą pól albo paczka dnia (jedno pole). Koło rysuje się w kodzie z kolorów
## Palette, bez obrotu: animacja przesuwa podświetlenie pól i zwalnia, aż stanie na polu z serwera. Przycisk „Zakręć”
## (koło) albo „Odbierz” (paczka) wysyła odbiór; losuje serwer, okno tylko pokazuje wynik. Pod polami ostrzeżenie
## o serii, raz „Seria przerwana” i uprzedzenie o pełnym magazynie przed odbiorem. Łapie wszystkie dotknięcia.

signal claim_requested
signal closed

const TITLE := "Dar władcy"
const SPIN_LABEL := "Zakręć"
const TAKE_LABEL := "Odbierz"
const TAKEN_LABEL := "Odebrane"
const CLOSE_LABEL := "Zamknij"
const BUSY := "..."
const WARNING := "Odbierz codziennie, inaczej wracasz do dnia 1"
const BROKEN := "Seria przerwana, zaczynasz od dnia 1"
const OVERFLOW := "Pełny magazyn lub zbrojownia: nadmiar przepadnie"
const SPINNING := "Koło się kręci..."
const WON := "Wygrana: %s"
const TODAY := "Dziś: %s"
const NEXT := "Następny dar za %s"
const PENDING := "Przyspieszenie budowy -%d%% czeka na budowę"
const DAY_PREFIX := "Dzień %d"
const LOADING := "Wczytuję dar"
const OFFLINE := "Dar władcy wymaga połączenia"

const WIDTH := 272
const PANEL_TOP := Hud.BAR_H + 15
const LINE_H := PixelFont.LINE + 1
## Pasek dni: 7 kratek 30×12 co 4 px.
const DAY_SIZE := Vector2(30, 12)
const DAY_GAP := 4
## Koło: średnica (nieparzysta, środek w pikselu) i odstęp listy pól od koła.
const WHEEL_SIZE := 53
const LIST_GAP := 6
const MAIN_W := 56
const BUTTON_GAP := 3
## Animacja: czas zakręcenia i pełne okrążenia przed polem z serwera.
const SPIN_MS := 2400
const SPIN_LOOPS := 2
## Przezroczystość podświetlenia pola koła (INK na polu).
const LIT_ALPHA := 0.55

var status: LoginRewardNet.Status = null
## Wynik odbioru z serwera (koło staje na jego polu).
var result: LoginRewardNet.Result = null
## Odbiór czeka na serwer.
var busy := false
## Telefon jest połączony (bez sieci okno tylko mówi, że dar wymaga połączenia).
var online := true
## Nagroda któregoś pola może się nie zmieścić w magazynie albo zbrojowni (main liczy przy otwarciu).
var overflow := false
## Komunikat błędu odbioru.
var error := ""

var _spin_start_ms := -1
var _pressed := -1

enum Btn { MAIN, CLOSE }

static var _wheel_cache := {}


func open(state: LoginRewardNet.Status, is_online: bool, will_overflow: bool) -> void:
	status = state
	online = is_online
	overflow = will_overflow
	result = null
	busy = false
	error = ""
	_spin_start_ms = -1
	_pressed = -1
	visible = true
	queue_redraw()


## Nowy stan z serwera (odświeżenie przy otwartym oknie); wynik w trakcie animacji zostaje.
func set_status(state: LoginRewardNet.Status) -> void:
	if state == null:
		return
	status = state
	queue_redraw()


## Odpowiedź serwera na odbiór: koło rusza do pola z wyniku albo błąd zostaje w oknie.
func claim_done(r: LoginRewardNet.Result, err: String) -> void:
	busy = false
	error = "" if err.is_empty() else LoginRewardNet.error_text(err)
	if r != null and err.is_empty():
		result = r
		_spin_start_ms = Time.get_ticks_msec()
		if status != null:
			status.claimed = true
			status.broken = false
			status.result = r
	queue_redraw()


func close() -> void:
	visible = false
	closed.emit()


## Czy koło się jeszcze kręci w chwili `ticks`.
func spinning(ticks: int) -> bool:
	return _spin_start_ms >= 0 and status != null and status.is_wheel() and ticks - _spin_start_ms < SPIN_MS


## Pole podświetlone na kole: w trakcie animacji przesuwa się, po niej to wynik dzisiejszego odbioru.
func lit_slot(ticks: int) -> int:
	if status == null or status.result == null:
		return -1
	if spinning(ticks):
		return spin_index(ticks - _spin_start_ms, status.result.slot, status.fields.size())
	return status.result.slot


func main_label() -> String:
	if busy:
		return BUSY
	if status != null and not status.can_claim():
		return Lang.t(TAKEN_LABEL)
	return Lang.t(SPIN_LABEL) if status != null and status.is_wheel() else Lang.t(TAKE_LABEL)


func main_enabled() -> bool:
	return online and status != null and status.can_claim() and not busy


# --- Animacja i teksty (bez stanu, testy) -------------------------------------------------------

## Pole podświetlone po `elapsed_ms` animacji, która po SPIN_LOOPS okrążeniach staje na polu `target` z `count`:
## krok za krokiem, coraz wolniej (wygaszanie kwadratowe), na końcu dokładnie `target`.
static func spin_index(elapsed_ms: int, target: int, count: int) -> int:
	if count <= 1:
		return 0
	var steps := SPIN_LOOPS * count + target
	if elapsed_ms >= SPIN_MS:
		return target
	var p := clampf(float(elapsed_ms) / SPIN_MS, 0.0, 1.0)
	var at := int(floor(steps * (1.0 - (1.0 - p) * (1.0 - p))))
	return mini(at, steps) % count


## Dwie linie pod polami: [tekst, kolor]. Pierwsza: kręcenie, wynik albo dzisiejszy dar, raz przerwana seria,
## inaczej ostrzeżenie o serii. Druga: błąd, pełny magazyn przed odbiorem, czekające przyspieszenie albo czas do
## następnego daru.
static func info_lines(s: LoginRewardNet.Status, spinning_now: bool, fresh: bool, will_overflow: bool, err: String,
		ticks: int) -> Array:
	var out: Array = []
	if s == null:
		return out
	if spinning_now:
		out.append([Lang.t(SPINNING), Palette.THATCH[2]])
	elif s.result != null:
		out.append([Lang.t(WON if fresh else TODAY) % LoginRewardNet.result_text(s.result), Palette.THATCH[2]])
	elif s.broken:
		out.append([Lang.t(BROKEN), Palette.ACCENT])
	else:
		out.append([Lang.t(WARNING), Palette.WOOD[3]])
	if not err.is_empty():
		out.append([err, Palette.ACCENT])
	elif s.can_claim() and will_overflow:
		out.append([Lang.t(OVERFLOW), Palette.THATCH[2]])
	elif s.build_pending > 0 and not spinning_now:
		out.append([Lang.t(PENDING) % s.build_pending, Palette.WOOD[3]])
	elif not s.can_claim() and s.next_ms(ticks) >= 0 and not spinning_now:
		out.append([Lang.t(NEXT) % Hud.format_time(s.next_ms(ticks)), Palette.WOOD[3]])
	return out


# --- Układ (bez stanu, testy) ------------------------------------------------------------------

static func box_rect(view: Vector2) -> Rect2:
	return Rect2(floorf((view.x - WIDTH) / 2), PANEL_TOP, WIDTH, Hud.row_y(view) - 3 - PANEL_TOP)


static func content_left(view: Vector2) -> float:
	return box_rect(view).position.x + PixelUi.PANEL_BORDER + PixelUi.PANEL_PAD


static func text_width() -> int:
	return WIDTH - 2 * (PixelUi.PANEL_BORDER + PixelUi.PANEL_PAD)


static func first_line_y() -> float:
	return PANEL_TOP + PixelUi.RIBBON_H - PixelUi.RIBBON_RISE + 3


## Kratka dnia `i` (0 = dzień 1) na pasku serii, wyśrodkowanym w panelu.
static func day_rect(view: Vector2, i: int) -> Rect2:
	var w := LoginRewardNet.DAYS * DAY_SIZE.x + (LoginRewardNet.DAYS - 1) * DAY_GAP
	var x := floorf((view.x - w) / 2) + i * (DAY_SIZE.x + DAY_GAP)
	return Rect2(Vector2(x, first_line_y()), DAY_SIZE)


static func wheel_rect(view: Vector2) -> Rect2:
	return Rect2(content_left(view), day_rect(view, 0).end.y + 3, WHEEL_SIZE, WHEEL_SIZE)


## Wiersz `i` listy pól obok koła (przy paczce dnia lista zaczyna się od lewej granicy treści).
static func row_rect(view: Vector2, i: int, wheel: bool) -> Rect2:
	var wr := wheel_rect(view)
	var left := wr.end.x + LIST_GAP if wheel else content_left(view)
	var right := content_left(view) + text_width()
	return Rect2(left, wr.position.y + i * LINE_H, right - left, LINE_H)


## Pierwsza linia informacji pod polami (miejsce na 8 wierszy listy).
static func info_y(view: Vector2) -> float:
	return row_rect(view, LoginRewardNet.MAX_FIELDS, true).position.y + 1


## Przyciski „Zakręć” i „Zamknij” na środku rzędu pod panelem, z dala od krawędzi ekranu.
static func button_rect(view: Vector2, b: int) -> Rect2:
	var w := MAIN_W + BUTTON_GAP + Hud.BUTTON_SIZE.x
	var x := floorf((view.x - w) / 2)
	if b == Btn.MAIN:
		return Rect2(x, Hud.row_y(view), MAIN_W, Hud.BUTTON_SIZE.y)
	return Rect2(x + MAIN_W + BUTTON_GAP, Hud.row_y(view), Hud.BUTTON_SIZE.x, Hud.BUTTON_SIZE.y)


static func button_at(view: Vector2, p: Vector2) -> int:
	for b: int in [Btn.MAIN, Btn.CLOSE]:
		if button_rect(view, b).has_point(p):
			return b
	return -1


# --- Koło (tekstura raz na liczbę pól) ---------------------------------------------------------

## Pole koła z `count` pod pikselem (`dx`, `dy`) od środka: od góry zgodnie z ruchem wskazówek zegara.
static func sector_of(dx: float, dy: float, count: int) -> int:
	var angle := atan2(dx, -dy)
	if angle < 0.0:
		angle += TAU
	return mini(int(angle / (TAU / count)), count - 1)


## Obraz koła z `count` polami: na przemian czerwień i słoma z obręczą, szprychami i piastą z drewna. `lit` >= 0:
## tylko to pole w kolorze podświetlenia (nakładka), reszta przezroczysta.
static func wheel_image(count: int, lit: int = -1) -> Image:
	var img := Image.create(WHEEL_SIZE, WHEEL_SIZE, false, Image.FORMAT_RGBA8)
	var c := (WHEEL_SIZE - 1) / 2.0
	var r := c + 0.5
	for y in WHEEL_SIZE:
		for x in WHEEL_SIZE:
			var dx := x - c
			var dy := y - c
			var d := sqrt(dx * dx + dy * dy)
			if d > r:
				continue
			var sector := sector_of(dx, dy, count)
			var edge := d > r - 2.0
			var hub := d < 4.0
			# szprycha: piksel blisko granicy pól (łuk do granicy krótszy niż 0,6 px)
			var angle := atan2(dx, -dy)
			if angle < 0.0:
				angle += TAU
			var off := fmod(angle, TAU / count)
			var spoke := not hub and not edge and minf(off, TAU / count - off) * d < 0.6
			if lit >= 0:
				if sector == lit and not edge and not hub and not spoke:
					img.set_pixel(x, y, Color(Palette.INK, LIT_ALPHA))
				continue
			var col: Color = Palette.ROOF_TILE_RED[1] if sector % 2 == 0 else Palette.THATCH[1]
			if edge or spoke:
				col = Palette.WOOD[0]
			elif hub:
				col = Palette.WOOD[2] if d < 2.0 else Palette.WOOD[1]
			img.set_pixel(x, y, col)
	return img


static func wheel_texture(count: int, lit: int = -1) -> ImageTexture:
	var key := Vector2i(count, lit)
	if not _wheel_cache.has(key):
		_wheel_cache[key] = ImageTexture.create_from_image(wheel_image(count, lit))
	return _wheel_cache[key] as ImageTexture


## Środek numeru pola `i` na kole (na 0,62 promienia, w połowie kąta pola).
static func number_pos(wheel: Rect2, i: int, count: int) -> Vector2:
	var angle := (i + 0.5) * TAU / count
	var c := wheel.position + Vector2((WHEEL_SIZE - 1) / 2.0, (WHEEL_SIZE - 1) / 2.0)
	return (c + Vector2(sin(angle), -cos(angle)) * WHEEL_SIZE * 0.31).floor()


# --- Dotyk -------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not visible:
		return
	get_viewport().set_input_as_handled()
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	var view := get_viewport_rect().size
	var hit := button_at(view, touch.position)
	if touch.pressed:
		_pressed = hit
		queue_redraw()
		return
	var was := _pressed
	_pressed = -1
	queue_redraw()
	if was < 0 or was != hit:
		return
	if hit == Btn.CLOSE:
		SoundFx.click()
		close()
	elif hit == Btn.MAIN and main_enabled():
		SoundFx.click()
		busy = true
		error = ""
		claim_requested.emit()


func _process(_delta: float) -> void:
	if visible and _spin_start_ms >= 0 and Time.get_ticks_msec() - _spin_start_ms <= SPIN_MS + 100:
		queue_redraw()


# --- Rysowanie ---------------------------------------------------------------------------------

func _draw() -> void:
	var view := get_viewport_rect().size
	var ta := PixelUi.theme_age
	var ticks := Time.get_ticks_msec()
	PixelUi.screen_backdrop(self, Rect2(Vector2.ZERO, view))
	var box := box_rect(view)
	PixelUi.panel(self, box, ta)
	PixelUi.ribbon(self, box, Lang.t(TITLE), ta, true)
	if status == null:
		var text := Lang.t(LOADING) if online else Lang.t(OFFLINE)
		PixelFont.draw_centered(self, Rect2(0, first_line_y() + 2 * LINE_H, view.x, PixelFont.LINE), text, Palette.WOOD[3])
	else:
		_draw_days(view, ta)
		if status.is_wheel():
			_draw_wheel(view, ticks)
		_draw_rows(view, ticks)
		var y := info_y(view)
		for line: Array in info_lines(status, spinning(ticks), result != null, overflow, error, ticks):
			PixelFont.draw_text(self, Vector2(content_left(view), y), PixelFont._fit(line[0] as String, text_width()),
					line[1] as Color)
			y += LINE_H
	var main := button_rect(view, Btn.MAIN)
	if main_enabled():
		PixelUi.accent_button(self, main, main_label(), ta, _pressed == Btn.MAIN)
	else:
		PixelUi.framed_button(self, main, main_label(), ta, false, true)
	PixelUi.framed_button(self, button_rect(view, Btn.CLOSE), Lang.t(CLOSE_LABEL), ta, _pressed == Btn.CLOSE, false)


## Pasek 7 dni: odebrane przygaszone z numerem w kolorze „dobrze”, dzisiejszy w ramce zapalonej, przyszłe przygaszone.
func _draw_days(view: Vector2, ta: int) -> void:
	for i in LoginRewardNet.DAYS:
		var r := day_rect(view, i)
		var today := i == status.day - 1
		var done := i < status.day - 1 or (today and not status.can_claim())
		PixelUi.frame(self, r, ta, today, i > status.day - 1)
		if done:
			PixelUi.dim(self, r.grow(-1), PixelUi.DIM_TINT)
		PixelFont.draw_centered(self, r, str(i + 1), Palette.VALID if done else (Palette.INK if today else Palette.WOOD[2]))


func _draw_wheel(view: Vector2, ticks: int) -> void:
	var wr := wheel_rect(view)
	var count := status.fields.size()
	draw_texture(wheel_texture(count), wr.position)
	var lit := lit_slot(ticks)
	if lit >= 0:
		draw_texture(wheel_texture(count, lit), wr.position)
	for i in count:
		var at := number_pos(wr, i, count)
		var label := str(i + 1)
		PixelFont.draw_text(self, at - Vector2(floorf(PixelFont.text_width(label) / 2.0), 4), label, Palette.INK, true)


## Lista pól (przy kole z numerami jak na kole); pole pod podświetleniem jaśniej.
func _draw_rows(view: Vector2, ticks: int) -> void:
	var wheel := status.is_wheel()
	var lit := lit_slot(ticks)
	for i in status.fields.size():
		var r := row_rect(view, i, wheel)
		if i == lit:
			PixelUi.dim(self, r, PixelUi.DIM_TINT)
		var text := LoginRewardNet.field_text(status.fields[i])
		if wheel:
			text = "%d. %s" % [i + 1, text]
		else:
			text = Lang.t(DAY_PREFIX) % status.day + ": " + text
		PixelFont.draw_text(self, r.position + Vector2(1, 0), PixelFont._fit(text, int(r.size.x) - 2),
				Palette.INK if i == lit or lit < 0 else Palette.WOOD[3])
