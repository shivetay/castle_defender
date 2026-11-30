extends TestCase
## Jednostki, które da się szkolić (#376, trainable_units): bez technologii, bez budynku, z wyższej
## epoki i „tylko epoka I” po epoce I odpadają. Jednostka zablokowana, którą gracz ma w armii albo
## w szkoleniu, zostaje. Budynek bez dostępnych jednostek nie pokazuje przycisku Szkol.
## Lista Wojsko (visible_units, #503) dokłada na końcu zablokowane jednostki z bieżącej epoki,
## których technologia jest widoczna w drzewku, żeby gracz wiedział, co zbadać i postawić.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


func _grid() -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place_kind(_free_cell(grid, K.MANOR), K.MANOR, 5)
	grid.place_kind(_free_cell(grid, K.BARRACKS), K.BARRACKS, 1)
	return grid


func test_only_available_units_are_listed() -> bool:
	var grid := _grid()
	var rec := Recruitment.new()
	var res := Research.new()
	var list := RecruitPanel.trainable_units(-1, rec, grid, res, 0)
	assert_true(not list.is_empty(), "coś da się szkolić w Koszarach")
	for unit: int in list:
		assert_eq(rec.availability(unit, grid, res, 0), Recruitment.Result.OK,
				"%s na liście tylko, gdy da się szkolić" % UnitTypes.unit_name(unit))
	assert_true(list.has(U.AXE_WARRIOR), "Wojownik z toporem: Koszary bez badań")
	assert_true(not list.has(U.ARCHER), "Łucznik ukryty bez Strzelnicy")
	assert_true(not list.has(U.SHIELDBEARER), "Tarczownik ukryty bez A21 i Domu drużyny")
	for unit in UnitTypes.count():
		if UnitTypes.age(unit) > 0:
			assert_true(not list.has(unit), "%s z wyższej epoki ukryty" % UnitTypes.unit_name(unit))
	return true


func test_unit_appears_after_building_and_tech() -> bool:
	var grid := _grid()
	var rec := Recruitment.new()
	var res := Research.new()
	assert_true(not RecruitPanel.trainable_units(-1, rec, grid, res, 0).has(U.ARCHER), "bez Strzelnicy ukryty")
	grid.place_kind(_free_cell(grid, K.ARCHERY_RANGE), K.ARCHERY_RANGE, 1)
	assert_true(RecruitPanel.trainable_units(-1, rec, grid, res, 0).has(U.ARCHER), "po Strzelnicy widoczny")
	grid.place_kind(_free_cell(grid, K.WARBAND_HOUSE), K.WARBAND_HOUSE, 1)
	assert_true(not RecruitPanel.trainable_units(-1, rec, grid, res, 0).has(U.SHIELDBEARER), "bez A21 ukryty")
	res.done["A21"] = true
	assert_true(RecruitPanel.trainable_units(-1, rec, grid, res, 0).has(U.SHIELDBEARER), "po A21 widoczny")
	return true


func test_order_follows_units_for() -> bool:
	var grid := _grid()
	var rec := Recruitment.new()
	var res := Research.new()
	var list := RecruitPanel.trainable_units(-1, rec, grid, res, 0)
	var expected: Array[int] = []
	for unit: int in RecruitPanel.units_for(-1):
		if list.has(unit):
			expected.append(unit)
	assert_eq(list, expected, "kolejność jak w units_for")
	return true


func test_owned_locked_unit_stays_visible() -> bool:
	var grid := _grid()
	var rec := Recruitment.new()
	var res := Research.new()
	assert_true(RecruitPanel.trainable_units(-1, rec, grid, res, 0).has(U.PEASANT) \
			== (rec.availability(U.PEASANT, grid, res, 0) == Recruitment.Result.OK), "Chłop w epoce I wg dostępności")
	assert_true(not RecruitPanel.trainable_units(-1, rec, grid, res, 1).has(U.PEASANT), "Chłop po epoce I ukryty")
	rec.add_squad(U.PEASANT, 3)
	assert_true(RecruitPanel.trainable_units(-1, rec, grid, res, 1).has(U.PEASANT), "posiadany Chłop zostaje")
	assert_true(not RecruitPanel.trainable_units(-1, rec, grid, res, 0).has(U.ARCHER), "Łucznik ukryty")
	rec.add_squad(U.ARCHER, 1)
	assert_true(RecruitPanel.trainable_units(-1, rec, grid, res, 0).has(U.ARCHER), "posiadany Łucznik zostaje")
	assert_true(not RecruitPanel.trainable_units(K.BARRACKS, rec, grid, res, 0).has(U.ARCHER),
			"w trybie budynku tylko jego jednostki")
	return true


func test_unit_in_training_stays_visible() -> bool:
	var grid := _grid()
	var rec := Recruitment.new()
	var res := Research.new()
	var order := Recruitment.Order.new()
	order.unit = U.ARCHER
	rec.orders.append(order)
	assert_true(RecruitPanel.trainable_units(-1, rec, grid, res, 0).has(U.ARCHER), "Łucznik w szkoleniu zostaje")
	return true


func test_building_card_hides_train_without_units() -> bool:
	var grid := _grid()
	var rec := Recruitment.new()
	var res := Research.new()
	assert_true(RecruitPanel.recruits_now(K.BARRACKS, rec, grid, res, 0), "Koszary: jest kogo szkolić")
	grid.place_kind(_free_cell(grid, K.WARBAND_HOUSE), K.WARBAND_HOUSE, 1)
	assert_true(not RecruitPanel.recruits_now(K.WARBAND_HOUSE, rec, grid, res, 0), "Dom drużyny bez A21: bez Szkol")
	res.done["A21"] = true
	assert_true(RecruitPanel.recruits_now(K.WARBAND_HOUSE, rec, grid, res, 0), "po A21 Szkol wraca")
	assert_true(not RecruitPanel.recruits_now(K.MANOR, rec, grid, res, 0), "Dwór nie szkoli")
	return true


func test_locked_units_of_current_age_are_hinted_at_the_end() -> bool:
	var grid := _grid()
	var rec := Recruitment.new()
	var res := Research.new()
	var list := RecruitPanel.visible_units(-1, rec, grid, res, 0)
	var trainable := RecruitPanel.trainable_units(-1, rec, grid, res, 0)
	assert_eq(list.slice(0, trainable.size()), trainable, "najpierw jednostki do szkolenia")
	assert_true(list.has(U.ARCHER), "Łucznik bez Strzelnicy podpowiedziany")
	assert_true(list.has(U.SHIELDBEARER), "Tarczownik bez A21 podpowiedziany")
	for unit: int in list.slice(trainable.size()):
		var why := rec.availability(unit, grid, res, 0)
		assert_true(why == Recruitment.Result.NEEDS_TECH or why == Recruitment.Result.NO_BUILDING,
				"%s: zablokowany technologią albo budynkiem" % UnitTypes.unit_name(unit))
	for unit in UnitTypes.count():
		if UnitTypes.age(unit) > 0:
			assert_true(not list.has(unit), "%s z wyższej epoki nadal ukryty" % UnitTypes.unit_name(unit))
	assert_true(not RecruitPanel.visible_units(-1, rec, grid, res, 1).has(U.PEASANT), "Chłop po epoce I ukryty")
	assert_true(not RecruitPanel.visible_units(K.BARRACKS, rec, grid, res, 0).has(U.ARCHER),
			"w trybie budynku tylko jego jednostki")
	return true


func test_hidden_tech_hides_locked_unit() -> bool:
	var grid := _grid()
	var rec := Recruitment.new()
	var res := Research.new()
	# Kopijnik (A22, epoka II): w epoce II widoczny dopiero, gdy A22 widać w drzewku
	var a22_visible := res.is_visible("A22", 1)
	assert_eq(RecruitPanel.visible_units(-1, rec, grid, res, 1).has(U.LANCER), a22_visible, "Kopijnik zgodnie z A22")
	assert_true(not RecruitPanel.visible_units(-1, rec, grid, null, 0).has(U.SHIELDBEARER), "bez badań nic z technologią")
	return true


func test_selecting_locked_unit_disables_train() -> bool:
	var grid := _grid()
	var rec := Recruitment.new()
	var res := Research.new()
	assert_eq(RecruitPanel.state_text(rec, U.SHIELDBEARER, grid, res, 0), "zbadaj A21", "pierwszy brak: badanie")
	assert_eq(RecruitPanel.state_text(rec, U.ARCHER, grid, res, 0), "brak: Strzelnica", "potem budynek")
	return true
