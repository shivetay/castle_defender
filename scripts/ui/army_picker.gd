class_name ArmyPicker
extends Node2D
## Skład wyprawy (#653, #659, ADR 0063) w najwyżej 4 falach (#691, ADR 0070, ADR 0172, makieta z issue): po „Planuj” na ekranie
## celów gracz układa oddziały w falach ataku. Lista ma wszystkie oddziały poza garnizonem Dworu i zwiadem, wiersz to
## kwadrat z numerem fali, rodzaj i liczba jednostek oraz kolejność wejścia w fali („1.”, „2.” …). Zakładki „Fala 1”
## do „Fala 4” z licznikiem oddziałów względem limitu epoki wybierają aktywną falę. Dotknięcie wolnego oddziału dodaje
## go na koniec aktywnej fali, oddziału z aktywnej fali go wyjmuje, a oddziału z innej fali przenosi go do aktywnej.
## Po przełączeniu zakładki jej oddziały są na górze listy, potem wolne, a na końcu z innych fal.
## Ruch ponad limit epoki, armii albo żywności (AttackPick.waves_limit) nie przechodzi i daje komunikat. Licznik pod
## listą pokazuje jednostki i żywność wszystkich fal względem limitów. Dalej oddaje fale (w PvP dopiero wtedy rusza start
## ataku na serwerze), Wróć wraca do wyboru celu. Przy wielu oddziałach lista ma strony. Panel sam obsługuje dotyk,
## więc nic nie trafia do kamery ani do HUD.

signal confirmed(waves: Array)
signal closed
signal hint(message: String)

enum Target { NONE = -1, NEXT = 1, CLOSE = 2, PAGE = 3, TAB = 4, ROW = 100 }

const TITLE := "Skład wyprawy"
const ROWS := 6
const ROW_H := 12
const GAP := 2
## Zakładki fal w wierszu tytułu (po prawej): wysokość celu dotyku i odstęp tekstu od ramki.
const TAB_H := 12
const TAB_PAD := 8
## Lista pod zakładkami: aktywna zakładka wchodzi w nią o PixelUi.TAB_JOIN px.
const LIST_Y := Hud.BAR_H + TAB_H + PixelUi.TAB_JOIN
## Kwadrat z numerem fali w wierszu.
const BOX := 10
const NEXT_LABEL := "Dalej"
const CLOSE_LABEL := "Wróć"
const HINT := "Dotknij oddział: do fali albo z fali"
const EMPTY_HINT := "Dodaj co najmniej jeden oddział do fali 1"
const GAP_HINT := "Fala %d jest pusta: dodaj do niej oddział"
const FULL_HINT := "Fala %d pełna: najpierw wyjmij z niej oddział"

var recruitment: Recruitment
## Oddziały do wyboru (id w kolejności zamku).
var ids: Array[int] = []
## Te same oddziały w kolejności wierszy (_select_wave).
var rows_order: Array[int] = []
## Fale (#691): ATTACK_WAVES list id w kolejności dotknięć (kolejność wejścia w fali).
var waves: Array = AttackPick.empty_waves()
## Fala, do której trafia dotknięty oddział (0: 1. fala).
var active := 0
## Limity zamku: AttackPick.caps.
var limits: Array[int] = [0, 0, 0]
var page := 0
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET

## Przycisk do podświetlenia przez samouczek (#57, TutorialHints): Target albo NONE.
var hint_target: int = Target.NONE
var _pressed: int = Target.NONE


## Otwiera listę oddziałów `available` z falami `selected` (AttackPick.resolve_waves) w limitach `caps`
## (AttackPick.caps). Aktywna jest 1. fala.
func open(rec: Recruitment, available: Array[int], selected: Array, caps: Array[int]) -> void:
	recruitment = rec
	ids = available.duplicate()
	waves = AttackPick.empty_waves()
	for i in mini(selected.size(), waves.size()):
		for id: int in selected[i] as Array:
			if ids.has(id) and wave_of(id) < 0:
				(waves[i] as Array).append(id)
	limits = caps.duplicate()
	_select_wave(0)
	visible = true
	_pressed = Target.NONE
	if is_inside_tree():
		fit_bounds(get_viewport_rect().size, Hud.safe_area_in_view(get_viewport()))
	hint.emit(Lang.t(HINT))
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


## Napis zakładki fali `i`, np. „Fala 1 2/3”: oddziały fali względem limitu epoki.
static func tab_label(i: int, count: int, limit: int) -> String:
	return Lang.t("Fala %d %d/%d") % [i + 1, count, limit]


## Zakładka fali `i` w wierszu tytułu przy prawej krawędzi treści. Szerokość z najdłuższego napisu (pełna fala),
## więc zakładki nie skaczą przy dotknięciach.
static func tab_rect(i: int, right: float, limit: int) -> Rect2:
	var w := PixelFont.text_width(tab_label(1, limit, limit)) + TAB_PAD
	var after := BattleConfig.ATTACK_WAVES - 1 - i
	var x := right - (after + 1) * w - after * Hud.BUTTON_GAP
	return Rect2(x, Hud.BAR_H, w, TAB_H)


## Kwadrat z numerem fali w wierszu `r`.
static func box_rect(r: Rect2) -> Rect2:
	return Rect2(r.position + Vector2(1, 1), Vector2(BOX, BOX))


## Kolejność wejścia w fali (od 1), np. „1.” (font nie ma znaku #).
static func order_text(n: int) -> String:
	return "%d." % n


## Wiersz licznika nad przyciskami.
static func counter_y(view: Vector2) -> float:
	return Hud.row_y(view) - PixelFont.LINE - 2


## Cel dotyku w punkcie `p` przy `rows` wierszach na stronie, `pages` stronach i limicie epoki `limit` (zakładki).
static func target_at(p: Vector2, view: Vector2, left: float, right: float, rows: int, pages: int,
		limit: int = 1) -> int:
	for i in BattleConfig.ATTACK_WAVES:
		if tab_rect(i, right, limit).has_point(p):
			return Target.TAB + i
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


## Licznik pod listą dla wszystkich fal `w`, np. „Razem: 225 ludzi, miejsca 15/20, Ży 15/20”: ludzie (#862), miejsca
## i żywność względem limitów.
## PixelFont rysuje skrót „Ży” ikoną żywności.
static func counter_text(rec: Recruitment, w: Array, caps: Array[int]) -> String:
	var units := 0
	var men := 0
	var upkeep := 0
	for wave: Array in w:
		for id: int in wave:
			var s := rec.squad(id)
			if s != null:
				units += s.count
				men += RecruitmentConfig.men(s.unit, s.count)
				upkeep += s.count * UnitTypes.upkeep(s.unit)
	return Lang.t("Razem: %s, miejsca %d/%d, Ży %d/%d") % [RecruitmentConfig.men_text(men), units, caps[1], upkeep,
			caps[2]]


## Przełącza aktywną falę i układa od nowa listę od pierwszej strony: najpierw oddziały tej fali w kolejności
## wejścia, potem wolne, na końcu z innych fal. Dotknięcie oddziału nie zmienia kolejności, więc wiersze nie
## skaczą pod palcem.
func _select_wave(wave: int) -> void:
	active = wave
	page = 0
	rows_order.assign(waves[active] as Array)
	rows_order.append_array(ids.filter(func(id: int) -> bool: return wave_of(id) < 0))
	for i in waves.size():
		if i != active:
			rows_order.append_array(waves[i] as Array)


## Oddziały na bieżącej stronie.
func page_ids() -> Array[int]:
	var from := clampi(page, 0, page_count(ids.size()) - 1) * ROWS
	return rows_order.slice(from, mini(from + ROWS, rows_order.size()))


## Fala oddziału `id` (od 0) albo -1, gdy nie idzie.
func wave_of(id: int) -> int:
	for i in waves.size():
		if (waves[i] as Array).has(id):
			return i
	return -1


## Kolejność wejścia oddziału `id` w jego fali (od 1) albo 0, gdy nie idzie.
func order_of(id: int) -> int:
	var i := wave_of(id)
	return (waves[i] as Array).find(id) + 1 if i >= 0 else 0


## Dotknięcie oddziału `id`: wolny idzie na koniec aktywnej fali, z aktywnej fali wypada, a z innej fali przechodzi
## na koniec aktywnej. Ruch ponad limit nie przechodzi: zwraca komunikat.
func toggle(id: int) -> String:
	var at := wave_of(id)
	if at == active:
		(waves[active] as Array).erase(id)
		return ""
	var trial := waves.duplicate(true)
	if at >= 0:
		(trial[at] as Array).erase(id)
	(trial[active] as Array).append(id)
	var limit := AttackPick.waves_limit(recruitment, trial, limits)
	if limit == AttackPick.Limit.AGE:
		return Lang.t(FULL_HINT) % (active + 1)
	if limit != AttackPick.Limit.OK:
		return AttackPick.limit_message(limit)
	waves = trial
	return ""


## Pierwsza pusta fala (od 0), za którą jest niepusta, a bez żadnego oddziału 0; -1, gdy fale idą po kolei. Skład
## z luką nie przechodzi (ADR 0172): następne fale by się przesunęły i weszły z innego obozu, niż pokazuje zakładka.
func gap() -> int:
	var first := waves.find_custom(func(w: Array) -> bool: return w.is_empty())
	if first < 0:
		return -1
	var later := waves.slice(first + 1).any(func(w: Array) -> bool: return not w.is_empty())
	return first if first == 0 or later else -1


func can_confirm() -> bool:
	return gap() < 0


func _activate(t: int) -> void:
	if t >= Target.ROW:
		var rows := page_ids()
		var i := t - Target.ROW
		if i < rows.size():
			var why := toggle(rows[i])
			hint.emit(why if not why.is_empty() else Lang.t(HINT))
	elif t >= Target.TAB and t < Target.TAB + waves.size():
		_select_wave(t - Target.TAB)
	elif t == Target.PAGE:
		page = (page + 1) % page_count(ids.size())
	elif t == Target.NEXT:
		if can_confirm():
			visible = false
			confirmed.emit(waves.duplicate(true))
		else:
			var empty := gap()
			hint.emit(Lang.t(EMPTY_HINT) if empty == 0 else Lang.t(GAP_HINT) % (empty + 1))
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
	var t := target_at(touch.position, view, content_left, content_right, page_ids().size(), page_count(ids.size()),
			limits[0])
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
	draw_rect(Rect2(0, Hud.BAR_H, view.x, view.y - 2 * Hud.BAR_H), Color(Palette.SHADOW, PixelUi.DIM_PANEL))
	PixelFont.draw_text(self, Vector2(content_left, Hud.BAR_H + 2), Lang.t(TITLE), Palette.THATCH[2])
	for i in waves.size():
		PixelUi.tab(self, tab_rect(i, content_right, limits[0]), tab_label(i, (waves[i] as Array).size(), limits[0]),
				PixelUi.theme_age, i == active, _pressed == Target.TAB + i)
	var rows := page_ids()
	for i in rows.size():
		var s := recruitment.squad(rows[i]) if recruitment != null else null
		if s != null:
			_draw_row(row_rect(content_left, content_right, i), rows[i], s, _pressed == Target.ROW + i)
	var counter := counter_text(recruitment, waves, limits) if recruitment != null else ""
	PixelFont.draw_text(self, Vector2(content_left, counter_y(view)), counter, Palette.THATCH[2])
	var pages := page_count(ids.size())
	if pages > 1:
		Hud.paint_button(self, page_rect(view, content_left), "%d/%d" % [page + 1, pages], _pressed == Target.PAGE, false)
	Hud.paint_button(self, next_rect(view, content_right), Lang.t(NEXT_LABEL), _pressed == Target.NEXT, not can_confirm())
	Hud.paint_button(self, close_rect(view, content_right), Lang.t(CLOSE_LABEL), _pressed == Target.CLOSE, false)
	var hint := hint_rect(hint_target, view, content_left, content_right, limits[0], page_ids().size())
	if hint.has_area():
		TutorialHints.draw_frame(self, hint, Time.get_ticks_msec())  # samouczek (#57)


## Prostokąt celu `t` do podświetlenia przez samouczek (#57): zakładka, wiersz albo Dalej; pusty dla reszty
## i dla wiersza, którego nie ma na stronie (`rows`).
static func hint_rect(t: int, view: Vector2, left: float, right: float, limit: int, rows: int) -> Rect2:
	if t == Target.NEXT:
		return next_rect(view, right)
	if t >= Target.TAB and t < Target.TAB + BattleConfig.ATTACK_WAVES:
		return tab_rect(t - Target.TAB, right, limit)
	if t >= Target.ROW and t - Target.ROW < rows:
		return row_rect(left, right, t - Target.ROW)
	return Rect2()


## Wiersz oddziału `id` (makieta #691): w aktywnej fali zielony z numerem fali w kwadracie VALID, w innej fali
## przygaszony z numerem INK na ciemnym kwadracie, wolny z pustym kwadratem; po prawej kolejność wejścia w fali.
func _draw_row(r: Rect2, id: int, s: Recruitment.Squad, pressed: bool) -> void:
	var at := wave_of(id)
	var mine := at >= 0 and at == active
	var other := at >= 0 and not mine
	var text_col := Palette.WOOD[3] if other else Palette.INK  # inna fala: przygaszony napis (makieta)
	draw_rect(r, ResearchPanel.tile_color(mine, pressed))
	var box := box_rect(r)
	draw_rect(box, Palette.WOOD[0])
	if at >= 0:
		var inner := box.grow(-1)
		draw_rect(inner, Palette.VALID if mine else Palette.SHADOW)
		PixelFont.draw_centered(self, box, str(at + 1), Palette.SHADOW if mine else Palette.INK)
		PixelFont.draw_right(self, r.end.x - 3, r.position.y + 2, order_text(order_of(id)), text_col)
	var w := int(r.size.x) - BOX - 6 - PixelFont.text_width(order_text(99))
	PixelFont.draw_text(self, r.position + Vector2(BOX + 4, 2), ResearchPanel.fit_text(row_text(s.unit, s.count), w),
			text_col)
