class_name RulerPanel
extends Node2D
## Władca (#32, #308, #658) po dotknięciu portretu w HUD-zie, na przyciemnionym zamku: imię i portret władcy
## (2×), gracz i zamek, perk wrodzony (tylko gdy władca go ma) i perk z badań, który teraz działa: jego nazwa
## i opis premii albo podpowiedź, gdy perka jeszcze nie ma. Perka nie wybiera się tu: odblokowuje go badanie
## (RulerPerks), a linie i zamianę widać w Badaniach. Dotyk obsługują Poczta (#411) ze zwojem w prawym górnym
## rogu (z czerwoną kropką, gdy są nowe wiadomości) i Zamknij z X w prawym dolnym rogu.

signal closed
signal mail_pressed

enum Target { NONE = -1, CLOSE = 100, MAIL = 101 }

## Przyciski-ikony w rogach: cel dotyku 14×14 px, co najmniej 12 px od krawędzi ekranu.
const ICON_BUTTON := Vector2(14, 14)
const EDGE := 12
## Odstęp Zamknij od dolnego paska HUD-u.
const BAR_GAP := 4
const TOP := 6
## Portret władcy w skali 2× pod imieniem.
const PORTRAIT_SCALE := 2
const PORTRAIT_Y := 22
const TEXT_W := 248
const LINE_H := 8
const HINT_LINE := "Zbadaj 1 linię w Badaniach, na stałe"

var ruler_id := Rulers.DEFAULT
var ruler_name := ""
var player_line := ""
## Perk wrodzony władcy (Rulers.innate_perk); pusty, gdy władca go nie ma.
var innate_text := ""
var research: Research
var age := 0
## Nowe wiadomości w poczcie (czerwona kropka na zwoju).
var mail_news := false
var _pressed: int = Target.NONE


func open(id: String, line: String, castle_research: Research, castle_age: int) -> void:
	ruler_id = id
	ruler_name = Rulers.ruler_name(id)
	player_line = line
	innate_text = Rulers.innate_perk(id)
	research = castle_research
	age = castle_age
	visible = true
	_pressed = Target.NONE
	queue_redraw()


func close() -> void:
	visible = false
	closed.emit()


## Poczta (#411, #658): zwój w prawym górnym rogu.
static func mail_rect(view: Vector2) -> Rect2:
	return Rect2(Vector2(view.x - EDGE - ICON_BUTTON.x, TOP), ICON_BUTTON)


## Zamknij (#658): X w prawym dolnym rogu, nad dolnym paskiem HUD-u.
static func close_rect(view: Vector2) -> Rect2:
	var bottom := Hud.backdrop_rect(view).end.y - BAR_GAP
	return Rect2(Vector2(view.x - EDGE - ICON_BUTTON.x, bottom - ICON_BUTTON.y), ICON_BUTTON)


static func portrait_rect(view: Vector2) -> Rect2:
	var side := PortraitArt.SIZE * PORTRAIT_SCALE
	return Rect2(floorf(view.x / 2.0) - float(side) / 2.0, PORTRAIT_Y, side, side)


## Pierwsza linia tekstu pod portretem.
static func text_top(view: Vector2) -> float:
	return portrait_rect(view).end.y + 4


## Nazwa perka z technologii, który działa w zamku z epoki `castle_age`; pusta, gdy perka jeszcze nie ma.
static func tech_name(r: Research, castle_age: int) -> String:
	var p := RulerPerks.from_research(r, castle_age)
	return RulerPerks.NAMES[p] if RulerPerks.is_known(p) else ""


## Opis premii perka z technologii albo podpowiedź, gdy jeszcze go nie ma.
static func effect_line(r: Research, castle_age: int) -> String:
	var p := RulerPerks.from_research(r, castle_age)
	return RulerPerks.DESC[p] if RulerPerks.is_known(p) else HINT_LINE


## Linie pod portretem: [tekst, kolor]. Gracz i zamek, perk wrodzony (gdy jest), nazwa perka z badań (gdy jest)
## i jego opis albo podpowiedź.
static func info_lines(line: String, innate: String, r: Research, castle_age: int) -> Array[Array]:
	var out: Array[Array] = [[line, Palette.THATCH[2]]]
	if not innate.is_empty():
		out.append([innate, Palette.INK])
	var tech := tech_name(r, castle_age)
	if not tech.is_empty():
		out.append([tech, Palette.THATCH[2]])
	out.append([effect_line(r, castle_age), Palette.WOOD[3]])
	return out


func target_at(p: Vector2, view: Vector2) -> int:
	if close_rect(view).has_point(p):
		return Target.CLOSE
	if mail_rect(view).has_point(p):
		return Target.MAIL
	return Target.NONE


func activate(t: int) -> void:
	if t == Target.CLOSE:
		close()
	elif t == Target.MAIL:
		visible = false
		mail_pressed.emit()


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
	var t := target_at(touch.position, get_viewport_rect().size)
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

func _draw() -> void:
	if research == null:
		return
	var view := get_viewport_rect().size
	draw_rect(Hud.backdrop_rect(view), Color(Palette.SHADOW, 0.85))
	PixelFont.draw_centered(self, Rect2(0, 8, view.x, 10), ruler_name.to_upper(), Palette.THATCH[2])
	draw_rect(Rect2(floorf(view.x / 2.0) - 30, 19, 60, 1), Palette.WOOD[2])
	draw_texture_rect(PortraitArt.ruler_texture(ruler_id), portrait_rect(view), false)
	var y := text_top(view)
	for entry: Array in info_lines(player_line, innate_text, research, age):
		var text := PixelFont._fit(str(entry[0]), TEXT_W)
		var col: Color = entry[1]
		PixelFont.draw_centered(self, Rect2(0, y, view.x, LINE_H), text, col)
		y += LINE_H
	var mail := mail_rect(view)
	Hud.paint_button(self, mail, "", _pressed == Target.MAIL, false)
	PixelIcons.draw_scroll(self, mail.position + ((ICON_BUTTON - Vector2.ONE * PixelIcons.SIZE) / 2.0).floor())
	if mail_news:
		draw_rect(Rect2(mail.end.x - 4, mail.position.y + 1, 3, 3), Palette.ACCENT)
	var close_r := close_rect(view)
	Hud.paint_button(self, close_r, "", _pressed == Target.CLOSE, false)
	_draw_cross(close_r)


## Pikselowy X 7×7 na środku przycisku Zamknij.
func _draw_cross(r: Rect2) -> void:
	var at := (r.position + (r.size - Vector2(7, 7)) / 2.0).floor()
	for i in 7:
		draw_rect(Rect2(at + Vector2(i, i), Vector2.ONE), Palette.INK)
		draw_rect(Rect2(at + Vector2(6 - i, i), Vector2.ONE), Palette.INK)
