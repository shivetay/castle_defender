extends TestCase
## Ochrona zapasów przed łupem PvP (#609, #1086, ADR 0233): G11 Spichlerz chroniony 65%, Magazyn kazamatowy (G16, od VI.1,
## jeden na zamek) 70–78%, najwyższa wygrywa. Dane, stawianie, łup, rysunek, teksty i zgodność z migracją.

const K := BuildingTypes.Kind
const VI1 := 26
const VI5 := 30
const MIGRATION := "res://supabase/migrations/20270613100000_casemate_store.sql"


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
	return grid.spot_near(m.get_center() as Vector2i + d, K.CASEMATE_STORE, 20)


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


func _loot(protection: int) -> Array[int]:
	var r := BattleResult.new()
	r.won = true
	r.percent = 60
	r.compute_player_loot([1000, 1000, 1000, 100], RulerPerks.Perk.NONE, CastleDoctrine.Doctrine.NONE, "", false, protection)
	return r.loot


func test_data() -> bool:
	var k := K.CASEMATE_STORE
	assert_eq(k, 69, "rodzaj 69, jak na serwerze")
	assert_eq(BuildingTypes.size_of(k), Vector2i(2, 2), "2×2")
	assert_eq(BuildingTypes.category(k), BuildingTypes.Category.ECONOMY, "w zakładce Gospodarka")
	assert_true(BuildingTypes.one_per_castle(k) and BuildingTypes.has_levels(k), "jeden na zamek, z poziomami")
	assert_true(not BuildingTypes.is_wooden(k), "z kamienia")
	assert_eq([BuildConfig.start_level(k), BuildConfig.required_tech(k)], [VI1, "G16"], "od VI.1 po G16")
	assert_eq(BuildConfig.new_cost(k, VI1), [71160, 88950, 23720, 3558] as Array[int], "koszt VI.1 (casemate_store_test.sql)")
	assert_eq(BuildConfig.cost(k, VI5), [147600, 184500, 49200, 7380] as Array[int], "koszt VI.5")
	assert_eq([TechTree.age("G11"), TechTree.age("G16")], [3, 5], "epoki IV i VI")
	return true


## Magazyn kazamatowy nie zwiększa pojemności, a każdy jego poziom mieści się w zamku z jednym Magazynem tego poziomu.
func test_cost_fits_one_warehouse() -> bool:
	for level in range(VI1, VI5 + 1):
		var grid := _grid(level)
		var m := grid.buildings[grid.manor_id()]
		grid.place(grid.spot_near(m.get_center() as Vector2i + Vector2i(6, 0), K.WAREHOUSE, 20), K.WAREHOUSE, level)
		var e := Economy.new()
		e.refresh_capacity(grid)
		var before := e.capacities.duplicate()
		var cost := BuildConfig.cost(K.CASEMATE_STORE, level)
		for res: int in [EconomyConfig.Res.WOOD, EconomyConfig.Res.STONE, EconomyConfig.Res.FOOD]:
			assert_true(cost[res] <= e.capacities[res], "poziom %d, surowiec %d: %d z %d" % [level, res, cost[res], e.capacities[res]])
		grid.place(_spot(grid, Vector2i(-8, 0)), K.CASEMATE_STORE, level)
		e.refresh_capacity(grid)
		assert_eq(e.capacities, before, "poziom %d: ta sama pojemność" % level)
	return true


func test_placing() -> bool:
	var e := _rich()
	var ok := _research(["G16"])
	var early := _grid(25)
	assert_true(BuildQueue.new().order_build(early, e, _spot(early, Vector2i(6, 0)).position, K.CASEMATE_STORE, 0, ok)
			!= BuildQueue.Result.OK, "w epoce V nie stanie")
	var grid := _grid(VI1)
	var q := BuildQueue.new()
	assert_true(q.order_build(grid, e, _spot(grid, Vector2i(6, 0)).position, K.CASEMATE_STORE, 0, _research(["G11"]))
			!= BuildQueue.Result.OK, "bez G16 nie stanie")
	assert_eq(q.order_build(grid, e, _spot(grid, Vector2i(6, 0)).position, K.CASEMATE_STORE, 0, ok), BuildQueue.Result.OK, "po G16")
	assert_eq(q.order_build(grid, e, _spot(grid, Vector2i(-8, 0)).position, K.CASEMATE_STORE, 0, ok),
			BuildQueue.Result.ONE_PER_CASTLE, "drugi odrzucony")
	return true


## Liczy się najwyższa ochrona, bez sumowania.
func test_protection() -> bool:
	var none := _research([])
	var granary := _research(["G11"])
	assert_eq(BattleResult.protected_percent(_grid(16), none), 50, "zwykły magazyn")
	assert_eq(BattleResult.protected_percent(_grid(16), null), 50, "bez badań")
	assert_eq(BattleResult.protected_percent(_grid(16), granary), 65, "G11")
	var site := _grid(VI1)
	site.place(_spot(site, Vector2i(6, 0)), K.CASEMATE_STORE, 0)
	assert_eq(BattleResult.protected_percent(site, granary), 65, "plac budowy nie chroni")
	var want: Array[int] = [70, 72, 74, 76, 78]
	for i in want.size():
		var grid := _grid(VI5)
		grid.place(_spot(grid, Vector2i(6, 0)), K.CASEMATE_STORE, VI1 + i)
		assert_eq(BattleResult.protected_percent(grid, granary), want[i], "VI.%d z G11" % (i + 1))
		assert_eq(BattleResult.protected_percent(grid, none), want[i], "VI.%d sam" % (i + 1))
	return true


## Te same liczby ma pgTAP: 1000 surowca i 100 złota przy 60% zniszczeń.
func test_loot() -> bool:
	assert_eq(_loot(50), [60, 60, 60, 6] as Array[int], "50%")
	assert_eq(_loot(65), [42, 42, 42, 4] as Array[int], "G11")
	assert_eq(_loot(70), [36, 36, 36, 3] as Array[int], "VI.1")
	assert_eq(_loot(78), [26, 26, 26, 2] as Array[int], "VI.5")
	assert_eq(_loot(78), _loot(78), "deterministycznie")
	assert_eq(BattleResult.loot_estimate_percent(), 5, "szacunek celu się nie zmienia")
	return true


func test_art() -> bool:
	var allowed: Array[Color] = []
	for list: Array[Color] in [Palette.TURF_FRESH, Palette.TURF_DARK, Palette.WARM_LIMESTONE_DARK, Palette.EARTH, Palette.TIMBER, Palette.WOOD,
			Palette.MASONRY, Palette.BRICK_CURTAIN]:
		allowed.append_array(list)
	allowed.append(Palette.BUILDING_OUTLINE)
	allowed.append(BuildingArt.age_flag(5))
	var seen: Dictionary[PackedByteArray, bool] = {}
	for lv in range(VI1, VI5 + 1):
		var img := BuildingArt.make_image(K.CASEMATE_STORE, lv, BuildingTypes.State.INTACT, 0)
		assert_eq(img.get_size(), Vector2i(16, 16), "rozmiar")
		for y in 16:
			for x in 16:
				var c := img.get_pixel(x, y)
				assert_true(c.a < 1.0 or allowed.has(c), "%d: kolor %s z palety" % [lv, c.to_html()])
		assert_eq(img.get_data(), BuildingArt.make_image(K.CASEMATE_STORE, lv, BuildingTypes.State.INTACT, 0).get_data(), "deterministyczny")
		seen[img.get_data()] = true
	assert_eq(seen.size(), 5, "każdy poziom wygląda inaczej")
	var looks: Dictionary[PackedByteArray, bool] = {}
	for state: int in [BuildingTypes.State.INTACT, BuildingTypes.State.CRACKED, BuildingTypes.State.BREACHED, BuildingTypes.State.RUBBLE]:
		looks[BuildingArt.make_image(K.CASEMATE_STORE, 28, state, 0).get_data()] = true
	assert_eq(looks.size(), 4, "cztery stany")
	return true


func test_server_knows_the_store() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja istnieje")
	assert_true(sql.contains("\"69\": [120, 150, 40, 6]"), "koszt")
	assert_true(sql.contains("b.kind in (58, 59, 60, 61, 68, 69) and b.level between 1 and 25"), "niższe poziomy odrzucone")
	assert_true(not sql.contains("(58, 59, 60, 61, 68) then 26"), "każda lista poziomów startowych zna Magazyn kazamatowy")
	assert_true(sql.contains("when b.kind in (68, 69) then 1"), "jeden na zamek")
	assert_true(sql.contains("@> '[\"G11\"]'::jsonb then %d else %d end" % [BattleResult.GRANARY_PROTECTED_PERCENT,
			BattleResult.PROTECTED_PERCENT]), "ochrona z G11")
	assert_true(sql.contains("max(%d + %d * (least(b.level, 30) - %d))" % [BattleResult.CASEMATE_PROTECTED_PERCENT,
			BattleResult.CASEMATE_PROTECTED_STEP, VI1]), "ochrona z Magazynu kazamatowego")
	assert_true(sql.contains("a.defender_guarded then %d else %d end" % [AdNet.GUARD_PROTECTED_PERCENT,
			BattleResult.PROTECTED_PERCENT]), "ochrona za reklamę")
	assert_true(sql.contains("private.protected_percent(p_castle) >= %d then" % AdNet.GUARD_PROTECTED_PERCENT), "odmowa reklamy")
	assert_true(FileAccess.get_file_as_string("res://supabase/functions/ad_reward/index.ts").contains("protection_better: 409"), "kod w Edge Function")
	return true
