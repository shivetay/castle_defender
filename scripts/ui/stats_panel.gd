class_name StatsPanel
extends Node2D
## Statystyki zamku z karty Dworu (#564), na przyciemnionym zamku. Trzy zakładki: Gospodarka (zapas, pojemność
## i produkcja netto na godzinę każdego surowca), Zbrojownia (towary: zapas i tempo, przepis bez wejścia z dopiskiem
## „brak: …”) i Wojsko (żołnierze i limit, utrzymanie, siła armii i obrony z przyrostem po kolejce, morale załogi
## z rozbiciem na źródła, jednostki). Wiersze liczą statyczne funkcje z danych zamku, bez sieci i bez nowych pól
## w zapisie; main nalicza stan do bieżącej chwili przy otwarciu i co REFRESH_MS, dopóki panel jest otwarty
## (refresh_requested). Lista przewija się przeciąganiem o całe wiersze albo strzałkami.
## Panel sam obsługuje dotyk, więc nic nie trafia do kamery ani do HUD.
@warning_ignore_start("integer_division")

## Co sekundę main nalicza stan i podaje nowe wiersze (set_rows).
signal refresh_requested
signal closed

enum Tab { ECONOMY, ARMORY, ARMY }
enum Target { NONE = -1, ECONOMY, ARMORY, ARMY, CLOSE, UP, DOWN }
## Ikona przed napisem wiersza.
enum Icon { NONE, RES, GOOD, UNIT, MENU }

const TITLE := "Statystyki"
const TAB_LABELS: Array[String] = ["Gospodarka", "Zbrojownia", "Wojsko"]
const CLOSE_LABEL := "Wróć"
const MESSAGE := "Statystyki zamku: stan na teraz"
const EMPTY_TEXTS: Array[String] = ["", "Zbrojownia pusta, żaden wytwórca nie pracuje", ""]
const REFRESH_MS := 1000
## Wiersz: ikona, napis, wartość (do prawej do VALUE_RIGHT) i dopisek za nią.
const ROW_H := 9
const LABEL_X := 9
const VALUE_RIGHT := 136
const NOTE_X := 142
const SUFFIX_RATE := "/h"
const FULL_NOTE := "pełny"
## Złoto z Poborcy podatkowego na dobę (#372).
const TAX_NOTE := "+%d/24 h"
const MISSING_PREFIX := "brak:"
const QUEUE_NOTE := "+%d po kolejce"
const TRAINING_NOTE := "+%d w szkoleniu"

const PANEL_TOP := RankingPanel.PANEL_TOP
const TAB_H := RankingPanel.TAB_H
const TAB_PAD := RankingPanel.TAB_PAD
const LIST_Y := RankingPanel.LIST_Y
const LIST_INSET := RankingPanel.LIST_INSET
const ARROW := RankingPanel.ARROW
const SCROLLBAR_W := RankingPanel.SCROLLBAR_W

var tab: int = Tab.ECONOMY
## Wiersze trzech zakładek (Tab): każdy wiersz to row().
var tabs: Array = [[], [], []]
var scroll := 0
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET

var _pressed: int = Target.NONE
var _drag := 0.0
var _since_ms := 0


func open() -> void:
	visible = true
	tab = Tab.ECONOMY
	scroll = 0
	_drag = 0.0
	_pressed = Target.NONE
	_since_ms = 0
	queue_redraw()


func close() -> void:
	visible = false
	closed.emit()


## Nowe wiersze (z build()); przewinięcie zostaje, ale nie dalej niż koniec listy.
func set_rows(new_tabs: Array) -> void:
	tabs = new_tabs
	scroll = clampi(scroll, 0, max_scroll(rows().size(), visible_rows(_view())))
	queue_redraw()


func rows() -> Array:
	return tabs[tab] as Array


func _view() -> Vector2:
	return get_viewport_rect().size if is_inside_tree() else Vector2(320, 180)


func _process(delta: float) -> void:
	if not visible:
		return
	var bounds := Hud.content_bounds(get_viewport_rect().size, Hud.safe_area_in_view(get_viewport()))
	if bounds.x != content_left or bounds.y != content_right:
		content_left = bounds.x
		content_right = bounds.y
		queue_redraw()
	_since_ms += int(delta * 1000.0)
	if _since_ms >= REFRESH_MS:
		_since_ms = 0
		refresh_requested.emit()


# --- Dane (bez stanu, testy) -------------------------------------------------------------------

## Wiersz listy: [Icon, indeks ikony, napis, kolor napisu, wartość, dopisek, kolor dopisku].
static func row(icon: int, index: int, label: String, value: String = "", note: String = "",
		note_col: Color = Palette.WOOD[3], label_col: Color = Palette.INK) -> Array:
	return [icon, index, label, label_col, value, note, note_col]


## Nagłówek sekcji (bez ikony i wartości, w kolorze strzechy).
static func header(label: String) -> Array:
	return row(Icon.NONE, 0, label, "", "", Palette.WOOD[3], Palette.THATCH[2])


## Cykle na godzinę każdego przepisu GoodsConfig.RECIPES przy gotowych wytwórcach zamku (wszystkie budynki
## jednego wytwórcy razem).
static func recipe_cycles(grid: BuildGrid) -> Array[int]:
	var producers := Goods.producers(grid)
	var out: Array[int] = []
	for recipe in GoodsConfig.RECIPES.size():
		var n := 0
		for level: int in producers.get(GoodsConfig.RECIPES[recipe][0], []) as Array:
			n += GoodsConfig.cycles_per_hour(recipe, level)
		out.append(n)
	return out


## Nominalne tempo towarów na godzinę: wyjścia przepisów (z mnożnikiem Odlewni dział, #960) minus zużycie przez dalsze
## przepisy, przy pełnych wejściach.
static func goods_rates(grid: BuildGrid) -> Array[int]:
	var cycles := recipe_cycles(grid)
	var producers := Goods.producers(grid)
	var out: Array[int] = []
	for g in GoodsConfig.count():
		out.append(0)
	for recipe in cycles.size():
		var row_def: Array = GoodsConfig.RECIPES[recipe]
		for g: int in row_def[4] as Dictionary:
			out[g] -= int((row_def[4] as Dictionary)[g]) * cycles[recipe]
		var factor := GoodsConfig.output_factor(recipe, producers)
		for g: int in row_def[5] as Dictionary:
			out[g] += int((row_def[5] as Dictionary)[g]) * factor * cycles[recipe]
	return out


## Produkcja surowców netto na godzinę: budynki z premiami, utrzymanie armii `upkeep`, okna ×2 trwające w `now_ms`
## i nominalny bilans wytwórców (zużywają drewno i kamień, Chata myśliwego daje żywność).
static func resource_rates(grid: BuildGrid, research: Research, economy: Economy, upkeep: int,
		now_ms: int) -> Array[int]:
	var out := Economy.net_rates(grid, research, upkeep)
	if economy != null:
		out = economy.boosted_rates(out, Economy.rates(grid, research), now_ms)
	var cycles := recipe_cycles(grid)
	for recipe in cycles.size():
		var row_def: Array = GoodsConfig.RECIPES[recipe]
		for res: int in row_def[3] as Dictionary:
			out[res] -= int((row_def[3] as Dictionary)[res]) * cycles[recipe]
		for res: int in row_def[6] as Dictionary:
			out[res] += int((row_def[6] as Dictionary)[res]) * cycles[recipe]
	return out


## Towary, których każdy czynny przepis stoi z braku wejścia: towar → nazwa brakującego wejścia (Cięciwa ze ścięgien
## bez lnu się nie liczy). Wejście brakuje, gdy jego zapas nie starcza na cykl, a nic go nie dorabia (towar bez
## wytwórcy, surowiec bez dodatniej produkcji `res_rates`).
static func missing_inputs(grid: BuildGrid, economy: Economy, goods: Goods, res_rates: Array[int]) -> Dictionary:
	var cycles := recipe_cycles(grid)
	var made: Array[bool] = []
	for g in GoodsConfig.count():
		made.append(false)
	for recipe in cycles.size():
		if cycles[recipe] > 0:
			for g: int in GoodsConfig.RECIPES[recipe][5] as Dictionary:
				made[g] = true
	var out := {}
	var working := {}
	for recipe in cycles.size():
		if cycles[recipe] <= 0:
			continue
		var row_def: Array = GoodsConfig.RECIPES[recipe]
		var missing := ""
		for res: int in row_def[3] as Dictionary:
			if economy.amounts[res] < int((row_def[3] as Dictionary)[res]) and res_rates[res] <= 0:
				missing = Lang.t(EconomyConfig.NAMES[res])
				break
		if missing.is_empty():
			for g: int in row_def[4] as Dictionary:
				if goods.amounts[g] < int((row_def[4] as Dictionary)[g]) and not made[g]:
					missing = Lang.t(GoodsConfig.NAMES[g])
					break
		for g: int in row_def[5] as Dictionary:
			if missing.is_empty():
				working[g] = true
			elif not out.has(g):
				out[g] = missing
	for g: int in working:
		out.erase(g)
	return out


## Źródła morale załogi na start obrony: [napis, wartość], od startu BattleConfig.MORALE_START. Jak w bitwie:
## Kapliczka albo Kaplica, U1, U3, perk władcy i komendant Wódz drużyny (+10 całej załodze).
static func morale_parts(grid: BuildGrid, research: Research, plan: DefensePlan, gens: Generals) -> Array:
	var out: Array = [["Start", BattleConfig.MORALE_START]]
	var chapel := BattleConfig.chapel_morale(grid)
	if chapel > 0:
		out.append([BuildingTypes.short_name_of(BuildingTypes.Kind.CHAPEL, chapel_level(grid)), chapel])
	if research != null and research.is_done("U1"):
		out.append([TechTree.tech_name("U1"), BattleConfig.MORALE_U1_DEFENDERS])
	if research != null and research.is_done("U3"):
		out.append([TechTree.tech_name("U3"), BattleConfig.MORALE_U3_DEFENDERS])
	var perk := grid.ruler_perk if grid != null else -1
	if RulerPerks.beloved_morale(perk) > 0:
		out.append([Lang.t("Władca: %s") % RulerPerks.perk_name(perk), RulerPerks.beloved_morale(perk)])
	var innate := Rulers.defense_morale(grid.ruler) if grid != null else 0
	if innate != 0:
		out.append([Rulers.ruler_name(grid.ruler), innate])
	var commander := plan.commander_general(gens) if plan != null else null
	if commander != null and commander.kind == Generals.Kind.CHIEF:
		out.append(["Komendant: %s" % Lang.short(Generals.SHORT_NAMES[Generals.Kind.CHIEF]), Generals.CHIEF_MORALE])
	return out


## Najwyższy ukończony poziom Kapliczki albo Kaplicy (0 bez niej).
static func chapel_level(grid: BuildGrid) -> int:
	var best := 0
	if grid != null:
		for id: int in grid.buildings:
			if grid.kinds[id] == BuildingTypes.Kind.CHAPEL:
				best = maxi(best, int(grid.levels.get(id, 0)))
	return best


## Morale załogi na start obrony: suma źródeł, najwyżej BattleConfig.MORALE_MAX.
static func morale(parts: Array) -> int:
	var total := 0
	for p: Array in parts:
		total += int(p[1])
	return clampi(total, 0, BattleConfig.MORALE_MAX)


## O ile urośnie siła armii, gdy skończy się szkolenie (Strength.army liczy tylko wyszkolonych).
static func army_growth(r: Recruitment) -> int:
	var total := 0
	if r != null:
		for o in r.orders:
			total += Strength.unit_power(o.unit)
	return total


## O ile urośnie siła obrony po kolejce: szkoleni (w garnizonie z premią, jak w Strength.crew) i umocnienia
## w budowie albo ulepszaniu (do najwyższego poziomu z kolejki, odcinek liczony kratka po kratce).
static func defense_growth(r: Recruitment, plan: DefensePlan, grid: BuildGrid, queue: BuildQueue) -> int:
	var total := 0
	if r != null:
		for o in r.orders:
			var garrison := plan != null and plan.in_garrison(o.squad_id)
			total += Strength.defense_power(o.unit, BattleConfig.GARRISON_HP_PERCENT if garrison else 100)
	if queue == null or grid == null:
		return total
	var target := {}
	var cells := {}
	for o in queue.orders:
		if not Strength.FORTS.has(o.kind):
			continue
		target[o.building_id] = maxi(int(target.get(o.building_id, 0)), o.level)
		cells[o.building_id] = maxi(int(cells.get(o.building_id, 1)), 1 + o.extra_ids.size())
	for id: int in target:
		var kind := int(grid.kinds.get(id, -1))
		var now_level := int(grid.levels.get(id, 0))
		var gain := Strength.fort_power(kind, int(target[id])) - Strength.fort_power(kind, now_level)
		total += maxi(0, gain) * int(cells[id])
	return total


static func rate_text(rate: int) -> String:
	return "%+d%s" % [rate, SUFFIX_RATE]


static func rate_color(rate: int) -> Color:
	if rate < 0:
		return Palette.ACCENT
	return Palette.VALID if rate > 0 else Palette.WOOD[3]


## Gospodarka: wiersz na surowiec, zapas/pojemność i produkcja netto na godzinę. Złoto z gotowym Poborcą podatkowym
## (#372) dostaje stawkę na dobę ze skrzyni.
static func economy_rows(grid: BuildGrid, research: Research, economy: Economy, r: Recruitment,
		now_ms: int) -> Array:
	var rates := resource_rates(grid, research, economy, r.army_upkeep() if r != null else 0, now_ms)
	var caps := Economy.capacities_for(grid)
	var out: Array = []
	for res in EconomyConfig.NAMES.size():
		var have := economy.amounts[res]
		var value := str(have)
		var note := rate_text(rates[res])
		var col := rate_color(rates[res])
		if EconomyConfig.is_capped(res):
			value = "%d/%d" % [have, caps[res]]
			if have >= caps[res]:
				note += " " + Lang.t(FULL_NOTE)
		elif res == EconomyConfig.Res.GOLD and TaxCollector.has_collector(grid):
			var tax := Lang.t(TAX_NOTE) % TaxCollector.rate(grid.age())
			note = tax if rates[res] == 0 else "%s %s" % [note, tax]
			col = Palette.VALID
		out.append(row(Icon.RES, res, Lang.t(EconomyConfig.NAMES[res]), value, note, col))
	return out


## Zbrojownia: towary z wytwórcą albo w zapasie, w kolejności GoodsConfig.
static func armory_rows(grid: BuildGrid, research: Research, economy: Economy, goods: Goods, r: Recruitment,
		now_ms: int) -> Array:
	var rates := goods_rates(grid)
	var res_rates := resource_rates(grid, research, economy, r.army_upkeep() if r != null else 0, now_ms)
	var missing := missing_inputs(grid, economy, goods, res_rates)
	var out: Array = []
	for g in GoodsConfig.count():
		if rates[g] == 0 and goods.amounts[g] <= 0 and not missing.has(g):
			continue
		var note := rate_text(rates[g]) if rates[g] != 0 else ""
		var col := rate_color(rates[g])
		if missing.has(g):
			note = (note + " " if not note.is_empty() else "") + Lang.t(MISSING_PREFIX) + " " + str(missing[g])
			col = Palette.ACCENT
		out.append(row(Icon.GOOD, g, Lang.t(GoodsConfig.NAMES[g]), str(goods.amounts[g]), note, col))
	return out


## Wojsko: armia i utrzymanie, siła z przyrostem po kolejce, morale załogi z rozbiciem i jednostki.
static func army_rows(grid: BuildGrid, research: Research, r: Recruitment, plan: DefensePlan, gens: Generals,
		queue: BuildQueue) -> Array:
	var out: Array = [header(Lang.t("Armia"))]
	var training := r.orders.size()
	# ludzie według klasy (#862, ADR 0121), a limit dalej w miejscach oddziałów
	out.append(row(Icon.MENU, AttackPanel.ARMY_ICON, Lang.t("Żołnierze"), str(r.army_men()),
			Lang.t(TRAINING_NOTE) % r.training_men() if training > 0 else "", Palette.VALID))
	out.append(row(Icon.MENU, AttackPanel.ARMY_ICON, Lang.t("Miejsca w armii"),
			"%d/%d" % [r.army_size() + training, Recruitment.army_limit(grid)]))
	var upkeep_limit := Recruitment.upkeep_limit(grid, research)
	out.append(row(Icon.RES, EconomyConfig.Res.FOOD, Lang.t("Utrzymanie"), "%d/%d" % [r.upkeep_used(), upkeep_limit],
			Lang.t("żywność") + SUFFIX_RATE, Palette.ACCENT if r.upkeep_used() > upkeep_limit else Palette.WOOD[3]))
	var army_gain := army_growth(r)
	out.append(row(Icon.MENU, AttackPanel.ARMY_ICON, Lang.t("Siła armii"), str(Strength.army(r)),
			Lang.t(QUEUE_NOTE) % army_gain if army_gain > 0 else "", Palette.VALID))
	var defense_gain := defense_growth(r, plan, grid, queue)
	out.append(row(Icon.MENU, AttackPanel.DEFENCE_ICON, Lang.t("Siła obrony"), str(Strength.defense(r, plan, grid)),
			Lang.t(QUEUE_NOTE) % defense_gain if defense_gain > 0 else "", Palette.VALID))
	var parts := morale_parts(grid, research, plan, gens)
	out.append(header(Lang.t("Morale załogi: %d/%d") % [morale(parts), BattleConfig.MORALE_MAX]))
	for i in parts.size():
		var v := int(parts[i][1])
		out.append(row(Icon.NONE, 0, parts[i][0] as String, str(v) if i == 0 else "%+d" % v))
	var units: Array = []
	for u in UnitTypes.count():
		var n := r.army_of(u)
		var t := r.in_training(u)
		if n > 0 or t > 0:
			units.append(row(Icon.UNIT, u, UnitTypes.unit_name(u), str(RecruitmentConfig.men(u, n)),
					Lang.t(TRAINING_NOTE) % RecruitmentConfig.men(u, t) if t > 0 else "", Palette.VALID))
	if not units.is_empty():
		out.append(header(Lang.t("Jednostki")))
		out.append_array(units)
	return out


## Wiersze trzech zakładek (Tab) ze stanu zamku.
static func build(grid: BuildGrid, research: Research, economy: Economy, goods: Goods, r: Recruitment,
		plan: DefensePlan, gens: Generals, queue: BuildQueue, now_ms: int) -> Array:
	return [economy_rows(grid, research, economy, r, now_ms), armory_rows(grid, research, economy, goods, r, now_ms),
		army_rows(grid, research, r, plan, gens, queue)]


# --- Układ (bez stanu, testy) ------------------------------------------------------------------

static func panel_rect(view: Vector2, left: float, right: float) -> Rect2:
	return RankingPanel.panel_rect(view, left, right)


static func list_bottom(view: Vector2) -> float:
	return RankingPanel.list_bottom(view)


static func visible_rows(view: Vector2) -> int:
	# 1 px powietrza nad dolną ramką: tekst ostatniego wiersza jej nie dotyka
	return maxi(1, int((list_bottom(view) - LIST_Y - 1) / ROW_H))


static func max_scroll(count: int, shown: int) -> int:
	return maxi(0, count - shown)


static func row_rect(i: int, left: float, right: float) -> Rect2:
	return Rect2(left + LIST_INSET, LIST_Y + i * ROW_H, right - left - 2 * LIST_INSET - ARROW - 3, ROW_H)


## Zakładki na górnej krawędzi panelu, wyrównane do jego prawego rogu (jak w rankingu).
static func tab_rect(k: int, right: float) -> Rect2:
	var x := right - PixelUi.PANEL_BORDER
	for i in range(TAB_LABELS.size() - 1, k - 1, -1):
		x -= PixelFont.text_width(Lang.t(TAB_LABELS[i])) + TAB_PAD + (Hud.BUTTON_GAP if i < TAB_LABELS.size() - 1 else 0)
	return Rect2(x, PANEL_TOP - TAB_H, PixelFont.text_width(Lang.t(TAB_LABELS[k])) + TAB_PAD, TAB_H)


static func ribbon_rect(view: Vector2, left: float, right: float) -> Rect2:
	return PixelUi.ribbon_rect(panel_rect(view, left, right), Lang.t(TITLE))


static func up_rect(right: float) -> Rect2:
	return RankingPanel.up_rect(right)


static func down_rect(view: Vector2, right: float) -> Rect2:
	return RankingPanel.down_rect(view, right)


static func close_rect(view: Vector2, right: float) -> Rect2:
	return Hud.right_corner_rect(view, right)


static func target_at(p: Vector2, view: Vector2, left: float, right: float) -> int:
	for k in TAB_LABELS.size():
		if tab_rect(k, right).has_point(p):
			return k  # Target.ECONOMY, ARMORY i ARMY mają numery Tab
	if close_rect(view, right).has_point(p):
		return Target.CLOSE
	if up_rect(right).has_point(p):
		return Target.UP
	if down_rect(view, right).has_point(p):
		return Target.DOWN
	return Target.NONE


## Nowe przewinięcie po przeciągnięciu o `dy` px, o całe wiersze; zwraca [przewinięcie, reszta przeciągnięcia].
static func drag_scroll(current: int, acc: float, dy: float, count: int, shown: int) -> Array:
	var total := acc + dy
	var steps := int(total / ROW_H)
	var next := clampi(current - steps, 0, max_scroll(count, shown))
	return [next, total - steps * ROW_H]


## Napis wiersza przycięty tak, żeby nie wszedł na kolumnę wartości.
static func label_text(r: Array) -> String:
	if (r[4] as String).is_empty() and (r[5] as String).is_empty():
		return r[2] as String  # nagłówek bez wartości może zająć cały wiersz
	return TargetPicker.fit(r[2] as String, VALUE_RIGHT - PixelFont.text_width(r[4] as String) - 4 - LABEL_X)


## Dopisek wiersza przycięty do szerokości wiersza `w`.
static func note_text(r: Array, w: int) -> String:
	return TargetPicker.fit(r[5] as String, w - NOTE_X)


func _activate(t: int) -> void:
	match t:
		Target.ECONOMY, Target.ARMORY, Target.ARMY:
			if t != tab:
				tab = t
				scroll = 0
				_drag = 0.0
		Target.UP, Target.DOWN:
			var shown := visible_rows(_view())
			scroll = clampi(scroll + (1 if t == Target.DOWN else -1), 0, max_scroll(rows().size(), shown))
		Target.CLOSE:
			close()
	queue_redraw()


# --- Dotyk -------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not visible:
		return
	var view := get_viewport_rect().size
	var drag := event as InputEventScreenDrag
	if drag != null:
		get_viewport().set_input_as_handled()
		var res := drag_scroll(scroll, _drag, drag.relative.y, rows().size(), visible_rows(view))
		_drag = res[1] as float
		if res[0] as int != scroll:
			scroll = res[0] as int
			queue_redraw()
		return
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	if touch.position.y < Hud.BAR_H or touch.position.y >= view.y - Hud.BAR_H:
		return
	get_viewport().set_input_as_handled()
	var t := target_at(touch.position, view, content_left, content_right)
	if touch.pressed:
		_pressed = t
		_drag = 0.0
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
	var ta := PixelUi.theme_age
	PixelUi.screen_backdrop(self, Rect2(0, Hud.BAR_H, view.x, view.y - 2 * Hud.BAR_H))
	var box := panel_rect(view, content_left, content_right)
	PixelUi.panel(self, box, ta)
	for k in TAB_LABELS.size():
		PixelUi.tab(self, tab_rect(k, content_right), Lang.t(TAB_LABELS[k]), ta, k == tab, _pressed == k)
	PixelUi.ribbon(self, box, Lang.t(TITLE), ta)
	var list := rows()
	var shown := visible_rows(view)
	if list.is_empty():
		PixelFont.draw_centered(self, Rect2(box.position.x, LIST_Y, box.size.x, list_bottom(view) - LIST_Y),
				Lang.t(EMPTY_TEXTS[tab]), Palette.WOOD[3])
	for i in mini(shown, list.size() - scroll):
		_draw_row(row_rect(i, content_left, content_right), list[scroll + i] as Array)
	_draw_scroll(view, shown, list.size())
	PixelUi.action_button(self, close_rect(view, content_right), PixelIcons.ACTION_BACK, Lang.t(CLOSE_LABEL), ta,
			_pressed == Target.CLOSE, false)


func _draw_row(r: Rect2, item: Array) -> void:
	var at := r.position
	var icon := int(item[0])
	var index := int(item[1])
	match icon:
		Icon.RES:
			PixelIcons.draw_resource(self, at + Vector2(0, PixelFont.icon_top(PixelIcons.RES_SIZE)), index)
		Icon.GOOD:
			PixelIcons.draw_good(self, at + Vector2(1, PixelFont.icon_top(PixelIcons.SIZE)), index)
		Icon.UNIT:
			PixelIcons.draw_unit(self, at + Vector2(1, PixelFont.icon_top(PixelIcons.SIZE)), index)
		Icon.MENU:
			PixelIcons.draw_menu(self, at + Vector2(0, PixelFont.icon_top(PixelIcons.MENU_SIZE)), index)
	# nagłówek sekcji od lewej krawędzi, wiersze pod nim (także bez ikony) z wcięciem
	var label_x := 0 if (item[3] as Color) == Palette.THATCH[2] else LABEL_X
	PixelFont.draw_text(self, at + Vector2(label_x, 0), label_text(item), item[3] as Color)
	if not (item[4] as String).is_empty():
		PixelFont.draw_right(self, at.x + VALUE_RIGHT, at.y, item[4] as String, Palette.INK)
	var note := note_text(item, int(r.size.x))
	if not note.is_empty():
		PixelFont.draw_text(self, at + Vector2(NOTE_X, 0), note, item[6] as Color)


func _draw_scroll(view: Vector2, shown: int, count: int) -> void:
	if count <= shown:
		return
	var ta := PixelUi.theme_age
	var up := up_rect(content_right)
	var down := down_rect(view, content_right)
	PixelUi.framed_arrow_button(self, up, Vector2i.UP, ta, _pressed == Target.UP)
	PixelUi.framed_arrow_button(self, down, Vector2i.DOWN, ta, _pressed == Target.DOWN)
	var x := floorf(up.get_center().x - SCROLLBAR_W / 2.0)
	var top := up.end.y + 2
	var h := down.position.y - 2 - top
	draw_rect(Rect2(x, top, SCROLLBAR_W, h), PixelUi.frame_ramp(ta)[0])
	var thumb := maxi(4, int(h) * shown / count)
	var y := top + (h - thumb) * scroll / max_scroll(count, shown)
	draw_rect(Rect2(x, y, SCROLLBAR_W, thumb), Palette.THATCH[2])
