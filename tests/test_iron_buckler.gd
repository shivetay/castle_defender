extends TestCase
## Puklerz żelazny (#534, ADR 0079): Kuźnia od poziomu 16 (IV.1) robi go z 2 żelaza i drewna, a Puklerznik w zamku
## epoki IV płaci nim zamiast drewnianej Tarczy (UnitTypes.AGE_GOODS_COST). Statystyki się nie zmieniają (#748).
## Serwer zna te same liczby (migracja `*_iron_buckler.sql`). Ten sam stan daje ten sam wynik.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const R := EconomyConfig.Res
const HOUR := 3600 * 1000
const T0 := 1_000_000
const MIGRATION := "res://supabase/migrations/20261204230000_iron_buckler.sql"


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


func _recipe() -> int:
	for i in GoodsConfig.RECIPES.size():
		if (GoodsConfig.RECIPES[i][5] as Dictionary).has(G.IRON_BUCKLER):
			return i
	return -1


## {"klucz": wartość} z kluczami w kolejności słownika, jak w migracjach.
func _dict(d: Dictionary) -> String:
	var parts: PackedStringArray = []
	for k: int in d:
		parts.append("\"%d\": %d" % [k, int(d[k])])
	return "{" + ", ".join(parts) + "}"


func test_good() -> bool:
	assert_eq(G.IRON_BUCKLER, 36, "puklerz żelazny na końcu towarów")
	assert_true(GoodsConfig.count() >= 37, "co najmniej 37 towarów (od #819 także lina)")
	assert_eq(GoodsConfig.NAMES[G.IRON_BUCKLER], "Puklerz żelazny", "nazwa")
	assert_eq(GoodsConfig.capacity(G.IRON_BUCKLER), GoodsConfig.ARMORY_CAPACITY, "limit jak inne towary")
	assert_eq(GoodsConfig.producer_name(G.IRON_BUCKLER), "Kuźnia", "z Kuźni")
	assert_eq(PixelIcons.GOODS.size(), GoodsConfig.count(), "ikona towaru")
	assert_true(RecruitPanel.stock_goods().has(G.IRON_BUCKLER), "w zapasie zbrojowni")
	assert_true(RecruitPanel.unit_goods().has(G.IRON_BUCKLER), "towar jednostkowy (Puklerznik w epoce IV)")
	return true


## Przepis na końcu (ułamki cykli w zapisie są indeksowane pozycją): 2 żelaza i 1 drewno, od poziomu 16, bez złota.
func test_recipe_from_forge_level_sixteen() -> bool:
	var i := _recipe()
	assert_eq(i, 35, "przepis za prochem (od #819 dalej lina)")
	assert_eq(GoodsConfig.RECIPES[i], ["forge", 16, 1, {R.WOOD: 1}, {G.IRON: 2}, {G.IRON_BUCKLER: 1}, {}],
			"Kuźnia od 16: 2 żelaza i drewno")
	assert_eq(GoodsConfig.cycles_per_hour(i, 15), 0, "Kuźnia III.5: bez puklerzy")
	var rates: Array[int] = []
	for level in range(16, 21):
		rates.append(GoodsConfig.cycles_per_hour(i, level))
	assert_eq(rates, [13, 14, 15, 16, 17] as Array[int], "13–17 na godzinę na IV.1–IV.5, jak topór i pika")
	return true


## Kuźnia IV.1 w godzinę robi 13 puklerzy z 26 żelaza; bez żelaza nic. Ten sam stan, ten sam wynik.
func test_forge_makes_bucklers_from_iron() -> bool:
	var runs: Array = []
	for attempt in 2:
		var e := Economy.new(T0)
		e.amounts[R.WOOD] = 1000
		var goods := Goods.new(T0)
		goods.amounts[G.IRON] = 1000
		goods.update(T0 + HOUR, {"forge": [16] as Array[int]}, e)
		assert_eq(goods.amounts[G.IRON_BUCKLER], 13, "13 puklerzy w godzinę")
		runs.append(goods.amounts.duplicate())
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	var empty := Goods.new(T0)
	var e2 := Economy.new(T0)
	e2.amounts[R.WOOD] = 1000
	empty.update(T0 + HOUR, {"forge": [16] as Array[int]}, e2)
	assert_eq(empty.amounts[G.IRON_BUCKLER], 0, "bez żelaza bez puklerzy")
	var low := Goods.new(T0)
	low.amounts[G.IRON] = 1000
	low.update(T0 + HOUR, {"forge": [15] as Array[int]}, e2)
	assert_eq(low.amounts[G.IRON_BUCKLER], 0, "Kuźnia III.5 nie robi puklerzy")
	return true


## Koszt Puklerznika: w epoce III miecz i Tarcza, od epoki IV miecz i puklerz żelazny (3 żelaza pośrednio).
## Statystyki bez zmian (#748). Inne jednostki płacą tak samo w każdej epoce.
func test_cost_by_castle_age() -> bool:
	var u := U.BUCKLER_SWORDSMAN
	assert_eq(UnitTypes.goods_cost(u), {G.SWORD: 1, G.SHIELD: 1}, "bez epoki: koszt z tabeli")
	assert_eq(UnitTypes.goods_cost(u, 2), {G.SWORD: 1, G.SHIELD: 1}, "epoka III: miecz i Tarcza")
	assert_eq(UnitTypes.goods_cost(u, 3), {G.SWORD: 1, G.IRON_BUCKLER: 1}, "epoka IV: miecz i puklerz żelazny")
	assert_eq(UnitTypes.all_goods(u).keys().size(), 3, "wszystkie towary: miecz i obie tarcze")
	var iron := {}
	for row: Array in GoodsConfig.RECIPES:
		for good: int in row[5] as Dictionary:
			iron[good] = int((row[4] as Dictionary).get(G.IRON, 0))
	assert_eq(int(iron[G.SWORD]) + int(iron[G.IRON_BUCKLER]), 3, "3 żelaza na Puklerznika w epoce IV")
	assert_eq([UnitTypes.hp(u), UnitTypes.attack(u)], [60, 13], "statystyki bez zmian")
	for unit in UnitTypes.count():
		if unit != u:
			assert_eq(UnitTypes.goods_cost(unit, 3), UnitTypes.goods_cost(unit), "%s: koszt bez epoki" % UnitTypes.unit_name(unit))
	return true


## Rekrutacja w zamku epoki IV zdejmuje puklerz żelazny, a Tarcza zostaje; bez puklerza nie ma rekrutacji,
## nawet z Tarczą. W epoce III odwrotnie. Panel pokazuje koszt epoki zamku.
func test_recruit_in_age_four_takes_iron_buckler() -> bool:
	var runs: Array = []
	for attempt in 2:
		var grid := BuildGrid.new(TerrainMap.generate(1337))
		grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 16)
		var barracks := grid.place_kind(_free_cell(grid, K.BARRACKS), K.BARRACKS, 1)
		var research := Research.new()
		research.done["A50"] = true
		var e := Economy.new(T0)
		e.amounts[R.FOOD] = 1000
		var goods := Goods.new(T0)
		goods.amounts[G.SWORD] = 2
		goods.amounts[G.SHIELD] = 2
		var rec := Recruitment.new()
		assert_eq(rec.start(U.BUCKLER_SWORDSMAN, barracks, Recruitment.NEW_SQUAD, grid, e, goods, research, 3, T0),
				Recruitment.Result.NO_GOODS, "epoka IV z Tarczą, bez puklerza żelaznego: nie")
		assert_eq(Recruitment.missing_goods(U.BUCKLER_SWORDSMAN, goods, 3), {G.IRON_BUCKLER: 1}, "brakuje puklerza")
		assert_true(RecruitPanel.missing_text(U.BUCKLER_SWORDSMAN, goods, 3).contains("Puklerz żelazny (Kuźnia)"),
				"komunikat z Kuźnią")
		goods.amounts[G.IRON_BUCKLER] = 1
		assert_eq(rec.start(U.BUCKLER_SWORDSMAN, barracks, Recruitment.NEW_SQUAD, grid, e, goods, research, 3, T0),
				Recruitment.Result.OK, "epoka IV z puklerzem żelaznym")
		assert_eq([goods.amounts[G.SWORD], goods.amounts[G.SHIELD], goods.amounts[G.IRON_BUCKLER]], [1, 2, 0],
				"zszedł miecz i puklerz, Tarcza została")
		assert_eq(rec.start(U.BUCKLER_SWORDSMAN, barracks, rec.last_squad, grid, e, goods, research, 2, T0),
				Recruitment.Result.OK, "epoka III: miecz i Tarcza")
		assert_eq([goods.amounts[G.SWORD], goods.amounts[G.SHIELD]], [0, 1], "w epoce III zeszła Tarcza")
		runs.append([rec.save_data(), goods.amounts.duplicate()])
	assert_eq(runs[0], runs[1], "ten sam stan, ten sam wynik")
	assert_true(RecruitPanel.cost_text(U.BUCKLER_SWORDSMAN, 3).contains("1 Puklerz żelazny"), "koszt epoki IV w panelu")
	assert_true(RecruitPanel.cost_text(U.BUCKLER_SWORDSMAN, 2).contains("1 Tarcza"), "koszt epoki III w panelu")
	var items := RecruitPanel.requirement_items(U.BUCKLER_SWORDSMAN, null, null, 3)
	assert_true(items.has([false, G.IRON_BUCKLER, 0, 1]), "rząd kosztu z puklerzem żelaznym")
	return true


## Technologie powiązane przez towar: Kuźnię (A48) i A50 łączy też puklerz żelazny.
func test_tech_links_know_both_shields() -> bool:
	assert_true(TechLinks.inputs("A50").has(G.IRON_BUCKLER), "A50 potrzebuje puklerza żelaznego")
	assert_true(TechLinks.inputs("A50").has(G.SHIELD), "i drewnianej Tarczy")
	return true


func test_server_knows_iron_buckler() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	var age_cost := PackedStringArray()
	for unit: int in UnitTypes.AGE_GOODS_COST:
		var row: Array = UnitTypes.AGE_GOODS_COST[unit]
		age_cost.append("\"%d\": [%d, %s]" % [unit, int(row[0]), _dict(row[1] as Dictionary)])
	var text := "{" + ", ".join(age_cost) + "}"
	assert_true(sql.contains("AGE_GOODS_COST = " + text), "koszt według epoki w komentarzu")
	assert_true(sql.contains("'" + text + "'::jsonb"), "koszt według epoki w funkcji")
	assert_true(sql.contains("GOODS_COUNT = 37"), "liczba towarów na serwerze (#534)")
	assert_true(sql.contains("OLD_GOODS_COUNTS = 22, 24, 26, 28, 30, 31, 35, 36"), "starsze klienty z 22–36 towarami")
	assert_true(sql.contains("v_n constant integer := 37;"), "bilans liczy wszystkie towary (#534)")
	assert_true(sql.contains("private.unit_goods_cost_at(u, v_old_age)") and sql.contains("private.unit_goods_cost_at(u, v_new_age)"),
			"bilans liczy koszt epoki zamku przed i po zapisie")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	return true
