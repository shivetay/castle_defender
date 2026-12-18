extends TestCase
## Ekran planu ataku a strona startu (#601, ADR 0127): pierwszy start jest zawsze domyślny (z drogi u dołu mapy),
## bez przycisku wyboru; pod kartą generała stoi tylko przycisk drugiego startu (#834). Znacznik startu na mapie.

func test_no_first_side_button() -> bool:
	var view := Vector2(320, 180)
	var left := float(Hud.CORNER_INSET)
	var right := view.x - Hud.CORNER_INSET
	var r := AttackPanel.side2_rect(left)
	assert_true(r.size.x >= 12 and r.size.y >= 12, "cel dotyku co najmniej 12×12")
	assert_true(Rect2(Vector2.ZERO, view).encloses(r), "mieści się na ekranie")
	assert_eq(r.position.y, AttackPanel.card_rect(left).end.y + AttackPanel.SIDE_GAP, "drugi start tuż pod kartą")
	var above := Vector2(r.get_center().x, r.position.y - 1)
	assert_true(AttackPanel.target_at(above, view, left, right, 3) != AttackPanel.Target.SIDE2,
			"nad drugim startem nie ma przycisku pierwszego")
	for text: String in [AttackPanel.SIDE2_NOTE_SCOUT, AttackPanel.SIDE2_NOTE_BOT, AttackPanel.SIDE2_NOTE_WAVE,
			AttackPanel.SIDE2_OFF, AttackPanel.second_message(AttackSide.Side.SOUTH),
			AttackPanel.second_message(AttackSide.Side.SOUTH, 4)]:
		assert_true(PixelFont.text_width(text) <= right - left, "notka „%s” w pasku" % text)
	return true


func test_first_side_is_always_default() -> bool:
	var planner := AttackPlanner.new()
	planner.bot = BotRoster.generate(0)
	planner.plan = AttackPlan.new()
	planner.plan.side = AttackSide.Side.NORTH  # np. stary zapis: panel i tak liczy od domyślnej
	var panel := AttackPanel.new()
	panel.planner = planner
	var t := planner.bot.grid.terrain
	assert_eq(panel.current_side(), AttackSide.default_side(t), "pierwszy start: strona domyślna")
	planner.waves = [1, 1] as Array[int]
	panel.scouted = [0, 1, 2, 3] as Array[int]
	assert_true(not panel.second_options().is_empty(), "są strony drugiego startu")
	assert_true(not panel.second_options().has(AttackSide.default_side(t)), "drugi start nie na pierwszym")
	planner.free()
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
