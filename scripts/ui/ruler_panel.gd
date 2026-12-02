class_name RulerPanel
extends Node2D
## Władca i jego perki (#32, #308) po dotknięciu portretu w HUD-zie, na przyciemnionym zamku: gracz, zamek,
## perk wrodzony władcy, perk z technologii, który teraz działa, 4 linie perków z technologiami
## kolejnych poziomów i wiersz zamiany perka (#39: S14 > A63 / O29, za 500 zł przy perku z linii). Perka
## nie wybiera się tu z listy: odblokowuje go badanie (RulerPerks), więc wiersze
## linii tylko pokazują stan (wybrana, zablokowana, do zbadania). Dotyk obsługują Poczta (#411, ze zwojem, gdy są
## nowe wiadomości) i Zamknij.

signal closed
signal mail_pressed

enum Target { NONE = -1, CLOSE = 100, MAIL = 101 }

const ROW_Y := 64
const ROW_H := 13
const GAP := 2
const ROW_W := 248.0
const BUTTON_SIZE := Vector2(76, 14)
const CLOSE_LABEL := "Zamknij"
const MAIL_LABEL := "Poczta"
const INNATE_LINE := "Perk władcy: %s"
const TECH_LINE := "Perk z badań: %s"
const NO_TECH_PERK := "brak"
const HINT_LINE := "Zbadaj 1 linię w Badaniach, na stałe"
const CHOSEN := "wybrana"
const LOCKED := "zablokowana"
const SWAPPED := "zamieniona"
## Wiersz zamiany perka (#39): technologia S14 i perki zamiany.
const SWAP_NAME := "Zamiana"
const SWAP_PRICE := "%d zł"

var ruler_name := ""
var player_line := ""
## Perk wrodzony władcy jednym tekstem (Rulers.perk_text).
var innate_text := ""
var research: Research
var age := 0
## Nowe wiadomości w poczcie (zwój na przycisku Poczta).
var mail_news := false
var _pressed: int = Target.NONE


func open(name: String, line: String, innate: String, castle_research: Research, castle_age: int) -> void:
	ruler_name = name
	player_line = line
	innate_text = innate
	research = castle_research
	age = castle_age
	visible = true
	_pressed = Target.NONE
	queue_redraw()


func close() -> void:
	visible = false
	closed.emit()


static func line_rect(view: Vector2, i: int) -> Rect2:
	return Rect2(Vector2(floorf((view.x - ROW_W) / 2.0), ROW_Y + i * (ROW_H + GAP)), Vector2(ROW_W, ROW_H))


static func close_rect(view: Vector2) -> Rect2:
	return Rect2(Vector2(floorf(view.x / 2.0) + 2, ROW_Y + row_count() * (ROW_H + GAP) + 4), BUTTON_SIZE)


## Wiersze: 4 linie i wiersz zamiany.
static func row_count() -> int:
	return RulerPerks.LINES.size() + 1


## Poczta (#411) na lewo od Zamknij.
static func mail_rect(view: Vector2) -> Rect2:
	var c := close_rect(view)
	return Rect2(Vector2(floorf(view.x / 2.0) - 2 - BUTTON_SIZE.x, c.position.y), BUTTON_SIZE)


## Linia z perkiem z technologii, który działa w zamku z epoki `castle_age`.
static func tech_line(r: Research, castle_age: int) -> String:
	var p := RulerPerks.from_research(r, castle_age)
	return TECH_LINE % (RulerPerks.NAMES[p] if RulerPerks.is_known(p) else NO_TECH_PERK)


## Efekt perka z technologii albo podpowiedź, gdy jeszcze go nie ma.
static func effect_line(r: Research, castle_age: int) -> String:
	var p := RulerPerks.from_research(r, castle_age)
	return RulerPerks.DESC[p] if RulerPerks.is_known(p) else HINT_LINE


## Napis wiersza `line`: nazwa linii, kody technologii poziomów i stan, np. „Zdobywca A60 > A61 > A62: wybrana”.
## Wiersz za liniami (line = LINES.size()) to zamiana perka: „Zamiana S14 > A63 / O29” z wybranym perkiem
## albo ceną zamiany, gdy zamek ma już perk z linii.
static func row_label(r: Research, line: int) -> String:
	var done: Dictionary = r.done if r != null else {}
	var active := r.active if r != null else ""
	var chosen := RulerPerks.chosen_line(done, active)
	var swap := RulerPerks.chosen_swap(done, active)
	if line >= RulerPerks.LINES.size():
		var swap_text := "%s %s > %s" % [SWAP_NAME, RulerPerks.SWAP_TECH, " / ".join(RulerPerks.SWAP_CODES)]
		if swap >= 0:
			return "%s: %s" % [swap_text, RulerPerks.SWAP_CODES[swap]]
		if chosen != -1:
			return "%s: %s" % [swap_text, SWAP_PRICE % RulerPerks.SWAP_GOLD]
		return swap_text
	var text := "%s %s" % [RulerPerks.LINE_NAMES[line], " > ".join(RulerPerks.LINES[line] as Array)]
	if chosen == line:
		return "%s: %s" % [text, SWAPPED if swap != -1 else CHOSEN]
	if chosen != -1 or swap != -1:
		return "%s: %s" % [text, LOCKED]
	return text


## Czy wiersz `line` to wybrana linia albo wybrany perk zamiany (podświetlony).
static func row_chosen(r: Research, line: int) -> bool:
	var swap := RulerPerks.chosen_swap(r.done, r.active)
	if line >= RulerPerks.LINES.size():
		return swap >= 0
	return swap == -1 and RulerPerks.chosen_line(r.done, r.active) == line


## Czy wiersz `line` jest zablokowany (przyciemniony): inna linia albo zamiana zamiast linii.
static func row_locked(r: Research, line: int) -> bool:
	if line >= RulerPerks.LINES.size():
		return RulerPerks.chosen_swap(r.done, r.active) == -2
	return not row_chosen(r, line) and (RulerPerks.chosen_line(r.done, r.active) != -1
			or RulerPerks.chosen_swap(r.done, r.active) != -1)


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
	var w := int(ROW_W)
	var left := floorf((view.x - ROW_W) / 2.0)
	draw_rect(Hud.backdrop_rect(view), Color(Palette.SHADOW, 0.85))
	PixelFont.draw_centered(self, Rect2(0, 8, view.x, 10), ruler_name.to_upper(), Palette.THATCH[2])
	draw_rect(Rect2(floorf(view.x / 2.0) - 30, 19, 60, 1), Palette.WOOD[2])
	PixelFont.draw_text(self, Vector2(left, 22), PixelFont._fit(player_line, w), Palette.THATCH[2])
	PixelFont.draw_text(self, Vector2(left, 30), PixelFont._fit(INNATE_LINE % innate_text, w), Palette.INK)
	PixelFont.draw_text(self, Vector2(left, 38), PixelFont._fit(tech_line(research, age), w), Palette.INK)
	PixelFont.draw_text(self, Vector2(left, 46), PixelFont._fit(effect_line(research, age), w), Palette.WOOD[3])
	for i in row_count():
		var label := PixelFont._fit(row_label(research, i), w - 4)
		Hud.paint_button(self, line_rect(view, i), label, row_chosen(research, i), row_locked(research, i))
	Hud.paint_button(self, close_rect(view), CLOSE_LABEL, _pressed == Target.CLOSE, false)
	var mail := mail_rect(view)
	Hud.paint_button(self, mail, MAIL_LABEL, _pressed == Target.MAIL, false)
	if mail_news:
		PixelIcons.draw_scroll(self, mail.position + Vector2(4, 4))
