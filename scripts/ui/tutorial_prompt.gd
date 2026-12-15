class_name TutorialPrompt
extends Node2D
## Okno z pytaniem o samouczek (#251) na przyciemnionym zamku: pojawia się raz, po onboardingu (albo
## przy pierwszym uruchomieniu nowej wersji), dopóki gracz nie odpowie. „Prowadź” zostawia cele
## i podświetlenia, „Wyłącz” chowa je. Wybór trafia do profilu, a zmienić go można w Ustawieniach.
## Wyłączenie kończy ochronę nowego gracza (#1124), więc „Wyłącz” pokazuje najpierw ostrzeżenie i pyta drugi raz.
## Okno samo obsługuje dotyk, więc nic nie trafia do kamery ani do HUD.

## `keep`: gracz zostawił samouczek włączony.
signal answered(keep: bool)

enum Target { NONE = -1, KEEP, TURN_OFF }

const BUTTON_SIZE := Vector2(96, 16)
const GAP := 4
const TEXT_Y := 40
const LINES: Array[String] = [
	"Samouczek podświetli, co dotknąć,",
	"żeby postawić Kwatery i wyszkolić",
	"pierwszych żołnierzy.",
]
## Ostrzeżenie o utracie ochrony (#1124, ADR 0166).
const WARNING_LINES: Array[String] = [
	"Stracisz 24 h ochrony przed atakami",
	"innych graczy. Ponowne włączenie",
	"samouczka jej nie przywróci.",
]
const QUESTION := "Wyłączyć samouczek?"
const LABELS := {
	Target.KEEP: "Nie, prowadź",
	Target.TURN_OFF: "Tak, wyłącz",
}
const LATER_NOTE := "Zmienisz to w Ustawieniach"

## Gracz ma ochronę do stracenia (albo stan jest nieznany): przed wyłączeniem stoi ostrzeżenie.
var warn_protection := true
## Na ekranie stoi ostrzeżenie o utracie ochrony.
var warning := false
var _pressed: int = Target.NONE


func open() -> void:
	visible = true
	warning = false
	_pressed = Target.NONE
	queue_redraw()


## Przyciski od góry. Przy ostrzeżeniu kolejność się odwraca, żeby podwójne dotknięcie „Wyłącz” trafiło
## w zostawienie samouczka, a nie w zgodę.
static func targets(warned: bool = false) -> Array[int]:
	if warned:
		return [Target.TURN_OFF, Target.KEEP] as Array[int]
	return [Target.KEEP, Target.TURN_OFF] as Array[int]


static func question_y() -> int:
	return TEXT_Y + LINES.size() * PixelFont.LINE + 4


## Przyciski wyśrodkowane w poziomie, jeden pod drugim, pod pytaniem (całe piksele).
static func button_rects(view: Vector2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var x := floorf((view.x - BUTTON_SIZE.x) / 2.0)
	var y := question_y() + PixelFont.LINE + 6
	for i in targets().size():
		out.append(Rect2(Vector2(x, y + i * (BUTTON_SIZE.y + GAP)), BUTTON_SIZE))
	return out


static func target_at(p: Vector2, view: Vector2, warned: bool = false) -> int:
	var i := Hud.hit(button_rects(view), p)
	return targets(warned)[i] if i >= 0 else Target.NONE


func activate(t: int) -> void:
	if t == Target.NONE:
		return
	if t == Target.TURN_OFF and warn_protection and not warning:
		warning = true
		queue_redraw()
		return
	visible = false
	answered.emit(t == Target.KEEP)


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
	var t := target_at(touch.position, get_viewport_rect().size, warning)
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


func _draw() -> void:
	var view := get_viewport_rect().size
	PixelUi.dim(self, Rect2(Vector2.ZERO, view), PixelUi.DIM_PANEL)
	PixelFont.draw_centered(self, Rect2(0, 24, view.x, 10), Lang.t("Samouczek").to_upper(), Palette.THATCH[2])
	PixelUi.divider(self, floorf(view.x / 2.0), 36)
	var lines := WARNING_LINES if warning else LINES
	for i in lines.size():
		PixelFont.draw_centered(self, Rect2(0, TEXT_Y + i * PixelFont.LINE, view.x, 10), Lang.t(lines[i]),
				Palette.ACCENT if warning else Palette.INK)
	PixelFont.draw_centered(self, Rect2(0, question_y(), view.x, 10), Lang.t(QUESTION), Palette.THATCH[2])
	var rects := button_rects(view)
	var ts := targets(warning)
	for i in rects.size():
		Hud.paint_button(self, rects[i], Lang.t(LABELS[ts[i]] as String), _pressed == ts[i], false)
	if not warning:
		PixelFont.draw_centered(self, Rect2(0, rects[-1].end.y + 4, view.x, 10), Lang.t(LATER_NOTE), Palette.WOOD[3])
