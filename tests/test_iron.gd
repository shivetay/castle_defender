extends TestCase
## Węglarz i Kopalnia rudy (#462): pierwsze budynki epoki III spoza umocnień. Węglarz (G22) robi węgiel
## drzewny z drewna, Kopalnia rudy (G23) żelazo z kamienia i węgla. Oba to towary w zbrojowni (limit jak
## przy innych towarach, #88), a budynki stawia się od razu na poziomie 1 epoki III (narastająco 11, jak
## Młyn w epoce II, ADR 0011). Serwer zna te same liczby (migracja `*_iron_producers.sql`).

const K := BuildingTypes.Kind
const R := EconomyConfig.Res
const G := GoodsConfig.Good
const HOUR := 3600 * 1000
const T0 := 1_000_000
const MIGRATION := "res://supabase/migrations/20261129160000_iron_producers.sql"


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


func _economy(wood: int, stone: int) -> Economy:
	var e := Economy.new()
	e.amounts[R.WOOD] = wood
	e.amounts[R.STONE] = stone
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


func test_buildings() -> bool:
	assert_eq(BuildingTypes.NAMES[K.CHARCOAL_BURNER], "Mielerz", "nazwa Mielerza")
	assert_eq(BuildingTypes.NAMES[K.ORE_MINE], "Kopalnia rudy", "nazwa Kopalni")
	assert_true(K.CHARCOAL_BURNER > K.MARKET and K.ORE_MINE > K.MARKET, "na końcu rodzajów (stare zapisy bez zmian)")
	for kind: int in [K.CHARCOAL_BURNER, K.ORE_MINE]:
		assert_eq(BuildingTypes.size_of(kind), Vector2i(2, 2), "2×2: %d" % kind)
		assert_eq(BuildingTypes.category(kind), BuildingTypes.Category.PRODUCERS, "w Wytwórcach: %d" % kind)
		assert_true(BuildingTypes.BUILD_BAR.has(kind), "na pasku budowy: %d" % kind)
		assert_eq(BuildConfig.start_level(kind), Ages.total_level(2, 1), "od poziomu 1 epoki III: %d" % kind)
		assert_eq(Ages.level_status(BuildConfig.start_level(kind)), "poziom 1/5, epoka III", "na ekranie 1/5")
		assert_true(BuildingTypes.has_levels(kind), "ulepsza się: %d" % kind)
		var tech := BuildConfig.required_tech(kind)
		assert_true(TechTree.effect(tech).begins_with("budynek " + BuildingTypes.NAMES[kind]), "%s odblokowuje" % tech)
	assert_eq(BuildConfig.required_tech(K.CHARCOAL_BURNER), "G22", "Mielerz po G22")
	assert_eq(BuildConfig.required_tech(K.ORE_MINE), "G23", "Kopalnia po G23")
	assert_eq(BuildConfig.BASE_COST[K.CHARCOAL_BURNER], [80, 20, 20, 0], "koszt bazowy Mielerza")
	assert_eq(BuildConfig.BASE_COST[K.ORE_MINE], [100, 40, 30, 0], "koszt bazowy Kopalni")
	assert_eq(BuildConfig.cost(K.CHARCOAL_BURNER, 11), [2560, 640, 640, 0] as Array[int], "Mielerz III.1")
	assert_eq(BuildConfig.cost(K.ORE_MINE, 11), [3200, 1280, 960, 0] as Array[int], "Kopalnia III.1")
	assert_eq(BuildConfig.BASE_TIME_S[K.CHARCOAL_BURNER], 45, "czas Mielerza")
	assert_eq(BuildConfig.BASE_TIME_S[K.ORE_MINE], 50, "czas Kopalni")
	assert_true(BuildingTypes.is_wooden_at(K.CHARCOAL_BURNER, 11), "Mielerz z drewna")
	assert_true(not BuildingTypes.is_wooden_at(K.ORE_MINE, 11), "Kopalnia z kamienia")
	assert_true(not BuildingTypes.needs_water(K.ORE_MINE), "Kopalnia bez wymagań terenu")
	return true


## Koszt każdego poziomu mieści się w zamku z jednym Magazynem tego poziomu (ADR 0022).
func test_cost_fits_warehouse() -> bool:
	for kind: int in [K.CHARCOAL_BURNER, K.ORE_MINE]:
		for level in range(BuildConfig.start_level(kind), Ages.MAX_TOTAL_LEVEL + 1):
			var room: int = EconomyConfig.CAPACITY[R.WOOD] + EconomyConfig.WAREHOUSE_CAPACITY[level - 1]
			for amount: int in BuildConfig.cost(kind, level):
				assert_true(amount <= room, "%d poziom %d mieści się" % [kind, level])
	return true


func test_goods() -> bool:
	assert_eq(G.CHARCOAL, 22, "węgiel na końcu towarów")
	assert_eq(G.IRON, 23, "żelazo na końcu towarów")
	assert_eq(GoodsConfig.NAMES[G.CHARCOAL], "Węgiel drzewny", "nazwa węgla")
	assert_eq(GoodsConfig.NAMES[G.IRON], "Żelazo", "nazwa żelaza")
	assert_eq(GoodsConfig.capacity(G.IRON), GoodsConfig.ARMORY_CAPACITY, "limit jak inne towary")
	assert_eq(GoodsConfig.producer_name(G.CHARCOAL), "Mielerz", "węgiel z Mielerza")
	assert_eq(GoodsConfig.producer_name(G.IRON), "Kopalnia rudy", "żelazo z Kopalni")
	assert_eq(GoodsConfig.PRODUCER_KINDS[K.CHARCOAL_BURNER], "charcoal_burner", "Mielerz to wytwórca")
	assert_eq(GoodsConfig.PRODUCER_KINDS[K.ORE_MINE], "ore_mine", "Kopalnia to wytwórca")
	assert_true(GoodsConfig.PRODUCERS.find("charcoal_burner") < GoodsConfig.PRODUCERS.find("ore_mine"),
			"węgiel liczy się przed jego zużyciem")
	return true


## Tempo na poziomach III.1–III.5: węgiel 17–25 na godzinę, żelazo 8–12 na godzinę.
func test_rates() -> bool:
	var coal := _recipe("charcoal_burner")
	var iron := _recipe("ore_mine")
	assert_eq(GoodsConfig.RECIPES[coal][3], {R.WOOD: 3}, "3 drewna")
	assert_eq(GoodsConfig.RECIPES[coal][5], {G.CHARCOAL: 1}, "na 1 węgiel")
	assert_eq(GoodsConfig.RECIPES[iron][3], {R.STONE: 2}, "2 kamienie")
	assert_eq(GoodsConfig.RECIPES[iron][4], {G.CHARCOAL: 1}, "i 1 węgiel")
	assert_eq(GoodsConfig.RECIPES[iron][5], {G.IRON: 1}, "na 1 żelazo")
	var coal_rates: Array[int] = []
	var iron_rates: Array[int] = []
	for level in range(11, 16):
		coal_rates.append(GoodsConfig.cycles_per_hour(coal, level))
		iron_rates.append(GoodsConfig.cycles_per_hour(iron, level))
	assert_eq(coal_rates, [17, 19, 21, 23, 25] as Array[int], "węgiel na godzinę")
	assert_eq(iron_rates, [8, 9, 10, 11, 12] as Array[int], "żelazo na godzinę")
	return true


func _recipe(producer: String) -> int:
	for i in GoodsConfig.RECIPES.size():
		if GoodsConfig.RECIPES[i][0] == producer:
			return i
	return -1


func test_charcoal_needs_wood() -> bool:
	var g := Goods.new()
	var e := _economy(30, 0)
	g.advance(HOUR, {"charcoal_burner": [11] as Array[int]}, e)
	assert_eq(g.amounts[G.CHARCOAL], 10, "30 drewna starcza na 10 węgla, nie 17")
	assert_eq(e.amounts[R.WOOD], 0, "drewno zużyte")
	g.advance(HOUR, {"charcoal_burner": [11] as Array[int]}, e)
	assert_eq(g.amounts[G.CHARCOAL], 10, "bez drewna produkcja stoi")
	return true


func test_iron_needs_stone_and_charcoal() -> bool:
	var g := Goods.new()
	var e := _economy(0, 100)
	g.advance(HOUR, {"ore_mine": [11] as Array[int]}, e)
	assert_eq(g.amounts[G.IRON], 0, "bez węgla nie ma żelaza")
	assert_eq(e.amounts[R.STONE], 100, "kamień nietknięty")
	g.amounts[G.CHARCOAL] = 3
	g.advance(HOUR, {"ore_mine": [11] as Array[int]}, e)
	assert_eq(g.amounts[G.IRON], 3, "3 węgle starczą na 3 żelaza")
	assert_eq(e.amounts[R.STONE], 94, "2 kamienie na żelazo")
	var dry := Goods.new()
	dry.amounts[G.CHARCOAL] = 50
	var e2 := _economy(0, 5)
	dry.advance(HOUR, {"ore_mine": [11] as Array[int]}, e2)
	assert_eq(dry.amounts[G.IRON], 2, "5 kamieni starczy na 2 żelaza")
	return true


## Łańcuch w jednym przebiegu: węgiel z Węglarza od razu idzie do Kopalni (także po długiej nieobecności),
## a pełna zbrojownia zatrzymuje produkcję i zużycie drewna.
func test_chain_and_full_armory() -> bool:
	var g := Goods.new()
	var e := _economy(100000, 100000)
	var producers := {"charcoal_burner": [11] as Array[int], "ore_mine": [11] as Array[int]}
	g.advance(10 * HOUR, producers, e)
	assert_eq(g.amounts[G.IRON], 80, "8 żelaza na godzinę")
	assert_eq(g.amounts[G.CHARCOAL], 170 - 80, "nadwyżka węgla zostaje")
	assert_eq(e.amounts[R.WOOD], 100000 - 510, "3 drewna na węgiel")
	g.amounts[G.CHARCOAL] = GoodsConfig.ARMORY_CAPACITY
	var wood := e.amounts[R.WOOD]
	g.advance(HOUR, {"charcoal_burner": [11] as Array[int]}, e)
	assert_eq(e.amounts[R.WOOD], wood, "pełna zbrojownia nie zjada drewna")
	return true


func test_deterministic() -> bool:
	var results: Array[String] = []
	for i in 2:
		var g := Goods.new()
		var e := _economy(5000, 5000)
		var producers := {"charcoal_burner": [11, 13] as Array[int], "ore_mine": [12] as Array[int]}
		for step in 7:
			g.advance(5_400_000 + step * 777, producers, e)
		results.append(str(g.amounts) + str(e.amounts) + str(g.save_data()))
	assert_eq(results[0], results[1], "ten sam przebieg, ten sam wynik")
	return true


func test_save_keeps_iron_and_reads_old_saves() -> bool:
	var g := Goods.new()
	g.amounts[G.CHARCOAL] = 40
	g.amounts[G.IRON] = 12
	var back := Goods.new()
	back.load_data(g.save_data())
	assert_eq(back.amounts[G.IRON], 12, "żelazo w zapisie")
	assert_eq(back.amounts[G.CHARCOAL], 40, "węgiel w zapisie")
	var old := Goods.new()
	var amounts: Array = []
	for i in 22:
		amounts.append(5)
	old.load_data({"amounts": amounts, "progress": [], "last_update_ms": 0})
	assert_eq(old.amounts[G.HORSE], 5, "stary zapis: towary bez zmian")
	assert_eq(old.amounts[G.IRON], 0, "stary zapis: bez żelaza")
	return true


func test_panels_show_usage_and_stock() -> bool:
	assert_eq(BuildPanel.input_usage(K.CHARCOAL_BURNER), "51 Dr/h", "Mielerz zużywa drewno")
	assert_eq(BuildPanel.input_usage(K.ORE_MINE), "16 Ka/h, 8 węgiel drzewny/h", "Kopalnia zużywa kamień i węgiel")
	assert_eq(BuildPanel.input_usage(K.TANNERY), "", "wytwórcy epoki I bez tej linii")
	assert_true(BuildPanel.describe(K.CHARCOAL_BURNER).contains("Zużywa: 51 Dr/h"), "w opisie budynku")
	var g := Goods.new()
	g.amounts[G.IRON] = 12
	g.amounts[G.CHARCOAL] = 40
	var stock := RecruitPanel.stock_texts(g)
	assert_true(stock.has("12 Żelazo") and stock.has("40 Węgiel drzewny"), "zapas w zbrojowni")
	return true


func test_order_needs_tech_and_age_three() -> bool:
	var q := BuildQueue.new()
	var e := _rich()
	var grid := _grid(10)
	var cell := _free_cell(grid, K.CHARCOAL_BURNER)
	assert_eq(q.order_build(grid, e, cell, K.CHARCOAL_BURNER, T0, Research.new()), BuildQueue.Result.NEEDS_TECH,
			"bez G22 nie")
	assert_eq(q.order_build(grid, e, cell, K.CHARCOAL_BURNER, T0, _research(["G1", "G22"])),
			BuildQueue.Result.NEEDS_MANOR, "Dwór w epoce II: nie")
	var grid3 := _grid(11)
	var before := e.amounts[R.WOOD]
	assert_eq(q.order_build(grid3, e, _free_cell(grid3, K.CHARCOAL_BURNER), K.CHARCOAL_BURNER, T0,
			_research(["G1", "G22"])), BuildQueue.Result.OK, "Dwór w epoce III i G22: tak")
	assert_eq(q.orders[0].level, 11, "zlecenie od razu na III.1")
	assert_eq(before - e.amounts[R.WOOD], 2560, "koszt III.1")
	assert_eq(QueuePanel.level_text(11, K.CHARCOAL_BURNER), "nowy", "kolejka: postawienie to „nowy”")
	assert_eq(QueuePanel.level_text(6, K.MILL), "nowy", "Młyn też „nowy”")
	assert_eq(QueuePanel.level_text(12, K.CHARCOAL_BURNER), "poz. III.1→III.2", "ulepszenie z poziomem")
	assert_eq(QueuePanel.level_text(11, K.TOWER), "poz. II.5→III.1", "wejście wieży w epokę III")
	return true


func test_art_each_level_and_state() -> bool:
	for kind: int in [K.CHARCOAL_BURNER, K.ORE_MINE]:
		var seen := {}
		for level in range(11, 16):
			var img := BuildingArt.make_image(kind, level, BuildingTypes.State.INTACT)
			assert_true(img.get_used_rect().has_area(), "%d poziom %d coś rysuje" % [kind, level])
			seen[img.get_data()] = true
			var states := {}
			for state in BuildingTypes.State.size():
				states[BuildingArt.make_image(kind, level, state).get_data()] = true
			assert_eq(states.size(), BuildingTypes.State.size(), "%d poziom %d: 4 różne stany" % [kind, level])
		assert_eq(seen.size(), 5, "%d: każdy poziom inny" % kind)
		var again := BuildingArt.make_image(kind, 13, BuildingTypes.State.CRACKED)
		assert_eq(again.get_data(), BuildingArt.make_image(kind, 13, BuildingTypes.State.CRACKED).get_data(),
				"rysunek deterministyczny")
	return true


func test_server_knows_buildings_and_goods() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("CHARCOAL_BURNER = %d, ORE_MINE = %d" % [K.CHARCOAL_BURNER, K.ORE_MINE]), "rodzaje")
	assert_true(sql.contains("b.kind in (%d, %d) and b.level between 1 and 10" % [K.CHARCOAL_BURNER, K.ORE_MINE]),
			"bez poziomów 1–10")
	assert_true(sql.contains("when b.kind in (%d, %d) then 11" % [K.CHARCOAL_BURNER, K.ORE_MINE]), "bilans kosztu od 11")
	assert_true(sql.contains("when n.kind in (%d, %d) then 11" % [K.CHARCOAL_BURNER, K.ORE_MINE]), "czas budowy od 11")
	assert_true(sql.contains("OLD_GOODS_COUNT = 22"), "stary klient z 22 towarami przechodzi")
	return true
