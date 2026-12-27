class_name StatsPanel
extends Node2D
## Statystyki zamku z karty Dworu (#564), na przyciemnionym zamku. Cztery zakładki: Gospodarka (zapas, pojemność
## i produkcja netto na godzinę każdego surowca), Zbrojownia (towary: zapas i tempo, przepis bez wejścia z dopiskiem
## „brak: …”), Wojsko (żołnierze i limit, utrzymanie, siła armii i obrony z przyrostem po kolejce, morale załogi
## z rozbiciem na źródła, jednostki) i Produkcja (#981, ADR 0147): skupienie wytwórców z kilkoma przepisami, w podzakładkach
## Ogólne (każdy wytwórca w linii, przycisk „Równo”) i kategoriach (waga każdego przepisu przyciskami −/+). Wiersze liczą statyczne funkcje z danych zamku, bez sieci i bez nowych pól
## w zapisie; main nalicza stan do bieżącej chwili przy otwarciu i co REFRESH_MS, dopóki panel jest otwarty
## (refresh_requested). Lista przewija się przeciąganiem o całe wiersze albo strzałkami. Przytrzymany wiersz surowca
## albo towaru pokazuje dymek z budynkami, z których pochodzi (#1094).
## Panel sam obsługuje dotyk, więc nic nie trafia do kamery ani do HUD.
@warning_ignore_start("integer_division")

## Co sekundę main nalicza stan i podaje nowe wiersze (set_rows).
signal refresh_requested
signal closed
## Gracz zmienił wagę skupienia przepisu `recipe` na `value` (#981): main nalicza produkcję do teraz, ustawia wagę,
## zapisuje i odświeża wiersze.
signal focus_changed(recipe: int, value: int)
## Gracz przywrócił równe wagi wytwórcy `producer` (przycisk „Równo”).
signal focus_reset(producer: String)
## Gracz przełączył zaopatrzenie armii (#1376) w Zbrojowni.
signal supply_toggled

enum Tab { ECONOMY, ARMORY, ARMY, PRODUCTION }
enum Target { NONE = -1, ECONOMY, ARMORY, ARMY, PRODUCTION, CLOSE, UP, DOWN, SUPPLY }
## Podzakładki Produkcji: Ogólne i kategorie wytwórców (SUB_PRODUCERS).
enum Sub { GENERAL, WEAPONS, ARMOR, ARCHERY, MEDICINE }
## Ikona przed napisem wiersza.
enum Icon { NONE, RES, GOOD, UNIT, MENU }
## Przycisk w wierszu Produkcji (pole 7 wiersza, RowControl): waga przepisu albo „Równo” wytwórcy.
enum RowControl { NONE, FOCUS, RESET }

const TITLE := "Statystyki"
const TAB_LABELS: Array[String] = ["Gospodarka", "Zbrojownia", "Wojsko", "Produkcja"]
const CLOSE_LABEL := "Wróć"
const MESSAGE := "Statystyki zamku: stan na teraz"
const EMPTY_TEXTS: Array[String] = ["", "Zbrojownia pusta, żaden wytwórca nie pracuje", "",
	"Brak wytwórców z kilkoma wyrobami"]
const SUB_LABELS: Array[String] = ["Ogólne", "Broń", "Pancerze", "Strzelectwo", "Leki"]
## Wytwórcy z kilkoma przepisami w kategoriach (GoodsConfig.has_focus); Ogólne pokazuje wszystkich.
const SUB_PRODUCERS: Array = [[], ["polearm", "forge"], ["leatherworker", "armorer", "saddler"],
	["bowstring", "bowyer", "fletcher", "gunsmith", "powder_house"], ["herbalist"]]
const EVEN_NOTE := "równo"
const FOCUS_NOTE := "skupienie: %s"
const RESET_LABEL := "Równo"
## Wskazówki Produkcji: o nowych wyrobach decyduje poziom budynku, a nie epoka zamku. Ogólne mają jedno zdanie na końcu
## listy, kategorie pod wytwórcą najbliższy próg z wyrobami, np. „Od poz. IV.1: Topór żelazny, Pika”.
const UNLOCK_TIP := "Nowe wyroby: ulepsz budynek, sama epoka nie wystarczy"
const UNLOCK_NOTE := "Od poz. %s: %s"
## Pasek zaopatrzenia armii nad listą Zbrojowni (#1376): przełącznik i stan. Zużycie na dobę stoi w dopisku towaru.
const SUPPLY_ON := "Zaopatrzenie armii: wł."
const SUPPLY_OFF := "Zaopatrzenie armii: wył."
const SUPPLY_LOCKED := "Zaopatrzenie armii: od epoki II"
const SUPPLY_BONUS := "szkolenie -%d%%"
const SUPPLY_SPARE := "bierze ponad %d"
const SUPPLY_NOTE := "armia -%d/24 h"
## Wiersz Produkcji mieści przycisk 12×12 (cel dotyku) i 1 px odstępu; podzakładki nad listą.
const FOCUS_ROW_H := 13
const SUB_H := 12
const SUB_GAP := 2
const BUTTON := 12
const MINUS_X := NOTE_X
const WEIGHT_X := MINUS_X + BUTTON
const PLUS_X := WEIGHT_X + BUTTON
const SHARE_X := PLUS_X + BUTTON + 4
## Dopisek w Ogólnych (wiersz bez wartości): zaraz za nazwą wytwórcy, żeby „skupienie: …” zmieściło się przed „Równo”.
const GENERAL_NOTE_X := 72
## Przyciski wierszy i podzakładki w numerach celu (Target ma małe liczby): podzakładka SUB_TARGET + k,
## przycisk wiersza ROW_TARGET + 2 × wiersz + (0: „−” albo „Równo”, 1: „+”).
const SUB_TARGET := 100
const ROW_TARGET := 200
## Wiersz z dymkiem źródeł (#1094): TIP_TARGET + indeks wiersza. Przytrzymany pokazuje dymek, puszczony nic nie robi.
const TIP_TARGET := 10000
## Wysokość dymku źródeł i odstęp od wiersza.
const TIP_H := 11
const TIP_GAP := 1
const REFRESH_MS := 1000
## Wiersz: ikona, napis, wartość (do prawej do VALUE_RIGHT) i dopisek za nią.
const ROW_H := 9
const LABEL_X := 9
const VALUE_RIGHT := 136
const NOTE_X := 142
const SUFFIX_RATE := "/h"
const FULL_NOTE := "pełny"
## Złoto do skrzyni na dobę: Poborca podatkowy (#372) i Kopalnia złota (#1036).
const TAX_NOTE := "+%d/24 h"
## Złoto za machiny na dobę (#535).
const SIEGE_NOTE := "/24 h"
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
var sub: int = Sub.GENERAL
## Wiersze zakładek (Tab): każdy wiersz to row(). Zakładka Produkcja ma listę na każdą podzakładkę (Sub).
var tabs: Array = [[], [], [], [[], [], [], []]]
var scroll := 0
var content_left := float(Hud.CORNER_INSET)
var content_right := 320.0 - Hud.CORNER_INSET

## Zaopatrzenie armii (#1376): czy zamek ma już epokę, w której działa, czy jest włączone i dopisek stanu.
var supply_open := false
var supply_on := true
var supply_note := ""

var _pressed: int = Target.NONE
var _drag := 0.0
var _since_ms := 0


func open() -> void:
	visible = true
	tab = Tab.ECONOMY
	sub = Sub.GENERAL
	scroll = 0
	_drag = 0.0
	_pressed = Target.NONE
	_since_ms = 0
	queue_redraw()


func close() -> void:
	visible = false
	closed.emit()


## Nowe wiersze (z build()); przewinięcie zostaje, ale nie dalej niż koniec listy. Gdy lista zmieniła długość
## (towar zniknął ze Zbrojowni), przytrzymany wiersz mógł się przesunąć, więc dymek się chowa.
func set_rows(new_tabs: Array) -> void:
	var before := rows().size()
	tabs = new_tabs
	if _pressed >= TIP_TARGET and rows().size() != before:
		_pressed = Target.NONE
	scroll = clampi(scroll, 0, max_scroll(rows().size(), visible_rows(_view(), tab)))
	queue_redraw()


func rows() -> Array:
	if tab == Tab.PRODUCTION:
		return (tabs[tab] as Array)[sub] as Array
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

## Wiersz listy: [Icon, indeks ikony, napis, kolor napisu, wartość, dopisek, kolor dopisku, RowControl, cel przycisku
## (przepis albo wytwórca), waga przepisu, dymek z budynkami źródłowymi (#1094, pusty: wiersz bez dymku)].
static func row(icon: int, index: int, label: String, value: String = "", note: String = "",
		note_col: Color = Palette.WOOD[3], label_col: Color = Palette.INK) -> Array:
	return [icon, index, label, label_col, value, note, note_col, RowControl.NONE, null, 0, ""]


## Rodzaje budynków, z których pochodzi surowiec (`icon` Icon.RES) albo towar (Icon.GOOD) o indeksie `index` (#1094):
## budynki produkcyjne EconomyConfig, wytwórcy z przepisów GoodsConfig (wyjście towaru albo surowca, np. żywność
## Chaty łowczego) oraz Poborca i Kopalnia złota (złoto do skrzyni). Bez powtórzeń, w kolejności tych źródeł.
static func source_kinds(icon: int, index: int) -> Array[int]:
	var out: Array[int] = []
	if icon == Icon.RES:
		for kind: int in EconomyConfig.BUILDING_PRODUCTION:
			if int((EconomyConfig.BUILDING_PRODUCTION[kind] as Array)[0]) == index:
				out.append(kind)
	var out_field := 6 if icon == Icon.RES else 5
	if icon == Icon.RES or icon == Icon.GOOD:
		for kind: int in GoodsConfig.PRODUCER_KINDS:
			var producer: String = GoodsConfig.PRODUCER_KINDS[kind]
			for row_def: Array in GoodsConfig.RECIPES:
				if row_def[0] == producer and (row_def[out_field] as Dictionary).has(index) and not out.has(kind):
					out.append(kind)
	if icon == Icon.RES and index == EconomyConfig.Res.GOLD:
		out.append_array([BuildingTypes.Kind.TAX_COLLECTOR, BuildingTypes.Kind.GOLD_MINE] as Array[int])
	return out


## Tekst dymku: nazwy budynków źródłowych po przecinku, każda w nazwie epoki najwyższego budynku tego rodzaju w zamku.
static func source_text(grid: BuildGrid, icon: int, index: int) -> String:
	var names: Array[String] = []
	for kind in source_kinds(icon, index):
		var level := 0
		if grid != null:
			for id: int in grid.kinds:
				if grid.kinds[id] == kind:
					level = maxi(level, int(grid.levels.get(id, 0)))
		names.append(BuildingLook.own_name(kind, null, level))
	return ", ".join(names)


## Nagłówek sekcji (bez ikony i wartości, w kolorze strzechy).
static func header(label: String) -> Array:
	return row(Icon.NONE, 0, label, "", "", Palette.WOOD[3], Palette.THATCH[2])


## Cykle na godzinę każdego przepisu GoodsConfig.RECIPES przy gotowych wytwórcach zamku (wszystkie budynki
## jednego wytwórcy razem), z wagami skupienia `goods` (#981); bez `goods` tempo bez skupienia.
static func recipe_cycles(grid: BuildGrid, goods: Goods = null) -> Array[int]:
	var producers := Goods.producers(grid)
	var focus: Array[int] = goods.focus if goods != null else ([] as Array[int])
	var out: Array[int] = []
	for recipe in GoodsConfig.RECIPES.size():
		var n := 0
		for level: int in producers.get(GoodsConfig.RECIPES[recipe][0], []) as Array:
			n += GoodsConfig.focused_cycles_per_hour(recipe, level, focus)
		out.append(n)
	return out


## Nominalne tempo towarów na godzinę: wyjścia przepisów (z mnożnikiem Odlewni dział, #960) minus zużycie przez dalsze
## przepisy, przy pełnych wejściach.
static func goods_rates(grid: BuildGrid, goods: Goods = null) -> Array[int]:
	var cycles := recipe_cycles(grid, goods)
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
		now_ms: int, goods: Goods = null) -> Array[int]:
	var out := Economy.net_rates(grid, research, upkeep)
	if economy != null:
		out = economy.boosted_rates(out, Economy.rates(grid, research), now_ms)
	var cycles := recipe_cycles(grid, goods)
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
	var cycles := recipe_cycles(grid, goods)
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
## Kapliczka albo Kaplica, U1, U3, perk władcy i komendant (Generals.start_morale).
static func morale_parts(grid: BuildGrid, research: Research, plan: DefensePlan, gens: Generals) -> Array:
	var out: Array = [[Lang.t("Start"), BattleConfig.MORALE_START]]
	var chapel := BattleConfig.chapel_morale(grid)
	if chapel > 0:
		out.append([BuildingLook.own_short(BuildingTypes.Kind.CHAPEL, chapel_level(grid)), chapel])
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
	var tax := BattleConfig.tax_morale(grid)
	if tax != 0:
		out.append([Lang.t("Podatek +%d%%") % grid.tax_percent, tax])  # Poborca (#1037)
	var commander := plan.commander_general(gens) if plan != null else null
	var general_morale := Generals.start_morale(commander) if commander != null else 0
	if general_morale > 0:
		out.append([Lang.t("Komendant: %s") % Lang.short(Generals.SHORT_NAMES[commander.kind]), general_morale])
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
		now_ms: int, goods: Goods = null) -> Array:
	var rates := resource_rates(grid, research, economy, r.army_upkeep() if r != null else 0, now_ms, goods)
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
		elif res == EconomyConfig.Res.GOLD and (TaxCollector.has_collector(grid) or GoldMine.level_of(grid) >= 1):
			var daily := GoldMine.gold_per_day(GoldMine.level_of(grid), GoldMine.bonus_of(grid))
			if TaxCollector.has_collector(grid):
				daily += TaxCollector.rate(grid.age())
			var tax := Lang.t(TAX_NOTE) % daily
			note = tax if rates[res] == 0 else "%s %s" % [note, tax]
			col = Palette.VALID
		var line := row(Icon.RES, res, Lang.t(EconomyConfig.NAMES[res]), value, note, col)
		line[10] = source_text(grid, Icon.RES, res)
		out.append(line)
	return out


## Zbrojownia: towary z wytwórcą albo w zapasie, w kolejności GoodsConfig. Pełny towar ma zapas/pojemność i dopisek
## jak w Gospodarce; brak wejścia się wtedy nie liczy, bo produkcja i tak czeka na miejsce.
static func armory_rows(grid: BuildGrid, research: Research, economy: Economy, goods: Goods, r: Recruitment,
		now_ms: int) -> Array:
	var rates := goods_rates(grid, goods)
	var res_rates := resource_rates(grid, research, economy, r.army_upkeep() if r != null else 0, now_ms, goods)
	var missing := missing_inputs(grid, economy, goods, res_rates)
	var demand := ArmySupply.demand(r, grid.age()) if r != null and goods.supply else {}
	var out: Array = []
	for g in GoodsConfig.count():
		if rates[g] == 0 and goods.amounts[g] <= 0 and not missing.has(g):
			continue
		var note := rate_text(rates[g]) if rates[g] != 0 else ""
		var col := rate_color(rates[g])
		var value := str(goods.amounts[g])
		if goods.is_full(g):
			value = "%d/%d" % [goods.amounts[g], GoodsConfig.capacity(g)]
			note = (note + " " if not note.is_empty() else "") + Lang.t(FULL_NOTE)
		elif missing.has(g):
			note = (note + " " if not note.is_empty() else "") + Lang.t(MISSING_PREFIX) + " " + str(missing[g])
			col = Palette.ACCENT
		if demand.has(g):
			note = (note + " " if not note.is_empty() else "") + Lang.t(SUPPLY_NOTE) % int(demand[g])
		var line := row(Icon.GOOD, g, Lang.t(GoodsConfig.NAMES[g]), value, note, col)
		line[10] = source_text(grid, Icon.GOOD, g)
		out.append(line)
	return out


## Wojsko: armia i utrzymanie, siła z przyrostem po kolejce, morale załogi z rozbiciem i jednostki.
static func army_rows(grid: BuildGrid, research: Research, r: Recruitment, plan: DefensePlan, gens: Generals,
		queue: BuildQueue) -> Array:
	var out: Array = [header(Lang.t("Armia"))]
	var training := r.training_size()
	# ludzie według klasy (#862, ADR 0121), a limit dalej w miejscach oddziałów
	out.append(row(Icon.MENU, AttackPanel.ARMY_ICON, Lang.t("Żołnierze"), str(r.army_men()),
			Lang.t(TRAINING_NOTE) % r.training_men() if training > 0 else "", Palette.VALID))
	out.append(row(Icon.MENU, AttackPanel.ARMY_ICON, Lang.t("Miejsca w armii"),
			"%d/%d" % [r.army_size() + training, Recruitment.army_limit(grid)]))
	var upkeep_limit := Recruitment.upkeep_limit(grid, research)
	out.append(row(Icon.RES, EconomyConfig.Res.FOOD, Lang.t("Utrzymanie"), "%d/%d" % [r.upkeep_used(), upkeep_limit],
			Lang.t("żywność") + SUFFIX_RATE, Palette.ACCENT if r.upkeep_used() > upkeep_limit else Palette.WOOD[3]))
	var siege_gold := SiegeUpkeep.daily_gold(r)
	if siege_gold > 0:
		out.append(row(Icon.RES, EconomyConfig.Res.GOLD, Lang.t("Utrzymanie machin"), str(siege_gold), SIEGE_NOTE))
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
			units.append(row(Icon.UNIT, u, UnitLook.own_name(u), str(RecruitmentConfig.men(u, n)),
					Lang.t(TRAINING_NOTE) % RecruitmentConfig.men(u, t) if t > 0 else "", Palette.VALID))
	if not units.is_empty():
		out.append(header(Lang.t("Jednostki")))
		out.append_array(units)
	return out


## Przepisy wytwórcy czynne w jego najwyższym gotowym budynku (pusta lista bez budynku).
static func active_recipes(producers: Dictionary, producer: String) -> Array[int]:
	var top := 0
	for level: int in producers.get(producer, []) as Array:
		top = maxi(top, level)
	if top <= 0:
		return [] as Array[int]
	return GoodsConfig.recipes_at(producer, top)


## Najbliższy próg poziomu, od którego najwyższy gotowy budynek wytwórcy dostanie nowy przepis, w epokach otwartych
## dla gracza (Ages.OPEN_COUNT); 0 bez budynku albo gdy ma już wszystkie.
static func next_unlock_level(producers: Dictionary, producer: String) -> int:
	var active := active_recipes(producers, producer)
	if active.is_empty():
		return 0
	var best := 0
	for recipe in GoodsConfig.recipes_of(producer):
		var level := int(GoodsConfig.RECIPES[recipe][1])
		if not active.has(recipe) and Ages.of_level(level) < Ages.OPEN_COUNT and (best == 0 or level < best):
			best = level
	return best


## Wskazówka pod wytwórcą: poziom budynku `level` i wyroby, które na nim dochodzą.
static func unlock_text(producer: String, level: int) -> String:
	var names: Array[String] = []
	for recipe in GoodsConfig.recipes_of(producer):
		if int(GoodsConfig.RECIPES[recipe][1]) == level:
			for good: int in GoodsConfig.RECIPES[recipe][5] as Dictionary:
				names.append(Lang.t(GoodsConfig.NAMES[good]))
	return Lang.t(UNLOCK_NOTE) % [Ages.short_level(level), ", ".join(names)]


## Wiersz wskazówki: sam napis w kolorze dopisków, bez wartości i przycisków.
static func tip_row(text: String) -> Array:
	return row(Icon.NONE, 0, text, "", "", Palette.WOOD[3], Palette.WOOD[3])


## Napis przepisu: towar wyjścia, a gdy ten sam towar robi inny czynny przepis wytwórcy, także pierwsze wejście
## w nawiasie, np. „Cięciwa (Len)”.
static func recipe_label(recipe: int, active: Array[int]) -> String:
	var row_def: Array = GoodsConfig.RECIPES[recipe]
	var out_good: int = (row_def[5] as Dictionary).keys()[0]
	var label := Lang.t(GoodsConfig.NAMES[out_good])
	for other in active:
		if other != recipe and (GoodsConfig.RECIPES[other][5] as Dictionary).has(out_good):
			var ins: Dictionary = row_def[4]
			if not ins.is_empty():
				return "%s (%s)" % [label, Lang.t(GoodsConfig.NAMES[int(ins.keys()[0])])]
			var res_in: Dictionary = row_def[3]
			return "%s (%s)" % [label, Lang.t(EconomyConfig.NAMES[int(res_in.keys()[0])])]
	return label


## Czy czynne przepisy `active` mają równe wagi (dawne tempo, bez skupienia); zablokowane przepisy się nie liczą.
static func is_even(goods: Goods, active: Array[int]) -> bool:
	for r in active:
		if goods.focus[r] != goods.focus[active[0]]:
			return false
	return true


## Udział przepisu w mocy wytwórcy w procentach (waga przez sumę wag czynnych przepisów).
static func share_percent(goods: Goods, recipe: int, active: Array[int]) -> int:
	var total := 0
	for r in active:
		total += goods.focus[r]
	@warning_ignore("integer_division")
	return goods.focus[recipe] * 100 / total if total > 0 else 0


## Produkcja (#981): wiersze podzakładki `which` (Sub). Ogólne: wytwórca z podziałem i przyciskiem „Równo”;
## kategoria: nagłówek wytwórcy, a pod nim przepisy z tempem wyjścia na godzinę, wagą i udziałem w mocy oraz wskazówka,
## od którego poziomu budynku dojdą nowe wyroby. Wytwórca z jednym czynnym przepisem jest w kategorii tylko wtedy, gdy
## ma taki próg przed sobą, i nie ma przycisków −/+.
static func production_rows(grid: BuildGrid, goods: Goods, which: int) -> Array:
	var producers := Goods.producers(grid)
	var out: Array = []
	var has_unlock := false
	for producer: String in GoodsConfig.PRODUCERS:
		if which != Sub.GENERAL and not (SUB_PRODUCERS[which] as Array).has(producer):
			continue
		var name := Lang.t(GoodsConfig.PRODUCER_NAMES[producer] as String)
		var active := active_recipes(producers, producer)
		var unlock := next_unlock_level(producers, producer)
		has_unlock = has_unlock or unlock > 0
		if which == Sub.GENERAL:
			if active.size() < 2:
				continue
			var line := row(Icon.NONE, 0, name, "", Lang.t(EVEN_NOTE))
			if not is_even(goods, active):
				var top := active[0]
				for r in active:
					if goods.focus[r] > goods.focus[top]:
						top = r
				line[5] = Lang.t(FOCUS_NOTE) % recipe_label(top, active)
				line[6] = Palette.VALID
				line[7] = RowControl.RESET
				line[8] = producer
			out.append(line)
			continue
		if active.size() < 2 and unlock == 0:
			continue
		out.append(header(name))
		for recipe in active:
			var row_def: Array = GoodsConfig.RECIPES[recipe]
			var out_good: int = (row_def[5] as Dictionary).keys()[0]
			var per_hour := goods.cycles_per_hour(recipe, producers) * int((row_def[5] as Dictionary)[out_good]) \
					* GoodsConfig.output_factor(recipe, producers)
			var line := row(Icon.GOOD, out_good, recipe_label(recipe, active), "%d%s" % [per_hour, SUFFIX_RATE],
					"%d%%" % share_percent(goods, recipe, active) if active.size() >= 2 else "")
			if active.size() >= 2:
				line[7] = RowControl.FOCUS
				line[8] = recipe
				line[9] = goods.focus[recipe]
			out.append(line)
		if unlock > 0:
			out.append(tip_row(unlock_text(producer, unlock)))
	if which == Sub.GENERAL and has_unlock:
		out.append(tip_row(Lang.t(UNLOCK_TIP)))
	return out


## Wiersze zakładek (Tab) ze stanu zamku; Produkcja ma listę na każdą podzakładkę (Sub).
static func build(grid: BuildGrid, research: Research, economy: Economy, goods: Goods, r: Recruitment,
		plan: DefensePlan, gens: Generals, queue: BuildQueue, now_ms: int) -> Array:
	var production: Array = []
	for which in SUB_LABELS.size():
		production.append(production_rows(grid, goods, which))
	return [economy_rows(grid, research, economy, r, now_ms, goods),
		armory_rows(grid, research, economy, goods, r, now_ms), army_rows(grid, research, r, plan, gens, queue),
		production]


# --- Układ (bez stanu, testy) ------------------------------------------------------------------

static func panel_rect(view: Vector2, left: float, right: float) -> Rect2:
	return RankingPanel.panel_rect(view, left, right)


static func list_bottom(view: Vector2) -> float:
	return RankingPanel.list_bottom(view)


## Stan zaopatrzenia armii obok przełącznika (#1376): premia z czasem do końca, zasada nadwyżki albo nic, gdy wyłączone.
static func supply_text(goods: Goods, r: Recruitment, now_ms: int) -> String:
	if not goods.supply:
		return ""
	if ArmySupply.active(goods, r, now_ms):
		return Lang.t(SUPPLY_BONUS) % (100 - ArmySupply.TRAIN_PERCENT) + " " + Hud.time_text(r.supplied_until_ms - now_ms)
	return Lang.t(SUPPLY_SPARE) % ArmySupply.RESERVE


static func supply_label(on: bool) -> String:
	return Lang.t(SUPPLY_ON if on else SUPPLY_OFF)


## Przełącznik zaopatrzenia nad listą Zbrojowni; szerokość dłuższego napisu, żeby nie skakał po dotknięciu.
static func supply_rect(left: float) -> Rect2:
	var w := maxi(PixelFont.text_width(supply_label(true)), PixelFont.text_width(supply_label(false)))
	return Rect2(left + LIST_INSET, LIST_Y, w + TAB_PAD, SUB_H)


## Górna krawędź listy: w Produkcji pod podzakładkami, w Zbrojowni pod paskiem zaopatrzenia.
static func list_top(which_tab: int = Tab.ECONOMY) -> float:
	return LIST_Y + (SUB_H + SUB_GAP if which_tab == Tab.PRODUCTION or which_tab == Tab.ARMORY else 0)


## Wysokość wiersza: w Produkcji mieści przyciski −/+.
static func row_h(which_tab: int = Tab.ECONOMY) -> int:
	return FOCUS_ROW_H if which_tab == Tab.PRODUCTION else ROW_H


static func visible_rows(view: Vector2, which_tab: int = Tab.ECONOMY) -> int:
	# 1 px powietrza nad dolną ramką: tekst ostatniego wiersza jej nie dotyka
	return maxi(1, int((list_bottom(view) - list_top(which_tab) - 1) / row_h(which_tab)))


static func max_scroll(count: int, shown: int) -> int:
	return maxi(0, count - shown)


static func row_rect(i: int, left: float, right: float, which_tab: int = Tab.ECONOMY) -> Rect2:
	return Rect2(left + LIST_INSET, list_top(which_tab) + i * row_h(which_tab),
			right - left - 2 * LIST_INSET - ARROW - 3, row_h(which_tab))


## Podzakładka `k` Produkcji: w rzędzie od lewej krawędzi listy, nad wierszami.
static func sub_rect(k: int, left: float) -> Rect2:
	var x := left + LIST_INSET
	for i in k:
		x += PixelFont.text_width(Lang.t(SUB_LABELS[i])) + TAB_PAD + Hud.BUTTON_GAP
	return Rect2(x, LIST_Y, PixelFont.text_width(Lang.t(SUB_LABELS[k])) + TAB_PAD, SUB_H)


## Przycisk wiersza Produkcji w prostokącie wiersza `r`: `side` 0 to „−” (albo „Równo”), 1 to „+”.
static func control_rect(r: Rect2, control: int, side: int) -> Rect2:
	if control == RowControl.RESET:
		var w := PixelFont.text_width(Lang.t(RESET_LABEL)) + 6
		return Rect2(r.end.x - w, r.position.y, w, BUTTON)
	return Rect2(r.position.x + (PLUS_X if side == 1 else MINUS_X), r.position.y, BUTTON, BUTTON)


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


## Cel dotyku w punkcie `p`; w Produkcji także podzakładki i przyciski widocznych wierszy `list` od `first`.
static func target_at(p: Vector2, view: Vector2, left: float, right: float, which_tab: int = Tab.ECONOMY,
		list: Array = [], first: int = 0) -> int:
	for k in TAB_LABELS.size():
		if tab_rect(k, right).has_point(p):
			return k  # Target.ECONOMY, ARMORY, ARMY i PRODUCTION mają numery Tab
	if which_tab == Tab.PRODUCTION:
		for k in SUB_LABELS.size():
			if sub_rect(k, left).has_point(p):
				return SUB_TARGET + k
		for i in mini(visible_rows(view, which_tab), list.size() - first):
			var item: Array = list[first + i]
			var control := int(item[7])
			if control == RowControl.NONE:
				continue
			var r := row_rect(i, left, right, which_tab)
			for side in (2 if control == RowControl.FOCUS else 1):
				if control_rect(r, control, side).has_point(p):
					return ROW_TARGET + 2 * (first + i) + side
	if which_tab == Tab.ARMORY and supply_rect(left).has_point(p):
		return Target.SUPPLY
	if close_rect(view, right).has_point(p):
		return Target.CLOSE
	if up_rect(right).has_point(p):
		return Target.UP
	if down_rect(view, right).has_point(p):
		return Target.DOWN
	if which_tab != Tab.PRODUCTION:
		for i in mini(visible_rows(view, which_tab), list.size() - first):
			if not (list[first + i][10] as String).is_empty() and row_rect(i, left, right, which_tab).has_point(p):
				return TIP_TARGET + first + i
	return Target.NONE


## Dymek źródeł pod wierszem `r` od kolumny napisu, w ramce epoki jak dymki przycisków; przy dolnej krawędzi listy
## (`bottom`) nad wierszem. Nie wychodzi za prawą krawędź wiersza.
static func tip_rect(r: Rect2, text: String, bottom: float) -> Rect2:
	var w := mini(PixelFont.text_width(text) + 8, int(r.size.x) - LABEL_X)
	var x := minf(r.position.x + LABEL_X, r.end.x - w)
	var y := r.end.y + TIP_GAP
	if y + TIP_H > bottom:
		y = r.position.y - TIP_GAP - TIP_H
	return Rect2(x, y, w, TIP_H)


## Nowe przewinięcie po przeciągnięciu o `dy` px, o całe wiersze; zwraca [przewinięcie, reszta przeciągnięcia].
static func drag_scroll(current: int, acc: float, dy: float, count: int, shown: int, h: int = ROW_H) -> Array:
	var total := acc + dy
	var steps := int(total / h)
	var next := clampi(current - steps, 0, max_scroll(count, shown))
	return [next, total - steps * h]


## Napis wiersza przycięty tak, żeby nie wszedł na kolumnę wartości.
static func label_text(r: Array) -> String:
	if (r[4] as String).is_empty() and (r[5] as String).is_empty() and int(r[7]) == RowControl.NONE:
		return r[2] as String  # nagłówek bez wartości może zająć cały wiersz
	return TargetPicker.fit(r[2] as String, VALUE_RIGHT - PixelFont.text_width(r[4] as String) - 4 - LABEL_X)


## Dopisek wiersza od `x` przycięty do szerokości wiersza `w`.
static func note_text(r: Array, w: int, x: int = NOTE_X) -> String:
	return TargetPicker.fit(r[5] as String, w - x)


func _activate(t: int) -> void:
	if t >= ROW_TARGET:
		_press_control((t - ROW_TARGET) / 2, (t - ROW_TARGET) % 2)
		return
	if t >= SUB_TARGET:
		if t - SUB_TARGET != sub:
			sub = t - SUB_TARGET
			scroll = 0
			_drag = 0.0
		queue_redraw()
		return
	match t:
		Target.ECONOMY, Target.ARMORY, Target.ARMY, Target.PRODUCTION:
			if t != tab:
				tab = t
				scroll = 0
				_drag = 0.0
		Target.UP, Target.DOWN:
			var shown := visible_rows(_view(), tab)
			scroll = clampi(scroll + (1 if t == Target.DOWN else -1), 0, max_scroll(rows().size(), shown))
		Target.CLOSE:
			close()
		Target.SUPPLY:
			if supply_open:
				supply_toggled.emit()
	queue_redraw()


## Przycisk wiersza `index` bieżącej listy: „−”/„+” zmienia wagę przepisu o 1, „Równo” wyrównuje wagi wytwórcy.
func _press_control(index: int, side: int) -> void:
	var list := rows()
	if index >= list.size():
		return
	var item: Array = list[index]
	match int(item[7]):
		RowControl.FOCUS:
			var value := clampi(int(item[9]) + (1 if side == 1 else -1), 0, GoodsConfig.FOCUS_MAX)
			if value != int(item[9]):
				focus_changed.emit(int(item[8]), value)
		RowControl.RESET:
			focus_reset.emit(item[8] as String)


# --- Dotyk -------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not visible:
		return
	var view := get_viewport_rect().size
	var drag := event as InputEventScreenDrag
	if drag != null:
		get_viewport().set_input_as_handled()
		var res := drag_scroll(scroll, _drag, drag.relative.y, rows().size(), visible_rows(view, tab), row_h(tab))
		_drag = res[1] as float
		if res[0] as int != scroll:
			scroll = res[0] as int
			if _pressed >= TIP_TARGET:
				_pressed = Target.NONE  # przewinięcie chowa dymek
			queue_redraw()
		return
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	if touch.position.y < Hud.BAR_H or touch.position.y >= view.y - Hud.BAR_H:
		return
	get_viewport().set_input_as_handled()
	var t := target_at(touch.position, view, content_left, content_right, tab, rows(), scroll)
	if touch.pressed:
		_pressed = t
		_drag = 0.0
		queue_redraw()
		return
	var was := _pressed
	_pressed = Target.NONE
	# wiersz z dymkiem nic nie robi: dymek znika z puszczeniem palca
	if was != Target.NONE and was < TIP_TARGET and t == was:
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
	if tab == Tab.PRODUCTION:
		for k in SUB_LABELS.size():
			PixelUi.framed_button(self, sub_rect(k, content_left), Lang.t(SUB_LABELS[k]), ta,
					k == sub or _pressed == SUB_TARGET + k, false)
	if tab == Tab.ARMORY:
		_draw_supply(ta)
	var list := rows()
	var shown := visible_rows(view, tab)
	var top := list_top(tab)
	if list.is_empty():
		PixelFont.draw_centered(self, Rect2(box.position.x, top, box.size.x, list_bottom(view) - top),
				Lang.t(EMPTY_TEXTS[tab]), Palette.WOOD[3])
	for i in mini(shown, list.size() - scroll):
		_draw_row(row_rect(i, content_left, content_right, tab), list[scroll + i] as Array, scroll + i)
	_draw_scroll(view, shown, list.size())
	PixelUi.action_button(self, close_rect(view, content_right), PixelIcons.ACTION_BACK, Lang.t(CLOSE_LABEL), ta,
			_pressed == Target.CLOSE, false)
	_draw_tip(view, list, shown)


## Pasek zaopatrzenia armii (#1376); w epoce I sam napis, od kiedy działa.
func _draw_supply(ta: int) -> void:
	var r := supply_rect(content_left)
	var text_y := r.position.y + floorf((r.size.y - PixelFont.LINE) / 2.0)
	if not supply_open:
		PixelFont.draw_text(self, Vector2(r.position.x, text_y), Lang.t(SUPPLY_LOCKED), Palette.WOOD[3])
		return
	PixelUi.framed_button(self, r, supply_label(supply_on), ta, supply_on or _pressed == Target.SUPPLY, false)
	var x := r.end.x + 4
	var room := int(content_right - LIST_INSET - ARROW - 3 - x)
	PixelFont.draw_text(self, Vector2(x, text_y), TargetPicker.fit(supply_note, room), Palette.WOOD[3])


## Dymek źródeł przytrzymanego wiersza (#1094): zawsze, także przy wyłączonych Podpowiedziach (decyzja właścicielki).
func _draw_tip(view: Vector2, list: Array, shown: int) -> void:
	var i := _pressed - TIP_TARGET - scroll
	if _pressed < TIP_TARGET or i < 0 or i >= mini(shown, list.size() - scroll):
		return
	var r := row_rect(i, content_left, content_right, tab)
	var text := list[scroll + i][10] as String
	var tip := tip_rect(r, text, list_bottom(view))
	PixelUi.frame(self, tip, PixelUi.theme_age)
	PixelFont.draw_centered(self, tip, TargetPicker.fit(text, int(tip.size.x) - 4), Palette.INK, true)


func _draw_row(r: Rect2, item: Array, at_index: int) -> void:
	# w wysokim wierszu Produkcji tekst i ikona na środku przycisków
	var at := r.position + Vector2(0, (r.size.y - ROW_H) / 2)
	var icon := int(item[0])
	var index := int(item[1])
	match icon:
		Icon.RES:
			PixelIcons.draw_resource(self, at + Vector2(0, PixelFont.icon_top(PixelIcons.RES_SIZE)), index)
		Icon.GOOD:
			PixelIcons.draw_good(self, at + Vector2(1, PixelFont.icon_top(PixelIcons.SIZE)), index)
		Icon.UNIT:
			PixelIcons.draw_unit(self, at + Vector2(1, PixelFont.icon_top(PixelIcons.SIZE)), index, UnitLook.own_ruler)
		Icon.MENU:
			PixelIcons.draw_menu(self, at + Vector2(0, PixelFont.icon_top(PixelIcons.MENU_SIZE)), index)
	# nagłówek sekcji od lewej krawędzi, wiersze pod nim (także bez ikony) z wcięciem
	var label_x := 0 if (item[3] as Color) == Palette.THATCH[2] else LABEL_X
	PixelFont.draw_text(self, at + Vector2(label_x, 0), label_text(item), item[3] as Color)
	if not (item[4] as String).is_empty():
		PixelFont.draw_right(self, at.x + VALUE_RIGHT, at.y, item[4] as String, Palette.INK)
	var control := int(item[7])
	if control == RowControl.FOCUS:
		var ta := PixelUi.theme_age
		PixelUi.glyph_button(self, control_rect(r, control, 0), "-", ta, _pressed == ROW_TARGET + 2 * at_index)
		PixelFont.draw_centered(self, Rect2(r.position.x + WEIGHT_X, r.position.y, BUTTON, BUTTON), str(item[9]),
				Palette.INK)
		PixelUi.glyph_button(self, control_rect(r, control, 1), "+", ta, _pressed == ROW_TARGET + 2 * at_index + 1)
		PixelFont.draw_text(self, at + Vector2(SHARE_X, 0), item[5] as String, item[6] as Color)
		return
	var w := int(r.size.x)
	var note_x := GENERAL_NOTE_X if tab == Tab.PRODUCTION and sub == Sub.GENERAL else NOTE_X
	if control == RowControl.RESET:
		var button := control_rect(r, control, 0)
		PixelUi.framed_button(self, button, Lang.t(RESET_LABEL), PixelUi.theme_age, _pressed == ROW_TARGET + 2 * at_index,
				false)
		w = int(button.position.x - r.position.x) - 2
	var note := note_text(item, w, note_x)
	if not note.is_empty():
		PixelFont.draw_text(self, at + Vector2(note_x, 0), note, item[6] as Color)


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
