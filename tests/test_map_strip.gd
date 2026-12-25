extends TestCase
## Mapa 72×72 z pasem bez zabudowy (#1364, ADR 0240): teren zamku pośrodku jest co do kratki taki jak przed pasem, rzeka
## i drogi biegną przez pas, obóz stoi na nowej krawędzi, na pasie nie ma budynków, stanowisk ani pułapek, a zapis,
## układ obrony i dane z serwera zostają w kratkach 0..63.

const K := BuildingTypes.Kind
const TILE := TerrainMap.Tile
const M := TerrainMap.MARGIN
const CORE := TerrainMap.CORE_SIZE
const MIGRATION := "res://supabase/migrations/20270625100000_map_strip.sql"
const FUNCTION := "res://supabase/functions/defense_history/index.ts"
## Suma kontrolna kratek i wysokości mapy 64×64 z generatora sprzed pasa (0.30.0), po seedzie.
const OLD_TERRAIN: Dictionary = {
	1: "4a0b4142945c8b732906b18e3393307f",
	5: "6a5ea139efa49ca87f8cee87c584abb1",
	42: "bbac04614360f5d4b7b8eee90583ef30",
	1337: "5fcc44ba8e4413393cb0440cd1658fa0",
	99991: "9a3a58745d4d94267533d8e79496b8e3",
}
const SEEDS := 40


## Kratki i wysokości terenu zamku wycięte ze środka mapy.
func _core_md5(map: TerrainMap) -> String:
	var tiles := PackedByteArray()
	var heights := PackedByteArray()
	for y in CORE:
		var from := (y + map.margin) * map.size + map.margin
		tiles.append_array(map.tiles.slice(from, from + CORE))
		heights.append_array(map.heights.slice(from, from + CORE))
	return (tiles + heights).hex_encode().md5_text()


func test_core_is_the_old_terrain() -> bool:
	for s: int in OLD_TERRAIN:
		assert_eq(_core_md5(TerrainMap.generate(s)), str(OLD_TERRAIN[s]), "seed %d: środek mapy" % s)
		assert_eq(_core_md5(TerrainMap.generate_core(s)), str(OLD_TERRAIN[s]), "seed %d: sam teren zamku" % s)
	return true


func test_strip_continues_river_and_roads() -> bool:
	for s in range(1, SEEDS + 1):
		var map := TerrainMap.generate(s)
		var core := TerrainMap.generate_core(s)
		var last := CORE - 1
		for x in CORE:
			for k in range(1, M + 1):
				assert_eq(map.get_tile(Vector2i(x + M, M - k)) == TILE.WATER, core.get_tile(Vector2i(x, 0)) == TILE.WATER,
						"seed %d: rzeka na północy, kolumna %d" % [s, x])
				assert_eq(map.get_tile(Vector2i(x + M, M + last + k)) == TILE.WATER,
						core.get_tile(Vector2i(x, last)) == TILE.WATER, "seed %d: rzeka na południu, kolumna %d" % [s, x])
		assert_true(map.land_connected(), "seed %d: ląd spójny" % s)
		# droga wejścia: ta sama co przed pasem, o 4 kratki dalej od zamku
		var old := BotCastle.edge_road(core)
		var road := BotCastle.edge_road(map)
		var side := AttackSide.default_side(core)
		assert_eq(AttackSide.default_side(map), side, "seed %d: strona drogi" % s)
		var out: Vector2i = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT][side]
		assert_eq(road, old + Vector2i.ONE * M + out * M, "seed %d: obóz na nowej krawędzi" % s)
		for k in M:
			assert_eq(map.get_tile(road - out * k), TILE.PATH, "seed %d: droga przez pas" % s)
	return true


## Z obozu na każdej stronie da się dojść do środka zamku.
func test_every_side_reaches_the_castle() -> bool:
	for s in range(1, SEEDS + 1):
		var map := TerrainMap.generate(s)
		var seen: Dictionary[Vector2i, bool] = {map.center(): true}
		var stack: Array[Vector2i] = [map.center()]
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			for d: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
				if map.is_walkable(c + d) and not seen.has(c + d):
					seen[c + d] = true
					stack.append(c + d)
		for side in [AttackSide.Side.NORTH, AttackSide.Side.EAST, AttackSide.Side.SOUTH, AttackSide.Side.WEST]:
			var start := AttackSide.edge_cell(map, side)
			assert_true(AttackSide.on_edge(map.size, start, side), "seed %d, strona %d: start na krawędzi" % [s, side])
			assert_true(seen.has(start), "seed %d, strona %d: dojście do zamku" % [s, side])
	return true


func test_no_building_on_the_strip() -> bool:
	var map := TerrainMap.generate(1337)
	var road := BotCastle.edge_road(map)
	for c: Vector2i in [Vector2i(0, 0), Vector2i(M - 1, 20), Vector2i(20, M - 1), Vector2i(M + CORE, 20), Vector2i(71, 71), road]:
		assert_true(map.in_bounds(c) and not map.in_core(c) and not map.is_buildable(c), "%s to pas" % c)
	var grid := BuildGrid.new(map)
	for kind in BuildingTypes.count():
		for y in map.size:
			for x in M:
				assert_true(not grid.can_place(Rect2i(Vector2i(x, y), BuildingTypes.size_of(kind)), kind), "rodzaj %d na pasie" % kind)
	assert_eq(grid.place_on_any_ground(Rect2i(road, Vector2i.ONE), K.PALISADE), 0, "palisada na drodze pasa")
	assert_eq(grid.place_outline(Rect2i(road, Vector2i.ONE), K.PALISADE), 0, "zarys na pasie")
	# drzwi w drugą stronę: narożnik terenu zamku dalej jest do zabudowy, jeśli to trawa
	var ok := 0
	for c: Vector2i in [Vector2i(M, M), Vector2i(M + CORE - 1, M + CORE - 1)]:
		ok += 1 if grid.can_place(Rect2i(c, Vector2i.ONE), K.PALISADE) == (map.get_tile(c) == TILE.GRASS) else 0
	assert_eq(ok, 2, "rogi terenu zamku")
	assert_true(BuildPreview.new(Vector2i(1, 30), K.PALISADE).on_strip(grid), "podgląd na pasie")
	assert_true(BuildPreview.new(Vector2i(70, 30), K.MANOR).on_strip(grid), "podgląd wystający na pas")
	assert_true(not BuildPreview.new(map.center(), K.PALISADE).on_strip(grid), "podgląd na terenie zamku")
	return true


func test_save_keeps_old_cells() -> bool:
	var data := {"next_id": 3, "buildings": [[1, K.PALISADE, 1, 20, 21, 1, 1], [2, K.PALISADE, 1, 0, 0, 1, 1]]}
	var map := TerrainMap.generate(1337)
	map.tiles[M * map.size + M] = TILE.GRASS
	map.tiles[(21 + M) * map.size + 20 + M] = TILE.GRASS
	var grid := BuildGrid.new(map)
	assert_eq(grid.load_data(data), 0, "stary zapis pasuje")
	assert_eq(grid.buildings[1].position, Vector2i(24, 25), "kratka zapisu przesunięta o pas")
	assert_eq(grid.save_data(), data, "zapis w starych kratkach")
	assert_eq(BuildGrid.new(map).load_data({"buildings": [[1, K.PALISADE, 1, 64, 20, 1, 1]]}), 1, "budynek na pasie odpada")
	return true


func test_defense_keeps_old_cells() -> bool:
	var d := {"orders": [[1, DefensePlan.Task.HOLD, 10, 63, []], [2, DefensePlan.Task.KEEP, -1, -1, []],
			[3, DefensePlan.Task.PATROL, 5, 6, [[7, 8], [0, 0]]]], "tower_priority": 0, "traps": [[0, 12, 13, 1]],
			"commander": -1, "decoy_traps": [[1, 14, 15]], "trace": [4, 0, 63]}
	var p := DefensePlan.from_dict(d)
	assert_eq(p.orders[1].post, Vector2i(14, 67), "stanowisko")
	assert_eq(p.orders[2].post, DefensePlan.NO_POST, "bez stanowiska")
	assert_eq(p.orders[3].route, [Vector2i(11, 12), Vector2i(4, 4)] as Array[Vector2i], "trasa patrolu")
	assert_eq(p.traps[0].cell, Vector2i(16, 17), "pułapka")
	assert_eq(p.trace_cell, Vector2i(4, 67), "fałszywy ślad")
	assert_eq(p.to_dict(), d, "zapis w starych kratkach")
	return true


func test_no_defense_on_the_strip() -> bool:
	var map := TerrainMap.new()
	map.size = TerrainMap.SIZE
	map.margin = M
	map.tiles.resize(map.size * map.size)
	map.heights.resize(map.size * map.size)
	var grid := BuildGrid.new(map)
	assert_true(grid.place(Rect2i(M + 1, 30, 2, 2), K.KEEP) != 0, "donżon przy krawędzi terenu zamku")
	assert_true(map.core_rect().encloses(DefensePlan.zone(grid)), "strefa obrony bez pasa")
	assert_eq(DefensePlan.post_problem(grid, Vector2i(M - 1, 30)), Lang.t(BuildGrid.STRIP_HINT), "stanowisko na pasie")
	assert_eq(DefensePlan.post_problem(grid, Vector2i(M, 30)), "", "stanowisko na terenie zamku")
	assert_true(not DefensePlan.new().trap_place_problem(grid, 0, Vector2i(M - 1, 30)).is_empty(), "pułapka na pasie")
	return true


func test_server_data_moves_to_map_cells() -> bool:
	assert_eq(TargetSearch.parse_footprint([[0, 0, 2, 2], [62, 62, 2, 2], [63, 0, 2, 1]]),
			[Rect2i(4, 4, 2, 2), Rect2i(66, 66, 2, 2)] as Array[Rect2i], "zarys; prostokąt na pasie odpada")
	var intel := ScoutIntel.from_server({"region": [10, 10, 5, 5], "buildings": [[11, 11, 1, 1, K.PALISADE, 1]],
			"squads": [[0, 12, 12], [0, 40, 40]], "patrols": [[[10, 10], [0, 63]]], "traps": [[0, 14, 14]]})
	assert_eq(intel.region, Rect2i(14, 14, 5, 5), "obszar zwiadu")
	assert_eq(intel.buildings[0][0], Rect2i(15, 15, 1, 1), "budynek")
	assert_eq(intel.squads, [[0, Vector2i(16, 16)]], "oddział w obszarze")
	assert_eq(intel.patrols[0], [Vector2i(14, 14), Vector2i(4, 67)] as Array[Vector2i], "patrol")
	assert_eq(intel.traps, [[0, Vector2i(18, 18)]], "pułapka")
	assert_true(ScoutIntel.from_server({"region": [60, 0, 5, 5]}).is_empty(), "obszar wychodzący na pas")
	return true


func test_attack_plan_reaches_the_strip() -> bool:
	var o := {"squad": 1, "manoeuvre": AttackPlan.Manoeuvre.RANGED, "target": [71, 0], "waypoints": [[0, 71]], "start": 0,
			"start_value": 0, "retreat": 0, "flank_left": true, "hold": [71, 71]}
	assert_true(AttackPlan.from_server([o], 1) != null, "cel, trasa i postój na pasie")
	var bad := o.duplicate(true)
	bad["target"] = [72, 0]
	assert_true(AttackPlan.from_server([bad], 1) == null, "cel poza mapą")
	# plan sprzed pasa przesuwa się raz, z terenem; nowy zostaje na miejscu
	var old := AttackPlan.from_dict({"orders": [{"squad": 1, "manoeuvre": AttackPlan.Manoeuvre.RANGED, "target": [30, 31],
			"waypoints": [[0, 63]], "hold": [1, 2]}, {"squad": 2, "manoeuvre": 0, "target": [-1, -1]}]})
	for p: AttackPlan in [old, AttackPlan.from_dict(old.to_dict())]:
		assert_eq(p.orders[0].target, Vector2i(34, 35), "cel starego planu")
		assert_eq(p.orders[0].waypoints[0], Vector2i(4, 67), "trasa starego planu")
		assert_eq(p.orders[0].hold, Vector2i(5, 6), "postój starego planu")
		assert_eq(p.orders[1].target, AttackPlan.NO_TARGET, "bez celu")
	return true


## Wygląd terenu zamku nie zmienia się od pasa; różni się najwyżej kratka przy samej granicy (sąsiad po drugiej stronie).
func test_castle_looks_the_same() -> bool:
	for age: int in [0, 2]:
		var full := TerrainRenderer.render(TerrainMap.generate(42), age)
		var core := TerrainRenderer.render(TerrainMap.generate_core(42), age)
		var c := TerrainMap.CELL
		var inner := (CORE - 2) * c
		assert_eq(full.get_region(Rect2i((M + 1) * c, (M + 1) * c, inner, inner)).get_data(),
				core.get_region(Rect2i(c, c, inner, inner)).get_data(), "epoka %d: ten sam obraz" % (age + 1))
	return true


func test_build_grid_ends_at_the_border() -> bool:
	var map := TerrainMap.generate(42)
	var img := TerrainRenderer.build_grid(map)
	var edge := M * TerrainMap.CELL
	for x in range(edge, edge + 64):
		assert_eq(img.get_pixel(x, edge - 1), Palette.THATCH[2], "linia granicy")
	for y in edge - 1:
		for x in map.size * TerrainMap.CELL:
			assert_eq(img.get_pixel(x, y).a, 0.0, "pas bez siatki")
	return true


func test_replay_from_the_old_map() -> bool:
	var row := {"id": "11111111-2222-3333-4444-555555555555", "has_replay": true, "finished_at": "2027-06-22T10:00:00Z",
			"nickname": "Mieszkomiesz", "army": [[0, 5]], "result": {"won": true, "percent": 40, "stars": [true, false, false]},
			"revenge_s": 0, "old_map": true}
	var r := DefenseLog.parse_history({"rows": [row]})[0]
	assert_true(r.has_replay and not r.can_replay(), "stara mapa: bez powtórki")
	assert_eq(ReplayPanel.detail_text(r), "Mieszkomiesz  Powtórka z poprzedniej wersji gry", "powód na karcie")
	var width := ReplayPanel.detail_width(ReplayPanel.row_rect(Vector2(320, 180), 0), r)
	assert_true(PixelFont.text_width(ReplayPanel.detail_text(r)) <= width, "powód mieści się obok Odwetu")
	var panel := ReplayPanel.new()
	var asked: Array[String] = []
	panel.replay_requested.connect(func(id: String) -> void: asked.append(id))
	panel.show_reports([r] as Array[DefenseLog.Report], true)
	panel.choose(0)
	assert_eq(asked.size(), 0, "dotknięcie nic nie robi")
	r.old_map = false
	panel.choose(0)
	assert_eq(asked.size(), 1, "nowa mapa: powtórka jest")
	panel.free()
	return true


func test_server_knows_the_same_numbers() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(sql.contains("private.json_int(p -> 0, lo, %d)" % AttackPlan.CELL_MAX), "największa kratka planu")
	assert_true(sql.contains("@.target[*] > %d" % (CORE - 1)), "największa kratka planu sprzed pasa")
	assert_eq(sql.count("coalesce(new.sim_version, 0) < %d" % BattleConfig.STRIP_SIM_VERSION), 1, "wersja w planie")
	assert_eq(sql.count("coalesce(a.sim_version, 0) < %d" % BattleConfig.STRIP_SIM_VERSION), 1, "wersja w historii")
	assert_true(FileAccess.get_file_as_string(FUNCTION).contains("old_map: row.old_map === true"), "Edge Function")
	return true
