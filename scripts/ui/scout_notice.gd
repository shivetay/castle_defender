class_name ScoutNotice
extends Node2D
## Okno nowego raportu zwiadu z oka przy portrecie: cel, wynik z liczbą ocalałych i co da plan ataku. Atakuj
## prowadzi do Składu wyprawy na ten zamek, Odrzuć gasi oko (raport zostaje w Zwiadach), a dotknięcie obok okna
## tylko je zamyka, więc oko czeka dalej. Okno samo obsługuje dotyk.

signal attack_requested(report: Scouting.Report)
signal dismissed(report: Scouting.Report)
signal closed

enum Target { NONE = -1, PANEL = 0, ATTACK = 1, DISMISS = 2, OUTSIDE = 3 }

const WIDTH := 220.0
const BUTTON := Vector2(64, 16)
## Pierwsza linia tekstu pod wstęgą i odstęp tekstu od przycisków.
const TEXT_Y := 14
const TEXT_GAP := 6
const BOTTOM := 6
const TITLE := "Raport zwiadu"
const ATTACK_LABEL := "Atakuj"
const DISMISS_LABEL := "Odrzuć"
const INTEL_NOTE := "Plan ataku odsłoni tę część zamku."
const NO_INTEL_NOTE := "Plan ataku pokaże zamek we mgle."
const STALE_NOTE := "Dane starsze niż doba: plan ataku pokaże zamek we mgle."

var report: Scouting.Report
var lines: PackedStringArray = []
var _pressed: int = Target.NONE


func _init() -> void:
	visible = false


func open(rep: Scouting.Report, now_ms: int) -> void:
	report = rep
	lines = content_lines(rep, now_ms)
	_pressed = Target.NONE
	visible = true
	queue_redraw()


## Działanie celu (też z testów).
func choose(t: int) -> void:
	if t == Target.NONE or t == Target.PANEL:
		return
	visible = false
	match t:
		Target.ATTACK:
			attack_requested.emit(report)
		Target.DISMISS:
			dismissed.emit(report)
		Target.OUTSIDE:
			closed.emit()


## Nazwa zamku (pierwsza linia), wynik i co z raportu ma plan ataku, zawinięte do szerokości okna.
static func content_lines(rep: Scouting.Report, now_ms: int) -> PackedStringArray:
	var w := int(WIDTH) - 2 * PixelUi.PANEL_PAD
	var out: PackedStringArray = [TargetPicker.fit(rep.target_name, w)]
	out.append_array(PixelFont.wrap(Scouting.report_text(rep), w))
	var note := NO_INTEL_NOTE
	if rep.has_intel():
		note = STALE_NOTE if rep.is_stale(now_ms) else INTEL_NOTE
	out.append_array(PixelFont.wrap(Lang.t(note), w))
	return out


static func panel_rect(view: Vector2, count: int) -> Rect2:
	var size := Vector2(WIDTH, TEXT_Y + count * PixelFont.LINE + TEXT_GAP + BUTTON.y + BOTTOM)
	return Rect2(((view - size) / 2.0).floor(), size)


static func attack_rect(view: Vector2, count: int) -> Rect2:
	var p := panel_rect(view, count)
	return Rect2(Vector2(floorf(p.get_center().x) - BUTTON.x - 4, p.end.y - BUTTON.y - BOTTOM), BUTTON)


static func dismiss_rect(view: Vector2, count: int) -> Rect2:
	var p := panel_rect(view, count)
	return Rect2(Vector2(floorf(p.get_center().x) + 4, p.end.y - BUTTON.y - BOTTOM), BUTTON)


static func target_at(p: Vector2, view: Vector2, count: int) -> int:
	if attack_rect(view, count).has_point(p):
		return Target.ATTACK
	if dismiss_rect(view, count).has_point(p):
		return Target.DISMISS
	return Target.PANEL if panel_rect(view, count).has_point(p) else Target.OUTSIDE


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
	var on := target_at(touch.position, get_viewport_rect().size, lines.size())
	if touch.pressed:
		_pressed = on
		queue_redraw()
		return
	var was := _pressed
	_pressed = Target.NONE
	queue_redraw()
	if was == on:
		if on == Target.ATTACK or on == Target.DISMISS:
			SoundFx.click()
		choose(on)


func _draw() -> void:
	if report == null:
		return
	var view := get_viewport_rect().size
	var count := lines.size()
	var p := panel_rect(view, count)
	PixelUi.popup(self, view, p, Lang.t(TITLE))
	for i in count:
		var col: Color = Palette.INK
		if i == 0:
			col = Palette.THATCH[2]
		elif i == 1:
			col = ScoutPanel.result_color(report)
		PixelFont.draw_centered(self, Rect2(p.position.x, p.position.y + TEXT_Y + i * PixelFont.LINE, p.size.x,
				PixelFont.LINE), lines[i], col)
	PixelUi.accent_button(self, attack_rect(view, count), Lang.t(ATTACK_LABEL), PixelUi.theme_age, _pressed == Target.ATTACK)
	Hud.paint_button(self, dismiss_rect(view, count), Lang.t(DISMISS_LABEL), _pressed == Target.DISMISS, false)
