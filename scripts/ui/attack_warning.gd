class_name AttackWarning
extends Node2D
## Okno przed atakiem na gracza, dopóki trwa ochrona nowego gracza (#1124, ADR 0166): atak ją kończy, więc rusza
## dopiero po „Atakuj”. „Wróć” zamyka okno, a ochrona zostaje. Okno samo obsługuje dotyk.

signal confirmed

const SIZE := Vector2(232, 78)
const BUTTON := Vector2(64, 16)
const TITLE := "Ochrona nowego gracza"
const ATTACK_LABEL := "Atakuj"
const BACK_LABEL := "Wróć"
const ENDS_LINE := "Atak zakończy Twoją 24 h ochronę"
## Bez odpowiedzi serwera gra nie wie, czy ochrona jeszcze trwa.
const MAY_END_LINE := "Atak może zakończyć Twoją 24 h ochronę"
const AFTER_LINE := "i inni gracze będą mogli Cię atakować."
## Linie treści od górnej krawędzi panelu (pod wstęgą z tytułem).
const TEXT_TOP := 20
const ATTACK := 0
const BACK := 1

var lines: PackedStringArray = []
var _pressed := -1


func _init() -> void:
	visible = false


## `left_s`: sekundy ochrony z serwera albo NewcomerNet.UNKNOWN.
func open(left_s: int) -> void:
	lines = [MAY_END_LINE if left_s == NewcomerNet.UNKNOWN else ENDS_LINE, AFTER_LINE]
	_pressed = -1
	visible = true
	queue_redraw()


func choose(t: int) -> void:
	if t != ATTACK and t != BACK:
		return
	visible = false
	if t == ATTACK:
		confirmed.emit()


static func panel_rect(view: Vector2) -> Rect2:
	return Rect2(((view - SIZE) / 2.0).floor(), SIZE)


static func attack_rect(view: Vector2) -> Rect2:
	var p := panel_rect(view)
	return Rect2(Vector2(floorf(p.get_center().x) - BUTTON.x - 4, p.end.y - BUTTON.y - 6), BUTTON)


static func back_rect(view: Vector2) -> Rect2:
	var p := panel_rect(view)
	return Rect2(Vector2(floorf(p.get_center().x) + 4, p.end.y - BUTTON.y - 6), BUTTON)


## Cel pod punktem: ATTACK, BACK albo -1.
static func target_at(p: Vector2, view: Vector2) -> int:
	if attack_rect(view).has_point(p):
		return ATTACK
	if back_rect(view).has_point(p):
		return BACK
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
	var on := target_at(touch.position, get_viewport_rect().size)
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
	var p := panel_rect(view)
	PixelUi.popup(self, view, p, Lang.t(TITLE))
	for i in lines.size():
		PixelFont.draw_centered(self, Rect2(p.position.x, p.position.y + TEXT_TOP + i * PixelFont.LINE, p.size.x, 10),
				Lang.t(lines[i]), Palette.INK)
	Hud.paint_button(self, attack_rect(view), Lang.t(ATTACK_LABEL), _pressed == ATTACK, false)
	Hud.paint_button(self, back_rect(view), Lang.t(BACK_LABEL), _pressed == BACK, false)
