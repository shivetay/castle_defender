extends TestCase
## Kwitnące wiśnie władców Japonii (#1453, ADR 0254): sam wygląd zielonego terenu, tylko u nich i nie zimą. Hasze zwykłego
## terenu i pustyni pilnuje `test_desert_terrain.gd`.

const SEED := 42


func _cherries(map: TerrainMap) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in map.size:
		for x in map.size:
			if CherryTerrain.grows_at(map, Vector2i(x, y)):
				out.append(Vector2i(x, y))
	return out


func test_who_has_cherries() -> bool:
	assert_true(not Rulers.has_cherries(""), "bot i zamek bez władcy")
	for id in Rulers.SEASONAL + Rulers.CASTLE_RULERS:
		assert_eq(Rulers.has_cherries(id), Rulers.JAPAN.has(id), id)
	for id in Rulers.JAPAN:
		assert_true(not Rulers.has_desert(id), "%s: zielony teren" % id)
	return true


## Ten sam seed daje te same wiśnie, a zmieniają się tylko kratki trawy, na których rosną.
func test_only_cherry_cells_change() -> bool:
	for age: int in [0, 3, 5]:
		var map := TerrainMap.generate(SEED)
		var found := _cherries(map)
		assert_eq(found, _cherries(TerrainMap.generate(SEED)), "te same wiśnie")
		assert_true(found.size() > 20, "wiśni widać sporo: %d" % found.size())
		var img := TerrainRenderer.render(map, age, false, false, true)
		assert_eq(img.get_data(), TerrainRenderer.render(TerrainMap.generate(SEED), age, false, false, true).get_data(), "deterministycznie")
		var plain := TerrainRenderer.render(map, age)
		for y in map.size:
			for x in map.size:
				var c := Vector2i(x, y)
				var r := Rect2i(c * TerrainMap.CELL, Vector2i.ONE * TerrainMap.CELL)
				assert_eq(img.get_region(r).get_data() != plain.get_region(r).get_data(), found.has(c), "epoka %d, kratka %s" % [age, c])
		for c in found:
			assert_eq(map.get_tile(c), TerrainMap.Tile.GRASS, "%s na trawie" % c)
	return true


## Część krzaków zostaje zwykła, więc wiśnie to tylko część drzew.
func test_some_bushes_stay() -> bool:
	var map := TerrainMap.generate(SEED)
	var kept := 0
	for y in map.size:
		for x in map.size:
			var c := Vector2i(x, y)
			kept += int(TerrainRenderer.decor_at(map, c) == TerrainRenderer.Decor.BUSH and not CherryTerrain.grows_at(map, c))
	assert_true(kept > 0, "zwykłe krzaki zostały")
	return true


func test_winter_is_plain() -> bool:
	var map := TerrainMap.generate(SEED)
	assert_eq(TerrainRenderer.render(map, 0, true, false, true).get_data(), TerrainRenderer.render(map, 0, true).get_data(), "zwykły śnieg")
	return true


## Rysowanie nie zmienia mapy, więc bitwa ma tę samą sumę kontrolną.
func test_battle_ignores_drawing() -> bool:
	for id in Rulers.JAPAN:
		var sums: Array[int] = []
		for drawn: bool in [false, true]:
			var bot := BotRoster.generate(0)
			bot.grid.ruler = id
			if drawn:
				TerrainRenderer.render(bot.grid.terrain, 0, false, false, Rulers.has_cherries(id))
			var b := Battle.create_squads(bot.grid, bot.objective, [[UnitTypes.Unit.AXE_WARRIOR, 8]], bot.defenders, bot.spawn, SEED)
			b.run(BattleConfig.TICK_HZ * 60)
			sums.append(b.checksum())
		assert_eq(sums[0], sums[1], id)
	return true


## Rywal widzi wiśnie także wtedy, gdy władcę podaje dopiero start bitwy; bot ich nie ma.
func test_attack_planner_terrain() -> bool:
	var planner := AttackPlanner.new()
	var army: Array = [[UnitTypes.Unit.AXE_WARRIOR, 5]]
	planner.open(BotRoster.generate(0), AttackPlan.new(), army, [1] as Array[int], 0)
	assert_true(not planner._terrain_cherries, "bot bez wiśni")
	var grass := planner._terrain_tex
	var real := BotRoster.generate(0)
	real.grid.ruler = Rulers.IEYASU
	planner.reveal(real)
	assert_true(planner._terrain_cherries and planner._terrain_tex != grass, "wiśnie po starcie bitwy")
	planner.free()
	return true
