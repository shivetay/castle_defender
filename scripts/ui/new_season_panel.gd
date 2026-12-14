class_name NewSeasonPanel
extends Node2D
## Ekran „Nowy sezon” (#640, ADR 0111): po zalogowaniu, gdy serwer wyzerował zamek na start sezonu (#813). Na całym
## ekranie panel w ramce epoki z numerem sezonu na wstędze, wynikiem poprzedniego sezonu z odznaką ligi i nagrodami
## z drabinki (albo powitaniem i skrzynią powitalną), końcem nowego sezonu i przyciskiem „Zaczynam”. Dopiero on
## kasuje zamek na telefonie (main). Stan sezonu dochodzi z serwera (SeasonState); zanim przyjdzie, panel mówi, że
## wczytuje wyniki. Łapie wszystkie dotknięcia, więc nic nie trafia do mapy ani HUD.
## Władcy (#871, ADR 0112): pod wynikami linia o drafcie poprzedniego sezonu. Gracz z odblokowanymi władcami po „Dalej”
## wybiera władcę na sezon (Kasztelan zaznaczony); „Zaczynam” wysyła wybór na serwer i czeka na odpowiedź.
## Wygląd (#60, ADR 0158): gracz z zestawem portretu albo ozdobą na końcu dostaje stronę „Wygląd władcy” z tym samym
## wyborem co na ekranie wyglądu (RulerLook); dopiero „Zaczynam” na niej zaczyna sezon.

## Gracz zaczyna sezon (po wyborze władcy, gdy był).
signal accepted
## Gracz wybrał władcę na sezon; main wysyła wybór i odpowiada przez choose_done.
signal ruler_picked(ruler: String)
## Wybór wyglądu do wysłania (#60, treść z TreasuryNet.portrait_request albo ornament_request).
signal look_pick_requested(body: Dictionary)

enum Page { RESULTS, CHOOSE, LOOK }

const WIDTH := 266
const PANEL_TOP := Hud.BAR_H + 15
const LINE_H := PixelFont.LINE + 1
const START_W := 64
const BADGE_GAP := 2
const LOADING := "Wczytuję wyniki sezonu"
const NEXT := "Dalej"
const BUSY := "..."

## Numer sezonu, który się zaczyna (z serwera, #813).
var number := 0
var state: SeasonState = null
## Władcy gracza z serwera (#871); null, zanim przyjdą.
var rulers: RulerNet.State = null
var page: int = Page.RESULTS
var selected := Rulers.DEFAULT
## Wybór czeka na serwer.
var busy := false
var status := ""
## Wybór wyglądu (#60): stan Skarbca, władca w podglądzie, połączenie.
var look := RulerLook.new()

var _pressed := false
var _pressed_pick := -1
var _pressed_look: int = RulerLook.Target.NONE


func open(season_number: int, season_state: SeasonState) -> void:
	number = season_number
	state = season_state
	page = Page.RESULTS
	selected = Rulers.DEFAULT
	busy = false
	status = ""
	_pressed = false
	_pressed_pick = -1
	_pressed_look = RulerLook.Target.NONE
	visible = true
	queue_redraw()


func set_state(season_state: SeasonState) -> void:
	if season_state != null:
		state = season_state
		queue_redraw()


func set_rulers(rulers_state: RulerNet.State) -> void:
	if rulers_state != null:
		rulers = rulers_state
		queue_redraw()


## Czy gracz wybiera władcę przed startem: serwer nie ma wyboru, a gracz ma odblokowanych władców.
func wants_choice() -> bool:
	return rulers != null and rulers.can_choose()


## Czy na końcu jest strona „Wygląd władcy”: gracz ma zestaw portretu albo ozdobę.
func wants_look() -> bool:
	return look.has_items()


func choices() -> Array[String]:
	return rulers.choices() if rulers != null else [Rulers.DEFAULT] as Array[String]


func start_label() -> String:
	if busy:
		return BUSY
	var more := (page == Page.RESULTS and (wants_choice() or wants_look())) or (page == Page.CHOOSE and wants_look())
	return Lang.t(NEXT) if more else Lang.t(SeasonText.NEW_SEASON_START)


## Odpowiedź serwera na wybór władcy: sukces (albo wybór już zapisany wcześniej) zaczyna sezon albo przechodzi do
## wyglądu, inny błąd zostaje na ekranie i „Zaczynam” spróbuje jeszcze raz.
func choose_done(error: String) -> void:
	busy = false
	if error.is_empty() or error == "ruler_chosen":
		if wants_look():
			_open_look(selected)
		else:
			finish()
		return
	status = RulerNet.error_text(error)
	queue_redraw()


func finish() -> void:
	visible = false
	accepted.emit()


func _start() -> void:
	if busy:
		return
	if page == Page.RESULTS and wants_choice():
		page = Page.CHOOSE
		queue_redraw()
	elif page == Page.CHOOSE:
		busy = true
		status = ""
		queue_redraw()
		ruler_picked.emit(selected)
	elif page == Page.RESULTS and wants_look():
		_open_look(rulers.locked_fix() if rulers != null else Rulers.DEFAULT)
	else:
		finish()


## Strona „Wygląd władcy” z władcą `ruler` w podglądzie.
func _open_look(ruler: String) -> void:
	look.ruler = ruler
	look.reset_focus()
	page = Page.LOOK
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
## Pod wynikami linia o drafcie władców poprzedniego sezonu (#871), gdy gracz w nim był.
static func lines(season_state: SeasonState, season_number: int, rulers_state: RulerNet.State = null) -> Array:
	var out: Array = []
	if season_state == null:
		out.append([Lang.t(LOADING), Palette.WOOD[3], -1])
	else:
		var badge := season_state.prev_league if season_state.has_prev else -1
		out.append([SeasonText.new_season_header(season_state, season_number), Palette.THATCH[2], badge])
		for line in SeasonText.new_season_lines(season_state, season_number):
			out.append([line, Palette.INK, -1])
	if rulers_state != null:
		var prev := season_state.prev_season if season_state != null and season_state.has_prev else season_number - 1
		var draft := rulers_state.draft_line(prev)
		if not draft.is_empty():
			out.append([draft, Palette.THATCH[2], -1])
	out.append([Lang.t(SeasonText.NEW_SEASON_RESET), Palette.WOOD[3], -1])
	return out


## Treść strony „Wygląd władcy” (RulerLook.AREA) pod wstęgą, na środku panelu.
static func look_area(view: Vector2) -> Rect2:
	return Rect2(floorf((view.x - RulerLook.AREA.x) / 2), first_line_y(), RulerLook.AREA.x, RulerLook.AREA.y)


## Portrety na stronie wyboru władcy, pod linią podpowiedzi.
static func pick_rects(view: Vector2, count: int) -> Array[Rect2]:
	return SeasonRulerPanel.pick_rects(view.x / 2.0, first_line_y() + LINE_H + 3, count)


## Pierwsza linia pod portretami (nazwa i perk zaznaczonego władcy).
static func info_y(view: Vector2) -> float:
	return pick_rects(view, 1)[0].end.y + 5


# --- Dotyk -------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not visible:
		return
	get_viewport().set_input_as_handled()
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	var view := get_viewport_rect().size
	var hit := start_rect(view).has_point(touch.position)
	var pick := pick_at(touch.position, view)
	var tile := look.target_at(touch.position, look_area(view)) if page == Page.LOOK else RulerLook.Target.NONE
	if touch.pressed:
		_pressed = hit
		_pressed_pick = pick
		_pressed_look = tile
		queue_redraw()
		return
	var was := _pressed
	var was_pick := _pressed_pick
	var was_look := _pressed_look
	_pressed = false
	_pressed_pick = -1
	_pressed_look = RulerLook.Target.NONE
	queue_redraw()
	if was and hit:
		SoundFx.click()
		_start()
	elif was_look != RulerLook.Target.NONE and was_look == tile:
		SoundFx.click()
		var body := look.tap(tile)
		if not body.is_empty():
			look_pick_requested.emit(body)
	elif was_pick >= 0 and was_pick == pick and not busy:
		SoundFx.click()
		selected = choices()[pick]
		status = ""


## Portret pod punktem `p` na stronie wyboru; -1 poza nimi.
func pick_at(p: Vector2, view: Vector2) -> int:
	if page != Page.CHOOSE:
		return -1
	var rects := pick_rects(view, choices().size())
	for i in rects.size():
		if rects[i].has_point(p):
			return i
	return -1


# --- Rysowanie ---------------------------------------------------------------------------------

func _draw() -> void:
	var view := get_viewport_rect().size
	var ta := PixelUi.theme_age
	PixelUi.screen_backdrop(self, Rect2(Vector2.ZERO, view))
	var box := box_rect(view)
	PixelUi.panel(self, box, ta)
	PixelUi.ribbon(self, box, SeasonText.new_season_title(number), ta, true)
	if page == Page.CHOOSE:
		_draw_choose(view)
	elif page == Page.LOOK:
		look.draw(self, look_area(view), _pressed_look)
	else:
		_draw_results(view, box)
	PixelUi.accent_button(self, start_rect(view), start_label(), ta, _pressed)


func _draw_choose(view: Vector2) -> void:
	PixelFont.draw_centered(self, Rect2(0, first_line_y(), view.x, PixelFont.LINE), Lang.t(SeasonRulerPanel.CHOOSE_HINT),
			Palette.WOOD[3])
	SeasonRulerPanel.draw_pick(self, pick_rects(view, choices().size()), choices(), selected, _pressed_pick)
	SeasonRulerPanel.draw_ruler_info(self, view, info_y(view), selected, text_width())
	if not status.is_empty():
		PixelFont.draw_centered(self, Rect2(0, info_y(view) + 2 * LINE_H + 2, view.x, PixelFont.LINE),
				PixelFont._fit(status, text_width()), Palette.ACCENT)


func _draw_results(view: Vector2, box: Rect2) -> void:
	var x := box.position.x + PixelUi.PANEL_BORDER + PixelUi.PANEL_PAD
	var y := first_line_y()
	var all := lines(state, number, rulers)
	for i in mini(all.size(), max_lines(view)):
		var line := all[i] as Array
		var at := Vector2(x, y)
		if line[2] as int >= 0:
			PixelIcons.draw_league_badge(self, at, line[2] as int)
			at.x += PixelIcons.LEAGUE_BADGE_SIZE.x + BADGE_GAP
		PixelFont.draw_text(self, at, line[0] as String, line[1] as Color)
		y += LINE_H
