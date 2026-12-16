class_name DefenseNotice
extends Node2D
## Okienko po połączeniu z serwerem (#328): ktoś zaatakował zamek od ostatniego obejrzenia Historii.
## Tekst mówi, ile ataków było i ile z nich odparto. Historia otwiera listę obron, OK tylko zamyka
## (kropka nad Obroną gaśnie dopiero po otwarciu Historii). Okno samo obsługuje dotyk.
@warning_ignore_start("integer_division")

signal history_requested
signal closed

## Szerokość okienka i wysokość przy najdłuższym tekście (MAX_LINES); niższy tekst daje niższe okienko.
const SIZE := Vector2(220, 66)
const MAX_LINES := 3
## Pierwsza linia tekstu pod wstęgą i odstęp tekstu od przycisków.
const TEXT_Y := 14
const TEXT_GAP := 6
const BUTTON := Vector2(64, 16)
const TITLE := "Atak na zamek"
## Komunikat w pasku, gdy komendant dostał PD za obronę (ADR 0163); za nim stoi dopisek z liczbą PD.
const XP_MESSAGE := "Obrona zamku"
const HISTORY_LABEL := "Historia"
const OK_LABEL := "OK"
const HISTORY := 0
const OK := 1

var lines: PackedStringArray = []
var _pressed := -1


func _init() -> void:
	visible = false


func open(text: String) -> void:
	lines = PixelFont.wrap(text, int(SIZE.x) - 2 * PixelUi.PANEL_PAD)
	_pressed = -1
	visible = true
	queue_redraw()


func choose(t: int) -> void:
	if t == HISTORY:
		visible = false
		history_requested.emit()
	elif t == OK:
		visible = false
		closed.emit()


## Tekst o nowych obronach, np. „Zaatakowano Cię 3× od ostatniej wizyty (2 odparte, 1 zdobyty)”.
static func text(fresh: Array[DefenseLog.Report]) -> String:
	var lost := 0
	for r in fresh:
		if r.result.won:
			lost += 1
	var held := fresh.size() - lost
	return Lang.t("Zaatakowano Cię %d× od ostatniej wizyty (%d %s, %d %s)") % [fresh.size(),
			held, _plural(held, "odparty", "odparte", "odpartych"), lost, _plural(lost, "zdobyty", "zdobyte", "zdobytych")]


## Odmiana po liczebniku: 1 → `one`, 2–4 (bez 12–14) → `few`, reszta → `many`; w bieżącym języku.
static func _plural(n: int, one: String, few: String, many: String) -> String:
	if n == 1:
		return Lang.t(one)
	if n % 10 >= 2 and n % 10 <= 4 and (n % 100 < 12 or n % 100 > 14):
		return Lang.t(few)
	return Lang.t(many)


## Okienko dopasowane do `count` linii tekstu (#673): bez pustego pasa między tekstem a przyciskami.
static func panel_rect(view: Vector2, count: int = MAX_LINES) -> Rect2:
	var size := Vector2(SIZE.x, TEXT_Y + clampi(count, 1, MAX_LINES) * PixelFont.LINE + TEXT_GAP + BUTTON.y + 6)
	return Rect2(((view - size) / 2.0).floor(), size)


static func history_rect(view: Vector2, count: int = MAX_LINES) -> Rect2:
	var p := panel_rect(view, count)
	return Rect2(Vector2(floorf(p.get_center().x) - BUTTON.x - 4, p.end.y - BUTTON.y - 6), BUTTON)


static func ok_rect(view: Vector2, count: int = MAX_LINES) -> Rect2:
	var p := panel_rect(view, count)
	return Rect2(Vector2(floorf(p.get_center().x) + 4, p.end.y - BUTTON.y - 6), BUTTON)


## Cel pod punktem: HISTORY, OK albo -1.
static func target_at(p: Vector2, view: Vector2, count: int = MAX_LINES) -> int:
	if history_rect(view, count).has_point(p):
		return HISTORY
	if ok_rect(view, count).has_point(p):
		return OK
	return -1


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
	_pressed = -1
	queue_redraw()
	if was == on and was != -1:
		SoundFx.click()
		choose(was)


func _draw() -> void:
	var view := get_viewport_rect().size
	var count := lines.size()
	var p := panel_rect(view, count)
	PixelUi.popup(self, view, p, Lang.t(TITLE), PixelIcons.BATTLE_SHIELD)
	for i in mini(count, MAX_LINES):
		PixelFont.draw_centered(self, Rect2(p.position.x, p.position.y + TEXT_Y + i * PixelFont.LINE, p.size.x,
				PixelFont.LINE), lines[i], Palette.INK)
	Hud.paint_button(self, history_rect(view, count), Lang.t(HISTORY_LABEL), _pressed == HISTORY, false)
	Hud.paint_button(self, ok_rect(view, count), OK_LABEL, _pressed == OK, false)
