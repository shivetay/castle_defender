extends TestCase
## Powroźnik (#819, ADR 0101): pierwszy wytwórca epoki II, po G29 Powroźnictwo (wymaga G20 Uprawa lnu). Robi linę
## z 3 lnu; bez lnu stoi. Lina leży w zbrojowni, a zużywają ją Taran (1) i Perriera (2). Budynek stawia się od razu
## na poziomie 1 epoki II (narastająco 6). Serwer zna te same liczby (migracja `*_ropemaker.sql`).

const K := BuildingTypes.Kind
const R := EconomyConfig.Res
const G := GoodsConfig.Good
const U := UnitTypes.Unit
const HOUR := 3600 * 1000
const T0 := 1_000_000
const MIGRATION := "res://supabase/migrations/20261210100000_ropemaker.sql"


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


## Indeks jedynego przepisu Powroźnika (−1, gdy nie ma).
func _recipe() -> int:
	for i in GoodsConfig.RECIPES.size():
		if GoodsConfig.RECIPES[i][0] == "ropemaker":
			return i
	return -1


func test_building() -> bool:
	assert_eq(BuildingTypes.NAMES[K.ROPEMAKER], "Powroźnik", "nazwa")
	assert_eq(BuildingTypes.SHORT_NAMES[K.ROPEMAKER], "Powroźnik", "napis na kafelku")
	assert_eq(K.ROPEMAKER, K.STAKES + 1, "na końcu rodzajów (stare zapisy bez zmian)")
	assert_eq(K.ROPEMAKER, 49, "rodzaj 49, jak na serwerze")
	assert_eq(BuildingTypes.size_of(K.ROPEMAKER), Vector2i(2, 2), "2×2")
	assert_eq(BuildingTypes.category(K.ROPEMAKER), BuildingTypes.Category.PRODUCERS, "w Wytwórcach")
	assert_eq(BuildingTypes.BUILD_BAR.find(K.ROPEMAKER), BuildingTypes.BUILD_BAR.find(K.BOWSTRING) + 1,
			"na pasku budowy za Cięciwiarzem")
	assert_eq(BuildConfig.start_level(K.ROPEMAKER), Ages.total_level(1, 1), "od poziomu 1 epoki II")
	assert_true(BuildingTypes.has_levels(K.ROPEMAKER), "ulepsza się")
	assert_eq(BuildConfig.required_tech(K.ROPEMAKER), "G29", "Powroźnik po G29")
	assert_eq(BuildConfig.BASE_COST[K.ROPEMAKER], [80, 0, 20, 0], "koszt bazowy jak Cięciwiarz")
	assert_eq(BuildConfig.cost(K.ROPEMAKER, 6), [680, 0, 170, 0] as Array[int], "koszt II.1")
	assert_eq(BuildConfig.BASE_TIME_S[K.ROPEMAKER], BuildConfig.BASE_TIME_S[K.BOWSTRING], "czas jak Cięciwiarz")
	assert_eq(BuildConfig.time_ms(K.ROPEMAKER, 6), BuildConfig.time_ms(K.BOWSTRING, 6), "czas II.1 jak Cięciwiarz")
	assert_true(BuildingTypes.is_wooden_at(K.ROPEMAKER, 6), "drewniana szopa")
	assert_true(not BuildingTypes.needs_water(K.ROPEMAKER), "bez wymagań terenu")
	assert_eq(BuildPanel.DESCRIPTIONS[K.ROPEMAKER], "Od epoki II; lina z lnu dla Taranu i Perriery",
			"opis w panelu budowy")
	assert_true(PixelFont.text_width(BuildingTypes.SHORT_NAMES[K.ROPEMAKER]) <= 60, "napis mieści się na kafelku")
	return true


## G29 Powroźnictwo: Gospodarka, epoka II, wymaga G20, zwykły koszt; bez G20 nie da się jej badać.
func test_tech_g29() -> bool:
	assert_true(TechTree.has("G29"), "G29 w drzewku")
	assert_eq(TechTree.tech_name("G29"), "Powroźnictwo", "nazwa")
	assert_eq(TechTree.branch("G29"), TechTree.Branch.ECONOMY, "Gospodarka")
	assert_eq(TechTree.age("G29"), 1, "epoka II")
	assert_eq(TechTree.requires("G29"), ["G20"] as Array[String], "wymaga G20")
	assert_true(not TechTree.is_key("G29") and not TechTree.is_doctrine("G29"), "zwykła technologia")
	assert_eq(_research(["G2"] as Array[String]).check("G29", 1), Research.Result.MISSING_REQUIREMENTS, "bez G20 nie")
	assert_eq(_research(["G20"] as Array[String]).check("G29", 0), Research.Result.WRONG_AGE, "w epoce I nie")
	assert_eq(_research(["G20"] as Array[String]).check("G29", 1), Research.Result.OK, "w epoce II z G20")
	return true


## Koszt każdego poziomu mieści się w zamku z jednym Magazynem tego poziomu (ADR 0022).
func test_cost_fits_warehouse() -> bool:
	for level in range(BuildConfig.start_level(K.ROPEMAKER), Ages.MAX_TOTAL_LEVEL + 1):
		var room: int = EconomyConfig.CAPACITY[R.WOOD] + EconomyConfig.WAREHOUSE_CAPACITY[level - 1]
		for amount: int in BuildConfig.cost(K.ROPEMAKER, level):
			assert_true(amount <= room, "poziom %d mieści się" % level)
	return true


func test_goods() -> bool:
	assert_eq(G.ROPE, 37, "lina za puklerzem żelaznym (kolejne towary dochodzą na końcu)")
	assert_true(GoodsConfig.count() >= 38, "co najmniej 38 towarów (od #962 kirys i partyzana)")
	assert_eq(GoodsConfig.NAMES[G.ROPE], "Lina", "nazwa")
	assert_eq(GoodsConfig.capacity(G.ROPE), GoodsConfig.ARMORY_CAPACITY, "limit jak inne towary")
	assert_eq(GoodsConfig.producer_name(G.ROPE), "Powroźnik", "lina od Powroźnika")
	assert_eq(GoodsConfig.PRODUCER_KINDS[K.ROPEMAKER], "ropemaker", "Powroźnik to wytwórca")
	assert_true(GoodsConfig.PRODUCERS.find("flax_field") < GoodsConfig.PRODUCERS.find("ropemaker"),
			"Pole lnu przed Powroźnikiem")
	return true


## Przepis za puklerzem żelaznym (ułamki cykli w zapisie są indeksowane pozycją): 3 lnu, bez surowców i złota.
func test_recipe() -> bool:
	var i := _recipe()
	assert_eq(i, 36, "za puklerzem żelaznym")
	assert_eq(GoodsConfig.RECIPES[i], ["ropemaker", 1, 2, {}, {G.FLAX: 3}, {G.ROPE: 1}, {}], "lina")
	var rates: Array[int] = []
	for level in range(6, 11):
		rates.append(GoodsConfig.cycles_per_hour(i, level))
	assert_eq(rates, [8, 10, 11, 13, 15] as Array[int], "liny na godzinę na II.1–II.5")
	return true


func test_no_flax_stops_ropemaker() -> bool:
	var g := Goods.new()
	var e := _rich()
	g.advance(HOUR, {"ropemaker": [6] as Array[int]}, e)
	assert_eq(g.amounts[G.ROPE], 0, "bez lnu nie ma liny")
	g.amounts[G.FLAX] = 10
	g.advance(HOUR, {"ropemaker": [6] as Array[int]}, e)
	assert_eq(g.amounts[G.ROPE], 3, "10 lnu starczy na 3 liny")
	assert_eq(g.amounts[G.FLAX], 1, "3 lnu na linę")
	for res in EconomyConfig.count():
		assert_eq(e.amounts[res], 100000, "surowce i złoto nietknięte (ADR 0033)")
	return true


## Pole lnu i Powroźnik razem: lina rośnie z lnu z pola, a ten sam przebieg daje ten sam wynik.
func test_flax_field_feeds_ropemaker_deterministic() -> bool:
	var results: Array[String] = []
	for i in 2:
		var g := Goods.new()
		var e := _rich()
		var producers := {"flax_field": [6] as Array[int], "ropemaker": [6, 8] as Array[int]}
		for step in 7:
			g.advance(5_400_000 + step * 777, producers, e)
		assert_true(g.amounts[G.ROPE] > 0, "lina z lnu z pola")
		results.append(str(g.amounts) + str(e.amounts) + str(g.save_data()))
	assert_eq(results[0], results[1], "ten sam przebieg, ten sam wynik")
	return true


func test_save_keeps_rope_and_reads_old_saves() -> bool:
	var g := Goods.new()
	g.amounts[G.ROPE] = 7
	var back := Goods.new()
	back.load_data(g.save_data())
	assert_eq(back.amounts[G.ROPE], 7, "lina w zapisie")
	var old := Goods.new()
	var amounts: Array = []
	for i in 37:
		amounts.append(5)
	old.load_data({"amounts": amounts, "progress": [], "last_update_ms": 0})
	assert_eq(old.amounts[G.IRON_BUCKLER], 5, "zapis sprzed #819: towary bez zmian")
	assert_eq(old.amounts[G.ROPE], 0, "zapis sprzed #819: bez liny")
	return true


## Taran płaci 1 linę obok 2 mokrych skór, Perriera 2 liny; Drabiniarz bez zmian.
func test_ram_and_perrier_need_rope() -> bool:
	assert_eq(UnitTypes.goods_cost(U.RAM), {G.WET_HIDE: 2, G.ROPE: 1}, "Taran: 2 mokre skóry i lina")
	assert_eq(UnitTypes.goods_cost(U.PERRIER), {G.ROPE: 2}, "Perriera: 2 liny")
	assert_eq(UnitTypes.goods_cost(U.LADDERMAN), {}, "Drabiniarz bez liny")
	assert_true(RecruitPanel.unit_goods().has(G.ROPE), "lina w zapasie zbrojowni (towar jednostek)")
	return true


func test_panels() -> bool:
	assert_true(BuildPanel.describe(K.ROPEMAKER, 1).contains("Robi: Lina"), "opis: co robi")
	var g := Goods.new()
	g.amounts[G.ROPE] = 6
	assert_true(RecruitPanel.stock_texts(g).has("6 Lina"), "lina w zapasie zbrojowni")
	return true


func test_order_needs_tech_and_age_two() -> bool:
	var q := BuildQueue.new()
	var e := _rich()
	var grid1 := _grid(5)
	assert_eq(q.order_build(grid1, e, _free_cell(grid1, K.ROPEMAKER), K.ROPEMAKER, T0, _research(["G20", "G29"])),
			BuildQueue.Result.NEEDS_MANOR, "Dwór w epoce I: nie")
	var grid := _grid(6)
	var cell := _free_cell(grid, K.ROPEMAKER)
	assert_eq(q.order_build(grid, e, cell, K.ROPEMAKER, T0, _research(["G20"])), BuildQueue.Result.NEEDS_TECH,
			"bez G29 nie")
	var before := e.amounts[R.WOOD]
	assert_eq(q.order_build(grid, e, cell, K.ROPEMAKER, T0, _research(["G20", "G29"])), BuildQueue.Result.OK,
			"Dwór w epoce II i G29: tak")
	assert_eq(q.orders[0].level, 6, "zlecenie od razu na II.1")
	assert_eq(before - e.amounts[R.WOOD], 680, "koszt II.1")
	return true


func test_art_each_level_and_state() -> bool:
	var seen := {}
	for level in range(6, 11):
		var img := BuildingArt.make_image(K.ROPEMAKER, level, BuildingTypes.State.INTACT)
		assert_true(img.get_used_rect().has_area(), "poziom %d coś rysuje" % level)
		seen[img.get_data()] = true
		var states := {}
		for state in BuildingTypes.State.size():
			states[BuildingArt.make_image(K.ROPEMAKER, level, state).get_data()] = true
		assert_eq(states.size(), BuildingTypes.State.size(), "poziom %d: 4 różne stany" % level)
		assert_eq(BuildingTextures.art_level(level, K.ROPEMAKER), 6, "poziom %d: jeden rysunek na epokę II" % level)
	assert_eq(seen.size(), 1, "jak inni wytwórcy: układ poziomu 5 w materiałach epoki II")
	for other: int in [K.BOWSTRING, K.POLEARM, K.FLAX_FIELD]:
		assert_true(BuildingArt.make_image(other, 6, BuildingTypes.State.INTACT).get_data()
				!= BuildingArt.make_image(K.ROPEMAKER, 6, BuildingTypes.State.INTACT).get_data(),
				"Powroźnik nie wygląda jak %s" % BuildingTypes.NAMES[other])
	var again := BuildingArt.make_image(K.ROPEMAKER, 8, BuildingTypes.State.CRACKED)
	assert_eq(again.get_data(), BuildingArt.make_image(K.ROPEMAKER, 8, BuildingTypes.State.CRACKED).get_data(),
			"rysunek deterministyczny")
	return true


func test_icon_and_tech_links() -> bool:
	assert_eq(PixelIcons.GOODS.size(), GoodsConfig.count(), "ikona na każdy towar")
	for row: String in PixelIcons.GOODS[G.ROPE]:
		assert_eq(row.length(), PixelIcons.SIZE, "ikona 5×5")
		for ch in row:
			assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "kolor z legendy (palety)")
	for other: int in [G.FLAX, G.BOWSTRING, G.HARNESS]:
		assert_true(PixelIcons.GOODS[G.ROPE] != PixelIcons.GOODS[other], "lina inna niż %s" % GoodsConfig.NAMES[other])
	assert_true(TechLinks.outputs("G29").has(G.ROPE), "G29: Powroźnik robi linę")
	assert_true(TechLinks.inputs("G29").has(G.FLAX), "G29: Powroźnik bierze len")
	return true


func test_server_knows_ropemaker_and_rope() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("ROPEMAKER = %d" % K.ROPEMAKER), "rodzaj")
	assert_true(sql.contains("\"%d\": [80, 0, 20, 0]" % K.ROPEMAKER), "koszt bazowy na serwerze")
	assert_true(sql.contains("\"%d\": \"G29\"" % K.ROPEMAKER), "Powroźnik wymaga G29 na serwerze")
	assert_true(sql.contains("\"G29\": [1, [\"G20\"]]"), "G29 w drzewku serwera: epoka II, wymaga G20")
	assert_true(sql.contains("b.kind in (%d, %d, %d) and b.level between 1 and 5" % [K.MILL, K.STAKES, K.ROPEMAKER]),
			"bez poziomów 1–5")
	assert_true(sql.contains("case when b.kind in (%d, %d, %d) then 6" % [K.MILL, K.STAKES, K.ROPEMAKER]),
			"bilans kosztu od 6")
	assert_true(sql.contains("case when n.kind in (%d, %d, %d) then 6" % [K.MILL, K.STAKES, K.ROPEMAKER]),
			"czas budowy od 6")
	# 38 towarów w tej migracji; późniejsze migracje podnoszą tę liczbę, aktualną sprawdza test najnowszego towaru
	assert_true(sql.contains("GOODS_COUNT = 38"), "liczba towarów na serwerze")
	assert_true(sql.contains("OLD_GOODS_COUNTS = 22, 24, 26, 28, 30, 31, 35, 36, 37"), "starsze klienty z 22–37 towarami")
	assert_true(sql.contains("v_n constant integer := 38;"), "bilans liczy wszystkie towary")
	assert_true(sql.contains("{\"9\": 2, \"37\": 1}"), "Taran z liną na serwerze")
	assert_true(sql.contains("{\"37\": 2}"), "Perriera z liną na serwerze")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	return true
