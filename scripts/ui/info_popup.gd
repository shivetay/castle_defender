class_name InfoPopup
extends Control
## Okienko z informacją nad całym ekranem (po teście na telefonie): tytuł, linie tekstu łamane na
## szerokość okienka i podpowiedź „Dotknij, aby zamknąć”. Otwarte łapie wszystkie dotknięcia,
## a puszczenie palca je zamyka. Treść liczy InfoText.
## Druga odmiana (#770, „?” na karcie budynku wojskowego): zamiast tekstu jednostki budynku z epoki gracza
## i wcześniejszych, ułożone w łańcuchy ewolucji (ADR 0038) z ikonami i strzałkami.
## Trzecia odmiana (#803, „?” na karcie wytwórcy): odbiorcy towarów wytwórcy w epoce gracza, czyli jednostki z ikoną
## i liczbą sztuk każdego towaru w koszcie szkolenia, a potem wytwórcy, którzy biorą jego towary jako półprodukt.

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
## Okienko odbiorców wytwórcy (#803): pozycje z consumer_layout; puste przy pozostałych odmianach.
var consumers: Array = []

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
## Towar w okienku odbiorców (#803): ikona (PixelIcons.SIZE), odstęp i napis; między towarami GOOD_GAP px, a kolumna
## towarów zaczyna się NAME_GAP px za najdłuższą nazwą odbiorcy. Towar, który nie mieści się w wierszu, schodzi
## wiersz niżej do początku kolumny.
const GOOD_ICON_W := PixelIcons.SIZE + 2
const GOOD_GAP := 4
const NAME_GAP := 6
## Tyle wierszy odbiorców mieści okienko w jednej kolumnie (consumer_layout).
const CONSUMER_ROWS := 12
## Rodzaje pozycji okienka odbiorców: jednostka (ikona i nazwa), wytwórca (nazwa) i towar (ikona i napis).
enum Item { UNIT, BUILDING, GOOD }


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func open(new_title: String, new_lines: PackedStringArray) -> void:
	units = []
	consumers = []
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
	consumers = []
	units = unit_layout(unit_chains(kind, age), WIDTH - 2 * PAD)
	visible = true
	queue_redraw()


static func units_title(kind: int) -> String:
	return Lang.t("%s: jednostki") % BuildingTypes.name_of(kind)


## Łańcuchy ewolucji jednostek budynku `kind` z epoki `age` i wcześniejszych (#770): każdy to jednostki od
## najstarszej do najnowszej (UnitTypes.successor), w kolejności RecruitPanel.units_for. Późniejszych epok nie ma,
## a jednostek dziedzictwa (#817) też nie: ma je sekcja Kwatery weteranów na karcie Donżonu (ADR 0113).
static func unit_chains(kind: int, age: int) -> Array:
	var out: Array = []
	for unit in RecruitPanel.units_for(kind):
		if UnitTypes.age(unit) > age or UnitTypes.is_legacy(unit):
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


## Okienko „?” budynku `kind` w epoce `age`: jednostki budynku wojskowego (#770) albo odbiorcy wytwórcy (#803).
func open_help(kind: int, age: int) -> void:
	if has_units(kind, age):
		open_units(kind, age)
	else:
		open_consumers(kind, age)


## Czy karta budynku `kind` w epoce `age` ma „?”: szkoli jednostki albo jest wytwórcą z odbiorcami.
static func has_help(kind: int, age: int) -> bool:
	return has_units(kind, age) or not consumer_rows(kind, age).is_empty()


## Okienko odbiorców wytwórcy `kind` w epoce `age` (#803): tytuł „<Wytwórca>: odbiorcy”, jednostki i wytwórcy.
func open_consumers(kind: int, age: int) -> void:
	title = consumers_title(kind)
	lines = PackedStringArray()
	units = []
	consumers = consumer_layout(consumer_rows(kind, age), WIDTH - 2 * PAD)
	visible = true
	queue_redraw()


static func consumers_title(kind: int) -> String:
	return Lang.t("%s: odbiorcy") % BuildingTypes.name_of(kind)


## Towary, które wytwórca `producer` (klucz GoodsConfig.PRODUCER_NAMES) robi albo bierze (`outputs` false) w epoce
## `age`: przepisy, których próg poziomu wypada najpóźniej w tej epoce. Kolejność jak w przepisach.
static func recipe_goods(producer: String, age: int, outputs: bool) -> Array[int]:
	var out: Array[int] = []
	for row: Array in GoodsConfig.RECIPES:
		if row[0] != producer or Ages.of_level(int(row[1])) > age:
			continue
		for good: int in (row[5] if outputs else row[4]) as Dictionary:
			if not out.has(good):
				out.append(good)
	return out


## Odbiorcy towarów wytwórcy `kind` w epoce `age` (#803): wiersze [Item.UNIT albo Item.BUILDING, jednostka albo rodzaj
## budynku, [[towar, sztuk], ...]]. Najpierw jednostki do tej epoki (kolejność UnitTypes) z towarami tego wytwórcy
## z kosztu szkolenia w zamku tej epoki (UnitTypes.goods_cost), potem wytwórcy postawialni w tej epoce, którzy biorą
## jego towary jako wejście przepisu (kolejność GoodsConfig.PRODUCERS; sztuk 0, bo wejście idzie na cykl, nie na
## jednostkę). Pusta tablica: budynek nie jest wytwórcą albo jego towarów nikt jeszcze nie bierze.
static func consumer_rows(kind: int, age: int) -> Array:
	var out: Array = []
	var producer: String = GoodsConfig.PRODUCER_KINDS.get(kind, "")
	if producer.is_empty():
		return out
	var made := recipe_goods(producer, age, true)
	for unit in TechLinks.units_fed_by(kind):
		if UnitTypes.age(unit) > age:
			continue
		var cost := UnitTypes.goods_cost(unit, age)
		var goods: Array = []
		for good: int in cost:
			if made.has(good):
				goods.append([good, int(cost[good])])
		if not goods.is_empty():
			out.append([Item.UNIT, unit, goods])
	for other: String in GoodsConfig.PRODUCERS:
		var other_kind := _producer_kind(other)
		if other == producer or other_kind < 0 or int(BuildConfig.FIRST_AGE.get(other_kind, 0)) > age:
			continue
		var goods: Array = []
		for good in recipe_goods(other, age, false):
			if made.has(good):
				goods.append([good, 0])
		if not goods.is_empty():
			out.append([Item.BUILDING, other_kind, goods])
	return out


## Rodzaj budynku wytwórcy `producer` (odwrotność GoodsConfig.PRODUCER_KINDS); -1, gdy żaden budynek go nie ma.
static func _producer_kind(producer: String) -> int:
	for kind: int in GoodsConfig.PRODUCER_KINDS:
		if GoodsConfig.PRODUCER_KINDS[kind] == producer:
			return kind
	return -1


## Nazwa odbiorcy `row` (consumer_rows); `short`: skrót do układu w dwóch kolumnach.
static func consumer_name(row: Array, short: bool = false) -> String:
	var id := int(row[1])
	if int(row[0]) == Item.UNIT:
		return UnitLook.own_short(id) if short else UnitLook.own_name(id)
	return BuildingTypes.short_name_of(id) if short else BuildingTypes.name_of(id)


## Szerokość nazwy odbiorcy: jednostka z ikoną albo sama nazwa wytwórcy.
static func consumer_name_width(row: Array, short: bool = false) -> int:
	return (UNIT_ICON_W if int(row[0]) == Item.UNIT else 0) + PixelFont.text_width(consumer_name(row, short))


## Napis towaru w okienku odbiorców, np. „20 Strzały”, a bez liczby (wejście wytwórcy) sama nazwa.
static func good_label(good: int, count: int) -> String:
	return Lang.t(GoodsConfig.NAMES[good]) if count <= 0 else "%d %s" % [count, Lang.t(GoodsConfig.NAMES[good])]


## Szerokość towaru w okienku odbiorców: ikona i napis.
static func good_width(good: int, count: int) -> int:
	return GOOD_ICON_W + PixelFont.text_width(good_label(good, count))


## Pozycje wierszy `rows` (consumer_rows) w szerokości `width`: [Item, jednostka albo rodzaj budynku albo towar, x,
## wiersz, napis]. Więcej niż CONSUMER_ROWS odbiorców (Prochownia i Kopalnia rudy epoki VI, #1089) staje w dwóch
## kolumnach ze skrótami nazw.
static func consumer_layout(rows: Array, width: int) -> Array:
	if rows.size() <= CONSUMER_ROWS:
		return _consumer_column(rows, 0, width, false)
	@warning_ignore("integer_division")
	var half := (width - NAME_GAP) / 2
	@warning_ignore("integer_division")
	var split := (rows.size() + 1) / 2
	return _consumer_column(rows.slice(0, split), 0, half, true) \
			+ _consumer_column(rows.slice(split), width - half, half, true)


## Kolumna odbiorców od `left`. Nazwa stoi od lewej, a towary w kolumnie za najdłuższą nazwą (w jednej kolumnie okienka
## najdalej w 2/5 szerokości; dłuższa nazwa przesuwa towary swojego wiersza za siebie); towar, który się nie mieści,
## schodzi wiersz niżej do początku kolumny towarów.
static func _consumer_column(rows: Array, left: int, width: int, short: bool) -> Array:
	var out: Array = []
	var column := 0
	for r: Array in rows:
		column = maxi(column, consumer_name_width(r, short) + NAME_GAP)
	if not short:
		@warning_ignore("integer_division")
		column = mini(column, width * 2 / 5)
	var line := -1
	for r: Array in rows:
		line += 1
		out.append([int(r[0]), int(r[1]), left, line, consumer_name(r, short)])
		var x := maxi(column, consumer_name_width(r, short) + NAME_GAP)
		for g: Array in r[2] as Array:
			var w := good_width(int(g[0]), int(g[1]))
			if x > column and x + w > width:
				line += 1
				x = column
			out.append([Item.GOOD, int(g[0]), left + x, line, good_label(int(g[0]), int(g[1]))])
			x += w + GOOD_GAP
	return out


## Liczba wierszy pozycji okienka odbiorców `layout`.
static func consumer_layout_rows(layout: Array) -> int:
	var rows := 0
	for item: Array in layout:
		rows = maxi(rows, int(item[3]) + 1)
	return rows


## Szerokość pozycji jednostki: ikona i nazwa.
static func unit_width(unit: int) -> int:
	return UNIT_ICON_W + PixelFont.text_width(UnitLook.own_name(unit))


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
	if not consumers.is_empty():
		_draw_consumers(view)
		return
	var r := box_rect(view, lines.size())
	PixelUi.popup(self, view, r, title)
	for i in lines.size():
		PixelFont.draw_text(self, r.position + Vector2(PAD, PAD + 10 + i * PixelFont.LINE), lines[i], Palette.WOOD[3])
	PixelFont.draw_centered(self, Rect2(r.position.x, r.end.y - PAD - PixelFont.LINE, r.size.x, PixelFont.LINE),
			Lang.t(HINT), Palette.WOOD[2])


func _draw_units(view: Vector2) -> void:
	var r := box_rect(view, unit_lines(layout_rows(units)))
	PixelUi.popup(self, view, r, title)
	var top := r.position + Vector2(PAD, PAD + 10)
	for item: Array in units:
		var at := top + Vector2(int(item[1]), int(item[2]) * UNIT_ROW_H)
		if bool(item[3]):
			PixelUi.arrow(self, Rect2(at.x - ARROW_W - ARROW_GAP, at.y, ARROW_W, PixelFont.LINE - 1), Vector2i(1, 0),
					Palette.THATCH[2])
		PixelIcons.draw_unit_badge(self, at + Vector2(1, PixelFont.icon_top(PixelIcons.SIZE)), int(item[0]),
				UnitLook.own_ruler)
		PixelFont.draw_text(self, at + Vector2(UNIT_ICON_W, 0), UnitLook.own_name(int(item[0])), Palette.INK)
	PixelFont.draw_centered(self, Rect2(r.position.x, r.end.y - PAD - PixelFont.LINE, r.size.x, PixelFont.LINE),
			Lang.t(HINT), Palette.WOOD[2])


func _draw_consumers(view: Vector2) -> void:
	var r := box_rect(view, unit_lines(consumer_layout_rows(consumers)))
	PixelUi.popup(self, view, r, title)
	var top := r.position + Vector2(PAD, PAD + 10)
	for item: Array in consumers:
		var at := top + Vector2(int(item[2]), int(item[3]) * UNIT_ROW_H)
		match int(item[0]):
			Item.UNIT:
				PixelIcons.draw_unit_badge(self, at + Vector2(1, PixelFont.icon_top(PixelIcons.SIZE)), int(item[1]),
						UnitLook.own_ruler)
				PixelFont.draw_text(self, at + Vector2(UNIT_ICON_W, 0), str(item[4]), Palette.INK)
			Item.BUILDING:
				PixelFont.draw_text(self, at, str(item[4]), Palette.INK)
			Item.GOOD:
				PixelIcons.draw_good(self, at + Vector2(0, PixelFont.icon_top(PixelIcons.SIZE)), int(item[1]))
				PixelFont.draw_text(self, at + Vector2(GOOD_ICON_W, 0), str(item[4]), Palette.WOOD[3])
	PixelFont.draw_centered(self, Rect2(r.position.x, r.end.y - PAD - PixelFont.LINE, r.size.x, PixelFont.LINE),
			Lang.t(HINT), Palette.WOOD[2])
