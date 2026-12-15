class_name LoginRewardPanel
extends Node2D
## Okno „Dar władcy” (#49, ADR 0119): nagroda za codzienne logowanie przez 7 dni. Pasek 7 dni serii, a pod nim
## drewniane koło jarmarczne na stojaku (dzień z 2..8 polami, FairWheel) albo skrzynka z paczką dnia (jedno pole).
## Na polach koła są ikony nagród, a obok koła ikony z ilościami: przed zakręceniem wszystkie pola (z kolorem pola),
## w trakcie pole pod wskaźnikiem, po odbiorze wygrana. Koło nie obraca sprite'a: każda klatka obrotu to osobna
## tekstura z cache (FairWheel.frame_image), a animacja zwalnia i staje na polu z serwera pod wskaźnikiem.
## Przycisk „Zakręć” (koło) albo „Odbierz” (paczka) wysyła odbiór; losuje serwer. Pod spodem ostrzeżenie o serii,
## raz „Seria przerwana” i uprzedzenie o pełnym magazynie przed odbiorem. Łapie wszystkie dotknięcia.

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
const DAY_PACK := "Paczka dnia"
const WON := "Wygrana"
const TODAY := "Dzisiejszy dar"
const NEXT := "Następny dar za %s"
const PENDING := "Przyspieszenie budowy -%d%% czeka na budowę"
const LOADING := "Wczytuję dar"
const OFFLINE := "Dar władcy czeka na gońca"
const REFUSED := "Kancelaria nie przyjęła zamku, zacznij od nowa"

const WIDTH := 272
const PANEL_TOP := Hud.BAR_H + 15
const LINE_H := PixelFont.LINE + 1
## Pasek dni: 7 kratek 30×12 co 4 px.
const DAY_SIZE := Vector2(30, 12)
const DAY_GAP := 4
## Odstęp kolumn pól od koła, szerokość znaczka koloru pola, ikona z odstępem przed liczbą i odstęp po liczbie.
const SIDE_GAP := 4
const SWATCH_W := 3
const ICON_STEP := PixelIcons.RES_SIZE + 2
const ITEM_GAP := 3
const MAIN_W := 56
const BUTTON_GAP := 3
## Animacja: czas zakręcenia i pełne okrążenia przed polem z serwera.
const SPIN_MS := 2400
const SPIN_LOOPS := 2
## Ile brakujących klatek koła powstaje na klatkę gry, gdy okno jest otwarte (reszta przy pierwszym użyciu).
const FRAMES_PER_TICK := 2

var status: LoginRewardNet.Status = null
## Wynik odbioru z serwera (koło staje na jego polu).
var result: LoginRewardNet.Result = null
## Odbiór czeka na serwer.
var busy := false
## Telefon jest połączony (bez sieci okno tylko mówi, że dar wymaga połączenia).
var online := true
## Nagroda któregoś pola może się nie zmieścić w magazynie albo zbrojowni (main liczy przy otwarciu).
var overflow := false
## Serwer nie przyjął zamku tego konta, więc odbiór się nie uda (SupabaseClient.is_castle_refused).
var refused := false
## Komunikat błędu odbioru.
var error := ""

var _spin_start_ms := -1
var _pressed := -1

enum Btn { MAIN, CLOSE }

## Tekstury klatek koła: klucz to podpis ikon pól i numer klatki (FairWheel.frame_image raz na klatkę).
static var _frames := {}
static var _stand: ImageTexture
static var _pointer: ImageTexture
static var _crate: ImageTexture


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


func set_refused(value: bool) -> void:
	refused = value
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


## Klatka koła w chwili `ticks`: w trakcie animacji kolejne, po niej pole wyniku pod wskaźnikiem, przed odbiorem
## pierwsze pole.
func wheel_frame(ticks: int) -> int:
	if status == null or not status.is_wheel():
		return 0
	var count := status.fields.size()
	if status.result == null:
		return FairWheel.target_frame(0, count)
	if spinning(ticks):
		return spin_frame(ticks - _spin_start_ms, status.result.slot, count)
	return FairWheel.target_frame(status.result.slot, count)


## Pole pod wskaźnikiem w chwili `ticks` (-1: bez koła).
func pointer_slot(ticks: int) -> int:
	if status == null or not status.is_wheel():
		return -1
	return FairWheel.pointer_sector(wheel_frame(ticks), status.fields.size())


func main_label() -> String:
	if busy:
		return BUSY
	if status != null and not status.can_claim():
		return Lang.t(TAKEN_LABEL)
	return Lang.t(SPIN_LABEL) if status != null and status.is_wheel() else Lang.t(TAKE_LABEL)


func main_enabled() -> bool:
	return online and not refused and status != null and status.can_claim() and not busy


# --- Animacja i teksty (bez stanu, testy) -------------------------------------------------------

## Klatka koła po `elapsed_ms` animacji, która rusza z pierwszego pola pod wskaźnikiem i po SPIN_LOOPS
## okrążeniach staje na polu `target` z `count`: coraz wolniej (wygaszanie kwadratowe), na końcu dokładnie na nim.
static func spin_frame(elapsed_ms: int, target: int, count: int) -> int:
	var n := FairWheel.frames(count)
	var start := FairWheel.target_frame(0, count)
	var end := FairWheel.target_frame(target, count)
	if elapsed_ms >= SPIN_MS:
		return end
	var steps := SPIN_LOOPS * n + posmod(end - start, n)
	var p := clampf(float(elapsed_ms) / SPIN_MS, 0.0, 1.0)
	return (start + int(floor(steps * (1.0 - (1.0 - p) * (1.0 - p))))) % n


## Linie informacji pod kołem: [tekst, kolor]. Pierwsza: raz przerwana seria, inaczej ostrzeżenie o serii; przy
## wyniku na kole (`result_line`) jej miejsce zajmuje wiersz wyniku. Druga: błąd, kręcenie, pełny magazyn przed
## odbiorem, czekające przyspieszenie albo czas do następnego daru.
static func info_lines(s: LoginRewardNet.Status, spinning_now: bool, will_overflow: bool, err: String,
		ticks: int, result_line: bool) -> Array:
	var out: Array = []
	if s == null:
		return out
	if not result_line:
		out.append([Lang.t(BROKEN), Palette.ACCENT] if s.broken else [Lang.t(WARNING), Palette.WOOD[3]])
	if not err.is_empty():
		out.append([err, Palette.ACCENT])
	elif spinning_now:
		out.append([Lang.t(SPINNING), Palette.THATCH[2]])
	elif s.can_claim() and will_overflow:
		out.append([Lang.t(OVERFLOW), Palette.THATCH[2]])
	elif s.build_pending > 0:
		out.append([Lang.t(PENDING) % s.build_pending, Palette.WOOD[3]])
	elif not s.can_claim() and s.next_ms(ticks) >= 0:
		out.append([Lang.t(NEXT) % Hud.format_time(s.next_ms(ticks)), Palette.WOOD[3]])
	return out


## Napis przed ikonami wyniku: wygrana albo dzisiejszy dar (z nazwą paczki, gdy jest), przed odbiorem paczka dnia.
static func result_title(s: LoginRewardNet.Status, fresh: bool) -> String:
	if s.result != null:
		var title := Lang.t(WON if fresh else TODAY)
		var name := s.fields[s.result.slot].name
		return title if name.is_empty() else "%s: %s" % [title, name]
	return Lang.t(DAY_PACK)


## Szerokość ikony z liczbą w wierszu.
static func item_width(item: LoginRewardNet.Item) -> int:
	return ICON_STEP + PixelFont.text_width(item.text)


## Szerokość wiersza: napis (pusty: bez) i ikony z liczbami z odstępami.
static func line_width(title: String, items: Array[LoginRewardNet.Item]) -> int:
	var w := 0 if title.is_empty() else PixelFont.text_width(title) + ITEM_GAP
	for i in items.size():
		w += item_width(items[i]) + (ITEM_GAP if i > 0 else 0)
	return w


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


## Koło (i skrzynka paczki dnia) na środku okna w poziomie, pod paskiem dni, z miejscem na wskaźnik nad obręczą.
static func wheel_rect(view: Vector2) -> Rect2:
	var top := day_rect(view, 0).end.y + 3 + FairWheel.POINTER_SIZE - FairWheel.POINTER_OVERLAP
	return Rect2(floorf((view.x - FairWheel.SIZE) / 2), top, FairWheel.SIZE, FairWheel.SIZE)


## Wskaźnik na środku nad kołem.
static func pointer_pos(view: Vector2) -> Vector2:
	var wr := wheel_rect(view)
	return Vector2(wr.position.x + (FairWheel.SIZE - FairWheel.POINTER_SIZE) / 2,
			wr.position.y - FairWheel.POINTER_SIZE + FairWheel.POINTER_OVERLAP)


## Stojak pod piastą, sięga do linii informacji.
static func stand_rect(view: Vector2) -> Rect2:
	var wr := wheel_rect(view)
	var top := wr.position.y + (FairWheel.SIZE - 1) / 2
	return Rect2(wr.position.x + (FairWheel.SIZE - FairWheel.STAND_SIZE.x) / 2, top, FairWheel.STAND_SIZE.x,
			FairWheel.STAND_SIZE.y)


## Skrzynka paczki dnia na środku miejsca koła.
static func crate_rect(view: Vector2) -> Rect2:
	var wr := wheel_rect(view)
	var at := wr.position + ((Vector2(FairWheel.SIZE, FairWheel.SIZE) - Vector2(FairWheel.CRATE_SIZE)) / 2.0).floor()
	return Rect2(at, FairWheel.CRATE_SIZE)


## Pola na stronach koła: prawa kolumna ma pierwsze pola (prawa połowa koła od góry), lewa resztę.
static func side_counts(count: int) -> Vector2i:
	var right := (count + 1) / 2
	return Vector2i(right, count - right)


## Wiersz pola `i` z `count`: prawa kolumna od góry w kolejności pól, lewa od góry od ostatniego pola (jak na kole,
## zgodnie z ruchem wskazówek), obie wyśrodkowane w pionie na kole.
static func prize_row(view: Vector2, i: int, count: int) -> Rect2:
	var wr := wheel_rect(view)
	var sides := side_counts(count)
	var top := wr.position.y + floorf((FairWheel.SIZE - sides.x * LINE_H) / 2.0)
	var left := content_left(view)
	if i < sides.x:
		var x := wr.end.x + SIDE_GAP
		return Rect2(x, top + i * LINE_H, left + text_width() - x, LINE_H)
	return Rect2(left, top + (count - 1 - i) * LINE_H, wr.position.x - SIDE_GAP - left, LINE_H)


## Znaczek koloru pola `i` od strony koła: w prawej kolumnie na początku wiersza, w lewej na końcu (lustrzanie).
static func swatch_rect(view: Vector2, i: int, count: int) -> Rect2:
	var r := prize_row(view, i, count)
	var x := r.position.x if i < side_counts(count).x else r.end.x - SWATCH_W
	return Rect2(x, r.position.y + 1, SWATCH_W, PixelIcons.RES_SIZE)


## Ile pierwszych ikon z liczbami mieści się w szerokości `width`.
static func fit_items(items: Array[LoginRewardNet.Item], width: float) -> int:
	var w := -ITEM_GAP
	for i in items.size():
		w += item_width(items[i]) + ITEM_GAP
		if w > width:
			return i
	return items.size()


## Wiersz wyniku pod skrzynką paczki dnia: napis, a pod nim ikony z liczbami.
static func crate_lines_y(view: Vector2) -> float:
	return crate_rect(view).end.y + 1


## Pierwsza z dwóch linii informacji, nad dolną krawędzią panelu.
static func info_y(view: Vector2) -> float:
	return box_rect(view).end.y - PixelUi.PANEL_BORDER - 2 * LINE_H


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


# --- Tekstury (raz, w cache) --------------------------------------------------------------------

## Ikony pól koła w kolejności pól (LoginRewardNet.main_icon).
static func wheel_icons(s: LoginRewardNet.Status) -> Array:
	var out: Array = []
	for f in s.fields:
		out.append(LoginRewardNet.main_icon(f))
	return out


static func _signature(icons: Array) -> String:
	var parts: PackedStringArray = []
	for item: LoginRewardNet.Item in icons:
		parts.append("%d.%d" % [item.icon, item.sub])
	return ",".join(parts)


## Tekstura klatki `frame` koła z ikonami `icons`; liczona raz.
static func frame_texture(icons: Array, frame: int) -> ImageTexture:
	var key := "%s#%d" % [_signature(icons), frame]
	if not _frames.has(key):
		_frames[key] = ImageTexture.create_from_image(FairWheel.frame_image(icons, frame))
	return _frames[key] as ImageTexture


## Czy klatka jest już w cache (okno dorabia brakujące po kilka na klatkę gry).
static func has_frame(icons: Array, frame: int) -> bool:
	return _frames.has("%s#%d" % [_signature(icons), frame])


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
	if not visible:
		return
	if _spin_start_ms >= 0 and Time.get_ticks_msec() - _spin_start_ms <= SPIN_MS + 100:
		queue_redraw()
	_bake_frames()


## Klatki koła powstają po kilka na klatkę gry, zanim gracz zakręci (bez przycięcia przy pierwszym obrocie).
func _bake_frames() -> void:
	if status == null or not status.is_wheel():
		return
	var icons := wheel_icons(status)
	var made := 0
	for f in FairWheel.frames(icons.size()):
		if made >= FRAMES_PER_TICK:
			return
		if not has_frame(icons, f):
			frame_texture(icons, f)
			made += 1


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
		else:
			_draw_crate(view)
		var line_on_wheel := _draw_prizes(view, ticks)
		var y := info_y(view)
		if line_on_wheel:
			y += LINE_H
		for line: Array in info_lines(status, spinning(ticks), overflow,
				Lang.t(REFUSED) if refused else error, ticks, line_on_wheel):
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


## Stojak, koło w klatce obrotu i wskaźnik nad obręczą.
func _draw_wheel(view: Vector2, ticks: int) -> void:
	if _stand == null:
		_stand = ImageTexture.create_from_image(FairWheel.stand_image())
		_pointer = ImageTexture.create_from_image(FairWheel.pointer_image())
	draw_texture(_stand, stand_rect(view).position)
	draw_texture(frame_texture(wheel_icons(status), wheel_frame(ticks)), wheel_rect(view).position)
	draw_texture(_pointer, pointer_pos(view))


## Paczka dnia: drewniana skrzynka na środku (nagrody w wierszu pod nią).
func _draw_crate(view: Vector2) -> void:
	if _crate == null:
		_crate = ImageTexture.create_from_image(FairWheel.crate_image())
	draw_texture(_crate, crate_rect(view).position)


## Nagrody: na kole pola w kolumnach po bokach (ze znaczkiem koloru pola), a wynik w wierszu wyśrodkowanym nad
## przyciskami (w trakcie kręcenia pole pod wskaźnikiem); przy paczce dnia napis i ikony pod skrzynką. True, gdy
## wiersz wyniku zajął pierwszą linię informacji.
func _draw_prizes(view: Vector2, ticks: int) -> bool:
	var spin := spinning(ticks)
	var box := box_rect(view)
	if not status.is_wheel():
		var y := crate_lines_y(view)
		PixelFont.draw_centered(self, Rect2(box.position.x, y, box.size.x, PixelFont.LINE),
				PixelFont._fit(result_title(status, result != null), text_width()), Palette.THATCH[2])
		var items := LoginRewardNet.result_items(status.result) if status.result != null \
				else LoginRewardNet.field_items(status.fields[0])
		_draw_centered("", items, y + LINE_H, box, Palette.INK)
		return false
	var count := status.fields.size()
	for i in count:
		var r := prize_row(view, i, count)
		var sw := swatch_rect(view, i, count)
		var right_side := i < side_counts(count).x
		draw_rect(sw, Palette.WOOD[0])
		draw_rect(Rect2(sw.position.x + (0 if right_side else 1), sw.position.y + 1, SWATCH_W - 1, sw.size.y - 2),
				FairWheel.paint(i, count))
		var items := LoginRewardNet.field_items(status.fields[i])
		var room := r.size.x - SWATCH_W - 2
		items = items.slice(0, fit_items(items, room))
		var x := sw.end.x + 2 if right_side else sw.position.x - 2 - line_width("", items)
		_draw_inline(items, Vector2(x, r.position.y))
	if spin:
		_draw_centered("", LoginRewardNet.field_items(status.fields[pointer_slot(ticks)]), info_y(view), box,
				Palette.INK)
		return true
	if status.result != null:
		_draw_centered(result_title(status, result != null), LoginRewardNet.result_items(status.result), info_y(view),
				box, Palette.INK)
		return true
	return false


## Wiersz wyśrodkowany w panelu `box` na wysokości `y`: napis `title` (kolor THATCH[2]) i ikony z liczbami
## w kolorze `col`. Za długi napis odpada, ikony zostają.
func _draw_centered(title: String, items: Array[LoginRewardNet.Item], y: float, box: Rect2, col: Color) -> void:
	var head := title if line_width(title, items) <= text_width() else ""
	var x := box.position.x + floorf((box.size.x - line_width(head, items)) / 2.0)
	if not head.is_empty():
		PixelFont.draw_text(self, Vector2(x, y), head, Palette.THATCH[2])
		x += PixelFont.text_width(head) + ITEM_GAP
	for item in items:
		FairWheel.draw_icon(self, Vector2(x, y + 1), item.icon, item.sub)
		PixelFont.draw_text(self, Vector2(x + ICON_STEP, y), item.text, col)
		x += item_width(item) + ITEM_GAP


## Ikony z liczbami w jednym wierszu (pole koła) od punktu `at`.
func _draw_inline(items: Array[LoginRewardNet.Item], at: Vector2) -> void:
	var x := at.x
	for item in items:
		var w := item_width(item) + ITEM_GAP
		FairWheel.draw_icon(self, Vector2(x, at.y + 1), item.icon, item.sub)
		PixelFont.draw_text(self, Vector2(x + ICON_STEP, at.y), item.text, Palette.WOOD[3])
		x += w
