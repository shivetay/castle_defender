extends TestCase
## Wybór strony startu ataku po zwiadzie (#601, ADR 0084): strony odsłonięte zwiadem (trójkąty zabudowy
## przecięte obszarem zwiadu), kratka startu na krawędzi, strona domyślna z drogi, pole `side` planu
## (zapis, serwer, żądania), bitwa z wybranej strony i migracja serwera.

const S := AttackSide.Side
const MIGRATION := "res://supabase/migrations/20261206100000_attack_side.sql"


## Teren `n`×`n` z samej trawy (bez drogi i wody).
func _grass(n: int = 8) -> TerrainMap:
	var t := TerrainMap.new()
	t.size = n
	t.tiles.resize(n * n)
	t.heights.resize(n * n)
	return t


func _put(t: TerrainMap, c: Vector2i, tile: int) -> void:
	t.tiles[c.y * t.size + c.x] = tile


func _order() -> Dictionary:
	return {"squad": 1, "manoeuvre": 0, "target": [-1, -1], "waypoints": [], "start": 0, "start_value": 0,
			"retreat": 0, "flank_left": true}


# --- Strony odsłonięte zwiadem ------------------------------------------------------------------

func test_full_region_reveals_all_sides() -> bool:
	var box := Rect2i(0, 0, 5, 5)
	assert_eq(AttackSide.revealed(box, box), [S.NORTH, S.EAST, S.SOUTH, S.WEST] as Array[int], "cały zamek")
	return true


func test_corner_and_center_cells() -> bool:
	var box := Rect2i(0, 0, 5, 5)
	assert_eq(AttackSide.revealed(box, Rect2i(0, 0, 1, 1)), [S.NORTH, S.WEST] as Array[int], "lewy górny róg")
	assert_eq(AttackSide.revealed(box, Rect2i(4, 4, 1, 1)), [S.EAST, S.SOUTH] as Array[int], "prawy dolny róg")
	assert_eq(AttackSide.revealed(box, Rect2i(2, 2, 1, 1)), [S.NORTH, S.EAST, S.SOUTH, S.WEST] as Array[int],
			"środek dotyka wszystkich trójkątów")
	assert_eq(AttackSide.revealed(box, Rect2i(2, 4, 1, 1)), [S.SOUTH] as Array[int], "środek dolnej krawędzi")
	assert_eq(AttackSide.revealed(box, Rect2i(0, 0, 5, 1)), [S.NORTH, S.EAST, S.WEST] as Array[int],
			"górny pas zahacza o boczne trójkąty")
	return true


func test_wide_box_uses_its_diagonals() -> bool:
	var box := Rect2i(10, 10, 20, 6)
	assert_eq(AttackSide.revealed(box, Rect2i(10, 12, 2, 2)), [S.WEST] as Array[int], "lewy środek szerokiego zamku")
	assert_eq(AttackSide.revealed(box, Rect2i(18, 10, 4, 1)), [S.NORTH] as Array[int], "góra środka")
	assert_eq(AttackSide.revealed(box, Rect2i(28, 15, 2, 1)), [S.EAST, S.SOUTH] as Array[int], "prawy dolny róg")
	return true


func test_nothing_without_overlap() -> bool:
	var box := Rect2i(10, 10, 8, 8)
	assert_eq(AttackSide.revealed(box, Rect2i()), [] as Array[int], "bez zwiadu")
	assert_eq(AttackSide.revealed(Rect2i(), Rect2i(10, 10, 3, 3)), [] as Array[int], "bez zabudowy")
	assert_eq(AttackSide.revealed(box, Rect2i(0, 0, 10, 10)), [] as Array[int], "obszar obok zamku (styk rogu)")
	assert_eq(AttackSide.revealed(box, Rect2i(16, 0, 4, 11)), [S.NORTH, S.EAST] as Array[int],
			"obszar wystający poza zamek liczy się tylko w zamku")
	return true


func test_revealed_matches_server_cases() -> bool:
	# te same przypadki co w pgTAP (supabase/tests/database/attack_side_test.sql, private.side_revealed)
	for e: Array in AttackSide.SERVER_CASES:
		var got := AttackSide.revealed(e[0] as Rect2i, e[1] as Rect2i)
		assert_eq(got.has(int(e[2])), e[3] as bool, "przypadek %s %s strona %d" % [e[0], e[1], e[2]])
	return true


# --- Kratka startu ------------------------------------------------------------------------------

func test_default_side_is_edge_road() -> bool:
	var t := _grass()
	_put(t, Vector2i(3, 7), TerrainMap.Tile.PATH)
	assert_eq(BotCastle.edge_road(t), Vector2i(3, 7), "droga przy dolnej krawędzi")
	assert_eq(AttackSide.default_side(t), S.SOUTH, "strona domyślna: południe")
	assert_eq(AttackSide.start_cell(t, -1), Vector2i(3, 7), "bez wyboru: droga")
	assert_eq(AttackSide.start_cell(t, S.SOUTH), Vector2i(3, 7), "domyślna strona: dokładnie droga")
	_put(t, Vector2i(0, 5), TerrainMap.Tile.PATH)
	assert_eq(AttackSide.start_cell(t, S.SOUTH), Vector2i(3, 7), "druga droga nie zmienia strony domyślnej")
	return true


func test_default_side_of_each_edge() -> bool:
	var cells := {Vector2i(3, 0): S.NORTH, Vector2i(7, 3): S.EAST, Vector2i(3, 7): S.SOUTH, Vector2i(0, 3): S.WEST,
			Vector2i(0, 0): S.NORTH, Vector2i(0, 7): S.SOUTH}
	for c: Vector2i in cells:
		var t := _grass()
		_put(t, c, TerrainMap.Tile.PATH)
		assert_eq(AttackSide.default_side(t), cells[c], "droga %s" % c)
	assert_eq(AttackSide.default_side(_grass()), S.SOUTH, "bez drogi: południe (jak edge_road)")
	return true


func test_edge_cell_rules() -> bool:
	var t := _grass()
	_put(t, Vector2i(3, 7), TerrainMap.Tile.PATH)
	assert_eq(AttackSide.edge_cell(t, S.NORTH), Vector2i(4, 0), "bez drogi: środek krawędzi")
	_put(t, Vector2i(6, 0), TerrainMap.Tile.PATH)
	assert_eq(AttackSide.edge_cell(t, S.NORTH), Vector2i(6, 0), "pierwsza droga na krawędzi")
	_put(t, Vector2i(0, 4), TerrainMap.Tile.WATER)
	assert_eq(AttackSide.edge_cell(t, S.WEST), Vector2i(0, 3), "woda na środku: najpierw kratka w górę")
	_put(t, Vector2i(0, 3), TerrainMap.Tile.WATER)
	assert_eq(AttackSide.edge_cell(t, S.WEST), Vector2i(0, 5), "potem w dół")
	_put(t, Vector2i(0, 5), TerrainMap.Tile.BRIDGE)
	assert_eq(AttackSide.edge_cell(t, S.WEST), Vector2i(0, 5), "most jest lądem")
	for y in 8:
		_put(t, Vector2i(7, y), TerrainMap.Tile.WATER)
	assert_eq(AttackSide.edge_cell(t, S.EAST), AttackSide.NONE, "cała krawędź w wodzie")
	assert_eq(AttackSide.start_cell(t, S.EAST), Vector2i(3, 7), "strona bez lądu: atak z drogi")
	assert_eq(AttackSide.available(t, [S.NORTH, S.EAST, S.SOUTH, S.WEST] as Array[int]),
			[S.NORTH, S.SOUTH, S.WEST] as Array[int], "strona w wodzie niedostępna")
	assert_eq(AttackSide.available(t, [] as Array[int]), [S.SOUTH] as Array[int], "bez zwiadu tylko domyślna")
	assert_eq(AttackSide.available(t, [S.WEST] as Array[int]), [S.SOUTH, S.WEST] as Array[int],
			"domyślna i odsłonięta")
	return true


func test_generated_maps() -> bool:
	for seed_value: int in [1, 7, 42, 1337, 90210, 123456]:
		var t := AttackStart.terrain_map(seed_value)
		var road := BotCastle.edge_road(t)
		assert_eq(AttackSide.start_cell(t, AttackSide.default_side(t)), road, "seed %d: domyślna to droga" % seed_value)
		for side in 4:
			var c := AttackSide.edge_cell(t, side)
			if c == AttackSide.NONE:
				continue
			assert_true(t.is_walkable(c), "seed %d strona %d: ląd" % [seed_value, side])
			assert_true(AttackSide.on_edge(t.size, c, side), "seed %d strona %d: na krawędzi" % [seed_value, side])
			assert_eq(AttackSide.edge_cell(t, side), c, "seed %d strona %d: ta sama kratka" % [seed_value, side])
	return true


func test_next_side_cycles() -> bool:
	var sides: Array[int] = [S.NORTH, S.SOUTH, S.WEST]
	assert_eq(AttackSide.next(sides, S.SOUTH), S.WEST, "po południu zachód")
	assert_eq(AttackSide.next(sides, S.WEST), S.NORTH, "po ostatniej pierwsza")
	assert_eq(AttackSide.next(sides, S.EAST), S.NORTH, "strona spoza listy: pierwsza")
	assert_eq(AttackSide.next([S.SOUTH] as Array[int], S.SOUTH), S.SOUTH, "jedna strona zostaje")
	return true


# --- Plan ---------------------------------------------------------------------------------------

func test_plan_round_trip() -> bool:
	var p := AttackPlan.new()
	p.add(1, AttackPlan.Manoeuvre.FRONTAL)
	assert_eq(p.side, -1, "nowy plan: strona domyślna")
	assert_true(not p.to_dict().has("side"), "bez wyboru pola nie ma")
	p.side = S.WEST
	assert_eq(int(p.to_dict()["side"]), S.WEST, "strona w zapisie")
	assert_eq(AttackPlan.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())) as Dictionary).side, S.WEST,
			"zapis przez JSON")
	assert_eq(AttackPlan.from_dict({"orders": []}).side, -1, "stary zapis: domyślna")
	assert_eq(AttackPlan.from_dict({"orders": [], "side": 9}).side, -1, "zła strona w zapisie: domyślna")
	return true


func test_plan_from_server_side() -> bool:
	var raw := [_order()]
	assert_eq(AttackPlan.from_server(raw, 1).side, -1, "bez pola: domyślna")
	assert_eq(AttackPlan.from_server(raw, 1, null).side, -1, "null: domyślna")
	assert_eq(AttackPlan.from_server(raw, 1, 2).side, S.SOUTH, "strona z serwera")
	assert_eq(AttackPlan.from_server(raw, 1, 3.0).side, S.WEST, "liczba z JSON")
	for bad: Variant in [4, -1, 1.5, "1", true]:
		assert_eq(AttackPlan.from_server(raw, 1, bad), null, "zła strona %s" % str(bad))
	return true


func test_requests_carry_side_only_when_chosen() -> bool:
	var p := AttackPlan.new()
	p.add(1, AttackPlan.Manoeuvre.FRONTAL)
	assert_true(not AttackLaunch.request("a", p).has("side"), "launch bez wyboru")
	assert_true(not AttackStart.request_bot(0, [[0, 3]], p).has("side"), "bot bez wyboru")
	p.side = S.NORTH
	assert_eq(AttackLaunch.request("a", p).get("side"), S.NORTH, "launch ze stroną")
	assert_eq(AttackStart.request_bot(0, [[0, 3]], p).get("side"), S.NORTH, "bot ze stroną")
	assert_true(not AttackStart.request_bot(0, [[0, 3]]).has("side"), "bot bez planu")
	return true


func test_choose_normalizes_default() -> bool:
	var t := _grass()
	_put(t, Vector2i(3, 7), TerrainMap.Tile.PATH)
	var p := AttackPlan.new()
	AttackSide.choose(p, t, S.NORTH)
	assert_eq(p.side, S.NORTH, "wybrana inna strona")
	AttackSide.choose(p, t, S.SOUTH)
	assert_eq(p.side, -1, "strona domyślna to brak pola")
	assert_eq(AttackSide.current(p, t), S.SOUTH, "bieżąca strona planu")
	return true


# --- Bitwa i cele -------------------------------------------------------------------------------

func _bot_battle(side: int) -> Battle:
	var bot := BotRoster.generate(0)
	var p := AttackPlan.new()
	p.add(1, AttackPlan.Manoeuvre.FRONTAL)
	p.side = side
	return BotBattle.create(bot, [[UnitTypes.Unit.AXE_WARRIOR, 6]], 77, p, Research.new(), null,
			RulerPerks.Perk.NONE)


func test_bot_battle_spawn_follows_side() -> bool:
	var bot := BotRoster.generate(0)
	var t := bot.grid.terrain
	var def := AttackSide.default_side(t)
	var a := _bot_battle(-1)
	var b := _bot_battle(def)
	a.run(BattleConfig.time_limit_ticks())
	b.run(BattleConfig.time_limit_ticks())
	assert_eq(b.checksum(), a.checksum(), "jawna strona domyślna = bez wyboru")
	var other := (def + 2) % 4
	if AttackSide.edge_cell(t, other) != AttackSide.NONE:
		var c := _bot_battle(other)
		var d := _bot_battle(other)
		c.run(BattleConfig.time_limit_ticks())
		d.run(BattleConfig.time_limit_ticks())
		assert_eq(c.checksum(), d.checksum(), "ta sama strona: ten sam przebieg")
		assert_true(c.checksum() != a.checksum(), "inna strona: inny przebieg")
	return true


func test_bot_spawn_cell() -> bool:
	var bot := BotRoster.generate(3)
	var t := bot.grid.terrain
	for side in 4:
		var p := AttackPlan.new()
		p.side = side
		assert_eq(BotBattle.spawn_of(bot, p), AttackSide.start_cell(t, side), "strona %d" % side)
	assert_eq(BotBattle.spawn_of(bot, AttackPlan.new()), bot.spawn, "bez wyboru: wejście bota")
	return true


## Kopia zamku obrońcy (`castles.data`) z dworem i donżonem na terenie z `map_seed` oraz odpowiedź startu z jej
## zarysem, donżonem i zwiadem `region`.
func _castle(map_seed: int) -> Dictionary:
	var grid := BuildGrid.new(TerrainMap.generate(map_seed))
	grid.place(grid.manor_spot(WorldSeed.MANOR_MAX_RING), BuildingTypes.Kind.MANOR, 1)
	grid.place(grid.keep_spot(WorldSeed.KEEP_MAX_RING), BuildingTypes.Kind.KEEP, 1)
	var save := SaveGame.to_dict(map_seed, grid, Economy.new(0), BuildQueue.new(), null, null, Recruitment.new())
	return CastleSync.castle_data(save)


func _start(map_seed: int, region: Array) -> Dictionary:
	var footprint: Array = []
	var keep: Array = []
	for e: Variant in ((_castle(map_seed)["grid"] as Dictionary)["buildings"] as Array):
		var a := e as Array
		footprint.append([a[3], a[4], a[5], a[6]])
		if int(a[1]) == BuildingTypes.Kind.KEEP:
			keep = [a[3], a[4], a[5], a[6]]
	var intel := {} if region.is_empty() else {"region": region}
	return AttackStart.parse_response({"id": "a", "map_seed": map_seed, "battle_seed": 5, "defender_id": "d",
			"footprint": footprint, "keep": keep, "intel": intel})


func test_player_castle_sides() -> bool:
	var map_seed := WorldSeed.first_playable(4242)
	var pc := PlayerCastle.from_start(_start(map_seed, []), [[0, 3]], 0)
	var box := Rect2i()
	for r: Rect2i in _start(map_seed, [])["footprint"]:
		box = r if not box.has_area() else box.merge(r)
	assert_eq(pc.castle_box, box, "zabudowa z zarysu")
	var t := pc.target.grid.terrain
	assert_eq(pc.sides(), AttackSide.available(t, [] as Array[int]), "bez zwiadu tylko domyślna")
	pc = PlayerCastle.from_start(_start(map_seed, [box.position.x, box.position.y, box.size.x, box.size.y]),
			[[0, 3]], 0)
	assert_eq(pc.sides(), AttackSide.available(t, [0, 1, 2, 3] as Array[int]), "pełny zwiad: wszystkie z lądem")
	var west := [box.position.x, box.position.y + (box.size.y >> 1), 1, 1]
	pc = PlayerCastle.from_start(_start(map_seed, west), [[0, 3]], 0)
	assert_true(pc.sides().has(AttackSide.default_side(t)), "domyślna zawsze")
	assert_true(pc.sides().has(S.WEST) or AttackSide.edge_cell(t, S.WEST) == AttackSide.NONE, "odsłonięty zachód")
	return true


func test_apply_launch_uses_server_side() -> bool:
	var map_seed := WorldSeed.first_playable(4242)
	var pc := PlayerCastle.from_start(_start(map_seed, []), [[0, 3]], 0)
	var t := pc.target.grid.terrain
	var castle := _castle(map_seed)
	assert_true(pc.apply_launch({"id": "a", "castle": castle, "plan": [_order()]}), "kopia bez strony")
	assert_eq(pc.target.spawn, BotCastle.edge_road(t), "bez strony: droga")
	var side := (AttackSide.default_side(t) + 1) % 4
	assert_true(pc.apply_launch({"id": "a", "castle": castle, "plan": [_order()], "side": side}), "kopia ze stroną")
	assert_eq(pc.plan.side, side, "strona z serwera")
	assert_eq(pc.target.spawn, AttackSide.start_cell(t, side), "wejście z wybranej strony")
	assert_true(not pc.apply_launch({"id": "a", "castle": castle, "plan": [_order()], "side": 7}), "zła strona")
	return true


## Review #762: strona z odpowiedzi `launch_attack` przechodzi przez parser do bitwy (telefon = weryfikator).
func test_launch_parser_keeps_side() -> bool:
	var map_seed := WorldSeed.first_playable(4242)
	var pc := PlayerCastle.from_start(_start(map_seed, []), [[0, 3]], 0)
	var t := pc.target.grid.terrain
	var side := (AttackSide.default_side(t) + 1) % 4
	var launch := AttackLaunch.parse_response({"id": "a", "castle": _castle(map_seed), "plan": [_order()],
			"side": side})
	assert_eq(launch.get("side"), side, "parser niesie stronę")
	assert_true(pc.apply_launch(launch), "kopia z parsera")
	assert_eq(pc.target.spawn, AttackSide.start_cell(t, side), "wejście z wybranej strony po parserze")
	var old := AttackLaunch.parse_response({"id": "a", "castle": _castle(map_seed), "plan": [_order()]})
	assert_eq(old.get("side"), null, "stary serwer bez strony")
	return true


func test_replay_and_job_parse_side() -> bool:
	var d := {"id": "a", "map_seed": 1, "battle_seed": 1, "castle": {"grid": {}}, "army": [[0, 3]], "plan": [],
			"result": {"won": false, "percent": 0, "stars": [false, false, false]}, "finished_at": "2026-12-04T10:00:00Z",
			"side": 1}
	assert_eq(AttackReplay.parse_response(d).get("side"), 1, "powtórka niesie stronę")
	d.erase("side")
	assert_eq(AttackReplay.parse_response(d).get("side"), null, "stara powtórka bez strony")
	return true


# --- Serwer -------------------------------------------------------------------------------------

func test_migration_markers() -> bool:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	assert_true(not sql.is_empty(), "migracja istnieje")
	assert_true(sql.contains("SIDE_SIM_VERSION = %d" % AttackSide.SIM_VERSION), "wersja symulacji ze stroną")
	assert_true(sql.contains("NORTH = 0, EAST = 1, SOUTH = 2, WEST = 3"), "numery stron")
	assert_true(sql.contains("interval '24 hours'"), "zwiad z ostatniej doby")
	return true


func test_error_message_fits() -> bool:
	for code: String in ["side_hidden", "bad_side"]:
		var text := AttackStart.error_message(code)
		assert_true(text.contains("strony"), "komunikat %s" % code)
		assert_true(PixelFont.text_width(text) <= 320 - 2 * Hud.CORNER_INSET, "mieści się w pasku: %s" % code)
	return true
