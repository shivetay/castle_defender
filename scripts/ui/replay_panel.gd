class_name ReplayPanel
extends Node2D
## Historia obron (#29, #328) na środku ekranu: do DefenseLog.REPORTS_LIMIT ataków na zamek gracza, od
## najnowszego, po PER_PAGE na stronę ze strzałkami. Wiersz ma dwie linie: data i godzina końca ataku,
## wynik (odparty albo zdobyty, procent zniszczeń) i 3 tarcze obrońcy, a pod spodem nick napastnika,
## siła jego armii i przedział siły obrony jego zamku z serwera (#293, np. „Obr. 200-250”, „Obr. ?” bez zamku). Dotknięcie
## wiersza pyta serwer o powtórkę tej obrony; obrona bez powtórki (sprzed #29 albo na mapie sprzed pasa,
## #1364, wtedy z dopiskiem OLD_MAP_TEXT zamiast siły) jest wyszarzona i nic nie robi. Wróć zamyka okno. Okno samo obsługuje dotyk, więc nic nie trafia do kamery ani do HUD.
## Odwet (#41, ADR 0105): wiersz ataku, który da się pomścić, ma po prawej przycisk „Odwet” na całą wysokość
## wiersza; gdy limit raz na 24 h jest zużyty, przycisk jest wyszarzony z czasem pod napisem („za 4h”).
## Atak, który sam był Odwetem, ma dopisek „Odwet” w pierwszej linii.
@warning_ignore_start("integer_division")

signal replay_requested(attack_id: String)
## Odwet (#41) za atak `attack_id`: main pyta serwer o kartę napastnika.
signal revenge_requested(attack_id: String)
signal closed

enum State { LOADING, READY, FAILED }

const SIZE := Vector2(296, 150)
const BUTTON := Vector2(64, 16)
const ARROW := Vector2(20, 16)
## Wiersz obrony: dwie linie fontu 8 px, ponad minimum 12 px celu dotyku.
const ROW_H := 20
const ROW_GAP := 2
const PER_PAGE := 4
## Cele dotyku poza wierszami.
const CLOSE := -2
const PREV := -3
const NEXT := -4
## Przycisk Odwetu wiersza `i` listy to REVENGE + i.
const REVENGE := 1000
## Przycisk Odwetu: dwie linie fontu na wysokość wiersza.
const REVENGE_W := 34
## O ile herb pokazu wystaje nad drugą linię wiersza (ShowcaseLine): wiersz ma ROW_H.
const DETAIL_RISE := 1
const REVENGE_LABEL := "Odwet"
const TITLE := "Historia obron"
const CLOSE_LABEL := "Wróć"
const LOADING_TEXT := "Wczytuję obrony..."
const EMPTY_TEXT := "Nikt jeszcze nie atakował"
const FAILED_TEXT := "Goniec nie dotarł do kancelarii"
const HELD := "Odparty"
const LOST := "Zdobyty"
## Siła obrony zamku napastnika: przedział z serwera (#293), „?”, gdy zamku już nie ma.
const DEFENSE_LABEL := "Obr."
const DEFENSE_UNKNOWN := "Obr. ?"
const OLD_MAP_TEXT := "Powtórka z poprzedniej wersji gry"
## Tarcza obrońcy 5×5 za każdy z 3 celów: pełna, gdy atakujący nie zdobył gwiazdki, pęknięta, gdy zdobył.
const SHIELD: Array[String] = ["#####", "#####", "#####", ".###.", "..#.."]
const CRACKED: Array[String] = ["##.##", "#.###", "##.##", ".#.#.", "..#.."]
const SHIELD_W := 5
const SHIELD_GAP := 2

var state: int = State.LOADING
var reports: Array[DefenseLog.Report] = []
var page := 0
## Cel trzymany palcem (indeks wiersza na liście albo CLOSE, PREV, NEXT), -1 = nic.
var _pressed := -1


func open() -> void:
	state = State.LOADING
	reports = []
	page = 0
	_pressed = -1
	visible = true
	queue_redraw()


## Raporty z serwera (`ok` false: błąd sieci albo serwera).
func show_reports(list: Array[DefenseLog.Report], ok: bool) -> void:
	reports = list
	state = State.READY if ok else State.FAILED
	page = clampi(page, 0, page_count(list.size()) - 1)
	queue_redraw()


func close() -> void:
	visible = false
	closed.emit()


## Wybór celu `t` (z target_at): wiersz z powtórką prosi o nią, strzałki zmieniają stronę.
func choose(t: int) -> void:
	match t:
		CLOSE:
			close()
		PREV:
			page = maxi(0, page - 1)
		NEXT:
			page = mini(page_count(reports.size()) - 1, page + 1)
		_:
			if t >= REVENGE and t - REVENGE < reports.size() and reports[t - REVENGE].revenge_s == 0:
				revenge_requested.emit(reports[t - REVENGE].id)
			elif t >= 0 and t < reports.size() and reports[t].can_replay():
				replay_requested.emit(reports[t].id)
	queue_redraw()


static func page_count(count: int) -> int:
	return maxi(1, (count + PER_PAGE - 1) / PER_PAGE)


static func panel_rect(view: Vector2) -> Rect2:
	return Rect2(((view - SIZE) / 2.0).floor(), SIZE)


static func close_rect(view: Vector2) -> Rect2:
	var p := panel_rect(view)
	return Rect2(Vector2(floorf(p.get_center().x - BUTTON.x / 2.0), p.end.y - BUTTON.y - 6), BUTTON)


static func prev_rect(view: Vector2) -> Rect2:
	var c := close_rect(view)
	return Rect2(c.position - Vector2(ARROW.x + 8, 0), ARROW)


static func next_rect(view: Vector2) -> Rect2:
	var c := close_rect(view)
	return Rect2(Vector2(c.end.x + 8, c.position.y), ARROW)


## Wiersz `i` bieżącej strony (0..PER_PAGE-1).
static func row_rect(view: Vector2, i: int) -> Rect2:
	var p := panel_rect(view)
	return Rect2(p.position.x + 6, p.position.y + 18 + i * (ROW_H + ROW_GAP), p.size.x - 12, ROW_H)


## Przycisk Odwetu (#41) w wierszu `row` (z row_rect): po prawej, na całą wysokość wiersza.
static func revenge_rect(row: Rect2) -> Rect2:
	return Rect2(row.end.x - REVENGE_W, row.position.y, REVENGE_W, row.size.y)


## Czas do Odwetu pod napisem przycisku: pełne godziny w górę, np. „za 4h”; pusty, gdy Odwet jest dostępny.
static func revenge_wait_text(s: int) -> String:
	return "" if s <= 0 else Lang.t("za %dh") % ceili(s / 3600.0)


## Cel pod punktem na stronie `pg` listy `obrony`: indeks obrony na liście, REVENGE + indeks (przycisk Odwetu),
## CLOSE, PREV, NEXT albo -1.
static func target_at(p: Vector2, view: Vector2, list: Array[DefenseLog.Report], pg: int) -> int:
	var count := list.size()
	if close_rect(view).has_point(p):
		return CLOSE
	if pg > 0 and prev_rect(view).has_point(p):
		return PREV
	if pg < page_count(count) - 1 and next_rect(view).has_point(p):
		return NEXT
	for i in PER_PAGE:
		var idx := pg * PER_PAGE + i
		if idx >= mini(count, DefenseLog.REPORTS_LIMIT):
			continue
		var row := row_rect(view, i)
		if list[idx].revenge_s >= 0 and revenge_rect(row).has_point(p):
			return REVENGE + idx
		if row.has_point(p):
			return idx
	return -1


## Pierwsza linia wiersza, np. „21.11 14:05 Zdobyty 30%”. `bias_min`: strefa czasowa telefonu w minutach.
static func row_text(r: DefenseLog.Report, bias_min: int) -> String:
	var t := Time.get_datetime_dict_from_unix_time(r.at_s + bias_min * 60)
	var text := "%02d.%02d %02d:%02d %s %d%%" % [int(t["day"]), int(t["month"]), int(t["hour"]), int(t["minute"]),
			Lang.t(LOST) if r.result.won else Lang.t(HELD), r.result.percent]
	return text + " " + Lang.t(REVENGE_LABEL) if r.was_revenge else text


## Druga linia wiersza: nick napastnika, siła jego armii i siła obrony jego zamku, a przy bitwie na starej mapie (#1364)
## powód, dla którego nie ma powtórki.
static func detail_text(r: DefenseLog.Report) -> String:
	if r.has_replay and r.old_map:
		return "%s  %s" % [r.nickname, Lang.t(OLD_MAP_TEXT)]
	var defense := Lang.t(DEFENSE_UNKNOWN) if r.defense < 0 else "%s %s" % [Lang.t(DEFENSE_LABEL), Strength.range_text(r.defense)]
	return Lang.t("%s  Siła %d  %s") % [r.nickname, r.army_power, defense]


## Szerokość drugiej linii wiersza `row`: do przycisku Odwetu albo końca wiersza.
static func detail_width(row: Rect2, rep: DefenseLog.Report) -> int:
	var right := revenge_rect(row).position.x if rep.revenge_s >= 0 else row.end.x
	return int(right - row.position.x) - 6


static func shields_width() -> int:
	return 3 * SHIELD_W + 2 * SHIELD_GAP


## Kolor tarczy: pęknięta (cel zdobyty przez atakującego) jest szara.
static func shield_color(taken: bool) -> Color:
	return Palette.LOCKED[0] if taken else Palette.SIDE_DEFENDER


static func status_text(st: int, count: int) -> String:
	match st:
		State.LOADING:
			return Lang.t(LOADING_TEXT)
		State.FAILED:
			return Lang.t(FAILED_TEXT)
	return Lang.t(EMPTY_TEXT) if count == 0 else ""


# --- Dotyk -------------------------------------------------------------------------------------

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
	var view := get_viewport_rect().size
	var on := target_at(touch.position, view, reports if state == State.READY else [] as Array[DefenseLog.Report], page)
	if touch.pressed:
		_pressed = on
		queue_redraw()
		return
	var was := _pressed
	_pressed = -1
	queue_redraw()
	if was == on and was != -1:
		SoundFx.click()
		choose(was)


# --- Rysowanie ---------------------------------------------------------------------------------

func _draw() -> void:
	var view := get_viewport_rect().size
	var p := panel_rect(view)
	PixelUi.popup(self, view, p, Lang.t(TITLE), PixelIcons.BATTLE_SHIELD)
	var status := status_text(state, reports.size())
	if not status.is_empty():
		PixelFont.draw_centered(self, Rect2(p.position.x, p.position.y + 50, p.size.x, 10), status, Palette.INK)
	var pages := 1
	if state == State.READY:
		pages = page_count(reports.size())
		var bias := int(Time.get_time_zone_from_system().get("bias", 0))
		for i in PER_PAGE:
			var idx := page * PER_PAGE + i
			if idx < mini(reports.size(), DefenseLog.REPORTS_LIMIT):
				_draw_row(row_rect(view, i), reports[idx], bias, _pressed == idx, _pressed == REVENGE + idx)
	Hud.paint_button(self, close_rect(view), Lang.t(CLOSE_LABEL), _pressed == CLOSE, false)
	if pages > 1:
		Hud.paint_button(self, prev_rect(view), "<", _pressed == PREV, page == 0)
		Hud.paint_button(self, next_rect(view), ">", _pressed == NEXT, page >= pages - 1)


func _draw_row(r: Rect2, rep: DefenseLog.Report, bias: int, pressed: bool, revenge_pressed: bool) -> void:
	draw_rect(r, Palette.WOOD[2] if pressed and rep.can_replay() else Palette.WOOD[1])
	var ink: Color = Palette.INK if rep.can_replay() else Palette.LOCKED[0]
	PixelFont.draw_text(self, Vector2(r.position.x + 3, r.position.y + 1), row_text(rep, bias),
			Palette.ACCENT if rep.result.won and rep.can_replay() else ink)
	var right := r.end.x
	if rep.revenge_s >= 0:
		var b := revenge_rect(r)
		right = b.position.x
		var wait := revenge_wait_text(rep.revenge_s)
		Hud.paint_button(self, b, "" if not wait.is_empty() else Lang.t(REVENGE_LABEL), revenge_pressed, not wait.is_empty())
		if not wait.is_empty():
			PixelFont.draw_centered(self, Rect2(b.position.x, b.position.y + 2, b.size.x, PixelFont.LINE),
					Lang.t(REVENGE_LABEL), Palette.LOCKED[0])
			PixelFont.draw_centered(self, Rect2(b.position.x, b.position.y + 2 + PixelFont.LINE, b.size.x,
					PixelFont.LINE), wait, Palette.LOCKED[0])
	var x0 := int(right) - 3 - shields_width()
	# nick napastnika z herbem, odznaką i tytułem na pokaz (#832, ADR 0108), do przycisku Odwetu; herb wystaje
	# o DETAIL_RISE, żeby zmieścić się w wierszu (nad nim cyfry daty, bez ogonków)
	ShowcaseLine.draw(self, Vector2(r.position.x + 3, r.position.y + 1 + PixelFont.LINE), rep.showcase, detail_text(rep),
			detail_width(r, rep), Palette.WOOD[3] if rep.can_replay() else ink, DETAIL_RISE)
	for i in 3:
		_draw_shield(Vector2i(x0 + i * (SHIELD_W + SHIELD_GAP), int(r.position.y) + 3), rep.result.stars[i])


func _draw_shield(at: Vector2i, taken: bool) -> void:
	var shape := CRACKED if taken else SHIELD
	var col := shield_color(taken)
	for y in shape.size():
		for x in SHIELD_W:
			if shape[y][x] == "#":
				draw_rect(Rect2(at.x + x, at.y + y, 1, 1), col)
