extends TestCase
## Sztab (#1086, ADR 0231): budynek 2×2 od poziomu 26, jeden na zamek i bez technologii. Szkoli Dobosza zamiast Kwater i bada
## gałąź Specjalne epoki VI. Dane, stawianie, szkolenie, rysunek, teksty i zgodność z migracją.

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const VI1 := 26
const VI5 := 30
const MIGRATION := "res://supabase/migrations/20270611100000_headquarters.sql"


func _rich() -> Economy:
	var e := Economy.new()
	for res in EconomyConfig.count():
		e.amounts[res] = 100_000_000
		e.capacities[res] = 100_000_000
	return e


func _grid(manor: int) -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place(grid.manor_spot(grid.terrain.size), K.MANOR, manor)
	return grid


func _spot(grid: BuildGrid, d: Vector2i) -> Rect2i:
	var m := grid.buildings[grid.manor_id()]
	return grid.spot_near(m.get_center() as Vector2i + d, K.HEADQUARTERS, 20)


func test_data() -> bool:
	var k := K.HEADQUARTERS
	assert_eq(k, 68, "rodzaj 68, jak na serwerze")
	assert_eq([BuildingTypes.NAMES[k], BuildingTypes.SHORT_NAMES[k]], ["Sztab", "Sztab"], "nazwy")
	assert_true(PixelFont.text_width(BuildingTypes.SHORT_NAMES[k]) <= 60, "napis mieści się na kafelku")
	assert_eq(BuildingTypes.size_of(k), Vector2i(2, 2), "2×2")
	assert_eq(BuildingTypes.category(k), BuildingTypes.Category.MILITARY, "w zakładce Wojsko")
	assert_true(BuildingTypes.one_per_castle(k) and BuildingTypes.has_levels(k), "jeden na zamek, z poziomami")
	assert_true(not BuildingTypes.is_wooden(k), "z kamienia")
	assert_eq([BuildConfig.start_level(k), BuildConfig.required_tech(k)], [VI1, ""], "od VI.1, bez technologii")
	assert_eq(BuildConfig.new_cost(k, VI1), [88950, 83020, 59300, 7116] as Array[int], "koszt VI.1: 59300 procent bazowego")
	assert_eq(BuildConfig.cost(k, VI5), [184500, 172200, 123000, 14760] as Array[int], "koszt VI.5")
	return true


## Każdy poziom mieści się w zamku z jednym Magazynem tego samego poziomu.
func test_cost_fits_one_warehouse() -> bool:
	for level in range(VI1, VI5 + 1):
		var grid := _grid(level)
		var m := grid.buildings[grid.manor_id()]
		grid.place(grid.spot_near(m.get_center() as Vector2i + Vector2i(6, 0), K.WAREHOUSE, 20), K.WAREHOUSE, level)
		var e := Economy.new()
		e.refresh_capacity(grid)
		var cost := BuildConfig.cost(K.HEADQUARTERS, level)
		for res: int in [EconomyConfig.Res.WOOD, EconomyConfig.Res.STONE, EconomyConfig.Res.FOOD]:
			assert_true(cost[res] <= e.capacities[res], "poziom %d, surowiec %d: %d z %d" % [level, res, cost[res], e.capacities[res]])
	return true


func test_placing() -> bool:
	var e := _rich()
	var r := Research.new()
	var early := _grid(25)
	assert_true(BuildQueue.new().order_build(early, e, _spot(early, Vector2i(6, 0)).position, K.HEADQUARTERS, 0, r)
			!= BuildQueue.Result.OK, "w epoce V nie stanie")
	var grid := _grid(VI1)
	var q := BuildQueue.new()
	assert_eq(q.order_build(grid, e, _spot(grid, Vector2i(6, 0)).position, K.HEADQUARTERS, 0, r), BuildQueue.Result.OK, "VI.1: bez badań")
	assert_eq(q.order_build(grid, e, _spot(grid, Vector2i(-8, 0)).position, K.HEADQUARTERS, 0, r),
			BuildQueue.Result.ONE_PER_CASTLE, "drugi odrzucony")
	return true


func test_trains_the_drummer() -> bool:
	assert_eq(RecruitPanel.units_for(K.HEADQUARTERS), [U.DRUMMER, U.POWDER_MINER, U.PONTONEER] as Array[int], "Sztab szkoli Dobosza, Miniera i Pontoniera (#1090)")
	assert_true(not RecruitPanel.units_for(K.BARRACKS).has(U.DRUMMER), "Kwatery już nie")
	assert_true(not RecruitmentConfig.ARMY_PER_LEVEL.has(K.HEADQUARTERS), "bez miejsc w armii")
	assert_true(QueuePanel.RECRUIT_ORDER.has(K.HEADQUARTERS), "grupa w Kolejce")
	assert_true(ArmyPicker.no_free_text(U.DRUMMER).contains("Sztab"), "podpowiedź w Składzie wyprawy")
	return true


## Sztab bada Specjalne od epoki VI, wcześniejsze zostają w Domu zwiadowców.
func test_research_building() -> bool:
	var list: Array = ResearchConfig.BRANCH_BUILDINGS[TechTree.Branch.SPECIAL]
	assert_eq(list.back(), [5, K.HEADQUARTERS], "Sztab od epoki VI")
	for code: String in TechTree.codes():
		if TechTree.branch(code) == TechTree.Branch.SPECIAL and TechTree.age(code) in range(1, 5) and code != "S1":
			assert_eq(ResearchConfig.research_building(code), K.SCOUT_HOUSE, "%s bada Dom zwiadowców" % code)
	return true


func test_art() -> bool:
	var allowed: Array[Color] = []
	for list: Array[Color] in [Palette.ROOF_SLATE, Palette.WARM_LIMESTONE_DARK, Palette.EARTH, Palette.TIMBER, Palette.MASONRY,
			Palette.WINDOW_GLOW, Palette.WOOD]:
		allowed.append_array(list)
	allowed.append(Palette.BUILDING_OUTLINE)
	allowed.append(BuildingArt.age_flag(5))
	var seen: Dictionary[PackedByteArray, bool] = {}
	for lv in range(VI1, VI5 + 1):
		var img := BuildingArt.make_image(K.HEADQUARTERS, lv, BuildingTypes.State.INTACT, 0)
		assert_eq(img.get_size(), Vector2i(16, 16), "rozmiar")
		for y in 16:
			for x in 16:
				var c := img.get_pixel(x, y)
				assert_true(c.a < 1.0 or allowed.has(c), "%d: kolor %s z palety" % [lv, c.to_html()])
		assert_eq(img.get_data(), BuildingArt.make_image(K.HEADQUARTERS, lv, BuildingTypes.State.INTACT, 0).get_data(), "deterministyczny")
		seen[img.get_data()] = true
	assert_eq(seen.size(), 5, "każdy poziom wygląda inaczej")
	var looks: Dictionary[PackedByteArray, bool] = {}
	for state: int in [BuildingTypes.State.INTACT, BuildingTypes.State.CRACKED, BuildingTypes.State.BREACHED, BuildingTypes.State.RUBBLE]:
		looks[BuildingArt.make_image(K.HEADQUARTERS, 28, state, 0).get_data()] = true
	assert_eq(looks.size(), 4, "cztery stany")
	return true


func test_server_knows_the_headquarters() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja istnieje")
	assert_true(sql.contains("\"68\": [150, 140, 100, 12]"), "koszt")
	assert_true(sql.contains("[5, \"A59\", %d]]" % K.HEADQUARTERS), "Dobosza szkoli Sztab")
	assert_true(sql.contains("b.kind in (58, 59, 60, 61, 68) and b.level between 1 and 25"), "niższe poziomy odrzucone")
	assert_true(not sql.contains("(58, 59, 60, 61) then 26"), "każda lista poziomów startowych zna Sztab")
	assert_true(sql.contains("when b.kind = 68 then 1"), "jeden na zamek")
	return true
