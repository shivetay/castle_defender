class_name ArmyPicker
extends Node2D
## Skład wyprawy (#653, #659, ADR 0063): po „Planuj” na ekranie celów gracz zaznacza oddziały, które idą
## do ataku. Lista ma wszystkie oddziały poza garnizonem Dworu i zwiadem. W ramkach epoki (#673): panel ze wstęgą
## i mieczem, oddziały jako kafelki w 2 kolumnach (ikona klasy, nazwa, liczba), zaznaczony jasny z ptaszkiem,
## a dotknięcie zaznacza albo odznacza oddział. Zaznaczenie ponad limit epoki, armii albo żywności
## (AttackPick.limit_of) nie przechodzi i daje komunikat w pasku. Pod panelem trzy limity z ikonami (oddziały,
## jednostki, żywność; pełny limit na czerwono), Dalej w kolorze proporców oddaje skład (w PvP dopiero wtedy rusza
## start ataku na serwerze), a Wróć (strzała) wraca do wyboru celu. Przy wielu oddziałach strzałki z paskiem
## przewijają listę o rząd. Panel sam obsługuje dotyk, więc nic nie trafia do kamery ani do HUD.
@warning_ignore_start("integer_division")

signal confirmed(ids: Array[int])
signal closed
signal hint(message: String)

enum Target { NONE = -1, NEXT = 1, CLOSE = 2, UP = 3, DOWN = 4, ROW = 100 }

const TITLE := "Skład wyprawy"
const COLS := 2
const TILE_H := 16
const GAP := 3
## Panel pod górnym paskiem (wstęga wystaje RIBBON_RISE nad niego), kafelki pod wstęgą.
const PANEL_OUT := BuildPanel.PANEL_OUT
const PANEL_TOP := Hud.BAR_H + PixelUi.RIBBON_RISE + 4
const LIST_Y := PANEL_TOP + PixelUi.RIBBON_H - PixelUi.RIBBON_RISE + 4
## Strzałki przewijania 12×12 z paskiem między nimi (jak Kolejka).
const ARROW := 12
const SCROLLBAR_W := 2
## Limity pod panelem: ikona, liczba „2/3”, odstęp do następnego.
const LIMIT_GAP := 8
const NEXT_LABEL := "Dalej"
const CLOSE_LABEL := "Wróć"
const HINT := "Zaznacz oddziały do ataku"
const EMPTY_HINT := "Zaznacz co najmniej jeden oddział"

var recruitment: Recruitment
## Oddziały do wyboru (id w kolejności zamku).
var ids: Array[int] = []
## Zaznaczone oddziały.
var picked: Array[int] = []
## Limity zamku: AttackPick.caps.
var limits: Array[int] = [0, 0, 0]
## Pierwszy widoczny rząd kafelków (przewijanie strzałkami).
var first_row := 0
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET

var _pressed: int = Target.NONE


## Otwiera listę oddziałów `available` z zaznaczonymi `selected` w limitach `caps` (AttackPick.caps).
func open(rec: Recruitment, available: Array[int], selected: Array[int], caps: Array[int]) -> void:
	recruitment = rec
	ids = available.duplicate()
	picked = []
	for id in ids:
		if selected.has(id):
			picked.append(id)
	limits = caps.duplicate()
	first_row = 0
	visible = true
	_pressed = Target.NONE
	if is_inside_tree():
		fit_bounds(get_viewport_rect().size, Hud.safe_area_in_view(get_viewport()))
	hint.emit(HINT)
	queue_redraw()


func close() -> void:
	visible = false
	closed.emit()


func _process(_delta: float) -> void:
	if not visible:
		return
	fit_bounds(get_viewport_rect().size, Hud.safe_area_in_view(get_viewport()))


## Granice treści z widoku `view` i strefy bezpiecznej `safe` (jak BotPicker.fit_bounds).
func fit_bounds(view: Vector2, safe: Rect2) -> bool:
	var bounds := Hud.content_bounds(view, safe)
	if bounds.x == content_left and bounds.y == content_right:
		return false
	content_left = bounds.x
	content_right = bounds.y
	queue_redraw()
	return true


## Panel listy od PANEL_TOP do rzędu przycisków.
static func panel_rect(view: Vector2, left: float, right: float) -> Rect2:
	return Rect2(left - PANEL_OUT, PANEL_TOP, right - left + 2 * PANEL_OUT, Hud.row_y(view) - 3 - PANEL_TOP)


static func list_bottom(view: Vector2) -> float:
	return Hud.row_y(view) - 3 - PixelUi.PANEL_BORDER - 2


## Ile rzędów kafelków mieści panel.
static func rows_fit(view: Vector2) -> int:
	return maxi(1, int((list_bottom(view) - LIST_Y + GAP) / (TILE_H + GAP)))


## Rzędy kafelków przy `n` oddziałach.
static func row_count(n: int) -> int:
	return (n + COLS - 1) / COLS


static func max_first_row(n: int, fit: int) -> int:
	return maxi(0, row_count(n) - fit)


## Kafelek `i` widocznej części listy; przy przewijanej liście (`scroll`) kolumny są węższe o strzałki.
static func tile_rect(left: float, right: float, i: int, scroll: bool = false) -> Rect2:
	var span := right - left - (ARROW + 2 if scroll else 0)
	var w := floorf((span - (COLS - 1) * GAP) / COLS)
	return Rect2(left + (i % COLS) * (w + GAP), LIST_Y + (i / COLS) * (TILE_H + GAP), w, TILE_H)


static func up_rect(right: float) -> Rect2:
	return Rect2(right - ARROW, LIST_Y, ARROW, ARROW)


static func down_rect(view: Vector2, right: float) -> Rect2:
	return Rect2(right - ARROW, list_bottom(view) - ARROW, ARROW, ARROW)


static func next_rect(view: Vector2, right: float) -> Rect2:
	return Hud.research_rect(view, right)


static func close_rect(view: Vector2, right: float) -> Rect2:
	return Hud.right_corner_rect(view, right)


## Cel dotyku w punkcie `p` przy `shown` widocznych kafelkach i `total` oddziałach na liście.
static func target_at(p: Vector2, view: Vector2, left: float, right: float, shown: int, total: int) -> int:
	if next_rect(view, right).has_point(p):
		return Target.NEXT
	if close_rect(view, right).has_point(p):
		return Target.CLOSE
	var scroll := row_count(total) > rows_fit(view)
	if scroll and up_rect(right).has_point(p):
		return Target.UP
	if scroll and down_rect(view, right).has_point(p):
		return Target.DOWN
	for i in shown:
		if tile_rect(left, right, i, scroll).has_point(p):
			return Target.ROW + i
	return Target.NONE


## Liczba w oddziale na kafelku, np. „×10”.
static func count_text(count: int) -> String:
	return "×%d" % count


## Wybrane oddziały, jednostki i żywność: [oddziały, jednostki, żywność], do porównania z AttackPick.caps.
static func counter_values(rec: Recruitment, selected: Array[int]) -> Array[int]:
	var units := 0
	var upkeep := 0
	for id in selected:
		var s := rec.squad(id)
		if s != null:
			units += s.count
			upkeep += s.count * UnitTypes.upkeep(s.unit)
	return [selected.size(), units, upkeep] as Array[int]


## Limit `i` pod panelem, np. „2/3”.
static func limit_text(values: Array[int], caps: Array[int], i: int) -> String:
	return "%d/%d" % [values[i], caps[i]]


## Szerokość limitów pod panelem (ikona 12 px przy oddziałach i jednostkach, 7 px przy żywności).
static func limits_width(values: Array[int], caps: Array[int]) -> int:
	var w := 0
	for i in 3:
		var icon := PixelIcons.RES_SIZE if i == 2 else PixelIcons.HUD_MENU_SIZE
		w += icon + 2 + PixelFont.text_width(limit_text(values, caps, i)) + (LIMIT_GAP if i < 2 else 0)
	return w


## Oddziały w widocznych rzędach.
func page_ids() -> Array[int]:
	var fit := rows_fit(get_viewport_rect().size if is_inside_tree() else Vector2(320, 180))
	first_row = clampi(first_row, 0, max_first_row(ids.size(), fit))
	var from := first_row * COLS
	return ids.slice(from, mini(from + fit * COLS, ids.size()))


## Zaznacza albo odznacza oddział `id`. Zaznaczenie ponad limit nie przechodzi: zwraca komunikat.
func toggle(id: int) -> String:
	if picked.has(id):
		picked.erase(id)
		return ""
	var trial: Array[int] = []
	for other in ids:
		if other == id or picked.has(other):
			trial.append(other)
	var limit := AttackPick.limit_of(recruitment, trial, limits)
	if limit != AttackPick.Limit.OK:
		return AttackPick.limit_message(limit)
	picked = trial
	return ""


func can_confirm() -> bool:
	return not picked.is_empty()


func _activate(t: int) -> void:
	if t >= Target.ROW:
		var rows := page_ids()
		var i := t - Target.ROW
		if i < rows.size():
			var why := toggle(rows[i])
			hint.emit(why if not why.is_empty() else HINT)
	elif t == Target.UP:
		first_row = maxi(0, first_row - 1)
	elif t == Target.DOWN:
		var fit := rows_fit(get_viewport_rect().size if is_inside_tree() else Vector2(320, 180))
		first_row = mini(max_first_row(ids.size(), fit), first_row + 1)
	elif t == Target.NEXT:
		if can_confirm():
			visible = false
			confirmed.emit(picked.duplicate())
		else:
			hint.emit(EMPTY_HINT)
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
	var t := target_at(touch.position, view, content_left, content_right, page_ids().size(), ids.size())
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
	PixelUi.ribbon(self, box, TITLE, age, false, PixelIcons.BATTLE_SWORD)
	var rows := page_ids()
	var scroll := row_count(ids.size()) > rows_fit(view)
	for i in rows.size():
		var s := recruitment.squad(rows[i]) if recruitment != null else null
		if s != null:
			_draw_tile(tile_rect(content_left, content_right, i, scroll), s, picked.has(rows[i]),
					_pressed == Target.ROW + i, age)
	if scroll:
		_draw_scroll(view, age)
	if recruitment != null:
		_draw_limits(view)
	var next := next_rect(view, content_right)
	if can_confirm():
		PixelUi.accent_button(self, next, NEXT_LABEL, age, _pressed == Target.NEXT)
	else:
		PixelUi.framed_button(self, next, NEXT_LABEL, age, false, true)
	PixelUi.action_button(self, close_rect(view, content_right), PixelIcons.ACTION_BACK, CLOSE_LABEL, age,
			_pressed == Target.CLOSE, false)


## Kafelek oddziału: ikona klasy, nazwa i liczba; zaznaczony jasny z ptaszkiem w rogu, niezaznaczony ciemny.
func _draw_tile(r: Rect2, s: Recruitment.Squad, on: bool, pressed: bool, age: int) -> void:
	PixelUi.frame(self, r, age, pressed, not on and not pressed)
	var text_y := r.position.y + floorf((r.size.y - PixelFont.LINE) / 2.0)
	var icon_y := r.position.y + floorf((r.size.y - PixelIcons.SIZE) / 2.0)
	PixelIcons.draw_unit_badge(self, Vector2(r.position.x + 3, icon_y), s.unit)
	var col: Color = Palette.INK if on or pressed else Palette.WOOD[3]
	PixelFont.draw_text(self, Vector2(r.position.x + 12, text_y), UnitTypes.SHORT_NAMES[s.unit], col)
	PixelFont.draw_right(self, r.end.x - 9, text_y, count_text(s.count), Palette.THATCH[2] if on else Palette.WOOD[3])
	if on:
		PixelUi.mark(self, Vector2(r.end.x - 6, r.position.y + 2), ResearchPanel.CHECK_MARK, Palette.VALID)


## Limity pod panelem: miecz i oddziały, ikona Wojska i jednostki, jabłko i żywność; pełny limit na czerwono.
func _draw_limits(view: Vector2) -> void:
	var values := counter_values(recruitment, picked)
	var y := Hud.row_y(view)
	var x := content_left
	for i in 3:
		var icon := PixelIcons.RES_SIZE if i == 2 else PixelIcons.HUD_MENU_SIZE
		var at := Vector2(x, y + floorf((Hud.BUTTON_SIZE.y - icon) / 2.0))
		match i:
			0:
				PixelIcons.draw_battle(self, at, PixelIcons.BATTLE_SWORD)
			1:
				PixelIcons.draw_hud_menu(self, at, 2)
			_:
				PixelIcons.draw_resource(self, at, EconomyConfig.Res.FOOD)
		x += icon + 2
		var text := limit_text(values, limits, i)
		PixelFont.draw_text(self, Vector2(x, y + 4), text, Palette.ACCENT if values[i] >= limits[i] else Palette.INK)
		x += PixelFont.text_width(text) + LIMIT_GAP


## Strzałki i pasek przewijania przy prawym brzegu listy (jak Kolejka).
func _draw_scroll(view: Vector2, age: int) -> void:
	var up := up_rect(content_right)
	var down := down_rect(view, content_right)
	PixelUi.framed_arrow_button(self, up, Vector2i.UP, age, _pressed == Target.UP)
	PixelUi.framed_arrow_button(self, down, Vector2i.DOWN, age, _pressed == Target.DOWN)
	var x := floorf(up.get_center().x - SCROLLBAR_W / 2.0)
	var top := up.end.y + 2
	var h := down.position.y - 2 - top
	draw_rect(Rect2(x, top, SCROLLBAR_W, h), PixelUi.frame_ramp(age)[0])
	var fit := rows_fit(view)
	var total := row_count(ids.size())
	var thumb := maxi(4, int(h) * fit / total)
	var y := top + (h - thumb) * first_row / maxi(1, max_first_row(ids.size(), fit))
	draw_rect(Rect2(x, y, SCROLLBAR_W, thumb), Palette.THATCH[2])
