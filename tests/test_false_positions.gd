extends TestCase
## Fałszywe ślady (S4) i Fałszywe stanowiska (S6, #448, ADR 0188): technologie, budynek makiety, fałszywe pułapki
## i fałszywy ślad oddziału w planie obrony, wygląd w oczach atakującego i bitwa. Raport zwiadu składa serwer
## (`*_false_positions.sql`, pgTAP `false_positions_test.sql`); tu pilnujemy liczb w migracji.

const K := BuildingTypes.Kind
const TK := TrapConfig.Kind
const MIGRATION := "res://supabase/migrations/20270308100000_false_positions.sql"
## Angielskie napisy przycisków (localization/strings.csv).
const DECOY_EN := {DefensePanel.TRACE_LABEL: "Trail", DefensePanel.DECOY_LABEL: "Decoys"}


func _sql() -> String:
	return FileAccess.get_file_as_string(MIGRATION)


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


func _castle(manor_level: int = 11) -> BuildGrid:
	var grid := BuildGrid.new(TerrainMap.generate(WorldSeed.first_playable(1337)))
	grid.place(grid.manor_spot(64), K.MANOR, manor_level)
	grid.place(grid.keep_spot(64), K.KEEP, 11)
	return grid


func _add(grid: BuildGrid, kind: int, level: int) -> int:
	return grid.place_kind(grid.spot_near(DefensePlan.keep_center(grid), kind, 40).position, kind, level)


## Wolne kratki strefy na pułapkę `kind`, najwyżej `n`.
func _trap_cells(p: DefensePlan, g: BuildGrid, kind: int, n: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var z := DefensePlan.zone(g)
	for y in range(z.position.y, z.end.y):
		for x in range(z.position.x, z.end.x):
			if out.size() < n and p.trap_place_problem(g, kind, Vector2i(x, y)).is_empty():
				out.append(Vector2i(x, y))
	return out


func test_techs() -> bool:
	assert_eq([TechTree.age("S4"), TechTree.age("S6")], [1, 2], "epoka II i III")
	for code: String in ["S4", "S6"]:
		assert_eq(TechTree.branch(code), TechTree.Branch.SPECIAL, "%s: Specjalne" % code)
		assert_true(not TechTree.is_key(code) and not TechTree.is_leveled(code) and not TechTree.is_doctrine(code),
				"%s: bez ★ i poziomów" % code)
	assert_eq(_research([]).check("S4", 1), Research.Result.MISSING_REQUIREMENTS, "S4 bez S2 nie")
	assert_eq(_research(["S2"]).check("S4", 1), Research.Result.OK, "S4 po S2")
	assert_eq(_research(["S2"]).check("S6", 2), Research.Result.MISSING_REQUIREMENTS, "S6 bez S4 nie")
	assert_eq(_research(["S2", "S4"]).check("S6", 2), Research.Result.OK, "S6 po S4")
	assert_eq(_research(["S2", "S4"]).check("S6", 1), Research.Result.WRONG_AGE, "S6 w epoce II nie")
	return true


func test_building() -> bool:
	assert_eq(K.DECOY_TOWER, 56, "rodzaj 56 jak na serwerze")
	assert_eq(BuildingTypes.size_of(K.DECOY_TOWER), BuildingTypes.size_of(K.TOWER), "ten sam rozmiar co baszta")
	assert_eq(BuildConfig.start_level(K.DECOY_TOWER), 11, "od III.1")
	assert_eq(BuildConfig.max_level(K.DECOY_TOWER, 25), 11, "bez ulepszeń")
	assert_eq([BuildConfig.count_limit(K.DECOY_TOWER, 10), BuildConfig.count_limit(K.DECOY_TOWER, 11),
			BuildConfig.count_limit(K.DECOY_TOWER, 25)], [0, 2, 2], "2 na zamek od epoki III")
	var tower := BuildConfig.cost(K.TOWER, 11)
	var decoy := BuildConfig.cost(K.DECOY_TOWER, 11)
	for res in EconomyConfig.Res.GOLD:
		assert_eq(decoy[res] * 2, tower[res], "pół kosztu baszty III.1, surowiec %d" % res)
	assert_eq(decoy[EconomyConfig.Res.GOLD], 0, "bez złota")
	assert_true(not BuildingTypes.is_tower(K.DECOY_TOWER), "nie strzela")
	return true


func test_build_needs_tech_and_limit() -> bool:
	var grid := _castle()
	var e := Economy.new(0)
	e.amounts.assign([100000, 100000, 100000, 1000])
	var q := BuildQueue.new()
	var cell := grid.spot_near(DefensePlan.keep_center(grid), K.DECOY_TOWER, 40).position
	assert_eq(q.order_build(grid, e, cell, K.DECOY_TOWER, 0, _research(["S4"])), BuildQueue.Result.NEEDS_TECH, "bez S6")
	assert_eq(q.order_build(grid, e, cell, K.DECOY_TOWER, 0, _research(["S6"])), BuildQueue.Result.OK, "po S6")
	_add(grid, K.DECOY_TOWER, 11)
	cell = grid.spot_near(DefensePlan.keep_center(grid), K.DECOY_TOWER, 40).position
	assert_true(q.check_build(grid, e, cell, K.DECOY_TOWER, _research(["S6"])) != BuildQueue.Result.OK, "trzecia ponad limit")
	var low := _castle(10)
	cell = low.spot_near(DefensePlan.keep_center(low), K.DECOY_TOWER, 40).position
	assert_true(BuildQueue.new().check_build(low, e, cell, K.DECOY_TOWER, _research(["S6"])) != BuildQueue.Result.OK,
			"w epoce II nie")
	return true


## Atakujący rysuje makietę jak basztę zamku, właściciel jak makietę.
func test_disguise() -> bool:
	var grid := _castle(13)
	var id := _add(grid, K.DECOY_TOWER, 11)
	assert_eq([CastleView.display_kind(grid, id), CastleView.display_level(grid, id)], [K.DECOY_TOWER, 11], "właściciel")
	assert_eq(grid.disguise_level(), 11, "bez baszty: III.1")
	_add(grid, K.TOWER, 12)
	_add(grid, K.TOWER, 3)
	assert_eq(grid.disguise_level(), 12, "najwyższa baszta")
	grid.decoy_level = grid.disguise_level()
	assert_eq([CastleView.display_kind(grid, id), CastleView.display_level(grid, id)], [K.TOWER, 12], "atakujący")
	var own := BuildingArt.make_image(K.DECOY_TOWER, 11, BuildingTypes.State.INTACT)
	assert_eq(own.get_size(), BuildingArt.make_image(K.TOWER, 11, BuildingTypes.State.INTACT).get_size(), "rozmiar baszty")
	assert_true(own.get_data() != BuildingArt.make_image(K.TOWER, 11, BuildingTypes.State.INTACT).get_data(), "inny rysunek")
	assert_eq(own.get_data(), BuildingArt.make_image(K.DECOY_TOWER, 11, BuildingTypes.State.INTACT).get_data(), "deterministyczny")
	return true


func test_battle_treats_decoy_as_weak_silent_tower() -> bool:
	var grid := _castle()
	var tower := _add(grid, K.TOWER, 11)
	var decoy := _add(grid, K.DECOY_TOWER, 11)
	var make := func() -> Battle:
		return Battle.create_squads(grid, grid.keep_id(), [[UnitTypes.Unit.AXE_WARRIOR, 6]], [], BotCastle.edge_road(grid.terrain), 5)
	var b: Battle = make.call()
	assert_eq(b.structures[decoy].max_hp * 5, b.structures[tower].max_hp, "20% wytrzymałości baszty")
	var again: Battle = make.call()
	for i in 600:
		b.step()
		again.step()
	var hp := func(x: Battle) -> Array:
		return x.structures.values().map(func(st: Battle.Structure) -> int: return st.hp) \
				+ x.fighters.map(func(f: Battle.Fighter) -> Vector3i: return Vector3i(f.x, f.y, f.hp))
	assert_eq(hp.call(b), hp.call(again), "ten sam przebieg")
	return true


func test_decoy_traps() -> bool:
	var grid := _castle()
	var p := DefensePlan.new()
	_add(grid, K.HUNTER, 1)  # Wilczy dół
	assert_eq(DefensePlan.decoy_limit(grid), 0, "bez makiety nic")
	_add(grid, K.DECOY_TOWER, 0)
	assert_eq(DefensePlan.decoy_limit(grid), 0, "plac budowy nic nie daje")
	var id := _add(grid, K.DECOY_TOWER, 11)
	assert_eq(DefensePlan.decoy_limit(grid), 2, "gotowa makieta: 2")
	var panel := DefensePanel.new()
	panel.open(p, [[UnitTypes.Unit.AXE_WARRIOR, 3]], [1] as Array[int], grid, 2)
	panel.research = _research(["G18", "S4", "S6"])
	panel.economy = Economy.new(0)
	panel.economy.amounts.assign([0, 0, 0, 0])
	panel.activate(DefensePanel.Target.TRAPS)
	assert_true(panel.has_decoy_button(), "przycisk Fałszywe")
	panel.activate(DefensePanel.Target.DECOYS)
	panel.trap_kind = TK.PIT
	var cells := _trap_cells(p, grid, TK.PIT, 3)
	for i in 3:
		panel.tap(grid, cells[i])
	assert_eq([p.decoy_traps.size(), p.traps.size()], [2, 0], "2 darmowe, trzecia ponad limit")
	assert_true(not p.trap_place_problem(grid, TK.PIT, cells[0]).is_empty(), "kratka zajęta dla prawdziwej pułapki")
	p.mark_traps(grid)
	assert_true(grid.trap_cells.has(cells[0]), "budynek na niej nie stanie")
	assert_eq(p.traps_lost_with(grid, K.DECOY_TOWER), 2, "rozbiórka zabierze 2")
	panel.tap(grid, cells[1])
	assert_eq(p.decoy_traps.size(), 1, "dotknięcie zdejmuje")
	var back := DefensePlan.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())) as Dictionary)
	assert_eq([back.decoy_traps.size(), back.decoy_traps[0].kind, back.decoy_traps[0].cell], [1, TK.PIT, cells[0]], "zapis")
	grid.remove(id)
	assert_eq(p.trim_traps(grid), 1, "po rozbiórce znika")
	assert_true(not p.to_dict().has("decoy_traps"), "pustej listy nie ma w zapisie")
	panel.free()
	return true


func test_trace() -> bool:
	var grid := _castle()
	var p := DefensePlan.new()
	var r := Recruitment.new()
	var panel := DefensePanel.new()
	panel.open(p, [[UnitTypes.Unit.AXE_WARRIOR, 3], [UnitTypes.Unit.AXE_WARRIOR, 2]], [1, 2] as Array[int], grid, 2)
	panel.research = _research([])
	assert_true(not panel.has_decoy_button(), "bez S4 nie ma przycisku Ślad")
	panel.research = _research(["S4"])
	assert_true(panel.has_decoy_button(), "z S4 jest")
	var cells := _trap_cells(p, grid, TK.CALTROPS, 4)
	p.set_post(1, cells[0])
	p.set_post(2, cells[1])
	panel.activate(DefensePanel.Target.TRACE)
	assert_eq(panel.tap(grid, cells[1]), "Tu stoi inny oddział", "nie na cudzym miejscu")
	panel.tap(grid, cells[2])
	assert_eq([p.trace_squad, p.trace_cell, p.post_for(1)], [1, cells[2], cells[0]], "ślad osobno od posterunku")
	panel.tap(grid, cells[3])
	assert_eq([p.trace_cell, p.post_for(1)], [cells[2], cells[3]], "kolejne dotknięcie znów stawia posterunek")
	var back := DefensePlan.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())) as Dictionary)
	assert_eq([back.trace_squad, back.trace_cell], [1, cells[2]], "zapis")
	panel.select(1)
	panel.tap(grid, cells[2])
	assert_eq([p.post_for(2), p.trace_squad], [cells[2], 0], "inny oddział na kratce śladu zdejmuje ślad")
	p.set_post(2, cells[1])
	p.set_trace(1, cells[2])
	panel.select(0)
	panel.activate(DefensePanel.Target.TRACE)
	assert_eq(p.trace_squad, 0, "drugie dotknięcie przycisku zdejmuje ślad")
	assert_true(not p.to_dict().has("trace"), "bez śladu nie ma pola")
	p.set_trace(1, cells[2])
	p.prune(r)
	assert_eq(p.trace_squad, 0, "ślad znika razem z oddziałem")
	panel.free()
	return true


## Nowe przyciski nie zachodzą na karty, listę ani na siebie.
func test_buttons_fit() -> bool:
	var view := Vector2(320, 180)
	var b := Hud.content_bounds(view, Rect2())
	var bar := DefensePanel.panel_rect(view, b.x, b.y)
	var trace := DefensePanel.trace_rect(b.x)
	assert_true(not trace.intersects(DefensePanel.reach_rect(b.x)) and trace.end.y <= bar.position.y, "Ślad nad paskiem")
	var T := DefensePanel.Target
	assert_eq(DefensePanel.target_at(trace.get_center(), view, b.x, b.y, 2, 0, false, true), T.TRACE, "cel Ślad")
	assert_eq(DefensePanel.target_at(trace.get_center(), view, b.x, b.y, 2, 0), T.NONE, "bez S4 nie ma celu")
	assert_eq(DefensePanel.target_at(DefensePanel.decoys_rect(b.x).get_center(), view, b.x, b.y, 2, 0, true, true),
			T.DECOYS, "cel Fałszywe")
	for label: String in [DefensePanel.TRACE_LABEL, DefensePanel.DECOY_LABEL]:
		for text: String in [label, DECOY_EN[label]]:
			assert_true(PixelFont.text_width(text) <= trace.size.x - 2, "„%s” mieści się" % text)
	return true


## Liczby migracji to liczby gry.
func test_server_matches_game() -> bool:
	var sql := _sql()
	assert_true(sql.contains("select %d * (\n    select count(*)" % DefensePlan.DECOY_TRAPS_PER_TOWER)
			or sql.contains("then %d * (" % DefensePlan.DECOY_TRAPS_PER_TOWER), "2 pułapki za makietę")
	assert_true(sql.contains("b.kind = %d and b.level >= 1" % K.DECOY_TOWER), "gotowa makieta")
	assert_true(sql.contains("when p_kind = %d then (array[0, 0, %d, %d, %d]" % [K.DECOY_TOWER, BuildConfig.DECOY_LIMIT,
			BuildConfig.DECOY_LIMIT, BuildConfig.DECOY_LIMIT]), "limit")
	assert_true(sql.contains("b.kind = %d and b.level not in (0, %d)" % [K.DECOY_TOWER, BuildConfig.start_level(K.DECOY_TOWER)]),
			"jeden poziom")
	assert_true(sql.contains("tech_done(p_castle, '%s')" % DefensePlan.TRACE_TECH), "ślad wymaga S4")
	assert_true(sql.contains("\"%d\": \"S6\"" % K.DECOY_TOWER), "makieta wymaga S6")
	return true
