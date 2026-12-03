class_name AttackPanel
extends Control
## Przyciski planowania ataku (#17) nad mapą celu (AttackPlanner): kolumna przy prawej krawędzi
## (Manewr, Start, Odwrót, Wyczyść, Atakuj, Wróć), pasek oddziałów na dole i opis rozkazu
## wybranego oddziału. Dotknięcia poza przyciskami idą do mapy (cel i trasa); uchwyt końca
## strzałki (domyślnie donżon) przeciąga się na inny budynek bez ruszania kamery.
## Manewr otwiera listę manewrów, które jednostka oddziału umie wykonać (#106): dostępne z krótkim opisem,
## zablokowane epoką albo badaniem wyszarzone z tym, czego brakuje. Gdy manewrów jest więcej niż PICK_ROWS,
## ostatni wiersz „Więcej” przełącza stronę listy. Lista łapie wszystkie dotknięcia, a dotknięcie
## poza nią ją zamyka. Generał ataku (#31) przełącza się przyciskiem w lewym górnym rogu, pod górnym paskiem.
## Obok niego napis o zwiadzie na ten cel (#576), np. „Zwiad: odsłonięte 35% zamku” albo „Bez zwiadu: zamek we mgle”.
## Pod nim wskaźnik siły ataku z ikoną hełmu (#604), jak siła obrony z tarczą na ekranie Obrona.

signal attack_requested
signal back_requested
## Plan albo wybór zmienił się (mapa ma się przerysować, a gra zapisać).
signal changed(message: String)
## Sam komunikat dla paska, bez zmiany planu (bez zapisu gry).
signal hint(message: String)

## PANEL: dotknięcie dolnego panelu poza kafelkami (#673) nie idzie do mapy.
enum Target { NONE = -1, MANOEUVRE, START, RETREAT, CLEAR, ATTACK, BACK, GENERAL, PANEL = 40, SQUAD = 100, PICK = 200 }
const COLUMN: Array[int] = [Target.MANOEUVRE, Target.START, Target.RETREAT, Target.CLEAR, Target.ATTACK, Target.BACK]
const LABELS: Array[String] = ["Manewr", "Start", "Odwrót", "Wyczyść", "Atakuj", "Wróć"]
const GENERAL_LABEL := "Generał"
## Ikony wskaźników siły pod przyciskiem generała (#604): indeksy PixelIcons.MENU, czyli hełm Wojska
## i tarcza Obrony z głównej kolumny HUD-u (Hud.menu_icon).
const ARMY_ICON := 2
const DEFENCE_ICON := 3
const SQUAD_TILE := Vector2(44, 16)
## Pasek opisu rozkazu nad oddziałami.
const INFO_H := 10
## Wiersz listy manewrów: nazwa i pod nią opis albo powód, dlaczego niedostępny.
const PICK_H := 19
const PICK_GAP := 1
## Najwięcej wierszy listy manewrów (więcej nie zmieści się w panelu nad dolnym panelem, #673).
const PICK_ROWS := 5
## Dolny panel w ramce epoki (#673, też na ekranie Obrona): opis rozkazu i kafelki oddziałów. Ramka wystaje
## PANEL_OUT px poza treść, a nad opisem zostaje PANEL_TOP px.
const PANEL_OUT := 4
const PANEL_TOP := 2
## Napis kafelka oddziału: wcięcie znaku klasy od lewej ramki i znacznika od prawej.
const TILE_IN := 4
## Panel listy manewrów (#673): wstęga z oddziałem, wiersze od PICK_Y pod górą panelu, napisy z PICK_IN.
const PICK_Y := 9
const PICK_IN := 4
const PICK_TITLE := "Manewry"
const MORE_LABEL := "Więcej"
## Wiersz „Więcej” na liście manewrów (następna strona, #106).
const MORE := -1

var planner: AttackPlanner
## Generałowie gracza (#31) i komendant obrony (nie dowodzi też atakiem); ustawia je main.gd.
var generals: Generals
var commander := -1
## Napis o zwiadzie na cel planu (#576, Scouting.plan_note; ustawia main); pusty: bez napisu.
var scout_note := ""
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET
var _pressed := Target.NONE
## Otwarta lista wyboru manewru i jej strona (od 0).
var picking := false
var pick_page := 0
## Dotknięcie zamknęło listę: jego puszczenie nie trafia już do mapy.
var _swallow_release := false
## Przeciąganie uchwytu końca strzałki wybranego oddziału (nie rusza kamery).
var _drag_end := false
## Palec, który trzyma uchwyt; dotknięcia innych palców w trakcie są połykane.
var _drag_index := -1


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		picking = false
		_drag_end = false
		_drag_index = -1
		if planner != null:
			planner.drag_end_cell = AttackPlan.NO_TARGET


func _process(_delta: float) -> void:
	if not visible:
		return
	var bounds := Hud.content_bounds(get_viewport_rect().size, Hud.safe_area_in_view(get_viewport()))
	content_left = bounds.x
	content_right = bounds.y
	queue_redraw()


static func squad_rect(view: Vector2, left: float, i: int) -> Rect2:
	return Rect2(Vector2(left + i * (SQUAD_TILE.x + Hud.BUTTON_GAP), Hud.row_y(view)), SQUAD_TILE)


static func info_rect(view: Vector2, left: float, right: float) -> Rect2:
	return Rect2(left, Hud.row_y(view) - INFO_H - 2, right - left, INFO_H)


## Dolny panel (#673): od opisu nad kafelkami do paska komunikatu, na całą szerokość treści.
static func panel_rect(view: Vector2, left: float, right: float) -> Rect2:
	var top := info_rect(view, left, right).position.y - PixelUi.PANEL_BORDER - PANEL_TOP
	return Rect2(left - PANEL_OUT, top, right - left + 2 * PANEL_OUT, view.y - Hud.BAR_H - top)


## Kafelek oddziału w ramce epoki (#673, Atak i Obrona): znak klasy, napis `label` wyśrodkowany obok
## i zielony znacznik po prawej, gdy `marked` (np. oddział ma zadanie z miejscem).
static func draw_squad_tile(ci: CanvasItem, r: Rect2, unit: int, label: String, active: bool, marked: bool = false) -> void:
	PixelUi.frame(ci, r, PixelUi.theme_age, active)
	var mark_x := r.position.x + TILE_IN
	var text_y := r.position.y + floorf((r.size.y - PixelFont.LINE) / 2.0)
	if PixelIcons.unit_region(unit).has_area():
		PixelIcons.draw_unit_badge(ci, Vector2(mark_x, r.position.y + floorf((r.size.y - PixelIcons.SIZE) / 2.0)), unit)
	else:
		PixelFont.draw_text(ci, Vector2(mark_x, text_y), UnitTypes.SHORT_NAMES[unit].left(1), Palette.INK)
	var text_left := mark_x + PixelIcons.SIZE + 1
	var text_right := r.end.x - TILE_IN - 3
	var x := maxf(text_left, text_left + floorf((text_right - text_left - PixelFont.text_width(label)) / 2.0))
	PixelFont.draw_text(ci, Vector2(x, text_y), label, Palette.INK)
	if marked:
		ci.draw_rect(Rect2(r.end.x - TILE_IN - 2, r.position.y + floorf((r.size.y - 2) / 2.0), 2, 2), Palette.VALID)


## Przycisk generała (#31): lewy górny róg pod górnym paskiem (ten sam na ekranie Obrona).
static func general_rect(left: float) -> Rect2:
	return Rect2(Vector2(left, Hud.BAR_H + 4), Hud.BUTTON_SIZE)


## Pasek napisu o zwiadzie (#576): na prawo od Generała, do kolumny przycisków.
static func scout_rect(left: float, right: float) -> Rect2:
	var g := general_rect(left)
	var x := g.end.x + 4
	return Rect2(x, g.position.y + 3, right - Hud.BUTTON_SIZE.x - Hud.BUTTON_GAP - x, INFO_H)


## Wskaźnik siły (#604) w lewym górnym rogu, pod przyciskiem generała (ten sam na Ataku i Obronie):
## ikona z HUD-u i napis, z 2 px marginesu tła wokół.
static func badge_rect(left: float, text: String) -> Rect2:
	var g := general_rect(left)
	return Rect2(g.position.x, g.end.y + 2, PixelIcons.MENU_SIZE + 4 + PixelFont.text_width(text) + 2,
			maxi(PixelFont.LINE, PixelIcons.MENU_SIZE) + 4)


## Lewy górny róg napisu wskaźnika `r`: za ikoną.
static func badge_text_pos(r: Rect2) -> Vector2:
	return r.position + Vector2(PixelIcons.MENU_SIZE + 4, 2)


## Rysuje wskaźnik siły: tło, ikonę `icon` (indeks PixelIcons.MENU) i napis.
static func draw_badge(ci: CanvasItem, r: Rect2, icon: int, text: String) -> void:
	ci.draw_rect(r, Color(Palette.SHADOW, PixelUi.DIM_BAR))
	PixelIcons.draw_menu(ci, r.position + Vector2(2, 2), icon)
	PixelFont.draw_text(ci, badge_text_pos(r), text, Palette.INK)


## Siła ataku (#604): suma sił oddziałów planu [rodzaj, liczba] (Strength.unit_power, jak siła armii).
static func strength(squads: Array) -> int:
	var total := 0
	for sq: Array in squads:
		total += int(sq[1]) * Strength.unit_power(int(sq[0]))
	return total


static func strength_text(squads: Array) -> String:
	return "Siła ataku %d" % strength(squads)


## Pole wskaźnika siły ataku: pod przyciskiem Generał.
static func strength_rect(left: float, text: String) -> Rect2:
	return badge_rect(left, text)


## Napis przycisku generała ataku: krótka nazwa wybranego albo „Generał”.
static func general_label(g: Generals) -> String:
	if g == null or g.attack_kind < 0:
		return GENERAL_LABEL
	return Generals.SHORT_NAMES[g.attack_kind]


## Komunikat po zmianie generała ataku.
static func general_message(g: Generals) -> String:
	if g.roster.is_empty():
		return "Najpierw zwerbuj generała w Dworze"
	var gen := g.get_general(g.attack_kind)
	return "Generał ataku: %s" % Generals.label(gen) if gen != null else "Atak bez generała"


## Panel listy manewrów (#673): od górnego paska (z miejscem na wstęgę) do kolumny przycisków, w wysokości
## `rows` wierszy (najwyżej PICK_ROWS).
static func picker_box(left: float, right: float, rows: int = PICK_ROWS) -> Rect2:
	var top := float(Hud.BAR_H + PixelUi.RIBBON_RISE + 1)
	var w := right - Hud.BUTTON_SIZE.x - Hud.BUTTON_GAP - left + PANEL_OUT
	var n := clampi(rows, 1, PICK_ROWS)
	var h := PICK_Y + n * PICK_H + (n - 1) * PICK_GAP + PixelUi.PANEL_BORDER + 1
	return Rect2(left - PANEL_OUT, top, w, h)


## Wiersz `i` listy manewrów w panelu listy: od lewej granicy treści do prawej ramki panelu.
static func pick_rect(right: float, left: float, i: int) -> Rect2:
	var box := picker_box(left, right)
	var w := box.end.x - PixelUi.PANEL_BORDER - 1 - left
	return Rect2(left, box.position.y + PICK_Y + i * (PICK_H + PICK_GAP), w, PICK_H)


## Pasek capacity łupu nad dolnym panelem (#235, #673).
static func capacity_rect(view: Vector2, left: float, right: float) -> Rect2:
	var top := panel_rect(view, left, right).position.y
	return Rect2(left, top - INFO_H - 2, right - left, INFO_H)


## Pasek capacity jest widoczny tylko przy zamkniętej liście manewrów: jej ostatni wiersz zajmuje
## to samo miejsce nad opisem rozkazu (review #252).
func capacity_visible() -> bool:
	return not picking


## Tekst capacity łupu armii, np. „Unosi łupu: 115 (wozy +100)”: ile surowców zabiorą wszyscy,
## jeśli wrócą (po bitwie liczą się tylko ocaleli).
static func capacity_text(army: Array) -> String:
	var text := "Unosi łupu: %d" % BattleResult.army_capacity(army)
	var wagons := BattleResult.wagon_capacity(army)
	if wagons > 0:
		text += " (wozy +%d)" % wagons
	return text


## Manewry na liście wyboru dla jednostki oddziału `unit`: Wóz ma sam Tabor (#235), inne jednostki te
## manewry poza Taborem, które umieją wykonać (#106; jednostka -1: wszystkie poza Taborem).
static func pick_list(unit: int) -> Array[int]:
	if unit == UnitTypes.Unit.WAGON:
		return [AttackPlan.Manoeuvre.CONVOY] as Array[int]
	var out: Array[int] = []
	for m in AttackPlan.MANOEUVRE_NAMES.size():
		if m != AttackPlan.Manoeuvre.CONVOY and (unit < 0 or AttackPlan.unit_can(m, unit)):
			out.append(m)
	return out


## Ile stron ma lista `n` manewrów: do PICK_ROWS jedna, inaczej po PICK_ROWS - 1 manewrów na stronę
## (ostatni wiersz to „Więcej”).
static func page_count(n: int) -> int:
	if n <= PICK_ROWS:
		return 1
	@warning_ignore("integer_division")
	return (n + PICK_ROWS - 2) / (PICK_ROWS - 1)


## Wiersze strony `page` listy `picks`: manewry, a przy kilku stronach na końcu MORE.
static func page_rows(picks: Array[int], page: int) -> Array[int]:
	var pages := page_count(picks.size())
	if pages == 1:
		return picks.duplicate()
	var per := PICK_ROWS - 1
	var from := clampi(page, 0, pages - 1) * per
	var out: Array[int] = picks.slice(from, mini(from + per, picks.size()))
	out.append(MORE)
	return out


## Cała lista manewrów (wiersze z lukami między nimi): dotknięcie w niej nie zamyka listy.
static func list_rect(left: float, right: float, rows: int = PICK_ROWS) -> Rect2:
	var first := pick_rect(right, left, 0)
	return first.merge(pick_rect(right, left, maxi(1, rows) - 1))


## Wiersz pod punktem na otwartej liście z `rows` wierszami albo -1.
static func pick_at(p: Vector2, left: float, right: float, rows: int = PICK_ROWS) -> int:
	for i in rows:
		if pick_rect(right, left, i).has_point(p):
			return i
	return -1


## Wiersze otwartej listy wybranego oddziału (bieżąca strona).
func _picks() -> Array[int]:
	return page_rows(_all_picks(), pick_page)


func _all_picks() -> Array[int]:
	var o := planner.order() if planner != null else null
	return pick_list(planner.unit_of(o.squad) if o != null else -1)


## Cel pod punktem: przycisk kolumny, oddział (SQUAD + numer od 0) albo NONE.
static func target_at(p: Vector2, view: Vector2, left: float, right: float, squad_count: int) -> int:
	for i in COLUMN.size():
		if Hud.column_rect(right, i).has_point(p):
			return COLUMN[i]
	for i in squad_count:
		if squad_rect(view, left, i).has_point(p):
			return Target.SQUAD + i
	if general_rect(left).has_point(p):
		return Target.GENERAL
	if panel_rect(view, left, right).has_point(p):
		return Target.PANEL
	return Target.NONE


func _input(event: InputEvent) -> void:
	if not visible or planner == null:
		return
	if _drag_end and event is InputEventScreenDrag:
		# drugi palec nie rusza kamery ani podglądu, dopóki uchwyt jest trzymany
		get_viewport().set_input_as_handled()
		var drag := event as InputEventScreenDrag
		if drag.index == _drag_index:
			_move_end_preview(drag.position)
		return
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	if _drag_end:
		get_viewport().set_input_as_handled()
		if not touch.pressed and touch.index == _drag_index:
			_finish_end_drag(touch.position)
		return
	var picks := _picks()
	if picking and picker_box(content_left, content_right, picks.size()).has_point(touch.position):
		# w panelu listy (z lukami między wierszami): wiersz wybiera manewr, reszta panelu nic nie robi
		get_viewport().set_input_as_handled()
		var row := pick_at(touch.position, content_left, content_right, picks.size())
		var hit := Target.PICK + row if row >= 0 else Target.NONE
		if touch.pressed:
			_pressed = hit
			return
		var was_row := _pressed
		_pressed = Target.NONE
		if hit != Target.NONE and hit == was_row:
			SoundFx.click()
			if picks[row] == MORE:
				next_page()
			else:
				choose(picks[row])
		return
	if _swallow_release and not touch.pressed:
		_swallow_release = false
		get_viewport().set_input_as_handled()
		return
	if picking and touch.pressed:
		# poza listą: zamyka ją, a przycisk albo oddział pod palcem działa od razu; mapa i sam Manewr
		# tylko zamykają listę (puszczenie palca nie stawia punktu trasy ani nie otwiera listy znowu)
		picking = false
		var under := target_at(touch.position, get_viewport_rect().size, content_left, content_right, planner.squads.size())
		if under == Target.NONE or under == Target.MANOEUVRE:
			get_viewport().set_input_as_handled()
			_pressed = Target.NONE
			_swallow_release = true
			hint.emit(AttackPlanner.HINT)
			return
	var t := target_at(touch.position, get_viewport_rect().size, content_left, content_right, planner.squads.size())
	if touch.pressed:
		_pressed = t
		if t != Target.NONE:
			get_viewport().set_input_as_handled()
			return
		# mapa: uchwyt końca strzałki zamiast kamery / punktu trasy
		var o := planner.order()
		if o != null and AttackPlanner.hit_end(o, planner.bot, _world_of(touch.position), _end_hit_world()):
			get_viewport().set_input_as_handled()
			_drag_end = true
			_drag_index = touch.index
			planner.drag_end_cell = AttackPlanner.end_cell(o, planner.bot)
			planner.queue_redraw()
			hint.emit("Przenieś koniec: upuść na budynek")
		return
	var was := _pressed
	_pressed = Target.NONE
	if was == Target.NONE:
		return
	get_viewport().set_input_as_handled()
	if t == was and was != Target.PANEL:
		SoundFx.click()
		activate(was)


## Połowa celu dotyku uchwytu w pikselach świata: na ekranie zawsze co najmniej 12×12 px
## logicznych, także przy oddaleniu 0,5×.
func _end_hit_world() -> float:
	var cam := get_viewport().get_camera_2d() as PanZoomCamera
	return AttackPlanner.END_HIT / PanZoomCamera.scale_of(cam.zoom_level) if cam != null else float(AttackPlanner.END_HIT)


## Piksel świata pod punktem ekranu (kamera planu; bez kamery: sam punkt).
func _world_of(screen: Vector2) -> Vector2:
	var cam := get_viewport().get_camera_2d() as PanZoomCamera
	return cam.screen_to_world(screen) if cam != null else screen


func _move_end_preview(screen: Vector2) -> void:
	var world := _world_of(screen)
	planner.drag_end_cell = Vector2i((world / TerrainMap.CELL).floor())
	planner.queue_redraw()


func _finish_end_drag(screen: Vector2) -> void:
	_drag_end = false
	_drag_index = -1
	planner.drag_end_cell = AttackPlan.NO_TARGET
	var o := planner.order()
	if o == null or planner.bot == null:
		planner.queue_redraw()
		return
	var cell := Vector2i((_world_of(screen) / TerrainMap.CELL).floor())
	changed.emit(AttackPlanner.set_end(o, planner.bot.grid, cell, planner.intel))
	planner.queue_redraw()


## Działanie przycisku (też z testów).
func activate(t: int) -> void:
	var o := planner.order()
	if t >= Target.SQUAD:
		picking = false
		planner.selected = t - Target.SQUAD + 1
		changed.emit("Oddział %d: %s" % [planner.selected, AttackPlanner.HINT])
		return
	match t:
		Target.ATTACK:
			attack_requested.emit()
			return
		Target.BACK:
			back_requested.emit()
			return
		Target.GENERAL:
			if generals != null:
				generals.next_attack(commander)
				changed.emit(general_message(generals))
			return
	if o == null:
		return
	match t:
		Target.MANOEUVRE:
			picking = not picking
			pick_page = 0
			hint.emit("Oddział %d: wybierz manewr" % o.squad if picking else AttackPlanner.HINT)
		Target.START:
			AttackPlanner.next_start(o, planner.squads.size())
			changed.emit("Start: %s" % AttackPlanner.start_text(o))
		Target.RETREAT:
			o.retreat_percent = AttackPlanner.next_retreat(o.retreat_percent)
			changed.emit("Odwrót: %s" % AttackPlanner.retreat_text(o.retreat_percent))
		Target.CLEAR:
			AttackPlanner.clear(o)
			changed.emit("Cel i trasa wyczyszczone")


## Czego brakuje oddziałowi wybranemu w planie do manewru `m` (pusty napis: dostępny).
func missing_for(m: int) -> String:
	var o := planner.order()
	if o == null:
		return ""
	return AttackPlan.missing(m, planner.unit_of(o.squad), planner.age, planner.research)


## Następna strona listy manewrów (wiersz „Więcej”), po ostatniej znów pierwsza.
func next_page() -> void:
	var pages := page_count(_all_picks().size())
	pick_page = (pick_page + 1) % pages
	hint.emit("Manewry: strona %d z %d" % [pick_page + 1, pages])
	queue_redraw()


## Wybór manewru `m` z listy (też z testów): dostępny staje się rozkazem i zamyka listę, niedostępny
## zostawia listę otwartą i mówi na pasku, czego brakuje. Osłona (#106) dostaje osłaniany oddział
## (AttackPlanner.next_escort), a jej ponowny wybór przełącza go na kolejny; tak samo Wieża oblężnicza (#458)
## oddział z Wieżą.
func choose(m: int) -> void:
	var o := planner.order()
	if o == null or m < 0 or m >= AttackPlan.MANOEUVRE_NAMES.size():
		return
	var why := missing_for(m)
	if not why.is_empty():
		hint.emit("%s: %s" % [AttackPlan.MANOEUVRE_NAMES[m], why])
		return
	if AttackPlan.uses_escort(m):
		var units := AttackPlanner.unit_list(planner.squads)
		var was := o.manoeuvre
		var was_escort := o.escort
		o.manoeuvre = m
		if was == m or not AttackPlanner.escort_ok(o, planner.squads.size(), units):
			AttackPlanner.next_escort(o, planner.squads.size(), units)
		if o.escort == 0:
			o.manoeuvre = was  # rozkaz bez zmian
			o.escort = was_escort
			hint.emit("Osłona: potrzebny drugi oddział" if m == AttackPlan.Manoeuvre.COVER \
					else "Wieża oblężnicza: potrzebny oddział z Wieżą")
			return
	else:
		o.escort = 0
	o.manoeuvre = m
	picking = false
	changed.emit(AttackPlanner.describe(o)[0])


func _draw() -> void:
	if planner == null:
		return
	var view := get_viewport_rect().size
	for i in COLUMN.size():
		Hud.paint_button(self, Hud.column_rect(content_right, i), LABELS[i], _pressed == COLUMN[i], false)
	if not picking:
		Hud.paint_button(self, general_rect(content_left), general_label(generals), _pressed == Target.GENERAL, false)
		var strength_label := strength_text(planner.squads)
		draw_badge(self, strength_rect(content_left, strength_label), ARMY_ICON, strength_label)
		if not scout_note.is_empty():
			var sr := scout_rect(content_left, content_right)
			draw_rect(Rect2(sr.position, Vector2(mini(PixelFont.text_width(scout_note) + 4, int(sr.size.x)), sr.size.y)),
					Color(Palette.SHADOW, PixelUi.DIM_BAR))
			PixelFont.draw_text(self, sr.position + Vector2(2, 1), scout_note, Palette.THATCH[2])
	var o := planner.order()
	PixelUi.panel(self, panel_rect(view, content_left, content_right), PixelUi.theme_age)
	if o != null:
		var info := info_rect(view, content_left, content_right)
		var text := AttackPlanner.describe(o)
		PixelFont.draw_text(self, info.position + Vector2(2, 1), "%d. %s" % [o.squad, text[0]], Palette.INK)
		PixelFont.draw_right(self, info.end.x - 2, info.position.y + 1, text[1], Palette.THATCH[2])
	if capacity_visible():
		var cap := capacity_rect(view, content_left, content_right)
		var cap_text := capacity_text(planner.squads)
		draw_rect(Rect2(cap.position, Vector2(PixelFont.text_width(cap_text) + 4, cap.size.y)), Color(Palette.SHADOW, PixelUi.DIM_BAR))
		PixelFont.draw_text(self, cap.position + Vector2(2, 1), cap_text, Palette.THATCH[2])
	for i in planner.squads.size():
		var sq: Array = planner.squads[i]
		draw_squad_tile(self, squad_rect(view, content_left, i), int(sq[0]), "%d×%d" % [i + 1, int(sq[1])],
				_pressed == Target.SQUAD + i or planner.selected == i + 1)
	if picking:
		_draw_picker()


## Druga linia wiersza niedostępnego manewru: „Niedostępne: …”, gdy jednostka oddziału go nie umie
## (stała niezdolność), inaczej „Wymaga: …” (epoka, badanie).
static func reason_line(m: int, unit: int, why: String) -> String:
	var unit_ok := unit < 0 or AttackPlan.unit_can(m, unit)
	return ("Wymaga: " if unit_ok else "Niedostępne: ") + why


## Napis wstęgi listy manewrów: „Manewry: 1. Topornik”.
static func picker_title(squad: int, unit: int) -> String:
	return "%s: %d. %s" % [PICK_TITLE, squad, UnitTypes.SHORT_NAMES[unit]] if unit >= 0 else PICK_TITLE


## Lista manewrów w panelu ze wstęgą (#673): każdy manewr w ramce epoki z nazwą i opisem; wybrany
## wciśnięty z ptaszkiem, zablokowany ciemny z kłódką i czerwonym „Wymaga: …”, Więcej z numerem strony.
func _draw_picker() -> void:
	var o := planner.order()
	if o == null:
		return
	var theme := PixelUi.theme_age
	var picks := _picks()
	var box := picker_box(content_left, content_right, picks.size())
	var unit := planner.unit_of(o.squad)
	PixelUi.panel(self, box, theme)
	PixelUi.ribbon(self, box, picker_title(o.squad, unit), theme)
	var pages := page_count(_all_picks().size())
	for row in picks.size():
		var m := picks[row]
		var r := pick_rect(content_right, content_left, row)
		var pressed := _pressed == Target.PICK + row
		var at := r.position + Vector2(PICK_IN, 2)
		if m == MORE:
			PixelUi.frame(self, r, theme, pressed)
			PixelFont.draw_text(self, at, MORE_LABEL, Palette.INK)
			PixelFont.draw_text(self, at + Vector2(0, PixelFont.LINE), "strona %d z %d" % [pick_page + 1, pages],
					Palette.THATCH[2])
			continue
		var why := missing_for(m)
		var chosen := o.manoeuvre == m
		var locked := not why.is_empty()
		PixelUi.frame(self, r, theme, chosen or pressed, locked and not pressed)
		var mark_x := r.end.x - PICK_IN - PixelIcons.RES_SIZE
		var mark_y := r.position.y + floorf((r.size.y - PixelIcons.RES_SIZE) / 2.0)
		if locked:
			PixelIcons.draw_lock(self, Vector2(mark_x, mark_y))
		elif chosen:
			_draw_check(Vector2(mark_x, mark_y + 1))
		var text_w := int(mark_x - at.x) - 2
		PixelFont.draw_text(self, at, ResearchPanel.fit_text(AttackPlan.MANOEUVRE_NAMES[m], text_w),
				Palette.WOOD[2] if locked else Palette.INK)
		var line := AttackPlan.MANOEUVRE_DESC[m] if not locked else reason_line(m, unit, why)
		PixelFont.draw_text(self, at + Vector2(0, PixelFont.LINE), ResearchPanel.fit_text(line, text_w),
				Palette.ACCENT if locked else Palette.THATCH[2])


## Ptaszek wybranego manewru: 7×5 px w kolorze VALID.
const CHECK_ROWS: Array[String] = ["......X", ".....X.", "X...X..", ".X.X...", "..X...."]


func _draw_check(at: Vector2) -> void:
	for y in CHECK_ROWS.size():
		for x in CHECK_ROWS[y].length():
			if CHECK_ROWS[y][x] == "X":
				draw_rect(Rect2(at.x + x, at.y + y, 1, 1), Palette.VALID)
