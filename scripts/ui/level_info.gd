class_name LevelInfo
extends RefCounted
## Tabela poziomów budynku („?” na karcie, #1247): co daje każdy poziom bieżącej epoki i pierwszy poziom następnej.
## Same liczby z danych gry, bez rysowania (InfoPopup). Kolumny to tylko to, co poziom naprawdę zmienia, więc
## baszta ma samą wytrzymałość. Koszt i czas stoją na karcie.

## Ikona komórki: bez ikony albo rodzaj ikony rzędu „Daje:” (Hud.OUTPUT_RES, Hud.OUTPUT_GOOD).
const NO_ICON := -1
const EMPTY := "-"
const LEVEL_HEAD := "Poziom"
const NOW := "teraz"
const NEXT := "dalej"
const OUTPUT_HEAD := "Daje"
const GOODS_HEAD := "Daje/h"
const FOOD_HEAD := "Żywność"
const CAPACITY_HEAD := "Pojemność"
const PROTECTION_HEAD := "Ochrona"
const GOLD_HEAD := "Złoto"
const ARMY_HEAD := "Armia"
const GARRISON_HEAD := "Załoga"
const TRAPS_HEAD := "Pułapki"
const QUEUE_HEAD := "Kolejka"
const SPEED_HEAD := "Tempo"
const MORALE_HEAD := "Morale"
const COURAGE_HEAD := "Odwaga"
const RANGE_HEAD := "Zasięg"
const DAMAGE_HEAD := "Obrażenia"
const COVER_HEAD := "Strzały"
const WET_POWDER_HEAD := "Mokry proch"
const SPIKES_HEAD := "Kolce (O3)"
const HP_HEAD := "Wytrzymałość"


## Komórka tabeli: ikona surowca albo towaru i napis.
class Cell:
	var icon_kind: int
	var icon: int
	var text: String

	func _init(new_text: String, new_kind: int = NO_ICON, new_icon: int = 0) -> void:
		text = new_text
		icon_kind = new_kind
		icon = new_icon

	func width() -> int:
		var w := PixelFont.text_width(text)
		if icon_kind == NO_ICON:
			return w
		return w + Hud.OUTPUT_ICON_GAP + (PixelIcons.RES_SIZE if icon_kind == Hud.OUTPUT_RES else PixelIcons.SIZE)


## Wiersze tabeli: pierwsza kolumna to poziom, reszta według `heads`. `now` i `next` to indeksy wierszy albo -1.
class Table:
	var heads: PackedStringArray = []
	var rows: Array = []
	var now := -1
	var next := -1


## Poziomy w tabeli budynku `kind` na poziomie `level`: cała jego epoka i pierwszy poziom następnej, a Dwór (jeden poziom
## na epokę, ADR 0123) ma poziom każdej epoki.
static func levels(kind: int, level: int) -> Array[int]:
	var out: Array[int] = []
	if kind == BuildingTypes.Kind.MANOR:
		for age in Ages.COUNT:
			out.append(Ages.total_level(age, Ages.LEVELS_PER_AGE))
		return out
	var first := maxi(level, 1) - BuildConfig.level_local(kind, maxi(level, 1)) + 1
	var top := BuildConfig.max_level(kind, Ages.MAX_TOTAL_LEVEL)
	var lv := first
	while lv <= top and (BuildConfig.level_age(kind, lv) == BuildConfig.level_age(kind, first)
			or BuildConfig.is_age_step(kind, lv)):
		out.append(lv)
		if out.size() > 1 and BuildConfig.is_age_step(kind, lv):
			break
		lv += 1
	return out


## Tabela budynku `kind` na poziomie `level` w zamku `grid` z badaniami `research` i wagami skupienia `focus` (#981).
static func table(kind: int, level: int, grid: BuildGrid, research: Research, focus: Array[int]) -> Table:
	var out := Table.new()
	var shown := levels(kind, level)
	var goods := _goods(kind, shown[-1])
	out.heads.append(Lang.t(LEVEL_HEAD))
	for lv in shown:
		var label := BuildConfig.short_level(kind, lv)
		if kind == BuildingTypes.Kind.MANOR:
			label = TechTree.AGE_NUMERALS[Ages.of_level(lv)]
		if lv == level:
			out.now = out.rows.size()
			label += " " + Lang.t(NOW)
		elif lv == BuildConfig.next_level(kind, level):
			out.next = out.rows.size()
			label += " " + Lang.t(NEXT)
		var row: Array[Cell] = [Cell.new(label)]
		var columns := _columns(kind, lv, goods, grid, research, focus)
		for column: Array in columns:
			if out.rows.is_empty():
				out.heads.append(Lang.t(column[0] as String))
			row.append(column[1] as Cell)
		out.rows.append(row)
	return out


## Produkcja surowca budynku `kind` na godzinę na poziomie `level` z premią badań, jak w rzędzie „Daje:” karty.
static func production(kind: int, level: int, research: Research) -> int:
	var entry: Array = EconomyConfig.BUILDING_PRODUCTION[kind]
	var per_level: Array = entry[1]
	var amount := int(per_level[clampi(level, 1, per_level.size()) - 1])
	if research == null:
		return amount
	@warning_ignore("integer_division")
	return amount * research.production_percent(int(entry[0])) / 100


## Towary wytwórcy `kind` z przepisów do poziomu `level`, w kolejności przepisów; pusta dla innych budynków.
static func _goods(kind: int, level: int) -> Array[int]:
	var out: Array[int] = []
	var producer: String = GoodsConfig.PRODUCER_KINDS.get(kind, "")
	for recipe in GoodsConfig.recipes_at(producer, level):
		for good: int in GoodsConfig.RECIPES[recipe][5] as Dictionary:
			if not out.has(good):
				out.append(good)
	return out


## Sztuk towaru `good` na godzinę z budynku `kind` na poziomie `level`; 0, zanim poziom odblokuje przepis.
static func _good_rate(kind: int, level: int, good: int, grid: BuildGrid, focus: Array[int]) -> int:
	var producers := Goods.producers(grid)
	var sum := 0
	for recipe in GoodsConfig.recipes_at(GoodsConfig.PRODUCER_KINDS[kind] as String, level):
		sum += int((GoodsConfig.RECIPES[recipe][5] as Dictionary).get(good, 0)) \
				* GoodsConfig.focused_cycles_per_hour(recipe, level, focus) * GoodsConfig.output_factor(recipe, producers)
	return sum


## Kolumny [nagłówek, Cell] poziomu `level`, od najważniejszej; wytrzymałość na końcu.
static func _columns(kind: int, level: int, goods: Array[int], grid: BuildGrid, research: Research,
		focus: Array[int]) -> Array:
	var out: Array = []
	if EconomyConfig.BUILDING_PRODUCTION.has(kind):
		out.append([OUTPUT_HEAD, Cell.new("+%d/h" % production(kind, level, research), Hud.OUTPUT_RES,
				int((EconomyConfig.BUILDING_PRODUCTION[kind] as Array)[0]))])
	for good in goods:
		var rate := _good_rate(kind, level, good, grid, focus)
		out.append([GOODS_HEAD if good == goods[0] else "",
				Cell.new(str(rate) if rate > 0 else EMPTY, Hud.OUTPUT_GOOD, good)])
	match kind:
		BuildingTypes.Kind.MILL:
			out.append([FOOD_HEAD, Cell.new("+%d%%" % EconomyConfig.mill_food_percent(level))])
		BuildingTypes.Kind.WAREHOUSE:
			out.append([CAPACITY_HEAD, Cell.new("+%d" % EconomyConfig.WAREHOUSE_CAPACITY[level - 1])])
		BuildingTypes.Kind.CASEMATE_STORE:
			out.append([PROTECTION_HEAD, Cell.new("%d%%" % BattleResult.casemate_protected_percent(level))])
		BuildingTypes.Kind.GOLD_MINE:
			out.append([GOLD_HEAD, Cell.new("+%d/24 h" % GoldMine.gold_per_day(level, GoldMine.bonus_of(grid)),
					Hud.OUTPUT_RES, EconomyConfig.Res.GOLD)])
		BuildingTypes.Kind.GOLD_FOUNDRY:
			out.append([GOLD_HEAD, Cell.new(Lang.t("+%d/cykl kopalni") % GoldMine.foundry_bonus(level),
					Hud.OUTPUT_RES, EconomyConfig.Res.GOLD)])
		BuildingTypes.Kind.EXCHANGE:
			out.append([GOLD_HEAD, Cell.new("+%d%%" % TaxCollector.BANK_PERCENT if level >= BuildingTypes.BANK_LEVEL
					else EMPTY, Hud.OUTPUT_RES, EconomyConfig.Res.GOLD)])
		BuildingTypes.Kind.MANOR:
			out.append([ARMY_HEAD, Cell.new("+%d" % RecruitmentConfig.manor_army(level))])
			out.append([GARRISON_HEAD, Cell.new(str(RecruitmentConfig.garrison_places(level)))])
			out.append([TRAPS_HEAD, Cell.new(str(TrapConfig.limit(level)))])
		BuildingTypes.Kind.CHAPEL:
			out.append([MORALE_HEAD, Cell.new("+%d" % BattleConfig.chapel_level_morale(level))])
		BuildingTypes.Kind.TAVERN:
			out.append([COURAGE_HEAD, Cell.new("%d s" % BattleConfig.tavern_courage_s(level))])
		BuildingTypes.Kind.SCOUT_HOUSE:
			out.append([RANGE_HEAD, Cell.new("+%d%%" % (ScoutConfig.LEVEL_PERCENT * (level - 1)))])
		BuildingTypes.Kind.SIEGE_WORKSHOP:
			out.append([TRAPS_HEAD, Cell.new("+%d" % mini(level, TrapConfig.WORKSHOP_LIMIT_MAX))])
		BuildingTypes.Kind.MOUND:
			out.append([RANGE_HEAD, Cell.new("+%d" % BattleConfig.mound_range_bonus(level))])
		BuildingTypes.Kind.DRY_MOAT:
			out.append([SPIKES_HEAD, Cell.new("%d/s" % BattleConfig.moat_spike_damage(level))])
		BuildingTypes.Kind.WATER_MOAT:
			out.append([DAMAGE_HEAD, Cell.new("+%d%%" % BattleConfig.water_moat_exposed_percent(level))])
		BuildingTypes.Kind.SLUICE:
			@warning_ignore("integer_division")
			var tenths := BattleConfig.wet_powder_ticks(level) * 10 / BattleConfig.TICK_HZ
			@warning_ignore("integer_division")
			out.append([WET_POWDER_HEAD, Cell.new("%d.%d s" % [tenths / 10, tenths % 10])])
		BuildingTypes.Kind.STAKES:
			out.append([DAMAGE_HEAD, Cell.new("%d/s" % BattleConfig.stakes_damage(level))])
		BuildingTypes.Kind.COVERED_WAY:
			out.append([COVER_HEAD, Cell.new("%d%%" % (BattleConfig.covered_way_arrow_percent(level) - 100))])
		BuildingTypes.Kind.GLACIS:
			out.append([DAMAGE_HEAD, Cell.new("+%d%%" % BattleConfig.glacis_exposed_percent(level))])
	if RecruitmentConfig.ARMY_PER_LEVEL.has(kind):
		out.append([ARMY_HEAD, Cell.new("+%d" % (int(RecruitmentConfig.ARMY_PER_LEVEL[kind]) * Ages.bonus_level(level)))])
	if InfoPopup.has_units(kind, grid.age()):
		out.append([QUEUE_HEAD, Cell.new(str(RecruitmentConfig.training_slots(level)))])
		out.append([SPEED_HEAD, Cell.new("%d%%" % RecruitmentConfig.training_speed_percent(level))])
	if not BuildingTypes.is_passable(kind):
		out.append([HP_HEAD, Cell.new(str(BattleConfig.building_hp(kind, level)))])
	return out
