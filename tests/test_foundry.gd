extends TestCase
## Odlewnia dział (#960, G13 Wielki piec, ADR 0130): budynek epoki V, jeden na zamek, od poziomu 21. Gotowa Odlewnia
## podwaja wyjście Kopalni rudy: każdy cykl daje 2 żelaza zamiast 1 przy tych samych wejściach (2 kamienie i węgiel
## drzewny), na każdym poziomie Odlewni. Serwer liczy żelazo tak samo (migracja `*_foundry.sql`).

const K := BuildingTypes.Kind
const R := EconomyConfig.Res
const G := GoodsConfig.Good
const HOUR := 3600 * 1000
const T0 := 1_000_000
const MIGRATION := "res://supabase/migrations/20270111100000_foundry.sql"
const V1 := 21


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


func _rich() -> Economy:
	var e := Economy.new()
	for res in EconomyConfig.count():
		e.amounts[res] = 10_000_000
		e.capacities[res] = 10_000_000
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


## Kopalnia rudy V.1 z pełnymi wejściami przez godzinę; `foundry` dokłada gotową Odlewnię do wytwórców.
func _iron_after_hour(foundry: bool) -> int:
	var g := Goods.new()
	g.amounts[G.CHARCOAL] = 500
	var producers := {"ore_mine": [V1] as Array[int]}
	if foundry:
		producers[GoodsConfig.FOUNDRY_KEY] = [V1] as Array[int]
	g.advance(HOUR, producers, _rich())
	return g.amounts[G.IRON]


func test_building() -> bool:
	assert_eq(BuildingTypes.NAMES[K.FOUNDRY], "Odlewnia dział", "nazwa")
	assert_eq(BuildingTypes.SHORT_NAMES[K.FOUNDRY], "Odlewnia", "napis na kafelku")
	assert_eq(K.FOUNDRY, K.TROPHY + 1, "na końcu rodzajów (stare zapisy bez zmian)")
	assert_eq(K.FOUNDRY, 51, "rodzaj 51, jak na serwerze")
	assert_eq(BuildingTypes.size_of(K.FOUNDRY), Vector2i(3, 2), "3×2")
	assert_eq(BuildingTypes.category(K.FOUNDRY), BuildingTypes.Category.PRODUCERS, "w Wytwórcach")
	assert_eq(BuildingTypes.BUILD_BAR.find(K.FOUNDRY), BuildingTypes.BUILD_BAR.find(K.POWDER_HOUSE) + 1,
			"na pasku budowy za Prochownią")
	assert_eq(BuildConfig.start_level(K.FOUNDRY), Ages.total_level(4, 1), "od poziomu 1 epoki V")
	assert_true(BuildingTypes.has_levels(K.FOUNDRY), "ulepsza się")
	assert_true(BuildingTypes.one_per_castle(K.FOUNDRY), "jedna na zamek")
	assert_eq(BuildConfig.required_tech(K.FOUNDRY), "G13", "Odlewnia po G13")
	assert_eq(BuildConfig.BASE_COST[K.FOUNDRY], BuildConfig.BASE_COST[K.POWDER_HOUSE], "koszt bazowy jak Prochownia")
	assert_eq(BuildConfig.cost(K.FOUNDRY, V1), [28560, 19040, 7140, 0] as Array[int], "koszt V.1, bez złota")
	assert_eq(BuildConfig.BASE_TIME_S[K.FOUNDRY], BuildConfig.BASE_TIME_S[K.POWDER_HOUSE], "czas jak Prochownia")
	assert_true(not BuildingTypes.is_wooden_at(K.FOUNDRY, V1), "murowana")
	assert_true(not GoodsConfig.PRODUCER_KINDS.has(K.FOUNDRY), "bez przepisów (działa poza #960)")
	assert_eq(BuildPanel.DESCRIPTIONS[K.FOUNDRY], "Od epoki V; podwaja żelazo z Kopalni rudy", "opis w panelu budowy")
	assert_true(PixelFont.text_width(BuildingTypes.SHORT_NAMES[K.FOUNDRY]) <= 60, "napis mieści się na kafelku")
	return true


## G13 Wielki piec: efekt bez „wkrótce”.
func test_tech_g13() -> bool:
	assert_eq(TechTree.requires("G13"), ["G10", "G23"] as Array[String], "wymaga G10 i G23")
	assert_eq(TechTree.age("G13"), 4, "epoka V")
	assert_true(not TechTree.effect("G13").contains("wkrótce"), "efekt działa")
	return true


## Koszt każdego poziomu mieści się w zamku z jednym Magazynem tego poziomu (ADR 0022).
func test_cost_fits_warehouse() -> bool:
	for level in range(BuildConfig.start_level(K.FOUNDRY), Ages.MAX_TOTAL_LEVEL + 1):
		var room: int = EconomyConfig.CAPACITY[R.WOOD] + EconomyConfig.WAREHOUSE_CAPACITY[level - 1]
		for amount: int in BuildConfig.cost(K.FOUNDRY, level):
			assert_true(amount <= room, "poziom %d mieści się" % level)
	return true


## Gotowa Odlewnia trafia do wytwórców pod FOUNDRY_KEY; plac budowy nie.
func test_producers_see_foundry() -> bool:
	var grid := _grid(V1)
	var mine := grid.place(grid.spot_near(grid.terrain.center(), K.ORE_MINE, grid.terrain.size), K.ORE_MINE, V1)
	assert_true(mine != 0, "Kopalnia stoi")
	var site := grid.place(grid.placement_for(_free_cell(grid, K.FOUNDRY), K.FOUNDRY), K.FOUNDRY, 0)
	assert_true(site != 0, "plac Odlewni stoi")
	assert_true(not Goods.producers(grid).has(GoodsConfig.FOUNDRY_KEY), "plac budowy nie podwaja")
	grid.levels[site] = V1
	assert_eq(Goods.producers(grid)[GoodsConfig.FOUNDRY_KEY], [V1] as Array[int], "gotowa Odlewnia")
	return true


## Każdy cykl Kopalni daje 2 żelaza przy tych samych wejściach; poziom Odlewni nie zmienia mnożnika.
func test_foundry_doubles_iron() -> bool:
	var cph := GoodsConfig.cycles_per_hour(_ore_recipe(), V1)
	assert_eq(_iron_after_hour(false), cph, "bez Odlewni 1 żelazo na cykl")
	assert_eq(_iron_after_hour(true), 2 * cph, "z Odlewnią 2 żelaza na cykl")
	for level in range(V1, Ages.MAX_TOTAL_LEVEL + 1):
		assert_eq(GoodsConfig.output_factor(_ore_recipe(), {GoodsConfig.FOUNDRY_KEY: [level] as Array[int]}), 2,
				"×2 na poziomie %d" % level)
	var g := Goods.new()
	g.amounts[G.CHARCOAL] = 500
	var e := _rich()
	g.advance(HOUR, {"ore_mine": [V1] as Array[int], GoodsConfig.FOUNDRY_KEY: [V1] as Array[int]}, e)
	assert_eq(g.amounts[G.CHARCOAL], 500 - cph, "węgiel jak bez Odlewni: 1 na cykl")
	assert_eq(e.amounts[R.STONE], 10_000_000 - 2 * cph, "kamień jak bez Odlewni: 2 na cykl")
	return true


## Inne przepisy Odlewnia zostawia bez zmian.
func test_foundry_only_ore_mine() -> bool:
	var with_foundry := {GoodsConfig.FOUNDRY_KEY: [V1] as Array[int]}
	for i in GoodsConfig.RECIPES.size():
		var expected := 2 if GoodsConfig.RECIPES[i][0] == "ore_mine" else 1
		assert_eq(GoodsConfig.output_factor(i, with_foundry), expected, "przepis %d" % i)
		assert_eq(GoodsConfig.output_factor(i, {}), 1, "bez Odlewni przepis %d bez zmian" % i)
	return true


## Pełna zbrojownia zatrzymuje Kopalnię także przy ×2 (cykl rusza, dopóki choć 1 żelazo się mieści).
func test_foundry_respects_armory() -> bool:
	var g := Goods.new()
	g.amounts[G.CHARCOAL] = 500
	g.amounts[G.IRON] = GoodsConfig.ARMORY_CAPACITY - 3
	g.advance(HOUR, {"ore_mine": [V1] as Array[int], GoodsConfig.FOUNDRY_KEY: [V1] as Array[int]}, _rich())
	assert_eq(g.amounts[G.IRON], GoodsConfig.ARMORY_CAPACITY, "żelazo do pojemności, nie ponad")
	assert_eq(g.amounts[G.CHARCOAL], 498, "dwa cykle: 2 + 2 żelaza, nadmiar przepada")
	return true


func test_deterministic() -> bool:
	var results: Array[String] = []
	for i in 2:
		var g := Goods.new()
		var e := _rich()
		var producers := {"charcoal_burner": [V1] as Array[int], "ore_mine": [V1, 23] as Array[int],
				"forge": [V1] as Array[int], GoodsConfig.FOUNDRY_KEY: [V1] as Array[int]}
		for step in 7:
			g.advance(5_400_000 + step * 777, producers, e)
		assert_true(g.amounts[G.IRON] + g.amounts[G.SWORD] > 0, "żelazo z łańcucha")
		results.append(str(g.amounts) + str(e.amounts) + str(g.save_data()))
	assert_eq(results[0], results[1], "ten sam przebieg, ten sam wynik")
	return true


## Statystyki pokazują ×2 żelaza.
func test_stats_rates() -> bool:
	var grid := _grid(V1)
	grid.place(grid.spot_near(grid.terrain.center(), K.ORE_MINE, grid.terrain.size), K.ORE_MINE, V1)
	var before := StatsPanel.goods_rates(grid)[G.IRON]
	assert_true(grid.place(grid.placement_for(_free_cell(grid, K.FOUNDRY), K.FOUNDRY), K.FOUNDRY, V1) != 0, "Odlewnia stoi")
	assert_eq(StatsPanel.goods_rates(grid)[G.IRON], 2 * before, "statystyki: ×2 żelaza")
	return true


func test_order_needs_tech_age_five_and_one_per_castle() -> bool:
	var q := BuildQueue.new()
	var e := _rich()
	var techs: Array[String] = ["G10", "G23", "G13"]
	var grid4 := _grid(20)
	assert_eq(q.order_build(grid4, e, _free_cell(grid4, K.FOUNDRY), K.FOUNDRY, T0, _research(techs)),
			BuildQueue.Result.NEEDS_MANOR, "Dwór w epoce IV: nie")
	var grid := _grid(V1)
	var cell := _free_cell(grid, K.FOUNDRY)
	assert_eq(q.order_build(grid, e, cell, K.FOUNDRY, T0, _research(["G10", "G23"] as Array[String])),
			BuildQueue.Result.NEEDS_TECH, "bez G13 nie")
	var before := e.amounts[R.WOOD]
	assert_eq(q.order_build(grid, e, cell, K.FOUNDRY, T0, _research(techs)), BuildQueue.Result.OK, "epoka V i G13: tak")
	assert_eq(q.orders[0].level, V1, "zlecenie od razu na V.1")
	assert_eq(before - e.amounts[R.WOOD], 28560, "koszt V.1")
	assert_eq(q.order_build(grid, e, _free_cell(grid, K.FOUNDRY), K.FOUNDRY, T0, _research(techs)),
			BuildQueue.Result.ONE_PER_CASTLE, "druga Odlewnia: nie")
	return true


func test_art_each_level_and_state() -> bool:
	var seen := {}
	for level in range(V1, AgeVBuildingArt.LAST_LEVEL + 1):
		var img := BuildingArt.make_image(K.FOUNDRY, level, BuildingTypes.State.INTACT)
		assert_eq(img.get_size(), Vector2i(3, 2) * BuildingArt.CELL, "3×2 kratki")
		assert_true(img.get_used_rect().has_area(), "poziom %d coś rysuje" % level)
		seen[img.get_data()] = true
		var states := {}
		for state in BuildingTypes.State.size():
			states[BuildingArt.make_image(K.FOUNDRY, level, state).get_data()] = true
		assert_eq(states.size(), BuildingTypes.State.size(), "poziom %d: 4 różne stany" % level)
		assert_eq(BuildingTextures.art_level(level, K.FOUNDRY), level, "poziom %d: własny rysunek" % level)
	assert_eq(seen.size(), Ages.LEVELS_PER_AGE, "5 różnych poziomów V.1–V.5")
	var again := BuildingArt.make_image(K.FOUNDRY, 23, BuildingTypes.State.CRACKED)
	assert_eq(again.get_data(), BuildingArt.make_image(K.FOUNDRY, 23, BuildingTypes.State.CRACKED).get_data(),
			"rysunek deterministyczny")
	return true


func test_wiki_and_info() -> bool:
	var foundry := "\n".join(WikiText.building_body(K.FOUNDRY))
	assert_true(foundry.contains(Lang.t(WikiText.FOUNDRY_IRON_TEXT)), "wiki Odlewni: reguła ×2")
	var mine := "\n".join(WikiText.building_body(K.ORE_MINE))
	assert_true(mine.contains(Lang.t(WikiText.FOUNDRY_IRON_TEXT)), "wiki Kopalni: reguła ×2")
	return true


func test_server_knows_foundry() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("FOUNDRY = %d" % K.FOUNDRY), "rodzaj")
	assert_true(sql.contains("ORE_MINE = %d" % K.ORE_MINE), "Kopalnia rudy")
	assert_true(sql.contains("\"%d\": [120, 80, 30, 0]" % K.FOUNDRY), "koszt bazowy na serwerze")
	assert_true(sql.contains("\"%d\": \"G13\"" % K.FOUNDRY), "Odlewnia wymaga G13 na serwerze")
	assert_true(sql.contains("b.kind = %d and b.level between 1 and 20" % K.FOUNDRY), "bez poziomów 1–20")
	assert_true(sql.contains("when b.kind = %d then 21" % K.FOUNDRY), "bilans kosztu od 21")
	assert_true(sql.contains("when n.kind = %d then 21" % K.FOUNDRY), "czas budowy od 21")
	assert_true(sql.contains("where b.kind = %d) > 1" % K.FOUNDRY), "jedna na zamek")
	assert_true(sql.contains("FOUNDRY_IRON_FACTOR = %d" % GoodsConfig.FOUNDRY_IRON_FACTOR), "mnożnik żelaza")
	assert_true(not sql.contains("to anon") and not sql.contains("to authenticated;") and not sql.contains("to public"),
			"bez uprawnień dla klienta")
	return true


## Indeks przepisu Kopalni rudy.
func _ore_recipe() -> int:
	for i in GoodsConfig.RECIPES.size():
		if GoodsConfig.RECIPES[i][0] == "ore_mine":
			return i
	return -1
