extends TestCase
## Rusznikarnia (#620): pierwszy wytwórca epoki IV po A55 Rusznikarstwo. Robi hakownice (broń palną) z 2 żelaza
## i 1 drewna; bez żelaza stoi. Hakownice leżą w zbrojowni, a zużyje je Hakownik (#622). Budynek stawia się od
## razu na poziomie 1 epoki IV (narastająco 16) i ma własny rysunek na każdym poziomie IV.1–IV.5. Serwer zna te
## same liczby (migracja `*_gunsmith.sql`).

const K := BuildingTypes.Kind
const R := EconomyConfig.Res
const G := GoodsConfig.Good
const HOUR := 3600 * 1000
const T0 := 1_000_000
const MIGRATION := "res://supabase/migrations/20261203190000_gunsmith.sql"
## Technologie do przejścia na epokę IV i A55 (A12 Proch strzelniczy, A48 Kuźnia).
const TECHS: Array[String] = ["O1", "G1", "A7", "G6", "A12", "A2", "A43", "G18", "G19", "G4", "A1", "A6", "A9",
		"G22", "G23", "A48", "A55"]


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


## Indeks pierwszego przepisu Rusznikarni, hakownicy (−1, gdy nie ma; od #963 za nim jest muszkiet od V.1).
func _recipe() -> int:
	for i in GoodsConfig.RECIPES.size():
		if GoodsConfig.RECIPES[i][0] == "gunsmith":
			return i
	return -1


func test_building() -> bool:
	assert_eq(BuildingTypes.NAMES[K.GUNSMITH], "Puszkarz", "nazwa")
	assert_eq(BuildingTypes.SHORT_NAMES[K.GUNSMITH], "Puszkarz", "napis na kafelku")
	assert_eq(K.GUNSMITH, K.CHAPEL + 1, "na końcu rodzajów (stare zapisy bez zmian)")
	assert_eq(K.GUNSMITH, 43, "rodzaj 43, jak na serwerze")
	assert_eq(BuildingTypes.size_of(K.GUNSMITH), Vector2i(2, 2), "2×2")
	assert_eq(BuildingTypes.category(K.GUNSMITH), BuildingTypes.Category.PRODUCERS, "w Wytwórcach")
	assert_eq(BuildingTypes.BUILD_BAR.find(K.GUNSMITH), BuildingTypes.BUILD_BAR.find(K.CROSSBOW_WORKSHOP) + 1,
			"na pasku budowy za Warsztatem samostrzałów")
	assert_eq(BuildConfig.start_level(K.GUNSMITH), Ages.total_level(3, 1), "od poziomu 1 epoki IV")
	assert_eq(Ages.level_status(BuildConfig.start_level(K.GUNSMITH)), "poziom 1/5, epoka IV", "na ekranie 1/5")
	assert_true(BuildingTypes.has_levels(K.GUNSMITH), "ulepsza się")
	assert_eq(BuildConfig.required_tech(K.GUNSMITH), "A55", "Puszkarz po A55")
	assert_eq(TechTree.effect("A55"), "budynek Puszkarz, jednostka Hakownik (następca Kusznika)", "opis A55 (od #622 z Hakownikiem)")
	assert_eq(BuildConfig.BASE_COST[K.GUNSMITH], [120, 80, 30, 0], "koszt bazowy")
	assert_eq(BuildConfig.cost(K.GUNSMITH, 16), [11160, 7440, 2790, 0] as Array[int], "koszt IV.1")
	assert_eq(BuildConfig.BASE_TIME_S[K.GUNSMITH], 65, "czas poziomu bazowego")
	assert_true(not BuildingTypes.is_wooden_at(K.GUNSMITH, 16), "z kamienia")
	assert_true(not BuildingTypes.needs_water(K.GUNSMITH), "bez wymagań terenu")
	assert_eq(BuildPanel.DESCRIPTIONS[K.GUNSMITH], "Od epoki IV; hakownice, od V muszkiety i gwintówki, od VI karabiny",
			"opis w panelu budowy (od #963 z muszkietami, od #964 z gwintówkami)")
	return true


## Koszt każdego poziomu mieści się w zamku z jednym Magazynem tego poziomu (ADR 0022).
func test_cost_fits_warehouse() -> bool:
	for level in range(BuildConfig.start_level(K.GUNSMITH), Ages.MAX_TOTAL_LEVEL + 1):
		var room: int = EconomyConfig.CAPACITY[R.WOOD] + EconomyConfig.WAREHOUSE_CAPACITY[level - 1]
		for amount: int in BuildConfig.cost(K.GUNSMITH, level):
			assert_true(amount <= room, "poziom %d mieści się" % level)
	return true


func test_goods() -> bool:
	assert_eq(G.ARQUEBUS, 30, "hakownica na końcu towarów")
	assert_true(GoodsConfig.count() >= 31, "co najmniej 31 towarów (#621 dokłada kolejne)")
	assert_eq(GoodsConfig.NAMES[G.ARQUEBUS], "Hakownica", "nazwa")
	assert_eq(GoodsConfig.capacity(G.ARQUEBUS), GoodsConfig.ARMORY_CAPACITY, "limit jak inne towary")
	assert_eq(GoodsConfig.producer_name(G.ARQUEBUS), "Puszkarz", "hakownica z Puszkarza")
	assert_eq(GoodsConfig.PRODUCER_KINDS[K.GUNSMITH], "gunsmith", "Puszkarz to wytwórca")
	assert_true(GoodsConfig.PRODUCERS.find("ore_mine") < GoodsConfig.PRODUCERS.find("gunsmith"),
			"Kopalnia rudy przed Rusznikarnią")
	return true


## Przepis na końcu (ułamki cykli w zapisie są indeksowane pozycją): 2 żelaza i 1 drewno, bez złota (ADR 0033).
func test_recipe() -> bool:
	var i := _recipe()
	assert_eq(i, 29, "przepis za bełtami (#621 dopisuje kolejne za nim)")
	assert_eq(GoodsConfig.RECIPES[i], ["gunsmith", 1, 1, {R.WOOD: 1}, {G.IRON: 2}, {G.ARQUEBUS: 1}, {}], "hakownica")
	var rates: Array[int] = []
	for level in range(16, 21):
		rates.append(GoodsConfig.cycles_per_hour(i, level))
	assert_eq(rates, [13, 14, 15, 16, 17] as Array[int], "hakownice na godzinę na IV.1–IV.5")
	return true


func test_no_iron_stops_gunsmith() -> bool:
	var g := Goods.new()
	var e := _rich()
	g.advance(HOUR, {"gunsmith": [16] as Array[int]}, e)
	assert_eq(g.amounts[G.ARQUEBUS], 0, "bez żelaza nie ma hakownic")
	assert_eq(e.amounts[R.WOOD], 100000, "drewno nietknięte")
	g.amounts[G.IRON] = 9
	g.advance(HOUR, {"gunsmith": [16] as Array[int]}, e)
	assert_eq(g.amounts[G.ARQUEBUS], 4, "9 żelaza starczy na 4 hakownice")
	assert_eq(g.amounts[G.IRON], 1, "2 żelaza na hakownicę")
	assert_eq(e.amounts[R.WOOD], 100000 - 4, "1 drewno na hakownicę")
	assert_eq(e.amounts[R.GOLD], 100000, "złoto nietknięte (ADR 0033)")
	return true


func test_full_rate_and_full_armory() -> bool:
	var g := Goods.new()
	g.amounts[G.IRON] = 500
	var e := _rich()
	g.advance(HOUR, {"gunsmith": [20] as Array[int]}, e)
	assert_eq(g.amounts[G.ARQUEBUS], 17, "IV.5: 17 hakownic na godzinę")
	assert_eq(g.amounts[G.IRON], 500 - 34, "34 żelaza na godzinę")
	var full := Goods.new()
	full.amounts[G.IRON] = 100
	full.amounts[G.ARQUEBUS] = GoodsConfig.ARMORY_CAPACITY
	full.advance(HOUR, {"gunsmith": [16] as Array[int]}, _rich())
	assert_eq(full.amounts[G.IRON], 100, "pełna zbrojownia nie zjada żelaza")
	return true


func test_deterministic() -> bool:
	var results: Array[String] = []
	for i in 2:
		var g := Goods.new()
		g.amounts[G.IRON] = 300
		var e := _rich()
		var producers := {"gunsmith": [16, 19] as Array[int], "ore_mine": [16] as Array[int],
				"charcoal_burner": [16] as Array[int]}
		for step in 7:
			g.advance(5_400_000 + step * 777, producers, e)
		results.append(str(g.amounts) + str(e.amounts) + str(g.save_data()))
	assert_eq(results[0], results[1], "ten sam przebieg, ten sam wynik")
	return true


func test_save_keeps_goods_and_reads_old_saves() -> bool:
	var g := Goods.new()
	g.amounts[G.ARQUEBUS] = 7
	var back := Goods.new()
	back.load_data(g.save_data())
	assert_eq(back.amounts[G.ARQUEBUS], 7, "hakownice w zapisie")
	var old := Goods.new()
	var amounts: Array = []
	for i in 30:
		amounts.append(5)
	old.load_data({"amounts": amounts, "progress": [], "last_update_ms": 0})
	assert_eq(old.amounts[G.BOLT], 5, "zapis sprzed #620: towary bez zmian")
	assert_eq(old.amounts[G.ARQUEBUS], 0, "zapis sprzed #620: bez hakownic")
	return true


func test_panels_show_usage_and_stock() -> bool:
	assert_eq(BuildPanel.input_usage(K.GUNSMITH), "13 Dr/h, 26 żelazo/h", "Puszkarz zużywa drewno i żelazo")
	assert_true(BuildPanel.describe(K.GUNSMITH, 3).contains("Robi: Hakownica"), "opis: co robi")
	var g := Goods.new()
	g.amounts[G.ARQUEBUS] = 6
	assert_true(RecruitPanel.stock_texts(g).has("6 Hakownica"), "hakownice w zapasie zbrojowni przed Hakownikiem")
	return true


func test_order_needs_tech_and_age_four() -> bool:
	var q := BuildQueue.new()
	var e := _rich()
	var no_a55: Array[String] = TECHS.duplicate()
	no_a55.erase("A55")
	var grid := _grid(16)
	var cell := _free_cell(grid, K.GUNSMITH)
	assert_eq(q.order_build(grid, e, cell, K.GUNSMITH, T0, _research(no_a55)), BuildQueue.Result.NEEDS_TECH, "bez A55 nie")
	var grid3 := _grid(15)
	assert_eq(q.order_build(grid3, e, _free_cell(grid3, K.GUNSMITH), K.GUNSMITH, T0, _research(TECHS)),
			BuildQueue.Result.NEEDS_MANOR, "Dwór w epoce III: nie")
	var before := e.amounts[R.STONE]
	assert_eq(q.order_build(grid, e, cell, K.GUNSMITH, T0, _research(TECHS)), BuildQueue.Result.OK,
			"Dwór w epoce IV i A55: tak")
	assert_eq(q.orders[0].level, 16, "zlecenie od razu na IV.1")
	assert_eq(before - e.amounts[R.STONE], 7440, "koszt IV.1")
	return true


func test_art_each_level_and_state() -> bool:
	var seen := {}
	for level in range(16, 21):
		var img := BuildingArt.make_image(K.GUNSMITH, level, BuildingTypes.State.INTACT)
		assert_true(img.get_used_rect().has_area(), "poziom %d coś rysuje" % level)
		seen[img.get_data()] = true
		var states := {}
		for state in BuildingTypes.State.size():
			states[BuildingArt.make_image(K.GUNSMITH, level, state).get_data()] = true
		assert_eq(states.size(), BuildingTypes.State.size(), "poziom %d: 4 różne stany" % level)
		assert_eq(BuildingTextures.art_level(level, K.GUNSMITH), level, "poziom %d ma własny rysunek w cache" % level)
	assert_eq(seen.size(), 5, "każdy poziom inny")
	for other: int in [K.FORGE, K.ARMORER, K.CROSSBOW_WORKSHOP]:
		assert_true(BuildingArt.make_image(other, 16, BuildingTypes.State.INTACT).get_data()
				!= BuildingArt.make_image(K.GUNSMITH, 16, BuildingTypes.State.INTACT).get_data(),
				"Puszkarz nie wygląda jak %s" % BuildingTypes.NAMES[other])
	var again := BuildingArt.make_image(K.GUNSMITH, 18, BuildingTypes.State.CRACKED)
	assert_eq(again.get_data(), BuildingArt.make_image(K.GUNSMITH, 18, BuildingTypes.State.CRACKED).get_data(),
			"rysunek deterministyczny")
	return true


func test_icon() -> bool:
	assert_eq(PixelIcons.GOODS.size(), GoodsConfig.count(), "ikona na każdy towar")
	for other: int in [G.CROSSBOW, G.SWORD, G.HALBERD, G.IRON]:
		assert_true(PixelIcons.GOODS[G.ARQUEBUS] != PixelIcons.GOODS[other], "hakownica inna niż %s" % GoodsConfig.NAMES[other])
	return true


func test_tech_links() -> bool:
	assert_true(TechLinks.outputs("A55").has(G.ARQUEBUS), "A55: Puszkarz robi hakownice")
	assert_true(TechLinks.inputs("A55").has(G.IRON), "A55: Puszkarz bierze żelazo")
	return true


func test_server_knows_gunsmith_and_goods() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("GUNSMITH = %d" % K.GUNSMITH), "rodzaj")
	assert_true(sql.contains("ARQUEBUS = %d" % G.ARQUEBUS), "towar")
	assert_true(sql.contains("b.kind = %d and b.level between 1 and 15" % K.GUNSMITH), "bez poziomów 1–15")
	assert_true(sql.contains("when b.kind = %d then 16" % K.GUNSMITH), "bilans kosztu i kolejka od 16")
	assert_true(sql.contains("when n.kind = %d then 16" % K.GUNSMITH), "czas budowy od 16")
	assert_true(sql.contains("\"%d\": \"A55\"" % K.GUNSMITH), "Puszkarz wymaga A55 na serwerze")
	assert_true(sql.contains("\"%d\": [120, 80, 30, 0]" % K.GUNSMITH), "koszt bazowy na serwerze")
	assert_true(sql.contains("GOODS_COUNT = 31"), "liczba towarów na serwerze")
	assert_true(sql.contains("OLD_GOODS_COUNTS = 22, 24, 26, 28, 30"), "starsze klienty z 22–30 towarami przechodzą")
	assert_true(sql.contains("v_n constant integer := 31;"), "bilans liczy wszystkie towary")
	assert_true(sql.contains("generate_series(0, 30)"), "zapas i granice wszystkich towarów")
	return true
