class_name InfoPopup
extends Control
## Okienko z informacją nad całym ekranem (po teście na telefonie): tytuł, linie tekstu łamane na
## szerokość okienka i podpowiedź „Dotknij, aby zamknąć”. Otwarte łapie wszystkie dotknięcia,
## a puszczenie palca je zamyka. Treść liczy InfoText.
## Druga odmiana (#770, „?” na karcie budynku wojskowego): zamiast tekstu jednostki budynku z epoki gracza
## i wcześniejszych, ułożone w łańcuchy ewolucji (ADR 0038) z ikonami i strzałkami.

signal closed

## Szerokość okienka w pikselach logicznych (mieści się między zaokrąglonymi rogami ekranu 320 px).
const WIDTH := 266
## Margines tekstu od krawędzi okienka: ramka PixelUi (3 px) i 7 px wolnego miejsca do liter (#673).
const PAD := PixelUi.PANEL_BORDER + PixelUi.PANEL_PAD
const HINT := "Dotknij, aby zamknąć"

var title := ""
var lines: PackedStringArray = []
## Okienko jednostek (#770): pozycje z unit_layout; puste przy zwykłym tekście.
var units: Array = []

## Pozycja jednostki w okienku: ikona na ciemnym tle (PixelIcons.SIZE + 2), odstęp, nazwa; strzałka ewolucji
## przed następcą (ARROW_W px i odstęp). Następca, który nie mieści się w wierszu, schodzi do następnego
## z wcięciem CHAIN_INDENT.
const UNIT_ICON_W := PixelIcons.SIZE + 4
const ARROW_W := 8
const ARROW_GAP := 2
const CHAIN_INDENT := 12
## Wysokość wiersza jednostek: linia fontu i 1 px powietrza, żeby ikony z ciemnym tłem się nie stykały
## (więcej nie mieszczą Koszary epoki IV: 12 łańcuchów).
const UNIT_ROW_H := PixelFont.LINE + 1


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func open(new_title: String, new_lines: PackedStringArray) -> void:
	units = []
	title = new_title
	lines = wrapped(new_lines)
	# bezpiecznik: nadmiar linii nie wypycha okienka poza paski (treść z InfoText mieści się dużo niżej)
	var room := max_lines(get_viewport_rect().size if is_inside_tree() else Vector2(320, 180))
	if lines.size() > room:
		lines = lines.slice(0, room)
	visible = true
	queue_redraw()


## Okienko jednostek budynku `kind` w epoce `age` (#770): tytuł „<Budynek>: jednostki” i łańcuchy ewolucji.
func open_units(kind: int, age: int) -> void:
	title = units_title(kind)
	lines = PackedStringArray()
	units = unit_layout(unit_chains(kind, age), WIDTH - 2 * PAD)
	visible = true
	queue_redraw()


static func units_title(kind: int) -> String:
	return "%s: jednostki" % BuildingTypes.name_of(kind)


## Łańcuchy ewolucji jednostek budynku `kind` z epoki `age` i wcześniejszych (#770): każdy to jednostki od
## najstarszej do najnowszej (UnitTypes.successor), w kolejności RecruitPanel.units_for. Późniejszych epok nie ma.
static func unit_chains(kind: int, age: int) -> Array:
	var out: Array = []
	for unit in RecruitPanel.units_for(kind):
		if UnitTypes.age(unit) > age:
			continue
		var prev := UnitTypes.predecessor(unit)
		if not out.is_empty() and prev >= 0 and (out[-1] as Array).back() == prev:
			(out[-1] as Array).append(unit)
		else:
			out.append([unit])
	return out


## Czy budynek `kind` szkoli jakąś jednostkę z epoki `age` lub wcześniejszej (wtedy karta ma „?”).
static func has_units(kind: int, age: int) -> bool:
	return not unit_chains(kind, age).is_empty()


## Szerokość pozycji jednostki: ikona i nazwa.
static func unit_width(unit: int) -> int:
	return UNIT_ICON_W + PixelFont.text_width(UnitTypes.unit_name(unit))


## Pozycje łańcuchów `chains` w szerokości `width`: [jednostka, x, wiersz, czy ze strzałką przed nią].
## Każdy łańcuch zaczyna się w nowym wierszu; następca, który się nie mieści, schodzi wiersz niżej z wcięciem.
static func unit_layout(chains: Array, width: int) -> Array:
	var out: Array = []
	var row := -1
	for chain: Array in chains:
		row += 1
		var x := 0
		for i in chain.size():
			var unit: int = chain[i]
			var w := unit_width(unit)
			if i > 0:
				if x + ARROW_W + ARROW_GAP + w > width:
					row += 1
					x = CHAIN_INDENT
				else:
					x += ARROW_GAP
				out.append([unit, x + ARROW_W + ARROW_GAP, row, true])
				x += ARROW_W + ARROW_GAP + w
			else:
				out.append([unit, x, row, false])
				x += w
	return out


## Liczba wierszy pozycji `layout`.
static func layout_rows(layout: Array) -> int:
	return 0 if layout.is_empty() else int((layout[-1] as Array)[2]) + 1


## Ile linii tekstu (PixelFont.LINE) zajmuje `rows` wierszy jednostek; do box_rect i max_lines.
static func unit_lines(rows: int) -> int:
	@warning_ignore("integer_division")
	return (rows * UNIT_ROW_H + PixelFont.LINE - 1) / PixelFont.LINE


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


## Linie złamane na szerokość treści okienka (bez ucinania).
static func wrapped(src: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = []
	for line in src:
		for part in PixelFont.wrap(line, WIDTH - 2 * PAD):
			out.append(part)
	return out


## Najwięcej linii treści, przy których okienko mieści się między górnym a dolnym paskiem HUD.
static func max_lines(view: Vector2) -> int:
	@warning_ignore("integer_division")
	return maxi(1, (int(view.y) - 2 * Hud.BAR_H - _frame_h()) / PixelFont.LINE)


static func _frame_h() -> int:
	return PAD + 10 + 3 + PixelFont.LINE + PAD


## Prostokąt okienka z `count` liniami (najwyżej max_lines), wyśrodkowany na ekranie `view`.
static func box_rect(view: Vector2, count: int) -> Rect2:
	var h := _frame_h() + mini(count, max_lines(view)) * PixelFont.LINE
	return Rect2(floorf((view.x - WIDTH) / 2.0), floorf((view.y - h) / 2.0), WIDTH, h)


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
	if not touch.pressed:
		SoundFx.click()
		close()


func _draw() -> void:
	var view := get_viewport_rect().size
	if not units.is_empty():
		_draw_units(view)
		return
	var r := box_rect(view, lines.size())
	PixelUi.popup(self, view, r, title)
	for i in lines.size():
		PixelFont.draw_text(self, r.position + Vector2(PAD, PAD + 10 + i * PixelFont.LINE), lines[i], Palette.WOOD[3])
	PixelFont.draw_centered(self, Rect2(r.position.x, r.end.y - PAD - PixelFont.LINE, r.size.x, PixelFont.LINE),
			HINT, Palette.WOOD[2])


func _draw_units(view: Vector2) -> void:
	var r := box_rect(view, unit_lines(layout_rows(units)))
	PixelUi.popup(self, view, r, title)
	var top := r.position + Vector2(PAD, PAD + 10)
	for item: Array in units:
		var at := top + Vector2(int(item[1]), int(item[2]) * UNIT_ROW_H)
		if bool(item[3]):
			PixelUi.arrow(self, Rect2(at.x - ARROW_W - ARROW_GAP, at.y, ARROW_W, PixelFont.LINE - 1), Vector2i(1, 0),
					Palette.THATCH[2])
		PixelIcons.draw_unit_badge(self, at + Vector2(1, PixelFont.icon_top(PixelIcons.SIZE)), int(item[0]))
		PixelFont.draw_text(self, at + Vector2(UNIT_ICON_W, 0), UnitTypes.unit_name(int(item[0])), Palette.INK)
	PixelFont.draw_centered(self, Rect2(r.position.x, r.end.y - PAD - PixelFont.LINE, r.size.x, PixelFont.LINE),
			HINT, Palette.WOOD[2])
