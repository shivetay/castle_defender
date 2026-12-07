extends TestCase
## Ekran planu ataku przy wyborze strony startu (#601, ADR 0084): przycisk „Start: <strona> ▸” pod kartą generała
## (układ na 320×180, napisy, cel dotyku), przełączanie dostępnych stron z wejściem na mapie i znacznik startu.

func test_side_button_layout() -> bool:
	var view := Vector2(320, 180)
	var left := float(Hud.CORNER_INSET)
	var right := view.x - Hud.CORNER_INSET
	var r := AttackPanel.side_rect(left)
	assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku co najmniej 12×12")
	assert_true(Rect2(Vector2.ZERO, view).encloses(r), "mieści się na ekranie")
	assert_true(r.position.y >= AttackPanel.card_rect(left).end.y, "pod kartą generała")
	assert_true(r.end.y < AttackPanel.panel_rect(view, left, right).position.y, "nad dolnym panelem")
	for i in AttackPanel.COLUMN.size():
		assert_true(not r.intersects(AttackPanel.column_button_rect(right, i)), "bez kolumny przycisków %d" % i)
	for side in AttackSide.NAMES.size():
		var w := PixelFont.text_width(AttackPanel.side_label(side))
		assert_true(AttackPanel.SIDE_PAD + w + AttackPanel.SIDE_ARROW_GAP + AttackPanel.SIDE_ARROW[0].length() \
				+ AttackPanel.SIDE_PAD <= r.size.x, "„%s” mieści się" % AttackPanel.side_label(side))
	assert_eq(AttackPanel.target_at(r.get_center(), view, left, right, 3), AttackPanel.Target.SIDE, "dotknięcie startu")
	assert_eq(AttackPanel.target_at(Vector2(r.end.x + 2, r.get_center().y), view, left, right, 3),
			AttackPanel.Target.NONE, "obok przycisku mapa")
	for text: String in [AttackPanel.SIDE_NOTE_WATER, AttackPanel.SIDE2_NOTE_SCOUT, AttackPanel.SIDE2_NOTE_BOT]:
		assert_true(PixelFont.text_width(text) <= right - left, "notka „%s” w pasku" % text)
	return true


func _panel(sides: Array[int]) -> AttackPanel:
	var planner := AttackPlanner.new()
	planner.bot = BotRoster.generate(0)
	planner.plan = AttackPlan.new()
	var panel := AttackPanel.new()
	panel.planner = planner
	panel.sides = sides
	return panel


func test_side_button_cycles_and_moves_spawn() -> bool:
	var panel := _panel([] as Array[int])
	var t := panel.planner.bot.grid.terrain
	var sides := AttackSide.available(t)
	panel.sides = sides
	var def := AttackSide.default_side(t)
	var messages: Array[String] = []
	panel.changed.connect(func(m: String) -> void: messages.append(m))
	assert_eq(panel.current_side(), def, "na start strona domyślna")
	panel.activate(AttackPanel.Target.SIDE)
	var want := AttackSide.next(sides, def)
	assert_eq(panel.current_side(), want, "następna dostępna strona")
	assert_eq(panel.planner.bot.spawn, AttackSide.start_cell(t, want), "wejście z wybranej strony")
	assert_eq(messages[-1], AttackPanel.side_label(want), "pasek mówi, która strona")
	for i in sides.size() - 1:
		panel.activate(AttackPanel.Target.SIDE)
	assert_eq(panel.planner.plan.side, -1, "po pełnym kole znów domyślna bez pola")
	assert_eq(panel.planner.bot.spawn, BotCastle.edge_road(t), "i wejście z drogi")
	panel.planner.free()
	panel.free()
	return true


func test_single_side_only_explains() -> bool:
	var panel := _panel([] as Array[int])
	var t := panel.planner.bot.grid.terrain
	panel.sides = [AttackSide.default_side(t)] as Array[int]
	var hints: Array[String] = []
	panel.hint.connect(func(m: String) -> void: hints.append(m))
	panel.activate(AttackPanel.Target.SIDE)
	assert_eq(panel.planner.plan.side, -1, "strona bez zmian")
	assert_eq(hints, [AttackPanel.SIDE_NOTE_WATER] as Array[String], "notka zamiast zmiany")
	panel.planner.free()
	panel.free()
	return true


func test_start_badge_stays_on_map() -> bool:
	for c: Vector2i in [Vector2i(0, 0), Vector2i(63, 63), Vector2i(0, 32), Vector2i(32, 63), Vector2i(63, 0),
			Vector2i(32, 0), Vector2i(0, 63), Vector2i(30, 30)]:
		var r := PlanMarks.badge_rect(AttackPlanner.start_badge_center(c, 64), AttackPlanner.START_BADGE)
		var zone := AttackPlanner.zone_rect(c, 64)
		var zone_px := Rect2i(zone.position * TerrainMap.CELL, zone.size * TerrainMap.CELL)
		assert_true(Rect2i(0, 0, 64 * TerrainMap.CELL, 64 * TerrainMap.CELL).encloses(r), "znacznik na mapie %s" % c)
		assert_true(not r.intersects(zone_px), "znacznik obok strefy startu %s" % c)
	# review #762: przy lewej krawędzi pod strefą, nie nad nią (tam stoi przycisk strony w HUD)
	for c: Vector2i in [Vector2i(0, 32), Vector2i(0, 5), Vector2i(63, 32)]:
		var r := PlanMarks.badge_rect(AttackPlanner.start_badge_center(c, 64), AttackPlanner.START_BADGE)
		var zone := AttackPlanner.zone_rect(c, 64)
		assert_true(r.position.y >= zone.end.y * TerrainMap.CELL, "znacznik pod strefą %s" % c)
	return true
