extends TestCase
## Częstokół (#390, O4, ADR 0092): kratka 1×1 epoki II, stawiana od poziomu 6 po O4 i ulepszana do 10. W bitwie
## to przejście jak Fosa sucha (nie blokuje drogi, nie da się go zburzyć), ale konnica atakującego (UnitClass.FAST)
## traci na nim 6/8/10/12/14 HP/s i idzie 2× wolniej (z kolczatkami 4×). Piechoty i obrońcy nie rusza. Rysunek
## z kodu: 5 poziomów i 4 stany. Serwer zna te same liczby (migracja `*_stakes.sql`).

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const R := EconomyConfig.Res
const SIDE := Battle.Side
const T0 := 1_000_000
const MAIN := preload("res://scripts/main.gd")
const MIGRATION := "res://supabase/migrations/20261208100000_stakes.sql"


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


func _castle() -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	grid.place(grid.manor_spot(64), K.MANOR, 10)
	grid.place(grid.keep_spot(64), K.KEEP, 6)
	return grid


## Wolna kratka z wolnymi, suchymi sąsiadami z lewej i z prawej (droga przez Częstokół).
func _crossing(grid: BuildGrid) -> Vector2i:
	var c := DefensePlan.keep_center(grid)
	for ring in range(4, 20):
		for dy in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dy)) != ring:
					continue
				var p := c + Vector2i(dx, dy)
				var ok := true
				for q: Vector2i in [p + Vector2i.LEFT, p, p + Vector2i.RIGHT]:
					ok = ok and grid.can_place(Rect2i(q, Vector2i.ONE), K.STAKES)
				if ok:
					return p
	return Vector2i(-1, -1)


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	f.x = c.x * BattleConfig.SUB + BattleConfig.SUB / 2
	f.y = c.y * BattleConfig.SUB + BattleConfig.SUB / 2
	f.path.clear()


func _side(b: Battle, side: int) -> Array[Battle.Fighter]:
	var out: Array[Battle.Fighter] = []
	for f in b.fighters:
		if f.side == side:
			out.append(f)
	return out


func _battle(grid: BuildGrid, attackers: Array, defenders: Array, seed_value: int = 5) -> Battle:
	return Battle.for_castle_squads(grid, attackers, defenders, BotCastle.edge_road(grid.terrain), seed_value)


## Krok w prawo o 10 kratek z kratki `c`: o ile podjednostek przesunął się pierwszy wojownik strony `side`.
func _step_from(b: Battle, side: int, c: Vector2i) -> int:
	var f := _side(b, side)[0]
	_put(f, c)
	var x0 := f.x
	b._move_toward(f, f.x + 10 * BattleConfig.SUB, f.y)
	return f.x - x0


## HP, które pierwszy wojownik strony `side` traci w `seconds` sekund, stojąc na kratce `c`.
func _loss_on(b: Battle, side: int, c: Vector2i, seconds: int) -> int:
	var f := _side(b, side)[0]
	var hp := f.hp
	for i in BattleConfig.TICK_HZ * seconds:
		_put(f, c)
		b.step()
	return hp - f.hp


func test_building_data() -> bool:
	assert_eq(BuildingTypes.NAMES[K.STAKES], "Zasieki", "nazwa")
	assert_eq(K.STAKES, K.TAX_COLLECTOR + 1, "na końcu rodzajów (stare zapisy bez zmian)")
	assert_eq(BuildingTypes.size_of(K.STAKES), Vector2i(1, 1), "kratka 1×1")
	assert_eq(BuildingTypes.category(K.STAKES), BuildingTypes.Category.DEFENSE, "w Umocnieniach")
	assert_eq(BuildingTypes.BUILD_BAR.find(K.STAKES), BuildingTypes.BUILD_BAR.find(K.WATER_MOAT) + 1,
			"za Fosą wodną")
	assert_true(BuildingTypes.is_passable(K.STAKES), "przechodni")
	assert_true(not BuildingTypes.is_moat(K.STAKES), "to nie fosa")
	assert_true(BuildingTypes.has_segments(K.STAKES), "odcinki 1-3 kratek (ADR 0193)")
	assert_eq(BuildConfig.start_level(K.STAKES), Ages.total_level(1, 1), "od poziomu 1 epoki II")
	assert_eq(BuildConfig.max_level(K.STAKES, 20), 10, "najwyżej II.5, także przy Dworze epoki IV")
	assert_eq(BuildConfig.max_level(K.STAKES, 8), 8, "nie ponad Dwór")
	assert_eq(BuildConfig.build_ages(K.STAKES, 20, _research(["O4"])), [1] as Array[int], "stawia się tylko w epoce II")
	assert_eq(BuildConfig.required_tech(K.STAKES), "O4", "po O4")
	assert_eq(BuildConfig.BASE_COST[K.STAKES], [20, 0, 10, 0], "koszt bazowy jak Palisada")
	assert_eq(BuildConfig.cost(K.STAKES, 6), [170, 0, 85, 0] as Array[int], "koszt II.1")
	assert_eq(BuildConfig.time_ms(K.STAKES, 6), 10 * 110 * 1000, "czas II.1 jak umocnienia")
	assert_eq(BuildConfig.time_ms(K.STAKES, 10), 10 * 255 * 1000, "czas II.5 jak umocnienia")
	assert_eq(Strength.fort_power(K.STAKES, 10), 0, "nie liczy się do Siły celu PvP")
	assert_true(PixelFont.text_width(BuildingTypes.SHORT_NAMES[K.STAKES]) <= PixelFont.text_width("Wytwórca zbroi"),
			"napis na kafelku się mieści")
	return true


func test_o4_in_tree() -> bool:
	assert_eq(TechTree.tech_name("O4"), "Zasieki", "nazwa")
	assert_eq(TechTree.branch("O4"), TechTree.Branch.DEFENSE, "Obrona")
	assert_eq(TechTree.age("O4"), 1, "epoka II")
	assert_eq(TechTree.requires("O4"), ["O3"] as Array[String], "wymaga O3")
	return true


func test_order_needs_o4_and_age_two() -> bool:
	var q := BuildQueue.new()
	var e := _rich()
	var grid1 := BuildGrid.new(TerrainMap.generate(1337))
	grid1.place(grid1.manor_spot(grid1.terrain.size), K.MANOR, 5)
	assert_eq(q.order_build(grid1, e, _crossing(grid1), K.STAKES, T0, _research(["O4"])), BuildQueue.Result.NEEDS_MANOR,
			"Dwór w epoce I: nie")
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place(grid.manor_spot(grid.terrain.size), K.MANOR, 6)
	var cell := _crossing(grid)
	assert_eq(q.order_build(grid, e, cell, K.STAKES, T0, _research(["O2", "O3"])), BuildQueue.Result.NEEDS_TECH,
			"bez O4 nie")
	var before := e.amounts[R.WOOD]
	assert_eq(q.order_build(grid, e, cell, K.STAKES, T0, _research(["O4"])), BuildQueue.Result.OK, "z O4 tak")
	assert_eq(q.orders[0].level, 6, "zlecenie od razu na II.1")
	assert_eq(before - e.amounts[R.WOOD], 170, "koszt II.1")
	return true


## Odcinek 3 kratek (ADR 0193): jedno zlecenie od razu na II.1, materiały i czas ×3 plus 3 zł, potem ulepszenie całości.
func test_order_segment() -> bool:
	var q := BuildQueue.new()
	var e := _rich()
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place(grid.manor_spot(grid.terrain.size), K.MANOR, 7)
	var c := Vector2i(-1, -1)
	for y in grid.terrain.size:
		for x in grid.terrain.size:
			if c.x < 0 and not grid.segment_cells(Vector2i(x, y), K.STAKES, 3, false).is_empty():
				c = Vector2i(x, y)
	assert_true(c.x >= 0, "jest miejsce na odcinek")
	var before := e.amounts.duplicate()
	assert_eq(q.order_build(grid, e, c, K.STAKES, T0, _research(["O4"]), 3, false), BuildQueue.Result.OK, "zlecone")
	assert_eq(q.orders.size(), 1, "jedno zlecenie")
	assert_eq(q.orders[0].level, 6, "od razu na II.1")
	assert_eq(q.orders[0].duration_ms, 3 * BuildConfig.time_ms(K.STAKES, 6), "czas ×3")
	var paid: Array[int] = []
	for res in before.size():
		paid.append(int(before[res]) - int(e.amounts[res]))
	assert_eq(paid, [510, 0, 255, 3] as Array[int], "materiały ×3 i 3 zł")
	var ids := grid.segment_ids(grid.building_at(c))
	assert_eq(ids.size(), 3, "kratki w jednym odcinku")
	var now := T0 + q.orders[0].duration_ms
	q.update(now, grid, e)
	for id in ids:
		assert_eq(grid.levels[id], 6, "ukończona kratka")
	assert_eq(q.order_upgrade(grid, e, ids[1], now, _research(["O4"])), BuildQueue.Result.OK, "ulepszenie odcinka")
	assert_eq(q.orders[0].extra_ids.size(), 2, "ulepszenie obejmuje 3 kratki")
	return true


func test_hud_shows_segment_buttons() -> bool:
	var hud := Hud.new()
	hud.selected_kind = K.STAKES
	hud.set_building(true)
	assert_true(hud.shows_segment(), "przyciski odcinka przy Zasiekach")
	hud.segment_length = 3
	assert_eq(hud.build_length(), 3, "wybrane 3 kratki")
	hud.free()
	var msg := MAIN.build_message(K.STAKES, RulerPerks.Perk.NONE, 3)
	assert_true(msg.contains(Hud.cost_text(BuildConfig.new_cost(K.STAKES, 6, 3))), "koszt odcinka w komunikacie")
	assert_true(PixelFont.text_width(msg) <= Hud.MESSAGE_MAX_WIDTH, "komunikat mieści się w pasku")
	return true


func test_upgrade_stops_at_ten() -> bool:
	var q := BuildQueue.new()
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place(grid.manor_spot(grid.terrain.size), K.MANOR, 15)
	var id := grid.place(Rect2i(_crossing(grid), Vector2i.ONE), K.STAKES, 10)
	assert_eq(q.order_upgrade(grid, _rich(), id, T0, _research(["O4", "G6"])), BuildQueue.Result.MAX_LEVEL,
			"II.5 to ostatni poziom")
	return true


func test_not_a_battle_building() -> bool:
	var grid := _castle()
	var c := _crossing(grid)
	assert_true(c.x >= 0, "jest miejsce")
	var id := grid.place(Rect2i(c, Vector2i.ONE), K.STAKES, 7)
	var b := _battle(grid, [[U.RAM, 1], [U.RIDER, 1]], [])
	assert_true(not b.structures.has(id), "nie jest budynkiem bitwy (nie da się zburzyć)")
	assert_eq(b.stakes.get(c, 0), 7, "kratka Zasieków z poziomem")
	assert_true(not b.moat.has(c) and not b.water_moat.has(c), "to nie fosa")
	assert_true(b._structure_at(c) == null, "nie blokuje drogi")
	assert_true(not b._astar.is_point_solid(c), "piechota przejdzie")
	assert_true(not b._ram_astar.is_point_solid(c), "Taran przejedzie")
	assert_true(not b._rider_astar.is_point_solid(c), "konnica przejedzie")
	return true


## Konnica atakującego idzie po Częstokole 2× wolniej, piechota i obrońca bez spowolnienia.
func test_slows_attacking_cavalry_only() -> bool:
	assert_eq(UnitTypes.unit_class(U.RIDER), RecruitmentConfig.UnitClass.FAST, "Jeździec to konnica")
	var plain := _castle()
	var c := _crossing(plain)
	var free_rider := _step_from(_battle(plain, [[U.RIDER, 1]], [[U.RIDER, 1]]), SIDE.ATTACKER, c)
	var free_foot := _step_from(_battle(plain, [[U.AXE_WARRIOR, 1]], []), SIDE.ATTACKER, c)
	assert_true(free_rider >= 2, "krok konnicy da się podzielić na 2")
	var grid := _castle()
	grid.place(Rect2i(c, Vector2i.ONE), K.STAKES, 6)
	var b := _battle(grid, [[U.RIDER, 1]], [[U.RIDER, 1]])
	assert_eq(_step_from(b, SIDE.ATTACKER, c), free_rider * BattleConfig.STAKES_SPEED_PERCENT / 100,
			"konnica atakującego 2× wolniej")
	assert_eq(_step_from(b, SIDE.DEFENDER, c), free_rider, "konnica obrońcy bez spowolnienia")
	assert_eq(_step_from(_battle(grid, [[U.AXE_WARRIOR, 1]], []), SIDE.ATTACKER, c), free_foot,
			"piechota bez spowolnienia")
	assert_eq(BattleConfig.STAKES_SPEED_PERCENT, 50, "50% szybkości")
	# kolczatki przy Częstokole: oba spowolnienia razem (50% × 50%)
	var t := Battle.TrapState.new()
	t.kind = TrapConfig.Kind.CALTROPS
	t.cell = c
	t.fired = true
	t.until = 1 << 30
	b.traps.append(t)
	assert_eq(_step_from(b, SIDE.ATTACKER, c), maxi(1, free_rider * TrapConfig.CALTROPS_SLOW_PERCENT / 100
			* BattleConfig.STAKES_SPEED_PERCENT / 100), "z kolczatkami 4× wolniej")
	return true


## Co sekundę konnica atakującego traci 6/8/10/12/14 HP według poziomu; piechota i obrońca nic.
func test_wounds_attacking_cavalry_only() -> bool:
	var plain := _castle()
	var c := _crossing(plain)
	var expected: Array[int] = [6, 8, 10, 12, 14]
	for i in expected.size():
		var level := 6 + i
		assert_eq(BattleConfig.stakes_damage(level), expected[i], "poziom %d: obrażenia z tabeli" % level)
		var grid := _castle()
		grid.place(Rect2i(c, Vector2i.ONE), K.STAKES, level)
		var b := _battle(grid, [[U.RIDER, 1]], [])
		assert_eq(_loss_on(b, SIDE.ATTACKER, c, 2), 2 * expected[i], "poziom %d: 2 s na Zasiekach" % level)
	var grid := _castle()
	grid.place(Rect2i(c, Vector2i.ONE), K.STAKES, 10)
	assert_eq(_loss_on(_battle(grid, [[U.AXE_WARRIOR, 1]], []), SIDE.ATTACKER, c, 3), 0, "piechota bez ran")
	assert_eq(_loss_on(_battle(grid, [], [[U.RIDER, 1]]), SIDE.DEFENDER, c, 3), 0, "konnica obrońcy bez ran")
	return true


## Ten sam zamek z Częstokołem, ta sama armia i seed: ten sam przebieg. Częstokół zmienia sumę kontrolną.
func test_deterministic() -> bool:
	var grid := _castle()
	var c := _crossing(grid)
	for dx in range(-1, 2):
		grid.place(Rect2i(c + Vector2i(dx, 0), Vector2i.ONE), K.STAKES, 8)
	var sums: Array[int] = []
	var hp: Array[int] = []
	for run in 2:
		var b := _battle(grid, [[U.RIDER, 4], [U.AXE_WARRIOR, 4]], [[U.ARCHER, 3]], 91)
		b.run(BattleConfig.TICK_HZ * 60)
		sums.append(b.checksum())
		var total := 0
		for f in _side(b, SIDE.ATTACKER):
			total += maxi(f.hp, 0)
		hp.append(total)
	assert_eq(sums[0], sums[1], "ten sam seed, ta sama suma kontrolna")
	assert_eq(hp[0], hp[1], "ten sam seed, te same straty")
	var plain := _castle()
	assert_true(_battle(plain, [[U.RIDER, 1]], [], 91).checksum() != _battle(grid, [[U.RIDER, 1]], [], 91).checksum(),
			"Zasieki zmienia stan bitwy")
	return true


func test_art_each_level_and_state() -> bool:
	var allowed := {}
	for col: Color in Palette.AGE_I + Palette.AGE_II + Palette.BUILDING:
		allowed[col.to_rgba32()] = true
	var seen := {}
	for level in range(6, 11):
		var img := BuildingArt.make_image(K.STAKES, level, BuildingTypes.State.INTACT)
		assert_eq(img.get_size(), Vector2i(8, 8), "kratka 8×8")
		seen[img.get_data()] = true
		var states := {}
		for state in BuildingTypes.State.size():
			states[BuildingArt.make_image(K.STAKES, level, state).get_data()] = true
		assert_eq(states.size(), BuildingTypes.State.size(), "poziom %d: 4 różne stany" % level)
		for y in 8:
			for x in 8:
				var px := img.get_pixel(x, y)
				assert_true(px.a < 1.0 or allowed.has(px.to_rgba32()), "poziom %d: kolor z palety" % level)
	assert_eq(seen.size(), 5, "każdy poziom inny")
	assert_true(AgeIiBuildingArt.draws_levels(K.STAKES), "cache nie zwija poziomów epoki II")
	assert_eq(BuildingArt.shadow_offset(K.STAKES), Vector2i.ZERO, "bez cienia")
	assert_true(not BuildingArt.has_outline(K.STAKES), "bez obrysu (sąsiednie kratki to jeden pas)")
	return true


func test_server_knows_stakes() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja jest")
	assert_true(sql.contains("STAKES = %d" % K.STAKES), "rodzaj")
	assert_true(sql.contains("\"%d\": [20, 0, 10, 0]" % K.STAKES), "koszt bazowy")
	assert_true(sql.contains("\"%d\": \"O4\"" % K.STAKES), "wymaga O4 na serwerze")
	assert_true(sql.contains("b.kind in (%d, %d) and b.level between 1 and 5" % [K.MILL, K.STAKES]), "bez poziomów 1–5")
	assert_true(sql.contains("b.kind = %d and b.level > %d" % [K.STAKES, BuildConfig.LAST_LEVEL[K.STAKES]]),
			"bez poziomów ponad 10")
	assert_true(sql.contains("case when b.kind in (%d, %d) then 6" % [K.MILL, K.STAKES]), "bilans kosztu od 6")
	assert_true(sql.contains("case when n.kind in (%d, %d) then 6" % [K.MILL, K.STAKES]), "czas budowy od 6")
	return true
