class_name ArmyPicker
extends Node2D
## Skład wyprawy (#653, #659, ADR 0063): po „Planuj” na ekranie celów gracz zaznacza oddziały, które idą
## do ataku. Lista ma wszystkie oddziały poza garnizonem Dworu i zwiadem, wiersz to rodzaj i liczba
## jednostek, a dotknięcie zaznacza albo odznacza oddział. Zaznaczenie ponad limit epoki, armii albo
## żywności (AttackPick.limit_of) nie przechodzi i daje komunikat. Licznik pod listą pokazuje oddziały,
## jednostki i żywność względem limitów. Dalej oddaje skład (w PvP dopiero wtedy rusza start ataku na
## serwerze), Wróć wraca do wyboru celu. Przy wielu oddziałach lista ma strony. Panel sam obsługuje
## dotyk, więc nic nie trafia do kamery ani do HUD.

signal confirmed(ids: Array[int])
signal closed
signal hint(message: String)

enum Target { NONE = -1, NEXT = 1, CLOSE = 2, PAGE = 3, ROW = 100 }

const TITLE := "Skład wyprawy"
const ROWS := 6
const ROW_H := 12
const GAP := 2
const LIST_Y := Hud.BAR_H + 12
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
var page := 0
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
	page = 0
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


static func page_count(n: int) -> int:
	@warning_ignore("integer_division")
	return maxi(1, (n + ROWS - 1) / ROWS)


## Wiersz `i` strony listy.
static func row_rect(left: float, right: float, i: int) -> Rect2:
	return Rect2(left, LIST_Y + i * (ROW_H + GAP), right - left, ROW_H)


static func next_rect(view: Vector2, right: float) -> Rect2:
	return Hud.research_rect(view, right)


static func close_rect(view: Vector2, right: float) -> Rect2:
	return Hud.right_corner_rect(view, right)


static func page_rect(view: Vector2, left: float) -> Rect2:
	return Rect2(Vector2(left, Hud.row_y(view)), Hud.BUTTON_SIZE)


## Wiersz licznika nad przyciskami.
static func counter_y(view: Vector2) -> float:
	return Hud.row_y(view) - PixelFont.LINE - 2


## Cel dotyku w punkcie `p` przy `rows` wierszach na stronie i `pages` stronach.
static func target_at(p: Vector2, view: Vector2, left: float, right: float, rows: int, pages: int) -> int:
	if next_rect(view, right).has_point(p):
		return Target.NEXT
	if close_rect(view, right).has_point(p):
		return Target.CLOSE
	if pages > 1 and page_rect(view, left).has_point(p):
		return Target.PAGE
	for i in rows:
		if row_rect(left, right, i).has_point(p):
			return Target.ROW + i
	return Target.NONE


## Opis wiersza: nazwa jednostki i liczba w oddziale, np. „Topornik: 10”.
static func row_text(unit: int, count: int) -> String:
	return "%s: %d" % [UnitTypes.unit_name(unit), count]


## Licznik pod listą, np. „Oddziały 2/3, jedn. 15/20, Ży 15/20”.
static func counter_text(rec: Recruitment, selected: Array[int], caps: Array[int]) -> String:
	var units := 0
	var upkeep := 0
	for id in selected:
		var s := rec.squad(id)
		if s != null:
			units += s.count
			upkeep += s.count * UnitTypes.upkeep(s.unit)
	return "Oddziały %d/%d, jedn. %d/%d, Ży %d/%d" % [selected.size(), caps[0], units, caps[1], upkeep, caps[2]]


## Oddziały na bieżącej stronie.
func page_ids() -> Array[int]:
	var from := clampi(page, 0, page_count(ids.size()) - 1) * ROWS
	return ids.slice(from, mini(from + ROWS, ids.size()))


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
	elif t == Target.PAGE:
		page = (page + 1) % page_count(ids.size())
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
	var t := target_at(touch.position, view, content_left, content_right, page_ids().size(), page_count(ids.size()))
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
	draw_rect(Rect2(0, Hud.BAR_H, view.x, view.y - 2 * Hud.BAR_H), Color(Palette.SHADOW, 0.92))
	PixelFont.draw_text(self, Vector2(content_left, Hud.BAR_H + 2), TITLE, Palette.THATCH[2])
	var rows := page_ids()
	var w := int(content_right - content_left) - 14
	for i in rows.size():
		var s := recruitment.squad(rows[i]) if recruitment != null else null
		if s == null:
			continue
		var r := row_rect(content_left, content_right, i)
		var on := picked.has(rows[i])
		draw_rect(r, ResearchPanel.tile_color(on, _pressed == Target.ROW + i))
		# pole zaznaczenia: pełne przy wybranym oddziale
		var box := Rect2(r.position + Vector2(3, 3), Vector2(6, 6))
		draw_rect(box, Palette.WOOD[0])
		if on:
			draw_rect(box.grow(-1), Palette.VALID)
		var lines := PixelFont.wrap(row_text(s.unit, s.count), w, 1)
		PixelFont.draw_text(self, r.position + Vector2(12, 2), lines[0] if not lines.is_empty() else "", Palette.INK)
	var counter := counter_text(recruitment, picked, limits) if recruitment != null else ""
	PixelFont.draw_text(self, Vector2(content_left, counter_y(view)), counter, Palette.THATCH[2])
	var pages := page_count(ids.size())
	if pages > 1:
		Hud.paint_button(self, page_rect(view, content_left), "%d/%d" % [page + 1, pages], _pressed == Target.PAGE, false)
	Hud.paint_button(self, next_rect(view, content_right), NEXT_LABEL, _pressed == Target.NEXT, not can_confirm())
	Hud.paint_button(self, close_rect(view, content_right), CLOSE_LABEL, _pressed == Target.CLOSE, false)
