extends TestCase
## Ekran planu ataku a strona startu fal 1 i 3 (#601, ADR 0232): domyślna z drogi u dołu mapy, a po zwiadzie wybór
## przyciskiem nad stroną fal 2 i 4 (test_second_start.gd). Znacznik startu na mapie.

const T := AttackPanel.Target

func _panel(scouted: Array[int], waves: int = 4, on_bot: bool = false) -> AttackPanel:
	var planner := AttackPlanner.new()
	planner.bot = BotRoster.generate(0)
	planner.plan = AttackPlan.new()
	for i in waves:
		planner.squads.append([UnitTypes.Unit.AXE_WARRIOR, 3])
		planner.waves.append(1)
	planner.plan.add(1, AttackPlan.Manoeuvre.FRONTAL)
	planner.selected = 1
	var panel := AttackPanel.new()
	panel.planner = planner
	panel.scouted = scouted
	panel.on_bot = on_bot
	return panel


func _free(panel: AttackPanel) -> void:
	panel.planner.free()
	panel.free()


func test_side_buttons_fit() -> bool:
	var view := Vector2(320, 180)
	var left := float(Hud.CORNER_INSET)
	var right := view.x - Hud.CORNER_INSET
	var first := AttackPanel.side_rect(left, T.SIDE1)
	var second := AttackPanel.side_rect(left, T.SIDE2)
	assert_eq(first.position.y, AttackPanel.card_rect(left).end.y + AttackPanel.SIDE_GAP, "fale 1 i 3 tuż pod kartą")
	assert_eq(second.position.y, first.end.y + AttackPanel.SIDE_GAP, "fale 2 i 4 pod nimi")
	assert_eq(AttackPanel.target_at(first.get_center(), view, left, right, 3, 4), T.SIDE1, "dotknięcie fal 1 i 3")
	assert_eq(AttackPanel.target_at(second.get_center(), view, left, right, 3, 4), T.SIDE2, "dotknięcie fal 2 i 4")
	for i in AttackPanel.COLUMN.size():
		assert_true(not first.intersects(AttackPanel.column_button_rect(right, i)), "bez kolumny przycisków %d" % i)
	var w := first.size.x - 2 * AttackPanel.SIDE_PAD - AttackPanel.SIDE_ARROW_GAP - AttackPanel.SIDE_ARROW[0].length()
	var notes: Array[String] = [AttackPanel.SIDE_NOTE_SCOUT, AttackPanel.SIDE_NOTE_BOT, AttackPanel.SIDE_NOTE_TAKEN,
			AttackPanel.SIDE2_NOTE_WAVE, AttackPanel.SIDE2_OFF]
	for waves in range(1, BattleConfig.ATTACK_WAVES + 1):
		for side in 4:
			assert_true(PixelFont.text_width(AttackPanel.side1_label(side, waves)) <= w, "napis strony %d, fal %d" % [side, waves])
			notes.append(AttackPanel.first_message(side, waves))
			notes.append(AttackPanel.second_message(side, waves))
	for text in notes:
		assert_true(PixelFont.text_width(text) <= Hud.MESSAGE_MAX_WIDTH, "„%s” w pasku" % text)
	return true


func test_side_labels_follow_waves() -> bool:
	assert_eq(AttackPanel.side1_label(AttackSide.Side.WEST, 4), "Fale 1 i 3: Zachód", "4 fale")
	assert_eq(AttackPanel.side1_label(AttackSide.Side.WEST, 2), "Fala 1: Zachód", "2 fale")
	assert_eq(AttackPanel.side2_label(-1, 4), "Fale 2 i 4: jak 1 i 3", "bez wyboru razem")
	assert_eq(AttackPanel.side2_label(-1, 3), "Fala 2: jak 1 i 3", "3 fale")
	assert_eq(AttackPanel.side2_label(-1, 2), "Fala 2: jak 1", "2 fale bez wyboru")
	assert_eq(AttackPanel.side2_label(-1, 1), "Fala 2: brak", "bez fali 2")
	return true


## Fale 1 i 3 (ADR 0232): od strony domyślnej przez odsłonięte i z powrotem, bez strony fal 2 i 4; znacznik i obóz
## oddziału idą za planem.
func test_first_button_cycles() -> bool:
	var panel := _panel([0, 1, 2, 3] as Array[int])
	var planner := panel.planner
	var t := planner.bot.grid.terrain
	var home := AttackSide.default_side(t)
	panel.activate(T.SIDE2)
	var second := planner.plan.side2
	assert_true(second >= 0, "fale 2 i 4 mają stronę")
	var options := panel.first_options()
	assert_true(options[0] == home and options.size() >= 2 and not options.has(second), "domyślna i wolne odsłonięte")
	for i in range(1, options.size()):
		panel.activate(T.SIDE1)
		assert_eq(planner.plan.side, options[i], "kolejna strona")
		assert_eq(planner.camp_of(1), AttackSide.edge_cell(t, options[i]), "fala 1 z nowej strony")
		assert_eq(planner.camp_of(2), AttackSide.edge_cell(t, second), "fala 2 bez zmian")
		assert_true(not panel.second_options().has(options[i]), "zajętej strony nie wybiorą fale 2 i 4")
	panel.activate(T.SIDE1)
	assert_eq(planner.plan.side, -1, "po kole znów domyślna, bez strony w żądaniu")
	assert_eq(planner.camp_of(1), BotCastle.edge_road(t), "z drogi")
	_free(panel)
	return true


## Działa też z jedną falą, bo fala 1 zawsze jest.
func test_first_button_with_one_wave() -> bool:
	var panel := _panel([0, 1, 2, 3] as Array[int], 1)
	panel.activate(T.SIDE1)
	assert_true(panel.planner.plan.side >= 0, "fala 1 zmienia stronę")
	assert_eq(panel.planner.plan.side2, -1, "bez drugiego startu")
	_free(panel)
	return true


func test_first_button_locked_explains() -> bool:
	var home := AttackSide.default_side(BotRoster.generate(0).grid.terrain)
	var other: int = AttackSide.second_options(BotRoster.generate(0).grid.terrain, [0, 1, 2, 3] as Array[int], home)[0]
	for c: Array in [[[] as Array[int], false, -1, AttackPanel.SIDE_NOTE_SCOUT], [[home] as Array[int], false, -1, AttackPanel.SIDE_NOTE_SCOUT],
			[[0, 1, 2, 3] as Array[int], true, -1, AttackPanel.SIDE_NOTE_BOT], [[other] as Array[int], false, other, AttackPanel.SIDE_NOTE_TAKEN]]:
		var panel := _panel(c[0], 4, c[1])
		panel.planner.plan.side2 = c[2]
		var hints: Array[String] = []
		panel.hint.connect(func(m: String) -> void: hints.append(m))
		panel.activate(T.SIDE1)
		assert_eq(panel.planner.plan.side, -1, "bez zmiany")
		assert_eq(hints, [c[3]] as Array[String], "notka zamiast zmiany")
		_free(panel)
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
