extends TestCase
## Proporzec ligi na Dworze (#60, ADR 0157): liga z pokazu, miejsce nad Dworem, klatki rysunku i plan ataku.

const K := BuildingTypes.Kind


func _grid_with_manor(cell: Vector2i) -> Array:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	var id := grid.place_outline(Rect2i(cell, Vector2i(2, 2)), K.MANOR, 1)
	return [grid, id]


func _free_cell() -> Vector2i:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	for y in range(2, grid.terrain.size - 2):
		for x in range(2, grid.terrain.size - 2):
			if grid.can_place(Rect2i(x, y, 2, 2)):
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func test_showcase_league() -> bool:
	assert_eq(Showcase.parse({"pennant_league": 4}).pennant_league, 4, "liga proporca")
	assert_eq(Showcase.parse({"pennant_league": 6}).pennant_league, -1, "liga spoza zakresu")
	assert_eq(Showcase.parse({"pennant_league": "4"}).pennant_league, -1, "napis")
	assert_eq(Showcase.parse({}).pennant_league, -1, "bez pola")
	return true


func test_spot() -> bool:
	var cell := _free_cell()
	var made := _grid_with_manor(cell)
	var grid := made[0] as BuildGrid
	var id := made[1] as int
	assert_eq(LeaguePennant.spot_of(grid), cell * TerrainMap.CELL + LeaguePennant.OFFSET, "nad Dworem")
	assert_eq(LeaguePennant.spot_of(grid, {}, {id: true}), LeaguePennant.NO_SPOT, "Dwór we mgle")
	assert_eq(LeaguePennant.spot_of(grid, {id: BuildingTypes.State.RUBBLE}), LeaguePennant.NO_SPOT, "gruzy")
	assert_true(LeaguePennant.spot_of(grid, {id: BuildingTypes.State.CRACKED}) != LeaguePennant.NO_SPOT, "uszkodzony")
	var empty := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	assert_eq(LeaguePennant.spot_of(empty), LeaguePennant.NO_SPOT, "bez Dworu")
	return true


## Przy górnej krawędzi mapy maszt nie wychodzi poza mapę.
func test_spot_map_edge() -> bool:
	assert_eq(LeaguePennant.anchor(Vector2i(16, 0)).y, 0, "górna krawędź")
	assert_eq(LeaguePennant.anchor(Vector2i(16, 32)), Vector2i(16, 32) + LeaguePennant.OFFSET, "zwykle")
	return true


func test_frames() -> bool:
	var seen := {}
	for league in Palette.LEAGUES.size():
		for frame in LeaguePennant.FRAMES:
			var parts := LeaguePennant.parts(league, frame)
			assert_eq(parts, LeaguePennant.parts(league, frame), "deterministyczne")
			var colors: Array[Color] = []
			for p: Array in parts:
				var r := p[0] as Rect2i
				colors.append(p[1] as Color)
				assert_true(r.position.x >= 0 and r.position.y >= 0 and r.end.x <= LeaguePennant.SIZE.x
						and r.end.y <= LeaguePennant.SIZE.y, "w obrysie")
			assert_true(colors.has(Palette.LEAGUES[league]), "kolor ligi")
			if league == 0:
				seen[str(parts)] = true
	assert_eq(seen.size(), LeaguePennant.FRAMES, "każda klatka inna")
	assert_true(LeaguePennant.parts(-1, 0).is_empty(), "bez ligi nic")
	return true


## Plan ataku: proporzec celu nad odsłoniętym Dworem; bot i cel bez ligi bez proporca.
func test_planner() -> bool:
	var p := AttackPlanner.new()
	p.textures = BuildingTextures.new()
	var bot := BotCastle.generate(7)
	p.open(bot, AttackPlan.new(), [], [], 0, null, -1, 3)
	assert_eq(p.pennant, 3, "liga celu")
	p.open(bot, AttackPlan.new(), [], [], 0)
	assert_eq(p.pennant, -1, "bot bez proporca")
	p.free()
	return true
