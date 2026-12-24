class_name BotPicker
extends Node2D
## Wybór celu Wyprawy (#26, #230): siatka 5×4 z 20 zamkami-botami jednej epoki w panelu epoki z tytułem
## na wstędze (#673), epokę zmieniają zakładki nad prawym rogiem panelu, tylko do epoki gracza (#562, ADR 0052; otwiera się na epoce wybranego celu). Kafelek: numer w epoce, zdobyty
## z ptaszkiem w lewym górnym rogu, dostępny jasno, zablokowany przygaszony z kłódką. Pod siatką, za listwą, nazwa, trudność w epoce,
## epoka i załoga. Planuj otwiera plan ataku na wybranym zamku (#312),
## Wróć wraca do ekranu 3 celów. Kolejny zamek odblokowuje się po zdobyciu poprzedniego; zdobyte
## można atakować znowu. Panel sam obsługuje dotyk, więc nic nie trafia do kamery ani do HUD.

signal target_chosen(index: int)
signal closed

enum Target { NONE = -1, PLAN = 1, CLOSE = 2, TAB = 50, TILE = 100 }

## Kampania (#673): ten sam napis co na przycisku ekranu celów.
const TITLE := "Kampania"
const COLS := 5
const TAB_W := 18
const TAB_H := 12
## Odstęp zakładek epok: sześć mieści się obok wstęgi z tytułem w 320 px (#1092).
const TAB_GAP := 2
const TILE_H := 14
const GAP := 3
## Górna krawędź panelu: zakładki stoją na niej, wstęga z tytułem wystaje nad nią.
const PANEL_TOP := Hud.BAR_H + 15
## Kafelki od ramki panelu o 2 px, a opis o PixelUi.PANEL_PAD.
const TILE_INSET := PixelUi.PANEL_BORDER + 2
const GRID_Y := PANEL_TOP + PixelUi.RIBBON_H - PixelUi.RIBBON_RISE + 3
## Listwa między siatką a opisem.
const RULE_Y := GRID_Y + 4 * (TILE_H + GAP) - GAP + 2
const DETAIL_Y := RULE_Y + 4
## Ptaszek zdobytego (lewy górny róg kafelka, jak w Badaniach).
const CHECK_MARK := ResearchPanel.CHECK_MARK
const PLAN_LABEL := "Planuj"
const CLOSE_LABEL := "Wróć"
const LOCKED_TEXT := "Zablokowany: najpierw zdobądź poprzedni"

## Ile zamków gracz zdobył po kolei (odblokowuje następny).
var beaten := 0
var selected := 0
## Epoka pokazana w siatce.
var age_tab := 0
## Epoka gracza: zakładki i zamki tylko do niej (#562).
var player_age: int = BotRoster.AGES - 1
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET

## Przycisk do podświetlenia przez samouczek (#57, TutorialHints): Target albo NONE.
var hint_target: int = Target.NONE
var _pressed: int = Target.NONE


func open(beaten_count: int, target: int, current_age: int = BotRoster.AGES - 1) -> void:
	beaten = beaten_count
	player_age = clampi(current_age, 0, BotRoster.AGES - 1)
	var last := BotRoster.last_visible(beaten, player_age)
	selected = target if target >= 0 and target <= last else last
	age_tab = BotRoster.age_of(selected)
	visible = true
	_pressed = Target.NONE
	if is_inside_tree():
		fit_bounds(get_viewport_rect().size, Hud.safe_area_in_view(get_viewport()))
	queue_redraw()


func close() -> void:
	visible = false
	closed.emit()


func _process(_delta: float) -> void:
	if not visible:
		return
	fit_bounds(get_viewport_rect().size, Hud.safe_area_in_view(get_viewport()))
	if hint_target != Target.NONE:
		queue_redraw()  # puls ramki samouczka (#57)


## Granice treści z widoku `view` i strefy bezpiecznej `safe`. Zmiana przerysowuje panel (#489:
## bez tego pierwsze rysowanie szło z 320 px i na szerszym ekranie lista była wąska). Zwraca,
## czy granice się zmieniły.
func fit_bounds(view: Vector2, safe: Rect2) -> bool:
	var bounds := Hud.content_bounds(view, safe)
	if bounds.x == content_left and bounds.y == content_right:
		return false
	content_left = bounds.x
	content_right = bounds.y
	queue_redraw()
	return true


## Kafelki jednej epoki (BotRoster.COUNT_PER_AGE); kafelek `k` to zamek first_of_age(epoka) + k.
static func tile_rects(left: float, right: float) -> Array[Rect2]:
	var x0 := left + TILE_INSET
	var w := floorf((right - left - 2 * TILE_INSET - (COLS - 1) * GAP) / COLS)
	var out: Array[Rect2] = []
	for i in BotRoster.COUNT_PER_AGE:
		@warning_ignore("integer_division")
		var row := i / COLS
		out.append(Rect2(x0 + (i % COLS) * (w + GAP), GRID_Y + row * (TILE_H + GAP), w, TILE_H))
	return out


## Panel siatki i opisu: od PANEL_TOP do 3 px nad przyciskami, na szerokość treści.
static func panel_rect(view: Vector2, left: float, right: float) -> Rect2:
	return Rect2(left, PANEL_TOP, right - left, Hud.row_y(view) - 3 - PANEL_TOP)


## Szerokość opisu zamku w panelu.
static func detail_width(left: float, right: float) -> int:
	return int(right - left) - 2 * PixelUi.PANEL_PAD


## Zakładki epok I … `player_age` na górnej krawędzi panelu, wyrównane do jego prawego rogu
## (od rogu odsunięte o PANEL_BORDER, żeby nie przykrywały nitu).
static func tab_rects(right: float, player_age: int = BotRoster.AGES - 1) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var n := clampi(player_age, 0, BotRoster.AGES - 1) + 1
	for age in n:
		var x := right - PixelUi.PANEL_BORDER - (n - age) * (TAB_W + TAB_GAP) + TAB_GAP
		out.append(Rect2(x, PANEL_TOP - TAB_H, TAB_W, TAB_H))
	return out


static func plan_rect(view: Vector2, right: float) -> Rect2:
	return Hud.research_rect(view, right)


static func close_rect(view: Vector2, right: float) -> Rect2:
	return Hud.right_corner_rect(view, right)


static func target_at(p: Vector2, view: Vector2, left: float, right: float, player_age: int = BotRoster.AGES - 1) -> int:
	if plan_rect(view, right).has_point(p):
		return Target.PLAN
	if close_rect(view, right).has_point(p):
		return Target.CLOSE
	var tabs := tab_rects(right, player_age)
	for age in tabs.size():
		if tabs[age].has_point(p):
			return Target.TAB + age
	var tiles := tile_rects(left, right)
	for i in tiles.size():
		if tiles[i].has_point(p):
			return Target.TILE + i
	return Target.NONE


## Komunikat po zdobyciu: odblokowany zamek `i`, np. „Odblokowany: 2. Bobrowa Wola”, a pierwszy
## zamek nowej epoki z jej numerem.
static func unlock_text(i: int) -> String:
	var text := Lang.t("Odblokowany:") + " " + BotRoster.title(i)
	if BotRoster.rank_of(i) == 0 and BotRoster.age_of(i) > 0:
		text += " " + Lang.t("(epoka %s)") % BotRoster.age_name(BotRoster.age_of(i))
	return text


## Linie opisu zamku `i`: [tekst, kolor]. Nazwa z numerem, trudność z epoką i stanem, załoga
## (zawinięta do `width` px, najwyżej 2 wiersze). Gdy kampania czeka na epokę gracza `player_age`
## (#562), ostatni wiersz mówi, od której epoki są kolejne zamki.
static func detail_lines(i: int, beaten_count: int, width: int, player_age: int = BotRoster.AGES - 1) -> Array:
	var state := Lang.t("zdobyty") if BotRoster.is_beaten(i, beaten_count) else Lang.t("cel")
	if not BotRoster.is_unlocked(i, beaten_count):
		state = Lang.t("zablokowany")
	var out: Array = [
		[BotRoster.title(i), Palette.INK],
		[Lang.t("Trudność %d/%d, epoka %s, %s") % [BotRoster.rank_of(i) + 1, BotRoster.COUNT_PER_AGE,
				BotRoster.age_name(BotRoster.age_of(i)), state], Palette.THATCH[2]],
	]
	for line in PixelFont.wrap(Lang.t("Załoga:") + " " + BotRoster.defenders_text(i), width, 2):
		out.append([line, Palette.WOOD[3]])
	if not BotRoster.is_unlocked(i, beaten_count):
		out[-1] = [Lang.t(LOCKED_TEXT), Palette.ACCENT]
	var wait := BotRoster.wait_text(beaten_count, player_age)
	if not wait.is_empty():
		out[-1] = [wait, Palette.ACCENT]
	return out


## Zamek zaznaczany po przejściu na zakładkę `age`: dotychczasowy, gdy jest w tej epoce, inaczej
## najwyższy odblokowany w niej, a w całkiem zablokowanej epoce jej pierwszy zamek.
static func select_in_age(age: int, current: int, beaten_count: int) -> int:
	if BotRoster.age_of(current) == age:
		return current
	var first := BotRoster.first_of_age(age)
	return clampi(BotRoster.last_unlocked(beaten_count), first, first + BotRoster.COUNT_PER_AGE - 1)


func _activate(t: int) -> void:
	if t >= Target.TILE:
		selected = BotRoster.first_of_age(age_tab) + t - Target.TILE
	elif t >= Target.TAB:
		age_tab = t - Target.TAB
		selected = select_in_age(age_tab, selected, beaten)
	elif t == Target.PLAN:
		if BotRoster.is_unlocked(selected, beaten):
			target_chosen.emit(selected)
	elif t == Target.CLOSE:
		close()
	queue_redraw()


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
	var view := get_viewport_rect().size
	if touch.position.y < Hud.BAR_H or touch.position.y >= view.y - Hud.BAR_H:
		return
	get_viewport().set_input_as_handled()
	var t := target_at(touch.position, view, content_left, content_right, player_age)
	if touch.pressed:
		_pressed = t
		queue_redraw()
		return
	var was := _pressed
	_pressed = Target.NONE
	if was != Target.NONE and t == was:
		SoundFx.click()
		_activate(was)
	queue_redraw()


# --- Rysowanie ---------------------------------------------------------------------------------

func _draw() -> void:
	var view := get_viewport_rect().size
	var age := PixelUi.theme_age
	PixelUi.screen_backdrop(self, Rect2(0, Hud.BAR_H, view.x, view.y - 2 * Hud.BAR_H))
	var box := panel_rect(view, content_left, content_right)
	PixelUi.panel(self, box, age)
	var tabs := tab_rects(content_right, player_age)
	for a in tabs.size():
		PixelUi.tab(self, tabs[a], BotRoster.age_name(a), age, a == age_tab, _pressed == Target.TAB + a)
	PixelUi.ribbon(self, box, Lang.t(TITLE), age, true)
	var tiles := tile_rects(content_left, content_right)
	var first := BotRoster.first_of_age(age_tab)
	for k in tiles.size():
		_draw_tile(tiles[k], first + k, Target.TILE + k)
	PixelUi.divider_line(self, box.position.x + PixelUi.PANEL_BORDER, box.end.x - PixelUi.PANEL_BORDER, RULE_Y)
	var y := DETAIL_Y
	var x := content_left + PixelUi.PANEL_PAD
	for line: Array in detail_lines(selected, beaten, detail_width(content_left, content_right), player_age):
		PixelFont.draw_text(self, Vector2(x, y), line[0] as String, line[1] as Color)
		y += PixelFont.LINE + 1
	PixelUi.action_button(self, plan_rect(view, content_right), PixelIcons.ACTION_PLAN, Lang.t(PLAN_LABEL), age,
			_pressed == Target.PLAN, not BotRoster.is_unlocked(selected, beaten), true, hint_target == Target.PLAN)
	PixelUi.action_button(self, close_rect(view, content_right), PixelIcons.ACTION_BACK, Lang.t(CLOSE_LABEL), age,
			_pressed == Target.CLOSE, false, false, hint_target == Target.CLOSE)
	var hint := hint_rect(hint_target, view, content_left, content_right, player_age)
	if hint.has_area():
		TutorialHints.draw_frame(self, hint, Time.get_ticks_msec())


## Prostokąt celu `t` do podświetlenia przez samouczek (#57): zakładka epoki, kafelek albo Planuj; pusty dla reszty.
static func hint_rect(t: int, view: Vector2, left: float, right: float, player_age: int) -> Rect2:
	if t == Target.PLAN:
		return plan_rect(view, right)
	var tiles := tile_rects(left, right)
	if t >= Target.TILE:
		return tiles[t - Target.TILE] if t - Target.TILE < tiles.size() else Rect2()
	var tabs := tab_rects(right, player_age)
	if t >= Target.TAB and t - Target.TAB < tabs.size():
		return tabs[t - Target.TAB]
	return Rect2()


## Kafelek zamku w ramce epoki (#673): wybrany wciśnięty z obrysem INK, zdobyty z ptaszkiem, zablokowany
## ciemny z przygaszonym numerem i kłódką w prawym dolnym rogu.
func _draw_tile(r: Rect2, i: int, target: int) -> void:
	var unlocked := BotRoster.is_unlocked(i, beaten)
	var active := i == selected or _pressed == target
	PixelUi.frame(self, r, PixelUi.theme_age, active, not unlocked and not active)
	if i == selected:
		CastleView.draw_frame(self, Rect2i(r), Palette.INK)
	if BotRoster.is_beaten(i, beaten):
		PixelUi.mark(self, r.position + Vector2(2, 2), CHECK_MARK, Palette.VALID)
	PixelFont.draw_centered(self, r, str(BotRoster.rank_of(i) + 1), Palette.INK if unlocked else Palette.WOOD[2])
	if not unlocked:
		PixelIcons.draw_lock(self, Vector2(r.end.x - PixelIcons.RES_SIZE - 2, r.position.y + 3))
