extends TestCase
## Kuźnia (#463): wytwórca epoki III po A48 Kowalstwo. Robi tylko broń z żelaza: miecze (Puklerznik, #468)
## i halabardy (Halabardnik, #466), bez pancerzy (to Płatnerz, #464). Wejście: żelazo z Kopalni rudy i drewno.
## Oba towary leżą w zbrojowni (limit jak inne towary, #88), a budynek stawia się od razu na poziomie 1 epoki III
## (narastająco 11, jak Węglarz i Kopalnia rudy, #462). Serwer zna te same liczby (migracja `*_forge.sql`).

const K := BuildingTypes.Kind
const R := EconomyConfig.Res
const G := GoodsConfig.Good
const HOUR := 3600 * 1000
const T0 := 1_000_000
const MIGRATION := "res://supabase/migrations/20261130120000_forge.sql"


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


func _economy(wood: int) -> Economy:
	var e := Economy.new()
	e.amounts[R.WOOD] = wood
	e.amounts[R.STONE] = 0
	e.amounts[R.FOOD] = 0
	return e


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
		if GoodsConfig.RECIPES[i][0] == "forge" and (GoodsConfig.RECIPES[i][5] as Dictionary).has(good):
			return i
	return -1


func test_building() -> bool:
	assert_eq(BuildingTypes.NAMES[K.FORGE], "Kuźnia", "nazwa Kuźni")
	assert_eq(BuildingTypes.SHORT_NAMES[K.FORGE], "Kuźnia", "napis na kafelku")
	assert_true(K.FORGE > K.ORE_MINE, "na końcu rodzajów (stare zapisy bez zmian)")
	assert_eq(BuildingTypes.size_of(K.FORGE), Vector2i(2, 2), "2×2")
	assert_eq(BuildingTypes.category(K.FORGE), BuildingTypes.Category.PRODUCERS, "w Wytwórcach")
	assert_true(BuildingTypes.BUILD_BAR.has(K.FORGE), "na pasku budowy")
	assert_eq(BuildConfig.start_level(K.FORGE), Ages.total_level(2, 1), "od poziomu 1 epoki III")
	assert_eq(Ages.level_status(BuildConfig.start_level(K.FORGE)), "poziom 1/5, epoka III", "na ekranie 1/5")
	assert_true(BuildingTypes.has_levels(K.FORGE), "ulepsza się")
	assert_eq(BuildConfig.required_tech(K.FORGE), "A48", "Kuźnia po A48")
	assert_true(TechTree.effect("A48").begins_with("budynek Kuźnia"), "A48 odblokowuje Kuźnię")
	assert_true(not TechTree.effect("A48").ends_with("(efekt wkrótce)"), "A48 ma już efekt")
	assert_eq(BuildConfig.BASE_COST[K.FORGE], [100, 60, 30, 0], "koszt bazowy")
	assert_eq(BuildConfig.cost(K.FORGE, 11), [3200, 1920, 960, 0] as Array[int], "koszt III.1")
	assert_eq(BuildConfig.BASE_TIME_S[K.FORGE], 55, "czas poziomu bazowego")
	assert_true(not BuildingTypes.is_wooden_at(K.FORGE, 11), "Kuźnia z kamienia")
	assert_true(not BuildingTypes.needs_water(K.FORGE), "bez wymagań terenu")
	return true


## Koszt każdego poziomu mieści się w zamku z jednym Magazynem tego poziomu (ADR 0022).
func test_cost_fits_warehouse() -> bool:
	for level in range(BuildConfig.start_level(K.FORGE), Ages.MAX_TOTAL_LEVEL + 1):
		var room: int = EconomyConfig.CAPACITY[R.WOOD] + EconomyConfig.WAREHOUSE_CAPACITY[level - 1]
		for amount: int in BuildConfig.cost(K.FORGE, level):
			assert_true(amount <= room, "poziom %d mieści się" % level)
	return true


func test_goods() -> bool:
	assert_eq(G.SWORD, 24, "miecz na końcu towarów")
	assert_eq(G.HALBERD, 25, "halabarda na końcu towarów")
	assert_eq(GoodsConfig.NAMES[G.SWORD], "Miecz", "nazwa miecza")
	assert_eq(GoodsConfig.NAMES[G.HALBERD], "Halabarda", "nazwa halabardy")
	assert_eq(GoodsConfig.capacity(G.SWORD), GoodsConfig.ARMORY_CAPACITY, "limit jak inne towary")
	assert_eq(GoodsConfig.producer_name(G.SWORD), "Kuźnia", "miecz z Kuźni")
	assert_eq(GoodsConfig.producer_name(G.HALBERD), "Kuźnia", "halabarda z Kuźni")
	assert_eq(GoodsConfig.PRODUCER_KINDS[K.FORGE], "forge", "Kuźnia to wytwórca")
	assert_true(GoodsConfig.PRODUCERS.find("ore_mine") < GoodsConfig.PRODUCERS.find("forge"),
			"żelazo liczy się przed jego zużyciem")
	# Kuźnia robi tylko broń: żadnych pancerzy (Płatnerz, #464); topór żelazny i pika dochodzą w epoce IV (#621),
	# a puklerz żelazny (#534) to tarcza Puklerznika, nie pancerz
	var outputs := {}
	for row: Array in GoodsConfig.RECIPES:
		if row[0] == "forge":
			for good: int in row[5] as Dictionary:
				outputs[good] = true
	assert_eq(outputs.keys(), [G.SWORD, G.HALBERD, G.IRON_AXE, G.PIKE, G.IRON_BUCKLER, G.PARTISAN],
			"Kuźnia: miecz i halabarda, od IV topór, pika (#621) i puklerz żelazny (#534), od V partyzana (#962)")
	return true


## Przepisy i tempo na poziomach III.1–III.5: każdy przepis 8–12 na godzinę, oba od III.1.
func test_rates() -> bool:
	var sword := _recipe(G.SWORD)
	var halberd := _recipe(G.HALBERD)
	assert_true(sword >= 0 and halberd > sword, "przepisy są, miecz przed halabardą")
	assert_eq(GoodsConfig.RECIPES[sword][3], {R.WOOD: 1}, "miecz: 1 drewno")
	assert_eq(GoodsConfig.RECIPES[sword][4], {G.IRON: 1}, "miecz: 1 żelazo")
	assert_eq(GoodsConfig.RECIPES[sword][5], {G.SWORD: 1}, "na 1 miecz")
	assert_eq(GoodsConfig.RECIPES[halberd][3], {R.WOOD: 3}, "halabarda: 3 drewna")
	assert_eq(GoodsConfig.RECIPES[halberd][4], {G.IRON: 1}, "halabarda: 1 żelazo")
	assert_eq(GoodsConfig.RECIPES[halberd][5], {G.HALBERD: 1}, "na 1 halabardę")
	for recipe: int in [sword, halberd]:
		assert_eq(GoodsConfig.RECIPES[recipe][1], 1, "od pierwszego poziomu (poziom tylko przyspiesza)")
		var rates: Array[int] = []
		for level in range(11, 16):
			rates.append(GoodsConfig.cycles_per_hour(recipe, level))
		assert_eq(rates, [8, 9, 10, 11, 12] as Array[int], "sztuk na godzinę")
	return true


func test_no_iron_stops_forge() -> bool:
	var g := Goods.new()
	var e := _economy(1000)
	g.advance(HOUR, {"forge": [11] as Array[int]}, e)
	assert_eq(g.amounts[G.SWORD], 0, "bez żelaza nie ma mieczy")
	assert_eq(g.amounts[G.HALBERD], 0, "bez żelaza nie ma halabard")
	assert_eq(e.amounts[R.WOOD], 1000, "drewno nietknięte")
	g.amounts[G.IRON] = 10
	g.advance(HOUR, {"forge": [11] as Array[int]}, e)
	assert_eq(g.amounts[G.SWORD], 8, "8 mieczy na godzinę")
	assert_eq(g.amounts[G.HALBERD], 2, "na halabardy zostały 2 żelaza")
	assert_eq(g.amounts[G.IRON], 0, "żelazo zużyte")
	assert_eq(e.amounts[R.WOOD], 1000 - 8 - 6, "1 drewno na miecz, 3 na halabardę")
	return true


func test_no_wood_stops_forge() -> bool:
	var g := Goods.new()
	g.amounts[G.IRON] = 100
	var e := _economy(4)
	g.advance(HOUR, {"forge": [11] as Array[int]}, e)
	assert_eq(g.amounts[G.SWORD], 4, "4 drewna starczą na 4 miecze")
	assert_eq(g.amounts[G.HALBERD], 0, "na halabardę zabrakło drewna")
	assert_eq(g.amounts[G.IRON], 96, "żelazo tylko za miecze")
	return true


## Łańcuch w jednym przebiegu: żelazo z Kopalni od razu idzie do Kuźni (także po długiej nieobecności),
## a pełna zbrojownia zatrzymuje produkcję i zużycie wejść.
func test_chain_and_full_armory() -> bool:
	var g := Goods.new()
	var e := _rich()
	var producers := {"charcoal_burner": [11] as Array[int], "ore_mine": [11] as Array[int],
			"forge": [11] as Array[int]}
	g.advance(10 * HOUR, producers, e)
	assert_eq(g.amounts[G.SWORD] + g.amounts[G.HALBERD], 80, "całe żelazo z Kopalni (8/h) poszło na broń")
	assert_eq(g.amounts[G.IRON], 0, "Kuźnia zjada więcej żelaza, niż daje jedna Kopalnia")
	var full := Goods.new()
	full.amounts[G.IRON] = 100
	full.amounts[G.SWORD] = GoodsConfig.ARMORY_CAPACITY
	full.amounts[G.HALBERD] = GoodsConfig.ARMORY_CAPACITY
	var e2 := _economy(1000)
	full.advance(HOUR, {"forge": [11] as Array[int]}, e2)
	assert_eq(full.amounts[G.IRON], 100, "pełna zbrojownia nie zjada żelaza")
	assert_eq(e2.amounts[R.WOOD], 1000, "ani drewna")
	return true


func test_deterministic() -> bool:
	var results: Array[String] = []
	for i in 2:
		var g := Goods.new()
		g.amounts[G.IRON] = 300
		var e := _economy(5000)
		var producers := {"forge": [11, 14] as Array[int]}
		for step in 7:
			g.advance(5_400_000 + step * 777, producers, e)
		results.append(str(g.amounts) + str(e.amounts) + str(g.save_data()))
	assert_eq(results[0], results[1], "ten sam przebieg, ten sam wynik")
	return true


func test_save_keeps_weapons_and_reads_old_saves() -> bool:
	var g := Goods.new()
	g.amounts[G.SWORD] = 7
	g.amounts[G.HALBERD] = 3
	var back := Goods.new()
	back.load_data(g.save_data())
	assert_eq(back.amounts[G.SWORD], 7, "miecze w zapisie")
	assert_eq(back.amounts[G.HALBERD], 3, "halabardy w zapisie")
	var old := Goods.new()
	var amounts: Array = []
	for i in 24:
		amounts.append(5)
	old.load_data({"amounts": amounts, "progress": [], "last_update_ms": 0})
	assert_eq(old.amounts[G.IRON], 5, "zapis sprzed #463: towary bez zmian")
	assert_eq(old.amounts[G.SWORD], 0, "zapis sprzed #463: bez mieczy")
	return true


func test_panels_show_usage_and_stock() -> bool:
	assert_eq(BuildPanel.input_usage(K.FORGE), "32 Dr/h, 16 żelazo/h", "Kuźnia zużywa drewno i żelazo")
	assert_true(BuildPanel.describe(K.FORGE).contains("Robi: Miecz, Halabarda"), "opis: co robi")
	assert_true(BuildPanel.describe(K.FORGE).contains("Zużywa: 32 Dr/h, 16 żelazo/h"), "opis: zużycie")
	var g := Goods.new()
	g.amounts[G.SWORD] = 6
	g.amounts[G.HALBERD] = 2
	var stock := RecruitPanel.stock_texts(g)
	assert_true(stock.has("6 Miecz") and stock.has("2 Halabarda"), "broń w zapasie zbrojowni")
	return true


func test_order_needs_tech_and_age_three() -> bool:
	var q := BuildQueue.new()
	var e := _rich()
	var grid := _grid(10)
	var cell := _free_cell(grid, K.FORGE)
	var techs: Array[String] = ["G1", "G4", "G22", "G23", "A48"]
	assert_eq(q.order_build(grid, e, cell, K.FORGE, T0, _research(["G1", "G4", "G22", "G23"])),
			BuildQueue.Result.NEEDS_TECH, "bez A48 nie")
	assert_eq(q.order_build(grid, e, cell, K.FORGE, T0, _research(techs)), BuildQueue.Result.NEEDS_MANOR,
			"Dwór w epoce II: nie")
	var grid3 := _grid(11)
	var before := e.amounts[R.STONE]
	assert_eq(q.order_build(grid3, e, _free_cell(grid3, K.FORGE), K.FORGE, T0, _research(techs)),
			BuildQueue.Result.OK, "Dwór w epoce III i A48: tak")
	assert_eq(q.orders[0].level, 11, "zlecenie od razu na III.1")
	assert_eq(before - e.amounts[R.STONE], 1920, "koszt III.1")
	assert_eq(QueuePanel.level_text(11, K.FORGE), "nowy", "kolejka: postawienie to „nowy”")
	return true


func test_art_each_level_and_state() -> bool:
	var seen := {}
	for level in range(11, 16):
		var img := BuildingArt.make_image(K.FORGE, level, BuildingTypes.State.INTACT)
		assert_true(img.get_used_rect().has_area(), "poziom %d coś rysuje" % level)
		seen[img.get_data()] = true
		var states := {}
		for state in BuildingTypes.State.size():
			states[BuildingArt.make_image(K.FORGE, level, state).get_data()] = true
		assert_eq(states.size(), BuildingTypes.State.size(), "poziom %d: 4 różne stany" % level)
	assert_eq(seen.size(), 5, "każdy poziom inny")
	var again := BuildingArt.make_image(K.FORGE, 13, BuildingTypes.State.CRACKED)
	assert_eq(again.get_data(), BuildingArt.make_image(K.FORGE, 13, BuildingTypes.State.CRACKED).get_data(),
			"rysunek deterministyczny")
	return true


func test_server_knows_forge_and_weapons() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("FORGE = %d" % K.FORGE), "rodzaj")
	assert_true(sql.contains("b.kind in (%d, %d, %d) and b.level between 1 and 10" % [K.CHARCOAL_BURNER, K.ORE_MINE,
			K.FORGE]), "bez poziomów 1–10")
	assert_true(sql.contains("when b.kind in (%d, %d, %d) then 11" % [K.CHARCOAL_BURNER, K.ORE_MINE, K.FORGE]),
			"bilans kosztu od 11")
	assert_true(sql.contains("when n.kind in (%d, %d, %d) then 11" % [K.CHARCOAL_BURNER, K.ORE_MINE, K.FORGE]),
			"czas budowy od 11")
	assert_true(sql.contains("OLD_GOODS_COUNTS = 22, 24"), "starsze klienty z 22 i 24 towarami przechodzą")
	assert_true(sql.contains("\"%d\": \"A48\"" % K.FORGE), "Kuźnia wymaga A48 na serwerze")
	return true
