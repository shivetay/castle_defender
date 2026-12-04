extends TestCase
## Warsztat kuszniczy (#465): wytwórca epoki III po A8 Kusza z korbą. Robi kusze z drewna, żelaza i cięciwy;
## bez żelaza albo cięciwy stoi. Strzałmistrz od poziomu 11 (III.1) robi też strzały z żelaznymi grotami i bełty,
## a kościany przepis zostaje. Kusze i bełty leżą w zbrojowni; zużycie bełtów przez Kusznika to #467.
## Budynek stawia się od razu na poziomie 1 epoki III (narastająco 11, jak Płatnerz, #464). Serwer zna te same
## liczby (migracja `*_crossbow_workshop.sql`).

const K := BuildingTypes.Kind
const R := EconomyConfig.Res
const G := GoodsConfig.Good
const HOUR := 3600 * 1000
const T0 := 1_000_000
const MIGRATION := "res://supabase/migrations/20261130210000_crossbow_workshop.sql"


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


## Indeks przepisu wytwórcy `producer` z wyjściem `good` i wejściem towaru `input` (−1, gdy nie ma).
func _recipe(producer: String, good: int, input: int) -> int:
	for i in GoodsConfig.RECIPES.size():
		var row: Array = GoodsConfig.RECIPES[i]
		if row[0] == producer and (row[5] as Dictionary).has(good) and (row[4] as Dictionary).has(input):
			return i
	return -1


func test_building() -> bool:
	assert_eq(BuildingTypes.NAMES[K.CROSSBOW_WORKSHOP], "Warsztat kuszniczy", "nazwa warsztatu")
	assert_eq(BuildingTypes.SHORT_NAMES[K.CROSSBOW_WORKSHOP], "Kusze", "napis na kafelku")
	assert_eq(K.CROSSBOW_WORKSHOP, K.ARMORER + 1, "na końcu rodzajów (stare zapisy bez zmian)")
	assert_eq(BuildingTypes.size_of(K.CROSSBOW_WORKSHOP), Vector2i(2, 2), "2×2")
	assert_eq(BuildingTypes.category(K.CROSSBOW_WORKSHOP), BuildingTypes.Category.PRODUCERS, "w Wytwórcach")
	assert_eq(BuildingTypes.BUILD_BAR.find(K.CROSSBOW_WORKSHOP), BuildingTypes.BUILD_BAR.find(K.ARMORER) + 1,
			"na pasku budowy za Płatnerzem")
	assert_eq(BuildConfig.start_level(K.CROSSBOW_WORKSHOP), Ages.total_level(2, 1), "od poziomu 1 epoki III")
	assert_eq(Ages.level_status(BuildConfig.start_level(K.CROSSBOW_WORKSHOP)), "poziom 1/5, epoka III", "na ekranie 1/5")
	assert_true(BuildingTypes.has_levels(K.CROSSBOW_WORKSHOP), "ulepsza się")
	assert_eq(BuildConfig.required_tech(K.CROSSBOW_WORKSHOP), "A8", "warsztat po A8")
	assert_true(TechTree.effect("A8").begins_with("budynek Warsztat kuszniczy"), "A8 odblokowuje warsztat")
	assert_eq(TechTree.effect("A8"), "budynek Warsztat kuszniczy, jednostka Pawężnik (następca Tarczownika), jednostka Kusznik",
			"opis A8 (Pawężnik od #466, Kusznik od #467)")
	assert_eq(BuildConfig.BASE_COST[K.CROSSBOW_WORKSHOP], [100, 60, 30, 0], "koszt bazowy")
	assert_eq(BuildConfig.cost(K.CROSSBOW_WORKSHOP, 11), [3200, 1920, 960, 0] as Array[int], "koszt III.1")
	assert_eq(BuildConfig.BASE_TIME_S[K.CROSSBOW_WORKSHOP], 55, "czas poziomu bazowego")
	assert_true(not BuildingTypes.is_wooden_at(K.CROSSBOW_WORKSHOP, 11), "warsztat z kamienia")
	assert_true(not BuildingTypes.needs_water(K.CROSSBOW_WORKSHOP), "bez wymagań terenu")
	return true


## Koszt każdego poziomu mieści się w zamku z jednym Magazynem tego poziomu (ADR 0022).
func test_cost_fits_warehouse() -> bool:
	for level in range(BuildConfig.start_level(K.CROSSBOW_WORKSHOP), Ages.MAX_TOTAL_LEVEL + 1):
		var room: int = EconomyConfig.CAPACITY[R.WOOD] + EconomyConfig.WAREHOUSE_CAPACITY[level - 1]
		for amount: int in BuildConfig.cost(K.CROSSBOW_WORKSHOP, level):
			assert_true(amount <= room, "poziom %d mieści się" % level)
	return true


func test_goods() -> bool:
	assert_eq(G.CROSSBOW, 28, "kusza na końcu towarów")
	assert_eq(G.BOLT, 29, "bełty na końcu towarów")
	assert_eq(GoodsConfig.NAMES.size(), GoodsConfig.count(), "nazwa każdego towaru (hakownica od #620 za bełtami)")
	assert_eq(GoodsConfig.NAMES[G.CROSSBOW], "Kusza", "nazwa kuszy")
	assert_eq(GoodsConfig.NAMES[G.BOLT], "Bełty", "nazwa bełtów")
	assert_eq(GoodsConfig.capacity(G.BOLT), GoodsConfig.ARMORY_CAPACITY, "limit jak inne towary")
	assert_eq(GoodsConfig.producer_name(G.CROSSBOW), "Warsztat kuszniczy", "kusza z warsztatu")
	assert_eq(GoodsConfig.producer_name(G.BOLT), "Strzałmistrz", "bełty od Strzałmistrza")
	assert_eq(GoodsConfig.PRODUCER_KINDS[K.CROSSBOW_WORKSHOP], "crossbow_workshop", "warsztat to wytwórca")
	for before: String in ["ore_mine", "bowstring"]:
		assert_true(GoodsConfig.PRODUCERS.find(before) < GoodsConfig.PRODUCERS.find("crossbow_workshop"),
				"%s liczy się przed warsztatem" % before)
	var outputs := {}
	for row: Array in GoodsConfig.RECIPES:
		if row[0] == "crossbow_workshop":
			for good: int in row[5] as Dictionary:
				outputs[good] = true
	assert_eq(outputs.keys(), [G.CROSSBOW], "warsztat: tylko kusze")
	return true


## Nowe przepisy są na końcu (ułamki cykli w zapisie są indeksowane pozycją), kościany przepis zostaje.
func test_recipes() -> bool:
	var n := GoodsConfig.RECIPES.size()
	var crossbow := _recipe("crossbow_workshop", G.CROSSBOW, G.IRON)
	var iron_arrow := _recipe("fletcher", G.ARROW, G.IRON)
	var bolt := _recipe("fletcher", G.BOLT, G.IRON)
	# za nimi hakownica Rusznikarni (#620) i przepisy epoki IV (#621)
	assert_true(n > 28, "przepisy za nimi")
	assert_eq([crossbow, iron_arrow, bolt], [26, 27, 28], "trzy przepisy przed Rusznikarnią")
	assert_eq(GoodsConfig.RECIPES[crossbow],
			["crossbow_workshop", 1, 1, {R.WOOD: 2}, {G.IRON: 1, G.BOWSTRING: 1}, {G.CROSSBOW: 1}, {}], "kusza")
	assert_eq(GoodsConfig.RECIPES[iron_arrow],
			["fletcher", 11, 3, {R.WOOD: 1}, {G.IRON: 1, G.FEATHER: 2}, {G.ARROW: 10}, {}], "strzały z żelaznym grotem")
	assert_eq(GoodsConfig.RECIPES[bolt],
			["fletcher", 11, 3, {R.WOOD: 1}, {G.IRON: 1, G.FEATHER: 1}, {G.BOLT: 10}, {}], "bełty")
	var bone := _recipe("fletcher", G.ARROW, G.BONE)
	assert_true(bone >= 0 and bone < crossbow, "kościany przepis zostaje na swoim miejscu")
	assert_eq(GoodsConfig.RECIPES[bone][1], 1, "kościane strzały od poziomu 1")
	var rates: Array[int] = []
	for level in range(11, 16):
		rates.append(GoodsConfig.cycles_per_hour(crossbow, level))
	assert_eq(rates, [8, 9, 10, 11, 12] as Array[int], "kusze na godzinę na III.1–III.5")
	for level in range(1, 11):
		assert_eq(GoodsConfig.cycles_per_hour(iron_arrow, level), 0, "żelazne groty nie przed III.1 (poz. %d)" % level)
		assert_eq(GoodsConfig.cycles_per_hour(bolt, level), 0, "bełty nie przed III.1 (poz. %d)" % level)
	assert_eq(GoodsConfig.cycles_per_hour(iron_arrow, 11), 25, "III.1: 25 cykli strzał na godzinę")
	assert_eq(GoodsConfig.cycles_per_hour(bolt, 11), 25, "III.1: 25 cykli bełtów na godzinę")
	return true


func test_no_iron_stops_workshop() -> bool:
	var g := Goods.new()
	g.amounts[G.BOWSTRING] = 100
	var e := _rich()
	g.advance(HOUR, {"crossbow_workshop": [11] as Array[int]}, e)
	assert_eq(g.amounts[G.CROSSBOW], 0, "bez żelaza nie ma kusz")
	assert_eq(g.amounts[G.BOWSTRING], 100, "cięciwy nietknięte")
	assert_eq(e.amounts[R.WOOD], 100000, "drewno nietknięte")
	g.amounts[G.IRON] = 5
	g.advance(HOUR, {"crossbow_workshop": [11] as Array[int]}, e)
	assert_eq(g.amounts[G.CROSSBOW], 5, "5 żelaza starczy na 5 kusz")
	assert_eq(g.amounts[G.IRON], 0, "żelazo zużyte")
	assert_eq(g.amounts[G.BOWSTRING], 95, "1 cięciwa na kuszę")
	assert_eq(e.amounts[R.WOOD], 100000 - 10, "2 drewna na kuszę")
	assert_eq(e.amounts[R.GOLD], 100000, "złoto nietknięte (ADR 0033)")
	return true


func test_no_bowstring_stops_workshop() -> bool:
	var g := Goods.new()
	g.amounts[G.IRON] = 100
	var e := _rich()
	g.advance(HOUR, {"crossbow_workshop": [11] as Array[int]}, e)
	assert_eq(g.amounts[G.CROSSBOW], 0, "bez cięciwy nie ma kusz")
	assert_eq(g.amounts[G.IRON], 100, "żelazo nietknięte")
	g.amounts[G.BOWSTRING] = 30
	g.advance(HOUR, {"crossbow_workshop": [11] as Array[int]}, e)
	assert_eq(g.amounts[G.CROSSBOW], 8, "8 kusz na godzinę na III.1")
	assert_eq(g.amounts[G.IRON], 92, "1 żelazo na kuszę")
	return true


## Strzałmistrz do poziomu 10 nie rusza żelaza; od 11 robi z niego strzały i bełty obok kościanych strzał.
func test_fletcher_iron_from_level_eleven() -> bool:
	var g := Goods.new()
	g.amounts[G.IRON] = 100
	g.amounts[G.FEATHER] = 1000
	var e := _rich()
	g.advance(HOUR, {"fletcher": [10] as Array[int]}, e)
	assert_eq(g.amounts[G.ARROW], 0, "poziom 10 bez kości: żadnych strzał")
	assert_eq(g.amounts[G.BOLT], 0, "poziom 10: żadnych bełtów")
	assert_eq(g.amounts[G.IRON], 100, "poziom 10: żelazo nietknięte")
	g.advance(HOUR, {"fletcher": [11] as Array[int]}, e)
	assert_eq(g.amounts[G.ARROW], 250, "III.1: 25 cykli po 10 strzał z żelaznym grotem")
	assert_eq(g.amounts[G.BOLT], 250, "III.1: 25 cykli po 10 bełtów")
	assert_eq(g.amounts[G.IRON], 50, "1 żelazo na cykl każdego przepisu")
	assert_eq(g.amounts[G.FEATHER], 1000 - 50 - 25, "2 pióra na strzały, 1 na bełty")
	assert_eq(e.amounts[R.WOOD], 100000 - 50, "1 drewno na cykl")
	return true


## Bez żelaza Strzałmistrz III.1 robi dalej kościane strzały, a bełtów nie.
func test_fletcher_without_iron_keeps_bone_arrows() -> bool:
	var g := Goods.new()
	g.amounts[G.BONE] = 1000
	g.amounts[G.FEATHER] = 1000
	g.advance(HOUR, {"fletcher": [11] as Array[int]}, _rich())
	assert_eq(g.amounts[G.ARROW], 250, "kościane strzały: 25 cykli po 10")
	assert_eq(g.amounts[G.BOLT], 0, "bez żelaza nie ma bełtów")
	assert_eq(g.amounts[G.BONE], 1000 - 25, "kość zużyta")
	return true


## Łańcuch w jednym przebiegu: żelazo z Kopalni i cięciwy idą od razu do warsztatu.
func test_chain() -> bool:
	var g := Goods.new()
	g.amounts[G.SINEW] = 1000
	var e := _rich()
	var producers := {"bowstring": [11] as Array[int], "charcoal_burner": [11] as Array[int],
			"ore_mine": [11] as Array[int], "crossbow_workshop": [11] as Array[int]}
	g.advance(10 * HOUR, producers, e)
	assert_eq(g.amounts[G.CROSSBOW], 80, "8 kusz na godzinę przez 10 godzin")
	assert_eq(g.amounts[G.IRON], 0, "żelazo z Kopalni (8/h) poszło na kusze")
	var full := Goods.new()
	full.amounts[G.IRON] = 100
	full.amounts[G.BOWSTRING] = 100
	full.amounts[G.CROSSBOW] = GoodsConfig.ARMORY_CAPACITY
	full.advance(HOUR, {"crossbow_workshop": [11] as Array[int]}, _rich())
	assert_eq(full.amounts[G.IRON], 100, "pełna zbrojownia nie zjada żelaza")
	assert_eq(full.amounts[G.BOWSTRING], 100, "ani cięciw")
	return true


func test_deterministic() -> bool:
	var results: Array[String] = []
	for i in 2:
		var g := Goods.new()
		g.amounts[G.IRON] = 300
		g.amounts[G.BOWSTRING] = 40
		g.amounts[G.FEATHER] = 200
		g.amounts[G.BONE] = 30
		var e := _rich()
		var producers := {"crossbow_workshop": [11, 14] as Array[int], "fletcher": [3, 12] as Array[int]}
		for step in 7:
			g.advance(5_400_000 + step * 777, producers, e)
		results.append(str(g.amounts) + str(e.amounts) + str(g.save_data()))
	assert_eq(results[0], results[1], "ten sam przebieg, ten sam wynik")
	return true


func test_save_keeps_goods_and_reads_old_saves() -> bool:
	var g := Goods.new()
	g.amounts[G.CROSSBOW] = 7
	g.amounts[G.BOLT] = 30
	var back := Goods.new()
	back.load_data(g.save_data())
	assert_eq(back.amounts[G.CROSSBOW], 7, "kusze w zapisie")
	assert_eq(back.amounts[G.BOLT], 30, "bełty w zapisie")
	var old := Goods.new()
	var amounts: Array = []
	for i in 28:
		amounts.append(5)
	old.load_data({"amounts": amounts, "progress": [], "last_update_ms": 0})
	assert_eq(old.amounts[G.PLATE_ARMOR], 5, "zapis sprzed #465: towary bez zmian")
	assert_eq(old.amounts[G.CROSSBOW], 0, "zapis sprzed #465: bez kusz")
	assert_eq(old.amounts[G.BOLT], 0, "zapis sprzed #465: bez bełtów")
	return true


func test_panels_show_usage_and_stock() -> bool:
	assert_eq(BuildPanel.input_usage(K.CROSSBOW_WORKSHOP), "16 Dr/h, 8 cięciwa/h, 8 żelazo/h",
			"warsztat zużywa drewno, cięciwy i żelazo")
	assert_true(BuildPanel.describe(K.CROSSBOW_WORKSHOP).contains("Robi: Kusza"), "opis: co robi")
	assert_true(BuildPanel.describe(K.FLETCHER).contains("Robi: Strzały, Bełty (poz. III.1)"),
			"Strzałmistrz: bełty od III.1")
	var g := Goods.new()
	g.amounts[G.CROSSBOW] = 6
	g.amounts[G.BOLT] = 20
	var stock := RecruitPanel.stock_texts(g)
	assert_true(stock.has("6 Kusza") and stock.has("20 Bełty"), "kusze i bełty w zapasie zbrojowni")
	return true


func test_order_needs_tech_and_age_three() -> bool:
	var q := BuildQueue.new()
	var e := _rich()
	var grid := _grid(10)
	var cell := _free_cell(grid, K.CROSSBOW_WORKSHOP)
	var techs: Array[String] = ["G1", "G4", "G22", "G23", "A2", "A48", "A8"]
	assert_eq(q.order_build(grid, e, cell, K.CROSSBOW_WORKSHOP, T0, _research(["G1", "G4", "G22", "G23", "A2", "A48"])),
			BuildQueue.Result.NEEDS_TECH, "bez A8 nie")
	assert_eq(q.order_build(grid, e, cell, K.CROSSBOW_WORKSHOP, T0, _research(techs)), BuildQueue.Result.NEEDS_MANOR,
			"Dwór w epoce II: nie")
	var grid3 := _grid(11)
	var before := e.amounts[R.STONE]
	assert_eq(q.order_build(grid3, e, _free_cell(grid3, K.CROSSBOW_WORKSHOP), K.CROSSBOW_WORKSHOP, T0, _research(techs)),
			BuildQueue.Result.OK, "Dwór w epoce III i A8: tak")
	assert_eq(q.orders[0].level, 11, "zlecenie od razu na III.1")
	assert_eq(before - e.amounts[R.STONE], 1920, "koszt III.1")
	assert_eq(QueuePanel.level_text(11, K.CROSSBOW_WORKSHOP), "nowy", "kolejka: postawienie to „nowy”")
	return true


func test_art_each_level_and_state() -> bool:
	var seen := {}
	for level in range(11, 16):
		var img := BuildingArt.make_image(K.CROSSBOW_WORKSHOP, level, BuildingTypes.State.INTACT)
		assert_true(img.get_used_rect().has_area(), "poziom %d coś rysuje" % level)
		seen[img.get_data()] = true
		var states := {}
		for state in BuildingTypes.State.size():
			states[BuildingArt.make_image(K.CROSSBOW_WORKSHOP, level, state).get_data()] = true
		assert_eq(states.size(), BuildingTypes.State.size(), "poziom %d: 4 różne stany" % level)
	assert_eq(seen.size(), 5, "każdy poziom inny")
	for other: int in [K.FORGE, K.ARMORER]:
		assert_true(BuildingArt.make_image(other, 11, BuildingTypes.State.INTACT).get_data()
				!= BuildingArt.make_image(K.CROSSBOW_WORKSHOP, 11, BuildingTypes.State.INTACT).get_data(),
				"warsztat nie wygląda jak %s" % BuildingTypes.NAMES[other])
	var again := BuildingArt.make_image(K.CROSSBOW_WORKSHOP, 13, BuildingTypes.State.CRACKED)
	assert_eq(again.get_data(), BuildingArt.make_image(K.CROSSBOW_WORKSHOP, 13, BuildingTypes.State.CRACKED).get_data(),
			"rysunek deterministyczny")
	return true


func test_icons() -> bool:
	assert_eq(PixelIcons.GOODS.size(), GoodsConfig.count(), "ikona na każdy towar")
	assert_true(PixelIcons.GOODS[G.CROSSBOW] != PixelIcons.GOODS[G.BOLT], "kusza i bełty różne")
	assert_true(PixelIcons.GOODS[G.BOLT] != PixelIcons.GOODS[G.ARROW], "bełty inne niż strzały")
	assert_true(PixelIcons.GOODS[G.CROSSBOW] != PixelIcons.GOODS[G.BOW], "kusza inna niż łuk")
	return true


func test_server_knows_workshop_and_goods() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("CROSSBOW_WORKSHOP = %d" % K.CROSSBOW_WORKSHOP), "rodzaj")
	var kinds := [K.CHARCOAL_BURNER, K.ORE_MINE, K.FORGE, K.ARMORER, K.CROSSBOW_WORKSHOP]
	assert_true(sql.contains("b.kind in (%d, %d, %d, %d, %d) and b.level between 1 and 10" % kinds), "bez poziomów 1–10")
	assert_true(sql.contains("when b.kind in (%d, %d, %d, %d, %d) then 11" % kinds), "bilans kosztu od 11")
	assert_true(sql.contains("when n.kind in (%d, %d, %d, %d, %d) then 11" % kinds), "czas budowy od 11")
	assert_true(sql.contains("OLD_GOODS_COUNTS = 22, 24, 26, 28"), "starsze klienty z 22–28 towarami przechodzą")
	assert_true(sql.contains("\"%d\": \"A8\"" % K.CROSSBOW_WORKSHOP), "warsztat wymaga A8 na serwerze")
	return true


## Ekran drzewka liczy powiązania z danych: A8 daje kusze z cięciw i żelaza, A42 (Strzałmistrz) bierze żelazo.
func test_tech_links() -> bool:
	assert_true(TechLinks.outputs("A8").has(G.CROSSBOW), "A8: warsztat robi kusze")
	assert_true(TechLinks.inputs("A8").has(G.IRON) and TechLinks.inputs("A8").has(G.BOWSTRING), "A8: żelazo i cięciwy")
	assert_true(TechLinks.outputs("A42").has(G.BOLT), "A42: Strzałmistrz robi bełty")
	assert_true(TechLinks.inputs("A42").has(G.IRON), "A42: Strzałmistrz bierze żelazo")
	return true
