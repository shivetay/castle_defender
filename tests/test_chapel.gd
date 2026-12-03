extends TestCase
## Kapliczka i Kaplica (#391, ADR 0059): kratka 1×1 epoki I po U1 Wiec grodowy, od poziomu 6 (po U3 Wiara)
## murowana Kaplica. Załoga dostaje na start bitwy +1 morale za poziom (najwyżej +10), a U3 osobno +10.
## Liczy się jedna, na najwyższym poziomie. Rysunek: 10 poziomów i 4 stany z palet. Serwer zna te same liczby
## (migracja `*_chapel.sql`).

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const R := EconomyConfig.Res
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)
const T0 := 1_000_000
const MIGRATION := "res://supabase/migrations/20261202180000_chapel.sql"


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


## Zamek z Dworem na poziomie `manor_level` i donżonem.
func _castle(manor_level: int = 5) -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	grid.place(grid.manor_spot(64), K.MANOR, manor_level)
	grid.place(grid.keep_spot(64), K.KEEP, 1 if manor_level <= 5 else 6)
	return grid


## Stawia Kapliczkę na poziomie `level` na wolnej kratce przy Dworze; zwraca jej id.
func _chapel(grid: BuildGrid, level: int) -> int:
	var spot := grid.spot_near(DefensePlan.keep_center(grid), K.CHAPEL, 20)
	return grid.place(spot, K.CHAPEL, level)


func _defender_morale(grid: BuildGrid, research: Research) -> int:
	var b := Battle.for_castle_squads(grid, [[U.AXE_WARRIOR, 2]], [[U.SHIELDBEARER, 2]], SPAWN, 7, research)
	return b.squad_morale(SIDE.DEFENDER, 1)


func test_building() -> bool:
	assert_eq(BuildingTypes.size_of(K.CHAPEL), Vector2i(1, 1), "kratka 1×1")
	assert_eq(BuildingTypes.name_of(K.CHAPEL, null, 5), "Kapliczka", "epoka I: Kapliczka")
	assert_eq(BuildingTypes.name_of(K.CHAPEL, null, 6), "Kaplica", "od II.1: Kaplica")
	assert_eq(BuildingTypes.short_name_of(K.CHAPEL, 10), "Kaplica", "krótka nazwa w epoce II")
	assert_eq(BuildingTypes.category(K.CHAPEL), BuildingTypes.Category.MILITARY, "w zakładce Wojsko")
	assert_true(BuildingTypes.BUILD_BAR.has(K.CHAPEL), "na pasku budowy")
	assert_true(BuildingTypes.is_wooden_at(K.CHAPEL, 5), "Kapliczka z drewna")
	assert_true(not BuildingTypes.is_wooden_at(K.CHAPEL, 6), "Kaplica murowana")
	assert_eq(BuildConfig.required_tech(K.CHAPEL), "U1", "stawia się po U1")
	assert_eq(BuildConfig.start_level(K.CHAPEL), 1, "od poziomu 1")
	assert_eq(BuildConfig.level_techs(K.CHAPEL, 6), ["U3"] as Array[String], "Kaplica wymaga U3")
	assert_eq(BuildConfig.level_techs(K.CHAPEL, 5), [] as Array[String], "poziomy epoki I bez technologii")
	assert_eq(BuildConfig.level_techs(K.CHAPEL, 7), [] as Array[String], "dalsze poziomy Kaplicy bez technologii")
	return true


## Koszt i czas z ustaleń #391: poziom 1 60/40/10, 40 s; Kaplica II.1 z krzywej ADR 0009.
func test_cost_and_time() -> bool:
	assert_eq(BuildConfig.cost(K.CHAPEL, 1), [60, 40, 10, 0] as Array[int], "poziom 1")
	assert_eq(BuildConfig.cost(K.CHAPEL, 6), [510, 340, 85, 0] as Array[int], "Kaplica II.1: ×8,5")
	assert_eq(BuildConfig.time_ms(K.CHAPEL, 1), 40_000, "poziom 1: 40 s")
	assert_eq(BuildConfig.time_ms(K.CHAPEL, 6), 40 * 130 * 1000, "II.1: 40 s × 130")
	return true


func test_order_needs_u1() -> bool:
	var q := BuildQueue.new()
	var e := _rich()
	var grid := _castle(1)
	var cell := grid.spot_near(DefensePlan.keep_center(grid), K.CHAPEL, 20).position
	assert_eq(q.order_build(grid, e, cell, K.CHAPEL, T0, _research([])), BuildQueue.Result.NEEDS_TECH, "bez U1 nie")
	assert_eq(q.order_build(grid, e, cell, K.CHAPEL, T0, _research(["U1"])), BuildQueue.Result.OK, "z U1 tak")
	assert_eq(q.orders[0].level, 1, "zlecenie na poziom 1")
	return true


## Przebudowa na Kaplicę (poziom 6) wymaga Dworu w epoce II i U3 Wiara.
func test_upgrade_to_chapel_needs_u3() -> bool:
	var q := BuildQueue.new()
	var e := _rich()
	var grid := _castle(6)
	var id := _chapel(grid, 5)
	var age_ii := _research(["U1", "O1", "G1", "A7"])
	assert_eq(q.order_upgrade(grid, e, id, T0, age_ii), BuildQueue.Result.NEEDS_TECH, "bez U3 nie")
	assert_true(q.upgrade_hint(grid, id, age_ii).contains("U3"), "podpowiedź mówi o U3")
	var main: GDScript = load("res://scripts/main.gd")
	assert_eq(main.upgrade_needs(K.CHAPEL, 5, 6, false, age_ii), "Wymaga: U3 Wiara", "linia karty")
	assert_true(not main.upgrade_needs_ok(K.CHAPEL, 5, 6, false, age_ii), "wymaganie niespełnione")
	age_ii.done["U3"] = true
	assert_eq(q.order_upgrade(grid, e, id, T0, age_ii), BuildQueue.Result.OK, "z U3 tak")
	assert_eq(q.orders[0].level, 6, "zlecenie na II.1")
	return true


## Kryterium #391: morale obrońcy na start bitwy z U1, U3 i poziomu Kapliczki/Kaplicy.
func test_defender_morale_from_u3_and_chapel() -> bool:
	var start := BattleConfig.MORALE_START
	var grid := _castle(10)
	assert_eq(_defender_morale(grid, _research([])), start, "bez badań i Kapliczki")
	assert_eq(_defender_morale(grid, _research(["U1"])), start + 5, "U1: +5")
	assert_eq(_defender_morale(grid, _research(["U1", "U3"])), start + 15, "U1 i U3: +15")
	var id := _chapel(grid, 1)
	assert_eq(_defender_morale(grid, _research(["U1"])), start + 6, "Kapliczka I.1: +1")
	for level in range(1, 11):
		grid.levels[id] = level
		assert_eq(BattleConfig.chapel_morale(grid), level, "poziom %d: +%d" % [level, level])
	assert_eq(_defender_morale(grid, _research(["U1", "U3"])), start + 25, "Kaplica II.5, U1 i U3: +25")
	grid.levels[id] = 0
	assert_eq(BattleConfig.chapel_morale(grid), 0, "plac budowy nic nie daje")
	return true


## Liczy się jedna Kapliczka, ta na najwyższym poziomie; premia nie rośnie ponad +10 (epoka III).
func test_only_best_chapel_counts() -> bool:
	var grid := _castle(15)
	_chapel(grid, 3)
	var best := _chapel(grid, 7)
	assert_eq(BattleConfig.chapel_morale(grid), 7, "dwie kapliczki: liczy się wyższa")
	grid.levels[best] = 13
	assert_eq(BattleConfig.chapel_morale(grid), BattleConfig.CHAPEL_MORALE_MAX, "epoka III: najwyżej +10")
	return true


## Premia tylko dla załogi: atakujący zaczyna z MORALE_START, także z Kapliczką w swoim zamku.
func test_attackers_get_nothing() -> bool:
	var grid := _castle(10)
	_chapel(grid, 10)
	var b := Battle.for_castle_squads(grid, [[U.AXE_WARRIOR, 2]], [[U.SHIELDBEARER, 2]], SPAWN, 7,
			_research(["U1", "U3"]))
	assert_eq(b.squad_morale(SIDE.ATTACKER, 1), BattleConfig.MORALE_START, "atakujący bez premii")
	assert_eq(b.squad_morale(SIDE.DEFENDER, 1), BattleConfig.MORALE_START + 25, "załoga z premią")
	return true


## Ten sam zamek i seed dają ten sam przebieg; Kaplica zmienia przebieg (morale ponad 80 to +10% obrażeń).
func test_deterministic() -> bool:
	var sums: Array[int] = []
	for i in 2:
		var grid := _castle(10)
		_chapel(grid, 10)
		var b := Battle.for_castle_squads(grid, [[U.AXE_WARRIOR, 6]], [[U.SHIELDBEARER, 4]], SPAWN, 31,
				_research(["U1", "U3"]))
		b.run(BattleConfig.TICK_HZ * 40)
		sums.append(b.checksum())
	assert_eq(sums[0], sums[1], "ten sam seed, ten sam przebieg")
	var plain := Battle.for_castle_squads(_castle(10), [[U.AXE_WARRIOR, 6]], [[U.SHIELDBEARER, 4]], SPAWN, 31,
			_research([]))
	plain.run(BattleConfig.TICK_HZ * 40)
	assert_true(plain.checksum() != sums[0], "bez Kaplicy i U3 inny przebieg")
	return true


func test_art_each_level_and_state() -> bool:
	var allowed := {}
	for col: Color in Palette.AGE_I + Palette.AGE_II + Palette.AGE_III + Palette.BUILDING + Palette.BUILDING_AGES + Palette.TERRAIN:
		allowed[col.to_rgba32()] = true
	var seen := {}
	for level in range(1, 11):
		var img := BuildingArt.make_image(K.CHAPEL, level, BuildingTypes.State.INTACT)
		assert_eq(img.get_size(), Vector2i(8, 8), "poziom %d: 8×8" % level)
		seen[img.get_data()] = true
		var states := {}
		for state in BuildingTypes.State.size():
			states[BuildingArt.make_image(K.CHAPEL, level, state).get_data()] = true
		assert_eq(states.size(), BuildingTypes.State.size(), "poziom %d: 4 różne stany" % level)
		for y in img.get_height():
			for x in img.get_width():
				var px := img.get_pixel(x, y)
				assert_true(px.a < 1.0 or allowed.has(px.to_rgba32()), "poziom %d: kolor z palety" % level)
	assert_eq(seen.size(), 10, "każdy poziom inny")
	assert_true(BuildingTextures.new().draw_building(K.CHAPEL, 6) != null, "tekstura z cache")
	return true


## Regresja #436: cache tekstur nie zwija poziomów epoki II do II.1, a epoka III ma jeden rysunek.
func test_cache_art_per_level() -> bool:
	var textures := BuildingTextures.new()
	var age_ii := {}
	for local in range(1, 6):
		age_ii[textures.draw_building(K.CHAPEL, Ages.total_level(1, local)).get_image().get_data()] = true
	assert_eq(age_ii.size(), 5, "Kaplica: II.1–II.5 to 5 różnych tekstur")
	var age_iii := {}
	for local in range(1, 6):
		age_iii[textures.draw_building(K.CHAPEL, Ages.total_level(2, local)).get_image().get_data()] = true
	assert_eq(age_iii.size(), 1, "Kaplica: jeden rysunek epoki III")
	# Kaplica w epoce III to Kaplica z II.5 (#391): proporzec epoki II ma we własnym rysunku
	var first_iii := textures.draw_building(K.CHAPEL, Ages.total_level(2, 1)).get_image().get_data()
	assert_eq(first_iii, textures.draw_building(K.CHAPEL, Ages.total_level(1, 5)).get_image().get_data(),
			"Kaplica: epoka III jak II.5")
	var again := BuildingTextures.new()
	for level in range(Ages.total_level(1, 1), Ages.MAX_TOTAL_LEVEL + 1):
		assert_eq(again.draw_building(K.CHAPEL, level).get_image().get_data(),
				textures.draw_building(K.CHAPEL, level).get_image().get_data(), "Kaplica: poziom %d deterministyczny" % level)
	return true


func test_server_knows_chapel() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("CHAPEL = %d" % K.CHAPEL), "rodzaj")
	assert_true(sql.contains("\"%d\": \"U1\"" % K.CHAPEL), "Kapliczka wymaga U1 na serwerze")
	assert_true(sql.contains("\"%d\": %s" % [K.CHAPEL, str(BuildConfig.BASE_COST[K.CHAPEL])]), "koszt bazowy")
	assert_true(sql.contains("CHAPEL_LEVEL_TECHS = %s" % str(BuildConfig.CHAPEL_LEVEL_TECHS)),
			"U3 w komentarzu")
	assert_true(sql.contains("where n.kind = %d and n.level >= %d" % [K.CHAPEL, Ages.total_level(1, 1)]),
			"Kaplica od poziomu 6 w funkcji")
	assert_true(sql.contains("@> '[\"U3\"]'::jsonb"), "U3 w funkcji")
	assert_true(not BuildConfig.FORT_KINDS.has(K.CHAPEL), "czas jak budynki, nie jak umocnienia")
	return true
