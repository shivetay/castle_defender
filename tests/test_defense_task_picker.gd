extends TestCase
## Lista zadań obrony (#731): Zadanie otwiera listę jak Manewr na ekranie Atak. Na liście są wszystkie zadania
## klasy oddziału, niedostępne teraz (epoka, badanie, Studnia, pełny Dwór) z powodem; wybór dostępnego ustawia
## zadanie i zamyka listę, niedostępnego zostawia listę i mówi, czego brakuje. Reguły zadań są te same co bitwy
## (DefensePlan.task_options to class_tasks bez braków).

const K := BuildingTypes.Kind
const U := UnitTypes.Unit
const C := RecruitmentConfig.UnitClass
const T := DefensePlan.Task
const VIEW := Vector2(320, 180)


func _castle() -> BuildGrid:
	return BotCastle.generate(BotCastle.seed_for(1337, 0), 0).grid


func _research(codes: Array[String]) -> Research:
	var r := Research.new()
	for code in codes:
		r.done[code] = true
	return r


## Reguły task_options sprzed #731 (przełączanie przyciskiem): lista z klas i braków ma dać to samo, bo z niej
## korzysta bitwa (order_allowed, #378).
static func _legacy_options(unit_class: int, age: int, has_well: bool, research: Research) -> Array[int]:
	var out: Array[int] = [T.HOLD]
	if DefensePlan.can_man_walls(unit_class):
		out.append(T.WALL)
	out.append(T.PATROL)
	if unit_class == C.FAST:
		out.append(T.FIELD)
	if unit_class == C.FAST and age >= 1:
		out.append(T.SORTIE)
	if unit_class == C.LIGHT and has_well:
		out.append(T.FIREFIGHT)
	if unit_class != C.SPECIAL and unit_class != UnitTypes.ENGINEERING:
		for t: int in [T.RESERVE, T.RETREAT]:
			if age >= 2 and research != null and research.is_done(DefensePlan.TASK_TECH[t]):
				out.append(t)
	out.append(T.GARRISON)
	out.append(T.KEEP)
	return out


func test_options_match_previous_rules() -> bool:
	var researches: Array = [null, Research.new(), _research(["O26"] as Array[String]), _research(["O26", "O27"] as Array[String])]
	for cls in [-1, C.LIGHT, C.HEAVY, C.RANGED, C.FAST, C.SPECIAL, UnitTypes.ENGINEERING]:
		for age in 6:
			for well in [false, true]:
				for r: Research in researches:
					assert_eq(DefensePlan.task_options(cls, age, well, r), _legacy_options(cls, age, well, r),
							"klasa %d, epoka %d, Studnia %s" % [cls, age, well])
	return true


func test_pick_list_per_class() -> bool:
	assert_eq(DefensePanel.pick_list(C.FAST), [T.HOLD, T.PATROL, T.FIELD, T.SORTIE, T.HUNT, T.RESERVE, T.RETREAT,
			T.GARRISON, T.KEEP] as Array[int], "konnica")
	assert_eq(DefensePanel.pick_list(C.LIGHT), [T.HOLD, T.WALL, T.PATROL, T.FIREFIGHT, T.RESERVE, T.RETREAT,
			T.GARRISON, T.KEEP] as Array[int], "piechota lekka")
	assert_eq(DefensePanel.pick_list(C.SPECIAL), [T.HOLD, T.PATROL, T.GARRISON, T.KEEP] as Array[int], "specjalni")
	for cls in [C.LIGHT, C.HEAVY, C.RANGED, C.FAST, C.SPECIAL, UnitTypes.ENGINEERING]:
		var all := DefensePlan.task_options(cls, 5, true, _research(["O26", "O27", "O30"] as Array[String]))
		assert_eq(DefensePanel.pick_list(cls), all, "przy wszystkim odblokowanym lista to zadania klasy %d" % cls)
	return true


func test_missing_reasons() -> bool:
	assert_eq(DefensePlan.task_missing(T.SORTIE, 0), "epoka II", "Wypad od epoki II")
	assert_eq(DefensePlan.task_missing(T.SORTIE, 1), "", "w epoce II dostępny")
	assert_eq(DefensePlan.task_missing(T.FIREFIGHT, 0), BuildingTypes.NAMES[K.WELL], "Gaszenie wymaga Studni")
	assert_eq(DefensePlan.task_missing(T.RESERVE, 0), "epoka III, O26 %s" % TechTree.tech_name("O26"), "Rezerwa")
	assert_eq(DefensePlan.task_missing(T.RETREAT, 2, false, _research(["O27"] as Array[String])), "", "Odwrót po O27")
	assert_eq(DefensePanel.lock_line(T.RESERVE, "epoka III"), "Wymaga: epoka III", "wiersz listy")
	return true


func test_task_button_opens_and_choose_sets_task() -> bool:
	var grid := _castle()
	var p := DefensePlan.new()
	var panel := DefensePanel.new()
	var hints: Array[String] = []
	var said: Array[String] = []
	panel.hint.connect(func(t: String) -> void: hints.append(t))
	panel.changed.connect(func(t: String) -> void: said.append(t))
	panel.open(p, [[U.RIDER, 2]], [3] as Array[int], grid, 0)
	panel.activate(DefensePanel.Target.TASK)
	assert_true(panel.picking, "Zadanie otwiera listę")
	assert_eq(hints.back(), "Oddział 1: wybierz zadanie", "pasek")
	assert_true(said.is_empty(), "otwarcie listy nie zmienia planu (bez zapisu gry)")
	assert_eq(panel.current_task(), DefensePlan.default_order(grid, C.FAST, 0).task, "ptaszek przy domyślnym")
	panel.choose(T.SORTIE)
	assert_true(panel.picking and p.order_for(3) == null, "Wypad w epoce I zablokowany, lista otwarta")
	assert_eq(hints.back(), "Wypad konnicy: epoka II", "pasek mówi, czego brakuje")
	panel.choose(T.FIELD)
	assert_true(not panel.picking, "wybór zamyka listę")
	assert_eq(p.order_for(3).task, T.FIELD, "zadanie ustawione")
	assert_eq(said.back(), "Przed murami: dotknij trawy", "pasek mówi, co dotknąć")
	assert_eq(panel.current_task(), T.FIELD, "ptaszek przy nowym zadaniu")
	panel.choose(T.KEEP)
	assert_eq(said.back(), "Oddział 1: Przy donżonie", "zadanie bez miejsca gotowe od razu")
	panel.activate(DefensePanel.Target.TASK)
	panel.activate(DefensePanel.Target.TASK)
	assert_true(not panel.picking, "drugie Zadanie zamyka listę")
	panel.activate(DefensePanel.Target.TASK)
	panel.activate(DefensePanel.Target.TOWERS)
	assert_true(not panel.picking, "inny przycisk zamyka listę")
	panel.free()
	return true


func test_pages_and_texts_fit() -> bool:
	var panel := DefensePanel.new()
	panel.open(DefensePlan.new(), [[U.RIDER, 2]], [3] as Array[int], _castle(), 0)
	panel.activate(DefensePanel.Target.TASK)
	var all := DefensePanel.pick_list(C.FAST)
	assert_eq(panel.picks().size(), AttackPanel.PICK_ROWS, "pełna strona")
	assert_eq(panel.picks().back(), AttackPanel.MORE, "Więcej na końcu")
	var seen: Array[int] = []
	for page in AttackPanel.page_count(all.size()):
		for t in panel.picks():
			if t != AttackPanel.MORE:
				seen.append(t)
		panel.next_page()
	assert_eq(seen, all, "strony pokazują całą listę")
	assert_eq(panel.pick_page, 0, "po ostatniej stronie pierwsza")
	panel.free()
	var b := Hud.content_bounds(VIEW, Rect2())
	var r := AttackPanel.pick_rect(b.y, b.x, 0)
	var text_w := int(r.end.x - AttackPanel.PICK_IN - PixelIcons.RES_SIZE - (r.position.x + AttackPanel.PICK_IN)) - 2
	for t in DefensePlan.TASK_NAMES.size():
		assert_true(PixelFont.text_width(DefensePlan.TASK_NAMES[t] + " " + DefensePanel.DEFAULT_MARK) <= text_w,
				"nazwa mieści się: %s" % DefensePlan.TASK_NAMES[t])
		assert_true(PixelFont.text_width(DefensePlan.TASK_DESC[t]) <= text_w, "opis mieści się: %s" % DefensePlan.TASK_DESC[t])
		for cls in [C.RANGED, C.LIGHT]:
			var place := DefensePanel.place_hint(t, cls)
			assert_true(PixelFont.text_width(place) <= Hud.MESSAGE_MAX_WIDTH, "podpowiedź mieści się: %s" % place)
	assert_true(PixelFont.text_width(DefensePanel.lock_line(T.RESERVE, DefensePlan.task_missing(T.RESERVE, 0))) <= text_w,
			"powód blokady mieści się")
	assert_true(AttackPanel.picker_box(b.x, b.y).end.y <= DefensePanel.panel_rect(VIEW, b.x, b.y).position.y,
			"lista nad dolnym panelem")
	return true


## Zamek z donżonem w środku mapy i bramami na kratkach `offsets` od środka donżonu (pionowe 1×3 albo poziome 3×1).
func _gated(offsets: Array[Vector2i]) -> BuildGrid:
	var map := TerrainMap.new()
	map.size = 64
	map.tiles.resize(64 * 64)
	map.tiles.fill(TerrainMap.Tile.GRASS)
	var grid := BuildGrid.new(map)
	grid.place(Rect2i(30, 30, 4, 4), K.KEEP, 1)
	var c := DefensePlan.keep_center(grid)
	for at in offsets:
		var size := Vector2i(1, 3) if absi(at.x) > absi(at.y) else Vector2i(3, 1)
		assert_true(grid.place(Rect2i(c + at, size), K.GATE, 1) != 0, "brama %s" % at)
	return grid


func _gates(grid: BuildGrid) -> Array[int]:
	var out: Array[int] = []
	for id: int in grid.buildings:
		if grid.kinds[id] == K.GATE:
			out.append(id)
	out.sort()
	return out


func _rider_panel(p: DefensePlan, grid: BuildGrid, age: int = 1) -> DefensePanel:
	var panel := DefensePanel.new()
	panel.open(p, [[U.RIDER, 4]], [3] as Array[int], grid, age)
	return panel


## Wypad (#1205): przy kilku bramach gracz wskazuje dowolną na mapie, a bitwa wiąże oddział z tą bramą.
func test_sortie_gate_is_picked_on_map() -> bool:
	var grid := _gated([Vector2i(5, 0), Vector2i(-5, 0)] as Array[Vector2i])
	var gates := _gates(grid)
	assert_eq(DefensePlan.sortie_gates(grid), gates, "obie bramy do wyboru")
	var p := DefensePlan.new()
	var panel := _rider_panel(p, grid)
	var said: Array[String] = []
	panel.changed.connect(func(t: String) -> void: said.append(t))
	panel.choose(T.SORTIE)
	assert_eq(said.back(), "Wypad: dotknij bramy", "kilka bram: gracz wskazuje")
	assert_eq(p.post_for(3), DefensePlan.NO_POST, "bez miejsca przed wskazaniem")
	for gate in [gates[1], gates[0], gates[1]]:
		for cell: Vector2i in [grid.buildings[gate].position, grid.buildings[gate].end - Vector2i.ONE]:
			assert_eq(panel.tap(grid, cell), "Oddział 1: wypad przez bramę", "dotknięcie bramy %d" % gate)
			assert_eq(p.order_for(3).task, T.SORTIE, "zadanie zostaje")
			assert_eq(DefensePlan.sortie_gate(grid, p.order_for(3)), gate, "wskazana brama")
		var orders := p.battle_orders([3] as Array[int], [[U.RIDER, 4]], grid, 1)
		var b := Battle.for_castle_squads(grid, [[U.AXE_WARRIOR, 4]], [[U.RIDER, 4]], Vector2i(2, 2), 77, null, orders)
		assert_eq(int(b._sortie_gate.get(1, 0)), gate, "bitwa: wypad przez wskazaną bramę")
	panel.free()
	return true


## Konnica z domyślnym Wypadem (#1205): dotknięcie bramy przenosi Wypad, a nie zmienia go na Obronę odcinka.
func test_tap_gate_moves_default_sortie() -> bool:
	var grid := _gated([Vector2i(5, 0), Vector2i(-5, 0)] as Array[Vector2i])
	var other := _gates(grid)[1]
	var p := DefensePlan.new()
	var panel := _rider_panel(p, grid)
	panel.tap(grid, grid.buildings[other].position)
	assert_eq(p.order_for(3).task, T.SORTIE, "dalej Wypad")
	assert_eq(DefensePlan.sortie_gate(grid, p.order_for(3)), other, "przez dotkniętą bramę")
	panel.free()
	# przed epoką II i z wybraną Obroną odcinka brama dalej jest odcinkiem
	p = DefensePlan.new()
	panel = _rider_panel(p, grid, 0)
	panel.tap(grid, grid.buildings[other].position)
	assert_eq(p.order_for(3).task, T.HOLD, "epoka I: Obrona odcinka")
	panel.free()
	panel = _rider_panel(p, grid, 1)
	panel.tap(grid, grid.buildings[_gates(grid)[0]].position)
	assert_eq(p.order_for(3).task, T.HOLD, "wybrana Obrona odcinka zostaje")
	panel.free()
	return true


## Jedna brama (#1205): Wypad z listy od razu ją bierze.
func test_single_gate_is_taken_at_once() -> bool:
	var grid := _gated([Vector2i(5, 0)] as Array[Vector2i])
	var p := DefensePlan.new()
	var panel := _rider_panel(p, grid)
	var said: Array[String] = []
	panel.changed.connect(func(t: String) -> void: said.append(t))
	panel.choose(T.SORTIE)
	assert_eq(said.back(), "Oddział 1: wypad przez bramę", "komunikat")
	assert_eq(DefensePlan.sortie_gate(grid, p.order_for(3)), _gates(grid)[0], "jedyna brama")
	panel.free()
	return true


## Brama poza strefą albo w budowie (#1205) podaje powód i nie zmienia zadania.
func test_unusable_gate_says_why() -> bool:
	var grid := _gated([Vector2i(5, 0), Vector2i(-5, 0), Vector2i(25, 0)] as Array[Vector2i])
	var gates := _gates(grid)
	grid.levels[gates[1]] = 0
	assert_eq(DefensePlan.sortie_gates(grid), [gates[0]] as Array[int], "tylko gotowa brama w strefie")
	var p := DefensePlan.new()
	var panel := _rider_panel(p, grid)
	var building := panel.tap(grid, grid.buildings[gates[1]].position)
	assert_eq(building, "Brama w budowie: wskaż gotową", "w budowie")
	assert_true(PixelFont.text_width(building) <= Hud.MESSAGE_MAX_WIDTH, "napis mieści się")
	assert_eq(panel.tap(grid, grid.buildings[gates[2]].position),
			"Za daleko od donżonu: najwyżej %d kratek" % DefensePlan.radius(grid), "poza strefą")
	assert_true(p.order_for(3) == null, "zadanie domyślne bez zmian")
	panel.free()
	return true


## Kratka w rogu między dwiema bramami (#1205) należy do bramy o niższym id, więc druga brama dostaje inną.
func test_gates_in_corner_keep_their_own_post() -> bool:
	var grid := _gated([Vector2i(5, 2), Vector2i(2, 5)] as Array[Vector2i])
	for gate in _gates(grid):
		var post := DefensePlan.gate_post(grid, gate)
		assert_true(post != DefensePlan.NO_POST, "miejsce przy bramie %d" % gate)
		assert_eq(DefensePlan.beside_id(grid, post, K.GATE), gate, "miejsce tylko tej bramy")
	return true
