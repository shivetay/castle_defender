class_name ScoutPanel
extends Node2D
## Ekran Zwiady z karty Stanicy zwiadu: u góry zwiad w drodze (cel, zwiadowcy, czas do powrotu, pasek postępu),
## pod nim raporty od najnowszego (cel, wynik, ilu wróciło). Naraz idzie jedna misja, a raportów jest najwyżej
## Scouting.MAX_REPORTS; gdy się nie mieszczą, Dalej przewija listę. Ekran tylko pokazuje stan `scouting`: zwiad
## wysyła się z Wyprawy. Wróć albo dotknięcie pustego miejsca wraca do mapy. Lista liczy się z danych co klatkę
## (tekst i prostokąty, bez tekstur), więc czas i pasek idą na żywo, a skończona misja sama przechodzi do raportów.

signal closed

enum Target { NONE = -1, PANEL = 0, CLOSE = 1, MORE = 2 }

const TITLE := "Zwiady"
const MISSION_HEADER := "W drodze"
const REPORTS_HEADER := "Raporty"
const NO_MISSION := "Nikt nie jest w drodze"
const NO_REPORTS := "Brak raportów"
const MORE_LABEL := "Dalej"
const WAITING := "Zwiad wrócił: czekam na raport"

const MISSION_H := 18
const ROW_H := 11
const HEADER_H := PixelFont.LINE + 1
const MISSION_Y := RankingPanel.LIST_Y + HEADER_H
const REPORTS_HEADER_Y := MISSION_Y + MISSION_H + 3
const REPORTS_Y := REPORTS_HEADER_Y + HEADER_H
## Wcięcie tekstu misji za ikoną oka i kolumna wyniku w wierszu raportu.
const MISSION_TEXT_X := 17
const RESULT_X := 160
const TEXT_GAP := 4

var scouting: Scouting
var now_ms := 0
## Pierwszy widoczny raport (przewijanie Dalej).
var first := 0
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET

var _pressed: int = Target.NONE


func open(s: Scouting, now: int) -> void:
	scouting = s
	now_ms = now
	first = 0
	_pressed = Target.NONE
	visible = true


func close() -> void:
	visible = false
	closed.emit()


func _process(_delta: float) -> void:
	if not visible:
		return
	var bounds := Hud.content_bounds(get_viewport_rect().size, Hud.safe_area_in_view(get_viewport()))
	content_left = bounds.x
	content_right = bounds.y
	queue_redraw()


# --- Dane wierszy (statyczne, testowane bez ekranu) ------------------------------------------------

## Zwiad w drodze: {name, scouts, time, progress (‰)}; pusty słownik, gdy nikt nie jest w drodze. Misja na gracza
## po czasie czeka na raport serwera, więc zamiast czasu ma WAITING.
static func mission_row(s: Scouting, now: int) -> Dictionary:
	if not s.is_busy():
		return {}
	var m := s.mission
	var left := s.remaining_ms(now)
	var total := ScoutConfig.duration_ms(m.duration)
	@warning_ignore("integer_division")
	return {
		"name": m.target_name,
		"scouts": Lang.t("%d zwiad.") % m.sent(),
		"time": Lang.t("wróci za %s") % Hud.format_time(left) if left > 0 else Lang.t(WAITING),
		"progress": clampi((total - left) * 1000 / total, 0, 1000),
	}


## Raporty od najnowszego: {name, result, color, returned}.
static func report_rows(s: Scouting) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(s.reports.size() - 1, -1, -1):
		var rep := s.reports[i]
		out.append({
			"name": rep.target_name,
			"result": result_text(rep),
			"color": result_color(rep),
			"returned": Lang.t("wrócili %d/%d") % [rep.returned, rep.sent],
		})
	return out


static func result_text(rep: Scouting.Report) -> String:
	match rep.outcome:
		ScoutConfig.Outcome.ESCAPED:
			return Lang.t("wykryty")
		ScoutConfig.Outcome.FAILED:
			return Lang.t("nieudany")
	if not rep.has_intel():
		return Lang.t("bez danych")
	return (Lang.t("część: %d%%") if rep.outcome == ScoutConfig.Outcome.PARTIAL else Lang.t("%d%% zamku")) % rep.percent


static func result_color(rep: Scouting.Report) -> Color:
	if rep.outcome == ScoutConfig.Outcome.FAILED:
		return Palette.ACCENT
	return Palette.VALID if rep.has_intel() else Palette.THATCH[2]


# --- Układ ----------------------------------------------------------------------------------------

static func mission_rect(left: float, right: float) -> Rect2:
	return Rect2(left + RankingPanel.LIST_INSET, MISSION_Y, right - left - 2 * RankingPanel.LIST_INSET, MISSION_H)


static func row_rect(left: float, right: float, slot: int) -> Rect2:
	return Rect2(left + RankingPanel.LIST_INSET, REPORTS_Y + slot * ROW_H, right - left - 2 * RankingPanel.LIST_INSET,
			ROW_H - 1)


## Ile raportów mieści się na stronie.
static func rows_fit(view: Vector2) -> int:
	return maxi(1, int((RankingPanel.list_bottom(view) - REPORTS_Y + 1) / ROW_H))


static func close_rect(view: Vector2, right: float) -> Rect2:
	return Hud.right_corner_rect(view, right)


static func more_rect(view: Vector2, right: float) -> Rect2:
	return Hud.research_rect(view, right)


## Pierwszy raport po Dalej: następna strona, po ostatniej znów pierwsza.
static func next_first(count: int, fit: int, start: int) -> int:
	return 0 if start + fit >= count else start + fit


## Cel pod punktem przy `count` raportach; Dalej tylko, gdy nie mieszczą się na stronie. Dotyk panelu nic nie robi.
static func target_at(p: Vector2, view: Vector2, left: float, right: float, count: int) -> int:
	if close_rect(view, right).has_point(p):
		return Target.CLOSE
	if count > rows_fit(view) and more_rect(view, right).has_point(p):
		return Target.MORE
	return Target.PANEL if RankingPanel.panel_rect(view, left, right).has_point(p) else Target.NONE


# --- Dotyk ----------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		return
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	var view := get_viewport_rect().size
	if touch.position.y < Hud.BAR_H or touch.position.y >= view.y - Hud.BAR_H:
		return
	get_viewport().set_input_as_handled()
	var t := target_at(touch.position, view, content_left, content_right, scouting.reports.size())
	if touch.pressed:
		_pressed = t
		return
	var was := _pressed
	_pressed = Target.NONE
	if t == was:
		if t == Target.CLOSE or t == Target.MORE:
			SoundFx.click()
		activate(t)


## Działanie celu (też z testów). Dotknięcie miejsca poza panelem zamyka ekran.
func activate(t: int) -> void:
	match t:
		Target.NONE, Target.CLOSE:
			close()
		Target.MORE:
			var view := get_viewport_rect().size if is_inside_tree() else Vector2(320, 180)
			first = next_first(scouting.reports.size(), rows_fit(view), first)


# --- Rysowanie ------------------------------------------------------------------------------------

func _draw() -> void:
	if scouting == null:
		return
	var view := get_viewport_rect().size
	var ta := PixelUi.theme_age
	PixelUi.screen_backdrop(self, Rect2(0, Hud.BAR_H, view.x, view.y - 2 * Hud.BAR_H))
	var box := RankingPanel.panel_rect(view, content_left, content_right)
	PixelUi.panel(self, box, ta)
	PixelUi.ribbon(self, box, Lang.t(TITLE), ta)
	var mission_at := mission_rect(content_left, content_right)
	PixelFont.draw_text(self, Vector2(mission_at.position.x, RankingPanel.LIST_Y), Lang.t(MISSION_HEADER), Palette.THATCH[2])
	_draw_mission(mission_at, mission_row(scouting, now_ms))
	var list := report_rows(scouting)
	var header := Lang.t(REPORTS_HEADER) if list.is_empty() else "%s (%d)" % [Lang.t(REPORTS_HEADER), list.size()]
	PixelFont.draw_text(self, Vector2(mission_at.position.x, REPORTS_HEADER_Y), header, Palette.THATCH[2])
	if list.is_empty():
		PixelFont.draw_text(self, row_rect(content_left, content_right, 0).position + Vector2(3, 1), Lang.t(NO_REPORTS),
				Palette.WOOD[3])
	var fit := rows_fit(view)
	for slot in mini(fit, list.size() - first):
		_draw_report(row_rect(content_left, content_right, slot), list[first + slot])
	if list.size() > fit:
		PixelUi.framed_button(self, more_rect(view, content_right), Lang.t(MORE_LABEL), ta,
				_pressed == Target.MORE, false)
	PixelUi.action_button(self, close_rect(view, content_right), PixelIcons.ACTION_BACK, Lang.t(StatsPanel.CLOSE_LABEL), ta,
			_pressed == Target.CLOSE, false)


func _draw_mission(r: Rect2, row: Dictionary) -> void:
	if row.is_empty():
		PixelFont.draw_text(self, r.position + Vector2(3, 1), Lang.t(NO_MISSION), Palette.WOOD[3])
		return
	draw_rect(r, Palette.WOOD[1])
	PixelIcons.draw_action(self, r.position + Vector2(2, 2), PixelIcons.ACTION_SCOUT)
	var y := r.position.y + 4
	var time := row["time"] as String
	PixelFont.draw_right(self, r.end.x - 3, y, time, Palette.INK)
	var scouts := row["scouts"] as String
	var scouts_x := r.end.x - 3 - PixelFont.text_width(time) - 2 * TEXT_GAP - PixelFont.text_width(scouts)
	PixelFont.draw_text(self, Vector2(scouts_x, y), scouts, Palette.THATCH[2])
	var x := r.position.x + MISSION_TEXT_X
	PixelFont.draw_text(self, Vector2(x, y), TargetPicker.fit(row["name"] as String, int(scouts_x - TEXT_GAP - x)), Palette.INK)
	# pasek postępu 1 px na dole wiersza, w całych pikselach
	var w := int(r.size.x) - 2
	@warning_ignore("integer_division")
	var fill := w * int(row["progress"]) / 1000
	draw_rect(Rect2(r.position.x + 1, r.end.y - 2, w, 1), Palette.SHADOW)
	draw_rect(Rect2(r.position.x + 1, r.end.y - 2, fill, 1), Palette.VALID)


func _draw_report(r: Rect2, row: Dictionary) -> void:
	draw_rect(r, Palette.WOOD[1])
	var at := r.position + Vector2(3, 1)
	PixelFont.draw_text(self, at, TargetPicker.fit(row["name"] as String, RESULT_X - TEXT_GAP - 3), Palette.INK)
	PixelFont.draw_text(self, Vector2(r.position.x + RESULT_X, at.y), row["result"] as String, row["color"] as Color)
	PixelFont.draw_right(self, r.end.x - 3, at.y, row["returned"] as String, Palette.INK)
