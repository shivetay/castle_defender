class_name DamagePanel
extends Node2D
## Ekran Zniszczenia z karty Kasztelanii (#711): budynki w odbudowie po ataku PvP (Ruins) z procentem zniszczenia
## i czasem do końca odbudowy, u góry liczba ruin i czas, po którym cały zamek jest cały. „Odbuduj od razu” odbudowuje
## wszystkie za złoto (ADR 0255); wydaje je main. Dotknięcie wiersza zamyka
## ekran i pokazuje budynek na mapie; gdy ruiny się nie mieszczą, Dalej przewija listę. Poza odbudową ekran tylko pokazuje stan.
## Wróć albo dotknięcie pustego miejsca wraca do mapy. Lista liczy się z danych co klatkę (tekst i prostokąty,
## bez tekstur), więc czasy idą na żywo, a odbudowany budynek sam znika.

signal closed
## Gracz dotknął wiersza budynku `id`; ekran już się zamknął.
signal focus_requested(id: int)
## Gracz dotknął „Odbuduj od razu”; ekran zostaje otwarty.
signal rebuild_requested

enum Target { NONE = -1, PANEL = 0, CLOSE = 1, MORE = 2, REBUILD = 3, ROW = 100 }

const TITLE := "Zniszczenia"
const INTACT := "Zamek cały"
const SUMMARY := "Ruiny: %d, zamek cały za %s"
const PERCENT := "zniszczony w %d%%"
const MORE_LABEL := "Dalej"
const REBUILD_LABEL := "Odbuduj od razu"
const REBUILD_W := 120.0

const ROW_H := 13
const ROWS_Y := RankingPanel.LIST_Y + PixelFont.LINE + 2
## Kolumna procentu w wierszu.
const PERCENT_X := 146
const TEXT_GAP := 4

var ruins: Ruins
var grid: BuildGrid
var research: Research
var economy: Economy
var now_ms := 0
## Pierwszy widoczny wiersz (przewijanie Dalej).
var first := 0
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET

var _pressed: int = Target.NONE


func open(r: Ruins, g: BuildGrid, res: Research, e: Economy, now: int) -> void:
	ruins = r
	grid = g
	research = res
	economy = e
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

## Ruiny w chwili `now`: {id, name, percent, time}. Najpierw budynki, a odcinki muru na końcu, bo bywa ich dużo;
## w obu grupach od najbliższej odbudowy, przy remisie według id.
static func rows(r: Ruins, g: BuildGrid, res: Research, now: int) -> Array[Dictionary]:
	var ids: Array[int] = []
	for id: int in r.ends:
		if r.is_ruined(id, now) and g.buildings.has(id):
			ids.append(id)
	ids.sort_custom(func(a: int, b: int) -> bool:
		var wall_a := BuildingTypes.is_wall_line(g.kinds[a])
		if wall_a != BuildingTypes.is_wall_line(g.kinds[b]):
			return not wall_a
		return r.ends[a] < r.ends[b] or (r.ends[a] == r.ends[b] and a < b))
	var out: Array[Dictionary] = []
	for id in ids:
		out.append({
			"id": id,
			"name": BuildingLook.own_name(g.kinds[id], res, g.levels[id]),
			"percent": Lang.t(PERCENT) % r.percent_destroyed(id, now),
			"time": Hud.format_time(r.remaining_ms(id, now)),
		})
	return out


## Nagłówek: liczba ruin i czas do odbudowy ostatniej z nich albo INTACT.
static func summary(r: Ruins, now: int) -> String:
	var count := 0
	var longest := 0
	for id: int in r.ends:
		if r.is_ruined(id, now):
			count += 1
			longest = maxi(longest, r.remaining_ms(id, now))
	return Lang.t(INTACT) if count == 0 else Lang.t(SUMMARY) % [count, Hud.format_time(longest)]


# --- Układ ----------------------------------------------------------------------------------------

static func row_rect(left: float, right: float, slot: int) -> Rect2:
	return Rect2(left + RankingPanel.LIST_INSET, ROWS_Y + slot * ROW_H, right - left - 2 * RankingPanel.LIST_INSET, ROW_H - 1)


## Ile wierszy mieści się na stronie.
static func rows_fit(view: Vector2) -> int:
	return maxi(1, int((RankingPanel.list_bottom(view) - ROWS_Y + 1) / ROW_H))


static func close_rect(view: Vector2, right: float) -> Rect2:
	return Hud.right_corner_rect(view, right)


static func more_rect(view: Vector2, right: float) -> Rect2:
	return Hud.research_rect(view, right)


## „Odbuduj od razu” przy lewej krawędzi, w jednym rzędzie z Dalej i Wróć.
static func rebuild_rect(view: Vector2, left: float) -> Rect2:
	return Rect2(Vector2(left, Hud.row_y(view)), Vector2(REBUILD_W, Hud.BUTTON_SIZE.y))


## Pierwszy wiersz strony po zmianie liczby ruin: `start`, a gdy lista się skróciła, początek ostatniej strony.
static func page_start(start: int, fit: int, count: int) -> int:
	@warning_ignore("integer_division")
	return mini(start, maxi(0, count - 1) / fit * fit)


## Cel pod punktem przy `count` ruinach i stronie od `start`: ROW + miejsce na stronie; Dalej tylko, gdy ruiny
## nie mieszczą się na stronie, a Odbuduj od razu, gdy są ruiny. Dotyk panelu poza wierszami nic nie robi.
static func target_at(p: Vector2, view: Vector2, left: float, right: float, count: int, start: int) -> int:
	if close_rect(view, right).has_point(p):
		return Target.CLOSE
	var fit := rows_fit(view)
	if count > fit and more_rect(view, right).has_point(p):
		return Target.MORE
	if count > 0 and rebuild_rect(view, left).has_point(p):
		return Target.REBUILD
	for slot in mini(fit, count - start):
		if row_rect(left, right, slot).has_point(p):
			return Target.ROW + slot
	return Target.PANEL if RankingPanel.panel_rect(view, left, right).has_point(p) else Target.NONE


func _view() -> Vector2:
	return get_viewport_rect().size if is_inside_tree() else Vector2(320, 180)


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
	var view := _view()
	if touch.position.y < Hud.BAR_H or touch.position.y >= view.y - Hud.BAR_H:
		return
	get_viewport().set_input_as_handled()
	var count := rows(ruins, grid, research, now_ms).size()
	first = page_start(first, rows_fit(view), count)
	var t := target_at(touch.position, view, content_left, content_right, count, first)
	if touch.pressed:
		_pressed = t
		return
	var was := _pressed
	_pressed = Target.NONE
	if t == was:
		if t > Target.PANEL:
			SoundFx.click()
		activate(t)


## Działanie celu (też z testów). Dotknięcie miejsca poza panelem zamyka ekran.
func activate(t: int) -> void:
	match t:
		Target.PANEL:
			pass
		Target.NONE, Target.CLOSE:
			close()
		Target.REBUILD:
			rebuild_requested.emit()
		Target.MORE:
			first = ScoutPanel.next_first(rows(ruins, grid, research, now_ms).size(), rows_fit(_view()), first)
		_:
			var list := rows(ruins, grid, research, now_ms)
			var i := first + t - Target.ROW
			if i < list.size():
				close()
				focus_requested.emit(int(list[i]["id"]))


# --- Rysowanie ------------------------------------------------------------------------------------

func _draw() -> void:
	if ruins == null:
		return
	var view := _view()
	var ta := PixelUi.theme_age
	PixelUi.screen_backdrop(self, Rect2(0, Hud.BAR_H, view.x, view.y - 2 * Hud.BAR_H))
	var box := RankingPanel.panel_rect(view, content_left, content_right)
	PixelUi.panel(self, box, ta)
	PixelUi.ribbon(self, box, Lang.t(TITLE), ta)
	var list := rows(ruins, grid, research, now_ms)
	PixelFont.draw_text(self, Vector2(content_left + RankingPanel.LIST_INSET, RankingPanel.LIST_Y), summary(ruins, now_ms),
			Palette.VALID if list.is_empty() else Palette.THATCH[2])
	var fit := rows_fit(view)
	var from := page_start(first, fit, list.size())
	for slot in mini(fit, list.size() - from):
		_draw_row(row_rect(content_left, content_right, slot), list[from + slot], _pressed == Target.ROW + slot)
	if not list.is_empty():
		var price := Ruins.rebuild_gold(grid.age())
		PixelUi.cost_button(self, rebuild_rect(view, content_left), Lang.t(REBUILD_LABEL), price, EconomyConfig.Res.GOLD, ta,
				_pressed == Target.REBUILD, false, economy.amounts[EconomyConfig.Res.GOLD] < price)
	if list.size() > fit:
		PixelUi.framed_button(self, more_rect(view, content_right), Lang.t(MORE_LABEL), ta, _pressed == Target.MORE, false)
	PixelUi.action_button(self, close_rect(view, content_right), PixelIcons.ACTION_BACK, Lang.t(StatsPanel.CLOSE_LABEL), ta,
			_pressed == Target.CLOSE, false)


func _draw_row(r: Rect2, row: Dictionary, pressed: bool) -> void:
	draw_rect(r, Palette.WOOD[2] if pressed else Palette.WOOD[1])
	var at := r.position + Vector2(3, 2)
	PixelFont.draw_text(self, at, row["name"] as String, Palette.INK)
	PixelFont.draw_text(self, Vector2(r.position.x + PERCENT_X, at.y), row["percent"] as String, Palette.THATCH[2])
	PixelFont.draw_right(self, r.end.x - 3, at.y, row["time"] as String, Palette.INK)
