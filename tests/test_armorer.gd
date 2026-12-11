extends TestCase
## Płatnerz (#464, ADR 0033): wytwórca epoki III po A49 Płatnerstwo. Robi pancerze z żelaza i skóry, bez złota:
## kolczugi (Pawężnik, Halabardnik, #466) i zbroje płytowe (Rycerz konny, #469). Oba towary leżą w zbrojowni,
## a budynek stawia się od razu na poziomie 1 epoki III (narastająco 11, jak Kuźnia, #463). Serwer zna te same
## liczby (migracja `*_armorer.sql`).

const K := BuildingTypes.Kind
const R := EconomyConfig.Res
const G := GoodsConfig.Good
const HOUR := 3600 * 1000
const T0 := 1_000_000
const MIGRATION := "res://supabase/migrations/20261130180000_armorer.sql"


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


func _rich() -> Economy:
	var e := Economy.new()
	for res in EconomyConfig.count():
		e.amounts[res] = 100000
	return e


func _grid(manor: int) -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place(grid.manor_spot(grid.terrain.size), K.MANOR, manor)
	return grid


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


func _recipe(good: int) -> int:
	for i in GoodsConfig.RECIPES.size():
		if GoodsConfig.RECIPES[i][0] == "armorer" and (GoodsConfig.RECIPES[i][5] as Dictionary).has(good):
			return i
	return -1


func test_building() -> bool:
	assert_eq(BuildingTypes.NAMES[K.ARMORER], "Płatnerz", "nazwa Płatnerza")
	assert_eq(BuildingTypes.SHORT_NAMES[K.ARMORER], "Płatnerz", "napis na kafelku")
	assert_eq(K.ARMORER, K.FORGE + 1, "na końcu rodzajów (stare zapisy bez zmian)")
	assert_eq(BuildingTypes.size_of(K.ARMORER), Vector2i(2, 2), "2×2")
	assert_eq(BuildingTypes.category(K.ARMORER), BuildingTypes.Category.PRODUCERS, "w Wytwórcach")
	assert_eq(BuildingTypes.BUILD_BAR.find(K.ARMORER), BuildingTypes.BUILD_BAR.find(K.FORGE) + 1,
			"na pasku budowy za Kuźnią")
	assert_eq(BuildConfig.start_level(K.ARMORER), Ages.total_level(2, 1), "od poziomu 1 epoki III")
	assert_eq(Ages.level_status(BuildConfig.start_level(K.ARMORER)), "poziom 1/5, epoka III", "na ekranie 1/5")
	assert_true(BuildingTypes.has_levels(K.ARMORER), "ulepsza się")
	assert_eq(BuildConfig.required_tech(K.ARMORER), "A49", "Płatnerz po A49")
	assert_true(TechTree.effect("A49").begins_with("budynek Płatnerz"), "A49 odblokowuje Płatnerza")
	assert_true(not TechTree.effect("A49").ends_with("(efekt wkrótce)"), "A49 ma już efekt")
	assert_eq(BuildConfig.BASE_COST[K.ARMORER], [110, 70, 30, 0], "koszt bazowy")
	assert_eq(BuildConfig.cost(K.ARMORER, 11), [3520, 2240, 960, 0] as Array[int], "koszt III.1")
	assert_eq(BuildConfig.BASE_TIME_S[K.ARMORER], 60, "czas poziomu bazowego")
	assert_true(not BuildingTypes.is_wooden_at(K.ARMORER, 11), "Płatnerz z kamienia")
	assert_true(not BuildingTypes.needs_water(K.ARMORER), "bez wymagań terenu")
	return true


## Koszt każdego poziomu mieści się w zamku z jednym Magazynem tego poziomu (ADR 0022).
func test_cost_fits_warehouse() -> bool:
	for level in range(BuildConfig.start_level(K.ARMORER), Ages.MAX_TOTAL_LEVEL + 1):
		var room: int = EconomyConfig.CAPACITY[R.WOOD] + EconomyConfig.WAREHOUSE_CAPACITY[level - 1]
		for amount: int in BuildConfig.cost(K.ARMORER, level):
			assert_true(amount <= room, "poziom %d mieści się" % level)
	return true


func test_goods() -> bool:
	assert_eq(G.CHAIN_MAIL, 26, "kolczuga na końcu towarów")
	assert_eq(G.PLATE_ARMOR, 27, "zbroja płytowa na końcu towarów")
	assert_true(GoodsConfig.count() >= 28, "co najmniej 28 towarów (kolejne dochodzą na końcu, #465)")
	assert_eq(GoodsConfig.NAMES[G.CHAIN_MAIL], "Kolczuga", "nazwa kolczugi")
	assert_eq(GoodsConfig.NAMES[G.PLATE_ARMOR], "Zbroja płytowa", "nazwa zbroi płytowej")
	assert_eq(GoodsConfig.capacity(G.PLATE_ARMOR), GoodsConfig.ARMORY_CAPACITY, "limit jak inne towary")
	assert_eq(GoodsConfig.producer_name(G.CHAIN_MAIL), "Płatnerz", "kolczuga od Płatnerza")
	assert_eq(GoodsConfig.producer_name(G.PLATE_ARMOR), "Płatnerz", "zbroja od Płatnerza")
	assert_eq(GoodsConfig.PRODUCER_KINDS[K.ARMORER], "armorer", "Płatnerz to wytwórca")
	assert_true(GoodsConfig.PRODUCERS.find("ore_mine") < GoodsConfig.PRODUCERS.find("armorer"),
			"żelazo liczy się przed jego zużyciem")
	assert_true(GoodsConfig.PRODUCERS.find("tannery") < GoodsConfig.PRODUCERS.find("armorer"),
			"skóra liczy się przed jej zużyciem")
	var outputs := {}
	for row: Array in GoodsConfig.RECIPES:
		if row[0] == "armorer":
			for good: int in row[5] as Dictionary:
				outputs[good] = true
	assert_eq(outputs.keys(), [G.CHAIN_MAIL, G.PLATE_ARMOR, G.BREASTPLATE, G.CUIRASS],
			"Płatnerz: kolczuga, zbroja płytowa, od IV napierśnik (#621), od V kirys (#962)")
	return true


## ADR 0033: żaden wytwórca nie zużywa ani nie daje złota.
func test_no_producer_uses_gold() -> bool:
	for row: Array in GoodsConfig.RECIPES:
		assert_true(not (row[3] as Dictionary).has(R.GOLD), "%s: złoto nie jest wejściem" % row[0])
		assert_true(not (row[6] as Dictionary).has(R.GOLD), "%s: złoto nie jest wyjściem" % row[0])
	return true


## Przepisy i tempo na poziomach III.1–III.5: każdy przepis 8–12 na godzinę, oba od III.1.
func test_rates() -> bool:
	var mail := _recipe(G.CHAIN_MAIL)
	var plate := _recipe(G.PLATE_ARMOR)
	assert_true(mail >= 0 and plate > mail, "przepisy są, kolczuga przed zbroją")
	assert_eq(GoodsConfig.RECIPES[mail][3], {}, "kolczuga: bez surowców")
	assert_eq(GoodsConfig.RECIPES[mail][4], {G.IRON: 2, G.LEATHER: 1}, "kolczuga: 2 żelaza i 1 skóra")
	assert_eq(GoodsConfig.RECIPES[mail][5], {G.CHAIN_MAIL: 1}, "na 1 kolczugę")
	assert_eq(GoodsConfig.RECIPES[plate][3], {}, "zbroja: bez surowców")
	assert_eq(GoodsConfig.RECIPES[plate][4], {G.IRON: 3, G.LEATHER: 1}, "zbroja: 3 żelaza i 1 skóra")
	assert_eq(GoodsConfig.RECIPES[plate][5], {G.PLATE_ARMOR: 1}, "na 1 zbroję")
	for recipe: int in [mail, plate]:
		assert_eq(GoodsConfig.RECIPES[recipe][1], 1, "od pierwszego poziomu (poziom tylko przyspiesza)")
		var rates: Array[int] = []
		for level in range(11, 16):
			rates.append(GoodsConfig.cycles_per_hour(recipe, level))
		assert_eq(rates, [8, 9, 10, 11, 12] as Array[int], "sztuk na godzinę")
	return true


func test_no_iron_stops_armorer() -> bool:
	var g := Goods.new()
	g.amounts[G.LEATHER] = 100
	var e := _rich()
	g.advance(HOUR, {"armorer": [11] as Array[int]}, e)
	assert_eq(g.amounts[G.CHAIN_MAIL], 0, "bez żelaza nie ma kolczug")
	assert_eq(g.amounts[G.PLATE_ARMOR], 0, "bez żelaza nie ma zbroi")
	assert_eq(g.amounts[G.LEATHER], 100, "skóra nietknięta")
	g.amounts[G.IRON] = 30
	g.advance(HOUR, {"armorer": [11] as Array[int]}, e)
	assert_eq(g.amounts[G.CHAIN_MAIL], 8, "8 kolczug na godzinę")
	assert_eq(g.amounts[G.PLATE_ARMOR], 4, "na zbroje zostało 14 żelaza")
	assert_eq(g.amounts[G.IRON], 2, "2 żelaza za mało na zbroję")
	assert_eq(g.amounts[G.LEATHER], 100 - 8 - 4, "1 skóra na sztukę")
	assert_eq(e.amounts[R.GOLD], 100000, "złoto nietknięte (ADR 0033)")
	return true


func test_no_leather_stops_armorer() -> bool:
	var g := Goods.new()
	g.amounts[G.IRON] = 100
	var e := _rich()
	g.advance(HOUR, {"armorer": [11] as Array[int]}, e)
	assert_eq(g.amounts[G.CHAIN_MAIL] + g.amounts[G.PLATE_ARMOR], 0, "bez skóry nie ma pancerzy")
	assert_eq(g.amounts[G.IRON], 100, "żelazo nietknięte")
	g.amounts[G.LEATHER] = 5
	g.advance(HOUR, {"armorer": [11] as Array[int]}, e)
	assert_eq(g.amounts[G.CHAIN_MAIL], 5, "5 skór starczy na 5 kolczug")
	assert_eq(g.amounts[G.PLATE_ARMOR], 0, "na zbroję zabrakło skóry")
	assert_eq(g.amounts[G.IRON], 90, "żelazo tylko za kolczugi")
	return true


## Łańcuch w jednym przebiegu: żelazo z Kopalni od razu idzie do Płatnerza (także po długiej nieobecności),
## a pełna zbrojownia zatrzymuje produkcję i zużycie wejść.
func test_chain_and_full_armory() -> bool:
	var g := Goods.new()
	g.amounts[G.LEATHER] = 1000
	var e := _rich()
	var producers := {"charcoal_burner": [11] as Array[int], "ore_mine": [11] as Array[int],
			"armorer": [11] as Array[int]}
	g.advance(10 * HOUR, producers, e)
	var used := 2 * g.amounts[G.CHAIN_MAIL] + 3 * g.amounts[G.PLATE_ARMOR]
	assert_eq(used + g.amounts[G.IRON], 80, "żelazo z Kopalni (8/h) poszło na pancerze")
	assert_true(g.amounts[G.IRON] < 3, "Płatnerz zjada więcej żelaza, niż daje jedna Kopalnia")
	assert_true(g.amounts[G.CHAIN_MAIL] > 0, "są kolczugi")
	var full := Goods.new()
	full.amounts[G.IRON] = 100
	full.amounts[G.LEATHER] = 100
	full.amounts[G.CHAIN_MAIL] = GoodsConfig.ARMORY_CAPACITY
	full.amounts[G.PLATE_ARMOR] = GoodsConfig.ARMORY_CAPACITY
	full.advance(HOUR, {"armorer": [11] as Array[int]}, _rich())
	assert_eq(full.amounts[G.IRON], 100, "pełna zbrojownia nie zjada żelaza")
	assert_eq(full.amounts[G.LEATHER], 100, "ani skóry")
	return true


func test_deterministic() -> bool:
	var results: Array[String] = []
	for i in 2:
		var g := Goods.new()
		g.amounts[G.IRON] = 300
		g.amounts[G.LEATHER] = 70
		var e := _rich()
		var producers := {"armorer": [11, 14] as Array[int]}
		for step in 7:
			g.advance(5_400_000 + step * 777, producers, e)
		results.append(str(g.amounts) + str(e.amounts) + str(g.save_data()))
	assert_eq(results[0], results[1], "ten sam przebieg, ten sam wynik")
	return true


func test_save_keeps_armor_and_reads_old_saves() -> bool:
	var g := Goods.new()
	g.amounts[G.CHAIN_MAIL] = 7
	g.amounts[G.PLATE_ARMOR] = 3
	var back := Goods.new()
	back.load_data(g.save_data())
	assert_eq(back.amounts[G.CHAIN_MAIL], 7, "kolczugi w zapisie")
	assert_eq(back.amounts[G.PLATE_ARMOR], 3, "zbroje w zapisie")
	var old := Goods.new()
	var amounts: Array = []
	for i in 26:
		amounts.append(5)
	old.load_data({"amounts": amounts, "progress": [], "last_update_ms": 0})
	assert_eq(old.amounts[G.HALBERD], 5, "zapis sprzed #464: towary bez zmian")
	assert_eq(old.amounts[G.CHAIN_MAIL], 0, "zapis sprzed #464: bez kolczug")
	return true


func test_panels_show_usage_and_stock() -> bool:
	assert_eq(BuildPanel.input_usage(K.ARMORER), "16 wyprawiona skóra/h, 40 żelazo/h",
			"Płatnerz zużywa skórę i żelazo")
	assert_true(BuildPanel.describe(K.ARMORER).contains("Robi: Kolczuga, Zbroja płytowa"), "opis: co robi")
	var g := Goods.new()
	g.amounts[G.CHAIN_MAIL] = 6
	g.amounts[G.PLATE_ARMOR] = 2
	var stock := RecruitPanel.stock_texts(g)
	assert_true(stock.has("6 Kolczuga") and stock.has("2 Zbroja płytowa"), "pancerze w zapasie zbrojowni")
	return true


func test_order_needs_tech_and_age_three() -> bool:
	var q := BuildQueue.new()
	var e := _rich()
	var grid := _grid(10)
	var cell := _free_cell(grid, K.ARMORER)
	var techs: Array[String] = ["G1", "G4", "G22", "G23", "A48", "A49"]
	assert_eq(q.order_build(grid, e, cell, K.ARMORER, T0, _research(["G1", "G4", "G22", "G23", "A48"])),
			BuildQueue.Result.NEEDS_TECH, "bez A49 nie")
	assert_eq(q.order_build(grid, e, cell, K.ARMORER, T0, _research(techs)), BuildQueue.Result.NEEDS_MANOR,
			"Dwór w epoce II: nie")
	var grid3 := _grid(11)
	var before := e.amounts[R.STONE]
	assert_eq(q.order_build(grid3, e, _free_cell(grid3, K.ARMORER), K.ARMORER, T0, _research(techs)),
			BuildQueue.Result.OK, "Dwór w epoce III i A49: tak")
	assert_eq(q.orders[0].level, 11, "zlecenie od razu na III.1")
	assert_eq(before - e.amounts[R.STONE], 2240, "koszt III.1")
	assert_eq(QueuePanel.level_text(11, K.ARMORER), "nowy", "kolejka: postawienie to „nowy”")
	return true


func test_art_each_level_and_state() -> bool:
	var seen := {}
	for level in range(11, 16):
		var img := BuildingArt.make_image(K.ARMORER, level, BuildingTypes.State.INTACT)
		assert_true(img.get_used_rect().has_area(), "poziom %d coś rysuje" % level)
		seen[img.get_data()] = true
		var states := {}
		for state in BuildingTypes.State.size():
			states[BuildingArt.make_image(K.ARMORER, level, state).get_data()] = true
		assert_eq(states.size(), BuildingTypes.State.size(), "poziom %d: 4 różne stany" % level)
	assert_eq(seen.size(), 5, "każdy poziom inny")
	var forge := BuildingArt.make_image(K.FORGE, 11, BuildingTypes.State.INTACT)
	assert_true(forge.get_data() != BuildingArt.make_image(K.ARMORER, 11, BuildingTypes.State.INTACT).get_data(),
			"Płatnerz nie wygląda jak Kuźnia")
	var again := BuildingArt.make_image(K.ARMORER, 13, BuildingTypes.State.CRACKED)
	assert_eq(again.get_data(), BuildingArt.make_image(K.ARMORER, 13, BuildingTypes.State.CRACKED).get_data(),
			"rysunek deterministyczny")
	return true


func test_icons_for_armor() -> bool:
	assert_eq(PixelIcons.GOODS.size(), GoodsConfig.count(), "ikona na każdy towar")
	assert_true(PixelIcons.GOODS[G.CHAIN_MAIL] != PixelIcons.GOODS[G.PLATE_ARMOR], "kolczuga i zbroja różne")
	return true


func test_server_knows_armorer_and_armor() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("ARMORER = %d" % K.ARMORER), "rodzaj")
	var kinds := [K.CHARCOAL_BURNER, K.ORE_MINE, K.FORGE, K.ARMORER]
	assert_true(sql.contains("b.kind in (%d, %d, %d, %d) and b.level between 1 and 10" % kinds), "bez poziomów 1–10")
	assert_true(sql.contains("when b.kind in (%d, %d, %d, %d) then 11" % kinds), "bilans kosztu od 11")
	assert_true(sql.contains("when n.kind in (%d, %d, %d, %d) then 11" % kinds), "czas budowy od 11")
	assert_true(sql.contains("OLD_GOODS_COUNTS = 22, 24, 26"), "starsze klienty z 22, 24 i 26 towarami przechodzą")
	assert_true(sql.contains("\"%d\": \"A49\"" % K.ARMORER), "Płatnerz wymaga A49 na serwerze")
	return true
