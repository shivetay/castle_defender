class_name NewSeasonPanel
extends Node2D
## Ekran „Nowy sezon” (#640, ADR 0110): po zalogowaniu, gdy serwer wyzerował zamek na start sezonu (#813). Na całym
## ekranie panel w ramce epoki z numerem sezonu na wstędze, wynikiem poprzedniego sezonu z odznaką ligi i nagrodami
## z drabinki (albo powitaniem i skrzynią powitalną), końcem nowego sezonu i przyciskiem „Zaczynam”. Dopiero on
## kasuje zamek na telefonie (main). Stan sezonu dochodzi z serwera (SeasonState); zanim przyjdzie, panel mówi, że
## wczytuje wyniki. Łapie wszystkie dotknięcia, więc nic nie trafia do mapy ani HUD.

## Gracz dotknął „Zaczynam”.
signal accepted

const WIDTH := 266
const PANEL_TOP := Hud.BAR_H + 15
const LINE_H := PixelFont.LINE + 1
const START_W := 64
const BADGE_GAP := 2
const LOADING := "Wczytuję wyniki sezonu"

## Numer sezonu, który się zaczyna (z serwera, #813).
var number := 0
var state: SeasonState = null

var _pressed := false


func open(season_number: int, season_state: SeasonState) -> void:
	number = season_number
	state = season_state
	_pressed = false
	visible = true
	queue_redraw()


func set_state(season_state: SeasonState) -> void:
	if season_state != null:
		state = season_state
		queue_redraw()


# --- Układ (bez stanu, testy) ------------------------------------------------------------------

static func box_rect(view: Vector2) -> Rect2:
	return Rect2(floorf((view.x - WIDTH) / 2), PANEL_TOP, WIDTH, Hud.row_y(view) - 3 - PANEL_TOP)


## „Zaczynam” na środku rzędu przycisków, z dala od krawędzi ekranu.
static func start_rect(view: Vector2) -> Rect2:
	return Rect2(floorf((view.x - START_W) / 2), Hud.row_y(view), START_W, Hud.BUTTON_SIZE.y)


## Pierwsza linia treści pod wstęgą.
static func first_line_y() -> float:
	return PANEL_TOP + PixelUi.RIBBON_H - PixelUi.RIBBON_RISE + 3


## Szerokość tekstu w panelu.
static func text_width() -> int:
	return WIDTH - 2 * (PixelUi.PANEL_BORDER + PixelUi.PANEL_PAD)


## Ile linii mieści się w panelu.
static func max_lines(view: Vector2) -> int:
	var box := box_rect(view)
	return int((box.end.y - PixelUi.PANEL_BORDER - first_line_y()) / LINE_H)


## Linie panelu: [tekst, kolor, odznaka ligi albo -1]. Nagłówek z ligą poprzedniego sezonu, nagrody, koniec sezonu
## i zdanie o nowym zamku; bez stanu z serwera tylko „wczytuję”.
static func lines(season_state: SeasonState, season_number: int) -> Array:
	var out: Array = []
	if season_state == null:
		out.append([LOADING, Palette.WOOD[3], -1])
	else:
		var badge := season_state.prev_league if season_state.has_prev else -1
		out.append([SeasonText.new_season_header(season_state, season_number), Palette.THATCH[2], badge])
		for line in SeasonText.new_season_lines(season_state, season_number):
			out.append([line, Palette.INK, -1])
	out.append([SeasonText.NEW_SEASON_RESET, Palette.WOOD[3], -1])
	return out


# --- Dotyk -------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not visible:
		return
	get_viewport().set_input_as_handled()
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	var hit := start_rect(get_viewport_rect().size).has_point(touch.position)
	if touch.pressed:
		_pressed = hit
		queue_redraw()
		return
	var was := _pressed
	_pressed = false
	queue_redraw()
	if was and hit:
		SoundFx.click()
		visible = false
		accepted.emit()


# --- Rysowanie ---------------------------------------------------------------------------------

func _draw() -> void:
	var view := get_viewport_rect().size
	var ta := PixelUi.theme_age
	PixelUi.screen_backdrop(self, Rect2(Vector2.ZERO, view))
	var box := box_rect(view)
	PixelUi.panel(self, box, ta)
	PixelUi.ribbon(self, box, SeasonText.new_season_title(number), ta, true)
	var x := box.position.x + PixelUi.PANEL_BORDER + PixelUi.PANEL_PAD
	var y := first_line_y()
	var all := lines(state, number)
	for i in mini(all.size(), max_lines(view)):
		var line := all[i] as Array
		var at := Vector2(x, y)
		if line[2] as int >= 0:
			PixelIcons.draw_league_badge(self, at, line[2] as int)
			at.x += PixelIcons.LEAGUE_BADGE_SIZE.x + BADGE_GAP
		PixelFont.draw_text(self, at, line[0] as String, line[1] as Color)
		y += LINE_H
	PixelUi.accent_button(self, start_rect(view), SeasonText.NEW_SEASON_START, ta, _pressed)
