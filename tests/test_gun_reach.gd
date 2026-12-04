extends TestCase
## Zasięg działa w Baszcie artyleryjskiej na planie obrony (#784): pierścień TOWER_GUN_MIN_RANGE–TOWER_GUN_RANGE
## od środka baszty, tylko gdy w bitwie działo by strzelało (Baszta okrągła od poziomu 16, O11 obrońcy, Prochownia).

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const SIDE := Battle.Side
const SPAWN := Vector2i(32, 60)


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for c in codes:
		r.done[c] = true
	return r


func _free_cell(grid: BuildGrid, kind: int) -> Vector2i:
	var c := grid.terrain.center()
	for r in grid.terrain.size:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var p := c + Vector2i(dx, dy)
				if grid.placement_for(p, kind) != Rect2i():
					return p
	return Vector2i(-1, -1)


## Zamek: donżon, obok Baszta okrągła poziomu `level`, a z `powder` Prochownia.
func _castle(level: int, powder: bool) -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	grid.place(grid.keep_spot(64), K.KEEP, 1)
	assert_true(grid.place_kind(_free_cell(grid, K.ROUND_TOWER), K.ROUND_TOWER, level) != 0, "baszta stoi")
	if powder:
		assert_true(grid.place_kind(_free_cell(grid, K.POWDER_HOUSE), K.POWDER_HOUSE, 16) != 0, "Prochownia stoi")
	return grid


func _tower(grid: BuildGrid) -> Rect2i:
	for id: int in grid.kinds:
		if grid.kinds[id] == K.ROUND_TOWER:
			return grid.buildings[id]
	return Rect2i()


func _put(f: Battle.Fighter, c: Vector2i) -> void:
	var o := Battle.cell_origin(c)
	f.x = o.x
	f.y = o.y
	f.path.clear()


func test_ring_matches_battle_reach_cells() -> bool:
	var grid := _castle(16, true)
	var got := DefensePanel.gun_reach(grid, _research(["O11"] as Array[String]))
	var tr := _tower(grid)
	var want := Battle.reach_cells(Battle.structure_origin(tr), BattleConfig.TOWER_GUN_RANGE, grid.terrain.size,
			BattleConfig.TOWER_GUN_MIN_RANGE)
	assert_true(not want.is_empty(), "pierścień niepusty")
	assert_eq(got, want, "pierścień planu jak w bitwie")
	assert_true(not got.has(tr.position), "kratka baszty w martwej strefie")
	assert_eq(DefensePanel.gun_reach(grid, _research(["O11"] as Array[String])), got, "deterministycznie")
	return true


func test_no_ring_without_gun() -> bool:
	var o11 := _research(["O11"] as Array[String])
	assert_eq(DefensePanel.gun_reach(_castle(16, true), _research([] as Array[String])), [] as Array[Vector2i],
			"bez O11 pusto")
	assert_eq(DefensePanel.gun_reach(_castle(16, true), null), [] as Array[Vector2i], "bez badań pusto")
	assert_eq(DefensePanel.gun_reach(_castle(16, false), o11), [] as Array[Vector2i], "bez Prochowni pusto")
	assert_eq(DefensePanel.gun_reach(_castle(15, true), o11), [] as Array[Vector2i], "Baszta okrągła III.5 pusto")
	return true


func test_artillery_tower_shared_with_battle() -> bool:
	assert_true(Battle.artillery_tower(K.ROUND_TOWER, 16), "Baszta okrągła od poziomu 16")
	assert_true(not Battle.artillery_tower(K.ROUND_TOWER, 15), "poziom 15 to jeszcze nie artyleryjska")
	assert_true(not Battle.artillery_tower(K.TOWER, 16), "zwykła wieża bez działa")
	return true


## Atakujący na kratce z pierścienia planu jest celem działa, a w martwej strefie i za zasięgiem nie.
func test_ring_agrees_with_gun_target() -> bool:
	var grid := _castle(16, true)
	var ring := DefensePanel.gun_reach(grid, _research(["O11"] as Array[String]))
	var b := Battle.create_squads(grid, _keep(grid), [[U.AXE_WARRIOR, 1]], [], SPAWN, 784)
	b.apply_research(SIDE.DEFENDER, _research(["O11"] as Array[String]))
	var s: Battle.Structure = null
	for id: int in b.structures:
		if b.structures[id].kind == K.ROUND_TOWER:
			s = b.structures[id]
	var f: Battle.Fighter = null
	for g in b.fighters:
		if g.side == SIDE.ATTACKER:
			f = g
	var inside := _as_set(ring)
	@warning_ignore("integer_division")
	var at := Battle.structure_origin(s.rect) / BattleConfig.SUB
	var span := BattleConfig.TOWER_GUN_RANGE + 2
	for y in range(maxi(0, at.y - span), mini(grid.terrain.size, at.y + span + 1)):
		for x in range(maxi(0, at.x - span), mini(grid.terrain.size, at.x + span + 1)):
			var c := Vector2i(x, y)
			_put(f, c)
			assert_eq(b.gun_target(s) == f, inside.has(c), "kratka %s: cel działa = w pierścieniu" % c)
	return true


func _keep(grid: BuildGrid) -> int:
	for id: int in grid.kinds:
		if grid.kinds[id] == K.KEEP:
			return id
	return 0


func _as_set(cells: Array[Vector2i]) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	for c in cells:
		out[c] = true
	return out
